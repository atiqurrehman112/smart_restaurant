import 'package:material_ui/material_ui.dart';

import '../auth/auth_scope.dart';
import '../auth/models/auth_account.dart';
import '../management/staff_repository.dart';
import 'commerce_scope.dart';

class OperationalOrderPage extends StatefulWidget {
  const OperationalOrderPage({super.key, required this.id});
  final String id;
  @override
  State<OperationalOrderPage> createState() => _OperationalOrderPageState();
}

class _OperationalOrderPageState extends State<OperationalOrderPage> {
  Stream<List<Record>>? _stream;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final account = AuthScope.of(context).account!;
    if ([
      AppRole.admin,
      AppRole.waiter,
      AppRole.kitchen,
    ].contains(account.role)) {
      _stream ??= CommerceScope.of(context).staff
          ?.orders(account.restaurantId!, account.role!.name);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Operational order')),
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: StreamBuilder<List<Record>>(
        stream: _stream,
        builder: (context, snapshot) {
          if (_stream == null || snapshot.hasError) {
            return const Text(
              'Order unavailable. Live authorized staff access is required.',
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final record = snapshot.data!
              .where((o) => o['id'] == widget.id)
              .firstOrNull;
          if (record == null) {
            return const Text(
              'This order is no longer in your authorized queue. Return to your dashboard for current work.',
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${record['orderNumber']} · ${record['tableLabel']}',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              Text('Status: ${record['status']}'),
              for (final line in record['items'] as List) ...[
                Text('${line['quantity']} × ${line['name']}'),
                if (line['size'] != null) Text('Size: ${line['size']['name']}'),
                for (final extra in line['addOns'] as List)
                  Text('Extra: ${extra['name']}'),
                if ((line['notes'] as String).isNotEmpty)
                  Text('Preparation: ${line['notes']}'),
              ],
              if ((record['instructions'] as String).isNotEmpty)
                Text('Instructions: ${record['instructions']}'),
              const Text(
                'Processing actions are available in your live dashboard queue.',
              ),
            ],
          );
        },
      ),
    ),
  );
}
