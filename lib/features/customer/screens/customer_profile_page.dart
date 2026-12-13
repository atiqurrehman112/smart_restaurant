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
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.person_outline_rounded,
                    size: 42,
                    color: AppTheme.gold,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    account.isAnonymous
                        ? 'Our welcome guest'
                        : account.displayName ?? 'Customer',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 12),
                  Text(account.email ?? 'No email linked'),
                  const SizedBox(height: 12),
                  Text(
                    account.isAnonymous
                        ? 'Guest account · Not linked'
                        : account.emailVerified
                        ? 'Email verified'
                        : 'Email not verified',
                  ),
                  if (account.isAnonymous) ...[
                    const SizedBox(height: 16),
                    const Text(
                      'Create a permanent account to keep your identity. Your guest UID will be linked securely. Logging out clears your local cart.',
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
            const SizedBox(height: 24),
            ListTile(
              title: const Text('Order history'),
              subtitle: const Text('Your current and past orders'),
              trailing: const Icon(Icons.receipt_long_outlined),
              onTap: () => Navigator.of(context).pushNamed('/orders'),
            ),
            for (final feature in ['Loyalty rewards', 'Reviews'])
              ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  vertical: 8,
                  horizontal: 8,
                ),
                title: Text(feature),
                subtitle: const Text('Coming in a later phase'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => showDialog<void>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: Text(feature),
                    content: const Text(
                      'Development placeholder. This feature is not available yet.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Close'),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 24),
            const AuthNotice(),
            SubmitButton(
              label: 'Log out',
              onPressed: () async {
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
