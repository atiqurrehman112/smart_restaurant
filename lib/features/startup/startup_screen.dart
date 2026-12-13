import 'package:material_ui/material_ui.dart';

import '../../shared/widgets/brand_mark.dart';

class StartupScreen extends StatefulWidget {
  const StartupScreen({
    super.key,
    required this.initialize,
    required this.child,
  });

  final Future<void> Function() initialize;
  final Widget child;

  @override
  State<StartupScreen> createState() => _StartupScreenState();
}

enum _StartupStatus { loading, ready, failed }

class _StartupScreenState extends State<StartupScreen> {
  _StartupStatus _status = _StartupStatus.loading;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      await widget.initialize();
      if (mounted) setState(() => _status = _StartupStatus.ready);
    } catch (_) {
      // Show a safe message without exposing raw configuration errors.
      if (mounted) setState(() => _status = _StartupStatus.failed);
    }
  }

  void _retry() {
    if (_status != _StartupStatus.failed) return;
    setState(() => _status = _StartupStatus.loading);
    _initialize();
  }

  @override
  Widget build(BuildContext context) {
    if (_status == _StartupStatus.ready) return widget.child;

    final failed = _status == _StartupStatus.failed;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const BrandMark(size: 64),
                  const SizedBox(height: 28),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      failed
                          ? 'Unable to start Smart Restaurant'
                          : 'Preparing your welcome…',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (failed) ...[
                    const Text(
                      'We couldn’t prepare the app. Check your connection, '
                      'then try again.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 28),
                    FilledButton.icon(
                      onPressed: _retry,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Try again'),
                    ),
                  ] else ...[
                    const SizedBox(height: 12),
                    const CircularProgressIndicator(
                      semanticsLabel: 'Starting Smart Restaurant',
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
