import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_restaurant/core/services/backend.dart';
import 'package:smart_restaurant/features/auth/models/auth_account.dart';
import 'package:smart_restaurant/features/catalog/data/menu_codec.dart';
import 'package:smart_restaurant/features/catalog/data/menu_repository.dart';
import 'package:smart_restaurant/features/catalog/models/menu_models.dart';
import 'package:smart_restaurant/features/catalog/screens/menu_item_editor.dart';
import 'package:smart_restaurant/features/customer/customer_scope.dart';
import 'package:smart_restaurant/features/smart_waiter/dish_pick.dart';
import 'package:smart_restaurant/features/smart_waiter/conversation.dart';
import 'package:smart_restaurant/features/smart_waiter/chat_messages.dart';
import 'package:smart_restaurant/features/smart_waiter/local_dialogue.dart';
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
  final updates = StreamController<MenuCatalogue>.broadcast();
  String state = 'ok';
  String? sent;
  int calls = 0;
  BackendFailure? failure;
  List<Map<String, String>> history = [];
  Map<String, dynamic>? lastFocus;
  Map<String, dynamic>? answer;
  Completer<Map<String, dynamic>>? waiting;
  String? languageCode;
  @override
  Stream<MenuCatalogue> watch() => updates.stream;
  @override
  Future<MenuCatalogue> load() async => menu();
  @override
  Future<Map<String, dynamic>> interpret(
    String message, {
    required String language,
    required List<Map<String, String>> turns,
    Map<String, dynamic>? focus,
  }) async {
    lastFocus = focus;
    history = turns;
    languageCode = language;
    sent = message;
    calls++;
    if (failure != null) throw failure!;
    if (waiting != null) return waiting!.future;
    if (answer != null) return answer!;
    return {
      'state': state,
      'intent': 'recommend',
      'filters': {'budget': 900, 'protein': 20, 'term': 'chicken'},
    };
  }
}

void main() {
  MenuCatalogue longMenu() => menu(
    items: [
      for (var i = 1; i <= 22; i++)
        change({
          'id': 'dish$i',
          'name': 'Chicken ${i.toString().padLeft(2, "0")}',
          'priceMinor': 40000 + i * 1000,
          'nutrition': {},
        }),
      change({'id': 'premium', 'priceMinor': 100001, 'popular': true}),
      change({'id': 'sold', 'available': false, 'popular': true}),
    ],
  );

  testWidgets(
    'reported conversation selects the second of 22, rejects it and discovers a fresh four',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(375, 760);
      addTearDown(tester.view.reset);
      final repo = LiveFake();
      final auth = FakeAuthRepository(
        account: const AuthAccount(uid: 'first', isAnonymous: true),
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
      repo.updates.add(longMenu());
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Smart AI Waiter'));
      await tester.pumpAndSettle();
      final input = find.byKey(const ValueKey('waiter-input'));
      final chat = CustomerScope.of(tester.element(input)).chat;
      Future<void> say(String text) async {
        await tester.enterText(input, text);
        await tester.tap(find.byKey(const ValueKey('waiter-send')));
        await tester.pumpAndSettle();
      }

      String card() => tester.widget<DishPick>(find.byType(DishPick)).item.id;
      await say('Under Rs. 1000');
      expect(chat.preferences.budget, 100000);
      expect(find.textContaining('Within PKR 1,000'), findsOneWidget);
      expect(find.text('1 / 4'), findsOneWidget);
      expect(find.text('1 / 22'), findsNothing);
      expect(card(), 'dish1');
      await say('Doosra wala dikhao');
      expect(find.textContaining('Yeh raha option number 2.'), findsOneWidget);
      expect(find.textContaining('Chicken 02 · PKR 420'), findsOneWidget);
      expect(
        find.textContaining('Ghizai maloomat maujood nahi'),
        findsOneWidget,
      );
      expect(card(), 'dish2');
      await say('Suggest something else');
      expect(
        find.textContaining('How about Chicken 03 · PKR 430?'),
        findsOneWidget,
      );
      expect(card(), 'dish3');
      expect(chat.turns.last.picks, ['dish3', 'dish4', 'dish5', 'dish6']);
      final more = find.text('Discover more');
      await Scrollable.ensureVisible(tester.element(more));
      await tester.pumpAndSettle();
      await tester.tap(more);
      await tester.pumpAndSettle();
      expect(card(), 'dish7');
      expect(chat.turns.last.picks, ['dish7', 'dish8', 'dish9', 'dish10']);
      await say('Kuch aur suggest karo');
      expect(find.textContaining('Kya aap Chicken 08'), findsOneWidget);
      expect(card(), 'dish8');
      expect(repo.calls, 0);
      expect(chat.turns.every((t) => t.source == 'local'), isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  test('context survives reordering, missing ordinals fail closed, discovery ends without cycling', () async {
    final chat = WaiterConversation();
    final repo = LiveFake();
    addTearDown(chat.dispose);
    addTearDown(repo.updates.close);
    var data = longMenu();
    Future<WaiterTurn> say(String message) async {
      await chat.ask(message, repo, () => data);
      return chat.turns.last;
    }

    final original = await say('Under Rs. 1,000');
    final reordered = change({'id': 'new', 'name': 'AAA', 'popular': true});
    data = menu(items: [reordered, ...data.items]);
    expect((await say('Doosra wala dikhao')).picks, ['dish2']);
    expect((await say('Show me the fourth one')).picks, ['dish4']);
    data = menu(items: data.items.where((d) => d.id != 'dish2').toList());
    final missing = await say('Dusra wala dikhao');
    expect(missing.picks, isEmpty);
    expect(
      answer(missing, [], missing.language, true),
      contains('verify nahi'),
    );
    expect(original.available(data).map((d) => d.id), [
      'dish1',
      'dish3',
      'dish4',
    ]);
    chat.clear();
    data = longMenu();
    var batch = await say('Under Rs.1000');
    final seen = <String>{};
    while (true) {
      expect(batch.picks.length, inInclusiveRange(1, 4));
      for (final id in batch.picks) {
        expect(seen.add(id), isTrue);
      }
      if (!batch.hasMore) break;
      batch = await say('Discover more');
    }
    expect(seen.length, 22);
    expect((await say('Discover more')).picks, isEmpty);
    expect(repo.calls, 0);
  });

  test('manual carousel browsing and model alternatives do not reintroduce dismissed dishes', () async {
    final chat = WaiterConversation();
    final repo = LiveFake();
    addTearDown(chat.dispose);
    addTearDown(repo.updates.close);
    final data = longMenu();
    await chat.ask('Under Rs. 1000', repo, () => data);
    chat.turns.last.selected = 1;
    chat.turns.last.selected = 0;
    repo.answer = {
      'state': 'ok',
      'intent': 'alternative',
      'filters': {'term': 'chicken'},
    };
    await chat.ask('Koi different chicken dish hai?', repo, () => data);
    final turn = chat.turns.last;
    expect(turn.source, 'groq');
    expect(turn.picks, ['dish3', 'dish4', 'dish5', 'dish6']);
    expect(turn.preferences.budget, 100000);
    expect(
      answer(turn, turn.available(data), turn.language, true),
      contains('Kya aap Chicken 03'),
    );
    repo.answer = {'state': 'ok', 'intent': 'clarify'};
    await chat.ask('chicken', repo, () => data);
    expect(chat.turns.last.source, 'fallback');
    expect(chat.turns.last.picks.first, 'dish3');
    expect(repo.history.single['intent'], 'alternative');
  });

  for (final provider in [true, false]) {
    test(
      'budget and ordinal follow-ups preserve ${provider ? "provider" : "fallback"} preferences',
      () async {
        final chat = WaiterConversation();
        final repo = LiveFake()
          ..answer = provider
              ? {
                  'state': 'ok',
                  'intent': 'recommend',
                  'filters': {'term': 'chicken'},
                }
              : {'state': 'unavailable'};
        addTearDown(chat.dispose);
        addTearDown(repo.updates.close);
        final data = longMenu();
        Future<WaiterTurn> say(String message) async {
          await chat.ask(message, repo, () => data);
          return chat.turns.last;
        }

        final intro = await say(
          provider ? 'Mujhe grilled chicken pasand hai' : 'murghi',
        );
        expect(intro.source, provider ? 'groq' : 'fallback');
        expect(intro.preferences.term, 'chicken');
        expect(repo.languageCode, 'roman');
        expect(
          answer(intro, intro.available(data), intro.language, true),
          contains('Meri tajweez'),
        );
        expect((await say('Under Rs. 1000')).preferences.budget, 100000);
        expect((await say('Doosra wala dikhao')).picks, ['dish2']);
        final other = await say('Suggest something else');
        expect(other.preferences.term, 'chicken');
        expect(other.preferences.budget, 100000);
        expect(other.picks.first, 'dish3');
        expect((await say('Suggest something else')).picks.first, 'dish4');
        expect((await say('Under Rs. 430')).picks, isEmpty);
        expect(repo.calls, 1);
        chat.clear();
        expect((await say('Under Rs. 430')).picks, ['dish1', 'dish2', 'dish3']);
      },
    );
  }
  test(
    'PKR amounts, ordinals and languages are recognized as whole phrases',
    () {
      for (final amount in [
        'Under Rs. 1000',
        'Rs.1,000',
        'PKR1000',
        '1000 rs.',
        '۱٬۰۰۰ روپے تک',
        '1000 rupay tak',
        'mera budget 1000 hai',
      ]) {
        expect(localRequest(normalized(amount)), {
          'budget': '1000',
        }, reason: amount);
      }
      expect(localRequest('chicken under rs. 1,000.50'), {
        'term': 'chicken',
        'budget': '1000.50',
      });
      for (final bad in [
        '1,00',
        'Rs. 10.123',
        'under Rs. 900 no nuts',
        '900 kcal',
        '1,000 grams',
        '-10',
      ]) {
        expect(localRequest(bad), isNull, reason: bad);
      }
      expect(localPosition('doosra wala dikhao no dairy'), isNull);
      expect(replyLanguage('کچھ اور دکھائیں', Language.english), Language.urdu);
      expect(
        replyLanguage('isme kitni calories hain', Language.english),
        Language.roman,
      );
      expect(replyLanguage('pizza', Language.roman), Language.roman);
    },
  );
  test('Roman Urdu greeting, identity, popular picks and follow-ups need no API calls', () async {
    final chat = WaiterConversation()..language = Language.roman;
    final repo = LiveFake();
    addTearDown(chat.dispose);
    addTearDown(repo.updates.close);
    final data = menu(
      items: [
        dish,
        change({'id': 'two', 'name': 'Roast chicken', 'nutrition': {}}),
      ],
    );
    Future<String> say(String text, {bool live = true}) async {
      await chat.ask(text, repo, () => live ? data : null);
      final turn = chat.turns.last;
      return answer(turn, turn.available(data), chat.language, live);
    }

    expect(await say('Assalam o alaikum!'), contains('Wa alaikum assalam'));
    expect(
      await say('Ap ka nam kia hy?', live: false),
      contains('Smart Restaurant'),
    );
    expect(await say('Kuch acha suggest karo'), contains('Grilled chicken'));
    expect(await say('Haan'), contains('Roast chicken'));
    expect(await say('Doosra wala'), contains('Ghizai maloomat maujood nahi'));
    expect(chat.turns.last.picks, ['two']);
    expect(await say('Shukriya'), contains('Khush'));
    chat.language = Language.english;
    expect(await say('Who are you?'), contains('AI waiter'));
    expect(await say('What do you recommend?'), contains('PKR 420'));
    expect(await say('Something else'), contains('Roast chicken'));
    expect(repo.calls, 0);
  });

  test('soft nutrition ranking offers unranked live choices, strict filters stay mandatory', () async {
    final chat = WaiterConversation();
    final repo = LiveFake();
    addTearDown(chat.dispose);
    addTearDown(repo.updates.close);
    final data = menu(
      items: [
        change({'nutrition': {}}),
        change({'id': 'tooCostly', 'priceMinor': 71000, 'nutrition': {}}),
        change({'id': 'gone', 'available': false}),
      ],
    );
    Future<String> say(String text, Map<String, dynamic> filters) async {
      repo.answer = {'state': 'ok', 'intent': 'recommend', 'filters': filters};
      await chat.ask(text, repo, () => data);
      final turn = chat.turns.last;
      return answer(turn, turn.available(data), chat.language, true);
    }

    final result = await say('Something light under 500', {
      'sort': 'calories',
      'budget': 500,
      'term': 'food',
    });
    expect(result, contains('No published values for calories'));
    expect(result, contains('PKR 420'));
    expect(result, isNot(contains('kcal')));
    expect(chat.turns.last.picks, ['meal']);
    expect(
      await say('At least 15g protein', {'protein': 15}),
      contains('can’t confirm'),
    );
    expect(chat.turns.last.picks, isEmpty);
    await chat.ask('suggest something', repo, () => data);
    expect(chat.turns.last.picks, isEmpty);
    chat.clear();
    await say('Without eggs', {'sort': 'protein', 'avoid': 'eggs'});
    expect(chat.turns.last.picks, isEmpty);
  });

  test(
    'app and Groq cooldowns are distinct, local recommendations do not retry',
    () async {
      final chat = WaiterConversation();
      final repo = LiveFake();
      addTearDown(chat.dispose);
      addTearDown(repo.updates.close);
      final data = menu();
      Future<String> say(String text) async {
        await chat.ask(text, repo, () => data);
        final turn = chat.turns.last;
        return answer(turn, turn.available(data), chat.language, true);
      }

      repo.failure = const BackendFailure('resource-exhausted', null, {
        'reason': 'user-minute',
        'retryAfterSeconds': 35,
      });
      final result = await say('chicken');
      expect(result, contains('Smart Restaurant chat limit'));
      expect(result, contains('35 seconds'));
      expect(result, isNot(contains('Groq')));
      chat.clear();
      expect(await say('under 500'), contains('Grilled chicken'));
      expect(repo.calls, 1);
      chat.clear(resetLanguage: true);
      repo.failure = null;
      repo.answer = {
        'state': 'limited',
        'source': 'groq',
        'retryAfterSeconds': 12,
      };
      expect(await say('kuch sasta'), contains('lowest price'));
      expect(repo.calls, 1);
      expect(await say('Any chicken dishes?'), contains('Groq limit'));
      expect(await say('murghi 500 rupay tak'), contains('Grilled chicken'));
      expect(
        await say('chicken with no nuts'),
        isNot(contains('Grilled chicken')),
      );
      expect(repo.calls, 2);
    },
  );

  test('follow-ups keep exclusions, use stable IDs and compare only published data', () async {
    final chat = WaiterConversation();
    addTearDown(chat.dispose);
    final repo = LiveFake();
    addTearDown(repo.updates.close);
    final second = change({
      'id': 'two',
      'name': 'Roast chicken',
      'priceMinor': 51000,
      'nutrition': {'ingredients': 'Chicken', 'allergens': 'Milk'},
    });
    var live = menu(items: [dish, second]);
    Future<void> ask(String question, Map<String, dynamic> reply) {
      repo.answer = {'state': 'ok', ...reply};
      return chat.ask(question, repo, () => live);
    }

    await ask('Chicken below 600, no nuts', {
      'intent': 'recommend',
      'filters': {'term': 'chicken', 'budget': 600, 'avoid': 'nuts'},
    });
    expect(chat.turns.last.picks, ['meal', 'two']);
    await ask('Yes', {'intent': 'clarify'});
    final comparison = chat.turns.last;
    expect(comparison.intent, 'compare');
    final text = answer(
      comparison,
      comparison.available(live),
      Language.english,
      true,
    );
    expect(text, contains('PKR 510'));
    expect(text, contains('Protein 22.5 g'));
    expect(text, contains('Nutrition not provided'));
    await ask('The second one?', {'intent': 'details', 'position': 2});
    expect(chat.turns.last.picks, ['two']);
    live = menu();
    expect(chat.turns.last.available(live), isEmpty);
    await ask('Drop my budget', {
      'intent': 'recommend',
      'remove': ['budget'],
    });
    expect(chat.preferences.budget, isNull);
    expect(chat.preferences.avoid, 'nuts');
    await ask('Which one has the most protein?', {
      'intent': 'recommend',
      'filters': {'sort': 'protein'},
    });
    expect(repo.history.length, 2);
    expect(repo.history.first['message'], 'Chicken below 600, no nuts');
    expect(repo.history.toString(), isNot(contains('Roast chicken')));
    chat.clear();
    expect(chat.preferences.avoid, isEmpty);
    expect(chat.turns, isEmpty);
  });

  testWidgets(
    'floating chat minimizes during a request, resumes, resets and isolates new users',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1280, 840);
      addTearDown(tester.view.reset);
      final repo = LiveFake();
      final auth = FakeAuthRepository(
        account: const AuthAccount(uid: 'first', isAnonymous: true),
      );
      addTearDown(repo.updates.close);
      addTearDown(auth.close);
      await tester.pumpWidget(
        testApp(
          initialize: () async {},
          repository: auth,
          menuRepository: repo,
        ),
      );
      await tester.pump();
      repo.updates.add(menu());
      await tester.pumpAndSettle();
      final button = find.byTooltip('Smart AI Waiter');
      final input = find.byKey(const ValueKey('waiter-input'));
      final send = find.byKey(const ValueKey('waiter-send'));
      final panel = find.byKey(const ValueKey('waiter-panel'));
      Future<void> tap(Finder target) async {
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      await tap(button);
      expect(tester.getSize(panel).width, 440);
      expect(tester.getBottomRight(panel).dx, 1260);
      expect(find.byType(DishPick), findsNothing);
      final chat = CustomerScope.of(tester.element(input)).chat;
      repo.waiting = Completer();
      await tester.enterText(input, 'something nice');
      await tester.tap(send);
      await tester.pump();
      expect(find.text('Thinking…'), findsOneWidget);
      expect(tester.widget<IconButton>(send).onPressed, isNull);
      await tap(find.byTooltip('Minimize'));
      repo.waiting!.complete({
        'state': 'ok',
        'intent': 'clarify',
        'question': 'Would you like spicy chicken?',
      });
      await tester.pumpAndSettle();
      await tap(button);
      expect(find.text('Would you like spicy chicken?'), findsOneWidget);
      await tap(find.byTooltip('Preferences'));
      expect(find.text('Your filters'), findsOneWidget);
      await tap(find.text('Back to chat'));
      await tap(find.byTooltip('New conversation'));
      expect(find.text('something nice'), findsNothing);
      repo.waiting = Completer();
      await tester.enterText(input, 'private preference');
      await tester.tap(send);
      await tester.pump();
      await tap(find.byTooltip('Close and clear chat'));
      repo.waiting!.complete({'state': 'ok', 'intent': 'recommend'});
      await tester.pumpAndSettle();
      expect(chat.turns, isEmpty);
      await tap(button);
      repo.waiting = null;
      await tester.enterText(input, 'chicken');
      await tap(send);
      expect(chat.turns, isNotEmpty);
      await tester.enterText(input, 'draft for the first restaurant');
      repo.updates.add(
        MenuCatalogue(
          restaurant: const Restaurant(id: 'second', name: 'Other'),
          categories: const [],
          items: const [],
        ),
      );
      await tester.pumpAndSettle();
      expect(chat.turns, isEmpty);
      expect(tester.widget<TextField>(input).controller!.text, isEmpty);
      repo.updates.add(menu());
      await tester.pumpAndSettle();
      await tester.enterText(input, 'chicken');
      await tap(send);
      expect(chat.turns, isNotEmpty);
      auth.emit(const AuthAccount(uid: 'second', isAnonymous: true));
      await tester.pump();
      repo.updates.add(menu());
      await tester.pumpAndSettle();
      expect(chat.turns, isEmpty);
      expect(find.text('chicken'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'narrow chat fits a keyboard and does not sell cached recommendations',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 620);
      addTearDown(tester.view.reset);
      final repo = LiveFake();
      final auth = FakeAuthRepository(
        account: const AuthAccount(uid: 'guest', isAnonymous: true),
      );
      addTearDown(repo.updates.close);
      addTearDown(auth.close);
      await tester.pumpWidget(
        testApp(
          initialize: () async {},
          repository: auth,
          menuRepository: repo,
        ),
      );
      await tester.pump();
      repo.updates.add(menu());
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Smart AI Waiter'));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byKey(const ValueKey('waiter-panel'))).width,
        320,
      );
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      await tester.pumpAndSettle();
      final input = find.byKey(const ValueKey('waiter-input'));
      expect(tester.getBottomLeft(input).dy, lessThanOrEqualTo(340));
      await tester.enterText(input, 'chicken');
      await tester.tap(find.byKey(const ValueKey('waiter-send')));
      await tester.pumpAndSettle();
      expect(find.byType(DishPick), findsOneWidget);
      repo.updates.add(menu(cache: true));
      await tester.pumpAndSettle();
      expect(find.byType(DishPick), findsNothing);
      expect(find.textContaining('Live menu unavailable'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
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
      await tester.tap(find.byTooltip('Smart AI Waiter'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Popular dishes'));
      await tester.tap(find.text('Popular dishes'));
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
          'Mujhe chicken pasand hai',
        );
        await click(find.byKey(const ValueKey('waiter-send')));
        expect(repo.sent, 'Mujhe chicken pasand hai');
        await click(find.text('English'), top: true);
        expect(find.textContaining('Grilled chicken'), findsWidgets);
        expect(repo.languageCode, 'roman');
        repo.state = 'limited';
        await tester.enterText(find.byType(TextField).first, 'under 850');
        await click(find.byKey(const ValueKey('waiter-send')));
        expect(repo.calls, 1);
        await tester.enterText(find.byType(TextField).first, 'chicken');
        await click(find.byKey(const ValueKey('waiter-send')));
        expect(find.textContaining('Groq limit reached'), findsOneWidget);
        expect(find.textContaining('850'), findsWidgets);
        expect(repo.history.single['message'], 'Mujhe chicken pasand hai');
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
