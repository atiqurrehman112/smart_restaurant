enum AppRole { customer, admin, waiter, kitchen }

class AuthAccount {
  const AuthAccount({
    required this.uid,
    this.email,
    this.displayName,
    this.isAnonymous = false,
    this.emailVerified = false,
    this.claims = const {},
  });

  final String uid;
  final String? email;
  final String? displayName;
  final bool isAnonymous;
  final bool emailVerified;
  // Only Firebase ID token claims populate this map in the real repository.
  final Map<String, dynamic> claims;

  AppRole? get role {
    if (isAnonymous || claims['role'] == null) return AppRole.customer;
    for (final role in AppRole.values) {
      if (role.name == claims['role']) return role;
    }
    return null; // Malformed/unknown privileges fail closed.
  }

  String? get restaurantId => claims['restaurantId'] is String
      ? claims['restaurantId'] as String
      : null;

  bool get hasAccess {
    if (role == null) return false;
    if (role == AppRole.customer) return isAnonymous || emailVerified;
    return !isAnonymous &&
        emailVerified &&
        claims['email_verified'] == true &&
        restaurantId != null &&
        RegExp(r'^[a-zA-Z0-9_-]{1,64}$').hasMatch(restaurantId!);
  }
}

class RegistrationResult {
  const RegistrationResult({
    required this.verificationSent,
    required this.profileSaved,
    required this.nameSaved,
  });
  final bool verificationSent;
  final bool profileSaved;
  final bool nameSaved;
}
