import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smart_restaurant/core/config/firebase_environment.dart';
import 'package:smart_restaurant/features/auth/models/auth_account.dart';
import 'package:smart_restaurant/features/auth/validators.dart';

import 'helpers/fake_auth_repository.dart';
import 'helpers/test_app.dart';

Future<void> _ready() async {}

Future<void> _launch(
  WidgetTester tester,
  FakeAuthRepository fake, {
  String route = '/login',
  Size size = const Size(1200, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(fake.close);
  await tester.pumpWidget(
    testApp(initialize: _ready, repository: fake, initialRoute: route),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String text) async {
  if (find.text(text).evaluate().isEmpty &&
      (text == 'Log out' || text == 'Create a permanent account')) {
    await tester.tap(find.byKey(const ValueKey('nav-profile')));
    await tester.pumpAndSettle();
  }
  await tester.ensureVisible(find.text(text));
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

Future<void> _signup(WidgetTester tester) async {
  final fields = find.byType(TextFormField);
  await tester.enterText(fields.at(0), 'A Restaurant Guest');
  await tester.enterText(fields.at(1), 'customer@example.test');
  await tester.enterText(fields.at(2), 'Valid-local-123');
  await tester.enterText(fields.at(3), 'Valid-local-123');
}

void main() {
  test('configuration requires an explicit environment', () {
    expect(() => const FirebaseEnvironment('').validate(), throwsStateError);
    expect(
      () => const FirebaseEnvironment('other').validate(),
      throwsStateError,
    );
    expect(
      () => const FirebaseEnvironment('emulator').validate(),
      returnsNormally,
    );
    expect(
      () => const FirebaseEnvironment('production').validate(),
      returnsNormally,
    );
  });

  test('validators reject invalid email, blank names and weak passwords', () {
    expect(Validators.name('   '), isNotNull);
    expect(Validators.name('Restaurant Guest'), isNull);
    expect(Validators.email('user@'), isNotNull);
    expect(Validators.email('user@example.test'), isNull);
    expect(Validators.password('short'), isNotNull);
    expect(Validators.password('long-enough-password'), isNull);
  });

  testWidgets('invalid signup does not call Firebase', (tester) async {
    final fake = FakeAuthRepository();
    await _launch(tester, fake, route: '/signup');
    await _tap(tester, 'Sign up');
    expect(find.text('Enter your full name.'), findsOneWidget);
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(fake.registerCalls, 0);
    await _signup(tester);
    await tester.enterText(
      find.byType(TextFormField).at(3),
      'different-password',
    );
    await _tap(tester, 'Sign up');
    expect(find.text('Passwords must match.'), findsOneWidget);
    expect(fake.registerCalls, 0);
  });

  testWidgets('signup sends verification, signs out and returns to login', (
    tester,
  ) async {
    final fake = FakeAuthRepository();
    await _launch(tester, fake, route: '/signup');
    await _signup(tester);
    await _tap(tester, 'Sign up');
    expect(fake.registerCalls, 1);
    expect(fake.verificationCalls, 1);
    expect(fake.signOutCalls, 1);
    expect(fake.account, isNull);
    expect(find.text('Welcome back.'), findsOneWidget);
    expect(find.textContaining('Check your email to verify'), findsOneWidget);
  });

  testWidgets('duplicate email shows a clear error without a fake session', (
    tester,
  ) async {
    final fake = FakeAuthRepository()
      ..nextError = FirebaseAuthException(code: 'email-already-in-use');
    await _launch(tester, fake, route: '/signup');
    await _signup(tester);
    await _tap(tester, 'Sign up');
    expect(find.textContaining('already registered'), findsOneWidget);
    expect(fake.account, isNull);
    expect(find.text('Customer Home'), findsNothing);
  });

  testWidgets(
    'partial signup returns to login with honest recovery instructions',
    (tester) async {
      final fake = FakeAuthRepository()
        ..registrationResult = const RegistrationResult(
          verificationSent: false,
          profileSaved: false,
          nameSaved: false,
        );
      await _launch(tester, fake, route: '/signup');
      await _signup(tester);
      await _tap(tester, 'Sign up');
      expect(fake.registerCalls, 1);
      expect(fake.verificationCalls, 0);
      expect(fake.signOutCalls, 1);
      expect(find.text('Welcome back.'), findsOneWidget);
      expect(
        find.textContaining('verification email could not be sent'),
        findsOneWidget,
      );
      expect(
        find.textContaining('profile setup will be retried'),
        findsOneWidget,
      );
    },
  );

  testWidgets('login and logout navigate using actual repository state', (
    tester,
  ) async {
    final fake = FakeAuthRepository();
    await _launch(tester, fake);
    expect(
      tester
          .widget<TextFormField>(find.byType(TextFormField).first)
          .controller!
          .text,
      isEmpty,
    );
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'customer@example.test',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'Valid-local-123');
    await _tap(tester, 'Log in');
    expect(find.text('Customer Home'), findsOneWidget);
    await _tap(tester, 'Log out');
    expect(fake.account, isNull);
    expect(find.text('Scan. Order. Enjoy.'), findsOneWidget);
  });

  testWidgets('password visibility and invalid login are handled', (
    tester,
  ) async {
    final fake = FakeAuthRepository()
      ..nextError = FirebaseAuthException(code: 'invalid-credential');
    await _launch(tester, fake);
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(
      tester.widget<EditableText>(find.byType(EditableText).at(1)).obscureText,
      isFalse,
    );
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'customer@example.test',
    );
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'incorrect-password',
    );
    await _tap(tester, 'Log in');
    expect(find.text('The email or password is incorrect.'), findsOneWidget);
    expect(find.text('Customer Home'), findsNothing);
  });

  testWidgets('loading disables duplicate login submissions', (tester) async {
    final pending = Completer<void>();
    final fake = FakeAuthRepository()..pendingSignIn = pending;
    await _launch(tester, fake);
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'customer@example.test',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'Valid-local-123');
    await tester.ensureVisible(find.text('Log in'));
    await tester.tap(find.text('Log in'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(fake.signInCalls, 1);
    pending.complete();
    await tester.pumpAndSettle();
    expect(find.text('Customer Home'), findsOneWidget);
  });

  testWidgets('unverified accounts must verify before entering home', (
    tester,
  ) async {
    final fake = FakeAuthRepository(
      account: const AuthAccount(uid: 'unverified', email: 'new@example.test'),
    );
    await _launch(tester, fake);
    expect(find.text('Check your inbox.'), findsOneWidget);
    expect(find.text('Customer Home'), findsNothing);
    await _tap(tester, 'Resend verification email');
    expect(fake.verificationCalls, 1);
    await _tap(tester, 'Check verification');
    expect(find.textContaining('not verified yet'), findsOneWidget);
    fake.verifiedOnRefresh = true;
    await _tap(tester, 'Check verification');
    expect(find.text('Customer Home'), findsOneWidget);
  });

  testWidgets('password reset reports a neutral result', (tester) async {
    final fake = FakeAuthRepository();
    await _launch(tester, fake, route: '/forgot-password');
    await tester.enterText(find.byType(TextFormField), 'customer@example.test');
    await _tap(tester, 'Send reset link');
    expect(fake.resetEmail, 'customer@example.test');
    expect(find.textContaining('If an account exists'), findsOneWidget);
  });

  testWidgets('guest authentication and linking preserve the UID', (
    tester,
  ) async {
    final fake = FakeAuthRepository();
    await _launch(tester, fake);
    await _tap(tester, 'Continue as Guest');
    expect(fake.guestCalls, 1);
    final uid = fake.account!.uid;
    expect(find.text('Customer Home'), findsOneWidget);
    await _tap(tester, 'Create a permanent account');
    await _signup(tester);
    await _tap(tester, 'Link guest account');
    expect(fake.registeredUid, uid);
    expect(fake.account, isNull);
    expect(find.text('Welcome back.'), findsOneWidget);
  });

  testWidgets('profile failure can recover without recreating an account', (
    tester,
  ) async {
    final fake = FakeAuthRepository(
      account: const AuthAccount(uid: 'saved', emailVerified: true),
    )..profileFails = true;
    await _launch(tester, fake);
    expect(find.text('Finish your profile.'), findsOneWidget);
    fake.profileFails = false;
    await _tap(tester, 'Retry profile setup');
    expect(find.text('Customer Home'), findsOneWidget);
    expect(fake.registerCalls, 0);
    expect(fake.account!.uid, 'saved');
  });

  for (final role in [AppRole.admin, AppRole.waiter, AppRole.kitchen]) {
    testWidgets('direct ${role.name} route denies a customer', (tester) async {
      final fake = FakeAuthRepository(
        account: const AuthAccount(uid: 'customer', emailVerified: true),
      );
      await _launch(tester, fake, route: '/${role.name}');
      expect(find.text('Access unavailable.'), findsOneWidget);
      expect(find.textContaining('Dashboard'), findsNothing);
    });

    testWidgets('verified ${role.name} claim and restaurant restore dashboard', (
      tester,
    ) async {
      final fake = FakeAuthRepository(
        account: AuthAccount(
          uid: 'staff',
          emailVerified: true,
          claims: {
            'role': role.name,
            'restaurantId': 'local-restaurant',
            'email_verified': true,
          },
        ),
      );
      await _launch(tester, fake, route: '/${role.name}');
      expect(find.textContaining('Dashboard'), findsOneWidget);
      // Revocation via a later token event removes the existing dashboard too.
      fake.emit(const AuthAccount(uid: 'staff', emailVerified: true));
      await tester.pumpAndSettle();
      expect(find.text('Access unavailable.'), findsOneWidget);
    });
  }

  test(
    'staff claims require verified email and a valid restaurant assignment',
    () {
      for (final claims in [
        {'role': 'admin'},
        {'role': 'admin', 'restaurantId': '../other', 'email_verified': true},
        {'role': 'admin', 'restaurantId': 'local', 'email_verified': false},
        {'role': 'unknown', 'restaurantId': 'local', 'email_verified': true},
      ]) {
        expect(
          AuthAccount(
            uid: 'staff',
            emailVerified: true,
            claims: claims,
          ).hasAccess,
          isFalse,
        );
      }
      expect(
        const AuthAccount(
          uid: 'unverified',
          claims: {
            'role': 'admin',
            'restaurantId': 'local',
            'email_verified': true,
          },
        ).hasAccess,
        isFalse,
      );
      expect(
        const AuthAccount(
          uid: 'guest',
          isAnonymous: true,
          claims: {'role': 'admin'},
        ).role,
        AppRole.customer,
      );
    },
  );

  for (final size in [const Size(320, 640), const Size(1440, 900)]) {
    for (final route in ['/login', '/signup', '/forgot-password']) {
      testWidgets('$route supports keyboard and large text at $size', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final fake = FakeAuthRepository();
        await _launch(tester, fake, route: route, size: size);
        tester.view.viewInsets = FakeViewPadding(
          bottom: size.width < 400 ? 260 : 0,
        );
        addTearDown(tester.view.resetViewInsets);
        await tester.pumpAndSettle();
        final button = route == '/login'
            ? 'Log in'
            : route == '/signup'
            ? 'Sign up'
            : 'Send reset link';
        await _tap(tester, button);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
