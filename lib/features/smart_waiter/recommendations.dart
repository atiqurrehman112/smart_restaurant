import 'package:material_ui/material_ui.dart';

import '../catalog/models/menu_models.dart';

String westernDigits(String text) => text
    .trim()
    .replaceAll('٫', '.')
    .replaceAllMapped(
      RegExp('[۰-۹٠-٩]'),
      (match) => (match[0]!.codeUnitAt(0) & 15).toString(),
    );

// Only accept complete, simple requests here. Never guess at a dietary restriction.
Map<String, String>? localRequest(String text) {
  final query = westernDigits(text)
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), ' ');
  const sorts = {
    'high protein': 'protein',
    'زیادہ پروٹین': 'protein',
    'zyada protein': 'protein',
    'zyaada protein': 'protein',
    'protein zyada ho': 'protein',
    'kuch halka': 'calories',
    'something light': 'calories',
    'something healthy': 'calories',
    'i want something healthy': 'calories',
    'suggest something healthy': 'calories',
    'kuch healthy batao': 'calories',
    'high protein food': 'protein',
    'low calories': 'calories',
    'low calorie': 'calories',
    'کم کیلوریز': 'calories',
    'kam calories': 'calories',
    'cheapest': 'price',
    'something cheaper': 'price',
    'kuch sasta': 'price',
    'sasta': 'price',
    'سب سے سستا': 'price',
    'sab se sasta': 'price',
  };
  if (sorts.containsKey(query)) return {'sort': sorts[query]!};
  final match = RegExp(
    r'^(?:(?:under|below|budget) )?(?:(?:pkr|rs) )?(\d{1,7}(?:\.\d{1,2})?)(?: (?:pkr|rupees|rupay|rupaye|روپے))?(?: (?:tak|تک))?$',
  );
  final budget = match.firstMatch(query);
  if (budget != null) return {'budget': budget[1]!};
  const names = {
    'machli': 'fish',
    'murghi': 'chicken',
    'kabab': 'kebab',
    'چکن': 'chicken',
    'پیزا': 'pizza',
    'برگر': 'burger',
    'بریانی': 'biryani',
    'پاستا': 'pasta',
    'مچھلی': 'fish',
    'کباب': 'kebab',
    'مرغی': 'chicken',
  };
  for (final word in {...names.keys, ...names.values}) {
    if (query == word) return {'term': names[word] ?? word};
    if (!query.endsWith(' $word') && !query.startsWith('$word ')) continue;
    final amount = match.firstMatch(query.replaceFirst(word, '').trim());
    if (amount != null) {
      return {'term': names[word] ?? word, 'budget': amount[1]!};
    }
  }
  return null;
}

enum Language {
  english,
  urdu,
  roman;

  String t(String english, String urdu, String roman) =>
      [english, urdu, roman][index];
  String label(String field) => switch (field) {
    'budget' => t('Budget (PKR)', 'بجٹ (روپے)', 'Budget (PKR)'),
    'calories' => t('Calories', 'کیلوریز', 'Calories'),
    'protein' => t('Protein', 'پروٹین', 'Protein'),
    'carbs' => t('Carbs', 'کاربوہائیڈریٹس', 'Carbs'),
    'fat' => t('Fat', 'چکنائی', 'Charbi'),
    'weight' => t('Serving weight', 'وزن', 'Wazan'),
    'term' => t('Find', 'تلاش', 'Talash'),
    'avoid' => t(
      'Exclude (comma separated)',
      'پرہیز (کوما لگائیں)',
      'Parhez (comma se)',
    ),
    'price' => t('Lowest price', 'کم قیمت', 'Kam qeemat'),
    _ => t('Popular', 'مقبول', 'Pasandeeda'),
  };
}

class NutritionPanel extends StatelessWidget {
  const NutritionPanel({
    super.key,
    required this.item,
    this.language = Language.english,
  });
  final MenuItem item;
  final Language language;
  @override
  Widget build(BuildContext context) {
    final n = item.nutrition;
    final t = language.t;
    final unknown = t('Not provided', 'درج نہیں', 'Maloom nahin');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t(
              'Base serving • options may vary',
              'بنیادی مقدار • تبدیلی ممکن ہے',
              'Bunyadi serving • options se farq mumkin',
            ),
            style: Theme.of(context).textTheme.labelMedium,
          ),
          if (n.values.isEmpty)
            Text(
              t(
                'Nutrition not provided',
                'غذائی معلومات درج نہیں',
                'Ghizai maloomat maujood nahi',
              ),
            )
          else
            Wrap(
              spacing: 14,
              runSpacing: 4,
              children: [
                for (final key in Nutrition.metrics)
                  if (n.values[key] != null)
                    Text(
                      '${language.label(key)} ${n.values[key]} ${key == "calories" ? "kcal" : "g"}',
                    ),
              ],
            ),
          Text(
            '${t("Ingredients", "اجزاء", "Ajza")} · ${n.ingredients ?? unknown}',
          ),
          Text(
            '${t("Allergens", "الرجی والے اجزاء", "Allergens")} · ${n.allergens ?? unknown}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class Preferences {
  const Preferences({
    this.budget,
    this.term = '',
    this.avoid = '',
    this.limits = const {},
    this.sort = 'popular',
  });
  final int? budget;
  final String term, avoid, sort;
  final Map<String, num> limits;
  bool allowsPrice(int minor) => budget == null || minor <= budget!;
  List<MenuOption> sizes(MenuItem item) => item.sizes
      .where(
        (s) => s.available && allowsPrice(item.priceMinor + s.priceDeltaMinor),
      )
      .toList();
  List<MenuItem> matches(MenuCatalogue menu) {
    if (menu.fromCache) return [];
    final exclusions = avoid
        .toLowerCase()
        .split(RegExp('[,،]'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty);
    final categories = {
      for (final c in menu.categories)
        if (!c.archived && c.restaurantId == menu.restaurant.id) c.id: c.name,
    };
    final result = menu.items.where((item) {
      if (!item.available ||
          item.archived ||
          item.restaurantId != menu.restaurant.id ||
          !categories.containsKey(item.categoryId)) {
        return false;
      }
      if (item.sizes.isEmpty
          ? !allowsPrice(item.priceMinor)
          : sizes(item).isEmpty) {
        return false;
      }
      final n = item.nutrition;
      final content =
          '${item.name} ${item.description} ${categories[item.categoryId]} ${n.ingredients ?? ""}'
              .toLowerCase();
      if (!content.contains(term.toLowerCase())) return false;
      if (avoid.isNotEmpty &&
          (n.ingredients == null ||
              n.allergens == null ||
              exclusions.isEmpty ||
              exclusions.any(
                '$content ${n.allergens}'.toLowerCase().contains,
              ))) {
        return false;
      }
      for (final entry in limits.entries) {
        final actual = n.values[entry.key];
        if (actual == null) return false;
        if (['weight', 'protein'].contains(entry.key)
            ? actual < entry.value
            : actual > entry.value) {
          return false;
        }
      }
      return !Nutrition.metrics.contains(sort) || n.values.containsKey(sort);
    }).toList();
    num score(MenuItem item) {
      if (sort == 'popular') {
        return item.popular
            ? -1
            : item.chefSpecial
            ? 0
            : 1;
      }
      if (sort == 'price') {
        return item.priceMinor +
            (item.sizes.isEmpty
                ? 0
                : sizes(item)
                      .map((s) => s.priceDeltaMinor)
                      .reduce((a, b) => a < b ? a : b));
      }
      return item.nutrition.values[sort]! *
          (['protein', 'weight'].contains(sort) ? -1 : 1);
    }

    result.sort((a, b) {
      final order = score(a).compareTo(score(b));
      return order != 0 ? order : a.name.compareTo(b.name);
    });
    return result;
  }
}
