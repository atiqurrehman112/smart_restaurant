import { test, after } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { initializeApp as initializeAdmin, deleteApp as deleteAdmin } from 'firebase-admin/app';
import { getFirestore as adminFirestore, Timestamp } from 'firebase-admin/firestore';
import { getAuth as adminAuth } from 'firebase-admin/auth';
import { initializeApp, deleteApp } from 'firebase/app';
import { getAuth, connectAuthEmulator, signInAnonymously, signInWithEmailAndPassword, linkWithCredential, EmailAuthProvider } from 'firebase/auth';
import { invoke } from './invoke.mjs';
import { getFunctions, connectFunctionsEmulator } from 'firebase/functions';
import { getFirestore, connectFirestoreEmulator, getDoc, getDocs, doc, collection, query, where, orderBy, limit, updateDoc, setDoc } from 'firebase/firestore';
if (process.env.FIRESTORE_EMULATOR_HOST !== '127.0.0.1:8086' || process.env.FIREBASE_AUTH_EMULATOR_HOST !== '127.0.0.1:9098') throw Error('Use isolated emulators only.');
const projectId = 'demo-smart-restaurant-tests';
const server = initializeAdmin({ projectId }, 'commerce-tests'); const db = adminFirestore(server); const apps = [];
const originalFetch = globalThis.fetch; let productionAttempts = 0;
globalThis.fetch = (input, options) => {
  const url = new URL(typeof input === 'string' ? input : input.url ?? input);
  if (!['localhost','127.0.0.1'].includes(url.hostname)) { productionAttempts++; throw Error('Production request blocked.'); }
  return originalFetch(input, options);
};
after(async () => { assert.equal(productionAttempts, 0); globalThis.fetch = originalFetch; await Promise.all(apps.map(deleteApp)); await deleteAdmin(server); });
async function client(role, restaurantId, verified = true) {
  const app = initializeApp({ apiKey: 'demo-key', projectId, appId: 'demo-app' }, randomUUID()); apps.push(app);
  const auth = getAuth(app); connectAuthEmulator(auth, 'http://127.0.0.1:9098', { disableWarnings: true });
  const fs = getFirestore(app); connectFirestoreEmulator(fs, '127.0.0.1', 8086);
  const functions = getFunctions(app); connectFunctionsEmulator(functions, '127.0.0.1', 5003);
  if (role) {
    const email = `${randomUUID()}@example.test`, password = `${randomUUID()}-A7!`;
    const user = await adminAuth(server).createUser({ email, password, emailVerified: verified });
    await adminAuth(server).setCustomUserClaims(user.uid, { role, restaurantId, staffVersion: 1 });
    await db.doc(`staffMembers/${user.uid}`).set({ uid: user.uid, role, restaurantId, active: true, protected: role === 'admin', version: 1, displayName: 'Test staff', email });
    await signInWithEmailAndPassword(auth, email, password);
  } else await signInAnonymously(auth);
  return { auth, fs, uid: auth.currentUser.uid, call: async (name, data = {}) => invoke(functions, name, data) };
}
const denied = (promise, code) => assert.rejects(promise, e => code ? e.code === `functions/${code}` : e.code === 'permission-denied');
async function fixture() {
  const rid = `commerce-${randomUUID()}`; const root = db.doc(`restaurants/${rid}`);
  await root.set({ id: rid, name: 'Commerce restaurant', active: true, authVersion: 1 });
  const admin = await client('admin', rid); const guest = await client();
  await admin.call('saveMenuCategory', { id: 'burgers', name: 'Burgers', sortOrder: 0, archived: false });
  const item = { id: 'dish-one', categoryId: 'burgers', name: 'Test burger', description: 'Freshly grilled.', priceMinor: 85000,
    imageAsset: 'assets/images/food/burgers.jpg', preparationMinutes: 20, available: true, archived: false, featured: true, popular: true, chefSpecial: false,
    options: [{ id: 'single', name: 'Single', kind: 'size', priceDeltaMinor: 0, available: true },
      { id: 'double', name: 'Double', kind: 'size', priceDeltaMinor: 30000, available: true },
      { id: 'cheese', name: 'Cheese', kind: 'addOn', priceDeltaMinor: 10000, available: true }] };
  await admin.call('saveMenuItem', item);
  await admin.call('saveOrderingSettings', { enabled: true, currency: 'PKR', chargesMinor: 500 });
  const { tableId } = await admin.call('createRestaurantTable', { label: 'Table 01', capacity: 4, active: true });
  const { reference } = await admin.call('rotateTableQr', { tableId });
  const connection = await guest.call('connectTableSession', { reference, requestId: randomUUID() });
  const draft = { restaurantId: rid, sessionId: connection.session.sessionId, instructions: 'Please bring water.', lines: [
    { itemId: item.id, quantity: 2, sizeId: 'double', addOnIds: ['cheese'], notes: 'No onions' },
  ] };
  return { rid, root, admin, guest, item, draft, tableId, reference };
}
async function quote(f) { return f.guest.call('createCheckoutQuote', f.draft); }
async function submit(f, q, key = randomUUID()) { return f.guest.call('submitOrder', { quoteId: q.quoteId, key }); }

test('canonical integer quote and atomic pending/unpaid order with initial history and unique number', async () => {
  const f = await fixture(); const q = await quote(f);
  assert.equal(q.subtotalMinor, 250000); assert.equal(q.chargesMinor, 500); assert.equal(q.totalMinor, 250500);
  const result = await submit(f, q); const order = result.order;
  assert.equal(order.status, 'pending'); assert.equal(order.paymentStatus, 'unpaid'); assert.equal(order.paymentMethod, 'at_restaurant');
  assert.equal(order.orderNumber, 'SR-000001'); assert.equal(order.customerUid, f.guest.uid); assert.equal(order.totalMinor, 250500);
  assert.equal(order.sessionId, f.draft.sessionId); assert.ok(order.createdAt > 0);
  const history = await db.collection(`orders/${order.id}/statusHistory`).get(); assert.equal(history.size, 1); assert.equal(history.docs[0].data().status, 'pending');
  const second = await submit(f, await quote(f)); assert.equal(second.order.orderNumber, 'SR-000002');
});
test('concurrent duplicate requests and a different key for the same quote create exactly one order', async () => {
  const f = await fixture(); const q = await quote(f); const key = randomUUID();
  const results = await Promise.all(Array.from({ length: 4 }, () => submit(f, q, key)));
  assert.equal(new Set(results.map(r => r.order.id)).size, 1);
  assert.equal((await submit(f, q)).order.id, results[0].order.id);
  assert.equal((await db.collection('orders').where('restaurantId','==',f.rid).get()).size, 1);
});
test('idempotency key cannot be reused for another payload and ownership cannot be forged', async () => {
  const f = await fixture(); const q = await quote(f); const key = randomUUID(); await submit(f, q, key);
  f.draft.lines[0].quantity = 1; const another = await quote(f);
  await denied(submit(f, another, key), 'already-exists');
  const other = await client();
  await denied(other.call('submitOrder', { quoteId: q.quoteId, key: randomUUID() }), 'permission-denied');
  assert.equal((await other.call('getOrderOutcome', { quoteId: q.quoteId, key })).state, 'not-found');
});
test('outcome lookup recovers a lost response and successful retry survives later expiry and menu edits', async () => {
  const f = await fixture(); const q = await quote(f); const key = randomUUID();
  const original = await submit(f, q, key);
  await f.root.collection('menuItems').doc(f.item.id).update({ name: 'New name', priceMinor: 99000 });
  await db.doc(`tableSessions/${f.guest.uid}`).update({ status: 'revoked', expiresAt: Timestamp.fromMillis(1) });
  const recovered = await f.guest.call('getOrderOutcome', { quoteId: q.quoteId, key });
  const retry = await submit(f, q, key);
  assert.equal(recovered.state, 'confirmed'); assert.equal(retry.order.id, original.order.id);
  assert.equal(retry.order.items[0].name, 'Test burger'); assert.equal(retry.order.items[0].basePriceMinor, 85000);
});
test('changed price or charges rejects an old quote and a new quote uses current prices', async () => {
  const f = await fixture(); const q = await quote(f);
  await f.admin.call('saveMenuItem', { ...f.item, priceMinor: 90000 });
  await assert.rejects(submit(f, q), e => e.details?.reason === 'quote-changed');
  const fresh = await quote(f); assert.equal(fresh.totalMinor, 260500);
  await f.admin.call('saveOrderingSettings', { enabled: true, currency: 'PKR', chargesMinor: 1000 });
  await assert.rejects(submit(f, fresh), e => e.details?.reason === 'quote-changed');
  assert.equal((await db.collection('orders').where('restaurantId','==',f.rid).get()).size, 0);
});
test('server expiry, revocation and table deactivation prevent new order creation', async () => {
  for (const mode of ['expired', 'revoked', 'table', 'restaurant', 'version']) {
    const f = await fixture(); const q = await quote(f);
    if (mode === 'expired') await db.doc(`tableSessions/${f.guest.uid}`).update({ expiresAt: Timestamp.fromMillis(1) });
    if (mode === 'revoked') await db.doc(`tableSessions/${f.guest.uid}`).update({ status: 'revoked' });
    if (mode === 'table') await f.admin.call('updateRestaurantTable', { tableId: f.tableId, label: 'Closed', capacity: 4, active: false });
    if (mode === 'restaurant') await f.root.update({ active: false });
    if (mode === 'version') await f.admin.call('rotateTableQr', { tableId: f.tableId });
    await assert.rejects(submit(f, q), e => e.details?.reason === 'session-invalid');
  }
});
test('quote expiration and disabled ordering are enforced with server time', async () => {
  const f = await fixture(); const q = await quote(f);
  await db.doc(`_checkoutQuotes/${q.quoteId}`).update({ expiresAt: Timestamp.fromMillis(1) });
  await assert.rejects(submit(f, q), e => e.details?.reason === 'quote-expired');
  await f.admin.call('saveOrderingSettings', { enabled: false, currency: 'PKR', chargesMinor: 0 });
  await assert.rejects(quote(f), e => e.details?.reason === 'ordering-disabled');
});
test('unavailable and archived items/categories and unsupported sizes/extras cannot be ordered', async () => {
  const f = await fixture();
  for (const patch of [{ available: false }, { archived: true }, { options: f.item.options.map(o => ({...o, available: false})) }]) {
    await f.admin.call('saveMenuItem', { ...f.item, ...patch });
    await denied(quote(f), 'failed-precondition');
  }
  await f.admin.call('saveMenuItem', f.item);
  f.draft.lines[0].sizeId = 'invented'; await denied(quote(f), 'failed-precondition');
  f.draft.lines[0].sizeId = 'single'; f.draft.lines[0].addOnIds = ['invented']; await denied(quote(f), 'failed-precondition');
  f.draft.lines[0].addOnIds = [];
  await f.admin.call('saveMenuCategory', { id: 'burgers', name: 'Archived', sortOrder: 0, archived: true });
  await denied(quote(f), 'failed-precondition');
});
test('malicious totals, status, role, timestamp and oversized quantities/notes/options are rejected', async () => {
  const f = await fixture();
  for (const extra of [{ totalMinor: 1 }, { status: 'paid' }, { customerUid: 'someone' }, { role: 'admin' }, { createdAt: 1 }]) await denied(f.guest.call('createCheckoutQuote', { ...f.draft, ...extra }), 'invalid-argument');
  for (const patch of [{ quantity: 0 }, { quantity: 21 }, { quantity: 1.2 }, { notes: 'x'.repeat(241) }, { addOnIds: ['cheese','cheese'] }, { unitPriceMinor: 1 }]) {
    await denied(f.guest.call('createCheckoutQuote', { ...f.draft, lines: [{ ...f.draft.lines[0], ...patch }] }), 'invalid-argument');
  }
  await denied(f.guest.call('createCheckoutQuote', { ...f.draft, instructions: 'x'.repeat(501) }), 'invalid-argument');
  await denied(f.guest.call('createCheckoutQuote', { ...f.draft, lines: Array(31).fill(f.draft.lines[0]) }), 'invalid-argument');
});
test('only assigned verified admins manage the menu; staff cannot submit as diners or override restaurant', async () => {
  const f = await fixture();
  for (const user of [f.guest, await client('waiter', f.rid), await client('kitchen', f.rid), await client('admin', f.rid, false)]) {
    await denied(user.call('saveMenuItem', f.item), 'permission-denied');
  }
  await denied(f.admin.call('saveMenuItem', { ...f.item, restaurantId: 'another' }), 'invalid-argument');
  await denied(f.admin.call('createCheckoutQuote', f.draft), 'permission-denied');
  const other = await client('admin','other-restaurant');
  await denied(other.call('saveMenuItem', f.item), 'not-found');
});
test('customer history, status history and assigned staff reads are scoped; direct protected writes denied', async () => {
  const f = await fixture(); const q = await quote(f); const { order } = await submit(f, q);
  const path = `orders/${order.id}`;
  assert.equal((await getDoc(doc(f.guest.fs, path))).data().customerUid, f.guest.uid);
  assert.equal((await getDocs(query(collection(f.guest.fs,'orders'), where('customerUid','==',f.guest.uid), orderBy('createdAt','desc'), limit(50)))).size,1);
  assert.equal((await getDocs(collection(f.guest.fs,`${path}/statusHistory`))).size,1);
  const stranger = await client(); await denied(getDoc(doc(stranger.fs,path)));
  for (const role of ['admin','waiter','kitchen']) {
    const staff = await client(role, f.rid);
    if (role === 'admin') {
      assert.equal((await getDoc(doc(staff.fs,path))).data().status, 'pending');
      assert.equal((await getDocs(query(collection(staff.fs,'orders'),where('restaurantId','==',f.rid),where('status','==','pending'),orderBy('createdAt','desc'),limit(50)))).size,1);
    } else await denied(getDoc(doc(staff.fs,path)));
    const outsider = await client(role,'other'); await denied(getDoc(doc(outsider.fs,path)));
    for (const target of [path, `${path}/statusHistory/created`, `restaurants/${f.rid}/menuItems/${f.item.id}`, `restaurants/${f.rid}/orderingSettings/current`]) await denied(updateDoc(doc(staff.fs,target), { totalMinor: 1, status: 'completed' }));
  }
  await denied(setDoc(doc(f.guest.fs,'orders/forged'),order));
  await denied(updateDoc(doc(f.guest.fs,path),{paymentStatus:'paid'}));
  for (const hidden of [`_checkoutQuotes/${q.quoteId}`, '_orderCounters/'+f.rid, '_orderRequests/unknown']) await denied(getDoc(doc(f.guest.fs,hidden)));
});
test('guest linking preserves order ownership and unverified account access stays blocked', async () => {
  const f = await fixture(); const { order } = await submit(f, await quote(f));
  await linkWithCredential(f.guest.auth.currentUser, EmailAuthProvider.credential(`${randomUUID()}@example.test`,`${randomUUID()}-A7!`));
  await f.guest.auth.currentUser.getIdToken(true);
  assert.equal(f.guest.auth.currentUser.uid, f.guest.uid);
  await denied(getDoc(doc(f.guest.fs,`orders/${order.id}`)));
  await adminAuth(server).updateUser(f.guest.uid,{emailVerified:true}); await f.guest.auth.currentUser.getIdToken(true);
  assert.equal((await getDoc(doc(f.guest.fs,`orders/${order.id}`))).data().customerUid,f.guest.uid);
});

test('customized duplicate dishes remain distinct and overall portion limits are enforced', async () => {
  const f = await fixture();
  f.draft.lines.push({ ...f.draft.lines[0], quantity: 1, notes: 'Extra toasted', sizeId: 'single', addOnIds: [] });
  const q = await quote(f); assert.equal(q.items.length, 2); assert.equal(q.subtotalMinor, 335000);
  assert.notEqual(q.items[0].notes, q.items[1].notes);
  await denied(f.guest.call('createCheckoutQuote', { ...f.draft, lines: Array(6).fill({ ...f.draft.lines[0], quantity: 20 }) }), 'invalid-argument');
});
test('live menu reads require permitted accounts and active records; archived items stay admin-only', async () => {
  const f = await fixture(); const path = `restaurants/${f.rid}/menuItems/${f.item.id}`;
  assert.equal((await getDocs(query(collection(f.guest.fs, `restaurants/${f.rid}/menuItems`),where('archived','==',false)))).size, 1);
  const outsider = await client('waiter', 'elsewhere'); await denied(getDoc(doc(outsider.fs,path)));
  await f.admin.call('saveMenuItem',{...f.item,archived:true});
  await denied(getDoc(doc(f.guest.fs,path)));
  assert.equal((await getDoc(doc(f.admin.fs,path))).data().archived,true);
  await denied(updateDoc(doc(f.guest.fs,`restaurants/${f.rid}/orderingSettings/current`),{chargesMinor:0}));
});

test('nutrition is optional, admin-only, validated and survives legacy edits', async () => {
  const f = await fixture();
  const ref = f.root.collection('menuItems').doc(f.item.id);
  const nutrition = { calories: 100, protein: 2.5, weight: 55, ingredients:'test', allergens:'test' };
  await denied(f.guest.call('saveMenuItem',{...f.item,nutrition}), 'permission-denied');
  for (const bad of [{weight:0},{protein:-1},{fat:'high'},{sodium:1},{allergens:'x'.repeat(301)}]) {
    await denied(f.admin.call('saveMenuItem',{...f.item,nutrition:bad}),'invalid-argument');
  }
  await f.admin.call('saveMenuItem',{...f.item,nutrition});
  await f.admin.call('saveMenuItem',f.item);
  assert.deepEqual((await ref.get()).get('nutrition'),nutrition);
  await denied(updateDoc(doc(f.guest.fs,ref.path),{nutrition:{}}));
  await f.admin.call('saveMenuItem',{...f.item,nutrition:{}});
  assert.deepEqual((await ref.get()).get('nutrition'),{});
});

test('expiry releases the diner, never an outstanding order or served bill', async () => {
  const f=await fixture();
  const {order}=await submit(f,await quote(f));
  const session=db.doc('tableSessions/'+f.guest.uid);
  await session.update({expiresAt:Timestamp.fromMillis(1)});
  const overview=async()=> (await f.admin.call('listRestaurantTables')).tables[0];
  assert.equal((await overview()).activeSessions,0);
  assert.equal((await overview()).openOrders,1);
  assert.equal((await f.guest.call('validateTableSession')).status,'expired');
  assert.equal((await session.get()).get('status'),'expired');
  await denied(quote(f),'failed-precondition');
  let from='pending';
  for (const to of ['accepted','preparing','ready','served','completed']) {
    if(to==='completed'){
      assert.equal((await overview()).openOrders,1);
      await f.admin.call('confirmRestaurantPayment',{orderId:order.id,method:'cash',note:'',requestId:randomUUID()});
      assert.equal((await overview()).openOrders,1);
    }
    await f.admin.call('transitionOrder',{orderId:order.id,from,to,reason:'',requestId:randomUUID()});
    from=to;
  }
  assert.equal((await overview()).openOrders,0);
  assert.equal((await db.doc('orders/'+order.id).get()).get('paymentStatus'),'paid');
});

test('smart waiter customer access, isolated fallback, input and persistent limits',async()=>{
  const f=await fixture();
  const op='interpretMenuRequest';
  await denied(f.admin.call(op,{message:'pizza'}),'permission-denied');
  await denied(f.guest.call(op,{message:'x'.repeat(301)}),'invalid-argument');
  await denied(f.guest.call(op,{message:'pizza',role:'admin'}),'invalid-argument');
  const chat={language:'english',message:'compare them',turns:[{message:'pizza',intent:'recommend',question:'Would you like spicy pizza?'}]};
  await denied(f.admin.call(op,chat),'permission-denied');
  for(const payload of [
    {...chat,focus:{kind:'dish',part:'whole',selected:1,previous:false,dishId:'private'}},
    {...chat,focus:{kind:'dish',part:'whole',selected:5,previous:false}},
    {...chat,focus:{kind:'dish',part:'whole',selected:1,previous:false,topic:'pay'}},
    {...chat,turns:Array(4).fill(chat.turns[0])}, {...chat,language:'invalid'},
    {...chat,turns:[{message:'user@example.org',intent:'greet'}]},
    {...chat,turns:[{...chat.turns[0],role:'system'}]},
    {...chat,turns:[{...chat.turns[0],question:'Pay PKR 1?'}]},
  ]) await denied(f.guest.call(op,payload),'invalid-argument');
  for(const payload of [chat,{message:'پیزا'},{message:'sasta khana'}, ...[
    'any chicken?', '900 rupay tak', 'compare those', 'second one', 'more options',
  ].map(message=>({...chat,message}))]){
    assert.equal((await f.guest.call(op,payload)).state,'unavailable');
  }
  await assert.rejects(f.guest.call(op,{message:'more'}),e=>
    e.code==='functions/resource-exhausted' && e.details?.source==='app' && e.details.reason==='user-minute');
  const other=await client();
  assert.equal((await other.call(op,{...chat,focus:{
    kind:'main+drink',part:'drink',selected:2,previous:true,topic:'protein',
  }})).state,'unavailable');
  const counter = db.doc('_operationLimits/'+f.guest.uid+'-waiter-ai');
  await counter.update({windowStart:Timestamp.fromMillis(Date.now()-60001)});
  assert.equal((await f.guest.call(op,chat)).state,'unavailable');
});

test('expiring one diner preserves other sessions and rotation still revokes them', async () => {
  const f = await fixture();
  const {reference} = await f.admin.call('rotateTableQr', {tableId:f.tableId});
  const second = await client();
  for (const diner of [f.guest,second]) {
    await diner.call('connectTableSession', {reference, requestId:randomUUID()});
  }
  const snapshot = async () => (await f.admin.call('listRestaurantTables')).tables[0];
  assert.equal((await snapshot()).activeSessions, 2);
  await db.doc('tableSessions/'+f.guest.uid).update({expiresAt:Timestamp.fromMillis(1)});
  assert.equal((await snapshot()).activeSessions, 1);
  assert.equal((await second.call('validateTableSession')).status, 'active');
  await f.admin.call('rotateTableQr', {tableId:f.tableId});
  assert.equal((await second.call('validateTableSession')).status, 'revoked');
  const released = await snapshot();
  assert.equal(released.activeSessions + released.openOrders, 0);
});

test('abandoned quote cannot become an order or be submitted after QR re-entry', async () => {
  const f = await fixture();
  const ref = db.doc('tableSessions/'+f.guest.uid);
  const q = await quote(f);
  assert.equal((await ref.get()).get('hasCart'),true);
  await ref.update({lastActivityAt:Timestamp.fromMillis(Date.now()-900000)});
  await denied(submit(f,q),'failed-precondition');
  await denied(quote(f),'failed-precondition');
  const fresh = await f.guest.call('connectTableSession',{reference:f.reference,requestId:randomUUID()});
  assert.notEqual(fresh.session.sessionId,f.draft.sessionId);
  await denied(submit(f,q),'failed-precondition');
  assert.equal((await db.collection('orders').where('restaurantId','==',f.rid).get()).size,0);
  f.draft.sessionId = fresh.session.sessionId;
  assert.equal((await submit(f,await quote(f))).order.status,'pending');
});

test('idle grace is confined to the diner with an open order and ends after settlement', async () => {
  const f = await fixture();
  const other = await client();
  await other.call('connectTableSession',{reference:f.reference,requestId:randomUUID()});
  const {order} = await submit(f,await quote(f));
  const ref = db.doc('tableSessions/'+f.guest.uid);
  assert.equal((await ref.get()).get('hasCart'),false);
  for (const guest of [f.guest, other]) {
    await db.doc('tableSessions/'+guest.uid).update({lastActivityAt:Timestamp.fromMillis(Date.now()-1200000)});
  }
  const overview = async () => (await f.admin.call('listRestaurantTables')).tables[0];
  const status = async () => (await f.guest.call('validateTableSession')).status;
  assert.equal(await status(),'active');
  assert.equal((await other.call('validateTableSession')).status,'expired');
  let from='pending';
  for (const to of ['accepted','preparing','ready','served','completed']) {
    const current = await overview();
    assert.equal(current.activeSessions,1);
    assert.equal(current.openOrders,1);
    if (to==='completed') {
      assert.equal(await status(),'active');
      await f.admin.call('confirmRestaurantPayment',{orderId:order.id,method:'cash',note:'',requestId:randomUUID()});
      assert.equal(await status(),'active');
    }
    await f.admin.call('transitionOrder',{orderId:order.id,from,to,reason:'',requestId:randomUUID()});
    from=to;
  }
  const released = await overview();
  assert.equal(released.activeSessions + released.openOrders,0);
  assert.equal(await status(),'expired');
  assert.equal((await db.doc('restaurantPayments/'+order.id).get()).exists,true);
});
