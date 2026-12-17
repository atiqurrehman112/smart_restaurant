import { randomUUID } from 'node:crypto';
import { HttpsError } from 'firebase-functions/v2/https';
import { stamp } from './commerce_security.js';

const minute = 60_000, day = 86_400_000;
const sum = events => events.reduce((n, event) => n + event.tokens, 0);

export function throttle(reason, waitMs) {
  throw new HttpsError('resource-exhausted', 'Smart Waiter request limit reached.', {
    source: 'app', reason, retryAfterSeconds: Math.max(1, Math.ceil(waitMs / 1000)),
  });
}

// Admit requests atomically across all workers. Keep at most 100 small entries,
// with no messages or user IDs. Also honor the existing UTC-day counters.
export async function reserve(db, uid, now, tokens) {
  if (!Number.isSafeInteger(tokens) || tokens < 1) throw Error('Missing AI reservation.');
  const id = randomUUID();
  const window = Math.floor(now / day);
  const ref = key => db.doc('_operationLimits/ai-' + key);
  return db.runTransaction(async tx => {
    const [global, daily, personal] = await tx.getAll(ref('global'), ref('daily'), ref('daily-' + uid));
    const cooldown = global.get('cooldownUntil') ?? 0;
    if (cooldown > now) {
      return {state:'limited', source:'groq', retryAfterSeconds:Math.ceil((cooldown - now) / 1000)};
    }
    const count = doc => doc.get('window') === window ? doc.get('count') : 0;
    const reset = (window + 1) * day - now;
    if (count(personal) >= 20) throttle('user-day', reset);
    if (count(daily) >= 100) throttle('global-day', reset);
    const events = (global.get('events') ?? []).filter(e => e.at > now - day);
    const recent = events.filter(e => e.at > now - minute);
    if (events.length >= 100 || sum(events) + tokens > 190000) {
      throttle('global-day', events[0].at + day - now);
    }
    if (recent.length >= 8 || sum(recent) + tokens > 7500) {
      throttle('global-minute', recent.length ? recent[0].at + minute - now : minute);
    }
    events.push({id, at:now, tokens});
    tx.set(global.ref, {events, updatedAt:stamp()});
    for (const doc of [daily, personal]) {
      tx.set(doc.ref, {window, count:count(doc)+1, updatedAt:stamp()});
    }
    return {id};
  });
}

// Replace the pessimistic preflight cost only with trusted provider usage.
// A timeout or lost response keeps the reservation, including its request slot.
export async function reconcile(db, id, usage, retrySeconds) {
  const measured = Number.isSafeInteger(usage) && usage > 0;
  if (!measured && !retrySeconds) return;
  const ref = db.doc('_operationLimits/ai-global');
  await db.runTransaction(async tx => {
    const doc = await tx.get(ref);
    const events = doc.get('events') ?? [];
    const current = events.find(event => event.id === id);
    if (current && measured) current.tokens = usage;
    const cooldownUntil = Math.max(doc.get('cooldownUntil') ?? 0,
      retrySeconds ? Date.now() + retrySeconds * 1000 : 0);
    tx.set(ref,{events, cooldownUntil, updatedAt:stamp()});
  });
}
