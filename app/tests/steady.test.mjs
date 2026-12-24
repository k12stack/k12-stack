// Every request has a time limit, a request the server never started is asked again, and a failure says which kind it was:
// a busy server is never shown as a role that may not look (live audit, Dec 24).
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { steady, errorKind, plainError, trouble, within, limitFor } from '../steady.js';

const REST = 'https://x.supabase.co/rest/v1/rpc/', say = (status, body) => new Response(JSON.stringify(body), { status });
const cache = { code: 'PGRST002', message: 'Could not query the database for the schema cache. Retrying.' };
const fast = { seconds: { rest: 0.05, long: 0.2, file: 0.2 }, waits: [1, 1, 1], wait: () => Promise.resolve() };

test('a request the server never started is asked again, a few times and no more', async () => {
  let n = 0;
  const r = await steady(async () => (++n < 3 ? say(503, cache) : say(200, { ok: true })), fast)(REST + 'whoami', { method: 'POST' });
  assert.deepEqual([r.status, await r.json(), n], [200, { ok: true }, 3]);
  n = 0; const down = await steady(async () => { n++; return say(503, cache); }, fast)(REST + 'whoami');
  assert.deepEqual([down.status, n], [503, 4], 'four tries, then the answer as it is');
});
test('a request that may have run is never sent twice', async () => {
  for (const [status, body] of [[500, { code: '57014', message: 'canceling statement due to statement timeout' }], [503, { message: 'upstream' }], [400, { code: 'P0001', message: 'No.' }]]) {
    let n = 0; const r = await steady(async () => { n++; return say(status, body); }, fast)(REST + 'approve_requisition', { method: 'POST' });
    assert.deepEqual([r.status, n], [status, 1]);
  }
  let n = 0; await assert.rejects(steady(async () => { n++; throw new TypeError('Failed to fetch'); }, fast)(REST + 'x', { method: 'POST' })); assert.equal(n, 1);
});
test('no request waits for good, not even one whose answer stops halfway', async () => {
  const never = (_, { signal }) => new Promise((_, no) => signal.addEventListener('abort', () => no(new DOMException('aborted', 'AbortError'))));
  await assert.rejects(steady(never, fast)(REST + 'recognize_document'), e => e.name === 'TimeoutError' && plainError({ message: `${e.name}: ${e.message}` }) === 'K12 Stack took too long to answer. Try again in a moment.');
  const half = async (_, { signal }) => new Response(new ReadableStream({ start: c => { c.enqueue(new TextEncoder().encode('{"a":')); signal.addEventListener('abort', () => c.error(new DOMException('aborted', 'AbortError'))); } }));
  await assert.rejects(steady(half, fast)(REST + 'my_work'), { name: 'TimeoutError' });
});
test('making a private copy of the demo gets longer than a read, and an answer with no body stays empty', async () => {
  const slow = async () => { await new Promise(r => setTimeout(r, 90)); return say(200, {}); };
  assert.equal((await steady(slow, fast)(REST + 'start_demo')).status, 200);
  await assert.rejects(steady(async (u, i) => { await new Promise((r, no) => { setTimeout(r, 90); i.signal.addEventListener('abort', () => no(new Error('stopped'))); }); return say(200, {}); }, fast)(REST + 'whoami'), { name: 'TimeoutError' });
  assert.equal(await (await steady(async () => new Response(null, { status: 204 }), fast)(REST + 'x')).text(), '');
});
test('each failure has a kind, and only a refusal is about the person', () => {
  const kinds = [[{ code: '42501', message: 'permission denied for table people' }, 403, 'denied'], [{ message: 'x' }, 403, 'denied'], [cache, 503, 'busy'], [{ code: '57014', message: 'canceling statement' }, 500, 'busy'],
    [{ message: 'TypeError: Failed to fetch' }, 0, 'busy'], [{ message: 'TimeoutError: no answer' }, 0, 'busy'], [{ message: '<html>504</html>' }, 504, 'busy'], [{ code: '53300', message: 'too many clients' }, 500, 'busy'],
    [{ code: 'PGRST202', message: 'Could not find the function' }, 404, 'missing'], [{ code: '42883', message: 'no function' }, 400, 'missing'], [{ code: 'P0001', message: 'Choose a day.' }, 400, 'said'], [{ code: '23505', message: 'duplicate key' }, 409, 'broken']];
  for (const [e, status, kind] of kinds) { assert.equal(errorKind(e, status), kind, e.message); assert.equal(trouble(e, status).kind, kind); }
  for (const [e, status, kind] of kinds) if (kind !== 'said') assert.ok(!/schema cache|canceling|duplicate key|html|function/.test(plainError(e, status)), 'never the database\'s own words');
  assert.equal(plainError({ message: 'TypeError: Failed to fetch' }), "K12 Stack can't be reached. Check your connection and try again.");
});
test('reading a file has a limit of its own', async () => {
  await assert.rejects(within(new Promise(() => {}), 0.02, 'Too long.'), { message: 'Too long.', kind: 'busy' });
  assert.equal(await within(Promise.resolve(3), 1, 'x'), 3);
});

const read = f => readFileSync(new URL('../' + f, import.meta.url), 'utf8');
const files = (d = '') => readdirSync(new URL('../' + d, import.meta.url), { withFileTypes: true }).flatMap(e => e.isDirectory() ? (['vendor', 'tests'].includes(e.name) ? [] : files(d + e.name + '/')) : e.name.endsWith('.js') ? [d + e.name] : []);
test('no screen says a role may not look without knowing that the server said so', () => {
  const bad = [];
  for (const f of files()) read(f).split('\n').forEach((l, i) => { if (/^\s*(\/\/|\*)/.test(l) || /^const NOT_YOURS/.test(l)) return;
    if (/[Yy]our role does not include|not yours to (see|open|make)|belongsTo\(/.test(l) && !/^export (const|function) (belongsTo|noAccess|problem)|^\s*import |^export \{/.test(l) && !['steady.js'].includes(f) && !/noAccess\(|notYours\(|whyNot\(|gone \? /.test(l)) bad.push(`${f}:${i + 1}`); });
  assert.deepEqual(bad, [], 'use noAccess, notYours or whyNot (ui.js)');
});
test('the client is given the steady fetch, once', () => {
  assert.match(read('ui.js'), /createClient\(cfg\.supabaseUrl, cfg\.supabaseKey, \{ global: \{ fetch: steady\(/);
});

test('the browser waits longer than the database does, so work that is still going is never called a failure', () => {
  const dir = new URL('../../supabase/migrations/', import.meta.url), limits = {};
  for (const f of readdirSync(dir).sort()) {
    const sql = readFileSync(new URL(f, dir), 'utf8');
    for (const m of sql.matchAll(/create (?:or replace )?function (?:public\.)?(\w+)\s*\(((?:(?!\bas \$)[\s\S])*)\bas \$/gi)) { const t = m[2].match(/statement_timeout\s*(?:=|to)\s*'(\d+)s'/i); if (t) limits[m[1]] = +t[1]; else if (!/^_/.test(m[1])) delete limits[m[1]]; }
    for (const m of sql.matchAll(/alter function (?:public\.)?(\w+)\s*\([^;]*?statement_timeout\s*(?:=|to)\s*'(\d+)s'/gi)) limits[m[1]] = +m[2];
  }
  const app = [...readdirSync(new URL('../', import.meta.url), { recursive: true })].filter(f => /\.js$/.test(f) && !/^(vendor|tests)\//.test(f)).map(f => readFileSync(new URL('../' + f, import.meta.url), 'utf8')).join('\n')
    + readdirSync(dir).sort().slice(-60).map(f => readFileSync(new URL(f, dir), 'utf8')).join('\n');   // a shared screen's buttons are named in the database
  const asked = Object.entries(limits).filter(([n, t]) => t > 20 && !n.startsWith('class_lists_') /* asked by the server, not a browser */ && new RegExp(`'${n}'`).test(app));
  assert.ok(asked.length > 20, `found ${asked.length}`);
  // The most the browser waits for anything is three minutes, whatever the database allows
  assert.deepEqual(asked.filter(([n, t]) => limitFor(REST + n) <= Math.min(t, 179)).map(([n, t]) => `${n} ${t}s`), []);
});
