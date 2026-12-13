import 'dart:convert';
import 'dart:js_interop';

import 'package:firebase_core/firebase_core.dart';

@JS('smartRestaurantPrepareEmulators')
external JSPromise<JSAny?> _prepare(
  JSString options,
  JSString name,
  JSString host,
);

Future<void> prepareWebEmulators(
  FirebaseOptions options,
  String name,
  String host,
) async {
  await _prepare(
    jsonEncode({
      'apiKey': options.apiKey,
      'appId': options.appId,
      'messagingSenderId': options.messagingSenderId,
      'projectId': options.projectId,
      'authDomain': options.authDomain,
      'storageBucket': options.storageBucket,
    }).toJS,
    name.toJS,
    host.toJS,
  ).toDart;
}
