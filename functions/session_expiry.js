// An idle cart is only a presence hint. It cannot create an order or extend
// the fixed security deadline. Old sessions have a start time but no hints.
export const openStatuses = ['pending', 'accepted', 'preparing', 'ready', 'served'];

export function sessionDeadline(session, held = false) {
  const hard = session.expiresAt.toMillis();
  if (held) return hard;
  const last = (session.lastActivityAt ?? session.startedAt).toMillis();
  return Math.min(hard, last + (session.hasCart === true ? 15 : 10) * 60_000);
}

export function holdsSession(order, session) {
  return order.sessionId === session.sessionId && order.customerUid === session.uid &&
    order.restaurantId === session.restaurantId && order.tableId === session.tableId;
}

// Only consult orders at the idle boundary. Read the same canonical states
// as the admin overview, in the transaction that checks this session.
export async function orderHold(tx, db, session, now) {
  if (session?.status !== 'active' || now < sessionDeadline(session) ||
      now >= session.expiresAt.toMillis()) return false;
  const open = await tx.get(db.collection('orders')
    .where('customerUid', '==', session.uid).where('status', 'in', openStatuses)
    .orderBy('createdAt', 'desc').limit(101));
  if (open.size > 100) throw Error('Too many open orders to verify this session.');
  return open.docs.some(doc => holdsSession(doc.data(), session));
}
