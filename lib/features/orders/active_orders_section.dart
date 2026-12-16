import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../auth/auth_scope.dart';
import 'commerce_scope.dart';
import 'order_models.dart';
import 'order_tracking.dart';

class ActiveOrdersSection extends StatefulWidget {
  const ActiveOrdersSection({super.key});
  @override
  State<ActiveOrdersSection> createState() => _ActiveOrdersSectionState();
}

class _ActiveOrdersSectionState extends State<ActiveOrdersSection> {
  Stream<List<RestaurantOrder>>? _stream;
  Timer? _clock;
  bool _started = false;
  void _load() =>
      _stream = CommerceScope.of(context).repository
          ?.active(AuthScope.of(context).account!.uid);
  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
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
  Widget build(BuildContext context) {
    if (_stream == null) return const SizedBox.shrink();
    return StreamBuilder<List<RestaurantOrder>>(
      stream: _stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Active orders unavailable or offline. Your cart is kept.',
              ),
              TextButton(
                onPressed: () => setState(_load),
                child: const Text('Retry active orders'),
              ),
            ],
          );
        }
        if (!snapshot.hasData) {
          return const LinearProgressIndicator(
            semanticsLabel: 'Loading active orders',
          );
        }
        final orders = snapshot.data!;
        if (orders.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 12),
            Text(
              'Your active orders',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            for (final order in orders)
              Card(
                child: Row(
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(left: 14),
                      child: Icon(
                        Icons.receipt_long_outlined,
                        color: Color(0xff91dab6),
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 2),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${order.number} · ${order.tableLabel}',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(
                              '${statusTitle(order.status)} · ${DateTime.now().difference(order.createdAt).inMinutes.clamp(0, 999999)} min since submission',
                            ),
                            TextButton.icon(
                              icon: const Icon(
                                Icons.arrow_forward_rounded,
                                size: 18,
                              ),
                              onPressed: () =>
                                  Navigator.of(context)
                                      .pushNamed('/order', arguments: order.id),
                              label: Text('Track Order ${order.number}'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
