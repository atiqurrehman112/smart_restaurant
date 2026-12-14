import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_restaurant/features/auth/models/auth_account.dart';
import 'package:smart_restaurant/features/catalog/data/local_menu_repository.dart';
import 'package:smart_restaurant/features/catalog/data/menu_repository.dart';
import 'package:smart_restaurant/features/catalog/models/menu_models.dart';
import 'package:smart_restaurant/features/catalog/widgets/food_widgets.dart';
import 'package:smart_restaurant/features/customer/customer_scope.dart';

import 'helpers/fake_auth_repository.dart';
import 'helpers/test_app.dart';

class _MenuFake implements MenuRepository {
  int calls = 0;
  bool fail = false;
  MenuCatalogue? result;
  Completer<MenuCatalogue>? pending;
  @override
  Future<MenuCatalogue> load() async {
    calls++;
    if (fail) throw StateError('Sample load failed');
    return pending?.future ?? result ?? sampleCatalogue();
  }
}

Future<void> _ready() async {}
Future<FakeAuthRepository> _launch(
  WidgetTester tester, {
  Size size = const Size(1440, 1000),
  bool guest = true,
  MenuRepository? menu,
  AuthAccount? account,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final fake = FakeAuthRepository(
    account:
        account ??
        AuthAccount(
          uid: 'alice',
          displayName: 'Ayesha Khan',
          isAnonymous: guest,
          email: guest ? null : 'ayesha@example.test',
          emailVerified: !guest,
        ),
  );
  addTearDown(fake.close);
  await tester.pumpWidget(
    testApp(initialize: _ready, repository: fake, menuRepository: menu),
  );
  await tester.pumpAndSettle();
  return fake;
}

Future<void> _nav(WidgetTester tester, String tab) async {
  await tester.tap(find.byKey(ValueKey('nav-$tab')));
  await tester.pumpAndSettle();
}

Future<void> _text(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

Future<void> _dish(WidgetTester tester) async {
  await _nav(tester, 'menu');
  await tester.ensureVisible(find.byTooltip('View Signature Smash Burger'));
  await tester.tap(find.byTooltip('View Signature Smash Burger'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('guest and verified customers see a functional branded home', (
    tester,
  ) async {
    await _launch(tester);
    expect(find.text('Welcome to the table.'), findsOneWidget);
    expect(find.text('Customer Home'), findsOneWidget);
    expect(find.text("Chef's specials"), findsOneWidget);
    expect(find.text('Popular at the table'), findsOneWidget);
    expect(find.byType(FoodCard), findsWidgets);
  });

  testWidgets('personalized greeting and profile use the actual account', (
    tester,
  ) async {
    await _launch(tester, guest: false);
    expect(find.text('Good to see you, Ayesha.'), findsOneWidget);
    await _nav(tester, 'profile');
    expect(find.text('Ayesha Khan'), findsOneWidget);
    expect(find.text('ayesha@example.test'), findsOneWidget);
    expect(find.text('Email verified'), findsOneWidget);
    expect(find.text('Create a permanent account'), findsNothing);
  });

  testWidgets('category filters and live search include unavailable dishes', (
    tester,
  ) async {
    await _launch(tester);
    await _nav(tester, 'menu');
    await _text(tester, 'Drinks');
    expect(find.byType(FoodCard), findsNWidgets(3));
    expect(find.text('Unavailable'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '  peach  ');
    await tester.pumpAndSettle();
    expect(find.byType(FoodCard), findsOneWidget);
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(find.byType(FoodCard), findsNWidgets(3));
    await tester.enterText(find.byType(TextField), 'not-a-food');
    await tester.pumpAndSettle();
    expect(find.text('No dishes found'), findsOneWidget);
    await _text(tester, 'Reset filters');
    expect(find.byType(FoodCard), findsNWidgets(24));
  });

  testWidgets(
    'details require a size and calculate selected options and quantity',
    (tester) async {
      await _launch(tester);
      await _dish(tester);
      await _text(tester, 'Add to cart · PKR 850');
      expect(find.text('Choose an available size.'), findsOneWidget);
      await _text(tester, 'Double · +PKR 300');
      await _text(tester, 'Extra cheese · +PKR 100');
      await tester.ensureVisible(find.byTooltip('Increase quantity'));
      await tester.tap(find.byTooltip('Increase quantity'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'No onions');
      await _text(tester, 'Add to cart · PKR 2,500');
      await _nav(tester, 'cart');
      expect(find.text('Your cart'), findsOneWidget);
      expect(find.text('Note: No onions'), findsOneWidget);
      expect(find.text('Double · Extra cheese'), findsOneWidget);
      expect(find.text('PKR 2,500'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'unavailable size stays disabled and is never selected implicitly',
    (tester) async {
      await _launch(tester);
      await _nav(tester, 'menu');
      await tester.ensureVisible(find.byTooltip('View Classic Margherita'));
      await tester.tap(find.byTooltip('View Classic Margherita'));
      await tester.pumpAndSettle();
      final chip = tester.widget<ChoiceChip>(
        find.widgetWithText(ChoiceChip, 'Family · 16 inch · Unavailable'),
      );
      expect(chip.onSelected, isNull);
      expect(chip.selected, isFalse);
    },
  );

  testWidgets('unavailable dish details cannot add to cart', (tester) async {
    await _launch(tester);
    await _nav(tester, 'menu');
    await _text(tester, 'Drinks');
    await tester.ensureVisible(find.byTooltip('View Peach Iced Tea'));
    await tester.tap(find.byTooltip('View Peach Iced Tea'));
    await tester.pumpAndSettle();
    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Currently unavailable'),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets(
    'cart edit, navigation persistence, removal and checkout are honest',
    (tester) async {
      await _launch(tester);
      await _dish(tester);
      await _text(tester, 'Single · Included');
      await _text(tester, 'Add to cart · PKR 850');
      await _nav(tester, 'profile');
      await _nav(tester, 'cart');
      expect(find.text('Your cart'), findsOneWidget);
      await tester.ensureVisible(find.byTooltip('Edit Signature Smash Burger'));
      await tester.tap(find.byTooltip('Edit Signature Smash Burger'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ChoiceChip>(
              find.widgetWithText(ChoiceChip, 'Single · Included'),
            )
            .selected,
        isTrue,
      );
      await _text(tester, 'Double · +PKR 300');
      await _text(tester, 'Save changes · PKR 1,150');
      await _text(tester, 'Continue to checkout');
      expect(find.text('Table session required'), findsOneWidget);
      expect(find.textContaining('No order has been sent.'), findsOneWidget);
      await _text(tester, 'Back to cart');
      await tester.ensureVisible(
        find.byTooltip('Remove Signature Smash Burger'),
      );
      await tester.tap(find.byTooltip('Remove Signature Smash Burger'));
      await tester.pumpAndSettle();
      expect(find.text('Your cart is empty'), findsOneWidget);
    },
  );

  testWidgets(
    'scanner fallback and functional profile navigation preserve guest upgrade',
    (tester) async {
      await _launch(tester);
      await _nav(tester, 'scan');
      expect(find.text('Connect to your table'), findsOneWidget);
      await _nav(tester, 'profile');
      expect(find.text('Guest account · Not linked'), findsOneWidget);
      await _text(tester, 'Loyalty rewards');
      expect(
        find.textContaining('Live data unavailable or offline.'),
        findsOneWidget,
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      await _text(tester, 'Create a permanent account');
      expect(find.text('Make it your own.'), findsOneWidget);
    },
  );

  testWidgets(
    'user switches and logout clear private cart state, token refresh does not',
    (tester) async {
      final fake = await _launch(tester);
      final state = CustomerScope.of(
        tester.element(find.text('Customer Home')),
      );
      state.cart.save(itemId: 'drink-mint', quantity: 1, notes: 'Private note');
      fake.emit(const AuthAccount(uid: 'alice', isAnonymous: true));
      await tester.pumpAndSettle();
      expect(state.cart.quantity, 1);
      fake.emit(const AuthAccount(uid: 'bob', isAnonymous: true));
      await tester.pumpAndSettle();
      expect(state.cart.items, isEmpty);
      state.cart.save(itemId: 'drink-mint', quantity: 1);
      await _nav(tester, 'profile');
      await _text(tester, 'Log out');
      expect(state.cart.items, isEmpty);
      expect(find.text('Scan. Order. Enjoy.'), findsOneWidget);
    },
  );

  testWidgets('logout while editing closes details and clears notes/cart', (
    tester,
  ) async {
    final fake = await _launch(tester);
    final state = CustomerScope.of(tester.element(find.text('Customer Home')));
    state.cart.save(itemId: 'drink-mint', quantity: 1, notes: 'Private note');
    await _dish(tester);
    await tester.enterText(find.byType(TextField), 'Unsaved private note');
    fake.emit(null);
    await tester.pumpAndSettle();
    expect(find.text('Dish details'), findsNothing);
    expect(find.text('Unsaved private note'), findsNothing);
    expect(state.cart.items, isEmpty);
  });

  testWidgets('menu errors can retry and profile access remains available', (
    tester,
  ) async {
    final repository = _MenuFake()..fail = true;
    await _launch(tester, menu: repository);
    expect(find.text('Unable to load the menu'), findsOneWidget);
    await _nav(tester, 'profile');
    expect(find.text('Your profile'), findsOneWidget);
    await _nav(tester, 'home');
    repository.fail = false;
    await _text(tester, 'Retry menu');
    expect(find.text('Customer Home'), findsOneWidget);
  });

  testWidgets('empty menus have a useful empty state', (tester) async {
    final repository = _MenuFake()
      ..result = MenuCatalogue(
        restaurant: sampleCatalogue().restaurant,
        categories: [],
        items: [],
      );
    await _launch(tester, menu: repository);
    expect(find.text('The menu is being prepared'), findsOneWidget);
  });

  testWidgets('pending catalogue shows loading until ready', (tester) async {
    final pending = Completer<MenuCatalogue>();
    final repository = _MenuFake()..pending = pending;
    final fake = FakeAuthRepository(
      account: const AuthAccount(uid: 'guest', isAnonymous: true),
    );
    addTearDown(fake.close);
    await tester.pumpWidget(
      testApp(initialize: _ready, repository: fake, menuRepository: repository),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    pending.complete(sampleCatalogue());
    await tester.pumpAndSettle();
    expect(find.text('Customer Home'), findsOneWidget);
  });

  testWidgets('staff home stays isolated from the customer catalogue', (
    tester,
  ) async {
    final repository = _MenuFake();
    await _launch(
      tester,
      menu: repository,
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
    expect(find.text('Admin Dashboard'), findsOneWidget);
    expect(find.byKey(const ValueKey('nav-menu')), findsNothing);
    expect(repository.calls, 0);
  });

  for (final size in [
    const Size(320, 640),
    const Size(768, 900),
    const Size(1440, 1000),
  ]) {
    testWidgets(
      'all customer tabs and food details fit $size with large text',
      (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.6;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await _launch(tester, size: size);
        for (final tab in ['menu', 'scan', 'cart', 'profile', 'home']) {
          await _nav(tester, tab);
          expect(tester.takeException(), isNull);
        }
        await _dish(tester);
        expect(tester.takeException(), isNull);
        tester.view.viewInsets = const FakeViewPadding(bottom: 240);
        addTearDown(tester.view.resetViewInsets);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byType(TextField));
        await tester.enterText(find.byType(TextField), 'No onions');
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  }
}
