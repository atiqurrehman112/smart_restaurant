// Run from the deployed package root or a clean copy of it. No live credentials.
import assert from 'node:assert/strict';
import {generateKeyPairSync} from 'node:crypto';
import {once} from 'node:events';
import {createRequire} from 'node:module';
import {resolve} from 'node:path';
import {pathToFileURL} from 'node:url';

assert.equal(process.features.require_module, false);
Object.assign(process.env, {
  NODE_ENV:'test', API_MODE:'local', GCLOUD_PROJECT:'demo-smart-restaurant-tests',
  FIRESTORE_EMULATOR_HOST:'127.0.0.1:8086', FIREBASE_AUTH_EMULATOR_HOST:'127.0.0.1:9098'
});
const entry = pathToFileURL(resolve('app.js'));
const fromApp = createRequire(entry);
const {getAuth} = fromApp('firebase-admin/auth');
const {default: app} = await import(entry.href);
assert.equal(typeof getAuth().verifyIdToken, 'function');

// Exercise the actual Admin dependency path with an ephemeral public key.
// The fetcher supplies a local fixture and never contacts a JWKS endpoint.
const fromAdmin = createRequire(fromApp.resolve('firebase-admin/auth'));
const jwks = fromAdmin('jwks-rsa');
const {publicKey} = generateKeyPairSync('rsa', {modulusLength:2048});
const key = {...publicKey.export({format:'jwk'}), kid:'local', alg:'RS256'};
const client = jwks({cache:false, fetcher:async () => ({keys:[key]})});
const signingKey = await client.getSigningKey('local');
assert.equal(signingKey.getPublicKey().trim(), publicKey.export({type:'spki',format:'pem'}).trim());
await assert.rejects(client.getSigningKey('unknown'), /Unable to find a signing key/);

const server = app.listen(0,'127.0.0.1');
await once(server,'listening');
try {
  const base = 'http://127.0.0.1:' + server.address().port;
  const response = await fetch(base+'/health');
  assert.equal(response.status,200);
  assert.deepEqual(await response.json(),{ok:true});
  const denied = await fetch(base+'/v1/validateTableSession',{
    method:'POST',headers:{'Content-Type':'application/json'},body:'{"data":{}}'
  });
  assert.equal(denied.status,401);
  console.log('Admin loaded, JWKS matched, health 200, protected route 401');
} finally {
  server.close();
}
