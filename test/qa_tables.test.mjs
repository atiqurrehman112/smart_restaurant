import { test } from 'node:test';
import assert from 'node:assert/strict';
import { prepareQaTables } from '../tools/prepare_qa_tables.mjs';
import { localManager, demoRestaurantId } from '../tools/local_table_tools.mjs';

// Transaction doubles let these guards run without an emulator or credentials.
function fixture() {
  const data = new Map([
    ['restaurants/' + demoRestaurantId, { active: true }],
    ['tables/table-12', { label: 'Dining table', authVersion: 12 }],
  ]);
  const snapshot = ref => ({ ref, id: ref.id, exists: data.has(ref.path), data: () => data.get(ref.path) });
  const db = {
    doc: path => ({ path, id: path.split('/').at(-1) }),
    runTransaction: async action => {
      const creates = [];
      await action({
        get: snapshot,
        getAll: (...refs) => refs.map(snapshot),
        create: (ref, value) => creates.push([ref.path, value]),
      });
      for (const [path, value] of creates) {
        assert.equal(data.has(path), false);
        data.set(path, value);
      }
    },
  };
  return { db, data };
}

test('browser and native setup is repeatable and does not repurpose dining tables', async () => {
  const {db, data} = fixture();
  await prepareQaTables(db);
  data.get('tables/qa-browser').authVersion = 4;
  await prepareQaTables(db);
  assert.equal(data.get('tables/table-12').authVersion,12);
  assert.equal(data.get('tables/qa-browser').authVersion,4);
  assert.equal(data.size,4);
});

test('fixture collision leaves even identically labelled tables untouched', async () => {
  const {db, data} = fixture();
  data.set('tables/qa-android',{label:'QA Android',active:true,restaurantId:demoRestaurantId});
  await assert.rejects(prepareQaTables(db), /ownership/);
  assert.equal(data.has('tables/qa-browser'),false);
});

test('local table helpers never reactivate or promote a changed membership', async () => {
  const {db, data} = fixture();
  const actor = await localManager(db);
  const record = data.get('staffMembers/' + actor.uid);
  record.active = false;
  await assert.rejects(localManager(db), /membership changed/);
  assert.equal(record.active,false);
  record.active = true;
  record.role = 'waiter';
  await assert.rejects(localManager(db), /membership changed/);
  assert.equal(record.role,'waiter');
});
