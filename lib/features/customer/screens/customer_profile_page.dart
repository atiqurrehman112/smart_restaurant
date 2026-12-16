import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../auth/auth_scope.dart';
import '../../auth/widgets/auth_frame.dart';
import '../widgets/customer_widgets.dart';

class CustomerProfilePage extends StatelessWidget {
  const CustomerProfilePage({super.key});
  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    final account = auth.account!;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeading('Your profile'),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const CircleAvatar(
                        radius: 25,
                        backgroundColor: Color(0xff393328),
                        child: Icon(
                          Icons.person_outline_rounded,
                          color: AppTheme.gold,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              account.isAnonymous
                                  ? 'Our welcome guest'
                                  : account.displayName ?? 'Customer',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            if (account.email != null) Text(account.email!),
                            Text(
                              account.isAnonymous
                                  ? 'Guest account \u00b7 Not linked'
                                  : account.emailVerified
                                  ? 'Email verified'
                                  : 'Email not verified',
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (account.isAnonymous) ...[
                    const SizedBox(height: 16),
                    const Text(
                      'Link your account before signing out to keep your orders and stamps. Signing out clears your cart.',
                    ),
                    const SizedBox(height: 18),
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
                ],
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Column(
                children: [
                  ListTile(
                    title: const Text('Order history'),

                    leading: const Icon(
                      Icons.receipt_long_outlined,
                      color: AppTheme.gold,
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).pushNamed('/orders'),
                  ),
                  ListTile(
                    title: const Text('Loyalty rewards'),

                    leading: const Icon(
                      Icons.workspace_premium_outlined,
                      color: AppTheme.gold,
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).pushNamed('/rewards'),
                  ),
                  ListTile(
                    title: const Text('Reviews'),

                    leading: const Icon(
                      Icons.rate_review_outlined,
                      color: AppTheme.gold,
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).pushNamed('/review'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const AuthNotice(),
            OutlinedButton.icon(
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Log out'),
              onPressed: auth.busy
                  ? null
                  : () async {
                      final navigator = Navigator.of(context);
                      if (await auth.signOut() && navigator.mounted) {
                        navigator.pushNamedAndRemoveUntil('/', (_) => false);
                      }
                    },
            ),
          ],
        ),
      ),
    );
  }
}
