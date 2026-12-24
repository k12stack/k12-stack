// What the browser keeps for a returning demo visitor (app/demo-keep.js, app/door.js): made-up data only, forgotten when
// the person changes, and never a reason to skip asking the server.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import vm from 'node:vm';

const store = () => { const m = new Map(); return { getItem: k => m.has(k) ? m.get(k) : null, setItem: (k, v) => m.set(k, String(v)), removeItem: k => m.delete(k), get size() { return m.size; } }; };
globalThis.localStorage = store();
const K = await import('../demo-keep.js');
const src = f => readFileSync(new URL('../' + f, import.meta.url), 'utf8');

const visitor = { signed_in: false, email: null, persona: 'bo_finance_chief', person: { id: 'p1', demo: true, level: 4 }, org: { kind: 'sandbox', practice: false }, architect_until: null };
const work = { count: 1, items: [{ key: '1', title: 'Approve a requisition' }] };

test('a demo visitor\'s last to-dos are kept, with whose they are', () => {
  K.keep('u1', visitor, work);
  assert.deepEqual(K.last(), { uid: 'u1', me: visitor, work });
});

test('nobody\'s real data is ever kept', () => {
  for (const [why, me] of Object.entries({
    'a district\'s own account': { ...visitor, signed_in: true, email: 'a@example.org', persona: null, org: { kind: 'district' } },
    'a signed-in account in the demo': { ...visitor, signed_in: true },
    'an account with an email': { ...visitor, email: 'a@example.org' },
    'an anonymous visitor in a real district': { ...visitor, org: { kind: 'district' } },
    'a practice district': { ...visitor, org: { kind: 'sandbox', practice: true } },
    'a person who is not made up': { ...visitor, person: { id: 'p1', demo: false, level: 4 } },
    'a parent or a student': { ...visitor, person: null },
    'the System Architect': { ...visitor, person: { id: 'p1', demo: true, level: 6 } },
    'an hour as System Architect': { ...visitor, architect_until: '2026-12-23T20:00:00Z' },
    'nobody': null })) {
    K.keep('u1', visitor, work); K.keep('u1', me, work);
    assert.equal(K.last(), null, `${why} keeps nothing, and clears what was there`);
  }
});

test('an answer that failed is not kept as a list', () => { K.keep('u1', visitor, { items: [], problem: 'too long' }); assert.equal(K.last().work, null); });

test('choosing another person, leaving and starting over forget it', () => {
  for (const fn of ['start_demo', 'end_demo', 'reset_sandbox', 'start_practice', 'use_practice', 'switch_hat']) {
    K.keep('u1', visitor, work); K.moved(fn); assert.equal(K.last(), null, fn);
  }
  K.keep('u1', visitor, work); K.moved('my_work'); assert.ok(K.last(), 'reading the list forgets nothing');
  assert.match(src('ui.js'), /export async function rpc\(fn, params = \{\}\) \{\n  const at = load\.drawing; moved\(fn\);/, 'every call goes through rpc(), which says so before it asks');
});

test('storage that is off or full keeps nothing and breaks nothing', () => {
  const was = globalThis.localStorage;
  globalThis.localStorage = { getItem() { throw new Error('off'); }, setItem() { throw new Error('full'); }, removeItem() { throw new Error('off'); } };
  try { K.keep('u1', visitor, work); assert.equal(K.last(), null); assert.equal(K.people(), null); K.forget(); } finally { globalThis.localStorage = was; }
});

test('the kept list of people serves at once, and the new one replaces it', async () => {
  const row = k => ({ key: k, description: '', is_default: true });
  let answer; const sel = () => new Promise(r => { answer = r; });
  const a = { personas: [] }, first = K.demoPeople(sel, a); answer([row('a')]); await first;
  assert.deepEqual(a.personas.map(p => p.key), ['a'], 'the first time waits for the server');
  const b = { personas: [] }; await K.demoPeople(sel, b);
  assert.deepEqual(b.personas.map(p => p.key), ['a'], 'the next time does not');
  answer([row('a'), row('b')]); await new Promise(r => setTimeout(r));
  assert.deepEqual(b.personas.map(p => p.key), ['a', 'b']);
  localStorage.removeItem('k12.demo.people'); const c = { personas: [] }; await K.demoPeople(() => Promise.reject(new Error('no such table')), c); assert.deepEqual(c.personas, []);
});

test('the door opens the to-dos only at the bare address, for a visitor who was here', () => {
  const run = (address, { kept = { uid: 'u1', me: visitor }, session = {} } = {}) => {
    const u = new URL(address, 'https://demo.example.org'), went = [], local = store(), ses = store();
    if (kept) local.setItem('k12.demo.me', JSON.stringify(kept)); for (const [k, v] of Object.entries(session)) ses.setItem(k, v);
    vm.runInNewContext(src('door.js'), { location: { pathname: u.pathname, hash: u.hash, search: u.search, replace: x => went.push(x) }, localStorage: local, sessionStorage: ses, JSON });
    return went;
  };
  assert.deepEqual(run('/'), ['/me']); assert.deepEqual(run('/?theme=dark'), ['/me'], 'the website sends its theme');
  assert.deepEqual(run('/', { kept: null }), [], 'a new visitor chooses a person');
  for (const at of ['/#/', '/#/all', '/#/business_office', '/?code=abc', '/?error=x', '/?theme=dark&code=abc', '/me']) assert.deepEqual(run(at), [], at);
  assert.deepEqual(run('/', { session: { 'k12.after.path': '/me' } }), [], 'a sign-in on its way back is left alone');
  const html = src('index.html'); assert.ok(html.indexOf('/app/door.js') > 0 && html.indexOf('/app/door.js') < html.indexOf('/app/theme.js'), 'before anything else loads');
});

test('what is kept is only shown while the server is asked who this is and what is waiting', () => {
  const me = src('me/me.js'), boot = me.slice(me.indexOf('async function boot()'), me.indexOf('// Signed in, but nobody here:'));
  assert.match(boot, /rpc\('whoami'\)/); assert.match(boot, /askWork\(\)/);
  assert.match(boot, /was\.uid === uid && was\.me\.person\.id === state\.me\.person\.id && was\.me\.persona === state\.me\.persona/, 'the kept page stays only for the same account, person and role');
  assert.match(boot, /forget\(\); state\.work = null;\n    if \(was\) \{ location\.replace\('\/#\/'\); return; \}/, 'and goes when the server says nobody is here');
  assert.doesNotMatch(me, /localStorage/);
});
