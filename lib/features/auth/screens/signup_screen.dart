import 'package:material_ui/material_ui.dart';

import '../auth_scope.dart';
import '../validators.dart';
import '../widgets/auth_frame.dart';
import '../widgets/password_field.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});
  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    final guest = auth.account?.isAnonymous == true;
    return AuthFrame(
      title: guest ? 'Make it your own.' : 'A seat at the table.',
      description: guest
          ? 'Create a permanent account while keeping your guest identity. Verify your email before using account features.'
          : 'Create your customer account. We will email you a verification link.',
      child: AutofillGroup(
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _name,
                enabled: !auth.busy,
                validator: Validators.name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.name],
                decoration: const InputDecoration(
                  labelText: 'Full name',
                  errorMaxLines: 3,
                ),
              ),
              const SizedBox(height: 18),
              TextFormField(
                controller: _email,
                enabled: !auth.busy,
                validator: Validators.email,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(
                  labelText: 'Email address',
                  errorMaxLines: 3,
                ),
              ),
              const SizedBox(height: 18),
              PasswordField(
                controller: _password,
                label: 'Password',
                enabled: !auth.busy,
                newPassword: true,
                validator: Validators.password,
              ),
              const SizedBox(height: 18),
              PasswordField(
                controller: _confirm,
                label: 'Confirm password',
                enabled: !auth.busy,
                newPassword: true,
                validator: (text) =>
                    text != _password.text || (text ?? '').isEmpty
                    ? 'Passwords must match.'
                    : null,
              ),
              const SizedBox(height: 10),
              const Text('Use 8–128 characters for your password.'),
              const SizedBox(height: 24),
              SubmitButton(
                label: guest ? 'Link guest account' : 'Sign up',
                onPressed: () async {
                  if (!_form.currentState!.validate()) return;
                  final navigator = Navigator.of(context);
                  final success = await auth.register(
                    _name.text,
                    _email.text,
                    _password.text,
                  );
                  if (success && navigator.mounted) {
                    navigator.pushNamedAndRemoveUntil('/login', (_) => false);
                  }
                },
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: auth.busy ? null : () => Navigator.of(context).pop(),
                child: Text(
                  guest ? 'Keep using guest account' : 'Back to login',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
