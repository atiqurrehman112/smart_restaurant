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
import { getFirestore, connectFirestoreEmulator, getDoc, getDocs, doc, collection, query, where, orderBy, limit, updateDoc, setDoc, onSnapshot, serverTimestamp } from 'firebase/firestore';
if (process.env.FIRESTORE_EMULATOR_HOST !== '127.0.0.1:8086' || process.env.FIREBASE_AUTH_EMULATOR_HOST !== '127.0.0.1:9098') throw Error('Use isolated emulators only.');
const projectId = 'demo-smart-restaurant-tests';
const server = initializeAdmin({ projectId }, 'notification-tests'); const db = adminFirestore(server); const apps = [];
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
  const rid = `notices-${randomUUID()}`; const root = db.doc(`restaurants/${rid}`);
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

const inbox = (user, f, role) => query(collection(user.fs, role ? 'restaurantNotifications' : 'notifications'),
  ...(role ? [where('restaurantId','==',f.rid),where('recipientRole','==',role)] : [where('recipientUid','==',user.uid)]),
  orderBy('createdAt','desc'),limit(50));

test('atomic live notifications and actual status timestamps through separate customer/waiter/kitchen/admin sessions', async () => {
  const f=await placed(); const seen=new Set();
  const stop=onSnapshot(inbox(f.guest,f), snapshot=>snapshot.docs.forEach(d=>seen.add(d.data().event)));
  try {
    await served(f); await pay(f,f.order); await transition(f.admin,f.order,'served','completed');
    const events=['submitted','accepted','preparing','ready','served','payment_confirmed','completed'];
    for(let i=0;i<100 && seen.size<events.length;i++)await new Promise(r=>setTimeout(r,30));
    assert.deepEqual([...seen].sort(),events.sort());
    const notices=(await getDocs(inbox(f.guest,f))).docs.map(d=>d.data());
    const history=(await getDocs(query(collection(f.guest.fs,`orders/${f.order.id}/statusHistory`),orderBy('createdAt'),limit(20)))).docs.map(d=>d.data());
    for(const notice of notices){
      assert.equal(notice.orderId,f.order.id); assert.ok(notice.createdAt instanceof Timestamp || typeof notice.createdAt.toMillis==='function');
      const event=history.find(e=>notice.event==='submitted' ? e.status==='pending' : notice.event==='payment_confirmed' ? e.event==='payment_confirmed' : e.status===notice.event && e.event!=='payment_confirmed');
      assert.equal(notice.createdAt.toMillis(),event.createdAt.toMillis());
    }
    for(const [user,role,expected] of [[f.admin,'admin',7],[f.waiter,'waiter',5],[f.kitchen,'kitchen',3]]){
      const docs=(await getDocs(inbox(user,f,role))).docs;
      assert.equal(docs.length,expected);
      for(const doc of docs)for(const forbidden of ['customerUid','recipientUid','sessionId','totalMinor','paymentStatus','instructions','items','staffUid'])assert.equal(doc.data()[forbidden],undefined);
    }
  } finally {stop();}
});

test('duplicate/concurrent order, status and payment retries never duplicate events', async()=>{
  const f=await fixture(),q=await quote(f),key=randomUUID();
  const [{order}]=await Promise.all([submit(f,q,key),submit(f,q,key)]);
  const requestId=randomUUID(),data={orderId:order.id,from:'pending',to:'accepted',reason:'',requestId};
  await Promise.all([f.admin.call('transitionOrder',data),f.admin.call('transitionOrder',data)]);
  assert.equal((await db.collection('notifications').where('orderId','==',order.id).get()).size,2);
  assert.equal((await db.collection('restaurantNotifications').where('orderId','==',order.id).get()).size,5);
  await transition(f.admin,order,'accepted','preparing');await transition(f.admin,order,'preparing','ready');await transition(f.admin,order,'ready','served');
  await Promise.all([pay(f,order),pay(f,order)]);
  assert.equal((await db.collection('notifications').where('orderId','==',order.id).where('event','==','payment_confirmed').get()).size,1);
  await denied(f.guest.call('submitOrder',{quoteId:q.quoteId,key,event:'completed',recipientUid:f.admin.uid}),'invalid-argument');
});

test('rejection and cancellation carry real history reasons and generate one intended event',async()=>{
  for(const status of ['rejected','cancelled']){
    const f=await placed();await transition(f.admin,f.order,'pending',status,{reason:'Kitchen unable to fulfil request'});
    const history=(await getDoc(doc(f.guest.fs,`orders/${f.order.id}/statusHistory/transition-${status}`))).data();
    assert.equal(history.reason,'Kitchen unable to fulfil request');
    const notices=(await getDocs(inbox(f.guest,f))).docs.map(d=>d.data());assert.equal(notices.filter(d=>d.event===status).length,1);
    assert.equal((await getDocs(inbox(f.kitchen,f,'kitchen'))).size,0);
  }
});

test('private read/unread receipts and mark-all cursor accept only server timestamps and authorized notification IDs',async()=>{
  const f=await placed();const own=(await getDocs(inbox(f.guest,f))).docs[0];
  const read=doc(f.guest.fs,`notificationState/${f.guest.uid}/reads/${own.id}`);
  await setDoc(read,{readAt:serverTimestamp()});assert.ok((await getDoc(read)).data().readAt);
  await denied(setDoc(read,{readAt:serverTimestamp(),recipientUid:f.admin.uid}));
  await denied(setDoc(read,{readAt:new Date(0)}));
  await denied(setDoc(doc(f.admin.fs,`notificationState/${f.guest.uid}/reads/${own.id}`),{readAt:serverTimestamp()}));
  await denied(setDoc(doc(f.guest.fs,`notificationState/${f.guest.uid}/reads/unknown`),{readAt:serverTimestamp()}));
  const cursor=doc(f.guest.fs,`notificationState/${f.guest.uid}`);
  await setDoc(cursor,{scope:'customer',readThrough:serverTimestamp()});
  const through=(await getDoc(cursor)).data().readThrough;assert.ok(through.toMillis()>=own.data().createdAt.toMillis());
  await denied(setDoc(cursor,{scope:'admin',readThrough:serverTimestamp()}));
  const roleNotice=(await getDocs(inbox(f.waiter,f,'waiter'))).docs[0];
  await setDoc(doc(f.waiter.fs,`notificationState/${f.waiter.uid}/reads/${roleNotice.id}`),{readAt:serverTimestamp()});
  await setDoc(doc(f.waiter.fs,`notificationState/${f.waiter.uid}`),{scope:`${f.rid}:waiter:1`,readThrough:serverTimestamp()});
  await denied(getDoc(doc(f.kitchen.fs,`notificationState/${f.waiter.uid}`)));
});

test('cross-user, cross-role, cross-restaurant and unbounded notification reads/writes are denied',async()=>{
  const f=await placed(),other=await client(),outsider=await client('admin','different-restaurant');
  const own=(await getDocs(inbox(f.guest,f))).docs[0],staff=(await getDocs(inbox(f.admin,f,'admin'))).docs[0];
  await denied(getDoc(doc(other.fs,`notifications/${own.id}`)));
  await denied(getDocs(query(collection(other.fs,'notifications'),where('recipientUid','==',f.guest.uid),limit(50))));
  assert.equal((await getDocs(inbox(other,f))).size,0);
  await denied(getDoc(doc(f.waiter.fs,`restaurantNotifications/${staff.id}`)));
  await denied(getDoc(doc(outsider.fs,`restaurantNotifications/${staff.id}`)));
  await denied(getDocs(query(collection(f.guest.fs,'notifications'),where('recipientUid','==',f.guest.uid))));
  for(const user of [f.guest,f.admin,f.waiter,f.kitchen]){
    await denied(setDoc(doc(user.fs,`notifications/forged`),{...own.data(),recipientUid:user.uid}));
    await denied(updateDoc(doc(user.fs,`notifications/${own.id}`),{event:'completed'}));
    await denied(setDoc(doc(user.fs,`restaurantNotifications/forged`),{...staff.data(),recipientRole:'admin'}));
  }
});

test('disabled or stale staff membership loses event/read-state access immediately',async()=>{
  const f=await placed();const notice=(await getDocs(inbox(f.waiter,f,'waiter'))).docs[0];
  await db.doc(`staffMembers/${f.waiter.uid}`).update({active:false,version:2});
  await denied(getDoc(doc(f.waiter.fs,`restaurantNotifications/${notice.id}`)));
  await denied(getDocs(inbox(f.waiter,f,'waiter')));
  await denied(setDoc(doc(f.waiter.fs,`notificationState/${f.waiter.uid}/reads/${notice.id}`),{readAt:serverTimestamp()}));
  await denied(setDoc(doc(f.waiter.fs,`notificationState/${f.waiter.uid}`),{scope:`${f.rid}:waiter:1`,readThrough:serverTimestamp()}));
});

test('guest linking keeps the same private notification and order ownership',async()=>{
  const f=await placed(),uid=f.guest.uid;
  const email=`${randomUUID()}@example.test`,password=`${randomUUID()}-A7!`;
  await linkWithCredential(f.guest.auth.currentUser,EmailAuthProvider.credential(email,password));
  assert.equal(f.guest.auth.currentUser.uid,uid);
  await adminAuth(server).updateUser(uid,{emailVerified:true});
  await f.guest.auth.currentUser.reload();await f.guest.auth.currentUser.getIdToken(true);
  assert.equal((await getDocs(inbox(f.guest,f))).size,1);
  assert.equal((await getDoc(doc(f.guest.fs,`orders/${f.order.id}`))).data().customerUid,uid);
});
