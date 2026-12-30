// The payroll law screens (app/payroll-law.js): what each shows and what each button sends, on answers recorded from the demo.
import test, { after } from 'node:test';
import assert from 'node:assert/strict';
import { PAYROLL_LAW } from './payroll-law-fixtures.js';
import { OFFICE } from './office-fixtures.js';

// ---------- a stand-in page: innerHTML is kept as text, and a button is found by its attribute ----------
const attrs = s => Object.fromEntries([...s.matchAll(/([\w-]+)(?:="([^"]*)")?/g)].map(m => [m[1], (m[2] ?? '').replace(/&quot;/g, '"')]));
function box() {
  const kept = new Map();
  const el = { _h: '', isConnected: true, options: [], textContent: '', value: '', style: {}, className: '', open: false, classList: { add() {}, remove() {}, toggle() {} }, labels: [], cells: [], tHead: null, tBodies: [], set innerHTML(v) { this._h = v; kept.clear(); }, get innerHTML() { return this._h; }, addEventListener() {}, setAttribute() {}, removeAttribute() {}, append() {}, prepend() {}, focus() {}, showModal() { this.open = true; }, close() { this.open = false; }, insertAdjacentHTML(_, h) { this._h += h; },
    querySelectorAll(s) {
      const id = s.match(/^#([\w-]+)$/), tag = s.match(/^(\w+)$/), at = s.match(/\[([\w-]+)(?:="?([^"\]]*)"?)?\](:checked)?$/), out = [];
      for (const m of this._h.matchAll(/<(\w+)([^>]*)>/g)) { const a = attrs(m[2].slice(m[2].indexOf(' ')));
        if (tag ? m[1] === tag[1] : id ? a.id === id[1] : at ? at[1] in a && (at[2] == null || a[at[1]] === at[2]) : false) { const data = Object.fromEntries(Object.entries(a).filter(([k]) => k.startsWith('data-')).map(([k, v]) => [k.slice(5), v]));
          if (!kept.has(m.index)) kept.set(m.index, Object.assign(box(), { dataset: data, name: a.name, checked: true, on: {}, addEventListener(k, f) { this.on[k] = f; } })); out.push(kept.get(m.index)); } }
      return out; },
    querySelector(s) { return this.querySelectorAll(s)[0] || null; } };
  return el;
}
const page = box(), dlg = box(), toastEl = box(); let sent = {};
const form = { on: {}, addEventListener(k, f) { this.on[k] = f; }, querySelector: () => ({ addEventListener() {}, setAttribute() {}, removeAttribute() {}, classList: { add() {}, remove() {} } }), querySelectorAll: () => [] };
const inner = dlg.querySelector.bind(dlg); dlg.querySelector = s => s === '#dlgform' ? form : s === '#dlgform button.primary' ? null : s === '.dlgbody' || s === '.x' || s === '#dlgcancel' ? box() : inner(s);
globalThis.document = { addEventListener() {}, getElementById: () => null, createElement: () => box(), head: { append() {}, appendChild() {} }, body: box(), activeElement: null, querySelectorAll: s => page.querySelectorAll(s),
  querySelector: s => s === '#main' ? page : s === '#toast' ? toastEl : s === '#dlg' ? dlg : s === 'dialog[open]' ? null : page.querySelector(s) };
globalThis.location = { hash: '#/business_office/payroll' };
globalThis.sessionStorage = { getItem: () => null, setItem() {}, removeItem() {} };
globalThis.FormData = class { entries() { return Object.entries(sent); } };
let answers = { ...PAYROLL_LAW, payroll_owed: OFFICE.payroll_owed }; const calls = [];
globalThis.fetch = async (url, o) => { const fn = String(url).split('/').pop().split('?')[0]; calls.push([fn, o?.body ? JSON.parse(o.body) : {}]); return new Response(JSON.stringify(answers[fn] ?? {}), { status: 200, headers: { 'content-type': 'application/json' } }); };
delete globalThis.BroadcastChannel;
globalThis.window = { K12_CONFIG: { supabaseUrl: 'http://pay.test', supabaseKey: 'k' }, fetch: globalThis.fetch, addEventListener() {}, removeEventListener() {}, location: { href: 'http://pay.test/' } };
globalThis.confirm = () => true;
const ui = await import('../ui.js'), law = await import('../payroll-law.js'), review = await import('../payroll-review.js');
after(() => ui.sb.auth.stopAutoRefresh());
const text = h => h.replace(/<[^>]+>/g, ' ').replace(/&#39;/g, "'").replace(/&amp;/g, '&').replace(/\s+/g, ' '), settle = () => new Promise(r => setTimeout(r, 20));
const press = async (root, s) => { const b = root.querySelector(s); assert.ok(b, `no ${s}`); b.on.click({ preventDefault() {} }); await settle(); };
const submit = async f => { sent = f; form.on.submit({ preventDefault() {}, target: {} }); await settle(); };
const last = fn => calls.filter(c => c[0] === fn).at(-1)?.[1];

test('a W-4 on file reads as the form does, and a paper one sends only what was written', async () => {
  await law.w4Dialog('p-1', 'Demo Teacher');
  assert.match(text(dlg.innerHTML), /Head of household .*Extra each check \(4c\) \$25\.00.*Typed in from a paper form/);
  await press(dlg, '[data-w4="paper"]');
  await submit({ form_year: '2027', filing_status: 'single', step2_checkbox: 'false', step3_amount: '', step4c_extra: '', exempt: 'false', signed_on: '2026-12-20', effective: '2027-01-15' });
  assert.deepEqual(last('file_w4'), { p_person: 'p-1', p_form: { form_year: '2027', filing_status: 'single', step2_checkbox: 'false', exempt: 'false', signed_on: '2026-12-20', effective: '2027-01-15' }, p_signed_name: null, p_how: 'paper' });
});
test('with no W-4 the screen says how tax is withheld, and a district where it is off has no button', async () => {
  answers.person_w4 = { allowed: true, stop: 'W-4s are not taken here yet.', mine: false, current: null, coming: null, earlier: [], now: {} };
  await law.w4Dialog('p-1', 'Demo Teacher');
  assert.match(text(dlg.innerHTML), /W-4s are not taken here yet\..*withheld as Single with no other entries/); assert.ok(!/data-w4=/.test(dlg.innerHTML));
  answers.person_w4 = PAYROLL_LAW.person_w4;
});
test('orders: what is on file, a percent sent as a share, and End asks why', async () => {
  await law.ordersDialog('p-1', 'Maya Ellison');
  assert.match(text(dlg.innerHTML), /Child support DEMO-0117 To Texas Child Support.*\$210\.00 child support, \$40\.00 medical support \$250\.00/);
  await press(dlg, '[data-kind="student_loan"]'); await submit({ payee: 'A made-up guarantor', percent: '15', amount: '', starts: '2027-01-15' });
  assert.deepEqual(last('save_withholding_order'), { p: { payee: 'A made-up guarantor', percent: 0.15, amount: '', starts: '2027-01-15', person: 'p-1', kind: 'student_loan' } });
  await press(dlg, '[data-end]'); await submit({ why: 'The court ended it' });
  assert.equal(last('end_withholding_order').p_reason, 'The court ended it');
});
test('codes: starter answers are a draft, and Medicare has its own answer', async () => {
  page.innerHTML = law.codeCards(PAYROLL_LAW.payroll_codes); law.bindCodes(page, PAYROLL_LAW.payroll_codes);
  assert.match(text(page.innerHTML), /Draft Not checked by counsel or a CPA.*403B 403\(b\), before tax.*Lowers it No change No change.*Lowers Social Security and Medicare/);
  await press(page, '[data-flags]'); page.querySelectorAll('[data-flags]').at(-1).on.click(); await settle();
  await submit({ federal: 'true', medicare: 'false', trs: 'false', orders: 'no', w2_box: 'E' });
  assert.deepEqual(last('set_code_flags').p, { federal: 'true', medicare: 'false', trs: 'false', orders: 'no', w2_box: 'E', type: 'deduction', code: 'DENTAL' });
});
test('the old register: no sign button while a line differs, one for the chief when none does, and real pay only after', async () => {
  await law.compareScreen();
  assert.match(text(page.innerHTML), /People who differ 2/); assert.ok(!page.querySelector('#sign') && !page.querySelector('#real'));
  const same = { ...PAYROLL_LAW.register_compare, rows: [], total: 0, differ: 0, lines_differ: 0, chief: true, real: true, why_not: 'Real pay stays off until it is signed.' };
  answers.register_compare = same; await law.compareScreen(); assert.ok(page.querySelector('#sign') && !page.querySelector('#real'));
  await press(page, '#sign'); await submit({ ok: 'yes' }); assert.deepEqual(last('sign_payroll_cutover'), { p_run: 'PR-102' });
  answers.register_compare = { ...same, why_not: null, signed: { run: 'PR-102', at: '2026-12-29', by: 'Riley Chen' }, cautions: ['W-4s are still off here.'] };
  await law.compareScreen(); assert.match(text(page.innerHTML), /W-4s are still off here/); assert.ok(!page.querySelector('#sign'));
  await press(page, '#real'); await submit({ ok: 'yes' }); assert.deepEqual(last('set_payroll_release'), { p_on: true });
  answers.register_compare = PAYROLL_LAW.register_compare;
});
test('no internal code or builder word is on these screens', async () => {
  await law.compareScreen(); const { readFileSync } = await import('node:fs');
  for (const f of ['payroll-law.js', 'payroll-review.js', 'pages/money-payroll.js', 'pages/money-files.js']) assert.ok(!/P-0\d|decision \d{4}|cut-over|recorded, not deducted/i.test(readFileSync(new URL('../' + f, import.meta.url), 'utf8')), f);
});
test('W-2 figures: my own years, and Payroll giving copies with who was left out', async () => {
  const mine = box(); await law.myW2(mine); assert.match(text(mine.innerHTML), /My W-2.*2026.*View or print/);
  const host = box(); await law.w2Copies(host, 2026); assert.match(text(host.innerHTML), /14 people have their 2026 figures.*still goes to them on paper/);
  await press(host, '#give'); assert.match(text(dlg.innerHTML), /1 given, 0 corrected.*1 left out.*Eli Hart.*No legal name/);
  answers.my_w2s = { allowed: true, years: [] }; const none = box(); await law.myW2(none); assert.equal(none.innerHTML, '');
});
test('what payroll owes: due day, who to name, and a bill to Accounts Payable', async () => {
  page.innerHTML = await review.owedCard(); const t = text(page.innerHTML);
  assert.match(t, /Texas Child Support Disbursement Unit.*Dec 24.*What to send with it/); assert.match(t, /Waiting due/); assert.match(t, /Take it back/);
  const see = page.querySelectorAll.bind(page); page.querySelectorAll = q => q === '[data-ow]:checked' ? see(q).slice(-1) : see(q); review.bindOwed(page);
  await press(page, '[data-owsend]'); assert.deepEqual(last('send_owed_to_payables'), { p_runs: ['PR-102'], p_payee: 'Texas Child Support Disbursement Unit (demo)', p_vendor_key: null });
  await press(page, '[data-owlist]'); assert.match(text(dlg.innerHTML), /DEMO-0117 Maya Ellison/);
});
