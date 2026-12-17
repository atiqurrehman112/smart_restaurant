import '../smart_waiter/waiter_page.dart';

import 'package:material_ui/material_ui.dart';

import '../customer/customer_controller.dart';
import '../customer/customer_scope.dart';
import 'commerce_scope.dart';
import 'order_pages.dart';

class CheckoutPage extends StatefulWidget {
  const CheckoutPage({super.key});
  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  bool _started = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started && !CommerceScope.of(context).busy) {
      _started = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) CommerceScope.of(context).loadQuote();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final checkout = CommerceScope.of(context);
    final quote = checkout.quote;
    final confirmed = checkout.confirmed;
    return Scaffold(
      floatingActionButton: confirmed == null ? null : const WaiterButton(),
      appBar: AppBar(
        title: Text(confirmed == null ? 'Secure checkout' : 'Order confirmed'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 92),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 860),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (checkout.busy) const LinearProgressIndicator(),
                  if (checkout.error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        checkout.error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  if (confirmed != null) ...[
                    const Icon(Icons.check_circle_outline_rounded, size: 64),
                    const SizedBox(height: 20),
                    Text(
                      'Order placed · ${confirmed.number}',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    Text(
                      '${confirmed.restaurantName} · ${confirmed.tableLabel}',
                    ),
                    Text(
                      'Status: ${confirmed.status} · Payment: ${confirmed.paymentStatus}',
                    ),
                    OrderSummary(
                      items: confirmed.items,
                      subtotal: confirmed.subtotalMinor,
                      charges: confirmed.chargesMinor,
                      total: confirmed.totalMinor,
                      instructions: confirmed.instructions,
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: () =>
                          Navigator.of(context)
                              .pushNamed('/order', arguments: confirmed.id),
                      child: const Text('View Order Details'),
                    ),
                    TextButton(
                      onPressed: () {
                        checkout.continueBrowsing();
                        Navigator.of(context).pop();
                      },
                      child: const Text('Continue browsing'),
                    ),
                  ] else if (checkout.pending != null) ...[
                    Text(
                      'Awaiting confirmation',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const Text(
                      'Your original request is saved. Checking or retrying it cannot create a second order. Your cart is kept until a confirmed result arrives.',
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: checkout.busy
                          ? null
                          : () => checkout.submit(recoverOnly: true),
                      child: const Text('Check order outcome'),
                    ),
                    OutlinedButton(
                      onPressed: checkout.busy ? null : checkout.submit,
                      child: const Text('Retry same request'),
                    ),
                  ] else ...[
                    if (quote != null) ...[
                      Text(
                        quote.restaurantName,
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      Row(
                        children: [
                          const Icon(
                            Icons.verified_outlined,
                            size: 18,
                            color: Color(0xff91dab6),
                          ),
                          const SizedBox(width: 8),
                          Expanded(child: Text('Verified ${quote.tableLabel}')),
                        ],
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Prices will be checked again when you order.',
                      ),
                      OrderSummary(
                        items: quote.items,
                        subtotal: quote.subtotalMinor,
                        charges: quote.chargesMinor,
                        total: quote.totalMinor,
                        instructions: checkout.instructions,
                      ),
                      if (checkout.requiresConfirmation)
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                            'I confirm the updated prices, options and charges shown above.',
                          ),
                          subtitle: const Text(
                            'The server quote differs from your cart estimate.',
                          ),
                          value: checkout.acceptedChanges,
                          onChanged: checkout.busy
                              ? null
                              : (value) =>
                                    checkout.confirmChanges(value ?? false),
                        ),
                    ],
                    const SizedBox(height: 20),
                    TextFormField(
                      enabled: !checkout.busy,
                      initialValue: checkout.instructions,
                      maxLength: 500,
                      minLines: 2,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Order instructions (optional)',
                      ),
                      onChanged: checkout.editInstructions,
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton(
                      onPressed: checkout.busy ? null : checkout.loadQuote,
                      child: const Text('Refresh server quote'),
                    ),
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed:
                          checkout.busy ||
                              quote == null ||
                              checkout.requiresConfirmation &&
                                  !checkout.acceptedChanges
                          ? null
                          : checkout.submit,
                      child: const Text('Place Order'),
                    ),
                    if (quote == null || checkout.error != null)
                      TextButton(
                        onPressed: () {
                          CustomerScope.of(context).selectTab(CustomerTab.scan);
                          Navigator.of(context).pop();
                        },
                        child: const Text('Reconnect table'),
                      ),
                    if (checkout.error != null)
                      const Text(
                        'If availability changed, return to your cart and edit the affected dishes. No order is placed until the backend confirms it.',
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
