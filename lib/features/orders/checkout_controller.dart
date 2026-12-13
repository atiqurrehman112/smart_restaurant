import '../management/staff_repository.dart';

import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../auth/auth_controller.dart';
import '../auth/models/auth_account.dart';
import '../cart/cart_item.dart';
import '../customer/customer_controller.dart';
import '../tables/table_session_controller.dart';
import '../catalog/data/menu_admin_repository.dart';
import 'attempt_store.dart';
import 'order_models.dart';
import 'order_repository.dart';

class CheckoutController extends ChangeNotifier {
  CheckoutController({
    required this.auth,
    required this.customer,
    required this.tables,
    required this.store,
    this.repository,
    this.menuAdmin,
    this.staff,
  }) {
    auth.addListener(_authChanged);
    _authChanged();
  }
  final AuthController auth;
  final CustomerController customer;
  final TableSessionController tables;
  final AttemptStore store;
  final OrderRepository? repository;
  final MenuAdminRepository? menuAdmin;
  final StaffRepository? staff;
  CheckoutQuote? quote;
  RestaurantOrder? confirmed;
  OrderAttempt? pending;
  bool busy = false, requiresConfirmation = false, acceptedChanges = false;
  String instructions = '';
  String? error;
  String? _uid;
  int _revision = 0;
  bool _disposed = false;
  bool recoveryBlocked = false;
  List<CartItem> _snapshot = [];
  void _authChanged() {
    final account = auth.account;
    final uid = account?.role == AppRole.customer && account!.hasAccess
        ? account.uid
        : null;
    if (_uid == uid) return;
    _uid = uid;
    final revision = ++_revision;
    quote = null;
    confirmed = null;
    pending = null;
    error = null;
    busy = false;
    instructions = '';
    _snapshot = [];
    recoveryBlocked = false;
    if (uid != null && repository != null) {
      busy = true;
      () async {
        try {
          final attempt = await store.read(uid);
          if (!_disposed && revision == _revision && attempt?.uid == uid) {
            pending = attempt;
          }
        } catch (_) {
          if (!_disposed && revision == _revision) {
            error = 'Saved checkout recovery is unavailable. Restore local storage before submitting.';
            recoveryBlocked = true;
          }
        } finally {
          if (!_disposed && revision == _revision) {
            busy = false;
            notifyListeners();
          }
        }
      }();
    }
    notifyListeners();
  }

  void editInstructions(String value) {
    if (pending != null || busy) return;
    instructions = value;
    quote = null;
    acceptedChanges = false;
    notifyListeners();
  }

  void confirmChanges(bool value) {
    acceptedChanges = value;
    notifyListeners();
  }

  Future<void> loadQuote() async {
    if (busy ||
        pending != null ||
        _uid == null ||
        repository == null ||
        recoveryBlocked) {
      return;
    }
    final snapshot = customer.cart.items;
    final displayedTotal = customer.cart.totalMinor;
    final revision = ++_revision;
    busy = true;
    error = null;
    confirmed = null;
    quote = null;
    acceptedChanges = false;
    notifyListeners();
    try {
      if (instructions.trim().length > 500) {
        throw const OrderOperationException(
          'Keep order instructions within 500 characters.',
        );
      }
      await tables.refresh();
      if (!tables.verified ||
          tables.session!.restaurantId != customer.catalogue?.restaurant.id) {
        throw const OrderOperationException(
          'Connect a valid table for this restaurant. Your cart is kept.',
          reason: 'session-invalid',
        );
      }
      final result = await repository!.quote({
        'restaurantId': tables.session!.restaurantId,
        'sessionId': tables.session!.sessionId,
        'instructions': instructions.trim(),
        'lines': [
          for (final line in snapshot)
            {
              'itemId': line.item.id,
              'quantity': line.quantity,
              'sizeId': line.size?.id,
              'addOnIds': line.addOns.map((o) => o.id).toList(),
              'notes': line.notes,
            },
        ],
      });
      if (_disposed || revision != _revision) return;
      _snapshot = snapshot;
      quote = result;
      requiresConfirmation =
          result.totalMinor != displayedTotal ||
          result.items.length != snapshot.length ||
          result.items.indexed.any(
            (v) =>
                v.$1 >= snapshot.length ||
                v.$2.totalMinor != snapshot[v.$1].totalMinor ||
                v.$2.options != snapshot[v.$1].optionDescription ||
                v.$2.name != snapshot[v.$1].item.name,
          );
    } on OrderOperationException catch (e) {
      if (!_disposed && revision == _revision) error = e.message;
    } catch (_) {
      if (!_disposed && revision == _revision) {
        error =
            'Could not obtain a live quote. Check your connection and retry.';
      }
    } finally {
      if (!_disposed && revision == _revision) {
        busy = false;
        notifyListeners();
      }
    }
  }

  Future<void> submit({bool recoverOnly = false}) async {
    if (busy || _uid == null || repository == null || recoveryBlocked) return;
    if (pending == null &&
        (quote == null || requiresConfirmation && !acceptedChanges)) {
      return;
    }
    final uid = _uid!;
    final revision = ++_revision;
    busy = true;
    error = null;
    notifyListeners();
    try {
      if (pending == null) {
        final key = base64UrlEncode(
          List.generate(24, (_) => Random.secure().nextInt(256)),
        ).replaceAll('=', '');
        final attempt = OrderAttempt(uid: uid, key: key, quoteId: quote!.id);
        await store.write(
          attempt,
        ); // Persist BEFORE sending; retries survive restart.
        if (_disposed || revision != _revision) return;
        pending = attempt;
      }
      final order = recoverOnly
          ? await repository!.outcome(pending!)
          : await repository!.submit(pending!);
      if (_disposed || revision != _revision) return;
      if (order == null) {
        error = 'No confirmed outcome yet. Retry this same request; a new order has not been confirmed.';
        return;
      }
      confirmed = order;
      customer.cart.consume(_snapshot);
      quote = null;
      try {
        await store.clear(uid);
        if (!_disposed && revision == _revision) pending = null;
      } catch (_) {
        error = 'Your order is confirmed. Local recovery cleanup is unavailable; checking the saved request returns this same order.';
      }
    } on OrderOperationException catch (e) {
      if (!_disposed && revision == _revision) {
        error = e.message;
        if (e.definitive) {
          try {
            await store.clear(uid);
            if (_disposed || revision != _revision) return;
            pending = null;
            quote = null;
          } catch (_) {
            if (!_disposed && revision == _revision) {
              error =
                  '${e.message} Local recovery cleanup is unavailable. Retry this same request after restoring storage.';
            }
          }
        }
      }
    } catch (_) {
      if (!_disposed && revision == _revision) error = 'The outcome is uncertain. Check it or retry the same request. Your cart is kept.';
    } finally {
      if (!_disposed && revision == _revision) {
        busy = false;
        notifyListeners();
      }
    }
  }

  void continueBrowsing() {
    confirmed = null;
    notifyListeners();
    customer.browse();
  }

  @override
  void dispose() {
    _disposed = true;
    _revision++;
    auth.removeListener(_authChanged);
    super.dispose();
  }
}
