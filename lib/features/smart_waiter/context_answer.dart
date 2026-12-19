import '../catalog/models/menu_models.dart';
import 'conversation.dart';
import 'meals.dart';
import 'recommendations.dart';

/// Recompute the answer alongside the card on every live catalogue update.
/// The provider can ask a validated follow-up, never supply a menu fact.
String contextAnswer(
  WaiterTurn turn,
  List<MenuItem> items,
  List<MealChoice> meals,
  Language lang,
) {
  final t = lang.t;
  final plan = turn.followUp!;
  final key = turn.picks.elementAtOrNull(turn.selected);
  final dish = items.where((d) => d.id == key).firstOrNull;
  final meal = meals.where((m) => m.key == key).firstOrNull;
  if (dish == null && meal == null) {
    return switch (turn.failure) {
      'cheaper' => t(
        'I couldn’t find a lower price that still fits your preferences. I’ve kept your selection.',
        'آپ کی پسند کے مطابق اس سے سستا انتخاب نہیں ملا۔',
        'Aap ki pasand ke mutabiq is se sasta option nahi mila.',
      ),
      'replace' => t(
        'I couldn’t swap just that part within your limits. I’ve kept the original meal.',
        'آپ کی شرائط کے مطابق یہ حصہ تبدیل نہیں ہو سکا۔',
        'Aap ki sharaait mein sirf yeh hissa nahi badal saka.',
      ),
      'reference' => t(
        'I don’t have that earlier selection in this chat.',
        'اس گفتگو میں وہ انتخاب موجود نہیں۔',
        'Is chat mein woh intikhab nahi mila.',
      ),
      'course' => t(
        'That selection doesn’t include this course.',
        'یہ حصہ اس انتخاب میں شامل نہیں۔',
        'Yeh hissa is selection mein nahi hai.',
      ),
      _ => t(
        'I can’t verify that selection on the current menu. I haven’t substituted another dish.',
        'موجودہ مینو سے اس انتخاب کی تصدیق نہیں ہو سکی۔',
        'Maujooda menu se is intikhab ki tasdeeq nahi ho saki.',
      ),
    };
  }
  final part = plan.operation == 'inspect'
      ? turn.focus?.part ?? 'whole'
      : 'whole';
  final index = turn.focus?.roles.indexOf(part) ?? -1;
  final line = index < 0 ? null : meal?.parts.elementAtOrNull(index);
  final name =
      dish?.name ??
      line?.item.name ??
      meal!.parts.map((p) => p.item.name).join(' + ');
  final price = dish == null
      ? line?.totalMinor ?? meal!.total
      : dishPrice(dish, turn.preferences, turn.sizeId);
  if (price == null) {
    return t(
      'That size is no longer available.',
      'یہ سائز اب دستیاب نہیں۔',
      'Yeh size ab dastiyab nahi.',
    );
  }
  final prefix = dish != null && dish.sizes.isNotEmpty && turn.sizeId == null
      ? t('from ', 'کم از کم ', 'kam az kam ')
      : '';
  final cost = '$prefix${formatMoney(price)}';
  final facts =
      dish?.nutrition.values ?? line?.item.nutrition.values ?? meal!.facts;
  final metric = plan.metric;
  final value = facts[metric];
  String text;
  if (plan.operation == 'inspect' && metric != null && metric != 'price') {
    final label = lang.label(metric);
    if (value == null) {
      final missing = meal != null && line == null
          ? meal.parts
                .where((p) => !p.item.nutrition.values.containsKey(metric))
                .map((p) => p.item.name)
                .join(' + ')
          : name;
      text = t(
        'The menu doesn’t list ${label.toLowerCase()} for $missing.',
        'مینو میں $missing کے لیے $label درج نہیں۔',
        'Menu mein $missing ke liye $label darj nahi hai.',
      );
      if (meal != null && line == null) {
        text +=
            " ${t('I can’t verify the whole meal’s total.', 'پورے کھانے کی مقدار کی تصدیق نہیں ہو سکتی۔', 'Poore meal ka total verify nahi ho sakta.')}";
      }
      if (metric == 'protein') {
        text +=
            " ${t('I can’t confirm it’s high in protein.', 'زیادہ پروٹین کی تصدیق نہیں ہو سکتی۔', 'Zyada protein ki tasdeeq nahi kar sakta.')}";
      }
    } else {
      final amount = '$value ${metric == "calories" ? "kcal" : "g"}';
      final detail = switch (metric) {
        'calories' => '$amount per base serving',
        'weight' => '$amount per serving',
        _ => '$amount of ${label.toLowerCase()} per base serving',
      };
      text = t(
        '$name has $detail.',
        '$name کی بنیادی مقدار میں $label $amount ہے۔',
        '$name ki base serving mein $label $amount hai.',
      );
      if (metric == 'protein') {
        text +=
            " ${t('The menu doesn’t define a “high protein” cutoff.', 'مینو میں زیادہ پروٹین کی حد مقرر نہیں۔', 'Menu mein high protein ki koi had tay nahi hai.')}";
      }
    }
  } else {
    text = switch (plan.operation) {
      'cheaper' => t(
        'Here’s a lower-priced option',
        'کم قیمت کا انتخاب',
        'Kam qeemat ka option',
      ),
      'replace' => t(
        'I changed only the ${plan.part} in this suggestion',
        'صرف مطلوبہ حصہ تبدیل کیا ہے',
        'Sirf kaha hua hissa badla hai',
      ),
      'recall' => t(
        'Here’s the suggestion you were looking at',
        'یہ رہی پچھلی تجویز',
        'Yeh rahi pehle wali tajweez',
      ),
      _ => t('The current menu price', 'موجودہ قیمت', 'Maujooda qeemat'),
    };
    text += '\n$name · $cost';
  }
  return [
    text,
    if (turn.question.isNotEmpty &&
        !RegExp('budget|بجٹ', caseSensitive: false).hasMatch(turn.question))
      turn.question,
  ].join('\n');
}
