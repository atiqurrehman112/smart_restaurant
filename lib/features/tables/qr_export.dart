import 'package:flutter/services.dart';

Future<void> saveQrPng(Uint8List bytes, String filename) async {
  await const MethodChannel('smart_restaurant/qr_export')
      .invokeMethod<void>('savePng', {'bytes': bytes, 'filename': filename});
}
