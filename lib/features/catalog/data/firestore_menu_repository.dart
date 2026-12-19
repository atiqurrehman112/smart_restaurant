import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/services/backend.dart';
import '../models/menu_models.dart';
import 'menu_codec.dart';
import 'menu_repository.dart';

class FirestoreMenuRepository implements LiveMenuRepository, WaiterMenu {
  FirestoreMenuRepository(
    this.firestore, {
    this.backend,
    this.restaurantId = 'smart-restaurant-sample',
  });
  final Backend? backend;
  @override
  Future<Json> interpret(
    String message, {
    required String language,
    required List<Map<String, String>> turns,
    Map<String, dynamic>? focus,
  }) async => backend == null
      ? {'state': 'unavailable'}
      : await backend!.call('interpretMenuRequest', {
          'message': message,
          'language': language,
          'turns': turns,
          'focus': ?focus,
        });
  final FirebaseFirestore firestore;
  final String restaurantId;
  @override
  Future<MenuCatalogue> load() =>
      watch().first.timeout(const Duration(seconds: 20));
  @override
  Stream<MenuCatalogue> watch() {
    final root = firestore.collection('restaurants').doc(restaurantId);
    final subscriptions = <StreamSubscription<dynamic>>[];
    DocumentSnapshot<Map<String, dynamic>>? restaurant, settings;
    QuerySnapshot<Map<String, dynamic>>? categories, items;
    late StreamController<MenuCatalogue> output;
    Timer? initialTimeout;
    void emit() {
      if (output.isClosed ||
          restaurant == null ||
          settings == null ||
          categories == null ||
          items == null) {
        return;
      }
      try {
        if ((!restaurant!.exists && restaurant!.metadata.isFromCache) ||
            (!settings!.exists && settings!.metadata.isFromCache) ||
            (items!.docs.isEmpty && items!.metadata.isFromCache) ||
            (categories!.docs.isEmpty && categories!.metadata.isFromCache)) {
          return;
        }
        if (!restaurant!.exists ||
            !settings!.exists ||
            restaurant!.data()!['active'] != true) {
          throw StateError('Menu is not configured.');
        }
        final categoryDocs = categories!.docs.toList()
          ..sort(
            (a, b) => (a.data()['sortOrder'] as int).compareTo(
              b.data()['sortOrder'] as int,
            ),
          );
        final categoryList = categoryDocs
            .map((d) => categoryFromMap(d.data()))
            .toList();
        final ids = categoryList.map((c) => c.id).toSet();
        final values = settings!.data()!;
        initialTimeout?.cancel();
        output.add(
          MenuCatalogue(
            restaurant: Restaurant(
              id: restaurantId,
              name: restaurant!.data()!['name'] as String,
              currencyCode: values['currency'] as String,
              estimatedChargesMinor: values['chargesMinor'] as int,
              orderingEnabled: values['enabled'] as bool,
            ),
            categories: categoryList,
            items: items!.docs
                .map((d) => itemFromMap(d.data()))
                .where((i) => ids.contains(i.categoryId))
                .toList(),
            fromCache:
                restaurant!.metadata.isFromCache ||
                settings!.metadata.isFromCache ||
                categories!.metadata.isFromCache ||
                items!.metadata.isFromCache,
          ),
        );
      } catch (error) {
        output.addError(error);
      }
    }

    output = StreamController<MenuCatalogue>(
      onListen: () {
        initialTimeout = Timer(const Duration(seconds: 20), () {
          if (!output.isClosed) {
            output.addError(StateError('Menu offline. Reconnect and retry.'));
          }
        });
        subscriptions.add(
          root.snapshots(includeMetadataChanges: true).listen((value) {
            restaurant = value;
            emit();
          }, onError: output.addError),
        );
        subscriptions.add(
          root
              .collection('orderingSettings')
              .doc('current')
              .snapshots(includeMetadataChanges: true)
              .listen((value) {
                settings = value;
                emit();
              }, onError: output.addError),
        );
        subscriptions.add(
          root
              .collection('menuCategories')
              .where('archived', isEqualTo: false)
              .limit(100)
              .snapshots(includeMetadataChanges: true)
              .listen((value) {
                categories = value;
                emit();
              }, onError: output.addError),
        );
        subscriptions.add(
          root
              .collection('menuItems')
              .where('archived', isEqualTo: false)
              .limit(200)
              .snapshots(includeMetadataChanges: true)
              .listen((value) {
                items = value;
                emit();
              }, onError: output.addError),
        );
      },
      onCancel: () async {
        initialTimeout?.cancel();
        for (final sub in subscriptions) {
          await sub.cancel();
        }
      },
    );
    return output.stream;
  }
}
