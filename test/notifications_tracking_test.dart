import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_restaurant/features/auth/auth_controller.dart';
import 'package:smart_restaurant/features/auth/models/auth_account.dart';
import 'package:smart_restaurant/features/customer/customer_scope.dart';
import 'package:smart_restaurant/features/notifications/notification_controller.dart';
import 'package:smart_restaurant/features/notifications/notification_models.dart';
import 'package:smart_restaurant/features/notifications/notification_repository.dart';
import 'package:smart_restaurant/features/notifications/notification_transport.dart';
import 'package:smart_restaurant/features/orders/order_models.dart';

import 'helpers/fake_auth_repository.dart';
import 'helpers/fake_order_repository.dart';
import 'helpers/test_app.dart';
import 'management_test.dart' show FakeStaffRepository, staffAccount;

OrderNotification notice(String id, {String event = 'ready'}) =>
    OrderNotification(id, {
      'event': event,
      'orderId': 'order-one',
      'orderNumber': 'SR-000001',
      'restaurantId': 'smart-restaurant-sample',
      'restaurantName': 'Smart Restaurant Demo',
      'tableLabel': 'Table 01',
      'createdAt': 1000,
    });

class FakeNotifications implements NotificationRepository {
  NotificationBatch value = const NotificationBatch(items: []);
  int starts = 0, stops = 0, marks = 0;
  final changes = StreamController<NotificationBatch>.broadcast();
  void send(NotificationBatch next) {
    value = next;
    changes.add(next);
  }

  @override
  Stream<NotificationBatch> watch(AuthAccount account) {
    starts++;
    late StreamController<NotificationBatch> output;
    StreamSubscription<NotificationBatch>? sub;
    output = StreamController(
      onListen: () {
        output.add(value);
        sub = changes.stream.listen(output.add, onError: output.addError);
      },
      onCancel: () async {
        stops++;
        await sub?.cancel();
      },
    );
    return output.stream;
  }

  @override
  Future<void> markRead(AuthAccount account, String id) async {
    marks++;
    send(
      NotificationBatch(items: value.items, readIds: {...value.readIds, id}),
    );
  }

  @override
  Future<void> markAllRead(AuthAccount account) async {
    marks++;
    send(NotificationBatch(items: value.items, readThrough: DateTime.now()));
  }
}

class FakeTransport implements NotificationTransport {
  final sounds = <bool>[];
  @override
  bool get externalPushEnabled => false;
  @override
  Future<void> foreground({required bool sound}) async {
    sounds.add(sound);
  }
}

class LiveOrders extends FakeOrderRepository {
  RestaurantOrder current = orderFixture();
  List<RestaurantOrder> activeOrders = [];
  final updates = StreamController<RestaurantOrder>.broadcast();
  final activeUpdates = StreamController<List<RestaurantOrder>>.broadcast();
  final historyUpdates = StreamController<List<OrderStatusEvent>>.broadcast();
  List<OrderStatusEvent> timeline = [
    OrderStatusEvent({'status': 'pending', 'createdAt': 1000}),
  ];
  @override
  Stream<RestaurantOrder> watchOrder(String id) async* {
    yield current;
    yield* updates.stream;
  }

  @override
  Stream<List<RestaurantOrder>> active(String uid) async* {
    yield activeOrders;
    yield* activeUpdates.stream;
  }

  @override
  Stream<List<OrderStatusEvent>> events(String id) async* {
    yield timeline;
    yield* historyUpdates.stream;
  }

  void stage(String status, {bool offline = false}) {
    current = RestaurantOrder({
      ...current.data,
      'status': status,
    }, offline: offline);
    if (!offline) {
      timeline = [
        ...timeline,
        OrderStatusEvent({
          'status': status,
          'createdAt': 2000,
          'reason': ['rejected', 'cancelled'].contains(status)
              ? 'Ingredients unavailable'
              : '',
        }),
      ];
      historyUpdates.add(timeline);
    }
    updates.add(current);
  }

  Future<void> close() async {
    await updates.close();
    await activeUpdates.close();
    await historyUpdates.close();
  }
}

void main() {
  testWidgets(
    'cached order from a different UID is never rendered during offline tracking',
    (tester) async {
      final auth = FakeAuthRepository(
        account: const AuthAccount(uid: 'other', isAnonymous: true),
      );
      final orders = LiveOrders();
      orders.activeOrders = [orderFixture()];
      orders.current = RestaurantOrder(orderFixture().data, offline: true);
      await tester.pumpWidget(
        testApp(
          initialize: () async {},
          repository: auth,
          orders: orders,
          initialRoute: '/customer',
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Track Order SR-000001'));
      await tester.tap(find.text('Track Order SR-000001'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Waiting for an authorized server order. Reconnect to verify access.',
        ),
        findsOneWidget,
      );
      expect(find.text('Live order tracking'), findsNothing);
      expect(find.textContaining('Status: pending'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await auth.close();
      await orders.close();
    },
  );
  testWidgets(
    'background and replayed events stay silent; resumed fresh events can alert',
    (tester) async {
      final authRepo = FakeAuthRepository(
        account: const AuthAccount(uid: 'guest', isAnonymous: true),
      );
      final auth = AuthController(authRepo),
          repo = FakeNotifications(),
          transport = FakeTransport();
      final state = NotificationController(
        auth: auth,
        repository: repo,
        transport: transport,
      );
      await tester.pump();
      await tester.pump();
      state.preferences(playSound: true);
      state.didChangeAppLifecycleState(AppLifecycleState.paused);
      repo.send(NotificationBatch(items: [notice('background')]));
      await tester.pump();
      expect(state.alert, null);
      expect(transport.sounds, isEmpty);
      state.didChangeAppLifecycleState(AppLifecycleState.resumed);
      repo.send(repo.value);
      await tester.pump();
      expect(transport.sounds, isEmpty);
      repo.send(
        NotificationBatch(items: [notice('foreground'), ...repo.value.items]),
      );
      await tester.pump();
      expect(state.alert?.id, 'foreground');
      expect(transport.sounds, [true]);
      state.dispose();
      auth.dispose();
      await authRepo.close();
      await repo.changes.close();
    },
  );
  testWidgets(
    'same-UID verified guest linking and token refresh preserve notification ownership/listener',
    (tester) async {
      final authRepo = FakeAuthRepository(
        account: const AuthAccount(uid: 'guest', isAnonymous: true),
      );
      final auth = AuthController(authRepo), repo = FakeNotifications();
      repo.value = NotificationBatch(items: [notice('owned')]);
      final state = NotificationController(auth: auth, repository: repo);
      await tester.pump();
      await tester.pump();
      authRepo.emit(
        const AuthAccount(
          uid: 'guest',
          emailVerified: true,
          email: 'linked@example.test',
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(repo.starts, 1);
      expect(state.unread, 1);
      authRepo.emit(
        const AuthAccount(
          uid: 'guest',
          emailVerified: true,
          email: 'linked@example.test',
        ),
      );
      await tester.pump();
      expect(repo.starts, 1);
      state.dispose();
      auth.dispose();
      await authRepo.close();
      await repo.changes.close();
    },
  );
  testWidgets(
    'old events are silent; new trusted foreground events alert once and honor preferences',
    (tester) async {
      final authRepo = FakeAuthRepository(
        account: const AuthAccount(uid: 'guest', isAnonymous: true),
      );
      final auth = AuthController(authRepo),
          repo = FakeNotifications(),
          transport = FakeTransport();
      repo.value = NotificationBatch(items: [notice('old')]);
      final state = NotificationController(
        auth: auth,
        repository: repo,
        transport: transport,
      );
      await tester.pump();
      await tester.pump();
      expect(state.unread, 1);
      expect(state.alert, null);
      expect(transport.sounds, isEmpty);
      repo.send(NotificationBatch(items: [notice('new'), notice('old')]));
      await tester.pump();
      expect(state.alert?.id, 'new');
      expect(transport.sounds, [false]);
      state.dismiss();
      repo.send(repo.value);
      await tester.pump();
      expect(state.alert, null);
      expect(transport.sounds.length, 1);
      state.preferences(playSound: true, showBanners: false);
      repo.send(
        NotificationBatch(items: [notice('another'), ...repo.value.items]),
      );
      await tester.pump();
      expect(state.alert, null);
      expect(transport.sounds, [false, true]);
      expect(transport.externalPushEnabled, false);
      state.dispose();
      auth.dispose();
      await authRepo.close();
      await repo.changes.close();
    },
  );
  testWidgets(
    'individual and mark-all read states update count; offline mutations are blocked and reconnect is silent for old events',
    (tester) async {
      final authRepo = FakeAuthRepository(
        account: const AuthAccount(uid: 'guest', isAnonymous: true),
      );
      final auth = AuthController(authRepo), repo = FakeNotifications();
      repo.value = NotificationBatch(items: [notice('one'), notice('two')]);
      final state = NotificationController(auth: auth, repository: repo);
      await tester.pump();
      await tester.pump();
      expect(await state.mark(id: 'one'), true);
      await tester.pump();
      expect(state.unread, 1);
      expect(await state.mark(), true);
      await tester.pump();
      expect(state.unread, 0);
      repo.send(NotificationBatch(items: repo.value.items, offline: true));
      await tester.pump();
      expect(await state.mark(), false);
      expect(repo.marks, 2);
      repo.send(NotificationBatch(items: repo.value.items));
      await tester.pump();
      expect(state.alert, null);
      repo.changes.addError(StateError('offline'));
      await tester.pump();
      expect(state.batch, null);
      expect(state.error, isNotNull);
      state.retry();
      await tester.pump();
      expect(state.error, null);
      state.dispose();
      auth.dispose();
      await authRepo.close();
      await repo.changes.close();
    },
  );
  testWidgets(
    'logout and UID changes cancel listeners and clear all private alert/read/preference state',
    (tester) async {
      final authRepo = FakeAuthRepository(
        account: const AuthAccount(uid: 'guest', isAnonymous: true),
      );
      final auth = AuthController(authRepo), repo = FakeNotifications();
      final state = NotificationController(auth: auth, repository: repo);
      await tester.pump();
      await tester.pump();
      state.preferences(playSound: true);
      repo.send(NotificationBatch(items: [notice('private')]));
      await tester.pump();
      await auth.signOut();
      await tester.pump();
      expect(state.batch, null);
      expect(state.alert, null);
      expect(state.sound, false);
      expect(repo.stops, 1);
      repo.value = const NotificationBatch(items: []);
      authRepo.emit(const AuthAccount(uid: 'other', isAnonymous: true));
      await tester.pump();
      await tester.pump();
      expect(state.unread, 0);
      expect(repo.starts, 2);
      state.dispose();
      await tester.pump();
      expect(repo.stops, 2);
      auth.dispose();
      await authRepo.close();
      await repo.changes.close();
    },
  );
  testWidgets(
    'disabled staff membership clears notifications and closes its listener',
    (tester) async {
      final authRepo = FakeAuthRepository(account: staffAccount('waiter'));
      final auth = AuthController(authRepo),
          repo = FakeNotifications(),
          staff = FakeStaffRepository('waiter');
      final state = NotificationController(
        auth: auth,
        repository: repo,
        staff: staff,
      );
      await tester.pump();
      await tester.pump();
      await tester.pump();
      repo.send(NotificationBatch(items: [notice('private')]));
      await tester.pump();
      expect(state.unread, 1);
      staff.membershipChanges.add({'active': false});
      await tester.pump();
      expect(state.batch, null);
      expect(state.alert, null);
      expect(repo.stops, 1);
      state.dispose();
      auth.dispose();
      await authRepo.close();
      await staff.close();
      await repo.changes.close();
    },
  );
  for (final width in [320.0, 1440.0]) {
    testWidgets(
      'notification center read actions and authorized order navigation fit $width',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 850);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final auth = FakeAuthRepository(
          account: const AuthAccount(uid: 'guest', isAnonymous: true),
        );
        final repo = FakeNotifications()
          ..value = NotificationBatch(items: [notice('one')]);
        await tester.pumpWidget(
          testApp(
            initialize: () async {},
            repository: auth,
            notifications: repo,
            orders: FakeOrderRepository(),
            initialRoute: '/notifications',
          ),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('1 unread in your latest'), findsOneWidget);
        await tester.ensureVisible(find.text('Mark as read'));
        await tester.tap(find.text('Mark as read'));
        await tester.pumpAndSettle();
        expect(find.textContaining('0 unread in your latest'), findsOneWidget);
        await tester.ensureVisible(find.text('Open SR-000001'));
        await tester.tap(find.text('Open SR-000001'));
        await tester.pumpAndSettle();
        expect(find.text('Live order tracking'), findsOneWidget);
        expect(tester.takeException(), null);
        await tester.pumpWidget(const SizedBox.shrink());
        await auth.close();
        await repo.changes.close();
      },
    );
    testWidgets(
      'multiple active orders track live lifecycle without losing cart at $width',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 850);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final auth = FakeAuthRepository(
              account: const AuthAccount(uid: 'guest', isAnonymous: true),
            ),
            orders = LiveOrders();
        orders.activeOrders = [
          orderFixture(),
          RestaurantOrder({
            ...orderFixture().data,
            'id': 'order-two',
            'orderNumber': 'SR-000002',
          }),
        ];
        await tester.pumpWidget(
          testApp(
            initialize: () async {},
            repository: auth,
            orders: orders,
            initialRoute: '/customer',
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Track Order SR-000001'), findsOneWidget);
        expect(find.text('Track Order SR-000002'), findsOneWidget);
        final customer = CustomerScope.of(
          tester.element(find.text('Customer Home')),
        );
        customer.cart.save(
          itemId: 'burger-smash',
          quantity: 1,
          sizeId: 'single',
        );
        await tester.ensureVisible(find.text('Track Order SR-000001'));
        await tester.tap(find.text('Track Order SR-000001'));
        await tester.pumpAndSettle();
        for (final status in [
          'accepted',
          'preparing',
          'ready',
          'served',
          'completed',
        ]) {
          orders.stage(status);
          await tester.pumpAndSettle();
          expect(
            find.text(
              '${status[0].toUpperCase()}${status.substring(1)} · current',
            ),
            findsOneWidget,
          );
        }
        orders.stage('completed', offline: true);
        await tester.pumpAndSettle();
        expect(find.textContaining('Offline · last received'), findsOneWidget);
        expect(customer.cart.quantity, 1);
        expect(tester.takeException(), null);
        await tester.ensureVisible(find.text('Continue browsing'));
        await tester.tap(find.text('Continue browsing'));
        await tester.pumpAndSettle();
        expect(find.text('The menu'), findsOneWidget);
        expect(customer.cart.quantity, 1);
        await tester.pumpWidget(const SizedBox.shrink());
        await auth.close();
        await orders.close();
      },
    );
  }
  for (final terminal in ['rejected', 'cancelled']) {
    testWidgets(
      'tracking shows actual $terminal reason and timestamps without fictional later progress',
      (tester) async {
        final auth = FakeAuthRepository(
              account: const AuthAccount(uid: 'guest', isAnonymous: true),
            ),
            orders = LiveOrders();
        orders.activeOrders = [orderFixture()];
        await tester.pumpWidget(
          testApp(
            initialize: () async {},
            repository: auth,
            orders: orders,
            initialRoute: '/customer',
          ),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Track Order SR-000001'));
        await tester.tap(find.text('Track Order SR-000001'));
        await tester.pumpAndSettle();
        orders.stage(terminal);
        await tester.pumpAndSettle();
        expect(find.text('Reason: Ingredients unavailable'), findsOneWidget);
        expect(find.text('Ready'), findsNothing);
        expect(find.textContaining('1970-01-01'), findsWidgets);
        await tester.pumpWidget(const SizedBox.shrink());
        await auth.close();
        await orders.close();
      },
    );
  }
}
