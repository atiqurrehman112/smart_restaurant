import 'package:smart_restaurant/features/tables/qr_codec.dart';
import 'package:smart_restaurant/features/management/staff_repository.dart';
import 'package:smart_restaurant/app.dart';
import 'package:smart_restaurant/features/catalog/data/menu_repository.dart';
import 'package:smart_restaurant/features/orders/order_repository.dart';
import 'package:smart_restaurant/features/orders/attempt_store.dart';
import 'package:smart_restaurant/features/tables/data/table_repository.dart';
import 'package:smart_restaurant/features/catalog/data/menu_admin_repository.dart';

import 'fake_auth_repository.dart';

import 'package:smart_restaurant/features/hospitality/hospitality_repository.dart';

import 'package:smart_restaurant/features/notifications/notification_repository.dart';

SmartRestaurantApp testApp({
  required Future<void> Function() initialize,
  FakeAuthRepository? repository,
  String? initialRoute,
  MenuRepository? menuRepository,
  OrderRepository? orders,
  TableRepository? tables,
  TableQrCodec? qrCodec,
  MenuAdminRepository? adminMenu,
  StaffRepository? staff,
  NotificationRepository? notifications,
  HospitalityRepository? hospitality,
}) {
  return SmartRestaurantApp(
    initialize: initialize,
    createAuth: () => repository ?? FakeAuthRepository(),
    createHospitality: hospitality == null ? null : () => hospitality,
    createNotifications: notifications == null ? null : () => notifications,
    initialRoute: initialRoute,
    createMenu: menuRepository == null ? null : () => menuRepository,
    createOrders: orders == null ? null : () => orders,
    qrCodec: qrCodec,
    createTables: tables == null ? null : () => tables,
    createStaff: staff == null ? null : () => staff,
    createAttempts: () => MemoryAttemptStore(),
    createAdminMenu: adminMenu == null ? null : () => adminMenu,
  );
}
