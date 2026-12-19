import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_restaurant/features/auth/models/auth_account.dart';
import 'package:smart_restaurant/features/cart/cart_controller.dart';
import 'package:smart_restaurant/features/cart/cart_item.dart';
import 'package:smart_restaurant/features/catalog/data/local_menu_repository.dart';
import 'package:smart_restaurant/features/catalog/data/menu_codec.dart';
import 'package:smart_restaurant/features/catalog/models/menu_models.dart';
import 'package:smart_restaurant/features/customer/customer_scope.dart';
import 'package:smart_restaurant/features/smart_waiter/meal_card.dart';
import 'package:smart_restaurant/features/smart_waiter/meal_request.dart';
import 'package:smart_restaurant/features/smart_waiter/meals.dart';
import 'package:smart_restaurant/features/smart_waiter/conversation.dart';
import 'package:smart_restaurant/features/smart_waiter/recommendations.dart';

import 'helpers/fake_auth_repository.dart';
import 'helpers/test_app.dart';
import 'smart_waiter_test.dart' show LiveFake;

const prompt = 'A spicy dinner with a drink under Rs. 1500';
const spicy = MealRequest(drink: 'any', spicy: true);
const response = {
  'state': 'ok',
  'intent': 'recommend',
  'meal': {'main': 'any', 'drink': 'any', 'spicy': true},
  'filters': {'budget': 1500},
};

MenuCatalogue update(
  MenuCatalogue menu,
  Map<String, Map<String, dynamic>> changes, {
  bool cache = false,
}) => MenuCatalogue(
  restaurant: menu.restaurant,
  categories: menu.categories,
  fromCache: cache,
  items: [
    for (final item in menu.items)
      if (changes.containsKey(item.id))
        itemFromMap({
          ...itemToMap(item),
          'restaurantId': menu.restaurant.id,
          ...changes[item.id]!,
        })
      else
        item,
  ],
);

void main() {
  late MenuCatalogue live;
  late WaiterConversation chat;
  late LiveFake repo;
  setUp(() {
    live = sampleCatalogue();
    chat = WaiterConversation();
    repo = LiveFake()..answer = response;
  });
  tearDown(() async {
    chat.dispose();
    await repo.updates.close();
  });
  Future<WaiterTurn> ask(String text) async {
    await chat.ask(text, repo, () => live);
    return chat.turns.last;
  }

  for (final path in ['structured', 'legacy', 'unavailable', 'limited']) {
    test(
      'real catalogue spicy dinner and drink under Rs. 1500 via $path',
      () async {
        if (path == 'legacy') {
          repo.answer = {
            'state': 'ok',
            'intent': 'recommend',
            'filters': {'term': 'spicy dinner with drink', 'budget': 1500},
          };
        } else if (path != 'structured') {
          repo.answer = {'state': path};
        }
        final turn = await ask(prompt);
        expect(repo.calls, 1);
        expect(
          turn.source,
          path == 'structured' || path == 'legacy' ? 'groq' : 'fallback',
        );
        expect(turn.localSplit, path == 'legacy');
        final options = turn.availableMeals(live);
        expect(options.length, inInclusiveRange(1, 4));
        expect(options.first.parts.map((p) => p.item.id), [
          'pasta-arrabbiata',
          'drink-mint',
        ]);
        expect(options.first.total, 125000);
        expect(options.first.chilli, isTrue);
        expect(options.first.facts, isEmpty);
        expect(
          mealAnswer(turn, options, turn.language),
          contains('Penne Arrabbiata + Mint Lemonade · PKR 1,250'),
        );
        for (final meal in options) {
          expect(meal.parts.length, 2);
          expect(meal.total, lessThanOrEqualTo(150000));
          expect(meal.parts.last.item.categoryId, 'drinks');
          expect(meal.parts.last.item.id, isNot('drink-peach'));
        }
        final second = await ask('Doosra wala dikhao');
        expect(second.availableMeals(live).single.key, options[1].key);
        expect(second.language, Language.roman);
        final other = await ask('Suggest something else');
        expect(other.picks, isNot(contains(options[1].key)));
        expect(other.picks, isNotEmpty);
        expect(other.preferences.budget, 150000);
        expect(repo.calls, 1);
      },
    );
  }

  test('a budget-first meal stays anchored through comparisons, price updates and missing options', () async {
    repo.answer = {'state': 'unavailable'};
    final turn = await ask(
      'Under Rs. 1,500 suggest a spicy dinner with a drink',
    );
    final pair = turn.availableMeals(live);
    expect(turn.preferences.budget, 150000);
    expect(pair.length, 2);
    expect(turn.hasMore, isTrue);
    expect(pair.every((p) => p.chilli), isTrue);
    live = update(live, {
      'drink-mint': {'priceMinor': 36000},
    });
    final compare = await ask('compare them');
    expect(compare.picks, turn.picks);
    expect(compare.availableMeals(live).map((m) => m.total), [131000, 130000]);
    final second = await ask('Doosra wala dikhao');
    expect(
      second.availableMeals(live).single.parts.last.item.id,
      'drink-mango',
    );
    live = update(live, {
      'drink-mango': {'available': false},
    });
    expect((await ask('Show me the second one')).picks, isEmpty);
  });

  test('structured model-only meal and nutrient limits use live facts, never assumed portions', () async {
    repo.answer = {
      'state': 'ok',
      'intent': 'recommend',
      'meal': {'main': 'burger', 'drink': 'lemonade'},
      'filters': {'budget': 1500, 'protein': 20},
    };
    final turn = await ask(
      'Pair a burger with lemonade, at least 20 g protein overall',
    );
    expect(turn.source, 'groq');
    expect(turn.mealIssue, MealIssue.metadata);
    expect(turn.picks, isEmpty);
    expect(mealAnswer(turn, [], turn.language), contains('lack the nutrition'));
    live = update(live, {
      'burger-smash': {
        'nutrition': {'protein': 20},
      },
      'drink-mint': {
        'nutrition': {'protein': 0},
      },
    });
    final verified = await ask(
      'Pair a burger with lemonade, at least 20 g protein overall',
    );
    final result = verified.availableMeals(live).single;
    expect(result.facts['protein'], 20);
    expect(result.total, 115000);
    expect(result.parts.first.size!.id, 'single');
  });

  test('refining a combo adds a side, keeps the total ceiling and does not call the provider twice', () async {
    await ask(prompt);
    final side = await ask('Add fries');
    final options = side.availableMeals(live);
    expect(options.first.parts.last.item.id, 'starter-fries');
    expect(
      options.first.parts.map((p) => p.item.categoryId),
      containsAll(['drinks', 'starters']),
    );
    expect(options.first.total, lessThanOrEqualTo(150000));
    expect(options.first.chilli, isFalse);
    final higher = await ask('Under Rs. 1,600');
    final first = higher.availableMeals(live).first;
    expect(first.parts.map((p) => p.item.id), [
      'pasta-arrabbiata',
      'drink-mint',
      'starter-fries',
    ]);
    expect(first.total, 160000);
    expect(repo.calls, 1);
  });

  test('a price change reprices the same pairing and a disabled, cached or over-budget component hides it', () async {
    final turn = await ask(prompt);
    final key = turn.picks.first;
    final changed = update(live, {
      'drink-mint': {'priceMinor': 40001},
    });
    expect(turn.availableMeals(changed).first.total, 135001);
    for (final fields in [
      {'priceMinor': 55001},
      {'available': false},
      {'archived': true},
      {'restaurantId': 'foreign'},
    ]) {
      final data = update(live, {'drink-mint': fields});
      expect(turn.availableMeals(data).map((o) => o.key), isNot(contains(key)));
    }
    expect(turn.availableMeals(update(live, {}, cache: true)), isEmpty);
  });

  test('meal nutrition totals require every base serving, preserve exclusions and distinguish absent components', () {
    MealResults plan(Preferences filters) =>
        MealPlanner(live, spicy, filters).search({}, limit: 5);
    const limit = Preferences(limits: {'calories': 650});
    expect(plan(limit).issue, MealIssue.metadata);
    expect(plan(const Preferences(avoid: 'milk')).options, isEmpty);
    live = update(live, {
      'pasta-arrabbiata': {
        'nutrition': {'calories': 500, 'protein': 12},
      },
      'drink-mint': {
        'nutrition': {'calories': 150, 'protein': 0},
      },
    });
    final combo = plan(limit).options.single;
    expect(combo.facts, {'calories': 650, 'protein': 12});
    expect(plan(const Preferences(limits: {'calories': 649})).options, isEmpty);
    live = update(live, {
      'drink-mint': {'available': false},
      'drink-mango': {'available': false},
    });
    final missing = plan(const Preferences());
    expect(missing.issue, MealIssue.unavailable);
    expect(missing.options.every((m) => m.parts.length == 1), isTrue);
  });

  test('meal fallback never drops an unrecognized dietary restriction or exceeds the budget', () async {
    repo.answer = {'state': 'unavailable'};
    expect(
      (await ask('spicy dinner with a drink under Rs. 1500 without nuts'))
          .picks,
      isEmpty,
    );
    final turn = await ask('dinner and a drink under Rs. 700');
    expect(turn.mealIssue, MealIssue.budget);
    final only = turn.availableMeals(live);
    expect(only, isNotEmpty);
    expect(only.every((m) => m.parts.length == 1 && m.total <= 70000), isTrue);
    expect(mealAnswer(turn, only, Language.english), contains('Main only'));
    final roman = await ask('Mujhe teekha khana aur drink 1500 rupay tak');
    expect(roman.availableMeals(live).first.total, 125000);
    expect(roman.language, Language.roman);
  });

  test('meal add stages valid sizes, checks merge limits, rejects stale menus and never adds a partial order', () {
    final cart = CartController()..bind(uid: 'guest', catalogue: live);
    addTearDown(cart.dispose);
    final plan = MealPlanner(
      live,
      const MealRequest(main: 'burger', drink: 'lemonade'),
      const Preferences(budget: 150000),
    );
    final meal = plan.search({}, limit: 5).options.first;
    expect(meal.parts.first.size!.id, 'single');
    cart.save(itemId: 'drink-mint', quantity: 20);
    var notifications = 0;
    cart.addListener(() => notifications++);
    expect(
      () => cart.addMeal(live, meal.parts),
      throwsA(isA<CartValidationException>()),
    );
    expect(cart.items.single.item.id, 'drink-mint');
    expect(notifications, 0);
    cart.clear();
    notifications = 0;
    cart.addMeal(live, meal.parts, budget: 150000);
    expect(notifications, 1);
    expect(cart.subtotalMinor, meal.total);
    expect(cart.items.first.size!.id, 'single');
    cart.bind(
      uid: 'guest',
      catalogue: update(live, {
        'drink-mint': {'available': false},
      }),
    );
    expect(
      () => cart.addMeal(live, meal.parts),
      throwsA(isA<CartValidationException>()),
    );
    expect(cart.quantity, 2);
  });

  for (final width in [320.0, 1280.0]) {
    testWidgets('real catalogue meal card and both cart actions at $width', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 780);
      addTearDown(tester.view.reset);
      final auth = FakeAuthRepository(
        account: const AuthAccount(uid: 'guest', isAnonymous: true),
      );
      addTearDown(auth.close);
      await tester.pumpWidget(
        testApp(
          initialize: () async {},
          repository: auth,
          menuRepository: repo,
        ),
      );
      await tester.pump();
      repo.updates.add(live);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Smart AI Waiter'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('waiter-input')),
        prompt,
      );
      await tester.tap(find.byKey(const ValueKey('waiter-send')));
      await tester.pumpAndSettle();
      final card = find.byType(MealCard);
      expect(find.text('Groq'), findsOneWidget);
      expect(find.text('Meal total · PKR 1,250'), findsOneWidget);
      final state = CustomerScope.of(tester.element(card));
      Future<void> tap(String id) async {
        final button = find.byKey(ValueKey(id));
        await Scrollable.ensureVisible(tester.element(button), alignment: 0.5);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
      }

      await tap('meal-add-drink-mint');
      expect(state.cart.subtotalMinor, 30000);
      repo.answer = {'state': 'unavailable'};
      await tester.enterText(
        find.byKey(const ValueKey('waiter-input')),
        'how much is it',
      );
      await tester.pump();
      expect(
        find.byKey(const ValueKey('waiter-send')).hitTestable(),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('waiter-send')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Mint Lemonade · PKR 300'), findsOneWidget);
      expect(state.cart.subtotalMinor, 30000);
      await tap('meal-all');
      expect(state.cart.quantity, 3);
      expect(state.cart.subtotalMinor, 155000);
      expect(
        state.cart.items.firstWhere((i) => i.item.id == 'drink-mint').quantity,
        2,
      );
      repo.updates.add(update(live, {}, cache: true));
      await tester.pumpAndSettle();
      expect(card, findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
