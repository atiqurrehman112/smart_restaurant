import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/auth_account.dart';
import 'auth_repository.dart';

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository(this._auth, this._firestore);

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  Future<AuthAccount?> _account(User? user, {bool refresh = false}) async {
    if (user == null) return null;
    final token = await user.getIdTokenResult(refresh);
    return AuthAccount(
      uid: user.uid,
      email: user.email,
      displayName: user.displayName,
      isAnonymous: user.isAnonymous,
      emailVerified: user.emailVerified,
      claims: token.claims ?? {},
    );
  }

  @override
  Stream<AuthAccount?> get authChanges =>
      _auth.idTokenChanges().asyncMap(_account);

  @override
  Future<AuthAccount?> currentAccount({bool refresh = false}) async {
    if (refresh) await _auth.currentUser?.reload();
    return _account(_auth.currentUser, refresh: refresh);
  }

  @override
  Future<void> signIn(String email, String password) async {
    await _auth.signInWithEmailAndPassword(email: email, password: password);
  }

  @override
  Future<void> signInGuest() async {
    await _auth.signInAnonymously();
  }

  @override
  Future<RegistrationResult> register(
    String name,
    String email,
    String password,
  ) async {
    final guest = _auth.currentUser;
    final credential = guest?.isAnonymous == true
        ? await guest!.linkWithCredential(
            EmailAuthProvider.credential(email: email, password: password),
          )
        : await _auth.createUserWithEmailAndPassword(
            email: email,
            password: password,
          );
    final user = credential.user!;
    var nameSaved = false;
    var profileSaved = false;
    var verificationSent = false;
    // Auth and Firestore are not one transaction. Keep the created identity and
    // report each partial failure; a later login repairs the profile safely.
    try {
      await user.updateDisplayName(name);
      nameSaved = true;
    } on FirebaseException {
      /* Recovered by profile setup after login. */
    }
    try {
      final account = await _account(user, refresh: true);
      await ensureProfile(account!, displayName: name);
      profileSaved = true;
    } catch (_) {
      /* Recovery UI retries without creating another account. */
    }
    try {
      await user.sendEmailVerification();
      verificationSent = true;
    } on FirebaseException {
      /* Verification screen offers resend. */
    }
    return RegistrationResult(
      verificationSent: verificationSent,
      profileSaved: profileSaved,
      nameSaved: nameSaved,
    );
  }

  @override
  Future<void> signOut() => _auth.signOut();

  @override
  Future<void> resetPassword(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (error) {
      if (error.code != 'user-not-found') rethrow;
    }
  }

  @override
  Future<void> sendVerification() async {
    final user = _auth.currentUser;
    if (user == null || user.isAnonymous) throw StateError('Sign in first.');
    await user.sendEmailVerification();
  }

  @override
  Future<void> ensureProfile(AuthAccount account, {String? displayName}) async {
    final user = _auth.currentUser;
    if (user == null || user.uid != account.uid) {
      throw StateError('The session changed.');
    }
    if (displayName != null && !account.isAnonymous) {
      await user.updateDisplayName(displayName);
    }
    final reference = _firestore.collection('users').doc(account.uid);
    await _firestore
        .runTransaction((transaction) async {
          final snapshot = await transaction.get(reference);
          final existing = snapshot.data();
          final name =
              displayName ??
              existing?['displayName'] as String? ??
              account.displayName ??
              (account.isAnonymous ? 'Guest' : '');
          if (name.trim().isEmpty || name.length > 80) {
            throw StateError('A valid full name is needed.');
          }
          if (!snapshot.exists) {
            transaction.set(reference, {
              'uid': account.uid,
              'displayName': name.trim(),
              'email': account.email,
              'createdAt': FieldValue.serverTimestamp(),
              'updatedAt': FieldValue.serverTimestamp(),
            });
          } else if (existing?['email'] != account.email ||
              (displayName != null &&
                  existing?['displayName'] != name.trim())) {
            transaction.update(reference, {
              'displayName': name.trim(),
              'email': account.email,
              'updatedAt': FieldValue.serverTimestamp(),
            });
          }
        })
        .timeout(const Duration(seconds: 15));
  }
}
