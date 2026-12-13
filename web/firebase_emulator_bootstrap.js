// FlutterFire's web plugin waits for Auth restoration inside initializeApp.
// Prepare the same JS Auth instance before that wait, including release builds.
// This function is called ONLY by the explicit Dart emulator configuration.
window.smartRestaurantPrepareEmulators = async function (optionsJson, name, host) {
  const options = JSON.parse(optionsJson);
  if (options.projectId !== 'demo-smart-restaurant' ||
      name !== 'smart-restaurant-development' || host !== 'localhost') {
    throw new Error('Only the local demo Auth emulator is supported here.');
  }
  // FlutterFire includes these nullable keys when checking an existing app.
  options.databaseURL ??= null;
  options.measurementId ??= null;
  // Matches firebase_core_web 4.2.0. Keep synchronized when upgrading FlutterFire.
  const version = '13.3.0';
  const [core, authSdk] = await Promise.all([
    import(`https://www.gstatic.com/firebasejs/${version}/firebase-app.js`),
    import(`https://www.gstatic.com/firebasejs/${version}/firebase-auth.js`),
  ]);
  const app = core.getApps().find(app => app.name === name) ?? core.initializeApp(options, name);
  const auth = authSdk.initializeAuth(app, {
    errorMap: authSdk.debugErrorMap,
    persistence: [authSdk.indexedDBLocalPersistence, authSdk.browserLocalPersistence, authSdk.browserSessionPersistence],
    popupRedirectResolver: authSdk.browserPopupRedirectResolver,
  });
  if (!auth.emulatorConfig) {
    authSdk.connectAuthEmulator(auth, `http://${host}:9099`, { disableWarnings: true });
  }
  if (auth.emulatorConfig?.host !== host || auth.emulatorConfig?.port !== 9099) {
    throw new Error('Auth must be connected to the expected local emulator.');
  }
};
