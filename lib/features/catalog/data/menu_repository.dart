import '../models/menu_models.dart';

abstract class MenuRepository {
  Future<MenuCatalogue> load();
}
