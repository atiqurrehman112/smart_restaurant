import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { readFile } from 'node:fs/promises';
import test from 'node:test';

test('Android release configuration has no debug fallback or project key file', async () => {
  const script = await readFile('android/app/build.gradle.kts', 'utf8');
  assert.match(script, /applicationId = "com\.smartrestaurant\.smart_restaurant"/);
  assert.match(script, /signingConfig = signingConfigs.getByName\("release"\)/);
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
      '--build-name=1.0.0', '--build-number=10',
      '--dart-define=FIREBASE_ENV=production',
      '--dart-define=BACKEND=vercel',
      '--dart-define=API_URL=https://smart-restaurant-api-theta.vercel.app',
      '--dart-define=QR_WEB_BASE_URL=https://smart-restaurant-cfc8a.web.app',
      ...(['Arm64', 'Split'].includes(target) ? ['--split-per-abi'] : []),
      ...(target === 'Arm64' ? ['--target-platform=android-arm64'] : []),
    ]);
  }
});
