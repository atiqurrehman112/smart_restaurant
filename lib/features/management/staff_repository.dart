import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../../core/config/firebase_environment.dart';

typedef Record = Map<String, dynamic>;

abstract class StaffRepository {
  bool get developmentInvitations;
  Stream<Record?> membership(String uid);
  Future<Record> context();
  Stream<List<Record>> orders(String restaurantId, String role);
  Stream<List<Record>> history(String orderId);
  Stream<List<Record>> daily(String restaurantId, String start, String end);
  Stream<List<Record>> staff(String restaurantId);
  Future<void> call(String operation, Record data);
}

class FirebaseStaffRepository implements StaffRepository {
  FirebaseStaffRepository(this.firestore, this.functions);
  final FirebaseFirestore firestore;
  final FirebaseFunctions functions;
  @override
  bool get developmentInvitations => FirebaseEnvironment.configured.isEmulator;
  Stream<List<Record>> _records(Query<Record> query) =>
      query.snapshots(includeMetadataChanges: true).map((value) {
        if (value.metadata.isFromCache) {
          throw StateError(
            'Waiting for live restaurant data. Check the emulator connection.',
          );
        }
        return value.docs.map((d) => d.data()).toList();
      });
  @override
  Stream<Record?> membership(String uid) => firestore
      .collection('staffMembers')
      .doc(uid)
      .snapshots(includeMetadataChanges: true)
      .map((doc) => doc.metadata.isFromCache ? null : doc.data());
  Future<Record> _call(String name, Record data) async {
    try {
      final response = await functions
          .httpsCallable(
            name,
            options: HttpsCallableOptions(timeout: const Duration(seconds: 30)),
          )
          .call(data);
      return Record.from(response.data as Map);
    } on FirebaseFunctionsException catch (error) {
      throw StaffFailure(switch (error.code) {
        'permission-denied' || 'unauthenticated' => 'Staff access is unavailable. Sign in again or contact your administrator.',
        'invalid-argument' =>
          'Check the fields and provide a clear reason where required.',
        'failed-precondition' => 'The record changed or is not eligible. Refresh before retrying. Payments require a served order; completion also requires payment.',
        'already-exists' => 'This email or action already exists. Existing accounts cannot be reassigned.',
        'resource-exhausted' => 'Too many requests. Wait a minute and retry.',
        _ => 'The result is uncertain. Refresh live data before retrying the same action.',
      });
    }
  }

  @override
  Future<Record> context() => _call('getOperationsContext', {});
  @override
  Future<void> call(String operation, Record data) async {
    await _call(operation, data);
  }

  @override
  Stream<List<Record>> orders(String restaurantId, String role) {
    Query<Record> query = firestore
        .collection(role == 'admin' ? 'orders' : 'operationalOrders')
        .where('restaurantId', isEqualTo: restaurantId);
    if (role != 'admin') {
      query = query.where(
        'status',
        whereIn: role == 'kitchen'
            ? ['accepted', 'preparing', 'ready']
            : ['pending', 'accepted', 'preparing', 'ready', 'served'],
      );
    }
    return _records(
      query.orderBy('createdAt', descending: role == 'admin').limit(100),
    );
  }

  @override
  Stream<List<Record>> history(String orderId) => _records(
    firestore
        .collection('orders')
        .doc(orderId)
        .collection('statusHistory')
        .orderBy('createdAt')
        .limit(20),
  );
  @override
  Stream<List<Record>> daily(String restaurantId, String start, String end) =>
      _records(
        firestore
            .collection('restaurantDaily')
            .where('restaurantId', isEqualTo: restaurantId)
            .where('day', isGreaterThanOrEqualTo: start)
            .where('day', isLessThanOrEqualTo: end)
            .orderBy('day')
            .limit(31),
      );
  @override
  Stream<List<Record>> staff(String restaurantId) => _records(
    firestore
        .collection('staffMembers')
        .where('restaurantId', isEqualTo: restaurantId)
        .orderBy('displayName')
        .limit(100),
  );
}

class StaffFailure implements Exception {
  const StaffFailure(this.message);
  final String message;
}

DateTime? recordTime(dynamic value) => value is Timestamp
    ? value.toDate()
    : value is int
    ? DateTime.fromMillisecondsSinceEpoch(value)
    : null;
String staffRoleName(Object? role) => switch (role) {
  'admin' => 'Admin',
  'waiter' => 'Waiter',
  'kitchen' => 'Kitchen',
  _ => 'Staff',
};
