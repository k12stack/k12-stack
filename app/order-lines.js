// Orders and requests made of lines (0379): ask, code, receive, send back, change, bill. Loaded when one is opened.
// The server works out every total, account and difference; what is added up here is only to help while typing.
import { esc, money, day, rpc, openDialog, closeDialog, table, pill, status, toast, formDialog, sel, fileDocument } from './ui.js';
import { SOURCES } from './sources.js';
import { todayIso } from './today.js';

// The delivery boxes share the scanned slip's look
if (!document.getElementById('doccss')) document.head.append(Object.assign(document.createElement('link'), { id: 'doccss', rel: 'stylesheet', href: new URL('./doc.css', import.meta.url).href }));
const q = n => String(+n);
const price = n => { const x = +n; return `$${x.toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 4 })}`; };
const today = () => todayIso();
const cents = n => Math.round((+n || 0) * 100) / 100;
const sum = rows => cents(rows.reduce((a, r) => a + cents((+r.qty || 0) * (+r.unit_price || 0)), 0));

/** Loads an order or request with its lines, or says why not and answers null. */
export async function load(id) {
  try { const x = await rpc('order_lines', { p_id: id }); return x; } catch (e) { toast(e.message, 'bad'); return null; }
}

// ---------- the lines, to type ----------
// Every box carries a name a screen reader can say, with its line number.
const opt = (list, v, blank) => `<option value="">${esc(blank)}</option>${list.map(o => `<option value="${esc(o.key)}" ${o.key === v ? 'selected' : ''}>${esc(o.name)}</option>`).join('')}`;
const lineRow = (l, i, R) => { const n = i + 1, sp = l.split?.length ? l.split : null;
  return `<fieldset class="oline" data-l="${i}"><legend>Line ${n}</legend><div class="grid2">
    <label class="full">What it is<input data-f="description" value="${esc(l.description || '')}" required maxlength="300" aria-label="Line ${n}: what it is"></label>
    <label>How many<input data-f="qty" type="number" min="0.01" step="0.01" value="${esc(l.qty ?? '')}" required aria-label="Line ${n}: how many"></label>
    <label>Unit<input data-f="unit" value="${esc(l.unit || 'each')}" maxlength="20" aria-label="Line ${n}: unit"></label>
    <label>Price of one<input data-f="unit_price" type="number" min="0" step="0.0001" value="${esc(l.unit_price ?? '')}" required aria-label="Line ${n}: price of one"></label>
    <label>Deliver to<select data-f="deliver_to" aria-label="Line ${n}: deliver to">${opt(R.$list('location'), l.deliver_to, 'The department')}</select></label>
    ${sp ? sp.map((s, k) => `<label>Account ${k + 1}<select data-s="${k}" aria-label="Line ${n}: account ${k + 1}">${opt(R.$list('account_code'), s.account, 'Choose an account')}</select></label>
      <label>Its share, in dollars<input data-a="${k}" type="number" min="0.01" step="0.01" value="${esc(s.amount ?? '')}" aria-label="Line ${n}: share of account ${k + 1}"></label>`).join('')
      : `<label class="full">Account<select data-f="account" aria-label="Line ${n}: account">${opt(R.$list('account_code'), l.account, 'Accounts Payable chooses it')}</select></label>`}
    <div class="full formactions"><span class="muted" data-total>${money(cents((+l.qty || 0) * (+l.unit_price || 0)), true)}</span>
      <button type="button" class="ghost sm" data-split="${i}" aria-label="Line ${n}: ${sp ? 'charge one account' : 'split between accounts'}">${sp ? 'One account' : 'Split between accounts'}</button>
      ${sp ? `<button type="button" class="ghost sm" data-more="${i}" aria-label="Line ${n}: add an account">Add an account</button>` : ''}
      <button type="button" class="ghost sm" data-drop="${i}" aria-label="Remove line ${n}">Remove</button></div></div></fieldset>`; };
const readRows = box => [...box.querySelectorAll('.oline')].map(f => {
  const v = k => f.querySelector(`[data-f="${k}"]`)?.value ?? null, parts = [...f.querySelectorAll('[data-s]')];
  return { description: v('description'), qty: v('qty'), unit: v('unit'), unit_price: v('unit_price'), deliver_to: v('deliver_to') || null,
    ...(parts.length ? { split: parts.map(s => ({ account: s.value, amount: f.querySelector(`[data-a="${s.dataset.s}"]`).value })) } : { account: v('account') || null }) }; });
function editor(box, start, R) {
  let rows = start.length ? start : [{}];
  const say = () => { const t = box.querySelector('[data-sum]'), now = readRows(box); t.textContent = `Total ${money(sum(now), true)}`;
    box.querySelectorAll('.oline').forEach((f, i) => { f.querySelector('[data-total]').textContent = money(cents((+now[i].qty || 0) * (+now[i].unit_price || 0)), true); }); };
  const draw = focus => {
    box.innerHTML = rows.map((l, i) => lineRow(l, i, R)).join('') + `<div class="formactions"><button type="button" class="ghost" data-add>Add a line</button><b data-sum aria-live="polite"></b></div>`;
    const redo = (change, at) => { rows = readRows(box); change(); draw(at); };
    box.querySelector('[data-add]').onclick = () => redo(() => rows.push({ account: rows.at(-1)?.account, deliver_to: rows.at(-1)?.deliver_to }), rows.length);
    box.querySelectorAll('[data-drop]').forEach(b => { b.onclick = () => redo(() => { rows.splice(+b.dataset.drop, 1); if (!rows.length) rows = [{}]; }, 0); });
    box.querySelectorAll('[data-split]').forEach(b => { b.onclick = () => { const i = +b.dataset.split; redo(() => { const l = rows[i];
      rows[i] = l.split ? { ...l, split: null, account: l.split[0]?.account } : { ...l, split: [{ account: l.account, amount: '' }, { account: '', amount: '' }] }; }, i); }; });
    box.querySelectorAll('[data-more]').forEach(b => { b.onclick = () => { const i = +b.dataset.more; redo(() => rows[i].split.push({ account: '', amount: '' }), i); }; });
    say();
    if (focus != null) box.querySelectorAll('.oline')[Math.min(focus, rows.length - 1)]?.querySelector('input')?.focus();
  };
  box.oninput = say; draw();
  return () => readRows(box);
}
// Keeps the dialog open when the server says no, so nothing typed is lost.
const send = async (fn, params, ok, after) => {
  try { const x = await rpc(fn, params); closeDialog(); toast(ok(x), 'ok'); await after(x); } catch (e) { toast(e.message, 'bad'); } };

/** A new request with lines, (again) one that was sent back, or one that starts as a copy of another. */
export async function requestLines(R, after, again = null) {
  const from = again; if (again?.copy) again = null;
  const units = again ? [] : await sel('org_units', 'id,name,kind', x => x.eq('kind', 'department').order('name'));
  openDialog(again ? `${again.id}: fix and send again` : from ? `Copy of ${from.id}` : 'New request with lines', `${again?.why ? `<p class="muted">Returned because: ${esc(again.why)}</p>` : ''}
    <p class="muted">The total, and what each account pays, come from the lines. One request is paid from one fund.</p>
    <form id="olform"><div class="grid2"><label class="full">What is it for<input name="t" required value="${esc(from?.title || '')}" placeholder="Science lab restock"></label>
      ${again ? '' : `<label>Department<select name="d">${units.map(u => `<option value="${esc(u.id)}" ${u.id === from?.department ? 'selected' : ''}>${esc(u.name)}</option>`).join('')}</select></label>
      <label>Vendor<select name="v">${R.$list('vendor').map(v => `<option value="${esc(v.key)}" ${v.key === from?.vendor_key ? 'selected' : ''}>${esc(v.name)}</option>`).join('')}</select></label>`}</div>
      <div id="ollines"></div><div class="formactions"><button type="button" class="ghost" id="dlgcancel">Cancel</button><button class="primary">Send</button></div></form>`, d => {
    const read = editor(d.querySelector('#ollines'), from?.lines ? from.lines.map(l => ({ description: l.name, qty: q(l.qty), unit: l.unit, unit_price: q(l.unit_price), deliver_to: l.deliver_key,
      ...(l.accounts.length > 1 ? { split: l.accounts.map(a => ({ account: a.key, amount: a.amount })) } : { account: l.accounts[0]?.key }) })) : [], R);
    d.querySelector('#dlgcancel').onclick = closeDialog;
    d.querySelector('#olform').onsubmit = e => { e.preventDefault(); const f = e.target;
      const said = x => `${x.id}: ${x.status}${x.note ? '. ' + x.note : ''}`;
      if (again) send('resubmit_requisition_lines', { p_req: again.id, p_title: f.t.value, p_lines: read() }, said, after);
      else send('submit_requisition_lines', { p_title: f.t.value, p_department: f.d.value, p_vendor_key: f.v.value, p_lines: read() }, said, after); };
  });
}

/** Accounts Payable gives each line its account. */
export async function codeLines(id, R, after) {
  const x = await load(id); if (!x) return;
  openDialog(`${id}: choose the accounts`, `<p class="muted">The contract, procurement and budget checks run on the accounts you choose. You cannot code your own request.</p><form id="olform">
    ${x.lines.map(l => `<label>${l.line_no}. ${esc(l.name)}, ${money(l.amount, true)}<select data-line="${l.line}" ${l.accounts.length > 1 ? '' : 'required'}>${opt(R.$list('account_code'), l.accounts.length > 1 ? '' : l.accounts[0]?.key, l.accounts.length > 1 ? 'Keep its split' : 'Choose an account')}</select></label>`).join('')}
    <div class="formactions"><button type="button" class="ghost" id="dlgcancel">Cancel</button><button class="primary">Save the accounts</button></div></form>`, d => {
    d.querySelector('#dlgcancel').onclick = closeDialog;
    d.querySelector('#olform').onsubmit = e => { e.preventDefault();
      send('code_requisition_lines', { p_req: id, p_lines: [...d.querySelectorAll('[data-line]')].filter(s => s.value).map(s => ({ line: +s.dataset.line, account: s.value })) }, r => `${id}: ${r.status}`, after); };
  });
}

// ---------- an order, to read ----------
export const linesTable = x => table(x.lines, [{ h: 'Line', v: l => l.line_no }, { h: 'What', html: l => `<b>${esc(l.name)}</b>${l.deliver_to ? `<div class="muted small">To ${esc(l.deliver_to)}</div>` : ''}` },
  { h: 'Ordered', num: true, v: l => `${q(l.qty)} ${l.unit}` }, { h: 'Each', num: true, v: l => price(l.unit_price) }, { h: 'Amount', num: true, v: l => money(l.amount, true) },
  ...(x.kind === 'order' ? [{ h: 'Received', num: true, html: l => q(l.received) + (+l.returned ? `<div class="muted small">${q(l.returned)} sent back</div>` : '') }, { h: 'To come', num: true, v: l => x.status === 'Issued' ? q(l.to_come) : '' }, { h: 'Billed', num: true, v: l => q(l.billed) }] : []),
  { h: 'Account', html: l => l.accounts.map(a => `${esc(a.key)}${l.accounts.length > 1 ? ` ${money(a.amount, true)}` : ''}`).join('<br>') || 'Not chosen yet' }], { search: false });
const cameIn = d => (d.lines || []).map(l => `${q(l.qty)} ${l.name}`).join(', ');

/** The lines, what came and who counted it, the bills, and what this person may do next. */
export async function showLines(id, after) {
  const x = await load(id); if (!x) return;
  const can = x.can || {}, b = (k, t, main) => can[k] ? `<button type="button" class="${main ? 'primary' : 'ghost'}" data-do="${k}">${t}</button>` : '';
  openDialog(`${id}: ${x.title || x.vendor}`, `<p class="pad">${status(x.status)} ${esc(x.vendor)} · <b>${money(x.amount, true)}</b></p>${linesTable(x)}
    ${x.accounts.length > 1 || x.kind === 'order' ? `<h3 class="dh">What each account pays</h3>${table(x.accounts, [{ h: 'Account', html: a => `<b>${esc(a.key)}</b> <span class="muted small">${esc(a.name)}</span>` }, { h: 'Its share', num: true, v: a => money(a.amount, true) },
      ...(x.kind === 'order' ? [{ h: 'Still set aside', num: true, v: a => money(a.open || 0, true) }] : [])], { search: false, download: false })}` : ''}
    ${x.kind === 'order' ? `<h3 class="dh">Deliveries and returns</h3>${table(x.deliveries, [{ h: 'When', v: d => day(d.on) }, { h: '', html: d => d.kind === 'return' ? pill('Sent back', 'warn') : pill('Came in', 'ok') }, { h: 'What', html: d => esc(cameIn(d)) + (d.flag ? `<div>${pill('More than ordered', 'warn')} <span class="small">${esc(d.flag)}</span></div>` : '') },
        { h: 'By', k: 'by' }, { h: 'Note', html: d => esc(d.note || '') + (+d.credit ? `<div class="small">Credit to ask for: ${money(d.credit, true)}</div>` : '') }], { search: false, download: false, empty: 'Nothing has come in yet.' })}
      <h3 class="dh">Invoices</h3>${table(x.invoices, [{ h: 'Id', k: 'id' }, { h: 'Number', k: 'invoice_no' }, { h: 'Amount', num: true, v: i => money(i.amount, true) }, { h: 'Status', html: i => status(i.status) }, { h: 'Why', html: i => `<span class="small">${esc(i.note || '')}</span>` }], { search: false, download: false, empty: 'Nothing has been billed yet.' })}
      ${x.stop && x.status === 'Issued' ? `<p class="muted">${esc(x.stop)}</p>` : ''}` : ''}
    <div class="formactions"><button type="button" class="ghost" id="dlgcancel">Close</button>${b('close', 'Nothing more will be billed')}${b('change', 'Change lines')}${b('return', 'Send something back')}${b('bill', 'Enter an invoice')}${b('receive', 'Receive', true)}</div>`, d => {
    d.querySelector('#dlgcancel').onclick = closeDialog;
    const go = { receive: receiveLines, return: returnLines, change: changeLines, bill: billLines, close: closeRest };
    d.querySelectorAll('[data-do]').forEach(k => { k.onclick = () => go[k.dataset.do](id, after); });
  });
}

// A count beside each line. name says what the count is, for a screen reader.
function counts(title, note, rows, name, button, extra, onSend) {
  openDialog(title, `<p class="muted">${note}</p><form id="olform" class="deliv">${rows.map(l => `<label class="cnt"><span><b>${esc(l.name)}</b><small>${esc(l.say)}</small></span>
      <input type="number" min="0" ${l.max == null ? '' : `max="${q(l.max)}"`} step="0.01" inputmode="decimal" data-line="${l.line}" value="${l.value ?? ''}" aria-label="${esc(`How many ${l.name} ${name}`)}"></label>`).join('')}
    ${extra}<div class="formactions"><button type="button" class="ghost" id="dlgcancel">Cancel</button><button class="primary">${esc(button)}</button></div></form>`, d => {
    d.querySelector('#dlgcancel').onclick = closeDialog;
    d.querySelectorAll('[data-fill]').forEach(b => { b.onclick = () => d.querySelectorAll('[data-line]').forEach((i, n) => { i.value = q(rows[n].max); }); });
    d.querySelector('#olform').onsubmit = e => { e.preventDefault(); onSend(e.target, [...d.querySelectorAll('[data-line]')].filter(i => +i.value > 0).map(i => ({ line: +i.dataset.line, qty: i.value }))); };
  });
}
export async function receiveLines(id, after) {
  const x = await load(id); if (!x) return;
  if (x.stop) return toast(x.stop, 'bad');
  counts(`Receive ${id}`, 'Count what is in the box. Leave a line empty if none of it came: the order stays open for the rest.',
    x.lines.filter(l => +l.to_come > 0).map(l => ({ ...l, max: x.extra_ok ? null : l.to_come, say: `${q(l.to_come)} ${l.unit} to come of ${q(l.qty)}${l.deliver_to ? `. Goes to ${l.deliver_to}` : ''}.` })), 'came in', 'Receive',
    `${x.extra_ok ? '' : '<p><button type="button" class="ghost sm" data-fill>Everything came</button></p>'}<label>Anything short, damaged or wrong?<input name="note"></label><label>Photo of the packing slip<input name="slip" type="file" accept="image/*,application/pdf"></label>`, async (f, lines) => {
      try {
        const slip = f.slip.files?.[0];
        if (slip) await fileDocument(slip, { title: `Packing slip, ${id}`, kind: 'packing_slip', links: [{ kind: 'purchase_order', id }] });
        await send('record_delivery', { p_po: id, p_lines: lines, p_note: f.note.value || null }, r => `${r.say} ${r.next}`, after);
      } catch (e) { toast(e.message, 'bad'); } });
}
export async function returnLines(id, after) {
  const x = await load(id); if (!x) return;
  counts(`Send back from ${id}`, 'The order opens again for a replacement. If none is coming, Purchasing takes it off the order.',
    x.lines.filter(l => +l.received > 0).map(l => ({ ...l, max: l.received, say: `${q(l.received)} ${l.unit} came in.` })), 'go back', 'Send it back', '<label>Why it goes back<input name="note" required></label>',
    (f, lines) => send('record_return', { p_po: id, p_lines: lines, p_reason: f.note.value }, r => `${r.say} ${r.next}`, after));
}
export async function changeLines(id, after) {
  const x = await load(id); if (!x) return;
  openDialog(`${id}: change order`, `<p class="muted">${esc(SOURCES.tec440411.cite)}: ${esc(SOURCES.tec440411.text)} What each account sets aside moves with its lines.</p><form id="olform">
    ${x.lines.map(l => `<fieldset class="oline"><legend>${l.line_no}. ${esc(l.name)}</legend><div class="grid2"><label>How many<input type="number" min="${q(Math.max(+l.received, +l.billed))}" step="0.01" data-qty="${l.line}" value="${q(l.qty)}" required aria-label="${esc(l.name)}: how many"></label>
      <label>Price of one<input type="number" min="0" step="0.0001" data-price="${l.line}" value="${q(l.unit_price)}" required aria-label="${esc(l.name)}: price of one"></label></div></fieldset>`).join('')}
    <div class="grid2"><label class="full">Why it changes<input name="w" required></label><label>Date agreed<input name="d" type="date" value="${today()}" required></label></div>
    <div class="formactions"><button type="button" class="ghost" id="dlgcancel">Cancel</button><button class="primary">Approve the change</button></div></form>`, d => {
    d.querySelector('#dlgcancel').onclick = closeDialog;
    d.querySelector('#olform').onsubmit = e => { e.preventDefault();
      send('change_po_lines', { p_po: id, p_reason: e.target.w.value, p_on: e.target.d.value, p_lines: x.lines.map(l => ({ line: l.line, qty: d.querySelector(`[data-qty="${l.line}"]`).value, unit_price: d.querySelector(`[data-price="${l.line}"]`).value })) },
        r => `${r.id}: the order moved by ${money(r.difference, true)} to ${money(r.amount, true)}`, after); };
  });
}
export function closeRest(id, after) {
  formDialog(`${id}: nothing more will be billed`, [{ name: 'w', label: 'Why', required: true, full: true }], 'Close the order',
    d => send('close_po_rest', { p_po: id, p_reason: d.w }, r => `${id} is closed. ${money(r.let_go, true)} went back to its accounts.`, after), 'What is still set aside for this order goes back to its accounts.');
}

/** Enter an invoice line by line. pre carries what was already typed on the invoice form. */
export async function billLines(id, after, pre = {}) {
  const x = await load(id); if (!x) return;
  const left = l => Math.max(+l.received - +l.billed, 0);
  openDialog(`Invoice for ${id}`, `<p class="muted">Enter how many the vendor billed on each line, and the price on the invoice. What came in and isn't billed yet is filled in to start with. The match runs when you save.</p><form id="olform">
    <div class="grid2"><label>Invoice number<input name="n" required value="${esc(pre.no || '')}"></label><label>Invoice date<input name="dt" type="date" required value="${esc(pre.date || today())}"></label></div>
    ${x.lines.map(l => `<fieldset class="oline"><legend>${l.line_no}. ${esc(l.name)}</legend><p class="muted small">${q(l.received)} came in, ${q(l.billed)} billed before, ${q(l.qty)} ordered at ${price(l.unit_price)}.</p><div class="grid2">
      <label>Billed now<input type="number" min="0" step="0.01" data-qty="${l.line}" value="${q(left(l))}" aria-label="${esc(l.name)}: how many were billed"></label>
      <label>Price of one<input type="number" min="0" step="0.0001" data-price="${l.line}" value="${q(l.unit_price)}" aria-label="${esc(l.name)}: price on the invoice"></label></div></fieldset>`).join('')}
    <label>Sales tax billed<input name="tax" type="number" min="0" step="0.01" value="${esc(pre.tax || 0)}"></label>
    <p><b data-sum aria-live="polite"></b></p><div class="formactions"><button type="button" class="ghost" id="dlgcancel">Cancel</button><button class="primary">Enter and match</button></div></form>`, d => {
    const read = () => x.lines.map(l => ({ line: l.line, qty: d.querySelector(`[data-qty="${l.line}"]`).value || '0', unit_price: d.querySelector(`[data-price="${l.line}"]`).value || '0' }));
    const say = () => { const t = cents(sum(read()) + (+d.querySelector('[name=tax]').value || 0));
      d.querySelector('[data-sum]').textContent = `The lines and tax come to ${money(t, true)}${pre.amount && cents(pre.amount) !== t ? `. You typed ${money(pre.amount, true)}.` : ''}`; };
    d.querySelector('#olform').oninput = say; say();
    d.querySelector('#dlgcancel').onclick = closeDialog;
    d.querySelector('#olform').onsubmit = e => { e.preventDefault(); const f = e.target;
      send('enter_invoice_lines', { p_vendor_key: x.vendor_key, p_invoice_no: f.n.value, p_invoice_date: f.dt.value, p_tax: +f.tax.value || 0, p_po: id, p_lines: read().filter(l => +l.qty > 0) }, r => `${r.id}: ${r.status}${r.note ? '. ' + r.note : ''}`, after); };
  });
}

/** For the approver: other recent orders to the same vendor, when together they pass a limit this one is under. '' when there are none. */
export async function closeOrders(id) {
  const n = await rpc('purchase_split_note', { p_req: id }).catch(() => null);
  if (!n?.show) return '';
  return `<h3 class="dh">Other orders to this vendor in the last ${esc(String(n.days))} days</h3><p>${esc(n.say)}</p>${table(n.orders, [{ h: 'Order', k: 'id' }, { h: 'What', k: 'title' }, { h: 'Department', k: 'department' }, { h: 'Date', v: o => day(o.on) }, { h: 'Amount', num: true, v: o => money(o.amount, true) }, { h: 'Status', html: o => status(o.status) }],
    { search: false, download: false })}<p class="muted small">For your information. It does not stop the request.</p>`;
}
