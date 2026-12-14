import 'package:cloud_firestore/cloud_firestore.dart';

import '../auth/models/auth_account.dart';

DateTime? notificationDate(dynamic value) => value is Timestamp
    ? value.toDate()
    : value is int
    ? DateTime.fromMillisecondsSinceEpoch(value)
    : null;

String notificationScope(AuthAccount account) =>
    account.role == AppRole.customer
    ? 'customer'
    : '${account.restaurantId}:${account.role!.name}:${account.claims['staffVersion']}';

String eventLabel(String event) => switch (event) {
  'submitted' => 'New order submitted',
  'accepted' => 'Order accepted',
  'preparing' => 'Preparation started',
  'ready' => 'Order ready',
  'served' => 'Order served',
  'payment_confirmed' => 'Restaurant payment confirmed',
  'completed' => 'Order completed',
  'rejected' => 'Order rejected',
  'cancelled' => 'Order cancelled',
  'assistance_requested' => 'Waiter assistance requested',
  'assistance_acknowledged' => 'Assistance acknowledged',
  'assistance_resolved' => 'Assistance resolved',
  'assistance_cancelled' => 'Assistance cancelled',
  'stamp_earned' => 'Loyalty stamp earned',
  'reward_unlocked' => 'Reward unlocked',
  'reward_redeemed' => 'Reward redemption confirmed',
  'reward_fulfilled' => 'Reward fulfilled',
  _ => 'Order update',
};

class OrderNotification {
  OrderNotification(this.id, Map<String, dynamic> data)
    : event = data['event'] as String,
      orderId = data['orderId'] as String,
      orderNumber = data['orderNumber'] as String,
      restaurantId = data['restaurantId'] as String,
      restaurantName = data['restaurantName'] as String,
      tableLabel = data['tableLabel'] as String,
      targetType = data['targetType'] as String? ?? 'order',
      targetId = data['targetId'] as String? ?? data['orderId'] as String,
      createdAt = notificationDate(data['createdAt'])!;
  final String id, event, orderId, orderNumber;
  final String restaurantId, restaurantName, tableLabel;
  final String targetType, targetId;
  final DateTime createdAt;
  String get title => eventLabel(event);
  String get navigationLabel => switch (targetType) {
    'assistance' => 'View assistance',
    'loyalty' || 'redemption' => 'View rewards',
    _ => 'Open $orderNumber',
  };
}

class NotificationBatch {
  const NotificationBatch({
    required this.items,
    this.readIds = const {},
    this.readThrough,
    this.offline = false,
  });
  final List<OrderNotification> items;
  final Set<String> readIds;
  final DateTime? readThrough;
  final bool offline;
  bool isRead(OrderNotification item) =>
      readIds.contains(item.id) ||
      (readThrough != null && !item.createdAt.isAfter(readThrough!));
  int get unread => items.where((item) => !isRead(item)).length;
}
