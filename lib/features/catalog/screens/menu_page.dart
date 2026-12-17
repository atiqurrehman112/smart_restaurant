import 'package:material_ui/material_ui.dart';

import '../../smart_waiter/waiter_page.dart';
import '../../customer/customer_scope.dart';
import '../../customer/widgets/customer_widgets.dart';
import '../widgets/food_widgets.dart';

class MenuPage extends StatelessWidget {
  const MenuPage({super.key});
  @override
  Widget build(BuildContext context) {
    final state = CustomerScope.of(context);
    final items = state.filtered;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeading('The menu'),

        const MenuSearchField(),
        const WaiterLink(),
        const SizedBox(height: 10),
        const CategorySelector(),
        const SizedBox(height: 12),
        Text(
          '${items.length} ${items.length == 1 ? "dish" : "dishes"} · ${state.catalogue!.restaurant.name}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        if (items.isEmpty)
          CustomerMessage(
            title: 'No dishes found',
            message: 'Try a different search or choose another category.',
            action: 'Reset filters',
            onAction: () {
              state.search('');
              state.filterCategory(null);
            },
          )
        else
          FoodGrid(items: items),
      ],
    );
  }
}
