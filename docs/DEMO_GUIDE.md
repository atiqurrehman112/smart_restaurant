# Local demo and presentation

Use Windows PowerShell from C:\Projects\smart_restaurant. Install Flutter 3.50 with Dart 3.14, Android Studio and SDK, Node with npm, Firebase CLI and Chrome. The Functions runtime target is Node 22. Local tools on this Windows machine use Node 24. Use the project lockfiles.

## Installation and startup

On a fresh checkout run these once. Preserve the generated FlutterFire configuration.

```powershell
Set-Location C:\Projects\smart_restaurant
flutter doctor -v
flutter pub get
npm ci
npm --prefix functions ci
if (!(Test-Path functions/.env.local)) { Copy-Item functions/.env.example functions/.env.local }
```

Terminal A starts the loopback-only emulators. Skip this if the same suite is running.

```powershell
$env:JAVA_HOME = 'C:\Program Files\Android\Android Studio\jbr'
$env:PATH = "$env:JAVA_HOME\bin;$env:PATH"
npm run emulators
```

Terminal B seeds missing records only. These variables apply to this terminal. Use them again in any other terminal that runs local data tools.

```powershell
$env:FIRESTORE_EMULATOR_HOST = '127.0.0.1:8085'
$env:FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099'
npm run seed:tables
npm run seed:menu
npm run seed:hospitality
```

This prepares Smart Restaurant Demo, Table 01–12, eight categories, 24 dishes, ordering settings and a five-stamp Mint drink policy. Existing edits, balances and orders are preserved. Do not reset or restart a populated emulator for a demo. The default start command has no automatic export. Treat local data as temporary unless you have a reviewed backup.

For **new** demo accounts only, set a different local password of at least eight characters for each role. Existing staff can sign in with their own credentials. Do not provision an existing address again.

```powershell
foreach ($role in 'admin','waiter','kitchen') {
  $secret = Read-Host "Local password for $role" -AsSecureString
  try {
    $env:TEST_STAFF_PASSWORD = [Net.NetworkCredential]::new('', $secret).Password
    npm run provision:staff -- --email "$role@example.test" --role $role --restaurant smart-restaurant-sample
    if ($LASTEXITCODE) { throw 'Provisioning failed. Inspect the local account before retrying.' }
  } finally {
    Remove-Item Env:TEST_STAFF_PASSWORD -ErrorAction SilentlyContinue
    $secret.Dispose()
  }
}
```

Run the previews in separate terminals. Web uses localhost, the Android emulator reaches this PC via 10.0.2.2. The QR origin is the same in both builds. Use http://localhost:4000 for the local Emulator UI. Auth runs on 9099, Firestore 8085, Functions 5002 and Storage 9199. Leave all service bindings on loopback.

```powershell
flutter run -d chrome --web-port=5001 --no-web-resources-cdn --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
```
```powershell
flutter run -d emulator-5554 --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
```

## Suggested viva walkthrough

1. Use independent Chrome profiles for administrator, waiter and kitchen. Use Android for the customer. Confirm the LOCAL EMULATORS banner. Create and verify an email account using the Auth emulator action link in the local terminal. A guest can instead link and verify later.
2. As admin choose an unused demo table in Table Management. Generate once, copy the link and save the PNG. Avoid regenerating in-use invitations. In the customer app paste it under Scan QR or scan using the camera. Check table and restaurant before proceeding.
3. Send a water request. Acknowledge and resolve as waiter. Confirm customer updates and kitchen isolation. Add a customized dish, check the quote and place it once. Demonstrate an unavailable item or expired session without losing cart contents.
4. Follow the ticket in each profile. Accept as waiter, start and finish preparation as kitchen, serve as waiter. Record a simulated cash receipt in the local admin demo and complete. Show live notices, timestamps, private review and a qualifying stamp.
5. After five eligible completions, redeem in the wallet. Have a waiter fulfil once. Show the debit and unchanged historical order price. Inspect aggregate feedback and daily metrics as admin. No real payment is collected.
6. Use only designated QA accounts for test automation. The dedicated browser and Android tables retain audited tickets. The hospitality fixture owns a separate UUID restaurant and identities. Cleanup commands in [testing](TESTING_REPORT.md) verify ownership. Never delete demo orders, receipts or ledger entries to reset counters.

See [the user guide](USER_GUIDE.md) for individual screens and [device setup](DEPLOYMENT_GUIDE.md) for real phones.
