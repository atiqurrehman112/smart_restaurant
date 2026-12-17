import test from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { createRequire } from 'node:module';
import { reserve, reconcile } from '../../functions/waiter_quota.js';

// Use the same Admin SDK as the deployed service for transaction sentinels.
const require = createRequire(new URL('../../functions/package.json', import.meta.url));
const { initializeApp, deleteApp } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');

test('two workers contend for one provider slot and share the cooldown', async t => {
  assert.equal(process.env.FIRESTORE_EMULATOR_HOST, '127.0.0.1:8086');
  const app = initializeApp({projectId: 'demo-smart-restaurant-tests'}, randomUUID());
  t.after(() => deleteApp(app));
  const db = getFirestore(app);
  const root = db.collection('quotaTests').doc();
  const isolated = {
    doc: path => db.doc(root.path + '/' + path),
    runTransaction: fn => db.runTransaction(fn),
  };
  const now = Date.now();
  for (let i = 0; i < 7; i++) await reserve(isolated, 'customer', now, 500);
  const attempts = await Promise.allSettled([
    reserve(isolated, 'guest1', now, 500),
    reserve(isolated, 'guest2', now, 500),
  ]);
  const winners = attempts.filter(a => a.status === 'fulfilled');
  assert.equal(winners.length, 1);
  assert.equal(attempts.find(a => a.status === 'rejected').reason.details?.reason, 'global-minute');
  const {id} = winners[0].value;
  await reconcile(isolated, id, 245, 30);
  const ledger = await isolated.doc('_operationLimits/ai-global').get();
  assert.equal(ledger.get('events').length, 8);
  assert.equal(ledger.get('events').find(e => e.id === id).tokens, 245);
  assert.equal((await reserve(isolated, 'another', Date.now(), 500)).source, 'groq');
});
