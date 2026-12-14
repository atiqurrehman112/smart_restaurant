import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../customer/customer_scope.dart';
import '../models/menu_models.dart';

class FoodPhoto extends StatelessWidget {
  const FoodPhoto({
    super.key,
    required this.asset,
    this.fit = BoxFit.cover,
    this.cacheWidth = 1000,
  });
  final String asset;
  final BoxFit fit;
  final int cacheWidth;
  @override
  Widget build(BuildContext context) => Image.asset(
    asset,
    fit: fit,
    width: double.infinity,
    excludeFromSemantics: true,
    cacheWidth: cacheWidth,
    errorBuilder: (context, error, stack) => const ColoredBox(
      color: AppTheme.surface,
      child: Center(
        child: Icon(Icons.restaurant_rounded, color: AppTheme.gold, size: 48),
      ),
    ),
  );
}

class FoodDetailsArguments {
  const FoodDetailsArguments(this.itemId, {this.editingId});
  final String itemId;
  final String? editingId;
}

void openFood(BuildContext context, MenuItem item, {String? editingId}) {
  Navigator.of(context).pushNamed(
    '/food',
    arguments: FoodDetailsArguments(item.id, editingId: editingId),
  );
}

class FoodGrid extends StatelessWidget {
  const FoodGrid({super.key, required this.items, this.maxColumns = 4});
  final List<MenuItem> items;
  final int maxColumns;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = (constraints.maxWidth / 265).floor().clamp(1, maxColumns);
      final width = (constraints.maxWidth - (columns - 1) * 20) / columns;
      return Wrap(
        spacing: 20,
        runSpacing: 20,
        children: [
          for (final item in items)
            SizedBox(
              width: width,
              child: FoodCard(item: item),
            ),
        ],
      );
    },
  );
}

class FoodCard extends StatelessWidget {
  const FoodCard({super.key, required this.item});
  final MenuItem item;
  @override
  Widget build(BuildContext context) {
    final currency = CustomerScope.of(context).cart.currencyCode;
    return Material(
      color: AppTheme.surface,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openFood(context, item),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                AspectRatio(
                  aspectRatio: 1.7,
                  child: Opacity(
                    opacity: item.available ? 1 : 0.5,
                    child: FoodPhoto(asset: item.imageAsset, cacheWidth: 720),
                  ),
                ),
                if (!item.available || item.chefSpecial || item.popular)
                  Positioned(
                    top: 12,
                    left: 12,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppTheme.charcoal,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        child: Text(
                          !item.available
                              ? 'Unavailable'
                              : item.chefSpecial
                              ? "Chef's pick"
                              : 'Popular',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppTheme.gold,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${item.preparationMinutes} min · ${item.available ? 'Available' : 'Not available today'}',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: AppTheme.muted),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          formatMoney(item.priceMinor, currencyCode: currency),
                          style: const TextStyle(
                            color: AppTheme.gold,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => openFood(context, item),
                        tooltip: 'View ${item.name}',
                        icon: Icon(
                          item.available
                              ? Icons.add_rounded
                              : Icons.info_outline_rounded,
                        ),
                        color: AppTheme.gold,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
