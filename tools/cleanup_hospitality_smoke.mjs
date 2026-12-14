import { readFile, unlink } from 'node:fs/promises';
import { getAuth } from '../functions/emulator_admin.js';
import { localDatabase } from './local_table_tools.mjs';

const db = localDatabase();
try {
  const fixture = JSON.parse(await readFile('build/phase8-qa/fixture.json', 'utf8'));
  const rid = fixture.restaurantId, root = db.doc(`restaurants/${rid}`);
  const restaurant = (await root.get()).data();
  if (!/^qa-phase8-[0-9a-f-]{36}$/.test(rid) || rid !== `qa-phase8-${fixture.runId}` ||
      restaurant?.qaOwned !== true || restaurant.qaRunId !== fixture.runId ||
      restaurant.qaOwnerUid !== fixture.accounts.admin.uid) {
    throw Error('QA root/run/owner proof is missing. Retaining all records.');
  }
  const refs = new Map();
  const add = ref => refs.set(ref.path, ref);
  async function collect(query, maximum) {
    const snapshot = await query.limit(maximum + 1).get();
    if (snapshot.size > maximum) throw Error('Fixture exceeds bounded cleanup limits. Retaining data.');
    for (const doc of snapshot.docs) add(doc.ref);
    return snapshot.docs;
  }
  // Complete every ownership check before deleting anything. Missing Auth users
  // are allowed only with root UID proof, to resume an interrupted own cleanup.
  for (const [role, account] of Object.entries(fixture.accounts)) {
    let user;
    try { user = await getAuth().getUser(account.uid); }
    catch (error) { if (error.code !== 'auth/user-not-found') throw error; }
    if (restaurant.qaUids?.[role] !== account.uid || user &&
        (user.email !== account.email ||
         !(user.email?.startsWith('qa-phase8-') || role === 'customer' && !user.email && user.providerData.length === 0) ||
         Date.parse(user.metadata.creationTime) < fixture.since - 1000 ||
         role !== 'customer' && user.customClaims?.restaurantId !== rid)) {
      throw Error('Unproven QA identity. Retaining data.');
    }
    for (const name of ['orders', 'waiterRequests', 'reviews', 'loyaltyTransactions', 'rewardRedemptions']) {
      const records = await db.collection(name).where('customerUid', '==', account.uid).limit(101).get();
      if (records.size > 100 || records.docs.some(d => d.data().restaurantId !== rid)) {
        throw Error('An identity has unrelated restaurant records. Retaining data.');
      }
    }
  }
  for (const name of ['orders', 'operationalOrders', 'restaurantPayments', 'restaurantDaily',
    'waiterRequests', 'reviews', 'restaurantReviewStats', 'restaurantLoyaltyStats',
    'loyaltyTransactions', 'rewardRedemptions', 'notifications', 'restaurantNotifications',
    'tables', 'tableQrReferences', 'auditLogs']) {
    const records = await collect(db.collection(name).where('restaurantId', '==', rid), 500);
    for (const record of records) {
      if (name === 'orders') await collect(record.ref.collection('statusHistory'), 20);
      if (name === 'waiterRequests') await collect(db.collection('_assistanceLocks').where('requestId', '==', record.id), 10);
      if (name === 'rewardRedemptions') await collect(db.collection('_rewardLocks').where('redemptionId', '==', record.id), 10);
    }
  }
  for (const account of Object.values(fixture.accounts)) {
    for (const name of ['_checkoutQuotes', '_orderRequests', '_staffActions', '_assistanceActions', '_redemptionAttempts']) {
      await collect(db.collection(name).where('uid', '==', account.uid), 200);
    }
    const session = db.doc(`tableSessions/${account.uid}`), data = (await session.get()).data();
    if (data?.restaurantId === rid) add(session);
    const state = db.doc(`notificationState/${account.uid}`);
    await collect(state.collection('reads'), 100); add(state);
    add(db.doc(`users/${account.uid}`)); add(db.doc(`staffMembers/${account.uid}`));
    for (const operation of ['manage', 'connect', 'validate', 'end', 'list', 'menu', 'quote',
      'order-submit', 'order-outcome', 'processing', 'review', 'assistance-create', 'assistance-action', 'reward-redeem']) {
      add(db.doc(`_operationLimits/${account.uid}-${operation}`));
    }
  }
  for (const name of ['menuItems', 'menuCategories', 'orderingSettings', 'loyaltySettings', 'loyaltyAccounts']) {
    await collect(root.collection(name), 100);
  }
  add(db.doc(`_orderCounters/${rid}`)); add(root);
  if (refs.size > 500) throw Error('Owned fixture exceeds the atomic cleanup batch limit. Retaining data.');
  if (process.argv.includes('--dry-run')) {
    console.log(`Verified owned fixture: ${refs.size} bounded document paths; four owned identities. No data changed.`);
  } else {
    for (const account of Object.values(fixture.accounts)) {
      try { await getAuth().deleteUser(account.uid); }
      catch (error) { if (error.code !== 'auth/user-not-found') throw error; }
    }
    // One bounded Firestore commit avoids partial tree deletion/BulkWriter retries.
    // Root ownership markers remain if the commit fails, so cleanup can resume.
    const batch = db.batch(); for (const ref of refs.values()) batch.delete(ref);
    await batch.commit();
    await unlink('build/phase8-qa/fixture.json');
    console.log('Removed only the verified QA-owned restaurant, fixture identities and bounded records. Genuine restaurant data was preserved.');
  }
} finally { await db.terminate(); }
