import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'order_models.dart';
import 'order_repository.dart';

class FirebaseOrderRepository implements OrderRepository {
  FirebaseOrderRepository(this.firestore, this.functions);
  final FirebaseFirestore firestore;
  final FirebaseFunctions functions;
  Future<Map<String, dynamic>> _call(
    String name,
    Map<String, dynamic> data,
  ) async {
    try {
      final result = await functions
          .httpsCallable(
            name,
            options: HttpsCallableOptions(timeout: const Duration(seconds: 20)),
          )
          .call(data);
      return Map<String, dynamic>.from(result.data as Map);
    } on FirebaseFunctionsException catch (error) {
      final reason = error.details is Map
          ? (error.details as Map)['reason'] as String?
          : null;
      throw OrderOperationException(
        switch (reason) {
          'session-invalid' => 'Your table session is expired, inactive or revoked. Reconnect; your cart is kept.',
          'quote-changed' =>
            'Prices or charges changed. Review a fresh quote and confirm it.',
          'quote-expired' => 'The quote expired. Request a fresh quote.',
          'ordering-disabled' => 'The restaurant has paused new orders. Browsing and your cart remain available.',
          'item-unavailable' =>
            'A dish or category is unavailable. Review your cart.',
          'option-unavailable' =>
            'A selected size or extra is unavailable. Edit your cart.',
          'key-reused' => 'This request belongs to another submission. Check your order history.',
          _ => switch (error.code) {
            'permission-denied' ||
            'unauthenticated' => 'Sign in with a permitted customer account.',
            'invalid-argument' => 'Check quantities, options and instructions.',
            'resource-exhausted' =>
              'Too many requests. Wait a minute and retry the same request.',
            _ => 'Confirmation is unavailable. Check the outcome or retry the same request; do not place a second order.',
          },
        },
        reason: reason,
        definitive: [
          'failed-precondition',
          'permission-denied',
          'unauthenticated',
          'invalid-argument',
          'already-exists',
        ].contains(error.code),
      );
    }
  }

  @override
  Future<CheckoutQuote> quote(Map<String, dynamic> draft) async =>
      CheckoutQuote(await _call('createCheckoutQuote', draft));
  @override
  Future<RestaurantOrder> submit(OrderAttempt attempt) async => RestaurantOrder(
    Map<String, dynamic>.from(
      (await _call('submitOrder', attempt.payload))['order'] as Map,
    ),
  );
  @override
  Future<RestaurantOrder?> outcome(OrderAttempt attempt) async {
    final result = await _call('getOrderOutcome', attempt.payload);
    return result['state'] == 'confirmed'
        ? RestaurantOrder(Map<String, dynamic>.from(result['order'] as Map))
        : null;
  }

  @override
  Stream<RestaurantOrder> watchOrder(String id) => firestore
      .collection('orders')
      .doc(id)
      .snapshots(includeMetadataChanges: true)
      .map((doc) {
        if (!doc.exists) {
          throw const OrderOperationException(
            'Waiting for the authoritative order record. Check your connection and retry.',
          );
        }
        final data = doc.data()!;
        if (doc.metadata.isFromCache &&
            data['customerUid'] !=
                FirebaseAuth.instanceFor(app: firestore.app).currentUser?.uid) {
          throw const OrderOperationException(
            'Waiting for an authorized server record.',
          );
        }
        return RestaurantOrder(data, offline: doc.metadata.isFromCache);
      });
  Stream<List<RestaurantOrder>> _list(Query<Map<String, dynamic>> query) =>
      query.snapshots(includeMetadataChanges: true).map((snapshot) {
        if (snapshot.metadata.isFromCache) {
          throw const OrderOperationException(
            'Orders are offline. Reconnect and retry.',
          );
        }
        return snapshot.docs.map((doc) => RestaurantOrder(doc.data())).toList();
      });
  @override
  Stream<List<RestaurantOrder>> history(String uid) => _list(
    firestore
        .collection('orders')
        .where('customerUid', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .limit(50),
  );
  @override
  Stream<List<RestaurantOrder>> incoming(String restaurantId) => _list(
    firestore
        .collection('orders')
        .where('restaurantId', isEqualTo: restaurantId)
        .where('status', isEqualTo: 'pending')
        .orderBy('createdAt', descending: true)
        .limit(50),
  );
  @override
  Stream<List<RestaurantOrder>> active(String uid) => _list(
    firestore
        .collection('orders')
        .where('customerUid', isEqualTo: uid)
        .where(
          'status',
          whereIn: ['pending', 'accepted', 'preparing', 'ready', 'served'],
        )
        .orderBy('createdAt', descending: true)
        .limit(20),
  );
  @override
  Stream<List<OrderStatusEvent>> events(String orderId) => firestore
      .collection('orders')
      .doc(orderId)
      .collection('statusHistory')
      .orderBy('createdAt')
      .limit(20)
      .snapshots(includeMetadataChanges: true)
      .map((snapshot) {
        if (snapshot.metadata.isFromCache) {
          throw const OrderOperationException(
            'Status history is offline. Reconnect to verify timestamps.',
          );
        }
        return snapshot.docs.map((d) => OrderStatusEvent(d.data())).toList();
      });
}
