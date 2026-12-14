import { readFile } from 'node:fs/promises';
import { before, after, beforeEach, test } from 'node:test';
import { initializeTestEnvironment, assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { doc, setDoc, getDoc, updateDoc, deleteDoc, getDocs, collection, query, where, limit, serverTimestamp, Timestamp } from 'firebase/firestore';
import { ref, uploadBytes, getBytes } from 'firebase/storage';

const projectId = 'demo-smart-restaurant-tests';
if (process.env.FIRESTORE_EMULATOR_HOST !== '127.0.0.1:8086' ||
    process.env.FIREBASE_STORAGE_EMULATOR_HOST !== '127.0.0.1:9198') {
  throw Error('Run through npm run test:security. Local emulators are mandatory.');
}
let environment;
before(async () => {
  environment = await initializeTestEnvironment({ projectId,
    firestore: { host: '127.0.0.1', port: 8086, rules: await readFile('firestore.rules', 'utf8') },
    storage: { host: '127.0.0.1', port: 9198, rules: await readFile('storage.rules', 'utf8') },
  });
});
beforeEach(async () => environment.clearFirestore());
after(async () => environment?.cleanup());

const user = (uid = 'alice', extra = {}) => environment.authenticatedContext(uid, {
  email: `${uid}@example.test`, email_verified: true,
  firebase: { sign_in_provider: 'password' }, ...extra,
});
const profile = (uid = 'alice', extra = {}) => ({
  uid, displayName: 'Restaurant Customer', email: `${uid}@example.test`,
  createdAt: serverTimestamp(), updatedAt: serverTimestamp(), ...extra,
});
const own = () => doc(user().firestore(), 'users/alice');

test('authenticated owner creates, reads and updates only allowed fields', async () => {
  const reference = own();
  await assertSucceeds(setDoc(reference, profile()));
  await assertSucceeds(getDoc(reference));
  await assertSucceeds(updateDoc(reference, { displayName: 'Updated Name', updatedAt: serverTimestamp() }));
});

test('signed-out clients cannot read or write profiles', async () => {
  await setDoc(own(), profile());
  const reference = doc(environment.unauthenticatedContext().firestore(), 'users/alice');
  await assertFails(getDoc(reference));
  await assertFails(setDoc(reference, profile()));
});

test('cross-user reads, writes, deletes and collection listing are denied', async () => {
  await setDoc(own(), profile());
  const bob = user('bob').firestore();
  const reference = doc(bob, 'users/alice');
  await assertFails(getDoc(reference));
  await assertFails(setDoc(reference, profile()));
  await assertFails(updateDoc(reference, { displayName: 'Attacker', updatedAt: serverTimestamp() }));
  await assertFails(deleteDoc(reference));
  await assertFails(getDocs(collection(user().firestore(), 'users')));
  await assertFails(deleteDoc(own()));
});

test('even verified admin custom claims do not grant access to another profile', async () => {
  await setDoc(own(), profile());
  const staff = user('staff', { role: 'admin', restaurantId: 'local', staffVersion: 1 }).firestore();
  await assertFails(getDoc(doc(staff, 'users/alice')));
  await assertFails(setDoc(doc(staff, 'users/alice'), profile()));
});

test('role, restaurant assignment and arbitrary fields cannot be inserted', async () => {
  for (const extra of [{ role: 'admin' }, { restaurantId: 'local' }, { admin: true }, { permissions: ['all'] }]) {
    await assertFails(setDoc(own(), profile('alice', extra)));
  }
});

test('role escalation and restaurant reassignment cannot be added to existing profiles', async () => {
  await setDoc(own(), profile());
  for (const extra of [{ role: 'admin' }, { restaurantId: 'local' }, { emailVerified: true }]) {
    await assertFails(updateDoc(own(), { ...extra, updatedAt: serverTimestamp() }));
  }
});

test('uid, createdAt and token email cannot be forged or modified', async () => {
  await assertFails(setDoc(own(), profile('alice', { uid: 'bob' })));
  await assertFails(setDoc(own(), profile('alice', { email: 'other@example.test' })));
  await assertFails(setDoc(own(), profile('alice', { createdAt: Timestamp.fromMillis(0) })));
  await setDoc(own(), profile());
  for (const extra of [{ uid: 'bob' }, { createdAt: Timestamp.fromMillis(0) }, { email: 'other@example.test' }]) {
    await assertFails(updateDoc(own(), { ...extra, updatedAt: serverTimestamp() }));
  }
});

test('required fields, names, types and update timestamps are validated', async () => {
  for (const extra of [
    { displayName: '' }, { displayName: '   ' }, { displayName: 'a'.repeat(81) },
    { displayName: 42 }, { updatedAt: Timestamp.fromMillis(0) }, { email: 42 },
  ]) {
    await assertFails(setDoc(own(), profile('alice', extra)));
  }
  const missing = profile(); delete missing.displayName;
  await assertFails(setDoc(own(), missing));
  await setDoc(own(), profile());
  await assertFails(updateDoc(own(), { displayName: 'Missing timestamp' }));
});

test('guest owns only a minimal profile and linking preserves createdAt and uid', async () => {
  const guest = user('guest', { email: null, email_verified: false, firebase: { sign_in_provider: 'anonymous' } });
  const reference = doc(guest.firestore(), 'users/guest');
  await assertSucceeds(setDoc(reference, profile('guest', { email: null, displayName: 'Guest' })));
  const before = (await getDoc(reference)).data();
  await assertFails(setDoc(doc(guest.firestore(), 'users/other'), profile('other')));
  await assertFails(updateDoc(reference, { email: 'fake@example.test', updatedAt: serverTimestamp() }));
  const linked = doc(user('guest', { email_verified: false }).firestore(), 'users/guest');
  await assertSucceeds(updateDoc(linked, { email: 'guest@example.test', displayName: 'Permanent Customer', updatedAt: serverTimestamp() }));
  const after = (await getDoc(linked)).data();
  if (after.uid !== 'guest' || !after.createdAt.isEqual(before.createdAt)) throw Error('Identity changed.');
});

test('unverified users can recover their own profile but cannot access unfinished features', async () => {
  const context = user('new', { email_verified: false });
  await assertSucceeds(setDoc(doc(context.firestore(), 'users/new'), profile('new')));
  await assertFails(getDoc(doc(context.firestore(), 'orders/example')));
});

test('all unfinished collections and profile subcollections stay denied for every role', async () => {
  for (const role of ['customer', 'admin', 'waiter', 'kitchen']) {
    const context = user(role, { role, restaurantId: 'local' });
    for (const path of ['orders/example', 'menus/example', 'payments/example', 'loyalty/example', 'users/customer/private/secret']) {
      await assertFails(getDoc(doc(context.firestore(), path)));
      await assertFails(setDoc(doc(context.firestore(), path), { test: true }));
    }
  }
});

test('Storage denies upload and download for signed-out users, customers and administrators', async () => {
  for (const context of [environment.unauthenticatedContext(), user(), user('staff', { role: 'admin' })]) {
    const object = ref(context.storage(`${projectId}.appspot.com`), 'future/example.txt');
    await assertFails(uploadBytes(object, new Uint8Array([1, 2, 3])));
    await assertFails(getBytes(object));
  }
});

async function tableFixtures() {
  await environment.withSecurityRulesDisabled(async context => {
    const db = context.firestore();
    for (const [path, value] of Object.entries({
      'staffMembers/admin': { active: true, role: 'admin', restaurantId: 'local', version: 1 },
      'restaurants/local': { active: true, name: 'Local' },
      'restaurants/closed': { active: false, name: 'Closed' },
      'tables/one': { restaurantId: 'local', active: true },
      'tables/other': { restaurantId: 'other', active: true },
      'tableSessions/alice': { uid: 'alice', restaurantId: 'local', status: 'active' },
      'tableSessions/bob': { uid: 'bob', restaurantId: 'other', status: 'active' },
      'tableQrReferences/private': { restaurantId: 'local', active: true },
      'auditLogs/event': { restaurantId: 'local', action: 'qr.rotated' },
      '_operationLimits/alice-connect': { count: 1 },
    })) await setDoc(doc(db, path), value);
  });
}
test('restaurant metadata excludes unverified, foreign and stale staff and closed policies', async () => {
  await tableFixtures();
  const local = { role: 'admin', restaurantId: 'local', staffVersion: 1 };
  const admin = user('admin', local).firestore();
  await assertSucceeds(getDoc(doc(admin, 'restaurants/local')));
  for (const context of [user('alice', {email_verified:false}), user('admin', {...local,staffVersion:2}),
    user('staff', {...local,restaurantId:'other'}), user('staff', {role:'unknown'})]) {
    await assertFails(getDoc(doc(context.firestore(), 'restaurants/local')));
  }
  await assertFails(getDoc(doc(user().firestore(), 'restaurants/closed/loyaltySettings/current')));
  await assertSucceeds(getDoc(doc(user().firestore(), 'restaurants/local/loyaltySettings/current')));
});
test('operational lists need both a matching assignment and a bounded query', async () => {
  await tableFixtures();
  const admin = user('admin', {role:'admin',restaurantId:'local',staffVersion:1}).firestore();
  for (const name of ['orders','operationalOrders','staffMembers']) {
    const scoped = query(collection(admin,name),where('restaurantId','==','local'));
    await assertFails(getDocs(scoped));
    await assertFails(getDocs(query(scoped,limit(101))));
    await assertSucceeds(getDocs(query(scoped,limit(100))));
  }
});
test('customers read active restaurants and only their own session metadata', async () => {
  await tableFixtures(); const db = user().firestore();
  await assertSucceeds(getDoc(doc(db, 'restaurants/local')));
  await assertSucceeds(getDoc(doc(db, 'tableSessions/alice')));
  for (const path of ['restaurants/closed', 'tables/one', 'tableSessions/bob', 'auditLogs/event', 'tableQrReferences/private', '_operationLimits/alice-connect']) await assertFails(getDoc(doc(db, path)));
  await assertFails(getDocs(collection(db, 'tableSessions')));
  await assertFails(getDoc(doc(user('alice', { email_verified: false }).firestore(), 'tableSessions/alice')));
  await assertSucceeds(getDoc(doc(user('alice', { email_verified: false, firebase: { sign_in_provider: 'anonymous' } }).firestore(), 'tableSessions/alice')));
});
test('verified admins read only assigned table, session and audit metadata; QR references stay private', async () => {
  await tableFixtures(); const db = user('admin', { role: 'admin', restaurantId: 'local', staffVersion: 1 }).firestore();
  for (const path of ['tables/one', 'tableSessions/alice', 'auditLogs/event']) await assertSucceeds(getDoc(doc(db, path)));
  for (const path of ['tables/other', 'tableSessions/bob', 'tableQrReferences/private']) await assertFails(getDoc(doc(db, path)));
  for (const claims of [{ role: 'admin', restaurantId: 'local', email_verified: false }, { role: 'waiter', restaurantId: 'local' }, { role: 'kitchen', restaurantId: 'local' }]) {
    for (const path of ['tables/one', 'tableSessions/alice', 'auditLogs/event', 'tableQrReferences/private']) await assertFails(getDoc(doc(user('staff', claims).firestore(), path)));
  }
});
test('every role including admin is denied direct protected creates, updates and deletes', async () => {
  await tableFixtures();
  for (const role of ['customer', 'admin', 'waiter', 'kitchen']) {
    const db = user('alice', { role, restaurantId: 'local' }).firestore();
    for (const path of ['restaurants/local', 'tables/one', 'tableSessions/alice', 'tableQrReferences/private', 'auditLogs/event', '_operationLimits/alice-connect']) {
      await assertFails(updateDoc(doc(db, path), { active: true }));
      await assertFails(deleteDoc(doc(db, path)));
      await assertFails(setDoc(doc(db, `${path}-new`), { restaurantId: 'local', uid: 'alice', active: true }));
    }
  }
});
