enum MenuOptionKind { size, addOn }

class Restaurant {
  const Restaurant({
    required this.id,
    required this.name,
    this.currencyCode = 'PKR',
    this.estimatedChargesMinor = 0,
    this.orderingEnabled = true,
  });
  final String id;
  final String name;
  final String currencyCode;
  // All prices use two-decimal minor units (PKR: paisa).
  final int estimatedChargesMinor;
  final bool orderingEnabled;
}

class MenuCategory {
  const MenuCategory({
    required this.id,
    required this.restaurantId,
    required this.name,
    this.archived = false,
    this.sortOrder = 0,
  });
  final String id;
  final String restaurantId;
  final String name;
  final bool archived;
  final int sortOrder;
}

class MenuOption {
  const MenuOption({
    required this.id,
    required this.name,
    required this.kind,
    this.priceDeltaMinor = 0,
    this.available = true,
  });
  final String id;
  final String name;
  final MenuOptionKind kind;
  final int priceDeltaMinor;
  final bool available;
}

class Nutrition {
  const Nutrition({this.values = const {}, this.ingredients, this.allergens});
  final Map<String, num> values;
  final String? ingredients, allergens;
  static const metrics = ['calories', 'protein', 'carbs', 'fat', 'weight'];
  factory Nutrition.fromMap(Map raw) => Nutrition(
    values: {
      for (final field in metrics)
        if (raw[field] is num) field: raw[field] as num,
    },
    ingredients: raw['ingredients'] as String?,
    allergens: raw['allergens'] as String?,
  );
  Map<String, dynamic> toMap() => {
    ...values,
    if (ingredients != null) 'ingredients': ingredients,
    if (allergens != null) 'allergens': allergens,
  };
}

class MenuItem {
  const MenuItem({
    required this.id,
    required this.restaurantId,
    required this.categoryId,
    required this.name,
    required this.description,
    required this.priceMinor,
    required this.imageAsset,
    required this.preparationMinutes,
    this.available = true,
    this.featured = false,
    this.popular = false,
    this.chefSpecial = false,
    this.nutrition = const Nutrition(),
    this.options = const [],
    this.archived = false,
  });
  final String id;
  final String restaurantId;
  final String categoryId;
  final String name;
  final String description;
  final int priceMinor;
  final String imageAsset;
  final int preparationMinutes;
  final bool available;
  final bool featured;
  final bool popular;
  final bool chefSpecial;
  final Nutrition nutrition;
  final List<MenuOption> options;
  final bool archived;
  Iterable<MenuOption> get sizes =>
      options.where((option) => option.kind == MenuOptionKind.size);
  Iterable<MenuOption> get addOns =>
      options.where((option) => option.kind == MenuOptionKind.addOn);
}

class MenuCatalogue {
  MenuCatalogue({
    required this.restaurant,
    required List<MenuCategory> categories,
    required List<MenuItem> items,
    this.fromCache = false,
  }) : categories = List.unmodifiable(categories),
       items = List.unmodifiable(items);
  final Restaurant restaurant;
  final List<MenuCategory> categories;
  final List<MenuItem> items;
  final bool fromCache;

  MenuItem? item(String id) {
    for (final item in items) {
      if (item.id == id) return item;
    }
    return null;
  }

  List<MenuItem> filter({String query = '', String? categoryId}) {
    final words = query
        .trim()
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty);
    return items
        .where((item) {
          final category = categories
              .where((category) => category.id == item.categoryId)
              .firstOrNull;
          final text =
              '${item.name} ${item.description} ${category?.name ?? ''}'
                  .toLowerCase();
          return (categoryId == null || item.categoryId == categoryId) &&
              words.every(text.contains);
        })
        .toList(growable: false);
  }
}

String formatMoney(int minor, {String currencyCode = 'PKR'}) {
  final major = (minor ~/ 100).toString().replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
    (match) => '${match[1]},',
  );
  final fraction = minor % 100;
  return '$currencyCode $major${fraction == 0 ? '' : '.${fraction.toString().padLeft(2, '0')}'}';
}
