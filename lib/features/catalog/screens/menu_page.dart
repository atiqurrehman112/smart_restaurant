import 'package:material_ui/material_ui.dart';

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
        const Text('Made with care. Chosen by you.'),
        const SizedBox(height: 24),
        const MenuSearchField(),
        const SizedBox(height: 20),
        const CategorySelector(),
        const SizedBox(height: 26),
        Text(
          '${items.length} ${items.length == 1 ? "dish" : "dishes"} · ${state.catalogue!.restaurant.name}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 18),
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
