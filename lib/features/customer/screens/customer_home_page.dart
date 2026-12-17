import 'package:material_ui/material_ui.dart';

import '../../smart_waiter/waiter_page.dart';
import '../../../core/theme/app_theme.dart';
import '../../catalog/widgets/food_widgets.dart';
import '../customer_scope.dart';
import '../../hospitality/assistance_page.dart';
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
    final wide = MediaQuery.sizeOf(context).width >= 800;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Customer Home', style: Theme.of(context).textTheme.labelSmall),
        const SizedBox(height: 4),
        Text(
          account.isAnonymous
              ? 'Welcome to the table.'
              : 'Good to see you, ${name == null || name.isEmpty ? 'food lover' : name}.',
          style: Theme.of(context).textTheme.headlineMedium
              ?.copyWith(fontSize: 25),
        ),
        const ActiveOrdersSection(),
        const SizedBox(height: 14),
        const MenuSearchField(),
        const WaiterLink(),
        const SizedBox(height: 16),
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
            Material(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(20),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FractionallySizedBox(
                        widthFactor: wide ? 0.70 : 1,
                        heightFactor: 1,
                        child: FoodPhoto(asset: featured.imageAsset),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            AppTheme.charcoal,
                            Colors.black.withValues(alpha: .63),
                            Colors.transparent,
                          ],
                          stops: wide
                              ? const [.30, .49, .85]
                              : const [0, .48, 1],
                        ),
                      ),
                    ),
                  ),
                  Container(
                    constraints: BoxConstraints(minHeight: wide ? 288 : 158),
                    alignment: Alignment.centerLeft,
                    padding: EdgeInsets.all(wide ? 36 : 18),
                    child: FractionallySizedBox(
                      widthFactor: wide ? 0.46 : .66,
                      alignment: Alignment.centerLeft,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'FEATURED',
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                          const SizedBox(height: 7),
                          Text(
                            featured.name,
                            style: Theme.of(context).textTheme.headlineMedium
                                ?.copyWith(
                                  fontSize:
                                      MediaQuery.sizeOf(context).width >= 800
                                      ? 34
                                      : 23,
                                  height: 1.1,
                                ),
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            children: [
                              Text(
                                state.cart.money(featured.priceMinor),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.cream,
                                ),
                              ),
                              const Icon(
                                Icons.arrow_forward_rounded,
                                size: 19,
                                color: AppTheme.gold,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: Material(
                      type: MaterialType.transparency,
                      child: InkWell(
                        onTap: () => openFood(context, featured),
                        child: Semantics(
                          label: 'View featured ${featured.name}',
                          button: true,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          const TableServices(),
          const SizedBox(height: 16),
          SectionHeading(
            'Find your flavour',
            action: 'View full menu',
            onAction: state.browse,
          ),
          const CategorySelector(browse: true),
          const SizedBox(height: 22),
          if (catalogue.items.any((item) => item.chefSpecial)) ...[
            const SectionHeading("Chef's specials"),
            FoodGrid(
              maxColumns: 3,
              items: catalogue.items
                  .where((item) => item.chefSpecial)
                  .take(3)
                  .toList(),
            ),
            const SizedBox(height: 24),
          ],
          const SectionHeading('Popular at the table'),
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
