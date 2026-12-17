import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smart_restaurant/core/config/firebase_environment.dart';
import 'package:smart_restaurant/core/services/backend.dart';

void main() {
  const dev = FirebaseEnvironment('emulator');
  const live = FirebaseEnvironment('production');
  test('cloud and demo catalogues stay separate and only verified QR origins are configured', () {
    expect(dev.restaurantId, 'smart-restaurant-sample');
    expect(live.restaurantId, 'smart-restaurant');
    live.validateHosting('https://smart-restaurant-cfc8a.web.app');
    for (final bad in [
      '',
      'http://localhost:5001',
      'https://unrelated.web.app',
      'https://smart-restaurant-cfc8a.web.app/path',
    ]) {
      expect(() => live.validateHosting(bad), throwsStateError);
    }
  });
  test('Vercel requires explicit production mode and a bare HTTPS origin', () {
    const url = 'https://smart-restaurant-demo.vercel.app';
    expect(backendEndpoint(live, mode: 'vercel', url: url).toString(), url);
    expect(
      () => backendEndpoint(dev, mode: 'vercel', url: url),
      throwsStateError,
    );
    expect(
      () => backendEndpoint(live, mode: 'render', url: url),
      throwsStateError,
    );
    for (final bad in [
      '',
      'http://demo.vercel.app',
      'https://demo.onrender.com',
      'https://a@b.vercel.app',
      'https://a.b.vercel.app',
      'https://abc-.vercel.app',
      '$url.evil',
      '$url/',
      '$url/v1',
      '$url:443',
      '$url?x',
      '$url#x',
    ]) {
      expect(
        () => backendEndpoint(live, mode: 'vercel', url: bad),
        throwsStateError,
      );
    }
  });
  final base = Uri.parse('http://localhost:5050');
  const success = '{"result":{"saved":true}}';
  final offline = throwsA(
    isA<BackendFailure>().having((e) => e.code, 'code', 'unavailable'),
  );
  test('build modes cannot mix hosted URLs and emulator tokens', () {
    expect(backendEndpoint(dev, mode: 'callable', url: ''), isNull);
    expect(backendEndpoint(dev, mode: 'local', url: '')!.port, 5050);
    const url = 'https://example.onrender.com';
    expect(backendEndpoint(live, mode: 'render', url: url).toString(), url);
    expect(
      () => backendEndpoint(dev, mode: 'render', url: url),
      throwsStateError,
    );
    for (final bad in [
      '',
      'http://example.onrender.com',
      '$url/other',
      '$url.evil',
      'https://a@b.onrender.com',
    ]) {
      expect(
        () => backendEndpoint(live, mode: 'render', url: bad),
        throwsStateError,
      );
    }
  });
  test(
    'authenticated rejection refreshes once with the identical order intent',
    () async {
      final calls = <String>[];
      final api = HttpBackend(
        base,
        () => 'guest',
        (force) async => force ? 'fresh' : 'old',
        client: () => MockClient((req) async {
          expect(req.url.path, '/v1/submitOrder');
          expect(req.body, '{"data":{"key":"fixed"}}');
          calls.add(req.headers['Authorization']!);
          return calls.length == 1
              ? http.Response('{"error":{"status":"UNAUTHENTICATED"}}', 401)
              : http.Response(success, 200);
        }),
      );
      expect((await api.call('submitOrder', {'key': 'fixed'}))['saved'], true);
      expect(calls, ['Bearer old', 'Bearer fresh']);
    },
  );
  test(
    'ambiguous mutation coalesces taps and never automatically retries',
    () async {
      int count = 0;
      final api = HttpBackend(
        base,
        () => 'u',
        (_) async => 'token',
        client: () => MockClient((_) async {
          count++;
          return http.Response('waking', 503);
        }),
      );
      final a = api.call('redeemLoyaltyReward', {});
      expect(identical(a, api.call('redeemLoyaltyReward', {})), true);
      await expectLater(a, offline);
      expect(count, 1);
      await expectLater(
        api.call('validateTableSession', {
          'sessionId': 'current',
          'hasCart': true,
        }),
        offline,
      );
      expect(
        count,
        2,
        reason: 'Activity must not be replayed on a gateway failure.',
      );
    },
  );
  test('safe lookup backs off during simulated startup', () async {
    int count = 0;
    final api = HttpBackend(
      base,
      () => 'u',
      (_) async => 'token',
      client: () => MockClient(
        (_) async => ++count < 3
            ? http.Response('starting', 502)
            : http.Response(success, 200),
      ),
    );
    await api.call('getOrderOutcome', {});
    expect(count, 3);
  });
  test('slow request can be cancelled without resubmitting', () async {
    final reply = Completer<http.Response>();
    final api = HttpBackend(
      base,
      () => 'u',
      (_) async => 'token',
      client: () => MockClient((_) => reply.future),
      slowAfter: Duration.zero,
    );
    final future = api.call('confirmRestaurantPayment', {});
    await Future<void>.delayed(const Duration(milliseconds: 10));
    slowConnection.value!();
    await expectLater(future, offline);
    expect(slowConnection.value, isNull);
    reply.complete(http.Response(success, 200));
  });
  test('logout discards a response for a previous user', () async {
    String? user = 'one';
    final api = HttpBackend(
      base,
      () => user,
      (_) async => 'token',
      client: () => MockClient((_) async {
        user = null;
        return http.Response(success, 200);
      }),
    );
    await expectLater(api.call('submitOrder', {}), offline);
  });
}
