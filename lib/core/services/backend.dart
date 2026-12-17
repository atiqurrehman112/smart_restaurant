import 'dart:async';
import 'dart:convert';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/firebase_environment.dart';

typedef Json = Map<String, dynamic>;
final slowConnection = ValueNotifier<VoidCallback?>(null);

Uri? backendEndpoint(
  FirebaseEnvironment env, {
  String mode = const String.fromEnvironment(
    'BACKEND',
    defaultValue: 'callable',
  ),
  String url = const String.fromEnvironment('API_URL'),
}) {
  if (env.isEmulator && url.isEmpty) {
    if (mode == 'callable') return null;
    if (mode == 'local') return Uri.http('${env.host}:5050', '');
  }
  if (env.name == 'production' &&
      mode == 'vercel' &&
      RegExp(r'^https://[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.vercel\.app$')
          .hasMatch(url)) {
    return Uri.parse(url);
  }
  if (env.name == 'production' &&
      mode == 'render' &&
      RegExp(r'^https://[a-z0-9][a-z0-9-]*\.onrender\.com$').hasMatch(url)) {
    return Uri.parse(url);
  }
  throw StateError('Incompatible backend and Firebase environment.');
}

class BackendFailure implements Exception {
  const BackendFailure(this.code, [this.message, this.details]);
  final String code;
  final String? message;
  final dynamic details;
}

abstract interface class Backend {
  Future<Json> call(String name, Json data);
}

class CallableBackend implements Backend {
  CallableBackend(this.functions);
  final FirebaseFunctions functions;
  @override
  Future<Json> call(String name, Json data) async {
    try {
      final result = await functions
          .httpsCallable(
            name,
            options: HttpsCallableOptions(timeout: const Duration(seconds: 30)),
          )
          .call(data);
      return Json.from(result.data as Map);
    } on FirebaseFunctionsException catch (e) {
      throw BackendFailure(e.code, e.message, e.details);
    }
  }
}

class HttpBackend implements Backend {
  HttpBackend(
    this.base,
    this.uid,
    this.token, {
    this.client = http.Client.new,
    this.slowAfter = const Duration(seconds: 4),
  });
  final Uri base;
  final String? Function() uid;
  final Future<String?> Function(bool) token;
  final http.Client Function() client;
  final Duration slowAfter;
  final _pending = <String, Future<Json>>{};

  @override
  Future<Json> call(String name, Json data) {
    final owner = uid();
    if (owner == null) {
      return Future.error(const BackendFailure('unauthenticated'));
    }
    final body = jsonEncode({'data': data});
    final key = jsonEncode([owner, name, body]);
    // Validation carrying a user activity signal updates a server timestamp.
    final safeRead =
        name == 'validateTableSession' && data.isEmpty ||
        const {
          'listRestaurantTables',
          'getOrderOutcome',
          'getOperationsContext',
        }.contains(name);
    return _pending.putIfAbsent(
      key,
      () => _send(owner, name, body, safeRead).whenComplete(() {
        _pending.remove(key);
      }),
    );
  }

  Future<Json> _send(
    String owner,
    String name,
    String body,
    bool safeRead,
  ) async {
    const unavailable = BackendFailure('unavailable');
    final connection = client();
    final abort = Completer<void>();
    void cancel() {
      if (!abort.isCompleted) abort.complete();
    }

    final timer = Timer(slowAfter, () {
      slowConnection.value = cancel;
    });
    Future<Json> attempt(bool refresh, [int retries = 0]) async {
      if (uid() != owner) throw const BackendFailure('unauthenticated');
      final jwt = await token(refresh);
      if (abort.isCompleted) throw unavailable;
      if (jwt == null || uid() != owner) {
        throw const BackendFailure('unauthenticated');
      }
      final request =
          http.AbortableRequest(
              'POST',
              base.resolve('/v1/$name'),
              abortTrigger: abort.future,
            )
            ..followRedirects = false
            ..headers.addAll({
              'Authorization': 'Bearer $jwt',
              'Content-Type': 'application/json',
            })
            ..body = body;
      final response = await http.Response.fromStream(
        await connection.send(request),
      );
      if (abort.isCompleted || uid() != owner) throw unavailable;
      // Only retry safe reads on transient gateway failures.
      if (safeRead &&
          const {502, 503, 504}.contains(response.statusCode) &&
          retries < 2) {
        await Future<void>.delayed(Duration(milliseconds: 500 << retries));
        if (abort.isCompleted) throw unavailable;
        return attempt(refresh, retries + 1);
      }
      final json = jsonDecode(utf8.decode(response.bodyBytes)) as Json;
      if (response.statusCode == 200 && json['result'] is Json) {
        return json['result'] as Json;
      }
      final error = json['error'] as Json;
      final code = (error['status'] as String).toLowerCase().replaceAll(
        '_',
        '-',
      );
      // Only replay a confirmed pre-dispatch authentication rejection.
      if (response.statusCode == 401 && code == 'unauthenticated' && !refresh) {
        return attempt(true, retries);
      }
      throw BackendFailure(code, error['message'] as String?, error['details']);
    }

    try {
      return await Future.any<Json>([
        attempt(false),
        abort.future.then<Json>((_) => throw unavailable),
      ]).timeout(const Duration(seconds: 75));
    } on BackendFailure {
      rethrow;
    } catch (_) {
      throw unavailable;
    } finally {
      timer.cancel();
      if (slowConnection.value == cancel) slowConnection.value = null;
      cancel();
      connection.close();
    }
  }
}
