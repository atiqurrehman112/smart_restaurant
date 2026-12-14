import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:smart_restaurant/app.dart';
import 'package:smart_restaurant/features/customer/customer_scope.dart';
import 'package:smart_restaurant/core/config/firebase_environment.dart';
import 'package:smart_restaurant/core/services/firebase_initializer.dart';
import 'package:smart_restaurant/features/auth/data/firebase_auth_repository.dart';
import 'package:smart_restaurant/features/tables/data/firebase_table_repository.dart';
import 'package:smart_restaurant/features/tables/qr_codec.dart';
import 'package:smart_restaurant/features/tables/models/table_models.dart';
import 'package:smart_restaurant/features/catalog/data/firestore_menu_repository.dart';
import 'package:smart_restaurant/features/catalog/data/firebase_menu_admin_repository.dart';
import 'package:smart_restaurant/features/catalog/data/menu_codec.dart';
import 'package:smart_restaurant/features/orders/firebase_order_repository.dart';
import 'package:smart_restaurant/features/orders/commerce_scope.dart';
import 'package:smart_restaurant/features/management/staff_repository.dart';

import 'package:smart_restaurant/features/notifications/firebase_notification_repository.dart';
import 'package:smart_restaurant/features/notifications/notification_controller.dart';

import 'commerce_helpers.dart';

// Android-only. Email actions come from the local emulator, never a real inbox.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Android Firebase adapter: guest, linking, profile, verification, login and reset',
    (tester) async {
      const environment = FirebaseEnvironment.configured;
      expect(
        environment.isEmulator,
        isTrue,
        reason: 'Explicit emulator configuration is mandatory.',
      );
      final services = await initializeFirebase();
      final repository = FirebaseAuthRepository(
        services.auth,
        services.firestore,
      );
      await repository.signOut();
      await repository.signInGuest();
      final guest = (await repository.currentAccount())!;
      expect(guest.isAnonymous, isTrue);
      await repository.ensureProfile(guest);
      final reference = services.firestore.collection('users').doc(guest.uid);
      final before = (await reference.get(
        const GetOptions(source: Source.server),
      )).data()!;

      final email =
          'android-${DateTime.now().microsecondsSinceEpoch}@example.test';
      const password = 'Android-local-test-123';
      final registration = await repository.register(
        'Android Integration Guest',
        email,
        password,
      );
      expect(registration.verificationSent, isTrue);
      expect(registration.profileSaved, isTrue);
      final linked = (await repository.currentAccount())!;
      expect(linked.uid, guest.uid);
      expect(linked.isAnonymous, isFalse);
      expect(linked.emailVerified, isFalse);
      expect(linked.claims['role'], isNull);
      final after = (await reference.get(
        const GetOptions(source: Source.server),
      )).data()!;
      expect(after['createdAt'], before['createdAt']);
      expect(after['email'], email);
      await expectLater(
        reference.update({
          'role': 'admin',
          'updatedAt': FieldValue.serverTimestamp(),
        }),
        throwsA(isA<FirebaseException>()),
      );
      await expectLater(
        services.firestore.collection('users').doc('someone-else').get(),
        throwsA(isA<FirebaseException>()),
      );

      final verifyCode = await _emailCode(
        environment.host,
        email,
        'VERIFY_EMAIL',
      );
      await services.auth.applyActionCode(verifyCode);
      final verified = (await repository.currentAccount(refresh: true))!;
      expect(verified.emailVerified, isTrue);
      expect(verified.hasAccess, isTrue);
      await repository.signOut();
      await repository.signIn(email, password);
      expect((await repository.currentAccount())!.uid, guest.uid);
      await repository.resetPassword(email);
      final resetCode = await _emailCode(
        environment.host,
        email,
        'PASSWORD_RESET',
      );
      await services.auth.confirmPasswordReset(
        code: resetCode,
        newPassword: '$password-changed',
      );
      await repository.signOut();
      await repository.signIn(email, '$password-changed');
      expect((await repository.currentAccount())!.uid, guest.uid);
      await repository.signOut();
    },
  );
  testWidgets(
    'Android customer menu, customized cart, checkout placeholder and logout',
    (tester) async {
      final services = await initializeFirebase();
      await services.auth.signOut();
      await tester.pumpWidget(
        SmartRestaurantApp(
          initialize: () async {
            await initializeFirebase();
          },
          createAuth: () =>
              FirebaseAuthRepository(services.auth, services.firestore),
          createTables: () => FirebaseTableRepository(services.functions),
        ),
      );
      await _waitFor(tester, find.text('Get Started'));
      await _tapOn(tester, find.text('Get Started'));
      await _waitFor(tester, find.text('Continue as Guest'));
      await _tapOn(tester, find.text('Continue as Guest'));
      await _waitFor(tester, find.text('Customer Home'));
      final state = CustomerScope.of(
        tester.element(find.text('Customer Home')),
      );
      await _tapOn(tester, find.byKey(const ValueKey('nav-menu')));
      await _tapOn(tester, find.byTooltip('View Signature Smash Burger'));
      await _tapOn(tester, find.text('Single · Included'));
      await _tapOn(tester, find.byTooltip('Increase quantity'));
      await tester.ensureVisible(find.byType(TextField));
      await tester.enterText(find.byType(TextField), 'Android cart note');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await _tapOn(tester, find.text('Add to cart · PKR 1,700'));
      await _tapOn(tester, find.byKey(const ValueKey('nav-cart')));
      expect(find.text('Note: Android cart note'), findsOneWidget);
      expect(state.cart.totalMinor, 170000);
      await _tapOn(tester, find.text('Continue to checkout'));
      await _waitFor(tester, find.text('Table session required'));
      expect(find.textContaining('No order has been sent.'), findsOneWidget);
      await _tapOn(tester, find.text('Back to cart'));
      await _tapOn(tester, find.byKey(const ValueKey('nav-profile')));
      await _tapOn(tester, find.text('Log out'));
      await _waitFor(tester, find.text('Get Started'));
      expect(state.cart.items, isEmpty);
      expect(services.auth.currentUser, isNull);
    },
  );
  testWidgets(
    'Android trusted QR connection, restore, end session and scanner fallback',
    (tester) async {
      // enterText uses Flutter's test input; keep the native IME from replaying
      // stale editing values while the QR form is being scrolled into view.
      tester.testTextInput.register();
      addTearDown(tester.testTextInput.unregister);
      const environment = FirebaseEnvironment.configured;
      expect(environment.isEmulator, true);
      final services = await initializeFirebase();
      await tester.pumpWidget(const SizedBox.shrink());
      await services.auth.signOut();
      final email =
          'android-table-admin-${DateTime.now().microsecondsSinceEpoch}@example.test';
      final credentials = await services.auth.createUserWithEmailAndPassword(
        email: email,
        password: 'Local-test-only-724!',
      );
      final client = HttpClient();
      try {
        // Privileged test fixture API exists only on the local Auth emulator.
        final request = await client.postUrl(
          Uri.parse(
            'http://${environment.host}:9099/identitytoolkit.googleapis.com/v1/projects/${FirebaseEnvironment.demoProjectId}/accounts:update',
          ),
        );
        request.headers.set('Authorization', 'Bearer owner');
        request.headers.contentType = ContentType.json;
        request.write(
          jsonEncode({
            'localId': credentials.user!.uid,
            'emailVerified': true,
            'customAttributes': jsonEncode({
              'role': 'admin',
              'restaurantId': 'smart-restaurant-sample',
              'staffVersion': 1,
            }),
          }),
        );
        final response = await request.close();
        await response.drain<void>();
        expect(response.statusCode, 200);
      } finally {
        client.close(force: true);
      }
      await services.auth.currentUser!.reload();
      await createLocalMembership(
        services,
        credentials.user!.uid,
        'admin',
        email,
      );
      await services.auth.currentUser!.getIdToken(true);
      final claims = (await services.auth.currentUser!.getIdTokenResult(true))
          .claims!;
      expect(claims['role'], 'admin');
      expect(claims['email_verified'], true);
      final tables = FirebaseTableRepository(services.functions);
      late GeneratedTableQr qr;
      try {
        qr = await tables.rotateQr('qa-android');
      } on TableOperationException catch (error) {
        fail('${error.code}: ${error.message}');
      }
      const codec = TableQrCodec(
        TableQrCodec.configuredBase,
        development: true,
      );
      final link = codec.link(qr.reference);
      await services.auth.signOut();
      await services.auth.signInAnonymously();
      final uid = services.auth.currentUser!.uid;
      await tester.pumpWidget(
        SmartRestaurantApp(
          initialize: () async {},
          createAuth: () =>
              FirebaseAuthRepository(services.auth, services.firestore),
          createTables: () => FirebaseTableRepository(services.functions),
        ),
      );
      await _waitFor(tester, find.text('Customer Home'));
      await _tapOn(tester, find.byKey(const ValueKey('nav-scan')));
      await _waitFor(tester, find.text('Connect to your table'));
      await tester.enterText(find.byType(TextField), 'https://evil.example/');
      await _tapOn(tester, find.text('Validate table link'));
      await _waitFor(tester, find.textContaining('Invalid QR link.'));
      await tester.enterText(find.byType(TextField), link);
      await _tapOn(tester, find.text('Validate table link'));
      await _waitFor(tester, find.text('Active table session'));
      expect((await tables.validateSession()).session!.uid == uid, true);
      expect((await tables.validateSession()).session!.tableId, 'qa-android');
      await _tapOn(tester, find.text('End Session'));
      await _waitFor(tester, find.text('Session: disconnected'));
      // The test runner may pregrant CAMERA through adb. Otherwise this section
      // is skipped: native permission dialogs cannot be tapped by Flutter tests.
      const testCamera = bool.fromEnvironment('TEST_ANDROID_CAMERA');
      if (testCamera) {
        for (var attempt = 0; attempt < 2; attempt++) {
          await _waitFor(
            tester,
            find.byWidgetPredicate(
              (widget) => widget is OutlinedButton && widget.onPressed != null,
            ),
          );
          await _tapOn(tester, find.text('Start camera'));
          await _waitFor(tester, find.byType(MobileScanner));
          final camera = tester
              .widget<MobileScanner>(find.byType(MobileScanner))
              .controller!;
          for (var i = 0; i < 100 && !camera.value.isRunning; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(camera.value.hasCameraPermission, true);
          expect(camera.value.isRunning, true);
          await _tapOn(tester, find.text('Stop camera'));
          expect(find.byType(MobileScanner), findsNothing);
        }
      }
      await _tapOn(tester, find.byKey(const ValueKey('nav-profile')));
      await _tapOn(tester, find.text('Log out'));
      await _waitFor(tester, find.text('Get Started').first);
      expect(services.auth.currentUser, isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'Android live Firebase menu, secure quote, confirmed order and private history',
    (tester) async {
      final services = await initializeFirebase();
      requireLocal(services);
      await tester.pumpWidget(const SizedBox.shrink());
      final token = await createLocalAdmin(services);
      final adminMenu = FirebaseMenuAdminRepository(
        services.firestore,
        services.functions,
      );
      final original = (await adminMenu.load('smart-restaurant-sample')).items
          .firstWhere((i) => i.id == 'burger-smash');
      final qr = await FirebaseTableRepository(services.functions)
          .rotateQr('qa-android');
      await services.auth.signOut();
      await services.auth.signInAnonymously();
      final uid = services.auth.currentUser!.uid;
      expect(services.firestore.settings.host, '10.0.2.2:8085');
      Future<void> endOwnDiningFixture() async {
        if (services.auth.currentUser?.uid != uid ||
            services.auth.currentUser?.isAnonymous != true) {
          return;
        }
        final repository = FirebaseTableRepository(services.functions);
        final dining = await repository.validateSession();
        if (dining.status == TableSessionStatus.active &&
            dining.session?.uid == uid) {
          await repository.end(dining.session!.sessionId);
        }
      }

      addTearDown(endOwnDiningFixture);
      expect(
        services.firestore.app.options.projectId,
        FirebaseEnvironment.demoProjectId,
      );
      final menuRepository = FirestoreMenuRepository(services.firestore);
      await tester.pumpWidget(
        SmartRestaurantApp(
          initialize: () async {},
          createAuth: () =>
              FirebaseAuthRepository(services.auth, services.firestore),
          createMenu: () => menuRepository,
          createNotifications: () =>
              FirebaseNotificationRepository(services.firestore),
          createTables: () => FirebaseTableRepository(services.functions),
          createOrders: () =>
              FirebaseOrderRepository(services.firestore, services.functions),
        ),
      );
      await _waitFor(tester, find.text('Customer Home'));
      final state = CustomerScope.of(
        tester.element(find.text('Customer Home')),
      );
      expect(state.catalogue!.items.length, 24);
      expect(state.catalogue!.categories.length, 8);
      try {
        await staffCall(services, token, 'saveMenuItem', {
          ...itemToMap(original),
          'priceMinor': 85125,
        });
        for (
          var i = 0;
          i < 100 && state.catalogue!.item(original.id)!.priceMinor != 85125;
          i++
        ) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(state.catalogue!.item(original.id)!.priceMinor, 85125);
      } finally {
        await staffCall(services, token, 'saveMenuItem', itemToMap(original));
      }
      for (
        var i = 0;
        i < 100 && state.catalogue!.item(original.id)!.priceMinor != 85000;
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await _tapOn(tester, find.byKey(const ValueKey('nav-scan')));
      const codec = TableQrCodec(
        TableQrCodec.configuredBase,
        development: true,
      );
      await tester.enterText(find.byType(TextField), codec.link(qr.reference));
      await _tapOn(tester, find.text('Validate table link'));
      await _waitFor(tester, find.text('Active table session'));
      await _tapOn(tester, find.byKey(const ValueKey('nav-menu')));
      await _tapOn(tester, find.byTooltip('View Signature Smash Burger'));
      await _tapOn(tester, find.text('Single · Included'));
      await _tapOn(tester, find.text('Add to cart · PKR 850'));
      await _tapOn(tester, find.byKey(const ValueKey('nav-cart')));
      await _tapOn(tester, find.text('Continue to checkout'));
      await _waitFor(tester, find.text('Secure checkout'));
      await _waitFor(
        tester,
        find.byWidgetPredicate(
          (w) =>
              w is FilledButton &&
              w.onPressed != null &&
              w.child is Text &&
              (w.child! as Text).data == 'Place Order',
        ),
      );
      expect(state.cart.quantity, 1);
      await _tapOn(tester, find.text('Place Order'));
      await _waitFor(tester, find.textContaining('Order placed ·'));
      final confirmed = CommerceScope.of(
        tester.element(find.text('Order confirmed')),
      ).confirmed!;
      expect(confirmed.status, 'pending');
      expect(confirmed.paymentStatus, 'unpaid');
      expect(confirmed.totalMinor, 85000);
      expect(state.cart.quantity, 0);
      final record = await services.firestore
          .doc('orders/${confirmed.id}')
          .get(const GetOptions(source: Source.server));
      expect(record.data()!['customerUid'], uid);
      await _tapOn(tester, find.text('View Order Details'));
      await _waitFor(tester, find.text('Order details'));
      await _waitFor(tester, find.text(confirmed.number));
      Navigator.of(tester.element(find.text('Order details'))).pop();
      await tester.pumpAndSettle();
      await _tapOn(tester, find.text('Continue browsing'));
      await _tapOn(tester, find.byKey(const ValueKey('nav-profile')));
      await _tapOn(tester, find.text('Order history'));
      await _waitFor(
        tester,
        find.text('${confirmed.number} · ${confirmed.tableLabel}'),
      );
      await expectLater(
        services.firestore
            .doc('orders/another-users-order')
            .get(const GetOptions(source: Source.server)),
        throwsA(isA<FirebaseException>()),
      );
      final waiterToken = await detachedLocalStaff(services, 'waiter');
      final kitchenToken = await detachedLocalStaff(services, 'kitchen');
      Future<void> change(String staffToken, String from, String to) =>
          staffCall(services, staffToken, 'transitionOrder', {
            'orderId': confirmed.id,
            'from': from,
            'to': to,
            'reason': '',
            'requestId': 'android-${DateTime.now().microsecondsSinceEpoch}-$to',
          });
      Navigator.of(tester.element(find.text('Order history').first))
          .pushNamed('/order', arguments: confirmed.id);
      await _waitFor(tester, find.text('Live order tracking'));
      final notifications = NotificationScope.of(
        tester.element(find.text('Live order tracking')),
      );
      Future<void> expectNotice(String event) async {
        for (
          var i = 0;
          i < 150 &&
              !(notifications.batch?.items.any(
                    (n) => n.event == event && n.orderId == confirmed.id,
                  ) ??
                  false);
          i++
        ) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(
          notifications.batch?.items.any(
            (n) => n.event == event && n.orderId == confirmed.id,
          ),
          true,
        );
        expect(notifications.batch!.offline, false);
      }

      await expectNotice('submitted');
      await change(waiterToken, 'pending', 'accepted');
      await _waitFor(tester, find.text('Accepted · current'));
      await expectNotice('accepted');
      await change(kitchenToken, 'accepted', 'preparing');
      await _waitFor(tester, find.text('Preparing · current'));
      await expectNotice('preparing');
      await change(kitchenToken, 'preparing', 'ready');
      await _waitFor(tester, find.text('Ready · current'));
      await expectNotice('ready');
      await change(waiterToken, 'ready', 'served');
      await _waitFor(tester, find.text('Served · current'));
      await expectNotice('served');
      await staffCall(services, token, 'confirmRestaurantPayment', {
        'orderId': confirmed.id,
        'method': 'cash',
        'note': '',
        'requestId': 'android-${DateTime.now().microsecondsSinceEpoch}-payment',
      });
      await expectNotice('payment_confirmed');
      await change(token, 'served', 'completed');
      await _waitFor(tester, find.text('Completed · current'));
      await expectNotice('completed');
      await _waitFor(tester, find.text('Status: completed · Payment: paid'));
      final completed =
          (await services.firestore
                  .doc('orders/${confirmed.id}')
                  .get(const GetOptions(source: Source.server)))
              .data()!;
      expect(completed['status'], 'completed');
      expect(completed['paymentStatus'], 'paid');
      expect(completed['customerUid'], uid);
      expect(completed['totalMinor'], 85000);
      await services.firestore.disableNetwork();
      await _waitFor(
        tester,
        find.textContaining('Offline · last received order'),
      );
      await services.firestore.enableNetwork();
      await _waitFor(
        tester,
        find.text('Live · authoritative restaurant updates'),
      );
      await _tapOn(
        tester,
        find.byWidgetPredicate(
          (w) =>
              w is IconButton &&
              (w.tooltip?.startsWith('Notifications') ?? false),
        ),
      );
      await _waitFor(tester, find.text('Your notification center'));
      final unreadBefore = notifications.unread;
      expect(unreadBefore, greaterThanOrEqualTo(7));
      await _waitFor(
        tester,
        find.textContaining('$unreadBefore unread in your latest'),
      );
      await _tapOn(tester, find.text('Mark as read').first);
      await _waitFor(
        tester,
        find.textContaining('${unreadBefore - 1} unread in your latest'),
      );
      await _tapOn(tester, find.text('Mark all as read'));
      await _waitFor(tester, find.textContaining('0 unread in your latest'));
      await endOwnDiningFixture();
      await tester.pumpWidget(const SizedBox.shrink());
      await services.auth.signOut();
    },
  );
  testWidgets(
    'Android browser invitation and native QR rendering, copy and PNG export',
    (tester) async {
      tester.testTextInput.register();
      addTearDown(tester.testTextInput.unregister);
      final services = await initializeFirebase();
      requireLocal(services);
      final file = File(
        '/data/user/0/com.smartrestaurant.smart_restaurant/files/qr_validation_fixture.json',
      );
      for (var attempt = 0; attempt < 100 && !await file.exists(); attempt++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      final fixture =
          jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      final tableId = fixture['tableId'] as String,
          label = fixture['label'] as String;
      expect(fixture['restaurantId'], 'smart-restaurant-sample');
      final auth = FirebaseAuthRepository(services.auth, services.firestore);
      final tables = FirebaseTableRepository(services.functions);
      const codec = TableQrCodec(
        TableQrCodec.configuredBase,
        development: true,
      );
      final original = await Clipboard.getData('text/plain');
      SmartRestaurantApp app(String route) => SmartRestaurantApp(
        initialize: () async {},
        initialRoute: route,
        createAuth: () =>
            FirebaseAuthRepository(services.auth, services.firestore),
        createMenu: () => FirestoreMenuRepository(services.firestore),
        createTables: () => tables,
        createStaff: () =>
            FirebaseStaffRepository(services.firestore, services.functions),
      );
      Future<void> connect(String link) async {
        await auth.signOut();
        await auth.signInGuest();
        await tester.pumpWidget(app('/customer'));
        await _waitFor(tester, find.text('Customer Home'));
        await _tapOn(tester, find.byKey(const ValueKey('nav-scan')));
        await tester.enterText(find.byType(TextField), link);
        await _tapOn(tester, find.text('Validate table link'));
        await _waitFor(tester, find.text('Active table session'));
        final session = await tables.validateSession();
        expect(session.session!.tableId, tableId);
        expect(session.session!.restaurantId, 'smart-restaurant-sample');
        expect(session.session!.uid, services.auth.currentUser!.uid);
        await _tapOn(tester, find.text('End Session'));
        await _waitFor(tester, find.text('Session: disconnected'));
        await deleteOwnEndedQrFixtureSession(services, tableId);
        await tester.pumpWidget(const SizedBox.shrink());
      }

      try {
        await connect(fixture['link'] as String);
        await createLocalAdmin(services);
        await tester.pumpWidget(app('/manage-tables'));
        await _waitFor(tester, find.text('Regenerate QR $label'));
        await _tapOn(tester, find.text('Regenerate QR $label'));
        await _tapOn(tester, find.text('Confirm'));
        await _waitFor(tester, find.text('Printable table invitation'));
        final rect = tester.getRect(find.byType(QrImageView));
        expect(rect.width > 0 && rect.width == rect.height, true);
        await _tapOn(tester, find.text('Copy invitation link'));
        await _waitFor(tester, find.textContaining('Invitation link copied'));
        final copied = await Clipboard.getData('text/plain');
        expect(copied?.text != null, true);
        expect(
          codec.parse(copied!.text!) != codec.parse(fixture['link'] as String),
          true,
        );
        await _tapOn(tester, find.text('Download PNG'));
        await _waitFor(
          tester,
          find.textContaining('PNG exported to Downloads.'),
        );
        await _tapOn(tester, find.text('Close'));
        await tester.pumpWidget(const SizedBox.shrink());
        await connect(copied.text!);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        await services.auth.signOut();
        await Clipboard.setData(ClipboardData(text: original?.text ?? ''));
        if (await file.exists()) await file.delete();
      }
    },
    skip: !const bool.fromEnvironment('TEST_BROWSER_QR'),
  );
}

Future<void> _waitFor(WidgetTester tester, Finder finder) async {
  for (var attempt = 0; attempt < 200 && finder.evaluate().isEmpty; attempt++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pumpAndSettle();
  expect(finder, findsOneWidget);
}

Future<void> _tapOn(WidgetTester tester, Finder finder) async {
  // A real Android IME/route transition can still cover a laid-out control.
  // Wait for the actual hit-test target rather than tapping a stale rectangle.
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  for (
    var frame = 0;
    frame < 100 &&
        (finder.hitTestable().evaluate().isEmpty ||
            tester
                .widgetList<ButtonStyleButton>(
                  find.ancestor(
                    of: finder,
                    matching: find.byWidgetPredicate(
                      (widget) => widget is ButtonStyleButton,
                    ),
                  ),
                )
                .any((button) => button.onPressed == null));
    frame++
  ) {
    await tester.pump(const Duration(milliseconds: 100));
    await tester.ensureVisible(finder);
  }
  expect(finder.hitTestable(), findsOneWidget);
  await tester.tap(finder.hitTestable());
  await tester.pump(const Duration(milliseconds: 400));
}

Future<String> _emailCode(String host, String email, String type) async {
  final client = HttpClient();
  try {
    final request = await client.getUrl(
      Uri.parse(
        'http://$host:9099/emulator/v1/projects/${FirebaseEnvironment.demoProjectId}/oobCodes',
      ),
    );
    final response = await request.close();
    final body = jsonDecode(
      await response.transform(utf8.decoder).join(),
    ) as Map<String, dynamic>;
    final codes = body['oobCodes'] as List<dynamic>;
    return codes.cast<Map<String, dynamic>>().lastWhere(
          (code) => code['email'] == email && code['requestType'] == type,
        )['oobCode']
        as String;
  } finally {
    client.close(force: true);
  }
}
