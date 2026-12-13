import 'package:material_ui/material_ui.dart';

import 'customer_controller.dart';

class CustomerScope extends InheritedNotifier<CustomerController> {
  const CustomerScope({
    super.key,
    required CustomerController controller,
    required super.child,
  }) : super(notifier: controller);
  static CustomerController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CustomerScope>()!.notifier!;
}
