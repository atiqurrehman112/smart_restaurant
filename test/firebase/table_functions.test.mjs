import { before, after, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID, randomBytes } from 'node:crypto';
import { initializeApp as adminApp, deleteApp as deleteAdmin } from 'firebase-admin/app';
import { getAuth as adminAuth } from 'firebase-admin/auth';
import { getFirestore, Timestamp } from 'firebase-admin/firestore';
import { initializeApp, deleteApp } from 'firebase/app';
import { getAuth, connectAuthEmulator, signInAnonymously, signInWithEmailAndPassword, linkWithCredential, EmailAuthProvider } from 'firebase/auth';
import { invoke } from './invoke.mjs';
import { getFunctions, connectFunctionsEmulator } from 'firebase/functions';

const projectId = 'demo-smart-restaurant-tests';
if (process.env.FIRESTORE_EMULATOR_HOST !== '127.0.0.1:8086' || process.env.FIREBASE_AUTH_EMULATOR_HOST !== '127.0.0.1:9098') throw Error('Isolated local emulators required.');
// Client HTTP must never reach production. Admin Firestore uses the mandatory local gRPC endpoint above.
const originalFetch = globalThis.fetch;
let productionAttempts = 0;
globalThis.fetch = (input, options) => {
  const url = new URL(typeof input === 'string' ? input : input.url ?? input);
  if (!['127.0.0.1', 'localhost'].includes(url.hostname)) { productionAttempts++; throw Error('Non-local request blocked.'); }
  return originalFetch(input, options);
};
const admin = adminApp({ projectId }, 'table-test-server');
const db = getFirestore(admin);
const apps = [];
const rid = 'tables-test';
let manager;
async function client({ role, restaurantId = rid, verified = true } = {}) {
  const app = initializeApp({ apiKey: 'demo-key', projectId, appId: 'demo-app' }, randomUUID()); apps.push(app);
  const auth = getAuth(app); connectAuthEmulator(auth, 'http://127.0.0.1:9098', { disableWarnings: true });
  const functions = getFunctions(app, 'us-central1'); connectFunctionsEmulator(functions, '127.0.0.1', 5003);
  if (role) {
    const email = `${randomUUID()}@example.test`; const password = `${randomUUID()}-Test7!`;
    const user = await adminAuth(admin).createUser({ email, password, emailVerified: verified });
    await adminAuth(admin).setCustomUserClaims(user.uid, { role, restaurantId, staffVersion: 1 });
    await db.doc(`staffMembers/${user.uid}`).set({ uid: user.uid, role, restaurantId, active: true, protected: role === 'admin', version: 1, displayName: 'Test staff', email });
    await signInWithEmailAndPassword(auth, email, password);
  } else await signInAnonymously(auth);
  return { auth, uid: auth.currentUser.uid, call: async (name, data = {}) => invoke(functions, name, data) };
}
async function table(owner = manager) {
  const { tableId } = await owner.call('createRestaurantTable', { label: 'Test table', capacity: 4, active: true });
  const { reference } = await owner.call('rotateTableQr', { tableId });
  return { tableId, reference };
}
const connect = (user, reference, extra = {}) => user.call('connectTableSession', { reference, requestId: randomUUID(), ...extra });
const denied = (promise, code) => assert.rejects(promise, error => error.code === `functions/${code}`);
before(async () => {
  await db.doc(`restaurants/${rid}`).set({ name: 'Test restaurant', active: true, authVersion: 1 });
  await db.doc('restaurants/other-rest').set({ name: 'Other restaurant', active: true, authVersion: 1 });
  manager = await client({ role: 'admin' });
});
after(async () => {
  assert.equal(productionAttempts, 0, 'Zero production HTTP attempts');
  globalThis.fetch = originalFetch;
  await Promise.all(apps.map(deleteApp)); await deleteAdmin(admin);
});

test('real callable creates, restores and deduplicates a two-hour guest session without extending it', async () => {
  const t = await table(); const guest = await client();
  const [one, two] = await Promise.all([connect(guest, t.reference), connect(guest, t.reference)]);
  assert.equal(one.status, 'active'); assert.equal(one.session.sessionId, two.session.sessionId);
  assert.equal(one.session.expiresAt, two.session.expiresAt);
  assert.ok(one.session.expiresAt - one.serverNow <= 7200000 && one.session.expiresAt - one.serverNow > 7190000);
  assert.equal((await guest.call('validateTableSession')).session.sessionId, one.session.sessionId);
});
test('multiple diners share a table while each UID has its own session', async () => {
  const t = await table(); const a = await client(); const b = await client();
  const first = await connect(a, t.reference); const second = await connect(b, t.reference);
  assert.notEqual(first.session.sessionId, second.session.sessionId);
  const overview = await manager.call('listRestaurantTables');
  assert.equal(overview.tables.find(v => v.id === t.tableId).activeSessions, 2);
  await denied(b.call('endTableSession', { sessionId: first.session.sessionId }), 'failed-precondition');
  await denied(a.call('validateTableSession', { uid: b.uid }), 'invalid-argument');
});

test('unused session expires after 10 minutes without a poll, valid QR re-entry creates a fresh ID', async () => {
  const t = await table();
  const guest = await client(), other = await client();
  const requestId = randomUUID();
  const first = await connect(guest, t.reference, {requestId});
  const oldId = first.session.sessionId;
  assert.equal(first.session.validUntil - first.serverNow, 600000);
  const ref = db.doc('tableSessions/'+guest.uid);
  const read = () => guest.call('validateTableSession');
  const current = async () => (await manager.call('listRestaurantTables')).tables.find(v => v.id === t.tableId);
  await ref.update({lastActivityAt:Timestamp.fromMillis(Date.now()-540000)});
  const before = (await ref.get()).get('lastActivityAt').toMillis();
  assert.equal((await read()).session.validUntil, before + 600000);
  assert.equal((await connect(guest,t.reference)).session.validUntil, before + 600000);
  assert.equal((await current()).activeSessions,1);
  await ref.update({lastActivityAt:Timestamp.fromMillis(Date.now()-600000)});
  assert.equal((await current()).activeSessions,0);
  assert.equal((await ref.get()).get('status'),'active');
  assert.equal((await guest.call('validateTableSession',{sessionId:oldId,hasCart:true})).status,'expired');
  assert.equal((await ref.get()).get('status'),'expired');
  await denied(connect(guest,t.reference,{requestId}),'failed-precondition');
  const next = await connect(guest,t.reference,{hasCart:true});
  assert.notEqual(next.session.sessionId,oldId);
  assert.equal(next.session.validUntil-next.serverNow,900000);
  assert.equal(next.resumed,false);
  await denied(guest.call('validateTableSession',{sessionId:oldId,hasCart:false}),'failed-precondition');
  await denied(other.call('validateTableSession',{sessionId:next.session.sessionId,hasCart:true}),'failed-precondition');
  await denied(guest.call('endTableSession',{sessionId:oldId}),'failed-precondition');
  assert.equal((await current()).activeSessions,1);
  await manager.call('rotateTableQr',{tableId:t.tableId});
  await denied(connect(guest,t.reference),'not-found');
  assert.equal((await current()).activeSessions,0);
});

test('cart activity changes the idle window without changing the security cap', async () => {
  const t = await table(), guest = await client(), second = await client();
  const first = await connect(guest,t.reference);
  const sessionId = first.session.sessionId;
  const touch = hasCart => guest.call('validateTableSession',{sessionId,hasCart});
  await connect(second,t.reference);
  const ref = db.doc('tableSessions/'+guest.uid);
  for (const payload of [{sessionId}, {sessionId,hasCart:1}, {sessionId,hasCart:true,lastActivityAt:Date.now()}]) {
    await denied(guest.call('validateTableSession',payload),'invalid-argument');
  }
  const cart = await touch(true);
  assert.equal(cart.session.validUntil-cart.serverNow,900000);
  assert.equal(cart.session.expiresAt,first.session.expiresAt);
  await ref.update({lastActivityAt:Timestamp.fromMillis(Date.now()-840000)});
  assert.equal((await guest.call('validateTableSession')).status,'active');
  const cleared = await touch(false);
  assert.equal(cleared.session.validUntil-cleared.serverNow,600000);
  await touch(true);
  await ref.update({lastActivityAt:Timestamp.fromMillis(Date.now()-900000)});
  assert.equal((await touch(true)).status,'expired');
  assert.equal((await second.call('validateTableSession')).status,'active');
  const overview = await manager.call('listRestaurantTables');
  assert.equal(overview.tables.find(v => v.id===t.tableId).activeSessions,1);
  await db.doc('tableSessions/'+second.uid).update({expiresAt:Timestamp.fromMillis(Date.now()+30000)});
  const last = await second.call('validateTableSession');
  assert.equal(last.session.validUntil,last.session.expiresAt);
});
test('unknown, malformed and revoked references fail safely; rotation immediately revokes sessions', async () => {
  const t = await table(); const guest = await client(); await connect(guest, t.reference);
  await denied(connect(guest, 'https://evil.example'), 'invalid-argument');
  await denied(connect(guest, randomBytes(32).toString('base64url')), 'not-found');
  const next = await manager.call('rotateTableQr', { tableId: t.tableId });
  await denied(connect(guest, t.reference), 'not-found');
  assert.equal((await guest.call('validateTableSession')).status, 'revoked');
  assert.equal((await connect(guest, next.reference)).status, 'active');
  const refs = await db.collection('tableQrReferences').where('tableId', '==', t.tableId).get();
  assert.ok(refs.docs.every(d => !JSON.stringify(d.data()).includes(next.reference)));
});
test('table deactivation prevents new sessions and reactivation cannot revive old authorizations', async () => {
  const t = await table(); const guest = await client(); await connect(guest, t.reference);
  await manager.call('updateRestaurantTable', { tableId: t.tableId, label: 'Closed', capacity: 4, active: false });
  assert.equal((await guest.call('validateTableSession')).status, 'inactive');
  await denied(connect(await client(), t.reference), 'failed-precondition');
  await manager.call('updateRestaurantTable', { tableId: t.tableId, label: 'Reopened', capacity: 4, active: true });
  assert.equal((await guest.call('validateTableSession')).status, 'revoked');
  await denied(connect(guest, t.reference), 'not-found');
});
test('inactive restaurants and server expiry are enforced at each operation', async () => {
  const other = await client({ role: 'admin', restaurantId: 'other-rest' }); const t = await table(other); const guest = await client();
  await connect(guest, t.reference);
  await db.doc('restaurants/other-rest').update({ active: false });
  assert.equal((await guest.call('validateTableSession')).status, 'inactive');
  await denied(connect(await client(), t.reference), 'failed-precondition');
  await db.doc('restaurants/other-rest').update({ active: true, authVersion: 2 });
  assert.equal((await guest.call('validateTableSession')).status, 'revoked');
  const active = await table(); await connect(guest, active.reference);
  await db.doc(`tableSessions/${guest.uid}`).update({ expiresAt: Timestamp.fromMillis(Date.now() - 1) });
  assert.equal((await guest.call('validateTableSession')).status, 'expired');
});
test('switching requires explicit current-session confirmation and stale switches fail closed', async () => {
  const one = await table(); const two = await table(); const three = await table(); const guest = await client();
  const current = await connect(guest, one.reference);
  await assert.rejects(connect(guest, two.reference), error => error.details?.reason === 'switch-required');
  const next = await connect(guest, two.reference, { replaceSessionId: current.session.sessionId });
  assert.equal(next.session.tableId, two.tableId);
  await assert.rejects(connect(guest, three.reference, { replaceSessionId: current.session.sessionId }), error => error.details?.reason === 'switch-required');
});
test('only verified restaurant admins manage tables; clients cannot supply privileges or cross restaurants', async () => {
  const t = await table();
  for (const role of ['customer', 'waiter', 'kitchen']) {
    const user = await client({ role });
    await denied(user.call('createRestaurantTable', { label: 'Denied', capacity: 4, active: true }), 'permission-denied');
    await denied(user.call('rotateTableQr', { tableId: t.tableId }), 'permission-denied');
    if (role !== 'customer') await denied(connect(user, t.reference), 'permission-denied');
  }
  await denied((await client({ role: 'admin', verified: false })).call('listRestaurantTables'), 'permission-denied');
  const other = await client({ role: 'admin', restaurantId: 'other-rest' });
  await denied(other.call('rotateTableQr', { tableId: t.tableId }), 'permission-denied');
  await denied(manager.call('createRestaurantTable', { label: 'Spoof', capacity: 4, active: true, restaurantId: 'other-rest' }), 'invalid-argument');
  assert.ok((await other.call('listRestaurantTables')).tables.every(v => v.restaurantId === 'other-rest'));
});
test('admin revocation is scoped, audited and cannot close a replacement session using a stale ID', async () => {
  const t = await table(); const guest = await client(); const current = await connect(guest, t.reference);
  const other = await client({ role: 'admin', restaurantId: 'other-rest' });
  await denied(other.call('revokeTableSession', { uid: guest.uid, sessionId: current.session.sessionId }), 'permission-denied');
  await manager.call('revokeTableSession', { uid: guest.uid, sessionId: current.session.sessionId });
  assert.equal((await guest.call('validateTableSession')).status, 'revoked');
  const renewed = await connect(guest, t.reference);
  await denied(manager.call('revokeTableSession', { uid: guest.uid, sessionId: current.session.sessionId }), 'failed-precondition');
  await guest.call('endTableSession', { sessionId: renewed.session.sessionId });
  assert.equal((await guest.call('validateTableSession')).status, 'disconnected');
  const audit = await db.collection('auditLogs').where('action', '==', 'session.revoked').get();
  assert.ok(audit.docs.some(d => d.data().sessionId === current.session.sessionId));
  assert.ok(audit.docs.every(d => !JSON.stringify(d.data()).includes(t.reference)));
});
test('guest linking keeps UID and its session; unverified linked account cannot access sessions until verified', async () => {
  const t = await table(); const guest = await client(); await connect(guest, t.reference);
  const email = `${randomUUID()}@example.test`;
  await linkWithCredential(guest.auth.currentUser, EmailAuthProvider.credential(email, `${randomUUID()}!A7`));
  assert.equal(guest.auth.currentUser.uid, guest.uid);
  await guest.auth.currentUser.getIdToken(true);
  await denied(guest.call('validateTableSession'), 'permission-denied');
  await adminAuth(admin).updateUser(guest.uid, { emailVerified: true });
  await guest.auth.currentUser.getIdToken(true);
  assert.equal((await guest.call('validateTableSession')).status, 'active');
});
test('invalid table fields and request floods are rejected with bounded responses', async () => {
  const owner = await client({ role: 'admin' });
  for (const capacity of [0, 21, 1.5, '4']) await denied(owner.call('createRestaurantTable', { label: 'Bad', capacity, active: true }), 'invalid-argument');
  const guest = await client(); const reference = randomBytes(32).toString('base64url');
  for (let i = 0; i < 20; i++) await denied(connect(guest, reference), 'not-found');
  await denied(connect(guest, reference), 'resource-exhausted');
});
