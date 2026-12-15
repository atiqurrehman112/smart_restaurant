# Phase 10C | Owner runbook for a future free pilot

**Planning only.** Use the [Vercel Hobby runbook](VERCEL.md) for the selected API host. The user reports providers enabled, rules and 19 indexes deployed and the dedicated account created. Verify existing configuration before proposing any changes. No cloud read, write, credential issuance, deployment or billing change is approved. All console and cloud commands below are future steps requiring separate approval. Even an owner dry run contacts the selected database or Authentication service. Never substitute a production project for an emulator test. Stop if asked for billing, a payment method, a paid resource or broader permissions.

## 1. Confirm the project and plan

In Firebase Console select Smart Restaurant. Open Project settings > General and match smart-restaurant-cfc8a (number 952792544626). Check Usage and billing for Spark. Verify the existing Web registration and Android com.smartrestaurant.smart_restaurant against firebase.json, lib/firebase_options.dart and android/app/google-services.json. Do not regenerate working registrations. Confirm the actual assigned Hosting domain in the console. The two allowed candidates are https://smart-restaurant-cfc8a.web.app and https://smart-restaurant-cfc8a.firebaseapp.com. Select one canonical origin for QR codes, Auth and CORS. A different site or custom domain needs a reviewed allowlist change.

The architecture uses Firebase Auth, one default Firestore database and static Hosting within [Spark quotas](https://firebase.google.com/pricing). The external Node service verifies ID tokens and uses Firestore through Admin. This does not require deploying Firebase Functions, Cloud Run, Storage, workers or extensions. Photos remain bundled. Do not enable phone login, paid backups, managed TTL or production push. Confirm free allowances again before activation. Exceeding quotas can interrupt service.

## 2. Configure Authentication

Open Build > Authentication > Sign-in method. Enable Email/Password and Anonymous only. Under Settings > Authorized domains include the verified Hosting hostname. Under Templates review the sender name, verification and password-reset emails and action URL. Use the default Firebase handler unless a tested custom handler exists. Test real inbox delivery, expired links, sign-out and sign-in after verification, and same-UID anonymous linking. Check [email limits](https://firebase.google.com/docs/auth/limits). Staff must use individual dedicated accounts. The public form cannot select a role.

## 3. Create Firestore once

Open Build > Firestore Database. If (default) exists, inspect it and stop before initializing any existing restaurant. Otherwise choose Create database, Standard edition, Native mode where offered, (default), production/locked rules and one suitable supported free location. Review local privacy requirements, latency to customers and Render, and the [permanent location choice](https://firebase.google.com/docs/firestore/locations) before confirming. Never use test mode or import an emulator export.

## 4. Release only rules and indexes

From the reviewed repository root in a clean PowerShell terminal, compare existing console rules and indexes with firestore.rules and firestore.indexes.json. The file contains 19 composite indexes. Save prior versions and preserve unrelated indexes. Do not approve deletion prompts. With separate release approval and an authorized Firebase CLI operator use only the appropriate targeted command.

```powershell
firebase login
firebase projects:list
firebase deploy --project smart-restaurant-cfc8a --only firestore:rules
firebase deploy --project smart-restaurant-cfc8a --only firestore:indexes
```

Wait for Building to become Enabled in Firestore > Indexes. Verify restricted reads and denied direct writes. No general firebase deploy command is required. See [Firebase CLI](https://firebase.google.com/docs/cli) and [rules management](https://firebase.google.com/docs/rules/manage-deploy).

## 5. Separate the operator and runtime identities

Use Google Cloud Console > IAM & Admin > Roles to create a project custom role with the permissions below. Under Service Accounts create a dedicated runtime identity named smart-restaurant-api in this project only. Bind the custom role to that identity. Never grant Owner, Editor, service account key administration or deployment privileges to the runtime.

| Minimum permission identified from source | Use |
|---|---|
| firebaseauth.users.get | checkRevoked token verification and getUser by exact UID |
| firebaseauth.users.update | revokeRefreshTokens, setCustomUserClaims and updateUser disabled state |
| datastore.databases.get | begin and roll back transactions |
| datastore.entities.get | point and batch reads |
| datastore.entities.list | bounded queries including table and session overviews |
| datastore.entities.create | new documents and transactional upserts |
| datastore.entities.update | existing documents, counters and timestamp writes |

See [Firebase IAM permissions](https://firebase.google.com/docs/projects/iam/permissions) and [Firestore method permissions](https://cloud.google.com/firestore/docs/security/iam). This mapping is based on code inspection. Confirm it with a restricted pilot and audit evidence. No production Auth create/delete, email dispatch, Firestore delete, index management or Storage permission is needed by the server. The old password/reset fixture flow is guarded to demo endpoints. Client Auth handles registration and emails. Admin bypasses rules. IAM grants such as user update or entity update are wider than a single role or collection. Protect the runtime as a privileged service. No public directory lookup exists.

**Preferred credential path.** Use short-lived credentials with a trusted workload identity issuer if supported. No verified Render Free issuer or federation setup exists for this app. The current Render adapter deliberately accepts only the dedicated service account file. A federated credential needs a reviewed adapter and tests first. If keys are prohibited, stop. Never bypass an organization policy.

**Vercel credential path.** Follow the Production-only Sensitive JSON instructions in [Vercel setup](VERCEL.md). The secret file and access-token startup probe below apply only to Render.

**Optional Render fallback requiring approval.** If a persistent key is separately approved, open only the dedicated account > Keys > Add key > Create new key > JSON. Use a secure operator workstation outside the repository and synced directories. Transfer it directly to Render > Environment > Secret Files as firebase-admin.json. Keep no loose copies. Never paste it into source, chat, client build defines, logs or normal environment text. Runtime path /etc/secrets/firebase-admin.json. Startup checks service account type, project, exact email smart-restaurant-api@smart-restaurant-cfc8a.iam.gserviceaccount.com and OAuth endpoint, then requests an access token before listening. Rotate on a documented schedule by installing a new secret, restarting, verifying authorized and denied operations, disabling the prior key and deleting it after verification. For suspected disclosure immediately disable the affected key, suspend the service if needed, review logs and replace credentials. Previously issued access tokens may persist until expiry.

For the owner tool use a separate trusted operator session with time-limited access. Prefer impersonated ADC for a separate setup service identity with only the relevant permissions above. The operator needs permission to impersonate that specific identity. In a dedicated workstation profile with no GOOGLE_APPLICATION_CREDENTIALS override, an example after approval follows.

```powershell
gcloud auth application-default login --impersonate-service-account=smart-restaurant-setup@smart-restaurant-cfc8a.iam.gserviceaccount.com
```

Confirm [impersonation support](https://cloud.google.com/docs/authentication/use-service-account-impersonation) before using this path. Plain gcloud user ADC has [Firebase Auth limitations](https://firebase.google.com/docs/admin/setup). Do not use the Render key for owner setup. Remove temporary operator grants and revoke the dedicated ADC session afterward.

## 6. Initialize the restaurant

Use a fresh terminal outside Render with no emulator, FIREBASE_CONFIG or API_MODE variables. Verify the reviewed commit and operator identity. Generate the static catalogue from Dart without a database export. Review build/sample-menu.json against the committed catalogue before applying. Never copy QA data into the file.

```powershell
Set-Location C:\Projects\smart_restaurant
npm ci
npm --prefix functions ci
flutter pub get
dart run tools/export_sample_menu.dart
$project = 'smart-restaurant-cfc8a'
$restaurant = 'smart-restaurant'
$env:GCLOUD_PROJECT = $project
$env:OWNER_SETUP_PROJECT = $project
node tools/owner_setup.mjs init --project $project --restaurant $restaurant --dry-run
```

Expect would-create and 47 business documents, or unchanged on an initialized restaurant. Stop on any conflict. Only after reviewing the dry run and obtaining write approval:

```powershell
node tools/owner_setup.mjs init --project $project --restaurant $restaurant --apply --confirm "init/$project/$restaurant"
```

One transaction creates Smart Restaurant, PKR, Asia/Karachi, eight categories, 24 dishes, 12 active tables (01-08 seat four, 09-12 seat six), ordering settings with zero charges, and a configurable five-stamp drink-mint policy. It also creates a private _restaurantSetup marker and an auditLogs entry. Scoped table IDs begin smart-restaurant-table-. QR hashes start null. No users, historical orders, reviews, sessions, payments, QR secrets, stamps or fixtures are imported. A retry preserves all edits. The marker is not a repair mechanism. Do not delete it to rerun setup.

## 7. Establish the first administrator and staff

Have the intended administrator sign up and verify their own dedicated account. Match the person privately with the UID and email in Authentication > Users. No password is requested by this tool. Using the same approved owner session:

```powershell
$target = Read-Host 'Verified administrator UID'
$email = Read-Host 'Matching verified email'
node tools/owner_setup.mjs admin --project $project --restaurant $restaurant --uid $target --email $email --dry-run
# Only after approval of this exact person and restaurant
node tools/owner_setup.mjs admin --project $project --restaurant $restaurant --uid $target --email $email --apply --confirm "admin/$project/$restaurant/$target"
```

The target email and UID are process arguments. Use a private machine and protect process telemetry. The owner command is never an Express endpoint. Use the staff access panel for subsequent changes. It checks for another admin, reserves _initialAdmins and an inactive protected staffMembers record, revokes refresh tokens, merges role, restaurantId and staffVersion into Auth claims and activates membership after rechecking. Exact repeats return unchanged. The audit records owner-cli, target UID, restaurant, role and timestamps. Correlate it with operator access logs for human attribution. Keep those logs private.

For waiter or kitchen accounts use Admin > Staff Management > Assign verified account. Confirm the owner-supplied UID and verified email with the employee, choose waiter or kitchen and press Confirm assignment. Ask them to sign out and sign in again. Existing staff, disabled accounts, mismatched identities, protected accounts and other restaurants are refused. The same completed request is harmless. No passwords or role changes through public signup. Existing staff access changes still use setStaffAccess. Local emulator account creation remains available in development only.

Auth and Firestore cannot commit together. A partial assignment stays inactive. Check records, wait two minutes for the reservation and retry the identical actor, UID, role and email. Do not change claims concurrently via the console. If identity, claims or membership changed, stop for owner review. Never force-enable a partial record.

## 8. Prepare the API

Use [Vercel Hobby](VERCEL.md) and continue with step 9.

### Optional Render Free alternative

After approval, connect the reviewed GitHub branch as one Node web service. Review render.yaml, select **Free**, root functions, Node 22, build npm ci --omit=dev, start npm start, health /health, automatic deployments off. No paid resources. Configure the approved secret file before launch. Use the following non-secret values.

```text
API_MODE=render
GCLOUD_PROJECT=smart-restaurant-cfc8a
GOOGLE_APPLICATION_CREDENTIALS=/etc/secrets/firebase-admin.json
WEB_ORIGINS=https://smart-restaurant-cfc8a.web.app
```

Use the verified Hosting origin instead if different. Only the two exact project origins above are accepted, comma-separated without spaces or paths. No emulator variables. Render supplies PORT. Check /health, then real authorized and denied requests. Health alone does not prove IAM permissions. Monitor free bandwidth, instance hours and cold starts. Stop at a paid-service prompt.

## 9. Configure Hosting

Open Firebase Hosting, verify the site ID and HTTPS origin, then match Auth authorized domains and WEB_ORIGINS. firebase.json serves build/web with SPA fallback, HTML revalidation and short asset caching. There is no API proxy. Generate a fresh cloud web build in step 10 first. A separate future Hosting approval is needed to run the following command.

```powershell
firebase deploy --project smart-restaurant-cfc8a --only hosting
```

Do not publish a local build. Verify HTTPS and /#/table/v1/<opaque-reference> on the exact domain before using Admin > Table Management to issue fresh QR invitations. Never reuse emulator links.

## 10. Build the approved cloud clients

Use the verified stable Vercel project origin without a trailing slash. Never use a private key as a build define. This example assumes the default web.app site was confirmed.

```powershell
$hostingOrigin = 'https://smart-restaurant-cfc8a.web.app'
$apiOrigin = Read-Host 'Verified https Vercel production origin'
$defines = @('--dart-define=FIREBASE_ENV=production','--dart-define=BACKEND=vercel',"--dart-define=API_URL=$apiOrigin","--dart-define=QR_WEB_BASE_URL=$hostingOrigin")
flutter build web --release @defines
flutter build apk --debug @defines
```

The APK command is for an approved internal pilot. Android release still uses development signing. Configure and verify the upload key separately as described in [release signing](DEPLOYMENT_GUIDE.md) before using flutter build appbundle --release with the same defines. Repeat physical-device testing. Do not launch cloud builds without approval.

## 11. Security validation and rollback

- Run local suites per [free cloud guide](FREE_CLOUD_DEPLOYMENT.md) before any release. Verify genuine email delivery, account linking, denied disabled accounts, role isolation, duplicate actions, QR revocation, manual payment, rewards, assistance and real reconnects in an approved pilot.
- Native apps can omit Origin. CORS limits browser reads only. Require verified Admin SDK token checks and active membership. Anonymous customers cannot administer, review or redeem. Revoked sessions and stale staff versions cannot authorize operations. Firestore denies direct writes to protected state. Customer reads additionally check for staff membership, which can add reads to the daily quota.
- Express limits JSON to 64 KiB and applies a shared 600-request/minute process ceiling before verification, plus persistent per-actor business limits including ten staff assignment attempts per minute. Preflights and health are outside the ceiling. Shared limits can block legitimate customers under load or reset on restart. Account churn, direct Auth/Firestore traffic, network floods and quota exhaustion remain risks. Measure actual reads/writes and stop the pilot before exceeding Spark limits.
- [App Check for custom backends](https://firebase.google.com/docs/app-check/custom-resource-backend) is possible but currently absent. Review provider quotas, Play Integrity, web attestation and debug isolation first. Add client token attachment, allow the App Check header in CORS and verify tokens server-side before enforcement. Never substitute it for Auth. No paid provider is approved.
- Roll back to the last reviewed compatible Hosting release and corresponding API deployment, or suspend access if none exists. Preserve deny rules, ledgers, audit evidence, order history and credentials isolation. Disable affected staff through the protected workflow. For a compromised first admin use an audited owner recovery process, revoke refresh tokens, disable the Auth identity and make membership inactive through trusted intervention. Do not remove owner markers, erase data, downgrade rules or rerun seeds as a rollback.
