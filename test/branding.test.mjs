import test from 'node:test';
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { PNG } from 'pngjs';

async function square(path, size) {
  const png = PNG.sync.read(await readFile(path));
  assert.equal(png.width, size, path);
  assert.equal(png.height, size, path);
  const pixels = new Set();
  for (let i = 0; i < png.data.length; i += 4) pixels.add(png.data.readUInt32BE(i));
  assert.ok(pixels.has(0xe6ba6aff), 'missing gold artwork in ' + path);
}

test('web launcher and favicon files contain artwork at their declared sizes', async () => {
  const manifest = JSON.parse(await readFile('web/manifest.json','utf8'));
  assert.equal(manifest.name, 'Smart Restaurant');
  assert.equal(manifest.icons.length, 4);
  for (const icon of manifest.icons) {
    const size = Number.parseInt(icon.sizes, 10);
    assert.equal(icon.sizes, size + 'x' + size);
    await square('web/' + icon.src, size);
  }
  await square('web/favicon.png', 48);
  await square('assets/images/restaurant-mark.png', 256);
});

test('legacy, adaptive and Android 12 splash resources resolve the same mark', async () => {
  const res = 'android/app/src/main/res/';
  for (const [density,size] of Object.entries({mdpi:48,hdpi:72,xhdpi:96,xxhdpi:144,xxxhdpi:192})) {
    await square(res + 'mipmap-' + density + '/ic_launcher.png', size);
  }
  const styles = await readFile(res + 'values/styles.xml','utf8');
  assert.match(styles, /@drawable\/restaurant_splash/);
  for (const path of ['drawable/restaurant_splash.xml','values-v31/styles.xml','mipmap-anydpi-v26/ic_launcher.xml']) {
    assert.match(await readFile(res + path,'utf8'), /@drawable\/restaurant_mark/);
  }
  assert.match(await readFile(res+'drawable/restaurant_mark.xml','utf8'),/#E6BA6A/);
});
