import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:smart_restaurant/features/auth/auth_controller.dart';
import 'package:smart_restaurant/features/auth/models/auth_account.dart';
import 'package:smart_restaurant/features/catalog/data/local_menu_repository.dart';
import 'package:smart_restaurant/features/customer/customer_controller.dart';
import 'package:smart_restaurant/features/tables/models/table_models.dart';
import 'package:smart_restaurant/features/tables/pending_qr_store.dart';
import 'package:smart_restaurant/features/tables/qr_codec.dart';
import 'package:smart_restaurant/features/tables/scan_table_page.dart';
import 'package:smart_restaurant/features/tables/table_session_controller.dart';
import 'package:smart_restaurant/features/tables/table_editor_dialog.dart';

import 'helpers/fake_auth_repository.dart';
import 'helpers/fake_table_repository.dart';
import 'helpers/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final reference = 'A' * 43;
  const codec = TableQrCodec('https://restaurant.example');
  test('versioned QR links round-trip only on the configured origin and exact route', () {
    expect(codec.parse(codec.link(reference)), reference);
    expect(TableQrCodec.fromRoute('/table/v1/$reference'), reference);
    for (final link in [
      'javascript:alert(1)',
      'https://evil.example/#/table/v1/$reference',
      'https://restaurant.example.evil/#/table/v1/$reference',
      'https://someone@restaurant.example/#/table/v1/$reference',
      'https://restaurant.example/?redirect=evil#/table/v1/$reference',
      'https://restaurant.example/#/table/v2/$reference',
      'https://restaurant.example/#/table/v1/$reference/extra',
      'https://restaurant.example/table/v1/$reference',
      'https://restaurant.example/#/table/v1/short',
      'x' * 1025,
    ]) {
      expect(() => codec.parse(link), throwsFormatException);
    }
  });
  test('development base must be explicit; production requires HTTPS', () {
    expect(const TableQrCodec('').configured, false);
    expect(const TableQrCodec('http://localhost:5001').configured, false);
    const local = TableQrCodec('http://localhost:5001', development: true);
    expect(local.localOnly, true);
    expect(local.parse(local.link(reference)), reference);
    expect(
      const TableQrCodec('https://restaurant.example/sub').link(reference),
      'https://restaurant.example/sub/#/table/v1/$reference',
    );
  });

  late FakeAuthRepository authRepo;
  late AuthController auth;
  late CustomerController customer;
  late TableSessionController tables;
  late FakeTableRepository repo;
  Future<void> start(WidgetTester tester, {String? pending}) async {
    authRepo = FakeAuthRepository(
      account: const AuthAccount(uid: 'guest', isAnonymous: true),
    );
    auth = AuthController(authRepo);
    customer = CustomerController(auth, LocalMenuRepository());
    repo = FakeTableRepository();
    tables = TableSessionController(
      auth: auth,
      customer: customer,
      codec: codec,
      store: MemoryPendingQrStore(),
      repository: repo,
      initialReference: pending,
    );
    addTearDown(() async {
      tables.dispose();
      customer.dispose();
      auth.dispose();
      await authRepo.close();
    });
    await tester.pump();
    await tester.pump();
  }

  TableSessionResult active({
    String uid = 'guest',
    String restaurant = 'smart-restaurant-sample',
    String id = 'session-one',
    int? idle,
  }) => TableSessionResult(
    status: TableSessionStatus.active,
    serverNow: 1000,
    session: DiningSession(
      sessionId: id,
      uid: uid,
      restaurantId: restaurant,
      restaurantName: 'Smart Restaurant Demo',
      tableId: 'table-01',
      tableLabel: 'Table 01',
      expiresAt: DateTime.fromMillisecondsSinceEpoch(7201000),
      validUntil: idle == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(idle),
    ),
  );

  testWidgets(
    'a real guest menu tap records activity but automatic screen refresh does not',
    (tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      final guest = FakeAuthRepository(
        account: const AuthAccount(uid: 'guest', isAnonymous: true),
      );
      addTearDown(guest.close);
      final repository = FakeTableRepository()..result = active(idle: 601000);
      await tester.pumpWidget(
        testApp(
          initialize: () async {},
          repository: guest,
          menuRepository: LocalMenuRepository(),
          tables: repository,
        ),
      );
      await tester.pumpAndSettle();
      expect(repository.activity, isEmpty);
      await tester.tap(find.byKey(const ValueKey('nav-menu')));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(repository.activity, [('session-one', false)]);
      await tester.pump(const Duration(seconds: 31));
      await tester.pumpAndSettle();
      expect(repository.activity.length, 1);
    },
  );
  testWidgets(
    'no disconnected or background polling, activity replaces passive validation',
    (tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await start(tester);
      expect(repo.validations, 1);
      await tester.pump(const Duration(minutes: 2));
      expect(repo.validations, 1);
      repo.result = active(idle: 601000);
      await tables.refresh();
      await tester.pump(const Duration(seconds: 22));
      tables.userInput();
      await tester.pump(const Duration(seconds: 1));
      for (var i = 0; i < 10; i++) {
        tables.userInput();
        await tester.pump(const Duration(seconds: 1));
      }
      expect(repo.activity.length, 1);
      expect(repo.validations, 2);
      await tester.pump(const Duration(seconds: 21));
      expect(repo.validations, 3);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump(const Duration(minutes: 2));
      expect(repo.validations, 3);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(repo.validations, 4);
      await tables.endSession();
      await tester.pump(const Duration(minutes: 2));
      expect(repo.validations, 4);
    },
  );
  testWidgets(
    'revocation during activity clears verified status immediately and stops polling',
    (tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await start(tester);
      repo.result = active(idle: 601000);
      await tables.refresh();
      repo.result = const TableSessionResult(
        status: TableSessionStatus.revoked,
        serverNow: 2000,
      );
      tables.userInput();
      await tester.pump(const Duration(seconds: 1));
      expect(tables.status, TableSessionStatus.revoked);
      expect(tables.verified, isFalse);
      await tester.pump(const Duration(minutes: 1));
      expect(repo.validations, 2);
    },
  );
  testWidgets(
    'passive checks do not signal activity, input and cart edits do',
    (tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await start(tester);
      repo.result = active(idle: 601000);
      await tables.refresh();
      await tester.pump(const Duration(seconds: 31));
      tables.userInput();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(repo.activity, isEmpty);
      tables.userInput();
      tables.userInput();
      await tester.pump(const Duration(seconds: 1));
      expect(repo.activity, [('session-one', false)]);
      final item = customer.catalogue!.items.firstWhere(
        (i) => i.available && i.sizes.isEmpty,
      );
      customer.cart.save(itemId: item.id, quantity: 1);
      await tester.pump(const Duration(seconds: 1));
      expect(repo.activity.last, ('session-one', true));
      customer.cart.clear();
      await tester.pump(const Duration(seconds: 1));
      expect(repo.activity.last, ('session-one', false));
      expect(repo.activity.length, 3);
      await tester.pump(const Duration(seconds: 32));
      expect(repo.activity.length, 3);
      tables.userInput();
      authRepo.emit(null);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(repo.activity.length, 3);
    },
  );
  testWidgets(
    'idle deadline wins before hard expiry, QR re-entry keeps the same restaurant cart',
    (tester) async {
      await start(tester);
      final item = customer.catalogue!.items.firstWhere(
        (i) => i.available && i.sizes.isEmpty,
      );
      customer.cart.save(itemId: item.id, quantity: 2);
      repo.result = active(idle: 2000);
      await tables.refresh();
      expect(tables.verified, isTrue);
      repo.result = const TableSessionResult(
        status: TableSessionStatus.expired,
        serverNow: 2000,
      );
      await tester.pump(const Duration(milliseconds: 1001));
      expect(tables.verified, isFalse);
      expect(tables.status, TableSessionStatus.expired);
      repo.result = active(id: 'fresh');
      expect(await tables.connectLink(codec.link(reference)), isTrue);
      expect(repo.connectedWithCart, isTrue);
      expect(tables.session!.sessionId, 'fresh');
      expect(customer.cart.quantity, 2);
    },
  );
  testWidgets('verified session loses access at its exact server deadline', (
    tester,
  ) async {
    await start(tester);
    repo.result = TableSessionResult(
      status: TableSessionStatus.active,
      serverNow: 7200000,
      session: active().session,
    );
    await tables.refresh();
    expect(tables.verified, isTrue);
    repo.result = const TableSessionResult(
      status: TableSessionStatus.expired,
      serverNow: 7201000,
    );
    await tester.pump(const Duration(milliseconds: 1001));
    expect(tables.verified, isFalse);
    expect(tables.status, TableSessionStatus.expired);
  });
  testWidgets(
    'pending QR survives guest login and is consumed only after server success',
    (tester) async {
      await start(tester, pending: reference);
      expect(customer.tab, CustomerTab.scan);
      expect(tables.pendingReference, reference);
      repo.result = active();
      await tables.connectPending();
      expect(tables.verified, true);
      expect(tables.pendingReference, null);
    },
  );
  testWidgets(
    'invalid links never call the backend and duplicate in-flight scans are ignored',
    (tester) async {
      await start(tester);
      expect(await tables.connectLink('https://evil.example'), false);
      expect(repo.connects, 0);
      repo.pending = Completer<TableSessionResult>();
      final first = tables.connectLink(codec.link(reference));
      expect(await tables.connectLink(codec.link(reference)), false);
      expect(repo.connects, 1);
      repo.pending!.complete(active());
      await first;
      expect(tables.verified, true);
    },
  );
  testWidgets(
    'checkout validation awaits an existing live refresh instead of rejecting a valid session',
    (tester) async {
      await start(tester);
      repo.pending = Completer<TableSessionResult>();
      final previous = repo.validations;
      final periodic = tables.refresh();
      final checkout = tables.refresh();
      var completed = false;
      unawaited(checkout.then((_) => completed = true));
      await tester.pump();
      expect(completed, false);
      expect(tables.busy, true);
      expect(repo.validations, previous + 1);
      repo.pending!.complete(active());
      expect(await periodic, true);
      expect(await checkout, true);
      expect(tables.verified, true);
    },
  );
  testWidgets(
    'switching passes a session ID only after explicit confirmation',
    (tester) async {
      await start(tester);
      repo.error = TableOperationException(
        'Confirm switch',
        switchRequired: active(),
      );
      await tables.connectLink(codec.link(reference));
      expect(tables.switchRequired, isNotNull);
      expect(repo.replaced, null);
      repo.error = null;
      repo.result = active(id: 'session-two');
      await tables.connectPending(replace: true);
      expect(repo.replaced, 'session-one');
      expect(tables.session!.sessionId, 'session-two');
    },
  );
  testWidgets(
    'restored metadata is trusted only after backend validation and other owners are rejected',
    (tester) async {
      await start(tester);
      repo.result = active(uid: 'other');
      await tables.refresh();
      expect(tables.verified, false);
      expect(tables.status, TableSessionStatus.unavailable);
      for (final state in [
        TableSessionStatus.expired,
        TableSessionStatus.revoked,
        TableSessionStatus.inactive,
      ]) {
        repo.result = TableSessionResult(
          status: state,
          serverNow: 1,
          session: active().session,
        );
        await tables.refresh();
        expect(tables.verified, false);
      }
    },
  );
  testWidgets(
    'logout clears session and cart; stale responses cannot restore private state',
    (tester) async {
      await start(tester);
      repo.result = active();
      await tables.refresh();
      repo.pending = Completer<TableSessionResult>();
      final response = tables.refresh();
      authRepo.emit(null);
      await tester.pump();
      repo.pending!.complete(active());
      await response;
      expect(tables.session, null);
      expect(tables.verified, false);
      expect(customer.cart.quantity, 0);
    },
  );
  testWidgets(
    'ending or expiring a session preserves local cart; connecting another restaurant clears it',
    (tester) async {
      await start(tester);
      final item = customer.catalogue!.items.firstWhere(
        (i) => i.available && i.sizes.isEmpty,
      );
      customer.cart.save(itemId: item.id, quantity: 2);
      repo.result = active();
      await tables.refresh();
      await tables.endSession();
      expect(customer.cart.quantity, 2);
      repo.result = active(restaurant: 'different');
      await tables.connectLink(codec.link(reference));
      expect(customer.cart.quantity, 0);
    },
  );
  for (final width in [360.0, 1440.0]) {
    testWidgets(
      'guest scanner and admin tables fit ${width.toInt()}px without starting a camera',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 1000);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final guest = FakeAuthRepository(
          account: const AuthAccount(uid: 'guest', isAnonymous: true),
        );
        addTearDown(guest.close);
        await tester.pumpWidget(
          testApp(initialize: () async {}, repository: guest),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('nav-scan')));
        await tester.pumpAndSettle();
        expect(find.text('Connect to your table'), findsOneWidget);
        expect(find.byType(MobileScanner), findsNothing);
        expect(find.widgetWithText(TextField, 'Table QR link'), findsOneWidget);
        expect(tester.takeException(), null);
        guest.emit(
          const AuthAccount(
            uid: 'admin',
            emailVerified: true,
            claims: {
              'role': 'admin',
              'restaurantId': 'local',
              'email_verified': true,
            },
          ),
        );
        await tester.pumpAndSettle();
        if (width < 1050) {
          await tester.tap(find.byTooltip('Open navigation menu'));
          await tester.pumpAndSettle();
        }
        await tester.tap(find.text('Table Management').first);
        await tester.pumpAndSettle();
        expect(find.text('Table Management'), findsWidgets);
        expect(tester.takeException(), null);
      },
    );
  }
  testWidgets('table editor validates labels and capacity on a narrow screen', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: TableEditorDialog())),
    );
    await tester.tap(find.text('Save table'));
    await tester.pump();
    expect(find.text('Enter a table label.'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'Table 13');
    await tester.enterText(find.byType(TextFormField).last, '21');
    await tester.tap(find.text('Save table'));
    await tester.pump();
    expect(find.text('Use a whole number from 1 to 20.'), findsOneWidget);
    expect(tester.takeException(), null);
  });
  testWidgets(
    'permission denied and unavailable states explain the camera-independent fallback',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CameraFallback(
              message: cameraMessage(MobileScannerErrorCode.permissionDenied),
            ),
          ),
        ),
      );
      expect(find.textContaining('paste a table link'), findsOneWidget);
      expect(
        cameraMessage(MobileScannerErrorCode.unsupported),
        contains('HTTPS or localhost'),
      );
    },
  );
}
