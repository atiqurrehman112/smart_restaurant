import { localDatabase, demoRestaurantId } from './local_table_tools.mjs';
import { getAuth, getApps, FieldValue } from '../functions/emulator_admin.js';
import { operational, blankDay, applyEvent, dayInZone } from '../functions/operations_data.js';
const db = localDatabase();
const auth = getAuth(getApps()[0]);
const users = await auth.listUsers(1000);
if (users.pageToken) throw Error('Development migration is limited to 1000 accounts.');
for (const user of users.users) {
  const claims = user.customClaims ?? {};
  if (!['admin', 'waiter', 'kitchen'].includes(claims.role) || claims.restaurantId !== demoRestaurantId || !user.emailVerified) continue;
  const ref = db.doc(`staffMembers/${user.uid}`);
  if ((await ref.get()).exists) continue;
  const version = claims.staffVersion ?? 1;
  await auth.setCustomUserClaims(user.uid, { ...claims, staffVersion: version });
  await ref.create({ uid: user.uid, displayName: user.displayName ?? 'Development staff', email: user.email,
    role: claims.role, restaurantId: demoRestaurantId, active: !user.disabled, protected: claims.role === 'admin', version,
    createdAt: FieldValue.serverTimestamp(), updatedAt: FieldValue.serverTimestamp() });
}
await db.runTransaction(async tx => {
  const root = db.doc(`restaurants/${demoRestaurantId}`);
  const restaurant = (await tx.get(root)).data();
  if (!restaurant) throw Error('Run seed:menu first.');
  const zone = restaurant.timeZone ?? 'Asia/Karachi';
  const orders = await tx.get(db.collection('orders').where('restaurantId', '==', demoRestaurantId).limit(101));
  const payments = await tx.get(db.collection('restaurantPayments').where('restaurantId', '==', demoRestaurantId).limit(101));
  const oldDays = await tx.get(db.collection('restaurantDaily').where('restaurantId', '==', demoRestaurantId).limit(101));
  if (orders.size > 100 || payments.size > 100 || oldDays.size > 100) throw Error('Development backfill supports at most 100 records per collection.');
  const days = new Map();
  function daily(day) { if (!days.has(day)) days.set(day, blankDay(demoRestaurantId, day)); return days.get(day); }
  const orderMap = new Map(orders.docs.map(d => [d.id, d.data()]));
  for (const doc of orders.docs) {
    const order = doc.data(), day = order.businessDay ?? dayInZone(order.createdAt.toMillis(), zone);
    applyEvent(daily(day), { type: 'created', order });
    if (order.readyAt && order.preparingAt) {
      daily(day).preparationMillis += Math.max(0, order.readyAt.toMillis() - order.preparingAt.toMillis()); daily(day).preparationCount++;
    }
    tx.set(db.doc(`operationalOrders/${doc.id}`), operational(order));
    if (!order.businessDay) tx.update(doc.ref, { businessDay: day, timeZone: zone });
  }
  for (const doc of payments.docs) {
    const payment = doc.data(), order = orderMap.get(payment.orderId);
    if (order && payment.status === 'paid') applyEvent(daily(payment.businessDay ?? dayInZone(payment.createdAt.toMillis(), zone)), { type: 'paid', order });
  }
  for (const doc of oldDays.docs) if (!days.has(doc.data().day)) tx.delete(doc.ref);
  for (const [day, value] of days) tx.set(db.doc(`restaurantDaily/${demoRestaurantId}--${day}`), { ...value, updatedAt: FieldValue.serverTimestamp() });
  tx.update(root, { timeZone: zone, currency: 'PKR' });
});
await db.terminate();
console.log('Development memberships, private operational projections and daily aggregates are ready. Existing roles/access states and orders were preserved. Sign in again for refreshed development claims.');
