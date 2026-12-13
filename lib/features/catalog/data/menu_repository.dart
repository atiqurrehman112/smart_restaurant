import '../models/menu_models.dart';

abstract class MenuRepository {
  Future<MenuCatalogue> load();
}

abstract interface class LiveMenuRepository implements MenuRepository {
  Stream<MenuCatalogue> watch();
}
