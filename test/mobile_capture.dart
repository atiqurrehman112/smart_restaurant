import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_restaurant/features/auth/models/auth_account.dart';

import 'helpers/test_app.dart';
import 'helpers/fake_auth_repository.dart';
import 'helpers/fake_order_repository.dart';
import 'hospitality_test.dart' show FakeHospitality, activeTables;

void main() {
  testWidgets('mobile design review', (tester) async {
    final fonts = Platform.environment['P11_FONTS']!;
    await tester.runAsync(() async {
      for (final entry in {
        'Roboto': [
          '$fonts/Roboto-Regular.ttf',
          '$fonts/Roboto-Medium.ttf',
          '$fonts/Roboto-Bold.ttf',
        ],
        'MaterialIcons': ['$fonts/MaterialIcons-Regular.otf'],
        'DMSerifDisplay': ['assets/fonts/DMSerifDisplay-Regular.ttf'],
      }.entries) {
        final loader = FontLoader(entry.key);
        for (final path in entry.value) {
          loader.addFont(
            Future.value(ByteData.sublistView(File(path).readAsBytesSync())),
          );
        }
        await loader.load();
      }
    });
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    final key = GlobalKey();
    final auth = FakeAuthRepository(
      account: const AuthAccount(uid: 'guest', isAnonymous: true),
    );
    final repo = FakeHospitality();
    addTearDown(auth.close);
    addTearDown(repo.changed.close);
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: testApp(
          initialize: () async {},
          repository: auth,
          hospitality: repo,
          tables: activeTables(),
          orders: FakeOrderRepository(),
          initialRoute: '/customer',
        ),
      ),
    );
    Future<void> capture(String page) async {
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 500)),
      );
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        final image =
            await (key.currentContext!.findRenderObject()
                    as RenderRepaintBoundary)
                .toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File("build/p11/${Platform.environment['P11_STAGE']}-$page.png")
          ..createSync(recursive: true)
          ..writeAsBytesSync(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    await capture('home');
    await tester.tap(find.byKey(const ValueKey('nav-menu')));
    await capture('menu');
    await tester.ensureVisible(find.byTooltip('View Signature Smash Burger'));
    await tester.tap(find.byTooltip('View Signature Smash Burger'));
    await capture('details');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nav-profile')));
    await capture('profile');
    await tester.tap(find.byKey(const ValueKey('nav-home')));
    await tester.pumpAndSettle();
    final service = find.byKey(const ValueKey('service-water'));
    final button = service.evaluate().isEmpty
        ? find.text('Waiter assistance')
        : service;
    await tester.ensureVisible(button);
    await tester.tap(button);
    await capture('service');
  }, skip: Platform.environment['P11_STAGE'] == null);
}
