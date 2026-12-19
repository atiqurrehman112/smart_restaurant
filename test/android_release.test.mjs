import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { readFile } from 'node:fs/promises';
import test from 'node:test';

test('Android release configuration has no debug fallback or project key file', async () => {
  const script = await readFile('android/app/build.gradle.kts', 'utf8');
  assert.match(script, /applicationId = "com\.smartrestaurant\.smart_restaurant"/);
  assert.match(script, /signingConfig = if \(unsignedCi\) null else signingConfigs.getByName\("release"\)/);
  assert.doesNotMatch(script, /signingConfigs.*debug|file\("key\.properties"\)/i);
  assert.match(script, /isMinifyEnabled = true/);
  assert.match(script, /isShrinkResources = true/);
});

test('Windows release plans use only approved origins and architectures', {
  skip: process.platform !== 'win32',
}, () => {
  for (const target of ['Universal', 'Arm64', 'Split', 'Bundle']) {
    const plan = execFileSync('powershell.exe', [
      '-NoProfile', '-NonInteractive', '-File', 'tools/build_android_release.ps1',
      '-Target', target, '-Plan',
    ], { encoding: 'utf8' }).trim().split(/\s+/);
    assert.deepEqual(plan, [
      'flutter', 'build', target === 'Bundle' ? 'appbundle' : 'apk',
      '--release', '--no-pub', '--tree-shake-icons',
      '--build-name=1.1.1', '--build-number=12',
      '--dart-define=FIREBASE_ENV=production',
      '--dart-define=BACKEND=vercel',
      '--dart-define=API_URL=https://smart-restaurant-api-theta.vercel.app',
      '--dart-define=QR_WEB_BASE_URL=https://smart-restaurant-cfc8a.web.app',
      ...(['Arm64', 'Split'].includes(target) ? ['--split-per-abi'] : []),
      ...(target === 'Arm64' ? ['--target-platform=android-arm64'] : []),
    ]);
  }
});

test('unsigned workflow is restricted to a new owner build branch and one APK', async () => {
  const workflow = await readFile('.github/workflows/phase13-arm64.yml', 'utf8');
  const gradle = await readFile('android/app/build.gradle.kts', 'utf8');
  assert.match(workflow, /branches: \[ci\/phase13-arm64-12\]/);
  assert.match(workflow, /SMART_RESTAURANT_CI_UNSIGNED: arm64-12/);
  assert.match(gradle, /unsignedRequest == "arm64-12"/);
  assert.match(workflow, /github\.event\.created && !github\.event\.deleted/);
  assert.match(workflow, /github\.event\.repository\.visibility == 'public'/);
  assert.match(workflow, /github\.actor_id == '234456683'/);
  assert.match(workflow, /github\.repository_id == '1494229687'/);
  assert.match(workflow, /github\.run_attempt == 1/);
  assert.match(workflow, /permissions:\s+contents: read/);
  assert.match(workflow, /runs-on: ubuntu-24\.04/);
  assert.match(workflow, /persist-credentials: false/);
  assert.doesNotMatch(workflow, /workflow_dispatch|pull_request|secrets\.|: write|\.p12|deploy|publish/);
  const actions = [...workflow.matchAll(/uses: (\S+)/g)].map(match => match[1]);
  assert.deepEqual(actions, [
    'actions/checkout@df4cb1c069e1874edd31b4311f1884172cec0e10',
    'actions/upload-artifact@cf430e030ddbb5b0abf93d22962f4752f3646cd9',
  ]);
  assert.match(workflow, /retention-days: 1/);
  assert.match(workflow, /path: SmartRestaurant-1\.1\.1-12-arm64-\$\{\{ github\.sha \}\}-unsigned\.apk/);
  assert.match(workflow, /--target-platform=android-arm64 --split-per-abi/);
  assert.match(gradle, /tasksRequested == listOf\("assembleRelease"\)/);
  assert.match(gradle, /"GITHUB_REF" to "refs\/heads\/ci\/phase13-arm64-12"/);
  assert.match(gradle, /"RUNNER_ENVIRONMENT" to "github-hosted"/);
  assert.match(gradle, /!providers.environmentVariable\("SMART_RESTAURANT_SIGNING_PASSWORD"\).isPresent/);
  const local = await readFile('tools/build_android_release.ps1', 'utf8');
  for (const flag of local.match(/--(?:build-name|build-number|dart-define)=[^']+/g)) {
    assert.ok(workflow.includes(flag), flag);
  }
});

test('locked dependency resolution is followed by release plugin generation before compilation', () => {
  return readFile('.github/workflows/phase13-arm64.yml', 'utf8').then(workflow => {
    const locked = workflow.indexOf('flutter pub get --enforce-lockfile');
    const configure = workflow.indexOf('flutter build apk --release --config-only --pub');
    const check = workflow.indexOf("grep -q 'IntegrationTestPlugin'");
    const build = workflow.indexOf('flutter build apk --release --no-pub');
    assert.ok(locked >= 0 && locked < configure && configure < check && check < build);
    assert.match(workflow.slice(configure, build), /git diff --exit-code -- pubspec\.lock/);
  });
});

test('Phase 13 metadata and both APK verifiers require the same version', async () => {
  assert.match(await readFile('pubspec.yaml', 'utf8'), /^version: 1\.1\.1\+12$/m);
  for (const name of ['verify_unsigned_arm64','verify_android_release']) {
    const script = await readFile('tools/'+name+'.ps1','utf8');
    assert.ok(script.includes("versionCode='12' versionName='1\\.1\\.1'"));
  }
});
