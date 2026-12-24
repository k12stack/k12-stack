// The dialogs for orders made of lines draw from recorded answers without a browser (0379): what they say, what they offer
// to whom, that every box has a name, and that nothing undefined reaches the page. app/tests/smoke.mjs drives them in a real one.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { ORDER_LINES as A } from './order-lines-fixtures.js';

const esc = s => String(s ?? '').replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/"/g, '&quot;');
const table = (rows, cols, { empty = '' } = {}) => rows.length ? `<table>${rows.map(r => `<tr>${cols.map(c => `<td>${c.html ? c.html(r) : esc(c.v ? c.v(r) : r[c.k])}</td>`).join('')}</tr>`).join('')}</table>` : `<p>${esc(empty)}</p>`;
const el = () => new Proxy({ textContent: '', innerHTML: '', value: '', querySelector: () => el(), querySelectorAll: () => [] }, { set: (o, k, v) => { o[k] = v; return true; } });
let html = '', n = 0;
globalThis.document = { getElementById: () => ({}), querySelector: () => null };
globalThis.__ui = { esc, table, day: d => String(d ?? '').slice(0, 10), money: (x, c) => `$${Number(x || 0).toFixed(c ? 2 : 0)}`, pill: t => `[${esc(t)}]`, status: s => esc(s), toast() {}, closeDialog() {}, fileDocument() {},
  formDialog: (t, f) => { html = esc(t) + f.map(x => x.label).join(' '); }, sel: async () => [{ id: 'maintenance', name: 'Maintenance' }], openDialog: (t, b, ready) => { html = `<h2>${esc(t)}</h2>${b}`; const boxes = {};
    ready?.({ querySelector: s => boxes[s] ??= el(), querySelectorAll: () => [] }); for (const b2 of Object.values(boxes)) html += b2.innerHTML; },
  rpc: async (fn, p) => { const k = [`${fn}#${p.p_id}`, `${fn}~${p.p_req}`, fn].find(x => x in A); if (!k) throw new Error('no answer'); return structuredClone(globalThis.__with?.(A[k], fn) ?? A[k]); }, SOURCES: { tec440411: { cite: 'Tex. Educ. Code § 44.0411', text: 'Change orders.' } } };
const src = readFileSync(new URL('../order-lines.js', import.meta.url), 'utf8').replace(/^import .*$/gm, '');
const L = await import('data:text/javascript,' + encodeURIComponent(`/* ${++n} */\nconst { esc, money, day, rpc, openDialog, closeDialog, table, pill, status, toast, formDialog, sel, fileDocument, SOURCES } = globalThis.__ui;\nconst todayIso = () => new Date().toLocaleDateString('en-CA');\n` + src));
const R = { $list: k => ({ vendor: [{ key: 'V-1', name: 'Vendor' }], location: [{ key: 'FHS', name: 'Founders High' }], account_code: [{ key: 'SUP', name: 'Supplies' }, { key: 'CUST', name: 'Custodial' }] })[k] };
const page = async (f, ...a) => { html = ''; await f(...a); assert.doesNotMatch(html, /undefined|\[object|NaN|null/); return html.replace(/<[^>]+>/g, ' ').replace(/\s+/g, ' '); };
const named = () => { for (const m of html.matchAll(/<(input|select)\b[^>]*>/g)) assert.ok(/aria-label="[^"]+"/.test(m[0]) || new RegExp(`<label[^>]*>[^<]*(<[^>]+>[^<]*)?$`).test(html.slice(0, m.index).split('</label>').at(-1)), `no name on ${m[0]}`); };

test('an order shows its lines, who counted them, its accounts and its bills', async () => {
  const t = await page(L.showLines, 'PO-9001');
  assert.match(t, /Circulating pump/); assert.match(t, /Sent back/); assert.match(t, /Two pumps came with cracked housings/); assert.match(t, /What each account pays/); assert.match(t, /billed at \$425\.00 each and the order says \$385\.00/);
  for (const k of ['receive', 'return', 'change', 'bill']) assert.match(html, new RegExp(`data-do="${k}"`));
  globalThis.__with = (x, fn) => fn === 'order_lines' ? { ...x, can: {} } : x;
  await page(L.showLines, 'PO-9001'); assert.doesNotMatch(html, /data-do=/, 'someone who may do nothing is offered nothing');
  globalThis.__with = null;
});
test('counting, sending back, changing and billing each ask by line, with a name on every box', async () => {
  assert.match(await page(L.receiveLines, 'PO-9001'), /2 each to come of 4/); assert.match(html, /max="2"/); named();
  globalThis.__with = x => ({ ...x, extra_ok: true });
  await page(L.receiveLines, 'PO-9001'); assert.doesNotMatch(html, /max=/, 'where extras are marked, the whole count goes in'); globalThis.__with = null;
  assert.match(await page(L.returnLines, 'PO-9001'), /12 pail came in/); named();
  assert.match(await page(L.changeLines, 'PO-9001'), /§ 44\.0411/); named();
  assert.match(await page(L.billLines, 'PO-9001', null, { no: 'X-1', amount: 5 }), /12 came in, 12 billed before, 20 ordered at \$62\.50/); named();
});
test('a request is typed by line, sent again as it was, and coded by line', async () => {
  const t = await page(L.requestLines, R, null); assert.match(t, /Accounts Payable chooses it/); named();
  await page(L.requestLines, R, null, { ...A['order_lines#PO-9001'], why: 'Too many' }); assert.match(html, /value="Circulating pump, 1\/6 hp"/); assert.match(html, /share of account 2/, 'a split line keeps its split'); named();
  assert.match(await page(L.codeLines, 'REQ-9003', R), /Shop vacuum/); named();
});
test('the approver sees close orders only when they pass a limit together, and nobody is accused', async () => {
  const some = await L.closeOrders('REQ-9002'); assert.match(some, /past the manager approval limit of \$25,000\.00/); assert.match(some, /It does not stop the request/); assert.doesNotMatch(some, /avoid|violat|evad/i);
  assert.equal(await L.closeOrders('REQ-1'), '');
});
