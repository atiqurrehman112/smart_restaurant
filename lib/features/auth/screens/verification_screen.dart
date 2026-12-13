import 'package:material_ui/material_ui.dart';

import '../auth_scope.dart';
import '../widgets/auth_frame.dart';

class VerificationScreen extends StatelessWidget {
  const VerificationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    return AuthFrame(
      title: 'Check your inbox.',
      description:
          'Verify ${auth.account?.email ?? 'your email'} using the link we send. '
          'Registered account features and staff dashboards require verification.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SubmitButton(
            label: 'Check verification',
            onPressed: auth.refreshSession,
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: auth.busy ? null : auth.resendVerification,
            child: const Text(
              'Resend verification email',
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: auth.busy ? null : auth.signOut,
            child: const Text('Log out'),
          ),
        ],
      ),
    );
  }
}
