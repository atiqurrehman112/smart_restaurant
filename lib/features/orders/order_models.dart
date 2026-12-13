import 'package:cloud_firestore/cloud_firestore.dart';

class OrderLine {
  OrderLine(Map<String, dynamic> value)
    : itemId = value['itemId'] as String,
      name = value['name'] as String,
      quantity = value['quantity'] as int,
      totalMinor = value['totalMinor'] as int,
      unitPriceMinor = value['unitPriceMinor'] as int,
      notes = value['notes'] as String,
      options = [
        if (value['size'] != null) (value['size'] as Map)['name'] as String,
        for (final option in value['addOns'] as List)
          (option as Map)['name'] as String,
      ].join(' · ');
  final String itemId, name, notes, options;
  final int quantity, totalMinor, unitPriceMinor;
}

class CheckoutQuote {
  CheckoutQuote(this.data);
  final Map<String, dynamic> data;
  String get id => data['quoteId'] as String;
  String get restaurantName => data['restaurantName'] as String;
  String get tableLabel => data['tableLabel'] as String;
  int get totalMinor => data['totalMinor'] as int;
  int get subtotalMinor => data['subtotalMinor'] as int;
  int get chargesMinor => data['chargesMinor'] as int;
  List<OrderLine> get items => (data['items'] as List)
      .map((v) => OrderLine(Map<String, dynamic>.from(v as Map)))
      .toList();
}

class RestaurantOrder {
  RestaurantOrder(this.data, {this.offline = false});
  final Map<String, dynamic> data;
  final bool offline;
  String get id => data['id'] as String;
  String get number => data['orderNumber'] as String;
  String get restaurantName => data['restaurantName'] as String;
  String get tableLabel => data['tableLabel'] as String;
  String get status => data['status'] as String;
  String get paymentStatus => data['paymentStatus'] as String;
  String get instructions => data['instructions'] as String;
  int get totalMinor => data['totalMinor'] as int;
  int get subtotalMinor => data['subtotalMinor'] as int;
  int get chargesMinor => data['chargesMinor'] as int;
  DateTime get createdAt {
    final v = data['createdAt'];
    return v is Timestamp
        ? v.toDate()
        : DateTime.fromMillisecondsSinceEpoch(v as int);
  }

  List<OrderLine> get items => (data['items'] as List)
      .map((v) => OrderLine(Map<String, dynamic>.from(v as Map)))
      .toList();
}

class OrderStatusEvent {
  OrderStatusEvent(Map<String, dynamic> data)
    : status = data['status'] as String,
      event = data['event'] as String? ?? 'status_changed',
      reason = data['reason'] as String? ?? '',
      createdAt = data['createdAt'] is Timestamp
          ? (data['createdAt'] as Timestamp).toDate()
          : data['createdAt'] is int
          ? DateTime.fromMillisecondsSinceEpoch(data['createdAt'] as int)
          : null;
  final String status, event, reason;
  final DateTime? createdAt;
}

class OrderAttempt {
  const OrderAttempt({
    required this.uid,
    required this.key,
    required this.quoteId,
  });
  final String uid, key, quoteId;
  Map<String, dynamic> get payload => {'key': key, 'quoteId': quoteId};
  Map<String, dynamic> toMap() => {'uid': uid, ...payload};
  factory OrderAttempt.fromMap(Map<String, dynamic> map) {
    final uid = map['uid'] as String,
        key = map['key'] as String,
        quoteId = map['quoteId'] as String;
    if (!RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(uid) ||
        !RegExp(r'^[A-Za-z0-9_-]{20,80}$').hasMatch(key) ||
        !RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(quoteId)) {
      throw const FormatException('Invalid saved request.');
    }
    return OrderAttempt(uid: uid, key: key, quoteId: quoteId);
  }
}

class OrderOperationException implements Exception {
  const OrderOperationException(
    this.message, {
    this.reason,
    this.definitive = false,
  });
  final String message;
  final String? reason;
  final bool definitive;
}
