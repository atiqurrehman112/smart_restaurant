import { test } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';

test('Functions emulator startup rejects production projects, endpoints and mismatched test ports', () => {
  for (const overrides of [
    { GCLOUD_PROJECT: 'smart-restaurant-cfc8a' },
    { FIRESTORE_EMULATOR_HOST: 'firestore.googleapis.com:443' },
    { FIREBASE_AUTH_EMULATOR_HOST: '' },
    { FIRESTORE_EMULATOR_HOST: '127.0.0.1:8085', FIREBASE_AUTH_EMULATOR_HOST: '127.0.0.1:9099' },
  ]) {
    const result = spawnSync(process.execPath, ['--input-type=module', '-e', "import('./functions/index.js')"], {
      cwd: process.cwd(), windowsHide: true, timeout: 20000, encoding: 'utf8',
      env: { ...process.env, FUNCTIONS_EMULATOR: 'true', GCLOUD_PROJECT: 'demo-smart-restaurant-tests',
        FIRESTORE_EMULATOR_HOST: '127.0.0.1:8086', FIREBASE_AUTH_EMULATOR_HOST: '127.0.0.1:9098',
        TABLE_EMULATOR_LINK: 'existing-development-suite', ...overrides },
    });
    assert.equal(result.status, 1);
    assert.ok(result.stderr.includes('explicit demo project and matching local'), 'Startup must reject configuration before initializing Admin services.');
  }
});
