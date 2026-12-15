import { readFile } from 'node:fs/promises';
import { cloudConfig } from './cloud_config.js';
import { cloudOptions, localOptions, startApi } from './runtime.js';

const env = process.env;
const local = process.argv.includes('--local');
const isolated = local && process.argv.includes('--tests');
const port = local ? (isolated ? 5051 : 5050) : Number(env.PORT);

async function renderOptions() {
  const origins = cloudConfig(env);
  try {
    const data = JSON.parse(await readFile(env.GOOGLE_APPLICATION_CREDENTIALS,'utf8'));
    const options = cloudOptions({origins,data});
    await options.firebase.credential.getAccessToken();
    return options;
  } catch {
    throw Error('Cloud credential unavailable or invalid.');
  }
}

const api = startApi(local ? localOptions(isolated) : await renderOptions());
const server = api.listen(port,local ? '127.0.0.1':'0.0.0.0', () => {
  console.info(JSON.stringify({ready:true,port}));
  process.send?.('ready');
});
server.requestTimeout = 30000;
server.headersTimeout = 10000;
for (const signal of ['SIGINT','SIGTERM','disconnect']) process.once(signal, () => {
  server.close(() => process.exit(0));
  setTimeout(() => process.exit(1),35000).unref();
});
