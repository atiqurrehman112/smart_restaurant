import '../models/menu_models.dart';

class AdminMenu {
  const AdminMenu({
    required this.items,
    required this.categories,
    required this.settings,
  });
  final List<MenuItem> items;
  final List<MenuCategory> categories;
  final Map<String, dynamic> settings;
}

abstract class MenuAdminRepository {
  Future<AdminMenu> load(String restaurantId);
  Future<void> saveItem(Map<String, dynamic> item);
  Future<void> saveCategory(Map<String, dynamic> category);
  Future<void> saveSettings(Map<String, dynamic> settings);
}
