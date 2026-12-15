export const projectId = 'smart-restaurant-cfc8a';
const allowed = ['web.app','firebaseapp.com'].map(domain=>'https://'+projectId+'.'+domain);
const service = 'smart-restaurant-api@'+projectId+'.iam.gserviceaccount.com';

export function cloudConfig(env) {
  const origins = (env.WEB_ORIGINS ?? '').split(',');
  if (env.API_MODE !== 'render' || env.GCLOUD_PROJECT !== projectId ||
      (env.GOOGLE_CLOUD_PROJECT && env.GOOGLE_CLOUD_PROJECT !== projectId) ||
      env.GOOGLE_APPLICATION_CREDENTIALS !== '/etc/secrets/firebase-admin.json' ||
      !/^[1-9][0-9]{0,4}$/.test(env.PORT ?? '') || Number(env.PORT)>65535 ||
      !origins.every(origin=>allowed.includes(origin)) ||
      Object.keys(env).some(k=>k.includes('EMULATOR') || k==='FIREBASE_CONFIG')) {
    throw Error('Invalid cloud configuration.');
  }
  return origins;
}

// Only the approved service identity. Do not accept arbitrary credential URLs.
export function validateCredential(data) {
  if (data.type !== 'service_account' || data.project_id !== projectId ||
      data.client_email !== service || !data.private_key ||
      data.token_uri !== 'https://oauth2.googleapis.com/token') {
    throw Error('Invalid service identity.');
  }
}
