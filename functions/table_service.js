import { staffActor, membership } from './staff_security.js';
import { holdsSession, openStatuses, orderHold, sessionDeadline } from './session_expiry.js';
import { createHash, randomBytes, randomUUID } from 'node:crypto';
import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/v2/https';

const fail = (code, message, details) => { throw new HttpsError(code, message, details); };
const stamp = () => FieldValue.serverTimestamp();
const validId = value => typeof value === 'string' && /^[A-Za-z0-9_-]{1,128}$/.test(value);
export const hashReference = reference => createHash('sha256').update(reference).digest('hex');

function input(data, allowed) {
  if (!data || typeof data !== 'object' || Array.isArray(data) || Object.keys(data).some(key => !allowed.includes(key))) {
    fail('invalid-argument', 'Unsupported table request.');
  }
  return data;
}
function actor(context, admin = false) {
  if (!context?.uid || !validId(context.uid)) fail('unauthenticated', 'Please sign in first.');
  const token = context.token ?? {};
  if (admin) {
    if (token.role !== 'admin' || token.email_verified !== true || !validId(token.restaurantId)) {
      fail('permission-denied', 'Restaurant administrator access is required.');
    }
  } else if ((token.role != null && token.role !== 'customer') ||
      (token.email_verified !== true && token.firebase?.sign_in_provider !== 'anonymous')) {
    fail('permission-denied', 'Use a verified customer account or continue as a guest.');
  }
  return { uid: context.uid, restaurantId: token.restaurantId };
}
function tableInput(data) {
  if (typeof data.label !== 'string' || !data.label.trim() || data.label.trim().length > 40 ||
      !Number.isInteger(data.capacity) || data.capacity < 1 || data.capacity > 20 ||
      typeof data.active !== 'boolean') fail('invalid-argument', 'Enter a table label, capacity from 1 to 20 and active state.');
}

// All security decisions use this service's server clock, never client timestamps.
export function createTableService(db, { clock = Date.now, durationMinutes = 120 } = {}) {
  if (!Number.isInteger(durationMinutes) || durationMinutes < 1 || durationMinutes > 240) throw Error('Invalid server session duration.');
  const restaurantRef = id => db.collection('restaurants').doc(id);
  const tableRef = id => db.collection('tables').doc(id);
  const sessionRef = uid => db.collection('tableSessions').doc(uid);
  const audit = (tx, user, action, tableId, sessionId = null) => tx.set(db.collection('auditLogs').doc(), {
    actorUid: user.uid, restaurantId: user.restaurantId, action, tableId, sessionId, createdAt: stamp(),
  });
  async function rate(user, operation, maximum) {
    const ref = db.collection('_operationLimits').doc(`${user.uid}-${operation}`);
    await db.runTransaction(async tx => {
      const snapshot = await tx.get(ref);
      const now = clock();
      const old = snapshot.data();
      const sameWindow = old && old.windowStart.toMillis() + 60000 > now;
      const count = sameWindow ? old.count + 1 : 1;
      if (count > maximum) fail('resource-exhausted', 'Too many table requests. Wait a minute and try again.');
      tx.set(ref, { count, windowStart: Timestamp.fromMillis(sameWindow ? old.windowStart.toMillis() : now),
        expiresAt: Timestamp.fromMillis(now + 300000) });
    });
  }
  function status(session, restaurant, table, now, held) {
    if (!session) return 'disconnected';
    if (session.status === 'expired') return 'expired';
    if (session.status !== 'active') return session.status === 'ended' ? 'disconnected' : 'revoked';
    if (sessionDeadline(session, held) <= now) return 'expired';
    if (!restaurant?.active || !table?.active) return 'inactive';
    if (table.restaurantId !== session.restaurantId || table.authVersion !== session.tableVersion ||
        (restaurant.authVersion ?? 1) !== session.restaurantVersion) return 'revoked';
    return 'active';
  }
  function publicSession(session, restaurant, table, now, held = false) {
    return { status: status(session, restaurant, table, now, held), serverNow: now,
      session: session ? { sessionId: session.sessionId, uid: session.uid,
        restaurantId: session.restaurantId, restaurantName: restaurant?.name ?? session.restaurantName,
        tableId: session.tableId, tableLabel: table?.label ?? session.tableLabel,
        validUntil: sessionDeadline(session, held),
        expiresAt: session.expiresAt.toMillis(), createdAt: session.startedAt.toMillis() } : null };
  }
  async function related(tx, session) {
    if (!session) return [null, null];
    const [restaurant, table] = await tx.getAll(restaurantRef(session.restaurantId), tableRef(session.tableId));
    return [restaurant.data(), table.data()];
  }
  async function adminTable(tx, user, id) {
    if (!validId(id)) fail('invalid-argument', 'Choose a valid table.');
    const table = (await tx.get(tableRef(id))).data();
    if (!table || table.restaurantId !== user.restaurantId) fail('permission-denied', 'This table is not assigned to your restaurant.');
    return table;
  }

  return {
    async createRestaurantTable(context, data) {
      const user = await staffActor(db, context, ['admin']); input(data, ['label', 'capacity', 'active']); tableInput(data);
      await rate(user, 'manage', 40);
      const id = `table-${randomUUID()}`;
      await db.runTransaction(async tx => {
        if (user.role) await membership(tx, db, user);
        const restaurant = (await tx.get(restaurantRef(user.restaurantId))).data();
        if (!restaurant?.active) fail('failed-precondition', 'The restaurant is inactive or unavailable.');
        tx.create(tableRef(id), { id, restaurantId: user.restaurantId, label: data.label.trim(),
          capacity: data.capacity, active: data.active, authVersion: 1, qrHash: null, createdAt: stamp(), updatedAt: stamp() });
        audit(tx, user, 'table.created', id);
      });
      return { tableId: id };
    },
    async updateRestaurantTable(context, data) {
      const user = await staffActor(db, context, ['admin']); input(data, ['tableId', 'label', 'capacity', 'active']); tableInput(data);
      await rate(user, 'manage', 40);
      await db.runTransaction(async tx => {
        if (user.role) await membership(tx, db, user);
        const table = await adminTable(tx, user, data.tableId);
        tx.update(tableRef(data.tableId), { label: data.label.trim(), capacity: data.capacity, active: data.active,
          authVersion: table.authVersion + (table.active === data.active ? 0 : 1), updatedAt: stamp() });
        audit(tx, user, 'table.updated', data.tableId);
      });
      return { updated: true };
    },
    async rotateTableQr(context, data) {
      const user = await staffActor(db, context, ['admin']); input(data, ['tableId']); await rate(user, 'manage', 40);
      const reference = randomBytes(32).toString('base64url');
      const hash = hashReference(reference);
      const version = await db.runTransaction(async tx => {
        if (user.role) await membership(tx, db, user);
        const table = await adminTable(tx, user, data.tableId);
        const restaurant = (await tx.get(restaurantRef(user.restaurantId))).data();
        if (!table.active || !restaurant?.active) fail('failed-precondition', 'Activate the restaurant and table before generating a QR.');
        if (table.qrHash) tx.update(db.collection('tableQrReferences').doc(table.qrHash), { active: false, revokedAt: stamp() });
        const next = table.authVersion + 1;
        tx.create(db.collection('tableQrReferences').doc(hash), { restaurantId: user.restaurantId,
          tableId: data.tableId, version: next, active: true, createdAt: stamp(), revokedAt: null });
        tx.update(tableRef(data.tableId), { qrHash: hash, authVersion: next, updatedAt: stamp() });
        audit(tx, user, 'qr.rotated', data.tableId);
        return next;
      });
      // Returned once to the authorized admin, never stored as plaintext or logged.
      return { reference, tableId: data.tableId, version };
    },
    async connectTableSession(context, data) {
      const user = actor(context); input(data, ['reference', 'replaceSessionId', 'requestId', 'hasCart']);
      if (typeof data.reference !== 'string' || !/^[A-Za-z0-9_-]{43}$/.test(data.reference) ||
          (data.hasCart !== undefined && typeof data.hasCart !== 'boolean') ||
          !validId(data.requestId) || (data.replaceSessionId != null && !validId(data.replaceSessionId))) {
        fail('invalid-argument', 'This is not a valid table QR reference.');
      }
      await rate(user, 'connect', 20);
      const hash = hashReference(data.reference);
      return db.runTransaction(async tx => {
        const qr = (await tx.get(db.collection('tableQrReferences').doc(hash))).data();
        if (!qr?.active) fail('not-found', 'This QR reference is invalid or has been revoked.');
        const [restaurantDoc, tableDoc, oldDoc] = await tx.getAll(restaurantRef(qr.restaurantId), tableRef(qr.tableId), sessionRef(user.uid));
        const restaurant = restaurantDoc.data(); const table = tableDoc.data(); const old = oldDoc.data();
        const [oldRestaurant, oldTable] = old ? await related(tx, old) : [null, null];
        const now = clock();
        if (!restaurant?.active || !table?.active) fail('failed-precondition', 'This restaurant or table is inactive.');
        if (table.restaurantId !== qr.restaurantId || table.authVersion !== qr.version || table.qrHash !== hash) {
          fail('not-found', 'This QR reference is invalid or has been revoked.');
        }
        const held = await orderHold(tx, db, old, now);
        if (status(old, oldRestaurant, oldTable, now, held) === 'active') {
          if (old.tableId === qr.tableId && old.restaurantId === qr.restaurantId) {
            return { ...publicSession(old, restaurant, table, now, held), resumed: true };
          }
          if (data.replaceSessionId !== old.sessionId) fail('failed-precondition', 'Confirm before replacing your active table session.', {
            reason: 'switch-required', current: publicSession(old, oldRestaurant, oldTable, now, held),
          });
        }
        if (old?.requestId === data.requestId) fail('failed-precondition', 'Scan the current QR again.');
        const session = { sessionId: randomUUID(), uid: user.uid, restaurantId: qr.restaurantId,
          restaurantName: restaurant.name, tableId: qr.tableId, tableLabel: table.label,
          tableVersion: table.authVersion, restaurantVersion: restaurant.authVersion ?? 1,
          status: 'active', startedAt: Timestamp.fromMillis(now), expiresAt: Timestamp.fromMillis(now + durationMinutes * 60000),
          lastActivityAt: Timestamp.fromMillis(now), hasCart: data.hasCart === true,
          requestId: data.requestId, createdAt: stamp(), updatedAt: stamp() };
        tx.set(sessionRef(user.uid), session);
        return { ...publicSession(session, restaurant, table, now), resumed: false };
      });
    },
    async validateTableSession(context, data) {
      const user = actor(context); input(data, ['sessionId','hasCart']);
      const activity = Object.keys(data).length > 0;
      if (activity && (!validId(data.sessionId) || typeof data.hasCart !== 'boolean')) {
        fail('invalid-argument', 'Invalid session activity.');
      }
      await rate(user, activity ? 'activity' : 'validate', activity ? 20 : 90);
      return db.runTransaction(async tx => {
        const session = (await tx.get(sessionRef(user.uid))).data();
        if (activity && (session?.uid !== user.uid || session.sessionId !== data.sessionId)) {
          fail('failed-precondition', 'The session changed. Refresh first.');
        }
        const [restaurant, table] = await related(tx, session);
        const now = clock();
        const held = await orderHold(tx, db, session, now);
        const result = publicSession(session, restaurant, table, now, held);
        if (activity && result.status === 'active') {
          const patch = {lastActivityAt: Timestamp.fromMillis(now), hasCart: data.hasCart};
          tx.update(sessionRef(user.uid), {...patch, updatedAt: stamp()});
          return publicSession({...session, ...patch}, restaurant, table, now);
        }
        if (result.status === 'expired' && session.status === 'active') {
          tx.update(sessionRef(user.uid), { status: 'expired', updatedAt: stamp() });
        }
        return result;
      });
    },
    async endTableSession(context, data) {
      const user = actor(context); input(data, ['sessionId']); await rate(user, 'end', 20);
      if (!validId(data.sessionId)) fail('invalid-argument', 'Choose a valid session.');
      await db.runTransaction(async tx => {
        if (user.role) await membership(tx, db, user);
        const session = (await tx.get(sessionRef(user.uid))).data();
        if (!session) return;
        if (session.sessionId !== data.sessionId) fail('failed-precondition', 'Your active session changed. Refresh it first.');
        tx.update(sessionRef(user.uid), { status: 'ended', updatedAt: stamp() });
      });
      return { status: 'disconnected', session: null, serverNow: clock() };
    },
    async revokeTableSession(context, data) {
      const user = await staffActor(db, context, ['admin']); input(data, ['uid', 'sessionId']); await rate(user, 'manage', 40);
      if (!validId(data.uid) || !validId(data.sessionId)) fail('invalid-argument', 'Choose a valid session.');
      await db.runTransaction(async tx => {
        if (user.role) await membership(tx, db, user);
        const session = (await tx.get(sessionRef(data.uid))).data();
        if (!session || session.restaurantId !== user.restaurantId) fail('permission-denied', 'This session is not assigned to your restaurant.');
        if (session.sessionId !== data.sessionId) fail('failed-precondition', 'The session changed. Refresh the list.');
        tx.update(sessionRef(data.uid), { status: 'revoked', updatedAt: stamp() });
        audit(tx, user, 'session.revoked', session.tableId, session.sessionId);
      });
      return { revoked: true };
    },
    async listRestaurantTables(context, data) {
      const user = await staffActor(db, context, ['admin']); input(data, []); await rate(user, 'list', 90);
      return db.runTransaction(async tx => {
        await membership(tx, db, user);
        const restaurant = (await tx.get(restaurantRef(user.restaurantId))).data();
        if (!restaurant) fail('not-found', 'The assigned restaurant has not been configured.');
        const [tables, sessions, open] = await Promise.all([
          tx.get(db.collection('tables').where('restaurantId', '==', user.restaurantId).limit(201)),
          tx.get(db.collection('tableSessions').where('restaurantId', '==', user.restaurantId).where('status', '==', 'active')
            .where('expiresAt', '>', Timestamp.fromMillis(clock())).limit(1001)),
          tx.get(db.collection('orders').where('restaurantId','==',user.restaurantId)
              .where('status','in',openStatuses)
            .orderBy('createdAt','desc').limit(1001)),
        ]);
        if (tables.size > 200 || sessions.size > 1000 || open.size > 1000) fail('resource-exhausted', 'This overview exceeds the initial table/session limit.');
        const now = clock();
        const tableMap = new Map(tables.docs.map(doc => [doc.id, doc.data()]));
        const orders = open.docs.map(doc => doc.data());
        const active = sessions.docs.map(doc => {
          const session = doc.data();
          const held = orders.some(order => holdsSession(order, session));
          return publicSession(session, restaurant, tableMap.get(session.tableId), now, held);
        }).filter(result => result.status === 'active').map(result => result.session);
        return { restaurant: { id: user.restaurantId, name: restaurant.name, active: restaurant.active }, serverNow: now,
          tables: tables.docs.map(doc => { const table = doc.data(); return { id: doc.id, restaurantId: user.restaurantId,
            label: table.label, capacity: table.capacity, active: table.active, version: table.authVersion,
            hasQr: !!table.qrHash,
            openOrders: orders.filter(order => order.tableId === doc.id).length,
            activeSessions: active.filter(session => session.tableId === doc.id).length }; })
            .sort((a, b) => a.label.localeCompare(b.label, undefined, { numeric: true })),
          sessions: active,
        };
      });
    },
  };
}
