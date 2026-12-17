import 'core/config/firebase_environment.dart';
import 'features/management/staff_repository.dart';

import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/services/firebase_initializer.dart';
import 'features/auth/data/firebase_auth_repository.dart';
import 'features/tables/data/firebase_table_repository.dart';
import 'features/catalog/data/firestore_menu_repository.dart';
import 'features/orders/firebase_order_repository.dart';
import 'features/catalog/data/firebase_menu_admin_repository.dart';
import 'features/notifications/firebase_notification_repository.dart';
import 'features/hospitality/hospitality_repository.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  late FirebaseServices services;
  runApp(
    SmartRestaurantApp(
      initialize: () async {
        services = await initializeFirebase();
      },
      createAuth: () =>
          FirebaseAuthRepository(services.auth, services.firestore),
      createTables: () => FirebaseTableRepository(services.functions),
      createMenu: () => FirestoreMenuRepository(
        services.firestore,
        backend: services.functions,
        restaurantId: FirebaseEnvironment.configured.restaurantId,
      ),
      createOrders: () =>
          FirebaseOrderRepository(services.firestore, services.functions),
      createNotifications: () =>
          FirebaseNotificationRepository(services.firestore),
      createHospitality: () =>
          FirebaseHospitalityRepository(services.firestore, services.functions),
      createStaff: () =>
          FirebaseStaffRepository(services.firestore, services.functions),
      createAdminMenu: () =>
          FirebaseMenuAdminRepository(services.firestore, services.functions),
    ),
  );
}
