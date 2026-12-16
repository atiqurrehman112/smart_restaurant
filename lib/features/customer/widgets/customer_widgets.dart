import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../customer_scope.dart';

class SectionHeading extends StatelessWidget {
  const SectionHeading(this.title, {super.key, this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 16,
      runSpacing: 8,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(fontSize: 21),
          ),
        ),
        if (action != null)
          TextButton(onPressed: onAction, child: Text(action!)),
      ],
    ),
  );
}

class CustomerMessage extends StatelessWidget {
  const CustomerMessage({
    super.key,
    required this.title,
    required this.message,
    this.icon = Icons.restaurant_menu_rounded,
    this.action,
    this.onAction,
  });
  final String title;
  final String message;
  final IconData icon;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 48),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: AppTheme.gold),
            const SizedBox(height: 20),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            if (action != null) ...[
              const SizedBox(height: 24),
              FilledButton(onPressed: onAction, child: Text(action!)),
            ],
          ],
        ),
      ),
    ),
  );
}

class MenuSearchField extends StatefulWidget {
  const MenuSearchField({super.key});
  @override
  State<MenuSearchField> createState() => _MenuSearchFieldState();
}

class _MenuSearchFieldState extends State<MenuSearchField> {
  final _text = TextEditingController();
  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = CustomerScope.of(context);
    if (_text.text != state.query) {
      _text.value = TextEditingValue(
        text: state.query,
        selection: TextSelection.collapsed(offset: state.query.length),
      );
    }
    return TextField(
      controller: _text,
      onChanged: state.search,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        filled: true,
        fillColor: AppTheme.surface,
        contentPadding: const EdgeInsets.symmetric(vertical: 13),
        enabledBorder: OutlineInputBorder(
          borderSide: BorderSide.none,
          borderRadius: BorderRadius.circular(15),
        ),
        labelText: 'Search the menu',
        hintText: 'Biryani, burgers, something sweet…',
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: state.query.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                onPressed: () => state.search(''),
                icon: const Icon(Icons.close_rounded),
              ),
      ),
    );
  }
}

const categoryIcons = <String, IconData>{
  'burgers': Icons.lunch_dining_outlined,
  'pizza': Icons.local_pizza_outlined,
  'pasta': Icons.dinner_dining_outlined,
  'grill': Icons.outdoor_grill_outlined,
  'pakistani': Icons.rice_bowl_outlined,
  'starters': Icons.tapas_outlined,
  'drinks': Icons.local_drink_outlined,
  'desserts': Icons.cake_outlined,
};

class CategorySelector extends StatelessWidget {
  const CategorySelector({super.key, this.browse = false});
  final bool browse;
  @override
  Widget build(BuildContext context) {
    final state = CustomerScope.of(context);
    final chips = <Widget>[
      if (!browse)
        ChoiceChip(
          label: const Text('All dishes'),
          selected: state.categoryId == null,
          onSelected: (_) => state.filterCategory(null),
        ),
      for (final category in state.catalogue!.categories)
        ChoiceChip(
          label: Text(category.name),
          avatar: Icon(
            categoryIcons[category.id] ?? Icons.restaurant_outlined,
            size: 20,
          ),
          selected: !browse && state.categoryId == category.id,
          showCheckmark: false,
          onSelected: (_) => browse
              ? state.browse(category: category.id)
              : state.filterCategory(category.id),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        ),
    ];
    if (MediaQuery.sizeOf(context).width >= 800) {
      return Wrap(spacing: 8, runSpacing: 4, children: chips);
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(spacing: 8, children: chips),
    );
  }
}

class QuantityStepper extends StatelessWidget {
  const QuantityStepper({
    super.key,
    required this.quantity,
    required this.onDecrease,
    required this.onIncrease,
  });
  final int quantity;
  final VoidCallback? onDecrease;
  final VoidCallback? onIncrease;
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Quantity $quantity',
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: AppTheme.gold.withValues(alpha: .07),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            onPressed: onDecrease,
            tooltip: 'Decrease quantity',
            icon: const Icon(Icons.remove_rounded),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              '$quantity',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          IconButton(
            onPressed: onIncrease,
            tooltip: 'Increase quantity',
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
    ),
  );
}
