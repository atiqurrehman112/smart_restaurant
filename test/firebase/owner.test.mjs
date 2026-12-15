import test, {after} from 'node:test';
import assert from 'node:assert/strict';
import {spawnSync} from 'node:child_process';
import {randomUUID} from 'node:crypto';
import {initializeApp,deleteApp} from 'firebase-admin/app';
import {getAuth} from 'firebase-admin/auth';
import {getFirestore} from 'firebase-admin/firestore';

const projectId='demo-smart-restaurant-tests', rid='smart-restaurant';
if (process.env.FIRESTORE_EMULATOR_HOST!=='127.0.0.1:8086' ||
    process.env.FIREBASE_AUTH_EMULATOR_HOST!=='127.0.0.1:9098') throw Error('Isolated suite required');
const app=initializeApp({projectId},'owner-tests');
const db=getFirestore(app), auth=getAuth(app);
after(()=>deleteApp(app));

function run(action,apply=false,user,expected=true) {
  const args=['tools/owner_setup.mjs',action,'--project',projectId,'--restaurant',rid,'--isolated'];
  if(user) args.push('--uid',user.uid,'--email',user.email);
  if(apply) args.push('--apply','--confirm',[action,projectId,rid,user?.uid].filter(Boolean).join('/'));
  else args.push('--dry-run');
  const result=spawnSync(process.execPath,args,{encoding:'utf8',timeout:45000,windowsHide:true});
  assert.equal(result.status,expected?0:1,result.stderr);
  if(expected) return JSON.parse(result.stdout).state;
}
test('owner dry run, scoped creation and non-destructive retry',async()=>{
  const root=db.doc('restaurants/'+rid);
  assert.equal(run('init'),'would-create');
  assert.equal((await root.get()).exists,false);
  assert.equal(run('init',true),'initialized');
  assert.equal((await root.collection('menuCategories').get()).size,8);
  assert.equal((await root.collection('menuItems').get()).size,24);
  assert.equal((await root.collection('loyaltySettings').doc('current').get()).data().requiredStamps,5);
  const tables=await db.collection('tables').where('restaurantId','==',rid).get();
  assert.equal(tables.size,12);
  assert.ok(tables.docs.every(d=>d.data().qrHash===null));
  await root.update({name:'Keep edits'});
  assert.equal(run('init',true),'unchanged');
  assert.equal((await root.get()).data().name,'Keep edits');
  assert.equal((await db.collection('orders').where('restaurantId','==',rid).get()).size,0);
});
test('owner bootstrap needs verified UID, keeps other claims and prevents a second administrator',async()=>{
  const account=await auth.createUser({email:randomUUID()+'@example.test'});
  const ref=db.doc('staffMembers/'+account.uid);
  run('admin',true,account,false);
  assert.equal((await auth.getUser(account.uid)).emailVerified,false);
  await auth.updateUser(account.uid,{emailVerified:true});
  await auth.setCustomUserClaims(account.uid,{language:'en'});
  assert.equal(run('admin',false,account),'would-assign');
  assert.equal((await ref.get()).exists,false);
  assert.deepEqual((await auth.getUser(account.uid)).customClaims,{language:'en'});
  assert.equal(run('admin',true,account),'assigned');
  assert.equal(run('admin',true,account),'unchanged');
  assert.deepEqual((await auth.getUser(account.uid)).customClaims,{language:'en',role:'admin',restaurantId:rid,staffVersion:1});
  assert.equal((await ref.get()).data().protected,true);
  const other=await auth.createUser({email:randomUUID()+'@example.test',emailVerified:true});
  run('admin',true,other,false);
  assert.equal((await db.doc('staffMembers/'+other.uid).get()).exists,false);
});
