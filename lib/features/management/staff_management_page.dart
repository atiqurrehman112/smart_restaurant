import 'staff_membership_gate.dart';

import 'package:material_ui/material_ui.dart';

import '../auth/auth_scope.dart';
import '../orders/commerce_scope.dart';
import 'staff_repository.dart';

class StaffManagementPage extends StatefulWidget {
  const StaffManagementPage({super.key});
  @override
  State<StaffManagementPage> createState() => _StaffManagementPageState();
}

class _StaffManagementPageState extends State<StaffManagementPage> {
  Stream<List<Record>>? _stream;
  bool _busy = false;
  String? _message;
  void _load() {
    _stream = CommerceScope.of(context).staff
        ?.staff(AuthScope.of(context).account!.restaurantId!);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_stream == null) _load();
  }

  Future<void> _invite({bool existing = false}) async {
    final value = await showDialog<Record>(
      context: context,
      useRootNavigator: false,
      builder: (_) =>
          StaffMembershipGate(child: _InviteDialog(existing: existing)),
    );
    if (value == null || !mounted) return;
    await _call('inviteRestaurantStaff', value);
  }

  Future<void> _call(String name, Record data) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await CommerceScope.of(context).staff!.call(name, data);
      if (mounted) {
        setState(
          () => _message = name == 'inviteRestaurantStaff'
              ? data.containsKey('uid')
                    ? 'Staff assignment confirmed. Ask the employee to sign out and sign in again.'
                    : 'Development account created. Use the password-reset email action in the Auth emulator UI. No password is displayed; verification is pre-marked only for this emulator fixture.'
              : 'Access updated. The staff member must sign in again; old tokens no longer authorize operations.',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => _message = e is StaffFailure ? e.message : 'Could not update staff. Refresh and retry. Partial failures remain disabled.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit(Record member) async {
    final value = await showDialog<Record>(
      context: context,
      useRootNavigator: false,
      builder: (_) => StaffMembershipGate(child: _AccessDialog(member: member)),
    );
    if (value != null && mounted) {
      await _call('setStaffAccess', {'uid': member['uid'], ...value});
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        'Staff Management',
        style: Theme.of(context).textTheme.headlineMedium,
      ),
      const Text(
        'Restaurant-scoped trusted memberships. Administrator/owner accounts are protected; this module cannot create, promote, disable or remove administrators.',
      ),
      const SizedBox(height: 20),
      Wrap(
        spacing: 12,
        runSpacing: 8,
        children: [
          FilledButton.icon(
            onPressed: _busy ? null : () => _invite(existing: true),
            icon: const Icon(Icons.verified_user_outlined),
            label: const Text('Assign verified account'),
          ),
          if (CommerceScope.of(context).staff?.developmentInvitations == true)
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _invite(),
              icon: const Icon(Icons.person_add_outlined),
              label: const Text('Create development staff'),
            ),
          TextButton(
            onPressed: _busy ? null : () => setState(_load),
            child: const Text('Refresh staff'),
          ),
        ],
      ),
      const Text(
        'Use a dedicated verified employee account. Confirm the UID and email privately with the owner. Assignment replaces customer access.',
      ),
      if (_busy) const LinearProgressIndicator(),
      if (_message != null)
        Padding(padding: const EdgeInsets.all(16), child: Text(_message!)),
      StreamBuilder<List<Record>>(
        stream: _stream,
        builder: (context, snapshot) {
          if (_stream == null || snapshot.hasError) {
            return const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Staff records are unavailable or offline. Refresh to retry.',
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.data!.isEmpty) {
            return const Text('No staff memberships yet.');
          }
          return Column(
            children: [
              for (final member in snapshot.data!)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          member['displayName'] as String,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        Text(member['email'] as String? ?? 'Email unavailable'),
                        Text(
                          '${staffRoleName(member['role'])} · ${member['restaurantId']} · ${member['active'] == true ? 'Active' : 'Disabled / incomplete'}',
                        ),
                        if (member['provisioning'] == 'pending')
                          const Text(
                            'Assignment incomplete. Retry the same details after two minutes.',
                          )
                        else if (member['protected'] == true ||
                            member['role'] == 'admin')
                          const Text('Protected administrator')
                        else
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton(
                              onPressed: _busy ? null : () => _edit(member),
                              child: Text('Manage ${member['displayName']}'),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
      const Text(
        'At most 100 staff records are shown. Disabling blocks membership authorization before changing Auth or revoking refresh tokens.',
      ),
    ],
  );
}

class _InviteDialog extends StatefulWidget {
  const _InviteDialog({required this.existing});
  final bool existing;
  @override
  State<_InviteDialog> createState() => _InviteDialogState();
}

class _InviteDialogState extends State<_InviteDialog> {
  final _name = TextEditingController(), _email = TextEditingController();
  final _form = GlobalKey<FormState>();
  String _role = 'waiter';
  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.existing ? 'Assign verified account' : 'Create emulator staff',
    ),
    content: SingleChildScrollView(
      child: SizedBox(
        width: 420,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _name,
                maxLength: widget.existing ? 128 : 80,
                decoration: InputDecoration(
                  labelText: widget.existing
                      ? 'Firebase UID'
                      : 'Staff display name',
                ),
                validator: (v) => widget.existing
                    ? (RegExp(r'^[a-zA-Z0-9_-]{1,128}$')
                              .hasMatch(v?.trim() ?? '')
                          ? null
                          : 'Enter a valid UID.')
                    : v == null || v.trim().isEmpty
                    ? 'Enter a name.'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _email,
                maxLength: 254,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Staff email'),
                validator: (v) =>
                    RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                        .hasMatch(v?.trim() ?? '')
                    ? null
                    : 'Enter a valid email.',
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _role,
                decoration: const InputDecoration(
                  labelText: 'Trusted staff role',
                ),
                items: const [
                  DropdownMenuItem(value: 'waiter', child: Text('Waiter')),
                  DropdownMenuItem(value: 'kitchen', child: Text('Kitchen')),
                ],
                onChanged: (v) => _role = v!,
              ),
              if (widget.existing)
                const Text(
                  'Confirm the identity and role before assigning access. The employee must sign in again.',
                )
              else
                const Text(
                  'Local development only. Set the password using the emulator reset action; no password is exposed here.',
                ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Back'),
      ),
      FilledButton(
        onPressed: () {
          if (_form.currentState!.validate()) {
            Navigator.pop(context, {
              if (widget.existing)
                'uid': _name.text.trim()
              else
                'displayName': _name.text.trim(),
              'email': _email.text.trim(),
              'role': _role,
            });
          }
        },
        child: Text(
          widget.existing ? 'Confirm assignment' : 'Create staff account',
        ),
      ),
    ],
  );
}

class _AccessDialog extends StatefulWidget {
  const _AccessDialog({required this.member});
  final Record member;
  @override
  State<_AccessDialog> createState() => _AccessDialogState();
}

class _AccessDialogState extends State<_AccessDialog> {
  late String _role = widget.member['role'] as String;
  late bool _active = widget.member['active'] == true;
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Confirm staff access change'),
    content: SingleChildScrollView(
      child: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(widget.member['email'] as String),
            DropdownButtonFormField<String>(
              initialValue: _role,
              decoration: const InputDecoration(labelText: 'Role'),
              items: const [
                DropdownMenuItem(value: 'waiter', child: Text('Waiter')),
                DropdownMenuItem(value: 'kitchen', child: Text('Kitchen')),
              ],
              onChanged: (v) => _role = v!,
            ),
            SwitchListTile(
              title: const Text('Active membership'),
              value: _active,
              onChanged: (v) => setState(() => _active = v),
            ),
            const Text(
              'Existing staff sessions will lose authorization. The member must sign in again to receive the new claims.',
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Back'),
      ),
      FilledButton(
        onPressed: () =>
            Navigator.pop(context, {'role': _role, 'active': _active}),
        child: const Text('Confirm access change'),
      ),
    ],
  );
}
