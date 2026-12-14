import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../catalog/widgets/food_widgets.dart';
import '../customer_scope.dart';
import '../widgets/customer_widgets.dart';
import '../../orders/active_orders_section.dart';

class CustomerHomePage extends StatelessWidget {
  const CustomerHomePage({super.key});
  @override
  Widget build(BuildContext context) {
    final state = CustomerScope.of(context);
    final account = state.auth.account!;
    final name = account.displayName?.trim().split(RegExp(r'\s+')).firstOrNull;
    final catalogue = state.catalogue!;
    final featured = catalogue.items
        .where((item) => item.featured && item.available)
        .firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 16,
          children: [
            Text(
              'Customer Home',
              style: Theme.of(context).textTheme.labelSmall,
            ),
            Text(
              catalogue.restaurant.name,
              style: const TextStyle(color: AppTheme.muted, fontSize: 12),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          account.isAnonymous
              ? 'Welcome to the table.'
              : 'Good to see you, ${name == null || name.isEmpty ? 'food lover' : name}.',
          style: Theme.of(context).textTheme.headlineMedium
              ?.copyWith(fontSize: 34),
        ),
        const SizedBox(height: 10),
        const Text(
          'Freshly made favourites. A little something for every craving.',
        ),
        const SizedBox(height: 24),
        const ActiveOrdersSection(),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).pushNamed('/assistance'),
              icon: const Icon(Icons.support_agent),
              label: const Text('Waiter assistance'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pushNamed('/rewards'),
              child: const Text('Loyalty rewards'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const MenuSearchField(),
        const SizedBox(height: 28),
        if (state.query.trim().isNotEmpty) ...[
          const SectionHeading('Search results'),
          if (state.filtered.isEmpty)
            CustomerMessage(
              title: 'No dishes found',
              message: 'Try another name, ingredient or category.',
              action: 'Clear search',
              onAction: () => state.search(''),
            )
          else
            FoodGrid(items: state.filtered),
        ] else ...[
          if (featured != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: ColoredBox(
                color: AppTheme.surface,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 740;
                    final content = Padding(
                      padding: EdgeInsets.all(wide ? 36 : 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'CRAFTED TO CRAVE',
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                          const SizedBox(height: 18),
                          Text(
                            'Big flavour.\nBeautifully simple.',
                            style: Theme.of(context).textTheme.headlineMedium
                                ?.copyWith(fontSize: wide ? 42 : 32),
                          ),
                          const SizedBox(height: 16),
                          Text(featured.name),
                          const SizedBox(height: 20),
                          FilledButton.icon(
                            onPressed: () => openFood(context, featured),
                            label: const Text('Discover the signature'),
                            icon: const Icon(
                              Icons.arrow_forward_rounded,
                              size: 18,
                            ),
                            iconAlignment: IconAlignment.end,
                          ),
                        ],
                      ),
                    );
                    final photo = AspectRatio(
                      aspectRatio: wide ? 1.45 : 1.85,
                      child: FoodPhoto(asset: featured.imageAsset),
                    );
                    return wide
                        ? Row(
                            children: [
                              Expanded(child: content),
                              Expanded(child: photo),
                            ],
                          )
                        : Column(children: [photo, content]);
                  },
                ),
              ),
            ),
          const SizedBox(height: 34),
          const SectionHeading('Find your flavour'),
          const CategorySelector(browse: true),
          const SizedBox(height: 34),
          if (catalogue.items.any((item) => item.chefSpecial)) ...[
            const SectionHeading("Chef's specials"),
            FoodGrid(
              maxColumns: 3,
              items: catalogue.items
                  .where((item) => item.chefSpecial)
                  .take(3)
                  .toList(),
            ),
            const SizedBox(height: 34),
          ],
          SectionHeading(
            'Popular at the table',
            action: 'View full menu',
            onAction: state.browse,
          ),
          if (catalogue.items.isEmpty)
            const CustomerMessage(
              title: 'The menu is being prepared',
              message: 'Please check back soon.',
            )
          else
            FoodGrid(
              items: catalogue.items
                  .where((item) => item.popular)
                  .take(4)
                  .toList(),
            ),
        ],
      ],
    );
  }
}
