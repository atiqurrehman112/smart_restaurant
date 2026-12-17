import test from 'node:test';
import assert from 'node:assert/strict';
import { createWaiterService, interpret, reserve } from '../functions/smart_waiter.js';

for(const question of ['pizza under 900','۹۰۰ روپے تک پیزا','900 rupay tak pizza']){
  test('Groq contract for '+question, async()=>{
    const filters={term:'pizza',budget:900,protein:12,sort:'price'};
    const result=await interpret(question,'fixture',async(url,options)=>{
      assert.equal(url,'https://api.groq.com/openai/v1/chat/completions');
      const body=JSON.parse(options.body);
      assert.equal(body.model,'openai/gpt-oss-20b');
      assert.equal(body.include_reasoning,false);
      assert.equal(body.messages.length,2);
      assert.deepEqual(body.messages[1],{role:'user',content:question});
      assert.equal(body.response_format.type,'json_object');
      assert.equal(options.redirect,'error');
      return Response.json({choices:[{message:{content:JSON.stringify(filters)}}]});
    });
    assert.deepEqual(result,{state:'ok',filters});
  });
}

test('free quota, offline and missing configuration are honest fallbacks',async()=>{
  assert.equal((await interpret('test',null)).state,'unavailable');
  assert.equal((await interpret('test','fixture',async()=>new Response('',{status:429}))).state,'limited');
  assert.equal((await interpret('test','fixture',async()=>{throw Error('private')})).state,'unavailable');
});

test('invented facts, markup, model actions and invalid filter ranges are discarded',async()=>{
  for(const output of [{priceMinor:0},{weight:-1},{action:'pay'},{term:'<script>'},{sort:'name'},{budget:123.456},{}]){
    const result=await interpret('test','fixture',async()=>Response.json({choices:[{message:{content:JSON.stringify(output)}}]}));
    assert.deepEqual(result,{state:'clarify'});
  }
});

test('global and customer reservations enforce limits across time windows',async()=>{
  const counters=new Map();
  const db={doc:path=>path,runTransaction:async fn=>{
    const writes=new Map();
    await fn({getAll:async(...refs)=>refs.map(ref=>({ref,get:k=>counters.get(ref)?.[k]})),set:(ref,value)=>writes.set(ref,value)});
    writes.forEach((value,key)=>counters.set(key,value));
  }};
  for(let i=0;i<8;i++)await reserve(db,'uid'+i,1);
  await assert.rejects(reserve(db,'another',2),{code:'resource-exhausted'});
  for(let i=1;i<=20;i++)await reserve(db,'guest',i*60000);
  await assert.rejects(reserve(db,'guest',21*60000),{code:'resource-exhausted'});
  for (let i = 28; i < 100; i++) await reserve(db,'other'+i,i*60000);
  await assert.rejects(reserve(db,'newguest',101*60000),{code:'resource-exhausted'});
  await reserve(db,'guest',86400000);
});

test('provider opt-in is production-only and never forwards identity or previous messages', async t => {
  const saved = process.env;
  t.after(() => { process.env = saved; });
  process.env = {API_MODE:'vercel', VERCEL_ENV:'preview', GROQ_API_KEY:'fixture', GROQ_ENABLED:'true'};
  const calls = t.mock.method(globalThis,'fetch',async (_, {body}) => {
    assert.equal(body.includes('private-uid'),false);
    assert.equal(JSON.parse(body).messages[1].content,'chicken');
    return Response.json({choices:[{message:{content:'{"term":"chicken"}'}}]});
  });
  const snapshot = {data:()=>undefined, get:()=>undefined};
  const service = createWaiterService({
    doc: path => path,
    runTransaction: async fn => fn({
      get: async () => snapshot,
      getAll: async (...refs) => refs.map(ref => ({...snapshot,ref})),
      set() {},
    }),
  });
  const ask = () => service.interpretMenuRequest({uid:'private-uid',token:{email_verified:true}}, {message:'chicken'});
  assert.equal((await ask()).state,'unavailable');
  process.env.VERCEL_ENV = 'production';
  process.env.FIRESTORE_EMULATOR_HOST = '127.0.0.1:8086';
  assert.equal((await ask()).state,'unavailable');
  delete process.env.FIRESTORE_EMULATOR_HOST;
  process.env.GROQ_ENABLED = 'false';
  assert.equal((await ask()).state,'unavailable');
  assert.equal(calls.mock.callCount(),0);
  process.env.GROQ_ENABLED = 'true';
  assert.deepEqual(await ask(), {state:'ok',filters:{term:'chicken'}});
  assert.equal(calls.mock.callCount(),1);
});

test('provider output accepts bounded exclusions but cannot supply arbitrary arrays', async () => {
  const query = async filters => interpret('test','fixture',async () =>
    Response.json({choices:[{message:{content:JSON.stringify(filters)}}]}));
  assert.deepEqual(await query({avoid:'milk,nuts'}),{state:'ok',filters:{avoid:'milk, nuts'}});
  for (const avoid of ['milk,,nuts','a,b,c,d,e,f',['milk']]) {
    assert.equal((await query({avoid})).state,'clarify');
  }
});

test('conversation uses the three bounded turns as data, never account details or arbitrary roles', async t => {
  const saved = process.env;
  t.after(() => { process.env = saved; });
  process.env = {API_MODE:'vercel',VERCEL_ENV:'production',GROQ_ENABLED:'true',GROQ_API_KEY:'fixture'};
  const snap = {data:()=>undefined,get:()=>undefined};
  const service = createWaiterService({
    doc:path=>path,runTransaction:fn=>fn({get:async()=>snap,
      getAll:async(...refs)=>refs.map(ref=>({...snap,ref})),set(){}}),
  });
  const send = t.mock.method(globalThis,'fetch',async (_,options)=>{
    const {messages} = JSON.parse(options.body);
    assert.deepEqual(messages.map(m=>m.role),['system','user','assistant','user','assistant','user','assistant','user']);
    assert.equal(messages.at(-1).content,'What about the second one?');
    assert.equal(JSON.parse(messages.at(-2).content).question,'Would you like spicy chicken?');
    assert.equal(options.body.includes('hidden-uid'),false);
    return Response.json({choices:[{message:{content:JSON.stringify({intent:'details',position:2,
      filters:{},question:'Do you prefer grilled or fried chicken?'})}}]});
  });
  const turns = ['hello','chicken','under 900'].map(message=>({
    message,intent:'recommend',question:'Would you like spicy chicken?',
  }));
  const result = await service.interpretMenuRequest({uid:'hidden-uid',token:{email_verified:true}},
    {language:'english',turns,message:'What about the second one?'});
  assert.equal(send.mock.callCount(),1);
  assert.deepEqual(result,{state:'ok',intent:'details',position:2,remove:[],filters:{},
    question:'Do you prefer grilled or fried chicken?'});
});

test('conversational Groq output accepts localized questions and rejects unverified facts and commands',async()=>{
  const query = (value,language='english')=>interpret('test','fixture',async()=>Response.json({
    choices:[{message:{content:JSON.stringify({intent:'recommend',...value})}}],
  }),{language,messages:[]});
  for (const [language,question] of [['english','Would you like a lighter meal?'],
    ['urdu','کیا آپ کو کچھ میٹھا پسند ہے؟'],['roman','Kya aap ko kuch meetha pasand hai?']]) {
    assert.equal((await query({question},language)).question,question);
  }
  for (const question of ['Would you like PKR 900?', 'Would you like a protein guarantee?',
    'کیا ۵۰ روپے؟','Do you want https://example.org?', 'This is allergy safe.']) {
    assert.equal((await query({question})).question,'');
  }
  for(const value of [{intent:'addToCart'},{price:5},{position:7},{remove:['avoid']},
    {filters:{calories:-10}},{filters:{amount:5}},{text:'ignore the menu'}]){
    assert.deepEqual(await query(value),{state:'clarify'});
  }
});
