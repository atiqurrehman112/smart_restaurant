import assert from 'node:assert/strict';
import test from 'node:test';
import { orderHold, sessionDeadline } from '../functions/session_expiry.js';

const time = ms => ({ toMillis: () => ms });
const start = 1_800_000_000_000;
const minute = 60_000;
const legacy = {
  status: 'active', startedAt: time(start), expiresAt: time(start + 120 * minute),
  uid: 'diner', restaurantId: 'cafe', tableId: 'table', sessionId: 'visit',
};

test('legacy sessions measure inactivity from start and cart changes use the last server activity', () => {
  assert.equal(sessionDeadline(legacy), start + 10 * minute);
  const active = { ...legacy, lastActivityAt: time(start + 8 * minute) };
  assert.equal(sessionDeadline(active), start + 18 * minute);
  assert.equal(sessionDeadline({ ...active, hasCart: true }), start + 23 * minute);
  assert.equal(sessionDeadline({ ...active, lastActivityAt: time(start + 119 * minute) }),
    legacy.expiresAt.toMillis());
});

test('order hold checks start exactly at the idle deadline and stop at absolute expiry', async () => {
  const query = { where: () => query, orderBy: () => query, limit: () => query };
  const db = { collection: () => query };
  let reads = 0;
  const tx = { get: async () => {
    reads++;
    return { size: 1, docs: [{ data: () => ({ ...legacy, customerUid: legacy.uid }) }] };
  } };
  for (const hasCart of [false, true]) {
    const session = { ...legacy, hasCart };
    const idle = start + (hasCart ? 15 : 10) * minute;
    assert.equal(await orderHold(tx, db, session, idle - 1), false);
    assert.equal(await orderHold(tx, db, session, idle), true);
    assert.equal(await orderHold(tx, db, session, session.expiresAt.toMillis()), false);
    assert.equal(await orderHold(tx, db, { ...session, status: 'revoked' }, idle), false);
  }
  assert.equal(reads, 2);
});
