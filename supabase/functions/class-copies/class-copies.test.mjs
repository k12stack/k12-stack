// The copies' server function with Google, Microsoft and the database played here. Nothing outside is called.
// Run: node --test supabase/functions/class-copies/class-copies.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { classCopies, copyName, kindOf, monitorOk, signInAddress, troubleOf } from './class-copies.js';
import { encrypt, decrypt } from '../canva/canva.js';

const KEY = Buffer.alloc(32, 7).toString('base64'), ORG = 'a0000000-0000-0000-0000-000000000001', TCH = '00000000-0000-0000-0000-000000000023', WORK = '11111111-1111-4111-8111-111111111111', COPY = '22222222-2222-4222-8222-222222222222';
const BACK = 'https://p.example.co/functions/v1/class-copies/callback';
const answer = (status, body, headers = {}) => new Response(body === null ? null : JSON.stringify(body), { status, headers });

// A small stand-in for the database: one teacher, one set of copies, the list worked as class_copies_claim and class_copies_done do
function world({ provider = 'google_files', students = 3, env: more = {}, closed = null, domain = 'd.example', sourceName = 'Story planner', named = false } = {}) {
  const w = { calls: [], states: new Map(), picks: new Map(), token: null, set: null, revoked: [], at: 1_700_000_000_000, log: [] };
  const env = { TOKEN_ENCRYPTION_KEY: KEY, GOOGLE_FILES_CLIENT_SECRET: 'g-secret', MICROSOFT_FILES_CLIENT_SECRET: 'm-secret', CLASS_COPIES_REDIRECT_URI: BACK, APP_URL: 'https://app.example/', ALLOWED_ORIGIN: 'https://app.example', KICK_SECRET: 'kick', ...more };
  const make = () => { w.set = { id: COPY, provider, folder: null, drive: null, items: Array.from({ length: students }, (_, i) => ({ id: `item-${i + 1}`, number: i + 1, state: 'waiting', begun: false, access: 'none', want: 'edit', email: `s${i + 1}@students.d.example`, name: named ? `Student ${i + 1}` : null, held: false, tries: 0 })) }; };
  const open = () => closed ? { allowed: false, reason: closed } : { allowed: true };
  const fns = {
    connection_whoami: (a, who) => ({ allowed: !!who, org: ORG, person: who }),
    class_copies_may: (a, who) => who !== TCH ? { allowed: false, reason: 'Only the class\'s teachers make copies for it.' } : open(),
    class_copies_client: () => closed ? { allowed: false } : { allowed: true, client_id: 'pub-1', tenant_id: 'district.example' },
    oauth_state_put: (a, who) => { w.states.set(a.p_state, { person: who, provider: a.p_provider, verifier_enc: a.p_verifier_enc, return_to: a.p_return_to }); return { allowed: true }; },
    oauth_state_take: a => { const s = w.states.get(a.p_state); w.states.delete(a.p_state); return s ? { allowed: true, org: ORG, ...s } : { allowed: false }; },
    copy_pick_put: a => { w.picks.set(a.p_handle, a); return { allowed: true }; },
    copy_pick_take: a => { const k = w.picks.get(a.p_handle); w.picks.delete(a.p_handle); return k && k.p_person === a.p_person ? { allowed: true, domain, provider: k.p_provider, assignment: k.p_assignment, picked: k.p_picked, access_enc: k.p_access_enc, refresh_enc: k.p_refresh_enc, expires_at: k.p_expires_at } : { allowed: false }; },
    oauth_tokens_put: a => { w.token = { access_enc: a.p_access_enc, refresh_enc: a.p_refresh_enc || w.token?.refresh_enc, expires_at: a.p_expires_at }; return { allowed: true }; },
    oauth_tokens_get: () => w.token ? { allowed: true, ...w.token } : { allowed: false },
    class_copies_start: (a, who) => { if (who !== TCH) return { allowed: false, reason: 'no' }; if (!a.p_picked?.kind) return { allowed: false, reason: 'Choose a Doc, a Sheet, Slides, or a Word, Excel or PowerPoint file.' }; const already = !!w.set; if (!already) make(); return { allowed: true, already }; },
    class_copies_state: (a, who) => who !== TCH ? { allowed: false, reason: 'no' } : { allowed: true, copies: w.set && { id: COPY, mine: true, provider, made: w.set.items.filter(i => i.state === 'made').length, left: w.set.items.filter(i => i.state !== 'made' || i.access !== i.want).length } },
    class_copies_claim: a => {
      const s = w.set, base = { allowed: true, provider, person: TCH, source: 'src1', source_name: sourceName, copy: COPY, drive: s.drive, folder: s.folder };
      if (closed) return { allowed: false, why: 'off' };
      if (!s.folder) return { ...base, jobs: s.stuck ? [] : [{ do: 'folder', id: COPY }] };
      const jobs = [];
      for (const i of s.items) { if (jobs.length >= a.p_most) break; if (i.held || i.wait) continue;
        if (i.state !== 'made') { jobs.push({ do: 'copy', id: i.id, number: i.number, again: i.begun, monitor_enc: i.monitor_enc, name: i.name }); i.begun = true; i.held = true; }
        else if (i.access !== i.want) { jobs.push({ do: 'share', id: i.id, file: i.file, access: i.access, want: i.want, permission: i.permission, email: i.access === 'none' ? i.email : null }); i.held = true; } }
      return { ...base, jobs };
    },
    class_copies_done: a => {
      w.log.push([a.p_do, a.p_why]);
      if (a.p_do === 'folder') { if (a.p_why) { w.set.stuck = a.p_why; return { allowed: true }; } Object.assign(w.set, { folder: a.p_result.folder, drive: a.p_result.drive }); return { allowed: true }; }
      const i = w.set.items.find(x => x.id === a.p_id); i.held = false;
      if (a.p_why) { i.why = a.p_why; i.wait = true; i.tries++; return { allowed: true }; }
      i.why = null;
      if (a.p_do === 'copy') { if (a.p_result.monitor_enc) { i.monitor_enc = a.p_result.monitor_enc; i.wait = true; } else Object.assign(i, { state: 'made', file: a.p_result.file, url: a.p_result.url }); }
      else Object.assign(i, { access: a.p_result.access, permission: a.p_result.permission || i.permission });
      return { allowed: true };
    },
    class_copies_due: () => ({ allowed: true, copies: w.set ? [COPY] : [], revoke: w.ending || [] }),
    connection_revoked: a => { w.revoked.push([a.p_id, a.p_ok]); return null; },
    ai_names_in_text: a => (a.p_text.toLowerCase().includes('zelda quill') ? ['zelda quill'] : []),
  };
  const rpc = who => async (fn, args) => { assert.ok(fns[fn], `a database function that isn't there: ${fn}`); return { data: structuredClone(fns[fn](args || {}, who) ?? null), error: null }; };
  w.handle = service => classCopies({ env: k => env[k] ?? '', service: { rpc: rpc(null), districts: async () => [ORG] }, asPerson: auth => ({ rpc: rpc(auth === 'Bearer teacher' ? TCH : auth === 'Bearer other' ? 'someone-else' : null) }), now: () => w.at, wait: async () => {},
    fetchFn: async (url, init) => { const u = new URL(url), c = { method: init.method || 'GET', host: u.host, path: decodeURIComponent(u.pathname), q: u.searchParams, auth: init.headers?.Authorization, body: init.body instanceof URLSearchParams ? Object.fromEntries(init.body) : init.body ? JSON.parse(init.body) : null }; w.calls.push(c); return service(c, w); } });
  w.post = (h, route, body, auth = 'Bearer teacher', headers = {}) => h(new Request(`https://p.example.co/functions/v1/class-copies?do=${route}`, { method: 'POST', headers: { ...(auth ? { Authorization: auth } : {}), 'Content-Type': 'application/json', ...headers }, body: JSON.stringify(body) }));
  w.signedIn = async (expires = 3600) => { w.token = { access_enc: await encrypt('at-1', KEY), refresh_enc: await encrypt('rt-1', KEY), expires_at: new Date(w.at + expires * 1000).toISOString() }; };
  w.make = make;
  return w;
}
// Google, as its pages describe it
function google(extra = () => null) {
  const files = new Map(); let n = 0;
  const g = (c, w) => {
    const x = extra(c, w, files); if (x) return x;
    if (c.host === 'oauth2.googleapis.com' && c.path === '/token') return answer(200, { access_token: c.body.refresh_token ? 'at-2' : 'at-1', refresh_token: c.body.refresh_token ? undefined : 'rt-1', expires_in: 3600, scope: 'https://www.googleapis.com/auth/drive.file' });
    if (c.host === 'oauth2.googleapis.com' && c.path === '/revoke') { w.revoked.push(c.body.token); return answer(200, {}); }
    assert.equal(c.host, 'www.googleapis.com');
    if (c.path === '/drive/v3/about') return answer(200, { user: { emailAddress: 'terry@d.example' } });
    if (c.path === '/drive/v3/files' && c.method === 'GET') { const v = c.q.get('q').match(/value='([^']+)'/)[1], f = [...files.values()].find(z => Object.values(z.appProperties || {}).includes(v)); return answer(200, { files: f ? [{ id: f.id, webViewLink: f.url }] : [] }); }
    if (c.method === 'POST' && (c.path === '/drive/v3/files' || c.path.endsWith('/copy'))) { const id = `f${++n}`; files.set(id, { id, url: `https://docs.google.com/document/d/${id}/edit`, ...c.body }); return answer(200, { id, webViewLink: files.get(id).url }); }
    if (c.path === '/drive/v3/files/src1') return answer(200, { id: 'src1', name: 'Story planner', mimeType: 'application/vnd.google-apps.document', capabilities: { canCopy: true } });
    if (/\/permissions$/.test(c.path)) return answer(200, { id: `p-${c.body.emailAddress}` });
    if (/\/permissions\//.test(c.path)) return c.method === 'DELETE' ? answer(204, null) : answer(200, { id: 'p' });
    throw new Error(`not expected: ${c.method} ${c.path}`);
  };
  g.files = files; return g;
}
const body = r => r.json();
const signIn = async (w, h, from = 'web', query = '&picked_file_ids=src1') => {
  const r = await body(await w.post(h, 'start', { assignment: WORK, provider: 'google_files', from })), u = new URL(r.url);
  const back = await h(new Request(`https://p.example.co/functions/v1/class-copies/callback?state=${encodeURIComponent(u.searchParams.get('state'))}&code=c1${query}`));
  return { address: u, to: back.headers.get('location'), status: back.status };
};

test('happy path at Google: sign in, pick, a folder, a copy for each student, each shared with that student alone', async () => {
  const w = world(), g = google(), h = w.handle(g), { address, to } = await signIn(w, h);
  assert.equal(address.origin + address.pathname, 'https://accounts.google.com/o/oauth2/v2/auth');
  assert.deepEqual([address.searchParams.get('scope'), address.searchParams.get('trigger_onepick'), address.searchParams.get('prompt'), address.searchParams.get('code_challenge_method'), address.searchParams.get('redirect_uri')], ['https://www.googleapis.com/auth/drive.file', 'true', 'consent', 'S256', BACK]);
  assert.ok(to.startsWith(`https://app.example/#/learning/grade-work/${WORK}?handle=`), to);
  assert.equal(w.calls[0].body.redirect_uri, BACK); assert.ok(w.calls[0].body.code_verifier.length >= 43);
  assert.equal(w.set, null, 'nothing starts until the person is back');
  const r = await body(await w.post(h, 'finish', { handle: new URLSearchParams(to.split('?')[1]).get('handle') }));
  assert.deepEqual([r.allowed, r.already], [true, false]);
  assert.equal(await decrypt(w.token.access_enc, KEY), 'at-1'); assert.ok(!JSON.stringify(w.token).includes('at-1'), 'kept encrypted');
  const s = await body(await w.post(h, 'go', { assignment: WORK }));
  assert.deepEqual([s.copies.made, s.copies.left], [3, 0]);
  const copies = w.calls.filter(c => c.path.endsWith('/copy')), shares = w.calls.filter(c => c.path.endsWith('/permissions'));
  assert.deepEqual(copies.map(c => c.body.name).sort(), ['Story planner 01', 'Story planner 02', 'Story planner 03']);
  assert.ok(copies.every(c => c.path === '/drive/v3/files/src1/copy' && c.body.writersCanShare === false && c.body.parents[0] === 'f1'));
  assert.deepEqual(shares.map(c => [c.body.type, c.body.role, c.body.emailAddress, c.q.get('sendNotificationEmail')]), [1, 2, 3].map(n => ['user', 'writer', `s${n}@students.d.example`, 'false']));
  assert.ok(!JSON.stringify(w.calls.filter(c => !shares.includes(c))).includes('students.d.example'), 'an address goes only with the share it is for');
  assert.ok(!JSON.stringify(s).match(/at-1|rt-1|g-secret/), 'no token or secret comes back to a browser');
});

test('pressed twice, and two runs at once: one copy each', async () => {
  const w = world(), g = google(), h = w.handle(g); await w.signedIn(); w.make();
  await Promise.all([w.post(h, 'go', { assignment: WORK }), w.post(h, 'go', { assignment: WORK })]); await w.post(h, 'go', { assignment: WORK });
  assert.equal([...g.files.values()].filter(f => f.parents).length, 3);
  const { to, address } = await signIn(w, h, 'web', ''), handle = new URLSearchParams(to.split('?')[1]).get('handle');
  assert.equal(address.searchParams.get('trigger_onepick'), null, 'signing in again asks for no file');
  assert.equal((await body(await w.post(h, 'finish', { handle }))).already, true, 'and goes on with the set that is there');
  assert.equal((await w.post(h, 'finish', { handle })).status, 409, 'a way back works once');
});

test('half done: the function stopped after Google made a copy, and the next run finds it instead of making another', async () => {
  const w = world(); let cut = true;
  const g = google((c, w2, files) => { if (cut && c.path.endsWith('/copy') && c.body.name.endsWith('02')) { files.set('lost', { id: 'lost', url: 'https://docs.google.com/document/d/lost/edit', ...c.body }); throw new Error('cut off'); } return null; });
  const h = w.handle(g); await w.signedIn(); w.make();
  let s = await body(await w.post(h, 'go', { assignment: WORK }));
  assert.deepEqual([s.copies.made, s.copies.left], [2, 1], 'one that fails doesn\'t stop the rest'); assert.equal(w.set.items[1].why, 'no_answer');
  cut = false; w.set.items[1].wait = false;
  s = await body(await w.post(h, 'go', { assignment: WORK }));
  assert.equal(s.copies.left, 0); assert.equal(w.set.items[1].file, 'lost'); assert.equal([...g.files.values()].filter(f => f.parents).length, 3);
});

test('refused: one student\'s address isn\'t known, one share is blocked, and the third goes through', async () => {
  const w = world(), g = google(c => c.path.endsWith('/permissions') && c.body.emailAddress.startsWith('s1') ? answer(400, { error: { errors: [{ reason: 'invalidSharingRequest' }] } }) : c.path.endsWith('/permissions') && c.body.emailAddress.startsWith('s2') ? answer(403, { error: { errors: [{ reason: 'domainPolicy' }] } }) : null);
  const h = w.handle(g); await w.signedIn(); w.make(); await w.post(h, 'go', { assignment: WORK });
  assert.deepEqual(w.set.items.map(i => i.why), ['no_account', 'not_allowed', null]); assert.equal(w.set.items[2].access, 'edit');
});

test('a sign-in that ran out is made new; one that was ended says so, and nothing more is asked', async () => {
  let w = world(), h = w.handle(google()); await w.signedIn(-10); w.make();
  assert.equal((await body(await w.post(h, 'go', { assignment: WORK }))).copies.left, 0);
  assert.equal(w.calls[0].body.refresh_token, 'rt-1'); assert.equal(w.calls[1].auth, 'Bearer at-2'); assert.equal(await decrypt(w.token.refresh_enc, KEY), 'rt-1', 'and the way to make it new is kept');
  // Refused although its time isn't up: once more with a new one
  w = world(); h = w.handle(google(c => c.auth === 'Bearer at-1' ? answer(401, { error: {} }) : null)); await w.signedIn(); w.make();
  assert.equal((await body(await w.post(h, 'go', { assignment: WORK }))).copies.left, 0);
  // Ended at Google
  w = world(); h = w.handle(google(c => c.path === '/token' ? answer(400, { error: 'invalid_grant' }) : null)); await w.signedIn(-10); w.make();
  await w.post(h, 'go', { assignment: WORK });
  assert.equal(w.set.stuck, 'sign_in'); assert.equal(w.calls.length, 1);
  // The district's secret is wrong: that is the architect's to fix, not the teacher's
  w = world(); h = w.handle(google(c => c.path === '/token' ? answer(401, { error: 'invalid_client' }) : null)); await w.signedIn(-10); w.make();
  await w.post(h, 'go', { assignment: WORK }); assert.equal(w.set.stuck, 'setup');
});

test('a wrong, used or made up state gets nothing, and neither does a sign-in with no file', async () => {
  const w = world(), h = w.handle(google());
  for (const q of ['?code=c1', '?code=c1&state=made-up&picked_file_ids=src1', `?code=c1&state=${ORG}.x`]) {
    const r = await h(new Request(`https://p.example.co/functions/v1/class-copies/callback${q}`)); assert.equal(r.status, 302); assert.equal(r.headers.get('location'), 'https://app.example/#/learning/grade-work?result=failed');
  }
  assert.equal(w.calls.length, 0, 'the code was never sent on');
  const { address } = await signIn(w, h), again = await h(new Request(`https://p.example.co/functions/v1/class-copies/callback?code=c1&picked_file_ids=src1&state=${encodeURIComponent(address.searchParams.get('state'))}`));
  assert.match(again.headers.get('location'), /result=failed/, 'a state is good for once');
  assert.match((await signIn(w, h, 'web', '')).to, /result=nofile/); assert.deepEqual(w.revoked, ['rt-1'], 'and that sign-in is ended');
  assert.match((await signIn(w, h, 'web', '&picked_file_ids=../../x')).to, /result=nofile/);
  w.states.set(`${ORG}.c`, { person: TCH, provider: 'canva', verifier_enc: 'x', return_to: 'https://evil.example' });
  assert.equal((await h(new Request(`https://p.example.co/functions/v1/class-copies/callback?code=c&state=${ORG}.c`))).headers.get('location'), 'https://app.example/#/learning/grade-work?result=failed', 'a state of another connection isn\'t taken, nor where it says to go');
});

test('the way back is one exact address, and the browser can\'t name another', async () => {
  const w = world(), h = w.handle(google());
  const r = await body(await w.post(h, 'start', { assignment: WORK, redirect_uri: 'https://evil.example/cb', return_to: 'https://evil.example', from: 'https://evil.example' }));
  assert.equal(new URL(r.url).searchParams.get('redirect_uri'), BACK); assert.ok(!r.url.includes('evil'));
  for (const bad of ['http://p.example.co/functions/v1/class-copies/callback', 'https://p.example.co/functions/v1/canva/callback', 'https://p.example.co/x/class-copies/callback?next=1', '']) {
    const v = world({ env: { CLASS_COPIES_REDIRECT_URI: bad } }), a = await v.post(v.handle(google()), 'start', { assignment: WORK });
    assert.equal(a.status, 422, bad); assert.match((await body(a)).error, /settings are not finished/);
  }
  const phone = await signIn(w, h, 'phone'); assert.match(phone.to, /^k12stack:\/\/copies\?handle=[\w-]+$/, 'the iPhone\'s own sheet takes it back');
});

test('someone else who follows the way back gets nothing, and a personal account is turned away', async () => {
  const w = world(), h = w.handle(google()), { to } = await signIn(w, h), handle = new URLSearchParams(to.split('?')[1]).get('handle');
  assert.equal((await w.post(h, 'finish', { handle }, 'Bearer other')).status, 409); assert.equal(w.token, null);
  const v = world(), k = v.handle(google(c => c.path === '/drive/v3/about' ? answer(200, { user: { emailAddress: 'terry@gmail.com' } }) : null)), b = await signIn(v, k);
  const r = await v.post(k, 'finish', { handle: new URLSearchParams(b.to.split('?')[1]).get('handle') });
  assert.equal(r.status, 403); assert.match((await body(r)).error, /ends in @d.example/); assert.equal(v.token, null); assert.deepEqual(v.revoked, ['rt-1']);
});

test('off means off: nothing leaves when a key isn\'t turned, for another teacher, or with no session', async () => {
  const w = world({ closed: 'Your district has not connected Google.' }), h = w.handle(() => { throw new Error('nothing may be called'); });
  assert.match((await body(await w.post(h, 'start', { assignment: WORK }))).error, /has not connected Google/);
  await w.signedIn(); w.make(); await w.post(h, 'go', { assignment: WORK }); await w.post(h, 'scheduled', {}, null, { 'x-k12-kick': 'kick' });
  const v = world(), k = v.handle(() => { throw new Error('nothing may be called'); }); v.make();
  for (const route of ['start', 'go', 'files', 'choose']) assert.equal((await v.post(k, route, { assignment: WORK, file: 'src1' }, 'Bearer other')).status, 403, route);
  assert.equal((await v.post(k, 'go', { assignment: WORK }, null)).status, 401); assert.equal((await v.post(k, 'go', { assignment: WORK }, 'Bearer teacher', { origin: 'https://evil.example' })).status, 403);
  assert.equal((await v.post(k, 'scheduled', {}, null)).status, 403); assert.equal((await v.post(k, 'go', { assignment: 'x' })).status, 400); assert.equal((await v.post(k, 'nothing', { assignment: WORK })).status, 404);
  assert.equal((await k(new Request('https://p.example.co/functions/v1/class-copies?do=go'))).status, 405);
  assert.equal(w.calls.length + v.calls.length, 0);
});

test('turned in: the copy closes, a later try closes it when Google was away, and taking it back opens it', async () => {
  const w = world(); let away = true; const h = w.handle(google(c => away && c.method === 'PATCH' ? answer(503, {}) : null)); await w.signedIn(); w.make(); await w.post(h, 'go', { assignment: WORK });
  const kick = () => w.post(h, 'scheduled', {}, null, { 'x-k12-kick': 'kick' });
  w.set.items[0].want = 'view'; await kick(); assert.deepEqual([w.set.items[0].access, w.set.items[0].why], ['edit', 'no_answer']);
  away = false; w.set.items[0].wait = false; await kick(); assert.equal(w.set.items[0].access, 'view');
  assert.deepEqual(w.calls.filter(c => c.method === 'PATCH').at(-1).body, { role: 'reader' });
  w.set.items[0].want = 'edit'; await kick(); assert.equal(w.calls.at(-1).body.role, 'writer');
  w.set.items[0].want = 'none'; await kick(); assert.equal(w.calls.at(-1).method, 'DELETE'); assert.equal(w.set.items[0].access, 'none');
});

test('sign-ins to end are ended at Google, and tried again when it doesn\'t answer', async () => {
  const w = world(), h = w.handle((c, x) => c.body.token === 'rt-8' ? answer(503, {}) : (x.revoked.push(c.body.token), answer(400, { error: 'invalid_token' })));
  w.ending = [{ id: 'e1', token_enc: await encrypt('rt-7', KEY) }, { id: 'e2', token_enc: await encrypt('rt-8', KEY) }, { id: 'e3', token_enc: 'not ours' }];
  await w.post(h, 'scheduled', {}, null, { 'x-k12-kick': 'kick' });
  assert.deepEqual(w.revoked, ['rt-7', ['e1', true], ['e2', false], ['e3', false]]);
});

test('a name in the file\'s own name never goes out, and a student\'s name only when the database sends it', async () => {
  let w = world({ sourceName: 'Letter for Zelda Quill' }), h = w.handle(google()); await w.signedIn(); w.make(); await w.post(h, 'go', { assignment: WORK });
  assert.ok(!JSON.stringify(w.calls).includes('Quill')); assert.ok(w.calls.some(c => c.body?.name === 'Class work 01'));
  w = world({ named: true }); h = w.handle(google()); await w.signedIn(); w.make(); await w.post(h, 'go', { assignment: WORK });
  assert.ok(w.calls.some(c => c.body?.name === 'Story planner 02 Student 2'));
});

test('a server with several districts keeps a secret for each', async () => {
  const w = world({ env: { GOOGLE_FILES_CLIENT_SECRET_A0000000: 'its-own' } }), h = w.handle(google()); await signIn(w, h); assert.equal(w.calls[0].body.client_secret, 'its-own');
});

// Microsoft: a copy is made in the background
function microsoft(extra = () => null) {
  const names = new Map(), polls = new Map(); let n = 0;
  return (c, w) => {
    const x = extra(c, w, names); if (x) return x;
    if (c.host === 'login.microsoftonline.com') return answer(200, { access_token: 'at-1', refresh_token: 'rt-2', expires_in: 3600 });
    if (c.host === 'd.sharepoint.com') { assert.equal(c.auth, undefined, 'the monitor is asked with no sign-in'); const id = c.path.split('/').pop(); polls.set(id, (polls.get(id) || 0) + 1); return answer(200, polls.get(id) < 2 ? { status: 'inProgress' } : { status: 'completed', resourceId: id }); }
    assert.equal(c.host, 'graph.microsoft.com');
    if (c.path.endsWith('/root/children')) return c.method === 'GET' ? answer(200, { value: [{ id: '01A', name: 'Lab.docx', file: {} }, { id: '01B', name: 'Photo.png', file: {} }, { id: '01C', name: 'Old', folder: {} }] }) : answer(201, { id: 'fold', webUrl: 'https://d.sharepoint.com/f', parentReference: { driveId: 'drv' } });
    if (c.path.endsWith('/copy')) { const id = `m${++n}`; names.set(c.body.name, id); return answer(202, null, { location: `https://d.sharepoint.com/_api/v2.0/monitor/${id}` }); }
    if (c.path.endsWith('/invite')) return answer(200, { value: [{ id: `perm-${c.body.recipients[0].email}`, roles: c.body.roles }] });
    if (/:\//.test(c.path)) { const id = names.get(c.path.split(':/')[1]); return id ? answer(200, { id, webUrl: `https://d.sharepoint.com/${id}` }) : answer(404, { error: { code: 'itemNotFound' } }); }
    if (c.path === '/v1.0/me/drive/items/01A') return answer(200, { id: '01A', name: 'Lab.docx', file: {} });
    if (/\/items\/m\d+$/.test(c.path)) return answer(200, { id: c.path.split('/').pop(), webUrl: `https://d.sharepoint.com/${c.path.split('/').pop()}` });
    if (/\/permissions\//.test(c.path)) return answer(200, {});
    throw new Error(`not expected: ${c.method} ${c.path}`);
  };
}
test('happy path at Microsoft: the district\'s own tenant, the teacher\'s own files, a copy in the background, an invitation with no mail', async () => {
  const w = world({ provider: 'microsoft_files', sourceName: 'Lab.docx' }), h = w.handle(microsoft());
  const u = new URL((await body(await w.post(h, 'start', { assignment: WORK, provider: 'microsoft_files' }))).url);
  assert.equal(u.pathname, '/district.example/oauth2/v2.0/authorize'); assert.equal(u.searchParams.get('scope'), 'offline_access https://graph.microsoft.com/Files.ReadWrite');
  const back = await h(new Request(`https://p.example.co/functions/v1/class-copies/callback?code=c&state=${encodeURIComponent(u.searchParams.get('state'))}`));
  const f = await body(await w.post(h, 'finish', { handle: new URLSearchParams(back.headers.get('location').split('?')[1]).get('handle') })); assert.equal(f.choose, true);
  assert.deepEqual((await body(await w.post(h, 'files', { assignment: WORK }))).files.map(x => [x.name, x.kind]), [['Lab.docx', 'word']]);
  assert.equal((await body(await w.post(h, 'choose', { assignment: WORK, provider: 'microsoft_files', file: '01A' }))).allowed, true);
  const s = await body(await w.post(h, 'go', { assignment: WORK })); assert.deepEqual([s.copies.made, s.copies.left], [3, 0]);
  assert.deepEqual(w.calls.filter(c => c.path.endsWith('/copy')).map(c => c.body.name), ['Lab 01.docx', 'Lab 02.docx', 'Lab 03.docx']);
  const inv = w.calls.filter(c => c.path.endsWith('/invite')); assert.ok(inv.every(c => c.body.sendInvitation === false && c.body.requireSignIn === true && c.body.recipients.length === 1 && c.body.roles[0] === 'write'));
});

test('Microsoft: a large copy is asked about later, a name that is there already is that copy, and a monitor elsewhere is never asked', async () => {
  let slow = true; let w = world({ provider: 'microsoft_files', students: 1, sourceName: 'Lab.docx' }), h = w.handle(microsoft(c => slow && c.host === 'd.sharepoint.com' ? answer(200, { status: 'inProgress' }) : null));
  await w.signedIn(); w.make(); await w.post(h, 'go', { assignment: WORK });
  assert.ok(w.set.items[0].monitor_enc && !w.set.items[0].monitor_enc.includes('sharepoint')); assert.equal(w.calls.filter(c => c.path.endsWith('/copy')).length, 1);
  slow = false; w.set.items[0].wait = false; await w.post(h, 'go', { assignment: WORK }); assert.equal(w.set.items[0].state, 'made'); assert.equal(w.calls.filter(c => c.path.endsWith('/copy')).length, 1, 'never asked for twice');
  w = world({ provider: 'microsoft_files', students: 1, sourceName: 'Lab.docx' }); h = w.handle(microsoft((c, x, names) => c.host === 'd.sharepoint.com' ? (names.set('Lab 01.docx', 'm77'), answer(200, { status: 'failed', error: { code: 'nameAlreadyExists' } })) : null));
  await w.signedIn(); w.make(); await w.post(h, 'go', { assignment: WORK }); assert.equal(w.set.items[0].file, 'm77');
  w = world({ provider: 'microsoft_files', students: 1, sourceName: 'Lab.docx' }); h = w.handle(microsoft(c => { assert.notEqual(c.host, 'evil.example'); return c.path.endsWith('/copy') ? answer(202, null, { location: 'https://evil.example/m' }) : null; }));
  await w.signedIn(); w.make(); await w.post(h, 'go', { assignment: WORK }); assert.equal(w.set.items[0].why, 'other');
});

test('small things: names, kinds, tenants, monitors and what an answer means', () => {
  assert.equal(copyName('  Lab: part 1/2? ', 3, '.docx'), 'Lab part 1 2 03.docx'); assert.equal(copyName('', 12), 'Class work 12');
  assert.deepEqual([kindOf('a', 'application/vnd.google-apps.presentation'), kindOf('a.XLSX'), kindOf('a.pdf', 'application/pdf'), kindOf('a', 'application/vnd.google-apps.form')], ['slides', 'excel', null, null]);
  for (const t of ['common', 'organizations', 'consumers', '../x', '']) assert.throws(() => signInAddress({ provider: 'microsoft_files', client: { client_id: 'a', tenant_id: t }, redirect: BACK, challenge: 'c', state: 's' }), /setup/, t);
  assert.ok(monitorOk('https://d.sharepoint.com/x') && !monitorOk('https://sharepoint.com.evil.example/x') && !monitorOk('http://d.sharepoint.com/x') && !monitorOk('') && !monitorOk('https://a:b@d.sharepoint.com/'));
  const why = (s, b) => troubleOf('google_files', s, b).why;
  assert.deepEqual([why(403, { error: { errors: [{ reason: 'userRateLimitExceeded' }] } }), why(403, { error: { errors: [{ reason: 'storageQuotaExceeded' }] } }), why(404), why(500), why(403), why(429), why(507)], ['busy', 'full', 'gone', 'no_answer', 'not_allowed', 'busy', 'full']);
});
