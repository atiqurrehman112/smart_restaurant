import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/services/firebase_initializer.dart';
import 'features/auth/data/firebase_auth_repository.dart';
import 'features/tables/data/firebase_table_repository.dart';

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
    ),
  );
}
