import 'dart:convert';

import 'package:web/web.dart' as web;

import 'pending_qr_store.dart';
import 'qr_codec.dart';

class WebPendingQrStore implements PendingQrStore {
  static const _key = 'smart-restaurant.pending-table.v1';
  @override
  String? read() {
    try {
      final encoded = web.window.sessionStorage.getItem(_key);
      if (encoded == null) return null;
      final value = jsonDecode(encoded) as Map;
      if ((value['expires'] as num) <= DateTime.now().millisecondsSinceEpoch ||
          !TableQrCodec.isReference(value['reference'] as String)) {
        clear();
        return null;
      }
      return value['reference'] as String;
    } catch (_) {
      clear();
      return null;
    }
  }

  @override
  void write(String reference) {
    try {
      web.window.sessionStorage.setItem(
        _key,
        jsonEncode({
          'reference': reference,
          'expires': DateTime.now()
              .add(const Duration(minutes: 10))
              .millisecondsSinceEpoch,
        }),
      );
      if (web.window.location.hash.startsWith('#/table/v1/')) {
        web.window.history.replaceState(
          null,
          '',
          '${web.window.location.pathname}#/customer',
        );
      }
    } catch (_) {
      /* Storage can be blocked. The controller still keeps an in-memory pending reference. */
    }
  }

  @override
  void clear() {
    try {
      web.window.sessionStorage.removeItem(_key);
    } catch (_) {}
  }
}

PendingQrStore createPendingQrStore() => WebPendingQrStore();
