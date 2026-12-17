import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../catalog/widgets/food_widgets.dart';
import '../customer/customer_scope.dart';
import '../tables/table_scope.dart';
import '../customer/widgets/customer_widgets.dart';
import 'cart_controller.dart';
import 'cart_item.dart';

class CartPage extends StatelessWidget {
  const CartPage({super.key});
  @override
  Widget build(BuildContext context) {
    final state = CustomerScope.of(context);
    final cart = state.cart;
    if (cart.items.isEmpty) {
      return CustomerMessage(
        title: 'Your cart is empty',
        message: 'Find something delicious and make it your own.',
        icon: Icons.shopping_bag_outlined,
        action: 'Explore the menu',
        onAction: state.browse,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeading(
          'Your cart',
          action: 'Add dishes',
          onAction: state.browse,
        ),
        Text('${cart.quantity} portions · ${state.catalogue!.restaurant.name}'),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final lines = Column(
              children: [
                for (final line in cart.items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _CartLine(line: line),
                  ),
              ],
            );
            final summary = _CartSummary(cart: cart);
            return constraints.maxWidth >= 980
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: lines),
                      const SizedBox(width: 28),
                      SizedBox(width: 340, child: summary),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [lines, const SizedBox(height: 12), summary],
                  );
          },
        ),
      ],
    );
  }
}

class _CartLine extends StatelessWidget {
  const _CartLine({required this.line});
  final CartItem line;
  @override
  Widget build(BuildContext context) {
    final cart = CustomerScope.of(context).cart;
    var supported = true;
    try {
      cart.selection(
        itemId: line.item.id,
        quantity: line.quantity,
        sizeId: line.size?.id,
        addOnIds: line.addOns.map((o) => o.id).toSet(),
        notes: line.notes,
      );
    } on CartValidationException {
      supported = false;
    }
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 72,
                  height: 72,
                  child: FoodPhoto(
                    asset: line.item.imageAsset,
                    cacheWidth: 216,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      line.item.name,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      cart.money(line.totalMinor),
                      style: const TextStyle(
                        color: AppTheme.gold,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (line.optionDescription.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(line.optionDescription),
          ],
          if (line.notes.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Note: ${line.notes}'),
          ],
          if (!supported)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'This dish or its selected options are unavailable. Edit or remove this entry before checkout.',
              ),
            ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              QuantityStepper(
                quantity: line.quantity,
                onDecrease: supported || line.quantity == 1
                    ? () => cart.setQuantity(line.id, line.quantity - 1)
                    : null,
                onIncrease:
                    supported && line.quantity < CartController.maxQuantity
                    ? () => cart.setQuantity(line.id, line.quantity + 1)
                    : null,
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    onPressed: () =>
                        openFood(context, line.item, editingId: line.id),
                    tooltip: 'Edit ${line.item.name}',
                    icon: const Icon(Icons.edit_outlined),
                  ),
                  IconButton(
                    onPressed: () => cart.remove(line.id),
                    tooltip: 'Remove ${line.item.name}',
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CartSummary extends StatelessWidget {
  const _CartSummary({required this.cart});
  final CartController cart;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppTheme.surface,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: AppTheme.gold.withValues(alpha: 0.2)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeading('Order summary'),
        _amount('Subtotal', cart.subtotalMinor),
        const SizedBox(height: 12),
        _amount('Estimated charges', cart.chargesMinor),
        const Divider(),
        _amount('Estimated total', cart.totalMinor),
        const SizedBox(height: 18),
        const Text('Prices are checked at checkout.'),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () async {
            final tables = TableScope.of(context);
            // Checkout always revalidates before its server quote. Only use
            // an extra preflight here to recover a missing connection.
            if (!tables.verified) await tables.refresh();
            if (!context.mounted) return;
            final ready =
                tables.verified &&
                tables.session!.restaurantId ==
                    CustomerScope.of(context).catalogue?.restaurant.id;
            if (ready) {
              await Navigator.of(context).pushNamed('/checkout');
              return;
            }
            await showDialog<void>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Table session required'),
                content: SingleChildScrollView(
                  child: Text(
                    'A valid table session for this restaurant is required before checkout. Connect using Scan QR. Your cart has been kept. No order has been sent.',
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Back to cart'),
                  ),
                ],
              ),
            );
          },
          child: const Text(
            'Continue to checkout',
            textAlign: TextAlign.center,
          ),
        ),
      ],
    ),
  );
  Widget _amount(String title, int value) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    spacing: 16,
    runSpacing: 8,
    children: [
      Text(title),
      Text(
        cart.money(value),
        style: const TextStyle(
          color: AppTheme.cream,
          fontWeight: FontWeight.w600,
        ),
      ),
    ],
  );
}
