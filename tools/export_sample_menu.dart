import 'dart:convert';
import 'dart:io';

import 'package:smart_restaurant/features/catalog/data/local_menu_repository.dart';

void main() {
  final menu = sampleCatalogue();
  final data = {
    'restaurantId': menu.restaurant.id,
    'categories': [
      for (var i = 0; i < menu.categories.length; i++)
        {
          'id': menu.categories[i].id,
          'name': menu.categories[i].name,
          'sortOrder': i,
          'archived': false,
        },
    ],
    'items': [
      for (final item in menu.items)
        {
          'id': item.id,
          'categoryId': item.categoryId,
          'name': item.name,
          'description': item.description,
          'priceMinor': item.priceMinor,
          'imageAsset': item.imageAsset,
          'preparationMinutes': item.preparationMinutes,
          'available': item.available,
          'featured': item.featured,
          'popular': item.popular,
          'chefSpecial': item.chefSpecial,
          'archived': false,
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
        },
    ],
  };
  Directory('build').createSync(recursive: true);
  File('build/sample-menu.json').writeAsStringSync(jsonEncode(data));
}
