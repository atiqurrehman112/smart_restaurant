import 'package:flutter/foundation.dart';

class FirebaseEnvironment {
  const FirebaseEnvironment(this.name, {this.androidHost = ''});

  static const configured = FirebaseEnvironment(
    String.fromEnvironment('FIREBASE_ENV'),
    androidHost: String.fromEnvironment('ANDROID_EMULATOR_HOST'),
  );
  static const demoProjectId = 'demo-smart-restaurant';

  String get restaurantId => switch (name) {
    'production' => 'smart-restaurant',
    'emulator' => 'smart-restaurant-sample',
    _ => throw StateError('Unknown Firebase environment.'),
  };

  void validateHosting(String origin) {
    if (!isEmulator &&
        !const {
          'https://smart-restaurant-cfc8a.web.app',
          'https://smart-restaurant-cfc8a.firebaseapp.com',
        }.contains(origin)) {
      throw StateError('Configure the verified Hosting origin.');
    }
  }

  final String name;
  final String androidHost;
  bool get isEmulator => name == 'emulator';
  String get host => !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? (androidHost.isEmpty ? '10.0.2.2' : androidHost)
      : 'localhost';

  void validate() {
    if (name != 'emulator' && name != 'production') {
      throw StateError(
        'Choose FIREBASE_ENV=emulator or production explicitly.',
      );
    }
    if (androidHost.isEmpty) return;
    if (!isEmulator ||
        kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android ||
        !_privateHost(androidHost)) {
      throw StateError(
        'Android emulator connections need a private IPv4 address or USB loopback.',
      );
    }
  }

  // Accept only canonical decimal octets. Reject URLs, ports and public hosts.
  static bool _privateHost(String host) {
    if (host == '127.0.0.1') return true;
    final parts = host.split('.');
    if (parts.length != 4 ||
        parts.any(
          (part) =>
              !RegExp(r'^(0|[1-9][0-9]{0,2})$').hasMatch(part) ||
              int.parse(part) > 255,
        )) {
      return false;
    }
    final second = int.parse(parts[1]);
    return parts.first == '10' ||
        (parts.first == '172' && second >= 16 && second <= 31) ||
        (parts.first == '192' && second == 168);
  }
}
