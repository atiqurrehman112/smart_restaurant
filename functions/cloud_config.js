export const projectId = 'smart-restaurant-cfc8a';
const allowed = ['web.app','firebaseapp.com'].map(domain=>'https://'+projectId+'.'+domain);
const service = 'smart-restaurant-api@'+projectId+'.iam.gserviceaccount.com';

function originsFor(env) {
  const origins = (env.WEB_ORIGINS ?? '').split(',');
  if (env.GCLOUD_PROJECT !== projectId ||
      (env.GOOGLE_CLOUD_PROJECT && env.GOOGLE_CLOUD_PROJECT !== projectId) ||
      !origins.every(origin=>allowed.includes(origin)) ||
      Object.keys(env).some(k=>k.includes('EMULATOR') || k==='FIREBASE_CONFIG')) {
    throw Error('Invalid cloud configuration.');
  }
  return origins;
}

export function cloudConfig(env) {
  if (env.API_MODE !== 'render' || env.VERCEL || env.FIREBASE_SERVICE_ACCOUNT_JSON ||
      env.GOOGLE_APPLICATION_CREDENTIALS !== '/etc/secrets/firebase-admin.json' ||
      !/^[1-9][0-9]{0,4}$/.test(env.PORT ?? '') || Number(env.PORT)>65535) {
    throw Error('Invalid Render configuration.');
  }
  return originsFor(env);
}

export function vercelConfig(env) {
  // Check deployment provenance before reading the production-only secret.
  if (env.API_MODE !== 'vercel' || env.VERCEL !== '1' || env.VERCEL_ENV !== 'production' ||
      env.VERCEL_TARGET_ENV !== 'production' ||
      env.VERCEL_GIT_REPO_OWNER !== 'atiqurrehman112' ||
      env.VERCEL_GIT_REPO_SLUG !== 'smart_restaurant' ||
      env.VERCEL_GIT_COMMIT_REF !== 'feature/free-cloud-deployment' ||
      env.GOOGLE_APPLICATION_CREDENTIALS !== undefined) {
    throw Error('Invalid Vercel configuration.');
  }
  const origins = originsFor(env);
  try {
    const data = JSON.parse(env.FIREBASE_SERVICE_ACCOUNT_JSON);
    validateCredential(data);
    return {origins, data};
  } catch {
    throw Error('Cloud credential unavailable or invalid.');
  }
}

// Only the approved service identity. Do not accept arbitrary credential URLs.
export function validateCredential(data) {
  if (data.type !== 'service_account' || data.project_id !== projectId ||
      data.client_email !== service || typeof data.private_key !== 'string' || !data.private_key.trim() ||
      data.token_uri !== 'https://oauth2.googleapis.com/token') {
    throw Error('Invalid service identity.');
  }
}
