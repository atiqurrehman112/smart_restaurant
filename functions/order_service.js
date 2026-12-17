import { operational, prepareMetrics } from './operations_data.js';
import { writeOrderNotifications } from './order_notifications.js';
import { createHash } from 'node:crypto';
import { Timestamp } from 'firebase-admin/firestore';
import { actor, input, validId, fail, stamp, text, integer, rate, activeSession } from './commerce_security.js';
const hash = value => createHash('sha256').update(JSON.stringify(value)).digest('hex');

function draft(data) {
  input(data, ['restaurantId', 'sessionId', 'lines', 'instructions']);
  if (!validId(data.restaurantId) || !validId(data.sessionId) || !Array.isArray(data.lines) || !data.lines.length || data.lines.length > 30) fail('invalid-argument', 'Use a valid restaurant, session and 1–30 cart entries.');
  let portions = 0;
  const lines = data.lines.map(line => {
    input(line, ['itemId', 'quantity', 'sizeId', 'addOnIds', 'notes']);
    if (!validId(line.itemId) || (line.sizeId != null && !validId(line.sizeId)) || !Array.isArray(line.addOnIds) || line.addOnIds.length > 20 || line.addOnIds.some(id => !validId(id)) || new Set(line.addOnIds).size !== line.addOnIds.length) fail('invalid-argument', 'Check your selected options.');
    portions += integer(line.quantity, 20, 1);
    return { itemId: line.itemId, quantity: line.quantity, sizeId: line.sizeId ?? null, addOnIds: [...line.addOnIds].sort(), notes: text(line.notes, 240, true) };
  });
  if (portions > 100) fail('invalid-argument', 'Use at most 100 portions per order.');
  return { restaurantId: data.restaurantId, sessionId: data.sessionId, instructions: text(data.instructions, 500, true), lines };
}

export function createOrderService(db, { clock = Date.now } = {}) {
  async function price(tx, uid, request) {
    const dining = await activeSession(tx, db, uid, request.restaurantId, request.sessionId, clock());
    const root = db.doc(`restaurants/${request.restaurantId}`);
    const settings = (await tx.get(root.collection('orderingSettings').doc('current'))).data();
    if (!settings?.enabled || settings.currency !== 'PKR') fail('failed-precondition', 'Ordering is currently unavailable.', 'ordering-disabled');
    integer(settings.chargesMinor, 10000000);
    const itemDocs = await tx.getAll(...request.lines.map(line => root.collection('menuItems').doc(line.itemId)));
    const categoryIds = [...new Set(itemDocs.map(doc => doc.data()?.categoryId).filter(validId))];
    const categories = categoryIds.length ? await tx.getAll(...categoryIds.map(id => root.collection('menuCategories').doc(id))) : [];
    const activeCategories = new Set(categories.filter(doc => doc.exists && !doc.data().archived).map(doc => doc.id));
    const items = request.lines.map((line, index) => {
      const item = itemDocs[index].data();
      if (!item || item.restaurantId !== request.restaurantId || item.archived || !item.available || !activeCategories.has(item.categoryId)) fail('failed-precondition', 'A dish or category is unavailable. Review your cart.', 'item-unavailable');
      const sizes = item.options.filter(o => o.kind === 'size');
      const size = sizes.find(o => o.id === line.sizeId);
      if ((sizes.length && !size) || (!sizes.length && line.sizeId != null) || size?.available === false) fail('failed-precondition', 'A selected size is unavailable.', 'option-unavailable');
      const addOns = line.addOnIds.map(id => item.options.find(o => o.id === id && o.kind === 'addOn'));
      if (addOns.some(o => !o || !o.available)) fail('failed-precondition', 'A selected extra is unavailable.', 'option-unavailable');
      const optionSnapshot = option => option ? { id: option.id, name: option.name, priceDeltaMinor: integer(option.priceDeltaMinor, 10000000) } : null;
      const selectedSize = optionSnapshot(size); const selectedAddOns = addOns.map(optionSnapshot);
      const unitPriceMinor = integer(item.priceMinor, 100000000) + (selectedSize?.priceDeltaMinor ?? 0) + selectedAddOns.reduce((sum, o) => sum + o.priceDeltaMinor, 0);
      return { ...line, name: item.name, preparationMinutes: item.preparationMinutes, basePriceMinor: item.priceMinor, size: selectedSize, addOns: selectedAddOns, unitPriceMinor, totalMinor: unitPriceMinor * line.quantity };
    });
    const subtotalMinor = items.reduce((sum, line) => sum + line.totalMinor, 0);
    const totalMinor = integer(subtotalMinor + settings.chargesMinor, 1000000000);
    return { restaurantId: request.restaurantId, restaurantName: dining.restaurant.name, tableId: dining.session.tableId, tableLabel: dining.table.label,
      sessionId: request.sessionId, items, instructions: request.instructions, subtotalMinor, chargesMinor: settings.chargesMinor, totalMinor, currency: 'PKR' };
  }
  const publicQuote = (id, value) => ({ quoteId: id, ...value.priced, expiresAt: value.expiresAt.toMillis(), serverNow: clock() });
  async function orderResult(orderId) {
    const doc = await db.doc(`orders/${orderId}`).get();
    if (!doc.exists) fail('internal', 'The confirmed order could not be loaded. Retry the same request.');
    const value = doc.data();
    return { ...value, createdAt: value.createdAt.toMillis(), updatedAt: value.updatedAt.toMillis() };
  }
  function attempt(data) {
    input(data, ['quoteId', 'key']);
    if (!validId(data.quoteId) || typeof data.key !== 'string' || !/^[A-Za-z0-9_-]{20,80}$/.test(data.key)) fail('invalid-argument', 'Use a valid checkout request.');
  }
  return {
    async createCheckoutQuote(auth, data) {
      const user = actor(auth); const request = draft(data); await rate(db, user.uid, 'quote', 20, clock());
      const ref = db.collection('_checkoutQuotes').doc();
      const value = await db.runTransaction(async tx => {
        const priced = await price(tx, user.uid, request);
        const quote = { uid: user.uid, request, priced, fingerprint: hash(priced), expiresAt: Timestamp.fromMillis(clock() + 300000), createdAt: stamp(), orderId: null };
        tx.update(db.doc(`tableSessions/${user.uid}`), {hasCart:true, lastActivityAt: stamp(), updatedAt: stamp()});
        tx.create(ref, quote); return quote;
      });
      return publicQuote(ref.id, value);
    },
    async submitOrder(auth, data) {
      const user = actor(auth); attempt(data); await rate(db, user.uid, 'order-submit', 15, clock());
      const ref = db.collection('orders').doc(); const quoteRef = db.doc(`_checkoutQuotes/${data.quoteId}`);
      const retryRef = db.doc(`_orderRequests/${hash([user.uid, data.key])}`);
      const orderId = await db.runTransaction(async tx => {
        const [retryDoc, quoteDoc] = await tx.getAll(retryRef, quoteRef);
        const retry = retryDoc.data(); const quote = quoteDoc.data();
        if (retry) {
          if (retry.uid !== user.uid || retry.quoteId !== data.quoteId) fail('already-exists', 'This retry key belongs to a different submission.', 'key-reused');
          return retry.orderId;
        }
        if (!quote || quote.uid !== user.uid) fail('permission-denied', 'This quote is not owned by your account.');
        // A quote can create only one order, even if a caller changes its key.
        if (quote.orderId) {
          tx.create(retryRef, { uid: user.uid, quoteId: data.quoteId, orderId: quote.orderId, createdAt: stamp() });
          return quote.orderId;
        }
        if (quote.expiresAt.toMillis() <= clock()) fail('failed-precondition', 'Your quote expired. Review a fresh quote.', 'quote-expired');
        const priced = await price(tx, user.uid, quote.request);
        if (hash(priced) !== quote.fingerprint) fail('failed-precondition', 'The menu or charges changed. Review and confirm a new quote.', 'quote-changed');
        const counterRef = db.doc(`_orderCounters/${priced.restaurantId}`); const counter = (await tx.get(counterRef)).data();
        const sequence = integer((counter?.sequence ?? 0) + 1, Number.MAX_SAFE_INTEGER);
        const order = { id: ref.id, orderNumber: `SR-${String(sequence).padStart(6, '0')}`, ...priced, customerUid: user.uid,
          status: 'pending', paymentMethod: 'at_restaurant', paymentStatus: 'unpaid', createdAt: stamp(), updatedAt: stamp() };
        const metrics = await prepareMetrics(tx, db, priced.restaurantId, [{ type: 'created', order, now: clock() }]);
        order.businessDay = metrics.day; order.timeZone = metrics.zone;
        tx.create(ref, order);
        tx.update(db.doc(`tableSessions/${user.uid}`), {hasCart:false, lastActivityAt: stamp(), updatedAt: stamp()});
        writeOrderNotifications(tx, db, order, 'submitted');
        tx.create(db.doc(`operationalOrders/${ref.id}`), operational(order));
        metrics.write();
        tx.create(ref.collection('statusHistory').doc('created'), { status: 'pending', actorType: 'customer', createdAt: stamp() });
        tx.set(counterRef, { sequence, updatedAt: stamp() });
        tx.create(retryRef, { uid: user.uid, quoteId: data.quoteId, orderId: ref.id, payloadHash: hash(quote.request), createdAt: stamp() });
        tx.update(quoteRef, { orderId: ref.id });
        return ref.id;
      });
      return { order: await orderResult(orderId) };
    },
    async getOrderOutcome(auth, data) {
      const user = actor(auth); attempt(data); await rate(db, user.uid, 'order-outcome', 60, clock());
      const record = (await db.doc(`_orderRequests/${hash([user.uid, data.key])}`).get()).data();
      if (!record) return { state: 'not-found' };
      if (record.uid !== user.uid) fail('permission-denied', 'This submission is not owned by your account.');
      if (record.quoteId !== data.quoteId) fail('already-exists', 'This retry key belongs to a different submission.', 'key-reused');
      return { state: 'confirmed', order: await orderResult(record.orderId) };
    },
  };
}
