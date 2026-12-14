import 'package:material_ui/material_ui.dart';

import '../../auth/auth_scope.dart';
import '../../auth/widgets/staff_access.dart';
import '../../orders/commerce_scope.dart';
import '../data/menu_admin_repository.dart';
import '../models/menu_models.dart';
import '../widgets/money_input.dart';
import 'menu_item_editor.dart';

class AdminMenuPage extends StatefulWidget {
  const AdminMenuPage({super.key});
  @override
  State<AdminMenuPage> createState() => _AdminMenuPageState();
}

class _AdminMenuPageState extends State<AdminMenuPage> {
  AdminMenu? _data;
  bool _started = false, _busy = false;
  String _query = '', _filter = 'all';
  String? _error;
  MenuAdminRepository? get _repository => CommerceScope.of(context).menuAdmin;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _load();
    }
  }

  Future<void> _load() async {
    if (_repository == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final data = await _repository!.load(
        AuthScope.of(context).account!.restaurantId!,
      );
      if (mounted) setState(() => _data = data);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'The live menu could not be loaded. Check the emulator connection and restaurant assignment.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      if (mounted) {
        setState(() => _busy = false);
        await _load();
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'Save rejected. Check fields, prices, active category and your administrator access.';
        });
      }
    }
  }

  Future<void> _item([MenuItem? item]) async {
    final restaurantId = AuthScope.of(context).account!.restaurantId!;
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (context) => StaffAccess(
          restaurantId: restaurantId,
          child: MenuItemEditor(
            restaurantId: restaurantId,
            categories: _data!.categories,
            item: item,
          ),
        ),
      ),
    );
    if (result != null && mounted) {
      await _save(() => _repository!.saveItem(result));
    }
  }

  Future<void> _category([MenuCategory? category]) async {
    final restaurantId = AuthScope.of(context).account!.restaurantId!;
    final value = await showDialog<Map<String, dynamic>>(
      context: context,
      useRootNavigator: false,
      builder: (context) => StaffAccess(
        restaurantId: restaurantId,
        child: _CategoryDialog(category: category),
      ),
    );
    if (value != null && mounted) {
      await _save(() => _repository!.saveCategory(value));
    }
  }

  Future<void> _settings() async {
    final restaurantId = AuthScope.of(context).account!.restaurantId!;
    final value = await showDialog<Map<String, dynamic>>(
      context: context,
      useRootNavigator: false,
      builder: (context) => StaffAccess(
        restaurantId: restaurantId,
        child: _SettingsDialog(settings: _data!.settings),
      ),
    );
    if (value != null && mounted) {
      await _save(() => _repository!.saveSettings(value));
    }
  }

  @override
  Widget build(BuildContext context) {
    final items =
        _data?.items
            .where(
              (item) =>
                  item.name.toLowerCase().contains(_query.toLowerCase()) &&
                  switch (_filter) {
                    'available' => item.available && !item.archived,
                    'unavailable' => !item.available && !item.archived,
                    'archived' => item.archived,
                    _ => true,
                  },
            )
            .toList() ??
        [];
    return Scaffold(
      appBar: AppBar(title: const Text('Menu Management')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Live restaurant menu · prices are stored in integer paisa. Image uploads are deferred.',
                ),
                if (_busy) const LinearProgressIndicator(),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(_error!),
                  ),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    FilledButton(
                      onPressed: _busy || _data == null ? null : _item,
                      child: const Text('Add dish'),
                    ),
                    OutlinedButton(
                      onPressed: _busy || _data == null ? null : _category,
                      child: const Text('Add category'),
                    ),
                    OutlinedButton(
                      onPressed: _busy || _data == null ? null : _settings,
                      child: const Text('Ordering settings'),
                    ),
                    TextButton(
                      onPressed: _busy ? null : _load,
                      child: const Text('Refresh menu'),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in _data?.categories ?? <MenuCategory>[])
                      ActionChip(
                        label: Text(
                          '${c.name}${c.archived ? ' · Archived' : ''}',
                        ),
                        onPressed: _busy ? null : () => _category(c),
                      ),
                  ],
                ),
                const SizedBox(height: 24),
                TextField(
                  decoration: const InputDecoration(
                    labelText: 'Search menu items',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final filter in [
                      'all',
                      'available',
                      'unavailable',
                      'archived',
                    ])
                      ChoiceChip(
                        label: Text(filter),
                        selected: _filter == filter,
                        onSelected: (_) => setState(() => _filter = filter),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                if (!_busy && items.isEmpty)
                  const Text(
                    'No matching dishes. Add a dish or change your filters.',
                  ),
                LayoutBuilder(
                  builder: (context, size) => Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    children: [
                      for (final item in items)
                        SizedBox(
                          width: size.maxWidth < 650
                              ? size.maxWidth
                              : (size.maxWidth - 16) / 2,
                          child: Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(16),
                                    child: Image.asset(
                                      item.imageAsset,
                                      cacheWidth: 720,
                                      height: 160,
                                      width: double.infinity,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    item.name,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge,
                                  ),
                                  Text(
                                    '${formatMoney(item.priceMinor)} · ${item.preparationMinutes} min estimate',
                                  ),
                                  Text(
                                    item.archived
                                        ? 'Archived'
                                        : item.available
                                        ? 'Available'
                                        : 'Unavailable',
                                  ),
                                  TextButton(
                                    onPressed: _busy ? null : () => _item(item),
                                    child: Text('Edit ${item.name}'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoryDialog extends StatefulWidget {
  const _CategoryDialog({this.category});
  final MenuCategory? category;
  @override
  State<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<_CategoryDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.category?.name ?? '');
  late final _sort = TextEditingController(
    text: '${widget.category?.sortOrder ?? 0}',
  );
  late bool _archived = widget.category?.archived ?? false;
  @override
  void dispose() {
    _name.dispose();
    _sort.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Manage category'),
    content: SizedBox(
      width: 420,
      child: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _name,
                maxLength: 60,
                decoration: const InputDecoration(labelText: 'Category name'),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Enter a name.' : null,
              ),
              TextFormField(
                controller: _sort,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Display order (0–999)',
                ),
                validator: (v) {
                  final n = int.tryParse(v ?? '');
                  return n == null || n < 0 || n > 999 ? 'Use 0–999.' : null;
                },
              ),
              SwitchListTile(
                title: const Text('Archived'),
                subtitle: const Text(
                  'Hides the category and prevents ordering its dishes.',
                ),
                value: _archived,
                onChanged: (v) => setState(() => _archived = v),
              ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (_form.currentState!.validate()) {
            Navigator.pop(context, {
              'id':
                  widget.category?.id ??
                  'category-${DateTime.now().microsecondsSinceEpoch}',
              'name': _name.text.trim(),
              'sortOrder': int.parse(_sort.text),
              'archived': _archived,
            });
          }
        },
        child: const Text('Save category'),
      ),
    ],
  );
}

class _SettingsDialog extends StatefulWidget {
  const _SettingsDialog({required this.settings});
  final Map<String, dynamic> settings;
  @override
  State<_SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<_SettingsDialog> {
  final _form = GlobalKey<FormState>();
  late final _charges = TextEditingController(
    text: editMoney(widget.settings['chargesMinor'] as int),
  );
  late bool _enabled = widget.settings['enabled'] as bool;
  @override
  void dispose() {
    _charges.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Ordering settings'),
    content: SizedBox(
      width: 420,
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Currency: PKR · Payment at restaurant only'),
            TextFormField(
              controller: _charges,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Per-order charges (PKR)',
              ),
              validator: (v) =>
                  parsePaisa(v ?? '') == null || parsePaisa(v!)! > 10000000
                  ? 'Use 0–100,000 PKR.'
                  : null,
            ),
            SwitchListTile(
              title: const Text('Accept new orders'),
              value: _enabled,
              onChanged: (v) => setState(() => _enabled = v),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (_form.currentState!.validate()) {
            Navigator.pop(context, {
              'enabled': _enabled,
              'currency': 'PKR',
              'chargesMinor': parsePaisa(_charges.text)!,
            });
          }
        },
        child: const Text('Save settings'),
      ),
    ],
  );
}
