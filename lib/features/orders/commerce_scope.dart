import 'package:material_ui/material_ui.dart';

import 'checkout_controller.dart';

class CommerceScope extends InheritedNotifier<CheckoutController> {
  const CommerceScope({
    super.key,
    required CheckoutController controller,
    required super.child,
  }) : super(notifier: controller);
  static CheckoutController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CommerceScope>()!.notifier!;
}
