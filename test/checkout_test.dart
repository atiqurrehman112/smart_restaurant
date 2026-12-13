import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_restaurant/features/auth/auth_controller.dart';
import 'package:smart_restaurant/features/auth/models/auth_account.dart';
import 'package:smart_restaurant/features/catalog/data/local_menu_repository.dart';
import 'package:smart_restaurant/features/catalog/widgets/money_input.dart';
import 'package:smart_restaurant/features/customer/customer_controller.dart';
import 'package:smart_restaurant/features/customer/customer_scope.dart';
import 'package:smart_restaurant/features/orders/attempt_store.dart';
import 'package:smart_restaurant/features/orders/checkout_controller.dart';
import 'package:smart_restaurant/features/orders/order_models.dart';
import 'package:smart_restaurant/features/tables/models/table_models.dart';
import 'package:smart_restaurant/features/tables/pending_qr_store.dart';
import 'package:smart_restaurant/features/tables/qr_codec.dart';
import 'package:smart_restaurant/features/tables/table_session_controller.dart';

import 'helpers/fake_auth_repository.dart';
import 'helpers/fake_order_repository.dart';
import 'helpers/fake_table_repository.dart';
import 'helpers/test_app.dart';

TableSessionResult activeTable() => TableSessionResult(
  status: TableSessionStatus.active,
  serverNow: DateTime.now().millisecondsSinceEpoch,
  session: DiningSession(
    sessionId: 'session-one',
    uid: 'guest',
    restaurantId: 'smart-restaurant-sample',
    restaurantName: 'Smart Restaurant Demo',
    tableId: 'table-01',
    tableLabel: 'Table 01',
    expiresAt: DateTime.now().add(const Duration(hours: 2)),
  ),
);

class BrokenStore extends MemoryAttemptStore {
  bool failRead = false, failWrite = false, failClear = false;
  @override
  Future<OrderAttempt?> read(String uid) {
    if (failRead) throw StateError('Unavailable');
    return super.read(uid);
  }

  @override
  Future<void> write(OrderAttempt value) {
    if (failWrite) throw StateError('Unavailable');
    return super.write(value);
  }

  @override
  Future<void> clear(String uid) {
    if (failClear) throw StateError('Unavailable');
    return super.clear(uid);
  }
}

void main() {
  late AuthController auth;
  late FakeAuthRepository authRepository;
  late CustomerController customer;
  late TableSessionController tables;
  late FakeTableRepository tableRepository;
  late CheckoutController checkout;
  late FakeOrderRepository orders;
  late BrokenStore store;
  Future<void> start(WidgetTester tester, {BrokenStore? storage}) async {
    authRepository = FakeAuthRepository(
      account: const AuthAccount(uid: 'guest', isAnonymous: true),
    );
    auth = AuthController(authRepository);
    customer = CustomerController(auth, LocalMenuRepository());
    tableRepository = FakeTableRepository()..result = activeTable();
    tables = TableSessionController(
      auth: auth,
      customer: customer,
      codec: const TableQrCodec('https://example.test'),
      store: MemoryPendingQrStore(),
      repository: tableRepository,
    );
    orders = FakeOrderRepository();
    store = storage ?? BrokenStore();
    checkout = CheckoutController(
      auth: auth,
      customer: customer,
      tables: tables,
      store: store,
      repository: orders,
    );
    addTearDown(() async {
      checkout.dispose();
      tables.dispose();
      customer.dispose();
      auth.dispose();
      await authRepository.close();
    });
    await tester.pump();
    await tester.pump();
    customer.cart.save(itemId: 'burger-smash', sizeId: 'single', quantity: 1);
  }

  test('currency entry converts decimal PKR text to exact paisa without floating point', () {
    expect(parsePaisa('850'), 85000);
    expect(parsePaisa('12.34'), 1234);
    expect(parsePaisa('0.01'), 1);
    for (final value in ['1.999', '-1', '1e3', 'NaN', '1,000', '']) {
      expect(parsePaisa(value), null);
    }
    expect(editMoney(1234), '12.34');
  });
  testWidgets(
    'server price difference requires explicit confirmation before submission',
    (tester) async {
      await start(tester);
      orders.quoteResult = quoteFixture(price: 90000);
      await checkout.loadQuote();
      expect(checkout.requiresConfirmation, true);
      await checkout.submit();
      expect(orders.attempts, isEmpty);
      checkout.confirmChanges(true);
      await checkout.submit();
      expect(checkout.confirmed!.totalMinor, 90000);
      expect(customer.cart.items, isEmpty);
      expect(orders.lastDraft!.containsKey('totalMinor'), false);
      expect(
        (orders.lastDraft!['lines'] as List).first.containsKey('priceMinor'),
        false,
      );
    },
  );
  testWidgets(
    'ambiguous failure preserves cart and retries the exact persisted request',
    (tester) async {
      await start(tester);
      await checkout.loadQuote();
      orders.submitError = const OrderOperationException('Network unavailable');
      await checkout.submit();
      final key = checkout.pending!.key;
      expect(customer.cart.quantity, 1);
      expect((await store.read('guest'))!.key, key);
      await checkout.submit(recoverOnly: true);
      expect(checkout.confirmed, null);
      expect(customer.cart.quantity, 1);
      await checkout.submit();
      expect(orders.attempts.map((a) => a.key).toSet(), {key});
      expect(customer.cart.quantity, 0);
    },
  );
  testWidgets(
    'outcome recovery confirms an order without issuing another submit',
    (tester) async {
      await start(tester);
      await checkout.loadQuote();
      orders.submitError = const OrderOperationException('Lost response');
      await checkout.submit();
      orders.outcomeResult = orderFixture();
      await checkout.submit(recoverOnly: true);
      expect(orders.attempts.length, 1);
      expect(checkout.confirmed!.number, 'SR-000001');
      expect(customer.cart.quantity, 0);
    },
  );
  testWidgets('duplicate button presses cannot issue concurrent submissions', (
    tester,
  ) async {
    await start(tester);
    await checkout.loadQuote();
    orders.submitPending = Completer<RestaurantOrder>();
    final first = checkout.submit();
    await tester.pump();
    await checkout.submit();
    expect(orders.attempts.length, 1);
    orders.submitPending!.complete(orderFixture());
    await first;
  });
  testWidgets(
    'changed cart entries are not deleted when an older submission confirms',
    (tester) async {
      await start(tester);
      await checkout.loadQuote();
      orders.submitPending = Completer<RestaurantOrder>();
      final first = checkout.submit();
      await tester.pump();
      final id = customer.cart.items.single.id;
      customer.cart.setQuantity(id, 2);
      orders.submitPending!.complete(orderFixture());
      await first;
      expect(customer.cart.quantity, 2);
      expect(checkout.confirmed, isNotNull);
    },
  );
  testWidgets('expired session cannot request a quote and preserves the cart', (
    tester,
  ) async {
    await start(tester);
    tableRepository.result = const TableSessionResult(
      status: TableSessionStatus.expired,
      serverNow: 1,
    );
    await checkout.loadQuote();
    expect(orders.quoteCalls, 0);
    expect(customer.cart.quantity, 1);
    expect(checkout.error, contains('valid table'));
  });
  testWidgets('failed durable storage blocks new submissions safely', (
    tester,
  ) async {
    await start(tester);
    await checkout.loadQuote();
    store.failWrite = true;
    await checkout.submit();
    expect(orders.attempts, isEmpty);
    expect(customer.cart.quantity, 1);
  });
  testWidgets(
    'unreadable recovery state prevents overwriting an unknown request',
    (tester) async {
      await start(tester, storage: BrokenStore()..failRead = true);
      await checkout.loadQuote();
      expect(checkout.recoveryBlocked, true);
      expect(orders.quoteCalls, 0);
      expect(orders.attempts, isEmpty);
    },
  );
  testWidgets('confirmation stays authoritative when local cleanup fails', (
    tester,
  ) async {
    await start(tester);
    await checkout.loadQuote();
    store.failClear = true;
    await checkout.submit();
    expect(checkout.confirmed, isNotNull);
    expect(customer.cart.quantity, 0);
    expect(checkout.error, contains('confirmed'));
  });
  testWidgets('rejected attempt remains recoverable if cleanup fails', (
    tester,
  ) async {
    await start(tester);
    await checkout.loadQuote();
    store.failClear = true;
    orders.submitError = const OrderOperationException(
      'The quote expired.',
      definitive: true,
    );
    await checkout.submit();
    expect(checkout.busy, false);
    expect(checkout.pending, isNotNull);
    expect(checkout.confirmed, null);
    expect(customer.cart.quantity, 1);
    expect(checkout.error, contains('cleanup is unavailable'));
  });
  testWidgets(
    'logout invalidates late results and isolates pending request metadata by UID',
    (tester) async {
      await start(tester);
      await checkout.loadQuote();
      orders.submitPending = Completer<RestaurantOrder>();
      final first = checkout.submit();
      await tester.pump();
      authRepository.emit(null);
      await tester.pump();
      orders.submitPending!.complete(orderFixture());
      await first;
      expect(checkout.confirmed, null);
      expect(checkout.pending, null);
      expect((await store.read('guest')), isNotNull);
      expect(await store.read('another'), null);
      expect(customer.cart.quantity, 0);
    },
  );
  for (final size in [const Size(320, 760), const Size(1440, 1000)]) {
    testWidgets(
      'checkout and confirmation fit $size and history uses real repository records',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final fake = FakeAuthRepository(
          account: const AuthAccount(uid: 'guest', isAnonymous: true),
        );
        addTearDown(fake.close);
        final repository = FakeOrderRepository();
        final tr = FakeTableRepository()..result = activeTable();
        await tester.pumpWidget(
          testApp(
            initialize: () async {},
            repository: fake,
            orders: repository,
            tables: tr,
          ),
        );
        await tester.pumpAndSettle();
        final state = CustomerScope.of(
          tester.element(find.text('Customer Home')),
        );
        state.cart.save(itemId: 'burger-smash', sizeId: 'single', quantity: 1);
        state.selectTab(CustomerTab.cart);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Continue to checkout'));
        await tester.tap(find.text('Continue to checkout'));
        await tester.pumpAndSettle();
        expect(find.text('Secure checkout'), findsOneWidget);
        expect(find.textContaining('Payment at restaurant'), findsOneWidget);
        await tester.ensureVisible(find.text('Place Order'));
        await tester.tap(find.text('Place Order'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Order placed'), findsOneWidget);
        expect(state.cart.quantity, 0);
        expect(tester.takeException(), null);
        await tester.ensureVisible(find.text('View Order Details'));
        await tester.tap(find.text('View Order Details'));
        await tester.pumpAndSettle();
        expect(find.text('Order details'), findsOneWidget);
        expect(find.textContaining('unpaid'), findsOneWidget);
        expect(tester.takeException(), null);
      },
    );
  }
}
