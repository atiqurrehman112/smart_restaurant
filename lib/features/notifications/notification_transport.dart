import 'package:flutter/services.dart';

/// Foreground delivery only. No token registration or network/push SDK exists.
/// A future external transport requires separate production configuration/review.
abstract class NotificationTransport {
  bool get externalPushEnabled;
  Future<void> foreground({required bool sound});
}

class LocalInAppNotificationTransport implements NotificationTransport {
  @override
  bool get externalPushEnabled => false;
  @override
  Future<void> foreground({required bool sound}) async {
    // Opt-in only. Browser/OS autoplay policy may keep this silent.
    if (sound) await SystemSound.play(SystemSoundType.alert);
  }
}
