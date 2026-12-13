import 'order_models.dart';

abstract class OrderRepository {
  Future<CheckoutQuote> quote(Map<String, dynamic> draft);
  Future<RestaurantOrder> submit(OrderAttempt attempt);
  Future<RestaurantOrder?> outcome(OrderAttempt attempt);
  Stream<RestaurantOrder> watchOrder(String id);
  Stream<List<RestaurantOrder>> history(String uid);
  Stream<List<RestaurantOrder>> incoming(String restaurantId);
}
