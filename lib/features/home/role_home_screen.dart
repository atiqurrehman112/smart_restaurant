import 'package:material_ui/material_ui.dart';

import '../auth/auth_scope.dart';
import '../auth/models/auth_account.dart';
import '../auth/widgets/auth_frame.dart';
import '../orders/order_pages.dart';

// Created only behind SessionGate. Future data operations must also be secured
// by backend rules; showing a dashboard is not a security boundary by itself.
class RoleHomeScreen extends StatelessWidget {
  const RoleHomeScreen({super.key, required this.role});
  final AppRole role;

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    final user = auth.account!;
    final title = switch (role) {
      AppRole.customer => 'Customer Home',
      AppRole.admin => 'Admin Dashboard',
      AppRole.waiter => 'Waiter Dashboard',
      AppRole.kitchen => 'Kitchen Dashboard',
    };
    return AuthFrame(
      title: title,
      description: 'Development placeholder · Phase 2',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            user.isAnonymous
                ? 'You are continuing as a guest.'
                : 'Signed in as ${user.email ?? 'your account'}.',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          if (role != AppRole.customer)
            Text('Restaurant: ${user.restaurantId}'),
          if (user.isAnonymous) ...[
            const Text(
              'Guest access is limited. Registered account features require a verified email.',
            ),
            const Text(
              'Link your guest account before logging out to keep access to this identity.',
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: auth.busy
                  ? null
                  : () => Navigator.of(context).pushNamed('/signup'),
              child: const Text(
                'Create a permanent account',
                textAlign: TextAlign.center,
              ),
            ),
          ],
          const SizedBox(height: 20),
          const OrdersListPage(staff: true, embedded: true),
          const Text(
            'Order acceptance, kitchen processing and service controls arrive in Phase 6. Loyalty is not implemented.',
          ),
          const SizedBox(height: 24),
          SubmitButton(
            label: 'Log out',
            onPressed: () async {
              final navigator = Navigator.of(context);
              if (await auth.signOut() && navigator.mounted) {
                navigator.pushNamedAndRemoveUntil('/', (_) => false);
              }
            },
          ),
          TextButton(
            onPressed: auth.busy ? null : auth.refreshSession,
            child: const Text('Refresh access'),
          ),
        ],
      ),
    );
  }
}
