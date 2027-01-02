// The Release screens and the public records page draw from recorded answers without a browser (0371, 0372): what they say, what they offer to
// whom, and that nothing undefined reaches the page. app/tests/smoke.mjs drives them in a real one.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { belongsTo, loadWords, plainError, within } from '../steady.js';
import { RELEASE as R } from './public-information-release-fixtures.js';

const src = f => readFileSync(new URL(f, import.meta.url), 'utf8').replace(/^import .*$/gm, ''), esc = s => String(s ?? '').replace(/&/g, '&amp;').replace(/</g, '&lt;');
let n = 0;
const load = (f, names) => import('data:text/javascript,' + encodeURIComponent(`/* ${++n} */\nconst { ${names} } = globalThis.__ui;\n` + src(f)));
const table = (rows, cols, { empty = '' } = {}) => rows.length ? `<table>${rows.map(r => `<tr>${cols.map(c => `<td>${c.html ? c.html(r) : esc(c.v ? c.v(r) : r[c.k])}</td>`).join('')}</tr>`).join('')}</table>` : esc(empty);
const clean = h => { assert.doesNotMatch(h, /undefined|\[object|NaN/); return h.replace(/<[^>]+>/g, ' ').replace(/\s+/g, ' '); };

async function staff(hash, answers) {
  const el = { innerHTML: '' };
  globalThis.location = { hash }; globalThis.document = { querySelector: () => null, querySelectorAll: () => [] };
  globalThis.__ui = { main: () => el, esc, day: d => d ? String(d).slice(0, 10) : '', when: d => String(d ?? ''), num: x => x == null ? '' : String(x), rpc: async fn => { if (!(fn in answers)) throw new Error(fn); return structuredClone(answers[fn]); },
    act: async () => {}, head: (t, s, r = '') => `<h1>${esc(t)}</h1><p>${s || ''}</p>${r}`, card: (t, b, r = '') => `<h2>${esc(t)}</h2>${b}${r}`, kpis: k => k.map(x => `${esc(x.label)} ${x.value} ${x.sub || ''}`).join(' '), table, pill: t => `<span>${esc(t)}</span>`, bind: () => {}, formDialog: () => {}, toast: () => {}, noAccess: (t, w) => { el.innerHTML = `<h1>${esc(t)}</h1><p>${w}</p>`; }, belongsTo, plainError, problem: e => esc(loadWords(e)) };
  await (await load('../pages/public-information-release.js', 'main, esc, day, when, num, rpc, act, head, card, kpis, table, pill, bind, formDialog, toast, noAccess, belongsTo, problem, plainError')).default.Release();
  return { html: el.innerHTML, text: clean(el.innerHTML) };
}
const release = change => { const o = structuredClone(R.pir_release); change?.(o, o.sets[0]); 
  // the recorded ledger is the one for every request, which carries no log; asked for one request, the server always sends its log (0371, pir_ledger)
  const ledger = { ...R.pir_ledger, rows: R.pir_ledger.rows.map(w => ({ ...w, log: [{ at: '2026-12-18T10:05:00Z', kind: 'Link opened', detail: null, by: 'The requestor' }] })) };
  return { ...R, pir_release: o, pir_ledger: ledger }; };

test('the list and the ledger', async () => {
  const list = await staff('#/public_information/release', R);
  assert.match(list.text, /Waiting for approval 1/); assert.match(list.text, /You can approve it/); assert.match(list.text, /UNVERIFIED — LEGAL REVIEW REQUIRED/); assert.doesNotMatch(list.html, /addreason/, 'only counsel adds a reason');
  assert.match((await staff('#/public_information/release', { ...R, pir_release_overview: { ...R.pir_release_overview, can_counsel: true } })).html, /id="addreason"/);
  assert.match((await staff('#/public_information/release?f=ledger', R)).text, /1 part on page 1: Education record/);
  assert.match((await staff('#/public_information/release', {})).text, /This screen belongs to the Public Information Office\. Contact the Public Information Office if you need access\./);
});
test('a set offers each person only their step', async () => {
  const at = '#/public_information/release?r=x', draft = await staff(at, release());
  assert.match(draft.html, /id="submit" disabled/); assert.match(draft.html, /data-how=/); assert.doesNotMatch(draft.html, /id="(approve|send|pull)"/);
  const wait = await staff(at, release((o, s) => { s.status = 'Waiting for approval'; s.may_approve = true; s.gaps = []; s.files[0].treatment = 'As it is'; o.can_manage = false; }));
  assert.match(wait.html, /id="approve" disabled/, 'not before each file was opened'); assert.match(wait.text, /Open what goes out for each file before you approve/); assert.doesNotMatch(wait.html, /data-how=|data-off=/);
  const seen = await staff(at, release((o, s) => { s.status = 'Waiting for approval'; s.may_approve = true; s.gaps = []; Object.assign(s.files[0], { treatment: 'As it is', opened_by_me: true }); }));
  assert.match(seen.html, /id="approve">/);
  const sent = await staff(at, release((o, s) => { Object.assign(s, { status: 'Approved', approved_by: 'Renata Vasquez', gaps: [], deliveries: [{ id: 'd', to: 'a@b.example', state: 'Open', opens: 2, downloads: 1, expires_at: '2027-01-02', sent_at: '2026-12-23' }] });
    o.can_release = o.can_deliver = true; Object.assign(s.files[0], { treatment: 'Pictures', copy: 'ready', marks: [{ id: 'm', page: 2, state: 'Marked', reason: 'baseline:R-TX-PIA-005' }, { id: 'n', page: 1, state: 'Set aside', reason: null }] }); }));
  assert.match(sent.html, /id="send">Send a new link/); assert.match(sent.html, /id="pull"/); assert.match(sent.html, /data-end="d"/); assert.match(sent.text, /Everything opened, sent and downloaded \(1\)/); assert.match(sent.text, /1 part on page 2: Education record/); assert.match(sent.text, /2 times, 1 download/);
});

async function visitor(args, answers) {
  const made = {}, el = () => ({ addEventListener(k, f) { this[k] = f; }, focus() {}, querySelector: () => ({}) });
  let html = ''; globalThis.document = { querySelectorAll: () => [] };
  globalThis.__ui = { sb: { rpc: async (fn, p) => { (made[fn] ||= []).push(p); return fn in answers ? { data: answers[fn], error: null } : { data: null, error: { message: 'secret detail' } }; } }, $: s => (made[s] ||= el()), esc, day: d => String(d).slice(0, 10), when: String, toast: () => {}, within, problem: e => esc(loadWords(e)) };
  await (await load('../portal-records.js', 'sb, $, esc, day, when, toast, within, problem')).recordsPortal({ d: { slug: 'demo', district: 'Demo ISD' }, shell: (d, h) => { html = h; }, ...args });
  return { html, text: clean(html), made };
}
test('the public page asks for no account and no reason, and closes plainly', async () => {
  const v = await visitor({}, { public_request_page: R.public_request_page });
  assert.match(v.text, /don't have to say why/); assert.match(v.text, /Other ways to ask/); assert.deepEqual(v.made.public_request_page, [{ p_district: 'demo' }]);
  for (const [, tag] of v.html.matchAll(/(<(?:input|select|textarea)[^>]*>)/g)) assert.ok(v.html.slice(0, v.html.indexOf(tag)).lastIndexOf('<label') > v.html.slice(0, v.html.indexOf(tag)).lastIndexOf('</label>'), `${tag} has no name`);
  assert.match((await visitor({}, { public_request_page: { open: false } })).text, /This page isn't open/);
  const down = await visitor({}, {}); assert.match(down.text, /We're having trouble loading this right now\. Your access hasn't changed\./, 'a failure is not a closed page'); assert.doesNotMatch(down.text, /secret detail|isn't open/);
  const lost = await visitor({ action: 'delivery', token: 't' }, {}); assert.match(lost.text, /having trouble loading/); assert.doesNotMatch(lost.text, /can't be opened|secret detail/, 'nor a dead link');
});
test('a link to records shows no file before its code, and a dead one says why', async () => {
  const v = await visitor({ action: 'delivery', token: 't' }, { public_records_open: { allowed: true, state: 'prove', district: 'Demo ISD', email_hint: 'n•••@families.example' } });
  assert.match(v.text, /n•••@families\.example/); assert.doesNotMatch(v.html, /data-get/); assert.deepEqual(v.made.public_records_open, [{ p_token: 't' }]);
  assert.match((await visitor({ action: 'delivery', token: 't' }, { public_records_open: { allowed: false, state: 'expired', reason: 'This link has expired. Ask the district for a new one.' } })).text, /has expired/);
});
