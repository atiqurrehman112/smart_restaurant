import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'data/auth_repository.dart';
import 'models/auth_account.dart';

class AuthController extends ChangeNotifier {
  AuthController(this.repository) {
    _subscription = repository.authChanges.listen(
      (account) {
        if (!_mutating) _accept(account);
      },
      onError: (Object error) {
        if (_disposed || _mutating) return;
        _revision++;
        account = null;
        restoring = false;
        sessionFailed = true;
        this.error = messageFor(error);
        notifyListeners();
      },
    );
  }

  final AuthRepository repository;
  late final StreamSubscription<AuthAccount?> _subscription;
  AuthAccount? account;
  bool restoring = true;
  bool busy = false;
  bool profileFailed = false;
  bool sessionFailed = false;
  String? error;
  String? message;
  bool _mutating = false;
  bool _disposed = false;
  int _revision = 0;

  Future<void> _accept(AuthAccount? next) async {
    final revision = ++_revision;
    account = next;
    restoring = true;
    sessionFailed = false;
    profileFailed = false;
    notifyListeners();
    var failed = false;
    if (next != null && next.hasAccess) {
      try {
        await repository.ensureProfile(next);
      } catch (_) {
        failed = true;
      }
    }
    if (_disposed || revision != _revision) return;
    profileFailed = failed;
    restoring = false;
    notifyListeners();
  }

  Future<bool> _run(Future<void> Function() operation) async {
    if (busy || _disposed) return false;
    busy = true;
    _mutating = true;
    _revision++;
    error = null;
    message = null;
    notifyListeners();
    var success = false;
    try {
      await operation();
      success = true;
    } catch (exception) {
      error = messageFor(exception);
    }
    try {
      final next = await repository.currentAccount();
      if (!_disposed) await _accept(next);
    } catch (exception) {
      if (!_disposed) {
        account = null;
        restoring = false;
        sessionFailed = true;
        error = messageFor(exception);
      }
      success = false;
    }
    _mutating = false;
    busy = false;
    if (!_disposed) notifyListeners();
    return success;
  }

  Future<bool> signIn(String email, String password) =>
      _run(() => repository.signIn(email.trim(), password));

  Future<bool> signInGuest() => _run(repository.signInGuest);
  Future<bool> signOut() => _run(repository.signOut);

  Future<bool> register(String name, String email, String password) =>
      _run(() async {
        final result = await repository.register(
          name.trim(),
          email.trim(),
          password,
        );
        message = result.verificationSent
            ? 'Account created. Check your email to verify your address, then log in.'
            : 'Account created, but the verification email could not be sent. Log in to resend it.';
        if (!result.profileSaved || !result.nameSaved) {
          message = '$message Your profile setup will be retried after login.';
        }
        await repository.signOut();
      });

  Future<bool> resetPassword(String email) => _run(() async {
    await repository.resetPassword(email.trim());
    message = 'If an account exists for that address, a password reset email has been sent.';
  });

  Future<bool> resendVerification() => _run(() async {
    await repository.sendVerification();
    message = 'Verification email sent. Check your inbox and spam folder.';
  });

  Future<bool> refreshSession() => _run(() async {
    final next = await repository.currentAccount(refresh: true);
    if (next != null && !next.isAnonymous && !next.emailVerified) {
      message = 'Your email is not verified yet. Open the link in your email, then check again.';
    }
  });

  Future<bool> repairProfile(String name) => _run(() async {
    final current = account;
    if (current == null) throw StateError('Sign in first.');
    await repository.ensureProfile(
      current,
      displayName: name.trim().isEmpty ? null : name.trim(),
    );
  });

  static String messageFor(Object error) {
    if (error is FirebaseAuthException) {
      return switch (error.code) {
        'email-already-in-use' || 'credential-already-in-use' => 'That email is already registered. Use login or reset your password. Your guest account has not been replaced.',
        'invalid-email' => 'Enter a valid email address.',
        'weak-password' =>
          'Choose a stronger password with at least 8 characters.',
        'invalid-credential' ||
        'wrong-password' ||
        'user-not-found' => 'The email or password is incorrect.',
        'too-many-requests' =>
          'Too many attempts. Please wait a while and try again.',
        'network-request-failed' =>
          'Unable to connect. Check your connection and try again.',
        'user-disabled' =>
          'This account is disabled. Please contact the restaurant.',
        'operation-not-allowed' =>
          'This sign-in method is currently unavailable.',
        'requires-recent-login' =>
          'Please log out and sign in again before trying this action.',
        _ => 'We could not complete this action. Please try again.',
      };
    }
    return 'We could not complete this action. Check your connection and try again.';
  }

  @override
  void dispose() {
    _disposed = true;
    _revision++;
    _subscription.cancel();
    super.dispose();
  }
}
