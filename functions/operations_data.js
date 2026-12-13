import { fail, stamp } from './commerce_security.js';

export const statuses = ['pending', 'accepted', 'preparing', 'ready', 'served', 'completed', 'rejected', 'cancelled'];
export function dayInZone(milliseconds, zone = 'Asia/Karachi') {
  const parts = new Intl.DateTimeFormat('en-CA', { timeZone: zone, year: 'numeric', month: '2-digit', day: '2-digit' }).formatToParts(new Date(milliseconds));
  return ['year', 'month', 'day'].map(key => parts.find(p => p.type === key).value).join('-');
}
export function operational(order) {
  const result = { id: order.id, restaurantId: order.restaurantId, orderNumber: order.orderNumber,
    tableId: order.tableId, tableLabel: order.tableLabel, status: order.status, instructions: order.instructions,
    items: order.items.map(item => ({ name: item.name, quantity: item.quantity, notes: item.notes,
      size: item.size ? { name: item.size.name } : null, addOns: item.addOns.map(o => ({ name: o.name })) })),
    preparationMinutes: Math.max(0, ...order.items.map(i => i.preparationMinutes ?? 0)),
    createdAt: order.createdAt, updatedAt: order.updatedAt };
  for (const key of ['acceptedAt', 'preparingAt', 'readyAt', 'servedAt']) if (order[key]) result[key] = order[key];
  return result;
}
export function blankDay(rid, day) {
  return { restaurantId: rid, day, orderCount: 0, statusCounts: Object.fromEntries(statuses.map(s => [s, 0])),
    confirmedSalesMinor: 0, paidCount: 0, preparationMillis: 0, preparationCount: 0, popular: {} };
}
export function applyEvent(value, event) {
  const o = event.order;
  if (event.type === 'created') { value.orderCount++; value.statusCounts[o.status]++; }
  if (event.type === 'transition') {
    if ((value.statusCounts[event.from] ?? 0) < 1) fail('failed-precondition', 'Daily counters need the development backfill before this operation.');
    value.statusCounts[event.from]--; value.statusCounts[event.to]++;
    if (event.to === 'ready' && o.preparingAt) {
      value.preparationMillis += Math.max(0, event.now - o.preparingAt.toMillis()); value.preparationCount++;
    }
  }
  if (event.type === 'paid') {
    value.confirmedSalesMinor += o.totalMinor; value.paidCount++;
    for (const item of o.items) {
      const old = Object.hasOwn(value.popular, item.itemId) ? value.popular[item.itemId] : { quantity: 0 };
      value.popular = { ...value.popular, [item.itemId]: { name: item.name, quantity: old.quantity + item.quantity } };
    }
  }
}

// Prepare reads before any caller writes. One/two small daily documents update
// atomically with the corresponding order/payment; no dashboard order scans.
export async function prepareMetrics(tx, db, rid, events) {
  const restaurant = (await tx.get(db.doc(`restaurants/${rid}`))).data();
  if (!restaurant) fail('not-found', 'The assigned restaurant is unavailable.');
  const zone = restaurant.timeZone ?? 'Asia/Karachi';
  const byDay = new Map();
  for (const event of events) {
    const day = event.type === 'paid' ? dayInZone(event.now, zone)
      : event.order.businessDay ?? dayInZone(event.order.createdAt?.toMillis?.() ?? event.now, zone);
    if (!byDay.has(day)) byDay.set(day, []);
    byDay.get(day).push(event);
  }
  const values = [];
  for (const [day, dayEvents] of byDay) {
    const ref = db.doc(`restaurantDaily/${rid}--${day}`);
    const snapshot = await tx.get(ref);
    const value = snapshot.data() ?? blankDay(rid, day);
    for (const event of dayEvents) applyEvent(value, event);
    values.push([ref, value]);
  }
  return { zone, day: dayInZone(events[0].now, zone), write() {
    for (const [ref, value] of values) tx.set(ref, { ...value, updatedAt: stamp() });
  } };
}
