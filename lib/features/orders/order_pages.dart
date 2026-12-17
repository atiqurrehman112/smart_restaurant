import '../smart_waiter/waiter_page.dart';
import '../../shared/display_time.dart';

import 'package:material_ui/material_ui.dart';

import '../auth/auth_scope.dart';
import '../catalog/models/menu_models.dart';
import 'commerce_scope.dart';
import 'order_models.dart';
import 'order_tracking.dart';

class OrderSummary extends StatelessWidget {
  const OrderSummary({
    super.key,
    required this.items,
    required this.subtotal,
    required this.charges,
    required this.total,
    this.instructions = '',
  });
  final List<OrderLine> items;
  final int subtotal, charges, total;
  final String instructions;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final item in items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: 16,
                    children: [
                      Text(
                        '${item.quantity} × ${item.name}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(formatMoney(item.totalMinor)),
                    ],
                  ),
                  if (item.options.isNotEmpty) Text(item.options),
                  if (item.notes.isNotEmpty)
                    Text('Preparation note: ${item.notes}'),
                ],
              ),
            ),
          if (instructions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text('Order instructions: $instructions'),
            ),
          const Divider(),
          Text('Subtotal · ${formatMoney(subtotal)}'),
          const SizedBox(height: 8),
          Text('Charges · ${formatMoney(charges)}'),
          const SizedBox(height: 16),
          Text(
            'Total · ${formatMoney(total)}',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(color: Theme.of(context).colorScheme.primary),
          ),
          const SizedBox(height: 12),
          const Text(
            'Payment at restaurant. No online payment has been collected.',
          ),
        ],
      ),
    ),
  );
}

class OrderDetailsPage extends StatelessWidget {
  const OrderDetailsPage({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context) => OrderTrackingPage(id: id);
}

class OrdersListPage extends StatefulWidget {
  const OrdersListPage({super.key, this.staff = false, this.embedded = false});
  final bool staff, embedded;
  @override
  State<OrdersListPage> createState() => _OrdersListPageState();
}

class _OrdersListPageState extends State<OrdersListPage> {
  Stream<List<RestaurantOrder>>? _stream;
  bool _initialized = false;
  void _load() {
    final repository = CommerceScope.of(context).repository;
    final user = AuthScope.of(context).account!;
    _stream = widget.staff
        ? repository?.incoming(user.restaurantId!)
        : repository?.history(user.uid);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.staff ? 'Incoming orders' : 'Order history';
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: Theme.of(context).textTheme.headlineSmall),
        Text(
          widget.staff
              ? 'Read-only · latest 50 pending orders for your restaurant. Use the Orders dashboard to manage them.'
              : 'Your latest 50 orders. Guest orders remain yours when you link the same account.',
        ),
        const SizedBox(height: 20),
        StreamBuilder<List<RestaurantOrder>>(
          stream: _stream,
          builder: (context, snapshot) {
            if (_stream == null || snapshot.hasError) {
              return Column(
                children: [
                  const Text('Orders are unavailable or offline.'),
                  TextButton(
                    onPressed: () => setState(_load),
                    child: const Text('Retry orders'),
                  ),
                ],
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final orders = snapshot.data!;
            if (orders.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(24),
                child: Text('No orders yet.'),
              );
            }
            return Column(
              children: [
                for (final order in orders)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            '${order.number} · ${order.tableLabel}',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          Text(
                            '${order.restaurantName} · ${displayTime(order.createdAt)}',
                          ),
                          Text(
                            '${formatMoney(order.totalMinor)} · ${order.status} · ${order.paymentStatus}',
                          ),
                          if (widget.staff) ...[
                            for (final item in order.items)
                              Text(
                                '${item.quantity} × ${item.name}${item.options.isEmpty ? '' : ' · ${item.options}'}${item.notes.isEmpty ? '' : '\nPreparation: ${item.notes}'}',
                              ),
                            if (order.instructions.isNotEmpty)
                              Text('Instructions: ${order.instructions}'),
                          ],
                          TextButton(
                            onPressed: () =>
                                Navigator.of(context)
                                    .pushNamed('/order', arguments: order.id),
                            child: Text('View ${order.number}'),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
    if (widget.embedded) return body;
    return Scaffold(
      floatingActionButton: const WaiterButton(),
      appBar: AppBar(title: Text(title)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 92),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: body,
          ),
        ),
      ),
    );
  }
}
