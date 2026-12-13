# Smart Restaurant project guidelines

## Scope

- Workspace: `C:\Projects\smart_restaurant`; Flutter 3.50 / Dart 3.14, Material 3.
- Targets: Android and responsive web. Preserve the Phase 1 welcome, startup
  loading/error/retry, charcoal/gold theme and bundled heading font/license.
- Current approved work is Phase 5: Firestore menu, secure checkout and atomic
  order submission. Stop after Phase 5.
- Preserve Phase 2 authentication, verification/recovery, linking, roles and rules.
- Preserve Table Management and add admin Menu Management plus read-only incoming
  orders. Do not implement staff status transitions, online payments or loyalty.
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
  integer prices in trusted Functions. Order history is real; rewards and reviews
  remain placeholders. Payment is at the restaurant, initially unpaid.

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
  atomically. No online payment or staff status-transition endpoint in Phase 5.
- Customers read their own orders; verified staff read their claim-assigned
  restaurant only. Keep incoming views read-only and omit personal profile data.
  All client order/payment/status/history mutations stay denied.
- Keep histories/incoming queues bounded to 50, menu reads to 200 items/100
  categories, orders to 30 entries/100 portions (1–20 per entry), line notes 240
  and order instructions 500 characters. Server quote/submit/outcome limits apply.
- npm run seed:menu derives the original 24/8 fixture and creates missing emulator
  records only, preserving staff edits. Never seed production or deploy implicitly.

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
  Customer web remains 5001. Connect Functions before any calls, with no fallback.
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
  reject production endpoints and require user-supplied test passwords. Never add
  a production staff provisioner or hardcoded administrator credentials.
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
