import 'package:material_ui/material_ui.dart';

import '../../core/services/backend.dart';
import '../../core/theme/app_theme.dart';
import '../catalog/models/menu_models.dart';
import '../catalog/data/menu_repository.dart';
import '../catalog/widgets/money_input.dart';
import '../customer/customer_scope.dart';
import '../customer/customer_controller.dart';
import 'dish_pick.dart';
import 'waiter_filters.dart';
import 'recommendations.dart';

class WaiterLink extends StatelessWidget {
  const WaiterLink({super.key});
  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerEnd,
    child: TextButton.icon(
      icon: const Icon(Icons.auto_awesome_outlined, size: 19),
      label: const Text('Smart AI Waiter'),
      onPressed: () => Navigator.pushNamed(context, '/smart-waiter'),
    ),
  );
}

class WaiterPage extends StatefulWidget {
  const WaiterPage({super.key});
  @override
  State<WaiterPage> createState() => _WaiterPageState();
}

class _WaiterPageState extends State<WaiterPage> {
  Language lang = Language.english;
  final message = TextEditingController();
  final fields = {
    for (final key in ['term', 'avoid', 'budget', ...Nutrition.metrics])
      key: TextEditingController(),
  };
  bool busy = false;
  final questions = <String>[];
  bool local = false;
  String? notice;
  String sort = 'popular';
  int limit = 4;
  @override
  void dispose() {
    message.dispose();
    for (final f in fields.values) {
      f.dispose();
    }
    super.dispose();
  }

  Preferences? get filters {
    final budget = westernDigits(fields['budget']!.text);
    final price = parsePaisa(budget);
    if (budget.isNotEmpty && price == null) return null;
    final limits = <String, num>{};
    for (final field in Nutrition.metrics) {
      final value = westernDigits(fields[field]!.text);
      if (value.isEmpty) continue;
      if (!RegExp(r'^\d+(\.\d+)?$').hasMatch(value)) return null;
      final n = num.tryParse(value);
      if (n == null || !n.isFinite || n < 0 || n > 10000) return null;
      limits[field] = n;
    }
    return Preferences(
      sort: sort,
      budget: price,
      limits: limits,
      term: fields['term']!.text.trim(),
      avoid: fields['avoid']!.text.trim(),
    );
  }

  Future<void> ask() async {
    final question = message.text.trim();
    if (busy || question.isEmpty) return;
    FocusScope.of(context).unfocus();
    final repo = CustomerScope.of(context).repository;
    setState(() {
      busy = true;
      notice = null;
      local = false;
    });
    try {
      final response = repo is WaiterMenu
          ? await (repo as WaiterMenu).interpret(question)
          : {'state': 'unavailable'};
      if (!mounted) return;
      notice = response['state'] as String;
      if (notice == 'ok') {
        final data = Map<String, dynamic>.from(response['filters'] as Map);
        applyRequest(question, data);
      }
    } on BackendFailure catch (e) {
      notice = switch (e.code) {
        'resource-exhausted' => 'limited',
        'invalid-argument' => 'clarify',
        'unauthenticated' || 'permission-denied' => 'denied',
        _ => 'unavailable',
      };
    } catch (_) {
      notice = 'unavailable';
    } finally {
      if (mounted) {
        if (notice == 'unavailable' || notice == 'limited') {
          final parsed = localRequest(question);
          if (parsed != null) {
            applyRequest(question, parsed);
            local = true;
          }
        }
        setState(() => busy = false);
      }
    }
  }

  // Follow-ups refine visible constraints. Only the latest message leaves this page.
  void applyRequest(String question, Map<String, dynamic> data) {
    for (final field in fields.entries) {
      final value = data[field.key];
      if (value == null) continue;
      if (field.key == 'avoid') {
        field.value.text = {
          ...field.value.text.split(','),
          ...value.toString().split(','),
        }.map((s) => s.trim()).where((s) => s.isNotEmpty).toSet().join(', ');
      } else {
        field.value.text = value.toString();
      }
    }
    sort = data['sort'] as String? ?? sort;
    questions.add(question);
    if (questions.length > 3) questions.removeAt(0);
    message.clear();
    limit = 4;
  }

  void reset() {
    setState(() {
      message.clear();
      questions.clear();
      local = false;
      for (final c in fields.values) {
        c.clear();
      }
      sort = 'popular';
      notice = null;
      limit = 4;
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = CustomerScope.of(context);
    final menu = state.catalogue;
    final t = lang.t;
    final current = filters;
    final offline = state.failed || menu == null || menu.fromCache;
    final picks = offline || current == null
        ? <MenuItem>[]
        : current.matches(menu);
    return Directionality(
      textDirection: lang == Language.urdu
          ? TextDirection.rtl
          : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: Text(t('Smart AI Waiter', 'سمارٹ ویٹر', 'Smart AI Waiter')),
          actions: [
            TextButton.icon(
              key: const ValueKey('waiter-cart'),
              onPressed: () {
                state.selectTab(CustomerTab.cart);
                Navigator.pop(context);
              },
              icon: const Icon(Icons.shopping_bag_outlined),
              label: Text(
                '${state.cart.quantity}',
                semanticsLabel: t(
                  'Cart, ${state.cart.quantity}',
                  'کارٹ، ${state.cart.quantity}',
                  'Cart, ${state.cart.quantity}',
                ),
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 700),
              child: ListView(
                key: const ValueKey('waiter-results'),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
                children: [
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final l in Language.values)
                        ChoiceChip(
                          label: Text(
                            ['English', 'اردو', 'Roman Urdu'][l.index],
                          ),
                          selected: lang == l,
                          onSelected: (_) => setState(() => lang = l),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (questions.isEmpty)
                    Text(
                      t(
                        'What would you like?',
                        'آپ کیا کھانا پسند کریں گے؟',
                        'Aap kya khana pasand karein ge?',
                      ),
                      style: Theme.of(context).textTheme.headlineSmall,
                    )
                  else ...[
                    for (final question in questions)
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.gold.withValues(alpha: .12),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Text(question),
                        ),
                      ),
                    Text(
                      t(
                        'Refine these picks, or reset for a new search.',
                        'مزید بتائیں یا نئی تلاش کے لیے دوبارہ شروع کریں۔',
                        'Mazeed batain ya nayi talash ke liye reset karein.',
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    controller: message,
                    enabled: !busy,
                    maxLines: 3,
                    minLines: 1,
                    maxLength: 300,
                    decoration: InputDecoration(
                      hintText: t(
                        'Try chicken under PKR 900',
                        '۹۰۰ روپے تک چکن',
                        '900 rupay tak chicken',
                      ),
                      prefixIcon: const Icon(Icons.auto_awesome),
                    ),
                  ),
                  Text(
                    t(
                      'Ask sends this message to Groq. Leave out personal details. Filters work without AI.',
                      'سوال گروک کو بھیجا جاتا ہے۔ ذاتی معلومات نہ دیں۔ فلٹر الگ کام کرتے ہیں۔',
                      'Sawal Groq ko jata hai. Zaati maloomat na dein. Filters alag bhi chaltay hain.',
                    ),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 10),
                  ValueListenableBuilder(
                    valueListenable: message,
                    builder: (_, value, child) => FilledButton(
                      onPressed: busy || value.text.trim().isEmpty ? null : ask,
                      child: child!,
                    ),
                    child: Text(
                      t('Ask for suggestions', 'تجاویز لیں', 'Mashwara lein'),
                    ),
                  ),
                  if (busy) const LinearProgressIndicator(),
                  if (notice != null)
                    Semantics(
                      liveRegion: true,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Text(
                          local
                              ? t(
                                  '${notice == "limited" ? "AI limit reached" : "AI unavailable"}. I used basic menu filters. Please check them below.',
                                  'اے آئی دستیاب نہیں۔ مینو کے بنیادی فلٹر لگائے ہیں۔ نیچے دیکھیں۔',
                                  'AI dastiyab nahi. Menu ke basic filters lagaye hain. Neechay check karein.',
                                )
                              : switch (notice) {
                                  'denied' => t(
                                    'Sign in again to ask the waiter.',
                                    'سوال کے لیے دوبارہ لاگ ان کریں۔',
                                    'Sawal ke liye dobara login karein.',
                                  ),
                                  'ok' => t(
                                    'Check the filters I understood below.',
                                    'نیچے منتخب فلٹر دیکھیں۔',
                                    'Neechay filters check karein.',
                                  ),
                                  'limited' => t(
                                    'AI limit reached. Use filters or try later.',
                                    'حد پوری ہو گئی۔ فلٹر استعمال کریں۔',
                                    'AI limit poori hai. Filters istemal karein.',
                                  ),
                                  'clarify' => t(
                                    'Try a dish or price. Filters unchanged.',
                                    'کھانے کا نام یا قیمت لکھیں۔ فلٹر نہیں بدلے۔',
                                    'Khana ya qeemat likhein. Filters nahi badlay.',
                                  ),
                                  _ => t(
                                    'AI unavailable. Showing current filters only.',
                                    'اے آئی دستیاب نہیں۔ موجودہ فلٹر دکھائے گئے ہیں۔',
                                    'AI dastiyab nahi. Maujooda filters dikhaye hain.',
                                  ),
                                },
                          style: const TextStyle(color: AppTheme.gold),
                        ),
                      ),
                    ),
                  WaiterFilters(
                    lang: lang,
                    fields: fields,
                    sort: sort,
                    busy: busy,
                    reset: reset,
                    onChange: (key) => setState(() {
                      sort = key;
                      notice = null;
                      limit = 4;
                    }),
                  ),
                  if (state.loading)
                    const LinearProgressIndicator()
                  else if (offline) ...[
                    Text(
                      t(
                        'Reconnect for live recommendations.',
                        'مینو کے لیے دوبارہ رابطہ کریں۔',
                        'Live menu ke liye reconnect karein.',
                      ),
                    ),
                    OutlinedButton(
                      onPressed: state.load,
                      child: Text(
                        t('Retry', 'دوبارہ کوشش کریں', 'Dobara koshish karein'),
                      ),
                    ),
                  ] else if (current == null)
                    Text(
                      t(
                        'Check numeric filters.',
                        'اعداد درست کریں۔',
                        'Numbers check karein.',
                      ),
                    )
                  else if (picks.isEmpty)
                    Text(
                      t(
                        'No matches with published information. Try fewer filters.',
                        'کوئی نتیجہ نہیں۔ فلٹر کم کریں۔',
                        'Koi match nahi. Filters kam karein.',
                      ),
                    )
                  else ...[
                    if (questions.isNotEmpty && (notice == 'ok' || local))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          t(
                            'I’d start with ${picks.first.name}. It matches the filters above.',
                            'میری تجویز ${picks.first.name} ہے۔ یہ آپ کے فلٹر کے مطابق ہے۔',
                            'Meri tajweez ${picks.first.name} hai. Yeh aap ke filters se milta hai.',
                          ),
                        ),
                      ),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        t(
                          'Live matches · ${picks.length}',
                          'موجودہ انتخاب · ${picks.length}',
                          'Menu se ${picks.length} intikhab',
                        ),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    if (!menu.restaurant.orderingEnabled)
                      Text(
                        t(
                          'Ordering is paused.',
                          'آرڈر بند ہیں۔',
                          'Ordering band hai.',
                        ),
                      ),
                    const SizedBox(height: 12),
                    for (final item in picks.take(limit))
                      DishPick(
                        key: ValueKey(item.id),
                        item: item,
                        filters: current,
                        language: lang,
                      ),
                    if (picks.length > limit)
                      OutlinedButton(
                        onPressed: () => setState(() => limit += 4),
                        child: Text(t('Show more', 'مزید', 'Aur dikhain')),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
