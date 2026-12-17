import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_restaurant/features/auth/models/auth_account.dart';
import 'package:smart_restaurant/features/management/staff_repository.dart';
import 'package:smart_restaurant/features/management/analytics.dart';
import 'package:smart_restaurant/features/management/order_actions.dart';
import 'package:smart_restaurant/features/tables/models/table_models.dart';

import 'helpers/fake_auth_repository.dart';
import 'helpers/fake_order_repository.dart';
import 'helpers/fake_table_repository.dart';
import 'helpers/test_app.dart';

class FakeStaffRepository implements StaffRepository {
  @override
  bool get developmentInvitations => true;
  FakeStaffRepository(this.role);
  final String role;
  final membershipChanges = StreamController<Record?>.broadcast();
  final orderChanges = StreamController<List<Record>>.broadcast();
  final calls = <String>[];
  List<Record> records = [];
  @override
  Stream<Record?> membership(String uid) async* {
    yield {
      'uid': uid,
      'restaurantId': 'smart-restaurant-sample',
      'role': role,
      'active': true,
      'version': 1,
    };
    yield* membershipChanges.stream;
  }

  @override
  Future<Record> context() async => {
    'name': 'Smart Restaurant Demo',
    'restaurantId': 'smart-restaurant-sample',
    'today': '2026-12-13',
    'timeZone': 'Asia/Karachi',
    'currency': 'PKR',
  };
  @override
  Stream<List<Record>> orders(String restaurantId, String role) async* {
    yield records;
    yield* orderChanges.stream;
  }

  @override
  Stream<List<Record>> history(String orderId) => Stream.value([
    {'status': 'pending', 'actorType': 'customer', 'createdAt': 1},
  ]);
  @override
  Stream<List<Record>> daily(String restaurantId, String start, String end) =>
      Stream.value([]);
  @override
  Stream<List<Record>> staff(String restaurantId) => Stream.value([
    {
      'uid': 'staff',
      'displayName': 'Protected manager',
      'email': 'manager@example.test',
      'restaurantId': restaurantId,
      'role': 'admin',
      'active': true,
      'protected': true,
    },
    {
      'uid': 'other',
      'displayName': 'Dining team',
      'email': 'team@example.test',
      'restaurantId': restaurantId,
      'role': 'waiter',
      'active': true,
      'protected': false,
    },
  ]);
  @override
  Future<void> call(String operation, Record data) async {
    calls.add(operation);
    if (operation == 'transitionOrder') {
      records = [
        for (final order in records)
          {...order, if (order['id'] == data['orderId']) 'status': data['to']},
      ];
      orderChanges.add(records);
    }
  }

  Future<void> close() async {
    await membershipChanges.close();
    await orderChanges.close();
  }
}

AuthAccount staffAccount(String role) => AuthAccount(
  uid: 'staff',
  emailVerified: true,
  claims: {
    'role': role,
    'restaurantId': 'smart-restaurant-sample',
    'staffVersion': 1,
    'email_verified': true,
  },
);
Record workOrder({String status = 'pending', String payment = 'unpaid'}) => {
  ...orderFixture().data,
  'status': status,
  'paymentStatus': payment,
  'preparationMinutes': 20,
};

class _OccupancyRepo extends FakeTableRepository {
  int orders = 1, diners = 0;
  @override
  Future<TableOverview> overview() async => TableOverview(
    restaurant: (await super.overview()).restaurant,
    tables: [
      RestaurantTable(
        id: 'one',
        restaurantId: 'smart-restaurant-sample',
        label: 'Table 01',
        capacity: 4,
        active: true,
        activeSessions: diners,
        openOrders: orders,
      ),
    ],
    sessions: const [],
  );
}

void main() {
  testWidgets(
    'admin occupancy refresh holds the table for orders or diners and releases only after both clear',
    (tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1440, 1200);
      addTearDown(tester.view.reset);
      final auth = FakeAuthRepository(account: staffAccount('admin'));
      final repo = FakeStaffRepository('admin');
      final tables = _OccupancyRepo();
      addTearDown(auth.close);
      addTearDown(repo.close);
      await tester.pumpWidget(
        testApp(
          initialize: () async {},
          repository: auth,
          staff: repo,
          tables: tables,
        ),
      );
      await tester.pumpAndSettle();
      void check(String label, String count) {
        final metric = find
            .ancestor(of: find.text(label), matching: find.byType(Card))
            .first;
        expect(
          find.descendant(of: metric, matching: find.text(count)),
          findsOneWidget,
        );
      }

      check('Occupied tables', '1');
      check('Available tables', '0');
      tables.orders = 0;
      tables.diners = 1;
      await tester.pump(const Duration(minutes: 1));
      await tester.pumpAndSettle();
      check('Occupied tables', '1');
      check('Available tables', '0');
      tables.diners = 0;
      await tester.pump(const Duration(minutes: 1));
      await tester.pumpAndSettle();
      check('Occupied tables', '0');
      check('Available tables', '1');
    },
  );
  test(
    'operational controls follow roles and terminal/payment prerequisites',
    () {
      expect(allowedActions('waiter', workOrder()), ['accepted']);
      expect(allowedActions('kitchen', workOrder()), isEmpty);
      expect(allowedActions('kitchen', workOrder(status: 'accepted')), [
        'preparing',
      ]);
      expect(allowedActions('waiter', workOrder(status: 'ready')), ['served']);
      expect(allowedActions('admin', workOrder(status: 'served')), isEmpty);
      expect(
        allowedActions('admin', workOrder(status: 'served', payment: 'paid')),
        ['completed'],
      );
      for (final s in ['completed', 'cancelled', 'rejected']) {
        expect(allowedActions('admin', workOrder(status: s)), isEmpty);
      }
    },
  );
  test('analytics distinguish submissions, paid sales and sufficient real preparation samples', () {
    final summary = OperationsSummary([
      {
        'orderCount': 4,
        'confirmedSalesMinor': 85001,
        'paidCount': 1,
        'statusCounts': {
          'pending': 1,
          'accepted': 1,
          'completed': 1,
          'rejected': 1,
        },
        'preparationMillis': 600000,
        'preparationCount': 1,
        'popular': {
          'burger': {'name': 'Burger', 'quantity': 2},
        },
      },
      {
        'orderCount': 2,
        'confirmedSalesMinor': 125000,
        'paidCount': 1,
        'statusCounts': {'preparing': 1, 'cancelled': 1},
        'preparationMillis': 1200000,
        'preparationCount': 1,
        'popular': {
          'burger': {'name': 'Burger', 'quantity': 1},
        },
      },
    ]);
    expect(summary.orders, 6);
    expect(summary.sales, 210001);
    expect(summary.paid, 2);
    expect(summary.active, 2);
    expect(summary.popular['burger'], 3);
    expect(summary.averagePreparationMinutes, 15);
    expect(
      OperationsSummary([
        {
          'orderCount': 0,
          'confirmedSalesMinor': 0,
          'paidCount': 0,
          'statusCounts': {},
          'preparationMillis': 60000,
          'preparationCount': 1,
          'popular': {},
        },
      ]).averagePreparationMinutes,
      null,
    );
  });
  for (final width in [360.0, 1440.0]) {
    for (final role in ['admin', 'waiter', 'kitchen']) {
      testWidgets(
        '$role dashboard and operational controls fit ${width.toInt()}px',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width, 1000);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);
          final auth = FakeAuthRepository(account: staffAccount(role));
          addTearDown(auth.close);
          final repo = FakeStaffRepository(role)
            ..records = [
              workOrder(status: role == 'kitchen' ? 'accepted' : 'pending'),
            ];
          addTearDown(repo.close);
          await tester.pumpWidget(
            testApp(
              initialize: () async {},
              repository: auth,
              staff: repo,
              tables: FakeTableRepository(),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('${staffRoleName(role)} Dashboard'), findsOneWidget);
          if (role == 'admin') {
            expect(find.text("Today's orders"), findsOneWidget);
            if (width >= 1050) {
              await tester.tap(find.byTooltip('Collapse navigation'));
              await tester.pumpAndSettle();
              expect(tester.takeException(), null);
              await tester.tap(find.byTooltip('Expand navigation'));
              await tester.pumpAndSettle();
            }
            if (width < 1050) {
              await tester.tap(find.byTooltip('Open navigation menu'));
              await tester.pumpAndSettle();
            }
            await tester.tap(find.text('Orders').first);
            await tester.pumpAndSettle();
          }
          expect(
            find.text(role == 'kitchen' ? 'Start Preparing' : 'Accept Order'),
            findsOneWidget,
          );
          if (role != 'admin') {
            expect(find.text('Confirm payment'), findsNothing);
            expect(find.text('Staff Management'), findsNothing);
          }
          if (role == 'admin') {
            if (width < 1050) {
              await tester.tap(find.byTooltip('Open navigation menu'));
              await tester.pumpAndSettle();
            }
            await tester.tap(find.text('Staff Management').first);
            await tester.pumpAndSettle();
            await tester.ensureVisible(find.text('Assign verified account'));
            await tester.tap(find.text('Assign verified account'));
            await tester.pumpAndSettle();
            expect(find.text('Firebase UID'), findsOneWidget);
            await tester.ensureVisible(find.text('Confirm assignment'));
            await tester.tap(find.text('Confirm assignment'));
            await tester.pumpAndSettle();
            expect(find.text('Enter a valid UID.'), findsOneWidget);
            await tester.enterText(
              find.byType(TextFormField).first,
              'employee01',
            );
            await tester.enterText(
              find.byType(TextFormField).last,
              'staff@example.test',
            );
            await tester.ensureVisible(find.text('Confirm assignment'));
            await tester.tap(find.text('Confirm assignment'));
            await tester.pumpAndSettle();
            expect(repo.calls, contains('inviteRestaurantStaff'));
            await tester.ensureVisible(find.text('Create development staff'));
            await tester.tap(find.text('Create development staff'));
            await tester.pumpAndSettle();
            expect(find.text('Create emulator staff'), findsOneWidget);
            await tester.ensureVisible(find.text('Create staff account'));
            await tester.tap(find.text('Create staff account'));
            await tester.pumpAndSettle();
            expect(find.text('Enter a valid email.'), findsOneWidget);
          }
          expect(tester.takeException(), null);
          await tester.pumpWidget(const SizedBox.shrink());
        },
      );
    }
  }
  testWidgets(
    'disabling live membership hides private operational data immediately',
    (tester) async {
      final auth = FakeAuthRepository(account: staffAccount('waiter'));
      addTearDown(auth.close);
      final repo = FakeStaffRepository('waiter')..records = [workOrder()];
      addTearDown(repo.close);
      await tester.pumpWidget(
        testApp(initialize: () async {}, repository: auth, staff: repo),
      );
      await tester.pumpAndSettle();
      expect(find.text('Accept Order'), findsOneWidget);
      repo.membershipChanges.add({
        'uid': 'staff',
        'restaurantId': 'smart-restaurant-sample',
        'role': 'waiter',
        'active': false,
        'version': 2,
      });
      await tester.pumpAndSettle();
      expect(find.text('Staff membership unavailable'), findsOneWidget);
      expect(find.text('Accept Order'), findsNothing);
      await tester.tap(find.text('Log out'));
      await tester.pumpAndSettle();
      expect(find.text('Scan. Order. Enjoy.'), findsOneWidget);
    },
  );
  testWidgets('stale claims cannot enter a live staff dashboard', (
    tester,
  ) async {
    final auth = FakeAuthRepository(
      account: AuthAccount(
        uid: 'staff',
        emailVerified: true,
        claims: {
          'role': 'waiter',
          'restaurantId': 'smart-restaurant-sample',
          'staffVersion': 0,
          'email_verified': true,
        },
      ),
    );
    addTearDown(auth.close);
    final repo = FakeStaffRepository('waiter');
    addTearDown(repo.close);
    await tester.pumpWidget(
      testApp(initialize: () async {}, repository: auth, staff: repo),
    );
    await tester.pumpAndSettle();
    expect(find.text('Staff membership unavailable'), findsOneWidget);
    expect(find.text('Waiter Dashboard'), findsNothing);
  });
  testWidgets(
    'rejection requires a reason and invokes only the trusted processing boundary',
    (tester) async {
      final auth = FakeAuthRepository(account: staffAccount('admin'));
      addTearDown(auth.close);
      final repo = FakeStaffRepository('admin')..records = [workOrder()];
      addTearDown(repo.close);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1440, 1000);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        testApp(initialize: () async {}, repository: auth, staff: repo),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Orders').first);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Reject Order'));
      await tester.tap(find.text('Reject Order'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm action'));
      await tester.pumpAndSettle();
      expect(repo.calls, isEmpty);
      expect(
        find.text('Give a reason of at least three characters.'),
        findsOneWidget,
      );
      await tester.enterText(
        find.byType(TextField).last,
        'Ingredients unavailable',
      );
      await tester.tap(find.text('Confirm action'));
      await tester.pumpAndSettle();
      expect(repo.calls, ['transitionOrder']);
      expect(find.text('Reject Order'), findsNothing);
      expect(find.text('rejected'), findsWidgets);
    },
  );
  testWidgets(
    'open processing dialogs hide data and actions after membership revocation',
    (tester) async {
      final auth = FakeAuthRepository(account: staffAccount('waiter'));
      addTearDown(auth.close);
      final repo = FakeStaffRepository('waiter')..records = [workOrder()];
      addTearDown(repo.close);
      await tester.pumpWidget(
        testApp(initialize: () async {}, repository: auth, staff: repo),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Accept Order'));
      await tester.tap(find.text('Accept Order'));
      await tester.pumpAndSettle();
      expect(find.text('Confirm action'), findsOneWidget);
      repo.membershipChanges.add({
        'uid': 'staff',
        'restaurantId': 'smart-restaurant-sample',
        'role': 'waiter',
        'active': false,
        'version': 2,
      });
      await tester.pumpAndSettle();
      expect(find.text('Confirm action'), findsNothing);
      expect(find.text('Staff membership unavailable'), findsWidgets);
      expect(repo.calls, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets('waiters cannot navigate directly to administration modules', (
    tester,
  ) async {
    final auth = FakeAuthRepository(account: staffAccount('waiter'));
    addTearDown(auth.close);
    final repo = FakeStaffRepository('waiter');
    addTearDown(repo.close);
    await tester.pumpWidget(
      testApp(
        initialize: () async {},
        repository: auth,
        staff: repo,
        initialRoute: '/manage-menu',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Access unavailable.'), findsOneWidget);
    expect(find.text('Add dish'), findsNothing);
  });
}
