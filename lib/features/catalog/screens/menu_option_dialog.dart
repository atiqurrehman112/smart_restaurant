import 'package:material_ui/material_ui.dart';

import '../models/menu_models.dart';
import '../widgets/money_input.dart';

class MenuOptionDialog extends StatefulWidget {
  const MenuOptionDialog({super.key, this.option});
  final MenuOption? option;
  @override
  State<MenuOptionDialog> createState() => _MenuOptionDialogState();
}

class _MenuOptionDialogState extends State<MenuOptionDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.option?.name ?? '');
  late final _price = TextEditingController(
    text: editMoney(widget.option?.priceDeltaMinor ?? 0),
  );
  late MenuOptionKind _kind = widget.option?.kind ?? MenuOptionKind.addOn;
  late bool _available = widget.option?.available ?? true;
  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Size or add-on'),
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
                decoration: const InputDecoration(labelText: 'Option name'),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Enter a name.' : null,
              ),
              DropdownButtonFormField<MenuOptionKind>(
                initialValue: _kind,
                items: [
                  for (final kind in MenuOptionKind.values)
                    DropdownMenuItem(
                      value: kind,
                      child: Text(
                        kind == MenuOptionKind.size
                            ? 'Size (one selection)'
                            : 'Add-on (optional)',
                      ),
                    ),
                ],
                onChanged: (v) => setState(() => _kind = v!),
                decoration: const InputDecoration(labelText: 'Option type'),
              ),
              TextFormField(
                controller: _price,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Extra price (PKR)',
                ),
                validator: (v) =>
                    parsePaisa(v ?? '') == null || parsePaisa(v!)! > 10000000
                    ? 'Use a price from 0 to 100,000 PKR, up to 2 decimal places.'
                    : null,
              ),
              SwitchListTile(
                title: const Text('Available'),
                value: _available,
                onChanged: (v) => setState(() => _available = v),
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
            Navigator.pop(
              context,
              MenuOption(
                id:
                    widget.option?.id ??
                    'option-${DateTime.now().microsecondsSinceEpoch}',
                name: _name.text.trim(),
                kind: _kind,
                priceDeltaMinor: parsePaisa(_price.text)!,
                available: _available,
              ),
            );
          }
        },
        child: const Text('Save option'),
      ),
    ],
  );
}
