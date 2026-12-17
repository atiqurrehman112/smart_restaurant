import '../models/menu_models.dart';

MenuCategory categoryFromMap(Map<String, dynamic> value) => MenuCategory(
  id: value['id'] as String,
  restaurantId: value['restaurantId'] as String,
  name: value['name'] as String,
  archived: value['archived'] as bool,
  sortOrder: value['sortOrder'] as int,
);
MenuItem itemFromMap(Map<String, dynamic> value) => MenuItem(
  id: value['id'] as String,
  restaurantId: value['restaurantId'] as String,
  categoryId: value['categoryId'] as String,
  name: value['name'] as String,
  description: value['description'] as String,
  priceMinor: value['priceMinor'] as int,
  imageAsset: value['imageAsset'] as String,
  preparationMinutes: value['preparationMinutes'] as int,
  available: value['available'] as bool,
  archived: value['archived'] as bool,
  featured: value['featured'] as bool,
  popular: value['popular'] as bool,
  chefSpecial: value['chefSpecial'] as bool,
  nutrition: Nutrition.fromMap(value['nutrition'] as Map? ?? const {}),
  options: (value['options'] as List).map((raw) {
    final option = Map<String, dynamic>.from(raw as Map);
    return MenuOption(
      id: option['id'] as String,
      name: option['name'] as String,
      kind: MenuOptionKind.values.byName(option['kind'] as String),
      priceDeltaMinor: option['priceDeltaMinor'] as int,
      available: option['available'] as bool,
    );
  }).toList(),
);
Map<String, dynamic> itemToMap(MenuItem item) => {
  'id': item.id,
  'categoryId': item.categoryId,
  'name': item.name,
  'description': item.description,
  'priceMinor': item.priceMinor,
  'imageAsset': item.imageAsset,
  'preparationMinutes': item.preparationMinutes,
  'available': item.available,
  'archived': item.archived,
  'featured': item.featured,
  'popular': item.popular,
  'chefSpecial': item.chefSpecial,
  if (item.nutrition.toMap().isNotEmpty) 'nutrition': item.nutrition.toMap(),
  'options': [
    for (final option in item.options)
      {
        'id': option.id,
        'name': option.name,
        'kind': option.kind.name,
        'priceDeltaMinor': option.priceDeltaMinor,
        'available': option.available,
      },
  ],
};
