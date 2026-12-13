import 'dart:async';

import 'package:smart_restaurant/features/orders/order_models.dart';
import 'package:smart_restaurant/features/orders/order_repository.dart';

CheckoutQuote quoteFixture({int price = 85000}) => CheckoutQuote({
  'quoteId': 'quote-one',
  'restaurantId': 'smart-restaurant-sample',
  'restaurantName': 'Smart Restaurant Demo',
  'tableId': 'table-01',
  'tableLabel': 'Table 01',
  'sessionId': 'session-one',
  'instructions': '',
  'items': [
    {
      'itemId': 'burger-smash',
      'name': 'Signature Smash Burger',
      'quantity': 1,
      'unitPriceMinor': price,
      'totalMinor': price,
      'notes': '',
      'size': {'id': 'single', 'name': 'Single', 'priceDeltaMinor': 0},
      'addOns': [],
    },
  ],
  'subtotalMinor': price,
  'chargesMinor': 0,
  'totalMinor': price,
  'currency': 'PKR',
  'expiresAt': 9999999999999,
});
RestaurantOrder orderFixture({int price = 85000}) => RestaurantOrder({
  ...quoteFixture(price: price).data,
  'id': 'order-one',
  'orderNumber': 'SR-000001',
  'customerUid': 'guest',
  'status': 'pending',
  'paymentMethod': 'at_restaurant',
  'paymentStatus': 'unpaid',
  'createdAt': 1000,
  'updatedAt': 1000,
});

class FakeOrderRepository implements OrderRepository {
  CheckoutQuote quoteResult = quoteFixture();
  RestaurantOrder? outcomeResult;
  Object? submitError;
  Completer<RestaurantOrder>? submitPending;
  final attempts = <OrderAttempt>[];
  int quoteCalls = 0;
  Map<String, dynamic>? lastDraft;
  @override
  Future<CheckoutQuote> quote(Map<String, dynamic> draft) async {
    quoteCalls++;
    lastDraft = draft;
    return quoteResult;
  }

  @override
  Future<RestaurantOrder> submit(OrderAttempt attempt) async {
    attempts.add(attempt);
    if (submitError != null) {
      final error = submitError!;
      submitError = null;
      throw error;
    }
    return submitPending?.future ?? orderFixture(price: quoteResult.totalMinor);
  }

  @override
  Future<RestaurantOrder?> outcome(OrderAttempt attempt) async => outcomeResult;
  @override
  Stream<RestaurantOrder> watchOrder(String id) => Stream.value(orderFixture());
  @override
  Stream<List<RestaurantOrder>> history(String uid) =>
      Stream.value([orderFixture()]);
  @override
  Stream<List<RestaurantOrder>> incoming(String restaurantId) =>
      Stream.value([orderFixture()]);
  @override
  Stream<List<RestaurantOrder>> active(String uid) => Stream.value([]);
  @override
  Stream<List<OrderStatusEvent>> events(String orderId) => Stream.value([
    OrderStatusEvent({'status': 'pending', 'createdAt': 1000}),
  ]);
}
