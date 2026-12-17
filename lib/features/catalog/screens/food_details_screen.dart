import 'package:material_ui/material_ui.dart';

import '../../smart_waiter/recommendations.dart';
import '../../smart_waiter/waiter_page.dart';
import '../../../core/theme/app_theme.dart';
import '../../cart/cart_controller.dart';
import '../../cart/cart_item.dart';
import '../../customer/customer_controller.dart';
import '../../customer/customer_scope.dart';
import '../../customer/widgets/customer_widgets.dart';
import '../models/menu_models.dart';
import '../widgets/food_widgets.dart';

class FoodDetailsScreen extends StatefulWidget {
  const FoodDetailsScreen({super.key, required this.arguments});
  final FoodDetailsArguments arguments;
  @override
  State<FoodDetailsScreen> createState() => _FoodDetailsScreenState();
}

class _FoodDetailsScreenState extends State<FoodDetailsScreen> {
  final _notes = TextEditingController();
  final Set<String> _addOns = {};
  String? _sizeId;
  int _quantity = 1;
  String? _error;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final line = CustomerScope.of(context).cart
        .entry(widget.arguments.editingId ?? '');
    if (line != null) {
      _quantity = line.quantity;
      _sizeId = line.size?.id;
      _addOns.addAll(line.addOns.map((option) => option.id));
      _notes.text = line.notes;
    }
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  void _save(MenuItem item) {
    final state = CustomerScope.of(context);
    try {
      state.cart.save(
        itemId: item.id,
        quantity: _quantity,
        sizeId: _sizeId,
        addOnIds: _addOns,
        notes: _notes.text,
        editingId: widget.arguments.editingId,
      );
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            widget.arguments.editingId == null
                ? 'Added to your cart'
                : 'Cart updated',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    } on CartValidationException catch (error) {
      setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = CustomerScope.of(context);
    final item = state.catalogue?.item(widget.arguments.itemId);
    final cart = state.cart;
    return Scaffold(
      floatingActionButton: const WaiterButton(),
      appBar: AppBar(
        title: const Text('Dish details'),
        actions: [
          TextButton.icon(
            onPressed: () {
              state.selectTab(CustomerTab.cart);
              Navigator.of(context).pop();
            },
            icon: const Icon(Icons.shopping_bag_outlined),
            label: Text('Cart (${cart.quantity})'),
          ),
          const SizedBox(width: 12),
        ],
      ),
      bottomNavigationBar: item == null || !_dock
          ? null
          : SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                child: _action(item, cart),
              ),
            ),
      body: SafeArea(
        child: item == null
            ? const CustomerMessage(
                title: 'Dish not found',
                message: 'This dish is no longer on the menu.',
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 92),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1160),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final photo = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(24),
                              child: AspectRatio(
                                aspectRatio: constraints.maxWidth >= 850
                                    ? 1.18
                                    : 1.82,
                                child: FoodPhoto(asset: item.imageAsset),
                              ),
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'Illustrative serving suggestion',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.muted,
                              ),
                            ),
                          ],
                        );
                        final content = _content(item, cart);
                        return constraints.maxWidth >= 850
                            ? Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: photo),
                                  const SizedBox(width: 40),
                                  Expanded(child: content),
                                ],
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  photo,
                                  const SizedBox(height: 18),
                                  content,
                                ],
                              );
                      },
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _content(MenuItem item, CartController cart) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          item.name,
          style: Theme.of(context).textTheme.headlineMedium
              ?.copyWith(fontSize: 26),
        ),
        const SizedBox(height: 14),
        Text(item.description, style: Theme.of(context).textTheme.bodyLarge),
        if (item.nutrition.toMap().isNotEmpty) NutritionPanel(item: item),
        const SizedBox(height: 18),
        Wrap(
          spacing: 20,
          runSpacing: 8,
          children: [
            Text(
              cart.money(item.priceMinor),
              style: const TextStyle(
                color: AppTheme.gold,
                fontSize: 21,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text('About ${item.preparationMinutes} min'),
          ],
        ),
        if (item.sizes.isNotEmpty) ...[
          const SizedBox(height: 28),
          const SectionHeading('Choose your size'),

          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final option in item.sizes)
                ChoiceChip(
                  label: Text(_optionLabel(option, cart)),
                  selected: _sizeId == option.id,
                  onSelected: item.available && option.available
                      ? (_) => setState(() {
                          _sizeId = option.id;
                          _error = null;
                        })
                      : null,
                  padding: const EdgeInsets.all(6),
                ),
            ],
          ),
        ],
        if (item.addOns.isNotEmpty) ...[
          const SizedBox(height: 28),
          const SectionHeading('Make it yours'),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final option in item.addOns)
                FilterChip(
                  label: Text(_optionLabel(option, cart)),
                  selected: _addOns.contains(option.id),
                  onSelected: item.available && option.available
                      ? (selected) => setState(() {
                          selected
                              ? _addOns.add(option.id)
                              : _addOns.remove(option.id);
                          _error = null;
                        })
                      : null,
                  padding: const EdgeInsets.all(6),
                ),
            ],
          ),
        ],
        const SizedBox(height: 28),
        const SectionHeading('Quantity'),
        Align(
          alignment: Alignment.centerLeft,
          child: QuantityStepper(
            quantity: _quantity,
            onDecrease: item.available && _quantity > 1
                ? () => setState(() => _quantity--)
                : null,
            onIncrease: item.available && _quantity < CartController.maxQuantity
                ? () => setState(() => _quantity++)
                : null,
          ),
        ),
        const SizedBox(height: 24),
        TextField(
          controller: _notes,
          enabled: item.available,
          maxLength: CartController.maxNotesLength,
          minLines: 1,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'Special instructions (optional)',
            hintText: 'E.g. no onions',
          ),
        ),
        const SizedBox(height: 16),
        if (!_dock) _action(item, cart),
      ],
    );
  }

  bool get _dock =>
      MediaQuery.viewInsetsOf(context).bottom == 0 &&
      MediaQuery.sizeOf(context).width < 850 &&
      MediaQuery.sizeOf(context).height > 520 &&
      MediaQuery.textScalerOf(context).scale(16) < 25;
  Widget _action(MenuItem item, CartController cart) {
    final total =
        (item.priceMinor +
            item.options
                .where(
                  (option) =>
                      option.id == _sizeId || _addOns.contains(option.id),
                )
                .fold<int>(
                  0,
                  (price, option) => price + option.priceDeltaMinor,
                )) *
        _quantity;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null)
          Semantics(
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ),
        FilledButton(
          onPressed: item.available ? () => _save(item) : null,
          child: Text(
            item.available
                ? '${widget.arguments.editingId == null ? 'Add to cart' : 'Save changes'} · ${cart.money(total)}'
                : 'Currently unavailable',
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }

  String _optionLabel(MenuOption option, CartController cart) =>
      '${option.name} · ${!option.available
          ? 'Unavailable'
          : option.priceDeltaMinor == 0
          ? 'Included'
          : '+${cart.money(option.priceDeltaMinor)}'}';
}
