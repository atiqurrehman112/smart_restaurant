import 'package:material_ui/material_ui.dart';

import '../auth/auth_scope.dart';
import '../orders/commerce_scope.dart';
import 'staff_repository.dart';

class StaffMembershipGate extends StatefulWidget {
  const StaffMembershipGate({super.key, required this.child});
  final Widget child;
  @override
  State<StaffMembershipGate> createState() => _StaffMembershipGateState();
}

class _StaffMembershipGateState extends State<StaffMembershipGate> {
  Stream<Record?>? _stream;
  String? _uid;
  String? _identity;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final uid = AuthScope.of(context).account?.uid;
    final account = AuthScope.of(context).account;
    _identity ??=
        '${account?.uid}-${account?.role}-${account?.restaurantId}-${account?.claims['staffVersion']}';
    if (uid != _uid) {
      _uid = uid;
      _stream = uid == null
          ? null
          : CommerceScope.of(context).staff?.membership(uid);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Repository-less widget fixtures never make live Firebase calls.
    if (CommerceScope.of(context).staff == null) return widget.child;
    final account = AuthScope.of(context).account;
    return StreamBuilder<Record?>(
      stream: _stream,
      builder: (context, snapshot) {
        final m = snapshot.data;
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Material(
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (_identity ==
                '${account?.uid}-${account?.role}-${account?.restaurantId}-${account?.claims['staffVersion']}' &&
            !snapshot.hasError &&
            m?['active'] == true &&
            m?['restaurantId'] == account?.restaurantId &&
            m?['role'] == account?.role?.name &&
            m?['version'] == account?.claims['staffVersion']) {
          return widget.child;
        }
        return Material(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.lock_outline_rounded, size: 48),
                  const Text(
                    'Staff membership unavailable',
                    textAlign: TextAlign.center,
                  ),
                  const Text(
                    'Live active membership is required. Reconnect or sign in again after your administrator updates access.',
                    textAlign: TextAlign.center,
                  ),
                  TextButton(
                    onPressed: _uid == null
                        ? null
                        : () => setState(() {
                            _stream = CommerceScope.of(context).staff
                                ?.membership(_uid!);
                          }),
                    child: const Text('Retry membership'),
                  ),
                  TextButton(
                    onPressed: () async {
                      final navigator = Navigator.of(context);
                      if (await AuthScope.of(context).signOut() &&
                          navigator.mounted) {
                        navigator.pushNamedAndRemoveUntil('/', (_) => false);
                      }
                    },
                    child: const Text('Log out'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
