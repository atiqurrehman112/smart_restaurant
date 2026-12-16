import test from 'node:test';
import assert from 'node:assert/strict';
import {spawnSync} from 'node:child_process';
import {vercelConfig, projectId} from '../functions/cloud_config.js';
import {cloudOptions} from '../functions/runtime.js';

const identity = {
  type:'service_account', project_id:projectId, private_key:'invalid-test-placeholder',
  client_email:'smart-restaurant-api@smart-restaurant-cfc8a.iam.gserviceaccount.com',
  token_uri:'https://oauth2.googleapis.com/token'
};
const env = {
  API_MODE:'vercel', GCLOUD_PROJECT:projectId, WEB_ORIGINS:'https://'+projectId+'.web.app',
  VERCEL:'1', VERCEL_ENV:'production', VERCEL_TARGET_ENV:'production',
  VERCEL_GIT_REPO_OWNER:'atiqurrehman112', VERCEL_GIT_REPO_SLUG:'smart_restaurant',
  VERCEL_GIT_COMMIT_REF:'feature/free-cloud-deployment',
  FIREBASE_SERVICE_ACCOUNT_JSON:JSON.stringify(identity)
};

test('approved Vercel origin and identity still require a valid signing key', () => {
  const config = vercelConfig(env);
  assert.deepEqual(config.origins,[env.WEB_ORIGINS]);
  assert.deepEqual(config.data,identity);
  assert.throws(() => cloudOptions(config), /^Error: Cloud credential unavailable or invalid\.$/);
});

test('refuse previews, forks, other branches, mixed modes and emulators before reading credentials', () => {
  for (const override of [
    {VERCEL:undefined},{VERCEL_ENV:'preview'},{VERCEL_TARGET_ENV:'development'},
    {VERCEL_GIT_REPO_OWNER:'fork'},{VERCEL_GIT_REPO_SLUG:'other'},{VERCEL_GIT_COMMIT_REF:'main'},
    {GCLOUD_PROJECT:'other'},{GOOGLE_CLOUD_PROJECT:'other'},{WEB_ORIGINS:'*'},
    {FIREBASE_AUTH_EMULATOR_HOST:'localhost:9099'},{FIRESTORE_EMULATOR_HOST:'localhost:8085'},
    {API_MODE:'render'},{GOOGLE_APPLICATION_CREDENTIALS:'/etc/secrets/firebase-admin.json'}
  ]) {
    let accessed = false;
    assert.throws(() => vercelConfig({...env,...override,
      get FIREBASE_SERVICE_ACCOUNT_JSON() { accessed = true; return ''; }
    }));
    assert.equal(accessed,false);
  }
});

test('credentials fail closed without echoing malformed JSON or unexpected identity', () => {
  for (const value of [undefined,'sensitive-marker{','null',...[
    {private_key:' '},{type:'authorized_user'},{project_id:'wrong'},
    {token_uri:'https://wrong.invalid'},{client_email:'another@example.invalid'}
  ].map(fields=>JSON.stringify({...identity,...fields}))]) {
    assert.throws(() => vercelConfig({...env,FIREBASE_SERVICE_ACCOUNT_JSON:value}),
      /^Error: Cloud credential unavailable or invalid\.$/);
  }
});

test('serverless export refuses test emulators even on a preview with test flags', () => {
  const result = spawnSync(process.execPath,['functions/app.js'],{
    encoding:'utf8',timeout:15000,env:{...env,VERCEL_ENV:'preview',NODE_ENV:'test',
      API_MODE:'local',GCLOUD_PROJECT:'demo-smart-restaurant-tests',
      FIREBASE_AUTH_EMULATOR_HOST:'127.0.0.1:9098',FIRESTORE_EMULATOR_HOST:'127.0.0.1:8086'}
  });
  assert.equal(result.status,1);
  assert.match(result.stderr,/Local mode unavailable/);
  assert.doesNotMatch(result.stderr+result.stdout,/invalid-test-placeholder/);
});

test('serverless cold start and JWKS work with require(ESM) disabled', () => {
  const result = spawnSync(process.execPath,[
    '--no-experimental-require-module','../test/vercel_runtime_smoke.mjs'
  ], {
    cwd:'functions', encoding:'utf8', timeout:30000,
    env:{SystemRoot:process.env.SystemRoot, PATH:process.env.PATH}
  });
  assert.equal(result.status,0,result.error?.message ?? result.stderr);
  assert.match(result.stdout,/health 200, protected route 401/);
});
