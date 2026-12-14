import { createHash } from 'node:crypto';
import { Timestamp } from 'firebase-admin/firestore';
import { input, validId, text, fail, stamp, rate } from './commerce_security.js';
import { staffActor, membership } from './staff_security.js';
import { operational, prepareMetrics, dayInZone } from './operations_data.js';
import { writeOrderNotifications } from './order_notifications.js';
import { prepareLoyaltyEarn } from './loyalty_service.js';

const edges = { pending: ['accepted', 'rejected', 'cancelled'], accepted: ['preparing', 'cancelled'], preparing: ['ready'], ready: ['served'], served: ['completed'] };
const roleTargets = { admin: ['accepted', 'rejected', 'cancelled', 'preparing', 'ready', 'served', 'completed'], waiter: ['accepted', 'served'], kitchen: ['preparing', 'ready'] };
const hash = value => createHash('sha256').update(JSON.stringify(value)).digest('hex');
function request(data, fields) {
  input(data, fields);
  if (!validId(data.orderId) || !validId(data.requestId)) fail('invalid-argument', 'Use a valid order and request identifier.');
}
export function createProcessingService(db, { clock = Date.now } = {}) {
  async function mutate(auth, data, payment = false) {
    const user = await staffActor(db, auth, payment ? ['admin'] : undefined);
    request(data, payment ? ['orderId', 'requestId', 'method', 'note'] : ['orderId', 'requestId', 'from', 'to', 'reason']);
    const reason = text(payment ? data.note ?? '' : data.reason ?? '', 240, true);
    if (payment ? !['cash', 'card_counter', 'other'].includes(data.method)
      : !Object.hasOwn(edges, data.from) || !edges[data.from].includes(data.to) || !roleTargets[user.role].includes(data.to)) fail('permission-denied', 'This action is not permitted.');
    if ((!payment && ['rejected', 'cancelled'].includes(data.to) || payment && data.method === 'other') && reason.length < 3) fail('invalid-argument', 'Provide a clear reason of at least three characters.');
    await rate(db, user.uid, 'processing', 90, clock());
    const ref = db.doc(`orders/${data.orderId}`), retry = db.doc(`_staffActions/${hash([user.uid, data.requestId])}`);
    const fingerprint = hash(payment ? { orderId: data.orderId, method: data.method, note: reason } : { orderId: data.orderId, from: data.from, to: data.to, reason });
    return db.runTransaction(async tx => {
      await membership(tx, db, user);
      const [doc, prior] = await tx.getAll(ref, retry); const order = doc.data();
      if (!order || order.restaurantId !== user.restaurantId) fail('permission-denied', 'This order is not assigned to your restaurant.');
      if (!order.businessDay) fail('failed-precondition', 'Run the emulator operations migration before processing legacy orders.');
      if (prior.exists) {
        if (prior.data().fingerprint !== fingerprint) fail('already-exists', 'This action identifier belongs to another request.');
        return { applied: false, orderId: order.id, status: order.status };
      }
      const now = clock(); const at = Timestamp.fromMillis(now);
      const paymentRef = db.doc(`restaurantPayments/${order.id}`);
      const paymentDoc = payment || data.to === 'completed' ? await tx.get(paymentRef) : null;
      // Even the losing side of a race must bind its key to this intent.
      const remember = () => tx.create(retry, { uid: user.uid, fingerprint, orderId: order.id, createdAt: stamp() });
      if (payment && paymentDoc.exists) {
        if (paymentDoc.data().method !== data.method) fail('failed-precondition', 'Payment was already confirmed using another method.');
        remember();
        return { applied: false, orderId: order.id, status: order.status };
      }
      if (!payment && order.status === data.to) {
        remember();
        return { applied: false, orderId: order.id, status: order.status };
      }
      if (payment ? order.status !== 'served' || order.paymentStatus !== 'unpaid' : order.status !== data.from) fail('failed-precondition', 'The order changed or is not eligible. Refresh before acting.');
      if (!payment && data.to === 'cancelled' && order.paymentStatus !== 'unpaid') fail('failed-precondition', 'Only eligible unpaid orders may be cancelled.');
      if (!payment && data.to === 'completed' && (order.paymentStatus !== 'paid' || !paymentDoc.exists || paymentDoc.data().amountMinor !== order.totalMinor || paymentDoc.data().currency !== order.currency)) fail('failed-precondition', 'Serve the order and confirm its authoritative payment first.');
      const event = payment ? { type: 'paid', order, now } : { type: 'transition', order, from: data.from, to: data.to, now };
      const metrics = await prepareMetrics(tx, db, order.restaurantId, [event]);
      const earn = !payment && data.to === 'completed'
        ? await prepareLoyaltyEarn(tx, db, order) : () => {};
      const patch = payment ? { paymentStatus: 'paid', paidAt: at, confirmedPaymentMethod: data.method }
        : { status: data.to, [`${data.to}At`]: at };
      tx.update(ref, { ...patch, updatedAt: stamp() });
      writeOrderNotifications(tx, db, order, payment ? 'payment_confirmed' : data.to);
      tx.set(db.doc(`operationalOrders/${order.id}`), operational({ ...order, ...patch, updatedAt: stamp() }));
      if (payment) tx.create(paymentRef, { orderId: order.id, restaurantId: order.restaurantId, amountMinor: order.totalMinor, currency: order.currency,
        method: data.method, note: reason, status: 'paid', businessDay: metrics.day, staffUid: user.uid, role: user.role, createdAt: stamp() });
      const history = { previousStatus: order.status, status: payment ? order.status : data.to, event: payment ? 'payment_confirmed' : 'status_changed',
        staffUid: user.uid, role: user.role, reason, createdAt: stamp() };
      tx.create(ref.collection('statusHistory').doc(payment ? 'payment' : `transition-${data.to}`), history);
      tx.create(db.collection('auditLogs').doc(), { ...history, actorUid: user.uid, restaurantId: order.restaurantId, orderId: order.id, action: payment ? 'order.paid' : 'order.transition' });
      remember();
      metrics.write();
      earn();
      return { applied: true, orderId: order.id, status: payment ? order.status : data.to };
    });
  }
  return {
    transitionOrder: (auth, data) => mutate(auth, data),
    confirmRestaurantPayment: (auth, data) => mutate(auth, data, true),
    async getOperationsContext(auth, data) {
      const user = await staffActor(db, auth); input(data, []);
      const restaurant = (await db.doc(`restaurants/${user.restaurantId}`).get()).data();
      if (!restaurant) fail('not-found', 'The assigned restaurant is unavailable.');
      const zone = restaurant.timeZone ?? 'Asia/Karachi';
      return { restaurantId: user.restaurantId, name: restaurant.name, timeZone: zone, currency: restaurant.currency ?? 'PKR', today: dayInZone(clock(), zone), serverNow: clock() };
    },
    async saveOperationsSettings(auth, data) {
      const user = await staffActor(db, auth, ['admin']); input(data, ['timeZone']); const zone = text(data.timeZone, 80);
      try { dayInZone(clock(), zone); } catch { fail('invalid-argument', 'Choose a valid IANA timezone.'); }
      await db.runTransaction(async tx => {
        await membership(tx, db, user);
        const root = db.doc(`restaurants/${user.restaurantId}`);
        const [restaurant, counter] = await tx.getAll(root, db.doc(`_orderCounters/${user.restaurantId}`));
        if (!restaurant.exists) fail('not-found', 'Restaurant unavailable.');
        if ((counter.data()?.sequence ?? 0) > 0 && zone !== (restaurant.data().timeZone ?? 'Asia/Karachi')) fail('failed-precondition', 'Timezone changes after ordering require a separate historical-data migration.');
        tx.update(root, { timeZone: zone, currency: 'PKR', updatedAt: stamp() });
        tx.create(db.collection('auditLogs').doc(), { actorUid: user.uid, restaurantId: user.restaurantId, action: 'settings.updated', createdAt: stamp() });
      });
      return { saved: true };
    },
  };
}
