import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../auth/auth_controller.dart';
import '../auth/models/auth_account.dart';
import '../management/staff_repository.dart';
import 'notification_models.dart';
import 'notification_repository.dart';
import 'notification_transport.dart';

class NotificationController extends ChangeNotifier
    with WidgetsBindingObserver {
  NotificationController({
    required this.auth,
    this.repository,
    this.staff,
    NotificationTransport? transport,
  }) : transport = transport ?? LocalInAppNotificationTransport() {
    auth.addListener(_sync);
    WidgetsBinding.instance.addObserver(this);
    _foreground =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    _sync();
  }
  final AuthController auth;
  final NotificationRepository? repository;
  final StaffRepository? staff;
  final NotificationTransport transport;
  StreamSubscription<NotificationBatch>? _subscription;
  StreamSubscription<Record?>? _membership;
  AuthAccount? _account;
  String? _identity;
  bool _disposed = false, _primed = false;
  bool _allowed = false;
  bool _foreground = true;
  int _revision = 0;
  final _seen = <String>{};
  NotificationBatch? batch;
  OrderNotification? alert;
  String? error;
  bool loading = false, busy = false, banners = true, sound = false;
  int get unread => batch?.unread ?? 0;

  void _sync() {
    final account = auth.account;
    final next = account?.hasAccess == true && !auth.profileFailed
        ? '${account!.uid}:${notificationScope(account)}'
        : null;
    if (next == _identity) return;
    _identity = next;
    _allowed = false;
    _revision++;
    _subscription?.cancel();
    _subscription = null;
    _membership?.cancel();
    _membership = null;
    _account = next == null ? null : account;
    batch = null;
    alert = null;
    error = null;
    _seen.clear();
    _primed = false;
    busy = false;
    banners = true;
    sound = false;
    loading = next != null && repository != null;
    if (_account != null && repository != null) {
      final revision = _revision;
      if (_account!.role == AppRole.customer) {
        _listen(revision);
      } else if (staff != null) {
        _membership = staff!
            .membership(_account!.uid)
            .listen(
              (record) {
                if (_disposed || revision != _revision) return;
                final valid =
                    record?['active'] == true &&
                    record?['role'] == _account!.role!.name &&
                    record?['restaurantId'] == _account!.restaurantId &&
                    record?['version'] == _account!.claims['staffVersion'];
                if (valid) {
                  if (_subscription == null) _listen(revision);
                } else {
                  _denyMembership();
                }
              },
              onError: (_) {
                if (revision == _revision) _denyMembership();
              },
            );
      } else {
        loading = false;
        error = 'Live staff membership is required.';
      }
    }
    if (!_disposed) notifyListeners();
  }

  void _denyMembership() {
    _allowed = false;
    _subscription?.cancel();
    _subscription = null;
    batch = null;
    alert = null;
    _seen.clear();
    _primed = false;
    loading = false;
    error = 'Notifications require live active staff membership.';
    if (!_disposed) notifyListeners();
  }

  void _listen(int revision) {
    _allowed = true;
    loading = true;
    error = null;
    _subscription = repository!
        .watch(_account!)
        .listen(
          (next) {
            if (_disposed || !_allowed || revision != _revision) return;
            batch = next;
            loading = false;
            error = null;
            if (!next.offline) {
              final fresh = next.items
                  .where(
                    (item) => !_seen.contains(item.id) && !next.isRead(item),
                  )
                  .toList();
              if (_primed && fresh.isNotEmpty && _foreground) {
                if (banners) alert = fresh.first;
                transport.foreground(sound: sound).catchError((_) {
                  // Sound is optional; browser autoplay/OS policy must not break inboxes.
                });
              }
              _seen.addAll(next.items.map((item) => item.id));
              if (_seen.length > 200) {
                _seen.removeWhere(
                  (id) => !next.items.any((item) => item.id == id),
                );
              }
              _primed = true;
            }
            notifyListeners();
          },
          onError: (_) {
            if (_disposed || revision != _revision) return;
            batch = null;
            alert = null;
            loading = false;
            error = 'Notifications unavailable. Reconnect and retry; access may have changed.';
            notifyListeners();
          },
        );
  }

  void retry() {
    if (_disposed || _account == null || repository == null) return;
    // Recheck staff membership rather than bypassing a failed/disabled gate.
    final showBanners = banners, playSound = sound;
    _identity = null;
    _sync();
    preferences(showBanners: showBanners, playSound: playSound);
  }

  void preferences({bool? showBanners, bool? playSound}) {
    banners = showBanners ?? banners;
    sound = playSound ?? sound;
    if (!banners) alert = null;
    notifyListeners();
  }

  void dismiss() {
    alert = null;
    notifyListeners();
  }

  Future<bool> mark({String? id}) async {
    if (busy ||
        _account == null ||
        repository == null ||
        batch == null ||
        batch!.offline) {
      return false;
    }
    final revision = _revision, account = _account!;
    busy = true;
    error = null;
    notifyListeners();
    try {
      if (id == null) {
        await repository!.markAllRead(account);
      } else {
        await repository!.markRead(account, id);
      }
      return revision == _revision;
    } catch (_) {
      if (!_disposed && revision == _revision) {
        error = 'Read state was not saved. Reconnect and retry.';
      }
      return false;
    } finally {
      if (!_disposed && revision == _revision) {
        busy = false;
        notifyListeners();
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground && alert != null) dismiss();
  }

  @override
  void dispose() {
    _disposed = true;
    _revision++;
    auth.removeListener(_sync);
    WidgetsBinding.instance.removeObserver(this);
    _subscription?.cancel();
    _membership?.cancel();
    super.dispose();
  }
}

class NotificationScope extends InheritedNotifier<NotificationController> {
  const NotificationScope({
    super.key,
    required NotificationController controller,
    required super.child,
  }) : super(notifier: controller);
  static NotificationController of(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<NotificationScope>()!
      .notifier!;
}
