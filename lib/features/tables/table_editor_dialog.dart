import 'package:material_ui/material_ui.dart';

import 'models/table_models.dart';

class TableEditValues {
  const TableEditValues(this.label, this.capacity, this.active);
  final String label;
  final int capacity;
  final bool active;
}

class TableEditorDialog extends StatefulWidget {
  const TableEditorDialog({super.key, this.table});
  final RestaurantTable? table;
  @override
  State<TableEditorDialog> createState() => _TableEditorDialogState();
}

class _TableEditorDialogState extends State<TableEditorDialog> {
  final _form = GlobalKey<FormState>();
  late final _label = TextEditingController(text: widget.table?.label ?? '');
  late final _capacity = TextEditingController(
    text: '${widget.table?.capacity ?? 4}',
  );
  late bool _active = widget.table?.active ?? true;
  @override
  void dispose() {
    _label.dispose();
    _capacity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.table == null ? 'Add table' : 'Edit table'),
    content: SizedBox(
      width: 400,
      child: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _label,
                maxLength: 40,
                decoration: const InputDecoration(labelText: 'Table label'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter a table label.'
                    : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _capacity,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Capacity (1–20)'),
                validator: (value) {
                  final n = int.tryParse(value ?? '');
                  return n == null || n < 1 || n > 20
                      ? 'Use a whole number from 1 to 20.'
                      : null;
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Active'),
                subtitle: const Text(
                  'Deactivation revokes existing sessions. Reactivation does not restore them.',
                ),
                value: _active,
                onChanged: (value) => setState(() => _active = value),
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
              TableEditValues(
                _label.text.trim(),
                int.parse(_capacity.text),
                _active,
              ),
            );
          }
        },
        child: const Text('Save table'),
      ),
    ],
  );
}
