import '../smart_waiter/waiter_page.dart';
import '../../shared/display_time.dart';

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../auth/auth_scope.dart';
import '../auth/models/auth_account.dart';
import 'notification_controller.dart';
import 'notification_models.dart';

String notificationRoute(AppRole? role, OrderNotification item) =>
    switch (item.targetType) {
      'assistance' =>
        role == AppRole.customer ? '/assistance' : '/staff-assistance',
      'loyalty' ||
      'redemption' => role == AppRole.customer ? '/rewards' : '/staff-loyalty',
      _ =>
        role == AppRole.customer || role == AppRole.admin
            ? '/order'
            : '/operational-order',
    };

void openNotification(BuildContext context, OrderNotification item) {
  final account = AuthScope.of(context).account;
  if (account?.hasAccess != true) return;
  if (account!.role != AppRole.customer &&
      account.restaurantId != item.restaurantId) {
    return;
  }
  NotificationScope.of(context).dismiss();
  Navigator.of(context).pushNamed(
    notificationRoute(account.role, item),
    arguments: item.targetType == 'order'
        ? item.orderId
        : item.targetType == 'assistance'
        ? item.targetId
        : item.restaurantId,
  );
}

class NotificationBell extends StatelessWidget {
  const NotificationBell({super.key});
  @override
  Widget build(BuildContext context) {
    final state = NotificationScope.of(context);
    return IconButton(
      tooltip:
          'Notifications${state.unread > 0 ? ' · ${state.unread} unread in latest 50' : ''}',
      onPressed: () => Navigator.of(context).pushNamed('/notifications'),
      icon: Badge(
        isLabelVisible: state.unread > 0,
        label: Text('${state.unread}'),
        child: const Icon(Icons.notifications_outlined),
      ),
    );
  }
}

class ForegroundNotificationBanner extends StatelessWidget {
  const ForegroundNotificationBanner({super.key, required this.onOpen});
  final void Function(OrderNotification) onOpen;
  @override
  Widget build(BuildContext context) {
    final state = NotificationScope.of(context),
        item = NotificationScope.of(context).alert;
    if (item == null) return const SizedBox.shrink();
    return Material(
      color: AppTheme.surface,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            const Icon(
              Icons.notifications_active_outlined,
              color: AppTheme.gold,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                [
                  item.title,
                  item.orderNumber,
                  item.tableLabel,
                ].where((part) => part.isNotEmpty).join(' · '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            TextButton(
              onPressed: () => onOpen(item),
              child: const Text('Open'),
            ),
            IconButton(
              tooltip: 'Dismiss alert',
              onPressed: state.dismiss,
              icon: const Icon(Icons.close),
            ),
          ],
        ),
      ),
    );
  }
}

class NotificationCenterPage extends StatelessWidget {
  const NotificationCenterPage({super.key});
  @override
  Widget build(BuildContext context) {
    final state = NotificationScope.of(context);
    final batch = state.batch;
    return Scaffold(
      floatingActionButton: const WaiterButton(),
      appBar: AppBar(title: const Text('Notifications')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 92),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Your notification center',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  '${state.unread} unread in your latest 50 events. Read state syncs across your devices.',
                ),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  leading: const Icon(Icons.tune_rounded),
                  title: const Text('Alert preferences'),
                  children: [
                    const Text(
                      'Real-time in-app delivery. Background push is not enabled.',
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Foreground banners'),
                      value: state.banners,
                      onChanged: (value) =>
                          state.preferences(showBanners: value),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Notification sounds'),
                      subtitle: const Text(
                        'Muted by default. Browser and device policy may keep sounds silent. Preferences last for this signed-in session.',
                      ),
                      value: state.sound,
                      onChanged: (value) => state.preferences(playSound: value),
                    ),
                  ],
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: state.busy || batch == null || batch.offline
                        ? null
                        : () => state.mark(),
                    icon: const Icon(Icons.done_all),
                    label: const Text('Mark all as read'),
                  ),
                ),
                if (state.busy) const LinearProgressIndicator(),
                if (state.loading)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(
                      child: CircularProgressIndicator(
                        semanticsLabel: 'Loading notifications',
                      ),
                    ),
                  ),
                if (state.error != null) ...[
                  Text(state.error!),
                  TextButton(
                    onPressed: state.retry,
                    child: const Text('Retry notifications'),
                  ),
                ],
                if (batch?.offline == true) ...[
                  const Text(
                    'Offline · cached notifications and read state. Waiting for reconnection.',
                  ),
                  TextButton(
                    onPressed: state.retry,
                    child: const Text('Reconnect notifications'),
                  ),
                ],
                if (!state.loading && batch?.items.isEmpty == true)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Text(
                      'No notifications yet. Order updates will appear here.',
                    ),
                  ),
                for (final item in batch?.items ?? <OrderNotification>[])
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                batch!.isRead(item)
                                    ? Icons.notifications_none
                                    : Icons.circle,
                                size: batch.isRead(item) ? 18 : 12,
                                color: batch.isRead(item)
                                    ? AppTheme.muted
                                    : AppTheme.gold,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  item.title,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            [
                              item.orderNumber,
                              item.restaurantName,
                              item.tableLabel,
                            ].where((part) => part.isNotEmpty).join(' · '),
                          ),
                          Text(
                            '${displayTime(item.createdAt)} · ${batch.isRead(item) ? 'Read' : 'Unread'}',
                          ),
                          Wrap(
                            spacing: 12,
                            runSpacing: 8,
                            children: [
                              TextButton(
                                onPressed: () =>
                                    openNotification(context, item),
                                child: Text(item.navigationLabel),
                              ),
                              if (!batch.isRead(item))
                                TextButton(
                                  onPressed: state.busy || batch.offline
                                      ? null
                                      : () => state.mark(id: item.id),
                                  child: const Text('Mark as read'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
