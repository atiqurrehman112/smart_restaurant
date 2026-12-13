import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'features/startup/startup_screen.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/auth/session_host.dart';
import 'features/catalog/data/menu_repository.dart';
import 'features/tables/data/table_repository.dart';

class SmartRestaurantApp extends StatelessWidget {
  const SmartRestaurantApp({
    super.key,
    required this.initialize,
    required this.createAuth,
    this.initialRoute,
    this.createMenu,
    this.createTables,
  });

  // A callback lets widget tests replace Firebase with a local fake.
  final Future<void> Function() initialize;
  final AuthRepository Function() createAuth;
  final String? initialRoute;
  final MenuRepository Function()? createMenu;
  final TableRepository Function()? createTables;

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
        ),
      ),
    );
    return MaterialApp(
      title: 'Smart Restaurant',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      initialRoute: initialRoute,
      onGenerateInitialRoutes: (name) => [route(name)],
      onGenerateRoute: (settings) => route(settings.name ?? '/'),
    );
  }
}
