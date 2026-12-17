import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/widgets/brand_mark.dart';
import '../cart/cart_page.dart';
import '../tables/scan_table_page.dart';
import '../catalog/screens/menu_page.dart';
import 'customer_controller.dart';
import 'customer_scope.dart';
import '../smart_waiter/waiter_page.dart';
import 'screens/customer_home_page.dart';
import 'screens/customer_profile_page.dart';
import 'widgets/customer_widgets.dart';
import '../notifications/notification_pages.dart';

class CustomerShell extends StatelessWidget {
  const CustomerShell({super.key});
  static const labels = ['Home', 'Menu', 'Scan QR', 'Cart', 'Profile'];
  static const icons = [
    Icons.home_outlined,
    Icons.restaurant_menu_rounded,
    Icons.qr_code_2_rounded,
    Icons.shopping_bag_outlined,
    Icons.person_outline_rounded,
  ];

  @override
  Widget build(BuildContext context) {
    final state = CustomerScope.of(context);
    final size = MediaQuery.sizeOf(context);
    final textSize = MediaQuery.textScalerOf(context).scale(16);
    final wide = size.width >= 1100 && textSize <= 18;
    final compact = size.width < 410 || textSize > 20;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      floatingActionButton: keyboard || state.tab == CustomerTab.scan
          ? null
          : const WaiterButton(),
      body: SafeArea(
        child: Column(
          children: [
            if (!keyboard || size.height > 720)
              Container(
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: AppTheme.gold.withValues(alpha: 0.12),
                    ),
                  ),
                ),
                padding: EdgeInsets.symmetric(
                  horizontal: wide
                      ? 36
                      : compact
                      ? 12
                      : 20,
                  vertical: wide ? 12 : 5,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1280),
                    child: Row(
                      children: [
                        const BrandMark(size: 34),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Smart Restaurant',
                            style: Theme.of(context).textTheme.headlineMedium
                                ?.copyWith(fontSize: wide ? 23 : 18),
                          ),
                        ),
                        if (wide)
                          for (final tab in CustomerTab.values)
                            Padding(
                              padding: const EdgeInsets.only(left: 6),
                              child: TextButton.icon(
                                key: ValueKey('nav-${tab.name}'),
                                onPressed: () => state.selectTab(tab),
                                style: TextButton.styleFrom(
                                  foregroundColor: state.tab == tab
                                      ? AppTheme.gold
                                      : AppTheme.muted,
                                  backgroundColor: state.tab == tab
                                      ? AppTheme.gold.withValues(alpha: 0.08)
                                      : null,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 18,
                                  ),
                                ),
                                icon: _icon(tab, state.cart.quantity),
                                label: Text(labels[tab.index]),
                              ),
                            ),
                        if (!wide && state.tab == CustomerTab.home)
                          IconButton(
                            tooltip: 'Loyalty rewards',
                            onPressed: () =>
                                Navigator.of(context).pushNamed('/rewards'),
                            icon: const Icon(Icons.workspace_premium_outlined),
                          ),
                        const NotificationBell(),
                      ],
                    ),
                  ),
                ),
              ),
            Expanded(
              child: SingleChildScrollView(
                key: PageStorageKey(state.tab),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(
                  wide ? 36 : 16,
                  wide ? 28 : 12,
                  wide ? 36 : 16,
                  92,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1280),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (state.catalogue?.restaurant.orderingEnabled ==
                            false)
                          const Padding(
                            padding: EdgeInsets.only(bottom: 16),
                            child: Text(
                              'Ordering paused at this restaurant. Browsing and your cart remain available.',
                            ),
                          ),
                        if (state.offline)
                          const Padding(
                            padding: EdgeInsets.only(bottom: 16),
                            child: Text(
                              'Menu is offline. Cached browsing only; checkout requires a fresh server quote.',
                            ),
                          ),
                        if ([
                          CustomerTab.home,
                          CustomerTab.menu,
                          CustomerTab.cart,
                        ].contains(state.tab))
                          const TableSessionBanner(),
                        AnimatedSwitcher(
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 180),
                          child: KeyedSubtree(
                            key: ValueKey(state.tab),
                            child: _page(state),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: wide || keyboard
          ? null
          : NavigationBar(
              selectedIndex: state.tab.index,
              labelBehavior: textSize > 19 || size.width < 350
                  ? NavigationDestinationLabelBehavior.onlyShowSelected
                  : NavigationDestinationLabelBehavior.alwaysShow,
              height: textSize > 22 ? 78 : 70,
              backgroundColor: AppTheme.surface,
              indicatorColor: AppTheme.gold.withValues(alpha: .13),
              onDestinationSelected: (index) =>
                  state.selectTab(CustomerTab.values[index]),
              destinations: [
                for (final tab in CustomerTab.values)
                  NavigationDestination(
                    key: ValueKey('nav-${tab.name}'),
                    icon: _icon(tab, state.cart.quantity),
                    label: labels[tab.index],
                  ),
              ],
            ),
    );
  }

  Widget _icon(CustomerTab tab, int quantity) => tab == CustomerTab.cart
      ? Badge(
          backgroundColor: AppTheme.gold,
          textColor: AppTheme.charcoal,
          isLabelVisible: quantity > 0,
          label: Text('$quantity'),
          child: Icon(icons[tab.index], size: 24),
        )
      : Icon(icons[tab.index], size: 24);

  Widget _page(CustomerController state) {
    if (state.tab == CustomerTab.profile) return const CustomerProfilePage();
    if (state.tab == CustomerTab.scan) {
      return const ScanTablePage();
    }
    if (state.tab == CustomerTab.cart) return const CartPage();
    if (state.loading) {
      return const Padding(
        padding: EdgeInsets.all(64),
        child: Center(
          child: CircularProgressIndicator(semanticsLabel: 'Loading menu'),
        ),
      );
    }
    if (state.failed || state.catalogue == null) {
      return CustomerMessage(
        title: 'Unable to load the menu',
        message: 'Please try again. Your account and cart have been kept.',
        action: 'Retry menu',
        onAction: state.load,
      );
    }
    return switch (state.tab) {
      CustomerTab.home => const CustomerHomePage(),
      CustomerTab.menu => const MenuPage(),
      CustomerTab.cart => const CartPage(),
      _ => const SizedBox.shrink(),
    };
  }
}
