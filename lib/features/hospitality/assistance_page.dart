import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../auth/auth_scope.dart';
import '../auth/models/auth_account.dart';
import '../tables/table_scope.dart';
import 'hospitality_repository.dart';
import 'service_tiles.dart';
import '../../core/theme/app_theme.dart';
import '../customer/customer_controller.dart';
import '../customer/customer_scope.dart';

class TableServices extends StatelessWidget {
  const TableServices({super.key});
  @override
  Widget build(BuildContext context) {
    final tables = TableScope.of(context);
    final session = tables.session;
    final customer = CustomerScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Table services',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pushNamed('/assistance'),
              child: const Text('Requests'),
            ),
          ],
        ),
        if (!tables.verified)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              tables.busy
                  ? 'Checking your table...'
                  : 'Scan your table QR to request service.',
            ),
          ),
        ServiceTiles(
          compact: true,
          onChoose: tables.busy
              ? null
              : (type) {
                  if (!tables.verified || session == null) {
                    customer.selectTab(CustomerTab.scan);
                    return;
                  }
                  showModalBottomSheet<void>(
                    context: context,
                    useSafeArea: true,
                    isScrollControlled: true,
                    showDragHandle: true,
                    enableDrag: false,
                    constraints: const BoxConstraints(maxWidth: 560),
                    backgroundColor: AppTheme.charcoal,
                    builder: (context) {
                      final account = AuthScope.of(context).account;
                      final current = TableScope.of(context).session;
                      if (account?.uid != session.uid ||
                          account?.role != AppRole.customer ||
                          account?.hasAccess != true ||
                          current?.sessionId != session.sessionId) {
                        return SafeArea(
                          child: TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text(
                              'Session changed. Close and reconnect.',
                            ),
                          ),
                        );
                      }
                      return SafeArea(
                        top: false,
                        child: Padding(
                          padding: EdgeInsets.only(
                            bottom: MediaQuery.viewInsetsOf(context).bottom,
                          ),
                          child: SingleChildScrollView(
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
                            child: AssistancePage(
                              embedded: true,
                              initialType: type,
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
        ),
      ],
    );
  }
}

class AssistancePage extends StatefulWidget {
  const AssistancePage({
    super.key,
    this.staff = false,
    this.embedded = false,
    this.requestId,
    this.initialType = 'waiter',
  });
  final bool staff, embedded;
  final String? requestId;
  final String initialType;
  @override
  State<AssistancePage> createState() => _AssistancePageState();
}

class _AssistancePageState extends State<AssistancePage> {
  final _message = TextEditingController();
  Timer? _clock;
  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  late String _type = widget.initialType;
  late String _filter = widget.staff ? 'active' : 'all';
  String _table = 'all';
  String? _confirmed;
  String? _error;
  Map<String, dynamic>? _pending;
  bool _busy = false;
  @override
  void dispose() {
    _clock?.cancel();
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_busy) return;
    final tables = TableScope.of(context),
        repository = HospitalityScope.of(context);
    if (repository == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_pending == null) {
        final original = tables.session?.sessionId;
        if (_message.text.trim().length > 240) {
          throw const HospitalityFailure('Use at most 240 message characters.');
        }
        if (!await tables.refresh() ||
            !mounted ||
            !tables.verified ||
            original != tables.session?.sessionId) {
          throw const HospitalityFailure(
            'Reconnect your table session first. Your cart is kept.',
          );
        }
        _pending = {
          'restaurantId': tables.session!.restaurantId,
          'sessionId': tables.session!.sessionId,
          'type': _type,
          'message': _type == 'other' ? _message.text.trim() : '',
          'key': hospitalityKey(),
        };
      }
      await repository.call('createWaiterRequest', _pending!);
      _pending = null;
      if (mounted) {
        _message.clear();
        _confirmed = _type;
        if (!widget.embedded) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Request confirmed. Follow its actual status below.',
              ),
            ),
          );
        }
      }
    } catch (e) {
      if (e is HospitalityFailure && e.definitive) _pending = null;
      if (mounted) {
        setState(
          () => _error = e is HospitalityFailure ? e.message : 'Request could not be confirmed. Retry the same request or check history.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _update(HospitalityRecord record, String to) async {
    if (_busy) return;
    final repository = HospitalityScope.of(context);
    if (repository == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await repository.call('updateWaiterRequest', {
        'id': record['id'],
        'to': to,
      });
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = e is HospitalityFailure
              ? e.message
              : 'Action unavailable. Refresh and retry.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = AuthScope.of(context).account!,
        tables = TableScope.of(context);
    if (widget.staff &&
        ![AppRole.admin, AppRole.waiter].contains(account.role)) {
      return const Text(
        'Authorized waiter or administrator access is required.',
      );
    }
    final session = tables.session;
    return HospitalityFrame(
      title: 'Waiter assistance',
      embedded: widget.embedded,
      child: PopScope(
        canPop: !widget.embedded || widget.staff || !_busy,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.embedded && !widget.staff)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      tables.session?.tableLabel ?? 'Table services',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: _busy ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            if (_confirmed != null)
              Semantics(
                liveRegion: true,
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.check_circle_outline_rounded,
                          color: Color(0xff8ed4b0),
                          size: 34,
                        ),
                        Text(
                          'Request confirmed.',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        Text(requestLabel(_confirmed!)),
                        TextButton(
                          onPressed: () => setState(() => _confirmed = null),
                          child: const Text('Request another service'),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else
              Text(
                widget.staff ? 'Assistance requests' : 'How can we help?',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
            const SizedBox(height: 12),
            if (!widget.staff && _confirmed == null) ...[
              if (!widget.embedded || (!tables.verified && !_busy))
                Text(
                  tables.verified
                      ? 'Verified ${session!.restaurantName} · ${session.tableLabel}'
                      : 'An active verified table session is required for a new request.',
                ),
              if (!widget.embedded) const SizedBox(height: 16),
              ServiceTiles(
                selected: _type,
                onChoose: _busy || _pending != null
                    ? null
                    : (type) => setState(() {
                        _type = type;
                        _error = null;
                      }),
              ),
              if (_type == 'other')
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: TextField(
                    controller: _message,
                    enabled: !_busy && _pending == null,
                    maxLength: 240,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Assistance message (optional)',
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _busy || (!tables.verified && _pending == null)
                    ? null
                    : _send,
                child: Text(
                  _pending == null
                      ? 'Send assistance request'
                      : 'Retry same assistance request',
                ),
              ),
              if (!tables.verified && !_busy)
                TextButton(
                  onPressed: () {
                    CustomerScope.of(context).selectTab(CustomerTab.scan);
                    Navigator.of(context)
                        .pushNamedAndRemoveUntil('/customer', (_) => false);
                  },
                  child: const Text('Reconnect at Scan QR'),
                ),
            ],
            if (_busy) const LinearProgressIndicator(),
            if (_error != null)
              Semantics(
                liveRegion: true,
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: 20),
            if (widget.requestId != null)
              HospitalityDocument(
                path: 'waiterRequests/${widget.requestId}',
                builder: (record) => record.isEmpty
                    ? const Text('Request unavailable.')
                    : Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Selected request · ${record['tableLabel']}',
                              ),
                              Text(
                                '${requestLabel(record['type'] as String)} · ${record['status']}',
                              ),
                              Text(recordTime(record['createdAt'])),
                              if ((record['message'] as String).isNotEmpty)
                                Text(record['message'] as String),
                            ],
                          ),
                        ),
                      ),
              ),
            if (widget.staff || session != null)
              HospitalityRecords(
                collection: 'waiterRequests',
                limit: 100,
                filters: widget.staff
                    ? {'restaurantId': account.restaurantId}
                    : {
                        'customerUid': account.uid,
                        'sessionId': session!.sessionId,
                      },
                builder: (records) {
                  final active = records
                      .where(
                        (r) =>
                            ['requested', 'acknowledged'].contains(r['status']),
                      )
                      .length;
                  final tables =
                      records
                          .map((r) => r['tableLabel'] as String)
                          .toSet()
                          .toList()
                        ..sort();
                  if (_table != 'all' && !tables.contains(_table)) {
                    tables.add(_table);
                  }
                  final visible = records
                      .where(
                        (r) =>
                            (_filter == 'all' ||
                                _filter == 'active' &&
                                    [
                                      'requested',
                                      'acknowledged',
                                    ].contains(r['status']) ||
                                r['status'] == _filter) &&
                            (_table == 'all' || r['tableLabel'] == _table),
                      )
                      .toList();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!widget.staff && records.isEmpty)
                        const SizedBox.shrink()
                      else
                        Text(
                          widget.staff
                              ? '$active active requests in latest 100'
                              : 'Session history · latest 100 requests',
                        ),
                      const SizedBox(height: 14),
                      if (widget.staff ||
                          (!widget.embedded && records.isNotEmpty))
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            DropdownMenu<String>(
                              width: (MediaQuery.sizeOf(context).width - 80)
                                  .clamp(120, 220)
                                  .toDouble(),
                              initialSelection: _filter,
                              label: const Text('Request status'),
                              onSelected: (v) =>
                                  setState(() => _filter = v ?? 'active'),
                              dropdownMenuEntries: [
                                for (final s in [
                                  'active',
                                  'all',
                                  'requested',
                                  'acknowledged',
                                  'resolved',
                                  'cancelled',
                                ])
                                  DropdownMenuEntry(value: s, label: s),
                              ],
                            ),
                            if (widget.staff)
                              DropdownMenu<String>(
                                initialSelection: _table,
                                label: const Text('Table filter'),
                                onSelected: (v) =>
                                    setState(() => _table = v ?? 'all'),
                                dropdownMenuEntries: [
                                  const DropdownMenuEntry(
                                    value: 'all',
                                    label: 'All tables',
                                  ),
                                  for (final label in tables)
                                    DropdownMenuEntry(
                                      value: label,
                                      label: label,
                                    ),
                                ],
                              ),
                          ],
                        ),
                      if (visible.isEmpty &&
                          (widget.staff || records.isNotEmpty))
                        const Padding(
                          padding: EdgeInsets.all(24),
                          child: Text('No matching assistance requests.'),
                        ),
                      for (final r in visible)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${r['tableLabel']} · ${requestLabel(r['type'] as String)}',
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Icon(
                                      switch (r['status']) {
                                        'resolved' =>
                                          Icons.check_circle_outline,
                                        'acknowledged' =>
                                          Icons.done_all_rounded,
                                        'cancelled' => Icons.cancel_outlined,
                                        _ => Icons.schedule_rounded,
                                      },
                                      size: 18,
                                      color: r['status'] == 'resolved'
                                          ? const Color(0xff8ed4b0)
                                          : AppTheme.gold,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Status: ${r['status']} · Submitted ${recordTime(r['createdAt'])}',
                                      ),
                                    ),
                                  ],
                                ),
                                if ([
                                      'requested',
                                      'acknowledged',
                                    ].contains(r['status']) &&
                                    r['createdAt'] is Timestamp)
                                  Text(
                                    'Waiting ${DateTime.now().difference((r['createdAt'] as Timestamp).toDate()).inMinutes.clamp(0, 999999)} min since submission',
                                  ),
                                if ((r['message'] as String).isNotEmpty)
                                  Text(r['message'] as String),
                                if (r['acknowledgedAt'] != null)
                                  Text(
                                    'Acknowledged ${recordTime(r['acknowledgedAt'])}',
                                  ),
                                if (r['resolvedAt'] != null)
                                  Text(
                                    'Resolved ${recordTime(r['resolvedAt'])}',
                                  ),
                                if (widget.staff && r['status'] == 'requested')
                                  FilledButton.tonal(
                                    onPressed: _busy
                                        ? null
                                        : () => _update(r, 'acknowledged'),
                                    child: const Text('Acknowledge request'),
                                  ),
                                if (widget.staff &&
                                    r['status'] == 'acknowledged')
                                  FilledButton.tonal(
                                    onPressed: _busy
                                        ? null
                                        : () => _update(r, 'resolved'),
                                    child: const Text('Resolve request'),
                                  ),
                                if (!widget.staff && r['status'] == 'requested')
                                  FilledButton.tonal(
                                    onPressed: _busy
                                        ? null
                                        : () => _update(r, 'cancelled'),
                                    child: const Text('Cancel request'),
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
        ),
      ),
    );
  }
}
