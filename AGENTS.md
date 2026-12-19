# Smart Restaurant project guidelines

## Phase 13 safeguards

- Keep chat focus and selection history in customer memory, independent of
  transcript trimming. Preserve shortlist order, component and size references.
  Recheck menu records and all hard limits after asynchronous interpretation.
  Never send selection IDs, menu facts, cart state or manual filters to Groq.
  Only the validated symbolic focus and the existing bounded exchange history
  may accompany a message. Test both paths in test/waiter_context_test.dart.
  Changes to suggestions never change the cart without a customer tap.

- Keep meal suggestions as live combinations of ordinary menu IDs and sizes.
  Check combined integer prices and only sum nutrition reported for every part.
  Never relax ingredient exclusions or numeric bounds to get a recommendation.
  Preserve atomic local cart merging, server quote checks and source labels.
  Test the 24-dish fixture in test/meal_test.dart. Never send the catalogue
  to Groq. The owner requires live Web validation before a new APK.

- Preserve the reported budget → second dish → alternative regression in
  test/smart_waiter_test.dart. Match whole requests, keep the four-item limit
  and resolve ordinals by stable ID with a fresh availability check. Reset
  dismissals on conversation or identity reset. Keep local turns out of
  Groq history. Never log raw prompts, provider responses or menu details.

- Keep Smart Waiter per-user admission separate from shared rolling request
  and token reservations. Recheck the model's free quotas before raising limits.
  Preserve app 429 details, provider cooldowns and the no-replay policy.
  Test consecutive turns, multilingual follow-ups and strict nutrition limits.
  Only an optional ranking may fall back to explicitly unranked suggestions.
- Passive checks never renew a session. Avoid disconnected/background polling,
  keep prompt cart-presence changes and revalidate all sensitive operations.

- Read docs/PHASE_13.md before working on the 1.1.1+12 release. Keep the
  27th operation interpretMenuRequest in the shared service. Authenticate
  customers and enforce persistent limits. Only validated production Vercel
  may use the server secret with explicit opt-in. Never send emulator data,
  identity, orders or the catalogue to Groq. Mock provider responses in tests.
- Preserve the original message-only API and the conversational form. Accept
  only validated dialogue intents, preference edits and short vocabulary-checked
  questions from Groq. Keep at most 24 turns in customer memory and send at
  most three previous successful user messages with safe intent/question context.
  Never share manual editor state, dish records or assistant card content.
  Invalidate pending replies on close, reset, logout and customer/restaurant
  changes. Minimize preserves chat. Use live restaurant-scoped records for facts.
  Never guess nutrition, imply allergy safety or permit model-driven cart or
  checkout actions. Missing nutrition is unknown. Omission on save preserves
  existing facts. An explicit empty map clears them.
- A table remains occupied with any valid diner or open order, even after expiry.
  Keep payment and completion independent of session expiry. No paid scheduler.
  Do not delete order history or authorize anything from a countdown.
- Use functions/session_expiry.js across commerce, QR and admin occupancy.
  Keep 10 idle minutes for empty carts and 15 for unsubmitted carts. Never
  renew on passive validation. Only the same diner's current visit can hold
  their session open for an order, and never beyond the absolute deadline.
- Keep feature pushes separate from the owner-only ci/phase13-arm64-12 build.
  No release build, signing, deployment or live data changes without approval.

## Android signing safeguards

- Read docs/ANDROID_UNSIGNED_CI.md. Only the restricted hosted Linux
  assembleRelease ARM64 job may produce an unsigned APK. Keep signing local.
  Confirm free usage and obtain approval before creating the build-only
  branch. Never rerun, recreate the branch or introduce signing secrets.
  Verify the approved SHA, APK digest and metadata before local alignment.

- The owner confirmed Phase 11 physical Android validation and Firebase
  Hosting deployment. Preserve the UI, application ID, Firebase and Vercel
  endpoints. Keep all work on feature/free-cloud-deployment.
- See docs/DEPLOYMENT_GUIDE.md and docs/TESTING_REPORT.md. Version 1.1.1+12 must
  match pubspec.yaml, workflow, helper and both APK verifiers. Keep normal debug and emulator builds
  independent of signing. Release APKs and bundles must fail closed.
- Only the owner may create or handle the external PKCS12 key and enter
  credentials interactively. Never retrieve secrets, use command-line
  passwords or commit signing material. Use -Plan for credential-free checks.
  Do not substitute a debug certificate or weaken Windows security to build.
- Verify the actual release signer, version, ABI, size and on-device upgrade
  path before distribution. Never uninstall an existing application without
  approval. No Play publication, redeployment or production changes.

## Phase 11 mobile review

- The owner reports the previous cloud release is live. Keep this redesign
  on feature/free-cloud-deployment. No merges, deployments or live test writes.
  Build the cloud debug APK for owner review only. See docs/PHASE_11.md.
- Keep the four existing service identifiers, scoped session checks and shared
  request form. Show success only after acknowledgement from the backend.
  Preserve the same retry payload on uncertain results. Clear sensitive
  presentation on identity/session changes. Retain resolved customer history.
- Run test/mobile_design_test.dart at its five widths, plus the full suite
  and guarded emulator browser workflows. Keep captures and APKs under build/.

## Scope

- Workspace: `C:\Projects\smart_restaurant`; Flutter 3.50 / Dart 3.14, Material 3.
- Targets: Android and responsive web. Preserve the Phase 1 welcome, startup
  loading/error/retry, charcoal/gold theme and bundled heading font/license.
- Phase 10C is local-only on feature/free-cloud-deployment. Keep main at
  76bdfc5 pending review. Push validated changes only to the feature branch.
  Firebase Spark and Vercel Hobby are for a non-commercial demo. Render is optional.
  Follow docs/VERCEL.md. Preserve functions/app.js as the default Express export,
  server.js as the local/Render listener and index.js as the callable adapter.
  Never pass production secrets to preview builds. Preserve provenance checks,
  per-actor Firestore limits and shared services. Run npm run test:vercel
  separately from the other isolated suites.
  No deployment, billing, real credentials, production writes or fixture imports.
- Deployed 0846f6b crashed when jwks-rsa required ESM-only jose. Keep the
  private dynamic import adapter and locked upstream jose alias together.
  Node 22 clean installs passed the disabled-interop smoke. Rerun the commands
  in docs/VERCEL.md on dependency changes. Preserve the restricted runtime in
  tools/test_http.mjs. Local health checks cannot establish hosted recovery.
  The owner manually deploys the reviewed feature branch.
- Read docs/PRODUCTION_SETUP.md. tools/owner_setup.mjs is owner-operated only.
  Never expose it through a route, ship it to either HTTP host or run it against the cloud
  without separate approval, including dry runs. Tests use --isolated with the
  exact disposable project and endpoints. Do not change membership markers to
  bypass collisions or automatically mark existing accounts verified.
- Keep smart-restaurant in cloud and smart-restaurant-sample in development.
  Use verified UID plus matching email for employee assignment. Preserve custom
  claims and version checks. Reserve inactive membership before Auth operations,
  finalize after rechecks and refuse changes to protected or pending accounts.
  Cloud origins, identity and credential checks must fail closed. Never attach
  Admin credentials to client builds. Run node --test test/*.test.mjs as well.
- See docs/FREE_CLOUD_DEPLOYMENT.md and docs/API_REFERENCE.md. Keep both
  adapters on functions/services.js. HTTP must verify revoked/disabled accounts
  and use only trusted token claims. Never trust CORS as authorization.
  Preserve transactional state, membership checks and idempotency including
  successful no-ops. Keep local ports 5050 (demo) and 5051 (tests) on loopback.
  Run npm run test:http separately after npm run test:security. Use BACKEND=local
  only with FIREBASE_ENV=emulator. Cloud requires production, vercel or render and an
  explicit HTTPS API_URL. No implicit production or transport fallback.
- Preserve the Phase 9 release and Phases 1 through 8 including bounded QR layout,
  concurrent session refresh, private feedback, assistance and atomic loyalty.
- On 15 December 2026 the user confirmed overall physical validation of
  1.0.0-rc.1+9 on RMX3830, Android 15 (API 35, ARM64), via USB ADB reverse
  to local Firebase emulators. Earlier final manual application tests also
  passed per the user. Preserve this separately from automated totals. Do not
  infer individual camera, audio, gallery, LAN or production checks. Older
  phase notes describe evidence available at each checkpoint.
- The production rollout plan in docs/DEPLOYMENT_GUIDE.md is documentation
  only. GitHub backup authorization excludes billing, signing key creation,
  production writes, deployment and FCM. Obtain explicit approval first.
- Read docs/TESTING_REPORT.md and docs/DEPLOYMENT_GUIDE.md before release work.
  Keep version/build metadata in pubspec.yaml. Regenerate launcher and web marks
  from the original Android vector with tools/render_brand.ps1.
- Retain explicit demo endpoints. ANDROID_EMULATOR_HOST is Android-only, restricted
  to private IPv4 or USB reverse loopback. Keep automatic mapping off and Firebase
  emulator listeners on PC loopback. Never expose them publicly. Do not wipe or
  delete AVDs. Check package service and boot state before installing.
- Preserve restaurant metadata isolation, closed policy denial, staff/order list
  bounds, disabled account checks, active reward category validation and immutable
  records. Never log a full browser page on failure or commit private QA captures.
- Use node tools/prepare_qa_tables.mjs before native tests. Rotate only marked
  qa-browser / qa-android tables for regression fixtures. Protect current demo
  invitations, staff access and payment history. Run node --test test/*.test.mjs
  for branding and fixture guards. See docs/TESTING_REPORT.md for the Phase 9
  baseline of 161 Flutter, 87 Firebase, six native and five Node tests.
- Prefer normal icon subsetting. Use the historical workaround only if needed.
  Rebuild the normal debug APK after integration tests. Keep physical tests,
  production signing, deployment, billing and external messaging separate.
- Preserve Phase 2 authentication, verification/recovery, linking, roles and rules.
- Preserve Table/Menu Management, authorized operational transitions and manual
  payments. No external push delivery, online payments or production deployment.
- Keep code simple, modular, lightweight and beginner-friendly. Explain important
  changes clearly. Prefer SDK widgets/local state over additional frameworks.
- Material widgets use `package:material_ui/material_ui.dart` on Flutter 3.50.
- `lib/core/`: configuration, services and theme. `lib/features/auth/`: repository,
  controller, gate and forms. `lib/shared/widgets/`: reusable UI.
- Support narrow screens, large text, keyboards, scrolling and reduced motion.
- Catalogue models/repository live in `lib/features/catalog/`; the sample has one
  restaurant, eight categories and 24 dishes. Seed this catalogue idempotently into local Firestore in Phase 5.
- `lib/features/customer/` owns the responsive shell and customer session state;
  `lib/features/cart/` owns validated, in-memory cart state. Use ChangeNotifier;
  no extra state-management packages are needed.
- Use integer minor units (PKR paisa, 100 per rupee) for every monetary calculation.
  Estimated charges are configurable and default to zero. Order backends
  must validate/reprice canonical menu IDs/options; never trust client totals.
- Cart entries match only when dish, size, add-ons and trimmed notes match. Validate
  1–20 portions per entry, available supported options, and at most 240 note chars.
- Keep carts across tabs/details and token refreshes. Clear private contents on
  logout, UID change or restaurant change, including offstage routes. Never reuse
  old cart line IDs within a controller lifetime or persist/log private notes.
- Menu images are optimized local JPEGs. Keep source/license credits in
  `assets/images/food/SOURCES.md`; photos are illustrative category images.
- Keep auth-gated food details behind the customer role check. Staff must not
  enter the customer experience or load its repository.
- Checkout and order creation revalidate session versions, availability and canonical
  integer prices in trusted Functions. Order history, private reviews and loyalty
  use authoritative backend records. Payment is at the restaurant, initially unpaid.

## QR and table sessions

- `lib/features/tables/`: typed records, repository boundary, safe QR codec,
  session ChangeNotifier/scope, opt-in scanner, admin screens and PNG export.
- QR format: explicitly configured `QR_WEB_BASE_URL/#/table/v1/<43-char-reference>`.
  Production base requires HTTPS. HTTP requires explicit emulator mode and a
  visible development label. Never print localhost codes for physical devices.
- Decode only the exact configured origin/path/version. Never navigate to QR
  destinations or echo raw QR input into logs/errors. Camera starts only on tap;
  dispose on leaving/backgrounding; always offer pasted-link fallback.
- Preserve a pending native camera permission prompt during transient `inactive`
  state. Stop on actual background states, or inactivity after permission is held.
  Throttle streaming detections and debounce submissions; don't permanently drop
  a code because a session refresh was briefly busy.
- Pending web invitations live only in sessionStorage with a 10-minute lifetime;
  remove the fragment from browser history after capturing. Never treat a QR or
  cached session as proof of presence or current authorization.
- `functions/` contains simple JavaScript callable Functions, Node.js 22 target.
  Use verified admin claims + restaurant assignment for all management. Customers
  must be anonymous or verified; kitchen/waiter cannot administer or dine as staff.
- Generate 256-bit cryptographically random references; store only SHA-256 hashes
  in protected `tableQrReferences`. Return raw references once to authorized admin.
  Never expose references through ordinary reads, audit logs or exception text.
- Sessions use `tableSessions/{uid}` with an independent random sessionId, restaurant
  and table versions, server timestamps and a fixed server expiry (default 120 min).
  Multiple UIDs can share a table. Same-table requests resume without extending;
  switching requires compare-and-swap confirmation of the current sessionId.
- Rotation revokes the old QR and current sessions. Table active-state changes
  increment authVersion: reactivation cannot revive old sessions or old QRs.
  Restaurant reactivation must also increment restaurant authVersion in trusted
  maintenance. Enforce versions/status/expiry at every future privileged operation
  inside its transaction; no client timer/background cleanup authorizes anything.
- Direct client writes to restaurants/tables/references/sessions/audits/limits are
  denied. Only scoped verified admins read table/audit metadata; owners read their
  own session metadata. References are denied even to admin database clients.
- Periodic/resume validation is presentation only. Clear session metadata on UID
  or role changes and discard stale asynchronous responses. Keep the local cart
  for same-restaurant session changes/end/expiry; clear on restaurant change/logout.
- Emulator-only seed/QR helpers require exact loopback Auth/Firestore endpoints
  and demo project. Seed is idempotent and preserves existing tables and sessions.
  Do not run helpers against production or add a public seeding endpoint.
- Android excludes unused `firebase-iid` (keeps interop): the legacy provider
  otherwise attempts production push registration from the Functions SDK. Do not
  replace the dummy emulator API key with production configuration to bypass it.
  Keep the app's Functions 23.0.1 patch pin until FlutterFire's BoM includes it:
  23.0.0 requires IID at startup; 23.0.1 makes the provider optional.
- Functions-only startup uses the explicit public `TABLE_EMULATOR_LINK` flag in
  `functions/.env.local` (copy the example if absent). CLI discovery does not inherit
  parent service variables. This flag never redirects the isolated test project;
  startup validates exact matching demo-project/loopback-port pairs before Admin.

## Phase 5 commerce

- Main app injects FirestoreMenuRepository; LocalMenuRepository is only a test/seed
  fixture. Never fall back to sample/cached menu values to authorize checkout.
- Menu data lives under restaurants/{rid}: menuCategories, menuItems (embedded
  stable typed options), orderingSettings/current and private menuMetadata/current.
  Stream live updates, mark cache/offline states and keep cart estimates available.
  Archived/unavailable options cannot be silently substituted.
- Only verified claim-assigned admins mutate menu/settings through callables.
  Keep bundled image allowlists, integer paisa and server field/input validation.
  Protect editor overlays as well as routes when UID/role/assignment changes.
- createCheckoutQuote produces a private five-minute canonical quote. Explicit
  confirmation is required when server prices/options/charges differ from the
  frozen displayed cart estimate. Preserve carts on invalid sessions or failures.
- submitOrder accepts only quoteId and a client-generated idempotency key. Its
  transaction must revalidate live session ownership/status/expiry/versions,
  restaurant/table activity and canonical menu/options/settings before new writes.
  Atomically create order, restaurant-scoped number, initial pending history,
  retry record and quote consumption. Never trust client monetary/status fields.
- Same-UID/key/quote retries return the original order even after later expiry;
  reject key reuse for another quote. Consumed quotes never create another order.
  Internal _checkoutQuotes, _orderRequests and _orderCounters stay server-only.
- Persist only UID/key/quoteId before sending. Use UID-scoped web localStorage or
  native private preferences; never persist cart notes or auth credentials. Keep
  recovery metadata across restart/logout to resolve that same UID's attempt.
  Storage failures must not overwrite an unresolved request or allow unsafe sends.
- Ambiguous errors retain the original attempt; offer outcome lookup/same-key retry.
  Clear only unchanged submitted cart entries after confirmed backend success.
  Ignore stale results after UID changes; storage cleanup failure cannot undo an
  authoritative success. Memory-only carts still clear on reload.
- orders/{id} contains historical item/options/price/table snapshots, customerUid,
  sessionId, integer totals, PKR and server timestamps. Initial status pending,
  paymentStatus unpaid, paymentMethod at_restaurant. Create statusHistory/created
  atomically. Only trusted Phase 6 processing may advance these initial states.
- Customers read their own orders; active assigned admins read full orders.
  Kitchen/waiter read only restricted operational projections, without financial
  or customer identity fields. Their actions follow the Phase 6 permissions below.
  All client order/payment/status/history mutations stay denied.
- Keep histories/incoming queues bounded to 50, menu reads to 200 items/100
  categories, orders to 30 entries/100 portions (1–20 per entry), line notes 240
  and order instructions 500 characters. Server quote/submit/outcome limits apply.
- npm run seed:menu derives the original 24/8 fixture and creates missing emulator
  records only, preserving staff edits. Never seed production or deploy implicitly.

## Phase 6 operations and membership

- `lib/features/management/` owns responsive navigation, live membership gating,
  restricted queues, kitchen Kanban, processing dialogs, staff forms and analytics.
- Staff require verified trusted role/restaurant/staffVersion claims AND matching
  active `staffMembers/{uid}`. Re-read membership inside every privileged mutation
  transaction, including table/menu management. Callables also check Auth disabled
  state. Firestore rules enforce active membership/version on protected reads.
- Gate sensitive dialogs as well as pages; bind them to the original UID/role/
  restaurant/version. Use `useRootNavigator: false` so scoped dialogs retain
  AuthScope/CommerceScope. Cached membership never authorizes staff UI.
- Kitchen/waiter must not read full orders, status history, payment or analytics
  records. Server-maintained operationalOrders omit customer UID/session IDs and
  every price/total/payment field. Kitchen reads accepted/preparing/ready; waiter
  reads pending/accepted/preparing/ready/served. Admins read full scoped records.
- Lifecycle: pending -> accepted -> preparing -> ready -> served -> completed.
  Waiter accepts/serves; kitchen prepares/readies; admin may also reject pending,
  cancel pending/accepted unpaid with a 3–240 char reason, confirm payment and
  complete served+paid orders. No skipped/backward/terminal mutations.
- Transactions atomically update order/projection, deterministic history, audit,
  retry fingerprint and daily aggregates. Repeated same-target actions cannot
  duplicate history or paid sales. No client timestamps/status/amounts are trusted.
- Manual payment is admin-only, served-only, with canonical total/currency and
  one immutable restaurantPayments/{orderId} receipt. Cash/card_counter/other are
  manual counter confirmations, not online transactions/refunds/loyalty credits.
- All admin/owner records are protected from UI/API access/role changes, preserving
  the last administrator. Only waiter/kitchen accounts can be created/modified.
  New account creation is restricted to local emulator fixtures. Existing
  verified accounts can be assigned by authorized admins through the UID path
  only. Never expose passwords, action tokens or a user-directory search.
- Disable/version membership before Auth changes and token revocation. Old tokens
  immediately lose protected access; partial cross-service failures remain blocked.
  Retry to synchronize. Use Staff Management, not Auth-console-only disabling, for
  immediate rules enforcement. Seeds must never reactivate disabled members.
- Restaurant timezone defaults Asia/Karachi, currency PKR. Lock timezone after the
  first order pending a reviewed migration. Daily submissions/current cohort status
  use submission business day; sales/popular paid dishes use payment business day.
  Average preparation requires two actual preparing/ready samples. Overview is
  today's cohort; analytics ranges are at most 31 days and never scan all orders.
- Occupancy uses server-validated overview refresh. Elapsed clocks are presentation
  only; delay requires a canonical purchased preparation estimate. Never fabricate
  deadlines, sales, paid status or preparation timestamps.
- `npm run seed:operations` preserves roles/access/orders and backfills legacy
  projections/business days/aggregates. Emulator-only bounds: 100 orders/payments/
  days, 1000 Auth users. Legacy orders must migrate before processing. Existing
  staff sign in again for version claims. CLI bootstrap requires both exact local
  Auth and Firestore endpoints. Runtime lists: orders/queues/staff 100, history 20.
- Preserve customer -> waiter -> kitchen -> served -> payment -> completed coverage
  and live customer status compatibility. Inventory and gateways remain deferred.
  All protected client order writes stay denied.

## Phase 7 tracking and notifications

- Customer tracking subscribes to the authoritative order and its bounded status
  history (20 events). Render actual server timestamps/reasons only; cached order
  data is explicitly unverified/offline. No simulated progress or countdowns.
- Home streams the latest 20 own active orders. Keep cart ownership above routes;
  tracking/notification navigation must not recreate private cart state.
- Order submit/transition/payment transactions create deterministic notification
  IDs atomically with the authoritative event. Never accept client event/recipient/
  title/timestamp input. No triggers, external send or best-effort post-commit gap.
- notifications/{id} belongs to one customer UID. restaurantNotifications/{id}
  targets exactly one trusted role/restaurant, without customer identity, financial
  fields or preparation notes. Staff reads require active live versioned membership.
- notificationState/{uid} stores a server-time mark-all cursor bound to the current
  customer or restaurant/role/version scope; reads/{notificationId} stores private
  server-time individual receipts. Clients may modify only these own read markers,
  never canonical notifications, recipients, order state or payment fields.
- Inbox is bounded to newest 50, unread count explicitly describes that window;
  mark-all advances a server timestamp for all earlier events in that scope. Join
  private receipts using at most two 30-ID queries. Cancel all composite listeners
  on failure/UID/role/membership loss/disposal; never republish data after denial.
- Foreground alerts prime silently from the first server snapshot, deduplicate
  event IDs, skip cached/background/replayed events and clear on logout/access loss.
  Banners default on; sounds default muted. Preferences are session-only. Optional
  SDK system sounds respect browser/OS restrictions and cannot fail inbox delivery.
- LocalInAppNotificationTransport never registers tokens or calls FCM. External
  production push remains disabled and needs separate configuration/approval;
  Firebase Emulator Suite has no actual FCM emulation. Do not add messaging SDKs.
- Kitchen/waiter notification links use restricted current operational queues,
  never full financial order documents. Out-of-queue records show an honest notice.
- Browser QA must use independent contexts for simultaneous customer/admin/waiter/
  kitchen sessions, block/count production endpoints and retain auditable financial
  fixtures. Clean only provably owned unused temporary tables; never delete genuine
  orders/payments/audits or rebuild aggregates merely to tidy test output.

## Firebase environments and security

- Preserve production project `smart-restaurant-cfc8a`, number `952792544626`,
  generated `lib/firebase_options.dart`, `android/app/google-services.json`,
  FlutterFire mappings and Android application ID. Do not regenerate them.
- An explicit `FIREBASE_ENV=emulator` or `FIREBASE_ENV=production` is required.
  Missing/invalid configuration must fail startup; never silently use production.
- Development uses project `demo-smart-restaurant` and a separate named Firebase
  app. Configure Auth and Firestore emulator connections before listeners/calls.
- Hosts: `localhost` on web and `10.0.2.2` on Android emulator. Ports: Auth 9099,
  Firestore 8085 (Windows occupies 8080), Functions 5002, Storage 9199, UI 4000.
  Customer web remains 5001. Connect the selected transport before any calls, with no fallback.
- Never fall back to production when emulators are unavailable. Native HTTP is
  allowed only in the Android debug manifest for local emulator connections.
- Preserve `web/firebase_emulator_bootstrap.js` and its conditional Dart bridge:
  release-web Auth must connect before FlutterFire restores persisted sessions.
  Its JS SDK version matches firebase_core_web 4.2.0 (13.3.0). Synchronize it and
  rerun the browser reload/link test when upgrading FlutterFire. The browser test
  blocks production Auth/Firestore/Functions requests and requires zero attempts.
- Use real Firebase Auth APIs. Test fakes belong only in tests.
- Public registration creates customer identities only. Guest upgrades must use
  `linkWithCredential` and keep the existing UID. Do not silently merge collisions.
- Send verification on signup, sign out and return to login. Unverified users may
  only verify/recover their own profile, not enter registered/staff features.
- Privileged roles (`admin`, `waiter`, `kitchen`) and `restaurantId` come only
  from trusted ID token claims. Staff must have verified email and valid restaurant
  assignment. Unknown/invalid claims fail closed. Guard every protected route.
- Never select roles in public forms or trust role fields in client profiles.
- `users/{uid}` has exactly uid, displayName, email, createdAt and updatedAt.
  Timestamps are server timestamps; UID/createdAt are immutable. Owners alone may
  get/create/update their profile. No list/delete/cross-user access, even for staff.
- All unfinished collections and Storage remain denied. Add scoped backend rules
  and emulator tests before introducing future operations. UI gating alone is not
  authorization. Local rules are not automatically deployed.
- Auth and profile creation are separate operations. Preserve existing identities
  after partial failures; recover profiles on login instead of creating new users.
- `tools/provision_emulator_staff.mjs` is strictly loopback-emulator-only. It must
  reject production endpoints and require user-supplied test passwords. Never reuse
  the fixture provisioner in cloud or hardcode administrator credentials.
- Do not print passwords, tokens, private keys, service account files or raw
  startup errors. Never put private credentials in repository files.

## Validation and approvals

- Unit/widget tests inject `AuthRepository` fakes and never contact live Firebase.
- Keep startup, auth validation/loading/errors, verification, guest linking,
  session restore/revocation, profile recovery and protected navigation covered.
- Run `dart format lib test integration_test`, `flutter analyze`, `flutter test`
  and `npm run test:security`. Security tests use fresh local Auth/Firestore/Storage
  emulators including Functions and intentionally exercise denied requests.
- `npm run test:security` uses `firebase.test.json`, project
  `demo-smart-restaurant-tests`, Auth 9098, Firestore 8086, Functions 5003 and Storage 9198. Its
  dataset cleanup must never target the interactive development emulators.
- Use README commands; do not terminate unrelated processes or clear user data.
- With local emulators running, the Android adapter integration command is:
  `flutter test integration_test/auth_emulator_test.dart -d emulator-5554 --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001`.
- Build web with `--no-tree-shake-icons --dart-define=FIREBASE_ENV=emulator` if this
  host's icon-subsetter restriction persists. Attempt the debug APK with the same
  environment define. Never disable Windows security or change global SDK config.
- Report actual results and limitations. Do not label mocked tests as live or
  emulator integration tests. Production providers/rules require separate review.
- Preserve user work and Git configuration. No deploys, billing changes or
  production staff accounts without explicit approval. Commits and GitHub pushes
  follow the user's standing authorization below.
- Complete edits/code fixes before formatting, then analyze/test stable sources.
  Never run mutating code-fix and formatting commands concurrently.
- Phase 4 verified baseline (13 December 2026): 81 Flutter tests, 33 isolated
  Firebase tests, 3 Android integrations, final Chrome smoke, web build with the
  icon workaround and normal debug APK all passed. Native virtual-camera start/
  stop and real web decoding of synthetic QR video passed; physical paper scans,
  device-specific controls and Android PNG saving need physical-device checks.
- Keep browser QA aware of grouped card aria-labels and route transitions; replace
  text-field contents instead of appending. Checkout now waits for live validation.
  Memory-only carts clear on reload, while verified table sessions restore from the
  backend. Do not change cart persistence merely to satisfy a smoke expectation.
- Phase 5 verified baseline (13 December 2026): 99 Flutter tests in total, 47 isolated Firebase tests and four
  Android integrations. The new integration uses the real Firestore menu and
  Functions checkout, including live admin price changes and private history.
  Keep incoming admin orders on their own guarded route so tables remain usable.
  Quote/retry metadata has no automatic retention cleanup yet; production launch
  and index/rules deployment require a separate approved review.
- Phase 5 final Chrome smoke, web build (documented icon workaround), normal
  debug APK, analysis, formatting and repeated menu seed passed. Browser guards
  recorded zero production Firebase API attempts; Android uses explicit demo/
  emulator assertions, without claiming packet-level network interception.
  Browser QA must scroll controls into view and use a fresh document for the
  final external QR opening after testing multiple staff routes.

## Git phase completion workflow

- Phase 7 verified (14 December 2026): 133 Flutter tests, 72 isolated Firebase
  tests, five Android integrations plus the final focused tracking/cleanup rerun,
  simultaneous four-context Chrome workflow, full existing Chrome smoke, debug
  QR regression, Web build and normal debug APK passed. Analysis is clean. Browser
  guards recorded zero production service attempts; Android asserts local/demo
  configuration. Real external/background push and physical audio are untested.

- QR dialog regression: never put an unconstrained `QrImageView`/`LayoutBuilder`
  under `AlertDialog` intrinsic measurement. Use a bounded `Dialog`, an outer
  square constraint, scrollable content and wrapping actions. Await confirmation
  route removal before opening the result; guard the complete flow against repeat
  requests. Do not auto-retry an ambiguous QR rotation or suppress render errors.
- Browser QR regression must use a debug build, click Confirm, move the mouse and
  inspect Flutter console exceptions as well as JavaScript exceptions. Verify the
  backend rotated once and decode the actual exported PNG. Release builds alone
  do not expose intrinsic-layout assertions. Keep private QR fixtures under build/.
- QA table cleanup must use a recorded fresh test principal/run manifest and
  creation audit/timestamp ownership, never labels or broad deletes. Preserve
  audit logs, sample tables, orders, unknown/active/linked-user sessions. Only
  explicitly recorded fresh anonymous ended test sessions may be removed. The
  maintenance helper accepts exact matching loopback demo-project endpoints only.
- QR fix verified (14 December 2026): 120 Flutter tests, 65 isolated Firebase tests,
  five Android integrations, debug Chrome QR regression, full Phase 1–6 Chrome
  smoke, Web and normal debug APK builds passed; analysis clean. Both browser
  runs recorded zero production API attempts. Android connected a browser-produced
  invitation, rendered/copied/exported a new QR, and connected that new link as a
  guest. Virtual-camera cycles passed; physical-device camera/gallery checks remain.

- Phase 6 verified baseline (13 December 2026): 112 Flutter tests, 60 isolated
  Firebase security/Functions tests, four Android integrations (extended through
  completed/paid customer compatibility), final Chrome smoke, web build with the
  documented icon workaround and normal debug APK passed. Analysis is clean.
  Repeated operations backfill preserved all counts/sales/preparation samples.
  Browser recorded zero production API attempts; Android checks demo/emulator
  configuration without claiming packet interception. Native virtual-camera
  cycles passed; physical paper/camera controls/PNG export remain device checks.

- The user explicitly authorizes committing and pushing completed development
  progress to `https://github.com/atiqurrehman112/smart_restaurant`.
- After every successfully tested development phase, create a meaningful Git
  commit and push it to that repository. This standing authorization does not
  require another approval for routine commits or pushes of completed work.
- First verify status, current branch, remote URL and remote history. Review all
  intended changes, including untracked files, and preserve unrelated user work.
- Review `.gitignore` and the exact staged file list/content. Preserve required
  Firebase client configuration (`firebase_options.dart`, `google-services.json`)
  and project source/assets/lockfiles. Exclude service-account keys, private
  credentials, local environment files, emulator exports, build outputs, APKs,
  node_modules, logs, captures and temporary files. Never print secret matches.
- Run `git diff --check`, `flutter analyze` and the phase's required tests/builds.
  Inspect `git diff --cached --check` before committing. Do not publish incomplete
  or failing implementations; fix failures and rerun affected checks first.
- Stage only reviewed, appropriate files. Describe the completed phase and its
  behavior in the commit message. Fetch before pushing; preserve remote commits
  and resolve ordinary conflicts without deleting history or using force push.
- Push the current intended branch to the verified remote and verify that its
  local commit equals the remote branch tip and the working tree is clean.
  Report the commit hash, branch and push/synchronization status.
- This workflow never authorizes Firebase deployment, billing changes, production
  staff provisioning, force pushes, history rewrites or deletion of user work.


## Phase 8 hospitality safeguards

- `lib/features/hospitality/` owns a small repository boundary, typed loyalty
  balance/policy models and constrained responsive assistance/review/reward pages.
  Firebase listeners reject cached data for verified balances; offline states offer
  retry. Dispose page listeners/timers and retain existing auth/role route gates.
- New assistance requires authenticated customer ownership of a currently valid
  server-verified table session. Supported types: waiter, water, bill, other;
  other messages are optional and at most 240 characters. Transactional locks
  permit one active request per UID/session/type. Retry keys are payload-bound;
  enforce eight creation calls per UID/minute. Requested -> acknowledged ->
  resolved; owners alone may cancel requested records. Active assigned admin or
  waiter may acknowledge/resolve. Existing requests can be closed after a session
  ends; closing never authorizes a new session. Kitchen receives no assistance.
- Reviews are immutable and private to the owner and assigned active admin.
  Verified registered customers may review their own completed, confirmed-paid
  order once (review ID = order ID). Validate authoritative payment receipt,
  integer 1-5 overall/optional dimension ratings and at most 1000 comment chars.
  Never add public publication or staff editing. Transactional aggregates are real
  all-time statistics; detail filters cover only the newest 100 records.
- Loyalty is opt-in through restaurant `loyaltySettings/current`; a missing policy
  earns nothing. The emulator-only seed creates a missing default policy without
  overwriting existing settings, balances or history. One stamp per qualifying
  completed/paid order; policy defaults: PKR, minimum zero, five stamps, Mint drink.
  Earning is in the same order-completion transaction; `earn-{orderId}` is unique.
  Guests earn to their existing UID. Linking never awards twice; no historical
  pre-policy backfill. Redemption requires verified registered identity and a
  valid active session, current policy version, available no-size reward item and
  sufficient server balance. Debit and immutable ledger/redemption creation are
  atomic. Retry keys are UID/payload-bound; one pending reward per UID/restaurant
  also protects fresh-key retries after navigation/restart. Fulfil pending rewards
  only as assigned active admin/waiter after handing over the item. Never change
  an original order/payment, edit balances, delete ledgers or add automatic discounts.
- Keep snapshots of reward name/item/cost/config version. Previously issued rewards
  remain fulfilable after policy changes. Restaurant loyalty statistics update
  atomically with earning, redemption and fulfilment. Customer history is bounded
  to 50 records; management records to 100 and counts are labelled accordingly.
- New collections: waiterRequests, reviews, restaurantReviewStats,
  restaurantLoyaltyStats, loyaltyTransactions, rewardRedemptions; nested restaurant
  loyaltySettings/loyaltyAccounts. Deny every direct client write; private lock,
  retry and rate metadata stays denied. Preserve active-member checks on every
  protected callable and database read. Customer reads must be UID scoped.
- Hospitality notifications commit atomically with domain events and use hashed
  deterministic recipient/event IDs. Assistance and redemption/fulfilment reach
  customer plus admin/waiter; stamps/unlocks are customer-only. Kitchen does not
  receive them. Preserve existing order events and disabled production FCM.
- `tools/prepare_hospitality_smoke.mjs` creates a wholly owned `qa-phase8-<UUID>`
  restaurant plus four temporary identities. It earns five stamps through real
  checkout/payment/completion calls before linking the guest; never seed fake
  balances/paid orders. Private fixture credentials remain in ignored build/.
  `cleanup_hospitality_smoke.mjs --dry-run` must prove root run/owner/UID markers,
  generated identity metadata and restaurant isolation before scoped cleanup.
  Never delete genuine restaurant data or select QA records by display name.

- On this host Chrome CDN socket failures were observed before the first frame.
  Use the supported `--no-web-resources-cdn` on web builds/preview/debug server to
  serve bundled CanvasKit locally. Firebase JS module imports still use their
  existing SDK CDN; do not claim a fully offline install or alter SDK/security.

- Coalesce concurrent table refresh callers onto the same in-flight live validation
  future. Clear it on UID change and reject stale asynchronous responses; never
  turn a cached result into authorization. Checkout/assistance/redeem must not
  mistake a periodic validation already in progress for an invalid table session.
- Notification action labels identify the destination: order links use the order
  number; assistance/reward links name assistance/rewards. A stamp notice may
  reference an order while opening the wallet, so never label that action as an
  order-details link. Keep cross-role target checks and listener logout isolation.
- QA cleanup preflights all bounded paths and uses one <=500-document atomic
  Firestore batch. Preserve root ownership markers on failure; permit missing
  already-cleaned Auth users only with root UID/run proof. Never use broad wipes
  or recursive deletion of unproven restaurant data. Browser pointer actions must
  await settled responsive layout after changing viewport size.
- Phase 8 verified (14 December 2026): 152 Flutter tests, 83 isolated Firebase
  security/Functions tests, six native integrations, complete legacy Chrome smoke,
  four-role live tracking, new hospitality/notification-navigation/logout smoke,
  debug QR regression, web build and normal debug APK all passed. Browser checks
  recorded zero rendering exceptions and zero production Firebase attempts.
  Native checks assert explicit local endpoints; do not claim exhaustive system
  network capture. Production FCM remains disabled. No physical-device claims.
- The existing Android API 37 AVD suffered system-process/package-service failures
  during reruns. Final native runs passed on an owned fresh QA AVD at port 5556;
  it was removed through the SDK's named-AVD command afterward. Existing Pixel_7
  data was preserved. Do not wipe user AVDs or change global SDK/security settings.
