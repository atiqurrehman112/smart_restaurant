import { HttpsError } from 'firebase-functions/v2/https';
import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { orderHold, sessionDeadline } from './session_expiry.js';
export const fail = (code, message, reason) => { throw new HttpsError(code, message, reason ? { reason } : undefined); };
export const stamp = () => FieldValue.serverTimestamp();
export const validId = value => typeof value === 'string' && /^[A-Za-z0-9_-]{1,128}$/.test(value)
  && !['__proto__', 'constructor', 'prototype'].includes(value) && !/^__.*__$/.test(value);
export function input(value, fields) {
  if (!value || typeof value !== 'object' || Array.isArray(value) || Object.keys(value).some(k => !fields.includes(k))) fail('invalid-argument', 'Unsupported request fields.');
}
export function actor(auth, admin = false) {
  if (!validId(auth?.uid)) fail('unauthenticated', 'Sign in first.');
  const token = auth.token ?? {};
  if (admin ? token.role !== 'admin' || token.email_verified !== true || !validId(token.restaurantId)
    : (token.role != null && token.role !== 'customer') || (token.email_verified !== true && token.firebase?.sign_in_provider !== 'anonymous')) {
    fail('permission-denied', 'This account cannot perform this operation.');
  }
  return { uid: auth.uid, restaurantId: token.restaurantId };
}
export function text(value, maximum, optional = false) {
  if (typeof value !== 'string' || value.length > maximum || (!optional && !value.trim())) fail('invalid-argument', 'Check the text fields.');
  return value.trim();
}
export function integer(value, maximum, minimum = 0) {
  if (!Number.isSafeInteger(value) || value < minimum || value > maximum) fail('invalid-argument', 'A numeric value is outside the supported range.');
  return value;
}
export function boolean(value) {
  if (typeof value !== 'boolean') fail('invalid-argument', 'Use a valid availability setting.');
  return value;
}
export async function rate(db, uid, operation, maximum, now = Date.now()) {
  await db.runTransaction(async tx => {
    const ref = db.doc(`_operationLimits/${uid}-${operation}`); const old = (await tx.get(ref)).data();
    const same = old && old.windowStart.toMillis() + 60000 > now;
    const count = same ? old.count + 1 : 1;
    if (count > maximum) fail('resource-exhausted', 'Too many requests. Please wait a minute.');
    tx.set(ref, { count, windowStart: Timestamp.fromMillis(same ? old.windowStart.toMillis() : now), expiresAt: Timestamp.fromMillis(now + 300000) });
  });
}
export async function activeSession(tx, db, uid, restaurantId, sessionId, now) {
  const session = (await tx.get(db.doc(`tableSessions/${uid}`))).data();
  if (!session || session.uid !== uid || session.restaurantId !== restaurantId || session.sessionId !== sessionId) fail('failed-precondition', 'Reconnect to the intended table.', 'session-invalid');
  const [restaurantDoc, tableDoc] = await tx.getAll(db.doc(`restaurants/${restaurantId}`), db.doc(`tables/${session.tableId}`));
  const restaurant = restaurantDoc.data(); const table = tableDoc.data();
  const held = await orderHold(tx, db, session, now);
  if (session.status !== 'active' || sessionDeadline(session, held) <= now || !restaurant?.active || !table?.active ||
      table.restaurantId !== restaurantId || table.authVersion !== session.tableVersion || (restaurant.authVersion ?? 1) !== session.restaurantVersion) {
    fail('failed-precondition', 'Your table session is expired, inactive or revoked. Reconnect without deleting your cart.', 'session-invalid');
  }
  return { session, restaurant, table };
}
