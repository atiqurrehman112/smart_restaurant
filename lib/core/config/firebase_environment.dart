import 'package:flutter/foundation.dart';

class FirebaseEnvironment {
  const FirebaseEnvironment(this.name);

  static const configured = FirebaseEnvironment(
    String.fromEnvironment('FIREBASE_ENV'),
  );
  static const demoProjectId = 'demo-smart-restaurant';

  final String name;
  bool get isEmulator => name == 'emulator';
  String get host => !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? '10.0.2.2'
      : 'localhost';

  void validate() {
    if (name != 'emulator' && name != 'production') {
      throw StateError(
        'Choose FIREBASE_ENV=emulator or production explicitly.',
      );
    }
  }
}
