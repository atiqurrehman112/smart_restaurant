import 'order_models.dart';

abstract class OrderRepository {
  Future<CheckoutQuote> quote(Map<String, dynamic> draft);
  Future<RestaurantOrder> submit(OrderAttempt attempt);
  Future<RestaurantOrder?> outcome(OrderAttempt attempt);
  Stream<RestaurantOrder> watchOrder(String id);
  Stream<List<RestaurantOrder>> history(String uid);
  Stream<List<RestaurantOrder>> incoming(String restaurantId);
  Stream<List<RestaurantOrder>> active(String uid);
  Stream<List<OrderStatusEvent>> events(String orderId);
}
