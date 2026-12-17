import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {initializeApp} from 'firebase-admin/app';
import {getAuth} from 'firebase-admin/auth';
import {createServices} from '../../functions/services.js';

const projectId = 'demo-smart-restaurant-tests';
if (process.env.FIREBASE_AUTH_EMULATOR_HOST !== '127.0.0.1:9098') throw Error('Test emulator required');
const auth = getAuth(initializeApp({projectId}));
const base = 'http://127.0.0.1:5051';
const post = (token,body='{"data":{}}',name='validateTableSession',headers={}) =>
  fetch(base+'/v1/'+name,{method:'POST',headers:{'Content-Type':'application/json',Authorization:'Bearer '+token,...headers},body});
async function guest(){
  return (await fetch('http://127.0.0.1:9098/identitytoolkit.googleapis.com/v1/accounts:signUp?key=demo',{
    method:'POST',headers:{'Content-Type':'application/json'},body:'{"returnSecureToken":true}'
  })).json();
}

test('HTTP surface matches callable exports and requires authentication',async()=>{
  const names = [...readFileSync('functions/index.js','utf8').matchAll(/= callable\('([A-Za-z]+)'\)/g)].map(m=>m[1]);
  assert.equal(names.length,27);
  assert.deepEqual(Object.keys(createServices({})).sort(),names.sort());
  for(const name of names) assert.equal((await post('invalid',undefined,name)).status,401,name);
  assert.equal((await post('invalid',undefined,'constructor')).status,404);
  assert.equal((await fetch(base+'/health')).status,200);
});
test('strict preflight and JSON limits', async()=>{
  const preflight = origin=>fetch(base+'/v1/submitOrder',{method:'OPTIONS',headers:{origin}});
  assert.equal((await preflight('http://localhost:5001')).status,204);
  assert.equal((await preflight('http://localhost:5001.attacker.test')).status,403);
  for(const body of ['{','{"data":[]}', '{"data":{},"uid":"a"}']) assert.equal((await post('x',body)).status,400);
  assert.equal((await post('x',JSON.stringify({data:{a:'x'.repeat(66000)}}))).status,413);
});
test('real emulator tokens, expired and disabled',async()=>{
  const {localId,idToken}=await guest();
  assert.equal((await post(idToken)).status,200);
  const parts=idToken.split('.');
  const payload=JSON.parse(Buffer.from(parts[1],'base64url'));
  parts[1]=Buffer.from(JSON.stringify({...payload,exp:1})).toString('base64url');
  assert.equal((await post(parts.join('.'))).status,401);
  await auth.updateUser(localId,{disabled:true});
  assert.equal((await post(idToken)).status,403);
});
test('revocation invalidates existing token',async()=>{
  const {localId,idToken}=await guest();
  await new Promise(r=>setTimeout(r,1200));
  await auth.revokeRefreshTokens(localId);
  assert.equal((await post(idToken)).status,403);
});
