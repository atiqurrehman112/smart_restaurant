# Local release candidate and future deployment

**Version 1.0.0-rc.1+9** targets the local demo emulator suite. The Android artifact is a debug APK. The release-mode web bundle is compiled for the emulator backend. Neither is approved for public distribution.

## Build and verify

Start with the [installation steps](DEMO_GUIDE.md). Run from the workspace in PowerShell. Build the normal APK **after** integration tests because they also write a test APK at the same path.

```powershell
flutter build web --no-web-resources-cdn --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
flutter build apk --debug --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
Get-Content build/web/version.json
$apk = 'build/app/outputs/flutter-apk/app-debug.apk'
Get-FileHash $apk -Algorithm SHA256
& C:\Android\Sdk\build-tools\36.0.0\aapt.exe dump badging $apk | Select-String '^package:|^application-label:'
& C:\Android\Sdk\build-tools\36.0.0\apksigner.bat verify --verbose $apk
```

Use build/web as the complete web artifact, including CanvasKit. Firebase web modules still require access to the SDK CDN. If the Windows icon subsetter is specifically blocked, retry the web command with --no-tree-shake-icons. Never disable security controls.

The original serving-dome artwork lives in android/app/src/main/res/drawable/restaurant_mark.xml. From Windows PowerShell run `.\tools\render_brand.ps1` after vector changes. This creates the web icons, favicon, Flutter mark and Android legacy density icons using WPF. Android uses the vector directly for adaptive icons and splash. No third-party logo or additional Flutter dependency is required.

## Android diagnostics

```powershell
$adb = 'C:\Android\Sdk\platform-tools\adb.exe'
& $adb devices -l
& $adb -s emulator-5554 shell getprop sys.boot_completed
& $adb -s emulator-5554 shell service check package
& $adb -s emulator-5554 shell pidof system_server
& $adb -s emulator-5554 shell pm path android
& $adb -s emulator-5554 logcat -b crash -d -t 300 | Select-String 'system_server|AppOps|IntRange|FATAL'
```

Wait for boot value 1, package service found and a framework package path before installing. If the package service is absent, Android cannot install the app yet. Check whether system_server restarts, inspect local crash logs and wait for boot. Reconnect an offline ADB device, then try **Cold Boot Now** through Device Manager after saving work. Do not wipe data, uninstall the user's app, remove the AVD or disable protections. If the service is unavailable again, use a distinct named QA device. Check installed images, existing names and available ports first. The following example uses this PC's installed API 37 image.

```powershell
& C:\Android\Sdk\emulator\emulator.exe -list-avds
& C:\Android\Sdk\cmdline-tools\latest\bin\avdmanager.bat create avd --name SmartRestaurantRCQA --package 'system-images;android-37.0;google_apis_playstore;x86_64' --device pixel_7
& C:\Android\Sdk\emulator\emulator.exe -avd SmartRestaurantRCQA -port 5556 -no-snapshot -no-boot-anim
```

Use emulator-5556 in the commands only when that device passes the same checks. The prior Phase 8 incident included system-process/AppOps errors. Phase 9 did not reproduce the missing package service. A single successful run cannot establish the original root cause or long-term AVD health.

## Physical phone procedure — pending

Prefer a trusted USB cable and a dedicated test phone. Enable developer options and USB debugging, verify the computer's fingerprint on the phone and select its exact serial. Use only demo accounts. A normal emulator APK points at 10.0.2.2, which does not address the PC from a real phone. Build a separate debug variant with Android loopback and forward only the required ports. FlutterFire automatic hostname remapping is disabled for these explicit endpoints.

```powershell
$adb = 'C:\Android\Sdk\platform-tools\adb.exe'
& $adb devices -l
$phone = Read-Host 'Trusted physical device serial'
foreach ($port in 9099,8085,5002,5001) {
  & $adb -s $phone reverse --no-rebind "tcp:$port" "tcp:$port"
  if ($LASTEXITCODE) { throw 'Check device and existing forwarding before proceeding.' }
}
flutter build apk --debug --dart-define=FIREBASE_ENV=emulator --dart-define=ANDROID_EMULATOR_HOST=127.0.0.1 --dart-define=QR_WEB_BASE_URL=http://localhost:5001
& $adb -s $phone install -r build/app/outputs/flutter-apk/app-debug.apk
```

Use an installed application with the same debug signing identity or a separate test phone. If the signature is incompatible, stop and preserve the existing app data. The physical build overwrites the local debug APK output, so rerun the normal build afterwards. The optional 5001 forward is for the phone browser using the PC's local preview. A localhost invitation only works as a browser link under this forwarding arrangement. Never distribute localhost codes to unrelated phones. Use a matching explicit QR_WEB_BASE_URL on both creator and scanner.

For a managed private LAN, the Android build accepts e.g. `--dart-define=ANDROID_EMULATOR_HOST=192.168.1.24` in emulator mode. Use the real PC address and a preapproved private tunnel or host relay restricted to the test phone. Default loopback services are unreachable over LAN without such routing. Public IPs, URLs, ports, leading-zero octets and production overrides are rejected. There is no automatic discovery. Do not open wildcard listeners, forward router ports, expose the emulator UI or use public tunnels. Use USB if restricted routing is unavailable. Browser camera use requires a secure context such as HTTPS or localhost.

On the phone confirm the demo banner, sign-up, verification, guest linking, permission denial and retry, physical printed-code recognition, paste fallback, invitation routing, torch and camera switching where supported. Test background/return, PNG export and gallery permissions, menu customization, table verification, checkout, tracking, notification sounds after user interaction, assistance, paid review eligibility and reward fulfilment with separate staff profiles. Check rotation and expiry. Test disconnect/reconnect without duplicate orders. When finished remove only forwards created here with `& $adb -s $phone reverse --remove tcp:9099` and repeat for the other forwarded ports. Revoke test USB trust.

## Future production checklist — separate approval required

- [ ] Review Firebase billing and quotas for Functions, budgets, least-privilege IAM and incident alerts. Enable only approved Auth providers, authorized domains and email action URLs. Replace emulator-only staff onboarding with a reviewed private process.
- [ ] Validate Firestore rules, composite indexes, backend region, Functions Node runtime and secrets on a separate staging project. Verify staff revocation, concurrency, long-lived traffic, rate limits and recovery. Keep Storage closed until a reviewed policy is necessary. Review App Check enforcement by platform.
- [ ] Define privacy notices, consent, private feedback handling, retention for profiles, order notes, QR references, sessions, immutable financial records and audit logs. Approve backup and restoration tests.
- [ ] Obtain an approved HTTPS domain. Compile with explicit production environment and that exact QR base only after review. Merge a Hosting configuration with public directory build/web, an SPA fallback to /index.html and appropriate HTML/bootstrap cache controls. Preserve FlutterFire and emulator mappings. Verify staging routing, invitation fragments, permissions, reload and rollback. Only after separate authorization select the intended project explicitly, release reviewed rules, indexes and Functions, then publish Hosting. Never publish this demo build.
- [ ] Android currently uses debug signing even in the Gradle release block. Under separate authorization create or obtain a protected upload key, store credentials outside version control, read them from secure Gradle properties, configure release signing with no debug fallback and verify certificate fingerprints. Keep the existing application ID. Validate the signed bundle on physical devices and an internal track before broader rollout.
- [ ] Production FCM is disabled. Treat it as separate opt-in work requiring token lifecycle, background handling, user permissions, privacy and delivery testing. Keep manual payments separate from gateway work.

Further guidance is available in [Flutter Android signing](https://docs.flutter.dev/deployment/android), [Android Debug Bridge](https://developer.android.com/tools/adb), [Firebase Hosting setup](https://firebase.google.com/docs/hosting/quickstart), [Functions setup](https://firebase.google.com/docs/functions/get-started) and [App Check](https://firebase.google.com/docs/app-check).
