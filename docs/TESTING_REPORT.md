# Phase 13 follow-up | Conversational references

| Final local check | Passed |
| --- | ---: |
| Flutter in Chrome WebAssembly, full suite | 247 |
| Chrome JavaScript, conversation, meal, waiter, cart and table suites | 82 |
| Node regressions, including intercepted Groq calls | 37 |
| Isolated Firebase security and callable tests | 101 |
| Express with emulators | 105 |
| Vercel entry point with emulators | 105 |

All six final runs passed. The 677 executions include overlapping tests.
Dart formatting checked 139 files with zero changes. Flutter analysis found
no issues. Both browser runs used an isolated copy with local CanvasKit.
SHA-256 matched 137 checked project sources, tests and package files.
The native Windows runner was not retried after the documented application
control block. No Windows policies changed.

We replayed the reported spicy dinner and drink under Rs. 1,500 followed
by the five customer messages below. The wording comes from the issue
report. No production transcript, private credentials or live menu were
retrieved. The expected names and prices refer to the local 24-item fixture.

| Message | Required behavior |
| --- | --- |
| is this high protein | Keep Penne Arrabbiata and Mint Lemonade. Explain missing protein instead of claiming a classification. |
| what about its calories | Keep the same pair. Identify the missing facts without giving an estimate. |
| you suggested me before | Show the original selection at PKR 1,250. |
| make it cheaper | Show Daal Makhani and Mint Lemonade at PKR 900. Every option must cost less than the original. |
| replace the drink | Keep Daal Makhani and substitute Mango Lassi for a total of PKR 950. Keep the original PKR 1,500 ceiling. |

The same assertions run against simulated Groq plans, unavailability,
cooldown and legacy clarification. Node tests check the outgoing focus,
the response contract and rejection of unsafe model output using an
intercepted provider call. The Firebase emulators keep Groq disabled.
Other cases include typos, Urdu, Roman Urdu, previously viewed cards,
three-course substitutions, selected sizes, stale replies and menu updates.

The first full browser pass exposed two failed interactions. After adding
a drink, the cart confirmation intercepted the next Send tap on 320 and
1280 px layouts. Typing now clears the panel's temporary feedback. The
regression checks the hit target, verifies the drink price in the reply
and confirms that asking the question leaves the cart total unchanged.

This is local evidence. Live model phrasing, production menu contents,
physical devices and the hosted chat still require owner review. No APK
or cloud release was created.

# Phase 13 follow-up | Meal combinations

| Local validation | Passed |
| --- | ---: |
| Full Flutter suite in Chrome WebAssembly | 236 |
| Chrome JavaScript meal, waiter, cart and table regressions | 71 |
| Node regressions | 35 |
| Firebase security and callable emulators | 101 |
| Express with emulators | 105 |
| Vercel entry point with emulators | 105 |

All six final runs passed. These 653 executions include repeated coverage
across transports. The first full browser run passed 235 checks and exposed
an Android-only host expectation. The corrected test requires localhost
on Web, rejects Android host overrides in browsers and keeps the native
assertions. Firebase configuration is unchanged.

The previous single-dish search could accept Groq's interpretation and
still find no dish satisfying both the main and drink terms. The new
regression uses the project's 24-item, eight-category seed catalogue
through a test menu stream. No production records are copied.

| Conversation or action | Check |
| --- | --- |
| A spicy dinner with a drink under Rs. 1500 | Penne Arrabbiata at PKR 950 plus Mint Lemonade at PKR 300 totals PKR 1,250. The pasta description mentions chilli. Sold-out Peach Iced Tea is excluded. |
| Doosra wala dikhao | The second combination retains its original dish and option IDs. |
| Suggest something else | Previously dismissed combinations stay out of the shortlist. The total ceiling remains in effect. |
| Add fries | Keep the drink, include the side and only suggest affordable combinations. Label uncertain spice levels. |
| Under Rs. 1,600 | The same pasta and lemonade can now include House Seasoned Fries at PKR 350. |
| Price and availability changes | Recalculate totals from current records. Remove over-budget, archived, unavailable, foreign or cached options. |
| Cart | Add one item or one of each. Reject stale-menu and over-limit merges without partially changing the cart. |

The expected prices above apply to the test catalogue. Restaurant edits can
change live results. Additional nutrient values used in tests are synthetic
inputs for arithmetic and missing-value cases, never published nutrition.

The provider tests used mocked Groq output. The loopback HTTP test checked
the structured meal, budget and privacy-safe log fields. Emulator requests
used the provider-disabled path. Flutter tests also supplied a legacy
single filter and simulated a provider limit. No credentials, production
data, hosted API calls, live web deployment or APK build were needed.

Windows Code Integrity blocked the native Flutter test runner before either
focused suite could load. The Windows policy was left in place. Browser tests
used a disposable directory with local CanvasKit. SHA-256 matched all 132
checked client sources, test inputs and package files against the workspace.
Formatting covered 134 Dart files and Flutter analysis reported no issues.

# Phase 13 follow-up | Contextual shortlist and reply language

Local checks passed on Windows. Dart formatting left all 130 files unchanged
and Flutter analysis reported no issues. The browser copy matched all 115
checked client, dependency and test files by SHA-256.

| Check | Passed |
| --- | ---: |
| Flutter unit and widget suite | 223 |
| Chrome JavaScript, waiter and table widgets | 43 |
| Chrome WebAssembly, waiter and table widgets | 43 |
| Node, including the loopback provider contract | 34 |
| Isolated Firebase security and callables | 101 |
| Local Express with Firebase emulators | 105 |
| Local Vercel entry with Firebase emulators | 105 |

**654 passing executions** include repeated scenarios across browsers and
backend adapters. Focused reruns and previous checkpoints are excluded.

The 375-pixel regression starts with 22 eligible fixture dishes, a higher-priced
popular item and a sold-out item. It checks visible text, the active card ID
and remaining choices after each message. These names and prices are local
test inputs only.

| Customer action | Expected result |
| --- | --- |
| Under Rs. 1000 | PKR 1,000 ceiling, first card of four, dish 1 |
| Doosra wala dikhao | Roman Urdu response, dish 2 at PKR 420, missing nutrition explicitly identified |
| Suggest something else | English answer offering dish 3, no dish 1 or 2 |
| Discover more | Next four choices, dishes 7–10 |
| Kuch aur suggest karo | Roman Urdu answer offering dish 8 |

The exact sequence used no remote calls. Tests also inserted an earlier
menu item between questions, removed the referenced item, paged through
all 22 unique dishes, checked manual carousel selections, and repeated
follow-ups after both provider and fallback responses.

The Node test sent four turns through the loopback Express endpoint with a
mocked token verifier and mocked Groq responses. It checked the actual parsed
intent, constraints, position, localized question and logged state. A fifth
call with the provider disabled returned unavailable with no upstream send.
The separate emulator suites used real emulator authentication and no Groq.
No historical production response can be attributed from HTTP status alone.

No APK, live inference, production data access, deployment or physical-device
test was part of this run. The hosted model's phrasing and uncommon language
variants still need manual review after approval.

# Phase 13 follow-up | Chat limits, recommendations and table traffic

This patch follows the 1.1.0+11 source release. Test counts overlap across
transports and exclude older reports, exploratory failures and focused reruns.

| Local check | Passed |
| --- | ---: |
| Flutter unit and widget suite | 217 |
| Node application and release guards | 33 |
| Firebase security and callable emulators | 100 |
| Local Express against emulators | 104 |
| Local Vercel entry against emulators | 104 |
| Additional isolated Firestore quota contention test | 1 |
| Chrome JavaScript, chat and table tests | 37 |
| Chrome WebAssembly, chat and table tests | 37 |

**633 passing executions** include 74 browser reruns.
The format check covered 130 Dart files with zero changes. Flutter analysis
reported no issues. The initial disposable Chrome copy had one stale test
expecting “kuch sasta” to use Groq. The corrected test checks local price
sorting with no provider call, then sends a separate question to exercise
the mocked provider limit. SHA-256 matched across 115 client and test inputs
in the fresh browser copy. The chat layout tests cover widths of 320, 375,
390, 768 and 1440 logical pixels.

The first three backend runs used the same 100 shared scenarios. The
contention test was added afterward and run separately. To repeat just
that test with the other emulators stopped, use the following command.

```powershell
firebase --config firebase.test.json emulators:exec --project demo-smart-restaurant-tests --only firestore "node --test test/firebase/waiter_quota.test.mjs"
```

Two concurrent reservations competed for slot eight. Only one succeeded.
The emulator persisted measured token usage and a shared cooldown.
Eight consecutive mocked Groq responses used 480 tokens each in the fixture.
The ninth request was denied locally. In each isolated API adapter, the
provider was disabled. Eight valid turns reached the fallback, the ninth
hit the per-user limit and another UID could still chat. Advancing the
fixture window restored access. Both HTTP logs recorded an app-sourced 429.
Mocking a separate Groq 429 produced a provider cooldown without a second send.

Flutter tests exercised English and Roman Urdu greetings, follow-up questions,
comparisons, explicit exclusions, unknown nutrition, live availability, prices
and cart interaction. A simulated two-minute disconnected interval made zero
additional validation requests. Input deferred the next passive check, resume
validated once and a revoked response stopped polling immediately.

These checks do not measure live Groq model quality or remaining account
allowances. No production calls, deployment, signing or device installation
were needed. See [quota policy and rollout](PHASE_13.md#groq-boundary-and-cost-controls).

# Phase 13 | Conversational Smart AI Waiter, 1.1.0+11

Local Windows results for the conversational update follow. The scenarios
overlap across adapters and browser targets. Earlier reports below describe
separate checkpoints and are excluded from this run.

| Check | Result |
| --- | --- |
| Dart formatting and analysis | 129 files unchanged, no analyzer issues |
| Flutter VM | 212 passed |
| Node top-level tests | 30 passed |
| Firebase security and callable emulators | 100 passed |
| Express API with isolated emulators | 104 passed |
| Local Vercel entry with isolated emulators | 104 passed |
| Chrome JavaScript, chat and table widgets | 32 passed |
| Chrome WebAssembly, chat and table widgets | 32 passed |

**614 passing executions** include 64 browser reruns. The Chrome harness
used the existing local CanvasKit assets in a disposable client copy.
SHA-256 matched for all 114 checked inputs across lib, test helpers, both
target suites, pubspec and the lockfile.

The 550 core executions cover the legacy and conversational contracts,
validation of recent turns and localized questions, quota handling, rejection
of fabricated facts, comparison using published values, live price changes,
cart quantities, sizing and availability. The chat tests exercise 320, 375,
390, 768 and 1440 logical pixels, a simulated keyboard, a minimized in-flight
request, close and reset, stale responses, user changes and restaurant changes.
An initial test fixture could not close an unobserved stream or subscribe
again after switching customers. Using a broadcast fake and supplying the
second menu snapshot fixed the harness. The production stream was unchanged.

Use the [local commands](PHASE_13.md#local-validation) and browser procedure
below. Groq requests were mocked. The Firebase tests used disposable
emulators and verified that chat cannot invoke Groq there. No live Groq
quality, production service, physical-device or signed upgrade check is
claimed. No release build or deployment was requested for this update.

# Phase 13 | Inactivity correction for 1.1.0+11

Local regression results for the timeout change follow. These supersede the
earlier counts for the affected suites. Do not add them to the baseline below.

| Check | Result |
| --- | --- |
| Dart format check and Flutter analysis | 127 files unchanged, no issues |
| Flutter VM | 209 passed |
| Node top-level tests | 28 passed |
| Table functions, commerce and hospitality on Firebase callables | 45 passed |
| Same three emulator suites through local Express | 45 passed |
| Same suites through local Vercel entry with require(ESM) disabled | 45 passed |

372 passing executions include the same 45 scenarios through three adapters.
Tests used isolated emulator records and simulated elapsed time. They covered
idle boundaries, old records, passive checks, foreground activity, cart changes,
shared tables, open and paid orders, expiry before checkout, stale quote denial,
QR re-entry, rotation and dashboard refresh. The dashboard widget test used a
fake repository. Separate emulator tests checked actual occupancy transactions.
No hosted, physical-device, signed-build or live QR checks were run for this fix.

# Phase 13 | Earlier release candidate 1.1.0+11

Local Windows validation used the [Phase 13 commands](PHASE_13.md#local-validation).
Counts below include repeated scenarios on different adapters.

| Check | Result |
| --- | --- |
| Formatting and analysis | 127 Dart files unchanged, no analyzer issues |
| Flutter VM | 205 passed |
| Node | 26 passed, including mocked Groq requests, opt-in, malformed output and counters |
| Isolated Firebase security and callable suite | 96 passed |
| Standalone Express with local Auth and Firestore | 100 passed |
| Vercel entry with local emulators | 100 passed |
| Chrome JS widget checks | 26 passed across Smart Waiter and table suites |
| Chrome WebAssembly widget checks | The same 26 passed in Wasm mode |
| Release-mode Web with emulator defines | Passed with normal icon subsetting and local CanvasKit |
| Android release configuration only | 1.1.0, build 11, production plugin registration and lockfile checked |
| Isolated Android debug build | Passed, emulator defines, 186,379,089 bytes |

The 527 core test executions plus 52 browser reruns total 579 passes. Coverage
includes expiry with a served bill, multiple diners, QR revocation, legacy
nutrition edits, missing information, filtered sizes, live repricing, quantity,
cart navigation, quota handling and three languages. Waiter widget widths were
320, 375, 390, 768 and 1440 logical pixels. Synthetic nutrition values appear
in tests only and are not restaurant data.

The Windows Flutter browser test host initially stalled loading rendering
assets. The probe found HTTP 404 for the renderer scripts. In the isolated
client copy, placing the matching locally built CanvasKit directory under
the test server's static root resolved the loading failure. No SDK edit.
Hashes matched for 146 checked client inputs including the two test suites.
For a repeat in a **fresh disposable checkout** after building the emulator web app,
run these commands only if the destination does not already exist.

```powershell
if (Test-Path test/canvaskit) { throw 'Use a fresh checkout' }
Copy-Item -LiteralPath build/web/canvaskit -Destination test -Recurse
flutter test --no-pub --platform chrome -r expanded test/smart_waiter_test.dart test/table_test.dart
flutter test --no-pub --platform chrome --wasm -r expanded test/smart_waiter_test.dart test/table_test.dart
```

A separate headless Chrome walkthrough used the compiled Web app with fresh
loopback Auth, Firestore and Functions emulators. A guest opened Smart AI Waiter,
asked for biryani under PKR 1,500, saw the local fallback and added two portions.
The guard observed zero rendering exceptions and zero attempts to the guarded
production Firebase, Vercel or Groq endpoints. This is not system-wide packet capture.

The debug APK is under `build/p13-native/build/app/outputs/flutter-apk/app-debug.apk`.
Android Build Tools confirmed package `com.smartrestaurant.smart_restaurant`,
1.1.0+11, debuggable, ARM64, ARMv7 and x86-64. The previous debug output was
preserved. `build/web` targets emulators and must never be deployed.
ADB could not start its local server. Android integration and physical-device
tests were not run. Hosted Groq accuracy, production credentials, signed upgrade
and live deployment remain unverified. No cloud build or signing took place.

# Phase 12 first hosted attempt · 17 December 2026

[Run 49893161731](https://github.com/atiqurrehman112/smart_restaurant/actions/runs/49893161731/job/153759291569)
used revision 493356f, owner push, attempt one, ubuntu-24.04. Toolchain
and lock resolution passed. Java compilation failed because the generated
registrant referenced IntegrationTestPlugin while Gradle excluded the dev
dependency. Package verification and upload were skipped. Zero artifacts.

In an isolated copy of the reviewed source, locked pub get produced six
registrations. Release --no-pub retained all six. Release --config-only
--pub produced the five production registrations and debug restored six.
The proposed sequence preserved all five in the subsequent release
configuration, generated 1.0.0+10 and left pubspec.lock unchanged. This is
a configuration check, not a successful Linux release build. Node tests
passed 17/17. The revised workflow requires separate approval.

# Phase 12 Linux workflow preparation · 17 December 2026

Local only. No Actions run, app artifact download, signing or device test.
Flutter analysis and format checks were clean. Flutter passed 192 tests
and Node passed 16. The earlier backend suites below were not repeated.
Offline Gradle preReleaseBuild rejected missing credentials and rejected the
CI opt-in outside the hosted runner. preDebugBuild passed. The existing
debug APK hash was unchanged. Workflow YAML, shell and PowerShell syntax
were checked locally. A non-executable Android SDK fixture exercised the
unsigned verifier, wrong digest rejection and 16 KiB zip alignment. It is
not a release build. Hosted compilation, R8 output, APK metadata, final
size, SHA-256, release certificate and installation remain unverified.

# Phase 12 Android release preparation · 16 December 2026

The owner reports that the Phase 11 UI passed physical Android review and
was published to Firebase Hosting. This is separate from the Phase 12 checks
below. No device was installed, removed or launched in this run.

## Build and signing evidence

| Check | Observed result |
| --- | --- |
| flutter build apk --debug with emulator defines | Passed. The standard output is a local emulator build. |
| ARM64 release APK and release AAB without credentials | Both stopped at :app:requireReleaseSigning with the expected missing password error. |
| Offline Gradle split APK and bundle dry run | The sideload version property reached Gradle. Signing guard, R8, APK packaging and bundle signing tasks were scheduled only. |
| :app:compileFlutterBuildRelease with production defines for ARM64 | **Blocked** by Windows Application Control at gen_snapshot.exe. Code Integrity events 3033 and 3077 matched the compiler at 20:31:32 local time. No security settings changed. |
| Material icons before the compiler block | Subsetter reduced the font from 1,645,184 to 14,188 bytes. This is an uncompressed font measurement, not a release APK size. |
| Owner signing and installation | Pending approved compiler environment, key creation or recovery, backup, signing, fingerprint comparison and physical validation. |

The rebuilt emulator debug APK and preserved Phase 11 cloud debug APK were
each **211,191,426 bytes (201.4 MiB)**. AAPT reported Smart Restaurant,
`com.smartrestaurant.smart_restaurant`, version `1.0.0-rc.1`, code 9,
debuggable, with arm64-v8a, armeabi-v7a and x86_64 libraries. Both passed
apksigner v2 verification with this **debug** certificate:

```text
SHA-256 a9ecd99d5b5cb7d0d6a4458cd5d42d09246a5896756e0e42ae43a8a2d07c009d
SHA-1   70f483fcc49e0ccb975bf3e82f87091134a59a89
```

Native libraries occupied 139,548,936 bytes across three ABIs in the debug APK.
The eight 1000 × 750 food JPEGs total 1,108,420 bytes on disk. They were
retained without another lossy encode. The signed ARM64, universal, other
split APKs and AAB do not yet have measured sizes or verified fingerprints.
The proposed release name and code are 1.0.0 and 10. See the
[owner instructions](DEPLOYMENT_GUIDE.md#android-signing).

## Local regression checks

- Dart formatting checked 122 files with zero changes. Flutter analysis was clean.
- Flutter tests passed 192/192. Node tests passed 15/15 including the release
  configuration check and all four PowerShell build plans.
- Isolated Firebase rules and callable tests passed 92/92.
- Local Express HTTP tests passed 96/96.
- Local Vercel entry-point tests passed 96/96. The five suites total 491
  test executions, including shared behavior tested through multiple adapters.
- The offline APK verifier rejected the emulator debug APK both with a
  mismatched signer and with its real debug signer. The positive release
  verification path needs the owner's signed APK.

No production calls were needed for these checks. There was no production
deployment, credential creation, Play publication or release signing.

---

# Local candidate validation · 14–15 December 2026

**Version 1.0.0-rc.1+9** on Windows 11 with Flutter 3.50, Dart 3.14, Chrome and Android API 37. Baseline b90ce2c. All results below concern emulator builds. No production deployment, billing change, FCM registration or production test account was requested or performed.

## Physical Android validation · 15 December 2026

**Passed overall, as reported by the user.** Smart Restaurant 1.0.0-rc.1+9
worked on a physical RMX3830 running Android 15 (API 35, ARM64) connected
through USB ADB reverse to the local Firebase Emulator Suite. The user also
confirmed that all previous final manual application tests passed.

The report supplied no per-feature checklist. Physical printed QR decoding,
torch and camera switching, permission denial and recovery, gallery export,
notification audio, assistive technology, LAN access and interruption recovery
on this handset remain individually unconfirmed. No additional automated test
count or production-network observation is attributed to this manual result.

## Automated and emulator results · 14 December 2026

| Check | Observed result |
| --- | --- |
| dart format lib test integration_test | 117 Dart files, final formatting clean |
| flutter analyze | No issues |
| flutter test | 161 passed, 0 failed, 0 skipped. Previous 152 plus nine release cases. Includes the bounded QR dialog, double confirmation, mouse interaction, session refresh race, checkout failure and retry tests. |
| npm run test:security | 87 passed, 0 failed, 0 skipped on isolated Auth, Firestore, Functions and Storage. Previous 83 plus four hardening cases. |
| node --test test/*.test.mjs | Five passed, 0 failed, 0 skipped. Icon sizes/artwork, splash resource references, fixture collisions and changed helper membership. |
| Android integration | Five core tests plus one hospitality test passed, 0 failed, 0 skipped on emulator-5554. Both optional camera and browser QR flags enabled. |
| Chrome web_smoke_test | Passed guest persistence, menu, cart, camera denial, synthetic QR video, bad links, forced connection interruption/reconnect, pending invitation, order, linking, verification, protected staff workflow, analytics and history. |
| Chrome phase7_browser_test | Four independent contexts passed actual tracking, notification receipts, payment visibility and kitchen isolation. |
| Chrome phase8_browser_test | Four contexts passed assistance, private feedback, management summaries, redemption, fulfilment, notice navigation and logout. |
| Chrome qr_dialog_browser_test | Passed real debug generate/regenerate, rapid duplicate Confirm, pointer movement, resized dialog, copy, PNG export and real scanner decoding of a synthetic video. The retained invitation also connected Android to that table. |
| Demo setup | Table, menu and loyalty seeds reran without a reset. Dedicated QA table setup was repeated. |
| Dependency checks | npm audit reported zero known findings in root and functions lockfiles. flutter pub outdated reported no current advisory flags among returned packages. No new runtime packages. No independent Gradle transitive vulnerability scan. |
| Web | Release JavaScript bundle built with local CanvasKit and normal icon tree shaking. Version metadata verified. |
| Android | Normal debug APK rebuilt after tests. AAPT confirmed com.smartrestaurant.smart_restaurant, versionCode 9, label Smart Restaurant and adaptive icon. APK v2 signature verified. ADB install -r and cold activity start succeeded. |

### Final verification

The 159-test checkpoint preceded two additional regressions for logout during
menu listener teardown and a waiter filter whose last ticket leaves the queue.
The full run reached 161. Before backup, the following subset passed again
with 17 Flutter tests and five Node checks. These reruns are included in the
totals above. Formatting reported zero changes and analysis found no issues.

```powershell
dart format --output=none --set-exit-if-changed lib test integration_test
flutter analyze
flutter test test/release_test.dart test/qr_dialog_test.dart -r expanded
node --test test/*.test.mjs
```

The final APK matched the recorded SHA-256 and passed signature verification.
The web version and launcher images matched the candidate. The final Chrome
hospitality fixture passed its ownership dry run and was removed. Sample
restaurant order and payment records remain intact.

### What the results mean

The customer journey was covered across connected scenarios. The browser and Android suites exercised registration/linking, verification, QR connection, custom order, waiter acceptance, preparation, ready, serving, confirmed payment, completion and private history. The dedicated hospitality fixture created five paid completions through real calls and then linked the guest. Native hospitality placed another order, processed it, reviewed it, redeemed five of six stamps and fulfilled once without altering the receipt. Separate customer, admin, waiter and kitchen contexts verified delivery boundaries. These were separate sessions and fixtures, not a single physical-device walkthrough.

The Chrome network guards reported **zero production Firebase API attempts**. Browser checks intercept production service URLs. SDK CDN traffic is different from production project API calls. Native tests check the demo Firebase project and local service addresses. These automated runs used virtual devices without OS-wide packet capture. Browser listener disposal can cancel outstanding WebChannel fetches. No rendering exceptions were reported in passing QR and four-role checks.

**Recovery observations.** The first debug QR run displayed the table connection error before generation and timed out waiting for Table 01 while other tests were running. The next run passed without bypassing the error guard. The exact initial service failure was not established. A separate release browser test explicitly interrupted the local connectTableSession POST and required an unavailable state followed by a successful pending-invitation retry. Other offline, duplicate and ambiguous operations were covered by emulator concurrency tests and controlled widget/repository failures. No live emulator was shut down to simulate an outage.

The first Android resource link failed to find the previous launch_background resource after consolidating splash variants. A dedicated restaurant_splash resource fixed the build. Two test lint findings were corrected. The original emulator reported boot complete, package service found and the same system_server PID 708 at sampled checks. No matching AppOps/system-server crash was observed in sampled crash logs. The previous missing package service was not reproduced. No AVD was wiped or removed. ADB reported a 9,789 ms cold activity launch on this loaded emulator, a single measurement rather than a startup benchmark.

### Measurements

| Artifact | Before | Candidate |
| --- | ---: | ---: |
| Local web directory, bytes | 46,191,363 | 44,567,937 |
| main.dart.js, bytes | 3,588,634 | 3,595,171 |
| Material icon font, bytes | 1,645,184 | 12,724 |

The full output is 1,623,426 bytes smaller (about 3.5%). The comparison uses the prior local build on disk and the final build. Icon subsetting accounts for most of the reduction. The local directory includes alternate renderer assets and is not a page transfer measurement. Normal Android debug output is 211,191,426 bytes and contains three ABIs, Flutter debug libraries and camera dependencies. No Android size improvement is claimed. APK SHA-256 for this build is `64811BEE1B9D3E83D1DDC7FBFE28C8EA63D221FF28FA9D385DAC79F2F85E8BE2`.

Dart image cache width hints now use 216 pixels for 72 logical-pixel cart thumbnails, 720 for cards and 1000 for featured/detail views. Menu filtering runs once per menu build. Changed category snapshots clear stale selection. A listener generation check stops a delayed retry from reopening after logout. No measured heap, frame-time or device battery claims.

## Reproduce validation

From the project root, use [the environment and Java setup](DEMO_GUIDE.md). Run isolated tests in a terminal without development emulator host variables. Do not edit rules or Functions while they run.

```powershell
dart format lib test integration_test
flutter analyze
flutter test
node --test test/*.test.mjs
npm run test:security
npm audit
npm --prefix functions audit
flutter pub outdated --json
git diff --check
```

Start the interactive emulators and seed the demo. In the QA terminal set the exact two local host variables from the demo guide. Use a quiet demo dataset. These older scenarios create auditable orders/receipts and staff identities in the sample restaurant. Menu editor checks temporarily change and restore the standard Signature Smash Burger price. Use the default PKR 850 menu and avoid concurrent human edits. Do not run price-editing scenarios together. Dedicated QA tables are retained with the tickets referencing them.

```powershell
flutter build web --no-web-resources-cdn --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
node tools/prepare_table_smoke.mjs
node tools/phase7_browser_test.mjs
node tools/web_smoke_test.mjs
node tools/prepare_hospitality_smoke.mjs
node tools/phase8_browser_test.mjs
node tools/cleanup_hospitality_smoke.mjs --dry-run
node tools/cleanup_hospitality_smoke.mjs
```

For the debug QR regression start a separate terminal with the following server. Stop this test server with q when done.

```powershell
flutter run -d web-server --web-hostname=localhost --web-port=5004 --no-web-resources-cdn --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
```

In the QA terminal, prepare one browser invitation. Continue only if the browser test passes. Use an emulator with the app camera permission granted for the optional native camera check. Run the matching injection below from another terminal **after the APK installs**. Never print the private files.

```powershell
node tools/prepare_qa_tables.mjs
$env:QR_KEEP_FIXTURE='1'
node tools/qr_dialog_browser_test.mjs
Remove-Item Env:QR_KEEP_FIXTURE
flutter test integration_test/auth_emulator_test.dart -d emulator-5554 --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001 --dart-define=TEST_BROWSER_QR=true --dart-define=TEST_ANDROID_CAMERA=true
```

```powershell
$adb = 'C:\Android\Sdk\platform-tools\adb.exe'
& $adb -s emulator-5554 shell run-as com.smartrestaurant.smart_restaurant mkdir -p files
Get-Content build/qr-fix-qa/android-invitation.json -Raw | & $adb -s emulator-5554 shell "run-as com.smartrestaurant.smart_restaurant sh -c 'cat > files/qr_validation_fixture.pending && mv files/qr_validation_fixture.pending files/qr_validation_fixture.json'"
```

After the five tests, clean the owned QR fixture and create a **fresh** owned restaurant for the sixth. Do not inject a preparation journal. Wait for the completed ready fixture.

```powershell
node tools/qa_table_cleanup.mjs --manifest build/qr-fix-qa/run.json --dry-run
node tools/qa_table_cleanup.mjs --manifest build/qr-fix-qa/run.json
node tools/prepare_hospitality_smoke.mjs
flutter test integration_test/hospitality_emulator_test.dart -d emulator-5554 --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
```

In the other terminal inject immediately after installation. The hospitality test waits up to 15 seconds from startup.

```powershell
& $adb -s emulator-5554 shell run-as com.smartrestaurant.smart_restaurant mkdir -p files
Get-Content build/phase8-qa/fixture.json -Raw | & $adb -s emulator-5554 shell "run-as com.smartrestaurant.smart_restaurant sh -c 'cat > files/hospitality_fixture.pending && mv files/hospitality_fixture.pending files/hospitality_fixture.json'"
```

After it finishes run the hospitality cleanup dry run and cleanup again. Only ownership-verified QA records may be removed. Rebuild the normal APK per [build instructions](DEPLOYMENT_GUIDE.md).

## Screen audit and change map

- Welcome, startup, login, signup, verification and password recovery share the new mark, stronger field outlines and responsive form padding. Login supports Done. Existing scroll, reduced-motion and validation controls remain.
- Home, menu, categories, dish details, cart and checkout retain scoped navigation. Narrow headers and keyboard space, image decode hints, catalogue labels, profile guidance and offline behavior were reviewed. Checkout, confirmation and tracking retain server totals and safe retries.
- QR scanner and connection, printable tables, order history, tracking, notifications, assistance, reviews and rewards retain expiry and role boundaries. Event timestamps consistently show seconds without raw subsecond output. Status and empty states use the shared theme.
- Admin overview, analytics, settings, menu/table/staff management, waiter and kitchen use clearer sidebar icons, selection, keyboard handling, order indicators and payment confirmation layouts. Tests include 320, 360, 390, 768, 900, 1280 and 1440 widths across the suite. Individual screens have different test matrices. No claim of exhaustive screen-by-size coverage.
- Sources changed in lib/core, lib/features, lib/shared, android/app/src/main/res, web, assets/images, pubspec.yaml, firestore.rules, functions, test, integration_test, tools and project guides. The commit file list is the exact manifest. Firebase registration, Storage rules and dependency versions are preserved.
- USB reverse was validated on one physical phone. See the [device procedure and production plan](DEPLOYMENT_GUIDE.md) for repeatable checks and the separate signed-release pilot.
