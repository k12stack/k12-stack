// node --test supabase/functions/oneroster-pull/links.test.mjs
// A stand-in student system: pages, a token that runs out, a refused result, a list that lies about its length. No network.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { service, readLists, putGrades, runLinks, lineItem, result, SCOPES } from './links.js';

const reply = (status, body, headers = {}) => ({ ok: status >= 200 && status < 300, status, headers: { get: k => headers[k.toLowerCase()] ?? null }, json: async () => body });
/** One made-up student system. cap: the most it gives in a page; expireAfter: calls before its token runs out; refuse: { path end: status } */
function school(data = {}, { cap = 1000, expireAfter = Infinity, refuse = {}, total = true, token = 200 } = {}) {
  const s = { calls: [], tokens: 0, left: 0, stored: {} };
  s.fetch = async (url, init = {}, purpose) => {
    s.calls.push({ url, init, purpose });
    const u = new URL(url);
    if (u.pathname === '/token') { if (token !== 200) return reply(token, {}); s.tokens++; s.left = expireAfter; return reply(200, { access_token: 'tok' + s.tokens, expires_in: 3600 }); }
    if (init.headers.Authorization !== 'Bearer tok' + s.tokens || s.left-- <= 0) return reply(401, {});
    const parts = u.pathname.split('/'), end = parts.pop();
    if (init.method === 'PUT') { const no = Object.entries(refuse).find(([k]) => u.pathname.endsWith(k)); if (no) return reply(no[1], { imsx_description: 'Ava Sample is not enrolled' }); s.stored[`${parts.pop()}/${end}`] = JSON.parse(init.body); return reply(201, {}); }
    const all = data[end] || [], from = +u.searchParams.get('offset'), n = Math.min(cap, +u.searchParams.get('limit'));
    return reply(200, { [end]: all.slice(from, from + n) }, total ? { 'x-total-count': String(total === true ? all.length : total) } : {});
  };
  return s;
}
const many = (n, f) => Array.from({ length: n }, (_, i) => f(i));
const START = { version: '1.1', base_url: 'https://sis.example/api/ims/oneroster/v1p1/', token_url: 'https://sis.example/token' };
const quick = { pause: async () => {} };
const SEND = { ...START, allowed: true, keys: 'sealed', category: 'cat1', make_category: true, class: 'c1', school: 'o1', period: 'p2', day: '2026-12-24',
  items: [{ id: 'i1', title: 'Average, Period 2', assigned: '2026-11-04', due: '2026-12-15', max: 100 }], results: [{ row: 'r1', id: 'x1', item: 'i1', student: 'u1', score: 88.5, letter: 'B' }, { row: 'r2', id: 'x2', item: 'i1', student: 'u2', score: 70 }] };

test('the address works whether the district typed the host or the whole path', () => {
  for (const b of ['https://sis.example/api', 'https://sis.example/api/', 'https://sis.example/api/ims/oneroster/v1p1/', 'https://sis.example/api/ims/oneroster']) assert.equal(service(b, '1.1', 'gradebook'), 'https://sis.example/api/ims/oneroster/v1p1');
  assert.equal(service('https://sis.example', '1.2', 'gradebook'), 'https://sis.example/ims/oneroster/gradebook/v1p2');
  assert.equal(service('https://sis.example', '1.2', 'rostering'), 'https://sis.example/ims/oneroster/rostering/v1p2');
});

test('every page is read, also when the student system gives fewer than asked', async () => {
  for (const total of [true, false]) {
    const s = school({ users: many(25, i => ({ sourcedId: 'u' + i })) }, { cap: 7, total }), got = [];
    await readLists(s.fetch, START, 'id', 'secret', async (kind, rows) => { if (kind === 'user') got.push(...rows); }, quick);
    assert.equal(new Set(got.map(r => r.sourcedId)).size, 25);
  }
});

test('a token that runs out half way is asked for again, once, and the reading goes on', async () => {
  const s = school({ users: many(25, i => ({ sourcedId: 'u' + i })) }, { cap: 5, expireAfter: 6 }); let n = 0;
  await readLists(s.fetch, START, 'id', 'secret', async (k, rows) => { if (k === 'user') n += rows.length; }, quick);
  assert.equal(n, 25); assert.ok(s.tokens > 1);
  const never = school({}, { expireAfter: 0 });
  await assert.rejects(readLists(never.fetch, START, 'id', 'secret', async () => {}, quick), /401/);
  assert.equal(never.tokens, 2);
});

test('a list that says it is longer than what came is not taken', async () => {
  const s = school({ orgs: [{ sourcedId: 'o1' }] }, { total: 40 });
  await assert.rejects(readLists(s.fetch, START, 'id', 'secret', async () => {}, quick), /said it has 40 orgs and gave 1/);
});

test('a student system that gives its first page over and over is not taken', async () => {
  const s = school({ orgs: many(30, i => ({ sourcedId: 'o' + i })) }, { total: false }), stuck = (u, i, p) => s.fetch(u.replace(/offset=\d+/, 'offset=0'), i, p);
  await assert.rejects(readLists(stuck, START, 'id', 'secret', async () => {}, { ...quick, limit: 10 }), /same page/);
});

test('the read asks to read and the send asks to write, and neither follows a redirect', async () => {
  const s = school({}); await readLists(s.fetch, START, 'id', 'secret', async () => {}, quick);
  assert.match(decodeURIComponent(s.calls[0].init.body), new RegExp(SCOPES['1.1'].read.replaceAll('/', '\\/'))); assert.equal(s.calls[0].purpose, 'credentials');
  const g = school({}); await putGrades(g.fetch, SEND, 'id', 'secret', quick);
  assert.match(decodeURIComponent(g.calls[0].init.body), /gradebook\.createput/);
  for (const c of [...s.calls, ...g.calls]) assert.equal(c.init.redirect, 'error');
});

test('averages go as ids and numbers, with no place for a name', async () => {
  for (const version of ['1.1', '1.2']) {
    const s = school({}), out = await putGrades(s.fetch, { ...SEND, version }, 'id', 'secret', quick);
    assert.deepEqual(out, [{ row: 'r1', ok: true }, { row: 'r2', ok: true }]);
    assert.deepEqual(Object.keys(s.stored), ['categories/cat1', 'lineItems/i1', 'results/x1', 'results/x2']);
    const r = s.stored['results/x1'].result; assert.equal(r.score, 88.5); assert.equal(r.scoreStatus, 'fully graded'); assert.equal(r.student.sourcedId, 'u1'); assert.equal(r.textScore, version === '1.2' ? 'B' : undefined);
  }
  const loud = { ...SEND, name: 'Ava Sample', email: 'ava@s.example' }, x = { ...SEND.results[0], name: 'Ava Sample', email: 'ava@s.example' };
  assert.doesNotMatch(JSON.stringify([result(loud, x, 'now'), lineItem(loud, SEND.items[0], 'now')]), /Ava|@/);
});

test('one refused result is said in our words, and the rest still go', async () => {
  const s = school({}, { refuse: { 'results/x2': 422 } }), out = await putGrades(s.fetch, SEND, 'id', 'secret', quick);
  assert.equal(out[0].ok, true); assert.equal(out[1].ok, false); assert.match(out[1].reason, /closed/); assert.doesNotMatch(out[1].reason, /Ava/);
  const all = await putGrades(school({}, { refuse: { 'lineItems/i1': 403 } }).fetch, SEND, 'id', 'secret', quick);
  assert.ok(all.every(x => !x.ok && /write grades/.test(x.reason)));
});

test('a district\'s own category is used and none is made', async () => {
  const s = school({}); await putGrades(s.fetch, { ...SEND, category: 'theirs', make_category: false }, 'id', 'secret', quick);
  assert.equal(s.stored['lineItems/i1'].lineItem.category.sourcedId, 'theirs'); assert.ok(!Object.keys(s.stored).some(k => k.startsWith('categories')));
});

test('a busy student system is given a moment', async () => {
  let n = 0; const s = school({}), slow = async (u, i, p) => /orgs/.test(u) && n++ < 2 ? reply(429, {}, { 'retry-after': '1' }) : s.fetch(u, i, p), waits = [];
  await readLists(slow, START, 'id', 'secret', async () => {}, { pause: async ms => { waits.push(ms); } });
  assert.deepEqual(waits, [1000, 1000]);
});

test('a whole turn: a failure is told to the database, never an address or a secret', async () => {
  const said = [], db = answers => async (name, args) => { said.push([name, args]); return answers[name]; };
  const answers = { student_links_due: [{ org: 'o', pull: true, sends: ['g1'] }], class_lists_start: { ...START, allowed: true, pull: 'p', keys: 'sealed' }, class_lists_rows: { allowed: true }, class_lists_done: { status: 'Loaded' }, grades_start: SEND, grades_done: { status: 'Sent' } };
  const open = async () => ['id', 'top-secret'];
  assert.deepEqual(await runLinks({ rpc: db(answers), open, fetchFn: school({ users: [{ sourcedId: 'u1' }] }).fetch, opts: quick }), [{ org: 'o', lists: 'Loaded' }, { org: 'o', grades: 'Sent' }]);
  assert.equal(said.find(x => x[0] === 'class_lists_done')[1].p_error, null);
  said.length = 0;
  await runLinks({ rpc: db(answers), open, fetchFn: async () => { throw new Error('connect https://sis.example/token top-secret'); }, opts: quick });
  assert.equal(said.find(x => x[0] === 'class_lists_done')[1].p_error, 'The student system did not answer. Nothing changed.');
  assert.doesNotMatch(JSON.stringify(said), /top-secret/);
  said.length = 0;
  await runLinks({ rpc: db(answers), open, fetchFn: school({}, { token: 401 }).fetch, opts: quick });
  assert.match(said.find(x => x[0] === 'grades_done')[1].p_error, /id and secret/);
});
