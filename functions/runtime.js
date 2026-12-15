import { cert, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore } from 'firebase-admin/firestore';
import { createServices } from './services.js';
import { createApi } from './api.js';
import { projectId, validateCredential } from './cloud_config.js';

export function localOptions(isolated) {
  const env = process.env;
  if (env.VERCEL || env.VERCEL_ENV || env.FIREBASE_SERVICE_ACCOUNT_JSON) {
    throw Error('Local mode unavailable.');
  }
  const id = isolated ? 'demo-smart-restaurant-tests' : 'demo-smart-restaurant';
  for (const [key,value] of Object.entries({
    GCLOUD_PROJECT: id, API_MODE:'local',
    FIREBASE_AUTH_EMULATOR_HOST: isolated ? '127.0.0.1:9098' : '127.0.0.1:9099',
    FIRESTORE_EMULATOR_HOST: isolated ? '127.0.0.1:8086' : '127.0.0.1:8085'
  })) {
    if (env[key] && env[key] !== value) throw Error('Inconsistent local emulator configuration.');
    env[key] = value;
  }
  return {firebase: {projectId:id}, origins:['http://localhost:5001','http://localhost:5004'], cloud:false};
}

export function cloudOptions({origins,data}) {
  try {
    validateCredential(data);
    return {firebase:{projectId,credential:cert(data)}, origins, cloud:true};
  } catch {
    throw Error('Cloud credential unavailable or invalid.');
  }
}

export function startApi({firebase, origins, cloud}, app) {
  const instance = initializeApp(firebase);
  return createApi({app, auth:getAuth(instance), services:createServices(getFirestore(instance)), origins, cloud});
}
