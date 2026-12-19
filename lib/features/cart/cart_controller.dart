import 'package:flutter/foundation.dart';

import '../catalog/models/menu_models.dart';
import 'cart_item.dart';

class CartController extends ChangeNotifier {
  void consume(List<CartItem> submitted) {
    _items.removeWhere(
      (line) => submitted.any(
        (old) =>
            old.id == line.id &&
            old.quantity == line.quantity &&
            old.sameConfiguration(line),
      ),
    );
    notifyListeners();
  }

  void clear() {
    _items.clear();
    notifyListeners();
  }

  static const maxQuantity = 20;
  static const maxNotesLength = 240;
  final List<CartItem> _items = [];
  MenuCatalogue? _catalogue;
  String? _uid;
  int _nextId = 0;
  List<CartItem> get items => List.unmodifiable(_items);
  int get quantity => _items.fold(0, (total, line) => total + line.quantity);
  int get subtotalMinor =>
      _items.fold(0, (total, line) => total + line.totalMinor);
  int get chargesMinor =>
      _items.isEmpty ? 0 : _catalogue!.restaurant.estimatedChargesMinor;
  int get totalMinor => subtotalMinor + chargesMinor;
  String get currencyCode => _catalogue?.restaurant.currencyCode ?? 'PKR';
  String money(int value) => formatMoney(value, currencyCode: currencyCode);

  void bind({required String? uid, required MenuCatalogue? catalogue}) {
    final changed =
        uid != _uid || catalogue?.restaurant.id != _catalogue?.restaurant.id;
    _uid = uid;
    _catalogue = catalogue;
    if (changed) {
      _items.clear();
      notifyListeners();
    }
  }

  CartItem? entry(String id) {
    for (final item in _items) {
      if (item.id == id) return item;
    }
    return null;
  }

  CartItem selection({
    required String itemId,
    required int quantity,
    String? sizeId,
    Set<String> addOnIds = const {},
    String notes = '',
  }) {
    if (_uid == null || _catalogue == null) {
      throw const CartValidationException(
        'Sign in or continue as a guest first.',
      );
    }
    final item = _catalogue!.item(itemId);
    if (item == null ||
        item.restaurantId != _catalogue!.restaurant.id ||
        !item.available ||
        item.archived) {
      throw const CartValidationException('This dish is not available.');
    }
    if (quantity < 1 || quantity > maxQuantity) {
      throw const CartValidationException('Choose a quantity from 1 to 20.');
    }
    if (notes.trim().length > maxNotesLength) {
      throw const CartValidationException(
        'Keep instructions within 240 characters.',
      );
    }
    if (item.priceMinor < 0 ||
        _catalogue!.restaurant.estimatedChargesMinor < 0) {
      throw const CartValidationException('This menu has an invalid price.');
    }
    final size = item.sizes.where((option) => option.id == sizeId).firstOrNull;
    if ((item.sizes.isNotEmpty && size == null) ||
        (sizeId != null && size == null)) {
      throw const CartValidationException('Choose an available size.');
    }
    final addOns = item.addOns
        .where((option) => addOnIds.contains(option.id))
        .toList();
    if (addOns.length != addOnIds.length ||
        (size != null && (!size.available || size.priceDeltaMinor < 0)) ||
        addOns.any(
          (option) => !option.available || option.priceDeltaMinor < 0,
        )) {
      throw const CartValidationException(
        'One or more selected options are unavailable.',
      );
    }
    return CartItem(
      id: '',
      item: item,
      quantity: quantity,
      size: size,
      addOns: addOns,
      notes: notes.trim(),
    );
  }

  void save({
    required String itemId,
    required int quantity,
    String? sizeId,
    Set<String> addOnIds = const {},
    String notes = '',
    String? editingId,
  }) {
    final selected = selection(
      itemId: itemId,
      quantity: quantity,
      sizeId: sizeId,
      addOnIds: addOnIds,
      notes: notes,
    );
    if (editingId != null && entry(editingId) == null) {
      throw const CartValidationException('This cart entry no longer exists.');
    }
    _merge(_items, selected, editingId);
    notifyListeners();
  }

  /// Validate every component against the same live snapshot before publishing
  /// any change. A rejected portion or merge leaves the entire cart untouched.
  void addMeal(MenuCatalogue menu, List<CartItem> portions, {int? budget}) {
    if (!identical(menu, _catalogue) ||
        menu.fromCache ||
        !menu.restaurant.orderingEnabled ||
        portions.isEmpty ||
        portions.length > 3) {
      throw const CartValidationException(
        'The menu changed. Review this meal again.',
      );
    }
    final pending = [..._items];
    var amount = 0;
    for (final portion in portions) {
      final line = selection(
        itemId: portion.item.id,
        quantity: 1,
        sizeId: portion.size?.id,
      );
      if (!identical(line.item, portion.item) ||
          line.totalMinor != portion.totalMinor ||
          !menu.categories.any(
            (c) =>
                c.id == line.item.categoryId &&
                !c.archived &&
                c.restaurantId == menu.restaurant.id,
          )) {
        throw const CartValidationException(
          'A selection changed. Review this meal again.',
        );
      }
      amount += line.totalMinor;
      _merge(pending, line, null);
    }
    if (budget != null && amount > budget) {
      throw const CartValidationException('This selection exceeds the budget.');
    }
    if (pending.length > 30 ||
        pending.fold<int>(0, (sum, line) => sum + line.quantity) > 100) {
      throw const CartValidationException(
        'Reduce the number of items in your cart first.',
      );
    }
    _items
      ..clear()
      ..addAll(pending);
    notifyListeners();
  }

  void _merge(List<CartItem> items, CartItem selected, String? editingId) {
    final matching = items
        .where(
          (line) => line.id != editingId && line.sameConfiguration(selected),
        )
        .firstOrNull;
    final combined = (matching?.quantity ?? 0) + selected.quantity;
    if (combined > maxQuantity) {
      throw const CartValidationException(
        'A cart entry can contain at most 20 portions.',
      );
    }
    items.removeWhere(
      (line) => line.id == editingId || line.id == matching?.id,
    );
    items.add(
      CartItem(
        id: matching?.id ?? editingId ?? 'line-${++_nextId}',
        item: selected.item,
        quantity: combined,
        size: selected.size,
        addOns: selected.addOns,
        notes: selected.notes,
      ),
    );
  }

  void setQuantity(String id, int quantity) {
    if (quantity == 0) {
      remove(id);
      return;
    }
    final line = entry(id);
    if (line == null) {
      throw const CartValidationException('This cart entry no longer exists.');
    }
    selection(
      itemId: line.item.id,
      quantity: quantity,
      sizeId: line.size?.id,
      addOnIds: line.addOns.map((option) => option.id).toSet(),
      notes: line.notes,
    );
    _items[_items.indexOf(line)] = line.withQuantity(quantity);
    notifyListeners();
  }

  void remove(String id) {
    _items.removeWhere((item) => item.id == id);
    notifyListeners();
  }
}
