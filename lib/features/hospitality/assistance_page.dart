import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../auth/auth_scope.dart';
import '../auth/models/auth_account.dart';
import '../tables/table_scope.dart';
import 'hospitality_repository.dart';

class AssistancePage extends StatefulWidget {
  const AssistancePage({
    super.key,
    this.staff = false,
    this.embedded = false,
    this.requestId,
  });
  final bool staff, embedded;
  final String? requestId;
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

  String _type = 'waiter', _filter = 'active', _table = 'all';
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
        if (_message.text.trim().length > 240) {
          throw const HospitalityFailure('Use at most 240 message characters.');
        }
        if (!await tables.refresh() || !tables.verified) {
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
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Request confirmed. Follow its actual status below.'),
          ),
        );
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.staff ? 'Assistance requests' : 'How can we help?',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 12),
          if (!widget.staff) ...[
            Text(
              tables.verified
                  ? 'Verified ${session!.restaurantName} · ${session.tableLabel}'
                  : 'An active verified table session is required for a new request.',
            ),
            const Text(
              'Requested means received by the system. Only an actual staff acknowledgement changes its status; no arrival time is promised.',
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final type in ['waiter', 'water', 'bill', 'other'])
                  ChoiceChip(
                    label: Text(requestLabel(type)),
                    selected: _type == type,
                    onSelected: _busy || _pending != null
                        ? null
                        : (_) => setState(() => _type = type),
                  ),
              ],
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
            if (!tables.verified)
              TextButton(
                onPressed: () =>
                    Navigator.of(context)
                        .pushNamedAndRemoveUntil('/customer', (_) => false),
                child: const Text('Reconnect at Scan QR'),
              ),
          ],
          if (_busy) const LinearProgressIndicator(),
          if (_error != null) Text(_error!),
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
                            Text('Selected request · ${record['tableLabel']}'),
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
                    Text(
                      widget.staff
                          ? '$active active requests in latest 100'
                          : 'This dining session · latest 100 requests',
                    ),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        DropdownMenu<String>(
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
                                DropdownMenuEntry(value: label, label: label),
                            ],
                          ),
                      ],
                    ),
                    if (visible.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('No matching assistance requests.'),
                      ),
                    for (final r in visible)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${r['tableLabel']} · ${requestLabel(r['type'] as String)}',
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              Text(
                                'Status: ${r['status']} · Submitted ${recordTime(r['createdAt'])}',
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
                                Text('Resolved ${recordTime(r['resolvedAt'])}'),
                              if (widget.staff && r['status'] == 'requested')
                                TextButton(
                                  onPressed: _busy
                                      ? null
                                      : () => _update(r, 'acknowledged'),
                                  child: const Text('Acknowledge request'),
                                ),
                              if (widget.staff && r['status'] == 'acknowledged')
                                TextButton(
                                  onPressed: _busy
                                      ? null
                                      : () => _update(r, 'resolved'),
                                  child: const Text('Resolve request'),
                                ),
                              if (!widget.staff && r['status'] == 'requested')
                                TextButton(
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
    );
  }
}
