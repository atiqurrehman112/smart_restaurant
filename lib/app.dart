import 'core/services/backend.dart';
import 'features/management/staff_repository.dart';
import 'features/tables/qr_codec.dart';

import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'features/startup/startup_screen.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/auth/session_host.dart';
import 'features/catalog/data/menu_repository.dart';
import 'features/tables/data/table_repository.dart';
import 'features/orders/order_repository.dart';
import 'features/catalog/data/menu_admin_repository.dart';
import 'features/orders/attempt_store.dart';
import 'features/notifications/notification_repository.dart';
import 'features/hospitality/hospitality_repository.dart';

class SmartRestaurantApp extends StatelessWidget {
  const SmartRestaurantApp({
    super.key,
    required this.initialize,
    required this.createAuth,
    this.initialRoute,
    this.createMenu,
    this.createTables,
    this.qrCodec,
    this.createStaff,
    this.createOrders,
    this.createAdminMenu,
    this.createAttempts,
    this.createNotifications,
    this.createHospitality,
  });

  // A callback lets widget tests replace Firebase with a local fake.
  final Future<void> Function() initialize;
  final AuthRepository Function() createAuth;
  final String? initialRoute;
  final MenuRepository Function()? createMenu;
  final TableRepository Function()? createTables;
  final TableQrCodec? qrCodec;
  final StaffRepository Function()? createStaff;
  final OrderRepository Function()? createOrders;
  final MenuAdminRepository Function()? createAdminMenu;
  final AttemptStore Function()? createAttempts;
  final NotificationRepository Function()? createNotifications;
  final HospitalityRepository Function()? createHospitality;

  @override
  Widget build(BuildContext context) {
    Route<void> route(String name) => MaterialPageRoute<void>(
      settings: RouteSettings(name: name),
      builder: (context) => StartupScreen(
        initialize: initialize,
        child: SessionHost(
          createRepository: createAuth,
          initialRoute: name,
          createMenu: createMenu,
          createTables: createTables,
          qrCodec: qrCodec,
          createStaff: createStaff,
          createOrders: createOrders,
          createAdminMenu: createAdminMenu,
          createAttempts: createAttempts,
          createNotifications: createNotifications,
          createHospitality: createHospitality,
        ),
      ),
    );
    return MaterialApp(
      title: 'Smart Restaurant',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      builder: (context, child) => ValueListenableBuilder<VoidCallback?>(
        valueListenable: slowConnection,
        child: child,
        builder: (context, cancel, page) => Stack(
          fit: StackFit.expand,
          children: [
            page!,
            if (cancel != null)
              SafeArea(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Material(
                    child: ListTile(
                      title: const Text(
                        'Connecting? The server may be starting.',
                      ),
                      trailing: TextButton(
                        onPressed: cancel,
                        child: const Text('Stop waiting'),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      initialRoute: initialRoute,
      onGenerateInitialRoutes: (name) => [route(name)],
      onGenerateRoute: (settings) => route(settings.name ?? '/'),
    );
  }
}
