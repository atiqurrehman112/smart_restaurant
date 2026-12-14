import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_restaurant/app.dart';
import 'package:smart_restaurant/core/services/firebase_initializer.dart';
import 'package:smart_restaurant/features/auth/data/firebase_auth_repository.dart';
import 'package:smart_restaurant/features/catalog/data/firestore_menu_repository.dart';
import 'package:smart_restaurant/features/catalog/models/menu_models.dart';
import 'package:smart_restaurant/features/customer/customer_scope.dart';
import 'package:smart_restaurant/features/hospitality/hospitality_repository.dart';
import 'package:smart_restaurant/features/notifications/firebase_notification_repository.dart';
import 'package:smart_restaurant/features/orders/commerce_scope.dart';
import 'package:smart_restaurant/features/orders/firebase_order_repository.dart';
import 'package:smart_restaurant/features/tables/data/firebase_table_repository.dart';

import 'commerce_helpers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Android Phase 8 owned assistance, paid completion, private review and reward fulfilment',
    (tester) async {
      tester.testTextInput.register();
      addTearDown(tester.testTextInput.unregister);
      final services = await initializeFirebase();
      requireLocal(services);
      final file = File(
        '/data/user/0/com.smartrestaurant.smart_restaurant/files/hospitality_fixture.json',
      );
      for (var i = 0; i < 150 && !await file.exists(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      final fixture =
          jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      final rid = fixture['restaurantId'] as String,
          accounts = Map<String, dynamic>.from(fixture['accounts'] as Map);
      expect(RegExp(r'^qa-phase8-[0-9a-f-]{36}$').hasMatch(rid), true);
      expect(fixture['ready'], true);
      final customer = Map<String, dynamic>.from(accounts['customer'] as Map);
      await services.auth.signOut();
      await services.auth.signInWithEmailAndPassword(
        email: customer['email'] as String,
        password: customer['password'] as String,
      );
      expect(services.auth.currentUser!.uid, customer['uid']);
      expect(services.auth.currentUser!.emailVerified, true);
      final admin = await localFixtureToken(
        services,
        Map<String, dynamic>.from(accounts['admin'] as Map),
      );
      final waiter = await localFixtureToken(
        services,
        Map<String, dynamic>.from(accounts['waiter'] as Map),
      );
      final tables = FirebaseTableRepository(services.functions);
      try {
        await tester.pumpWidget(
          SmartRestaurantApp(
            initialize: () async {},
            initialRoute: '/customer',
            createAuth: () =>
                FirebaseAuthRepository(services.auth, services.firestore),
            createMenu: () =>
                FirestoreMenuRepository(services.firestore, restaurantId: rid),
            createOrders: () =>
                FirebaseOrderRepository(services.firestore, services.functions),
            createTables: () => tables,
            createNotifications: () =>
                FirebaseNotificationRepository(services.firestore),
            createHospitality: () => FirebaseHospitalityRepository(
              services.firestore,
              services.functions,
            ),
          ),
        );
        await wait(tester, find.text('Customer Home'));
        final state = CustomerScope.of(
          tester.element(find.text('Customer Home')),
        );
        expect(state.catalogue!.restaurant.id, rid);
        await tap(tester, find.byKey(const ValueKey('nav-scan')));
        await tester.enterText(
          find.byType(TextField),
          fixture['link'] as String,
        );
        await tap(tester, find.text('Validate table link'));
        await wait(tester, find.text('Active table session'));
        await tap(tester, find.text('Waiter assistance'));
        await wait(tester, find.text('How can we help?'));
        await tap(tester, find.text('Drinking water'));
        await tap(tester, find.text('Send assistance request'));
        await wait(tester, find.textContaining('Status: requested'));
        final requests = await services.firestore
            .collection('waiterRequests')
            .where('customerUid', isEqualTo: customer['uid'])
            .where(
              'sessionId',
              isEqualTo: (await tables.validateSession()).session!.sessionId,
            )
            .limit(10)
            .get(const GetOptions(source: Source.server));
        expect(requests.docs.length, 1);
        final requestId = requests.docs.single.id;
        await staffCall(services, waiter, 'updateWaiterRequest', {
          'id': requestId,
          'to': 'acknowledged',
        });
        await wait(tester, find.textContaining('Status: acknowledged'));
        await staffCall(services, waiter, 'updateWaiterRequest', {
          'id': requestId,
          'to': 'resolved',
        });
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tap(tester, find.byKey(const ValueKey('nav-menu')));
        await tap(tester, find.byTooltip('View Signature Smash Burger'));
        await tap(tester, find.text('Single · Included'));
        await tap(
          tester,
          find.text(
            'Add to cart · ${formatMoney(state.catalogue!.item('burger-smash')!.priceMinor)}',
          ),
        );
        await tap(tester, find.byKey(const ValueKey('nav-cart')));
        await tap(tester, find.text('Continue to checkout'));
        await wait(tester, find.text('Secure checkout'));
        await tap(tester, find.text('Place Order'));
        await wait(tester, find.textContaining('Order placed ·'));
        final order = CommerceScope.of(
          tester.element(find.text('Order confirmed')),
        ).confirmed!;
        for (final edge in [
          ['pending', 'accepted'],
          ['accepted', 'preparing'],
          ['preparing', 'ready'],
          ['ready', 'served'],
        ]) {
          await staffCall(services, admin, 'transitionOrder', {
            'orderId': order.id,
            'from': edge[0],
            'to': edge[1],
            'reason': '',
            'requestId': hospitalityKey(),
          });
        }
        await staffCall(services, admin, 'confirmRestaurantPayment', {
          'orderId': order.id,
          'method': 'cash',
          'note': '',
          'requestId': hospitalityKey(),
        });
        await staffCall(services, admin, 'transitionOrder', {
          'orderId': order.id,
          'from': 'served',
          'to': 'completed',
          'reason': '',
          'requestId': hospitalityKey(),
        });
        await tap(tester, find.text('View Order Details'));
        await wait(tester, find.text('Completed · current'));
        await tap(tester, find.text('Review this order'));
        await wait(tester, find.text('Your experience matters'));
        await tap(tester, find.byTooltip('Overall 4 stars'));
        await tester.enterText(
          find.byType(TextField).last,
          'Private QA feedback.',
        );
        await tap(tester, find.text('Submit private review'));
        await wait(tester, find.textContaining('Private feedback received.'));
        final review =
            (await services.firestore
                    .doc('reviews/${order.id}')
                    .get(const GetOptions(source: Source.server)))
                .data()!;
        expect(review['overall'], 4);
        expect(review['visibility'], 'private_management');
        await tap(tester, find.text('Close review confirmation'));
        await tester.pumpAndSettle();
        Navigator.of(tester.element(find.text('Order details')))
            .pushNamed('/rewards');
        await tester.pumpAndSettle();
        await wait(tester, find.text('6 earned stamps available'));
        await tap(tester, find.text('Redeem reward'));
        await wait(tester, find.text('Redeem complimentary reward?'));
        await tap(tester, find.text('Confirm'));
        await wait(tester, find.textContaining('Reward redemption confirmed.'));
        await wait(tester, find.text('1 earned stamps available'));
        final redeemed = await services.firestore
            .collection('rewardRedemptions')
            .where('customerUid', isEqualTo: customer['uid'])
            .where('restaurantId', isEqualTo: rid)
            .limit(10)
            .get(const GetOptions(source: Source.server));
        expect(redeemed.docs.length, 1);
        expect(redeemed.docs.single.data()['costStamps'], 5);
        await staffCall(services, waiter, 'fulfilLoyaltyReward', {
          'id': redeemed.docs.single.id,
        });
        await wait(tester, find.textContaining('· fulfilled'));
        final unchanged =
            (await services.firestore
                    .doc('orders/${order.id}')
                    .get(const GetOptions(source: Source.server)))
                .data()!;
        expect(unchanged['totalMinor'], order.totalMinor);
        expect(unchanged['paymentStatus'], 'paid');
        final balance =
            (await services.firestore
                    .doc('restaurants/$rid/loyaltyAccounts/${customer['uid']}')
                    .get(const GetOptions(source: Source.server)))
                .data()!;
        expect(balance['balance'], 1);
        expect(balance['totalEarned'], 6);
        expect(balance['totalSpent'], 5);
        expect(tester.takeException(), null);
      } finally {
        if (services.auth.currentUser?.uid == customer['uid']) {
          final dining = await tables.validateSession();
          if (dining.session != null) {
            await tables.end(dining.session!.sessionId);
          }
        }
        await tester.pumpWidget(const SizedBox.shrink());
        await services.auth.signOut();
        if (await file.exists()) await file.delete();
      }
    },
  );
}

Future<void> wait(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 250 && finder.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pumpAndSettle();
  expect(finder, findsOneWidget);
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  for (var i = 0; i < 150; i++) {
    final buttons = tester.widgetList<ButtonStyleButton>(
      find.ancestor(
        of: finder,
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      ),
    );
    if (finder.hitTestable().evaluate().isNotEmpty &&
        !buttons.any((b) => b.onPressed == null)) {
      break;
    }
    await tester.pump(const Duration(milliseconds: 100));
    await tester.ensureVisible(finder);
  }
  await tester.tap(finder.hitTestable());
  await tester.pump(const Duration(milliseconds: 400));
}
