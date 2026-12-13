import 'dart:convert';

import 'package:flutter/services.dart';

import 'order_models.dart';

abstract class AttemptStore {
  Future<OrderAttempt?> read(String uid);
  Future<void> write(OrderAttempt value);
  Future<void> clear(String uid);
}

class MemoryAttemptStore implements AttemptStore {
  final _values = <String, OrderAttempt>{};
  @override
  Future<OrderAttempt?> read(String uid) async => _values[uid];
  @override
  Future<void> write(OrderAttempt value) async {
    _values[value.uid] = value;
  }

  @override
  Future<void> clear(String uid) async {
    _values.remove(uid);
  }
}

class NativeAttemptStore implements AttemptStore {
  static const _channel = MethodChannel('smart_restaurant/order_attempt');
  @override
  Future<OrderAttempt?> read(String uid) async {
    final value = await _channel.invokeMethod<String>('read', {'uid': uid});
    return value == null
        ? null
        : OrderAttempt.fromMap(
            Map<String, dynamic>.from(jsonDecode(value) as Map),
          );
  }

  @override
  Future<void> write(OrderAttempt value) => _channel.invokeMethod<void>(
    'write',
    {'uid': value.uid, 'value': jsonEncode(value.toMap())},
  );
  @override
  Future<void> clear(String uid) =>
      _channel.invokeMethod<void>('clear', {'uid': uid});
}

AttemptStore createAttemptStore() => NativeAttemptStore();
