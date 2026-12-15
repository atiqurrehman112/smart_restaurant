import { randomUUID } from 'node:crypto';
import { fail, stamp, validId } from './commerce_security.js';
import { membership } from './staff_security.js';

function unavailable() {
  // Do not disclose whether a UID, email or another restaurant exists.
  fail('failed-precondition', 'Account unavailable. Check the verified identity and membership.');
}

async function identity(auth, uid, email) {
  let account;
  try { account = await auth.getUser(uid); }
  catch (error) {
    if (error.code === 'auth/user-not-found') unavailable();
    throw error;
  }
  if (account.disabled || !account.emailVerified || !account.email ||
      account.email.toLowerCase() !== email.toLowerCase()) unavailable();
  return account;
}

function checkClaims(account, role, restaurantId, reserved) {
  const claims = account.customClaims ?? {};
  if (reserved && claims.role === role && claims.restaurantId === restaurantId && claims.staffVersion === 1) return;
  if ((claims.role != null && claims.role !== 'customer') ||
      claims.restaurantId != null || claims.staffVersion != null || claims.admin || claims.owner) unavailable();
}

// Only the offline owner tool may omit actor. The HTTP and callable service
// always supplies a verified admin and cannot pass an administrator role.
export async function provisionVerified(db, auth, {uid, email, role, restaurantId, actor, dryRun = false}) {
  const bootstrap = !actor;
  if (!validId(uid) || !validId(restaurantId) || typeof email !== 'string' || !email || email.length > 254 ||
      (bootstrap ? role !== 'admin' : actor.role !== 'admin' || actor.restaurantId !== restaurantId ||
        actor.uid === uid || !['waiter','kitchen'].includes(role))) {
    fail('permission-denied', 'This assignment is not permitted.');
  }
  const account = await identity(auth, uid, email);
  const ref = db.doc('staffMembers/' + uid);
  const root = db.doc('restaurants/' + restaurantId);
  const owner = db.doc('_initialAdmins/' + restaurantId);
  const actorUid = actor?.uid ?? 'owner-cli';
  const attempt = randomUUID();
  const audit = {actorUid, targetUid:uid, restaurantId, role};
  const allowed = async tx => {
    if (actor) await membership(tx, db, actor);
    if ((await tx.get(root)).data()?.active !== true) unavailable();
  };
  const state = await db.runTransaction(async tx => {
    await allowed(tx);
    const existing = (await tx.get(ref)).data();
    if (bootstrap) {
      const marker = (await tx.get(owner)).data();
      if (marker ? marker.uid !== uid : existing) unavailable();
      if (!marker) {
        const admins = await tx.get(db.collection('staffMembers')
          .where('restaurantId','==',restaurantId).where('role','==','admin').limit(1));
        if (!admins.empty) unavailable();
        if (!dryRun) tx.create(owner,{uid,createdAt:stamp()});
      }
    }
    if (existing) {
      if (existing.uid !== uid || existing.email !== account.email || existing.role !== role ||
          existing.restaurantId !== restaurantId || existing.protected !== bootstrap ||
          existing.createdBy !== actorUid || existing.version !== 1) unavailable();
      if (existing.provisioning === 'complete' && existing.active) {
        const claims = account.customClaims;
        if (claims?.role !== role || claims.restaurantId !== restaurantId || claims.staffVersion !== 1) unavailable();
        return 'unchanged';
      }
      if (existing.active || existing.provisioning !== 'pending' ||
          existing.reservedAt.toMillis() + 120000 > Date.now()) unavailable();
    }
    checkClaims(account, role, restaurantId, !!existing);
    if (dryRun) return 'would-assign';
    const lock = {attempt, reservedAt:stamp(), provisioning:'pending'};
    if (existing) tx.update(ref, lock);
    else tx.create(ref,{uid, email:account.email, displayName:account.displayName || account.email,
      role, restaurantId, protected:bootstrap, active:false, version:1, createdBy:actorUid,
      createdAt:stamp(),updatedAt:stamp(),...lock});
    tx.create(db.collection('auditLogs').doc(),{...audit,action:'staff.assignment.reserved',createdAt:stamp()});
    return 'reserved';
  });
  if (state !== 'reserved') return {state};

  // Auth cannot participate in a Firestore transaction. Keep access disabled
  // until both stores agree, and allow the identical request to resume later.
  const current = await identity(auth, uid, email);
  checkClaims(current, role, restaurantId, true);
  await auth.revokeRefreshTokens(uid);
  await auth.setCustomUserClaims(uid,{...current.customClaims,role,restaurantId,staffVersion:1});
  const confirmed = await identity(auth, uid, email);
  const claims = confirmed.customClaims;
  if (claims?.role !== role || claims.restaurantId !== restaurantId || claims.staffVersion !== 1) unavailable();
  await db.runTransaction(async tx => {
    await allowed(tx);
    const member = (await tx.get(ref)).data();
    if (member?.attempt !== attempt || member.version !== 1 || member.active ||
        member.role !== role || member.restaurantId !== restaurantId || member.provisioning !== 'pending') unavailable();
    tx.update(ref,{active:true,provisioning:'complete',updatedAt:stamp()});
    tx.create(db.collection('auditLogs').doc(),{...audit,action:'staff.assignment.completed',createdAt:stamp()});
  });
  return {state:'assigned'};
}
