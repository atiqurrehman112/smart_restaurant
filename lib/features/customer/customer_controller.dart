import 'dart:async';

import 'package:flutter/foundation.dart';

import '../auth/auth_controller.dart';
import '../auth/models/auth_account.dart';
import '../cart/cart_controller.dart';
import '../catalog/data/menu_repository.dart';
import '../catalog/models/menu_models.dart';

import '../smart_waiter/conversation.dart';

enum CustomerTab { home, menu, scan, cart, profile }

class CustomerController extends ChangeNotifier {
  CustomerController(this.auth, this.repository) {
    auth.addListener(_sessionChanged);
    cart.addListener(_cartChanged);
    _sessionChanged();
  }
  final AuthController auth;
  final MenuRepository repository;
  final chat = WaiterConversation();
  final cart = CartController();
  MenuCatalogue? catalogue;
  bool loading = false;
  bool failed = false;
  CustomerTab tab = CustomerTab.home;
  String query = '';
  String? categoryId;
  bool _disposed = false;
  String? _owner;
  int _generation = 0;
  StreamSubscription<MenuCatalogue>? _menuSubscription;
  bool get offline => catalogue?.fromCache ?? false;

  List<MenuItem> get filtered =>
      catalogue?.filter(query: query, categoryId: categoryId) ?? [];
  void _cartChanged() {
    if (!_disposed) notifyListeners();
  }

  void _sessionChanged() {
    final account = auth.account;
    final uid = account?.role == AppRole.customer && account!.hasAccess
        ? account.uid
        : null;
    if (uid != _owner) {
      chat.clear(resetLanguage: true);
      if (repository is LiveMenuRepository) {
        _generation++;
        _menuSubscription?.cancel();
        _menuSubscription = null;
        catalogue = null;
        loading = false;
        failed = false;
      }
      tab = CustomerTab.home;
      query = '';
      categoryId = null;
      _owner = uid;
    }
    cart.bind(uid: uid, catalogue: catalogue);
    if (uid != null && catalogue == null && !loading && !failed) load();
  }

  Future<void> load() async {
    if (loading || _disposed) return;
    loading = true;
    failed = false;
    notifyListeners();
    if (repository is LiveMenuRepository) {
      final generation = ++_generation;
      await _menuSubscription?.cancel();
      // Logout or another sign-in may complete while listener teardown waits.
      if (_disposed || _owner == null || generation != _generation) return;
      _menuSubscription = (repository as LiveMenuRepository).watch().listen(
        (result) {
          if (_disposed || generation != _generation) return;
          if (catalogue != null &&
              catalogue!.restaurant.id != result.restaurant.id) {
            chat.clear(resetLanguage: true);
          }
          catalogue = result;
          if (categoryId != null &&
              !result.categories.any((c) => c.id == categoryId)) {
            categoryId = null;
          }
          loading = false;
          failed = false;
          cart.bind(uid: _owner, catalogue: result);
          notifyListeners();
        },
        onError: (Object error) {
          if (_disposed || generation != _generation) return;
          loading = false;
          failed = true;
          notifyListeners();
        },
      );
      return;
    }
    try {
      final result = await repository.load();
      if (_disposed) return;
      catalogue = result;
      cart.bind(uid: _owner, catalogue: result);
    } catch (_) {
      if (!_disposed) failed = true;
    }
    if (_disposed) return;
    loading = false;
    notifyListeners();
  }

  void selectTab(CustomerTab value) {
    if (tab == value) return;
    tab = value;
    notifyListeners();
  }

  void search(String value) {
    if (query == value) return;
    query = value;
    notifyListeners();
  }

  void filterCategory(String? value) {
    categoryId = value;
    notifyListeners();
  }

  void browse({String? category}) {
    tab = CustomerTab.menu;
    query = '';
    categoryId = category;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _menuSubscription?.cancel();
    auth.removeListener(_sessionChanged);
    cart.removeListener(_cartChanged);
    chat.dispose();
    cart.dispose();
    super.dispose();
  }
}
