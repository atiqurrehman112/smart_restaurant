import 'package:material_ui/material_ui.dart';

import '../catalog/models/menu_models.dart';
import 'recommendations.dart';
import '../catalog/widgets/money_input.dart';

class PreferenceEditor extends StatefulWidget {
  const PreferenceEditor({
    super.key,
    required this.language,
    required this.initial,
    required this.onCancel,
    required this.onApply,
  });
  final Language language;
  final Preferences initial;
  final VoidCallback onCancel;
  final ValueChanged<Preferences>? onApply;
  @override
  State<PreferenceEditor> createState() => _PreferenceEditorState();
}

class _PreferenceEditorState extends State<PreferenceEditor> {
  late String sort = widget.initial.sort;
  late final fields = {
    'term': TextEditingController(text: widget.initial.term),
    'avoid': TextEditingController(text: widget.initial.avoid),
    'budget': TextEditingController(
      text: widget.initial.budget == null
          ? ''
          : editMoney(widget.initial.budget!),
    ),
    for (final key in Nutrition.metrics)
      key: TextEditingController(text: widget.initial.limits[key]?.toString()),
  };
  Preferences? get criteria {
    final budget = westernDigits(fields['budget']!.text);
    final amount = parsePaisa(budget);
    if (budget.isNotEmpty && amount == null) return null;
    final limits = <String, num>{};
    for (final key in Nutrition.metrics) {
      final raw = westernDigits(fields[key]!.text);
      if (raw.isEmpty) continue;
      final value = num.tryParse(raw);
      if (value == null ||
          !value.isFinite ||
          value < 0 ||
          value > 10000 ||
          !RegExp(r'^\d+(\.\d+)?$').hasMatch(raw)) {
        return null;
      }
      limits[key] = value;
    }
    return Preferences(
      term: fields['term']!.text.trim(),
      avoid: fields['avoid']!.text.trim(),
      budget: amount,
      limits: limits,
      sort: sort,
    );
  }

  @override
  void dispose() {
    for (final c in fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.language.t;
    final value = criteria;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            icon: const Icon(Icons.arrow_back),
            onPressed: widget.onCancel,
            label: Text(t('Back to chat', 'واپس', 'Wapas')),
          ),
        ),
        WaiterFilters(
          fields: fields,
          onChange: (s) => setState(() => sort = s),
          reset: () => setState(() {
            sort = 'popular';
            for (final field in fields.values) {
              field.clear();
            }
          }),
          sort: sort,
          lang: widget.language,
          busy: false,
        ),
        if (value == null)
          Text(
            t(
              'Check numeric values.',
              'اعداد درست کریں۔',
              'Numbers check karein.',
            ),
          ),
        FilledButton(
          onPressed: value == null || widget.onApply == null
              ? null
              : () => widget.onApply!(value),
          child: Text(
            t('Show matches in chat', 'نتائج دکھائیں', 'Chat mein dikhain'),
          ),
        ),
      ],
    );
  }
}

class WaiterFilters extends StatelessWidget {
  const WaiterFilters({
    super.key,
    required this.fields,
    required this.onChange,
    required this.reset,
    required this.sort,
    required this.lang,
    required this.busy,
  });
  final Map<String, TextEditingController> fields;
  final ValueChanged<String> onChange;
  final VoidCallback reset;
  final String sort;
  final Language lang;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final t = lang.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          initiallyExpanded: true,
          title: Text(t('Your filters', 'آپ کے فلٹر', 'Aap ke filters')),
          subtitle: Text(
            [
              lang.label(sort),
              for (final f in fields.entries)
                if (f.value.text.isNotEmpty) '${label(f.key)} ${f.value.text}',
            ].join(' · '),
          ),
          children: [
            LayoutBuilder(
              builder: (context, b) => Wrap(
                spacing: 10,
                runSpacing: 12,
                children: [
                  for (final f in fields.entries)
                    SizedBox(
                      width: b.maxWidth < 400
                          ? b.maxWidth
                          : (b.maxWidth - 12) / 2,
                      child: TextField(
                        controller: f.value,
                        maxLength: f.key == 'avoid'
                            ? 210
                            : f.key == 'term'
                            ? 40
                            : 12,
                        enabled: !busy,
                        decoration: InputDecoration(
                          labelText: label(f.key),
                          counterText: '',
                        ),
                        keyboardType: ['term', 'avoid'].contains(f.key)
                            ? TextInputType.text
                            : const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                        onChanged: (_) => onChange(sort),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
        ),
        Wrap(
          spacing: 8,
          children: [
            for (final key in [
              'popular',
              'price',
              'protein',
              'calories',
              'weight',
            ])
              ChoiceChip(
                selected: sort == key,
                label: Text(lang.label(key)),
                onSelected: busy ? null : (_) => onChange(key),
              ),
            TextButton(
              onPressed: busy ? null : reset,
              child: Text(t('Reset', 'دوبارہ', 'Reset')),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(
            t(
              'Budget per selection before charges. Missing data is excluded from nutrition filters. Confirm allergies with staff.',
              'بجٹ فی انتخاب ہے۔ اضافی چارجز الگ ہیں۔ نامعلوم غذائی معلومات فلٹر سے خارج ہیں۔ الرجی کی تصدیق عملے سے کریں۔',
              'Budget har selection ka hai. Charges alag hain. Na-maloom ghizai data filter se bahar hai. Allergy staff se check karein.',
            ),
          ),
        ),
      ],
    );
  }

  String label(String key) {
    final metric = Nutrition.metrics.contains(key);
    if (!metric) return lang.label(key);
    return '${lang.label(key)} ${['protein', 'weight'].contains(key) ? '≥' : '≤'} ${key == 'calories' ? 'kcal' : 'g'}';
  }
}
