import '../../management/staff_membership_gate.dart';

import 'package:material_ui/material_ui.dart';

import '../auth_scope.dart';
import '../models/auth_account.dart';

class StaffAccess extends StatelessWidget {
  const StaffAccess({
    super.key,
    required this.restaurantId,
    required this.child,
  });
  final String restaurantId;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final account = AuthScope.of(context).account;
    if (account?.role == AppRole.admin &&
        account!.hasAccess &&
        account.restaurantId == restaurantId) {
      return StaffMembershipGate(child: child);
    }
    return Material(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Staff access changed. Close this screen and sign in again.',
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Close staff screen'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
