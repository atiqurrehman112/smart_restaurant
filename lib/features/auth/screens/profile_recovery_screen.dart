import 'package:material_ui/material_ui.dart';

import '../auth_scope.dart';
import '../validators.dart';
import '../widgets/auth_frame.dart';

class ProfileRecoveryScreen extends StatefulWidget {
  const ProfileRecoveryScreen({super.key});
  @override
  State<ProfileRecoveryScreen> createState() => _ProfileRecoveryScreenState();
}

class _ProfileRecoveryScreenState extends State<ProfileRecoveryScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    return AuthFrame(
      title: 'Finish your profile.',
      description:
          'You are signed in, but your profile could not be prepared. '
          'Check your connection and retry. If your name was not saved, enter it below. '
          'Your existing account will be kept.',
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _name,
              enabled: !auth.busy,
              validator: (text) =>
                  (text ?? '').trim().isEmpty ? null : Validators.name(text),
              decoration: const InputDecoration(
                labelText: 'Full name (if needed)',
                errorMaxLines: 3,
              ),
            ),
            const SizedBox(height: 24),
            SubmitButton(
              label: 'Retry profile setup',
              onPressed: () {
                if (_form.currentState!.validate()) {
                  auth.repairProfile(_name.text);
                }
              },
            ),
            TextButton(
              onPressed: auth.busy ? null : auth.signOut,
              child: const Text('Log out'),
            ),
          ],
        ),
      ),
    );
  }
}
