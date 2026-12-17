import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../auth/auth_controller.dart';
import '../auth/models/auth_account.dart';
import '../customer/customer_controller.dart';
import 'data/table_repository.dart';
import 'models/table_models.dart';
import 'pending_qr_store.dart';
import 'qr_codec.dart';

class TableSessionController extends ChangeNotifier
    with WidgetsBindingObserver {
  TableSessionController({
    required this.auth,
    required this.customer,
    required this.codec,
    required this.store,
    this.repository,
    String? initialReference,
  }) {
    pendingReference = initialReference ?? store.read();
    if (pendingReference != null) store.write(pendingReference!);
    auth.addListener(_authChanged);
    _hasCart = customer.cart.items.isNotEmpty;
    customer.cart.addListener(_cartChanged);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
    _authChanged();
  }
  final AuthController auth;
  final CustomerController customer;
  final TableRepository? repository;
  final TableQrCodec codec;
  final PendingQrStore store;
  DiningSession? session;
  TableSessionStatus status = TableSessionStatus.disconnected;
  TableSessionResult? switchRequired;
  String? pendingReference;
  String? error;
  bool busy = false;
  String? _uid;
  bool _disposed = false;
  int _revision = 0;
  Timer? _timer, _deadline;
  Timer? _activity, _throttle;
  bool _sendingActivity = false;
  bool _hasCart = false;
  bool _foreground = true;
  Future<bool>? _refreshing;
  int _serverNow = 0;
  final _elapsed = Stopwatch();
  bool get verified =>
      !busy &&
      status == TableSessionStatus.active &&
      session != null &&
      session!.deadline.millisecondsSinceEpoch >
          _serverNow + _elapsed.elapsedMilliseconds;

  // Successful activity also validates the session. Schedule from that check
  // instead of running a second timer on an unrelated clock.
  void _scheduleValidation() {
    _timer?.cancel();
    if (_disposed || !_foreground || _uid == null || repository == null) return;
    final retry = status == TableSessionStatus.unavailable;
    if (status != TableSessionStatus.active && !retry) return;
    _timer = Timer(Duration(seconds: retry ? 60 : 30), () {
      if (!busy && !_sendingActivity) unawaited(refresh());
    });
  }

  void _cartChanged() {
    final hasCart = customer.cart.items.isNotEmpty;
    final changed = _hasCart != hasCart;
    _hasCart = hasCart;
    // Only a change to the idle policy needs an immediate signal.
    if (changed || hasCart) _queueActivity(cartChanged: changed);
  }

  // Only foreground user input or a cart edit queues a signal. A passive
  // refresh, snapshot, countdown or app resume never renews a session.
  void userInput() => _queueActivity(cartChanged: false);

  void _queueActivity({required bool cartChanged}) {
    final id = session?.sessionId;
    if (_disposed ||
        !_foreground ||
        id == null ||
        status != TableSessionStatus.active ||
        _uid == null ||
        repository == null) {
      return;
    }
    if (!cartChanged &&
        (_throttle?.isActive == true || _activity?.isActive == true)) {
      return;
    }
    _activity?.cancel();
    _activity = Timer(
      cartChanged ? Duration.zero : const Duration(milliseconds: 300),
      () => _sendActivity(id),
    );
  }

  Future<void> _sendActivity(String id) async {
    if (_disposed ||
        id != session?.sessionId ||
        status != TableSessionStatus.active ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    if (_sendingActivity || busy) {
      _activity = Timer(const Duration(seconds: 1), () => _sendActivity(id));
      return;
    }
    final revision = _revision;
    _sendingActivity = true;
    _throttle?.cancel();
    _throttle = Timer(const Duration(seconds: 20), () => _throttle = null);
    try {
      final result = await repository!.recordActivity(
        id,
        hasCart: customer.cart.items.isNotEmpty,
      );
      if (_disposed ||
          revision != _revision ||
          result.session != null && result.session!.sessionId != id) {
        return;
      }
      _apply(result);
      _scheduleValidation();
      notifyListeners();
    } on TableOperationException {
      // Never extend the local deadline on failure or replay a stale touch.
      // The next passive refresh reconciles with the server.
    } finally {
      _sendingActivity = false;
      if (!_disposed &&
          revision == _revision &&
          _foreground &&
          status == TableSessionStatus.active &&
          _timer?.isActive == false) {
        unawaited(refresh());
      }
    }
  }

  void _cancelActivity() {
    _activity?.cancel();
    _throttle?.cancel();
  }

  void _authChanged() {
    final account = auth.account;
    final next = account?.role == AppRole.customer && account!.hasAccess
        ? account.uid
        : null;
    if (next == _uid) return;
    _timer?.cancel();
    _deadline?.cancel();
    _cancelActivity();
    _uid = next;
    _revision++;
    _refreshing = null;
    busy = false;
    session = null;
    error = null;
    status = TableSessionStatus.disconnected;
    switchRequired = null;
    if (next != null) {
      if (pendingReference != null) customer.selectTab(CustomerTab.scan);
      refresh();
    }
    if (!_disposed) notifyListeners();
  }

  void _apply(TableSessionResult result) {
    if (result.session != null && result.session!.uid != _uid) {
      throw const TableOperationException(
        'The session owner could not be verified.',
      );
    }
    if (result.status == TableSessionStatus.active &&
        session?.restaurantId != result.session?.restaurantId &&
        customer.catalogue?.restaurant.id != result.session?.restaurantId) {
      customer.cart.clear();
    }
    if (session?.sessionId != result.session?.sessionId ||
        result.status != TableSessionStatus.active) {
      _cancelActivity();
    }
    _deadline?.cancel();
    final active = result.session;
    if (active != null && result.status == TableSessionStatus.active) {
      _deadline = Timer(
        Duration(
          milliseconds:
              active.deadline.millisecondsSinceEpoch - result.serverNow,
        ),
        () {
          if (_disposed || session?.sessionId != active.sessionId) return;
          // At an idle boundary the server may still find an open bill.
          // Suspend local authorization and let validation decide the status.
          if (active.deadline == active.expiresAt) {
            status = TableSessionStatus.expired;
            notifyListeners();
          }
          if (_foreground && !busy) unawaited(refresh());
        },
      );
    }
    session = result.session;
    status = result.status;
    _serverNow = result.serverNow;
    _elapsed
      ..reset()
      ..start();
  }

  Future<bool> _run(
    Future<TableSessionResult> Function(TableRepository repository) action, {
    bool consuming = false,
  }) async {
    if (busy || _disposed || _uid == null || repository == null) return false;
    final revision = ++_revision;
    busy = true;
    error = null;
    switchRequired = null;
    notifyListeners();
    var success = false;
    try {
      final result = await action(repository!);
      if (_disposed || revision != _revision) return false;
      _apply(result);
      success = true;
      if (consuming) {
        pendingReference = null;
        store.clear();
      }
    } on TableOperationException catch (exception) {
      if (!_disposed && revision == _revision) {
        error = exception.message;
        switchRequired = exception.switchRequired;
        if (switchRequired != null && switchRequired!.session?.uid == _uid) {
          _apply(switchRequired!);
        } else {
          switchRequired = null;
          status = TableSessionStatus.unavailable;
        }
      }
    } catch (_) {
      if (!_disposed && revision == _revision) {
        error = 'Unable to verify the table session. Please retry.';
        status = TableSessionStatus.unavailable;
      }
    }
    if (!_disposed && revision == _revision) {
      busy = false;
      _scheduleValidation();
      notifyListeners();
    }
    return success;
  }

  Future<bool> refresh() {
    // Checkout and assistance must await a periodic validation already in flight.
    // This shares a live request, never a previously cached authorization result.
    if (_refreshing != null) return _refreshing!;
    final request = _run((repository) => repository.validateSession());
    _refreshing = request;
    unawaited(
      request.then((_) {
        if (identical(_refreshing, request)) _refreshing = null;
      }),
    );
    return request;
  }

  Future<bool> connectLink(String link) async {
    if (busy) return false;
    try {
      pendingReference = codec.parse(link);
      store.write(pendingReference!);
    } on FormatException {
      error = 'Invalid QR link. Use the configured restaurant app link, or ask staff for a new QR.';
      notifyListeners();
      return false;
    }
    return connectPending();
  }

  Future<bool> connectPending({bool replace = false}) async {
    final reference = pendingReference;
    if (reference == null) return false;
    final previous = switchRequired?.session?.sessionId;
    return _run(
      (repository) => repository.connect(
        reference,
        replaceSessionId: replace ? previous : null,
        hasCart: customer.cart.items.isNotEmpty,
      ),
      consuming: true,
    );
  }

  Future<bool> endSession() {
    final id = session?.sessionId;
    return id == null
        ? Future.value(false)
        : _run((repository) => repository.end(id));
  }

  void discardPending() {
    pendingReference = null;
    switchRequired = null;
    store.clear();
    error = null;
    notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) {
      if (_uid != null && !busy) unawaited(refresh());
    } else {
      _timer?.cancel();
      _cancelActivity();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _revision++;
    _timer?.cancel();
    _deadline?.cancel();
    _cancelActivity();
    customer.cart.removeListener(_cartChanged);
    _elapsed.stop();
    auth.removeListener(_authChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
