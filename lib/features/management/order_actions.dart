import 'staff_membership_gate.dart';
import '../catalog/models/menu_models.dart';

import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../orders/commerce_scope.dart';
import 'staff_repository.dart';

List<String> allowedActions(String role, Record order) => switch ((
  role,
  order['status'],
)) {
  ('admin', 'pending') => [
    'accepted',
    'rejected',
    if (order['paymentStatus'] == 'unpaid') 'cancelled',
  ],
  ('waiter', 'pending') => ['accepted'],
  ('admin' || 'kitchen', 'accepted') => [
    'preparing',
    if (role == 'admin' && order['paymentStatus'] == 'unpaid') 'cancelled',
  ],
  ('admin' || 'kitchen', 'preparing') => ['ready'],
  ('admin' || 'waiter', 'ready') => ['served'],
  ('admin', 'served') => [if (order['paymentStatus'] == 'paid') 'completed'],
  _ => [],
};
String actionLabel(String status) => switch (status) {
  'accepted' => 'Accept Order',
  'rejected' => 'Reject Order',
  'cancelled' => 'Cancel Order',
  'preparing' => 'Start Preparing',
  'ready' => 'Mark Ready',
  'served' => 'Mark Served',
  'completed' => 'Complete Order',
  _ => status,
};

Future<void> confirmOrderAction(
  BuildContext context,
  Record order,
  String target, {
  bool payment = false,
}) async {
  final repository = CommerceScope.of(context).staff;
  if (repository == null) return;
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    useRootNavigator: false,
    builder: (_) => StaffMembershipGate(
      child: _ActionDialog(
        repository: repository,
        order: order,
        target: target,
        payment: payment,
      ),
    ),
  );
}

class _ActionDialog extends StatefulWidget {
  const _ActionDialog({
    required this.repository,
    required this.order,
    required this.target,
    required this.payment,
  });
  final StaffRepository repository;
  final Record order;
  final String target;
  final bool payment;
  @override
  State<_ActionDialog> createState() => _ActionDialogState();
}

class _ActionDialogState extends State<_ActionDialog> {
  final _reason = TextEditingController();
  late final _requestId = List.generate(
    32,
    (_) => Random.secure().nextInt(36).toRadixString(36),
  ).join();
  String _method = 'cash';
  bool _busy = false;
  String? _error;
  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    final reasonRequired =
        ['rejected', 'cancelled'].contains(widget.target) ||
        widget.payment && _method == 'other';
    if (reasonRequired && _reason.text.trim().length < 3) {
      setState(() => _error = 'Give a reason of at least three characters.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.repository.call(
        widget.payment ? 'confirmRestaurantPayment' : 'transitionOrder',
        {
          'orderId': widget.order['id'],
          'requestId': _requestId,
          if (widget.payment) ...{
            'method': _method,
            'note': _reason.text.trim(),
          } else ...{
            'from': widget.order['status'],
            'to': widget.target,
            'reason': _reason.text.trim(),
          },
        },
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = e is StaffFailure ? e.message : 'Could not confirm this action. Refresh live data before retrying.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
    scrollable: true,
    title: Text(
      widget.payment
          ? 'Confirm restaurant payment'
          : '${actionLabel(widget.target)}?',
    ),
    content: SingleChildScrollView(
      child: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${widget.order['orderNumber']} · ${widget.order['tableLabel']}',
            ),
            if (widget.payment) ...[
              Text(
                'Authoritative amount: ${formatMoney(widget.order['totalMinor'] as int)}',
              ),
              const Text(
                'Record money actually received at the counter. This does not process a card or collect an online payment. The backend uses the authoritative order amount.',
              ),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _method,
                decoration: const InputDecoration(
                  labelText: 'Received payment method',
                ),
                items: const [
                  DropdownMenuItem(value: 'cash', child: Text('Cash')),
                  DropdownMenuItem(
                    value: 'card_counter',
                    child: Text('Card at counter'),
                  ),
                  DropdownMenuItem(
                    value: 'other',
                    child: Text('Other manual method'),
                  ),
                ],
                onChanged: _busy ? null : (v) => setState(() => _method = v!),
              ),
            ],
            const SizedBox(height: 16),
            TextField(
              controller: _reason,
              maxLength: 240,
              enabled: !_busy,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Reason / payment note',
                helperText: 'Required for rejection, cancellation and other payment methods.',
                helperMaxLines: 5,
              ),
            ),
            if (_error != null)
              Semantics(
                liveRegion: true,
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            if (_busy) const LinearProgressIndicator(),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _busy ? null : () => Navigator.pop(context),
        child: const Text('Back'),
      ),
      FilledButton(
        onPressed: _busy ? null : _save,
        child: const Text('Confirm action'),
      ),
    ],
  );
}
