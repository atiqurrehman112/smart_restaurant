import { getAuth } from 'firebase-admin/auth';
import { validId, fail } from './commerce_security.js';

export async function staffActor(db, auth, roles = ['admin', 'waiter', 'kitchen']) {
  const token = auth?.token ?? {};
  if (!validId(auth?.uid)) fail('unauthenticated', 'Sign in first.');
  if (!roles.includes(token.role) || token.email_verified !== true || !validId(token.restaurantId) || !Number.isSafeInteger(token.staffVersion)) {
    fail('permission-denied', 'Verified restaurant staff access is required.');
  }
  const user = { uid: auth.uid, role: token.role, restaurantId: token.restaurantId, version: token.staffVersion };
  await membership(null, db, user);
  return user;
}

// Re-read inside every mutation transaction. Disabling a membership conflicts
// with in-flight writes, rather than relying on a cached token or UI gate.
export async function membership(tx, db, user) {
  const ref = db.doc(`staffMembers/${user.uid}`);
  const value = (await (tx ? tx.get(ref) : ref.get())).data();
  if (!value?.active || value.role !== user.role || value.restaurantId !== user.restaurantId || value.version !== user.version) {
    fail('permission-denied', 'Your staff access changed. Sign in again or contact your administrator.');
  }
  return value;
}

export async function checkAuthAccount(auth) {
  if (!['admin', 'waiter', 'kitchen'].includes(auth?.token?.role)) return;
  const account = await getAuth().getUser(auth.uid);
  if (account.disabled) fail('permission-denied', 'This staff account is disabled.');
}
