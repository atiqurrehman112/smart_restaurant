import test from 'node:test';
import assert from 'node:assert/strict';
import { once } from 'node:events';
import { createApi } from '../functions/api.js';
import { createWaiterService, interpret } from '../functions/smart_waiter.js';
import { reserve, reconcile } from '../functions/waiter_quota.js';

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

function fakeCounters(){
  const counters=new Map();
  function snapshot(ref){
    const data = counters.get(ref);
    return {ref, get:key=>structuredClone(data?.[key]), data:()=>data};
  }
  const db={doc:path=>path,runTransaction:async fn=>{
    const writes=new Map();
    const result=await fn({get:async ref=>snapshot(ref),getAll:async(...refs)=>refs.map(snapshot),set:(ref,value)=>writes.set(ref,value)});
    writes.forEach((value,key)=>counters.set(key,value));
    return result;
  }};
  return db;
}

test('Groq receives symbolic focus across all five reported follow-ups, without private selections',async t=>{
  const saved=process.env;
  t.after(()=>{process.env=saved;});
  process.env={API_MODE:'vercel',VERCEL_ENV:'production',GROQ_ENABLED:'true',GROQ_API_KEY:'fixture'};
  const steps=[
    ['is this high protein',{operation:'inspect',metric:'protein'}],
    ['what about its calories',{operation:'inspect',metric:'calories'}],
    ['you suggested me before',{operation:'recall'}],
    ['make it cheaper',{operation:'cheaper'}],
    ['replace the drink',{operation:'replace',part:'drink'}],
  ];
  const service=createWaiterService(fakeCounters());
  const auth={uid:'private-diner',token:{email_verified:true}};
  const focus={kind:'main+drink',selected:2,part:'whole',previous:true};
  let step=0;
  const send=t.mock.method(globalThis,'fetch',async(_,options)=>{
    const {messages}=JSON.parse(options.body);
    assert.equal(messages.at(-1).content,steps[step][0]);
    assert.ok(messages[0].content.includes(JSON.stringify(focus)));
    assert.equal(options.body.includes(auth.uid),false);
    assert.ok(messages.length<=8);
    const content=JSON.stringify({intent:'details',followUp:steps[step][1],
      question:'Would you like a lighter option?'});
    return Response.json({usage:{total_tokens:640},choices:[{message:{content}}]});
  });
  const turns=[];
  for (const [message,plan] of steps){
    const result=await service.interpretMenuRequest(auth,{language:'english',message,focus,turns:turns.slice(-3)});
    assert.equal(result.state,'ok',message);
    assert.deepEqual(result.followUp,plan);
    assert.equal(result.question,'Would you like a lighter option?');
    turns.push({message,intent:result.intent,question:result.question});
    if(plan.metric) focus.topic=plan.metric;
    step++;
  }
  assert.equal(send.mock.callCount(),5);
});

test('context cannot authorize cart actions, invent values, remove constraints or inject menu content',async()=>{
  const followUp={operation:'inspect',metric:'protein'};
  const focus={kind:'dish',part:'whole',selected:1,previous:false};
  const ask=(data,context=focus)=>interpret('is this high protein','fixture',async()=>Response.json({
    choices:[{message:{content:JSON.stringify({intent:'details',followUp,...data})}}],
  }),{messages:[],language:'english',focus:context});
  for(const candidate of [
    {followUp:{...followUp,protein:20}}, {followUp:{operation:'order'}},
    {followUp:{operation:'replace',part:'cart'}},{followUp:{...followUp,previous:'yes'}},
    {followUp:{...followUp,metric:'arbitrary'}},{followUp:{...followUp,part:'mint'}},
    {filters:{term:'egg'}},{remove:['budget']},{intent:'recommend'},{price:450},
  ]) assert.deepEqual(await ask(candidate),{state:'clarify'});
  assert.deepEqual(await ask({},null),{state:'clarify'});
  assert.equal((await ask({question:'Would you like 20 g protein?'})).question,'');
});

test('global and customer reservations enforce limits across rolling windows',async()=>{
  const db=fakeCounters();
  for(let i=0;i<8;i++)await reserve(db,'uid'+i,0,700);
  await assert.rejects(reserve(db,'another',59999,700),{code:'resource-exhausted'});
  for(let i=1;i<=20;i++)await reserve(db,'guest',i*60000,700);
  await assert.rejects(reserve(db,'guest',21*60000,700),e=>e.details?.reason==='user-day');
  for (let i = 28; i < 100; i++) await reserve(db,'other'+i,i*60000,700);
  await assert.rejects(reserve(db,'newguest',101*60000,700),e=>e.details?.reason==='global-day');
  await reserve(db,'guest',86400000,700);
});

test('rolling token protection reserves before fetch and only reconciles actual usage',async()=>{
  const db=fakeCounters();
  const first=await reserve(db,'one',59999,5000);
  await assert.rejects(reserve(db,'two',60000,2600),e=>e.details?.reason==='global-minute');
  await reconcile(db,first.id,700);
  await reserve(db,'two',60000,2600);
  await assert.rejects(reserve(db,'three',60001,4300),e=>e.details?.reason==='global-minute');
  for(let i=1;i<=37;i++) await reserve(db,'daily'+i,60000+i*60000,5000);
  await assert.rejects(reserve(db,'day',60000*40,2000),e=>e.details?.reason==='global-day');
});

test('provider 429 is distinct from an app throttle and cools down other users without retry',async()=>{
  const db=fakeCounters();
  let calls=0;
  const send=async()=>{calls++;return new Response('',{status:429,headers:{'Retry-After':'47'}});};
  const first=await interpret('pizza','fixture',send,null,{db,uid:'one'});
  assert.deepEqual(first,{state:'limited',source:'groq',retryAfterSeconds:47});
  const second=await interpret('chicken','fixture',send,null,{db,uid:'two'});
  assert.equal(second.source,'groq');
  assert.equal(calls,1);
});

test('eight conversational requests at short intervals fit with measured tokens, ninth stays local',async t=>{
  const saved=process.env;
  t.after(()=>{process.env=saved;});
  process.env={API_MODE:'vercel',VERCEL_ENV:'production',GROQ_ENABLED:'true',GROQ_API_KEY:'fixture'};
  const sends=t.mock.method(globalThis,'fetch',async()=>Response.json({usage:{total_tokens:480},
    choices:[{message:{content:'{"intent":"recommend","filters":{"term":"chicken"}}'}}]}));
  const service=createWaiterService(fakeCounters());
  const auth={uid:'diner',token:{email_verified:true}};
  const turns=[];
  for(const message of ['dinner ideas','chicken?','under 900','something lighter','what about grilled?','compare them','less spicy','anything else?']){
    const result=await service.interpretMenuRequest(auth,{message,language:'english',turns:turns.slice(-3)});
    assert.equal(result.state,'ok');
    turns.push({message,intent:result.intent});
  }
  await assert.rejects(service.interpretMenuRequest(auth,{message:'one more'}),e=>e.details?.reason==='user-minute');
  assert.equal(sends.mock.callCount(),8);
});

test('Groq adapter validates contextual results in both languages and distinguishes fallback', async t => {
  const saved=process.env;
  t.after(()=>{process.env=saved;});
  process.env={API_MODE:'vercel', VERCEL_ENV:'production', GROQ_ENABLED:'true', GROQ_API_KEY:'fixture'};
  const service=createWaiterService(fakeCounters());
  const auth={async verifyIdToken(token, checkRevoked){
    assert.equal(token,'fixture.user.token');
    assert.equal(checkRevoked,true);
    return {uid:'guest',exp:Date.now()/1000+300,firebase:{sign_in_provider:'anonymous'}};
  }};
  const app=createApi({auth,services:service,cloud:true,origins:[]});
  const server=app.listen(0,'127.0.0.1');
  t.after(()=>server.close());
  await once(server,'listening');
  const localFetch=globalThis.fetch;
  const endpoint='http://127.0.0.1:'+server.address().port+'/v1/interpretMenuRequest';
  const logs=[];
  t.mock.method(console,'info',entry=>logs.push(JSON.parse(entry)));
  async function ask(data) {
    const response=await localFetch(endpoint,{
      method:'POST',redirect:'error',
      headers:{authorization:'Bearer fixture.user.token','content-type':'application/json'},
      body:JSON.stringify({data}),
    });
    assert.equal(response.status,200);
    return (await response.json()).result;
  }
  const turns=[];
  const steps=[
    ['Under Rs. 1000','english','recommend',{budget:1000},0,'Would you like chicken?'],
    ['Doosra wala dikhao','roman','details',{},2,''],
    ['Suggest something else','english','alternative',{},0,''],
    ['Koi aur grilled chicken hai?','roman','alternative',{term:'chicken'},0,'Kya aap ko chicken pasand hai?'],
  ];
  const send=t.mock.method(globalThis,'fetch',async (url,options)=>{
    const {messages}=JSON.parse(options.body);
    if (turns.length===steps.length) {
      assert.match(messages[0].content,/combined meal/);
      assert.equal(messages.at(-1).content,'A spicy dinner with a drink under Rs. 1500');
      const content=JSON.stringify({intent:'recommend',meal:{main:'any',drink:'any',spicy:true},filters:{budget:1500}});
      return Response.json({usage:{total_tokens:500},choices:[{message:{content}}]});
    }
    const [message,language,intent,filters,position,question]=steps[turns.length];
    assert.equal(url,'https://api.groq.com/openai/v1/chat/completions');
    assert.ok(messages[0].content.includes(language==='roman'?'Roman Urdu in Latin script':'in English'));
    assert.deepEqual(messages.filter(m=>m.role==='user').map(m=>m.content),[...turns.map(t=>t.message),message]);
    const content=JSON.stringify({intent,filters,position,question});
    return Response.json({usage:{total_tokens:500},choices:[{message:{content}}]});
  });
  for(const [message,language,intent,filters,position,question] of steps) {
    const history=turns.map(({message,intent})=>({message,intent}));
    const result=await ask({message,language,turns:history});
    assert.deepEqual(result,{state:'ok',intent,filters,position,remove:[],question});
    turns.push({message,intent});
  }
  const pairing=await ask({message:'A spicy dinner with a drink under Rs. 1500',language:'english',turns:[]});
  assert.deepEqual(pairing.meal,{main:'any',drink:'any',spicy:true});
  assert.deepEqual(pairing.filters,{budget:1500});
  assert.equal(logs.at(-1).waiterMode,'meal');
  process.env.GROQ_ENABLED='false';
  assert.deepEqual(await ask({message:'Under Rs. 1000',language:'english',turns:[]}),{state:'unavailable'});
  assert.equal(send.mock.callCount(),5);
  assert.deepEqual(logs.map(l=>l.waiterState),['ok','ok','ok','ok','ok','unavailable']);
  for(const [index,entry] of logs.entries()) assert.deepEqual(Object.keys(entry).sort(),
    ['ms','operation','status',...(index===4?['waiterMode']:[]),'waiterState']);
});

test('meal interpretation accepts components and a combined budget but never generated menu facts', async () => {
  const query=meal=>interpret('A spicy dinner with a drink under Rs. 1500','fixture',async()=>Response.json({
    choices:[{message:{content:JSON.stringify({intent:'recommend',meal,filters:{budget:1500}})}}],
  }),{language:'english',messages:[]});
  const meal={main:'any',drink:'any',spicy:true,side:'fries'};
  assert.deepEqual(await query(meal),{state:'ok',intent:'recommend',filters:{budget:1500},
    meal,position:0,remove:[],question:''});
  for (const invalid of [null,[],{main:'dinner'}, {drink:'<img>'}, {...meal,price:1},
    {...meal,calories:2},{...meal,addToCart:true},{...meal,spicy:'yes'},{...meal,drink:['tea']}]) {
    assert.deepEqual(await query(invalid),{state:'clarify'});
  }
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
