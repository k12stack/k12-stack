// What the API answers, apart from the network and the database (index.ts). docs/design/api.md. Tested in api.test.mjs.
import { screen, textOf, DELIVERY_DETECTORS } from '../_shared/outbound.js';

/** k12_<district>_<secret>: the district's id is in the key, so nothing has to look across districts to find it. */
export function readKey(header) {
  const m = String(header || '').match(/^Bearer\s+(k12_([0-9a-f]{8})([0-9a-f]{4})([0-9a-f]{4})([0-9a-f]{4})([0-9a-f]{12})_[0-9a-f]{64})$/);
  return m ? { key: m[1], org: m.slice(2).join('-') } : null;
}
export const sha256 = async s => [...new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(s)))].map(b => b.toString(16).padStart(2, '0')).join('');

/** GET /v1 · GET /v1/lists/<list>?from=&limit= · POST /v1/sheets/<sheet>?check=1 */
export function route(method, url) {
  const u = new URL(url), path = u.pathname.replace(/^.*?\/api(?=\/|$)/, '').replace(/\/$/, ''), n = k => { const v = u.searchParams.get(k); return v == null ? null : /^\d{1,7}$/.test(v) ? +v : NaN; };
  if (path === '/v1' || path === '') return method === 'GET' ? { do: 'about' } : { status: 405 };
  const l = path.match(/^\/v1\/lists\/([a-z_]{2,60})$/); if (l) { const from = n('from'), limit = n('limit'); return method !== 'GET' ? { status: 405 } : Number.isNaN(from) || Number.isNaN(limit) ? { status: 400 } : { do: 'read', list: l[1], from: from ?? 0, limit: limit ?? 200 }; }
  const s = path.match(/^\/v1\/sheets\/([a-z_]{2,60})$/); if (s) return method !== 'POST' ? { status: 405 } : { do: 'write', sheet: s[1], commit: u.searchParams.get('check') !== '1' };
  return { status: 404 };
}

// The database already leaves out every column that names or describes a person. This is the shared screen every call out of
// K12 Stack goes through (R7), as a second look at what is left. Addresses of buildings and account or order numbers stay: they
// are what the list is for. Columns an architect allowed pass, but never with an identity, card or birth date in them.
export const LOOK_FOR = ['name', 'email', 'phone', ...DELIVERY_DETECTORS];
export const wordsIn = rows => textOf(rows).slice(0, 400000);
export function screened(rows, allowed, names) {
  const removed = {}; let failed = null;
  const out = rows.map(r => { const open = {}, shut = {}; for (const [k, v] of Object.entries(r)) (allowed.includes(k) ? open : shut)[k] = v;
    const a = screen({ destination: 'external', value: shut, only: LOOK_FOR, names }), b = screen({ destination: 'external', value: open, only: DELIVERY_DETECTORS });
    if (!a.allowed || !b.allowed) { failed = true; return null; }
    for (const s of [a, b]) for (const [k, v] of Object.entries(s.removed)) removed[k] = (removed[k] || 0) + v;
    return Object.fromEntries(Object.keys(r).map(k => [k, k in open ? b.value[k] : a.value[k]])); });
  return failed ? null : { rows: out, removed };
}
/** Only these words ever explain a refusal: a database error can quote a value. */
export const REASONS = { 400: 'That request is not one the API knows.', 401: 'That key is not valid. It may have ended or been cancelled.', 404: 'There is nothing at that address.', 405: 'That address does not take this kind of call.', 413: 'Send up to 500 rows, 1 MB at most.', 500: 'Something went wrong. Try again in a moment.' };
