import { initializeApp, getApps, getFirestore, FieldValue } from '../functions/emulator_admin.js';

export function localDatabase() {
  if (process.env.FIRESTORE_EMULATOR_HOST !== '127.0.0.1:8085' ||
      process.env.FIREBASE_AUTH_EMULATOR_HOST !== '127.0.0.1:9099') {
    throw Error('Set local Firestore 127.0.0.1:8085 and Auth 127.0.0.1:9099 emulator variables first.');
  }
  const app = getApps()[0] ?? initializeApp({ projectId: 'demo-smart-restaurant' });
  if (app.options.projectId !== 'demo-smart-restaurant') throw Error('Only the demo emulator project is allowed.');
  return getFirestore(app);
}
export const demoRestaurantId = 'smart-restaurant-sample';
export async function seedTables(db) {
  const restaurant = db.collection('restaurants').doc(demoRestaurantId);
  await db.runTransaction(async tx => {
    if (!(await tx.get(restaurant)).exists) tx.create(restaurant, { id: demoRestaurantId, name: 'Smart Restaurant Demo',
      active: true, authVersion: 1, createdAt: FieldValue.serverTimestamp(), updatedAt: FieldValue.serverTimestamp() });
  });
  for (let number = 1; number <= 12; number++) {
    const suffix = String(number).padStart(2, '0');
    const ref = db.collection('tables').doc(`table-${suffix}`);
    await db.runTransaction(async tx => {
      if (!(await tx.get(ref)).exists) tx.create(ref, { id: ref.id, restaurantId: demoRestaurantId, label: `Table ${suffix}`,
        capacity: number <= 8 ? 4 : 6, active: true, authVersion: 1, qrHash: null,
        createdAt: FieldValue.serverTimestamp(), updatedAt: FieldValue.serverTimestamp() });
    });
  }
}

export async function localManager(db) {
  // This helper cannot run until localDatabase has checked both demo endpoints.
  const uid = 'local-table-helper';
  await db.runTransaction(async tx => {
    const ref = db.doc(`staffMembers/${uid}`);
    const record = (await tx.get(ref)).data();
    if (!record) {
      tx.create(ref, { uid, role: 'admin', restaurantId: demoRestaurantId, active: true, protected: true, version: 1 });
    } else if (record.uid !== uid || record.active !== true || record.protected !== true ||
        record.version !== 1 || record.role !== 'admin' || record.restaurantId !== demoRestaurantId) {
      throw Error('Local helper membership changed. Existing access was preserved.');
    }
  });
  return { uid, token: { role: 'admin', restaurantId: demoRestaurantId, email_verified: true, staffVersion: 1 } };
}
