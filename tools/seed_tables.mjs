import { localDatabase, seedTables } from './local_table_tools.mjs';
const db = localDatabase();
await seedTables(db);
console.log('Demo restaurant and Table 01–12 are ready. Existing tables, QR rotations and sessions were preserved.');
await db.terminate();
