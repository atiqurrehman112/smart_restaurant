# Phase 10C | Vercel Hobby operator guide

**Manual deployment only.** The user reports that the existing production API failed at startup. The user reports Auth providers enabled and Firestore rules and 19 indexes deployed. No live checks were made here. Do not repeat deployments or initialize production without approval. Render requested card verification and remains optional. Stop at any billing or payment prompt.

Hobby is limited to personal or non-commercial use under [Vercel's terms](https://vercel.com/legal/terms). This plan is for an eligible university demonstration. A commercial restaurant needs another hosting decision. Check [account limits](https://vercel.com/docs/plans/hobby) alongside existing websites. Cold starts, quota exhaustion and service interruption are possible. No keep-alive job or paid add-on.

## Manual recovery for smart-restaurant-api

The deployed revision 0846f6b built successfully but failed before Express could serve /health. Under Node 22 with synchronous ESM loading disabled, Firebase Admin 14.6.0 loads jwks-rsa 4.1.0, whose CommonJS utils.js immediately requires ESM-only jose 6.3.1. This throws ERR_REQUIRE_ESM during module loading. A normal Node 22 smoke test previously missed this runtime difference. See [Firebase Admin #3181](https://github.com/firebase/firebase-admin-node/issues/3181) and [jwks-rsa #507](https://github.com/auth0/node-jwks-rsa/issues/507).

At review time Admin 14.7.0 still requires jwks-rsa ^4.0.1 and the latest jwks-rsa 4.1.0 still loads jose synchronously. The functions package gives its jose dependency a local CommonJS adapter and directs jwks-rsa 4.1.0 to that dependency via the $jose override. The adapter delegates the two awaited methods importJWK and exportSPKI to a dynamic import of jose-esm, the original npm jose 6.3.1 package with unchanged integrity hash. The adapter is private and implements only those two functions. For any new use of jose, import the upstream alias directly. Do not add custom cryptography or skip token checks. Re-evaluate on SDK upgrades and remove the bridge and aliases together when upstream passes the disabled-interop tests.

### Local runtime regression results

Node 22.24.0 reproduced ERR_REQUIRE_ESM with --no-experimental-require-module on the prior lockfile. With the fix, clean npm ci --omit=dev installations using npm 10.9.11 and 11.19.0 passed the smoke below. A local @vercel/nft 1.11.23 trace included the adapter and upstream ESM entry. The reconstructed bundle passed the same smoke. Tracing warned about optional supports-color and parsing two gRPC license files. Actual Vercel packaging and production IAM remain unverified.

All 466 test executions passed, including 96 serverless with require(ESM) disabled, 96 standalone HTTP, 92 callable/security, 13 Node and 169 Flutter. Shared scenarios repeat across transports. Both HTTP logs covered the 26 documented operations. Flutter analysis passed. Root and functions npm audits, including the production-only functions audit, reported zero known vulnerabilities. OSV returned no matching advisories for the three exact dependency versions. These checks do not establish production availability.

### Before manual deployment

From the repository root on Node 22 run the following in PowerShell. Use a clean checkout with no credentials or running local services for the install.

~~~powershell
Set-Location functions
npm ci --omit=dev
npm ls firebase-admin jwks-rsa jose jose-esm
npm explain jose
npm audit --omit=dev
node --no-experimental-require-module ../test/vercel_runtime_smoke.mjs
Set-Location ..
~~~

The smoke creates a temporary local public-key fixture, checks JWKS conversion and unknown-key rejection, loads the real Express export in isolated test mode, and expects health 200 and a protected request 401. It does not access production. The server process in npm run test:vercel also runs with the flag. Do not set the flag on Vercel.

### Operator steps after review

1. Open the existing **smart-restaurant-api** dashboard. Check Settings > Environments > Production > Branch Tracking matches feature/free-cloud-deployment. Verify the existing Express preset, functions root, Node 22.x, npm ci --omit=dev and automatic system variables. Confirm the Production-only variable names below without revealing values. Stop on a mismatch.
2. Under [Deployments > Create Deployment](https://vercel.com/docs/git#creating-a-deployment-from-a-git-reference), select the branch **feature/free-cloud-deployment**. Match the reviewed fix SHA on GitHub and Production target. A redeploy of 0846f6b would reuse the broken revision. Keep main untouched. Disable reuse of the build cache if offered.
3. Create the deployment only after review. Verify its commit and build logs. Check that the Production alias is smart-restaurant-api-theta.vercel.app and open Runtime Logs for this deployment. Do not log secrets or dump the environment.
4. Run the following read-only probe after deployment.

~~~powershell
curl.exe -i https://smart-restaurant-api-theta.vercel.app/health
~~~

Expect HTTP 200 and {"ok":true}. Check the first invocation and a repeat request for runtime errors. This confirms liveness only. Real token verification, revocation and IAM require separately authorized hosted testing. If startup still fails, record a sanitized error and deployment ID, check source revision and configuration, and stop. Use only a known healthy compatible release for rollback. The failed 0846f6b deployment is unsuitable.

## Local checks

Use Java and the dependencies in [Free cloud](FREE_CLOUD_DEPLOYMENT.md). Run npm run test:vercel, npm run test:http and npm run test:security sequentially from the repository root. The first imports the actual Express default export into a loopback test listener on 5051. It requires demo-smart-restaurant-tests, NODE_ENV=test, API_MODE=local and exact loopback Auth 9098 and Firestore 8086. Vercel flags block that path. No Vercel login or cloud credentials are required.

### Node compatibility

Keep functions/package-lock.json and the two database package overrides together. The Admin SDK also installs Realtime Database packages even though Smart Restaurant uses Firestore. The previously locked database-compat 2.1.9 tree requires Node 24.12. The compatible 2.1.7 and database-types 1.0.22 pins stay within Admin's declared ranges. Before removing them, verify npm ci --omit=dev --engine-strict inside functions on Node 22 and rerun the emulator tests. No Realtime Database service is required.

## Original import settings for reference only

Skip import for the existing project. Use the manual recovery section above.

1. Verify the reviewed SHA on atiqurrehman112/smart_restaurant, branch **feature/free-cloud-deployment**. Restrict push access. Review all build scripts and dependencies before adding any secret. Never promote previews or forks. Never edit or relink existing websites.
2. In the personal Hobby account choose Add New > Project. Import that GitHub repository from the feature branch into a new project such as smart-restaurant-api. Import may trigger a build. Keep secrets absent until production tracking is verified. If the selected source points to main, stop before deploying and select the branch through its GitHub tree URL. Do not deploy from main.
3. Root Directory **functions**, outside-root files off, preset **Express**, Node.js **22.x**, install **npm ci --omit=dev** from functions/vercel.json. Leave Build Command, Output Directory and Development Command at framework defaults. No start command, PORT, /api prefix or rewrite. Keep Fluid compute enabled and verify [function duration](https://vercel.com/docs/functions/configuring-functions/duration) allows startup plus the 30-second API deadline (60 seconds or more). Enable automatic exposure of [system variables](https://vercel.com/docs/environment-variables/system-environment-variables).
4. Settings > Environments > Production > Branch Tracking must be **feature/free-cloud-deployment**. The committed [Git configuration](https://vercel.com/docs/project-configuration/git-configuration) disables automatic deployments for revisions containing it. Other branches may lack that file. Do not rely on branch files for secret isolation.
5. Review [IAM](PRODUCTION_SETUP.md). Only with separate approval set the following project variables in Settings > Environment Variables. Select **Production only** for each. Deselect Preview and Development. Enable [Sensitive](https://vercel.com/docs/environment-variables/sensitive-environment-variables) for the credential. Avoid team secrets, client prefixes, local files, shell arguments, build defines, env pull and logging. Never paste credentials in chat.

| Variable | Value |
| --- | --- |
| API_MODE | vercel |
| GCLOUD_PROJECT | smart-restaurant-cfc8a |
| WEB_ORIGINS | https://smart-restaurant-cfc8a.web.app after verifying the Hosting site |
| FIREBASE_SERVICE_ACCOUNT_JSON | Complete raw JSON object as a single sensitive value with escaped newlines in the JSON private_key string |

The exact alternate origin https://smart-restaurant-cfc8a.firebaseapp.com may be added with a comma and no spaces only if used. No wildcards, local origins, preview domains or trailing slash. Leave GOOGLE_APPLICATION_CREDENTIALS, FIREBASE_CONFIG and emulator variables unset. Default table duration is 120 minutes.

Vercel must supply VERCEL=1, VERCEL_ENV=production, VERCEL_TARGET_ENV=production, VERCEL_GIT_REPO_OWNER=atiqurrehman112, VERCEL_GIT_REPO_SLUG=smart_restaurant and VERCEL_GIT_COMMIT_REF=feature/free-cloud-deployment. Never spoof them. Startup checks these before parsing the secret. Only service_account for smart-restaurant-api@smart-restaurant-cfc8a.iam.gserviceaccount.com in the expected project with the Google OAuth token URL and a parseable signing key is accepted. Platform scoping protects secrets even if preview code changes these checks.

6. After approval use [Deployments > Create Deployment](https://vercel.com/docs/git) from the tracked branch. Verify SHA and Production target. Check the stable HTTPS alias in Domains. GET /health should return HTTP 200 and {"ok":true}. This checks startup only. Verify authorized and denied requests separately, including IAM, revoked tokens, wrong roles, restaurant isolation and CORS from the confirmed Hosting site. Obtain approval for data changes.
7. Use [client build instructions](PRODUCTION_SETUP.md#10-build-the-approved-cloud-clients) with BACKEND=vercel. API_URL is the verified bare https://<project>.vercel.app origin without a trailing slash. Flutter validates syntax and environment. The operator must verify ownership and the stable alias. QR_WEB_BASE_URL remains the Firebase Hosting site.

## Runtime and recovery

[Express on Vercel](https://vercel.com/docs/frameworks/backend/express) uses functions/app.js as a default export. Each worker initializes Admin and seven service factories once. Concurrent requests keep identity and payload in request scope. Firestore transactions protect orders, payments and loyalty. The 600/minute worker guard resets on cold starts and cannot stop distributed abuse. Preserve persistent operation limits. Monitor Firebase quotas, function CPU, memory, invocations, transfer, latency and 401/403/429/5xx rates. Avoid logging headers, bodies or raw SDK errors. CORS cannot authenticate native clients. App Check and distributed abuse controls remain future work.

A timeout, disconnect or platform termination can leave a committed operation. Flutter waits at most 75 seconds, refreshes once on 401 and retries transient gateway errors only for safe lookups. Reconcile authoritative state and reuse the same intent. Never blindly repeat payments, redemptions, checkout or QR rotation.

For rollback use only this new project's Deployments and the last reviewed compatible production deployment. Verify credential validity first. If none exists, suspend this project's access. Roll back Hosting separately if needed. Keep data, rules and indexes intact. To rotate replace the sensitive value, create a reviewed deployment, verify access then disable and retire the prior key. For suspected exposure disable the key immediately, restrict access to old deployments and investigate. Tokens may persist until expiry.

## Historical validation before the runtime fix on 16 December 2026

Flutter analysis passed and 119 Dart files needed no formatting changes. The suites passed 169 Flutter, 12 Node, 92 callable/security, 96 standalone Express and 96 serverless checks. That is 465 executions counting each suite once. The transports repeat scenarios. Both HTTP logs showed successful responses for all 26 documented operations. The callable and standalone suites ran before the transitive dependency pins. The Node and serverless suites passed again after pinning. A clean Node 22.24.0 strict install audited 207 packages with zero reported vulnerabilities and the import smoke rejected preview configuration.

The serverless harness tests Express on local HTTP with emulator identity tokens. Hosted packaging, system variables, real credentials, live IAM, cold starts, stable DNS and the hosted Flutter clients remain unverified. No live deployment or production data test was performed.
