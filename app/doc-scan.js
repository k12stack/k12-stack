// "Scan a document" (0310, 0311): pick, photograph or scan any paper; K12 Stack says what it looks like and why, and asks
// what to do with it. Opened from the button at the top of every screen and from the App (/me); loaded only then.
//
// The words are read on this device (doc-read.js) and go to the district's own server only to be recognized. The person
// confirms the kind and every field. The file itself is stored only when they choose an action. Every action is a server
// function that checks who is signed in and what they may do; a refusal shows the server's reason.
import { zone } from './today.js';
import { $, esc, money, rpc, sel, sb, toast, openDialog, closeDialog, formDialog, pill, plainError, within, trouble, loadWords } from './ui.js';
import { ACCEPT, TYPES, readDocument, asItIs } from './doc-read.js';

if (!document.getElementById('doccss')) document.head.append(Object.assign(document.createElement('link'), { id: 'doccss', rel: 'stylesheet', href: new URL('./doc.css', import.meta.url).href }));

// Made-up papers for the demo district (scripts/build-doc-samples.py).
const SAMPLES = [['sample-invoice.pdf', 'An invoice (PDF)'], ['sample-receipt.png', 'A receipt (photo)'], ['sample-packing-slip.xlsx', 'A packing slip (Excel)'],
  ['sample-quote.pdf', 'A quote (PDF)'], ['sample-contract.pdf', 'A contract (PDF)'], ['sample-contract-draft.docx', 'A contract that is not ready (Word)']];
// The orders two of them name are the demo district's own. A visitor's copy of the district has the same orders under new
// numbers, so the paper is read with the number this copy gave the order: the visible one with the same total.
const ORDERS = { 'PO-2304': 41000, 'PO-2305': 474 };
async function ownOrder(doc) {
  const [po] = doc.text.match(/\bPO-\d+\b/) || []; if (!ORDERS[po]) return doc;
  const { data } = await within(sb.from('purchase_orders').select('id').eq('amount', ORDERS[po]).order('id').limit(5), 10, '').catch(() => ({}));
  return data?.length && !data.some(o => o.id === po) ? { ...doc, text: doc.text.replaceAll(po, data[0].id) } : doc;
}
const today = () => new Date().toLocaleDateString('en-CA', { timeZone: zone.tz });
let demo = false;

/** Keep the file in the district's own bucket, where the server says. Returns what the server functions take. */
async function store(doc) {
  const path = await rpc('document_upload_path', { p_sha256: doc.sha256, p_ext: doc.ext });
  if (!path) throw new Error('Only district staff can file documents. Sign in with your staff account.');
  const { error } = await sb.storage.from('district-documents').upload(path, doc.file, { contentType: TYPES[doc.ext], upsert: false });
  if (error && !/exists|Duplicate/i.test(error.message)) throw trouble(error);
  return { sha256: doc.sha256, ext: doc.ext };
}
/** Run a step once: the button waits, a refusal shows its reason and the form stays as it was. */
async function step(fn) {
  const b = $('#dlg .primary'); if (b) { b.disabled = true; b.setAttribute('aria-busy', 'true'); }
  try { return await fn(); } catch (e) { toast(plainError(e), 'bad'); return null; } finally { if (b) { b.disabled = false; b.removeAttribute('aria-busy'); } }
}
const done = (r, link = null) => r && openDialog('Done', `<div class="docdone"><p class="docsay">${esc(r.say || 'Sent.')}</p>${r.next ? `<p>${esc(r.next)}</p>` : ''}
    <div class="formactions">${link ? `<a class="btn ghost" href="${location.pathname.startsWith('/me') ? '/' : ''}${esc(link[0])}" data-close>${esc(link[1])}</a>` : ''}<button type="button" class="primary" id="another">Scan another</button></div></div>`, d => {
  d.querySelector('#another').addEventListener('click', () => scanDocument({ demo }));
  d.querySelector('[data-close]')?.addEventListener('click', closeDialog);
});
const pick = (list, val = 'key', label = 'name') => list.map(x => ({ value: x[val], label: x[label] }));

/** Open the scanner. With a file, start reading it at once. */
export function scanDocument({ file = null, demo: d = false } = {}) {
  demo = d;
  openDialog('Scan a document', `<div class="docpick">
      <p>An invoice, receipt, packing slip, quote, contract or certificate. K12 Stack says what it looks like and asks what you want to do with it. Nothing is sent until you say so.</p>
      <label class="docdrop" tabindex="0"><input type="file" id="docfile" accept="${esc(ACCEPT)}"><b>Choose a file or take a photo</b><span class="muted">PDF, photo, Word, Excel or PowerPoint. 10 MB at most.</span></label>
      ${demo ? `<h3 class="dh">Or try a made-up one</h3><div class="docsamples">${SAMPLES.map(([f, n]) => `<button type="button" class="ghost sm" data-sample="${f}">${esc(n)}</button>`).join('')}</div>` : ''}
      <p class="muted small">The words are read on this device. Tax ids and account numbers are covered before anything is checked.</p></div>
    <p class="docwait" role="status" aria-live="polite" hidden></p><div class="docfail" role="alert" hidden></div>`, dlg => {
    const drop = dlg.querySelector('.docdrop'), input = dlg.querySelector('#docfile');
    input.addEventListener('change', () => input.files?.[0] && read(input.files[0]));
    drop.addEventListener('keydown', e => { if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); input.click(); } });
    drop.addEventListener('dragover', e => { e.preventDefault(); drop.classList.add('over'); });
    drop.addEventListener('dragleave', () => drop.classList.remove('over'));
    drop.addEventListener('drop', e => { e.preventDefault(); drop.classList.remove('over'); if (e.dataTransfer.files?.[0]) read(e.dataTransfer.files[0]); });
    dlg.querySelectorAll('[data-sample]').forEach(b => b.addEventListener('click', async () => {
      read(async () => { const r = await fetch('/app/samples/' + b.dataset.sample); if (!r.ok) throw Object.assign(new Error('That sample is not here right now. Try another one.'), { kind: 'refused' }); return new File([await r.blob()], b.dataset.sample); }); }));
  });
  if (file) read(file);
}

export const LIMIT = { file: 30, quiet: 45, words: 150, answer: 45 };
export const UNREAD = "Couldn't read that file automatically. Try again or attach it manually.";
/** Waits while work goes on: ends when nothing new has been said for `quiet` seconds, so a long scan that moves from page to
    page is let finish and one that has stopped is not. ask(heard) starts the work and calls heard at each step. */
export function whileMoving(ask, quiet, most) {
  let t, end;
  const stuck = new Promise((_, no) => { end = () => no(Object.assign(new Error(UNREAD), { kind: 'busy' })); });
  const heard = () => { clearTimeout(t); t = setTimeout(end, quiet * 1000); };
  heard();
  return within(Promise.race([ask(heard), stuck]), most, UNREAD).finally(() => clearTimeout(t));
}
/** Read a file and say what it is. Every part has a limit (LIMIT, in seconds), so this always ends: with the answer, or with
    what went wrong and what to do next in the same window: try again, attach the file and say what it is by hand, or
    choose another. source: the file, or a function that gets it. byHand: the words are not read. */
async function read(source, byHand = false) {
  const dlg = $('#dlg'), box = dlg?.querySelector('.docpick'), wait = dlg?.querySelector('.docwait'), fail = dlg?.querySelector('.docfail');
  const here = () => !wait || (dlg.open && wait.isConnected);   // closed, or something else is open there now: this read is over
  const say = t => { if (wait && here()) { wait.hidden = false; wait.innerHTML = `<progress aria-hidden="true"></progress> ${esc(t)}…`; } };
  if (box) box.hidden = true;
  if (fail) fail.hidden = true;
  say('Opening the file');
  let file = null;
  try {
    file = typeof source === 'function' ? await within(source(), LIMIT.file, 'The file took too long to open.') : source;
    let doc = byHand ? await within(asItIs(file), LIMIT.file, 'The file took too long to open.')
      : await whileMoving(heard => readDocument(file, t => { heard(); say(t); }), LIMIT.quiet, LIMIT.words);
    if (demo && SAMPLES.some(([f]) => f === file.name)) doc = await ownOrder(doc);
    if (!here()) return;
    say(byHand ? 'Getting the choices' : 'Working out what it is');
    const r = await within(rpc('recognize_document', { p_text: doc.text, p_name: doc.name, p_sha256: doc.sha256, p_kind: null }), LIMIT.answer, UNREAD);
    if (here()) show(doc, r, byHand);
  } catch (e) {
    if (!here()) return;
    if (wait) wait.hidden = true;
    // A file K12 Stack doesn't take, or a person who may not send one in: those words say what to do. Anything else is the plain line
    const final = ['refused', 'denied'].includes(e.kind), words = final ? e.message : byHand ? loadWords(e) : UNREAD;
    if (!fail) { toast(words, 'bad'); return; }
    fail.innerHTML = `<p class="notice">${esc(words)}${final ? '' : ' Nothing was sent or saved.'}</p><div class="formactions"><button type="button" class="ghost" data-other>Choose another file</button>${
      final ? '' : `${file && !byHand ? '<button type="button" class="ghost" data-byhand>Attach it manually</button>' : ''}<button type="button" class="primary" data-again-read>Try again</button>`}</div>`;
    fail.hidden = false;
    fail.querySelector('[data-other]').addEventListener('click', () => { fail.hidden = true; box.hidden = false; box.querySelector('.docdrop').focus(); });
    fail.querySelector('[data-byhand]')?.addEventListener('click', () => read(file, true));
    fail.querySelector('[data-again-read]')?.addEventListener('click', () => read(file || source, byHand));
    (fail.querySelector('[data-again-read]') || fail.querySelector('[data-other]')).focus();
  }
}

const FIELD = { invoice_no: 'Invoice number', quote_no: 'Quote number', merchant: 'Paid to', title: 'Title', date: 'Date', amount: 'Total', tax: 'Sales tax', po: 'Order', expires: 'Ends', good_until: 'Good until', card_last4: 'Card ending' };
const shown = (k, v) => ['amount', 'tax'].includes(k) ? money(v, true) : String(v);

/** The one card: what it looks like, why, a way to correct it, and what to do next. */
function show(doc, r, byHand = false) {
  const f = Object.entries(r.fields || {}).filter(([k, v]) => FIELD[k] && v !== '' && !(k === 'tax' && !+v));
  openDialog('Scan a document', `<div class="doccard" data-kind="${esc(r.kind)}">
      <p class="docsay">${byHand ? 'Choose what this is, then fill in the fields yourself.' : esc(r.say)} ${r.sure === 'sure' ? pill('Clear match', 'ok') : r.sure === 'chosen' ? '' : pill('Please check', 'warn')}</p>
      ${r.why?.length ? `<details class="docwhy"><summary>Why K12 Stack thinks so</summary><ul>${r.why.map(w => `<li>${esc(w)}</li>`).join('')}</ul></details>` : ''}
      <label class="dockind">What it is<select id="dockind">${r.kinds.map(k => `<option value="${esc(k.id)}" ${k.id === r.kind ? 'selected' : ''}>${esc(k.name)}</option>`).join('')}</select></label>
      ${f.length ? `<dl class="facts">${f.map(([k, v]) => `<div><dt>${FIELD[k]}</dt><dd>${esc(shown(k, v))}</dd></div>`).join('')}</dl>` : ''}
      ${r.seen ? `<p class="notice">${esc(r.seen)}</p>` : ''}
      ${doc.pages?.unread ? `<p class="notice">We couldn't read the words on ${doc.pages.unread} of ${doc.pages.count} page${doc.pages.count === 1 ? '' : 's'}.</p>` : ''}
      <ul class="docacts">${r.actions.map((a, i) => `<li><p class="docask"><b>${esc(a.ask)}</b></p><p class="muted">${esc(a.does)}</p>
        ${a.id === 'none' ? '' : `<button type="button" class="${a.primary ? 'primary' : 'ghost'}" data-act="${i}">${esc(a.label)}</button>`}</li>`).join('')}</ul></div>`, d => {
    d.querySelector('#dockind').addEventListener('change', e => step(async () => show(doc, await rpc('recognize_document', { p_text: doc.text, p_name: doc.name, p_sha256: doc.sha256, p_kind: e.target.value }))));
    d.querySelectorAll('[data-act]').forEach(b => b.addEventListener('click', () => { const a = r.actions[+b.dataset.act]; step(() => ACTIONS[a.id](doc, r.fields || {}, a, r)); }));
  });
}

const top = doc => doc.text.split('\n').map(l => l.trim()).filter(l => l.length > 2 && /[a-z]{3}/i.test(l)).slice(0, 6).join('\n');

const ACTIONS = {
  async invoice(doc, f) {
    const ask = (vendor, d = {}) => rpc('invoice_upload_form', { p_vendor: vendor ?? top(doc), p_po: d.po ?? f.po ?? null, p_invoice_no: d.no ?? f.invoice_no ?? null, p_amount: d.amount ?? f.amount ?? null, p_tax: d.tax ?? f.tax ?? 0 });
    const x = await ask(), all = (await rpc('vendor_matches', { p_text: top(doc) })).vendors;
    formDialog(x.may_enter ? 'Enter this invoice' : 'Send this invoice to Accounts Payable', [
      { name: 'v', label: 'Vendor', type: 'select', options: pick(all), value: x.vendor_key || '', blank: x.vendor_key ? null : 'Choose the vendor', required: true, full: true },
      { name: 'n', label: 'Invoice number', value: f.invoice_no || '', required: true }, { name: 'd', label: 'Invoice date', type: 'date', value: f.date || today(), required: true },
      { name: 'a', label: 'Total', type: 'number', step: '0.01', min: 0.01, value: f.amount ?? '', required: true }, { name: 't', label: 'Sales tax on it', type: 'number', step: '0.01', min: 0, value: f.tax ?? 0 },
      { name: 'p', label: 'Purchase order', type: 'select', full: true, value: x.best || '', options: [{ value: '', label: 'No order, or I do not know' }, ...(x.orders || []).map(o => ({ value: o.id, label: `${o.id}: ${o.note}` }))],
        help: x.po_not_found || '' }],
      x.may_enter ? 'Enter it' : 'Send it', d => step(async () => {
        const dup = (await ask(null, { no: d.n, amount: +d.a, tax: +d.t || 0, po: d.p || null })).duplicate;
        if (dup && d.v === x.vendor_key && !confirm(`${dup}\n\nSend it anyway?`)) return;
        const r = await rpc('upload_invoice', { p_vendor_key: d.v, p_invoice_no: d.n, p_invoice_date: d.d, p_amount: +d.a, p_tax: +d.t || 0, p_po: d.p || null, p_doc: await store(doc) });
        done({ say: r.say || `${r.id}: ${r.status}`, next: r.next });
      }), [x.duplicate, x.next].filter(Boolean).map(esc).join('<br>'));
  },

  async reimburse(doc, f) {
    const x = await rpc('receipt_form', { p_facts: f });
    formDialog('Ask to be reimbursed', [
      { name: 'm', label: 'Who you paid', value: f.merchant || '', required: true }, { name: 'd', label: 'Day on the receipt', type: 'date', value: f.date || '', required: true },
      { name: 'a', label: 'What you paid', type: 'number', step: '0.01', min: 0.01, value: f.amount ?? '', required: true }, { name: 'k', label: 'What kind', type: 'select', options: x.kinds },
      { name: 'p', label: 'What it was for', required: true, full: true, placeholder: 'Extension cords for the shop' },
      { name: 'r', label: 'Add it to', type: 'select', full: true, options: [{ value: '', label: 'A new expense report' }, ...x.reports.map(r => ({ value: r.id, label: `${r.id}, ${money(r.total, true)} so far` }))] },
      { name: 'g', label: 'Account, for a new report', type: 'select', full: true, options: pick(x.accounts) },
      { name: 's', label: 'When you are done', type: 'select', full: true, options: [{ value: 'yes', label: 'Send it for approval' }, { value: 'no', label: 'Keep it as a draft, I have more receipts' }] }],
      'Go on', d => step(async () => {
        const facts = { merchant: d.m, date: d.d, amount: +d.a, tax: f.tax || 0, kind: d.k, purpose: d.p, report: d.r || null, account_key: d.g, send: d.s === 'yes' }, p_doc = await store(doc);
        const send = more => sb.rpc('submit_receipt', { p_facts: { ...facts, ...more }, p_doc }).then(({ data, error }) => { if (error) throw error; return data; });
        let r = await send({});
        if (r.allowed === false && r.needs === 'duplicate_ok') { if (!confirm(`${r.reason}\n\nIs this a different receipt?`)) return; r = await send({ duplicate_ok: true }); }
        if (r.allowed === false && r.needs === 'replace_ok') { if (!confirm(r.reason)) return; r = await send({ replace_ok: true }); }
        if (r.allowed === false) throw new Error(r.reason);
        done(r);
      }), [x.duplicate, x.tax, x.next].filter(Boolean).map(esc).join('<br>'));
  },

  async card(doc, f, a) { done(await rpc('attach_card_receipt', { p_statement: a.statement, p_line: a.line, p_doc: await store(doc) })); },

  async delivery(doc, f, a) { await delivery(doc, a.po || f.po || null); },

  async requisition(doc, f) {
    const [{ newRequisition }, { records }, v] = await Promise.all([import('./pages/money-purchasing.js'), import('./ui.js'), rpc('quote_upload_form', { p_vendor: top(doc), p_amount: f.amount ?? null })]);
    await newRequisition(await records(['vendor', 'location']), { vendor: v.vendor_key || (v.vendors || [])[0]?.key || '', amount: f.amount ?? '', from: 'The quote stays with the requisition.',
      after: async x => { const p = await store(doc);
        await rpc('file_document', { p_title: `Quote, ${x.id}`, p_kind: 'quote', p_sha256: p.sha256, p_storage_path: await rpc('document_upload_path', { p_sha256: p.sha256, p_ext: p.ext }), p_links: [{ kind: 'requisition', id: x.id }] });
        done({ say: `${x.id}: ${x.status}`, next: x.note || 'The quote is with it.' }); } });
  },

  async contract(doc) { await contractForm(doc); },

  async pay_app(doc, f) {
    const [cc, { records }] = await Promise.all([sel('construction_contracts', 'id,project,vendor,kind', q => q.not('status', 'in', '("Final accepted","Closed")').order('id')), import('./ui.js')]);
    const R = await records(['vendor']);
    formDialog('Which contract is it for?', [{ name: 'c', label: 'Construction contract', type: 'select', full: true, required: true, blank: 'Choose the contract', options: cc.map(c => ({ value: c.id, label: `${c.id}: ${R.$name(c.vendor)}, ${c.kind}` })) }],
      'Next', d => step(async () => {
        const x = await rpc('pay_app_form', { p_cc: d.c });
        if (x.open || x.closed) throw new Error(x.open || x.closed);
        formDialog(`Pay application ${x.number}: ${x.contractor}`, [{ name: 'to', label: 'Work through', type: 'date', value: x.period_to, required: true, full: true },
          ...x.lines.filter(l => !l.deduct).map(l => ({ name: 'l' + l.id, label: `${l.line}. ${l.description}`, type: 'number', step: '0.01', min: 0, value: '', help: `${money(l.left, true)} left of ${money(l.scheduled, true)}` }))], 'Enter it', g => step(async () => {
          const lines = x.lines.filter(l => +g['l' + l.id] > 0).map(l => ({ sov_line: l.id, this_period: +g['l' + l.id] }));
          if (!lines.length) throw new Error('Enter this period\'s work on at least one line.');
          const r = await rpc('submit_pay_app_upload', { p_cc: d.c, p_period_to: g.to, p_lines: lines, p_doc: await store(doc) });
          done({ say: r.say, next: r.step?.step });
        }), 'Enter what this application bills for this period on each line.');
      }));
  },

  async vendor_file(doc, f, a) {
    const x = await rpc('vendor_matches', { p_text: doc.text.slice(0, 4000) }), ins = a.item === 'insurance';
    formDialog(a.label, [{ name: 'v', label: 'Vendor', type: 'select', options: pick(x.vendors), value: x.fits[0]?.key || '', blank: x.fits.length ? null : 'Choose the vendor', required: true, full: true },
      ...(ins ? [{ name: 'e', label: 'Coverage ends', type: 'date', value: f.expires || '', required: true, full: true }] : [])], a.label,
      d => step(async () => done(await rpc('file_vendor_paper', { p_vendor_key: d.v, p_item: a.item, p_expires: d.e || null, p_doc: await store(doc) }))), esc(a.does));
  },

  async utility_bill(doc) { const r = await rpc('energy_app_bill_upload', { p_doc: await store(doc), p_file_name: doc.name }); done({ say: r.say || 'It is in Energy Management\'s bill intake.', next: r.next }); },

  async attach(doc, f, a, r) { keep(doc, r, a.po); },
  async file(doc, f, a, r) { keep(doc, r, null); },
};

function keep(doc, r, po) {
  formDialog(po ? `Keep it with ${po}` : 'Keep it in K12 Stack', [{ name: 't', label: 'What to call it', value: `${r.kind === 'other' ? 'Document' : r.name}, ${r.fields?.date || today()}`, required: true, full: true }], 'Keep it',
    d => step(async () => done(await rpc('keep_document', { p_doc: await store(doc), p_kind: r.kind, p_title: d.t, p_po: po }))));
}

/** Count what arrived. The slip's number is beside the box; the person's count is what is recorded. */
async function delivery(doc, po) {
  const x = await rpc('delivery_form', { p_text: doc.text, p_po: po }), q = n => String(+n);
  const none = x.po && !x.lines.length;
  openDialog(x.po ? `Receive ${x.po}` : 'Check the delivery', `<form id="delform" class="deliv">
      <label>Which order<select name="po"><option value="">${x.po ? 'None of these' : 'Choose the order'}</option>${x.orders.map(o => `<option value="${esc(o.id)}" ${o.id === x.po ? 'selected' : ''}>${esc(o.id)}: ${esc(o.vendor)}${o.what ? ', ' + esc(o.what) : ''}</option>`).join('')}</select></label>
      ${x.not_found ? `<p class="notice">${esc(x.not_found)}</p>` : ''}${x.stop ? `<p class="notice">${esc(x.stop)}</p>` : ''}
      ${x.lines.length ? `<h3 class="dh">On the order</h3>${x.lines.map(l => `<label class="cnt"><span><b>${esc(l.name)}</b><small>${q(l.left)} left to come${l.slip != null ? `, the slip says ${q(l.slip)}` : ''}. ${l.location ? `Goes to ${esc(l.location)}.` : ''}</small></span>
        <input type="number" min="0" ${x.extra_ok ? '' : `max="${q(l.left)}"`} step="0.01" inputmode="decimal" data-line="${l.line}" value="${l.slip != null ? q(Math.min(l.slip, l.left)) : ''}" aria-label="How many ${esc(l.name)} arrived"></label>`).join('')}` : ''}
      ${x.stock.length ? `<h3 class="dh">In inventory, and on the slip</h3>${x.stock.map((s, i) => `<label class="cnt"><span><b>${esc(s.name)}</b><small>${q(s.on_hand)} on hand at ${esc(s.location)}, the slip says ${q(s.slip)}.${s.may ? '' : ' Purchasing or Technology adds this one.'}</small></span>
        <input type="number" min="0" step="1" inputmode="numeric" data-stock="${i}" ${s.may ? '' : 'disabled'} value="${s.may && !x.po ? q(s.slip) : ''}" aria-label="How many ${esc(s.name)} arrived"></label>`).join('')}` : ''}
      ${none ? `<label class="chk"><input type="checkbox" name="all"> Everything on this order is here</label>` : ''}
      <label>Note<input name="note" placeholder="One box was damaged"></label>
      <p class="muted">${esc(x.next)}</p>
      <div class="formactions"><button type="button" class="ghost" id="dlgcancel">Cancel</button><button class="primary" ${x.stop ? 'disabled' : ''}>${x.po ? 'Receive it' : 'Add to inventory'}</button></div></form>`, d => {
    d.querySelector('#dlgcancel').addEventListener('click', closeDialog);
    d.querySelector('[name=po]').addEventListener('change', e => step(() => delivery({ ...doc, text: e.target.value ? doc.text : doc.text.replace(/\bP\.?\s?O\.?\b|purchase order/gi, '') }, e.target.value || null)));
    d.querySelector('#delform').addEventListener('submit', e => { e.preventDefault(); step(async () => {
      const g = e.target, lines = [...g.querySelectorAll('[data-line]')].filter(i => i.value !== '').map(i => ({ line: +i.dataset.line, qty: i.value }))
        .concat([...g.querySelectorAll('[data-stock]')].filter(i => +i.value > 0).map(i => ({ item: x.stock[+i.dataset.stock].item, location: x.stock[+i.dataset.stock].location_key, qty: i.value })));
      done(await rpc('record_delivery', { p_po: g.po.value || null, p_lines: lines, p_doc: await store(doc), p_note: g.note.value || null, p_all_here: !!g.all?.checked }),
        x.po ? ['#/business_office/purchase-orders', 'Purchase orders'] : ['#/business_office/inventory', 'Inventory']);
    }); });
  });
}

/** Send a contract in for review, or a corrected copy of one (id). */
export async function contractForm(doc, id = null) {
  const x = await rpc('contract_review_form', { p_text: doc.text, p_name: doc.name, p_id: id }), g = x.guess || {}, yn = ['Not sure', 'Yes', 'No'];
  formDialog(id ? 'Send the corrected copy' : 'Send a contract for review', [
    { name: 'title', label: 'What to call it', value: g.title || '', required: true, full: true },
    { name: 'vendor', label: 'Vendor', type: 'select', options: pick(x.vendors), value: g.vendor || '', blank: g.vendor ? null : 'Choose the vendor', required: true, full: true },
    { name: 'type', label: 'Kind of contract', type: 'select', options: x.types, value: g.type || '', blank: g.type ? null : 'Choose the kind', required: true },
    { name: 'amount', label: 'The most it can cost', type: 'number', step: '0.01', min: 0, value: g.amount ?? '', required: true },
    { name: 'starts', label: 'Starts', type: 'date', value: g.starts || '', required: true }, { name: 'ends', label: 'Ends', type: 'date', value: g.ends || '', required: true },
    { name: 'method', label: 'How the vendor was chosen', type: 'select', options: x.methods, value: g.method || 'Not chosen yet', full: true },
    { name: 'board_action', label: `Board action${x.board_at ? `, for ${money(x.board_at)} or more` : ''}`, value: g.board_action || '', placeholder: 'December 14 meeting, item 9', full: true },
    { name: 'vendor_kind', label: 'What the vendor is', type: 'select', options: x.vendor_kinds, value: g.vendor_kind || 'Not sure' },
    { name: 'employees', label: '10 or more full-time employees?', type: 'select', options: yn, value: g.employees || 'Not sure' },
    { name: 'federal', label: 'Any federal money?', type: 'select', options: yn, value: g.federal || 'Not sure' },
    { name: 'students', label: 'Will they work around students?', type: 'select', options: yn, value: g.students || 'Not sure' },
    { name: 'contract', label: 'Under a contract already on file?', type: 'select', full: true, value: g.contract || '', options: [{ value: '', label: 'No' }, ...x.contracts.map(c => ({ value: c.key, label: `${c.key}: ${c.name}` }))] }],
    'Send for review', d => step(async () => {
      const r = await rpc('submit_contract_review', { p_facts: { ...d, amount: +d.amount }, p_doc: await store(doc), p_text: doc.text, p_pages: doc.pages || {}, p_id: id });
      done(r, [`#/business_office/contract-review?r=${r.id}`, 'See what it found']);
    }), `K12 Stack read these from the file. Check each one. ${esc(x.next)}<br>${esc(x.about)}`);
}
