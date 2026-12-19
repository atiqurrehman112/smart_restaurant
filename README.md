# Smart Restaurant

## Phase 13 | 1.1.1+12 release preparation

[Setup, testing and rollout](docs/PHASE_13.md) | [Test report](docs/TESTING_REPORT.md) | [API](docs/API_REFERENCE.md)

- **Smart AI Waiter** opens from the circular chat button in a desktop panel
  or full-screen mobile conversation. Ask in English, Urdu or Roman Urdu,
  compare dishes, refine your budget and add a live selection inside the reply.
  Minimize to keep the conversation. Close to clear it. **Preferences** and
  basic menu search work locally even when Groq is unavailable.
  Try “Under Rs. 1000”, “Doosra wala dikhao” and “Suggest something else”.
  Each shortlist contains up to four dishes. **Discover more** keeps your
  preferences. Replies follow English, Urdu and Roman Urdu language cues.
  For a main with a drink or side, the waiter applies one budget to all
  components together. Choose **Add to Cart** beside a single item or
  **Add Entire Meal** for one of each. [Meal matching](docs/PHASE_13.md#meal-combinations)
  Select a suggestion, then ask “Is this high protein?”, “What about its
  calories?”, “Make it cheaper” or “Replace the drink”. The waiter follows
  the selected card and checks current menu records before answering.
  [How chat memory works](docs/PHASE_13.md#conversation-memory)
  Chat handles common greetings and comparisons locally, labels unranked
  suggestions when nutrition is missing and distinguishes restaurant limits
  from Groq cooldowns. Explicit dietary limits still require published values.
  Groq can receive the current message and up to three recent exchanges.
  Leave out personal information. [Chat and privacy](docs/PHASE_13.md#groq-boundary-and-cost-controls)
- **Menu Management** accepts optional per-serving nutrition, ingredients and
  allergens. Supply only verified restaurant information. Missing values are unknown.
- **Table Management** releases unused sessions after 10 idle minutes, or
  15 with an unsubmitted cart. The two-hour maximum still applies. Other diners
  and open orders keep the table occupied, including a served bill until completion.
  Successful foreground activity replaces the next periodic validation.
  Disconnected customers no longer poll every 30 seconds.

The owner confirmed Phase 11 on Android and published the web UI. Phase 13
is a source release candidate. The deployed app, signing identity and billing
are outside this change. Groq is opt-in on the verified production server only.
Follow the [ARM64 approval procedure](docs/ANDROID_UNSIGNED_CI.md) before any
hosted build. A credential-free plan is available with
`./tools/build_android_release.ps1 -Target Arm64 -Plan`.
Older phase sections are historical records.

## Phase 11 mobile review

The customer home now puts the connected table, active orders and four table
services within reach. On phones, choose a service to open a request sheet,
or open Requests to see its progress. The menu, cart, checkout, tracking and
staff queues adapt to narrow screens. The original dome and food photos remain.

See [Phase 11 review and reproduction steps](docs/PHASE_11.md). Test with
emulators first. The separate cloud debug APK connects to live services and
was for owner review only. The owner subsequently confirmed physical review
and Hosting deployment. No further publication is authorized.

## Vercel runtime fix

The user reported that deployed revision 0846f6b failed before /health.
CommonJS jwks-rsa attempted to require ESM-only jose when Node 22 had
require(ESM) disabled. A private adapter now dynamically imports the same
jose 6.3.1 for key conversion. Firebase authentication checks are unchanged.
Clean installs and a local traced bundle passed the restricted-runtime smoke.
See [validation and manual deployment](docs/VERCEL.md) for the existing API.
Hosted recovery remains unverified until the owner deploys the new revision.

## Phase 10C - Vercel Hobby backend (local validation)

The [Vercel guide](docs/VERCEL.md) is the current plan for a personal,
non-commercial demonstration. Firebase Spark provides Auth, Firestore and
Flutter Hosting. Vercel runs the Express API from functions/app.js.
Render remains optional. No deployment is authorized. Use [local setup](docs/FREE_CLOUD_DEPLOYMENT.md)
and run npm run test:vercel separately from the existing HTTP and callable tests.
The following entries record earlier phases.

## Phase 10B - Secure provisioning (local validation only)

Use the [operator runbook](docs/PRODUCTION_SETUP.md) for the Spark and Render
Free setup plan. Cloud commands, including owner dry runs, need separate
approval. The default restaurant for
future cloud clients is smart-restaurant. The emulator retains smart-restaurant-sample.

The owner CLI prepares the initial restaurant or first protected administrator.
Admin > Staff Management > Assign verified account requires a matching UID,
verified email and a waiter or kitchen role. The existing emulator-only account
creator remains separate. Public signup never assigns privileges.
See [local validation and preview](docs/FREE_CLOUD_DEPLOYMENT.md) and the
[updated API reference](docs/API_REFERENCE.md). Earlier phase entries are historical.

## Phase 10A - Free cloud adaptation (local testing only)

The feature/free-cloud-deployment branch adds an Express API sharing all 26
operations with the callable emulator. The original target was Firebase
Spark (Auth, Firestore and Hosting) plus one Render Free service. This replaces
the earlier Blaze rollout proposal. No service has been published.
See [local commands and rollout](docs/FREE_CLOUD_DEPLOYMENT.md) and
[operation contracts](docs/API_REFERENCE.md). Run npm run api alongside the
usual demo suite and add --dart-define=BACKEND=local to test the new path.
Omit that flag for existing emulator clients. Do not deploy build/web from QA.
The physical validation below applies to the preserved Phase 9 release.

## Phase 9 baseline

Flutter / Material 3 restaurant application for Android and responsive web.
**Phase 9 · Local release candidate 1.0.0-rc.1+9** for Android and responsive web.

**Physical Android validation passed.** On 15 December 2026 the user confirmed
that this version worked on an RMX3830 running Android 15 (API 35, ARM64)
over USB ADB reverse with local Firebase emulators. The user also reported
that all earlier final manual application tests passed. This is an overall
result for one phone. The [testing report](docs/TESTING_REPORT.md) separates
it from individual checks that were not reported. The [production rollout
plan](docs/DEPLOYMENT_GUIDE.md#production-rollout-plan) awaits approval.

Use [Demo setup](docs/DEMO_GUIDE.md) for installation, seeding, staff accounts and
the presentation walkthrough. The release uses demo-smart-restaurant. It has no
production deployment, external push, gateway or release signing approval.

| Guide | Questions answered |
| --- | --- |
| [User guide](docs/USER_GUIDE.md) | How do diners and staff use the application? |
| [System architecture](docs/SYSTEM_ARCHITECTURE.md) | What runs in Flutter, Functions and Firestore? |
| [Database schema](docs/DATABASE_SCHEMA.md) | How are accounts, sessions, orders, receipts and rewards related? |
| [Security](docs/SECURITY.md) | Which operations are authorized, and what changed in the audit? |
| [Testing report](docs/TESTING_REPORT.md) | Which checks ran, what failed initially and what remains untested? |
| [Deployment guide](docs/DEPLOYMENT_GUIDE.md) | How do I build locally, diagnose Android, connect a phone and plan a future release? |

### Quick preview

From PowerShell in the project directory, run each long-lived process in a
separate terminal. Skip an already running service. For a new checkout use
[the full instructions](docs/DEMO_GUIDE.md) before these commands.

```powershell
npm run emulators
```

```powershell
$env:FIRESTORE_EMULATOR_HOST='127.0.0.1:8085'
$env:FIREBASE_AUTH_EMULATOR_HOST='127.0.0.1:9099'
npm run seed:menu
npm run seed:hospitality
flutter run -d chrome --web-port=5001 --no-web-resources-cdn --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
```

```powershell
flutter run -d emulator-5554 --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
```

### Release changes

The original serving-dome mark is shared by Android launch, Flutter and web.
Navigation adapts to text size and keyboard space. Cards, timestamps, input
contrast and order controls use common styling. Live menu retries respect
logout, category removal clears stale filters and QA QR rotations use their
own marked tables. Restaurant and policy visibility, list bounds, disabled
account handling and reward category validation are stricter.

The sections below are **historical development notes**. Use the linked Phase 9
guides for current commands and results. Earlier emulator, QA, signing and icon
workarounds apply only to their recorded environments.

The [Phase 9 report](docs/TESTING_REPORT.md) records 161 Flutter tests,
87 isolated Firebase tests, six Android integrations and five Node checks.
The local artifacts are `build/web/` and
`build/app/outputs/flutter-apk/app-debug.apk`. They are excluded from Git.

The Phase 1 welcome, branding, responsive theme, animations and Firebase startup
loading/error/retry are preserved. Get Started now opens real authentication.
Customers and guests now have a responsive home, searchable live menu, dish
customization, cart and profile. Customers can now connect verified table sessions;
trusted restaurant admins can manage tables and printable QR invitations.
The menu streams from Firestore and checkout creates atomic, idempotent orders.
Staff now have active memberships, operational queues, a kitchen Kanban display
and manual counter payment processing. Admins have a responsive overview, staff
management and trusted daily analytics. Live tracking, in-app notifications,
waiter assistance, private reviews and stamp loyalty are implemented. Online
payments, inventory, production FCM and deployment remain outside approved scope.


## Phase 8: assistance, private feedback and real loyalty

Customer Home, the active table screen and live order tracking now open waiter
assistance. Customers select Call waiter, Drinking water, Request bill or Other
(optional 240-character message). Only a currently valid server-verified table
session can create requests. Live history shows real submission/acknowledgement/
resolution timestamps. Requested means recorded by the system, not that a waiter
is approaching. Customers may cancel only their own unacknowledged requests.
Admin and waiter dashboards provide live assistance queues, table/status filters,
active counts and acknowledge/resolve controls. Kitchen has no assistance access.
Existing requests can be closed after dining-session expiry; new creation always
revalidates expiry, revocation, table/restaurant versions and ownership.

Order tracking offers **Review this order** after completed/paid status. The server
also verifies the authoritative payment receipt and ownership. Registered verified
customers submit one immutable overall 1-5 rating, optional food/service/cleanliness/
ambience ratings and up to 1000 characters of feedback. Feedback is **private** to
the customer and authorized restaurant administrators, never published. Guest
upgrade uses the existing same-UID linking flow. Admin Reviews shows transactional
all-time counts/averages/distributions and filters the newest 100 review details;
staff cannot rewrite customer text or ratings.

Customer Profile and Home open the live loyalty card, available stamps, reward
history and immutable ledger. Initial policy is one stamp per completed and
confirmed-paid qualifying PKR order, minimum zero; five stamps redeem one Mint
drink, handed over separately. A restaurant without a policy earns nothing. Guests
can earn while anonymous; same-UID linking retains those stamps and historical
orders without re-awarding. No pre-policy order backfill occurs. Redemption needs
a verified registered customer, valid active dining session, explicit confirmation,
current policy version, available configured no-size item and sufficient balance.
Extras are not included. One pending reward per customer/restaurant prevents
navigation/restart retries from spending again. Admin or waiter confirms fulfilment
only after providing the item. Existing redemption snapshots survive later policy
changes. Orders, authoritative prices and payment records are never discounted or
rewritten by this workflow.

Admin Loyalty and Rewards controls enablement, 1-50 stamps required, minimum
qualifying order total (PKR entered as rupees, stored as integer paisa), reward name,
description and eligible bundled menu item. All-time earned/spent/issued/pending/
fulfilled statistics update in the same transactions. No arbitrary balance edits or
ledger deletions exist. Waiters see only fulfilment, not configuration or balances.

### Phase 8 schema, functions and security

| Path | Purpose / permitted readers |
| --- | --- |
| waiterRequests/{id} | UID/session/table snapshots, type/message, status and real timestamps; owner, assigned active admin/waiter |
| reviews/{orderId} | Order snapshot, overall/optional ratings, private comment and createdAt; owner or assigned admin |
| restaurantReviewStats/{restaurantId} | All-time rating count/sum/distribution/dimension sums and counts; assigned admin |
| restaurants/{rid}/loyaltySettings/current | Versioned policy and complimentary item; authenticated customers or assigned admin |
| restaurants/{rid}/loyaltyAccounts/{uid} | Integer balance, totalEarned, totalSpent; owner or assigned admin |
| loyaltyTransactions/earn-{orderId} | Immutable +1 earning with balanceAfter and order reference; owner/admin |
| loyaltyTransactions/redeem-{redemptionId} | Immutable negative debit with balanceAfter; owner/admin |
| rewardRedemptions/{id} | Pending/fulfilled reward snapshots, UID/table/session, staff fulfilment timestamp; owner/admin/waiter |
| restaurantLoyaltyStats/{rid} | Transactional all-time loyalty aggregates; assigned admin |

All new direct client writes are denied. Internal `_assistanceActions`,
`_assistanceLocks`, `_redemptionAttempts` and `_rewardLocks` are backend-only.
Callables: `createWaiterRequest`, `updateWaiterRequest`, `submitCustomerReview`,
`saveLoyaltySettings`, `redeemLoyaltyReward`, `fulfilLoyaltyReward`. Existing order
completion now earns the stamp in its transaction after receipt checks. No trigger
or non-atomic post-completion side effect is needed. Membership is checked inside
staff transactions; disabled/stale/cross-restaurant staff are rejected.

Assistance creation is limited to eight calls per UID/minute, review submission to
ten and reward redemption to twelve. Payload-bound retry maps and per-session/type
locks prevent duplicate active requests. Ledger IDs and transactional balance
checks prevent duplicate stamps, negative balances and concurrent reward spending.
Ambiguous client failures retain the exact payload/key for retry; success is shown
only after backend confirmation. Lists are bounded (customer 50, assistance and
management 100); counts explicitly describe the window. Cached snapshots show
unavailable/offline with retry rather than presenting an unverified balance.

Notifications use existing protected inboxes/read-state. New deterministic events:
assistance_requested/acknowledged/resolved/cancelled (customer + admin/waiter),
stamp_earned/reward_unlocked (customer), reward_redeemed/reward_fulfilled (customer +
admin/waiter). Targets navigate to assistance, rewards or staff fulfilment under
the existing auth gates. No message text or customer personal identity is copied
into staff notifications. Production FCM remains disabled.

### Phase 8 emulator startup and preview

In PowerShell, from C:\Projects\smart_restaurant:

```powershell
$env:JAVA_HOME = 'C:\Program Files\Android\Android Studio\jbr'
$env:PATH = "$env:JAVA_HOME\bin;$env:PATH"
npm run emulators
```

Leave that terminal running. In another terminal (seed only missing setup; do not
reseed or rotate genuine tables simply to test loyalty):

```powershell
$env:FIRESTORE_EMULATOR_HOST = '127.0.0.1:8085'
$env:FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099'
# Fresh installations only, if tables/menu are absent:
# npm run seed:tables
# npm run seed:menu
npm run seed:hospitality
flutter run -d chrome --no-web-resources-cdn --web-port=5001 --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
```

In a separate terminal:

```powershell
flutter run -d emulator-5554 --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
```

Emulator project remains demo-smart-restaurant, ports Auth9099/Firestore8085/
Functions5002/Storage9199. Android uses 10.0.2.2 and Web localhost. HTTP QR URLs
are visibly development-only; configure a reachable approved base for physical
phones. No production data, rule deployment, billing or FCM registration occurs.

For development staff, choose your own test password (never put it in source):

```powershell
$env:TEST_STAFF_PASSWORD = Read-Host 'Local test password'
npm run provision:staff -- --email waiter@example.test --role waiter --restaurant smart-restaurant-sample
npm run provision:staff -- --email kitchen@example.test --role kitchen --restaurant smart-restaurant-sample
Remove-Item Env:TEST_STAFF_PASSWORD
```

The existing provisioner supports admin similarly and refuses production. Existing
staff memberships and passwords are preserved unless explicitly provisioned.

### Phase 8 manual testing

1. Connect a customer to a real development table QR. Send water assistance twice;
   verify one active request. A waiter acknowledges then resolves it, and the
   customer receives actual live changes/notifications. Test own cancellation on a
   new unacknowledged request, expiry rejection and kitchen access denial.
2. Complete the existing customer -> waiter -> kitchen -> waiter -> admin payment
   -> completion workflow. The paid completion earns exactly one stamp if current
   policy is enabled and the minimum is met; retries do not earn twice.
3. As a guest, inspect stamps, link/verify the same account and confirm UID/history
   and balance are retained. Submit a private review of your own paid completed
   order; inspect the real admin rating summaries. Repeat submission must not
   create another review. Other customers/waiter/kitchen cannot read it.
4. After five qualifying completions, confirm one complimentary redemption. Check
   debit/history, repeat taps/retry and waiter fulfilment; confirm the original
   order amount/payment is unchanged. Disable/change policy and verify existing
   pending snapshots remain fulfilable but new redemptions follow current policy.
5. Check narrow Android/web layouts, offline/retry, logout isolation and existing
   QR generation, copy and PNG download. No online payment or physical arrival
   guarantee is implied.

Owned multi-order QA fixtures use a separate UUID restaurant and four temporary
identities. They earn five stamps through actual Functions workflows before
linking the guest, never through seeded balances. Credentials stay only in ignored
build/phase8-qa/fixture.json; do not print or commit it. Never overwrite that file
with a new run until the previous owned fixture is inspected/cleaned.

```powershell
node tools/prepare_hospitality_smoke.mjs
node tools/phase8_browser_test.mjs
node tools/cleanup_hospitality_smoke.mjs --dry-run
node tools/cleanup_hospitality_smoke.mjs
```

The cleanup verifies root UUID/run/owner/UID markers and generated Auth identities
before deleting only its isolated restaurant and records. It refuses unproven
ownership and never matches records by human-readable names. Real restaurant data
is preserved. Old Phase 7 browser tools retain their auditable restaurant orders.

### Phase 8 validation commands and environment notes

```powershell
dart format lib test integration_test
flutter analyze
flutter test
npm run test:security
flutter build web --no-web-resources-cdn --no-tree-shake-icons --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
flutter test integration_test/auth_emulator_test.dart -d emulator-5554 --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001 --dart-define=TEST_BROWSER_QR=true --dart-define=TEST_ANDROID_CAMERA=true
flutter test integration_test/hospitality_emulator_test.dart -d emulator-5554 --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
flutter build apk --debug --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
```

The five-test existing Android command needs a fresh retained browser QR fixture
and private injection as documented in the QR section below. The separate Phase 8
Android test needs a **fresh** owned fixture (`prepare_hospitality_smoke.mjs`) and
the following private injection **after APK installation**, while its test starts:

```powershell
$qaAdb = 'C:\Android\Sdk\platform-tools\adb.exe'
& $qaAdb -s emulator-5554 shell run-as com.smartrestaurant.smart_restaurant mkdir -p files
Get-Content build/phase8-qa/fixture.json -Raw | & $qaAdb -s emulator-5554 shell "run-as com.smartrestaurant.smart_restaurant sh -c 'cat > files/hospitality_fixture.pending && mv files/hospitality_fixture.pending files/hospitality_fixture.json'"
```

It waits up to 15 seconds for that file, uses the owned restaurant catalogue, places
an additional real order and verifies six earned stamps, one five-stamp redemption,
private review, waiter fulfilment and unchanged payment. It deletes its device
fixture/signs out; run the ownership-checked host cleanup afterward. Prepare a new
owned fixture for the Chrome run, which consumes its five stamps. Never run menu-
mutating legacy smoke tools while Android commerce tests are using that menu.

On this host, fresh Chrome profiles intermittently failed to fetch CanvasKit from
Google's CDN (`ERR_SOCKET_NOT_CONNECTED`). The supported `--no-web-resources-cdn`
flag bundles those rendering resources locally; no SDK/security modification was
made. Use it for the independent debug QR server too:

```powershell
flutter run -d web-server --web-hostname=localhost --web-port=5004 --no-web-resources-cdn --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
```

Firebase's existing browser JS SDK imports still need network access; this is not
a claim of a completely offline-installable application. QR debug smoke now waits
longer for a fresh Windows debug build while retaining all exception/network guards.

### Phase 8 actual validation and changed files (14 December 2026)

| Check | Actual result |
| --- | --- |
| Dart formatting | 115 Dart files formatted; no pending format changes |
| flutter analyze | No issues found |
| Flutter unit/widget tests | **152 passed**, preserving all 133 prior tests and adding 19 regressions |
| Firebase security/Functions suite | **83 passed**, preserving all 72 prior cases plus 11 hospitality scenario groups on isolated 9098/8086/5003/9198 emulators |
| Android integrations | **6 passed**: existing five adapter/commerce/camera/QR checks plus the new real hospitality workflow |
| Phase 8 real Chrome | Four simultaneous customer/admin/waiter/kitchen sessions: assistance, private review/admin statistics, five-stamp redemption, waiter fulfilment, recipient isolation, narrow layouts, notification links and logout passed |
| Existing Chrome regression | Full authentication/menu/cart/QR/order/payment/staff/table/menu/analytics workflow and guest linking passed |
| Phase 7 four-role Chrome | Live timeline, all role inboxes, read/mark-all and kitchen payment privacy passed |
| Debug QR regression | Generate/regenerate double-Confirm, sized QR, mouse movement, mobile/desktop resize, copy, PNG export and actual synthetic-video decoding passed; **0 rendering exceptions** |
| Web build | Passed with --no-web-resources-cdn and the existing --no-tree-shake-icons workaround |
| Normal Android debug APK | Passed; build/app/outputs/flutter-apk/app-debug.apk (ignored, not the integration-test APK) |
| Production isolation | **0 attempted production Firebase service requests** in guarded Chrome/Node checks; native checks assert demo project, named app and local service endpoints; no production FCM |
| QA cleanup | Both completed Phase 8 restaurant fixtures and their four temporary identities were removed after ownership-checked dry runs; genuine restaurant data preserved |

The Android suite first passed on emulator-5554, but later reruns encountered an
Android system-process/AppOps crash and missing package service unrelated to Flutter.
Final current-source native reruns passed on a fresh, disposable
SmartRestaurantPhase8QA AVD on **emulator-5556**, using the already-installed API 37
image and unchanged local backend endpoints. Its data stayed under ignored build/;
it was stopped and deleted with Android SDK avdmanager afterward. Pixel_7/user
AVD data was not wiped. If your original device shows the same package-service
failure, cold boot it through Android Studio before previewing. No Windows security,
Flutter SDK or global Android SDK configuration was changed.

For non-destructive AVD diagnostics and an optional separate device, see
[Android recovery](docs/DEPLOYMENT_GUIDE.md#android-diagnostics).

Testing also exposed a checkout timing regression: a periodic table validation
already in progress could make a second refresh return false immediately and show
"Table session required" despite a valid session. TableSessionController now shares
only an **in-flight live validation request**, clears it on UID changes and still
rejects stale responses. It never reuses a cached authorization decision. Checkout,
assistance and redemption continue to revalidate permissions inside backend
transactions. A widget regression verifies concurrent refresh callers wait for the
same server result rather than rejecting a valid session.

The QR test now waits for desktop layout/semantics to settle after a mobile resize
before clicking Download PNG; actual rendering errors remain fatal. Expected
WebChannel fetch cancellation during listener disposal/logout may appear as
ERR_ABORTED in browser diagnostics; final rendering exception and production
attempt counts were zero. Ambiguous reward responses keep the same key/payload;
retry returns the original redemption without a second debit.

Changed source groups (42 files in this phase):

- New lib/features/hospitality/: repository/scope, balance/policy models, customer
  assistance, private reviews, rewards, admin review summaries and loyalty management.
- App/main/session host injection and existing customer home/profile, active table,
  order tracking, staff navigation and notification destination labels/routing.
- Shared table-session refresh coalescing, with protected UID lifecycle preserved.
- functions/hospitality_service.js, loyalty_service.js,
  hospitality_notifications.js; callable exports and atomic completion integration.
- firestore.rules and firestore.indexes.json; package.json emulator seed command.
- New hospitality unit/widget, isolated Firebase and Android integration tests;
  existing customer/table/notification-aware native/browser regressions updated.
- tools/seed_hospitality.mjs, prepare_hospitality_smoke.mjs,
  cleanup_hospitality_smoke.mjs, phase8_browser_test.mjs and QR smoke timing fixes.
- README.md and AGENTS.md; no new dependencies, production client configuration,
  food assets, secret files or generated build outputs were introduced.

Cleanup now preflights bounded document paths and deletes at most 500 Firestore
paths in **one atomic batch**, avoiding partial recursive/BulkWriter deletion.
Root run/owner/UID markers must be proved before any mutation. Auth identities
already removed by an interrupted own cleanup are tolerated only with that root
proof; unknown ownership and oversized fixtures are retained. The private manifest
is removed only after a confirmed batch. Never run a broad emulator wipe to tidy QA.

Remaining limitations are deliberate: reviews are private and immutable; histories
show the latest 50 customer or 100 management records; one reward may await
fulfilment per customer/restaurant; no pre-policy stamp backfill, refunds, balance
adjustment, checkout discounts, production push or online payments. Physical paper
QR scans, vendor camera/gallery behavior and audio on physical hardware were not
retested as part of Phase 8. Firebase browser SDK imports still require network
access; cached balances never authorize a redemption. No production deployment,
billing change, production staff creation or live data mutation was performed.

## Phase 7: tracking and notification center

Customers now have live order tracking, actual timestamped progress, terminal
rejection/cancellation reasons, item/options/notes summaries and authoritative
payment state. Existing order details/history open this tracking screen. Home
shows up to 20 current own orders with table, elapsed submission time and Track
Order. Navigation preserves the in-memory cart. Cached order snapshots are marked
offline/unverified, with automatic reconnect and explicit retry controls; no
progress time, preparation countdown or status is simulated. The timeline uses
the existing bounded `statusHistory` stream (20 events), not a client timer.

The customer and staff headers have a notification bell and center. The center
shows the latest 50 authorized events, unread count for that window, timestamps,
individual read actions and Mark all as read. Read state syncs across devices;
Mark all uses a trusted server timestamp covering all earlier events in the same
account/role scope. Customer/admin links open authorized order details. Kitchen/
waiter links use only their restricted operational queue; an order outside that
bounded current queue produces an honest unavailable notice, without fetching a
full financial record.

### Atomic notification generation and recipients

`functions/order_notifications.js` runs **inside** existing submit, transition and
payment transactions. It writes immutable events with deterministic SHA-256 IDs
derived from order ID + event type. Transaction retries and repeated actions cannot
create duplicates. No public notification-generation endpoint or background
trigger is needed; notification and order state commit together. Clients never
submit titles, event types, recipients or notification timestamps.

| Event | Customer owner | Authorized restaurant roles |
| --- | --- | --- |
| submitted | Yes | admin, waiter |
| accepted | Yes | admin, waiter, kitchen |
| preparing | Yes | admin, waiter, kitchen |
| ready | Yes | admin, waiter, kitchen |
| served | Yes | admin, waiter |
| payment_confirmed | Yes | admin |
| completed | Yes | admin |
| rejected | Yes | admin |
| cancelled | Yes | admin |

Historical orders predating this phase retain their real status history; old
notification events are not invented or retroactively backfilled.

| Collection | Schema and permissions |
| --- | --- |
| `notifications/customer-{eventHash}` | eventId, event, orderId, orderNumber, restaurantId/name, tableLabel, recipientUid, server createdAt. Only the permitted owning customer reads; all client writes denied. |
| `restaurantNotifications/{role}-{eventHash}` | Same operational reference fields plus recipientRole; no customer UID, money, payment state, instructions or staff identity. Only matching active verified restaurant-role memberships read. All client writes denied. |
| `notificationState/{uid}` | readThrough server timestamp + scope (`customer` or restaurantId:role:staffVersion). Own permitted read/write only; cursor cannot be forged into the future or another role. |
| `notificationState/{uid}/reads/{notificationId}` | readAt server timestamp only. Own reads; a write also verifies access to the related canonical notification. Ownership/recipients cannot be changed. |

New local composite indexes cover active own orders and customer/staff notification
feeds. Rules retain all existing profile, menu, order, payment, staff and QR
protections. Disabled/version-mismatched staff lose notifications and read-state
access. No new indexes, rules or Functions are deployed by these edits.

### Client architecture, alerts and FCM limitations

`lib/features/notifications/` contains typed events, repository, Firestore adapter,
auth-scoped ChangeNotifier, foreground transport, bell/banner and center. The
adapter joins a bounded feed, private cursor and at most two 30-ID receipt queries.
It cancels the whole composite subscription on failure; UID/role/membership loss
clears private state and listeners. Staff notification subscriptions additionally
require a live matching membership. No state-management package was added.

The first authoritative snapshot primes alerts silently. New event IDs may show
one non-disruptive banner and an optional SDK system sound. Replays, read markers,
cached snapshots and background events do not replay sounds. Banners default on;
sounds default muted. Preferences are in-memory for this signed-in session and
clear on logout/identity change. Browser autoplay/OS policy may keep optional
sounds silent; the app never changes system volume or permission settings.

`LocalInAppNotificationTransport` is a small future transport boundary with
`externalPushEnabled == false`. **These are actual Firestore-backed in-app
notifications, not background push delivery.** Firebase Emulator Suite has no real
FCM emulator. No messaging SDK, production token registration, external delivery,
FCM permission prompt, service worker or production push transport is enabled.
Production FCM requires separately reviewed configuration and authorization.
Notification/receipt retention cleanup and older-than-50 pagination are deferred;
the center explicitly describes its bounded history. Physical-device audio and
background push are not claimed as tested functionality.

### Phase 7 startup, preview and QA commands

Use the existing emulator setup below (`npm run emulators`, then local seeds).
The exact previews remain:

```powershell
flutter run -d chrome --web-port=5001 --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
flutter run -d emulator-5554 --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
```

Run these previews in separate terminals. Auth/Firestore/Functions/Storage remain
9099/8085/5002/9199; emulator project is `demo-smart-restaurant`, with localhost for
Web and 10.0.2.2 for Android. Missing/invalid environment never silently uses production.

```powershell
dart format lib test integration_test
flutter analyze
flutter test
npm run test:security
flutter build web --no-tree-shake-icons --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
$env:FIRESTORE_EMULATOR_HOST = '127.0.0.1:8085'
$env:FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099'
node tools/prepare_table_smoke.mjs
node tools/phase7_browser_test.mjs
node tools/prepare_table_smoke.mjs
node tools/web_smoke_test.mjs
flutter test integration_test/auth_emulator_test.dart -d emulator-5554 --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
flutter build apk --debug --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
```

The separate Phase 7 Chrome tool uses four independent browser contexts, retaining
simultaneous customer/admin/waiter/kitchen identities. It operates real forms and
staff actions while checking the customer's live timeline throughout, then checks
all role inboxes, private read/mark-all updates and narrow-screen navigation. Both
browser tools block/count production Firebase endpoints, including FCM. Screenshots
stay under ignored build/. The existing full smoke and debug QR regression remain.

The Android commerce integration now checks every tracking stage and notification,
offline/reconnect and real read/mark-all synchronization. Its four normal tests run
without a live Firebase production connection. To include the fifth cross-app QR
regression, retain/inject a fresh debug-browser fixture using the QR instructions
below; also opt into `TEST_ANDROID_CAMERA` when adb has granted camera permission.
Do not run browser menu mutations and Android commerce tests concurrently.

Security tests use the isolated `demo-smart-restaurant-tests` suite (9098/8086/5003/
9198) and leave interactive data alone. Browser/Android workflows retain auditable
test order/payment records. Browser temporary **unused tables** are cleaned only
using recorded creation ownership, never names or broad deletes. No genuine
restaurant order, payment or audit records are deleted to tidy test output.

### Phase 7 validation and changed files (14 December 2026)

| Check | Actual result |
| --- | --- |
| Formatting / analysis | `dart format lib test integration_test`; `flutter analyze` clean |
| Flutter unit/widget suite | 133 passed: all 120 existing tests plus 13 tracking/notification regressions |
| Isolated Firebase security/Functions suite | 72 passed: all 65 existing tests plus 7 real notification/security workflows |
| Android | All 5 integration tests passed; the extended commerce test also passed again after adding own-session cleanup |
| Four-session Chrome | Separate customer/admin/waiter/kitchen identities: full authoritative timeline and notification lifecycle, read/mark-all, mobile navigation and kitchen privacy passed |
| Existing full Chrome smoke | Complete Phase 1–6 workflow, guest linking/history, protected routing, table/menu/staff/analytics and scoped QA table cleanup passed |
| Debug Chrome QR regression | Generate/regenerate > Confirm, duplicate-click protection, pointer movement, copy, PNG export and actual QR decoding passed; zero render exceptions |
| Browser service isolation | Zero attempted production Firebase API calls in all three browser checks, including FCM endpoints |
| Web / normal debug APK | Both builds passed; Web used the documented icon-subsetting workaround |

Android asserts the demo project and explicit emulator endpoints; this is not a
packet-level traffic capture. Optional system audio depends on browser/OS policy
and was not physically tested. Notification/track timestamps display device-local
time. Screenshots, private QR fixtures and all build/test outputs remain ignored.
The tested order data is authoritative; no historical notification backfill,
external pushes, background delivery or retention/pagination beyond the documented
window is claimed.

Changed source groups:

- `functions/order_notifications.js`, `order_service.js`, `processing_service.js`:
  atomic deterministic events in the existing trusted transactions.
- `firestore.rules`, `firestore.indexes.json`: scoped immutable feeds/private read
  markers and the required bounded-query indexes; not deployed.
- `lib/features/notifications/`: models, repository, composite Firestore stream,
  private auth/membership lifecycle, local-only transport and responsive UI.
- `lib/features/orders/`: live tracking/timeline, active order section, restricted
  staff links, typed status history and safe own-UID offline snapshots. Cached
  records from a previous account never render before a server authorization check.
- `app.dart`, `main.dart`, `auth/session_host.dart`, customer home/shell and
  management shell: injection, guarded routes and notification entry points.
- New Flutter/Firebase notification tests, existing test repository helpers,
  extended Android integration, `tools/phase7_browser_test.mjs` and existing smoke
  session cleanup. QA ends only its own dining fixtures and keeps audit evidence.
- `README.md`, `AGENTS.md`, and the pubspec description. No runtime dependencies,
  Firebase client registration, QR layout, production configuration or deployed
  rules changed.

## QR dialog correction (14 December 2026)

The original debug-Chrome failure started with **`LayoutBuilder does not support
returning intrinsic dimensions`**. `material_ui`'s `AlertDialog` measured intrinsic
dimensions through `QrImageView`'s internal `LayoutBuilder`. The subsequent
un-sized RenderBox hit tests and `mouse_tracker` assertions were consequences.
The backend had already rotated the QR successfully, exactly once. No Flutter SDK
or error handlers were changed to conceal exceptions.

The printable invitation now uses a finite-width `Dialog`, scrollable content,
an explicitly square QR and wrapping action buttons. It displays the restaurant
and table, supports copying the private invitation link, PNG export and Close.
Confirmation is removed before the request/result route opens. A single-flight
guard covers confirmation, generation and the result; errors warn that a rotation
may already have succeeded instead of silently retrying. Export waits for a
painted, sized boundary and releases its image resources. QR hashing, revocation,
session expiry, staff membership checks, Functions and security rules are unchanged.

Hot-restart the existing development application to load the fix. Preview commands
and emulator ports below are unchanged. For an independent **debug** browser check
without stopping the normal port-5001 server, run in a separate terminal:

```powershell
flutter run -d web-server --web-hostname=localhost --web-port=5004 --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
```

Then, with the interactive emulators running:

```powershell
$env:FIRESTORE_EMULATOR_HOST = '127.0.0.1:8085'
$env:FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099'
$env:QR_TEST_URL = 'http://localhost:5004'
node tools/qr_dialog_browser_test.mjs
```

This uses actual Chrome clicks for Generate and Regenerate > Confirm, rapid
duplicate clicks, pointer movement, desktop/mobile resizing, copy and download.
It captures Flutter **console** exceptions as well as JavaScript exceptions;
release-only browser tests previously missed the intrinsic-layout assertion.
The exported Flutter PNG is fed through the real web QR decoder using synthetic
camera video. Production Firebase endpoints are blocked and attempts are counted.
Screenshots, private invitation fixtures and manifests stay under ignored `build/`.

### Temporary QA tables

Six legacy `Browser QA` tables were verified against their actual creation audits,
test principals and immutable timestamps, then removed only after proving they had
no orders or sessions. Sample tables and original audit records were preserved.
Names alone never authorize cleanup. Both browser tools now record their fresh QA
owner and run start time, and clean only that owner's unused audited table records.
Tables linked to orders, unknown/active/linked-user sessions or conflicting records
are retained. The QR regression may remove explicitly recorded, freshly created
anonymous **ended** test sessions; all other sessions are retained.

`tools/qa_table_cleanup.mjs` is a local maintenance helper, never a callable or UI
operation. It requires exact loopback Auth/Firestore ports and a matching demo
project. Five isolated-emulator tests cover ownership, references, dry runs,
timestamp mismatches and rejection of production/wrong endpoints. If a browser run
is interrupted, inspect its private manifest before recovering cleanup:

```powershell
node tools/qa_table_cleanup.mjs --manifest build/qr-fix-qa/run.json --dry-run
node tools/qa_table_cleanup.mjs --manifest build/qr-fix-qa/run.json
# The full existing smoke tool records build/phase6-qa/table-cleanup-run.json.
```

For cross-app validation set `$env:QR_KEEP_FIXTURE = '1'` **before** the QR browser
test. It preserves that run's invitation/table for the optional Android integration
(`--dart-define=TEST_BROWSER_QR=true`). After Flutter installs its test APK, copy
`build/qr-fix-qa/android-invitation.json` into the app's private files using `adb
shell run-as`; the test never prints the private link. The optional test connects
that browser invitation as an Android guest, renders/regenerates it as an admin,
copies/exports PNG and connects a new guest using the newly copied link. It ends
and removes only its own known test sessions, restores the clipboard and removes
the private device fixture. To repeat this optional five-test run, start this
command with the retained browser fixture still valid:

```powershell
flutter test integration_test/auth_emulator_test.dart -d emulator-5554 --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001 --dart-define=TEST_BROWSER_QR=true --dart-define=TEST_ANDROID_CAMERA=true
```

In another terminal, after `Installing ... app-debug.apk` completes and while the
first four tests run (before the fifth begins):

```powershell
$qrAdb = 'C:\Android\Sdk\platform-tools\adb.exe'
& $qrAdb -s emulator-5554 shell pm grant com.smartrestaurant.smart_restaurant android.permission.CAMERA
& $qrAdb -s emulator-5554 shell run-as com.smartrestaurant.smart_restaurant mkdir -p files
Get-Content build/qr-fix-qa/android-invitation.json -Raw | & $qrAdb -s emulator-5554 shell "run-as com.smartrestaurant.smart_restaurant sh -c 'cat > files/qr_validation_fixture.pending && mv files/qr_validation_fixture.pending files/qr_validation_fixture.json'"
```

The test APK is reinstalled by Flutter, so copying before installation will lose
the fixture. QR form text entry uses Flutter's test input to avoid native IME
replaying stale values; the camera, rendering, clipboard, PNG export, Auth and
Functions calls are real emulator/native operations. Run the scoped manifest
cleanup, then remove `Env:QR_KEEP_FIXTURE` after cross-app testing. These are
emulator checks; physical paper scanning, device camera controls and vendor gallery
behavior still require physical-device testing.

### Actual QR fix validation

| Check | Result |
| --- | --- |
| `dart format lib test integration_test` | Passed, 96 files |
| `flutter analyze` | Passed, no issues |
| `flutter test` | All 120 passed (112 existing + 8 QR dialog regressions) |
| `npm run test:security` | All 65 passed (60 existing + 5 isolated QA-cleanup tests) |
| Real debug Chrome QR regression | Generate/regenerate, rapid Confirm clicks, pointer movement, responsive dialog, copy, PNG and real decoder passed; zero rendering exceptions |
| Existing full Chrome smoke | All Phase 1–6 flows passed, including the paid/completed order lifecycle and protected routes |
| Browser production API guards | Zero attempted production Firebase requests in both browser runs |
| Android integration | All 5 passed, including browser-to-Android table connection, native admin QR rendering/copy/PNG export and reconnection with the new link; camera start/stop passed |
| Web build | Passed with the documented `--no-tree-shake-icons` workaround |
| Normal Android debug APK | Passed; exported Android PNG also verified present in Downloads |
| QA fixture cleanup | Six audited legacy tables plus this fix's own temporary tables removed safely; original audits and data linked to orders preserved |

Android checks assert the demo project/local endpoints; they do not claim packet
interception. No production service, rule or SDK changes were made. Changed source:
`admin_tables_screen.dart`, `printable_qr_dialog.dart`, optional QR-codec injection
in `app.dart`/`session_host.dart` and test helper; new dialog regressions and extended
Android integration; scoped cleanup and debug browser tools/tests; existing smoke
cleanup; `package.json`/lockfile (explicit test-only `pngjs`, already transitive);
this README and `AGENTS.md`. All captures, local manifests, PNGs, APKs and private
test invitations remain ignored build artifacts.

## GitHub workflow

Repository: [atiqurrehman112/smart_restaurant](https://github.com/atiqurrehman112/smart_restaurant).
After each successfully tested development phase, review the changes and staged
files, create a meaningful commit and push to the verified repository. The user
has provided standing authorization for this workflow in `AGENTS.md`. Never push
incomplete/failing work, private credentials, local environment files, emulator
data, dependencies or build outputs. Keep required Firebase client configuration
and source/assets/lockfiles. Preserve history; never force push. Firebase deployment,
billing changes and production staff provisioning still require separate approval.

## Phase 6 setup and preview

Use PowerShell in `C:\Projects\smart_restaurant`. Keep one Firebase suite running:

```powershell
flutter pub get
npm ci
npm ci --prefix functions
$env:JAVA_HOME = 'C:\Program Files\Android\Android Studio\jbr'
$env:PATH = "$env:JAVA_HOME\bin;$env:PATH"
npm run emulators
```

In a second terminal, seed missing records, then migrate existing development
staff and orders to Phase 6:

```powershell
$env:FIRESTORE_EMULATOR_HOST = '127.0.0.1:8085'
$env:FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099'
npm run seed:menu
npm run seed:operations
```

These commands require the exact loopback endpoints and demo project; they cannot
seed production. Menu seeding preserves edits. Operations backfill preserves
roles, access states and order snapshots, creates missing memberships/projections,
and atomically rebuilds derived daily aggregates. It is bounded to 100 orders,
payments and days, plus 1000 Auth accounts; larger datasets are refused. Run it
before processing legacy orders. Existing staff must sign out/in for new claim
versions. Rerunning never reactivates a disabled membership.

Preview in separate terminals with `emulator-5554` running:

```powershell
flutter run -d chrome --web-port=5001 --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
```

```powershell
flutter run -d emulator-5554 --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
```

Ports remain Auth 9099, Firestore 8085, Functions 5002, Storage 9199 and UI 4000;
web is 5001. Web uses localhost and Android uses 10.0.2.2. Emulator mode never falls
back to production. Production Firebase registration remains unchanged.

### Development staff and the complete workflow

Bootstrap a protected development admin with the existing emulator-only CLI.
Choose your own email and password; application forms never prefill credentials:

```powershell
$env:FIRESTORE_EMULATOR_HOST = '127.0.0.1:8085'
$env:FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099'
$staffEmail = Read-Host 'Development admin email'
$staffSecret = Read-Host 'Development password (8+ characters)' -AsSecureString
$env:TEST_STAFF_PASSWORD = [System.Net.NetworkCredential]::new('', $staffSecret).Password
npm run provision:staff -- --email "$staffEmail" --role admin --restaurant smart-restaurant-sample
Remove-Item Env:TEST_STAFF_PASSWORD
```

Repeat with separate chosen emails and `--role waiter` / `--role kitchen` for
ready-to-login fixtures. The CLI writes claims and active memberships. The UI/API
cannot create, demote, disable or remove administrator/owner memberships.

Alternatively, **Staff Management > Create development staff** creates waiter/
kitchen fixtures and sends a local Auth password-reset action. Open that action
from the Auth emulator output/email action UI, set a password and sign in. No
password or action token is returned by the callable. Verification is explicitly
pre-marked only for these emulator fixtures; this is not production onboarding.
If delivery fails, use the existing Forgot Password screen to resend. Existing
customer identities are rejected rather than converted or reassigned.

Test the complete flow using separate customer and staff sessions:

1. Customer/guest connects a table invitation and places an order.
2. Waiter finds it and selects **Accept Order**.
3. Kitchen selects **Start Preparing**, then **Mark Ready**.
4. Waiter selects **Mark Served**.
5. Admin > Orders selects **Confirm payment**, choosing cash, card at counter or
   another manually received method. No card transaction is processed.
6. Admin selects **Complete Order**. Existing customer details/history show the
   authoritative status and payment updates.

**Staff Management > Manage ...** changes waiter/kitchen role and active state
with confirmation. Membership is invalidated/versioned before Auth changes and
refresh-token revocation. Staff sign in again afterward. Use this module for
access changes: Auth-console-only disabling cannot update the membership checked
by Firestore rules. Partial cross-service failures fail closed; refresh/retry the
access change to resynchronize.

### Phase 6 architecture and permissions

`lib/features/management/` contains the responsive shell, membership gate,
Firestore/Functions repository, queues/actions, kitchen columns, staff forms and
analytics. Existing customer, menu, cart and table modules are reused. Desktop
navigation collapses to accessible icon buttons; narrow screens use a drawer.
Protected staff screens and sensitive dialogs require live server membership and
bind to the original UID/role/restaurant/version. Cached membership never grants
access. Scoped dialogs use the inner Navigator so AuthScope remains available.

| Role | Permitted operations |
| --- | --- |
| Admin | Own-restaurant overview/analytics, menu/table/staff management, operational transitions, eligible rejection/cancellation, manual payment and paid completion |
| Waiter | Restricted pending/accepted/preparing/ready/served records; accept pending and serve ready orders |
| Kitchen | Restricted accepted/preparing/ready records; start preparation and mark ready |
| Customer/guest | Existing own-order/history access; no staff/payment/audit/status mutations |

Claims contain role, restaurantId and staffVersion. `staffMembers/{uid}` stores
uid, displayName, email, role, restaurantId, active, protected, version, timestamps
and optional invitation metadata. Every privileged transaction re-reads matching
active membership. The callable wrapper also checks the current Auth disabled
flag. Rules check membership/version for protected reads; stale tokens cannot
bypass a changed membership.

| Collection | Purpose / access |
| --- | --- |
| `orders/{id}` | Existing financial/customer record plus businessDay/timeZone, lifecycle timestamps, paidAt and confirmedPaymentMethod. Owner customer and active assigned admin read. |
| `orders/{id}/statusHistory/{event}` | Previous/new status, event, trusted staff UID/role, reason and server timestamp. Initial event preserved; customer owner/admin read only. |
| `operationalOrders/{id}` | Number, restaurant/table, status, food names/quantities/options/notes/instructions, canonical preparation estimate and timestamps. No customer UID, session ID, money or payment fields. Staff read only permitted stages/restaurant. |
| `restaurantPayments/{orderId}` | One manual receipt: canonical amount/currency, cash/card_counter/other method, note, paid status, confirmer, business day and server timestamp. Admin read only. |
| `restaurantDaily/{rid}--{day}` | Daily submissions/current cohort statuses, confirmed sales/payments, paid dish quantities and actual preparation samples. Admin read only. |
| `staffMembers/{uid}` | Versioned membership. Scoped admins list; staff can read their own membership metadata even when inactive. No client writes. |
| `_staffActions/{hash}` | Server-only UID/request fingerprint for processing retries. |
| `auditLogs/{id}` | Protected status/payment/staff/settings actions, scoped admin read only. |

Order creation atomically writes its operational projection and submission
counter alongside the existing idempotent order. Processing updates the order,
projection, history, audit, retry record and daily aggregates together. Kitchen/
waiter are denied full order, status-history, payment and analytics documents:
Firestore cannot redact fields, so the projection is the actual privacy boundary.
Profile/QR/session/Storage protections remain. Protected collections deny client
writes, including client changes to roles, money, status, history and aggregates.

New callables: transitionOrder, confirmRestaurantPayment, getOperationsContext,
saveOperationsSettings, inviteRestaurantStaff and setStaffAccess. Existing menu/
table operations now also enforce active membership. Nothing deploys automatically.

### Lifecycle, payments and analytics definitions

Normal lifecycle: `pending -> accepted -> preparing -> ready -> served -> completed`.
Admins may reject pending or cancel pending/accepted **unpaid** orders. Reasons
must contain 3–240 characters. Kitchen advances accepted/preparing; waiters accept/
serve. Skipped, backward and terminal mutations are rejected. Completion requires
served + paid. Existing orders can finish after a table session ends; new checkout
still independently enforces session expiry/revocation.

Actions carry a request ID and expected previous status. Transactions validate
current state and membership; fingerprints reject key reuse for another action.
Repeated/concurrent same-target actions cannot duplicate history. Manual payments
are admin-only, served-only, use the authoritative total, and create one receipt
keyed by order ID. No gateways, refunds or loyalty credits exist.

Restaurant timezone defaults to Asia/Karachi; configured currency remains PKR.
Timezone changes after the first order require a separate historical migration.
Analytics definitions:

- Submissions/current status counts use the trusted submission business day.
  Overview shows today's cohort; date ranges allow up to 31 calendar days.
- Sales and popular paid dishes use the server payment-confirmation business day.
  Pending, rejected/cancelled and unpaid orders are not revenue.
- Preparation uses real preparingAt/readyAt timestamps, grouped by submission day.
  An average requires at least two samples.
- Table occupancy uses server time/current versions when overview is refreshed;
  inactive tables are excluded.
- UI elapsed clocks are presentation only. Delay warnings require a purchased
  menu preparation estimate and an order currently preparing.

Daily aggregates avoid order scans. Admin orders show the newest 100; operational
queues show the first 100 active/recently served records, oldest first. Staff lists
are bounded to 100, timelines to 20. No load-more UI or advanced accounting exists.

### Phase 6 testing and limitations

```powershell
dart format lib test integration_test tools/export_sample_menu.dart
flutter analyze
flutter test
npm run test:security
flutter test integration_test/auth_emulator_test.dart -d emulator-5554 --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
flutter build web --no-tree-shake-icons --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
flutter build apk --debug --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
```

Optional native virtual-camera cycles use `--dart-define=TEST_ANDROID_CAMERA=true`
after granting the app camera permission in the emulator. Physical paper scans,
device controls and Android PNG export still require physical-device checks.

After building web and seeding the local suite:

```powershell
$env:FIRESTORE_EMULATOR_HOST = '127.0.0.1:8085'
$env:FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099'
node tools/prepare_table_smoke.mjs
node tools/web_smoke_test.mjs
```

Chrome smoke uses an isolated profile, rotates the dedicated QA Browser QR, creates
local fixtures, places/processes a real emulator order, temporarily edits/restores
a sample price and adds staff/table records. Use the seeded development dataset.
Video is synthetic. Production Firebase endpoints are blocked and zero attempted
production API calls are required. Android checks assert demo project/emulator
endpoints; packet-level interception is not claimed. Isolated security tests keep
their separate project/ports and never clear interactive emulator data.

Changed areas: management UI/repository/gates, scoped routing/dialogs, Functions
staff/security/processing/aggregate modules, atomic projections, rules/indexes,
strict local migration/provisioning tools, Flutter/backend/browser/device tests,
README and AGENTS. Logs/screenshots/artifacts remain ignored under build/phase6-*.
Actual Phase 6 validation (13 December 2026):

| Check | Actual result |
| --- | --- |
| Dart format / Flutter analyze | Passed; 96 Dart files, no analysis issues |
| Flutter unit/widget tests | 112 passed, including existing customer/Auth/cart/QR tests and responsive staff screens/dialog guards |
| Isolated Firebase security/Functions tests | 60 passed, including lifecycle/races/retries, reasons, payments, projections, staff/version restrictions and real aggregates |
| Android emulator integrations | All four passed. The live menu/checkout/history integration now also processes the order through actual waiter/kitchen/admin RPCs and verifies customer-visible completed/paid state. |
| Native camera cycles | Emulator start/stop and fallback checks passed with TEST_ANDROID_CAMERA=true; physical decoding is not claimed. |
| Chrome smoke | Passed on final web build: QR/customer order, guest linking/history, waiter acceptance, kitchen preparation/ready, waiter serving, admin payment/completion, customer status, staff/table/menu management and analytics |
| Production isolation | Browser recorded zero attempted production Firebase API calls; Node fetch guards also require zero nonlocal attempts. Android verifies demo project/emulator endpoints; no packet interception claim. |
| Web build | Passed with documented icon workaround; Wasm compatibility dry run succeeded |
| Normal Android debug APK | Passed, explicit emulator environment |
| Repeated operations backfill | Passed; every derived count, paid-sales value and preparation sample stayed identical |
| Git diff / artifact review | Passed; client configuration preserved and credentials/generated outputs excluded |

Screenshots are local in `build/phase6-qa/`. Final artifacts are `build/web/` and
`build/app/outputs/flutter-apk/app-debug.apk`; these are never committed.

Production onboarding/migration/index deployment, retention cleanup and load tests
need separate review. Installed Node 24 runs emulators; the configured Functions
target remains Node 22. No global SDK or Windows security configuration changes.
Notifications, assistance, reviews, loyalty, online payments and inventory remain
unimplemented.

## Earlier Phase 5 setup and preview

Use PowerShell in `C:\Projects\smart_restaurant`. Start the Firebase suite in one
terminal (leave an already-running suite intact):

```powershell
flutter pub get
npm ci
npm ci --prefix functions
$env:JAVA_HOME = 'C:\Program Files\Android\Android Studio\jbr'
$env:PATH = "$env:JAVA_HOME\bin;$env:PATH"
npm run emulators
```

Services remain Auth **9099**, Firestore **8085**, Functions **5002**, Storage 9199
and UI 4000. The isolated test suite uses different ports/project as documented
below. Missing/invalid environment configuration fails closed; no production
registration, data, provider settings, deployed rules or billing is modified.

Seed the original eight categories and 24 dishes, ordering settings, restaurant
and 12 tables from a second terminal:

```powershell
$env:FIRESTORE_EMULATOR_HOST = '127.0.0.1:8085'
$env:FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099'
npm run seed:menu
```

The command exports the existing Dart sample fixture into ignored
`build/sample-menu.json`, validates its records and creates missing Firestore
documents only. Stable IDs prevent duplicates. Rerunning preserves administrator
edits, availability, archived records, prices, orders and table sessions. All
seed helpers require the demo project and exact loopback emulator endpoints;
they cannot seed production. The local repository remains a test/seed fixture;
the actual app always injects the Firestore repository and never falls back to it.

Restart the Flutter runners in separate terminals:

```powershell
flutter run -d chrome --web-port=5001 --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
```

```powershell
flutter run -d emulator-5554 --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
```

Web services use localhost; Android emulator services use `10.0.2.2`. This QR base
is explicitly development/same-computer only. Physical-device networking requires
a separately configured reachable HTTPS app and safe emulator endpoints, as
explained in the retained QR documentation below.

Provision a verified emulator-only admin using the existing `npm run provision:staff`
command below with restaurant `smart-restaurant-sample`. Table Management remains
available. Open **Menu Management** to add/edit/archive dishes, manage categories,
choose bundled image previews, set prices/preparation estimates/options/flags,
search/filter and configure per-order charges or pause ordering. All mutations
go through authenticated, restaurant-scoped admin callables. Staff editor screens
also hide immediately if UID, role or restaurant assignment changes.

For a same-computer table invitation:

```powershell
npm run qr:generate -- --table table-01 --base http://localhost:5001 --local-only --out build/qr/local-table-01.png
```

Use its private `.url.txt` in **Scan QR**, or use the admin printable export. Browse
the live menu, customize food, open the cart and continue to **Secure checkout**.
Local estimates remain visible offline; unavailable/changed selections are flagged.
The server must supply a fresh quote before Place Order is enabled. Payment is at
the restaurant; no online payment is collected.

## Phase 5 data model and access

| Path | Data / access |
| --- | --- |
| `restaurants/{rid}/menuCategories/{id}` | id, restaurantId, name, sortOrder, archived, server timestamps. Permitted diners read active records; assigned admins also read archives. |
| `restaurants/{rid}/menuItems/{id}` | Stable item/category/restaurant IDs, name/description, integer priceMinor, bundled imageAsset, preparationMinutes, availability/featured/popular/chefSpecial/archive flags, embedded typed size/add-on options and server timestamps. |
| `restaurants/{rid}/orderingSettings/current` | enabled, PKR currency, integer chargesMinor (initially zero), restaurantId and server timestamps. |
| `restaurants/{rid}/menuMetadata/current` | Server-only revision/update metadata for administration. |
| `orders/{id}` | Random unique ID, restaurant-scoped orderNumber, restaurant/table name and label snapshots, customerUid, sessionId, immutable purchased item/options/notes/price snapshots, instructions, subtotalMinor, chargesMinor, totalMinor, currency, status, paymentMethod/status and server timestamps. |
| `orders/{id}/statusHistory/created` | Initial pending event, customer actor type and server timestamp, created atomically with the order. |
| `_checkoutQuotes/{id}` | Server-only UID, normalized intended cart/session/restaurant, canonical priced snapshot/fingerprint, five-minute server expiry and consumed orderId. |
| `_orderRequests/{hash}` | Server-only retry mapping bound to authenticated UID and client key, quoteId, confirmed orderId and creation metadata. |
| `_orderCounters/{rid}` | Server-only monotonic sequence used atomically for restaurant-scoped numbers such as SR-000001. Global order IDs remain independent and unique. |

Options have stable id, name, `size`/`addOn` kind, integer priceDeltaMinor and
availability. PKR entry is parsed as decimal text into integer paisa, never using
floating-point arithmetic. All catalogue/pricing/settings writes are denied to
database clients, including admins. Administrators mutate only their trusted
claim-assigned restaurant through `saveMenuItem`, `saveMenuCategory` and
`saveOrderingSettings`. Only the eight licensed bundled asset paths are accepted;
uploads are deferred.

Customer menu queries exclude archives and require a permitted verified or
anonymous account and an active restaurant. Staff access is scoped by verified
claims and restaurant assignment. Customers read only their own orders/history;
assigned verified admin/waiter/kitchen accounts read their restaurant's orders.
Incoming UI does not display customer names, emails or UIDs. Profiles retain their
original owner-only rules. All client order/status/payment/history writes and all
internal metadata reads/writes are denied. Storage and unfinished features remain
denied. Required query indexes are included locally; nothing is deployed.

The planned lifecycle values are `pending`, `accepted`, `preparing`, `ready`,
`served`, `completed`, `rejected` and `cancelled`. Phase 5 creates **pending** /
**unpaid** / **at_restaurant** only. It exposes no status-transition or payment
confirmation endpoint and never fabricates progress or preparation deadlines.

## Server quotes, confirmation and safe retries

`createCheckoutQuote` accepts only restaurant/session IDs, item IDs, quantities,
supported size/add-on IDs and bounded instructions. It checks the actual UID and
customer permissions, active restaurant/table, session ownership/expiry/status and
restaurant/table authorization versions, then reads current category/item/option
availability and ordering settings. It calculates canonical integer totals and
stores a private five-minute quote. There is no offline/sample-data checkout path.

The checkout UI displays the verified restaurant/table and canonical line/options/
instruction/totals summary. If it differs from the frozen cart estimate, the
customer must explicitly confirm the changed prices/options/charges. Cart contents
are retained on quote errors, unavailable selections, expired sessions or failed
submission; reconnection is offered without emptying the cart.

Before `submitOrder`, the app generates and durably saves a random request key with
UID and quoteId. Android uses app-private SharedPreferences through a small native
channel; web uses UID-scoped localStorage. No cart contents, notes, email or auth
credentials are stored there. Storage failure prevents sending an unsafe request.
This recovery metadata deliberately survives restart/logout for that same UID;
another user cannot recover or authorize it. An unlinked guest still loses access
to its anonymous identity on logout, so link first if you need later order access.

Submission accepts only the key and quoteId. A Firestore transaction reads the
retry record and quote. For a new order it independently rechecks the session and
current canonical menu/settings. Any changed quote must be refreshed and reviewed.
It creates the order, counter increment, pending history event, retry record and
quote consumption atomically. A retry returns the existing order, including after
later menu/session changes. Key reuse with another quote is rejected. A consumed
quote cannot create a second order even if its caller changes the key.

`getOrderOutcome` resolves an ambiguous result by the original UID/key/quoteId.
An absent outcome is not represented as success. The UI offers **Check order
outcome** and **Retry same request**, preserving the original key instead of
creating another intent. Confirmed results remove only unchanged submitted cart
entries, preserving edits/new entries made during a request. Order details and
history then read the authoritative Firestore records; future menu edits cannot
change purchased snapshots. Local carts remain memory-only and clear on reload.

Limits: 1–30 entries, 1–20 portions per entry, 100 total portions, 20 supported
options per dish, 240 characters per line note, 500 per order instruction, bounded
integer prices/charges/totals. Per-UID minute limits: 20 quotes, 15 submits and 60
outcome lookups. Histories/incoming queues show the latest 50 records. Menu reads
are bounded to 200 items/100 categories. Expiry/revocation never relies on cleanup;
private quote/retry retention cleanup is deferred.

## Phase 5 validation and artifacts

```powershell
dart format lib test integration_test tools/export_sample_menu.dart
flutter analyze
flutter test
npm run test:security
flutter test integration_test/auth_emulator_test.dart -d emulator-5554 --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
flutter build web --no-tree-shake-icons --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
flutter build apk --debug --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
```

The icon workaround is retained for this host's documented Windows restriction.
Chrome smoke after building the web app and starting/seeding the local suite:

```powershell
$env:FIRESTORE_EMULATOR_HOST = '127.0.0.1:8085'
$env:FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099'
node tools/prepare_table_smoke.mjs
node tools/web_smoke_test.mjs
```

It uses real local SDKs, blocks production Firebase endpoints and checks zero
attempts. The new flow places a genuine emulator order, verifies history after
guest linking, assigned staff reads and menu price administration. QR video remains
synthetic, not a physical-paper scan. Android integration also checks actual live
Firestore menu updates and real checkout, along with the preserved Auth/cart/QR
tests. Device SDKs assert explicit demo project and emulator hosts; Android packet
capture is not claimed. Optional camera-cycle commands are retained below.

Changed areas: `functions/commerce_security.js`, `menu_service.js`, `order_service.js`
and callable exports; catalogue live/admin repositories, codecs and editors;
`features/orders/` models/repositories/recovery/controller/screens; cart/customer/
auth routing and staff access guards; native recovery channel; menu seeding/export
tools; rules/indexes; Flutter/Functions/browser/device tests; project documentation.
Production registration and licensed food assets are preserved; no new dependency
package is required.

Actual Phase 5 checks (13 December 2026): **99 Flutter tests**, **47 isolated
Firebase security/Functions tests**, and **four Android integration tests** passed.
Flutter analysis reports no issues. These counts include the previous phase's
tests. Checkout tests also cover ambiguous responses, durable storage failures,
duplicate presses, UID changes, price confirmation and narrow/wide layouts.

| Final check | Actual result |
| --- | --- |
| Dart format | Passed; 88 files, final run changed none |
| Flutter analyze | Passed; no issues |
| Flutter unit/widget tests | 99 passed |
| Isolated Firebase security/Functions tests | 47 passed |
| Android integrations, emulator-5554 | Four passed, including real menu updates, order creation/details/history and preserved Auth/cart/QR flows |
| Chrome smoke | Passed: actual orders, linked guest history, admin table/menu edits, all staff reads and fresh-document direct QR login |
| Production isolation | Browser guard recorded zero attempted production Firebase API calls; Node tests also assert zero nonlocal fetch attempts. Android asserts demo project/emulator configuration; packet-level interception is not claimed. |
| Web build | Passed with the documented icon workaround; Wasm compatibility dry run succeeded |
| Normal Android debug APK | Passed with explicit emulator environment |
| Repeated menu seed | Passed; eight categories/24 dishes, existing edits preserved |
| Git diff checks | Passed; credentials/generated outputs excluded from the backup |

Local logs/screenshots are under ignored `build/phase5-*` paths. The browser tool
scrolls real controls into view and opens its final external QR case in a fresh
document, avoiding leftover staff test routes. These are actual SDK/emulator
integration checks; camera video is synthetic. Build artifacts remain local:
`build/web/` and `build/app/outputs/flutter-apk/app-debug.apk`.

Known limits: no staff status transitions or online payments; incoming/history
queries show the latest 50 orders without a load-more interface. Menu reads are
bounded to 200 dishes/100 categories. Bundled category photography is illustrative;
production image uploads are deferred. Quote/retry records have no automatic
retention cleanup yet. Physical-paper scanning, device-specific camera controls
and Android PNG export still need physical-device checks. Production deployment,
provider configuration, index rollout and production load testing are not part
of these emulator checks. The Functions emulator uses installed Node 24 while
the configured deployment runtime remains Node 22; the CLI reports this difference.

## Earlier Phase 4 setup and implementation record

Run these commands from `C:\Projects\smart_restaurant` in PowerShell. Keep the
emulator terminal running. Production configuration and deployed rules are untouched.

```powershell
flutter pub get
npm ci
npm ci --prefix functions
$env:JAVA_HOME = 'C:\Program Files\Android\Android Studio\jbr'
$env:PATH = "$env:JAVA_HOME\bin;$env:PATH"
npm run emulators
```

This starts Auth 9099, Firestore **8085**, Functions **5002**, Storage 9199 and
UI 4000. Functions target the supported Node.js 22 runtime; this machine's Node 24
can run the emulator but Firebase CLI reports the version difference. No global
Node/SDK settings are changed. See [Firebase runtime documentation](https://firebase.google.com/docs/functions/manage-functions#node.js).

If the previous Auth/Firestore/Storage suite is already running, leave it intact.
Start only the new Functions emulator in another terminal:

```powershell
$env:FIRESTORE_EMULATOR_HOST = '127.0.0.1:8085'
$env:FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099'
if (!(Test-Path functions/.env.local)) { Copy-Item functions/.env.example functions/.env.local }
firebase --config firebase.functions-local.json emulators:start --only functions --project demo-smart-restaurant
```

This separate config uses Functions 5002, hub 4402 and logging 4502. It never
starts or resets the existing database. The public `.env.local` flag explicitly
links discovery/runtime to the existing demo loopback suite; parent-shell service
variables alone are not inherited by Firebase CLI discovery. Copy the example only
if `.env.local` does not already contain local settings you need. The flag never
overrides suite-provided endpoints or the isolated test project. For the complete
suite use `npm run emulators`.

Seed the sample restaurant and Table 01–12 in a second terminal:

```powershell
$env:FIRESTORE_EMULATOR_HOST = '127.0.0.1:8085'
$env:FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099'
npm run seed:tables
```

Seed uses stable IDs (`smart-restaurant-sample`, `table-01`…`table-12`), capacities
4/6 and server timestamps. It creates missing records only, preserving rotations,
edited/inactive tables and sessions. Every helper rejects non-loopback endpoints
and uses only `demo-smart-restaurant`; no service-account credentials are needed.

Web preview (port **5001**) and Android preview, each in its own terminal:

```powershell
flutter run -d chrome --web-port=5001 --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
```

```powershell
flutter run -d emulator-5554 --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
```

The base above is explicitly **development / same-computer only**. Android services
use `10.0.2.2`; the QR describes the desktop web app, never an Android backend URL.
A normal physical phone cannot open your computer using `localhost`. For physical
phone QR testing, configure a reachable HTTPS customer-web base and separately
configure a safe reachable emulator environment; that physical-device networking
is outside these loopback-only launch commands. Never print localhost codes for
restaurant deployment. Missing `QR_WEB_BASE_URL` disables camera/link connection
with a clear setup message; browsing, cart and auth remain available.

Provision a local test admin (provide your own password; no prefilled credentials):

```powershell
$env:FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099'
$env:TEST_STAFF_PASSWORD = Read-Host 'Choose an emulator-only test password'
npm run provision:staff -- --email your-admin@example.test --role admin --restaurant smart-restaurant-sample
Remove-Item Env:TEST_STAFF_PASSWORD
```

Sign in with that email/password. Table Management shows available/in-use/inactive
tables, add/edit/activate/deactivate, one-time QR generation, PNG export and active
session revocation. Regeneration asks for confirmation. PNGs include restaurant,
table and a development label where applicable; web downloads and Android 10+
Downloads export are supported without broad storage permission. Other staff
features remain placeholders; waiter/kitchen have no table-management permission.

Generate an emulator-only development QR from the CLI:

```powershell
$env:FIRESTORE_EMULATOR_HOST = '127.0.0.1:8085'
$env:FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099'
npm run qr:generate -- --table table-01 --base http://localhost:5001 --local-only --out build/qr/local-table-01.png
```

The CLI writes a QR PNG and a private `.url.txt` alongside it under ignored
`build/`. It never prints the reference. Use the labelled admin export for table
signage. Copy the private URL file into **Scan QR → Table QR link → Validate table
link**, or open it in the configured web app and continue through login/guest login
to **Connect pending invitation**. A valid connection shows restaurant, table and
expiry. End Session disconnects without deleting the local cart. Generation rotates
the previous reference and revokes that table's existing authorizations.

## QR architecture and session policy

URL format: `<configured-base>/#/table/v1/<reference>`. The reference is 32
cryptographically random bytes encoded as 43 base64url characters. There are no
table numbers, user data, credentials or claims in the URL. The fragment avoids
HTTP request/referrer logging. The parser accepts only the configured origin,
path and exact version; it never opens an arbitrary scanned destination.

Android camera scanning uses bundled ML Kit through maintained
[mobile_scanner](https://pub.dev/packages/mobile_scanner); web uses its supported
browser decoder. Camera permission is requested only after **Start camera**.
Denied/unavailable cameras have a paste fallback. Flashlight and camera switching
appear only when supported. Leaving/backgrounding disposes camera resources;
reopening requires another tap. The initial native permission prompt is allowed
to complete through transient inactivity. Detections are throttled and submissions
debounced; a temporary backend check cannot permanently suppress a scanned code.
Server transactions also deduplicate same-table connects.

Android excludes the optional legacy `firebase-iid` push-token provider pulled in
by Functions. It otherwise attempts non-emulated push registration and rejects
the safe dummy emulator API key. Its interop interface remains; Auth, Firestore
and Functions still use the real SDKs. The Android app pins Functions **23.0.1**,
which makes that provider optional; 23.0.0 requires it at startup. Other Firebase
SDK versions/configuration are preserved. Push messaging is not implemented.

Pending web references are held in tab-scoped sessionStorage for 10 minutes, with
the original fragment replaced after capture. They survive login and guest linking.
They authorize no feature by themselves. Active sessions are restored only through
the backend, checked on resume/every 30 seconds and rechecked before checkout.
Offline/unavailable/expired/revoked/inactive sessions never make checkout ready.
QR possession does **not** establish physical presence.

Each UID has one current session and each table can have multiple diners. Sessions
last **120 minutes**, configurable on the server with `TABLE_SESSION_MINUTES`
(integer 1–240). Resuming the same table never extends expiry. Switching requires
confirmation of the exact existing `sessionId`; racing/stale confirmations fail.
Logout clears local private state but leaves the server session available to the
same UID on a later verified login until expiry/end/revocation.
For a different local duration, put `TABLE_SESSION_MINUTES=120` (your chosen value)
in `functions/.env.local` and restart Functions; CLI discovery does not inherit
arbitrary parent-shell settings.

QR rotation disables the previous hash, increments the table authorization version
and revokes existing sessions. Deactivation blocks new sessions immediately and
increments the version; reactivation never restores old QR/session authorization.
Generate a new QR after reactivation. Trusted restaurant maintenance must increment
restaurant `authVersion` when reactivating it so older sessions cannot revive.
Staff revocation and customer end operations match session IDs to avoid closing a
newer replacement. Backend status/version/expiry checks use server time every time;
no cleanup task or client countdown is part of security.

The local sample menu remains independent. Home/menu/cart show the table status;
same-restaurant session changes/end/expiry preserve the cart. Connecting another
restaurant clears the previous cart. Only the sample restaurant has a local menu,
so another restaurant cannot make its sample-menu checkout ready. Checkout always
says real submission is unfinished until Phase 5; no orders are created.

## Phase 4 Firestore schema and trusted API

| Collection | Important fields | Client permissions |
| --- | --- | --- |
| `users/{uid}` | Existing uid, displayName, email, createdAt, updatedAt | Existing strict owner-only profile rules unchanged |
| `restaurants/{id}` | id, name, active, authVersion, timestamps | Authenticated get of active restaurant; assigned admin can get inactive; no lists/writes |
| `tables/{id}` | id, restaurantId, label, capacity, active, authVersion, qrHash, timestamps | Assigned verified admin reads only; no client writes |
| `tableQrReferences/{sha256}` | restaurantId, tableId, version, active, createdAt, revokedAt | No client reads/writes, including admins; raw reference never stored |
| `tableSessions/{uid}` | random sessionId, uid, restaurantId/name, tableId/label, restaurantVersion, tableVersion, status, startedAt, lastActivityAt, hasCart, expiresAt, requestId, timestamps | Owner get or assigned verified admin reads; no client writes |
| `auditLogs/{id}` | actorUid, restaurantId, action, tableId, sessionId, createdAt | Assigned verified admin reads; no client writes; no QR data |
| `_operationLimits/{uid-operation}` | count, windowStart, expiresAt | Server only |

`functions/table_service.js` validates exact inputs, trusted token roles/restaurant
assignment, table state and server timestamps. `functions/index.js` exposes eight
callables in `us-central1`: `createRestaurantTable`, `updateRestaurantTable`,
`rotateTableQr`, `connectTableSession`, `validateTableSession`, `endTableSession`,
`revokeTableSession`, `listRestaurantTables`. Ordinary customers must be verified
or anonymous; staff must be verified and assigned. Client role/restaurant overrides
are rejected. All privileged mutations are server-only and important staff actions
are audited. Admin QR generation returns the raw reference once, never in ordinary
overview reads or logs. Lost exports require rotation.

Per-UID transaction limits per minute: manage 40, overview/validation 90, connect/end
20. Overview is bounded to 200 tables/1,000 sessions and reports an explicit error
above those initial limits. Future actual order operations must atomically recheck
the live session and canonical menu prices; never trust client totals or a prior
validation result. All unfinished collections and Storage remain denied.

## Phase 4 validation commands

```powershell
dart format lib test integration_test
flutter analyze
flutter test
npm run test:security
flutter test integration_test/auth_emulator_test.dart -d emulator-5554 --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
flutter build web --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
flutter build apk --debug --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
```

Use `--no-tree-shake-icons` on the web build only if the documented Windows
`font-subset` restriction occurs. Do not disable Windows security. Security tests
use isolated project `demo-smart-restaurant-tests`, Auth 9098, Firestore 8086,
Functions 5003, Storage 9198, hub 4401, logging 4501, websocket 9151, Eventarc 9300
and Tasks 9500; they never clear the interactive development database.

Chrome smoke (requires the built emulator web app and running local emulators):

```powershell
$env:FIRESTORE_EMULATOR_HOST = '127.0.0.1:8085'
$env:FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099'
node tools/prepare_table_smoke.mjs
node tools/web_smoke_test.mjs
```

The preparation rotates only the dedicated QA Browser table and creates a private QR-link
file plus Y4M camera fixture under `build/phase4-qa/`. The smoke test feeds those
pixels through the actual browser scanner, exercises browser permission denial,
link fallback, restoration, cart preservation and role flows. It creates disposable
emulator identities and a labelled QA table. It blocks production Auth, Firestore
and Functions URLs and requires zero attempts. Functions startup and Node tests
also enforce local demo endpoints; no production service credentials are used.

### Phase 4 changed files

- `lib/features/tables/`: typed models, repository interface/Firebase adapter,
  versioned QR codec, pending reference stores, session controller/scope, scanner,
  admin module and platform PNG export.
- `lib/app.dart`, `main.dart`, `core/services/firebase_initializer.dart`,
  `features/auth/session_host.dart`: Functions wiring, injection, route/session
  lifetime and guarded admin module. Existing production registration unchanged.
- `features/customer/customer_shell.dart`, `features/cart/cart_page.dart`,
  `cart_controller.dart`: scanner tab, table banners and server-checked preview.
- Android manifest/MainActivity/Gradle: optional camera hardware, camera permission,
  scoped Downloads export, Functions SDK patch pin and removal of the unused legacy
  push provider. No global Android/Windows security changes.
- `functions/`, `firebase*.json`, `firestore.rules`, `firestore.indexes.json`:
  trusted API, local configuration and narrowly scoped rules/index definition.
- `tools/local_table_tools.mjs`, `seed_tables.mjs`, `generate_table_qr.mjs`,
  `prepare_table_smoke.mjs`, `web_smoke_test.mjs`: strict local helpers and browser QA.
- Flutter/npm manifests and locks; Flutter, integration and Firebase tests;
  `README.md`, `AGENTS.md`: dependencies, checks and persistent guidance.

### Actual Phase 4 validation (13 December 2026)

| Check | Actual result |
| --- | --- |
| `dart format lib test integration_test` | Passed; 65 Dart files |
| `flutter analyze` | Passed; no issues |
| `flutter test` | **81 passed**, preserving the 69 previous cases with the scanner-placeholder expectation updated |
| `npm run test:security` | **33 passed**: original 19, profile/table rules, real callable operations and startup isolation guards |
| Android integration on `emulator-5554` | **3 passed**: original Auth and cart flows plus real QR/session calls, link rejection, session end/logout and camera start/stop |
| Chrome smoke on final web build | Passed: prior auth/menu/cart/role flows; actual camera permission denial, synthetic-video QR decoding, paste fallback, restore/end, checkout preview, admin add/edit/QR PNG download and pending direct QR route through guest login |
| Production API checks | **0 production requests** in guarded Chrome and Node callable tests; exact demo-project/service endpoint pairs enforced before backend initialization |
| Regular web build | Wasm dry run passed; icon subsetting blocked by existing Windows Application Control policy |
| Web build with `--no-tree-shake-icons` | Passed, exit code 0; `build/web/` |
| Normal Android debug APK | Passed, exit code 0; `build/app/outputs/flutter-apk/app-debug.apk` |
| Emulator CLI helpers | Idempotent seed rerun and Table 10 QR PNG/private URL export both passed |

The native camera section was enabled with `--dart-define=TEST_ANDROID_CAMERA=true`.
While the integration APK was installed, CAMERA was granted to the local test app
from a second terminal:

```powershell
C:\Android\Sdk\platform-tools\adb.exe shell pm grant com.smartrestaurant.smart_restaurant android.permission.CAMERA
```

For normal interactive use tap **Start camera** and respond to the platform prompt.
The default integration command above omits this optional native-camera section,
so it can run without manipulating native permission dialogs. To repeat that
section, add the define and grant permission after installation and before the
third test. Actual Android virtual-camera preview and two start/stop cycles passed. Web QR decoding
used real scanner code with a generated Y4M video; **physical-camera/printed-paper
scanning and device-specific torch/switch behavior were not verified**. Android PNG
Downloads export compiled successfully; actual PNG download was verified on web.

Screenshots and printable QA exports: `build/phase4-qa/`. Logs are the ignored
`build/phase4-*.log` files. `build/qr/local-table-10.png` and its private `.url.txt`
are a same-computer test invitation; this QR was generated against the demo emulator.
Browser QA creates clearly labelled extra test tables and disposable emulator
users; the seed still maintains the original 12 stable development tables.

Remaining limits: local sample catalogue; memory-only cart (a browser reload clears
it); localhost-only preview networking; per-UID rate limits; no proof of physical
presence; no real checkout/orders/payments. The target Functions runtime is Node 22,
while this host's CLI ran the emulator using installed Node 24 and reported that
difference. No production deployment/runtime behavior is claimed from these tests.

Automatic approval review rejected an additional combined Android packet-capture
and test command with “blocked by policy.” Testing continued safely with the SDKs
explicitly connected to demo emulators. Complete Android packet-level verification
was therefore not established; the zero-request assertion above applies to the
guarded browser and Node tests.

Production registration/configuration, deployed rules, billing and Git history
were preserved during development. No Firebase deployment or production staff
creation was performed. Completed progress is committed and pushed using the
GitHub workflow documented above.

The following Phase 2/3 sections are retained as historical implementation records;
the Phase 4 scope, commands and permissions above supersede earlier placeholder notes.

## Run locally on Windows

Tools: Flutter 3.50.0, Dart 3.14.0, Node.js 24.21.0, Firebase CLI 15.39.0.
Workspace: `C:\Projects\smart_restaurant`. Android SDK: `C:\Android\Sdk`.
The tested Android device is `emulator-5554`.

Install dependencies once:

```powershell
cd C:\Projects\smart_restaurant
flutter pub get
npm ci
```

Terminal 1: start the local Firebase suite and leave it running:

```powershell
cd C:\Projects\smart_restaurant
$env:JAVA_HOME = 'C:\Program Files\Android\Android Studio\jbr'
$env:PATH = "$env:JAVA_HOME\bin;$env:PATH"
npm run emulators
```

The Java variables affect only that terminal. They do not change global SDK or
Windows security settings. If Java 21+ is already on PATH, those two lines are
unnecessary. First launch may download Firebase emulator components.

Terminal 2: launch web:

```powershell
cd C:\Projects\smart_restaurant
flutter run -d chrome --web-port=5001 --dart-define=FIREBASE_ENV=emulator
```

Terminal 3: launch Android (start the Android emulator first):

```powershell
cd C:\Projects\smart_restaurant
flutter run -d emulator-5554 --dart-define=FIREBASE_ENV=emulator
```

Open [Firebase Emulator UI](http://127.0.0.1:4000) to inspect local users and
profiles. Verification/reset email links appear in the Auth emulator terminal;
they are **not real delivered emails**. Open the local link in the desktop
browser, then use **Check verification** in the app. Android refreshes the same
local account after the desktop browser completes the link.

## Explicit environment selection

There is no automatic production fallback. Missing or invalid `FIREBASE_ENV`
causes the startup error screen. Use the launch commands above.

| Mode | Project / connection |
| --- | --- |
| `emulator` | `demo-smart-restaurant`; separate named Firebase app |
| `production` | Existing `smart-restaurant-cfc8a` registration, explicitly selected |

Development uses `localhost` on web and `10.0.2.2` on the Android emulator.
Services bind only to loopback on Windows:

| Service | Port |
| --- | --- |
| Authentication | 9099 |
| Firestore | 8085 |
| Storage (deny-all rules/testing only) | 9199 |
| Emulator UI | 4000 |

Windows already owns port 8080, so Firestore uses 8085 everywhere in this project.
Auth/Firestore emulator configuration happens before the repository, auth
listeners or database operations are created. If local services stop, operations
fail/recover locally; they never switch to production. Emulator Firestore disk
persistence is disabled; Auth sessions persist separately for this named app.
Android's local HTTP allowance is in its debug manifest only. Physical Android
phones are not configured for these loopback addresses.

Release-web session restoration needs an earlier connection than FlutterFire's
normal post-initialization `useAuthEmulator` call. A small web-only bootstrap
prepares the same named JS Auth instance and connects it before restoration.
It runs only for the explicit demo configuration and rejects other projects/hosts.
Its Firebase JS SDK version (13.3.0) matches `firebase_core_web` 4.2.0; synchronize
these when upgrading FlutterFire. The browser test blocks production Auth and
Firestore API requests and requires zero attempted calls to those endpoints.

Production project number `952792544626`, Android package
`com.smartrestaurant.smart_restaurant`, generated `firebase_options.dart`,
`google-services.json`, and existing FlutterFire mappings remain unchanged.
No production provider settings or deployed rules have been changed/verified.
Production use requires separately reviewed provider configuration and approved
rule deployment; Phase 2 local success does not establish production readiness.

## Authentication behavior

- Login: email/password, visibility toggle, field validation, busy state and safe
  error messages. No demo credentials are prefilled.
- Signup: full name, email, password (8–128 characters), confirmation. Creates a
  customer account, attempts profile setup, sends verification, then logs out and
  returns to login. Privileged role selection is never offered.
- Verification: unverified users enter a verification screen after login. Resend
  and Check verification use real SDK APIs; checking reloads the user and forces
  an ID token refresh. Registered/staff homes stay blocked until verified.
- Password reset: real Firebase reset request with an account-neutral success
  message. Network/backend failures are not represented as successful delivery.
- Guest: actual anonymous Firebase authentication and limited customer home.
  Create a permanent account uses `linkWithCredential`; UID/profile history stay
  attached to that identity. A duplicate email never silently merges/replaces it.
  Link before logging out to retain access to an anonymous identity.
- Session restore: `idTokenChanges()` supplies existing sessions and updated
  claims. Every route passes through a session gate. Log out clears the session.
- Recovery: Auth and Firestore are separate systems. Once an identity is created,
  later name/profile/email failures are reported without deleting that identity.
  Login offers verification resend and retries missing/failed profiles. Optional
  name entry repairs an interrupted profile. Busy actions cannot be duplicated.

## Profiles and roles

`users/{uid}` contains exactly:

| Field | Type / constraint |
| --- | --- |
| `uid` | Auth UID, immutable and equal to the document ID |
| `displayName` | Nonblank string, at most 80 characters |
| `email` | Current Auth token email; null for an anonymous identity |
| `createdAt` | Server timestamp on creation, immutable |
| `updatedAt` | Server timestamp on creation/update |

Transactions create or reconcile only the current user's profile. Read access is
individual-document `get`, not a collection list. Owners may create/update only
the allowed fields. Client deletes, extra fields, forged timestamps, changed UID,
cross-user access and role escalation are denied. Unverified identities may
maintain their own minimal profile to support signup/recovery; this grants no
registered feature or staff-data access. Staff cannot read another user's profile.

Roles come from Firebase ID token claims, never Firestore profiles:

| Identity | Required claims / state | Destination |
| --- | --- | --- |
| Customer | No privileged claim (or `role: customer`); verified email | Customer Home |
| Guest | Anonymous Auth; always limited customer permissions | Customer Home |
| Admin | `role: admin`, verified email, valid `restaurantId` | Admin Dashboard placeholder |
| Waiter | `role: waiter`, verified email, valid `restaurantId` | Waiter Dashboard placeholder |
| Kitchen | `role: kitchen`, verified email, valid `restaurantId` | Kitchen Dashboard placeholder |

Restaurant IDs are 1–64 letters, digits, underscores or hyphens. Unknown roles,
missing/invalid assignments and unverified staff fail closed. Named routes
`/customer`, `/admin`, `/waiter`, `/kitchen` are guarded even on direct entry.
Refresh access reloads the user/token after a trusted claim change. An already
issued ID token may remain valid until refreshed/expired; future sensitive backend
operations need their own scoped authorization. No staff data operations exist yet.

`firestore.rules` denies all unfinished collections and profile subcollections.
`storage.rules` denies all reads/writes. Local tests do not deploy these files.
Firebase client configuration is public application metadata, not authorization.
Never add service accounts, private keys, passwords or signing secrets to Git.

## Provision local test staff securely

With `npm run emulators` running, use another PowerShell terminal. Choose your
own local test email/password; nothing is hardcoded or created in production:

```powershell
cd C:\Projects\smart_restaurant
$env:FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099'
$staffEmail = Read-Host 'Local test staff email'
$securePassword = Read-Host 'Local test password (8+ characters)' -AsSecureString
$env:TEST_STAFF_PASSWORD = [System.Net.NetworkCredential]::new('', $securePassword).Password
try {
  npm run provision:staff -- --email $staffEmail --role admin --restaurant local-restaurant
} finally {
  Remove-Item Env:TEST_STAFF_PASSWORD -ErrorAction SilentlyContinue
}
```

Replace `admin` with `waiter` or `kitchen` and use a different email to test each
role. Sign in using the details you entered. The helper uses the Admin SDK only
against loopback Auth emulator port 9099, pins project `demo-smart-restaurant`,
marks the test email verified and assigns trusted claims. It refuses missing or
nonlocal emulator endpoints, even if production credentials are available.
No service account or billing is needed. It creates a new identity and fails if
the email already exists; it does not reset existing staff accounts.

## Tests and builds

The security suite uses separate ports and a fresh test project. It can run while
your interactive development emulators remain running, without clearing their data:

```powershell
dart format lib test integration_test
flutter analyze
flutter test
$env:JAVA_HOME = 'C:\Program Files\Android\Android Studio\jbr'
$env:PATH = "$env:JAVA_HOME\bin;$env:PATH"
npm run test:security
```

Expected PERMISSION_DENIED messages are part of negative rules tests. Java 25 may
emit a Storage rules runtime deprecation warning; test exit status determines
success. Never run the tests against a production endpoint.

With the interactive development emulators running, run the Android integration tests:

```powershell
flutter test integration_test/auth_emulator_test.dart -d emulator-5554 --dart-define=FIREBASE_ENV=emulator
```

Local builds (no deployment):

```powershell
flutter build web --no-tree-shake-icons --dart-define=FIREBASE_ENV=emulator
flutter build apk --debug --dart-define=FIREBASE_ENV=emulator
```

The full icon font avoids the known host restriction on `font-subset.exe` at the
cost of a larger font asset. No Windows security policy or global SDK setting is
changed. Outputs: `build/web/` and
`build/app/outputs/flutter-apk/app-debug.apk`. Both are emulator-configured builds.
The Android integration test also builds a test APK; rerun the regular APK build
after it to produce the normal application artifact.

The optional browser integration check uses installed Chrome, Node's built-in
browser protocol support and real local Firebase services (no browser package):

```powershell
node tools/web_smoke_test.mjs
```

It requires the emulator-configured web build and running Firebase emulators;
screenshots go under ignored `build/phase3-qa/`. Set `CHROME_PATH` if Chrome is
installed elsewhere.

## Phase 3 customer experience

- Home: personalized/guest greeting, live search, signature banner, horizontally
  browsable categories, chef's specials and popular dishes. A sample-menu label
  makes the source of the catalogue clear; no ratings or order activity are fabricated.
- Menu: all eight categories, category filtering, case-insensitive multiword search
  through names/descriptions/categories, clear/reset actions and no-results state.
- Dish details: local photo, description, price, preparation estimate, explicit size
  choice where required, optional add-ons, 1–20 portions, optional instructions and
  a dynamically calculated item total. Unavailable dishes/options remain visible
  and cannot be selected or added. No unavailable size is silently substituted.
- Cart: edits, removals, quantity changes, option/notes summaries, subtotal,
  estimated charges and estimated total. Checkout explains that a verified table
  session is required and no real order is submitted.
- Profile: actual account name/email, verification and guest status, working guest
  upgrade and logout. History, rewards and reviews open explicit later-phase notices.
- Mobile: Home, Menu, Scan QR, Cart and Profile bottom navigation with a cart count.
  Desktop: navigation header, adaptive food grid, wide dish details and cart summary
  beside cart contents. Scan QR opens a clearly labelled Phase 4 placeholder.
- Menu loading, retry/error, empty catalogue, no-results and empty-cart states are
  handled. The profile remains accessible if catalogue loading fails. Food images
  have a local Material-icon fallback.

### Catalogue and cart architecture

`MenuRepository.load()` returns a typed `MenuCatalogue` containing `Restaurant`,
`MenuCategory` and `MenuItem` records; options are typed as size or add-on.
`LocalMenuRepository` supplies one sample restaurant (`smart-restaurant-sample`),
eight categories and 24 dishes (three per category): burgers, pizza, pasta,
BBQ/grill, Pakistani dishes, starters, drinks and desserts. Two unavailable dishes
and an unavailable pizza size demonstrate availability handling. This repository
can be replaced with a reviewed backend implementation later; the UI does not
query Firestore menus or write orders.

`CustomerController` owns catalogue loading, filters and selected navigation tab.
`CustomerScope` exposes it without an extra package. `CartController` owns immutable
`CartItem` snapshots and validates canonical local item/option IDs. Customer state
is owned above the guarded navigator, keeping the cart across tabs and dish routes.
An auth listener clears private contents on logout, UID/role loss or restaurant
change, including offstage routes. Token refreshes for the same identity preserve
the cart. Old line IDs are not reused during a controller's lifetime.

All prices and calculations use **integer minor units**: PKR 850 is 85,000 paisa.
`Restaurant.currencyCode` defaults to PKR and can be configured for another
two-decimal currency. `estimatedChargesMinor` defaults to zero; charges apply only
when the cart is nonempty. Entries merge only if dish, size, add-on set and trimmed
instructions match. Different options/notes stay separate. Each entry is limited
to 20 portions and 240 instruction characters; invalid requests leave the cart intact.

The cart is memory-only: page reload, app restart and successful logout clear it.
Guest upgrade preserves the Auth UID but follows the existing verification/logout
flow, so its local cart clears on that logout too. No private notes are persisted
or logged. Cart totals are **estimates**, never authoritative future order prices.
An actual order backend must independently validate the table/user/restaurant,
availability, quantities/options and canonical prices before accepting an order.

### Bundled food photos

Eight fixed Unsplash photos are bundled as optimized 1000×750 JPEGs, approximately
1 MB combined. The app never fetches food images over the network. Related sample
dishes reuse category photos; details label them as illustrative serving suggestions.
Use the restaurant's own exact dish photography for a published catalogue.
Original source URLs, download parameters and license information are in
[`assets/images/food/SOURCES.md`](assets/images/food/SOURCES.md), referencing the
[Unsplash License](https://unsplash.com/license). No random image URLs or image
packages were added. The existing bundled heading font and its license are preserved.

### Isolated Firebase security tests

`npm run test:security` now uses `firebase.test.json` and project
`demo-smart-restaurant-tests`: Auth 9098, Firestore 8086, Storage 9198, hub 4401,
logging 4501 and Firestore websocket 9151. The original 19 test cases still run;
their data cleanup targets only this test project. Interactive development
continues using Auth 9099, Firestore 8085 and Storage 9199 unchanged.

Firestore and Storage rules are unchanged from Phase 2. All backend menu/order and
other unfinished collections remain denied; there are no new public writes.

### Phase 3 changed files

- `lib/app.dart`, `lib/features/auth/session_host.dart`: injectable menu repository,
  customer state lifetime and guarded food-detail routing; staff screens unchanged.
- `lib/features/catalog/models/menu_models.dart`: typed catalogue models and money
  formatting; `data/menu_repository.dart` and `data/local_menu_repository.dart`:
  repository boundary and sample restaurant/menu/options.
- `lib/features/catalog/screens/menu_page.dart`, `food_details_screen.dart`,
  `widgets/food_widgets.dart`: menu, customization, responsive cards and image fallback.
- `lib/features/cart/cart_item.dart`, `cart_controller.dart`, `cart_page.dart`:
  local validated cart, immutable entries and responsive cart/checkout notice.
- `lib/features/customer/`: controller/scope/shell, home/profile screens and shared
  category/search/quantity/state widgets.
- `assets/images/food/`: eight JPEGs and source/license documentation; `pubspec.yaml`:
  asset registration and description, with no new runtime dependencies.
- `test/menu_cart_test.dart`, `test/customer_test.dart`: new catalogue/cart/customer
  tests. Existing auth test/helper navigation adapts to profile-based logout/upgrade.
- `integration_test/auth_emulator_test.dart`, `tools/web_smoke_test.mjs`: preserved
  authentication coverage plus real customer menu/cart flows on Android and Chrome.
- `firebase.test.json`, `package.json`, existing `test/firebase/*.test.mjs`: isolated
  test ports/project. Production registration, normal emulator config and rules unchanged.
- `README.md`, `AGENTS.md`: phase scope, architecture, sources, commands and results.

### Actual Phase 3 validation (13 December 2026)

| Check | Result |
| --- | --- |
| Dart formatting | Passed; 49 Dart files |
| `flutter analyze` | Passed; no issues |
| `flutter test` | 69 tests passed, including all 37 Phase 1/2 tests |
| Focused catalogue/cart tests | 15 passed, including stale edit isolation after user change |
| Existing Firebase security suite | All 19 passed on isolated test emulators; rules unchanged |
| Android integration on `emulator-5554` | Both passed: original real Auth/profile test plus customer menu/customization/cart/checkout/logout flow |
| Chrome smoke test | Passed: original Auth/session/link/role checks plus live menu search, required options, cart editing/totals, checkout/QR placeholders and cart cleanup on upgrade logout |
| Browser production API isolation | Zero attempted production Auth/Firestore API requests |
| Web build | Passed with `--no-tree-shake-icons --dart-define=FIREBASE_ENV=emulator`; Wasm compatibility dry run passed |
| Normal Android debug APK | Passed with `--dart-define=FIREBASE_ENV=emulator` after integration tests |

Desktop/mobile screenshots are in `build/phase3-qa/`. Temporary Chrome processes
are closed by the smoke tool. Already-running development emulators and web server
are left running; the security suite starts/stops only its isolated test processes.

Phase 3 limitations: the catalogue/prices/availability are local sample data and
photos are illustrative. Carts are memory-only estimates, not persisted orders.
QR/table verification, actual ordering/payment, staff operations, history, reviews
and loyalty remain future work. Production configuration and deployed rules are
not changed or validated by these local checks. No new runtime packages, public
database writes, deployment, billing change, commit or push were introduced.

## Source changes

- `lib/core/config/firebase_environment.dart`: explicit environment selection.
- `web/firebase_emulator_bootstrap.js`, its conditional Dart bridge and
  `web/index.html`: connect release-web Auth before persisted session restoration.
- `lib/core/services/firebase_initializer.dart`, `main.dart`, `app.dart`: isolated
  service setup, repository injection and route startup.
- `lib/features/auth/`: account/claims model, repository interface/implementation,
  controller, inherited scope, guarded session navigator, validators, login,
  signup, password reset, verification, profile recovery and shared form widgets.
- `lib/features/home/role_home_screen.dart`: customer/guest/staff placeholders.
- Welcome Get Started now opens login; the old development-only screen was removed.
- Theme input styles and Android debug-only HTTP permission support the new UI.
- `firestore.rules`, `storage.rules`, `firebase.json`: local rules/emulator setup.
- Flutter dependencies/lockfile; Node `package.json`/lockfile and `.gitignore`.
- `test/`: preserved startup/responsive tests, authentication widget/model tests,
  fake repository and real Auth/Firestore/Storage emulator suites.
- `integration_test/auth_emulator_test.dart`: real Android Flutter/Firebase adapter.
- `tools/`: emulator-only staff provisioning and browser integration test.
- This README and `AGENTS.md`: current scope, commands and security guidelines.

## Actual Phase 2 validation (13 December 2026)

| Check | Result |
| --- | --- |
| `dart format lib test integration_test` | Passed |
| `flutter analyze` | Passed, no issues |
| `flutter test` | 37 tests passed, including the 11 preserved Phase 1 tests |
| `npm run test:security` | 19 real Auth/Firestore/Storage emulator tests passed |
| Android Flutter adapter integration | 1 end-to-end test passed on `emulator-5554` |
| Web build with `--no-tree-shake-icons` and emulator define | Passed (including Wasm compatibility dry run) |
| Regular Android debug APK with emulator define | Passed; normal application APK produced |
| Real Chrome browser integration | Passed: guest reload persistence, linking, verification, login/logout, customer staff-route denial and all three verified staff roles |
| Production API isolation in browser test | Zero attempted production Auth/Firestore API requests; these endpoints are blocked by the test |

The browser test creates only disposable emulator users/staff. It caught and
verified the release-web restoration fix described above. Android integration
also verified the guest UID and profile creation timestamp survive linking,
rejected profile role injection/cross-user access, and exercised actual verification
and password reset actions through the Flutter adapter.

Historical Phase 2 limitations: homes/dashboards were placeholders; email actions are local
emulator links; production provider settings and deployed rules are unverified;
test staff provisioning is emulator-only. Production staff administration and
future application data permissions require a later approved phase.

No deploy, billing change, production staff account, commit or GitHub push was
performed. Phase 3 security checks start/stop their own isolated test suite and
leave already-running interactive development emulators alone.

Implementation references: [Flutter Auth](https://firebase.google.com/docs/auth/flutter/start),
[account linking](https://firebase.google.com/docs/auth/flutter/account-linking),
[custom claims](https://firebase.google.com/docs/auth/admin/custom-claims),
[rules testing](https://firebase.google.com/docs/firestore/security/test-rules-emulator).
