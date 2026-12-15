# Phase 10C | Firebase Spark and Vercel Hobby

See the [current Vercel runbook](VERCEL.md) for project settings, production-only credentials and rollback. Render is an alternate option only. This branch prepares a demonstration architecture. No hosted service has been created or tested. This guide supersedes the Blaze/Functions plan in DEPLOYMENT_GUIDE for this branch. Preserve main at 76bdfc5 pending review.

For the current identity, credential and initialization requirements see
[Production setup](PRODUCTION_SETUP.md). This branch implements verified
staff assignment, cloud menu selection and a separate owner command.
A cloud dry run still requires approval.

## What changes

Flutter keeps Firebase Authentication, authorized Firestore streams and bundled menu photography. A single Backend interface handles privileged commands in the five repositories. The local callable adapter and Express share the same operations and Firestore transactions. See [API inventory](API_REFERENCE.md). No remote uploads, Cloud Functions deployment, Storage, workers, database disks, persistent server files, FCM or polling bridge are needed.

## Run from Windows PowerShell

Install the locked packages once. Leave an existing development suite running. Use separate terminals from the repository root.

```powershell
flutter pub get
npm ci
npm --prefix functions ci
if (!(Test-Path functions/.env.local)) { Copy-Item functions/.env.example functions/.env.local }
$env:JAVA_HOME='C:\Program Files\Android\Android Studio\jbr'
$env:PATH="$env:JAVA_HOME\bin;$env:PATH"
npm run emulators
```

Use [demo setup](DEMO_GUIDE.md) for missing demo data and emulator staff. Run Express in terminal B.

```powershell
npm run api
```

In terminal C, check liveness and choose a client. For the original callable workflow omit only --dart-define=BACKEND=local. Terminal B is then optional.

```powershell
Invoke-RestMethod http://127.0.0.1:5050/health
flutter run -d chrome --web-port=5001 --dart-define=FIREBASE_ENV=emulator --dart-define=BACKEND=local --dart-define=QR_WEB_BASE_URL=http://localhost:5001
flutter run -d emulator-5554 --dart-define=FIREBASE_ENV=emulator --dart-define=BACKEND=local --dart-define=QR_WEB_BASE_URL=http://localhost:5001
```

Express binds 127.0.0.1:5050 with exact browser origins http://localhost:5001 and http://localhost:5004. Android uses 10.0.2.2. For the [USB reverse procedure](DEPLOYMENT_GUIDE.md), also reverse tcp:5050 to tcp:5050 and set ANDROID_EMULATOR_HOST=127.0.0.1. Never publish emulator ports. Local mode fixes project demo-smart-restaurant, Auth 9099 and Firestore 8085. Existing Functions 5002 and deny-all Storage 9199 remain local. Missing FIREBASE_ENV fails startup. Default BACKEND=callable only works with emulator. Local clients reject any API_URL.

### Regression commands

Use the Java settings above and a clean terminal without demo host variables. Run sequentially. Tests use demo-smart-restaurant-tests, Auth 9098, Firestore 8086, Storage 9198, Functions 5003 or Express 5051. Both HTTP suites reuse the Firebase scenarios, so counts overlap.

```powershell
npm run test:security
npm run test:http
npm run test:vercel
node --test test/*.test.mjs
dart format --output=none --set-exit-if-changed lib test integration_test
flutter analyze
flutter test
npm audit
npm --prefix functions audit
flutter pub outdated --json
git diff --check
```

Follow [browser and Android fixture instructions](TESTING_REPORT.md). Browser automation normally serves a random local port, so use callable builds unless an exact test origin has been configured. For the Express hospitality browser scenario, stop the debug QR server on 5004, keep npm run api running and set the demo host variables in a QA terminal.

```powershell
$env:FIRESTORE_EMULATOR_HOST='127.0.0.1:8085'
$env:FIREBASE_AUTH_EMULATOR_HOST='127.0.0.1:9099'
flutter build web --release --no-web-resources-cdn --dart-define=BACKEND=local --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
node tools/prepare_hospitality_smoke.mjs
$env:QA_HTTP='1'
node tools/phase8_browser_test.mjs
Remove-Item Env:QA_HTTP
node tools/cleanup_hospitality_smoke.mjs --dry-run
node tools/cleanup_hospitality_smoke.mjs
```

Use only the owned fixture. The setup tool still earns five real test stamps via local callables. The browser uses port 5004 with this flag. Add --dart-define=BACKEND=local to the Android integration commands and the QR debug server to exercise the same API. Helpers that prepare staff and orders still require the callable emulator.

Manual comparison uses the two commands above on the same emulators. Confirm login, QR rotation, ordering, payment, live notifications and assistance. Interrupt Express after submission, restore it and check the same order intent. Never repeat an ambiguous mutation with a new ID.

## Security and reliability

Each HTTP operation validates JSON and a bearer token via Admin verifyIdToken(token,true), checks expiry and uses the token UID and claims. The SDK checks project, signature, revocation and disabled users in cloud mode. Emulator tokens are unsigned and only accepted in isolated emulator mode. See [verification](https://firebase.google.com/docs/auth/admin/verify-id-tokens) and [revocation](https://firebase.google.com/docs/auth/admin/manage-sessions). Native clients may omit Origin. CORS is a browser control, never identity. Limits include a 64 KiB JSON body, a 30 second server response deadline and existing transactional per-actor limits. A timeout cannot undo a committed write. Logs contain operation, response code and duration only.

The client coalesces identical pending calls per user, refreshes once for explicit 401 rejection and retries gateway errors only for four lookups with 0.5 and 1 second delays. After four seconds a connection message offers Stop waiting. The 75 second overall budget includes platform startup. Cancellation stops waiting and cannot roll a transaction back. Use order outcome, history and existing action keys. Recheck state before creating tables, editing configuration or rotating QR codes. No keep-alive traffic.

Admin bypasses client rules. Preserve backend guards, versioned membership, transactional state checks, QR hashing and idempotency on both paths. Direct Firestore reads still require reviewed rules and indexes. See [security](SECURITY.md). The current stream design keeps bounded menus, order history (50), staff queues (100), role notifications (50) and read lookups in batches up to 30. Login changes dispose private scopes. Track actual read/write volume including reconnects, session validation, rate counters, analytics and notification fan-out. Query limits alone cannot guarantee quota compliance.

## Optional Render rollout only after separate approval

1. Confirm Spark in the Firebase console for smart-restaurant-cfc8a. Stop at any billing prompt. Verify the registered web and Android apps, database location, email/password and anonymous sign-in, authorized domains, verification/reset links and real inbox delivery. Review rules and indexes in source control. The user reports rules and 19 indexes deployed. Verify readiness before proposing any changes. No Functions or Storage deploy. Use the owner workflow for smart-restaurant and a single protected administrator. Never import demo records.
2. Follow the [IAM mapping and rotation guide](PRODUCTION_SETUP.md). The current adapter requires the exact dedicated service identity and secret path. Short-lived federation needs a trusted issuer and a future adapter change. No credential is needed for emulator testing.
3. Review render.yaml and functions/.env.render.example. Only after approval connect the existing GitHub repo to one Render Node web service on the reviewed branch, root functions, **Free**, Node 22, build npm ci --omit=dev, start npm start, health /health, automatic deployment off. Set API_MODE=render, GCLOUD_PROJECT=smart-restaurant-cfc8a, GOOGLE_APPLICATION_CREDENTIALS as above and WEB_ORIGINS as exact comma-separated default project Hosting origins without paths, spaces, wildcards or trailing slashes. Do not set emulator variables. Render supplies PORT and the service binds 0.0.0.0. Default TABLE_SESSION_MINUTES is 120. No disks, paid instances or add-ons. Confirm the actual HTTPS onrender.com URL and test CORS, token denial, revocation and all roles before exposing the client.
4. Verify the exact Hosting domain in the Firebase console, authorize it in Auth and use it in WEB_ORIGINS. Build fresh from reviewed code with the following future-only template after setting both variables to verified origins. The API must be a direct HTTPS onrender.com service. Flutter embeds these public origins at build time. Discard any emulator build before publishing.

```powershell
flutter build web --release --no-web-resources-cdn --dart-define=FIREBASE_ENV=production --dart-define=BACKEND=render --dart-define=API_URL=$apiOrigin --dart-define=QR_WEB_BASE_URL=$hostingOrigin
```

5. Inspect build/web, verify no private data or local endpoints are used, test a restricted pilot and obtain release approval. The future Hosting-only command is `firebase deploy --only hosting --project smart-restaurant-cfc8a`. No server rewrite is used. HTTPS Hosting serves index.html for SPA routes with revalidation and short-lived assets. The browser captures /#/table/v1/<opaque-reference> locally. Confirm HTTPS and the exact QR base before issuing real invitations. Test refresh, guest linking and printed codes. Android requires the same build defines plus [release signing](DEPLOYMENT_GUIDE.md). The current release signing configuration is for development.
6. Monitor Render health, startup latency, 401/403, 429 and 5xx counts, Firebase usage and rejected access. Keep previous reviewed artifacts. Roll back Hosting to its last compatible version and Render to the prior compatible commit. If no previous service exists, suspend access. Preserve live data, ledger entries and restrictive rules. Never restore an emulator-configured artifact to Hosting.

## Capacity and open decisions

- [Render Free](https://render.com/docs/free) can sleep after 15 minutes idle and shares 750 free instance hours per workspace per month. Cold starts, outbound usage limits and service suspension are possible. [Port binding](https://render.com/docs/web-services) and [Blueprint](https://render.com/docs/blueprint-spec) must be confirmed at setup.
- [Firestore](https://firebase.google.com/docs/firestore/quotas) free allocation includes 1 GiB storage, 50,000 reads, 20,000 writes and 20,000 deletes daily and 10 GiB monthly outbound. Budget retention for expired quotes and rate metadata without assuming paid TTL or backups.
- [Hosting](https://firebase.google.com/docs/hosting/usage-quotas-pricing) lists 10 GB storage and 10 GB/month transfer. [Auth](https://firebase.google.com/docs/auth/limits) lists 1,000 verification and 150 reset emails per day on Spark. Recheck limits before piloting. Do not enable billing to handle exhaustion.
- Verified employee assignment is supported. Creating new accounts from the dashboard is emulator-only. Live provisioning, IAM, real email, App Check, anti-abuse capacity, retention and signing remain pilot decisions. Prior phone validation applies to Phase 9 only.

## Phase 10B local validation on 15 December 2026

| Suite | Result |
|---|---|
| Flutter | 168 tests passed. Mobile and desktop admin forms exercise both assignment paths. Static analysis clean |
| Firebase callable and rules | 92 passed, 0 skipped on the clean rerun |
| Express and rules | 96 passed, 0 skipped. Includes the same 92 scenarios plus four protocol tests |
| Node | 8 passed, including unsafe CLI arguments, origin and credential guards, unsigned tokens and throttling |
| Web | Release build passed with FIREBASE_ENV=emulator and BACKEND=local |

These are 364 passing test executions across overlapping suites. During the first callable run a clock gap exceeding two hours was recorded in a hospitality case and the runner stalled. Only the isolated test process was stopped. A full rerun on fresh isolated emulators passed. Both suites execute the owner CLI against demo-smart-restaurant-tests and regenerate the static menu first. Local registrations and all eight bundled photos were checked. No live project, mailbox, IAM permissions, Render deployment, production token, domain or billing state was tested. No new device or interactive Chrome runs were performed for 10B.

## Phase 10A local validation on 15 December 2026

| Check | Result |
|---|---|
| Dart format and Flutter analysis | 119 files formatted, final check unchanged, no analyzer issues |
| Flutter unit and widget tests | 167 passed, including six HTTP transport cases and eight QR dialog cases |
| Callable emulator suite | 88 passed, zero skipped |
| HTTP emulator suite | 92 passed, zero skipped. Repeats the 88 scenarios with Express selected and adds four HTTP-specific tests. Logs showed success for all 26 names |
| Android emulator-5554 | 6 passed using Express repositories, including browser invitation, virtual camera cycles, QR export, payment-linked completion, notifications, assistance, private review and reward fulfilment. Test helpers use local callables for staff actions |
| Node branding and fixture guards | 5 passed |
| Chrome with callable emulator | Four independent customer/admin/waiter/kitchen sessions, order lifecycle, private alerts, guest linking, menu management, direct links, interrupted session connection and recovery passed |
| Chrome with Express | Debug QR double-confirm, resize, mouse movement, copy, PNG download and synthetic camera decoding passed. Four-role assistance, reviews, private alerts and reward redemption/fulfilment passed on the release web build |
| Local builds | Callable and Express web builds passed. Final build/web and build/app/outputs/flutter-apk/app-debug.apk point to local Express. AAPT confirmed com.smartrestaurant.smart_restaurant 1.0.0-rc.1+9 and apksigner verified the debug APK. No release signature |
| Dependency checks | Both npm audits found zero vulnerabilities. Flutter pub outdated reported 14 packages with newer latest versions. This is a currency check, not a full advisory scan |
| Configuration | Local parsing confirmed one Free service, manual deployment and SPA fallback. Four unsafe startup combinations refused. No hosted validation |

The first HTTP pass exposed a concurrent no-op that did not reserve its staff action key. The transaction now binds those keys too. Revoked tokens are denied as permission errors. Transport tests caught a self-referencing cleanup future. QR automation exposed an overlapping edit dialog during rapid confirmation. Editing is now guarded until the QR flow finishes. Early browser runs also hit a table load failure and a profile recovery screen on reload. Both passed on rerun. Their underlying timing cause was not established.

Guarded Chrome runs reported zero production Firebase API attempts. Firebase client tests guard local destinations and the server pins demo endpoints. No comprehensive packet capture or production token test was performed. Node 24.21.0 ran locally, including the CLI emulator's fallback from Node 22. A separate local Node 22.24.0 smoke loaded all 26 operations and returned HTTP 200 from /health. Run full parity checks under the actual host runtime before release. Keep generated builds and private fixtures out of Git.
