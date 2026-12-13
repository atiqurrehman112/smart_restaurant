import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_restaurant/features/auth/models/auth_account.dart';
import 'package:smart_restaurant/features/catalog/data/local_menu_repository.dart';
import 'package:smart_restaurant/features/catalog/data/menu_repository.dart';
import 'package:smart_restaurant/features/catalog/data/menu_admin_repository.dart';
import 'package:smart_restaurant/features/catalog/data/menu_codec.dart';
import 'package:smart_restaurant/features/catalog/models/menu_models.dart';
import 'package:smart_restaurant/features/customer/customer_shell.dart';
import 'package:smart_restaurant/features/customer/customer_scope.dart';

import 'helpers/fake_auth_repository.dart';
import 'helpers/test_app.dart';

class LiveMenuFake implements LiveMenuRepository {
  final values = StreamController<MenuCatalogue>.broadcast();
  int watches = 0;
  @override
  Stream<MenuCatalogue> watch() {
    watches++;
    return values.stream;
  }

  @override
  Future<MenuCatalogue> load() => values.stream.first;
}

class AdminMenuFake implements MenuAdminRepository {
  int saves = 0;
  @override
  Future<AdminMenu> load(String restaurantId) async {
    final menu = sampleCatalogue();
    return AdminMenu(
      items: menu.items,
      categories: menu.categories,
      settings: {'enabled': true, 'currency': 'PKR', 'chargesMinor': 0},
    );
  }

  @override
  Future<void> saveItem(Map<String, dynamic> item) async {
    saves++;
  }

  @override
  Future<void> saveCategory(Map<String, dynamic> category) async {
    saves++;
  }

  @override
  Future<void> saveSettings(Map<String, dynamic> settings) async {
    saves++;
  }
}

void main() {
  test(
    'menu serialization preserves supported options, flags and integer prices',
    () {
      final item = sampleCatalogue().items.first;
      final decoded = itemFromMap({
        ...itemToMap(item),
        'restaurantId': item.restaurantId,
      });
      expect(decoded.priceMinor, item.priceMinor);
      expect(decoded.options.length, item.options.length);
      expect(decoded.sizes.first.kind, MenuOptionKind.size);
      expect(decoded.archived, false);
    },
  );
  testWidgets(
    'live repository handles loading, offline menu updates, search and recovery without sample fallback',
    (tester) async {
      final repo = LiveMenuFake();
      addTearDown(repo.values.close);
      final auth = FakeAuthRepository(
        account: const AuthAccount(uid: 'guest', isAnonymous: true),
      );
      addTearDown(auth.close);
      await tester.pumpWidget(
        testApp(
          initialize: () async {},
          repository: auth,
          menuRepository: repo,
        ),
      );
      await tester.pump();
      await tester.pump();
      final state = CustomerScope.of(
        tester.element(find.byType(CustomerShell)),
      );
      expect(state.loading, true);
      expect(state.catalogue, null);
      final original = sampleCatalogue();
      repo.values.add(original);
      await tester.pumpAndSettle();
      expect(state.catalogue!.items.length, 24);
      state.search('burger');
      expect(state.filtered.length, 3);
      repo.values.add(
        MenuCatalogue(
          restaurant: original.restaurant,
          categories: original.categories,
          items: [],
          fromCache: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(state.offline, true);
      expect(state.filtered, isEmpty);
      expect(find.textContaining('Menu is offline'), findsOneWidget);
      repo.values.addError(StateError('Emulator offline'));
      await tester.pumpAndSettle();
      expect(state.failed, true);
      repo.values.add(original);
      await tester.pumpAndSettle();
      expect(state.failed, false);
      expect(state.filtered.length, 3);
      expect(repo.watches, 1);
    },
  );
  for (final size in [const Size(360, 900), const Size(1440, 1100)]) {
    testWidgets(
      'admin menu and editor fit $size and lose access immediately after role/UID change',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final auth = FakeAuthRepository(
          account: const AuthAccount(
            uid: 'admin',
            emailVerified: true,
            claims: {
              'role': 'admin',
              'restaurantId': 'local',
              'email_verified': true,
            },
          ),
        );
        addTearDown(auth.close);
        final repo = AdminMenuFake();
        await tester.pumpWidget(
          testApp(
            initialize: () async {},
            repository: auth,
            adminMenu: repo,
            initialRoute: '/manage-menu',
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Menu Management'), findsOneWidget);
        await tester.enterText(find.byType(TextField), 'Signature');
        await tester.pumpAndSettle();
        final edit = find.text('Edit Signature Smash Burger');
        await tester.ensureVisible(edit);
        await tester.tap(edit);
        await tester.pumpAndSettle();
        expect(find.text('Edit menu item'), findsOneWidget);
        expect(tester.takeException(), null);
        auth.emit(const AuthAccount(uid: 'customer', isAnonymous: true));
        await tester.pumpAndSettle();
        expect(find.textContaining('Staff access changed'), findsOneWidget);
        expect(find.text('Dish name'), findsNothing);
        expect(repo.saves, 0);
      },
    );
  }
}
