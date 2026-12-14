import http from 'node:http';
import path from 'node:path';
import { mkdir, mkdtemp, readFile, writeFile } from 'node:fs/promises';
import { spawn, spawnSync } from 'node:child_process';
import { randomUUID } from 'node:crypto';

// Four isolated browser contexts keep customer/admin/waiter/kitchen signed in
// simultaneously. Only local emulator services are allowed by the network guard.
if (process.env.FIRESTORE_EMULATOR_HOST !== '127.0.0.1:8085' ||
    process.env.FIREBASE_AUTH_EMULATOR_HOST !== '127.0.0.1:9099') throw Error('Exact development emulators required.');
const output = path.resolve('build/phase7-qa');
await mkdir(output, { recursive: true });
const profile = await mkdtemp(path.join(output, 'chrome-'));
const root = path.resolve('build/web');
const mime = { '.html':'text/html', '.js':'text/javascript', '.json':'application/json', '.wasm':'application/wasm', '.ttf':'font/ttf' };
const server = http.createServer(async (request,response) => {
  const file = path.resolve(root, '.' + new URL(request.url,'http://localhost').pathname.replace(/\/$/,'/index.html'));
  if (!file.startsWith(root + path.sep)) return response.writeHead(403).end();
  try { response.writeHead(200,{'Content-Type':mime[path.extname(file)]??'application/octet-stream'}).end(await readFile(file)); }
  catch { response.writeHead(404).end(); }
});
await new Promise(r=>server.listen(0,'127.0.0.1',r));
const origin=`http://localhost:${server.address().port}`;
const browser=spawn(process.env.CHROME_PATH??'C:/Program Files/Google/Chrome/Application/chrome.exe',[
  '--headless=new','--disable-gpu','--no-first-run','--remote-debugging-port=0',`--user-data-dir=${profile}`,'about:blank',
],{windowsHide:true,stdio:'ignore'});
const pause=ms=>new Promise(r=>setTimeout(r,ms));
const sockets=[],errors=[];
let productionAttempts=0;
let customer, fixtureSessionClosed=false;
const deadline=setTimeout(async()=>{
  console.error('Phase 7 browser timeout.');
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
    if(!user.isAnonymous)throw Error('Only the own anonymous fixture can be ended');
    const token=await user.getIdToken();
    const call=async(name,data)=>{
      const response=await fetch('http://localhost:5002/demo-smart-restaurant/us-central1/'+name,{
        method:'POST',headers:{'Content-Type':'application/json','Authorization':'Bearer '+token},body:JSON.stringify({data}),signal:AbortSignal.timeout(10000)});
      if(!response.ok)throw Error('Local session cleanup failed');return (await response.json()).result;
    };
    const dining=await call('validateTableSession',{});
    if(dining.status==='active'){
      if(dining.session?.uid!==user.uid)throw Error('Fixture owner mismatch');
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
    if(message.method==='Runtime.exceptionThrown')errors.push('JavaScript exception');
    if(message.method==='Runtime.consoleAPICalled' && message.params.args.some(a=>/EXCEPTION CAUGHT|Another exception was thrown|Cannot hit test|mouse_tracker/.test(a.value??'')))errors.push('Flutter rendering exception');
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
  await command('Page.enable');await command('Runtime.enable');
  await command('Emulation.setDeviceMetricsOverride',{width:1440,height:1100,deviceScaleFactor:1,mobile:false});
  await command('Fetch.enable',{patterns:[
    'https://identitytoolkit.googleapis.com/*','https://securetoken.googleapis.com/*','https://firestore.googleapis.com/*',
    'https://*.cloudfunctions.net/*','https://*.run.app/*','https://firebaseinstallations.googleapis.com/*',
    'https://fcmregistrations.googleapis.com/*','https://fcm.googleapis.com/*',
  ].map(urlPattern=>({urlPattern}))});
  const text=()=>evaluate(`(document.body?.innerText??'')+' '+[...document.querySelectorAll('[aria-label]')].map(e=>e.getAttribute('aria-label')).join(' ')`);
  const screenshot=async suffix=>{const result=await command('Page.captureScreenshot',{format:'png'});await writeFile(path.join(output,`${name}-${suffix}.png`),Buffer.from(result.data,'base64'));};
  const wait=async value=>{await command('Page.bringToFront');for(let i=0;i<250;i++){try{await evaluate("document.querySelector('flt-semantics-placeholder')?.click()");if((await text()).includes(value))return;}catch{}await pause(150);}await screenshot('failure');throw Error(`${name}: expected ${value}`);};
  const press=async point=>{await command('Input.dispatchMouseEvent',{type:'mousePressed',button:'left',clickCount:1,...point});await command('Input.dispatchMouseEvent',{type:'mouseReleased',button:'left',clickCount:1,...point});};
  const click=async label=>{
    await command('Page.bringToFront');
    for(let i=0;i<250;i++){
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
  const control=await connection(version.webSocketDebuggerUrl);
  const staff={};
  for(const role of ['admin','waiter','kitchen']) {
    const email=`${role}-${randomUUID()}@example.test`,password=randomUUID();
    const fixture=spawnSync(process.execPath,['tools/provision_emulator_staff.mjs','--email',email,'--role',role,'--restaurant','smart-restaurant-sample'],{
      windowsHide:true,stdio:'ignore',env:{...process.env,TEST_STAFF_PASSWORD:password},
    });
    if(fixture.status!==0)throw Error('Local staff fixture failed.');
    const tab=await page(control,port,role);await tab.fill(0,email);await tab.fill(1,password);await tab.click('Log in');
    await tab.wait(`${role[0].toUpperCase()+role.slice(1)} Dashboard`);staff[role]=tab;
    if(role==='admin')await tab.click('Orders');
  }
  customer=await page(control,port,'customer');await customer.click('Continue as Guest');await customer.wait('Customer Home');
  await customer.click('Scan QR');await customer.fill(0,await readFile('build/phase6-qa/table-invitation.url.txt','utf8'));
  await customer.click('Validate table link');await customer.wait('Active table session');await customer.click('Menu');
  await customer.click('View Signature Smash Burger');await customer.wait('Dish details');
  await customer.click('Single · Included');await customer.click('Add to cart · PKR 850');
  await customer.wait('The menu');await pause(700);
  await customer.click('Cart');await customer.wait('Your cart');
  await customer.click('Continue to checkout');await customer.wait('Secure checkout');
  await customer.wait('Place Order');await customer.click('Place Order');await customer.wait('Order placed');
  const number=(await customer.text()).match(/SR-[0-9]+/)?.[0];if(!number)throw Error('Missing authoritative order number.');
  await customer.click('View Order Details');await customer.wait('Live order tracking');await customer.wait('Pending · current');
  const action=async(tab,label)=>{await tab.click(label);await tab.wait(`${label}?`);await tab.click('Confirm action');};
  const track=async status=>{await customer.wait(`${status} · current`);await customer.screenshot(status.toLowerCase());};
  for(const role of ['admin','waiter','kitchen']){await staff[role].wait('Search order or table');await staff[role].fill(0,number);}
  await action(staff.waiter,'Accept Order');await track('Accepted');
  await action(staff.kitchen,'Start Preparing');await track('Preparing');
  await action(staff.kitchen,'Mark Ready');await track('Ready');
  await action(staff.waiter,'Mark Served');await track('Served');
  await staff.admin.click('Confirm payment');await staff.admin.wait('Confirm restaurant payment');await staff.admin.click('Confirm action');
  await customer.wait('Payment: paid');await action(staff.admin,'Complete Order');await track('Completed');
  await customer.click('Notifications');await customer.wait('Your notification center');
  const unread=Number((await customer.text()).match(/(\d+) unread in your latest/)?.[1]);if(unread<7)throw Error('Missing order notifications.');
  for(const label of ['New order submitted','Order accepted','Preparation started','Order ready','Order served','Restaurant payment confirmed','Order completed'])await customer.wait(label);
  await customer.click('Mark as read');await customer.wait(`${unread-1} unread in your latest`);
  await customer.click('Mark all as read');await customer.wait('0 unread in your latest');
  await customer.command('Emulation.setDeviceMetricsOverride',{width:390,height:844,deviceScaleFactor:1,mobile:true});await customer.screenshot('notification-mobile');
  await customer.click(`Open ${number}`);await customer.wait('Completed · current');
  for(const role of ['admin','waiter','kitchen']){
    await staff[role].click('Notifications');await staff[role].wait('Your notification center');await staff[role].wait('Order accepted');
    if(role==='kitchen'&&(await staff[role].text()).includes('Restaurant payment confirmed'))throw Error('Kitchen payment notification leak.');
    await staff[role].click('Mark all as read');await staff[role].wait('0 unread in your latest');
    await staff[role].screenshot('notifications');
    await staff[role].click(`Open ${number}`);
    await staff[role].wait(role==='admin'?'Completed · current':'This order is no longer in your authorized queue.');
  }
  await customer.click('Continue browsing');await customer.wait('The menu');
  await customer.click('Scan QR');await customer.wait('Active table session');
  await customer.click('End Session');await customer.wait('Session: disconnected');
  await endOwnFixtureSession();
  if(errors.length||productionAttempts)throw Error(`Browser failures: ${errors.length}; production attempts: ${productionAttempts}`);
  console.log('Four independent real Chrome customer/admin/waiter/kitchen sessions: full live timeline and notification workflow passed.');
  console.log('Private read/mark-all, mobile navigation and kitchen financial restrictions: passed.');
  console.log('Rendering exceptions: 0. Production Firebase requests: 0. No production FCM registration/delivery.');
  console.log('No temporary tables created. Auditable order/payment fixtures retained; no genuine restaurant records deleted.');
  await control.command('Browser.close');
} finally {
  try { await endOwnFixtureSession(); }
  catch { console.error('Retaining an unconfirmed test session; no broad cleanup was attempted.'); }
  clearTimeout(deadline);for(const socket of sockets)socket.close();browser.kill();server.close();
}
