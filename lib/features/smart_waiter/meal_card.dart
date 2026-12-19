import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../cart/cart_item.dart';
import '../catalog/models/menu_models.dart';
import '../catalog/widgets/food_widgets.dart';
import '../customer/customer_scope.dart';
import 'conversation.dart';
import 'meals.dart';
import 'recommendations.dart';

String mealAnswer(
  WaiterTurn turn,
  List<MealChoice> options,
  Language language,
) {
  final t = language.t;
  final issue = turn.mealIssue;
  if (options.isEmpty && turn.picks.isNotEmpty) {
    return t(
      'The menu changed. Ask again for current combinations.',
      'مینو بدل گیا ہے۔ دوبارہ پوچھیں۔',
      'Menu badal gaya hai. Dobara poochhein.',
    );
  }
  final reason = switch (issue) {
    MealIssue.metadata => t(
      'Some dishes lack the nutrition or allergen details needed to check your request. Please confirm with staff.',
      'غذائی یا الرجی کی ضروری معلومات درج نہیں۔ عملے سے تصدیق کریں۔',
      'Ghizai ya allergy ki zaroori maloomat darj nahi. Staff se tasdeeq karein.',
    ),
    MealIssue.restrictions => t(
      'I couldn’t verify a meal within those dietary limits. Try a different combination.',
      'ان غذائی حدود میں کھانا نہیں ملا۔ دوسرا انتخاب آزمائیں۔',
      'In ghizai hadon mein meal nahi mila. Doosra intikhab azmayein.',
    ),
    MealIssue.unavailable => t(
      'A requested course is unavailable. Try a different pairing.',
      'ایک مطلوبہ حصہ دستیاب نہیں۔ دوسرا انتخاب آزمائیں۔',
      'Meal ka ek hissa dastiyab nahi. Doosra combination azmayein.',
    ),
    MealIssue.budget => t(
      'The full combination exceeds your budget. Try a simpler meal or change the budget.',
      'پورا کھانا بجٹ سے زیادہ ہے۔ کم اشیا یا دوسرا بجٹ آزمائیں۔',
      'Poora meal budget se zyada hai. Kam items ya doosra budget azmayein.',
    ),
    MealIssue.exhausted => t(
      'No more combinations match. Try changing your preferences.',
      'مزید انتخاب نہیں۔ پسند بدلیں۔',
      'Mazeed options nahi. Pasand badlein.',
    ),
    null => '',
  };
  if (options.isEmpty) {
    return reason.isNotEmpty
        ? reason
        : t(
            'That meal is no longer available. Ask for fresh suggestions.',
            'یہ کھانا اب دستیاب نہیں۔ دوبارہ پوچھیں۔',
            'Yeh meal ab dastiyab nahi. Dobara poochhein.',
          );
  }
  String line(MealChoice choice) =>
      '${choice.parts.map((p) => p.item.name).join(" + ")} · ${formatMoney(choice.total)}';
  final first =
      options.where((o) => o.key == turn.picks[turn.selected]).firstOrNull ??
      options.first;
  final budget = turn.preferences.budget;
  return [
    if (reason.isNotEmpty) reason,
    if (first.parts.length == 1)
      t('Main only', 'صرف مرکزی کھانا', 'Sirf main dish')
    else if (turn.ordinal > 0)
      t(
        'Option ${turn.ordinal}',
        'انتخاب ${turn.ordinal}',
        'Option ${turn.ordinal}',
      )
    else if (budget != null)
      t(
        'Meal within ${formatMoney(budget)}',
        '${formatMoney(budget)} تک کھانا',
        '${formatMoney(budget)} tak ka meal',
      ),
    if (turn.intent == 'compare') ...options.take(2).map(line) else line(first),
    if (Nutrition.metrics.contains(turn.preferences.sort) &&
        !first.facts.containsKey(turn.preferences.sort))
      t(
        'Nutrition is incomplete. I can’t rank this meal by that value.',
        'غذائی معلومات نامکمل ہیں۔',
        'Ghizai maloomat mukammal nahi.',
      ),
  ].join('\n');
}

class MealCard extends StatelessWidget {
  const MealCard({
    super.key,
    required this.choice,
    required this.menu,
    required this.turn,
    required this.language,
  });
  final MealChoice choice;
  final MenuCatalogue menu;
  final WaiterTurn turn;
  final Language language;

  @override
  Widget build(BuildContext context) {
    final state = CustomerScope.of(context);
    final t = language.t;
    final enabled =
        menu.restaurant.orderingEnabled &&
        !state.offline &&
        !state.failed &&
        !state.loading;
    final request = turn.meal!;
    final label = Theme.of(context).textTheme.titleMedium
        ?.copyWith(color: AppTheme.gold);
    void add(List<CartItem> parts) {
      String feedback;
      try {
        if (state.failed || state.loading || !state.chat.turns.contains(turn)) {
          throw const CartValidationException('Review the latest menu first.');
        }
        state.cart.addMeal(menu, parts, budget: turn.preferences.budget);
        if (parts.length == 1) {
          final i = choice.parts.indexOf(parts.single);
          turn.selectCard(
            part: i == 0
                ? 'main'
                : i == 1 && request.drink != null
                ? 'drink'
                : 'side',
          );
        } else {
          turn.selectCard();
        }
        feedback = t(
          'Added to your cart',
          'کارٹ میں شامل ہو گیا',
          'Cart mein shamil ho gaya',
        );
      } on CartValidationException catch (e) {
        feedback = e.message;
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(feedback)));
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!choice.matches(request) && choice.parts.length > 1)
              Text(
                t(
                  'Alternative pairing · some items differ',
                  'متبادل انتخاب',
                  'Doosra combination',
                ),
                style: label,
              ),
            if (request.spicy)
              Text(
                choice.chilli
                    ? t(
                        'The main lists chilli or a spicy ingredient. Heat level may vary.',
                        'کھانے میں مرچ کا ذکر ہے۔ تیزی مختلف ہو سکتی ہے۔',
                        'Main dish mein mirch ka zikr hai. Teekha pan mukhtalif ho sakta hai.',
                      )
                    : t(
                        'Alternative · spice level unconfirmed',
                        'متبادل کھانا ۔ تیزی کی تصدیق نہیں',
                        'Doosra option · teekha pan maloom nahi',
                      ),
              ),
            for (final p in choice.parts) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox.square(
                      dimension: 60,
                      child: FoodPhoto(
                        asset: p.item.imageAsset,
                        cacheWidth: 180,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.item.name,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        if (p.size != null) Text(p.size!.name),
                        Text(formatMoney(p.totalMinor), style: label),
                      ],
                    ),
                  ),
                ],
              ),
              TextButton.icon(
                key: ValueKey('meal-add-${p.item.id}'),
                onPressed: enabled ? () => add([p]) : null,
                icon: const Icon(Icons.add_shopping_cart, size: 18),
                label: Text(
                  t('Add to Cart', 'کارٹ میں ڈالیں', 'Cart mein dalain'),
                ),
              ),
            ],
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(
                t(
                  'Nutrition & allergens',
                  'غذائیت اور الرجی',
                  'Ghizai maloomat aur allergy',
                ),
              ),
              children: [
                if (choice.parts.length > 1) ...[
                  Text(
                    t(
                      'Combined base servings',
                      'تمام بنیادی مقداریں',
                      'Sab ki base servings',
                    ),
                  ),
                  for (final fact in choice.facts.entries)
                    Text(
                      '${language.label(fact.key)} ${fact.value} ${fact.key == "calories" ? "kcal" : "g"}',
                    ),
                  if (choice.facts.length < Nutrition.metrics.length)
                    Text(
                      t(
                        'Missing values are excluded from totals.',
                        'نامکمل معلومات کا مجموعہ نہیں دکھایا جاتا۔',
                        'Adhoori maloomat ka total nahi dikhaya jata.',
                      ),
                    ),
                  const Divider(),
                ],
                for (final p in choice.parts) ...[
                  Text(p.item.name),
                  NutritionPanel(item: p.item, language: language),
                ],
              ],
            ),
            if (choice.parts.length > 1) ...[
              const SizedBox(height: 10),
              Text(
                '${t("Meal total", "کل رقم", "Kul raqam")} · ${formatMoney(choice.total)}',
                style: label,
              ),
              Text(
                t(
                  'One of each, before charges',
                  'ہر چیز ایک، اضافی چارجز کے بغیر',
                  'Har cheez aik, charges ke baghair',
                ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                key: const ValueKey('meal-all'),
                onPressed: enabled ? () => add(choice.parts) : null,
                icon: const Icon(Icons.add_shopping_cart),
                label: Text(
                  t(
                    'Add Entire Meal',
                    'پورا کھانا شامل کریں',
                    'Poora meal shamil karein',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
