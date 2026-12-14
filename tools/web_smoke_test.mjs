import {cleanupQaTables} from './qa_table_cleanup.mjs';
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
const output = path.resolve('build/phase6-qa');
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
const errors = [];
const qaOwners = []; const qaSince = Date.now();
let productionRequests = 0;
const deadline = setTimeout(() => {
  console.error('Browser smoke test timed out.'); browser.kill(); server.close();
  cleanupQaTables({actorUids:qaOwners,since:qaSince}).catch(()=>console.error('Scoped cleanup failed; use the saved run manifest.')).finally(()=>process.exit(1));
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
  let interruptConnection = false, interrupted = 0;
  await command('Browser.setDownloadBehavior', { behavior: 'allow', downloadPath: output });
  await command('Fetch.enable', { patterns: [
    { urlPattern: 'http://localhost:5002/demo-smart-restaurant/us-central1/connectTableSession' },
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
      const {request,requestId} = message.params;
      if (request.url === 'http://localhost:5002/demo-smart-restaurant/us-central1/connectTableSession') {
        if (interruptConnection && request.method === 'POST') {
          interrupted++;
          await command('Fetch.failRequest', {requestId, errorReason:'InternetDisconnected'});
        } else {
          await command('Fetch.continueRequest', {requestId});
        }
        return;
      }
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
    for (let attempt = 0; attempt < 300; attempt++) {
      try {
        await evaluate("document.querySelector('flt-semantics-placeholder')?.click()");
        const visible = await evaluate(`(document.body?.innerText ?? '') + '\\n' + [...document.querySelectorAll('[aria-label]')].map(e => e.getAttribute('aria-label')).join('\\n')`);
        if (visible?.includes(text)) return;
      } catch { /* A reload briefly replaces the document/execution context. */ }
      await pause(150);
    }
    await screenshot('failure.png');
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
  const origin = `http://localhost:${server.address().port}`;
  await command('Page.navigate', { url: origin });
  await waitText('Scan. Order. Enjoy.');
  const localAuth = await evaluate(`(() => {
    const app = window.firebase_core.getApps().find(app => app.name === 'smart-restaurant-development' && app.options.projectId === 'demo-smart-restaurant');
    if (!app) return false;
    const config = window.firebase_auth.getAuth(app).emulatorConfig;
    return config?.host === 'localhost' && config?.port === 9099;
  })()`);
  if (!localAuth) throw Error('The app must be connected to the expected Auth emulator.');
  await click('Get Started'); await waitText('Welcome back.');
  await screenshot('login-desktop.png');
  await command('Emulation.setDeviceMetricsOverride', { width: 390, height: 844, deviceScaleFactor: 1, mobile: true });
  await pause(400); await screenshot('login-mobile.png');
  await command('Emulation.setDeviceMetricsOverride', { width: 1440, height: 1100, deviceScaleFactor: 1, mobile: false });
  await pause(400);
  await click('Continue as Guest'); await waitText('Customer Home');
  await command('Page.reload'); await waitText('Customer Home');
  console.log('Guest login and persistence across browser reload: passed');
  await screenshot('customer-home-desktop.png');
  await command('Emulation.setDeviceMetricsOverride', { width: 390, height: 844, deviceScaleFactor: 1, mobile: true });
  await pause(500); await screenshot('customer-home-mobile.png');
  await command('Emulation.setDeviceMetricsOverride', { width: 1440, height: 1100, deviceScaleFactor: 1, mobile: false });
  await pause(500);
  await click('Menu'); await waitText('The menu');
  await fill(0, 'Signature'); await pause(400);
  await screenshot('menu-desktop.png');
  await click('View Signature Smash Burger'); await waitText('Dish details');
  await click('Add to cart · PKR 850'); await waitText('Choose an available size.');
  await click('Single · Included'); await click('Extra cheese · +PKR 100');
  await click('Increase quantity'); await fill(0, 'Browser cart note');
  await screenshot('food-details-desktop.png');
  await click('Add to cart · PKR 1,900');
  await pause(500); await click('Cart'); await waitText('Your cart');
  await waitText('Note: Browser cart note');
  await click('Edit Signature Smash Burger'); await waitText('Dish details');
  await click('Double · +PKR 300'); await click('Save changes · PKR 2,500');
  await pause(400); await waitText('Your cart');
  await pause(2000);
  await screenshot('cart-desktop.png');
  await click('Continue to checkout'); await waitText('Table session required');
  await waitText('No order has been sent.'); await click('Back to cart');
  await click('Scan QR'); await waitText('Connect to your table');
  await fill(0, 'https://malicious.example/#/table/v1/invalid');
  await click('Validate table link'); await waitText('Invalid QR link.');
  await command('Browser.setPermission', { permission: { name: 'camera' }, setting: 'denied', origin });
  await click('Start camera'); await waitText('Camera permission denied.');
  await screenshot('camera-permission-denied.png');
  await click('Stop camera');
  await command('Browser.setPermission', { permission: { name: 'camera' }, setting: 'granted', origin });
  await click('Start camera'); await waitText('Active table session');
  await waitText('QA Browser'); await screenshot('table-connected-desktop.png');
  await click('Cart'); await waitText('Your cart');
  await click('Continue to checkout'); await waitText('Secure checkout'); await waitText('Place Order');
  await screenshot('checkout-desktop.png'); await click('Back'); await click('Scan QR');
  await click('End Session'); await waitText('Session: disconnected');
  await click('Cart'); await waitText('Note: Browser cart note');
  const tableLink = await readFile(path.join(output, 'table-invitation.url.txt'), 'utf8');
  await click('Scan QR'); await fill(0, tableLink);
  interruptConnection = true;
  await click('Validate table link'); await waitText('Session: unavailable');
  if (interrupted < 1 || (await evaluate('document.body.innerText')).includes('Active table session')) {
    throw Error('Interrupted table connection must fail closed.');
  }
  interruptConnection = false;
  await click('Connect pending invitation'); await waitText('Active table session');
  console.log('Interrupted local session connection and verified reconnect: passed');
  await screenshot('table-connected-fallback.png');
  await click('Cart'); await click('Continue to checkout'); await waitText('Secure checkout');
  await waitText('Place Order'); await click('Place Order'); await waitText('Order placed');
  await waitText('Payment: unpaid');
  const orderText = await evaluate(`document.body.innerText + [...document.querySelectorAll('[aria-label]')].map(e => e.getAttribute('aria-label')).join(' ')`);
  const orderNumber = orderText.match(/SR-[0-9]+/)?.[0];
  if (!orderNumber) throw Error('Confirmed backend order number missing.');
  await screenshot('order-confirmation.png');
  await click('View Order Details'); await waitText('Order details'); await waitText(orderNumber);
  await screenshot('order-details.png'); await click('Back'); await click('Continue browsing');
  await waitText('The menu');
  await command('Page.reload'); await waitText('Customer Home');
  await click('Scan QR'); await waitText('Active table session');
  await click('Cart'); await waitText('Your cart is empty');
  console.log('Synthetic video decoded by real web scanner, safe invalid-link rejection, pasted-link connection, restore, end session, cart preservation and real server quote/order confirmation: passed');
  await click('Profile'); await waitText('Guest account · Not linked');
  console.log('Live menu search, option validation, cart totals/editing, navigation and session-gated checkout: passed');
  await click('Create a permanent account'); await waitText('Make it your own.');
  const email = `web-${randomUUID()}@example.test`;
  const password = randomUUID();
  await fill(0, 'Browser Test Customer'); await fill(1, email);
  await fill(2, password); await fill(3, password);
  await screenshot('signup-desktop.png');
  await click('Link guest account'); await waitText('Welcome back.');
  await waitText('Check your email to verify');
  await pause(700); // Let the departing signup form release its semantic inputs.
  await fill(0, email); await fill(1, password);
  await click('Log in'); await waitText('Check your inbox.');
  await screenshot('verification-desktop.png');
  const response = await fetch('http://127.0.0.1:9099/emulator/v1/projects/demo-smart-restaurant/oobCodes');
  const codes = await response.json();
  const code = codes.oobCodes.findLast(code => code.email === email && code.requestType === 'VERIFY_EMAIL');
  if (!code) throw Error('Verification email was not sent.');
  const applied = await fetch('http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:update?key=demo-api-key', {
    method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ oobCode: code.oobCode }),
  });
  if (!applied.ok) throw Error('Local verification action failed.');
  await click('Check verification'); await waitText('Customer Home');
  await click('Cart'); await waitText('Your cart is empty');
  console.log('Cart cleared on guest upgrade logout: passed');
  await click('Profile'); await click('Order history'); await waitText(orderNumber); await screenshot('order-history.png'); await click('Back');
  console.log('Linked guest retains authoritative order history: passed');
  await click('Scan QR'); await waitText('Active table session');
  await click('End Session'); await waitText('Session: disconnected');
  await command('Page.navigate', { url: `${origin}/#/admin` });
  await waitText('Access unavailable.');
  await screenshot('unauthorized-dashboard.png');
  await command('Page.navigate', { url: `${origin}/#/customer` });
  await waitText('Customer Home');
  await click('Profile');
  await click('Log out'); await waitText('Scan. Order. Enjoy.');
  const staffAccounts = new Map();
  for (const role of ['admin','waiter','kitchen']) {
    const staffEmail = `${role}-${randomUUID()}@example.test`, staffPassword = randomUUID();
    const provision = spawnSync(process.execPath, ['tools/provision_emulator_staff.mjs', '--email', staffEmail, '--role', role, '--restaurant', 'smart-restaurant-sample'], {
      windowsHide: true, encoding: 'utf8', env: { ...process.env, FIRESTORE_EMULATOR_HOST:'127.0.0.1:8085', FIREBASE_AUTH_EMULATOR_HOST:'127.0.0.1:9099', TEST_STAFF_PASSWORD:staffPassword },
    });
    if (provision.status !== 0) throw Error('Local staff fixture failed.');
    staffAccounts.set(role,{email:staffEmail,password:staffPassword});
    if(role==='admin'){localDatabase();qaOwners.push((await getAuth(getApps()[0]).getUserByEmail(staffEmail)).uid);await writeFile(path.join(output,'table-cleanup-run.json'),JSON.stringify({actorUids:qaOwners,since:qaSince}));}
  }
  let waiterVisit=0;
  for (const role of ['waiter','kitchen','waiter','admin']) {
    const account=staffAccounts.get(role);
    await command('Page.navigate',{url:'about:blank'});
    await command('Page.navigate',{url:`${origin}/#/${role}`});
    await waitText('Welcome back.'); await fill(0,account.email); await fill(1,account.password); await click('Log in');
    await waitText(`${role[0].toUpperCase()+role.slice(1)} Dashboard`);
    if (role==='admin') await click('Orders');
    await waitText('Search order or table'); await fill(0,orderNumber); await waitText(orderNumber);
    if(role==='waiter') {
      const action=waiterVisit++===0?'Accept Order':'Mark Served';
      await click(action);await waitText(`${action}?`);await click('Confirm action');
      await waitText(action==='Accept Order'?'accepted':'served');
    } else if(role==='kitchen') {
      const visible=await evaluate('document.body.innerText');
      if(visible.includes('PKR')||visible.includes('Confirm payment')) throw Error('Kitchen financial information leak.');
      await click('Start Preparing');await waitText('Start Preparing?');await click('Confirm action');await waitText('Mark Ready');
      await click('Mark Ready');await waitText('Mark Ready?');await click('Confirm action');await waitText('READY');
      await screenshot('kitchen-kanban.png');
    } else {
      await click('Confirm payment');await waitText('Confirm restaurant payment');await click('Confirm action');await waitText('Complete Order');
      await click('Complete Order');await waitText('Complete Order?');await click('Confirm action');await waitText('completed');
      await click('Status history');await waitText('Timestamped order history');await waitText('payment_confirmed');await screenshot('order-history-timeline.png');await click('Close history');
      await click('Overview');await waitText('Confirmed sales');await waitText('PKR 2,500');await screenshot('admin-overview.png');
      await click('Analytics');await waitText('Operational analytics');await waitText('Popular paid dishes');await screenshot('analytics.png');
      await click('Staff Management');await waitText('Create development staff');await click('Create development staff');await waitText('Create emulator staff');
      await fill(0,'Browser Service Team');await fill(1,`new-staff-${randomUUID()}@example.test`);await click('Create staff account');await waitText('Development account created.');await waitText('Browser Service Team');await screenshot('staff-management.png');
      await click('Table Management');await waitText('Table 01');await click('Add table');await waitText('Table label');await fill(0,'Browser QA table');await click('Save table');await waitText('Browser QA table');
      await click('Generate QR Browser QA table');await waitText('Generate QR?');await click('Confirm');await waitText('Printable table invitation');await click('Download PNG');await waitText('PNG exported to Downloads.');await screenshot('printable-table-qr.png');await click('Close');
      await click('Edit Browser QA table');await waitText('Edit table');await fill(0,'Browser QA edited');await fill(1,'6');await click('Save table');await waitText('Browser QA edited');await screenshot('table-management.png');
      await click('Back');await click('Menu Management');await waitText('Search menu items');await fill(0,'Signature');
      await click('Edit Signature Smash Burger');await waitText('Edit menu item');await fill(2,'851.25');await click('Save menu item');await waitText('PKR 851.25');
      await click('Edit Signature Smash Burger');await fill(2,'850');await click('Save menu item');await waitText('PKR 850');await screenshot('menu-management.png');await click('Back');
    }
    await screenshot(`${role}-dashboard.png`);await click('Log out');await waitText('Scan. Order. Enjoy.');
    console.log(`Verified ${role} operational processing and protected navigation: passed`);
  }
  await command('Page.navigate',{url:'about:blank'});await command('Page.navigate',{url:`${origin}/#/customer`});
  await waitText('Welcome back.');await fill(0,email);await fill(1,password);await click('Log in');await waitText('Customer Home');
  await click('Profile');await click('Order history');await waitText('completed');await waitText('paid');await screenshot('customer-completed-order.png');await click('Back');await click('Log out');await waitText('Scan. Order. Enjoy.');
  console.log('Full QR/customer -> waiter -> kitchen -> served -> manual payment -> completed workflow, customer compatibility, admin staff/table/menu/analytics: passed');
  const pendingLink = await readFile(path.join(output, 'table-invitation.url.txt'), 'utf8');
  const pendingFragment = new URL(pendingLink).hash;
  // A phone's external QR opening starts a fresh document. Dispose the preceding
  // staff-route test document before opening this exact invitation URL.
  await command('Page.navigate', { url: 'about:blank' });
  await command('Page.navigate', { url: `${origin}/${pendingFragment}` });
  await waitText('Welcome back.'); await click('Continue as Guest');
  await waitText('Connect pending invitation'); await click('Connect pending invitation'); await waitText('Active table session');
  const cleanedUrl = await evaluate('location.hash');
  if (cleanedUrl.includes('/table/v1/')) throw Error('Pending invitation was not removed from address history.');
  console.log('Direct QR route survives guest authentication and connects only after confirmation: passed');
  await click('End Session'); await waitText('Session: disconnected');
  if (errors.length) throw Error(`Browser runtime exceptions: ${errors.join(', ')}`);
  if (productionRequests) throw Error(`Unexpected production Firebase requests blocked: ${productionRequests}`);
  console.log('Real guest linking, verification gate, verified login, direct staff-route denial and logout: passed');
  console.log('Screenshots: build/phase6-qa/');
  console.log('Production Firebase API requests: 0');
  await command('Browser.close');
} finally {
  clearTimeout(deadline); socket?.close(); browser.kill(); server.close();
  if(qaOwners.length)console.log('Scoped QA table cleanup:',await cleanupQaTables({actorUids:qaOwners,since:qaSince}));
}
