import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'models/table_models.dart';
import 'qr_export.dart' if (dart.library.js_interop) 'qr_export_web.dart';

class PrintableQrDialog extends StatefulWidget {
  const PrintableQrDialog({
    super.key,
    required this.name,
    required this.table,
    required this.link,
    required this.local,
  });
  final String name, link;
  final RestaurantTable table;
  final bool local;
  @override
  State<PrintableQrDialog> createState() => _PrintableQrDialogState();
}

class _PrintableQrDialogState extends State<PrintableQrDialog> {
  final _print = GlobalKey();
  String? _message;
  bool _saving = false, _copying = false;
  bool _closing = false;
  void _close() {
    if (_closing || _saving || _copying) return;
    _closing = true;
    Navigator.of(context).pop();
  }

  Future<void> _copy() async {
    if (_copying) return;
    setState(() => _copying = true);
    try {
      await Clipboard.setData(ClipboardData(text: widget.link));
      if (mounted) {
        setState(
          () => _message =
              'Invitation link copied. Share it only with intended diners.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _message = 'Clipboard access is unavailable. You can still download the QR PNG.',
        );
      }
    } finally {
      if (mounted) setState(() => _copying = false);
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _message = null;
    });
    try {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final boundary = _print.currentContext?.findRenderObject();
      if (boundary is! RenderRepaintBoundary ||
          !boundary.hasSize ||
          boundary.size.isEmpty ||
          boundary.debugNeedsPaint) {
        setState(
          () => _message =
              'The QR image is still preparing. Please try Download PNG again.',
        );
        return;
      }
      final image = await boundary.toImage(pixelRatio: 3);
      try {
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        if (bytes == null) throw StateError('PNG encoding unavailable.');
        await saveQrPng(
          bytes.buffer.asUint8List(),
          'smart-restaurant-${widget.table.id}.png',
        );
      } finally {
        image.dispose();
      }
      if (mounted) {
        setState(
          () => _message = 'PNG exported to Downloads. Keep the invitation private until printed.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _message = 'PNG export unavailable on this device. Use a supported browser or Android 10+.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = math.min(460.0, MediaQuery.sizeOf(context).width - 32);
    final availableHeight = math.max(
      1.0,
      MediaQuery.sizeOf(context).height -
          MediaQuery.viewInsetsOf(context).vertical -
          32,
    );
    final qrSize = math.min(
      268.0,
      math.min(math.max(1.0, width - 80), availableHeight / 2),
    );
    // QrImageView contains a LayoutBuilder. Avoid AlertDialog's intrinsic pass
    // and bound the QR outside that builder, not only through its size property.
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: SizedBox(
        width: width,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Printable table invitation',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 20),
                    RepaintBoundary(
                      key: _print,
                      child: ColoredBox(
                        color: Colors.white,
                        child: SizedBox(
                          width: qrSize + 32,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: DefaultTextStyle(
                              style: const TextStyle(
                                color: Colors.black,
                                fontSize: 16,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    widget.name,
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    widget.table.label,
                                    style: const TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  SizedBox.square(
                                    dimension: qrSize,
                                    child: QrImageView(
                                      data: widget.link,
                                      size: qrSize,
                                      padding: const EdgeInsets.all(16),
                                      backgroundColor: Colors.white,
                                      semanticsLabel:
                                          '${widget.table.label} invitation QR code',
                                    ),
                                  ),
                                  Text(
                                    widget.local
                                        ? 'DEVELOPMENT · LOCAL ONLY'
                                        : 'Scan. Order. Enjoy.',
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Export now. Closing this dialog discards the private link. Regenerating revokes this invitation and its sessions.',
                    ),
                    if (_message != null)
                      Semantics(liveRegion: true, child: Text(_message!)),
                  ],
                ),
              ),
            ),
            if (_saving) const LinearProgressIndicator(),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  TextButton(
                    onPressed: _saving || _copying ? null : _close,
                    child: const Text('Close'),
                  ),
                  OutlinedButton(
                    onPressed: _saving || _copying ? null : _copy,
                    child: const Text('Copy invitation link'),
                  ),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: Text(_saving ? 'Preparing PNG…' : 'Download PNG'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
