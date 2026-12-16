# Phase 11 · Mobile review

This feature branch is for review. The cloud-connected debug APK is intended
for the owner. Do not publish or use it for automated tests. No backend,
database, rules, credentials, dependencies or Firebase settings changed.

## Walkthrough

1. Open Home with and without a table. The original serving dome, a compact
   table indicator, active orders, search and a featured photo lead the page.
   Home, Menu, Scan QR, Cart and Profile remain separate destinations.
2. Choose Waiter, Water, Bill or Other. Without a table the action opens
   Scan QR. With a verified table a sheet preselects the service. Only Other
   accepts a note. Selection alone sends nothing. Submit once and check
   Requests for requested, acknowledged and resolved states. Only pending
   requests offer cancellation. Acknowledgement does not imply arrival.
3. The shared form checks the current session before a new submission, locks
   the payload during an uncertain retry and waits for backend confirmation.
   If the sheet was dismissed, check history before sending another request.
4. Browse the horizontal category list and compact photo rows on a phone.
   Open a dish, choose options and enter notes. The action moves into the
   scrollable layout when space is restricted. Review the cart and receipt,
   follow live progress and open notification preferences. Profile groups
   account actions and links to private feedback and the stamp card.
5. Check mobile staff shortcuts, queue cards, table status, overview metrics
   and service filters with separate accounts. The Kitchen retains its
   restricted ticket view. Admin payment confirmation and QR generation
   retain their existing guards and dialogs.

The changes live in lib/core/theme and lib/features under auth, customer,
catalog, cart, orders, notifications, hospitality, management and tables.
ServiceTiles is shared by Home and the assistance form. The browser check
in tools/phase8_browser_test.mjs now expects resolved customer history
while the waiter active queue empties.

## Reproduce locally

Use installed dependencies from the README. In separate PowerShell terminals
start the local demo and preview from the project root. Use the existing
sample setup in the README for an empty demo.

```powershell
firebase emulators:start --project demo-smart-restaurant --only auth,firestore,storage,functions
```

```powershell
flutter run -d chrome --web-port=5001 --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
flutter run -d emulator-5554 --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
```

For the local comparison run the capture explicitly. The harness renders
390 × 844 guest widgets with fixture data and local fonts. Before and after
images were captured from their respective layouts. The current checkout
only reproduces the redesigned screens. Keep all images under ignored build/.

```powershell
$env:P11_FONTS = Join-Path (Split-Path (Get-Command flutter).Source) 'cache/artifacts/material_fonts'
$env:P11_STAGE = 'after'
flutter test --no-pub test/mobile_capture.dart -r expanded
```

## Validation on 16 December 2026

| Check | Result |
| --- | --- |
| dart format lib test integration_test | 122 files, zero final changes |
| flutter analyze --no-pub | Clean after removing an unused test import and adding braces |
| flutter test --no-pub --concurrency=2 -r expanded | 192 passed including QR dialog tests and 23 new cases in test/mobile_design_test.dart |
| npm run test:security | 92 passed |
| npm run test:http | 96 passed |
| npm run test:vercel | 96 passed |
| node --test test/*.test.mjs | 13 passed |

489 test executions across suites, including overlapping backend coverage.
Widgets covered 320, 375, 390, 768 and 1440 logical pixels for customer and
staff interactions. The 320px service test combined a keyboard inset with
1.45× text scaling. Additional checks covered double taps, identity change,
status updates and replay of the same request after an ambiguous failure.

The emulator web release build and both guarded Chrome workflows passed.
tools/phase7_browser_test.mjs verified four-role processing, tracking and
notifications. tools/phase8_browser_test.mjs verified assistance, reviews,
redemption, fulfilment and notification privacy. Both reported zero rendering
exceptions and zero observed production Firebase requests. The hospitality
run also logged two aborted fetches without failing any assertions. The cause
was not established. The cleanup helper verified fixture ownership before
removing that temporary restaurant. The browser checks used local emulators,
not the deployed service. Physical Android and mobile Safari review remain open.

## Owner review APK

```powershell
flutter build apk --debug --no-pub --dart-define=FIREBASE_ENV=production --dart-define=BACKEND=vercel --dart-define=API_URL=https://smart-restaurant-api-theta.vercel.app --dart-define=QR_WEB_BASE_URL=https://smart-restaurant-cfc8a.web.app
```

Output is build/app/outputs/flutter-apk/app-debug.apk. The QR origin is the
owner-confirmed Firebase Hosting domain. This is debug-signed and connects
to live Firebase and Vercel. Actions can change real records. Review without
submitting live transactions unless explicitly intended. Do not uninstall
an existing app to bypass a signing mismatch. Use a separate test device
if necessary. No merge or deployment is part of this review.
