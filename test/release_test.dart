import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_restaurant/features/auth/auth_controller.dart';
import 'package:smart_restaurant/features/customer/customer_controller.dart';
import 'package:smart_restaurant/core/config/firebase_environment.dart';
import 'package:smart_restaurant/features/auth/models/auth_account.dart';
import 'package:smart_restaurant/features/catalog/data/local_menu_repository.dart';
import 'package:smart_restaurant/features/catalog/models/menu_models.dart';
import 'package:smart_restaurant/features/customer/customer_scope.dart';
import 'package:smart_restaurant/features/customer/customer_shell.dart';
import 'package:smart_restaurant/features/management/staff_repository.dart'
    show StaffFailure;
import 'package:smart_restaurant/shared/display_time.dart';

import 'helpers/fake_auth_repository.dart';
import 'helpers/test_app.dart';
import 'management_test.dart' show FakeStaffRepository, staffAccount, workOrder;
import 'menu_live_test.dart' show LiveMenuFake;

class PaymentRetry extends FakeStaffRepository {
  PaymentRetry() : super('admin');
  final requests = <Map<String, dynamic>>[];
  @override
  Future<void> call(String operation, Map<String, dynamic> data) async {
    expect(operation, 'confirmRestaurantPayment');
    requests.add(data);
    if (requests.length == 1) {
      throw const StaffFailure('No confirmation received.');
    }
  }
}

class SlowMenu extends LiveMenuFake {
  final stopped = Completer<void>();
  @override
  Stream<MenuCatalogue> watch() {
    watches++;
    return StreamController<MenuCatalogue>(
      onCancel: () => stopped.future,
      onListen: () {},
    ).stream;
  }
}

void main() {
  testWidgets('late cancellation cannot reopen a menu after logout', (
    tester,
  ) async {
    final source = FakeAuthRepository(
      account: const AuthAccount(uid: 'first', isAnonymous: true),
    );
    final auth = AuthController(source);
    final menu = SlowMenu();
    final state = CustomerController(auth, menu);
    await tester.pump();
    expect(menu.watches, 1);
    state.loading = false;
    final retry = state.load();
    source.emit(null);
    await tester.pump();
    menu.stopped.complete();
    await retry;
    expect(menu.watches, 1);
    state.dispose();
    auth.dispose();
    await menu.values.close();
    await source.close();
  });

  testWidgets(
    'waiter table filter stays explicit when its final ticket leaves',
    (tester) async {
      final auth = FakeAuthRepository(account: staffAccount('waiter'));
      final staff = FakeStaffRepository('waiter')..records = [workOrder()];
      addTearDown(auth.close);
      addTearDown(staff.close);
      await tester.pumpWidget(
        testApp(initialize: () async {}, repository: auth, staff: staff),
      );
      await tester.pumpAndSettle();
      final menus = find.byType(DropdownMenu<String>);
      tester.widget<DropdownMenu<String>>(menus.last).onSelected!('Table 01');
      await tester.pumpAndSettle();
      staff.orderChanges.add([]);
      await tester.pumpAndSettle();
      final table = tester.widget<DropdownMenu<String>>(menus.last);
      expect(table.initialSelection, 'Table 01');
      expect(
        table.dropdownMenuEntries.any((e) => e.value == 'Table 01'),
        isTrue,
      );
      expect(find.textContaining('placeholder'), findsNothing);
    },
  );
  test('device endpoint accepts only explicit canonical private IPv4 in Android demo mode', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    // A platform override emulates Android presentation, not its network
    // namespace. A browser must still reject every Android host override.
    expect(
      const FirebaseEnvironment('emulator').host,
      kIsWeb ? 'localhost' : '10.0.2.2',
    );
    for (final ip in [
      '127.0.0.1',
      '192.168.1.2',
      '10.2.3.5',
      '172.16.0.1',
      '172.31.255.12',
    ]) {
      final env = FirebaseEnvironment('emulator', androidHost: ip);
      if (kIsWeb) {
        expect(env.validate, throwsStateError);
        expect(env.host, 'localhost');
      } else {
        env.validate();
        expect(env.host, ip);
      }
      expect(
        FirebaseEnvironment('production', androidHost: ip).validate,
        throwsStateError,
      );
    }
    for (final ip in [
      '0.0.0.0',
      'example.org',
      'https://10.0.0.1',
      '10.0.1.2:9099',
      '10.00.1.2',
      '172.15.0.1',
      '172.32.0.1',
      '127.0.0.2',
      '8.8.8.8',
      '10.0.0.256',
      '192.168.2',
    ]) {
      expect(
        FirebaseEnvironment('emulator', androidHost: ip).validate,
        throwsStateError,
      );
    }
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(
      const FirebaseEnvironment('emulator', androidHost: '127.0.0.1').validate,
      throwsStateError,
    );
  });

  test(
    'timestamp display preserves seconds and never guesses missing time',
    () {
      expect(
        displayTime(DateTime(2026, 1, 4, 9, 7, 8, 333)),
        '2026-01-04  09:07:08',
      );
      expect(displayTime(null), 'Waiting for server timestamp');
    },
  );

  testWidgets(
    'an archived category no longer traps browsing and logout detaches menu',
    (tester) async {
      final repo = LiveMenuFake();
      final auth = FakeAuthRepository(
        account: const AuthAccount(uid: 'guest', isAnonymous: true),
      );
      addTearDown(auth.close);
      addTearDown(repo.values.close);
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
      final menu = sampleCatalogue();
      repo.values.add(menu);
      await tester.pumpAndSettle();
      state.browse(category: menu.categories.first.id);
      repo.values.add(
        MenuCatalogue(
          restaurant: menu.restaurant,
          categories: menu.categories.skip(1).toList(),
          items: menu.items.skip(3).toList(),
        ),
      );
      await tester.pumpAndSettle();
      expect(state.categoryId, isNull);
      expect(state.filtered, isNotEmpty);
      auth.emit(null);
      await tester.pumpAndSettle();
      expect(repo.values.hasListener, isFalse);
    },
  );

  testWidgets(
    'login keyboard done submits only once during an interrupted sign-in',
    (tester) async {
      final auth = FakeAuthRepository()..pendingSignIn = Completer<void>();
      addTearDown(auth.close);
      await tester.pumpWidget(
        testApp(
          initialize: () async {},
          repository: auth,
          initialRoute: '/login',
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField).first,
        'diner@example.test',
      );
      await tester.enterText(
        find.byType(TextFormField).last,
        'temporary-qa-entry',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(auth.signInCalls, 1);
      auth.pendingSignIn!.completeError(StateError('private details'));
      await tester.pumpAndSettle();
      expect(find.textContaining('private details'), findsNothing);
      expect(find.text('Log in'), findsOneWidget);
    },
  );

  for (final width in [320.0, 768.0, 1280.0]) {
    testWidgets(
      'payment dialog fits $width and retries same request after outage',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 800);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final auth = FakeAuthRepository(account: staffAccount('admin'));
        final staff = PaymentRetry()..records = [workOrder(status: 'served')];
        addTearDown(auth.close);
        addTearDown(staff.close);
        await tester.pumpWidget(
          testApp(initialize: () async {}, repository: auth, staff: staff),
        );
        await tester.pumpAndSettle();
        if (width < 1050) {
          await tester.tap(find.byTooltip('Open navigation menu'));
          await tester.pumpAndSettle();
        }
        await tester.tap(find.text('Orders').first);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Confirm payment'));
        await tester.tap(find.text('Confirm payment'));
        await tester.pumpAndSettle();
        tester.view.viewInsets = const FakeViewPadding(bottom: 260);
        addTearDown(tester.view.resetViewInsets);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        for (var i = 0; i < 2; i++) {
          await tester.ensureVisible(find.text('Confirm action'));
          await tester.tap(find.text('Confirm action'));
          await tester.pumpAndSettle();
          if (i == 0) {
            expect(find.text('No confirmation received.'), findsOneWidget);
          }
        }
        expect(staff.requests.length, 2);
        expect(staff.requests.first, staff.requests.last);
        expect(staff.requests.first.containsKey('amount'), isFalse);
        expect(find.text('Confirm action'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
