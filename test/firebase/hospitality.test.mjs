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
const server = initializeAdmin({ projectId }, 'hospitality-tests'); const db = adminFirestore(server); const apps = [];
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
  const rid = `hospitality-${randomUUID()}`; const root = db.doc(`restaurants/${rid}`);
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

async function linked(f) {
  const email=`${randomUUID()}@example.test`,password=`${randomUUID()}-A7!`;
  await linkWithCredential(f.guest.auth.currentUser,EmailAuthProvider.credential(email,password));
  await adminAuth(server).updateUser(f.guest.uid,{emailVerified:true});
  await f.guest.auth.currentUser.reload();await f.guest.auth.currentUser.getIdToken(true);
}
async function loyalty(f,requiredStamps=5){
  await f.admin.call('saveMenuItem',{...f.item,id:'reward-drink',name:'Complimentary mint drink',options:[]});
  await f.admin.call('saveLoyaltySettings',{enabled:true,requiredStamps,minimumTotalMinor:0,rewardName:'A drink on us',description:'One complimentary drink.',menuItemId:'reward-drink'});
}
async function complete(f){
  const {order}=await submit(f,await quote(f));
  await transition(f.admin,order,'pending','accepted');await transition(f.admin,order,'accepted','preparing');
  await transition(f.admin,order,'preparing','ready');await transition(f.admin,order,'ready','served');
  await pay(f,order);await transition(f.admin,order,'served','completed');return order;
}
const ask=(f,extra={})=>f.guest.call('createWaiterRequest',{restaurantId:f.rid,sessionId:f.draft.sessionId,type:'water',message:'',key:randomUUID(),...extra});
const redeem=(f,extra={})=>f.guest.call('redeemLoyaltyReward',{restaurantId:f.rid,sessionId:f.draft.sessionId,configVersion:1,key:randomUUID(),...extra});

test('archived reward categories block policy activation and debits without losing stamps', async () => {
  const f = await fixture();
  await loyalty(f,1);
  await complete(f);
  await linked(f);
  await f.admin.call('saveMenuCategory',{id:'burgers',name:'Burgers',sortOrder:0,archived:true});
  await denied(f.admin.call('saveLoyaltySettings',{enabled:true,requiredStamps:1,minimumTotalMinor:0,
    rewardName:'Drink',description:'Complimentary drink',menuItemId:'reward-drink'}),'failed-precondition');
  await denied(redeem(f),'failed-precondition');
  const account = await f.root.collection('loyaltyAccounts').doc(f.guest.uid).get();
  assert.equal(account.data().balance,1);
  assert.equal(account.data().totalSpent,0);
});

test('an already signed-in customer disabled in Auth cannot use the existing dining session', async () => {
  const f = await fixture();
  await adminAuth(server).updateUser(f.guest.uid,{disabled:true});
  await denied(ask(f),'permission-denied');
  await denied(quote(f),'permission-denied');
});

test('assistance requires the owned live session; invalid type/message, expired, rotated and inactive sessions fail',async()=>{
  const f=await fixture(),other=await client();
  await denied(other.call('createWaiterRequest',{restaurantId:f.rid,sessionId:f.draft.sessionId,type:'water',message:'',key:randomUUID()}),'failed-precondition');
  await denied(ask(f,{type:'unknown'}),'invalid-argument');await denied(ask(f,{type:'other',message:'x'.repeat(241)}),'invalid-argument');
  await db.doc(`tableSessions/${f.guest.uid}`).update({expiresAt:Timestamp.fromMillis(1)});
  await denied(ask(f),'failed-precondition');
  await f.guest.call('connectTableSession',{reference:f.reference,requestId:randomUUID()});
  await f.admin.call('rotateTableQr',{tableId:f.tableId});await denied(ask(f),'failed-precondition');
});
test('concurrent duplicate assistance requests return one active record and one notification; keys bind payloads',async()=>{
  const f=await fixture(),key=randomUUID();
  const results=await Promise.all([ask(f,{key}),ask(f,{key}),ask(f)]);
  assert.equal(new Set(results.map(r=>r.requestId)).size,1);
  assert.equal((await db.collection('waiterRequests').where('customerUid','==',f.guest.uid).get()).size,1);
  assert.equal((await db.collection('notifications').where('recipientUid','==',f.guest.uid).get()).size,1);
  await denied(ask(f,{key,type:'bill'}),'already-exists');
  for(let i=0;i<4;i++)await ask(f);
  await denied(ask(f),'resource-exhausted');
});
test('waiter/admin lifecycle, own unacknowledged cancellation and terminal protection are trusted',async()=>{
  const f=await fixture(),waiter=await client('waiter',f.rid),kitchen=await client('kitchen',f.rid),outsider=await client('admin','outside');
  const {requestId:id}=await ask(f);
  for(const staff of [kitchen,outsider])await denied(staff.call('updateWaiterRequest',{id,to:'acknowledged'}),'permission-denied');
  await denied(waiter.call('updateWaiterRequest',{id,to:'resolved'}),'failed-precondition');
  const outcomes=await Promise.all([waiter.call('updateWaiterRequest',{id,to:'acknowledged'}),f.admin.call('updateWaiterRequest',{id,to:'acknowledged'})]);
  assert.equal(outcomes.filter(r=>r.applied).length,1);
  await denied(f.guest.call('updateWaiterRequest',{id,to:'cancelled'}),'failed-precondition');
  await waiter.call('updateWaiterRequest',{id,to:'resolved'});
  assert.equal((await getDoc(doc(f.guest.fs,`waiterRequests/${id}`))).data().status,'resolved');
  const next=await ask(f);assert.notEqual(next.requestId,id);
  await f.guest.call('updateWaiterRequest',{id:next.requestId,to:'cancelled'});
  await denied(waiter.call('updateWaiterRequest',{id:next.requestId,to:'acknowledged'}),'failed-precondition');
  const events=(await db.collection('notifications').where('recipientUid','==',f.guest.uid).get()).docs.map(d=>d.data().event);
  assert.equal(events.filter(e=>e==='assistance_acknowledged').length,1);
  assert.equal((await getDocs(query(collection(kitchen.fs,'restaurantNotifications'),where('restaurantId','==',f.rid),where('recipientRole','==','kitchen'),limit(50)))).size,0);
});
test('assistance reads/writes are own or restaurant waiter/admin only, including disabled membership',async()=>{
  const f=await fixture(),other=await client(),waiter=await client('waiter',f.rid),kitchen=await client('kitchen',f.rid);
  const {requestId:id}=await ask(f,{type:'other',message:'Please help with the seating.'});
  const path=`waiterRequests/${id}`;
  assert.equal((await getDoc(doc(waiter.fs,path))).data().message,'Please help with the seating.');
  await denied(getDoc(doc(other.fs,path)));await denied(getDoc(doc(kitchen.fs,path)));
  for(const c of [f.guest,f.admin,waiter])await denied(updateDoc(doc(c.fs,path),{status:'resolved'}));
  await db.doc(`staffMembers/${waiter.uid}`).update({active:false,version:2});
  await denied(getDoc(doc(waiter.fs,path)));await denied(waiter.call('updateWaiterRequest',{id,to:'acknowledged'}),'permission-denied');
});
test('registered review eligibility rejects guest/unpaid/foreign orders, invalid ratings and comments',async()=>{
  const f=await fixture(),{order}=await submit(f,await quote(f));
  const data={orderId:order.id,overall:5,ratings:{food:4},comment:'Good meal'};
  await denied(f.guest.call('submitCustomerReview',data),'permission-denied');
  await linked(f);await denied(f.guest.call('submitCustomerReview',data),'failed-precondition');
  for(const extra of [{overall:0},{overall:6},{overall:1.5},{ratings:{service:6}},{ratings:{admin:5}},{comment:'x'.repeat(1001)}])await denied(f.guest.call('submitCustomerReview',{...data,...extra}),'invalid-argument');
  const other=await client();await linked({...f,guest:other});await denied(other.call('submitCustomerReview',data),'permission-denied');
});
test('review is immutable, private and unique; exact retries and rating aggregates remain accurate',async()=>{
  const f=await fixture(),order=await complete(f);await linked(f);
  const data={orderId:order.id,overall:4,ratings:{food:5,service:3},comment:'Fresh food.'};
  await Promise.all([f.guest.call('submitCustomerReview',data),f.guest.call('submitCustomerReview',{...data,ratings:{service:3,food:5}})]);
  const review=(await getDoc(doc(f.guest.fs,`reviews/${order.id}`))).data();assert.equal(review.visibility,'private_management');
  const stats=(await getDoc(doc(f.admin.fs,`restaurantReviewStats/${f.rid}`))).data();assert.equal(stats.count,1);assert.equal(stats.sum,4);assert.equal(stats.distribution['4'],1);assert.deepEqual(stats.dimensions.food,{sum:5,count:1});
  await denied(f.guest.call('submitCustomerReview',{...data,overall:5}),'already-exists');
  for(const role of ['waiter','kitchen']){const c=await client(role,f.rid);await denied(getDoc(doc(c.fs,`reviews/${order.id}`)));await denied(getDoc(doc(c.fs,`restaurantReviewStats/${f.rid}`)));}
  await denied(updateDoc(doc(f.admin.fs,`reviews/${order.id}`),{overall:5,comment:'Staff overwrite'}));
});
test('five real completed paid guest orders earn five immutable stamps; linking never awards again',async()=>{
  const f=await fixture();await loyalty(f);const orders=[];
  for(let i=0;i<5;i++)orders.push(await complete(f));
  const path=`restaurants/${f.rid}/loyaltyAccounts/${f.guest.uid}`;
  let account=(await getDoc(doc(f.guest.fs,path))).data();assert.equal(account.balance,5);assert.equal(account.totalEarned,5);
  await denied(redeem(f),'permission-denied');await linked(f);
  await transition(f.admin,orders[0],'served','completed');
  account=(await getDoc(doc(f.guest.fs,path))).data();assert.equal(account.balance,5);
  assert.equal((await db.collection('loyaltyTransactions').where('restaurantId','==',f.rid).get()).size,5);
  const events=(await db.collection('notifications').where('recipientUid','==',f.guest.uid).get()).docs.map(d=>d.data().event);
  assert.equal(events.filter(e=>e==='stamp_earned').length,5);assert.equal(events.filter(e=>e==='reward_unlocked').length,1);
});
test('unpaid/rejected orders and disabled/minimum policies do not earn stamps',async()=>{
  const f=await fixture();await loyalty(f);const {order}=await submit(f,await quote(f));
  await transition(f.admin,order,'pending','rejected',{reason:'Ingredients unavailable'});
  assert.equal((await db.doc(`loyaltyTransactions/earn-${order.id}`).get()).exists,false);
  await f.admin.call('saveLoyaltySettings',{enabled:true,requiredStamps:5,minimumTotalMinor:99999999,rewardName:'Drink',description:'One drink',menuItemId:'reward-drink'});
  const excluded=await complete(f);assert.equal((await db.doc(`loyaltyTransactions/earn-${excluded.id}`).get()).exists,false);
  await f.admin.call('saveLoyaltySettings',{enabled:false,requiredStamps:5,minimumTotalMinor:0,rewardName:'Drink',description:'One drink',menuItemId:'reward-drink'});
  const paused=await complete(f);assert.equal((await db.doc(`loyaltyTransactions/earn-${paused.id}`).get()).exists,false);
});
test('redemption needs verified account, current matching session, sufficient balance and active unchanged configuration',async()=>{
  const f=await fixture();await loyalty(f);await linked(f);await denied(redeem(f),'failed-precondition');
  await denied(redeem(f,{configVersion:99}),'failed-precondition');
  await db.doc(`tableSessions/${f.guest.uid}`).update({expiresAt:Timestamp.fromMillis(1)});await denied(redeem(f),'failed-precondition');
  const kitchen=await client('kitchen',f.rid);await denied(kitchen.call('redeemLoyaltyReward',{restaurantId:f.rid,sessionId:f.draft.sessionId,configVersion:1,key:randomUUID()}),'permission-denied');
});
test('concurrent redemption and retries debit once, preserve snapshots and immutable ledger totals, and fulfil once',async()=>{
  const f=await fixture();await loyalty(f,1);await complete(f);await linked(f);
  const key=randomUUID();const result=await Promise.all([redeem(f,{key}),redeem(f,{key}),redeem(f)]);
  assert.equal(new Set(result.map(r=>r.redemptionId)).size,1);const id=result[0].redemptionId;
  const path=`restaurants/${f.rid}/loyaltyAccounts/${f.guest.uid}`;const balance=(await getDoc(doc(f.guest.fs,path))).data();assert.equal(balance.balance,0);assert.equal(balance.totalSpent,1);
  assert.equal((await db.collection('loyaltyTransactions').where('restaurantId','==',f.rid).get()).docs.reduce((n,d)=>n+d.data().stamps,0),0);
  await f.admin.call('saveLoyaltySettings',{enabled:false,requiredStamps:5,minimumTotalMinor:0,rewardName:'Different reward',description:'Changed',menuItemId:'reward-drink'});
  const old=(await getDoc(doc(f.guest.fs,`rewardRedemptions/${id}`))).data();assert.equal(old.rewardName,'A drink on us');assert.equal(old.costStamps,1);
  const waiter=await client('waiter',f.rid);const fulfilled=await Promise.all([waiter.call('fulfilLoyaltyReward',{id}),f.admin.call('fulfilLoyaltyReward',{id})]);assert.equal(fulfilled.filter(r=>r.applied).length,1);
  assert.equal((await redeem(f,{key})).redemptionId,id);
  const totals=(await getDoc(doc(f.admin.fs,`restaurantLoyaltyStats/${f.rid}`))).data();
  assert.equal(totals.earnedStamps,1);assert.equal(totals.spentStamps,1);assert.equal(totals.issuedRewards,1);assert.equal(totals.pendingRewards,0);assert.equal(totals.fulfilledRewards,1);
  await denied(redeem(f,{key,configVersion:2}),'already-exists');
  const notices=(await db.collection('notifications').where('recipientUid','==',f.guest.uid).get()).docs.map(d=>d.data().event);assert.equal(notices.filter(e=>e==='reward_redeemed').length,1);assert.equal(notices.filter(e=>e==='reward_fulfilled').length,1);
});
test('loyalty balances/transactions/redemptions stay own or authorized; kitchen, cross-restaurant, direct writes and disabled staff fail',async()=>{
  const f=await fixture();await loyalty(f,1);await complete(f);await linked(f);const {redemptionId:id}=await redeem(f);
  const other=await client(),kitchen=await client('kitchen',f.rid),outside=await client('admin','outside'),waiter=await client('waiter',f.rid);
  const accountPath=`restaurants/${f.rid}/loyaltyAccounts/${f.guest.uid}`;
  for(const c of [other,kitchen,outside]){await denied(getDoc(doc(c.fs,accountPath)));await denied(getDoc(doc(c.fs,`rewardRedemptions/${id}`)));}
  for(const c of [f.guest,f.admin,waiter]){
    await denied(setDoc(doc(c.fs,accountPath),{balance:500,customerUid:f.guest.uid}));
    await denied(setDoc(doc(c.fs,`loyaltyTransactions/forged`),{restaurantId:f.rid,customerUid:f.guest.uid,stamps:500}));
    await denied(updateDoc(doc(c.fs,`rewardRedemptions/${id}`),{status:'fulfilled'}));
  }
  await denied(outside.call('fulfilLoyaltyReward',{id}),'permission-denied');await denied(kitchen.call('fulfilLoyaltyReward',{id}),'permission-denied');
  await denied(waiter.call('saveLoyaltySettings',{enabled:false}),'permission-denied');
  await db.doc(`staffMembers/${waiter.uid}`).update({active:false,version:2});await denied(waiter.call('fulfilLoyaltyReward',{id}),'permission-denied');
});
