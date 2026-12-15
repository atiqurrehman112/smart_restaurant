// Local operator command. Never import this file into the web service.
import { parseArgs } from 'node:util';
import { readFile } from 'node:fs/promises';
import { initializeApp, getAuth, getFirestore, FieldValue } from '../functions/emulator_admin.js';
import { provisionVerified } from '../functions/verified_membership.js';
import { defaultLoyaltySettings } from '../functions/loyalty_service.js';
import { validateItem } from '../functions/menu_service.js';
import { validId, text } from '../functions/commerce_security.js';

const cloud = 'smart-restaurant-cfc8a';
const test = 'demo-smart-restaurant-tests';
const restaurantId = 'smart-restaurant';
const stamp = () => FieldValue.serverTimestamp();
function requireSafe(condition) {
  if (!condition) throw Error('Configuration or record conflict.');
}

function options() {
  const {values:v,positionals} = parseArgs({allowPositionals:true, options:{
    project:{type:'string'}, restaurant:{type:'string'}, uid:{type:'string'}, email:{type:'string'},
    'dry-run':{type:'boolean'}, apply:{type:'boolean'}, confirm:{type:'string'}, isolated:{type:'boolean'}
  }});
  const action = positionals[0];
  requireSafe(positionals.length === 1 && ['init','admin'].includes(action) &&
    v.restaurant === restaurantId && v.project === (v.isolated ? test : cloud));
  requireSafe(action === 'admin' ? validId(v.uid) && !!v.email : !v.uid && !v.email);
  const confirmation = [action,v.project,restaurantId,v.uid].filter(Boolean).join('/');
  requireSafe(v.apply ? !v['dry-run'] && v.confirm === confirmation : v['dry-run'] && !v.confirm);
  const env = process.env;
  for (const project of [env.GCLOUD_PROJECT,env.GOOGLE_CLOUD_PROJECT]) requireSafe(!project || project === v.project);
  if (v.isolated) {
    requireSafe(env.FIRESTORE_EMULATOR_HOST === '127.0.0.1:8086' &&
      env.FIREBASE_AUTH_EMULATOR_HOST === '127.0.0.1:9098');
  } else {
    requireSafe(env.OWNER_SETUP_PROJECT === cloud && env.GCLOUD_PROJECT === cloud &&
      !env.RENDER && !env.API_MODE && !env.FIREBASE_CONFIG &&
      !Object.keys(env).some(k => k.includes('EMULATOR')));
  }
  return {...v,action};
}

async function initializeRestaurant(db, dryRun) {
  const menu = JSON.parse(await readFile(new URL('../build/sample-menu.json',import.meta.url),'utf8'));
  requireSafe(menu.restaurantId === 'smart-restaurant-sample' && menu.items.length === 24 && menu.categories.length === 8);
  const root = db.doc('restaurants/' + restaurantId);
  const records = [[root,{id:restaurantId,name:'Smart Restaurant',currency:'PKR',
    timeZone:'Asia/Karachi',authVersion:1,active:true}]];
  function add(collection, value) {
    records.push([root.collection(collection).doc(value.id),{...value,restaurantId}]);
  }
  const categories = new Set();
  for (const [sortOrder,category] of menu.categories.entries()) {
    requireSafe(validId(category.id));
    categories.add(category.id);
    add('menuCategories',{id:category.id,name:text(category.name,60),archived:false,sortOrder});
  }
  for (const item of menu.items) {
    requireSafe(categories.has(item.categoryId));
    add('menuItems',validateItem(item));
  }
  requireSafe(menu.items.some(item=>item.id === defaultLoyaltySettings.menuItemId && item.available && !item.archived));
  add('orderingSettings',{id:'current',enabled:true,currency:'PKR',chargesMinor:0});
  add('loyaltySettings',{id:'current',...defaultLoyaltySettings});
  for (let n=1;n<=12;n++) {
    const suffix=String(n).padStart(2,'0');
    const id=restaurantId+'-table-'+suffix;
    records.push([db.doc('tables/'+id),{id,restaurantId,label:'Table '+suffix,
      capacity:n<=8?4:6,active:true,authVersion:1,qrHash:null}]);
  }
  requireSafe(new Set(records.map(([ref])=>ref.path)).size === 47);
  const marker = db.doc('_restaurantSetup/'+restaurantId);
  return db.runTransaction(async tx=>{
    if ((await tx.get(marker)).exists) {
      requireSafe((await tx.get(root)).data()?.id === restaurantId);
      return {state:'unchanged'};
    }
    const prior = await tx.getAll(...records.map(([ref])=>ref));
    requireSafe(prior.every(doc=>!doc.exists));
    if (dryRun) return {state:'would-create',records:records.length};
    for (const [ref,data] of records) tx.create(ref,{...data,createdAt:stamp(),updatedAt:stamp()});
    tx.create(marker,{restaurantId,createdAt:stamp(),version:1});
    tx.create(db.collection('auditLogs').doc(),{restaurantId,actorUid:'owner-cli',
      action:'restaurant.initialized',createdAt:stamp()});
    return {state:'initialized',records:records.length};
  });
}

try {
  const v = options();
  const app = initializeApp({projectId:v.project});
  try {
    const db = getFirestore(app);
    const result = v.action === 'init' ? await initializeRestaurant(db,!v.apply) :
      await provisionVerified(db,getAuth(app),{restaurantId,role:'admin',uid:v.uid,email:v.email,dryRun:!v.apply});
    console.log(JSON.stringify({project:v.project,restaurantId,action:v.action,dryRun:!v.apply,...result}));
  } finally { await app.delete(); }
} catch {
  console.error('Setup refused or incomplete. Check approved project, identity, catalogue and existing records. Inspect audit state before retrying.');
  process.exitCode = 1;
}
