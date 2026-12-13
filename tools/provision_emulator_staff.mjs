import { parseArgs } from 'node:util';
import { initializeApp } from 'firebase-admin/app';
import { getFirestore, FieldValue } from 'firebase-admin/firestore';
import { getAuth } from 'firebase-admin/auth';

// Deliberately incapable of provisioning production, even with Admin credentials.
const host = process.env.FIREBASE_AUTH_EMULATOR_HOST;
if (host !== '127.0.0.1:9099' || process.env.FIRESTORE_EMULATOR_HOST !== '127.0.0.1:8085') {
  throw Error('Set FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099. Emulator use is mandatory.');
}
const { values } = parseArgs({ options: {
  email: { type: 'string' }, role: { type: 'string' }, restaurant: { type: 'string' },
} });
if (!['admin', 'waiter', 'kitchen'].includes(values.role) ||
    !/^[a-zA-Z0-9_-]{1,64}$/.test(values.restaurant ?? '') ||
    !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(values.email ?? '') ||
    (process.env.TEST_STAFF_PASSWORD ?? '').length < 8) {
  throw Error('Provide --email, --role admin|waiter|kitchen, --restaurant, and TEST_STAFF_PASSWORD (8+ characters).');
}
const app = initializeApp({ projectId: 'demo-smart-restaurant' });
const auth = getAuth(app);
const user = await auth.createUser({
  email: values.email,
  password: process.env.TEST_STAFF_PASSWORD,
  emailVerified: true,
  displayName: 'Local Test Staff',
});
await auth.setCustomUserClaims(user.uid, { role: values.role, restaurantId: values.restaurant, staffVersion: 1 });
await getFirestore(app).doc(`staffMembers/${user.uid}`).create({ uid: user.uid, displayName: 'Local Test Staff', email: values.email, role: values.role, restaurantId: values.restaurant, active: true, protected: values.role === 'admin', version: 1, createdAt: FieldValue.serverTimestamp(), updatedAt: FieldValue.serverTimestamp() });
console.log(`Created emulator-only ${values.role} account. Sign in with the email and password you provided.`);
