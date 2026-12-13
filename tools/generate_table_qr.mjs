import { parseArgs } from 'node:util';
import { mkdir, writeFile } from 'node:fs/promises';
import path from 'node:path';
import QRCode from 'qrcode';
import { localDatabase, demoRestaurantId } from './local_table_tools.mjs';
import { createTableService } from '../functions/table_service.js';

const { values } = parseArgs({ options: { table: { type: 'string' }, base: { type: 'string' }, out: { type: 'string' }, 'local-only': { type: 'boolean' } } });
const base = new URL(values.base ?? '');
if (!/^table-\d{2}$/.test(values.table ?? '') || base.username || base.password || base.search || base.hash ||
    !['https:', 'http:'].includes(base.protocol)) throw Error('Provide --table, --base and --out. Use an HTTP(S) app base URL.');
const local = ['localhost', '127.0.0.1', '::1', '[::1]'].includes(base.hostname);
if ((local || base.protocol === 'http:') && !values['local-only']) {
  throw Error('Development URLs require --local-only. Never print localhost QR codes for physical-device use.');
}
const output = path.resolve(values.out ?? 'build/qr/table.png');
const buildRoot = path.resolve('build') + path.sep;
if (!output.startsWith(buildRoot) || !output.endsWith('.png')) throw Error('Write local QR output under build/ as a PNG.');
const db = localDatabase();
const service = createTableService(db);
const generated = await service.rotateTableQr({ uid: 'emulator-seed-helper', token: {
  role: 'admin', restaurantId: demoRestaurantId, email_verified: true,
} }, { tableId: values.table });
base.pathname = base.pathname.endsWith('/') ? base.pathname : `${base.pathname}/`;
base.hash = `/table/v1/${generated.reference}`;
await mkdir(path.dirname(output), { recursive: true });
await QRCode.toFile(output, base.toString(), { width: 1200, margin: 4, errorCorrectionLevel: 'M' });
await writeFile(output.replace(/\.png$/, '.url.txt'), base.toString(), { mode: 0o600 });
console.log(`QR PNG and private URL file exported under build/. ${local ? 'LOCAL COMPUTER ONLY.' : 'Use only where the configured web app is reachable.'} Old QR and sessions were revoked.`);
await db.terminate();
