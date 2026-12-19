import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../catalog/models/menu_models.dart';
import 'conversation.dart';
import 'context_answer.dart';
import 'dish_pick.dart';
import 'meal_card.dart';
import 'meals.dart';
import 'recommendations.dart';

class Bubble extends StatelessWidget {
  const Bubble({super.key, required this.text, this.user = false});
  final String text;
  final bool user;
  @override
  Widget build(BuildContext context) => Align(
    alignment: user
        ? AlignmentDirectional.centerEnd
        : AlignmentDirectional.centerStart,
    child: Container(
      margin: EdgeInsetsDirectional.only(
        top: 10,
        start: user ? 42 : 0,
        end: user ? 0 : 16,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
      decoration: BoxDecoration(
        color: user ? AppTheme.gold : AppTheme.surface,
        borderRadius: BorderRadiusDirectional.only(
          topStart: const Radius.circular(18),
          topEnd: const Radius.circular(18),
          bottomStart: Radius.circular(user ? 18 : 4),
          bottomEnd: Radius.circular(user ? 4 : 18),
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: user ? AppTheme.charcoal : AppTheme.cream,
          height: 1.48,
        ),
      ),
    ),
  );
}

class TypingBubble extends StatelessWidget {
  const TypingBubble({super.key, required this.language});
  final Language language;
  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 4),
      child: Row(
        children: [
          if (!MediaQuery.disableAnimationsOf(context))
            const SizedBox.square(
              dimension: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              language.t('Thinking…', 'سوچ رہا ہوں…', 'Soch raha hoon…'),
            ),
          ),
        ],
      ),
    ),
  );
}

class ChatWelcome extends StatelessWidget {
  const ChatWelcome({
    super.key,
    required this.language,
    required this.start,
    required this.send,
  });
  final Language language;
  final bool start;
  final ValueChanged<String> send;
  @override
  Widget build(BuildContext context) {
    final t = language.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (start) ...[
          const SizedBox(height: 22),
          const Center(
            child: CircleAvatar(
              radius: 28,
              backgroundColor: Color(0xff352f22),
              child: Icon(
                Icons.room_service_outlined,
                color: AppTheme.gold,
                size: 34,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            t(
              'What sounds good?',
              'آج کیا کھانا پسند کریں گے؟',
              'Aaj kya khana pasand karein ge?',
            ),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Bubble(
            text: t(
              'Tell me what you’re craving or how much you’d like to spend. I can compare dishes and check the menu for nutrition.',
              'اپنی پسند یا بجٹ بتائیں۔ میں مینو سے کھانوں کا موازنہ اور غذائی تفصیل دکھا سکتا ہوں۔',
              'Apni pasand ya budget batain. Main menu se khanon ka muqabla aur ghizai tafseel dikha sakta hoon.',
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final example in [
                t('Popular dishes', 'مقبول کھانے', 'Mashhoor khanay'),
                t(
                  'Chicken under PKR 900',
                  '۹۰۰ روپے تک چکن',
                  '900 rupay tak chicken',
                ),
                t('High protein', 'زیادہ پروٹین', 'Zyada protein'),
              ])
                ActionChip(
                  label: Text(example),
                  onPressed: () => send(example),
                ),
            ],
          ),
        ],
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(
            t(
              'Groq may receive your message and up to three recent exchanges. Leave out personal details. Confirm allergies with staff.',
              'آپ کا پیغام اور پچھلی تین باتیں گروک کو بھیجی جا سکتی ہیں۔ ذاتی معلومات نہ دیں۔ الرجی کی تصدیق عملے سے کریں۔',
              'Groq ko aap ka paigham aur pichli teen baatein mil sakti hain. Zaati maloomat na dein. Allergy staff se check karein.',
            ),
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: AppTheme.muted),
          ),
        ),
      ],
    );
  }
}

class ChatExchange extends StatefulWidget {
  const ChatExchange({
    super.key,
    required this.turn,
    required this.menu,
    required this.language,
    required this.latest,
    required this.anchor,
    required this.retry,
    required this.more,
  });
  final WaiterTurn turn;
  final MenuCatalogue? menu;
  final Language language;
  final bool latest;
  final Key? anchor;
  final VoidCallback retry, more;
  @override
  State<ChatExchange> createState() => _ChatExchangeState();
}

class _ChatExchangeState extends State<ChatExchange> {
  bool expanded = false;
  @override
  Widget build(BuildContext context) {
    final turn = widget.turn;
    final lang = widget.language;
    final t = lang.t;
    final menu = widget.menu;
    final picks = menu == null ? <MenuItem>[] : turn.available(menu);
    final meals = menu == null ? <MealChoice>[] : turn.availableMeals(menu);
    final keys = [for (final p in picks) p.id, for (final m in meals) m.key];
    final index = keys.isEmpty ? -1 : keys.indexOf(turn.picks[turn.selected]);
    final show = widget.latest || expanded;
    final response = answer(
      turn,
      picks,
      turn.language,
      menu != null,
      meals: meals,
    );
    final direction = turn.language == Language.urdu
        ? TextDirection.rtl
        : TextDirection.ltr;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Directionality(
          textDirection: direction,
          child: Bubble(text: turn.message, user: true),
        ),
        Semantics(
          key: widget.anchor,
          liveRegion: widget.latest,
          child: Directionality(
            textDirection: direction,
            child: Bubble(text: response),
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            switch (turn.source) {
              'groq' =>
                turn.localSplit
                    ? t(
                        'Groq + local matching',
                        'گروک اور مقامی تلاش',
                        'Groq aur local talash',
                      )
                    : 'Groq',
              'fallback' => t(
                'Local fallback',
                'متبادل مقامی تلاش',
                'Local madad',
              ),
              _ => t('Local', 'مقامی', 'Local'),
            },
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: AppTheme.muted),
          ),
        ),
        if (widget.latest &&
            (turn.notice == 'unavailable' ||
                turn.notice == 'offline' && menu != null) &&
            turn.intent == 'clarify')
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              icon: const Icon(Icons.refresh),
              label: Text(t('Try again', 'دوبارہ کوشش', 'Dobara koshish')),
              onPressed: widget.retry,
            ),
          ),
        if (widget.latest && turn.hasMore && menu != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: widget.more,
              icon: const Icon(Icons.explore_outlined),
              label: Text(t('Discover more', 'مزید دکھائیں', 'Mazeed dikhao')),
            ),
          ),
        if (keys.isNotEmpty) ...[
          if (!widget.latest)
            TextButton(
              onPressed: () => setState(() {
                expanded = !expanded;
                if (expanded && index >= 0) turn.selectCard(size: turn.sizeId);
              }),
              child: Text(
                expanded
                    ? t('Hide dishes', 'چھپائیں', 'Chupain')
                    : t('View dishes', 'کھانے دیکھیں', 'Khanay dekhein'),
              ),
            ),
          if (show) ...[
            if (keys.length > 1)
              Row(
                children: [
                  IconButton(
                    tooltip: t('Previous dish', 'پچھلا', 'Pichla'),
                    icon: const Icon(Icons.chevron_left),
                    onPressed: index <= 0
                        ? null
                        : () => setState(
                            () => turn.selected = turn.picks.indexOf(
                              keys[index - 1],
                            ),
                          ),
                  ),
                  Expanded(
                    child: Text(
                      '${index < 0 ? 1 : index + 1} / ${keys.length}',
                      textAlign: TextAlign.center,
                    ),
                  ),
                  IconButton(
                    tooltip: t('Next dish', 'اگلا', 'Agla'),
                    icon: const Icon(Icons.chevron_right),
                    onPressed: index + 1 >= keys.length
                        ? null
                        : () => setState(
                            () => turn.selected = turn.picks.indexOf(
                              keys[index + 1],
                            ),
                          ),
                  ),
                ],
              )
            else
              const SizedBox(height: 10),
            if (!menu!.restaurant.orderingEnabled)
              Text(
                t('Ordering is paused.', 'آرڈر بند ہیں۔', 'Ordering band hai.'),
              ),
            if (index == -1)
              TextButton(
                onPressed: () => setState(
                  () => turn.selected = turn.picks.indexOf(keys.first),
                ),
                child: Text(
                  t(
                    'Selection unavailable · View another',
                    'دوسرا انتخاب دیکھیں',
                    'Doosra intikhab dekhein',
                  ),
                ),
              )
            else if (turn.meal != null)
              MealCard(
                key: ValueKey(keys[index]),
                choice: meals[index],
                turn: turn,
                menu: menu,
                language: lang,
              )
            else
              DishPick(
                key: ValueKey(picks[index].id),
                initialSize: turn.sizeId,
                onFocus: (size) => turn.selectCard(size: size),
                item: picks[index],
                filters: turn.preferences,
                language: lang,
              ),
          ],
        ],
      ],
    );
  }
}

String answer(
  WaiterTurn turn,
  List<MenuItem> items,
  Language lang,
  bool live, {
  List<MealChoice> meals = const [],
}) {
  final t = lang.t;
  final followUp = turn.language == lang && turn.unranked == null
      ? turn.question
      : '';
  final seconds = turn.retrySeconds;
  final notice = switch (turn.notice) {
    'limited' => t(
      'Groq limit reached. Basic menu search is still available.',
      'Groq کی حد پوری ہو گئی۔ مینو میں تلاش جاری ہے۔',
      'Groq ki limit poori ho gayi. Menu mein talash kar sakte hain.',
    ),
    'app-limit' => t(
      'Smart Restaurant chat limit reached. You can still search the menu.',
      'چیٹ کی حد پوری ہو گئی۔ مینو میں تلاش کر سکتے ہیں۔',
      'Chat ki limit poori ho gayi. Menu mein talash kar sakte hain.',
    ),
    'app-shared' => t(
      'The restaurant’s AI is busy. Basic menu search is available.',
      'ریستوران کی اے آئی مصروف ہے۔ مینو میں تلاش جاری ہے۔',
      'Restaurant ka AI masroof hai. Menu mein talash kar sakte hain.',
    ),
    'app-day' => t(
      'Daily restaurant chat allowance used. You can still search the menu.',
      'چیٹ کی روزانہ حد پوری ہو گئی۔ مینو میں تلاش جاری ہے۔',
      'Chat ki rozana limit poori ho gayi. Menu mein talash kar sakte hain.',
    ),
    'unavailable' => t(
      'AI is offline. I’m using basic menu search.',
      'اے آئی دستیاب نہیں۔ مقامی تلاش جاری ہے۔',
      'AI dastiyab nahi. Local talash istemal ho rahi hai.',
    ),
    _ => '',
  };
  if (turn.notice == 'denied') {
    return t(
      'Sign in again to chat.',
      'دوبارہ لاگ ان کریں۔',
      'Dobara login karein.',
    );
  }
  if (turn.notice == 'invalid') {
    return t(
      'Send a short food question without contact details.',
      'صرف کھانے کا مختصر سوال بھیجیں۔',
      'Sirf khanay ka chhota sawal bhejein.',
    );
  }
  if ((!live || turn.notice == 'offline') &&
      !const {'identity', 'greet', 'welcome', 'thanks'}.contains(turn.intent)) {
    return t(
      'I need a live menu to check that. Please reconnect and ask again.',
      'مینو کے لیے دوبارہ رابطہ کریں۔',
      'Menu ke liye dobara connect karein.',
    );
  }
  if (turn.followUp != null) {
    return [
      if (notice.isNotEmpty) notice,
      contextAnswer(turn, items, meals, lang),
    ].join('\n');
  }
  if (turn.meal != null) {
    return [
      if (notice.isNotEmpty) notice,
      mealAnswer(turn, meals, lang),
    ].join('\n');
  }
  String price(MenuItem dish) {
    final sizes = turn.preferences.sizes(dish);
    if (sizes.isEmpty) return formatMoney(dish.priceMinor);
    final cheapest = sizes
        .map((o) => o.priceDeltaMinor)
        .reduce((a, b) => a < b ? a : b);
    final amount = formatMoney(dish.priceMinor + cheapest);
    return t('from $amount', '$amount سے', '$amount se');
  }

  String line(MenuItem dish) => '${dish.name} · ${price(dish)}';
  String summary(MenuItem dish) {
    final facts = dish.nutrition.values;
    final metrics = [
      for (final k in Nutrition.metrics)
        if (facts.containsKey(k))
          '${lang.label(k)} ${facts[k]} ${k == "calories" ? "kcal" : "g"}',
    ];
    return [
      line(dish),
      if (metrics.isEmpty)
        t(
          'Nutrition not provided',
          'غذائی معلومات درج نہیں',
          'Ghizai maloomat maujood nahi',
        )
      else ...[
        metrics.join(' · '),
        if (metrics.length < Nutrition.metrics.length)
          t(
            'Other values not provided',
            'باقی معلومات درج نہیں',
            'Baqi maloomat darj nahi',
          ),
      ],
    ].join('\n');
  }

  final prompt = followUp.isNotEmpty
      ? followUp
      : t(
          'What kind of dish would you like?',
          'آپ کو کیسا کھانا پسند ہے؟',
          'Aap ko kaisa khana pasand hai?',
        );
  final String text;
  switch (turn.intent) {
    case 'identity':
      text = t(
        'I’m Smart Restaurant’s AI waiter. I can find dishes within your budget and compare prices and published nutrition. What are you in the mood for?',
        'میں سمارٹ ریسٹورنٹ کا اے آئی ویٹر ہوں۔ بجٹ کے مطابق کھانا تجویز کر سکتا ہوں اور قیمتوں اور دستیاب غذائی معلومات کا موازنہ کر سکتا ہوں۔ کیا پسند کریں گے؟',
        'Main Smart Restaurant ka AI waiter hoon. Aap ke budget mein khana dhoond sakta hoon aur qeemat aur darj shuda ghizai maloomat ka muqabla kar sakta hoon. Kya khana pasand karein ge?',
      );
    case 'welcome':
      text = t(
        'Ready to help you choose! What do you feel like eating?',
        'میں آپ کی مدد کے لیے حاضر ہوں۔ کیا کھانا پسند کریں گے؟',
        'Main aap ki madad ke liye hazir hoon! Aaj kya khanay ka dil hai?',
      );
    case 'greet':
      final salaam = RegExp(
        r'sala+m|سلام',
        caseSensitive: false,
      ).hasMatch(turn.message);
      text = t(
        '${salaam ? "Wa alaikum assalam" : "Hello"}! $prompt',
        '${salaam ? "وعلیکم السلام" : "خوش آمدید"}! $prompt',
        '${salaam ? "Wa alaikum assalam" : "Khush aamdeed"}! $prompt',
      );
    case 'thanks':
      text = t(
        'You’re welcome. Enjoy your meal!',
        'خوش رہیں۔ کھانے کا لطف اٹھائیں!',
        'Khush rahein. Khanay ka lutf uthain!',
      );
    case 'boundary':
      text = t(
        'I can help with the menu. Use Table Services for staff or your cart to place an order.',
        'میں مینو میں مدد کر سکتا ہوں۔ عملے کے لیے ٹیبل سروسز اور آرڈر کے لیے کارٹ استعمال کریں۔',
        'Main menu mein madad kar sakta hoon. Staff ke liye Table Services aur order ke liye cart istemal karein.',
      );
    case 'clarify':
      text = followUp.isEmpty
          ? t(
              'Could you tell me a dish or a budget? Try “pizza” or “under 900”.',
              'کھانا یا بجٹ بتائیں، مثلاً پیزا۔',
              'Khana ya budget batain, jaise pizza.',
            )
          : prompt;
    default:
      if (items.isEmpty) {
        text = turn.ordinal > 0
            ? t(
                'I can’t verify option ${turn.ordinal} from that list. Would you like fresh suggestions?',
                'اس فہرست میں انتخاب ${turn.ordinal} کی تصدیق نہیں ہوئی۔ نئی تجاویز چاہیں گے؟',
                'Us list ka option ${turn.ordinal} abhi verify nahi ho saka. Naye khanay dikhaun?',
              )
            : turn.intent == 'alternative' || turn.intent == 'more'
            ? t(
                'I’ve run out of new matches. Would you like to change your preferences?',
                'ان شرائط کے ساتھ مزید کھانے نہیں ملے۔ پسند بدلیں؟',
                'In sharaait ke saath mazeed khanay nahi milay. Pasand badlein?',
              )
            : turn.preferences.limits.isNotEmpty
            ? t(
                'I can’t confirm a dish within those nutrition limits. I need published values to check them. Would you like to change the limits?',
                'درج شدہ معلومات سے ان غذائی حدود کی تصدیق نہیں ہو سکی۔ کیا حدود بدلیں؟',
                'Darj shuda maloomat se in ghizai hadon ki tasdeeq nahi ho saki. Kya aap limits badalna chahein ge?',
              )
            : t(
                'I can’t verify a match on the live menu. Would you like to change your preferences?',
                'مینو پر کوئی تصدیق شدہ نتیجہ نہیں ملا۔ پسند بدلیں؟',
                'Menu par tasdeeq shuda match nahi mila. Pasand badlein?',
              );
      } else {
        final first =
            items
                .where((d) => d.id == turn.picks.elementAtOrNull(turn.selected))
                .firstOrNull ??
            items.first;
        final name = line(first);
        final selection = switch (turn.intent) {
          'compare' =>
            items.length < 2
                ? t(
                    'I could verify only $name.',
                    'صرف $name دستیاب ہے۔',
                    'Sirf $name mila.',
                  )
                : [
                    t(
                      'Here’s how the base servings compare',
                      'بنیادی مقدار کا موازنہ',
                      'Bunyadi serving ka muqabla',
                    ),
                    ...items.take(2).map(summary),
                  ].join('\n\n'),
          'details' => [
            if (turn.ordinal > 0)
              t(
                'Here’s option ${turn.ordinal}.',
                'یہ انتخاب نمبر ${turn.ordinal} ہے۔',
                'Yeh raha option number ${turn.ordinal}.',
              ),
            summary(first),
          ].join('\n'),
          'alternative' => t(
            'How about $name?',
            'کیا آپ $name پسند کریں گے؟',
            'Kya aap $name pasand karein ge?',
          ),
          _ when turn.preferences.sort == 'price' => t(
            'The lowest price I found is $name.',
            'سب سے کم قیمت $name ہے۔',
            'Sab se kam qeemat $name ki hai.',
          ),
          _ when Nutrition.metrics.contains(turn.preferences.sort) => summary(
            first,
          ),
          _ => t(
            'I’d start with $name.',
            'میری تجویز $name ہے۔',
            'Meri tajweez $name hai.',
          ),
        };
        text = [
          if (turn.intent == 'recommend' && turn.preferences.budget != null)
            t(
              'Within ${formatMoney(turn.preferences.budget!)} per selection.',
              'فی انتخاب ${formatMoney(turn.preferences.budget!)} تک۔',
              'Har intikhab ${formatMoney(turn.preferences.budget!)} tak.',
            ),
          if (turn.unranked != null)
            t(
              'No published values for ${lang.label(turn.unranked!).toLowerCase()}. Here are available options without that ranking.',
              '${lang.label(turn.unranked!)} درج نہیں۔ یہ دستیاب کھانے اس لحاظ سے ترتیب نہیں دیے گئے۔',
              '${lang.label(turn.unranked!)} darj nahi. Ye khanay dastiyab hain lekin is hisaab se rank nahi kiye gaye.',
            ),
          selection,
          if (followUp.isNotEmpty)
            followUp
          else if (items.length > 1 && turn.intent != 'compare')
            t(
              'Want to compare the first two?',
              'پہلے دو کا موازنہ کریں؟',
              'Pehle do ka muqabla karein?',
            ),
        ].join('\n');
      }
  }
  return [
    if (notice.isNotEmpty) notice,
    if (seconds != null && seconds > 0 && seconds <= 120)
      t(
        'Try AI again in about $seconds seconds.',
        'تقریباً $seconds سیکنڈ بعد دوبارہ کوشش کریں۔',
        'Taqreeban $seconds second baad dobara koshish karein.',
      ),
    text,
  ].join('\n');
}
