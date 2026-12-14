import { FieldValue } from '../functions/emulator_admin.js';
import { demoRestaurantId, localDatabase } from './local_table_tools.mjs';

// These tables retain auditable test orders. Never rotate a dining table for QA.
export async function prepareQaTables(db) {
  await db.runTransaction(async tx => {
    const refs = ['qa-browser', 'qa-android'].map(id => db.doc('tables/' + id));
    const [restaurant, ...tables] = await tx.getAll(db.doc('restaurants/' + demoRestaurantId), ...refs);
    if (!restaurant.data()?.active) throw Error('Seed the local demo restaurant first.');
    for (const table of tables) {
      const label = table.id === 'qa-browser' ? 'QA Browser' : 'QA Android';
      if (table.exists) {
        const current = table.data();
        if (current.qaOwner !== 'local-regression-v1' || current.restaurantId !== demoRestaurantId ||
            !current.active || current.label !== label) {
          throw Error('QA table ownership or state mismatch. No rotation allowed.');
        }
        continue;
      }
      tx.create(table.ref, {id: table.id, restaurantId: demoRestaurantId, label,
        qaOwner: 'local-regression-v1', capacity: 2, active: true, authVersion: 1, qrHash: null,
        createdAt: FieldValue.serverTimestamp(), updatedAt: FieldValue.serverTimestamp()});
    }
  });
}
if (import.meta.main) {
  const db = localDatabase();
  try { await prepareQaTables(db); } finally { await db.terminate(); }
}
