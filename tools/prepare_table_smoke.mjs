import { mkdir, writeFile } from 'node:fs/promises';
import QRCode from 'qrcode';
import { localDatabase, seedTables, demoRestaurantId } from './local_table_tools.mjs';
import { createTableService } from '../functions/table_service.js';

const db = localDatabase();
await seedTables(db);
const service = createTableService(db);
const generated = await service.rotateTableQr({ uid: 'local-camera-test-helper', token: {
  role: 'admin', restaurantId: demoRestaurantId, email_verified: true,
}}, { tableId: 'table-12' });
const link = `http://localhost:5001/#/table/v1/${generated.reference}`;
const output = 'build/phase4-qa'; await mkdir(output, { recursive: true });
await writeFile(`${output}/table-invitation.url.txt`, link, { mode: 0o600 });
// A deterministic camera scene containing a newly generated, random server QR.
// Chrome's fake device feeds these pixels into the real mobile_scanner decoder.
const qr = QRCode.create(link, { errorCorrectionLevel: 'M' }).modules;
const width = 640, height = 480, scale = 7, side = (qr.size + 8) * scale;
const y = Buffer.alloc(width * height, 235);
for (let row = 0; row < qr.size; row++) for (let col = 0; col < qr.size; col++) {
  if (!qr.get(row, col)) continue;
  const x = Math.floor((width - side) / 2) + (col + 4) * scale;
  const top = Math.floor((height - side) / 2) + (row + 4) * scale;
  for (let dy = 0; dy < scale; dy++) y.fill(16, (top + dy) * width + x, (top + dy) * width + x + scale);
}
const frame = Buffer.concat([Buffer.from('FRAME\n'), y, Buffer.alloc(width * height / 2, 128)]);
await writeFile(`${output}/table-camera.y4m`, Buffer.concat([Buffer.from(`YUV4MPEG2 W${width} H${height} F30:1 Ip A1:1 C420jpeg\n`), ...Array(30).fill(frame)]));
console.log('Prepared local Table 12 invitation and synthetic camera video in build/phase4-qa. Previous Table 12 QR/session authorizations were revoked.');
await db.terminate();
