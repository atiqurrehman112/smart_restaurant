import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:smart_restaurant/core/config/firebase_environment.dart';
import 'package:smart_restaurant/core/services/firebase_initializer.dart';

void requireLocal(FirebaseServices services) {
  const env = FirebaseEnvironment.configured;
  if (!env.isEmulator ||
      services.auth.app.options.projectId !=
          FirebaseEnvironment.demoProjectId ||
      env.host != '10.0.2.2') {
    throw StateError('Android demo emulators are required.');
  }
}

Future<String> createLocalAdmin(FirebaseServices services) async {
  requireLocal(services);
  await services.auth.signOut();
  final nonce = List.generate(
    24,
    (_) => Random.secure().nextInt(36).toRadixString(36),
  ).join();
  final credential = await services.auth.createUserWithEmailAndPassword(
    email: 'android-commerce-$nonce@example.test',
    password: '$nonce-A7!',
  );
  final client = HttpClient();
  try {
    final request = await client.postUrl(
      Uri.parse(
        'http://10.0.2.2:9099/identitytoolkit.googleapis.com/v1/projects/${FirebaseEnvironment.demoProjectId}/accounts:update',
      ),
    );
    request.headers.contentType = ContentType.json;
    request.headers.set('Authorization', 'Bearer owner');
    request.write(
      jsonEncode({
        'localId': credential.user!.uid,
        'emailVerified': true,
        'customAttributes': jsonEncode({
          'role': 'admin',
          'restaurantId': 'smart-restaurant-sample',
        }),
      }),
    );
    final response = await request.close();
    await response.drain<void>();
    if (response.statusCode != 200) {
      throw StateError('Local staff fixture setup failed.');
    }
  } finally {
    client.close(force: true);
  }
  await services.auth.currentUser!.reload();
  return (await services.auth.currentUser!.getIdToken(true))!;
}

Future<void> staffCall(
  FirebaseServices services,
  String token,
  String function,
  Map<String, dynamic> data,
) async {
  requireLocal(services);
  if (function != 'saveMenuItem') {
    throw StateError('Unsupported local test operation.');
  }
  final client = HttpClient();
  try {
    final request = await client.postUrl(
      Uri.parse(
        'http://10.0.2.2:5002/${FirebaseEnvironment.demoProjectId}/us-central1/$function',
      ),
    );
    request.headers.contentType = ContentType.json;
    request.headers.set('Authorization', 'Bearer $token');
    request.write(jsonEncode({'data': data}));
    final response = await request.close();
    await response.drain<void>();
    if (response.statusCode != 200) {
      throw StateError('Local menu mutation failed.');
    }
  } finally {
    client.close(force: true);
  }
}
