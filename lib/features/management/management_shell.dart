import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/widgets/brand_mark.dart';
import '../auth/auth_scope.dart';
import '../auth/models/auth_account.dart';
import '../orders/commerce_scope.dart';
import 'analytics.dart';
import 'order_queue.dart';
import 'staff_management_page.dart';
import 'staff_repository.dart';
import '../notifications/notification_pages.dart';
import '../hospitality/assistance_page.dart';
import '../hospitality/admin_reviews_page.dart';
import '../hospitality/loyalty_management_page.dart';

class ManagementShell extends StatefulWidget {
  const ManagementShell({super.key, required this.role});
  final AppRole role;
  @override
  State<ManagementShell> createState() => _ManagementShellState();
}

class _ManagementShellState extends State<ManagementShell> {
  String _selected = 'Overview';
  bool _extended = true;
  Future<Record>? _context;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _context ??= CommerceScope.of(context).staff?.context();
  }

  List<String> get _destinations => widget.role == AppRole.admin
      ? [
          'Overview',
          'Orders',
          'Kitchen',
          'Menu Management',
          'Table Management',
          'Staff Management',
          'Analytics',
          'Assistance',
          'Reviews',
          'Loyalty and Rewards',
          'Settings',
        ]
      : widget.role == AppRole.kitchen
      ? ['Kitchen']
      : ['Orders', 'Assistance', 'Reward fulfilment'];
  @override
  void initState() {
    super.initState();
    _selected = _destinations.first;
  }

  IconData _icon(String value) => switch (value) {
    'Overview' => Icons.dashboard_outlined,
    'Orders' => Icons.receipt_long_outlined,
    'Kitchen' => Icons.soup_kitchen_outlined,
    'Menu Management' => Icons.restaurant_menu,
    'Table Management' => Icons.table_restaurant_outlined,
    'Staff Management' => Icons.badge_outlined,
    'Analytics' => Icons.bar_chart_rounded,
    'Reviews' => Icons.star_outline_rounded,
    'Assistance' => Icons.support_agent_rounded,
    'Loyalty and Rewards' ||
    'Reward fulfilment' => Icons.workspace_premium_outlined,
    'Settings' => Icons.settings_outlined,
    _ => Icons.more_horiz,
  };
  void _select(String value) {
    if (value == 'Menu Management' || value == 'Table Management') {
      Navigator.of(context).pushNamed(
        value == 'Menu Management' ? '/manage-menu' : '/manage-tables',
      );
    } else {
      setState(() => _selected = value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide =
        MediaQuery.sizeOf(context).width >= 1050 &&
        MediaQuery.textScalerOf(context).scale(16) < 24;
    final account = AuthScope.of(context).account!;
    Widget navigation({bool drawer = false}) => ListView(
      padding: const EdgeInsets.all(12),
      children: [
        if (_extended || drawer)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                const BrandMark(size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Smart Restaurant',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
          ),
        if (!drawer)
          IconButton(
            tooltip: _extended ? 'Collapse navigation' : 'Expand navigation',
            onPressed: () => setState(() => _extended = !_extended),
            icon: const Icon(Icons.menu_open_rounded),
          ),
        for (final entry in _destinations)
          if (!_extended && !drawer)
            IconButton(
              tooltip: entry,
              isSelected: _selected == entry,
              selectedIcon: Icon(_icon(entry), color: AppTheme.gold),
              onPressed: () => _select(entry),
              icon: Icon(_icon(entry)),
            )
          else
            Tooltip(
              message: entry,
              child: ListTile(
                selected: _selected == entry,
                selectedColor: AppTheme.gold,
                selectedTileColor: AppTheme.gold.withValues(alpha: .11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                leading: Icon(_icon(entry)),
                title: _extended || drawer ? Text(entry) : null,
                onTap: () {
                  if (drawer) Navigator.pop(context);
                  _select(entry);
                },
              ),
            ),
      ],
    );
    final content = switch (_selected) {
      'Overview' => const AnalyticsPage(overview: true),
      'Analytics' => const AnalyticsPage(),
      'Orders' => OrderQueue(role: widget.role.name),
      'Kitchen' => OrderQueue(role: widget.role.name, kitchen: true),
      'Staff Management' => const StaffManagementPage(),
      'Settings' => const OperationsSettingsPage(),
      'Assistance' => const AssistancePage(staff: true, embedded: true),
      'Reviews' => const AdminReviewsPage(),
      'Loyalty and Rewards' ||
      'Reward fulfilment' => const LoyaltyManagementPage(),
      _ => const Text('Choose a dashboard section.'),
    };
    final shortcuts = widget.role == AppRole.admin
        ? ['Overview', 'Orders', 'Assistance', 'Table Management']
        : _destinations;
    return Scaffold(
      bottomNavigationBar:
          wide ||
              shortcuts.length < 2 ||
              MediaQuery.viewInsetsOf(context).bottom > 0
          ? null
          : Material(
              color: AppTheme.surface,
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    for (final entry in shortcuts)
                      Expanded(
                        child: Semantics(
                          selected: _selected == entry,
                          button: true,
                          child: InkWell(
                            onTap: () => _select(entry),
                            key: ValueKey('shortcut-$entry'),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 10,
                                horizontal: 2,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    _icon(entry),
                                    color: _selected == entry
                                        ? AppTheme.gold
                                        : AppTheme.muted,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    switch (entry) {
                                      'Overview' => 'Today',
                                      'Table Management' => 'Tables',
                                      'Assistance' => 'Service',
                                      'Reward fulfilment' => 'Rewards',
                                      _ => 'Queue',
                                    },
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: _selected == entry
                                          ? AppTheme.gold
                                          : AppTheme.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
      appBar: AppBar(
        title: Text(
          '${staffRoleName(widget.role.name)} Dashboard',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        actions: [
          const NotificationBell(),
          TextButton(
            onPressed: () async {
              final navigator = Navigator.of(context);
              if (await AuthScope.of(context).signOut() && navigator.mounted) {
                navigator.pushNamedAndRemoveUntil('/', (_) => false);
              }
            },
            child: const Text('Log out'),
          ),
        ],
      ),
      drawer: wide
          ? null
          : Drawer(child: SafeArea(child: navigation(drawer: true))),
      body: SafeArea(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (wide)
              SizedBox(width: _extended ? 248 : 76, child: navigation()),
            if (wide) const VerticalDivider(width: 1),
            Expanded(
              child: SingleChildScrollView(
                key: PageStorageKey(_selected),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.all(wide ? 32 : 16),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1450),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FutureBuilder<Record>(
                          future: _context,
                          builder: (context, snapshot) => Row(
                            children: [
                              const Icon(
                                Icons.storefront_outlined,
                                size: 20,
                                color: AppTheme.gold,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Assigned restaurant · ${snapshot.data?['name'] ?? account.restaurantId}',
                                  style: Theme.of(context).textTheme.labelLarge,
                                ),
                              ),
                              if (snapshot.hasError)
                                IconButton(
                                  tooltip: 'Retry restaurant details',
                                  icon: const Icon(Icons.refresh),
                                  onPressed: () => setState(
                                    () =>
                                        _context = CommerceScope.of(context)
                                            .staff
                                            ?.context(),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        KeyedSubtree(key: ValueKey(_selected), child: content),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class OperationsSettingsPage extends StatefulWidget {
  const OperationsSettingsPage({super.key});
  @override
  State<OperationsSettingsPage> createState() => _OperationsSettingsPageState();
}

class _OperationsSettingsPageState extends State<OperationsSettingsPage> {
  final _zone = TextEditingController();
  bool _started = false, _busy = false;
  String? _message;
  @override
  void dispose() {
    _zone.dispose();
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

  Future<void> _load() async {
    setState(() => _busy = true);
    try {
      final data = await CommerceScope.of(context).staff!.context();
      if (mounted) _zone.text = data['timeZone'] as String;
    } catch (_) {
      if (mounted) {
        setState(() => _message = 'Settings unavailable. Reconnect and retry.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await CommerceScope.of(context).staff!
          .call('saveOperationsSettings', {'timeZone': _zone.text.trim()});
      if (mounted) setState(() => _message = 'Restaurant timezone saved.');
    } catch (e) {
      if (mounted) {
        setState(
          () => _message = e is StaffFailure
              ? e.message
              : 'Settings could not be saved.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        'Restaurant settings',
        style: Theme.of(context).textTheme.headlineMedium,
      ),
      const Text(
        'Currency: PKR. Timezone is locked after the first order to preserve historical day boundaries. Changes then require a separate migration.',
      ),
      const SizedBox(height: 20),
      TextField(
        controller: _zone,
        enabled: !_busy,
        decoration: const InputDecoration(
          labelText: 'IANA restaurant timezone',
        ),
      ),
      if (_message != null) Text(_message!),
      if (_busy) const LinearProgressIndicator(),
      Wrap(
        spacing: 12,
        children: [
          FilledButton(
            onPressed: _busy ? null : _save,
            child: const Text('Save restaurant settings'),
          ),
          TextButton(
            onPressed: _busy ? null : _load,
            child: const Text('Reload settings'),
          ),
        ],
      ),
      const Text(
        'Manage charges and ordering availability in Menu Management. Set the stamp policy in Loyalty and Rewards. Payments are recorded at the counter.',
      ),
    ],
  );
}
