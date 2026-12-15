import express from 'express';
import { vercelConfig } from './cloud_config.js';
import { cloudOptions, localOptions, startApi } from './runtime.js';

// One app per warm worker. Vercel owns the listener and request lifecycle.
const env = process.env;
const isolated = env.NODE_ENV === 'test' && env.API_MODE === 'local' &&
  env.GCLOUD_PROJECT === 'demo-smart-restaurant-tests' &&
  env.FIRESTORE_EMULATOR_HOST === '127.0.0.1:8086' &&
  env.FIREBASE_AUTH_EMULATOR_HOST === '127.0.0.1:9098';
const options = isolated ? localOptions(true) : cloudOptions(vercelConfig(env));
const app = express();
startApi(options, app);
export default app;
