import '../../shared/display_time.dart';
import 'staff_membership_gate.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../auth/auth_scope.dart';
import '../catalog/models/menu_models.dart';
import '../orders/commerce_scope.dart';
import 'staff_repository.dart';
import 'order_actions.dart';

class OrderQueue extends StatefulWidget {
  const OrderQueue({super.key, required this.role, this.kitchen = false});
  final String role;
  final bool kitchen;
  @override
  State<OrderQueue> createState() => _OrderQueueState();
}

class _OrderQueueState extends State<OrderQueue> {
  Stream<List<Record>>? _stream;
  String _search = '', _status = 'all', _table = 'all';
  late final Timer _clock;
  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clock.cancel();
    super.dispose();
  }

  void _load() {
    final account = AuthScope.of(context).account!;
    _stream = CommerceScope.of(context).staff?.orders(
      account.restaurantId!,
      widget.kitchen ? 'kitchen' : widget.role,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_stream == null) _load();
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Record>>(
    stream: _stream,
    builder: (context, snapshot) {
      if (_stream == null || snapshot.hasError) {
        return _message(
          'Live orders are unavailable or offline.',
          retry: () => setState(_load),
        );
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final all = snapshot.data!;
      final tables = all.map((o) => o['tableLabel'] as String).toSet().toList()
        ..sort();
      // Keep a disappearing table selectable so the displayed filter always
      // matches the queue, even when its last live order just completed.
      if (_table != 'all' && !tables.contains(_table)) tables.add(_table);
      final visible = all
          .where(
            (o) =>
                (_status == 'all' || o['status'] == _status) &&
                (_table == 'all' || o['tableLabel'] == _table) &&
                '${o['orderNumber']} ${o['tableLabel']}'.toLowerCase().contains(
                  _search.toLowerCase(),
                ),
          )
          .toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.kitchen ? 'Kitchen display' : 'Incoming orders',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          Text(
            widget.kitchen
                ? 'Accepted · Preparing · Ready. First 100 active orders, oldest first.'
                : widget.role == 'admin'
                ? 'Newest 100 restaurant orders. Use Analytics for complete daily totals.'
                : 'First 100 active/recently served orders, oldest first. Preparation details only.',
          ),
          const SizedBox(height: 12),
          TextField(
            decoration: const InputDecoration(
              labelText: 'Search order or table',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (v) => setState(() => _search = v),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              if (!widget.kitchen)
                DropdownMenu<String>(
                  width: (MediaQuery.sizeOf(context).width - 56)
                      .clamp(120, 260)
                      .toDouble(),
                  initialSelection: _status,
                  label: const Text('Order status'),
                  dropdownMenuEntries: [
                    for (final s in [
                      'all',
                      'pending',
                      'accepted',
                      'preparing',
                      'ready',
                      'served',
                      if (widget.role == 'admin') ...[
                        'completed',
                        'rejected',
                        'cancelled',
                      ],
                    ])
                      DropdownMenuEntry(value: s, label: s),
                  ],
                  onSelected: (v) => setState(() => _status = v ?? 'all'),
                ),
              DropdownMenu<String>(
                initialSelection: _table,
                width: (MediaQuery.sizeOf(context).width - 56)
                    .clamp(120, 260)
                    .toDouble(),
                label: const Text('Table filter'),
                dropdownMenuEntries: [
                  const DropdownMenuEntry(value: 'all', label: 'All tables'),
                  for (final t in tables) DropdownMenuEntry(value: t, label: t),
                ],
                onSelected: (v) => setState(() => _table = v ?? 'all'),
              ),
              TextButton.icon(
                onPressed: () => setState(_load),
                icon: const Icon(Icons.refresh),
                label: const Text('Refresh orders'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (widget.kitchen)
            LayoutBuilder(
              builder: (context, bounds) {
                final columns = [
                  for (final status in ['accepted', 'preparing', 'ready'])
                    SizedBox(
                      width: bounds.maxWidth >= 1000
                          ? (bounds.maxWidth - 32) / 3
                          : bounds.maxWidth >= 650
                          ? (bounds.maxWidth - 16) / 2
                          : bounds.maxWidth,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            '${status.toUpperCase()} · ${visible.where((o) => o['status'] == status).length}',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 12),
                          for (final order in visible.where(
                            (o) => o['status'] == status,
                          ))
                            WorkOrderCard(order: order, role: widget.role),
                          if (!visible.any((o) => o['status'] == status))
                            const Card(
                              child: Padding(
                                padding: EdgeInsets.all(24),
                                child: Text('No orders in this stage.'),
                              ),
                            ),
                        ],
                      ),
                    ),
                ];
                return Wrap(spacing: 16, runSpacing: 24, children: columns);
              },
            )
          else ...[
            if (visible.isEmpty) _message('No matching orders.'),
            for (final order in visible)
              WorkOrderCard(order: order, role: widget.role),
          ],
        ],
      );
    },
  );
}

Widget _message(String message, {VoidCallback? retry}) => Padding(
  padding: const EdgeInsets.all(24),
  child: Column(
    children: [
      Text(message),
      if (retry != null)
        TextButton(onPressed: retry, child: const Text('Retry orders')),
    ],
  ),
);

class WorkOrderCard extends StatelessWidget {
  const WorkOrderCard({
    super.key,
    required this.order,
    required this.role,
    this.actions = true,
  });
  final Record order;
  final String role;
  final bool actions;
  @override
  Widget build(BuildContext context) {
    final start = recordTime(order['createdAt']);
    final preparing = recordTime(order['preparingAt']);
    final ready = recordTime(order['readyAt']);
    final preparationElapsed = preparing == null
        ? null
        : (ready ?? DateTime.now())
              .difference(preparing)
              .inMinutes
              .clamp(0, 1000000);
    final elapsed = start == null
        ? null
        : DateTime.now().difference(start).inMinutes.clamp(0, 1000000);
    final estimate =
        order['preparationMinutes'] as int? ??
        (order['items'] as List)
            .map((item) => (item as Map)['preparationMinutes'] as int? ?? 0)
            .fold<int>(0, (a, b) => a > b ? a : b);
    final delayed =
        order['status'] == 'preparing' &&
        estimate > 0 &&
        preparationElapsed != null &&
        preparationElapsed > estimate;
    final accent = delayed
        ? Theme.of(context).colorScheme.error
        : switch (order['status']) {
            'served' || 'completed' || 'ready' => const Color(0xff91dab6),
            'preparing' || 'accepted' => const Color(0xffa6caff),
            'rejected' || 'cancelled' => Theme.of(context).colorScheme.error,
            _ => Theme.of(context).colorScheme.primary,
          };
    return Card(
      clipBehavior: Clip.antiAlias,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: accent, width: 4)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 12,
                runSpacing: 8,
                children: [
                  Text(
                    '${order['orderNumber']} · ${order['tableLabel']}',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  Chip(
                    side: BorderSide.none,
                    backgroundColor: accent.withValues(alpha: .11),
                    labelStyle: TextStyle(color: accent),
                    avatar: Icon(
                      delayed
                          ? Icons.warning_amber_rounded
                          : switch (order['status']) {
                              'ready' ||
                              'completed' => Icons.check_circle_outline,
                              'rejected' ||
                              'cancelled' => Icons.cancel_outlined,
                              'preparing' => Icons.soup_kitchen_outlined,
                              _ => Icons.schedule,
                            },
                      color: accent,
                      size: 16,
                    ),
                    label: Text(
                      '${order['status']}${delayed ? ' · DELAYED' : ''}',
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  Text(
                    'Submitted ${displayTime(recordTime(order['createdAt']))}',
                  ),
                  if (elapsed != null) Text('$elapsed min since submission'),
                ],
              ),
              if (preparationElapsed != null)
                Text(
                  'Preparation: $preparationElapsed min${ready == null ? " elapsed" : " recorded"}${estimate > 0 ? " (menu estimate $estimate min)" : ""}',
                ),
              if (role == 'admin' && order.containsKey('totalMinor'))
                Text(
                  '${formatMoney(order['totalMinor'] as int)} · ${order['paymentStatus']}',
                ),
              const Divider(),
              for (final raw in order['items'] as List)
                Builder(
                  builder: (context) {
                    final item = Record.from(raw as Map);
                    final options = [
                      if (item['size'] != null) (item['size'] as Map)['name'],
                      for (final o in item['addOns'] as List)
                        (o as Map)['name'],
                    ].join(' · ');
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${item['quantity']} × ${item['name']}',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          if (options.isNotEmpty) Text(options),
                          if ((item['notes'] as String).isNotEmpty)
                            Text('Preparation: ${item['notes']}'),
                        ],
                      ),
                    );
                  },
                ),
              if ((order['instructions'] as String).isNotEmpty)
                Text(
                  'Instructions: ${order['instructions']}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              if (actions)
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final target in allowedActions(role, order))
                      FilledButton.tonal(
                        style: FilledButton.styleFrom(
                          backgroundColor: accent.withValues(alpha: .14),
                          foregroundColor: accent,
                        ),
                        onPressed: () =>
                            confirmOrderAction(context, order, target),
                        child: Text(actionLabel(target)),
                      ),
                    if (role == 'admin' &&
                        order['status'] == 'served' &&
                        order['paymentStatus'] == 'unpaid')
                      OutlinedButton(
                        onPressed: () => confirmOrderAction(
                          context,
                          order,
                          'paid',
                          payment: true,
                        ),
                        child: const Text('Confirm payment'),
                      ),
                    if (role == 'admin')
                      TextButton(
                        onPressed: () =>
                            Navigator.of(context)
                                .pushNamed('/order', arguments: order['id']),
                        child: const Text('Order details'),
                      ),
                    if (role == 'admin')
                      TextButton(
                        onPressed: () => showDialog<void>(
                          context: context,
                          useRootNavigator: false,
                          builder: (context) => StaffMembershipGate(
                            child: OrderTimeline(
                              orderId: order['id'] as String,
                            ),
                          ),
                        ),
                        child: const Text('Status history'),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class OrderTimeline extends StatelessWidget {
  const OrderTimeline({super.key, required this.orderId});
  final String orderId;
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Timestamped order history'),
    content: SizedBox(
      width: 500,
      child: StreamBuilder<List<Record>>(
        stream: CommerceScope.of(context).staff?.history(orderId),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Text('History is unavailable or access changed.');
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          return SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final e in snapshot.data!)
                  ListTile(
                    title: Text(
                      '${e['previousStatus'] ?? 'created'} → ${e['status']}',
                    ),
                    subtitle: Text(
                      '${e['event'] ?? 'order_created'} · ${e['role'] ?? e['actorType']}\n${displayTime(recordTime(e['createdAt']))}\n${e['reason'] ?? ''}',
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Close history'),
      ),
    ],
  );
}
