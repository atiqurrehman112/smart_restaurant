import { createHash } from 'node:crypto';
import { stamp } from './commerce_security.js';

// Called only inside the authoritative order transaction. No client-provided
// recipient, title, event or timestamp is accepted. No external push transport.
const staffRecipients = {
  submitted: ['admin', 'waiter'],
  accepted: ['admin', 'waiter', 'kitchen'],
  preparing: ['admin', 'waiter', 'kitchen'],
  ready: ['admin', 'waiter', 'kitchen'],
  served: ['admin', 'waiter'],
  payment_confirmed: ['admin'],
  completed: ['admin'],
  rejected: ['admin'],
  cancelled: ['admin'],
};

export function writeOrderNotifications(tx, db, order, event) {
  if (!Object.hasOwn(staffRecipients, event)) throw Error('Unsupported internal order event.');
  const eventId = createHash('sha256').update(`${order.id}:${event}`).digest('hex');
  const common = {
    eventId, event, orderId: order.id, orderNumber: order.orderNumber,
    restaurantId: order.restaurantId, restaurantName: order.restaurantName,
    tableLabel: order.tableLabel, createdAt: stamp(),
  };
  tx.create(db.doc(`notifications/customer-${eventId}`), {
    ...common, recipientUid: order.customerUid,
  });
  for (const role of staffRecipients[event]) {
    // Operational notices deliberately exclude identity, notes and money.
    tx.create(db.doc(`restaurantNotifications/${role}-${eventId}`), {
      ...common, recipientRole: role,
    });
  }
}
