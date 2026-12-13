import { readFile } from 'node:fs/promises';
import { parseArgs } from 'node:util';
import { pathToFileURL } from 'node:url';
import { randomUUID } from 'node:crypto';
import { initializeApp, deleteApp } from 'firebase-admin/app';
import { getFirestore, FieldValue } from 'firebase-admin/firestore';
import { getAuth } from 'firebase-admin/auth';
import { demoRestaurantId } from './local_table_tools.mjs';

// No public deletion endpoint. This is limited to unused local test tables whose
// creation audit belongs to an explicitly recorded QA principal.
export async function cleanupQaTables({ actorUids = [], tableIds, sessionUids = [], since = 0, dryRun = false, projectId = 'demo-smart-restaurant' } = {}) {
  const ports = { 'demo-smart-restaurant':[8085,9099], 'demo-smart-restaurant-tests':[8086,9098] }[projectId];
  if (!ports || process.env.FIRESTORE_EMULATOR_HOST !== `127.0.0.1:${ports[0]}` || process.env.FIREBASE_AUTH_EMULATOR_HOST !== `127.0.0.1:${ports[1]}`) throw Error('An exact demo project and matching loopback emulator pair are required.');
  const app = initializeApp({projectId}, `qa-cleanup-${randomUUID()}`);
  const db = getFirestore(app);
  let removed = 0, retained = 0;
  try {
    const endedOwners = new Set();
    for (const uid of sessionUids) {
      const user = await getAuth(app).getUser(uid);
      if (user.providerData.length === 0 && !user.email && Date.parse(user.metadata.creationTime) >= since - 1000) endedOwners.add(uid);
    }
    for (const uid of [...new Set(actorUids)]) {
      if (!/^[A-Za-z0-9_-]{1,128}$/.test(uid)) throw Error('Invalid QA owner.');
      const account = await getAuth(app).getUser(uid);
      if (!/^(admin|qr-debug|qr-render)-[0-9a-f-]{36}@example\.test$/.test(account.email ?? '') ||
          account.customClaims?.role !== 'admin' || account.customClaims?.restaurantId !== demoRestaurantId) {
        throw Error('This is not an explicitly provisioned development QA principal.');
      }
      const audits = await db.collection('auditLogs').where('actorUid','==',uid).where('action','==','table.created').limit(101).get();
      if (audits.size > 100) throw Error('QA cleanup is limited to 100 creation records per owner.');
      for (const audit of audits.docs) {
        const creation = audit.data();
        if (creation.restaurantId !== demoRestaurantId || creation.createdAt.toMillis() < since ||
            tableIds && !tableIds.includes(creation.tableId)) continue;
        const result = await db.runTransaction(async tx => {
          const ref = db.doc(`tables/${creation.tableId}`);
          const table = (await tx.get(ref)).data();
          if (!table) return 'absent';
          // Link by immutable creation time as well as the audited random ID.
          if (table.restaurantId !== demoRestaurantId || table.createdAt.toMillis() !== creation.createdAt.toMillis()) return 'retained';
          const [orders, sessions, references] = await Promise.all([
            tx.get(db.collection('orders').where('tableId','==',creation.tableId).limit(1)),
            tx.get(db.collection('tableSessions').where('tableId','==',creation.tableId).limit(101)),
            tx.get(db.collection('tableQrReferences').where('tableId','==',creation.tableId).limit(101)),
          ]);
          if (!orders.empty || sessions.size > 100 || sessions.docs.some(d=>d.data().status!=='ended' || !endedOwners.has(d.id)) || references.size > 100 || references.docs.some(d=>d.data().restaurantId!==demoRestaurantId)) return 'retained';
          if (!dryRun) {
            for (const doc of references.docs) tx.delete(doc.ref);
            for (const doc of sessions.docs) tx.delete(doc.ref);
            tx.delete(ref);
            tx.create(db.collection('auditLogs').doc(), { action:'qa.table.cleaned', restaurantId:demoRestaurantId, tableId:ref.id, sourceAuditId:audit.id, qaActorUid:uid, createdAt:FieldValue.serverTimestamp() });
          }
          return 'removed';
        });
        if (result === 'removed') removed++; else if (result === 'retained') retained++;
      }
    }
    return { removed, retained, dryRun };
  } finally { await db.terminate(); await deleteApp(app); }
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const { values } = parseArgs({ options: { manifest: { type:'string' }, 'dry-run': { type:'boolean' } } });
  if (!values.manifest) throw Error('Provide a private QA run manifest under build/.');
  const path = await import('node:path');
  const filename = path.resolve(values.manifest);
  if (!filename.startsWith(path.resolve('build') + path.sep)) throw Error('Only local build/ manifests are supported.');
  const manifest = JSON.parse(await readFile(filename,'utf8'));
  console.log(await cleanupQaTables({ ...manifest, dryRun:values['dry-run'] ?? false }));
}
