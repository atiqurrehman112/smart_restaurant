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
  if (!auth?.uid) return; // Each callable rejects missing authentication.
  // A still-valid ID token may outlive the account. Check customers as well
  // as staff before any mutation, including payment-linked rewards.
  try {
    const account = await getAuth().getUser(auth.uid);
    if (account.customClaims?.role && account.customClaims.role !== (auth.token.role ?? 'customer')) {
      fail('permission-denied', 'Sign in again after an account change.');
    }
    if (account.disabled) fail('permission-denied', 'This account is disabled.');
  } catch (error) {
    if (error.code === 'auth/user-not-found') fail('unauthenticated', 'Sign in again.');
    throw error;
  }
}
