import 'package:smart_restaurant/app.dart';
import 'package:smart_restaurant/features/catalog/data/menu_repository.dart';

import 'fake_auth_repository.dart';

SmartRestaurantApp testApp({
  required Future<void> Function() initialize,
  FakeAuthRepository? repository,
  String? initialRoute,
  MenuRepository? menuRepository,
}) {
  return SmartRestaurantApp(
    initialize: initialize,
    createAuth: () => repository ?? FakeAuthRepository(),
    initialRoute: initialRoute,
    createMenu: menuRepository == null ? null : () => menuRepository,
  );
}
