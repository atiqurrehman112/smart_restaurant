import { provisionVerified } from './verified_membership.js';
import { randomBytes } from 'node:crypto';
import { getAuth } from 'firebase-admin/auth';
import { input, text, validId, fail, stamp, rate } from './commerce_security.js';
import { staffActor, membership } from './staff_security.js';

export function createStaffService(db) {
  async function localInvitation(uid, user) {
    const ref = db.doc(`staffMembers/${uid}`);
    let member;
    await db.runTransaction(async tx => {
      await membership(tx, db, user); member = (await tx.get(ref)).data();
      if (!member || member.restaurantId !== user.restaurantId || member.protected || !['waiter', 'kitchen'].includes(member.role)) fail('permission-denied', 'This staff record is protected or belongs to another restaurant.');
    });
    const auth = getAuth();
    await auth.setCustomUserClaims(uid, { role: member.role, restaurantId: member.restaurantId, staffVersion: member.version });
    await auth.updateUser(uid, { disabled: false });
    await db.runTransaction(async tx => {
      await membership(tx, db, user); const current = (await tx.get(ref)).data();
      if (current.version !== member.version) fail('failed-precondition', 'The staff record changed. Refresh and retry.');
      tx.update(ref, { active: true, invitation: 'ready', updatedAt: stamp() });
    });
    // No password or action token leaves this function. Auth emulator email
    // actions are available in the local emulator UI, never a real inbox.
    const response = await fetch(`http://${process.env.FIREBASE_AUTH_EMULATOR_HOST}/identitytoolkit.googleapis.com/v1/accounts:sendOobCode?key=demo-api-key`, {
      method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ requestType: 'PASSWORD_RESET', email: member.email }),
    });
    if (!response.ok) fail('unavailable', 'Staff was created but reset delivery is unavailable. Use the existing forgot-password flow to resend the local email action.');
    return { uid, passwordResetSent: response.ok };
  }
  function emulatorOnly() {
    const pair = { 'demo-smart-restaurant': ['127.0.0.1:9099', '127.0.0.1:8085'], 'demo-smart-restaurant-tests': ['127.0.0.1:9098', '127.0.0.1:8086'] }[process.env.GCLOUD_PROJECT];
    if ((process.env.FUNCTIONS_EMULATOR !== 'true' && process.env.API_MODE !== 'local') || !pair || process.env.FIREBASE_AUTH_EMULATOR_HOST !== pair[0] || process.env.FIRESTORE_EMULATOR_HOST !== pair[1]) fail('failed-precondition', 'Development invitations are emulator-only. Production onboarding is not enabled.');
  }
  return {
    async inviteRestaurantStaff(auth, data) {
      const user = await staffActor(db, auth, ['admin']);
      if (data && Object.hasOwn(data, 'uid')) {
        input(data, ['uid','email','role']);
        await rate(db, user.uid, 'staff-assignment', 10);
        return provisionVerified(db, getAuth(), {actor:user, restaurantId:user.restaurantId,
          uid:data.uid, email:data.email, role:data.role});
      }
      emulatorOnly(); input(data, ['displayName', 'email', 'role']);
      const displayName = text(data.displayName, 80), email = text(data.email, 254).toLowerCase();
      if (!['waiter', 'kitchen'].includes(data.role) || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) fail('invalid-argument', 'Enter a valid staff email and a waiter or kitchen role.');
      await rate(db, user.uid, 'staff-invite', 10);
      const admin = getAuth(); let account;
      try { account = await admin.getUserByEmail(email); }
      catch (error) { if (error.code !== 'auth/user-not-found') throw error; }
      if (account) {
        const existing = (await db.doc(`staffMembers/${account.uid}`).get()).data();
        if (!existing || existing.createdBy !== user.uid || existing.restaurantId !== user.restaurantId || existing.role !== data.role || existing.invitation !== 'pending') fail('already-exists', 'This email already has an account. Existing identities are never converted or reassigned.');
        return localInvitation(account.uid, user);
      }
      account = await admin.createUser({ email, displayName, password: randomBytes(48).toString('base64url'), emailVerified: true, disabled: true });
      const ref = db.doc(`staffMembers/${account.uid}`);
      await db.runTransaction(async tx => {
        await membership(tx, db, user);
        tx.create(ref, { uid: account.uid, displayName, email, role: data.role, restaurantId: user.restaurantId,
          active: false, protected: false, version: 1, invitation: 'pending', createdBy: user.uid, createdAt: stamp(), updatedAt: stamp() });
        tx.create(db.collection('auditLogs').doc(), { actorUid: user.uid, restaurantId: user.restaurantId, targetUid: account.uid, action: 'staff.invited.development', createdAt: stamp() });
      });
      return localInvitation(account.uid, user);
    },
    async setStaffAccess(auth, data) {
      const user = await staffActor(db, auth, ['admin']); input(data, ['uid', 'role', 'active']);
      if (!validId(data.uid) || !['waiter', 'kitchen'].includes(data.role) || typeof data.active !== 'boolean') fail('invalid-argument', 'Select a waiter or kitchen account and its access state.');
      await rate(db, user.uid, 'staff-manage', 30);
      const ref = db.doc(`staffMembers/${data.uid}`);
      const version = await db.runTransaction(async tx => {
        await membership(tx, db, user); const old = (await tx.get(ref)).data();
        if (!old || old.provisioning === 'pending' || old.invitation === 'pending' || old.restaurantId !== user.restaurantId || old.protected || old.role === 'admin' || data.uid === user.uid) fail('permission-denied', 'Administrator/owner accounts and other restaurants are protected.');
        const next = old.version + 1;
        tx.update(ref, { active: false, role: data.role, version: next, updatedAt: stamp() });
        tx.create(db.collection('auditLogs').doc(), { actorUid: user.uid, restaurantId: user.restaurantId, targetUid: data.uid, action: 'staff.access.changed', role: data.role, active: data.active, createdAt: stamp() });
        return next;
      });
      // Membership fails closed before Auth/claims changes. Partial failures can
      // be retried; no rollback can accidentally restore old staff permissions.
      const admin = getAuth();
      await admin.revokeRefreshTokens(data.uid);
      const account = await admin.getUser(data.uid);
      await admin.setCustomUserClaims(data.uid, { ...account.customClaims, role: data.role, restaurantId: user.restaurantId, staffVersion: version });
      await admin.updateUser(data.uid, { disabled: !data.active });
      await db.runTransaction(async tx => {
        await membership(tx, db, user); const current = (await tx.get(ref)).data();
        if (current.version !== version) fail('failed-precondition', 'Staff access changed again. Refresh before retrying.');
        tx.update(ref, { active: data.active, updatedAt: stamp() });
      });
      return { updated: true };
    },
  };
}
