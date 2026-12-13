import 'package:smart_restaurant/features/management/staff_repository.dart';
import 'package:smart_restaurant/app.dart';
import 'package:smart_restaurant/features/catalog/data/menu_repository.dart';
import 'package:smart_restaurant/features/orders/order_repository.dart';
import 'package:smart_restaurant/features/orders/attempt_store.dart';
import 'package:smart_restaurant/features/tables/data/table_repository.dart';
import 'package:smart_restaurant/features/catalog/data/menu_admin_repository.dart';

import 'fake_auth_repository.dart';

SmartRestaurantApp testApp({
  required Future<void> Function() initialize,
  FakeAuthRepository? repository,
  String? initialRoute,
  MenuRepository? menuRepository,
  OrderRepository? orders,
  TableRepository? tables,
  MenuAdminRepository? adminMenu,
  StaffRepository? staff,
}) {
  return SmartRestaurantApp(
    initialize: initialize,
    createAuth: () => repository ?? FakeAuthRepository(),
    initialRoute: initialRoute,
    createMenu: menuRepository == null ? null : () => menuRepository,
    createOrders: orders == null ? null : () => orders,
    createTables: tables == null ? null : () => tables,
    createStaff: staff == null ? null : () => staff,
    createAttempts: () => MemoryAttemptStore(),
    createAdminMenu: adminMenu == null ? null : () => adminMenu,
  );
}
