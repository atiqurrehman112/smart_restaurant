# Phase 13 | Linux compilation and owner signing

**Version 1.1.1+12** packages the approved application from `cc2e365`.
The build SHA is the release metadata commit on top of that source.
The owner approved one unsigned ARM64 build. Never repeat the branch
creation below for an existing or previously used ref. The original
`ci/phase13-arm64-11` belongs to 1.1.0+11.
The Phase 12 build refs and external signing workflow belong to version
1.0.0+10. Never reuse those refs or change a pinned verifier digest to
make an old wrapper accept a different release. Historical tools remain at
5f94ea6. Use the original owner certificate for updates.

## Cost and approval checklist

1. Check the exact commit and diff on feature/free-cloud-deployment. Confirm
   version code 12 is available. Review the public exposure of the APK.
   Anyone with access to public artifacts may download the unsigned file,
   inspect the bundled client configuration and re-sign a copy. Treat only
   APKs signed with the independently recorded owner fingerprint as official.
2. Confirm [this repository](https://github.com/atiqurrehman112/smart_restaurant)
   is still public and the runner is the standard ubuntu-24.04 image.
   [GitHub Actions billing](https://docs.github.com/en/billing/concepts/product-billing/github-actions)
   lists standard public-repository runners as free. GitHub Free includes
   500 MB of artifact storage. Storage accrues by time across the account.
   Public API checks on 17 December showed zero artifacts in this repository.
   That cannot verify the owner's remaining allowance across other projects.
3. Before **any** build the owner checks personal GitHub Settings → Billing
   and licensing → Usage for Actions storage and accrued usage. Check Budgets
   and alerts for hard spend limits. Require enough included headroom for
   one APK up to 100 MiB retained for one day and no possibility of paid
   overage. Stop if unknown. No larger runner, cache, paid resource or billing
   change is authorized. Check repository Actions settings permit the two
   pinned GitHub-owned actions. Do not weaken organizational policy.
4. Obtain separate approval for the reviewed SHA, public artifact, version,
   and creation of the build-only branch. Do not use a dispatch button.
   GitHub [manual dispatch](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#workflow_dispatch)
   needs the workflow on the default branch for the initial UI run. Leave
   main untouched. The workflow listens only for a push creating
   `ci/phase13-arm64-12`. The job requires this public repository's ID,
   the owner actor ID, an owner trigger, no force/delete and attempt one.
   Feature pushes, pull requests and ordinary branch updates do not build.
   Recreating the branch could trigger another run. Never recreate it or
   force-push. Any retry needs separate review.
5. Only after approval, recheck remote history and verify the build ref is
   absent. The owner initiates the following from the reviewed checkout.
   A push to this separate ref is **outside** the normal feature backup.

```powershell
git fetch origin
if ($LASTEXITCODE) { throw 'Cannot verify origin.' }
$sha = Read-Host 'Approved full commit SHA'
if ($sha -notmatch '^[a-f0-9]{40}$' -or $sha -ne (git rev-parse origin/feature/free-cloud-deployment)) { throw 'Review the exact feature tip.' }
$ref = 'refs/heads/ci/phase13-arm64-12'
$existing = git ls-remote origin $ref
if ($LASTEXITCODE -or $existing) { throw 'Stop and review the build ref.' }
# This push triggers the approved build. Do not run during preparation.
git push origin "${sha}:$ref"
```

## Build isolation

The workflow has contents read only and disables checkout credential
persistence. Only checkout v6.0.3 and upload-artifact v7.0.2 run as actions,
both pinned to commits. One 40-minute Linux job installs SHA-256-pinned
Flutter 3.50.0 (Dart 3.14.0) and Temurin 21.0.13.1+2. Android's preinstalled
SDK manager bootstraps CLI tools 24.0, then the script checks platform 36
revision 2, Build Tools 36.0.0 and NDK 28.2.13676358. Gradle 9.5.0 uses
the distribution checksum in the disposable checkout. AGP 9.3.1, Kotlin
2.4.20 and pubspec.lock stay pinned. The hosted image itself and remote
Maven resolution are not byte-for-byte reproducibility guarantees.

On Flutter 3.50, plain pub get generates a registrant including the
development-only integration test plugin. A release build with --no-pub
would reuse that file even though Gradle excludes the test dependency.
The corrected workflow runs release configuration with --pub first, checks
that the lockfile is unchanged and checks the registrant before compilation.

Flutter uses release AOT, R8, resource shrinking, icon subsetting, ARM64
only and version code 12 without ABI offsets. It uses FIREBASE_ENV=production,
BACKEND=vercel, API_URL=https://smart-restaurant-api-theta.vercel.app and
QR_WEB_BASE_URL=https://smart-restaurant-cfc8a.web.app. The build never
launches the app, runs deployment commands or uses a signing identity.
No GitHub signing secrets, publishing permissions or cloud service account.

Only the compile step sets SMART_RESTAURANT_CI_UNSIGNED=arm64-12. Gradle
checks Linux, hosted runner context, repository, actor, branch, task and
ABI properties. Only that path sets release signing to null. These checks
prevent mistakes, not a malicious runner spoofing environment variables.
The trust boundary is local signing after verification of the approved
source and build provenance. Normal builds still require owner credentials.

## Download and verify before signing

Open GitHub → Actions → Phase 13 unsigned Android ARM64. Verify the owner,
new branch, successful run and full SHA against the approved commit. Download
the single raw APK from Artifacts within one day. Use the **APK SHA-256 in
the job summary**, not a digest supplied beside an untrusted download. A
matching digest verifies transfer integrity, not the trustworthiness of the
compiler. Reject mismatches. Use a private folder outside this repository.

```powershell
$ErrorActionPreference = 'Stop'
$bt = 'C:\Android\Sdk\build-tools\36.0.0'
$sha = Read-Host 'Previously approved full commit SHA'
if ($sha -notmatch '^[a-f0-9]{40}$') { throw 'Invalid revision.' }
$apk = Join-Path $HOME "Downloads\SmartRestaurant-1.1.1-12-arm64-$sha-unsigned.apk"
$hash = Read-Host 'APK SHA-256 from the approved run summary'
.\tools\verify_unsigned_arm64.ps1 -Apk $apk -ExpectedSha256 $hash -BuildTools $bt
if (!$?) { throw 'Stop before alignment.' }
```

The verifier checks size, SHA-256, application ID, 1.1.1+12, non-debuggable
metadata, ARM64 native libraries and the expected unsigned state. It rejects
unexpected signatures. Never install, redistribute or sign an unverified file.

## Separate local signing approval

Use the original owner key and the independently verified public certificate
from the previous signed release. Stop if either is unavailable or mismatched.
The Linux build replaces local AOT compilation. The Windows SDK's zipalign
and apksigner are separate tools. Do not disable security or move the key
to a runner. The old debug certificate is not the release certificate.

Continue from the verified PowerShell session in a trusted private console.
Use a new output directory and enter the keystore password only at the
local apksigner prompt. Never pass a password as an argument or in chat.

```powershell
$out = Join-Path $HOME "SmartRestaurant-release-$sha"
New-Item -ItemType Directory -Path $out -ErrorAction Stop | Out-Null
$aligned = Join-Path $out 'aligned-unsigned.apk'
$signed = Join-Path $out 'SmartRestaurant-1.1.1-12-arm64.apk'
$key = Join-Path $HOME '.smart-restaurant\signing\release.p12'
if ((Get-FileHash $apk -Algorithm SHA256).Hash -ne $hash) { throw 'Download changed.' }
& "$bt\zipalign.exe" -P 16 -v 4 $apk $aligned
if ($LASTEXITCODE) { throw 'Alignment failed.' }
& "$bt\zipalign.exe" -c -P 16 -v 4 $aligned
if ($LASTEXITCODE) { throw 'Alignment check failed.' }
& "$bt\apksigner.bat" sign --ks $key --ks-type PKCS12 --ks-key-alias smart-restaurant-release --out $signed $aligned
if ($LASTEXITCODE) { throw 'Signing failed.' }
& "$bt\zipalign.exe" -c -P 16 -v 4 $signed
if ($LASTEXITCODE) { throw 'Signed alignment check failed.' }
$expected = Read-Host 'Previously recorded public certificate SHA-256 from keytool'
.\tools\verify_android_release.ps1 -Apk $signed -ExpectedSigner $expected -Abi arm64-v8a -BuildTools $bt
if (!$?) { throw 'Reject this file.' }
```

[Alignment](https://developer.android.com/tools/zipalign) precedes
[signing](https://developer.android.com/tools/apksigner). Never change the
signed bytes. Record the new signed file hash separately. Archive alignment
alone does not establish native library compatibility on 16 KiB devices.
Test a clean device with approval. A differently signed debug app cannot
be updated in place. No uninstall, Play upload, Hosting or API deployment
is part of this procedure.
