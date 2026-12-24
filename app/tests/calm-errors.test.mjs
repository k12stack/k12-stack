// What a person reads when something goes wrong (Dec 24): a server that failed is never told as a role that may not look, a refusal
// names the office to ask, a protected record never opens without its notice, a form says what went wrong inside its own window and is
// sent once, and everyday screens use everyday words.
import test, { after } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';

const DOWN = [503, { code: 'PGRST000', message: 'upstream connect error' }], BROKE = [500, { code: 'XX000', message: 'boom in relation "people"' }],
  NO = [403, { code: '42501', message: 'permission denied for function x' }], OK = body => [200, body];
const CALM = "We're having trouble loading this right now. Your access hasn't changed. Try again in a moment.";

// ---------- a stand-in page, and a server that answers what a test says ----------
let answers = {}; const asked = [];
const page = { innerHTML: '', querySelector: () => null, querySelectorAll: () => [], insertAdjacentHTML(_, h) { this.innerHTML = h + this.innerHTML; } };
const toastEl = { style: {}, textContent: '', className: '' };
const listens = () => { const on = {}; return { on, addEventListener: (k, f) => { on[k] = f; }, setAttribute(k, v) { this[k] = v; }, removeAttribute(k) { delete this[k]; } }; };
let win;
function newWindow() {
  const said = [], send = listens(), buttons = { before: p => said.push(p) }, form = { ...listens(), querySelector: () => send }, cancel = listens(), x = listens();
  const body = { querySelectorAll: () => [buttons], prepend: p => said.unshift(p) };
  return win = { ...listens(), open: false, said, send, form, innerHTML: '', showModal() { this.open = true; }, close() { this.open = false; },
    querySelector: s => ({ '.x': x, '#dlgcancel': cancel, '#dlgform': form, '#dlgform button.primary': send, '.dlgbody': body })[s] || null,
    querySelectorAll: s => s === '.dlgsays' ? said.map(p => ({ remove: () => said.splice(said.indexOf(p), 1) })) : [] };
}
newWindow();
const stop = { hidden: true, innerHTML: '', querySelector: () => stop.again, again: listens() };
globalThis.document = { addEventListener() {}, getElementById: () => null, createElement: () => ({ setAttribute(k, v) { this[k] = v; } }), head: { append() {}, appendChild() {} }, querySelectorAll: () => [],
  querySelector: s => s === '#main' ? page : s === '#toast' ? toastEl : s === '#dlg' ? win : s === 'dialog[open]' ? (win.open ? win : null) : s === '#noticestop' ? stop : null };
globalThis.location = { hash: '#/transportation/riders' };
globalThis.sessionStorage = { getItem: () => null, setItem() {}, removeItem() {} };
globalThis.FormData = class { entries() { return [['t', 'words']]; } };
globalThis.fetch = async url => { const fn = String(url).split('/').pop().split('?')[0]; asked.push(fn); const [status, body] = answers[fn] ?? DOWN;
  return new Response(JSON.stringify(body), { status, headers: { 'content-type': 'application/json' } }); };
delete globalThis.BroadcastChannel;
globalThis.window = { K12_CONFIG: { supabaseUrl: 'http://calm.test', supabaseKey: 'k' }, fetch: globalThis.fetch, addEventListener() {}, removeEventListener() {}, location: { href: 'http://calm.test/' } };
const realSetTimeout = globalThis.setTimeout; globalThis.setTimeout = (f, ms, ...a) => realSetTimeout(f, ms > 500 && ms < 6000 ? 1 : ms, ...a);   // the waits between tries
const ui = await import('../ui.js'), parts = await import('../parts.js'), steady = await import('../steady.js'), ntk = await import('../need-to-know.js'), scan = await import('../doc-scan.js').catch(() => null);
after(() => { ui.sb.auth.stopAutoRefresh(); globalThis.setTimeout = realSetTimeout; });
const drawing = async f => { const n = ui.begin(); try { return await f(); } finally { ui.drawn(n); } };
const quiet = p => p.catch(e => e);

// ---------- two messages, never mixed up ----------
test('a 503 gives the calm message with another try, and a refusal names the office, with none', async () => {
  answers = { tr_overview: DOWN, tr_riders: NO, tr_map: BROKE };
  await drawing(async () => { await quiet(ui.rpc('tr_overview')); ui.noAccess('Overview', ui.belongsTo('Transportation')); });
  assert.ok(page.innerHTML.includes(CALM.replace(/'/g, '&#39;'))); assert.match(page.innerHTML, /data-retry/); assert.doesNotMatch(page.innerHTML, /belongs to|don.t have access|your role/);
  await drawing(async () => { await quiet(ui.rpc('tr_map')); ui.noAccess('Map', ui.belongsTo('Transportation')); });
  assert.match(page.innerHTML, /having trouble loading/); assert.doesNotMatch(page.innerHTML, /boom|relation/, 'nor the database\'s own words');
  await drawing(async () => { await quiet(ui.rpc('tr_riders')); ui.noAccess('Riders', ui.belongsTo('Transportation')); });
  assert.match(page.innerHTML, /This screen belongs to the Transportation office\. Contact Transportation if you need access\./); assert.doesNotMatch(page.innerHTML, /data-retry|having trouble/);
});
test('an error shown in place of a screen follows the same rule', async () => {
  answers = { a: DOWN, b: NO, c: [401, { code: 'PGRST301', message: 'JWT expired' }], d: [400, { code: 'P0001', message: 'Choose a day.' }] };
  const e = {}; for (const k of Object.keys(answers)) e[k] = await quiet(ui.rpc(k));
  assert.match(ui.problem(e.a), /having trouble loading[\s\S]*data-retry/);
  assert.match(ui.problem(e.b), /belongs to the Transportation office/); assert.doesNotMatch(ui.problem(e.b), /data-retry/);
  assert.match(ui.problem(e.c), /Your sign-in has ended/); assert.doesNotMatch(ui.problem(e.c), /belongs to/, 'a sign-in that ran out is not the wrong role');
  assert.match(ui.problem(e.d), /Choose a day\./, 'a stack\'s own words stay');
  assert.match(ui.problem(new TypeError("Cannot read properties of undefined (reading 'x')")), /having trouble loading/);
});
test('a button says how its own request ended, whatever the screen missed before', async () => {
  answers = { slow: DOWN, no: NO };
  await drawing(() => quiet(ui.rpc('slow')));
  await quiet(ui.rpc('no')); assert.equal(ui.whyNot('Ask Transportation.'), 'Ask Transportation.', 'a real refusal stays one, even after a slow screen');
  await drawing(() => quiet(ui.rpc('no')));
  await quiet(ui.rpc('slow')); assert.equal(ui.whyNot('Ask Transportation.'), CALM, 'and a failure stays a failure, even on a screen that refused something');
});
test('the office is said once, and a name that already says Office is not doubled', () => {
  assert.equal(steady.belongsTo('Public Information Office'), 'This screen belongs to the Public Information Office. Contact the Public Information Office if you need access.');
  assert.equal(steady.CALM, CALM);
});
test('the sign-in and file services never speak for themselves', () => {
  const auth = Object.assign(new Error('AuthRetryableFetchError: {}'), { name: 'AuthApiError', status: 500 }), file = Object.assign(new Error('new row violates row-level security policy'), { name: 'StorageApiError', statusCode: '400' });
  for (const e of [auth, file]) assert.doesNotMatch(steady.plainError(e), /Auth|row-level|violates|\{\}/);
});

// ---------- part of a screen ----------
test('a part that did not load says so with its own Try again; a refused one is left out', async () => {
  const redo = listens(), box = { hidden: true, innerHTML: '', querySelector: () => redo }; let again = 0;
  parts.partFailed(box, steady.trouble({ message: 'x' }, 503), () => again++, 'My time');
  assert.match(box.innerHTML, /My time[\s\S]*having trouble loading[\s\S]*data-redo/); assert.equal(box.hidden, false); redo.on.click(); assert.equal(again, 1);
  parts.partFailed(box, steady.trouble({ code: '42501', message: 'x' }, 403), () => {}); assert.equal(box.innerHTML, '');
  answers = { gone: DOWN, no: NO, yes: OK([1]) };
  assert.equal((await parts.part(ui.rpc('gone'))).e.kind, 'busy'); { const no = await parts.part(ui.rpc("no"), []); assert.deepEqual(no.v, []); assert.equal(no.denied.kind, "denied"); assert.equal(no.e, undefined); } assert.deepEqual((await parts.part(ui.rpc('yes'))).v, [1]);
  await assert.rejects(parts.unlessRefused(ui.rpc('gone'), [])); assert.deepEqual(await parts.unlessRefused(ui.rpc('no'), []), []);
});
test('a link to a made-up system reads as a sample and goes nowhere; a real one opens', () => {
  assert.match(parts.outLink('https://library.demo-district.example/', 'Library'), /Library[\s\S]*Sample link, for demo only/); assert.doesNotMatch(parts.outLink('https://library.demo-district.example/', 'Library'), /href/);
  assert.match(parts.outLink('https://tea.texas.gov/', '<TEA>'), /<a href="https:\/\/tea\.texas\.gov\/"[^>]*rel="noopener noreferrer">&lt;TEA&gt;/);
});

// ---------- the notice before a protected record ----------
test('a protected record never opens when its notice can\'t be read', async () => {
  const person = true, first = () => ntk.noticeFirst('transportation', 'Riders', () => {}, person);
  for (const a of [DOWN, BROKE, [404, { code: 'PGRST202', message: 'no function' }], OK(null), OK({}), OK({ needs_ack: 'no' })]) {
    answers = { record_notice: a }; page.innerHTML = ''; stop.innerHTML = '';
    assert.equal(await first(), true, `stopped: ${JSON.stringify(a)}`); assert.match(stop.innerHTML, /data-redo/, 'with another try');
  }
  answers = { record_notice: NO }; assert.equal(await first(), true, 'nor when it is refused');
  answers = { record_notice: OK({ needs_ack: true, title: 'Before you open a student education record', text: 'Read this.', logged: 'Your acknowledgement is logged.', hours: 12 }) };
  assert.equal(await first(), true); assert.match(page.innerHTML, /Before you open a student education record[\s\S]*noticeok/);
  answers = { record_notice: OK({ needs_ack: false }) }; assert.equal(await first(), false, 'already acknowledged: it opens');
  asked.length = 0; assert.equal(await ntk.noticeFirst('transportation', 'Fleet', () => {}, person), false); assert.ok(!asked.includes('record_notice'), 'a screen with no protected record asks for none');
});
test('a menu that could not be checked hides nothing, and one that was refused still does', async () => {
  const ask = () => ntk.menuFor({ stack: 'technology', menu: ['Overview', 'Network'], own: { Network: 'technology.network.view' }, staff: false });
  answers = { my_capabilities: DOWN }; assert.deepEqual((await ask()).menu, ['Overview', 'Network']);
  answers = { my_capabilities: OK([]) }; assert.deepEqual((await ask()).menu, ['Overview']);
  answers = { my_capabilities: NO }; assert.deepEqual((await ask()).menu, ['Overview']);
});

// ---------- a form in a window ----------
const press = () => win.form.on.submit({ preventDefault() {}, target: win.form });
test('a save that fails says so inside the window, and the window stays', async () => {
  newWindow(); answers = { save_it: DOWN };
  ui.formDialog('New one', [{ name: 't', label: 'Title' }], 'Save', () => ui.act('save_it', {}, 'Saved'));
  press(); assert.equal(win.send['aria-busy'], 'true', 'it says it is working'); await new Promise(r => realSetTimeout(r, 60));
  assert.equal(win.open, true); assert.equal(win.said.length, 1); assert.match(win.said[0].textContent, /took too long to answer/); assert.equal(win.said[0].role, 'alert'); assert.match(win.said[0].className, /dlgsays/);
  assert.equal(win.send['aria-busy'], undefined);
  answers = { save_it: OK({ allowed: false, reason: 'You can\'t approve your own request.' }) };
  press(); assert.equal(win.said.length, 0, 'the last message goes when it is sent again'); await new Promise(r => realSetTimeout(r, 60));
  assert.equal(win.said[0].textContent, 'You can\'t approve your own request.');
  answers = { save_it: OK({ allowed: true }) }; press(); await new Promise(r => realSetTimeout(r, 60)); assert.equal(win.open, false); assert.equal(toastEl.textContent, 'Saved');
});
test('a form is sent once, however often it is pressed, whether or not its code hands back the request', async () => {
  for (const send of [() => ui.act('save_it', {}, 'Saved'), () => { ui.act('save_it', {}, 'Saved'); }]) {
    newWindow(); answers = { save_it: OK({ allowed: true }) }; asked.length = 0;
    ui.formDialog('New one', [], 'Save', send); press(); press(); press(); await new Promise(r => realSetTimeout(r, 60));
    assert.equal(asked.filter(f => f === 'save_it').length, 1);
  }
});
test('a form that sends two things stays busy until both are done', async () => {
  newWindow(); answers = { one: OK({}), two: OK({}) }; asked.length = 0; let go; const wait = new Promise(r => { go = r; });
  ui.formDialog('New one', [], 'Save', async () => { await ui.working(win.send, ui.rpc('one')); await wait; await ui.rpc('two'); }); press(); await new Promise(r => realSetTimeout(r, 40));
  assert.equal(win.send['aria-busy'], 'true'); press(); go(); await new Promise(r => realSetTimeout(r, 40)); assert.equal(win.send['aria-busy'], undefined); assert.deepEqual(asked, ['one', 'two']);
});
test('a mistake in the page\'s own code is not shown as code', async () => {
  newWindow(); ui.formDialog('New one', [], 'Save', async () => { null.x(); }); press(); await new Promise(r => realSetTimeout(r, 20));
  assert.equal(win.said[0].textContent, "That didn't save. Try again in a moment.");
  newWindow(); ui.formDialog('New one', [], 'Save', () => { throw new Error('Choose a file.'); }); press(); assert.equal(win.said[0].textContent, 'Choose a file.');
});

// ---------- the words themselves ----------
const root = new URL('../', import.meta.url), read = f => readFileSync(new URL(f, root), 'utf8');
const files = (d = '') => readdirSync(new URL(d, root), { withFileTypes: true }).flatMap(e => e.isDirectory() ? (['vendor', 'tests', 'samples', 'tools'].includes(e.name) ? [] : files(d + e.name + '/')) : e.name.endsWith('.js') ? [d + e.name] : []);
const code = f => read(f).split('\n').map(l => /^\s*(\/\/|\*|\/\*)/.test(l) ? '' : l.replace(/\s\/\/ .*$/, ''));
// Who sets the district up reads the role's own name: Core's screens, setting up and stepping in as one, and the role's own name on the page
const ARCHITECTS = ['architect.js', 'api-settings.js', 'core-copies.js', 'district.js', 'start.js', 'app.js', 'pages/core.js', 'spanish-words.js', 'spanish-staff.js'];
const ARCHITECT_LINES = { 'pages/connections.js': ['Two keys open each one: the System Architect turns it on here'], 'pages/access.js': ["architect ? ' Only the System Architect changes these.'"], 'pages/campus.js': ['Only the System Architect connects outside systems.'],
  'me/me.js': ['System Architect, or try the demo below'] };   // Core › Connections, Core › Access, Core › Integrations; app/me is changed with the front door
test('everyday screens say "your district admin" or name the office, never "System Architect"', () => {
  const bad = files().filter(f => !ARCHITECTS.includes(f)).flatMap(f => code(f).map((l, i) => /System Architect/.test(l) && !(ARCHITECT_LINES[f] || []).some(w => l.includes(w)) ? `${f}:${i + 1}` : '').filter(Boolean));
  assert.deepEqual(bad, []);
});
test('no everyday screen talks about its own machinery', () => {
  const ADMIN = /^(pages\/core|core-|api-settings|architect|setup|start|district|import-page|sources|lti-launch|oauth|app|me\/|spanish|titles|pages\/connections|front)/, bad = [];
  for (const f of files()) if (!ADMIN.test(f)) code(f).forEach((l, i) => { if (/audit log|[Tt]he server (checks|refuses)|Checked on the server|every stack uses|another stack|this stack\b|hash-chained|Everything here is synthetic|Fork anything|supabase\/seed/.test(l)) bad.push(`${f}:${i + 1}`); });
  assert.deepEqual(bad, []);
});
test('no provider\'s or server\'s raw error is thrown or shown', () => {
  const bad = files().filter(f => !/^(app|me\/.*)\.js$|^me\//.test(f)).flatMap(f => code(f).map((l, i) => /new Error\((r\.|up\.)?error\.message\)|toast\((r\.)?error\.message|esc\((r\.)?error\.message\)/.test(l) ? `${f}:${i + 1}` : '').filter(Boolean));
  assert.deepEqual(bad, []);
});
test('reading a file is given time while it moves, and stops when it does not', async () => {
  const src = read('doc-scan.js'); assert.match(src, /"Couldn't read that file automatically\. Try again or attach it manually\."/); assert.match(src, /quiet: 45/); assert.match(src, /data-byhand/); assert.match(src, /read\(file, true\)/);
  if (!scan) return;
  await assert.rejects(scan.whileMoving(() => new Promise(() => {}), 0.02, 10), { message: scan.UNREAD });
  assert.equal(await scan.whileMoving(async heard => { for (let i = 0; i < 8; i++) { await new Promise(r => realSetTimeout(r, 50)); heard(); } return 'read'; }, 0.2, 10), 'read', 'a long one that keeps going is let finish');
});
