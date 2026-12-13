import {test,after} from 'node:test';
import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import {initializeApp,deleteApp} from 'firebase-admin/app';
import {getFirestore,FieldValue,Timestamp} from 'firebase-admin/firestore';
import {getAuth} from 'firebase-admin/auth';
import {cleanupQaTables} from '../../tools/qa_table_cleanup.mjs';
const projectId='demo-smart-restaurant-tests', restaurantId='smart-restaurant-sample';
if(process.env.FIRESTORE_EMULATOR_HOST!=='127.0.0.1:8086'||process.env.FIREBASE_AUTH_EMULATOR_HOST!=='127.0.0.1:9098')throw Error('Isolated emulators required.');
const app=initializeApp({projectId},'qa-cleanup-tests'),db=getFirestore(app),auth=getAuth(app);
after(async()=>{await db.terminate();await deleteApp(app);});
async function fixture(){
 const user=await auth.createUser({email:`admin-${randomUUID()}@example.test`,emailVerified:true});
 await auth.setCustomUserClaims(user.uid,{role:'admin',restaurantId,staffVersion:1});
 return {uid:user.uid,since:Date.now()-1000};
}
async function table(owner,{mismatch=false}={}){
 const id=`qa-${randomUUID()}`,batch=db.batch();
 batch.create(db.doc(`tables/${id}`),{id,restaurantId,label:'Browser QA edited',createdAt:FieldValue.serverTimestamp()});
 batch.create(db.collection('auditLogs').doc(),{action:'table.created',actorUid:owner.uid,restaurantId,tableId:id,createdAt:mismatch?Timestamp.fromMillis(1):FieldValue.serverTimestamp()});
 batch.create(db.doc(`tableQrReferences/${id}`),{tableId:id,restaurantId,active:true});await batch.commit();return id;
}
test('QA cleanup rejects production and mismatched development endpoints before access',async()=>{
 await assert.rejects(cleanupQaTables({projectId:'smart-restaurant-cfc8a'}));
 await assert.rejects(cleanupQaTables({projectId:'demo-smart-restaurant'}));
});
test('cleanup deletes audited own tables/references and preserves unrelated same-label tables and audits',async()=>{
 const own=await fixture(),foreign=await fixture(),id=await table(own),other=await table(foreign);
 const result=await cleanupQaTables({projectId,actorUids:[own.uid],tableIds:[id,other],since:own.since});
 assert.equal(result.removed,1);assert.equal((await db.doc(`tables/${id}`).get()).exists,false);
 assert.equal((await db.doc(`tableQrReferences/${id}`).get()).exists,false);
 assert.equal((await db.doc(`tables/${other}`).get()).exists,true);
 assert.equal((await db.collection('auditLogs').where('actorUid','==',own.uid).where('action','==','table.created').get()).size,1);
});
test('orders, unknown sessions and mismatched creation evidence prevent deletion',async()=>{
 const own=await fixture(),ids=[await table(own),await table(own),await table(own,{mismatch:true})];
 await db.doc(`orders/${randomUUID()}`).set({tableId:ids[0],restaurantId});
 await db.doc(`tableSessions/${randomUUID()}`).set({tableId:ids[1],status:'ended'});
 const result=await cleanupQaTables({projectId,actorUids:[own.uid],tableIds:ids,since:0});
 assert.equal(result.removed,0);assert.equal(result.retained,3);
 for(const id of ids)assert.equal((await db.doc(`tables/${id}`).get()).exists,true);
});
test('only explicitly recorded fresh anonymous ended sessions can be cleaned with their unused QA table',async()=>{
 const own=await fixture(),id=await table(own),guest=await auth.createUser({});
 await db.doc(`tableSessions/${guest.uid}`).set({uid:guest.uid,tableId:id,status:'ended'});
 const options={projectId,actorUids:[own.uid],tableIds:[id],sessionUids:[guest.uid],since:own.since};
 const preview=await cleanupQaTables({...options,dryRun:true});assert.equal(preview.removed,1);assert.equal((await db.doc(`tables/${id}`).get()).exists,true);
 const result=await cleanupQaTables(options);assert.equal(result.removed,1);assert.equal((await db.doc(`tableSessions/${guest.uid}`).get()).exists,false);
});
test('newer QA runs cannot delete an older audited record',async()=>{
 const own=await fixture(),id=await table(own);
 const result=await cleanupQaTables({projectId,actorUids:[own.uid],tableIds:[id],since:Date.now()+1000});
 assert.equal(result.removed,0);assert.equal((await db.doc(`tables/${id}`).get()).exists,true);
});
