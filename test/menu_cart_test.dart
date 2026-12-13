import 'package:flutter_test/flutter_test.dart';
import 'package:smart_restaurant/features/cart/cart_controller.dart';
import 'package:smart_restaurant/features/cart/cart_item.dart';
import 'package:smart_restaurant/features/catalog/data/local_menu_repository.dart';
import 'package:smart_restaurant/features/catalog/models/menu_models.dart';

void main() {
  final catalogue = sampleCatalogue();
  late CartController cart;
  setUp(() {
    cart = CartController()..bind(uid: 'alice', catalogue: catalogue);
  });
  tearDown(() => cart.dispose());

  test(
    'sample has one restaurant, eight categories and 24 stable distinct dishes',
    () {
      expect(catalogue.categories.length, 8);
      expect(catalogue.items.length, 24);
      expect(catalogue.items.map((item) => item.id).toSet().length, 24);
      expect(
        catalogue.items.every(
          (item) => item.restaurantId == catalogue.restaurant.id,
        ),
        isTrue,
      );
      expect(
        catalogue.items.every(
          (item) => item.priceMinor > 0 && item.preparationMinutes > 0,
        ),
        isTrue,
      );
      for (final category in catalogue.categories) {
        expect(catalogue.filter(categoryId: category.id).length, 3);
      }
    },
  );

  test('menu search matches name, description and category, ignoring case and surrounding space', () {
    expect(
      catalogue.filter(query: '  CHICKEN biryani  ').single.id,
      'pakistani-biryani',
    );
    expect(catalogue.filter(query: 'saffron').single.id, 'pakistani-biryani');
    expect(catalogue.filter(query: 'Pakistani').length, 3);
    expect(catalogue.filter(query: 'not-a-dish'), isEmpty);
    expect(
      catalogue.filter(query: 'chicken', categoryId: 'pizza').single.id,
      'pizza-tikka',
    );
    expect(catalogue.filter(query: '').length, 24);
  });

  test('unavailable dishes remain visible but cannot enter the cart', () {
    expect(catalogue.filter(query: 'peach').single.available, isFalse);
    expect(
      () => cart.save(itemId: 'drink-peach', quantity: 1),
      throwsA(isA<CartValidationException>()),
    );
    expect(cart.items, isEmpty);
  });

  test('required sizes are explicit and unsupported/unavailable options are rejected', () {
    for (final size in [null, 'unknown', 'family']) {
      expect(
        () => cart.save(itemId: 'pizza-margherita', quantity: 1, sizeId: size),
        throwsA(isA<CartValidationException>()),
      );
    }
    expect(
      () => cart.save(itemId: 'drink-mint', quantity: 1, sizeId: 'single'),
      throwsA(isA<CartValidationException>()),
    );
    expect(
      () => cart.save(
        itemId: 'burger-smash',
        quantity: 1,
        sizeId: 'single',
        addOnIds: {'olives'},
      ),
      throwsA(isA<CartValidationException>()),
    );
  });

  test(
    'size, add-ons, quantity and estimated totals use integer minor units',
    () {
      cart.save(
        itemId: 'burger-smash',
        quantity: 2,
        sizeId: 'double',
        addOnIds: {'cheese', 'jalapenos'},
      );
      expect(cart.items.single.unitPriceMinor, 133000);
      expect(cart.subtotalMinor, 266000);
      expect(cart.chargesMinor, 0);
      expect(cart.totalMinor, 266000);
      expect(cart.quantity, 2);
      expect(cart.money(cart.totalMinor), 'PKR 2,660');
    },
  );

  test('money formatting preserves paisa and configurable currency', () {
    expect(formatMoney(10001), 'PKR 100.01');
    expect(formatMoney(123456789), 'PKR 1,234,567.89');
    expect(formatMoney(0), 'PKR 0');
    expect(formatMoney(999, currencyCode: 'USD'), 'USD 9.99');
  });

  test(
    'identical configurations merge independent of add-on selection order',
    () {
      cart.save(
        itemId: 'burger-smash',
        quantity: 1,
        sizeId: 'single',
        addOnIds: {'cheese', 'jalapenos'},
        notes: ' no onions ',
      );
      cart.save(
        itemId: 'burger-smash',
        quantity: 2,
        sizeId: 'single',
        addOnIds: {'jalapenos', 'cheese'},
        notes: 'no onions',
      );
      expect(cart.items.length, 1);
      expect(cart.items.single.quantity, 3);
      expect(cart.items.single.notes, 'no onions');
    },
  );

  test('different sizes, add-ons or instructions create distinct entries', () {
    cart.save(itemId: 'burger-smash', quantity: 1, sizeId: 'single');
    cart.save(itemId: 'burger-smash', quantity: 1, sizeId: 'double');
    cart.save(
      itemId: 'burger-smash',
      quantity: 1,
      sizeId: 'single',
      addOnIds: {'cheese'},
    );
    cart.save(
      itemId: 'burger-smash',
      quantity: 1,
      sizeId: 'single',
      notes: 'No onions',
    );
    expect(cart.items.length, 4);
    expect(cart.items.map((item) => item.id).toSet().length, 4);
  });

  test(
    'editing a configuration replaces its quantity rather than adding it twice',
    () {
      cart.save(itemId: 'burger-smash', quantity: 2, sizeId: 'single');
      final id = cart.items.single.id;
      cart.save(
        itemId: 'burger-smash',
        quantity: 3,
        sizeId: 'double',
        notes: 'Less sauce',
        editingId: id,
      );
      expect(cart.items.length, 1);
      expect(cart.items.single.id, id);
      expect(cart.items.single.quantity, 3);
      expect(cart.items.single.size!.id, 'double');
      expect(cart.items.single.notes, 'Less sauce');
    },
  );

  test('editing into an identical entry merges safely', () {
    cart.save(itemId: 'drink-mint', quantity: 1);
    cart.save(itemId: 'drink-mint', quantity: 2, notes: 'Less ice');
    final id = cart.items.last.id;
    cart.save(itemId: 'drink-mint', quantity: 2, editingId: id);
    expect(cart.items.length, 1);
    expect(cart.quantity, 3);
  });

  test('invalid quantities and merged overflow never mutate the cart', () {
    for (final quantity in [-1, 0, 21]) {
      expect(
        () => cart.save(itemId: 'drink-mint', quantity: quantity),
        throwsA(isA<CartValidationException>()),
      );
    }
    cart.save(itemId: 'drink-mint', quantity: 20);
    expect(
      () => cart.save(itemId: 'drink-mint', quantity: 1),
      throwsA(isA<CartValidationException>()),
    );
    expect(cart.quantity, 20);
    expect(
      () => cart.setQuantity(cart.items.single.id, -1),
      throwsA(isA<CartValidationException>()),
    );
    expect(
      () => cart.setQuantity(cart.items.single.id, 21),
      throwsA(isA<CartValidationException>()),
    );
    expect(cart.quantity, 20);
  });

  test('instructions over the limit and unknown menu IDs are rejected', () {
    expect(
      () => cart.save(itemId: 'drink-mint', quantity: 1, notes: 'x' * 241),
      throwsA(isA<CartValidationException>()),
    );
    expect(
      () => cart.save(itemId: 'other-restaurant-dish', quantity: 1),
      throwsA(isA<CartValidationException>()),
    );
  });

  test('removal and zero quantity update totals and empty state', () {
    cart.save(itemId: 'drink-mint', quantity: 2);
    cart.save(itemId: 'starter-fries', quantity: 1);
    cart.remove(cart.items.first.id);
    expect(cart.totalMinor, 35000);
    cart.setQuantity(cart.items.single.id, 0);
    expect(cart.items, isEmpty);
    expect(cart.quantity, 0);
    expect(cart.totalMinor, 0);
  });

  test('cart is isolated by user, restaurant and logout', () {
    cart.save(itemId: 'drink-mint', quantity: 1, notes: 'Private note');
    final previousUserEntry = cart.items.single.id;
    cart.bind(uid: 'alice', catalogue: catalogue);
    expect(cart.quantity, 1);
    cart.bind(uid: 'bob', catalogue: catalogue);
    expect(cart.items, isEmpty);
    cart.save(itemId: 'drink-mint', quantity: 1);
    expect(cart.items.single.id, isNot(previousUserEntry));
    expect(
      () => cart.save(
        itemId: 'drink-mint',
        quantity: 1,
        editingId: previousUserEntry,
      ),
      throwsA(isA<CartValidationException>()),
    );
    cart.bind(
      uid: 'bob',
      catalogue: MenuCatalogue(
        restaurant: const Restaurant(id: 'other', name: 'Other'),
        categories: [],
        items: [],
      ),
    );
    expect(cart.items, isEmpty);
    cart.bind(uid: 'alice', catalogue: catalogue);
    cart.save(itemId: 'drink-mint', quantity: 1);
    cart.bind(uid: null, catalogue: catalogue);
    expect(cart.items, isEmpty);
    expect(
      () => cart.save(itemId: 'drink-mint', quantity: 1),
      throwsA(isA<CartValidationException>()),
    );
  });

  test('configured charges apply only to a nonempty cart', () {
    cart.bind(
      uid: 'alice',
      catalogue: MenuCatalogue(
        restaurant: Restaurant(
          id: catalogue.restaurant.id,
          name: catalogue.restaurant.name,
          estimatedChargesMinor: 25001,
        ),
        categories: catalogue.categories,
        items: catalogue.items,
      ),
    );
    expect(cart.totalMinor, 0);
    cart.save(itemId: 'drink-mint', quantity: 1);
    expect(cart.chargesMinor, 25001);
    expect(cart.totalMinor, 55001);
    cart.remove(cart.items.single.id);
    expect(cart.chargesMinor, 0);
  });
}
