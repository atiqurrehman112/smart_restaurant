import 'package:material_ui/material_ui.dart';

import 'table_session_controller.dart';

class TableScope extends InheritedNotifier<TableSessionController> {
  const TableScope({
    super.key,
    required TableSessionController controller,
    required super.child,
  }) : super(notifier: controller);
  static TableSessionController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TableScope>()!.notifier!;
}
