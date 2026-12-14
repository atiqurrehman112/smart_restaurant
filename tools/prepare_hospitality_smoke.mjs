import { randomUUID } from 'node:crypto';
import { mkdir, writeFile, access } from 'node:fs/promises';
import { initializeApp, deleteApp } from 'firebase/app';
import { getAuth, connectAuthEmulator, signInAnonymously, signInWithEmailAndPassword, linkWithCredential, EmailAuthProvider } from 'firebase/auth';
import { getFunctions, connectFunctionsEmulator, httpsCallable } from 'firebase/functions';
import { getAuth as adminAuth, FieldValue } from '../functions/emulator_admin.js';
import { localDatabase, demoRestaurantId } from './local_table_tools.mjs';

// Explicitly local, entirely owned restaurant namespace. No balances or paid
// statuses are seeded: five full real callable workflows earn the guest stamps.
const db=localDatabase(),rootAuth=adminAuth(),runId=randomUUID(),rid=`qa-phase8-${runId}`,since=Date.now();
try { await access('build/phase8-qa/fixture.json'); throw Error('Inspect and clean the previous owned fixture before preparing another.'); }
catch(error) { if(error.code!=='ENOENT'){await db.terminate();throw error;} }
const accounts={},apps=[];
try {
  for(const role of ['admin','waiter','kitchen']){
    const email=`qa-phase8-${role}-${randomUUID()}@example.test`,password=randomUUID();
    const user=await rootAuth.createUser({email,password,emailVerified:true,displayName:`QA ${role}`});
    await rootAuth.setCustomUserClaims(user.uid,{role,restaurantId:rid,staffVersion:1});
    await db.doc(`staffMembers/${user.uid}`).set({uid:user.uid,email,displayName:`QA ${role}`,restaurantId:rid,role,active:true,protected:role==='admin',version:1,createdAt:FieldValue.serverTimestamp()});
    accounts[role]={uid:user.uid,email,password};
  }
  await db.doc(`restaurants/${rid}`).create({id:rid,name:'Smart Restaurant QA',active:true,authVersion:1,timeZone:'Asia/Karachi',currency:'PKR',
    qaOwned:true,qaRunId:runId,qaOwnerUid:accounts.admin.uid,qaUids:Object.fromEntries(Object.entries(accounts).map(([role,a])=>[role,a.uid])),createdAt:FieldValue.serverTimestamp(),updatedAt:FieldValue.serverTimestamp()});
  for(const collection of ['menuItems','menuCategories']){
    const sample=await db.collection(`restaurants/${demoRestaurantId}/${collection}`).limit(201).get();
    if(sample.empty||sample.size>200)throw Error('Seed the normal local menu first.');
    const batch=db.batch();
    for(const item of sample.docs)batch.create(db.doc(`restaurants/${rid}/${collection}/${item.id}`),{...item.data(),restaurantId:rid,createdAt:FieldValue.serverTimestamp(),updatedAt:FieldValue.serverTimestamp()});
    await batch.commit();
  }
  await db.doc(`restaurants/${rid}/orderingSettings/current`).set({enabled:true,currency:'PKR',chargesMinor:0,updatedAt:FieldValue.serverTimestamp()});
  async function client(role){
    const app=initializeApp({projectId:'demo-smart-restaurant',apiKey:'demo-key',appId:'demo-app'},randomUUID());apps.push(app);
    const auth=getAuth(app);connectAuthEmulator(auth,'http://127.0.0.1:9099',{disableWarnings:true});
    const functions=getFunctions(app);connectFunctionsEmulator(functions,'127.0.0.1',5002);
    if(role)await signInWithEmailAndPassword(auth,accounts[role].email,accounts[role].password);else await signInAnonymously(auth);
    return {auth,call:async(name,data={})=>(await httpsCallable(functions,name)(data)).data};
  }
  const admin=await client('admin'),waiter=await client('waiter'),kitchen=await client('kitchen'),guest=await client();
  accounts.customer={uid:guest.auth.currentUser.uid};
  await db.doc(`restaurants/${rid}`).update({'qaUids.customer':accounts.customer.uid});
  await mkdir('build/phase8-qa',{recursive:true});
  await writeFile('build/phase8-qa/fixture.json',JSON.stringify({restaurantId:rid,runId,since,accounts,ready:false}),{mode:0o600});
  await admin.call('saveLoyaltySettings',{enabled:true,requiredStamps:5,minimumTotalMinor:0,rewardName:'A drink on us',description:'One complimentary mint lemonade.',menuItemId:'drink-mint'});
  const {tableId}=await admin.call('createRestaurantTable',{label:'QA Table 01',capacity:4,active:true});
  const {reference}=await admin.call('rotateTableQr',{tableId});
  const dining=await guest.call('connectTableSession',{reference,requestId:randomUUID()});
  const orderIds=[];
  for(let i=0;i<5;i++){
    const quote=await guest.call('createCheckoutQuote',{restaurantId:rid,sessionId:dining.session.sessionId,instructions:'',lines:[{itemId:'burger-smash',quantity:1,sizeId:'single',addOnIds:[],notes:''}]});
    const {order}=await guest.call('submitOrder',{quoteId:quote.quoteId,key:randomUUID()});orderIds.push(order.id);
    for(const [who,from,to] of [[waiter,'pending','accepted'],[kitchen,'accepted','preparing'],[kitchen,'preparing','ready'],[waiter,'ready','served']])await who.call('transitionOrder',{orderId:order.id,from,to,reason:'',requestId:randomUUID()});
    await admin.call('confirmRestaurantPayment',{orderId:order.id,method:'cash',note:'',requestId:randomUUID()});
    await admin.call('transitionOrder',{orderId:order.id,from:'served',to:'completed',reason:'',requestId:randomUUID()});
    console.log(`Confirmed paid completion ${i+1} of 5 in the owned QA restaurant.`);
  }
  const uid=guest.auth.currentUser.uid,email=`qa-phase8-customer-${randomUUID()}@example.test`,password=randomUUID();
  await linkWithCredential(guest.auth.currentUser,EmailAuthProvider.credential(email,password));
  await rootAuth.updateUser(uid,{emailVerified:true,displayName:'QA customer'});
  await guest.auth.currentUser.reload();await guest.auth.currentUser.getIdToken(true);
  accounts.customer={uid,email,password};
  const balance=(await db.doc(`restaurants/${rid}/loyaltyAccounts/${uid}`).get()).data();
  if(balance.balance!==5 || guest.auth.currentUser.uid!==uid)throw Error('Guest stamp/linking fixture did not preserve its ledger.');
  await guest.call('endTableSession',{sessionId:dining.session.sessionId});
  await mkdir('build/phase8-qa',{recursive:true});
  await writeFile('build/phase8-qa/fixture.json',JSON.stringify({restaurantId:rid,runId,since,accounts,tableId,orderIds,ready:true,link:`http://localhost:5001/#/table/v1/${reference}`}),{mode:0o600});
  console.log('Prepared one owned QA restaurant: five real completed/paid guest orders, five stamps, same-UID verified linking. Private fixture saved under ignored build/.');
} finally {await Promise.all(apps.map(deleteApp));await db.terminate();}
