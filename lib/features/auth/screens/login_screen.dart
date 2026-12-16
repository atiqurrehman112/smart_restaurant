import 'package:material_ui/material_ui.dart';

import '../auth_scope.dart';
import '../validators.dart';
import '../widgets/auth_frame.dart';
import '../widgets/password_field.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    void submit() {
      if (auth.busy || !_form.currentState!.validate()) return;
      FocusScope.of(context).unfocus();
      auth.signIn(_email.text, _password.text);
    }

    return AuthFrame(
      title: 'Welcome back.',
      description:
          'Log in to your Smart Restaurant account, or continue as a guest.',
      child: AutofillGroup(
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _email,
                enabled: !auth.busy,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                autocorrect: false,
                validator: Validators.email,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.mail_outline_rounded),
                  labelText: 'Email address',
                  errorMaxLines: 3,
                ),
              ),
              const SizedBox(height: 18),
              PasswordField(
                controller: _password,
                onSubmit: submit,
                label: 'Password',
                enabled: !auth.busy,
                validator: (text) => text == null || text.isEmpty
                    ? 'Enter your password.'
                    : null,
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: auth.busy
                      ? null
                      : () =>
                            Navigator.of(context).pushNamed('/forgot-password'),
                  child: const Text('Forgot password?'),
                ),
              ),
              const SizedBox(height: 12),
              SubmitButton(label: 'Log in', onPressed: submit),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                icon: const Icon(Icons.person_outline_rounded),
                onPressed: auth.busy ? null : auth.signInGuest,
                label: const Text(
                  'Continue as Guest',
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: auth.busy
                    ? null
                    : () => Navigator.of(context).pushNamed('/signup'),
                child: const Text('Create an account'),
              ),
              TextButton(
                onPressed: auth.busy
                    ? null
                    : () =>
                          Navigator.of(context)
                              .pushNamedAndRemoveUntil('/', (_) => false),
                child: const Text('Back to welcome'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
