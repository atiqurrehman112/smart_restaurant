import '../smart_waiter/waiter_page.dart';
import '../../shared/display_time.dart';

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../auth/auth_scope.dart';
import '../auth/models/auth_account.dart';
import '../notifications/notification_pages.dart';
import 'commerce_scope.dart';
import 'order_models.dart';
import 'order_pages.dart';

const orderStages = [
  'pending',
  'accepted',
  'preparing',
  'ready',
  'served',
  'completed',
];
String statusTitle(String value) =>
    value.isEmpty ? value : '${value[0].toUpperCase()}${value.substring(1)}';

class OrderProgress extends StatelessWidget {
  const OrderProgress({super.key, required this.order, required this.events});
  final RestaurantOrder order;
  final List<OrderStatusEvent> events;
  @override
  Widget build(BuildContext context) {
    final terminal = ['rejected', 'cancelled'].contains(order.status);
    final visible = terminal
        ? [
            ...orderStages.where(
              (stage) => events.any((e) => e.status == stage),
            ),
            order.status,
          ]
        : orderStages;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Order progress',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            for (final stage in visible)
              Builder(
                builder: (context) {
                  final actual = events
                      .where(
                        (e) =>
                            e.status == stage && e.event != 'payment_confirmed',
                      )
                      .firstOrNull;
                  final current = order.status == stage;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          actual == null
                              ? Icons.radio_button_unchecked
                              : ['rejected', 'cancelled'].contains(stage)
                              ? Icons.cancel_outlined
                              : Icons.check_circle_outline,
                          color: current || actual != null
                              ? AppTheme.gold
                              : AppTheme.muted,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${statusTitle(stage)}${current ? ' · current' : ''}',
                                style: TextStyle(
                                  fontWeight: current
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                ),
                              ),
                              if (actual != null || current)
                                Text(
                                  actual?.createdAt != null
                                      ? displayTime(actual!.createdAt!)
                                      : actual != null
                                      ? 'Timestamp not recorded'
                                      : 'Awaiting a confirmed event',
                                  style: const TextStyle(color: AppTheme.muted),
                                ),
                              if (actual?.reason.isNotEmpty == true)
                                Text('Reason: ${actual!.reason}'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            for (final payment in events.where(
              (e) => e.event == 'payment_confirmed',
            ))
              Text('Payment confirmed · ${displayTime(payment.createdAt)}'),
          ],
        ),
      ),
    );
  }
}

class OrderTrackingPage extends StatefulWidget {
  const OrderTrackingPage({super.key, required this.id});
  final String id;
  @override
  State<OrderTrackingPage> createState() => _OrderTrackingPageState();
}

class _OrderTrackingPageState extends State<OrderTrackingPage> {
  Stream<RestaurantOrder>? _order;
  Stream<List<OrderStatusEvent>>? _events;
  bool _started = false;
  void _load() {
    final repository = CommerceScope.of(context).repository;
    _order = repository?.watchOrder(widget.id);
    _events = repository?.events(widget.id);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _load();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    floatingActionButton: const WaiterButton(),
    appBar: AppBar(
      title: const Text('Order details'),
      actions: const [NotificationBell()],
    ),
    body: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 92),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 840),
          child: StreamBuilder<RestaurantOrder>(
            stream: _order,
            builder: (context, snapshot) {
              if (_order == null || snapshot.hasError) {
                return Column(
                  children: [
                    const Text(
                      'Order unavailable. Reconnect or check your account access.',
                    ),
                    TextButton(
                      onPressed: () => setState(_load),
                      child: const Text('Retry order'),
                    ),
                  ],
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final order = snapshot.data!;
              final account = AuthScope.of(context).account!;
              if (order.offline &&
                  (account.role != AppRole.customer ||
                      order.data['customerUid'] != account.uid)) {
                return const Text(
                  'Waiting for an authorized server order. Reconnect to verify access.',
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Live order tracking',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    order.number,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  Text('${order.restaurantName} · ${order.tableLabel}'),

                  Text('Submitted ${displayTime(order.createdAt)}'),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      'Status: ${order.status} · Payment: ${order.paymentStatus}',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(color: AppTheme.cream),
                    ),
                  ),
                  if (order.offline) ...[
                    const Text(
                      'Offline · last received order. Current status is unverified until reconnection.',
                    ),
                    TextButton(
                      onPressed: () => setState(_load),
                      child: const Text('Reconnect tracking'),
                    ),
                  ] else
                    const Text('Live · authoritative restaurant updates'),
                  const SizedBox(height: 20),
                  StreamBuilder<List<OrderStatusEvent>>(
                    stream: _events,
                    builder: (context, history) {
                      if (history.hasError) {
                        return Column(
                          children: [
                            const Text(
                              'Status timestamps unavailable or offline. No progress times have been estimated.',
                            ),
                            TextButton(
                              onPressed: () => setState(_load),
                              child: const Text('Retry timeline'),
                            ),
                          ],
                        );
                      }
                      if (!history.hasData) {
                        return const LinearProgressIndicator(
                          semanticsLabel: 'Loading status history',
                        );
                      }
                      return OrderProgress(order: order, events: history.data!);
                    },
                  ),
                  const SizedBox(height: 20),
                  OrderSummary(
                    items: order.items,
                    subtotal: order.subtotalMinor,
                    charges: order.chargesMinor,
                    total: order.totalMinor,
                    instructions: order.instructions,
                  ),
                  const SizedBox(height: 24),
                  if (account.role == AppRole.customer)
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        OutlinedButton(
                          onPressed: () =>
                              Navigator.of(context).pushNamed('/assistance'),
                          child: const Text('Waiter assistance'),
                        ),
                        if (order.status == 'completed' &&
                            order.paymentStatus == 'paid')
                          OutlinedButton(
                            onPressed: () =>
                                Navigator.of(context)
                                    .pushNamed('/review', arguments: order.id),
                            child: const Text('Review this order'),
                          ),
                      ],
                    ),
                  if (AuthScope.of(context).account?.role == AppRole.customer)
                    FilledButton(
                      onPressed: () {
                        CommerceScope.of(context).continueBrowsing();
                        Navigator.of(context)
                            .pushNamedAndRemoveUntil('/customer', (_) => false);
                      },
                      child: const Text('Continue browsing'),
                    ),
                  const SizedBox(height: 12),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}
