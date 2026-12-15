import { readFile } from 'node:fs/promises';
import { cloudConfig, validateCredential, projectId as cloudProject } from './cloud_config.js';
import { cert, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore } from 'firebase-admin/firestore';
import { createServices } from './services.js';
import { createApi } from './api.js';

const env = process.env;
const local = process.argv.includes('--local');
const isolated = local && process.argv.includes('--tests');
const projectId = local ? (isolated ? 'demo-smart-restaurant-tests' : 'demo-smart-restaurant') : cloudProject;
const port = local ? (isolated ? 5051 : 5050) : Number(env.PORT);
if (local) {
  for (const [key,value] of Object.entries({
    GCLOUD_PROJECT: projectId, API_MODE:'local',
    FIREBASE_AUTH_EMULATOR_HOST: isolated ? '127.0.0.1:9098' : '127.0.0.1:9099',
    FIRESTORE_EMULATOR_HOST: isolated ? '127.0.0.1:8086' : '127.0.0.1:8085'
  })) {
    if (env[key] && env[key] !== value) throw Error('Inconsistent local emulator configuration.');
    env[key] = value;
  }
}
const origins = local ? ['http://localhost:5001','http://localhost:5004'] : cloudConfig(env);
if (local) {
  initializeApp({projectId});
} else {
  try {
    const data = JSON.parse(await readFile(env.GOOGLE_APPLICATION_CREDENTIALS,'utf8'));
    validateCredential(data);
    const credential = cert(data);
    await credential.getAccessToken();
    initializeApp({projectId,credential});
  } catch {
    throw Error('Cloud credential unavailable or invalid.');
  }
}
const api = createApi({auth:getAuth(),services:createServices(getFirestore()),origins, cloud:!local});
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
