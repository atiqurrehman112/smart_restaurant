import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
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
  bool _saving = false;
  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final boundary =
          _print.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      await saveQrPng(
        bytes!.buffer.asUint8List(),
        'smart-restaurant-${widget.table.id}.png',
      );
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
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Printable table invitation'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          RepaintBoundary(
            key: _print,
            child: ColoredBox(
              color: Colors.white,
              child: SizedBox(
                width: 300,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: DefaultTextStyle(
                    style: const TextStyle(color: Colors.black, fontSize: 16),
                    child: Column(
                      children: [
                        Text(widget.name, textAlign: TextAlign.center),
                        const SizedBox(height: 8),
                        Text(
                          widget.table.label,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        QrImageView(
                          data: widget.link,
                          size: 250,
                          padding: const EdgeInsets.all(16),
                          backgroundColor: Colors.white,
                        ),
                        Text(
                          widget.local
                              ? 'DEVELOPMENT · LOCAL ONLY'
                              : 'Scan. Order. Enjoy.',
                          textAlign: TextAlign.center,
                        ),
                        const Text(
                          'Ordering arrives in Phase 5.',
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
          if (_message != null) Text(_message!),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context),
        child: const Text('Close'),
      ),
      FilledButton(
        onPressed: _saving ? null : _save,
        child: const Text('Download PNG'),
      ),
    ],
  );
}
