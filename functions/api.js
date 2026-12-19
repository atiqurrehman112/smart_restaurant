import express from 'express';
import { HttpsError } from 'firebase-functions/v2/https';

function reject(res, error) {
  if (res.writableEnded || res.destroyed) return;
  const safe = error instanceof HttpsError ? error :
    new HttpsError('internal', 'The request could not be confirmed.');
  if (safe.code === 'resource-exhausted') res.locals.limitSource = 'app';
  res.status(safe.httpErrorCode.status).json({error: safe.toJSON()});
}

export function createApi({app = express(), auth, services, origins, timeoutMs = 30000, cloud = false, maxRequests = 600}) {
  app.disable('x-powered-by');
  app.enable('case sensitive routing');
  app.get('/health', (_, res) => res.json({ok:true}));
  app.use((req, res, next) => {
    const start = Date.now();
    res.set('Cache-Control', 'no-store').vary('Origin');
    const timer = setTimeout(() => reject(res, new HttpsError('deadline-exceeded',
      'Check the outcome before retrying.')), timeoutMs);
    res.once('close', () => clearTimeout(timer));
    res.once('finish', () => console.info(JSON.stringify({
      operation: res.locals.operation, status: res.statusCode, ms: Date.now()-start,
      limitSource: res.locals.limitSource, waiterState: res.locals.waiterState,
      waiterMode: res.locals.waiterMode
    })));
    const origin = req.get('origin');
    if (origin !== undefined) {
      if (!origins.includes(origin)) return reject(res, new HttpsError('permission-denied','Origin denied.'));
      res.set({'Access-Control-Allow-Origin':origin, 'Access-Control-Allow-Headers':'Authorization, Content-Type',
        'Access-Control-Allow-Methods':'POST'});
      if (req.method === 'OPTIONS') return res.sendStatus(204);
    }
    next();
  });
  // Bound verification and parsing work before touching Auth or Firestore.
  // Per-process guard only. Persistent actor limits remain in the services.
  let resetAt = 0, requests = 0;
  app.use((req,res,next) => {
    const now = Date.now();
    if (now >= resetAt) { resetAt = now + 60000; requests = 0; }
    if (++requests > maxRequests) return reject(res,new HttpsError('resource-exhausted','Retry later.'));
    next();
  });
  app.use(express.json({limit:'64kb', inflate:false}));
  app.post('/v1/:operation', async (req,res) => {
    const name = req.params.operation;
    if (!Object.hasOwn(services,name)) throw new HttpsError('not-found','Unknown operation.');
    res.locals.operation = name;
    const data = req.body?.data;
    if (!req.is('application/json') || !data || typeof data !== 'object' ||
        Array.isArray(data) || Object.keys(req.body).length !== 1 || req.url.includes('?')) {
      throw new HttpsError('invalid-argument','Expected a JSON data object.');
    }
    const bearer = /^Bearer ([\w.-]+)$/.exec(req.get('authorization') ?? '');
    const invalid = new HttpsError('unauthenticated','Sign in again.');
    if (!bearer || bearer[1].length > 8192) throw invalid;
    if (cloud && !/^[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+$/.test(bearer[1])) throw invalid;
    let token;
    try {
      token = await auth.verifyIdToken(bearer[1], true);
    } catch (e) {
      if (e.code === 'auth/id-token-revoked') throw new HttpsError('permission-denied','Sign in again.');
      if (e.code === 'auth/user-disabled') throw new HttpsError('permission-denied','Account disabled.');
      if (['auth/internal-error','app/network-error','auth/network-request-failed'].includes(e.code))
        throw new HttpsError('unavailable','Authentication temporarily unavailable.');
      throw invalid;
    }
    if (!Number.isFinite(token.exp) || token.exp * 1000 <= Date.now()) throw invalid;
    if (res.writableEnded || res.destroyed) return;
    const result = await services[name]({uid:token.uid, token},data);
    if (name === 'interpretMenuRequest') {
      // A 200 alone does not distinguish accepted model output from a fallback.
      if (['ok','clarify','limited','unavailable'].includes(result?.state)) {
        res.locals.waiterState = result.state;
      }
      if (result?.state === 'limited') res.locals.limitSource = 'groq';
      if (result?.state === 'ok' && result.meal) res.locals.waiterMode = 'meal';
    }
    if (!res.writableEnded && !res.destroyed) res.json({result});
  });
  app.use((_,res) => reject(res,new HttpsError('not-found','Unknown route.')));
  app.use((error,req,res,next) => {
    if (error.type === 'entity.too.large') return res.status(413).json({error:{status:'INVALID_ARGUMENT',message:'Body too large.'}});
    if (error.status >= 400 && error.status < 500 && !(error instanceof HttpsError))
      return reject(res,new HttpsError('invalid-argument','Invalid request.'));
    reject(res,error);
  });
  return app;
}
