import 'dart:async';

import '../../shared/display_time.dart';
import '../auth/widgets/staff_access.dart';

import 'package:material_ui/material_ui.dart';

import '../auth/auth_scope.dart';
import 'models/table_models.dart';
import 'table_scope.dart';
import 'printable_qr_dialog.dart';
import 'table_editor_dialog.dart';

class AdminTablesScreen extends StatefulWidget {
  const AdminTablesScreen({super.key});
  @override
  State<AdminTablesScreen> createState() => _AdminTablesScreenState();
}

class _AdminTablesScreenState extends State<AdminTablesScreen> {
  TableOverview? _overview;
  String? _error;
  bool _busy = false;
  bool _qrFlow = false;
  bool _started = false;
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
      _occupancy = Timer.periodic(const Duration(minutes: 1), (_) {
        if (mounted &&
            !_busy &&
            !_qrFlow &&
            ModalRoute.of(context)?.isCurrent == true &&
            WidgetsBinding.instance.lifecycleState ==
                AppLifecycleState.resumed) {
          _load();
        }
      });
      _load();
    }
  }

  Future<void> _load() async {
    final repo = TableScope.of(context).repository;
    if (repo == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final overview = await repo.overview();
      if (mounted) setState(() => _overview = overview);
    } on TableOperationException catch (error) {
      if (mounted) {
        setState(() {
          _overview = null;
          _error = error.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _overview = null;
          _error = 'Table management is unavailable. Check your connection and retry.';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _operation(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    String? operationError;
    try {
      await action();
    } on TableOperationException catch (error) {
      operationError = error.message;
    } catch (_) {
      operationError = 'The operation failed. Refresh before trying again.';
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        await _load();
        if (mounted && operationError != null) {
          setState(() => _error = operationError);
        }
      }
    }
  }

  Future<bool> _confirm(String title, String message) async {
    var answered = false;
    void finish(BuildContext dialogContext, bool result) {
      if (answered) return;
      answered = true;
      Navigator.of(dialogContext).pop(result);
    }

    final route = DialogRoute<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => finish(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => finish(dialogContext, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    final confirmed = await Navigator.of(context).push(route);
    await route.completed;
    return confirmed ?? false;
  }

  Future<void> _edit([RestaurantTable? table]) async {
    // A second pointer event can land behind the closing confirmation.
    if (_busy || _qrFlow) return;
    final values = await showDialog<TableEditValues>(
      context: context,
      useRootNavigator: false,
      builder: (context) => TableEditorDialog(table: table),
    );
    if (values == null || !mounted) return;
    final repo = TableScope.of(context).repository!;
    await _operation(
      () => table == null
          ? repo.createTable(values.label, values.capacity, values.active)
          : repo.updateTable(
              table,
              values.label,
              values.capacity,
              values.active,
            ),
    );
  }

  Future<void> _qr(RestaurantTable table) async {
    if (_busy || _qrFlow || !table.active) return;
    final scope = TableScope.of(context);
    final owner = AuthScope.of(context).account;
    if (!scope.codec.configured) {
      setState(
        () => _error = 'Configure QR_WEB_BASE_URL before generating printable invitations.',
      );
      return;
    }
    setState(() {
      _qrFlow = true;
      _error = null;
    });
    try {
      if (!await _confirm(
        table.hasQr ? 'Regenerate QR?' : 'Generate QR?',
        '${table.hasQr ? 'The previous QR and all existing sessions for this table will be revoked. ' : ''}'
        '${scope.codec.localOnly ? 'DEVELOPMENT URL: this QR is only for the configured local environment, not other physical devices. ' : ''}'
        'The private link is shown once. Copy or export it before closing.',
      )) {
        return;
      }
      if (!mounted) return;
      setState(() => _busy = true);
      final generated = await scope.repository!.rotateQr(table.id);
      if (!mounted || AuthScope.of(context).account?.uid != owner?.uid) return;
      setState(() => _busy = false);
      final resultRoute = DialogRoute<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => StaffAccess(
          restaurantId: table.restaurantId,
          child: PrintableQrDialog(
            name: _overview!.restaurant.name,
            table: table,
            link: scope.codec.link(generated.reference),
            local: scope.codec.localOnly,
          ),
        ),
      );
      await Navigator.of(context).push(resultRoute);
      await resultRoute.completed;
    } on TableOperationException catch (error) {
      if (mounted) {
        setState(
          () => _error =
              '${error.message} Refresh table status before trying again; the request may already have rotated the QR.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'The invitation could not be displayed. Refresh table status before regenerating; the earlier request may have succeeded.',
        );
      }
    } finally {
      if (mounted) {
        final generationError = _error;
        setState(() {
          _busy = false;
          _qrFlow = false;
        });
        await _load();
        if (mounted && generationError != null) {
          setState(() => _error = generationError);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final overview = _overview;
    return Scaffold(
      appBar: AppBar(title: const Text('Table Management')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1280),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 20,
                    children: [
                      Text(
                        'Dining tables',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      TextButton(
                        onPressed: () async {
                          final auth = AuthScope.of(context);
                          final navigator = Navigator.of(context);
                          if (await auth.signOut() && navigator.mounted) {
                            navigator.pushNamedAndRemoveUntil(
                              '/',
                              (_) => false,
                            );
                          }
                        },
                        child: const Text('Log out'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  OutlinedButton(
                    onPressed: () =>
                        Navigator.of(context).pushNamed('/manage-menu'),
                    child: const Text('Menu Management'),
                  ),
                  const SizedBox(height: 20),
                  OutlinedButton(
                    onPressed: () =>
                        Navigator.of(context).pushNamed('/incoming-orders'),
                    child: const Text('Incoming orders'),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    overview?.restaurant.name ?? 'Only your trusted restaurant assignment is accessible.',
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Manage scoped tables and printable invitations. QR invitations do not prove physical presence.',
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(_error!),
                    ),
                  if (_busy) const LinearProgressIndicator(),
                  if (_busy && _qrFlow)
                    const Text('Generating table invitation...'),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed:
                            _busy || TableScope.of(context).repository == null
                            ? null
                            : _edit,
                        icon: const Icon(Icons.add),
                        label: const Text('Add table'),
                      ),
                      OutlinedButton(
                        onPressed: _busy ? null : _load,
                        child: const Text('Refresh tables'),
                      ),
                    ],
                  ),
                  if (overview != null) ...[
                    const SizedBox(height: 24),
                    Text(
                      '${overview.tables.where((t) => t.active && !t.occupied).length} available · '
                      '${overview.tables.where((t) => t.active && t.occupied).length} in use · '
                      '${overview.tables.where((t) => !t.active).length} inactive',
                    ),
                    const SizedBox(height: 16),
                    if (overview.tables.isEmpty)
                      const Text('No tables yet. Add your first table.'),
                    LayoutBuilder(
                      builder: (context, size) => Wrap(
                        spacing: 16,
                        runSpacing: 16,
                        children: [
                          for (final table in overview.tables)
                            SizedBox(
                              width: size.maxWidth < 600
                                  ? size.maxWidth
                                  : (size.maxWidth -
                                            (size.maxWidth >= 1000 ? 32 : 16)) /
                                        (size.maxWidth >= 1000 ? 3 : 2),
                              child: Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          CircleAvatar(
                                            radius: 18,
                                            backgroundColor: Theme.of(context)
                                                .colorScheme
                                                .surfaceContainerHigh,
                                            child: Icon(
                                              Icons.table_restaurant_outlined,
                                              size: 20,
                                              color: !table.active
                                                  ? Theme.of(context)
                                                        .colorScheme
                                                        .outline
                                                  : table.occupied
                                                  ? Theme.of(context)
                                                        .colorScheme
                                                        .primary
                                                  : const Color(0xff91dab6),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              table.label,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleLarge,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        '${table.capacity} seats · ${!table.active
                                            ? 'Inactive'
                                            : table.occupied
                                            ? 'In use'
                                            : 'Available'}',
                                      ),
                                      Text(
                                        '${table.activeSessions} active diners',
                                      ),
                                      if (table.openOrders > 0)
                                        Text('${table.openOrders} open orders'),
                                      const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 8,
                                        children: [
                                          TextButton(
                                            onPressed: _busy || _qrFlow
                                                ? null
                                                : () => _edit(table),
                                            child: Text('Edit ${table.label}'),
                                          ),
                                          TextButton(
                                            onPressed:
                                                _busy ||
                                                    _qrFlow ||
                                                    !table.active
                                                ? null
                                                : () => _qr(table),
                                            child: Text(
                                              '${table.hasQr ? 'Regenerate' : 'Generate'} QR ${table.label}',
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),
                    Text(
                      'Active table sessions',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    if (overview.sessions.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Text('No active sessions.'),
                      ),
                    for (final session in overview.sessions)
                      Card(
                        child: ListTile(
                          isThreeLine: true,
                          title: Text(session.tableLabel),
                          subtitle: Text(
                            'Diner ${session.uid}\nNext expiry check ${displayTime(session.deadline)}',
                          ),
                          trailing: IconButton(
                            tooltip: 'Revoke session',
                            onPressed: _busy
                                ? null
                                : () async {
                                    if (await _confirm(
                                          'Revoke session?',
                                          'This diner will need a valid invitation to reconnect.',
                                        ) &&
                                        mounted) {
                                      await _operation(
                                        () =>
                                            TableScope.of(context).repository!
                                                .revoke(session),
                                      );
                                    }
                                  },
                            icon: const Icon(Icons.block_outlined),
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
