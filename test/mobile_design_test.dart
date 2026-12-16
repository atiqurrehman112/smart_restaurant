import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_restaurant/features/auth/models/auth_account.dart';
import 'package:smart_restaurant/features/hospitality/hospitality_repository.dart';

import 'helpers/fake_table_repository.dart';
import 'hospitality_test.dart' show FakeHospitality, launch, click;
import 'management_test.dart' show FakeStaffRepository, staffAccount, workOrder;

void size(WidgetTester tester, double width) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, width < 350 ? 640 : 844);
  addTearDown(tester.view.reset);
}

Finder tile(String type) => find.byKey(ValueKey('service-$type'));
void main() {
  for (final width in [320.0, 375.0, 390.0, 768.0, 1440.0]) {
    testWidgets('table services, menu, cart and profile at $width', (
      tester,
    ) async {
      size(tester, width);
      final repo = FakeHospitality();
      await launch(tester, repo);
      expect(find.text('Table services'), findsOneWidget);
      await click(tester, tile('water'));
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(repo.calls, isEmpty);
      await click(tester, find.text('Send assistance request'));
      expect(repo.calls.single['data']['type'], 'water');
      expect(repo.calls.single['data']['sessionId'], 'dining');
      expect(find.text('Request confirmed.'), findsOneWidget);
      for (final status in ['requested', 'acknowledged', 'resolved']) {
        repo.lists['waiterRequests'] = [
          {
            'id': 'request-one',
            'type': 'water',
            'tableLabel': 'Table 01',
            'message': '',
            'status': status,
            'customerUid': 'guest',
            'sessionId': 'dining',
            'createdAt': Timestamp.fromMillisecondsSinceEpoch(1000),
          },
        ];
        repo.changed.add(null);
        await tester.pumpAndSettle();
        expect(find.textContaining('Status: $status'), findsOneWidget);
        expect(
          find.text('Cancel request'),
          status == 'requested' ? findsOneWidget : findsNothing,
        );
      }
      await click(tester, find.byTooltip('Close'));
      for (final tab in ['menu', 'cart', 'profile', 'home']) {
        await tester.tap(find.byKey(ValueKey('nav-$tab')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });
    for (final role in ['admin', 'waiter', 'kitchen']) {
      testWidgets('$role mobile queues at $width', (tester) async {
        size(tester, width);
        final repo = FakeHospitality();
        final staff = FakeStaffRepository(role)
          ..records = [
            workOrder(status: role == 'kitchen' ? 'accepted' : 'pending'),
          ];
        await launch(
          tester,
          repo,
          route: '/$role',
          account: staffAccount(role),
          staff: staff,
        );
        if (role == 'admin') {
          await click(
            tester,
            width < 1050
                ? find.byKey(const ValueKey('shortcut-Orders'))
                : find.text('Orders').first,
          );
        }
        expect(
          find.text(role == 'kitchen' ? 'Start Preparing' : 'Accept Order'),
          findsOneWidget,
        );
        if (role != 'kitchen' && width < 1050) {
          await click(
            tester,
            find.byKey(const ValueKey('shortcut-Assistance')),
          );
          expect(find.text('Assistance requests'), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      });
    }
  }
  testWidgets('disconnected services take diners to QR without sending', (
    tester,
  ) async {
    size(tester, 375);
    final repo = FakeHospitality();
    await launch(tester, repo, tables: FakeTableRepository());
    await click(tester, tile('bill'));
    expect(find.text('Connect to your table'), findsOneWidget);
    expect(repo.calls, isEmpty);
  });
  testWidgets(
    'service sheet handles keyboard, large text and ambiguous retry',
    (tester) async {
      size(tester, 320);
      tester.platformDispatcher.textScaleFactorTestValue = 1.45;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final repo = FakeHospitality()
        ..nextError = const HospitalityFailure('Retry water');
      await launch(tester, repo);
      await click(tester, tile('other'));
      final field = find.widgetWithText(
        TextField,
        'Assistance message (optional)',
      );
      await tester.enterText(field, 'Extra chair');
      tester.view.viewInsets = const FakeViewPadding(bottom: 270);
      await tester.pumpAndSettle();
      await click(tester, find.text('Send assistance request'));
      await click(tester, find.text('Retry same assistance request'));
      expect(repo.calls.length, 2);
      expect(repo.calls.first, repo.calls.last);
      expect(repo.calls.first['data']['message'], 'Extra chair');
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'waiter sheet ignores a double tap and clears on identity change',
    (tester) async {
      size(tester, 390);
      final repo = FakeHospitality()..pending = Completer<HospitalityRecord>();
      final auth = await launch(tester, repo);
      await click(tester, tile('waiter'));
      final send = find.text('Send assistance request');
      await tester.tap(send);
      await tester.tap(send);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(repo.calls.length, 1);
      expect(find.text('Request confirmed.'), findsNothing);
      auth.emit(const AuthAccount(uid: 'new', isAnonymous: true));
      await tester.pump();
      repo.pending!.complete({'requestId': 'request-one'});
      await tester.pumpAndSettle();
      expect(find.text('Request confirmed.'), findsNothing);
      expect(find.text('Retry same assistance request'), findsNothing);
    },
  );
}
