import { createHash } from 'node:crypto';
import { stamp } from './commerce_security.js';

export function hospitalityNotice(tx, db, record, event, targetType, roles = []) {
  const eventId = createHash('sha256').update(`${targetType}:${record.id}:${event}`).digest('hex');
  const data = { eventId, event, targetType, targetId: record.id,
    orderId: record.orderId ?? '', orderNumber: record.orderNumber ?? (targetType === 'assistance' ? 'Table assistance' : 'Loyalty reward'),
    restaurantId: record.restaurantId, restaurantName: record.restaurantName,
    tableLabel: record.tableLabel ?? 'Restaurant rewards', createdAt: stamp() };
  tx.create(db.doc(`notifications/customer-${eventId}`), { ...data, recipientUid: record.customerUid });
  for (const role of roles) tx.create(db.doc(`restaurantNotifications/${role}-${eventId}`), { ...data, recipientRole: role });
}
