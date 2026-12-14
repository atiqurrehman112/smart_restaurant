import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:smart_restaurant/core/services/backend.dart';

import 'menu_admin_repository.dart';
import 'menu_codec.dart';

class FirebaseMenuAdminRepository implements MenuAdminRepository {
  FirebaseMenuAdminRepository(this.firestore, this.functions);
  final FirebaseFirestore firestore;
  final Backend functions;
  @override
  Future<AdminMenu> load(String restaurantId) async {
    final root = firestore.collection('restaurants').doc(restaurantId);
    final items = await root
        .collection('menuItems')
        .limit(200)
        .get(const GetOptions(source: Source.server));
    final categories = await root
        .collection('menuCategories')
        .limit(100)
        .get(const GetOptions(source: Source.server));
    final settings = await root
        .collection('orderingSettings')
        .doc('current')
        .get(const GetOptions(source: Source.server));
    return AdminMenu(
      items: items.docs.map((d) => itemFromMap(d.data())).toList(),
      categories: categories.docs
          .map((d) => categoryFromMap(d.data()))
          .toList(),
      settings:
          settings.data() ??
          {'enabled': false, 'currency': 'PKR', 'chargesMinor': 0},
    );
  }

  Future<void> _save(String name, Map<String, dynamic> data) async {
    await functions.call(name, data);
  }

  @override
  Future<void> saveItem(Map<String, dynamic> item) =>
      _save('saveMenuItem', item);
  @override
  Future<void> saveCategory(Map<String, dynamic> category) =>
      _save('saveMenuCategory', category);
  @override
  Future<void> saveSettings(Map<String, dynamic> settings) =>
      _save('saveOrderingSettings', settings);
}
