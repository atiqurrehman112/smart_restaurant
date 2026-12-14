import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_restaurant/features/auth/models/auth_account.dart';
import 'package:smart_restaurant/features/hospitality/hospitality_repository.dart';
import 'package:smart_restaurant/features/hospitality/hospitality_models.dart';
import 'package:smart_restaurant/features/notifications/notification_models.dart';
import 'package:smart_restaurant/features/tables/models/table_models.dart';

import 'helpers/fake_auth_repository.dart';
import 'helpers/fake_order_repository.dart';
import 'helpers/fake_table_repository.dart';
import 'helpers/test_app.dart';
import 'management_test.dart' show staffAccount, FakeStaffRepository;

const rid = 'smart-restaurant-sample';

class FakeHospitality implements HospitalityRepository {
  final calls = <Map<String, dynamic>>[];
  final changed = StreamController<void>.broadcast();
  final documents = <String, HospitalityRecord>{
    'restaurants/$rid/loyaltySettings/current': {
      'enabled': true,
      'requiredStamps': 5,
      'version': 1,
      'minimumTotalMinor': 0,
      'rewardName': 'A drink on us',
      'description': 'One complimentary drink.',
      'menuItemId': 'drink-mint',
    },
    'restaurants/$rid/loyaltyAccounts/guest': {
      'balance': 5,
      'totalEarned': 5,
      'totalSpent': 0,
    },
  };
  final lists = <String, List<HospitalityRecord>>{};
  Object? nextError;
  Completer<HospitalityRecord>? pending;
  @override
  Stream<HospitalityRecord> document(String path) async* {
    yield documents[path] ?? {};
    yield* changed.stream.map((_) => (documents[path] ?? {}));
  }

  @override
  Stream<List<HospitalityRecord>> records(
    String collection,
    Map<String, dynamic> filters, {
    int limit = 50,
  }) async* {
    List<HospitalityRecord> values() => (lists[collection] ?? [])
        .where((r) => filters.entries.every((e) => r[e.key] == e.value))
        .take(limit)
        .toList();
    yield values();
    yield* changed.stream.map((_) => values());
  }

  @override
  Future<HospitalityRecord> call(String name, HospitalityRecord data) async {
    calls.add({'name': name, 'data': Map<String, dynamic>.from(data)});
    if (nextError != null) {
      final error = nextError!;
      nextError = null;
      throw error;
    }
    if (pending != null) return pending!.future;
    if (name == 'redeemLoyaltyReward') {
      documents['restaurants/$rid/loyaltyAccounts/guest'] = {
        'balance': 0,
        'totalEarned': 5,
        'totalSpent': 5,
      };
      changed.add(null);
      return {'redemptionId': 'reward-one'};
    }
    return {'requestId': 'request-one', 'reviewId': 'order-one'};
  }
}

FakeTableRepository activeTables() =>
    FakeTableRepository()
      ..result = TableSessionResult(
        status: TableSessionStatus.active,
        serverNow: 1000,
        session: DiningSession(
          sessionId: 'dining',
          uid: 'guest',
          restaurantId: rid,
          restaurantName: 'Smart Restaurant Demo',
          tableId: 'table-01',
          tableLabel: 'Table 01',
          expiresAt: DateTime(2030),
        ),
      );
Future<FakeAuthRepository> launch(
  WidgetTester tester,
  FakeHospitality repository, {
  String route = '/customer',
  bool guest = true,
  AuthAccount? account,
  FakeTableRepository? tables,
  FakeStaffRepository? staff,
}) async {
  final auth = FakeAuthRepository(
    account:
        account ??
        AuthAccount(uid: 'guest', isAnonymous: guest, emailVerified: !guest),
  );
  addTearDown(auth.close);
  addTearDown(repository.changed.close);
  if (staff != null) addTearDown(staff.close);
  await tester.pumpWidget(
    testApp(
      initialize: () async {},
      repository: auth,
      hospitality: repository,
      tables: tables ?? activeTables(),
      orders: FakeOrderRepository(),
      staff: staff,
      initialRoute: route,
    ),
  );
  await tester.pumpAndSettle();
  return auth;
}

Future<void> click(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  test('notification links identify rewards and assistance separately from their order reference', () {
    for (final entry in {
      'order': 'Open SR-000001',
      'loyalty': 'View rewards',
      'redemption': 'View rewards',
      'assistance': 'View assistance',
    }.entries) {
      final notice = OrderNotification('event-one', {
        'event': 'stamp_earned',
        'orderId': 'order-one',
        'orderNumber': 'SR-000001',
        'restaurantId': rid,
        'restaurantName': 'Smart Restaurant Demo',
        'tableLabel': 'Table 01',
        'targetType': entry.key,
        'targetId': 'event-target',
        'createdAt': Timestamp.fromMillisecondsSinceEpoch(1000),
      });
      expect(notice.navigationLabel, entry.value);
    }
  });
  test('server balance/policy models retain integer stamps and do not invent earnings', () {
    final empty = LoyaltyBalance({}), policy = RewardPolicy({});
    expect(empty.balance, 0);
    expect(empty.totalEarned, 0);
    expect(policy.enabled, false);
    expect(
      RewardPolicy({'requiredStamps': 5})
          .availableRewards(LoyaltyBalance({'balance': 11})),
      2,
    );
  });
  testWidgets(
    'assistance requires a verified table; inactive session cannot send',
    (tester) async {
      final repo = FakeHospitality();
      await launch(
        tester,
        repo,
        route: '/assistance',
        tables: FakeTableRepository(),
      );
      expect(
        find.textContaining('active verified table session'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Send assistance request'),
            )
            .onPressed,
        null,
      );
      expect(repo.calls, isEmpty);
    },
  );
  testWidgets(
    'assistance freezes an ambiguous request and retries its original key/payload',
    (tester) async {
      final repo = FakeHospitality()
        ..nextError = const HospitalityFailure(
          'Network unavailable. Retry same request.',
        );
      await launch(tester, repo, route: '/assistance');
      await click(tester, find.text('Other assistance'));
      await tester.enterText(
        find.widgetWithText(TextField, 'Assistance message (optional)'),
        'Please bring a chair.',
      );
      await click(tester, find.text('Send assistance request'));
      expect(repo.calls.length, 1);
      await click(tester, find.text('Retry same assistance request'));
      expect(repo.calls.length, 2);
      expect(repo.calls.first['data'], repo.calls.last['data']);
      expect(
        (repo.calls.first['data'] as Map)['message'],
        'Please bring a chair.',
      );
    },
  );
  testWidgets(
    'in-flight assistance request ignores repeated taps and cannot report success early',
    (tester) async {
      final repo = FakeHospitality()..pending = Completer<HospitalityRecord>();
      await launch(tester, repo, route: '/assistance');
      await tester.tap(find.text('Send assistance request'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(repo.calls.length, 1);
      expect(find.textContaining('Request confirmed.'), findsNothing);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(
                FilledButton,
                'Retry same assistance request',
              ),
            )
            .onPressed,
        null,
      );
      repo.pending!.complete({'requestId': 'request-one'});
      await tester.pumpAndSettle();
      expect(repo.calls.length, 1);
    },
  );
  testWidgets(
    'guest review entry preserves upgrade and cannot submit a rating',
    (tester) async {
      final repo = FakeHospitality();
      await launch(tester, repo, route: '/review');
      expect(find.text('Upgrade guest account'), findsOneWidget);
      expect(find.text('Submit private review'), findsNothing);
      await click(tester, find.text('Upgrade guest account'));
      expect(find.text('Make it your own.'), findsOneWidget);
      expect(repo.calls, isEmpty);
    },
  );
  testWidgets(
    'registered review validates rating, sends private optional feedback and confirms only backend success',
    (tester) async {
      final repo = FakeHospitality();
      await launch(tester, repo, guest: false);
      Navigator.of(tester.element(find.text('Customer Home')))
          .pushNamed('/review', arguments: 'order-one');
      await tester.pumpAndSettle();
      await click(tester, find.text('Submit private review'));
      expect(repo.calls, isEmpty);
      await click(tester, find.byTooltip('Overall 4 stars'));
      await tester.enterText(find.byType(TextField).last, 'Private feedback');
      await click(tester, find.text('Submit private review'));
      expect(repo.calls.single['name'], 'submitCustomerReview');
      expect((repo.calls.single['data'] as Map)['overall'], 4);
      expect(find.textContaining('Private feedback received.'), findsOneWidget);
    },
  );
  testWidgets(
    'offline rewards hide an unverified balance, retry live data and dispose listeners',
    (tester) async {
      final repo = FakeHospitality();
      await launch(tester, repo, route: '/rewards');
      expect(find.text('5 earned stamps available'), findsOneWidget);
      expect(repo.changed.hasListener, true);
      repo.changed.addError(StateError('offline'));
      await tester.pumpAndSettle();
      expect(find.text('5 earned stamps available'), findsNothing);
      expect(find.text('Live data unavailable or offline.'), findsOneWidget);
      await click(tester, find.text('Retry data'));
      expect(find.text('5 earned stamps available'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(repo.changed.hasListener, false);
    },
  );
  testWidgets(
    'guest stamps are real displayed balances but redemption is locked behind linking',
    (tester) async {
      final repo = FakeHospitality();
      await launch(tester, repo, route: '/rewards');
      expect(find.text('5 earned stamps available'), findsOneWidget);
      expect(find.text('Redeem reward'), findsNothing);
      expect(find.text('Upgrade guest account'), findsOneWidget);
      expect(repo.calls, isEmpty);
    },
  );
  testWidgets(
    'redemption needs explicit confirmation and repeated Confirm taps consume one request',
    (tester) async {
      final repo = FakeHospitality();
      await launch(tester, repo, route: '/rewards', guest: false);
      await click(tester, find.text('Redeem reward'));
      expect(repo.calls, isEmpty);
      final confirm = tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Confirm'))
          .onPressed!;
      confirm();
      confirm();
      await tester.pumpAndSettle();
      expect(repo.calls.length, 1);
      expect(repo.calls.single['name'], 'redeemLoyaltyReward');
      expect(find.text('0 earned stamps available'), findsOneWidget);
      expect(
        find.textContaining('Reward redemption confirmed.'),
        findsOneWidget,
      );
    },
  );
  testWidgets(
    'an ambiguous redemption retries the original payload without claiming success',
    (tester) async {
      final repo = FakeHospitality()
        ..nextError = const HospitalityFailure(
          'Confirmation unavailable. Retry the same request.',
        );
      await launch(tester, repo, route: '/rewards', guest: false);
      await click(tester, find.text('Redeem reward'));
      await click(tester, find.text('Confirm'));
      expect(repo.calls.length, 1);
      expect(find.textContaining('Reward redemption confirmed.'), findsNothing);
      await click(tester, find.text('Retry same redemption'));
      expect(repo.calls.length, 2);
      expect(repo.calls.first['data'], repo.calls.last['data']);
      expect(find.text('0 earned stamps available'), findsOneWidget);
      expect(
        find.textContaining('Reward redemption confirmed.'),
        findsOneWidget,
      );
    },
  );
  testWidgets('UID change disposes private assistance form and pending retry', (
    tester,
  ) async {
    final repo = FakeHospitality()
      ..nextError = const HospitalityFailure('Retry same request.');
    final auth = await launch(tester, repo, route: '/assistance');
    await click(tester, find.text('Other assistance'));
    await tester.enterText(
      find.widgetWithText(TextField, 'Assistance message (optional)'),
      'Private seating note',
    );
    await click(tester, find.text('Send assistance request'));
    expect(find.text('Retry same assistance request'), findsOneWidget);
    auth.emit(const AuthAccount(uid: 'another-customer', isAnonymous: true));
    await tester.pumpAndSettle();
    expect(find.text('Private seating note'), findsNothing);
    expect(find.text('Retry same assistance request'), findsNothing);
    auth.emit(null);
    await tester.pumpAndSettle();
    expect(find.text('Welcome back.'), findsOneWidget);
    expect(repo.calls.length, 1);
  });
  testWidgets(
    'insufficient stamps and missing dining session never send a redemption',
    (tester) async {
      final repo = FakeHospitality();
      await launch(
        tester,
        repo,
        route: '/rewards',
        guest: false,
        tables: FakeTableRepository(),
      );
      await click(tester, find.text('Redeem reward'));
      await click(tester, find.text('Confirm'));
      expect(repo.calls, isEmpty);
      expect(
        find.textContaining('Reconnect a valid table session'),
        findsOneWidget,
      );
    },
  );
  testWidgets('kitchen cannot enter assistance or loyalty administration', (
    tester,
  ) async {
    final repo = FakeHospitality();
    await launch(
      tester,
      repo,
      route: '/staff-assistance',
      account: staffAccount('kitchen'),
    );
    expect(
      find.textContaining('Authorized waiter or administrator'),
      findsOneWidget,
    );
    expect(repo.calls, isEmpty);
    Navigator.of(
      tester.element(find.textContaining('Authorized waiter or administrator')),
    ).pushNamed('/staff-loyalty');
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Authorized waiter or administrator'),
      findsOneWidget,
    );
  });
  for (final width in [320.0, 1440.0]) {
    testWidgets('admin reviews, assistance and loyalty management fit $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = FakeHospitality();
      repo.documents['restaurantReviewStats/$rid'] = {
        'count': 2,
        'sum': 9,
        'distribution': {'4': 1, '5': 1},
        'dimensions': {},
      };
      repo.lists['restaurants/$rid/menuItems'] = [
        {
          'id': 'drink-mint',
          'archived': false,
          'available': true,
          'name': 'Mint Lemonade',
          'options': [],
        },
      ];
      await launch(
        tester,
        repo,
        account: staffAccount('admin'),
        route: '/staff-loyalty',
        staff: FakeStaffRepository('admin'),
      );
      expect(find.text('Save loyalty policy'), findsOneWidget);
      expect(tester.takeException(), null);
      Navigator.of(tester.element(find.text('Save loyalty policy')))
          .pushNamed('/admin');
      await tester.pumpAndSettle();
      if (width < 1050) {
        tester.state<ScaffoldState>(find.byType(Scaffold).last).openDrawer();
        await tester.pumpAndSettle();
      }
      await click(tester, find.widgetWithText(ListTile, 'Reviews'));
      expect(find.textContaining('2 verified reviews'), findsOneWidget);
      expect(find.textContaining('4.50 overall'), findsOneWidget);
      expect(tester.takeException(), null);
      if (width < 1050) {
        tester.state<ScaffoldState>(find.byType(Scaffold).last).openDrawer();
        await tester.pumpAndSettle();
      }
      await click(tester, find.widgetWithText(ListTile, 'Assistance'));
      expect(find.text('No matching assistance requests.'), findsOneWidget);
      expect(tester.takeException(), null);
      expect(repo.calls, isEmpty);
    });
    testWidgets(
      'assistance, private reviews and premium loyalty card fit $width',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 850);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final repo = FakeHospitality();
        await launch(tester, repo, guest: false);
        final navigator = Navigator.of(
          tester.element(find.text('Customer Home')),
        );
        for (final route in ['/assistance', '/review', '/rewards']) {
          navigator.pushNamed(route);
          await tester.pumpAndSettle();
          expect(tester.takeException(), null);
          navigator.pop();
          await tester.pumpAndSettle();
        }
        expect(repo.calls, isEmpty);
      },
    );
  }
}
