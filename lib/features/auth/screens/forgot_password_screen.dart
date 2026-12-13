import 'package:material_ui/material_ui.dart';

import '../auth_scope.dart';
import '../validators.dart';
import '../widgets/auth_frame.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});
  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    return AuthFrame(
      title: 'A fresh start.',
      description: 'Enter your email address to request a password reset link.',
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _email,
              enabled: !auth.busy,
              validator: Validators.email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(
                labelText: 'Email address',
                errorMaxLines: 3,
              ),
            ),
            const SizedBox(height: 24),
            SubmitButton(
              label: 'Send reset link',
              onPressed: () {
                if (_form.currentState!.validate()) {
                  auth.resetPassword(_email.text);
                }
              },
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: auth.busy
                  ? null
                  : () => Navigator.of(context).pushReplacementNamed('/login'),
              child: const Text('Back to login'),
            ),
          ],
        ),
      ),
    );
  }
}
