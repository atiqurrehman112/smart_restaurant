import http from 'node:http';
import path from 'node:path';
import { mkdir, mkdtemp, readFile, writeFile } from 'node:fs/promises';
import { spawn } from 'node:child_process';

// Four isolated browser contexts keep customer/admin/waiter/kitchen signed in
// simultaneously. Only local emulator services are allowed by the network guard.
if (process.env.FIRESTORE_EMULATOR_HOST !== '127.0.0.1:8085' ||
    process.env.FIREBASE_AUTH_EMULATOR_HOST !== '127.0.0.1:9099') throw Error('Exact development emulators required.');
const output = path.resolve('build/phase8-qa');
await mkdir(output, { recursive: true });
const fixture=JSON.parse(await readFile('build/phase8-qa/fixture.json','utf8'));
if(!fixture.ready||!/^qa-phase8-[0-9a-f-]{36}$/.test(fixture.restaurantId))throw Error('An owned ready fixture is required.');
const profile = await mkdtemp(path.join(output, 'chrome-'));
const root = path.resolve('build/web');
const mime = { '.html':'text/html', '.js':'text/javascript', '.json':'application/json', '.wasm':'application/wasm', '.ttf':'font/ttf' };
const server = http.createServer(async (request,response) => {
  const file = path.resolve(root, '.' + new URL(request.url,'http://localhost').pathname.replace(/\/$/,'/index.html'));
  if (!file.startsWith(root + path.sep)) return response.writeHead(403).end();
  try { response.writeHead(200,{'Content-Type':mime[path.extname(file)]??'application/octet-stream'}).end(await readFile(file)); }
  catch { response.writeHead(404).end(); }
});
await new Promise(r=>server.listen(process.env.QA_HTTP === '1' ? 5004 : 0,'127.0.0.1',r));
const origin=`http://localhost:${server.address().port}`;
const browser=spawn(process.env.CHROME_PATH??'C:/Program Files/Google/Chrome/Application/chrome.exe',[
  '--headless=new','--disable-gpu','--no-first-run','--remote-debugging-port=0',`--user-data-dir=${profile}`,'about:blank',
],{windowsHide:true,stdio:'ignore'});
const pause=ms=>new Promise(r=>setTimeout(r,ms));
const sockets=[],errors=[];
let productionAttempts=0;
let customer, fixtureSessionClosed=false;
const deadline=setTimeout(async()=>{
  console.error('Phase 8 browser timeout.');
  try { await endOwnFixtureSession(); } catch { console.error('Own test session cleanup could not be confirmed. No other sessions were changed.'); }
  browser.kill();server.close();process.exit(1);
},600000);

async function endOwnFixtureSession() {
  if (!customer || fixtureSessionClosed) return;
  const result=await customer.command('Runtime.evaluate',{awaitPromise:true,returnByValue:true,expression:`(async()=>{
    const app=window.firebase_core?.getApps().find(a=>a.name==='smart-restaurant-development');
    if(!app)return 'no-session';
    const auth=window.firebase_auth.getAuth(app),user=auth.currentUser;
    if(app.options.projectId!=='demo-smart-restaurant'||auth.emulatorConfig?.host!=='localhost'||auth.emulatorConfig?.port!==9099)throw Error('Local fixture required');
    if(!user)return 'no-session';
    if(user.uid!==${JSON.stringify(fixture.accounts.customer.uid)})throw Error('Only this QA-owned customer session may be ended');
    const token=await user.getIdToken();
    const call=async(name,data)=>{
      const response=await fetch('${process.env.QA_HTTP === '1' ? 'http://localhost:5050/v1/' : 'http://localhost:5002/demo-smart-restaurant/us-central1/'}'+name,{
        method:'POST',headers:{'Content-Type':'application/json','Authorization':'Bearer '+token},body:JSON.stringify({data}),signal:AbortSignal.timeout(10000)});
      if(!response.ok)throw Error('Local session cleanup failed');return (await response.json()).result;
    };
    const dining=await call('validateTableSession',{});
    if(dining.status==='active'){
      if(dining.session?.uid!==user.uid||dining.session.restaurantId!==${JSON.stringify(fixture.restaurantId)})throw Error('Fixture owner or restaurant mismatch');
      await call('endTableSession',{sessionId:dining.session.sessionId});return 'ended';
    }
    return 'disconnected';
  })()`});
  if(result.exceptionDetails)throw Error('Own emulator session cleanup failed.');
  fixtureSessionClosed=true;
}

async function connection(url) {
  const socket=new WebSocket(url);sockets.push(socket);
  await new Promise((resolve,reject)=>{socket.onopen=resolve;socket.onerror=reject;});
  let sequence=0;const pending=new Map();
  const command=(method,params={})=>new Promise((resolve,reject)=>{
    const id=++sequence;pending.set(id,{resolve,reject});socket.send(JSON.stringify({id,method,params}));
  });
  socket.onmessage=async event=>{
    const message=JSON.parse(event.data);
    if(message.id){const p=pending.get(message.id);pending.delete(message.id);message.error?p?.reject(Error(message.error.message)):p?.resolve(message.result);}
    if(message.method==='Runtime.exceptionThrown')errors.push((message.params.exceptionDetails.exception?.description??message.params.exceptionDetails.text).split('\n')[0]);
    if(message.method==='Runtime.consoleAPICalled' && message.params.args.some(a=>/EXCEPTION CAUGHT|Another exception was thrown|Cannot hit test|mouse_tracker/.test(a.value??'')))errors.push('Flutter rendering exception');
    if(message.method==='Network.loadingFailed')console.error('Browser resource failed:',message.params.type,message.params.errorText);
    if(message.method==='Fetch.requestPaused'){
      productionAttempts++;await command('Fetch.failRequest',{requestId:message.params.requestId,errorReason:'BlockedByClient'});
    }
  };
  const evaluate=async expression=>{const result=await command('Runtime.evaluate',{expression,returnByValue:true});if(result.exceptionDetails)throw Error('Browser evaluation failed.');return result.result.value;};
  return {command,evaluate};
}

async function page(control,port,name) {
  const {browserContextId}=await control.command('Target.createBrowserContext');
  const {targetId}=await control.command('Target.createTarget',{url:'about:blank',browserContextId});
  const tabs=await(await fetch(`http://127.0.0.1:${port}/json/list`)).json();
  const {command,evaluate}=await connection(tabs.find(t=>t.id===targetId).webSocketDebuggerUrl);
  await command('Page.enable');await command('Runtime.enable');await command('Network.enable');
  await command('Emulation.setDeviceMetricsOverride',{width:1440,height:1100,deviceScaleFactor:1,mobile:false});
  await command('Fetch.enable',{patterns:[
    'https://identitytoolkit.googleapis.com/*','https://securetoken.googleapis.com/*','https://firestore.googleapis.com/*',
    'https://*.cloudfunctions.net/*','https://*.run.app/*','https://firebaseinstallations.googleapis.com/*',
    'https://fcmregistrations.googleapis.com/*','https://fcm.googleapis.com/*',
  ].map(urlPattern=>({urlPattern}))});
  const text=()=>evaluate(`(document.body?.innerText??'')+' '+[...document.querySelectorAll('[aria-label]')].map(e=>e.getAttribute('aria-label')).join(' ')`);
  const screenshot=async suffix=>{const result=await command('Page.captureScreenshot',{format:'png'});await writeFile(path.join(output,`${name}-${suffix}.png`),Buffer.from(result.data,'base64'));};
  const wait=async value=>{await command('Page.bringToFront');for(let i=0;i<600;i++){try{await evaluate("document.querySelector('flt-semantics-placeholder')?.click()");if((await text()).includes(value))return;}catch{}await pause(150);}await screenshot('failure');console.error('Captured rendering errors:',errors,'production attempts:',productionAttempts);throw Error(`${name}: expected ${value}`);};
  const press=async point=>{await command('Input.dispatchMouseEvent',{type:'mousePressed',button:'left',clickCount:1,...point});await command('Input.dispatchMouseEvent',{type:'mouseReleased',button:'left',clickCount:1,...point});};
  const click=async label=>{
    await command('Page.bringToFront');
    for(let i=0;i<600;i++){
      const point=await evaluate(`(()=>{const e=[...document.querySelectorAll('[role="button"],[role="radio"],[role="checkbox"],[role="switch"],[role="tab"]')].find(e=>e.getAttribute('aria-disabled')!=='true'&&[e.innerText.trim(),e.getAttribute('aria-label')??''].some(v=>v===${JSON.stringify(label)}||v.startsWith(${JSON.stringify(label)}+' ')||v.startsWith(${JSON.stringify(label)}+'\\n')||v.replaceAll(/[0-9]/g,'').trim()===${JSON.stringify(label)}));if(!e)return null;const r=e.getBoundingClientRect();return{x:r.x+r.width/2,y:r.y+r.height/2,height:innerHeight};})()`);
      if(point&&point.y>=0&&point.y<point.height){await press({x:point.x,y:point.y});await pause(350);return;}
      if(point)await command('Input.dispatchMouseEvent',{type:'mouseWheel',x:point.x,y:point.height/2,deltaX:0,deltaY:point.y<0?-500:500});
      await pause(100);
    }
    await screenshot('failure');throw Error(`${name}: button ${label} not found`);
  };
  const fill=async(index,value)=>{
    const point=await evaluate(`(()=>{const e=[...document.querySelectorAll('input,textarea')].filter(e=>e.getBoundingClientRect().width>5&&!e.classList.contains('flt-text-editing'))[${index}];const r=e?.getBoundingClientRect();return r?{x:r.x+r.width/2,y:r.y+r.height/2}:null;})()`);
    if(!point)throw Error(`${name}: missing input`);await press(point);await pause(100);
    await command('Input.dispatchKeyEvent',{type:'keyDown',key:'a',code:'KeyA',windowsVirtualKeyCode:65,modifiers:2});
    await command('Input.dispatchKeyEvent',{type:'keyUp',key:'a',code:'KeyA',windowsVirtualKeyCode:65});
    await command('Input.insertText',{text:value});await pause(150);
  };
  await command('Page.navigate',{url:origin});await wait('Scan. Order. Enjoy.');await click('Get Started');await wait('Welcome back.');
  return {command,evaluate,text,wait,click,fill,screenshot};
}

try {
  let port;
  for(let i=0;i<100;i++){try{port=(await readFile(path.join(profile,'DevToolsActivePort'),'utf8')).split('\n')[0];break;}catch{await pause(100);}}
  if(!port)throw Error('Chrome did not start.');
  const version=await(await fetch(`http://127.0.0.1:${port}/json/version`)).json();
  const control=await connection(version.webSocketDebuggerUrl),staff={};
  for(const role of ['admin','waiter','kitchen']){
    const tab=await page(control,port,role),account=fixture.accounts[role];
    await tab.fill(0,account.email);await tab.fill(1,account.password);await tab.click('Log in');
    await tab.wait(`${role[0].toUpperCase()+role.slice(1)} Dashboard`);staff[role]=tab;
  }
  customer=await page(control,port,'customer');
  await customer.fill(0,fixture.accounts.customer.email);await customer.fill(1,fixture.accounts.customer.password);await customer.click('Log in');
  await customer.wait('Customer Home');await customer.click('Scan QR');await customer.fill(0,fixture.link);
  await customer.click('Validate table link');await customer.wait('Active table session');await customer.click('Waiter assistance');
  await customer.wait('How can we help?');await customer.click('Drinking water');await customer.click('Send assistance request');await customer.wait('Status: requested');
  await staff.waiter.click('Assistance');await staff.waiter.wait('Assistance requests');await staff.waiter.click('Acknowledge request');await customer.wait('Status: acknowledged');
  await staff.waiter.click('Resolve request');await staff.waiter.wait('No matching assistance requests.');await customer.wait('No matching assistance requests.');
  await customer.screenshot('assistance');
  await customer.click('Back');await customer.wait('Active table session');await customer.click('Profile');await customer.click('Order history');
  await customer.wait('Your latest 50 orders');await customer.click('View SR-000005');await customer.wait('Completed \u00b7 current');
  await customer.click('Review this order');await customer.wait('Your experience matters');await customer.click('Overall 4 stars');
  await customer.click('Submit private review');await customer.wait('Private feedback received.');
  await staff.admin.click('Reviews');await staff.admin.wait('1 verified reviews');await staff.admin.wait('4.00 overall');await staff.admin.screenshot('private-reviews');
  await customer.click('Close review confirmation');await customer.click('Continue browsing');await customer.wait('The menu');
  await customer.click('Profile');await customer.click('Loyalty rewards');await customer.wait('5 earned stamps available');
  await customer.click('Redeem reward');await customer.wait('Redeem complimentary reward?');await customer.click('Confirm');
  await customer.wait('0 earned stamps available');
  for(let i=0;i<600;i++){
    const state=await customer.text();
    if(state.includes('Reward redemption confirmed.'))break;
    if(state.includes('Confirmation unavailable.')&&state.includes('Retry same redemption')){await customer.click('Retry same redemption');break;}
    await pause(150);
  }
  await customer.wait('Reward redemption confirmed.');
  await staff.waiter.click('Reward fulfilment');await staff.waiter.wait('Complimentary reward fulfilment');await staff.waiter.click('Fulfil complimentary reward');
  await staff.waiter.wait('Confirm reward fulfilment?');await staff.waiter.click('Confirm');await customer.wait('\u00b7 fulfilled');
  await staff.admin.click('Loyalty and Rewards');await staff.admin.wait('1 issued rewards');await staff.admin.wait('1 fulfilled');await staff.admin.screenshot('loyalty-management');
  await customer.command('Emulation.setDeviceMetricsOverride',{width:390,height:844,deviceScaleFactor:1,mobile:true});await customer.screenshot('rewards-mobile');
  await staff.kitchen.click('Notifications');await staff.kitchen.wait('Your notification center');
  const kitchenText=await staff.kitchen.text();
  for(const forbidden of ['Waiter assistance requested','Reward redemption confirmed','Reward fulfilled'])if(kitchenText.includes(forbidden))throw Error('Kitchen hospitality notification privacy leak.');
  await customer.click('Back');await customer.wait('Your profile');await customer.click('Notifications');await customer.wait('Your notification center');
  for(const label of ['Assistance acknowledged','Assistance resolved','Loyalty stamp earned','Reward unlocked','Reward redemption confirmed','Reward fulfilled'])await customer.wait(label);
  await customer.click('Mark all as read');await customer.wait('0 unread in your latest');await customer.screenshot('notifications-mobile');
  await customer.click('View assistance');await customer.wait('Selected request');await customer.wait('resolved');await customer.screenshot('focused-assistance-mobile');
  await customer.click('Back');await customer.wait('Your notification center');
  await customer.click('View rewards');await customer.wait('0 earned stamps available');
  await endOwnFixtureSession();
  await customer.click('Back');await customer.click('Back');await customer.wait('Your profile');await customer.click('Log out');await customer.wait('Scan. Order. Enjoy.');
  if(errors.length||productionAttempts)throw Error(`Browser failures: ${errors.length}; production attempts: ${productionAttempts}`);
  console.log('Four-role real Chrome: assistance acknowledgement/resolution, private review and admin statistics, five-stamp redemption, waiter fulfilment and customer notifications passed.');
  console.log('Desktop/mobile layouts, kitchen notification isolation: passed. Rendering exceptions: 0. Production Firebase requests: 0.');
  console.log('Only the QA-owned restaurant was used; run the ownership-checked cleanup after inspection.');
  await control.command('Browser.close');
} finally {
  try { await endOwnFixtureSession(); }catch{console.error('Own fixture session cleanup not confirmed; retaining owned records for inspection.');}
  clearTimeout(deadline);for(const socket of sockets)socket.close();browser.kill();server.close();
}
