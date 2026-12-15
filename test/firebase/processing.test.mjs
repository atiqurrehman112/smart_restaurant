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
import { getFirestore, connectFirestoreEmulator, getDoc, getDocs, doc, collection, query, where, orderBy, limit, updateDoc, setDoc, onSnapshot } from 'firebase/firestore';
if (process.env.FIRESTORE_EMULATOR_HOST !== '127.0.0.1:8086' || process.env.FIREBASE_AUTH_EMULATOR_HOST !== '127.0.0.1:9098') throw Error('Use isolated emulators only.');
const projectId = 'demo-smart-restaurant-tests';
const server = initializeAdmin({ projectId }, 'processing-tests'); const db = adminFirestore(server); const apps = [];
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
  const rid = `processing-${randomUUID()}`; const root = db.doc(`restaurants/${rid}`);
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
  return { rid, root, admin, guest, item, draft, tableId };
}
async function quote(f) { return f.guest.call('createCheckoutQuote', f.draft); }
async function submit(f, q, key = randomUUID()) { return f.guest.call('submitOrder', { quoteId: q.quoteId, key }); }

const transition = (staff, order, from, to, extra = {}) => staff.call('transitionOrder', { orderId: order.id, from, to, reason: '', requestId: randomUUID(), ...extra });
const pay = (f, order, extra = {}) => f.admin.call('confirmRestaurantPayment', { orderId: order.id, method: 'cash', note: '', requestId: randomUUID(), ...extra });
async function placed() {
  const f = await fixture(); const { order } = await submit(f, await quote(f));
  return { ...f, order, waiter: await client('waiter', f.rid), kitchen: await client('kitchen', f.rid) };
}
async function served(f) {
  await transition(f.waiter, f.order, 'pending', 'accepted');
  await transition(f.kitchen, f.order, 'accepted', 'preparing');
  await transition(f.kitchen, f.order, 'preparing', 'ready');
  await transition(f.waiter, f.order, 'ready', 'served');
}

test('full real customer/table/order, waiter, kitchen, manual payment and completion lifecycle', async () => {
  const f = await placed(); await served(f);
  await denied(transition(f.admin, f.order, 'served', 'completed'), 'failed-precondition');
  await pay(f, f.order); await transition(f.admin, f.order, 'served', 'completed');
  const order = (await getDoc(doc(f.guest.fs, `orders/${f.order.id}`))).data();
  assert.equal(order.status, 'completed'); assert.equal(order.paymentStatus, 'paid');
  assert.equal(order.totalMinor, f.order.totalMinor); assert.equal(order.customerUid, f.guest.uid);
  const history = await db.collection(`orders/${f.order.id}/statusHistory`).get(); assert.equal(history.size, 7);
  for (const event of history.docs.filter(d => d.id !== 'created')) {
    assert.ok(event.data().createdAt instanceof Timestamp); assert.ok(event.data().staffUid); assert.ok(event.data().role);
  }
  const payment = (await db.doc(`restaurantPayments/${f.order.id}`).get()).data();
  assert.equal(payment.amountMinor, order.totalMinor); assert.equal(payment.currency, 'PKR'); assert.equal(payment.method, 'cash');
});
test('invalid/backward transitions, protected terminal states and staff role restrictions', async () => {
  const f = await placed();
  for (const [from,to] of [['pending','ready'],['accepted','pending'],['served','preparing'],['completed','accepted'],['__proto__','accepted']]) await denied(transition(f.admin,f.order,from,to),'permission-denied');
  await denied(transition(f.kitchen,f.order,'pending','accepted'),'permission-denied');
  await denied(transition(f.waiter,f.order,'accepted','preparing'),'permission-denied');
  await denied(transition(f.waiter,f.order,'pending','cancelled',{reason:'Changed mind'}),'permission-denied');
  await denied(f.waiter.call('confirmRestaurantPayment',{orderId:f.order.id,requestId:randomUUID(),method:'cash'}),'permission-denied');
  await transition(f.admin,f.order,'pending','rejected',{reason:'Unavailable ingredients'});
  await denied(transition(f.admin,f.order,'pending','accepted'),'failed-precondition');
  await denied(pay(f,f.order),'failed-precondition');
});
test('rejection and cancellation reasons, unpaid cancellation policy and history snapshots', async () => {
  const f = await placed();
  for (const to of ['rejected','cancelled']) await denied(transition(f.admin,f.order,'pending',to),'invalid-argument');
  await transition(f.admin,f.order,'pending','accepted');
  await transition(f.admin,f.order,'accepted','cancelled',{reason:'Customer left before preparation'});
  const event = (await db.doc(`orders/${f.order.id}/statusHistory/transition-cancelled`).get()).data();
  assert.equal(event.previousStatus,'accepted'); assert.equal(event.reason,'Customer left before preparation');
  await denied(pay(f,f.order),'failed-precondition');
});
test('concurrent accepts and duplicate requests create one history event; keys bind their intended action', async () => {
  const f=await placed(); const requestId=randomUUID();
  const data={orderId:f.order.id,from:'pending',to:'accepted',reason:'',requestId};
  const results=await Promise.all([f.admin.call('transitionOrder',data),f.admin.call('transitionOrder',{requestId,reason:'',to:'accepted',from:'pending',orderId:f.order.id}),transition(f.waiter,f.order,'pending','accepted')]);
  assert.equal(results.filter(v=>v.applied).length,1);
  assert.equal((await db.collection(`orders/${f.order.id}/statusHistory`).get()).size,2);
  await denied(f.admin.call('transitionOrder',{...data,from:'accepted',to:'preparing'}),'already-exists');
});
test('already applied transitions reserve the retry key', async () => {
  const f=await placed();
  await transition(f.waiter,f.order,'pending','accepted');
  const data={orderId:f.order.id,from:'pending',to:'accepted',requestId:randomUUID()};
  assert.equal((await f.admin.call('transitionOrder',data)).applied,false);
  await denied(f.admin.call('transitionOrder',{...data,from:'accepted',to:'preparing'}),'already-exists');
});
test('payment confirmation uses authoritative amounts, rejects arbitrary values and prevents duplicates', async () => {
  const f=await placed(); await served(f);
  await denied(pay(f,f.order,{amountMinor:1}),'invalid-argument');
  await denied(pay(f,f.order,{method:'other'}),'invalid-argument');
  await Promise.all([pay(f,f.order),pay(f,f.order)]);
  assert.equal((await db.collection('restaurantPayments').where('orderId','==',f.order.id).get()).size,1);
  assert.equal((await db.collection(`orders/${f.order.id}/statusHistory`).where('event','==','payment_confirmed').get()).size,1);
  const requestId=randomUUID();
  assert.equal((await pay(f,f.order,{requestId})).applied,false);
  await denied(pay(f,f.order,{requestId,method:'card_counter'}),'already-exists');
  await denied(pay(f,f.order,{method:'card_counter'}),'failed-precondition');
  await denied(transition(f.admin,f.order,'accepted','cancelled',{reason:'No refund workflow'}),'failed-precondition');
});
test('kitchen projections exclude identity, financial and session fields; full orders and payments stay private', async () => {
  const f=await placed(); const path=`operationalOrders/${f.order.id}`;
  await denied(getDoc(doc(f.kitchen.fs,path)));
  await transition(f.waiter,f.order,'pending','accepted');
  const data=(await getDoc(doc(f.kitchen.fs,path))).data();
  for(const key of ['customerUid','sessionId','totalMinor','subtotalMinor','chargesMinor','paymentStatus','email']) assert.equal(data[key],undefined);
  for(const item of data.items) for(const key of ['priceMinor','unitPriceMinor','totalMinor','itemId']) assert.equal(item[key],undefined);
  assert.equal(data.items[0].notes,'No onions'); assert.equal(data.items[0].size.name,'Double');
  for(const staff of [f.waiter,f.kitchen]) {
    await denied(getDoc(doc(staff.fs,`orders/${f.order.id}`)));
    await denied(getDoc(doc(staff.fs,`restaurantPayments/${f.order.id}`)));
    await denied(getDoc(doc(staff.fs,`restaurantDaily/${f.rid}--${(await f.admin.call('getOperationsContext')).today}`)));
    await denied(updateDoc(doc(staff.fs,path),{status:'ready'}));
  }
});
test('cross-restaurant operations and operational queries cannot escape trusted assignment', async () => {
  const f=await placed(); const outsider=await client('admin','outsider');
  await denied(transition(outsider,f.order,'pending','accepted'),'permission-denied');
  await denied(getDoc(doc(outsider.fs,`operationalOrders/${f.order.id}`)));
  await denied(outsider.call('setStaffAccess',{uid:f.waiter.uid,role:'kitchen',active:true}),'permission-denied');
});
test('live kitchen queue receives actual server state updates without exposing pending orders', async () => {
  const f=await placed();
  const queryRef=query(collection(f.kitchen.fs,'operationalOrders'),where('restaurantId','==',f.rid),where('status','in',['accepted','preparing','ready']),orderBy('createdAt'),limit(100));
  const initial=await getDocs(queryRef); assert.equal(initial.size,0);
  const observed = new Promise((resolve,reject)=>{
    const timeout=setTimeout(()=>{stop();reject(Error('Live queue timeout'));},15000);
    const stop=onSnapshot(queryRef,s=>{if(s.docs.some(d=>d.id===f.order.id)){clearTimeout(timeout);stop();resolve();}},reject);
  });
  await transition(f.waiter,f.order,'pending','accepted'); await observed;
});
test('trusted aggregate counts and revenue update atomically, only paid dishes count as popular', async () => {
  const f=await placed(); const day=(await f.admin.call('getOperationsContext')).today;
  const ref=db.doc(`restaurantDaily/${f.rid}--${day}`);
  let value=(await ref.get()).data(); assert.equal(value.orderCount,1); assert.equal(value.statusCounts.pending,1); assert.equal(value.confirmedSalesMinor,0); assert.deepEqual(value.popular,{});
  await served(f); await pay(f,f.order); await pay(f,f.order); await transition(f.admin,f.order,'served','completed');
  value=(await ref.get()).data(); assert.equal(value.orderCount,1); assert.equal(value.statusCounts.pending,0); assert.equal(value.statusCounts.completed,1);
  assert.equal(value.confirmedSalesMinor,f.order.totalMinor); assert.equal(value.paidCount,1); assert.equal(value.popular['dish-one'].quantity,2); assert.equal(value.preparationCount,1);
});
test('only authorized admins create emulator staff; existing identities and owner/admin accounts are protected', async () => {
  const f=await placed();const email=`invite-${randomUUID()}@example.test`;
  await denied(f.waiter.call('inviteRestaurantStaff',{displayName:'No',email,role:'kitchen'}),'permission-denied');
  await denied(f.admin.call('inviteRestaurantStaff',{displayName:'No',email,role:'admin'}),'invalid-argument');
  const result=await f.admin.call('inviteRestaurantStaff',{displayName:'New cook',email,role:'kitchen'});
  assert.deepEqual(Object.keys(result).sort(),['passwordResetSent','uid']);
  const member=(await db.doc(`staffMembers/${result.uid}`).get()).data();assert.equal(member.role,'kitchen');assert.equal(member.restaurantId,f.rid);assert.equal(member.active,true);
  const account=await adminAuth(server).getUser(result.uid);assert.equal(account.customClaims.role,'kitchen');assert.equal(account.customClaims.staffVersion,1);
  await denied(f.admin.call('setStaffAccess',{uid:f.admin.uid,role:'waiter',active:false}),'permission-denied');
  const otherAdmin=await client('admin',f.rid);
  await denied(f.admin.call('setStaffAccess',{uid:otherAdmin.uid,role:'waiter',active:false}),'permission-denied');
  const existing=await adminAuth(server).createUser({email:`existing-${randomUUID()}@example.test`});
  await denied(f.admin.call('inviteRestaurantStaff',{displayName:'Existing customer',email:existing.email,role:'waiter'}),'already-exists');
  assert.equal((await adminAuth(server).getUser(existing.uid)).customClaims?.role,undefined);
});
test('disabled staff and stale versions immediately lose protected calls and database access', async () => {
  const f=await placed(); await transition(f.waiter,f.order,'pending','accepted');
  await f.admin.call('setStaffAccess',{uid:f.kitchen.uid,role:'kitchen',active:false});
  await denied(transition(f.kitchen,f.order,'accepted','preparing'),'permission-denied');
  await denied(getDoc(doc(f.kitchen.fs,`operationalOrders/${f.order.id}`)));
  await f.admin.call('setStaffAccess',{uid:f.waiter.uid,role:'kitchen',active:true});
  await denied(transition(f.waiter,f.order,'ready','served'),'permission-denied');
  await denied(getDoc(doc(f.waiter.fs,`operationalOrders/${f.order.id}`)));
  await denied(updateDoc(doc(f.admin.fs,`staffMembers/${f.kitchen.uid}`),{active:true}));
  await denied(setDoc(doc(f.guest.fs,`staffMembers/${f.guest.uid}`),{role:'admin'}));
});
test('timezone validation and locking preserve historical analytics boundaries', async () => {
  const f=await placed(); await f.admin.call('saveOperationsSettings',{timeZone:'Asia/Karachi'});
  await denied(f.admin.call('saveOperationsSettings',{timeZone:'not-a-zone'}),'invalid-argument');
  await denied(f.admin.call('saveOperationsSettings',{timeZone:'Europe/London'}),'failed-precondition');
  const result=await f.admin.call('getOperationsContext');assert.equal(result.currency,'PKR');assert.equal(result.timeZone,'Asia/Karachi');
  await denied(f.waiter.call('saveOperationsSettings',{timeZone:'Asia/Karachi'}),'permission-denied');
});
test('reserved identifiers fail validation before protected menu/quote operations', async () => {
  const f=await fixture();
  for(const id of ['__proto__','constructor','prototype','__reserved__']) {
    await denied(f.admin.call('saveMenuItem',{...f.item,id}),'invalid-argument');
    await denied(f.guest.call('createCheckoutQuote',{...f.draft,lines:[{...f.draft.lines[0],itemId:id}]}),'invalid-argument');
  }
});

test('existing verified staff assignment preserves claims, is auditable, and never reassigns membership', async () => {
  const rid='onboard-'+randomUUID();
  await db.doc('restaurants/'+rid).set({active:true});
  const admin=await client('admin',rid), outsider=await client('admin','outside-'+rid);
  const auth=adminAuth(server);
  const email=randomUUID()+'@example.test';
  const {uid}=await auth.createUser({email,emailVerified:true});
  await auth.setCustomUserClaims(uid,{language:'ur'});
  const data={uid,email,role:'waiter'};
  const assign=(who,extra={})=>who.call('inviteRestaurantStaff',{...data,...extra});
  await denied(assign(await client()),'permission-denied');
  await denied(assign(await client('kitchen',rid)),'permission-denied');
  await denied(assign(await client('waiter',rid)),'permission-denied');
  await denied(assign(admin,{uid:admin.uid}),'permission-denied');
  await denied(assign(admin,{role:'admin'}),'permission-denied');
  await denied(assign(admin,{restaurantId:'other'}),'invalid-argument');
  assert.equal((await assign(admin)).state,'assigned');
  assert.equal((await assign(admin)).state,'unchanged');
  assert.deepEqual((await auth.getUser(uid)).customClaims,{language:'ur',role:'waiter',restaurantId:rid,staffVersion:1});
  assert.equal((await db.collection('auditLogs').where('targetUid','==',uid).where('action','==','staff.assignment.completed').get()).size,1);
  await db.doc('restaurants/outside-'+rid).set({active:true});
  await denied(assign(outsider),'failed-precondition');
  await denied(assign(admin,{role:'kitchen'}),'failed-precondition');
  await admin.call('setStaffAccess',{uid,role:'waiter',active:false});
  await denied(assign(admin),'failed-precondition');
  assert.equal((await auth.getUser(uid)).customClaims.language,'ur');
  assert.equal((await db.doc('staffMembers/'+uid).get()).data().active,false);
});
test('unverified, incorrect, protected and disabled identities cannot be onboarded',async()=>{
  const rid='blocked-'+randomUUID();
  await db.doc('restaurants/'+rid).set({active:true});
  const admin=await client('admin',rid);
  const auth=adminAuth(server);
  const email=randomUUID()+'@example.test';
  const {uid}=await auth.createUser({email});
  const assign=(address=email)=>admin.call('inviteRestaurantStaff',{uid,email:address,role:'kitchen'});
  await denied(assign(),'failed-precondition');
  assert.equal((await auth.getUser(uid)).emailVerified,false);
  await auth.updateUser(uid,{emailVerified:true,disabled:true});
  await denied(assign(),'failed-precondition');
  await auth.updateUser(uid,{disabled:false});
  await denied(assign('mismatch@example.test'),'failed-precondition');
  await auth.setCustomUserClaims(uid,{role:'admin',restaurantId:rid});
  await denied(assign(),'failed-precondition');
  await auth.setCustomUserClaims(uid,null);
  const ref=db.doc('staffMembers/'+uid);
  assert.equal((await ref.get()).exists,false);
  await ref.create({uid,role:'admin',restaurantId:rid,protected:true,active:true});
  await denied(assign(),'failed-precondition');
  assert.equal((await ref.get()).data().role,'admin');
  await db.doc('staffMembers/'+admin.uid).update({active:false});
  await denied(assign(),'permission-denied');
});
