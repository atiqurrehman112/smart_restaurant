import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_restaurant/features/auth/models/auth_account.dart';
import 'package:smart_restaurant/features/catalog/data/menu_codec.dart';
import 'package:smart_restaurant/features/catalog/data/menu_repository.dart';
import 'package:smart_restaurant/features/catalog/models/menu_models.dart';
import 'package:smart_restaurant/features/catalog/screens/menu_item_editor.dart';
import 'package:smart_restaurant/features/customer/customer_scope.dart';
import 'package:smart_restaurant/features/smart_waiter/dish_pick.dart';
import 'package:smart_restaurant/features/smart_waiter/recommendations.dart';

import 'helpers/fake_auth_repository.dart';
import 'helpers/test_app.dart';

const dish = MenuItem(
  id: 'meal',
  restaurantId: 'r',
  categoryId: 'c',
  name: 'Grilled chicken',
  description: 'Grilled',
  priceMinor: 42000,
  imageAsset: 'assets/images/food/grill.jpg',
  preparationMinutes: 8,
  nutrition: Nutrition(
    values: {
      'protein': 22.5,
      'weight': 155,
      'calories': 410,
      'fat': 9,
      'carbs': 28,
    },
    ingredients: 'Chicken, milk',
    allergens: 'Milk',
  ),
);
const category = MenuCategory(id: 'c', restaurantId: 'r', name: 'Grills');
MenuItem change(Map<String, dynamic> fields) =>
    itemFromMap({...itemToMap(dish), 'restaurantId': 'r', ...fields});
MenuCatalogue menu({List<MenuItem> items = const [dish], bool cache = false}) =>
    MenuCatalogue(
      restaurant: const Restaurant(id: 'r', name: 'Test'),
      categories: const [category],
      items: items,
      fromCache: cache,
    );

class LiveFake implements LiveMenuRepository, WaiterMenu {
  final updates = StreamController<MenuCatalogue>();
  String state = 'ok';
  String? sent;
  @override
  Stream<MenuCatalogue> watch() => updates.stream;
  @override
  Future<MenuCatalogue> load() async => menu();
  @override
  Future<Map<String, dynamic>> interpret(String message) async {
    sent = message;
    return {
      'state': state,
      'filters': {'budget': 900, 'protein': 20, 'term': 'chicken'},
    };
  }
}

void main() {
  test('basic fallback understands localized digits but refuses complex restrictions', () {
    for (final message in [
      '۹۰۰ روپے تک چکن',
      'chicken 900 rupay',
      'chicken under PKR 900',
    ]) {
      expect(localRequest(message), {'term': 'chicken', 'budget': '900'});
    }
    expect(localRequest('زیادہ پروٹین'), {'sort': 'protein'});
    expect(localRequest('kam calories'), {'sort': 'calories'});
    expect(localRequest('pizza without nuts'), isNull);
    expect(localRequest('900 grams'), isNull);
    expect(westernDigits('١٢٫٥'), '12.5');
    expect(const Preferences(avoid: 'peanut، milk').matches(menu()), isEmpty);
  });
  test('nutrition sorting and filtering never substitute missing values', () {
    final next = change({
      'id': 'second',
      'nutrition': {'protein': 23, 'weight': 120, 'calories': 420},
    });
    final unknown = change({'id': 'unknown', 'nutrition': {}});
    final data = menu(items: [unknown, next, dish]);
    expect(const Preferences(sort: 'protein').matches(data), [next, dish]);
    expect(const Preferences(sort: 'weight').matches(data), [dish, next]);
    expect(const Preferences(sort: 'calories').matches(data), [dish, next]);
    expect(
      const Preferences(limits: {'weight': 145, 'protein': 23}).matches(data),
      isEmpty,
    );
  });
  testWidgets(
    'home to waiter to cart uses the live price and requires an available size',
    (tester) async {
      final repo = LiveFake();
      final auth = FakeAuthRepository(
        account: const AuthAccount(uid: 'guest', isAnonymous: true),
      );
      addTearDown(auth.close);
      addTearDown(repo.updates.close);
      await tester.pumpWidget(
        testApp(
          initialize: () async {},
          repository: auth,
          menuRepository: repo,
        ),
      );
      await tester.pump();
      MenuCatalogue withSize(int price) => menu(
        items: [
          change({
            'priceMinor': price,
            'options': [
              for (final name in ['Regular', 'Large'])
                {
                  'id': name,
                  'kind': 'size',
                  'name': name,
                  'priceDeltaMinor': 1000,
                  'available': name == 'Large',
                },
            ],
          }),
        ],
      );
      repo.updates.add(withSize(42000));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Smart AI Waiter'));
      await tester.pumpAndSettle();
      await tester.drag(
        find.byKey(const ValueKey('waiter-results')),
        const Offset(0, -560),
      );
      await tester.pumpAndSettle();
      final add = find.text('Add to Cart');
      final button = find.ancestor(
        of: add,
        matching: find.bySubtype<FilledButton>(),
      );
      expect(tester.widget<FilledButton>(button).onPressed, isNull);
      expect(find.textContaining('Regular ·'), findsNothing);
      final choice = find.textContaining('Large ·');
      await tester.ensureVisible(choice);
      await tester.pumpAndSettle();
      await tester.tap(choice);
      await tester.pumpAndSettle();
      repo.updates.add(withSize(44000));
      await tester.pumpAndSettle();
      await Scrollable.ensureVisible(tester.element(add), alignment: .5);
      await tester.pumpAndSettle();
      await tester.tap(add);
      await tester.pumpAndSettle();
      final state = CustomerScope.of(tester.element(find.byType(DishPick)));
      expect(state.cart.subtotalMinor, 45000);
      expect(state.cart.items.single.size?.id, 'Large');
      await tester.tap(find.byKey(const ValueKey('waiter-cart')));
      await tester.pumpAndSettle();
      expect(state.tab.name, 'cart');
      expect(find.text(dish.name), findsWidgets);
    },
  );
  test('old records have unknown nutrition, explicit zero and decimals survive round trips', () {
    final old = itemToMap(dish)..remove('nutrition');
    final item = itemFromMap({...old, 'restaurantId': 'r'});
    expect(item.nutrition.values, isEmpty);
    expect(itemToMap(item), isNot(contains('nutrition')));
    expect(
      change({
        'nutrition': {'protein': 0},
      }).nutrition.values['protein'],
      0,
    );
    expect(change({}).nutrition.toMap(), dish.nutrition.toMap());
  });
  test('live matching excludes offline, archived, unavailable, cross-restaurant and unknowns', () {
    const filter = Preferences(
      term: 'chicken',
      limits: {
        'protein': 20,
        'weight': 150,
        'calories': 420,
        'fat': 9,
        'carbs': 28,
      },
      budget: 42000,
    );
    expect(filter.matches(menu()), [dish]);
    for (final override in [
      {'available': false},
      {'archived': true},
      {'restaurantId': 'x'},
      {'priceMinor': 42001},
      {'nutrition': {}},
      {'categoryId': 'absent'},
    ]) {
      expect(filter.matches(menu(items: [change(override)])), isEmpty);
    }
    expect(filter.matches(menu(cache: true)), isEmpty);
    expect(const Preferences(avoid: 'milk').matches(menu()), isEmpty);
    expect(
      const Preferences(avoid: 'nut').matches(
        menu(
          items: [
            change({'nutrition': {}}),
          ],
        ),
      ),
      isEmpty,
    );
  });
  test('minimum available size price governs eligibility', () {
    final item = change({
      'options': [
        for (final i in [0, 1])
          {
            'id': 'size$i',
            'kind': 'size',
            'name': 'size$i',
            'priceDeltaMinor': 100 * i,
            'available': i == 1,
          },
      ],
    });
    expect(
      const Preferences(budget: 42000).matches(menu(items: [item])),
      isEmpty,
    );
    expect(const Preferences(budget: 42100).sizes(item).single.id, 'size1');
  });
  testWidgets(
    'admin nutrition fields display supplied values and validate negative weight',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: MenuItemEditor(
            restaurantId: 'r',
            categories: [category],
            item: dish,
          ),
        ),
      );
      await tester.ensureVisible(find.text('Nutrition & allergens'));
      await tester.tap(find.text('Nutrition & allergens'));
      await tester.pumpAndSettle();
      expect(find.text('22.5'), findsOneWidget);
      expect(find.text('Milk'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Serving weight (g)'),
        '-2',
      );
      expect(tester.state<FormState>(find.byType(Form)).validate(), isFalse);
    },
  );
  for (final width in [320.0, 375.0, 390.0, 768.0, 1440.0]) {
    testWidgets(
      'AI waiter at $width uses live cards, exact quantities, language and quota fallback',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 800);
        addTearDown(tester.view.reset);
        final repo = LiveFake();
        final auth = FakeAuthRepository(
          account: const AuthAccount(uid: 'guest', isAnonymous: true),
        );
        addTearDown(auth.close);
        addTearDown(repo.updates.close);
        await tester.pumpWidget(
          testApp(
            initialize: () async {},
            repository: auth,
            menuRepository: repo,
            initialRoute: '/smart-waiter',
          ),
        );
        await tester.pump();
        repo.updates.add(menu());
        await tester.pumpAndSettle();
        Future<void> click(Finder f, {bool top = false}) async {
          if (f.evaluate().isEmpty) {
            await tester.scrollUntilVisible(
              f,
              top ? -220 : 220,
              scrollable: find
                  .descendant(
                    of: find.byKey(const ValueKey('waiter-results')),
                    matching: find.byType(Scrollable),
                  )
                  .first,
            );
          }
          await Scrollable.ensureVisible(tester.element(f), alignment: 0.5);
          await tester.pumpAndSettle();
          expect(f.hitTestable(), findsOneWidget);
          await tester.tap(f);
          await tester.pumpAndSettle();
        }

        await click(find.text('اردو'));
        expect(find.text('سمارٹ ویٹر'), findsOneWidget);
        await click(find.text('Roman Urdu'));
        await tester.enterText(
          find.byType(TextField).first,
          'chicken 900 rupay',
        );
        await click(find.text('Mashwara lein'));
        expect(repo.sent, 'chicken 900 rupay');
        await click(find.text('English'), top: true);
        expect(find.textContaining('Check the filters'), findsOneWidget);
        repo.state = 'limited';
        await tester.enterText(find.byType(TextField).first, 'under 850');
        await click(find.text('Ask for suggestions'));
        expect(find.textContaining('AI limit reached'), findsOneWidget);
        expect(find.textContaining('850'), findsWidgets);
        await click(find.byTooltip('Increase quantity'));
        final state = CustomerScope.of(tester.element(find.byType(DishPick)));
        await click(find.text('Add to Cart'));
        expect(state.cart.quantity, 2);
        repo.updates.add(
          menu(
            items: [
              change({'available': false}),
            ],
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(DishPick), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
