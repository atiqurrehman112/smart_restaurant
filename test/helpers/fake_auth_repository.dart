import 'dart:async';

import 'package:smart_restaurant/features/auth/data/auth_repository.dart';
import 'package:smart_restaurant/features/auth/models/auth_account.dart';

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({this.account});
  AuthAccount? account;
  final _changes = StreamController<AuthAccount?>.broadcast();
  Object? nextError;
  bool profileFails = false;
  bool verifiedOnRefresh = false;
  int signInCalls = 0;
  int registerCalls = 0;
  int signOutCalls = 0;
  int guestCalls = 0;
  int verificationCalls = 0;
  int profileCalls = 0;
  String? registeredUid;
  String? resetEmail;
  RegistrationResult registrationResult = const RegistrationResult(
    verificationSent: true,
    profileSaved: true,
    nameSaved: true,
  );
  Completer<void>? pendingSignIn;

  void _check() {
    final error = nextError;
    nextError = null;
    if (error != null) throw error;
  }

  void emit(AuthAccount? next) {
    account = next;
    _changes.add(next);
  }

  Future<void> close() => _changes.close();

  @override
  Stream<AuthAccount?> get authChanges async* {
    yield account;
    yield* _changes.stream;
  }

  @override
  Future<AuthAccount?> currentAccount({bool refresh = false}) async {
    if (refresh && verifiedOnRefresh && account != null) {
      account = AuthAccount(
        uid: account!.uid,
        email: account!.email,
        displayName: account!.displayName,
        emailVerified: true,
        claims: account!.claims,
      );
    }
    return account;
  }

  @override
  Future<void> signIn(String email, String password) async {
    signInCalls++;
    await pendingSignIn?.future;
    _check();
    emit(
      AuthAccount(
        uid: 'customer-uid',
        email: email,
        displayName: 'Customer',
        emailVerified: true,
      ),
    );
  }

  @override
  Future<RegistrationResult> register(
    String name,
    String email,
    String password,
  ) async {
    registerCalls++;
    _check();
    registeredUid = account?.isAnonymous == true
        ? account!.uid
        : 'customer-uid';
    emit(AuthAccount(uid: registeredUid!, displayName: name, email: email));
    if (registrationResult.verificationSent) verificationCalls++;
    return registrationResult;
  }

  @override
  Future<void> signInGuest() async {
    guestCalls++;
    _check();
    emit(const AuthAccount(uid: 'guest-uid', isAnonymous: true));
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    _check();
    emit(null);
  }

  @override
  Future<void> resetPassword(String email) async {
    _check();
    resetEmail = email;
  }

  @override
  Future<void> sendVerification() async {
    _check();
    verificationCalls++;
  }

  @override
  Future<void> ensureProfile(AuthAccount account, {String? displayName}) async {
    profileCalls++;
    if (profileFails) throw StateError('Profile offline');
  }
}
