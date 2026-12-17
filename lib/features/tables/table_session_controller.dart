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
    WidgetsBinding.instance.addObserver(this);
    _authChanged();
    if (repository != null) {
      _timer = Timer.periodic(const Duration(seconds: 30), (_) {
        if (_uid != null && !busy) refresh();
      });
    }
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
  Future<bool>? _refreshing;
  int _serverNow = 0;
  final _elapsed = Stopwatch();
  bool get verified =>
      !busy &&
      status == TableSessionStatus.active &&
      session != null &&
      session!.expiresAt.millisecondsSinceEpoch >
          _serverNow + _elapsed.elapsedMilliseconds;

  void _authChanged() {
    final account = auth.account;
    final next = account?.role == AppRole.customer && account!.hasAccess
        ? account.uid
        : null;
    if (next == _uid) return;
    _deadline?.cancel();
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
    _deadline?.cancel();
    final active = result.session;
    if (active != null && result.status == TableSessionStatus.active) {
      _deadline = Timer(
        Duration(
          milliseconds:
              active.expiresAt.millisecondsSinceEpoch - result.serverNow,
        ),
        () {
          if (_disposed || session?.sessionId != active.sessionId) return;
          status = TableSessionStatus.expired;
          notifyListeners();
          if (!busy) unawaited(refresh());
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
    if (state == AppLifecycleState.resumed) refresh();
  }

  @override
  void dispose() {
    _disposed = true;
    _revision++;
    _timer?.cancel();
    _deadline?.cancel();
    _elapsed.stop();
    auth.removeListener(_authChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
