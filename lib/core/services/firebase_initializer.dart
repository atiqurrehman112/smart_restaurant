import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../../firebase_options.dart';
import '../config/firebase_environment.dart';
import '../config/web_emulator_setup.dart'
    if (dart.library.js_interop) '../config/web_emulator_setup_web.dart';

import 'backend.dart';

class FirebaseServices {
  const FirebaseServices(this.auth, this.firestore, this.functions);
  final FirebaseAuth auth;
  final FirebaseFirestore firestore;
  final Backend functions;
}

FirebaseServices? _services;

Future<FirebaseServices> initializeFirebase() async {
  if (_services != null) return _services!;
  const environment = FirebaseEnvironment.configured;
  environment.validate();
  environment.validateHosting(const String.fromEnvironment('QR_WEB_BASE_URL'));
  final endpoint = backendEndpoint(environment);
  final production = DefaultFirebaseOptions.currentPlatform;
  if (!environment.isEmulator &&
      production.projectId != 'smart-restaurant-cfc8a') {
    throw StateError('Unexpected Firebase project.');
  }
  final name = environment.isEmulator
      ? 'smart-restaurant-development'
      : '[DEFAULT]';
  final options = environment.isEmulator
      ? FirebaseOptions(
          apiKey: 'demo-api-key',
          appId: production.appId,
          messagingSenderId: production.messagingSenderId,
          projectId: FirebaseEnvironment.demoProjectId,
          authDomain: '${FirebaseEnvironment.demoProjectId}.firebaseapp.com',
          storageBucket: '${FirebaseEnvironment.demoProjectId}.appspot.com',
        )
      : production;
  if (environment.isEmulator) {
    await prepareWebEmulators(options, name, environment.host);
  }
  final existing = Firebase.apps.where((app) => app.name == name);
  final app = existing.isNotEmpty
      ? existing.first
      : await Firebase.initializeApp(name: name, options: options);
  if (app.options.projectId != options.projectId) {
    throw StateError('Firebase environment mismatch.');
  }
  final auth = FirebaseAuth.instanceFor(app: app);
  final firestore = FirebaseFirestore.instanceFor(app: app);
  final functions = endpoint == null
      ? FirebaseFunctions.instanceFor(app: app, region: 'us-central1')
      : null;
  // No repository, auth listener, query or write exists before these connections.
  if (environment.isEmulator) {
    // Keep USB reverse-port forwarding on 127.0.0.1, even on Android.
    await auth.useAuthEmulator(
      environment.host,
      9099,
      automaticHostMapping: false,
    );
    firestore.settings = const Settings(persistenceEnabled: false);
    firestore.useFirestoreEmulator(
      environment.host,
      8085,
      automaticHostMapping: false,
    );
    functions?.useFunctionsEmulator(
      environment.host,
      5002,
      automaticHostMapping: false,
    );
  }
  return _services = FirebaseServices(
    auth,
    firestore,
    endpoint == null
        ? CallableBackend(functions!)
        : HttpBackend(
            endpoint,
            () => auth.currentUser?.uid,
            (refresh) async => auth.currentUser?.getIdToken(refresh),
          ),
  );
}
