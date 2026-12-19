import '../models/menu_models.dart';

abstract class MenuRepository {
  Future<MenuCatalogue> load();
}

abstract interface class LiveMenuRepository implements MenuRepository {
  Stream<MenuCatalogue> watch();
}

abstract interface class WaiterMenu {
  Future<Map<String, dynamic>> interpret(
    String message, {
    required String language,
    required List<Map<String, String>> turns,
    Map<String, dynamic>? focus,
  });
}
