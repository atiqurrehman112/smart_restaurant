import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../cart/cart_item.dart';
import '../cart/cart_controller.dart';
import '../catalog/models/menu_models.dart';
import '../catalog/widgets/food_widgets.dart';
import '../customer/customer_scope.dart';
import '../customer/widgets/customer_widgets.dart';
import 'recommendations.dart';

class DishPick extends StatefulWidget {
  const DishPick({
    super.key,
    required this.item,
    required this.filters,
    required this.language,
    this.initialSize,
    this.onFocus,
  });
  final MenuItem item;
  final Preferences filters;
  final Language language;
  final String? initialSize;
  final ValueChanged<String?>? onFocus;
  @override
  State<DishPick> createState() => _DishPickState();
}

class _DishPickState extends State<DishPick> {
  int quantity = 1;
  late String? sizeId = widget.initialSize;
  @override
  Widget build(BuildContext context) {
    final state = CustomerScope.of(context);
    final item = widget.item;
    final t = widget.language.t;
    final sizes = widget.filters.sizes(item);
    final size = sizes.where((s) => s.id == sizeId).firstOrNull;
    final ready =
        (item.sizes.isEmpty || size != null) &&
        state.catalogue!.restaurant.orderingEnabled;
    final unit = item.priceMinor + (size?.priceDeltaMinor ?? 0);
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xff413b30)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 2.45,
            child: FoodPhoto(asset: item.imageAsset, cacheWidth: 680),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.name, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  item.description,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                if (sizes.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(t('Choose a size', 'سائز منتخب کریں', 'Size chunain')),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final option in sizes)
                        ChoiceChip(
                          label: Text(
                            '${option.name} · ${formatMoney(item.priceMinor + option.priceDeltaMinor)}',
                          ),
                          selected: size?.id == option.id,
                          onSelected: (_) => setState(() {
                            sizeId = option.id;
                            widget.onFocus?.call(sizeId);
                            quantity = 1;
                          }),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 6),
                NutritionPanel(item: item, language: widget.language),
                if (ready && !widget.filters.allowsPrice(unit * quantity))
                  Text(
                    t(
                      'Reduce the quantity to fit your budget.',
                      'بجٹ کے مطابق تعداد کم کریں۔',
                      'Budget ke liye tadaad kam karein.',
                    ),
                  ),
                if (ready) const Divider(),
                if (ready)
                  Wrap(
                    spacing: 16,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      QuantityStepper(
                        quantity: quantity,
                        onDecrease: quantity == 1
                            ? null
                            : () => setState(() => quantity--),
                        onIncrease:
                            quantity == CartController.maxQuantity ||
                                !widget.filters.allowsPrice(
                                  unit * (quantity + 1),
                                )
                            ? null
                            : () => setState(() => quantity++),
                      ),
                      Text(
                        formatMoney(unit * quantity),
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(color: AppTheme.gold),
                      ),
                    ],
                  ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    icon: const Icon(Icons.add_shopping_cart),
                    label: Text(
                      t('Add to Cart', 'کارٹ میں ڈالیں', 'Cart mein dalain'),
                    ),
                    onPressed:
                        !ready || !widget.filters.allowsPrice(unit * quantity)
                        ? null
                        : () {
                            try {
                              state.cart.save(
                                itemId: item.id,
                                quantity: quantity,
                                sizeId: size?.id,
                              );
                              widget.onFocus?.call(size?.id);
                              ScaffoldMessenger.of(context)
                                ..hideCurrentSnackBar()
                                ..showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      t(
                                        'Added to your cart',
                                        'کارٹ میں شامل ہو گیا',
                                        'Cart mein shamil ho gaya',
                                      ),
                                    ),
                                  ),
                                );
                            } on CartValidationException catch (e) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    t(
                                      e.message,
                                      'تعداد، دستیابی اور کارٹ دیکھیں۔',
                                      'Tadaad, dastiyabi aur cart check karein.',
                                    ),
                                  ),
                                ),
                              );
                            }
                          },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
