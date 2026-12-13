import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/test_app.dart';

Future<void> _ready() async {}

void _setScreen(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets('shows loading until initialization completes', (tester) async {
    final initialization = Completer<void>();
    await tester.pumpWidget(testApp(initialize: () => initialization.future));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Get Started'), findsNothing);

    initialization.complete();
    await tester.pumpAndSettle();

    expect(find.text('Smart Restaurant'), findsOneWidget);
    expect(find.text('Scan. Order. Enjoy.'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('failure can retry, shows loading, then opens welcome', (
    tester,
  ) async {
    var attempts = 0;
    final retry = Completer<void>();

    Future<void> initialize() {
      attempts++;
      if (attempts == 1) {
        return Future<void>.error(StateError('private diagnostic details'));
      }
      return retry.future;
    }

    await tester.pumpWidget(testApp(initialize: initialize));
    await tester.pumpAndSettle();

    expect(find.text('Unable to start Smart Restaurant'), findsOneWidget);
    expect(find.textContaining('private diagnostic details'), findsNothing);
    expect(find.text('Get Started'), findsNothing);

    await tester.tap(find.text('Try again'));
    // A second tap before the next frame must not start another initialization.
    await tester.tap(find.text('Try again'));
    await tester.pump();

    expect(attempts, 2);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Try again'), findsNothing);

    retry.complete();
    await tester.pumpAndSettle();
    expect(find.text('Get Started'), findsOneWidget);
  });

  testWidgets('synchronous and repeated failures stay recoverable', (
    tester,
  ) async {
    var attempts = 0;
    await tester.pumpWidget(
      testApp(
        initialize: () {
          attempts++;
          throw StateError('Unavailable configuration');
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Try again'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(attempts, 2);
    expect(find.text('Unable to start Smart Restaurant'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('parent rebuild does not initialize Firebase again', (
    tester,
  ) async {
    var attempts = 0;
    Future<void> initialize() async {
      attempts++;
    }

    await tester.pumpWidget(testApp(initialize: initialize));
    await tester.pumpAndSettle();
    await tester.pumpWidget(testApp(initialize: initialize));
    await tester.pumpAndSettle();

    expect(attempts, 1);
  });

  testWidgets('Get Started opens login and can return', (tester) async {
    _setScreen(tester, const Size(1440, 900));
    await tester.pumpWidget(testApp(initialize: _ready));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Get Started'));
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();

    expect(find.text('Welcome back.'), findsOneWidget);
    expect(find.text('Continue as Guest'), findsOneWidget);

    await tester.tap(find.text('Back to welcome'));
    await tester.pumpAndSettle();
    expect(find.text('Scan. Order. Enjoy.'), findsOneWidget);
    expect(find.text('Welcome back.'), findsNothing);
  });

  for (final size in [
    const Size(320, 640),
    const Size(390, 844),
    const Size(768, 1024),
    const Size(900, 500),
    const Size(1440, 900),
  ]) {
    testWidgets('welcome and navigation fit ${size.width} x ${size.height}', (
      tester,
    ) async {
      _setScreen(tester, size);
      await tester.pumpWidget(testApp(initialize: _ready));
      await tester.pumpAndSettle();

      expect(find.text('Smart Restaurant'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Get Started'));
      await tester.tap(find.text('Get Started'));
      await tester.pumpAndSettle();
      expect(find.text('Welcome back.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('large text stays scrollable on a small phone', (tester) async {
    _setScreen(tester, const Size(320, 640));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(testApp(initialize: _ready));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('Get Started'));
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('Back to welcome'));
    await tester.tap(find.text('Back to welcome'));
    await tester.pumpAndSettle();
    expect(find.text('Scan. Order. Enjoy.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
