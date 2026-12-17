import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../auth/auth_scope.dart';
import '../catalog/models/menu_models.dart';
import '../orders/commerce_scope.dart';
import '../tables/table_scope.dart';
import '../tables/models/table_models.dart';
import 'staff_repository.dart';
import 'order_queue.dart';

class OperationsSummary {
  OperationsSummary(List<Record> records) {
    for (final day in records) {
      orders += day['orderCount'] as int;
      sales += day['confirmedSalesMinor'] as int;
      paid += day['paidCount'] as int;
      preparationMillis += day['preparationMillis'] as int;
      preparationCount += day['preparationCount'] as int;
      for (final e in (day['statusCounts'] as Map).entries) {
        counts[e.key as String] = (counts[e.key] ?? 0) + (e.value as int);
      }
      for (final e in (day['popular'] as Map).entries) {
        final v = Record.from(e.value as Map);
        names[e.key as String] = v['name'] as String;
        popular[e.key as String] =
            (popular[e.key] ?? 0) + (v['quantity'] as int);
      }
    }
  }
  int orders = 0,
      sales = 0,
      paid = 0,
      preparationMillis = 0,
      preparationCount = 0;
  final counts = <String, int>{}, popular = <String, int>{};
  final names = <String, String>{};
  int get active => [
    'accepted',
    'preparing',
    'ready',
    'served',
  ].fold(0, (sum, s) => sum + (counts[s] ?? 0));
  double? get averagePreparationMinutes => preparationCount < 2
      ? null
      : preparationMillis / preparationCount / 60000;
}

class AnalyticsPage extends StatefulWidget {
  const AnalyticsPage({super.key, this.overview = false});
  final bool overview;
  @override
  State<AnalyticsPage> createState() => _AnalyticsPageState();
}

class _AnalyticsPageState extends State<AnalyticsPage> {
  Record? _context;
  Stream<List<Record>>? _stream;
  TableOverview? _tables;
  String? _error;
  String _start = '', _end = '';
  bool _started = false, _busy = false;
  Timer? _occupancy;
  @override
  void dispose() {
    _occupancy?.cancel();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      if (widget.overview) {
        _occupancy = Timer.periodic(const Duration(minutes: 1), (_) {
          if (mounted &&
              !_busy &&
              ModalRoute.of(context)?.isCurrent == true &&
              WidgetsBinding.instance.lifecycleState ==
                  AppLifecycleState.resumed) {
            _refreshOccupancy();
          }
        });
      }
      _load();
    }
  }

  Future<void> _refreshOccupancy() async {
    final repo = TableScope.of(context).repository;
    if (repo == null) return;
    try {
      final current = await repo.overview();
      if (mounted && !_busy) setState(() => _tables = current);
    } catch (_) {
      // A stale count should never advertise a table as available.
      if (mounted) setState(() => _tables = null);
    }
  }

  Future<void> _load() async {
    final repo = CommerceScope.of(context).staff;
    if (repo == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final tableRepository = TableScope.of(context).repository;
    try {
      final data = await repo.context();
      final tables = widget.overview ? await tableRepository?.overview() : null;
      if (!mounted) return;
      setState(() {
        _context = data;
        _tables = tables;
        if (_start.isEmpty) _start = _end = data['today'] as String;
        _stream = repo.daily(data['restaurantId'] as String, _start, _end);
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _tables = null;
          _error = 'Summary unavailable. Check your connection and retry.';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _range() async {
    final today = DateTime.parse(_context!['today'] as String);
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: today,
      initialDateRange: DateTimeRange(
        start: DateTime.parse(_start),
        end: DateTime.parse(_end),
      ),
    );
    if (!mounted || range == null) return;
    if (range.end.difference(range.start).inDays > 30) {
      setState(() => _error = 'Choose at most 31 calendar days.');
      return;
    }
    setState(() {
      _start = _day(range.start);
      _end = _day(range.end);
    });
    await _load();
  }

  String _day(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        widget.overview ? 'Restaurant overview' : 'Operational analytics',
        style: Theme.of(context).textTheme.headlineMedium,
      ),
      const SizedBox(height: 8),
      Text(
        _context == null
            ? 'Live restaurant data'
            : '${_context!['name']} · ${_context!['timeZone']} · ${_context!['currency']}',
      ),
      Wrap(
        spacing: 12,
        children: [
          TextButton.icon(
            onPressed: _busy ? null : _load,
            icon: const Icon(Icons.refresh),
            label: const Text('Refresh summary'),
          ),
          if (!widget.overview && _context != null)
            TextButton(
              onPressed: _range,
              child: Text('Date range · $_start to $_end'),
            ),
        ],
      ),
      if (_busy) const LinearProgressIndicator(),
      if (_error != null) Text(_error!),
      if (_stream != null)
        StreamBuilder<List<Record>>(
          stream: _stream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Text(
                'Analytics are offline. Reconnect and refresh; cached totals are not presented as live.',
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final days = snapshot.data!, summary = OperationsSummary(days);
            final occupied = _tables?.tables
                .where((t) => t.active && t.occupied)
                .length;
            final available = _tables?.tables
                .where((t) => t.active && !t.occupied)
                .length;
            final popular = summary.popular.keys.toList()
              ..sort(
                (a, b) => summary.popular[b]!.compareTo(summary.popular[a]!),
              );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '$_start to $_end · statuses by submission day; sales by payment-confirmation day.',
                ),
                const SizedBox(height: 20),
                LayoutBuilder(
                  builder: (context, box) => Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    children: [
                      for (final metric in <String, String>{
                        widget.overview ? "Today's orders" : 'Submitted orders':
                            '${summary.orders}',
                        'Pending orders': '${summary.counts['pending'] ?? 0}',
                        'Active orders': '${summary.active}',
                        'Completed orders':
                            '${summary.counts['completed'] ?? 0}',
                        'Confirmed sales': formatMoney(
                          summary.sales,
                          currencyCode: _context!['currency'] as String,
                        ),
                        'Confirmed payments': '${summary.paid}',
                        'Rejected / cancelled':
                            '${summary.counts['rejected'] ?? 0} / ${summary.counts['cancelled'] ?? 0}',
                        if (widget.overview && occupied == null)
                          'Tables': 'Refresh needed',
                        if (occupied != null) 'Occupied tables': '$occupied',
                        if (available != null) 'Available tables': '$available',
                        'Average preparation':
                            summary.averagePreparationMinutes == null
                            ? 'Insufficient data'
                            : '${summary.averagePreparationMinutes!.toStringAsFixed(1)} min',
                      }.entries)
                        SizedBox(
                          width:
                              box.maxWidth < 300 ||
                                  MediaQuery.textScalerOf(context).scale(16) >
                                      21
                              ? box.maxWidth
                              : (box.maxWidth - 32) /
                                    (box.maxWidth > 1000 ? 3 : 2),
                          child: Card(
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    metric.key,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    metric.value,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                Text(
                  'Order activity',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                if (days.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('No submitted orders in this date range.'),
                  ),
                for (final day in days)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        SizedBox(width: 100, child: Text(day['day'] as String)),
                        Expanded(
                          child: Semantics(
                            label:
                                '${day['day']}: ${day['orderCount']} submitted orders',
                            child: LinearProgressIndicator(
                              value: summary.orders == 0
                                  ? 0
                                  : (day['orderCount'] as int) / summary.orders,
                              minHeight: 12,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text('${day['orderCount']}'),
                      ],
                    ),
                  ),
                const SizedBox(height: 24),
                Text(
                  'Popular paid dishes',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                if (popular.isEmpty)
                  const Text('No confirmed paid dish records in this range.'),
                for (final id in popular.take(5))
                  ListTile(
                    title: Text(summary.names[id]!),
                    trailing: Text('${summary.popular[id]} portions'),
                  ),
                const Text(
                  'Submitted counts include unpaid orders; confirmed sales include only actual manual payment records. Preparation averages require at least two orders with real preparing/ready timestamps. Table occupancy is server-validated at refresh time.',
                ),
              ],
            );
          },
        ),
      if (widget.overview) ...[
        const SizedBox(height: 28),
        Text('Recent orders', style: Theme.of(context).textTheme.titleLarge),
        StreamBuilder<List<Record>>(
          stream: CommerceScope.of(context).staff
              ?.orders(AuthScope.of(context).account!.restaurantId!, 'admin'),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Text('Recent orders are offline.');
            }
            if (!snapshot.hasData) {
              return const Text('Waiting for live orders.');
            }
            if (snapshot.data!.isEmpty) return const Text('No orders yet.');
            return Column(
              children: [
                for (final order in snapshot.data!.take(5))
                  WorkOrderCard(order: order, role: 'admin', actions: false),
              ],
            );
          },
        ),
      ],
    ],
  );
}
