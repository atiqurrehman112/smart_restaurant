import '../../shared/display_time.dart';

import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/theme/app_theme.dart';
import '../customer/customer_controller.dart';
import '../customer/customer_scope.dart';
import 'table_scope.dart';
import 'models/table_models.dart';

class TableSessionBanner extends StatelessWidget {
  const TableSessionBanner({super.key});
  @override
  Widget build(BuildContext context) {
    final tables = TableScope.of(context);
    final active = tables.verified;
    final color = active ? const Color(0xff91dab6) : AppTheme.gold;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        borderRadius: BorderRadius.circular(14),
        color: color.withValues(alpha: .075),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => CustomerScope.of(context).selectTab(CustomerTab.scan),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              children: [
                Icon(
                  active
                      ? Icons.verified_outlined
                      : Icons.qr_code_scanner_rounded,
                  size: 21,
                  color: color,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    active
                        ? '${tables.session!.restaurantName} \u00b7 ${tables.session!.tableLabel}'
                        : tables.busy
                        ? 'Checking table session...'
                        : tables.status.name == 'disconnected'
                        ? 'Connect a table'
                        : 'Connect a table \u00b7 ${tables.status.name}',
                    style: TextStyle(color: color, fontWeight: FontWeight.w600),
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppTheme.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ScanTablePage extends StatefulWidget {
  const ScanTablePage({super.key});
  @override
  State<ScanTablePage> createState() => _ScanTablePageState();
}

class _ScanTablePageState extends State<ScanTablePage>
    with WidgetsBindingObserver {
  final _link = TextEditingController();
  MobileScannerController? _camera;
  String? _cameraError;
  String? _lastScan;
  DateTime? _lastTime;
  bool _processing = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  Future<void> _stop() async {
    final camera = _camera;
    if (camera == null) return;
    _camera = null;
    if (mounted) setState(() {});
    await camera.dispose();
  }

  Future<void> _start() async {
    if (_camera != null) return;
    // A manual restart is a new attempt; the previous controller has stopped.
    _lastScan = null;
    _lastTime = null;
    final camera = MobileScannerController(
      autoStart: false,
      formats: const [BarcodeFormat.qrCode],
      detectionSpeed: DetectionSpeed.normal,
      detectionTimeoutMs: 800,
    );
    setState(() {
      _camera = camera;
      _cameraError = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || _camera != camera) return;
      try {
        await camera.start();
      } on MobileScannerException catch (error) {
        if (mounted && _camera == camera) {
          setState(() => _cameraError = cameraMessage(error.errorCode));
        }
      } catch (_) {
        if (mounted && _camera == camera) {
          setState(
            () => _cameraError = cameraMessage(
              MobileScannerErrorCode.genericError,
            ),
          );
        }
      }
    });
  }

  Future<void> _connect({String? scanned, bool pending = false}) async {
    final tables = TableScope.of(context);
    if (_processing || tables.busy) return;
    if (scanned != null) {
      final now = DateTime.now();
      if (scanned == _lastScan &&
          _lastTime != null &&
          now.difference(_lastTime!).inSeconds < 3) {
        return;
      }
      _lastScan = scanned;
      _lastTime = now;
    }
    _processing = true;
    try {
      await _stop();
      if (!mounted) return;
      if (pending) {
        await tables.connectPending();
      } else {
        await tables.connectLink(scanned ?? _link.text);
      }
      if (!mounted || tables.switchRequired == null) return;
      final previous = tables.switchRequired!.session!;
      final replace = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Switch your table?'),
          content: Text(
            'You are connected to ${previous.restaurantName}, ${previous.tableLabel}. '
            'Replacing this session disconnects the previous table. Your local cart is kept within the sample restaurant; changing restaurants clears it.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep current table'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Switch table'),
            ),
          ],
        ),
      );
      if (replace == true && mounted) {
        await tables.connectPending(replace: true);
      }
    } finally {
      _processing = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The initial permission prompt briefly makes the app inactive. Keep its
    // controller alive until that prompt completes; release it on real background.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached ||
        (state == AppLifecycleState.inactive &&
            _camera?.value.hasCameraPermission == true)) {
      _stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _camera?.dispose();
    _link.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tables = TableScope.of(context);
    final session = tables.session;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Connect to your table',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 12),
            const Text(
              'Scan the restaurant’s table QR or paste its invitation link. A QR identifies a table; it does not prove physical presence.',
            ),
            const SizedBox(height: 24),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      tables.verified
                          ? 'Active table session'
                          : 'Session: ${tables.status.name}',
                      style: const TextStyle(color: AppTheme.gold),
                    ),
                    if (session != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        '${session.restaurantName} · ${session.tableLabel}',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      if (tables.status == TableSessionStatus.active) ...[
                        Text(
                          'Session ends by ${displayTime(session.expiresAt)}',
                        ),
                        const Text(
                          'Idle limit: 10 minutes, or 15 with an unsubmitted cart. Open orders stay protected.',
                        ),
                      ] else if (tables.status == TableSessionStatus.expired)
                        const Text(
                          'Scan the current table QR again. Your cart and previous orders are safe.',
                        ),
                    ],
                    const SizedBox(height: 12),
                    const Text(
                      'Session status is checked with the server. Browsing and your local cart remain available without a session.',
                    ),
                    if (tables.error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(tables.error!),
                      ),
                    if (tables.busy)
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        FilledButton(
                          onPressed: () => CustomerScope.of(context).browse(),
                          child: const Text('Explore Menu'),
                        ),
                        if (tables.verified)
                          TextButton(
                            onPressed: () =>
                                Navigator.of(context).pushNamed('/assistance'),
                            child: const Text('Waiter assistance'),
                          ),
                        TextButton(
                          onPressed: tables.busy ? null : tables.refresh,
                          child: const Text('Refresh session'),
                        ),
                        if (session != null &&
                            tables.status != TableSessionStatus.disconnected)
                          TextButton(
                            onPressed: tables.busy ? null : tables.endSession,
                            child: const Text('End Session'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            if (!tables.codec.configured)
              const Text(
                'QR links are not configured. Launch with an explicit QR_WEB_BASE_URL. Camera and pasted links are disabled.',
              ),
            if (tables.codec.configured && tables.codec.localOnly)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text(
                  'DEVELOPMENT LINK · Local computer / configured development network only.',
                ),
              ),
            if (tables.pendingReference != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      const Text(
                        'A table invitation is ready. Connect only if this is your intended dining table.',
                      ),
                      FilledButton(
                        onPressed: tables.busy
                            ? null
                            : () => _connect(pending: true),
                        child: const Text('Connect pending invitation'),
                      ),
                      TextButton(
                        onPressed: tables.discardPending,
                        child: const Text('Discard invitation'),
                      ),
                    ],
                  ),
                ),
              ),
            if (_camera != null) ...[
              SizedBox(
                height: 320,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: MobileScanner(
                    controller: _camera,
                    onDetect: (capture) {
                      final raw = capture.barcodes
                          .map((b) => b.rawValue)
                          .whereType<String>()
                          .firstOrNull;
                      if (raw != null) _connect(scanned: raw);
                    },
                    errorBuilder: (context, error) =>
                        CameraFallback(message: cameraMessage(error.errorCode)),
                    overlayBuilder: (context, constraints) => Center(
                      child: Container(
                        width: 220,
                        height: 220,
                        decoration: BoxDecoration(
                          border: Border.all(color: AppTheme.gold, width: 3),
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              ValueListenableBuilder<MobileScannerState>(
                valueListenable: _camera!,
                builder: (context, state, _) => Wrap(
                  alignment: WrapAlignment.center,
                  children: [
                    if (state.torchState != TorchState.unavailable)
                      IconButton(
                        tooltip: 'Toggle flashlight',
                        onPressed: () => _camera?.toggleTorch(),
                        icon: const Icon(Icons.flashlight_on_outlined),
                      ),
                    if ((state.availableCameras ?? 0) > 1)
                      IconButton(
                        tooltip: 'Switch camera',
                        onPressed: () => _camera?.switchCamera(),
                        icon: const Icon(Icons.cameraswitch_outlined),
                      ),
                    TextButton(
                      onPressed: _stop,
                      child: const Text('Stop camera'),
                    ),
                  ],
                ),
              ),
            ] else
              OutlinedButton.icon(
                onPressed: tables.codec.configured && !tables.busy
                    ? _start
                    : null,
                icon: const Icon(Icons.camera_alt_outlined),
                label: const Text('Start camera'),
              ),
            if (_cameraError != null && _camera?.value.error == null)
              CameraFallback(message: _cameraError!),
            const SizedBox(height: 24),
            TextField(
              controller: _link,
              maxLength: 1024,
              autocorrect: false,
              enableSuggestions: false,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'Table QR link',
                hintText: 'Paste the restaurant invitation link',
              ),
              onSubmitted: (_) {
                if (tables.codec.configured) _connect();
              },
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: tables.codec.configured && !tables.busy
                  ? () => _connect()
                  : null,
              child: const Text('Validate table link'),
            ),
          ],
        ),
      ),
    );
  }
}

String cameraMessage(MobileScannerErrorCode code) =>
    code == MobileScannerErrorCode.permissionDenied
    ? 'Camera permission denied. Allow camera access in device/browser settings, or paste a table link below.'
    : 'Camera unavailable. Web cameras require HTTPS or localhost and a supported browser. You can paste a table link below.';

class CameraFallback extends StatelessWidget {
  const CameraFallback({super.key, required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(24),
    child: Center(child: Text(message, textAlign: TextAlign.center)),
  );
}
