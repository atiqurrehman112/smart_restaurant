import '../models/auth_account.dart';

abstract class AuthRepository {
  Stream<AuthAccount?> get authChanges;
  Future<AuthAccount?> currentAccount({bool refresh = false});
  Future<void> signIn(String email, String password);
  Future<RegistrationResult> register(
    String name,
    String email,
    String password,
  );
  Future<void> signInGuest();
  Future<void> signOut();
  Future<void> resetPassword(String email);
  Future<void> sendVerification();
  Future<void> ensureProfile(AuthAccount account, {String? displayName});
}
