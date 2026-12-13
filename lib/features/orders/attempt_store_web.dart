import 'dart:convert';

import 'package:web/web.dart' as web;

import 'attempt_store.dart';
import 'order_models.dart';

class WebAttemptStore implements AttemptStore {
  String _key(String uid) => 'smart-restaurant.order-attempt.$uid';
  @override
  Future<OrderAttempt?> read(String uid) async {
    final value = web.window.localStorage.getItem(_key(uid));
    return value == null
        ? null
        : OrderAttempt.fromMap(
            Map<String, dynamic>.from(jsonDecode(value) as Map),
          );
  }

  @override
  Future<void> write(OrderAttempt value) async {
    web.window.localStorage.setItem(_key(value.uid), jsonEncode(value.toMap()));
  }

  @override
  Future<void> clear(String uid) async {
    web.window.localStorage.removeItem(_key(uid));
  }
}

AttemptStore createAttemptStore() => WebAttemptStore();
