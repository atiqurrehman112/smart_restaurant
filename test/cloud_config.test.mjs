import test from 'node:test';
import assert from 'node:assert/strict';
import {spawnSync} from 'node:child_process';
import {once} from 'node:events';
import {createApi} from '../functions/api.js';
import {cloudConfig,projectId,validateCredential} from '../functions/cloud_config.js';

test('owner command refuses wrong project, emulator mixups, missing approval or UID before Admin startup',()=>{
  const args=['--restaurant','smart-restaurant','--project',projectId];
  for(const input of [
    ['init',...args,'--apply'],['init',...args,'--isolated','--dry-run'],
    ['init','--restaurant','smart-restaurant','--project','wrong','--dry-run'],
    ['admin',...args,'--dry-run'],['init',...args,'--apply','--confirm','wrong'],
    ['init',...args,'--dry-run']
  ]) {
    const result=spawnSync(process.execPath,['tools/owner_setup.mjs',...input],{
      env:{...process.env,OWNER_SETUP_PROJECT:'',FIRESTORE_EMULATOR_HOST:'127.0.0.1:8086'},
      encoding:'utf8',timeout:15000});
    assert.equal(result.status,1);
    assert.match(result.stderr,/Setup refused/);
  }
});
test('Render rejects wrong project, emulator overrides, unexpected secrets and unapproved origins',()=>{
  const env={API_MODE:'render',GCLOUD_PROJECT:projectId,PORT:'10000',WEB_ORIGINS:'https://'+projectId+'.web.app',
    GOOGLE_APPLICATION_CREDENTIALS:'/etc/secrets/firebase-admin.json'};
  assert.deepEqual(cloudConfig(env),[env.WEB_ORIGINS]);
  for(const override of [{PORT:'0'},{API_MODE:'local'},{GCLOUD_PROJECT:'other'},{GOOGLE_APPLICATION_CREDENTIALS:''},
    {FIREBASE_AUTH_EMULATOR_HOST:'localhost:9099'},{FIRESTORE_EMULATOR_HOST:'127.0.0.1:8085'},
    {WEB_ORIGINS:'*'},{WEB_ORIGINS:'https://localhost'},{WEB_ORIGINS:'https://wrong.web.app'}]){
    assert.throws(()=>cloudConfig({...env,...override}));
  }
  assert.throws(()=>validateCredential({type:'authorized_user'}));
});
test('cloud refuses unsigned tokens and limits traffic before authentication',async()=>{
  let calls=0;
  const api=createApi({cloud:true,origins:[],services:{probe(){}},maxRequests:1,
    auth:{verifyIdToken(){calls++;}}});
  const server=api.listen(0,'127.0.0.1');
  await once(server,'listening');
  try {
    const post=()=>fetch('http://127.0.0.1:'+server.address().port+'/v1/probe',{
      method:'POST',headers:{Authorization:'Bearer unsigned.payload.','Content-Type':'application/json'},
      body:'{"data":{}}'});
    assert.equal((await post()).status,401);
    assert.equal((await post()).status,429);
    assert.equal(calls,0);
  } finally { server.close(); }
});
