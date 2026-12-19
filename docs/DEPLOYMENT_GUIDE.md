# Local release candidate and future deployment

## Android signing

Follow [Phase 13 release gates](PHASE_13.md) first. No signing or publication is authorized by this guide.

For the Windows compiler block see the [proposed Linux-only ARM64 build
and local signing procedure](ANDROID_UNSIGNED_CI.md). It replaces the local
compiler check and build step only after approval. Use the key creation and
backup instructions here only with separate owner authorization.

The owner confirmed Phase 11 on physical Android and published the web UI.
Keep `com.smartrestaurant.smart_restaurant`. The project and build helper both target
`1.1.1+12`. Use the existing owner signing identity.
Before using it, confirm code 12 is unused and above any previous distribution.
If a release certificate already exists, **recover it instead of generating a
replacement**. Debug APKs do not establish the release identity.

**Stop before key creation or signing until the owner approves.** This PC
blocked the Flutter ARM64 release compiler through Windows Application Control.
Have the system administrator verify SDK provenance and review the Code
Integrity events, or use a trusted build workstation permitted to run the
official SDK. Do not turn off security controls, rename tools to bypass policy
or add blanket exclusions. Resolve this before bringing a private key to the
build machine. See [test evidence](TESTING_REPORT.md).

For an administrator-approved workstation, use this **compile-only** check
from the repository root before key creation. Use a fresh console with no
signing credentials, a working Android JDK and dependencies from
`flutter pub get`. It compiles Dart and assets for ARM64 without assembling,
signing, installing or launching the app. Stop on any error.

```powershell
$defines = @(
    'FIREBASE_ENV=production',
    'BACKEND=vercel',
    'API_URL=https://smart-restaurant-api-theta.vercel.app',
    'QR_WEB_BASE_URL=https://smart-restaurant-cfc8a.web.app'
) | ForEach-Object { [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($_)) }
Push-Location android
try {
    .\gradlew.bat :app:compileFlutterBuildRelease '-Ptarget-platform=android-arm64' '-Ptree-shake-icons=true' "-Pdart-defines=$($defines -join ',')"
    if ($LASTEXITCODE -ne 0) { throw 'Release compiler check failed.' }
} finally {
    Pop-Location
}
```

### 1. Create the signing identity once, locally

Use a private interactive PowerShell window under the Windows account that
will build the app. Do not use screen sharing, shell tracing, transcription,
chat, project files or command-line password arguments. Choose a long unique
password in a password manager. The PKCS12 container and private key use the
same password. The alias is public. Certificate subject fields are public too.

```powershell
$ErrorActionPreference = 'Stop'
$jdk = 'C:\Program Files\Android\Android Studio\jbr\bin'
$folder = Join-Path $HOME '.smart-restaurant\signing'
$key = Join-Path $folder 'release.p12'
if (Test-Path -LiteralPath $folder) { throw 'Inspect existing signing storage. Never overwrite it.' }
New-Item -ItemType Directory -Path $folder -Force | Out-Null
$sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
icacls.exe $folder /inheritance:r /grant:r "*${sid}:(OI)(CI)F"
if ($LASTEXITCODE -ne 0) { throw 'Cannot secure directory.' }
& "$jdk\keytool.exe" -genkeypair -keystore $key -storetype PKCS12 -alias smart-restaurant-release -keyalg RSA -keysize 3072 -sigalg SHA256withRSA -validity 10950
if ($LASTEXITCODE -ne 0) { throw 'Key creation did not complete.' }
& "$jdk\keytool.exe" -list -v -keystore $key -storetype PKCS12 -alias smart-restaurant-release
```

Answer the prompts directly in keytool. Record the public SHA-256 certificate
fingerprint separately. Never send the key or password. The local path must
be outside the checkout and any synced folder. Keep the disk encrypted.

### 2. Back up before distribution

Continue in the same shell. Connect a private, encrypted removable drive.
Replace E: with the verified drive letter. Use a new destination and compare
file hashes without printing the key. Validate the backup with keytool and
compare its certificate fingerprint to the original.

```powershell
$backup = 'E:\SmartRestaurant-release-11.p12'
[IO.File]::Copy($key, $backup, $false)
if ((Get-FileHash $key).Hash -ne (Get-FileHash $backup).Hash) { throw 'Backup mismatch.' }
& "$jdk\keytool.exe" -list -v -keystore $backup -storetype PKCS12 -alias smart-restaurant-release
if ($LASTEXITCODE -ne 0) { throw 'Backup verification failed.' }
```

Disconnect the drive. Keep a second encrypted offline copy in another secure
location. Keep the recovery password separately. Losing the signing identity
can prevent future updates to sideloaded installations.

### 3. Select a production build

From the reviewed repository root run `flutter pub get --enforce-lockfile`
then `flutter build apk --release --config-only --pub` before credentials
are present. Verify `git diff --exit-code -- pubspec.lock` succeeds. Repeat
that release configuration after any debug build or ordinary pub get so the
local --no-pub helper does not reuse the test plugin registration.
Review the plan with `-Plan`, which neither signs nor builds.
Run only the desired target after approval. ARM64 suits the RMX3830.

```powershell
.\tools\build_android_release.ps1 -Target Arm64 -Plan
.\tools\build_android_release.ps1 -Target Arm64
.\tools\build_android_release.ps1 -Target Universal
.\tools\build_android_release.ps1 -Target Split
.\tools\build_android_release.ps1 -Target Bundle
```

Each build uses a masked local prompt. The helper supplies
`SMART_RESTAURANT_SIGNING_PASSWORD` temporarily to the Flutter/Gradle
process tree, disables Gradle daemon reuse and configuration caching for the
invocation, then clears the variable. A process environment is plaintext in
memory. Use only trusted dependencies and a private Windows account. Do not
use setx, verbose logs, build scans or a persistent environment file.
No password is a Dart define. The app uses these public defines only:

```text
FIREBASE_ENV=production
BACKEND=vercel
API_URL=https://smart-restaurant-api-theta.vercel.app
QR_WEB_BASE_URL=https://smart-restaurant-cfc8a.web.app
```

| Target | Expected file under build/app/outputs |
| --- | --- |
| Arm64 | flutter-apk/app-arm64-v8a-release.apk |
| Universal | flutter-apk/app-release.apk |
| Split | flutter-apk/app-{armeabi-v7a,arm64-v8a,x86_64}-release.apk |
| Bundle | bundle/release/app-release.aab |

Each split is a standalone APK for its ABI. The helper requests the same
version code for local sideloads to avoid Flutter's usual ABI offsets.
Verify it on the actual outputs. Do not upload these APKs together to Play.
The AAB is for future review only. A failed build may leave older outputs.
Keep R8 mapping files privately with the matching successful release.

### 4. Verify and install carefully

Use a fresh output after a successful build. Repeat for every intended APK.
Check the ID, label, version, ABI, absence of the debuggable flag, successful
signature verification and a SHA-256 signer digest matching keytool
(ignore colons and case). File SHA-256 is a separate artifact checksum.

```powershell
$bt = 'C:\Android\Sdk\build-tools\36.0.0'
$apk = 'build\app\outputs\flutter-apk\app-arm64-v8a-release.apk'
$expected = Read-Host 'Public release certificate SHA-256 from keytool'
.\tools\verify_android_release.ps1 -Apk $apk -Abi arm64-v8a -ExpectedSigner $expected
if (!$?) { throw 'Do not install this APK.' }
# Optional independent inspection
& "$bt\apksigner.bat" verify --verbose --print-certs $apk
if ($LASTEXITCODE -ne 0) { throw 'Invalid APK signature.' }
& "$bt\aapt.exe" dump badging $apk | Select-String '^package:|^application-label:|^application-debuggable|^native-code:'
Get-Item $apk | Select-Object Name,Length,LastWriteTime
Get-FileHash $apk -Algorithm SHA256
```

For other APKs change the path and pass `-Abi Universal`, `-Abi armeabi-v7a`
or `-Abi x86_64`. Only use the trusted Android SDK tools. The offline
verification helper checks the proposed version, application ID, architecture
and public signer. It never installs anything.

For an AAB use `jarsigner.exe -verify -verbose -certs` and
`keytool.exe -printcert -jarfile` with the bundle path. Check the signature,
signer and warnings. A self-signed local certificate is not a public trust
chain. Future Play App Signing may have a different distribution certificate
from the upload key. Review Firebase certificate restrictions separately
before any future registration changes. Never install an AAB directly.

**Existing debug installs cannot be updated with a differently signed
release APK.** Use a separate clean device first. On the same phone, link any
anonymous identity, verify recovery access and settle outstanding requests.
Uninstalling can erase local data, pending recovery metadata and anonymous
access. Only the owner can decide to remove the previous app manually.
Do not force replacements, downgrade version codes or wipe a device.

```powershell
$adb = 'C:\Android\Sdk\platform-tools\adb.exe'
& $adb devices -l
$phone = Read-Host 'Approved device serial'
& $adb -s $phone shell getprop ro.product.cpu.abilist
& $adb -s $phone shell pm path com.smartrestaurant.smart_restaurant
# Only after confirming the device, signature and absence of an existing app
& $adb -s $phone install $apk
```

Use `install -r` only for an approved update with a compatible signing
certificate and version. Verify the signed release on hardware before
distribution. Production builds connect to live services. Do not create
test orders or change live data without approval.

References: [Flutter Android release](https://docs.flutter.dev/deployment/android),
[Android signing](https://developer.android.com/studio/publish/app-signing),
[Java keytool](https://docs.oracle.com/en/java/javase/21/docs/specs/man/keytool.html).

## Historical Phase 9 emulator release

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

## Physical Android validation and repeat procedure

On 15 December 2026 the user confirmed that version 1.0.0-rc.1+9 worked on
RMX3830, Android 15 (API 35, ARM64), through USB ADB reverse to local Firebase
emulators. The user also reported all earlier final manual tests passed.
The instructions below are for repeat testing. Individual checks were not
reported separately. See [the evidence and limitations](TESTING_REPORT.md).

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

## Production rollout plan

**Historical Phase 9 proposal.** Do not follow the Blaze or Functions deployment steps below on the free-cloud branch. Use [Phase 10B production setup](PRODUCTION_SETUP.md) and the existing Android signing guidance. No deployment is approved.

**Planning only.** The user must approve billing separately before any billing
change and approve the target, release and deployment window before any
production changes. No live action is authorized by this guide. Never publish
the current emulator artifacts. Record who approved each step and when.

### 1. Confirm scope and cost controls

Confirm ownership of the existing Firebase project `smart-restaurant-cfc8a`,
Android package `com.smartrestaurant.smart_restaurant`, registered web app,
restaurant, DNS zone and support mailbox. Inventory existing providers,
database region, live rules, indexes, data and billing status before changing
anything. Keep the current generated registrations. Define a rollback owner
and an approved staging environment isolated from live data.

Deploying [Cloud Functions requires Blaze](https://firebase.google.com/docs/functions/get-started).
If an upgrade is required, obtain approval for the billing account and monthly
budget before linking it. Estimate Firestore listener reads, writes, Functions
invocations, build artifacts and Hosting transfer. Configure [budget alerts](https://firebase.google.com/docs/projects/billing/avoid-surprise-bills)
at 50%, 80% and 100% or agreed thresholds. Alerts alone do not stop spending.
Review instance limits, quotas and an escalation procedure for unexpected usage.

### 2. Prepare production access and data

Assign least-privilege IAM roles and require strong authentication for project
operators. Separate deployer and runtime permissions. Store server secrets in
a managed secret store. Keep signing material and service account keys out of
Flutter, Git and web assets. Approve privacy notices, retention, backups and
a restore drill covering orders, payments, feedback and immutable ledgers.

Before rollout, replace or explicitly configure the catalogue default
`smart-restaurant-sample` for the approved restaurant ID. Prepare reviewed
restaurant, timezone, currency, menu, table and reward records through a
trusted production process. Never import emulator records or run demo seeds
against production. Design and test a private owner bootstrap and staff
invitation process. The current invitation callable is emulator-only. Require
verified identities, matching role/restaurant/version claims and active
membership. Check revocation with an old token before accepting live orders.

### 3. Configure authentication and real email

Enable Email/Password and Anonymous Authentication for guest dining. Restrict
authorized domains and action redirects to reviewed origins. Configure the
sender, support address, language, verification and reset templates. The app
already calls [sendEmailVerification](https://firebase.google.com/docs/auth/flutter/manage-users).
Use a controlled real mailbox in approved staging. Register, confirm access
remains restricted, open the received link, reload the identity and refresh
the token or sign in again. Verify access and profile recovery. Test expired
and reused links, resend limits, password reset, guest linking with unchanged
UID and the existing-email collision path. Repeat with an approved pilot
account after release. Never log action codes or use emulator verification
shortcuts for live accounts.

### 4. Validate and release the backend

Run the isolated test suite first. Review Firestore and Storage rules,
composite indexes, the Node.js 22 runtime and the client/server region
`us-central1`. Keep Storage deny-all. Check cross-user and restaurant denial,
disabled staff, server repricing, idempotency, payment and reward races.
Plan [App Check](https://firebase.google.com/docs/app-check/flutter/default-providers)
for Android and web, integrate and test both clients, monitor valid traffic
and then enforce on supported services and callable endpoints in stages.

Rehearse in staging. After production approval, explicitly select the verified
project for every release operation. Create required indexes and wait for
readiness. Apply reviewed compatible rules and Functions before exposing new
clients. Verify access-denial probes, logs, rate limits and a controlled
transaction. Keep previous compatible rules and Functions revisions available.

### 5. Set up HTTPS Hosting and table invitations

Choose one permanent customer URL, for example `https://order.example.com`
as a placeholder. Configure [Firebase Hosting](https://firebase.google.com/docs/hosting/quickstart)
in firebase.json while preserving existing FlutterFire and emulator entries.
Serve only `build/web`, use an SPA fallback to `/index.html` and revalidate
HTML and bootstrap files on reload. Verify [domain ownership, DNS and TLS](https://firebase.google.com/docs/hosting/custom-domain).
Confirm that redirects preserve the invitation fragment. Restrict Auth action
links to the final approved domain.

Both builds and the admin QR generator must agree on the same HTTPS origin
and path. The format is `https://order.example.com/#/table/v1/<43-character-reference>`.
Only use real generated references for authorized tables. Test direct opening,
guest sign-in, paste, camera scanning, table identity, expiry and revocation
before printing a batch. Do not rotate occupied tables during the cutover.
Regeneration invalidates old invitations and sessions.

### 6. Android signing

Use the [Android signing procedure](#android-signing) above.

### 7. Pilot, monitor and roll back

After explicit go-live approval publish only the verified Hosting bundle and
limit Android distribution to the pilot group. Check real email delivery,
HTTPS table links, camera permission recovery, a full authorized dining
workflow, notification privacy, assistance, reviews and stamp accounting.
Verify the previous manual results again on the signed build. Monitor errors,
duplicate submissions, payment reconciliation, latency and spend before
gradually widening access.

If a critical check fails, pause ordering and Android rollout, restore the
last compatible Hosting and backend revisions and reconcile outstanding
transactions. Android fixes require a higher version code. Preserve live
receipts, orders and ledgers. Production FCM, online payments and new Storage
access remain outside this rollout.
