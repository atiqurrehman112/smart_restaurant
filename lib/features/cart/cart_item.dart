import '../catalog/models/menu_models.dart';

class CartItem {
  CartItem({
    required this.id,
    required this.item,
    required this.quantity,
    this.size,
    List<MenuOption> addOns = const [],
    this.notes = '',
  }) : addOns = List.unmodifiable(addOns);
  final String id;
  final MenuItem item;
  final int quantity;
  final MenuOption? size;
  final List<MenuOption> addOns;
  final String notes;
  int get unitPriceMinor =>
      item.priceMinor +
      (size?.priceDeltaMinor ?? 0) +
      addOns.fold(0, (total, option) => total + option.priceDeltaMinor);
  int get totalMinor => unitPriceMinor * quantity;
  String get optionDescription => [
    if (size != null) size!.name,
    ...addOns.map((option) => option.name),
  ].join(' · ');
  CartItem withQuantity(int value) => CartItem(
    id: id,
    item: item,
    quantity: value,
    size: size,
    addOns: addOns,
    notes: notes,
  );
  bool sameConfiguration(CartItem other) =>
      item.id == other.item.id &&
      size?.id == other.size?.id &&
      notes == other.notes &&
      addOns.length == other.addOns.length &&
      addOns.every(
        (option) => other.addOns.any((other) => other.id == option.id),
      );
}

class CartValidationException implements Exception {
  const CartValidationException(this.message);
  final String message;
}
