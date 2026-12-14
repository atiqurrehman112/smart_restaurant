import { cleanupQaTables } from './qa_table_cleanup.mjs';
import {localDatabase} from './local_table_tools.mjs';
import {getAuth,getApps} from '../functions/emulator_admin.js';
import http from 'node:http';
import path from 'node:path';
import { readFile, mkdir, mkdtemp, writeFile } from 'node:fs/promises';
import { spawn, spawnSync } from 'node:child_process';
import { randomUUID } from 'node:crypto';

// Local browser integration test. Build with FIREBASE_ENV=emulator and start
// npm run emulators first. No production account or credentials are used.
await fetch('http://127.0.0.1:9099/emulator/v1/projects/demo-smart-restaurant/config');
const root = path.resolve('build/web');
const output = path.resolve('build/qr-fix-qa');
await mkdir(output, { recursive: true });
const profile = await mkdtemp(path.join(output, 'chrome-'));
const mime = { '.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json', '.wasm': 'application/wasm', '.ttf': 'font/ttf', '.png': 'image/png' };
const server = http.createServer(async (request, response) => {
  const pathname = decodeURIComponent(new URL(request.url, 'http://localhost').pathname);
  const file = path.resolve(root, '.' + (pathname === '/' ? '/index.html' : pathname));
  if (!file.startsWith(root + path.sep)) { response.writeHead(403).end(); return; }
  try {
    const body = await readFile(file);
    response.writeHead(200, { 'Content-Type': mime[path.extname(file)] ?? 'application/octet-stream' });
    response.end(body);
  } catch { response.writeHead(404).end(); }
});
await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
const browser = spawn(process.env.CHROME_PATH ?? 'C:/Program Files/Google/Chrome/Application/chrome.exe', [
  '--headless=new', '--disable-gpu', '--no-first-run', '--no-default-browser-check',
  '--remote-debugging-port=0', `--user-data-dir=${profile}`, 'about:blank',
  '--use-fake-device-for-media-stream',
  `--use-file-for-fake-video-capture=${path.join(output, 'table-camera.y4m')}`,
], { windowsHide: true, stdio: 'ignore' });
const pause = milliseconds => new Promise(resolve => setTimeout(resolve, milliseconds));
let socket;
let nextId = 0;
const pending = new Map();
const errors = []; const consoleErrors = [];
const manifest={actorUids:[],tableIds:[],sessionUids:[],since:Date.now()};
let originalClipboard, db;
let productionRequests = 0;
const deadline = setTimeout(async () => {
  console.error('QR browser test timed out; retaining the private run manifest for recovery.');
  browser.kill(); server.close();
  try {
    if (manifest.actorUids.length && process.env.QR_KEEP_FIXTURE !== '1') {
      console.log('Scoped timeout cleanup:', await cleanupQaTables(manifest));
    }
  } catch { console.error('Run only the recorded manifest cleanup after investigating retained fixtures.'); }
  process.exit(1);
}, 600000);

try {
  let port;
  for (let attempt = 0; attempt < 60; attempt++) {
    try { port = (await readFile(path.join(profile, 'DevToolsActivePort'), 'utf8')).split('\n')[0]; break; }
    catch { await pause(200); }
  }
  if (!port) throw Error('Chrome did not start.');
  const tabs = await (await fetch(`http://127.0.0.1:${port}/json/list`)).json();
  socket = new WebSocket(tabs.find(tab => tab.type === 'page').webSocketDebuggerUrl);
  await new Promise((resolve, reject) => { socket.onopen = resolve; socket.onerror = reject; });
  socket.onmessage = event => {
    const message = JSON.parse(event.data);
    if (message.id) {
      const callback = pending.get(message.id); pending.delete(message.id);
      if (message.error) callback?.reject(Error(message.error.message));
      else callback?.resolve(message.result);
    }
    if (message.method === 'Runtime.consoleAPICalled') { const v=message.params.args.map(a=>a.value??a.description??'').join(' '); if (/EXCEPTION CAUGHT|Another exception was thrown|Cannot hit test|LayoutBuilder does not support|mouse_tracker/.test(v) && consoleErrors.length<30) consoleErrors.push(v.replace(/https?:[^\s]*\/table\/v1\/[A-Za-z0-9_-]{43}/g,'[private invitation]')); }
    if (message.method === 'Runtime.exceptionThrown') errors.push(message.params.exceptionDetails.text);
  };
  const command = (method, params = {}) => new Promise((resolve, reject) => {
    const id = ++nextId; pending.set(id, { resolve, reject });
    socket.send(JSON.stringify({ id, method, params }));
  });
  const evaluate = async expression => {
    const result = await command('Runtime.evaluate', { expression, returnByValue: true });
    if (result.exceptionDetails) throw Error('Browser evaluation failed.');
    return result.result.value;
  };
  await command('Network.enable');
  await command('Browser.setDownloadBehavior', { behavior: 'allow', downloadPath: output });
  await command('Fetch.enable', { patterns: [
    { urlPattern: 'https://identitytoolkit.googleapis.com/*' },
    { urlPattern: 'https://securetoken.googleapis.com/*' },
    { urlPattern: 'https://firestore.googleapis.com/*' },
    { urlPattern: 'https://*.cloudfunctions.net/*' },
    { urlPattern: 'https://*.run.app/*' },
    { urlPattern: 'https://firebaseinstallations.googleapis.com/*' },
    { urlPattern: 'https://fcmregistrations.googleapis.com/*' },
    { urlPattern: 'https://fcm.googleapis.com/*' },
  ] });
  socket.addEventListener('message', async event => {
    const message = JSON.parse(event.data);
    if (message.method === 'Fetch.requestPaused') {
      productionRequests++;
      await command('Fetch.failRequest', { requestId: message.params.requestId, errorReason: 'BlockedByClient' });
    }
    if (message.method === 'Network.responseReceived' && message.params.response.status >= 400 &&
        message.params.response.url.includes(':9099/')) {
      try {
        await pause(100);
        const response = await command('Network.getResponseBody', { requestId: message.params.requestId });
        const body = JSON.parse(response.body);
        console.error('Local Auth HTTP failure:', message.params.response.status, body.error?.message?.split(' : ')[0]);
      } catch { /* No response body is required for a browser failure. */ }
    }
    if (message.method === 'Network.responseReceived' && message.params.response.status >= 400 &&
        message.params.response.url.includes(':5002/')) {
      try {
        await pause(100);
        const response = await command('Network.getResponseBody', { requestId: message.params.requestId });
        const body = JSON.parse(response.body);
        console.error('Local Functions HTTP failure:', message.params.response.status, body.error?.status);
      } catch { /* Never print request payloads or private references. */ }
    }
  });
  const waitText = async text => {
    // A fresh debug build can need longer to load modules on Windows. Retain
    // exception/network guards; waiting must never hide a rendering failure.
    for (let attempt = 0; attempt < 600; attempt++) {
      try {
        await evaluate("document.querySelector('flt-semantics-placeholder')?.click()");
        const visible = await evaluate(`(document.body?.innerText ?? '') + '\\n' + [...document.querySelectorAll('[aria-label]')].map(e => e.getAttribute('aria-label')).join('\\n')`);
        if (visible?.includes(text)) return;
      } catch { /* A reload briefly replaces the document/execution context. */ }
      await pause(150);
    }
    await screenshot('failure.png');
    console.error(await evaluate('document.body.innerText'));
    const diagnostic = await command('Runtime.evaluate', { awaitPromise: true, returnByValue: true, expression: `(async () => {
      const core = await import('https://www.gstatic.com/firebasejs/13.3.0/firebase-app.js');
      const sdk = await import('https://www.gstatic.com/firebasejs/13.3.0/firebase-auth.js');
      const app = core.getApps().find(app => app.name === 'smart-restaurant-development');
      if (!app) return { stage: 'no-demo-app' };
      let retryCode = 'ok';
      try { await window.smartRestaurantPrepareEmulators(JSON.stringify(app.options), app.name, 'localhost'); }
      catch (error) { retryCode = error.code ?? error.name; }
      const config = sdk.getAuth(app).emulatorConfig;
      return { stage: 'demo-app-exists', retryCode, host: config?.host, port: config?.port, optionFields: Object.keys(app.options) };
    })()` });
    console.error('Safe bootstrap diagnostic:', diagnostic.result.value);
    throw Error(`Expected browser text: ${text}`);
  };
  const mouseClick = async position => {
    await command('Input.dispatchMouseEvent', { type: 'mousePressed', button: 'left', clickCount: 1, ...position });
    await command('Input.dispatchMouseEvent', { type: 'mouseReleased', button: 'left', clickCount: 1, ...position });
  };
  const click = async text => {
    let position;
    for (let attempt = 0; attempt < 250; attempt++) {
      position = await evaluate(`(() => {
      const element = [...document.querySelectorAll('[role="button"],[role="radio"],[role="checkbox"]')].find(element => {
        if (element.getAttribute('aria-disabled') === 'true') return false;
        const labels = [element.innerText.trim(), element.getAttribute('aria-label') ?? ''];
        return labels.some(label => label === ${JSON.stringify(text)} || label.startsWith(${JSON.stringify(text)} + String.fromCharCode(10)) || label.startsWith(${JSON.stringify(text)} + ' ') || label.replaceAll(/[0-9]/g, '').trim() === ${JSON.stringify(text)});
      });
      if (!element) return null;
      const rect = element.getBoundingClientRect(); return {x: rect.x + rect.width/2, y: rect.y + rect.height/2, height: innerHeight};
    })()`);
      if (position && position.y >= 0 && position.y < position.height) break;
      if (position) {
        await command('Input.dispatchMouseEvent', {
          type: 'mouseWheel', x: position.x, y: position.height / 2,
          deltaX: 0, deltaY: position.y < 0 ? -600 : 600,
        });
        position = null;
        await pause(150);
      }
      await pause(100);
    }
    if (!position) {
      await screenshot('failure.png');
      console.error(await evaluate('document.body.innerText'));
      throw Error(`Button not found: ${text}`);
    }
    await mouseClick({x: position.x, y: position.y}); await pause(350);
  };
  const fill = async (index, value) => {
    const position = await evaluate(`(() => {
      const elements = [...document.querySelectorAll('input,textarea')].filter(element => element.getBoundingClientRect().width > 5 && !element.classList.contains('flt-text-editing'));
      const rect = elements[${index}]?.getBoundingClientRect();
      return rect ? {x: rect.x + rect.width/2, y: rect.y + rect.height/2} : null;
    })()`);
    if (!position) throw Error(`Input ${index} not found.`);
    await mouseClick(position);
    await pause(150);
    await command('Input.dispatchKeyEvent', { type: 'keyDown', key: 'a', code: 'KeyA', windowsVirtualKeyCode: 65, modifiers: 2 });
    await command('Input.dispatchKeyEvent', { type: 'keyUp', key: 'a', code: 'KeyA', windowsVirtualKeyCode: 65, modifiers: 0 });
    await command('Input.insertText', { text: value });
    await pause(150);
  };
  const screenshot = async name => {
    // Local images and route transitions can finish after semantic text appears.
    await pause(900);
    const result = await command('Page.captureScreenshot', { format: 'png' });
    await writeFile(path.join(output, name), Buffer.from(result.data, 'base64'));
  };
  await command('Page.enable'); await command('Runtime.enable');
  await command('Emulation.setDeviceMetricsOverride', { width: 1440, height: 1100, deviceScaleFactor: 1, mobile: false });
  const origin = process.env.QR_TEST_URL ?? 'http://localhost:5004';
  if (!['http://localhost:5004','http://localhost:5001'].includes(origin)) throw Error('Use an explicitly local debug web server.');

  await command('Page.navigate', {url:origin});
  await command('Browser.grantPermissions',{origin,permissions:['clipboardReadWrite','clipboardSanitizedWrite','videoCapture']});
  const clipboard=async expression=>{const r=await command('Runtime.evaluate',{expression,awaitPromise:true,returnByValue:true});if(r.exceptionDetails)throw Error('Clipboard unavailable');return r.result.value;};
  await waitText('Scan. Order. Enjoy.'); await command('Page.bringToFront');
  try{originalClipboard=await clipboard('navigator.clipboard.readText()');}catch{}
await click('Get Started');await waitText('Welcome back.');
  const email=`qr-render-${randomUUID()}@example.test`,password=randomUUID();
  const provision=spawnSync(process.execPath,['tools/provision_emulator_staff.mjs','--email',email,'--role','admin','--restaurant','smart-restaurant-sample'],{windowsHide:true,encoding:'utf8',env:{...process.env,FIRESTORE_EMULATOR_HOST:'127.0.0.1:8085',FIREBASE_AUTH_EMULATOR_HOST:'127.0.0.1:9099',TEST_STAFF_PASSWORD:password}});
  if(provision.status!==0)throw Error('Local QA fixture failed');
  db=localDatabase();manifest.actorUids.push((await getAuth(getApps()[0]).getUserByEmail(email)).uid);
  const persist=()=>writeFile(path.join(output,'run.json'),JSON.stringify(manifest));await persist();
  await fill(0,email);await fill(1,password);await click('Log in');await waitText('Admin Dashboard');await click('Table Management');await waitText('Table 01');
  const label=`QR regression ${randomUUID().slice(0,8)}`;
  await click('Add table');await waitText('Table label');await fill(0,label);await click('Save table');await waitText(label);
  const created=await db.collection('auditLogs').where('actorUid','==',manifest.actorUids[0]).where('action','==','table.created').get();
  const tableId=created.docs[0].data().tableId;manifest.tableIds.push(tableId);await persist();
  let invitation;
  for(const verb of ['Generate','Regenerate']) {
    const before=(await db.doc(`tables/${tableId}`).get()).data();
    await click(`${verb} QR ${label}`);await waitText(`${verb} QR?`);
    const point=await evaluate(`(()=>{const e=[...document.querySelectorAll('[role="button"]')].find(e=>e.innerText.trim()==='Confirm'||e.getAttribute('aria-label')==='Confirm');const r=e.getBoundingClientRect();return{x:r.x+r.width/2,y:r.y+r.height/2};})()`);
    await mouseClick(point);await mouseClick(point);
    await waitText('Printable table invitation');await waitText('Copy invitation link');
    for(let x=200;x<1300;x+=60)await command('Input.dispatchMouseEvent',{type:'mouseMoved',x,y:420});
    await click('Copy invitation link');await waitText('Invitation link copied');invitation=await clipboard('navigator.clipboard.readText()');
    if(!/^http:\/\/localhost:5001\/#\/table\/v1\/[A-Za-z0-9_-]{43}$/.test(invitation))throw Error('Copied invitation has an unexpected format.');
    const after=(await db.doc(`tables/${tableId}`).get()).data();
    if(after.authVersion!==before.authVersion+1||after.qrHash===before.qrHash)throw Error('QR rotation duplicated or failed.');
    await screenshot(`${verb.toLowerCase()}-desktop.png`);
    await command('Emulation.setDeviceMetricsOverride',{width:390,height:844,deviceScaleFactor:1,mobile:true});await screenshot(`${verb.toLowerCase()}-mobile.png`);
    for(let x=20;x<370;x+=30)await command('Input.dispatchMouseEvent',{type:'mouseMoved',x,y:320});
    await command('Emulation.setDeviceMetricsOverride',{width:1440,height:1100,deviceScaleFactor:1,mobile:false});
    // Let the dialog and semantics finish the viewport transition before using
    // desktop pointer coordinates (the previous mobile bounds can still exist).
    await pause(700);
    await click('Download PNG');await waitText('PNG exported to Downloads.');await click('Close');await waitText(`${verb==='Generate'?'Regenerate':'Regenerate'} QR ${label}`);
  }
  // Decode the actual exported Flutter bitmap using the real web camera path.
  const {PNG}=await import('pngjs');const bitmap=PNG.sync.read(await readFile(path.join(output,`smart-restaurant-${tableId}.png`)));
  const w=640,h=480,y=Buffer.alloc(w*h,235),scale=Math.min(600/bitmap.width,440/bitmap.height);
  const dw=Math.round(bitmap.width*scale),dh=Math.round(bitmap.height*scale),left=Math.floor((w-dw)/2),top=Math.floor((h-dh)/2);
  for(let row=0;row<dh;row++)for(let col=0;col<dw;col++){const source=(Math.min(bitmap.height-1,Math.floor(row/scale))*bitmap.width+Math.min(bitmap.width-1,Math.floor(col/scale)))*4;y[(top+row)*w+left+col]=Math.round(16+(bitmap.data[source]*.299+bitmap.data[source+1]*.587+bitmap.data[source+2]*.114)*219/255);}
  const frame=Buffer.concat([Buffer.from('FRAME\n'),y,Buffer.alloc(w*h/2,128)]);
  await writeFile(path.join(output,'table-camera.y4m'),Buffer.concat([Buffer.from(`YUV4MPEG2 W${w} H${h} F30:1 Ip A1:1 C420jpeg\n`),...Array(30).fill(frame)]));
  await writeFile(path.join(output,'android-invitation.json'),JSON.stringify({link:invitation,tableId,label,restaurantId:'smart-restaurant-sample'}));
  await click('Log out');await waitText('Scan. Order. Enjoy.');await click('Get Started');await waitText('Welcome back.');await click('Continue as Guest');await waitText('Customer Home');
  const identity=await command('Runtime.evaluate',{awaitPromise:true,returnByValue:true,expression:`(async()=>{const core=await import('https://www.gstatic.com/firebasejs/13.3.0/firebase-app.js');const sdk=await import('https://www.gstatic.com/firebasejs/13.3.0/firebase-auth.js');const app=core.getApps().find(a=>a.name==='smart-restaurant-development');return sdk.getAuth(app).currentUser.uid;})()`});
  manifest.sessionUids.push(identity.result.value);await persist();
  await click('Scan QR');await click('Start camera');await waitText('Active table session');await waitText(label);await click('End Session');await waitText('Session: disconnected');
  if(consoleErrors.length||errors.length){await writeFile(path.join(output,'render-errors.txt'),[...consoleErrors,...errors].join('\n'));throw Error('Flutter/JavaScript rendering errors were captured.');}
  if(productionRequests)throw Error('Production service request attempted.');
  console.log('Debug Chrome Generate/Regenerate -> Confirm -> rendered QR, copy, PNG, resize and mouse movement: passed');
  console.log('Exported Flutter QR PNG decoded by the real web scanner and connected to the correct table: passed');
  console.log('Each confirmation rotated exactly once. Flutter rendering exceptions: 0. Production API attempts: 0.');
  if(originalClipboard!==undefined)await clipboard(`navigator.clipboard.writeText(${JSON.stringify(originalClipboard)})`);originalClipboard=undefined;
  await command('Browser.close');
} finally {
  if(originalClipboard!==undefined&&socket?.readyState===1){try{await new Promise((resolve,reject)=>{const id=++nextId;pending.set(id,{resolve,reject});socket.send(JSON.stringify({id,method:'Runtime.evaluate',params:{expression:`navigator.clipboard.writeText(${JSON.stringify(originalClipboard)})`,awaitPromise:true}}));});}catch{}}
  clearTimeout(deadline);socket?.close();browser.kill();server.close();
  if(db)await db.terminate();
  if(manifest.actorUids.length&&process.env.QR_KEEP_FIXTURE!=='1')console.log('Scoped QA cleanup:',await cleanupQaTables(manifest));
}
