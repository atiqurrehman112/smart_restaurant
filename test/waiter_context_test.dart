import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_restaurant/features/catalog/data/local_menu_repository.dart';
import 'package:smart_restaurant/features/catalog/models/menu_models.dart';
import 'package:smart_restaurant/features/smart_waiter/chat_messages.dart';
import 'package:smart_restaurant/features/smart_waiter/conversation.dart';
import 'package:smart_restaurant/features/smart_waiter/recommendations.dart';

import 'meal_test.dart' show prompt, response, update;
import 'smart_waiter_test.dart' show LiveFake, menu, change, dish;

void main() {
  late LiveFake repo;
  late WaiterConversation chat;
  late MenuCatalogue live;

  setUp(() {
    chat = WaiterConversation();
    live = sampleCatalogue();
    repo = LiveFake()..answer = {'state': 'unavailable'};
  });
  tearDown(() async {
    chat.dispose();
    await repo.updates.close();
  });

  WaiterTurn last() => chat.turns.last;
  String rendered() {
    final turn = last();
    return answer(
      turn,
      turn.available(live),
      turn.language,
      !live.fromCache,
      meals: turn.availableMeals(live),
    );
  }

  Future<String> ask(String text) async {
    await chat.ask(text, repo, () => live);
    return rendered();
  }

  for (final path in ['Groq', 'unavailable', 'limited', 'legacy']) {
    test(
      'reported meal follow-ups retain selected references and totals via $path',
      () async {
        repo.answer = switch (path) {
          'Groq' || 'legacy' => response,
          'limited' => {'state': 'limited', 'retryAfterSeconds': 60},
          _ => {'state': 'unavailable'},
        };
        expect(await ask(prompt), contains('Penne Arrabbiata + Mint Lemonade'));
        final original = last().picks.first;
        Future<String> step(String text, Map<String, String> operation) async {
          if (path == 'Groq') {
            repo.answer = {
              'state': 'ok',
              'intent': 'details',
              'followUp': operation,
            };
          }
          if (path == 'legacy') {
            repo.answer = {'state': 'ok', 'intent': 'clarify'};
          }
          final result = await ask(text);
          expect(last().source, path == 'Groq' ? 'groq' : 'fallback');
          expect(result, isNot(contains('a dish or a budget')));
          expect(chat.preferences.budget, 150000);
          return result;
        }

        final protein = await step('is this high protein', {
          'operation': 'inspect',
          'metric': 'protein',
        });
        expect(protein, contains('can’t confirm it’s high in protein'));
        expect(protein, contains('Mint Lemonade'));
        expect(last().picks, [original]);
        final calories = await step('what about its calories', {
          'operation': 'inspect',
          'metric': 'calories',
        });
        expect(calories, contains('doesn’t list calories'));
        expect(calories, isNot(contains('kcal')));
        expect(last().picks, [original]);
        final earlier = await step('you suggested me before', {
          'operation': 'recall',
        });
        expect(
          earlier,
          contains('Penne Arrabbiata + Mint Lemonade · PKR 1,250'),
        );
        expect(last().picks, [original]);
        final saving = await step('make it cheaper', {'operation': 'cheaper'});
        expect(saving, contains('Daal Makhani + Mint Lemonade · PKR 900'));
        expect(
          last().availableMeals(live).every((m) => m.total < 125000),
          isTrue,
        );
        final swap = await step('replace the drink', {
          'operation': 'replace',
          'part': 'drink',
        });
        expect(swap, contains('Daal Makhani + Mango Lassi · PKR 950'));
        expect(
          last().availableMeals(live).single.parts.first.item.id,
          'pakistani-daal',
        );
        if (path == 'Groq') {
          expect(repo.lastFocus?['kind'], 'main+drink');
          expect(repo.history.length, 3);
          expect(repo.lastFocus.toString(), isNot(contains('drink-mint')));
        }
        if (path == 'limited') expect(repo.calls, 1);
      },
    );
  }

  test('typos and multilingual follow-ups share the same course, topic and live facts', () async {
    live = update(live, {
      'pasta-arrabbiata': {
        'nutrition': {'protein': 20, 'calories': 500},
      },
      'drink-mint': {
        'nutrition': {'protein': 0, 'calories': 150},
      },
    });
    await ask(prompt);
    expect(await ask('is thsi high protien?'), contains('20 g'));
    expect(await ask('how many calroies does it have?'), contains('650 kcal'));
    expect(
      await ask('drink mein kitni calories hain?'),
      contains('Mint Lemonade'),
    );
    expect(last().language, Language.roman);
    expect(await ask('aur ismein protein kitna hai'), contains('0 g'));
    expect(await ask('اس میں کتنی کیلوریز ہیں؟'), contains('150 kcal'));
    expect(last().language, Language.urdu);
    expect(await ask('drink badal do'), contains('Mango Lassi'));
    expect(last().language, Language.roman);
    final afterSwap = await ask('iski calories kitni hain');
    expect(afterSwap, contains('Mango Lassi'));
    expect(afterSwap, isNot(contains('Penne')));
    expect(await ask('swap the drnik'), contains('Mint Lemonade'));
    expect(await ask('مشروب بدل دیں'), contains('Mango Lassi'));
    expect(last().language, Language.urdu);
  });

  test(
    'single-dish follow-ups use the chosen size and preserve the actual budget',
    () async {
      chat.custom(const Preferences(term: 'burger', budget: 120000), live);
      final turn = last();
      final first = turn.available(live).first;
      turn.selectCard(size: 'double');
      final price = first.priceMinor + 30000;
      expect(await ask('what does it cost'), contains(formatMoney(price)));
      expect(last().sizeId, 'double');
      expect(await ask('what about its calories'), contains(first.name));
      expect(await ask('something cheaper'), contains('lower-priced'));
      expect(
        last()
            .available(live)
            .every((d) => d.priceMinor < price && d.id != first.id),
        isTrue,
      );
      expect(chat.preferences.budget, 120000);
      expect(
        await ask('you suggested me before'),
        contains(last().available(live).first.name),
      );
    },
  );

  test('repeat a three-part meal, then change exactly one course without losing the side', () async {
    await ask('A spicy dinner with a drink and fries under Rs 1700');
    final trio = last().availableMeals(live).first;
    expect(trio.parts.length, 3);
    await ask('could you switch the beverage please');
    final swapped = last().availableMeals(live).first;
    expect(swapped.parts.first.item.id, trio.parts.first.item.id);
    expect(swapped.parts.last.item.id, trio.parts.last.item.id);
    expect(swapped.parts[1].item.id, isNot(trio.parts[1].item.id));
    expect(swapped.total, 165000);
    await ask('pehle aap ne suggest kiya tha');
    expect(last().picks, [swapped.key]);
    expect(last().language, Language.roman);
    await ask('remind me of the previous one');
    expect(last().picks, [trio.key]);
  });

  test('Groq resolves free phrasing beyond the offline vocabulary, grounded on a live, selected course', () async {
    await ask(prompt);
    last().selected = 1;
    repo.answer = {
      'state': 'ok',
      'intent': 'details',
      'followUp': {
        'operation': 'inspect',
        'metric': 'calories',
        'part': 'drink',
      },
      'question': 'Would you like a lighter option?',
    };
    final reply = await ask(
      'Curious how much energy the refreshment alone contributes',
    );
    expect(repo.lastFocus?['selected'], 2);
    expect(repo.history, isEmpty);
    expect(reply, contains('Mango Lassi'));
    expect(reply, contains('Would you like a lighter option?'));
    expect(reply, isNot(contains('Penne')));
    live = update(live, {
      'drink-mango': {
        'nutrition': {'calories': 162},
      },
    });
    expect(rendered(), contains('162 kcal'));
    live = update(live, {
      'drink-mango': {'available': false},
    });
    expect(rendered(), contains('can’t verify'));
    expect(rendered(), isNot(contains('162')));
    expect(rendered(), isNot(contains('Mint Lemonade')));
  });

  test('memory outlives chatter, tracks earlier selections, respects hard preferences and clears on reset', () async {
    live = menu(
      items: [
        dish,
        change({'id': 'second', 'name': 'Roast chicken', 'priceMinor': 47000}),
        change({
          'id': 'third',
          'name': 'Tikka',
          'priceMinor': 27000,
          'nutrition': {'protein': 1},
        }),
      ],
    );
    chat.custom(
      const Preferences(budget: 50000, avoid: 'nuts', limits: {'protein': 20}),
      live,
    );
    final group = last();
    group.selected = 1;
    for (var i = 0; i < 26; i++) {
      await ask('Thanks');
    }
    expect(chat.turns.length, 24);
    expect(await ask('what about its calories'), contains('Roast chicken'));
    expect(rendered(), contains('410 kcal'));
    expect(
      await ask('remind me of the previous one'),
      contains('Grilled chicken'),
    );
    expect(await ask('make it cheaper'), contains('couldn’t find'));
    expect(chat.preferences.limits, {'protein': 20});
    expect(chat.preferences.avoid, 'nuts');
    expect(await ask('is this high protein'), contains('22.5 g'));
    expect(await ask('show me the second one'), contains('Roast chicken'));
    expect(await ask('make it cheaper'), contains('Grilled chicken'));
    expect(last().picks, ['meal']);
    chat.clear(resetLanguage: true);
    await ask('what about its calories');
    expect(repo.lastFocus, isNull);
    expect(repo.history, isEmpty);
    expect(last().picks, isEmpty);
    expect(chat.preferences.budget, isNull);
  });

  test('a failed swap preserves the selection and an ambiguous dietary edit cannot be dropped', () async {
    await ask(prompt);
    live = update(live, {
      'drink-mango': {'available': false},
    });
    expect(await ask('switch the beverage please'), contains('couldn’t swap'));
    expect(await ask('you recommended before'), contains('Penne Arrabbiata'));
    await ask('replace the drink without nuts');
    expect(last().picks, isEmpty);
    expect(await ask('is this high protein'), contains('Mint Lemonade'));
  });

  test(
    'in-flight references freeze on send, while reset invalidates a late reply',
    () async {
      await ask(prompt);
      final group = last();
      repo.waiting = Completer();
      final future = ask('tell me about its calories');
      group.selected = 1;
      repo.waiting!.complete({'state': 'unavailable'});
      expect(await future, contains('Mint Lemonade'));
      repo.waiting = Completer();
      final pending = chat.ask('is this high protein', repo, () => live);
      chat.clear();
      repo.waiting!.complete({
        'state': 'ok',
        'intent': 'details',
        'followUp': {'operation': 'inspect', 'metric': 'protein'},
      });
      await pending;
      expect(chat.turns, isEmpty);
    },
  );
}
