import '../../auth/widgets/staff_access.dart';

import 'package:material_ui/material_ui.dart';

import '../data/menu_codec.dart';
import '../models/menu_models.dart';
import '../widgets/money_input.dart';
import 'menu_option_dialog.dart';

class MenuItemEditor extends StatefulWidget {
  const MenuItemEditor({
    super.key,
    required this.restaurantId,
    required this.categories,
    this.item,
  });
  final String restaurantId;
  final List<MenuCategory> categories;
  final MenuItem? item;
  @override
  State<MenuItemEditor> createState() => _MenuItemEditorState();
}

class _MenuItemEditorState extends State<MenuItemEditor> {
  late final _facts = {
    for (final name in [...Nutrition.metrics, 'ingredients', 'allergens'])
      name: TextEditingController(
        text: widget.item?.nutrition.toMap()[name]?.toString() ?? '',
      ),
  };
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.item?.name ?? '');
  late final _description = TextEditingController(
    text: widget.item?.description ?? '',
  );
  late final _price = TextEditingController(
    text: editMoney(widget.item?.priceMinor ?? 0),
  );
  late final _minutes = TextEditingController(
    text: '${widget.item?.preparationMinutes ?? 20}',
  );
  late String? _category =
      widget.categories.any(
        (c) => c.id == widget.item?.categoryId && !c.archived,
      )
      ? widget.item?.categoryId
      : null;
  late String _image =
      widget.item?.imageAsset ?? 'assets/images/food/burgers.jpg';
  late bool _available = widget.item?.available ?? true,
      _featured = widget.item?.featured ?? false,
      _popular = widget.item?.popular ?? false,
      _special = widget.item?.chefSpecial ?? false,
      _archived = widget.item?.archived ?? false;
  late final List<MenuOption> _options = [...?widget.item?.options];
  @override
  void dispose() {
    for (final field in _facts.values) {
      field.dispose();
    }
    _name.dispose();
    _description.dispose();
    _price.dispose();
    _minutes.dispose();
    super.dispose();
  }

  Future<void> _editOption([MenuOption? old]) async {
    final result = await showDialog<MenuOption>(
      context: context,
      useRootNavigator: false,
      builder: (context) => StaffAccess(
        restaurantId: widget.restaurantId,
        child: MenuOptionDialog(option: old),
      ),
    );
    if (result != null && mounted) {
      setState(() {
        _options.removeWhere((o) => o.id == result.id);
        _options.add(result);
      });
    }
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    final item = MenuItem(
      id: widget.item?.id ?? 'dish-${DateTime.now().microsecondsSinceEpoch}',
      restaurantId: widget.restaurantId,
      categoryId: _category!,
      name: _name.text.trim(),
      description: _description.text.trim(),
      priceMinor: parsePaisa(_price.text)!,
      imageAsset: _image,
      preparationMinutes: int.parse(_minutes.text),
      available: _available,
      featured: _featured,
      popular: _popular,
      chefSpecial: _special,
      archived: _archived,
      options: _options,
    );
    final facts = {
      for (final e in _facts.entries)
        if (e.value.text.trim().isNotEmpty)
          e.key: Nutrition.metrics.contains(e.key)
              ? num.parse(e.value.text.trim())
              : e.value.text.trim(),
    };
    Navigator.pop(context, <String, dynamic>{
      ...itemToMap(item),
      if (facts.isNotEmpty || widget.item?.nutrition.toMap().isNotEmpty == true)
        'nutrition': facts,
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.item == null ? 'Add menu item' : 'Edit menu item'),
    ),
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _name,
                  maxLength: 80,
                  decoration: const InputDecoration(labelText: 'Dish name'),
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Enter a name.' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _description,
                  maxLength: 400,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(labelText: 'Description'),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Enter a description.'
                      : null,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: _category,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: [
                    for (final c in widget.categories.where((c) => !c.archived))
                      DropdownMenuItem(value: c.id, child: Text(c.name)),
                  ],
                  onChanged: (v) => setState(() => _category = v),
                  validator: (v) =>
                      v == null ? 'Choose an active category.' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _price,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Base price (PKR)',
                  ),
                  validator: (v) =>
                      parsePaisa(v ?? '') == null || parsePaisa(v!)! > 100000000
                      ? 'Enter 0–1,000,000 PKR with up to 2 decimal places.'
                      : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _minutes,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Preparation estimate (minutes)',
                  ),
                  validator: (v) {
                    final n = int.tryParse(v ?? '');
                    return n == null || n < 1 || n > 180
                        ? 'Use 1–180 minutes.'
                        : null;
                  },
                ),
                const SizedBox(height: 20),
                ExpansionTile(
                  title: const Text('Nutrition & allergens'),
                  subtitle: const Text(
                    'Per base serving. Leave unknowns blank.',
                  ),
                  maintainState: true,
                  children: [
                    for (final entry in const {
                      'calories': 'Calories (kcal)',
                      'protein': 'Protein (g)',
                      'carbs': 'Carbohydrates (g)',
                      'fat': 'Fat (g)',
                      'weight': 'Serving weight (g)',
                      'ingredients': 'Ingredients',
                      'allergens': 'Allergens',
                    }.entries)
                      TextFormField(
                        controller: _facts[entry.key],
                        decoration: InputDecoration(labelText: entry.value),
                        keyboardType: Nutrition.metrics.contains(entry.key)
                            ? const TextInputType.numberWithOptions(
                                decimal: true,
                              )
                            : TextInputType.text,
                        maxLength: Nutrition.metrics.contains(entry.key)
                            ? 10
                            : entry.key == 'ingredients'
                            ? 600
                            : 300,
                        validator: (v) {
                          if (!Nutrition.metrics.contains(entry.key) ||
                              v == null ||
                              v.trim().isEmpty) {
                            return null;
                          }
                          final n = num.tryParse(v.trim());
                          return n == null ||
                                  !n.isFinite ||
                                  n < 0 ||
                                  n > 10000 ||
                                  entry.key == 'weight' && n == 0
                              ? 'Enter a valid amount up to 10000.'
                              : null;
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: Image.asset(_image, height: 200, fit: BoxFit.cover),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _image,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Bundled image'),
                  items: [
                    for (final name in [
                      'burgers',
                      'pizza',
                      'pasta',
                      'grill',
                      'pakistani',
                      'starters',
                      'drinks',
                      'desserts',
                    ])
                      DropdownMenuItem(
                        value: 'assets/images/food/$name.jpg',
                        child: Text(name),
                      ),
                  ],
                  onChanged: (v) => setState(() => _image = v!),
                ),
                SwitchListTile(
                  title: const Text('Available'),
                  value: _available,
                  onChanged: (v) => setState(() => _available = v),
                ),
                SwitchListTile(
                  title: const Text('Featured'),
                  value: _featured,
                  onChanged: (v) => setState(() => _featured = v),
                ),
                SwitchListTile(
                  title: const Text('Popular'),
                  value: _popular,
                  onChanged: (v) => setState(() => _popular = v),
                ),
                SwitchListTile(
                  title: const Text("Chef's special"),
                  value: _special,
                  onChanged: (v) => setState(() => _special = v),
                ),
                SwitchListTile(
                  title: const Text('Archived'),
                  subtitle: const Text(
                    'Hidden from customers; existing order snapshots are retained.',
                  ),
                  value: _archived,
                  onChanged: (v) => setState(() => _archived = v),
                ),
                const SizedBox(height: 16),
                Text(
                  'Sizes and add-ons',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                for (final option in _options)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${option.name} · ${option.kind.name}'),
                    subtitle: Text(
                      '${formatMoney(option.priceDeltaMinor)} · ${option.available ? 'Available' : 'Unavailable'}',
                    ),
                    onTap: () => _editOption(option),
                    trailing: IconButton(
                      tooltip: 'Remove ${option.name}',
                      onPressed: () => setState(() => _options.remove(option)),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ),
                OutlinedButton(
                  onPressed: _options.length >= 20 ? null : _editOption,
                  child: const Text('Add size or extra'),
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _save,
                  child: const Text('Save menu item'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
