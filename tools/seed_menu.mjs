import { readFile } from 'node:fs/promises';
import { localDatabase, seedTables, demoRestaurantId } from './local_table_tools.mjs';
import { FieldValue } from '../functions/emulator_admin.js';
import { validateItem } from '../functions/menu_service.js';
const db = localDatabase();
const sample = JSON.parse(await readFile('build/sample-menu.json', 'utf8'));
if (sample.restaurantId !== demoRestaurantId || sample.items.length !== 24 || sample.categories.length !== 8) throw Error('Unexpected sample catalogue.');
await seedTables(db);
const root = db.doc(`restaurants/${demoRestaurantId}`);
async function createMissing(collection, value) {
  const ref = root.collection(collection).doc(value.id);
  await db.runTransaction(async tx => {
    if (!(await tx.get(ref)).exists) tx.create(ref, { ...value, restaurantId: demoRestaurantId,
      createdAt: FieldValue.serverTimestamp(), updatedAt: FieldValue.serverTimestamp() });
  });
}
for (const category of sample.categories) await createMissing('menuCategories', category);
for (const item of sample.items) await createMissing('menuItems', validateItem(item));
await createMissing('orderingSettings', { id: 'current', currency: 'PKR', enabled: true, chargesMinor: 0 });
await db.terminate();
console.log('Menu ready: 8 categories, 24 dishes. Existing staff edits were preserved.');
