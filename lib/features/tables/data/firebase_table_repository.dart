import 'dart:convert';
import 'dart:math';

import 'package:cloud_functions/cloud_functions.dart';

import '../models/table_models.dart';
import 'table_repository.dart';

class FirebaseTableRepository implements TableRepository {
  FirebaseTableRepository(this._functions);
  final FirebaseFunctions _functions;
  Future<Map<String, dynamic>> _call(
    String name, [
    Map<String, dynamic> data = const {},
  ]) async {
    try {
      final result = await _functions
          .httpsCallable(
            name,
            options: HttpsCallableOptions(timeout: const Duration(seconds: 20)),
          )
          .call(data);
      return Map<String, dynamic>.from(result.data as Map);
    } on FirebaseFunctionsException catch (error) {
      final details = error.details;
      if (details is Map &&
          details['reason'] == 'switch-required' &&
          details['current'] is Map) {
        throw TableOperationException(
          'Confirm before switching your active table.',
          switchRequired: TableSessionResult.fromMap(
            Map<String, dynamic>.from(details['current'] as Map),
          ),
        );
      }
      throw TableOperationException(switch (error.code) {
        'unauthenticated' => 'Please sign in or continue as a guest first.',
        'permission-denied' =>
          'This account is not permitted to perform this table operation.',
        'invalid-argument' => 'The table details or QR link are not valid.',
        'not-found' =>
          'This QR, table or assigned restaurant is unavailable or revoked.',
        'failed-precondition' => 'The table is inactive or the session changed. Refresh and try again.',
        'resource-exhausted' =>
          'Too many table requests. Wait a minute and try again.',
        _ => 'Unable to verify tables. Check your connection and local Functions service, then retry.',
      }, code: error.code);
    }
  }

  @override
  Future<TableSessionResult> validateSession() async =>
      TableSessionResult.fromMap(await _call('validateTableSession'));
  @override
  Future<TableSessionResult> connect(
    String reference, {
    String? replaceSessionId,
  }) async {
    final random = Random.secure();
    final id = base64UrlEncode(List.generate(16, (_) => random.nextInt(256)))
        .replaceAll('=', '');
    return TableSessionResult.fromMap(
      await _call('connectTableSession', {
        'reference': reference,
        'requestId': id,
        'replaceSessionId': ?replaceSessionId,
      }),
    );
  }

  @override
  Future<TableSessionResult> end(String sessionId) async =>
      TableSessionResult.fromMap(
        await _call('endTableSession', {'sessionId': sessionId}),
      );
  @override
  Future<TableOverview> overview() async =>
      TableOverview.fromMap(await _call('listRestaurantTables'));
  @override
  Future<void> createTable(String label, int capacity, bool active) async {
    await _call('createRestaurantTable', {
      'label': label,
      'capacity': capacity,
      'active': active,
    });
  }

  @override
  Future<void> updateTable(
    RestaurantTable table,
    String label,
    int capacity,
    bool active,
  ) async {
    await _call('updateRestaurantTable', {
      'tableId': table.id,
      'label': label,
      'capacity': capacity,
      'active': active,
    });
  }

  @override
  Future<GeneratedTableQr> rotateQr(String tableId) async {
    final map = await _call('rotateTableQr', {'tableId': tableId});
    return GeneratedTableQr(
      map['reference'] as String,
      (map['version'] as num).toInt(),
    );
  }

  @override
  Future<void> revoke(DiningSession session) async {
    await _call('revokeTableSession', {
      'uid': session.uid,
      'sessionId': session.sessionId,
    });
  }
}
