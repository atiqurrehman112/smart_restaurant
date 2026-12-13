import { parseArgs } from 'node:util';
import { initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';

// Deliberately incapable of provisioning production, even with Admin credentials.
const host = process.env.FIREBASE_AUTH_EMULATOR_HOST;
if (!['127.0.0.1:9099', 'localhost:9099'].includes(host)) {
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
await auth.setCustomUserClaims(user.uid, { role: values.role, restaurantId: values.restaurant });
console.log(`Created emulator-only ${values.role} account. Sign in with the email and password you provided.`);
