import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:smart_restaurant/features/auth/models/auth_account.dart';
import 'package:smart_restaurant/features/tables/models/table_models.dart';
import 'package:smart_restaurant/features/tables/printable_qr_dialog.dart';
import 'package:smart_restaurant/features/tables/qr_codec.dart';

import 'helpers/fake_auth_repository.dart';
import 'helpers/fake_table_repository.dart';
import 'helpers/test_app.dart';

class QrDialogRepository extends FakeTableRepository {
  int rotations = 0;
  Object? rotationError;
  Completer<GeneratedTableQr>? generation;
  @override
  Future<GeneratedTableQr> rotateQr(String tableId) async {
    rotations++;
    if (rotationError != null) throw rotationError!;
    return generation == null
        ? GeneratedTableQr('A' * 43, rotations + 1)
        : generation!.future;
  }
}

void main() {
  for (final width in [320.0, 1440.0]) {
    testWidgets(
      'Confirm opens a laid-out printable QR at ${width.toInt()}px and survives pointer movement',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 800);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final auth = FakeAuthRepository(
          account: const AuthAccount(
            uid: 'admin',
            emailVerified: true,
            claims: {
              'role': 'admin',
              'restaurantId': 'smart-restaurant-sample',
              'email_verified': true,
            },
          ),
        );
        addTearDown(auth.close);
        final tables = QrDialogRepository();
        await tester.pumpWidget(
          testApp(
            initialize: () async {},
            repository: auth,
            tables: tables,
            qrCodec: const TableQrCodec('https://example.test'),
            initialRoute: '/manage-tables',
          ),
        );
        await tester.pumpAndSettle();
        final generate = find.text('Generate QR Table 01');
        await tester.ensureVisible(generate);
        await tester.tap(generate);
        await tester.pumpAndSettle();
        expect(tables.rotations, 0);
        final edit = find.widgetWithText(
          TextButton,
          'Edit Table 01',
          skipOffstage: false,
        );
        expect(tester.widget<TextButton>(edit).onPressed, isNull);
        await tester.tap(find.text('Confirm'));
        await tester.pumpAndSettle();
        expect(find.text('Printable table invitation'), findsOneWidget);
        expect(tester.takeException(), null);
        expect(
          tester.getSize(find.byType(QrImageView)).shortestSide,
          greaterThan(0),
        );
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: const Offset(10, 10));
        await mouse.moveTo(const Offset(150, 250));
        await tester.pump();
        await mouse.removePointer();
        expect(tester.takeException(), null);
        expect(tables.rotations, 1);
        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();
        expect(find.text('Printable table invitation'), findsNothing);
        expect(find.text('Edit table'), findsNothing);
      },
    );
  }
  Future<QrDialogRepository> openConfirmation(
    WidgetTester tester,
    QrDialogRepository tables,
  ) async {
    final auth = FakeAuthRepository(
      account: const AuthAccount(
        uid: 'admin',
        emailVerified: true,
        claims: {
          'role': 'admin',
          'restaurantId': 'smart-restaurant-sample',
          'email_verified': true,
        },
      ),
    );
    addTearDown(auth.close);
    await tester.pumpWidget(
      testApp(
        initialize: () async {},
        repository: auth,
        tables: tables,
        qrCodec: const TableQrCodec('https://example.test'),
        initialRoute: '/manage-tables',
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Generate QR Table 01'));
    await tester.tap(find.text('Generate QR Table 01'));
    await tester.pumpAndSettle();
    return tables;
  }

  testWidgets(
    'cancel never rotates; one confirmation cannot send duplicate in-flight requests',
    (tester) async {
      final tables = await openConfirmation(tester, QrDialogRepository());
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(tables.rotations, 0);
      await tester.tap(find.text('Generate QR Table 01'));
      await tester.pumpAndSettle();
      tables.generation = Completer<GeneratedTableQr>();
      await tester.tap(find.text('Confirm'));
      for (var frame = 0; frame < 10 && tables.rotations == 0; frame++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tables.rotations, 1);
      await tester.pump();
      expect(find.text('Generating table invitation...'), findsOneWidget);
      final button = tester.widget<TextButton>(
        find.widgetWithText(TextButton, 'Generate QR Table 01'),
      );
      expect(button.onPressed, null);
      tables.generation!.complete(GeneratedTableQr('A' * 43, 2));
      await tester.pumpAndSettle();
      expect(find.byType(PrintableQrDialog), findsOneWidget);
      expect(tables.rotations, 1);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
    },
  );
  testWidgets(
    'generation errors keep the page usable and do not pretend success or auto-retry',
    (tester) async {
      final tables = await openConfirmation(
        tester,
        QrDialogRepository()
          ..rotationError = const TableOperationException(
            'Local service unavailable.',
            code: 'unavailable',
          ),
      );
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(tables.rotations, 1);
      expect(find.byType(PrintableQrDialog), findsNothing);
      expect(
        find.textContaining('request may already have rotated'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<TextButton>(
              find.widgetWithText(TextButton, 'Generate QR Table 01'),
            )
            .onPressed,
        isNotNull,
      );
    },
  );
  for (final clipboardWorks in [true, false]) {
    testWidgets(
      'copy invitation handles clipboard ${clipboardWorks ? 'success' : 'failure'} without exposing the link',
      (tester) async {
        String? copied;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              if (!clipboardWorks) {
                throw PlatformException(code: 'clipboard-unavailable');
              }
              copied = (call.arguments as Map)['text'] as String;
            }
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          ),
        );
        await openConfirmation(tester, QrDialogRepository());
        await tester.tap(find.text('Confirm'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Copy invitation link'));
        await tester.pumpAndSettle();
        if (clipboardWorks) {
          expect(copied == 'https://example.test/#/table/v1/${'A' * 43}', true);
          expect(find.textContaining('Invitation link copied'), findsOneWidget);
        } else {
          expect(
            find.textContaining('Clipboard access is unavailable'),
            findsOneWidget,
          );
        }
        expect(find.text(copied ?? 'not-a-link'), findsNothing);
        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();
      },
    );
  }
  for (final size in [const Size(640, 360), const Size(320, 640)]) {
    testWidgets('printable dialog scrolls at $size with large text', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(1.8)),
              child: const PrintableQrDialog(
                name: 'Smart Restaurant Demo',
                table: RestaurantTable(
                  id: 'test',
                  restaurantId: 'sample',
                  label: 'Table 05',
                  capacity: 4,
                  active: true,
                ),
                link: 'https://example.test/#/table/v1/AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA',
                local: false,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), null);
      final qrRect = tester.getRect(find.byType(QrImageView));
      expect(qrRect.width, greaterThan(0));
      expect(qrRect.width, qrRect.height);
      expect(find.text('Close'), findsOneWidget);
      expect(find.text('Download PNG'), findsOneWidget);
    });
  }
}
