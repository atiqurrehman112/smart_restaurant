import { fork, spawn } from 'node:child_process';
import { once } from 'node:events';

if (process.env.FIRESTORE_EMULATOR_HOST !== '127.0.0.1:8086' ||
    process.env.FIREBASE_AUTH_EMULATOR_HOST !== '127.0.0.1:9098') throw Error('Isolated suite required.');
const server = process.argv.includes('--vercel')
  ? fork('tools/serverless_test.mjs', [], {execArgv:['--no-experimental-require-module']})
  : fork('functions/server.js',['--local','--tests']);
try {
  await Promise.race([once(server,'message'),once(server,'exit').then(()=>{throw Error('API stopped');})]);
  const tests = spawn(process.execPath,['--test','--test-concurrency=1','test/firebase/*.test.mjs','test/http/*.test.mjs'],
    {stdio:'inherit',env:{...process.env,TEST_HTTP:'1'}});
  process.exitCode = (await once(tests,'exit'))[0] ?? 1;
} finally {
  if (server.connected) server.disconnect();
}
