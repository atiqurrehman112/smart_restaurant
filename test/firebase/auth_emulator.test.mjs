import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { test, afterEach } from 'node:test';
import { initializeApp, deleteApp } from 'firebase/app';
import { getAuth, connectAuthEmulator, createUserWithEmailAndPassword, signInWithEmailAndPassword,
  signOut, signInAnonymously, linkWithCredential, EmailAuthProvider, sendEmailVerification,
  applyActionCode, reload, sendPasswordResetEmail, confirmPasswordReset, onAuthStateChanged } from 'firebase/auth';
import { getFirestore, connectFirestoreEmulator, doc, setDoc, getDoc, serverTimestamp } from 'firebase/firestore';
import { initializeApp as initializeAdminApp, deleteApp as deleteAdminApp } from 'firebase-admin/app';
import { getAuth as getAdminAuth } from 'firebase-admin/auth';

const projectId = 'demo-smart-restaurant-tests';
if (process.env.FIREBASE_AUTH_EMULATOR_HOST !== '127.0.0.1:9098' ||
    process.env.FIRESTORE_EMULATOR_HOST !== '127.0.0.1:8086') {
  throw Error('Local emulators required. Use npm run test:security.');
}
const apps = [];
function client() {
  const app = initializeApp({ projectId, apiKey: 'demo-api-key', appId: 'demo-test-app' }, randomUUID());
  apps.push(app);
  const auth = getAuth(app);
  connectAuthEmulator(auth, 'http://127.0.0.1:9098', { disableWarnings: true });
  const db = getFirestore(app); connectFirestoreEmulator(db, '127.0.0.1', 8086);
  return { auth, db };
}
const credentials = () => ({ email: `${randomUUID()}@example.test`, password: randomUUID() });
async function codeFor(email, requestType) {
  const response = await fetch(`http://127.0.0.1:9098/emulator/v1/projects/${projectId}/oobCodes`);
  const data = await response.json();
  const code = data.oobCodes?.findLast(code => code.email === email && code.requestType === requestType);
  assert.ok(code, `Expected ${requestType} email action in the Auth emulator.`);
  return code.oobCode;
}
afterEach(async () => { await Promise.all(apps.splice(0).map(deleteApp)); });

test('real registration, duplicate email, invalid registration, login and logout', async () => {
  const { auth } = client();
  const { email, password } = credentials();
  const result = await createUserWithEmailAndPassword(auth, email, password);
  const uid = result.user.uid;
  assert.equal(result.user.emailVerified, false);
  await signOut(auth);
  await assert.rejects(createUserWithEmailAndPassword(auth, email, password), { code: 'auth/email-already-in-use' });
  await assert.rejects(createUserWithEmailAndPassword(auth, 'invalid-address', password), { code: 'auth/invalid-email' });
  await assert.rejects(createUserWithEmailAndPassword(auth, credentials().email, '123'), { code: 'auth/weak-password' });
  await assert.rejects(signInWithEmailAndPassword(auth, email, 'incorrect-password'));
  await signInWithEmailAndPassword(auth, email, password);
  assert.equal(auth.currentUser.uid, uid);
  await signOut(auth);
  assert.equal(auth.currentUser, null);
});

test('verification email action really verifies the account and refreshes token claims', async () => {
  const { auth } = client();
  const { email, password } = credentials();
  const { user } = await createUserWithEmailAndPassword(auth, email, password);
  await sendEmailVerification(user);
  assert.equal((await user.getIdTokenResult()).claims.email_verified, false);
  await applyActionCode(auth, await codeFor(email, 'VERIFY_EMAIL'));
  await reload(user);
  assert.equal(user.emailVerified, true);
  assert.equal((await user.getIdTokenResult(true)).claims.email_verified, true);
});

test('password reset email action changes the actual password', async () => {
  const { auth } = client();
  const { email, password } = credentials();
  await createUserWithEmailAndPassword(auth, email, password);
  await sendPasswordResetEmail(auth, email);
  const replacement = randomUUID();
  await confirmPasswordReset(auth, await codeFor(email, 'PASSWORD_RESET'), replacement);
  await signOut(auth);
  await assert.rejects(signInWithEmailAndPassword(auth, email, password));
  await signInWithEmailAndPassword(auth, email, replacement);
  assert.equal(auth.currentUser.email, email);
});

test('anonymous linking keeps UID, profile and creation timestamp', async () => {
  const { auth, db } = client();
  const { user } = await signInAnonymously(auth);
  assert.equal(user.isAnonymous, true);
  const reference = doc(db, 'users', user.uid);
  await setDoc(reference, { uid: user.uid, email: null, displayName: 'Guest', createdAt: serverTimestamp(), updatedAt: serverTimestamp() });
  const before = (await getDoc(reference)).data();
  const { email, password } = credentials();
  const result = await linkWithCredential(user, EmailAuthProvider.credential(email, password));
  assert.equal(result.user.uid, user.uid);
  assert.equal(result.user.isAnonymous, false);
  await result.user.getIdToken(true);
  await setDoc(reference, { ...before, email, displayName: 'Linked Customer', updatedAt: serverTimestamp() });
  const after = (await getDoc(reference)).data();
  assert.equal(after.uid, before.uid);
  assert.ok(after.createdAt.isEqual(before.createdAt));
  await signOut(auth);
  await signInWithEmailAndPassword(auth, email, password);
  assert.equal(auth.currentUser.uid, before.uid);
});

test('link collision leaves the guest identity intact', async () => {
  const { auth } = client();
  const { email, password } = credentials();
  await createUserWithEmailAndPassword(auth, email, password);
  await signOut(auth);
  const { user } = await signInAnonymously(auth);
  await assert.rejects(linkWithCredential(user, EmailAuthProvider.credential(email, password)));
  assert.equal(auth.currentUser.uid, user.uid);
  assert.equal(auth.currentUser.isAnonymous, true);
});

test('auth listener supplies the current session and observes logout', async () => {
  const { auth } = client();
  const { email, password } = credentials();
  const { user } = await createUserWithEmailAndPassword(auth, email, password);
  let unsubscribe;
  const restored = await new Promise(resolve => { unsubscribe = onAuthStateChanged(auth, resolve); });
  unsubscribe();
  assert.equal(restored.uid, user.uid);
  const loggedOut = new Promise(resolve => {
    const stop = onAuthStateChanged(auth, account => { if (!account) { stop(); resolve(); } });
  });
  await signOut(auth); await loggedOut;
});

test('staff token claims come from the emulator Admin SDK, never public signup', async () => {
  const { auth } = client();
  const { email, password } = credentials();
  const { user } = await createUserWithEmailAndPassword(auth, email, password);
  assert.equal((await user.getIdTokenResult()).claims.role, undefined);
  const adminApp = initializeAdminApp({ projectId }, randomUUID());
  try {
    const admin = getAdminAuth(adminApp);
    await admin.updateUser(user.uid, { emailVerified: true });
    await admin.setCustomUserClaims(user.uid, { role: 'waiter', restaurantId: 'local-test' });
    await reload(user);
    const token = await user.getIdTokenResult(true);
    assert.equal(token.claims.role, 'waiter');
    assert.equal(token.claims.restaurantId, 'local-test');
    assert.equal(token.claims.email_verified, true);
  } finally { await deleteAdminApp(adminApp); }
});
