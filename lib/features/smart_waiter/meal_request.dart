import 'recommendations.dart';

/// Keywords only. No prices, option IDs or nutrition supplied by the model.
class MealRequest {
  const MealRequest({
    this.main = 'any',
    this.drink,
    this.side,
    this.spicy = false,
  });
  final String main;
  final String? drink, side;
  final bool spicy;

  factory MealRequest.fromMap(Map raw) => MealRequest(
    main: (raw['main'] as String? ?? 'any').toLowerCase(),
    drink: (raw['drink'] as String?)?.toLowerCase(),
    side: (raw['side'] as String?)?.toLowerCase(),
    spicy: raw['spicy'] == true,
  );

  MealRequest withParts(MealRequest other) => MealRequest(
    main: other.main == 'any' ? main : other.main,
    drink: other.drink ?? drink,
    side: other.side ?? side,
    spicy: spicy || other.spicy,
  );
}

final _filler =
    ('a an the for i me my please want would like recommend suggest show get can have '
            'with and plus & + add include also some one dish mujhe aur ke saath sath mein do '
            'batao dikhao chahiye اور کے ساتھ مجھے چاہیے')
        .split(' ')
        .toSet();
final _mains =
    'burger pizza pasta biryani chicken beef tikka karahi kebab grill daal fish'
        .split(' ');
final _drinks = 'drink drinks beverage juice lemonade lassi tea ڈرنک مشروب'
    .split(' ');
final _sides = 'side sides starter fries samosa wings فرائز'.split(' ');
final _generic =
    'dinner meal combo lunch main food something khana kuch کھانا ڈنر'.split(
      ' ',
    );
final _spicy = 'spicy teekha teekhi tikha chatpata تیز مصالحے'.split(' ');

// Only handle a complete known phrase here. Unparsed restrictions must go
// through the validated interpreter or receive a clarification.
({MealRequest request, String? budget})? localMeal(
  String query, {
  bool followUp = false,
}) {
  final words = query
      .replaceAll(RegExp('[،,] +'), ' ')
      .replaceAll('mint lemonade', 'lemonade')
      .replaceAll('mango lassi', 'lassi')
      .replaceAll('soft drink', 'drink')
      .replaceAll('iced tea', 'tea')
      .split(' ');
  String? budget;
  final number = words.indexWhere((w) => RegExp(r'\d').hasMatch(w));
  if (number >= 0) {
    // Reuse the currency parser. Only consume a complete price phrase.
    for (var start = 0; start <= number && budget == null; start++) {
      if (number - start > 5) continue;
      for (var end = words.length; end > number; end--) {
        if (end - number > 5) continue;
        final parsed = localRequest(words.sublist(start, end).join(' '));
        if (parsed?.length == 1 && parsed?['budget'] != null) {
          budget = parsed!['budget'];
          words.removeRange(start, end);
          break;
        }
      }
    }
  }
  bool hasMain = false, spicy = false;
  String? drink, side;
  final main = <String>[];
  for (final word in words) {
    if (_filler.contains(word)) continue;
    if (_generic.contains(word)) {
      hasMain = true;
      continue;
    }
    if (_spicy.contains(word)) {
      spicy = true;
      continue;
    }
    if (_mains.contains(word)) {
      main.add(word);
      continue;
    }
    if (_drinks.contains(word)) {
      drink =
          const {'drink', 'drinks', 'beverage', 'ڈرنک', 'مشروب'}.contains(word)
          ? 'any'
          : word;
      continue;
    }
    if (_sides.contains(word)) {
      side = const {'side', 'sides', 'starter'}.contains(word)
          ? 'any'
          : word == 'فرائز'
          ? 'fries'
          : word;
      continue;
    }
    return null;
  }
  if ((drink == null && side == null) ||
      (!hasMain && main.isEmpty && !followUp)) {
    return null;
  }
  return (
    request: MealRequest(
      main: main.isEmpty ? 'any' : main.join(' '),
      drink: drink,
      side: side,
      spicy: spicy,
    ),
    budget: budget,
  );
}
