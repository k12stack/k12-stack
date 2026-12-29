// Business and Finance: accounts payable and payment runs. Split from money.js so no screen file grows past the size budget (app/tests/budget.test.mjs).
import '../decide.js';
import { zone, todayIso } from '../today.js';
import { $, main, esc, money, num, day, when, sel, act, bind, status, pill, table, head, card, tabs, records, peopleNames, formDialog, decide, rpc, openDialog, closeDialog, explainBtn, kpis, byException, fileDocument, toast, problem } from '../ui.js';
import { addPapers } from '../papers.js';
import { SOURCES, fromSetting } from '../sources.js';
import { LOOK, AP_OPEN, rules, amt, reason, soft } from './money.js';

let apTab = 'Needs action', payYear = null;
const CATS = ['Utilities', 'Refunds', 'Travel', 'Memberships', 'Legal services', 'Postage'];
const bill = async (rows, id) => rows.find(r => r.id === id) || (await sel('invoices', '*', q => q.eq('id', id)))[0];
const orderOf = async id => id ? (await sel('purchase_orders', 'id,vendor,amount,lined,status', q => q.eq('id', id)))[0] : null;

// UX-06: unpaid invoices by age, counted from the invoice date; each bucket explains itself.
const UNPAID = [...AP_OPEN, 'Ready to pay'];
const aging = rows => { const open = rows.filter(r => UNPAID.includes(r.status)), age = r => Math.floor((Date.now() - new Date(r.invoice_date + 'T12:00:00')) / 864e5);
  const B = [['0-30', 0, 30, '0 to 30 days'], ['31-60', 31, 60, '31 to 60 days'], ['61-90', 61, 90, '61 to 90 days'], ['over-90', 91, 1e6, 'Over 90 days']]
    .map(([k, lo, hi, label]) => { const x = open.filter(r => age(r) >= lo && age(r) <= hi); return { label, value: money(x.reduce((a, r) => a + +(r.pay_amount ?? r.amount), 0), true) + explainBtn('payables_aging', k), sub: `${x.length} invoice${x.length === 1 ? '' : 's'}`, tone: k === 'over-90' && x.length ? 'warn' : '' }; });
  return kpis(B); };
const apCols = (R, acts) => [{ h: 'Id', k: 'id' }, { h: 'Vendor', html: r => `<b>${esc(R.$name(r.vendor))}</b><div class="muted small">Invoice ${esc(r.invoice_no)} · ${day(r.invoice_date)}</div>` },
  { h: 'PO', v: r => r.po || (r.category ? `Non-PO: ${r.category}` : '') }, { h: 'Amount', num: true, v: r => money(r.amount, true) },
  { h: 'Status', html: r => status(r.status) }, { h: 'Why', html: r => `<span class="small">${esc(r.note || '')}</span>` }, { h: '', html: acts }];
// One form for both kinds of bill. Choosing the vendor narrows the orders to that vendor's; with no order it asks for the accounts.
async function enterBill(R, after, was = {}) {
  const [{ splitRows }, orders] = await Promise.all([import('../bill-split.js'), sel('purchase_orders', 'id,vendor,lined,amount,status', q => q.in('status', ['Issued', 'Received']).order('issued_at', { ascending: false }))]);
  const today = new Date().toLocaleDateString('en-CA', { timeZone: zone.tz });
  openDialog('Enter an invoice', `<p class="muted">Accounts Payable staff enter invoices. The match runs as soon as you save.</p><form id="ebf"><div class="grid2">
    <label>Vendor<select name="v">${R.$list('vendor').map(v => `<option value="${esc(v.key)}" ${v.key === was.v ? 'selected' : ''}>${esc(v.name)}</option>`).join('')}</select></label><label>Purchase order<select name="po"></select></label>
    <label>Invoice number<input name="n" required></label><label>Invoice date<input name="dt" type="date" required value="${esc(was.dt || today)}"></label>
    <label>Amount<input name="m" type="number" step="0.01" min="0.01" required></label><label>Sales tax billed<input name="tax" type="number" step="0.01" value="0"><small>Districts are exempt (Tax Code 151.309); tax billed is flagged.</small></label></div>
    <div id="ebpo" class="grid2"><label class="full">If the order has lines<select name="whole"><option value="">Match the invoice line by line</option><option value="yes">Match its total only</option></select></label></div>
    <div id="ebno"><label>Kind of bill<select name="c">${CATS.map(c => `<option>${esc(c)}</option>`).join('')}</select></label><b class="small">Paid from</b><div id="ebsplit"></div></div>
    <div class="formactions"><button type="button" class="ghost" id="dlgcancel">Cancel</button><button type="button" class="ghost" data-next>Save and enter another</button><button class="primary">Enter and match</button></div></form>`, d => {
    const f = d.querySelector('#ebf'), parts = splitRows(d.querySelector('#ebsplit'), R, { total: () => +f.m.value });
    const mine = () => { const id = R.$list('vendor').find(v => v.key === f.v.value)?.id, os = orders.filter(o => o.vendor === id);
      f.po.innerHTML = `<option value="">No purchase order</option>${os.map((o, i) => `<option value="${esc(o.id)}" ${i === 0 && os.length === 1 ? 'selected' : ''}>${esc(o.id)} · ${money(o.amount, true)} · ${esc(o.status)}</option>`).join('')}`; which(); };
    const which = () => { const o = orders.find(x => x.id === f.po.value); d.querySelector('#ebno').hidden = !!o; d.querySelector('#ebpo').hidden = !o?.lined; };
    f.v.addEventListener('change', mine); f.po.addEventListener('change', which); f.m.addEventListener('input', parts.say); mine();
    d.querySelector('#dlgcancel').addEventListener('click', closeDialog);
    const save = async another => { if (!f.reportValidity()) return; const o = orders.find(x => x.id === f.po.value), base = { p_vendor_key: f.v.value, p_invoice_no: f.n.value, p_invoice_date: f.dt.value, p_amount: +f.m.value, p_tax: +f.tax.value || 0 };
      if (o?.lined && !f.whole.value) return (await import('../order-lines.js')).billLines(o.id, after, { no: f.n.value, date: f.dt.value, amount: +f.m.value, tax: +f.tax.value || 0 });
      const a = o ? null : parts.read(); if (!o && !a) return;
      try { const r = o ? await rpc('enter_invoice', { ...base, p_po: o.id, p_category: null, p_account_key: null }) : await rpc('enter_split_invoice', { ...base, p_category: f.c.value, p_accounts: a });
        toast(`${r.id}: ${r.status}. ${r.note || ''}`, /Ready|receiving/.test(r.status) ? 'ok' : 'bad'); closeDialog(); await after(); if (another) await enterBill(R, after, { v: f.v.value, dt: f.dt.value }); } catch (e) { toast(e.message, 'bad'); } };
    f.addEventListener('submit', e => { e.preventDefault(); save(false); }); d.querySelector('[data-next]').addEventListener('click', () => save(true));
  });
}

const pages = {
  async 'Accounts payable'() {
    // Only what is still open is read here. Everything ever billed is on the All bills tab, read a page at a time (0604).
    const [rows, R, S, inbox] = await Promise.all([sel('invoices', '*', q => q.in('status', UNPAID).order('received', { ascending: false })), records(LOOK), rules(), soft(rpc('inbox_invoices'), [])]);
    const plain = (inbox || []).filter(x => !x.look), odd = (inbox || []).filter(x => x.look);
    const T = ['Needs action', 'Ready to pay', 'Every month', 'All bills'], ready = rows.filter(r => ['Ready for approval', 'Needs second approval'].includes(r.status));
    const shown = rows.filter(r => r.status === apTab);
    const acts = r => ({
      'Ready for approval': `<button class="ghost sm" data-ap="${r.id}">Review</button>`,
      'Needs second approval': `<button class="ghost sm" data-ap="${r.id}">Review</button>`,
      'Match exception': `<button class="ghost sm" data-res="${r.id}">Review</button>`,
      'Possible duplicate': `<button class="ghost sm" data-res="${r.id}">Review</button>`,
      'Needs coding': `<button class="ghost sm" data-code="${r.id}">Code</button>`,
      'On hold': `<button class="ghost sm" data-rel="${r.id}">Release from hold</button>`,
    }[r.status] || '');
    main().innerHTML = head('Accounts payable', 'Three-way match (PO, receipt, invoice), duplicate detection, and approvals by limit. Invoices at or above the second-approval amount also need a chief.',
        `${plain.length ? `<button class="ghost" id="inbox">Enter from the inbox (${plain.length})</button> ` : ''}${ready.length > 1 ? `<button class="ghost" id="stack">Approve a stack (${ready.length})</button> ` : ''}<button class="primary" id="enter">Enter invoice</button>`) + aging(rows) + tabs(T, apTab) +
      (apTab === 'All bills' || apTab === 'Every month' ? '<div id="aplist"></div>' : '') +
      (apTab === 'Needs action'   // UX-03: what needs a person expanded, everything settled collapsed below it
        ? byException(rows, r => AP_OPEN.includes(r.status), apCols(R, acts), { settledLabel: 'invoices ready to pay', empty: 'Nothing waiting. Enter an invoice to see the match run.', search: true })
        : apTab === 'Ready to pay' ? table(shown, apCols(R, acts), { empty: 'Nothing here.' }) : '');
    bind('.tabs button', 'click', (e, b) => { apTab = b.dataset.tab; pages['Accounts payable'](); });
    const again = () => pages['Accounts payable']();
    if (apTab === 'Every month') (await import('../repeating-bills.js')).repeating($('#aplist'), R, CATS).catch(e => toast(e.message, 'bad'));
    if (apTab === 'All bills') (await import('../report-list.js')).reportList($('#aplist'), { source: 'invoices', screen: 'Accounts payable', sort: { k: 'received', desc: true }, columns: ['id', 'vendor', 'invoice_no', 'invoice_date', 'po', 'account', 'amount', 'status'],
      show: [{ value: 'all', label: 'All' }, { value: 'open', label: 'Not paid', filters: [{ k: 'status', op: 'not', v: 'Paid' }] }, { value: 'paid', label: 'Paid', filters: [{ k: 'status', op: 'is', v: 'Paid' }] }], open: { id: x => look(x.key_) }, empty: 'No bills yet.' });
    bind('#inbox', 'click', async () => (await import('../stack.js')).stack({ title: 'Enter bills from the inbox', note: `Vendors and staff sent these. Each has its paper, names an open order, and fits what is left on it. Look at the paper before you tick it.${odd.length ? ` ${odd.length} more ${odd.length === 1 ? 'needs' : 'need'} a look by itself, on your to-do list.` : ''}`, rows: plain, amount: r => r.amount, button: 'Enter the ticked bills',
      cols: [{ h: 'Vendor', html: r => `<b>${esc(r.vendor)}</b><div class="muted small">Invoice ${esc(r.invoice_no)}, from ${esc(r.from)}</div>` }, { h: 'Order', k: 'po' }, { h: 'Date', v: r => day(r.invoice_date) }, { h: 'Amount', num: true, v: r => money(r.amount, true) }, { h: 'Paper', html: r => `<button type="button" class="ghost sm" data-paper="${esc(r.id)}">Open</button>` }],
      run: ids => rpc('enter_inbox_invoices', { p_ids: ids }), said: x => `${x.done} entered. ${x.fit ?? 0} ${x.fit === 1 ? 'agrees' : 'agree'} with the order and can be approved.${x.done > (x.fit ?? 0) ? ' The rest are under Needs action.' : ''}`,
      ready: (d, by) => d.querySelectorAll('[data-paper]').forEach(b => b.addEventListener('click', async () => (await import('../shared-screen.js')).openFile({ path: by[b.dataset.paper].path }))) }));
    bind('#stack', 'click', async () => (await import('../stack.js')).stack({ title: 'Approve a stack of bills', note: 'Every bill here passed its match. Each is still checked by itself: you cannot approve one you entered, and one that was billed sales tax is left for you to open.', rows: ready, amount: r => r.pay_amount ?? r.amount, button: 'Approve the ticked bills', empty: 'Nothing is waiting for approval.',
      cols: [{ h: 'Vendor', html: r => `<b>${esc(R.$name(r.vendor))}</b><div class="muted small">${esc(r.id)} · invoice ${esc(r.invoice_no)}</div>` }, { h: 'For', v: r => r.po || r.category || '' }, { h: 'Account', v: r => R.$name(r.account) }, { h: 'Date', v: r => day(r.invoice_date) }, { h: 'Amount', num: true, v: r => money(r.pay_amount ?? r.amount, true) }, { h: 'Match', html: r => `<span class="small">${esc(r.note || '')}</span>` }],
      run: ids => rpc('approve_invoices', { p_invoices: ids }), said: x => `${x.done} approved.${x.second ? ` ${x.second} also need a second approver.` : ''}` }));
    const look = async id => { const r = await bill(rows, id), f = await facts(r), parts = await soft(sel('invoice_accounts', 'account,amount', q => q.eq('invoice', id)), []);
      openDialog(`${id}: ${R.$name(r.vendor)}`, `<p class="pad">${status(r.status)} <span class="small">${esc(r.note || '')}</span></p><dl class="facts">${[...f.list, ['Paid from', parts.length ? parts.map(x => `${esc(R.$key(x.account))} ${esc(R.$name(x.account))}: ${money(x.amount, true)}`).join('<br>') : esc(R.$name(r.account)) || 'Not coded yet'], ...(r.run ? [['Payment run', esc(r.run)]] : [])].map(([k, v]) => `<div><dt>${esc(k)}</dt><dd>${v}</dd></div>`).join('')}</dl>`);
      addPapers('invoice', id); };
    const facts = async r => { const days = amt(S.prompt_pay_days), due = days && r.received ? new Date(new Date(r.received).getTime() + days * 864e5) : null;
      const left = due ? Math.ceil((due - Date.now()) / 864e5) : null, po = await orderOf(r.po);
      return { left, po, list: [['Invoice', `${esc(r.invoice_no)} · ${day(r.invoice_date)}`], ['Vendor', esc(R.$name(r.vendor))], ['Invoice amount', money(r.amount, true)],
        ['Purchase order', po ? `${esc(po.id)} · ${money(po.amount, true)}` : r.category ? `Non-PO: ${esc(r.category)}` : 'None'],
        ['Sales tax billed', +r.tax ? money(r.tax, true) : 'None'], ['Pay by', due ? `${day(due)} (${left >= 0 ? left + ' days left' : -left + ' days past'})` : 'Not set']] }; };
    // Whoever settles an exception says why, in their own words: an auditor reads it on the bill
    const resolve = (r, how, title, ask, ok) => reason(`${r.id}: ${title}`, ask, why => act('resolve_invoice', { p_invoice: r.id, p_how: how, p_note: why }, x => x?.status ? `Now: ${x.status}` : ok));
    const hold = r => ({ label: 'Hold', what: 'Takes it out of the queue. Anyone who can resolve invoices can release it later.', when: 'a question has to be answered before anyone can decide.',
      run: () => reason(`${r.id}: put on hold`, 'What are you waiting for', why => act('resolve_invoice', { p_invoice: r.id, p_how: 'hold', p_note: why }, 'On hold')) });
    bind('[data-rel]', 'click', async (e, b) => { const r = await bill(rows, b.dataset.rel), f = await facts(r);
      decide(`${r.id}: release from hold`, { facts: f.list,
        rec: { verdict: 'Release when the question is answered', tone: 'ok', summary: 'It goes back through the match and the approvals as if it had just been entered.', reasons: [{ ok: null, text: `Held because: ${r.note || 'no reason recorded'}` }] },
        basis: [SOURCES.gc2251021, SOURCES.ownwork],
        options: [{ label: 'Release from hold', primary: true, what: 'Runs the match again and puts it back in the queue.', when: 'you have what you were waiting for.', run: () => act('release_invoice_hold', { p_invoice: r.id }, x => x?.status ? `Now: ${x.status}` : 'Released') }] }); });
    bind('[data-ap]', 'click', async (e, b) => {
      const r = await bill(rows, b.dataset.ap), f = await facts(r), second = r.status === 'Needs second approval', tax = +r.tax > 0;
      decide(`${r.id}: ${second ? 'second approval' : 'approve for payment'}`, {
        facts: f.list,
        rec: tax ? { verdict: 'Do not approve yet', tone: 'bad', summary: 'Sales tax was billed. Ask the vendor for a corrected invoice or short-pay the tax under district procedure.', reasons: [{ ok: false, text: `${money(r.tax, true)} of sales tax is on this invoice. The district is exempt.` }] }
          : { verdict: 'Approve', tone: f.left != null && f.left < 0 ? 'warn' : 'ok', summary: f.left != null && f.left < 0 ? 'It is past the district\'s payment deadline. Approve it now if the facts are right.' : 'The match is clean and it is inside the payment deadline.',
              reasons: [{ ok: true, text: r.note || 'Matched to the purchase order and the receipt.' }, { ok: f.left == null ? null : f.left >= 0, text: f.left == null ? 'No payment deadline is set.' : f.left >= 0 ? `${f.left} days left to pay on time.` : `${-f.left} days past the payment deadline.` },
                { ok: null, text: second ? 'A second approver must be a different person from the first.' : 'Your approval limit is checked when you approve.' }] },
        basis: [SOURCES.gc2251021, fromSetting(S.prompt_pay_days, amt(S.prompt_pay_days) ? `This district pays within ${amt(S.prompt_pay_days)} days` : ''),
          second ? fromSetting(S.ap_second_approval, `Second approval at ${money(amt(S.ap_second_approval))} or more`) : null, tax ? SOURCES.tax151309 : null, SOURCES.ownwork],
        options: [{ label: second ? 'Give second approval' : 'Approve', primary: true, what: second ? 'Marks it ready to pay.' : 'Marks it ready to pay, or sends it for second approval if it is large enough.',
          when: 'the goods or services were received and the amount is right.', run: () => act('approve_invoice', { p_invoice: r.id }, x => x?.status ? `Now: ${x.status}` : 'Approved') }, hold(r)],
      });
      addPapers('invoice', r.id);   // UX-08: the invoice as received, the quote, the contract
    });
    bind('[data-res]', 'click', async (e, b) => {
      const r = await bill(rows, b.dataset.res), f = await facts(r), dup = r.status === 'Possible duplicate';
      if (!dup && f.po?.lined) {   // 0379: the order's price for what this bill covers, not for the whole order
        const c = await soft(rpc('invoice_exception_card', { p_invoice: r.id }), null);
        if (c) f.list.splice(4, 0, ['Order price for what is billed', money(c.po_amount, true)]);
      }
      decide(`${r.id}: ${dup ? 'possible duplicate' : 'the invoice does not match'}`, {
        facts: f.list,
        rec: dup ? { verdict: 'Hold and compare', tone: 'warn', summary: 'Look at the earlier invoice before paying. Paying twice is harder to undo than paying a few days later.', reasons: [{ ok: false, text: r.note || 'Same vendor and a matching number or amount.' }] }
          : { verdict: 'Pay the purchase order price', tone: 'warn', summary: 'The purchase order is what the district approved. Paying more than it needs someone with authority to accept the difference.', reasons: [{ ok: false, text: r.note || 'The invoice differs from the purchase order or the receipt by more than the district allows.' }] },
        basis: [dup ? null : fromSetting(S.ap_match_tolerance, 'How far an invoice may differ before it stops'), SOURCES.gc2251021, SOURCES.ownwork],
        options: dup ? [{ label: 'Hold', primary: true, what: 'Keeps it out of payment until someone compares the two invoices.', when: 'you have not yet seen both invoices side by side.', run: () => resolve(r, 'hold', 'put on hold', 'What are you waiting for', 'On hold') },
            { label: 'Not a duplicate', what: 'Sends it on to the match and approval.', when: 'you compared them and they are for different goods or periods.', run: () => resolve(r, 'not_duplicate', 'not a duplicate', 'What you compared, and how they differ', 'Released') }]
          : [{ label: 'Pay the purchase order price', primary: true, what: 'Pays what the district ordered. The vendor is short-paid the difference.', when: 'the vendor billed more than the agreed price.', run: () => resolve(r, 'pay_po_price', 'pay the purchase order price', 'Why the order price is right', 'Resolved') },
            { label: 'Accept the difference', what: 'Pays the invoice amount. The reason is recorded and it still needs approval.', when: 'the difference is real and justified, such as freight the purchase order left out.', run: () => resolve(r, 'accept_variance', 'accept the difference', 'Why the difference is right to pay', 'Resolved') }, hold(r)],
      });
    });
    bind('[data-code]', 'click', async (e, b) => { const { splitRows } = await import('../bill-split.js'), r = await bill(rows, b.dataset.code);
      openDialog(`${r.id}: code this bill`, `<p class="pad">${esc(R.$name(r.vendor))}, invoice ${esc(r.invoice_no)}, <b>${money(r.amount, true)}</b></p><form id="codef"><label>Kind<select name="c">${CATS.map(c => `<option>${esc(c)}</option>`).join('')}</select></label><div id="codes"></div><div class="formactions"><button type="button" class="ghost" id="dlgcancel">Cancel</button><button class="primary">Save coding</button></div></form>`, d => {
        const parts = splitRows(d.querySelector('#codes'), R, { total: () => +r.amount });
        d.querySelector('#dlgcancel').addEventListener('click', closeDialog);
        d.querySelector('#codef').addEventListener('submit', e2 => { e2.preventDefault(); const a = parts.read(); if (a) act('code_split_invoice', { p_invoice: r.id, p_category: e2.target.c.value, p_accounts: a }, 'Coded'); }); }); });
    bind('#enter', 'click', () => enterBill(R, again));
  },

  async 'Payment runs'() {
    const [files, runs, inv, R, P, pays, BA] = await Promise.all([soft(rpc('number_files_home', { p_side: 'finance' }), null), sel('payment_runs', '*', q => q.order('run_date', { ascending: false }).limit(200)), sel('invoices', 'id,vendor,invoice_no,pay_amount,amount,status', q => q.eq('status', 'Ready to pay')), records(['vendor']), peopleNames(),
      soft(sel('payments', '*', q => q.eq('status', 'Voided').is('reissued_in', null).order('created_at', { ascending: false }).limit(300)), []), soft(records(['bank_account']), { $name: () => '' })]);
    const N = files?.runs?.some(r => +r.deposits) ? await import('../numbers.js') : null, METHOD = { check: 'Check', ach: 'ACH', card: 'Card' }, invNo = Object.fromEntries(inv.map(i => [i.id, i.invoice_no]));
    const ready = inv, waiting = pays.filter(p => invNo[p.invoice]);
    main().innerHTML = head('Payment runs', 'A run collects everything ready to pay. Release needs a second person: not whoever built the run, approved the invoices or created the vendor.',
        `<button class="primary" id="mk" ${ready.length ? '' : 'disabled'}>Build a run (${ready.length} ready)</button>`) +
      card('Ready to pay', table(ready, [{ h: 'Invoice', k: 'id' }, { h: 'Vendor', v: r => R.$name(r.vendor) }, { h: 'Number', k: 'invoice_no' }, { h: 'Pay', num: true, v: r => money(r.pay_amount ?? r.amount, true) }], { empty: 'Nothing is ready to pay. Approve invoices in Accounts payable.' })) +
      card('Runs', byException(runs, r => r.status === 'Draft', [{ h: 'Run', k: 'id' }, { h: 'Date', v: r => day(r.run_date) }, { h: 'Total', num: true, v: r => money(r.total, true) },
        { h: 'Built by', v: r => P[r.created_by] || '' }, { h: 'Released by', v: r => P[r.released_by] || '' }, { h: 'Status', html: r => status(r.status) },
        { h: '', html: r => r.status === 'Draft' ? `<button class="ghost sm" data-rel="${r.id}">Release</button>` : '' }],
        { settledLabel: 'released runs', empty: 'No run is waiting to be released.' })) +
      // BF-09: each payment, numbered from its bank account when its run was released.
      (waiting.length ? card('Voided, waiting to be paid again', table(waiting, [{ h: 'Number', html: p => `<b>${esc(String(p.number))}</b>`, num: true }, { h: 'Vendor', v: p => R.$name(p.vendor) }, { h: 'Invoice', v: p => invNo[p.invoice] || p.invoice }, { h: 'Amount', num: true, v: p => money(p.amount, true) }, { h: 'Why', k: 'void_reason' },
        { h: '', html: p => `<button class="ghost sm" data-reissue="${p.id}">Reissue</button>` }], { search: false })) : '') +
      (files?.runs?.some(r => +r.deposits) ? card('Bank file for ACH payments', table(files.runs.filter(r => +r.deposits), [{ h: 'Run', k: 'id' }, { h: 'Date', v: r => day(r.date) }, { h: 'Vendors by ACH', num: true, v: r => num(r.deposits) }, { h: 'Amount', num: true, v: r => money(r.amount, true) },
        { h: 'Made', html: r => r.made ? `${when(r.made)}${+r.unsent ? ` ${pill(`${num(r.unsent)} not in it`, 'warn')}` : ''}` : 'Not yet' }, { h: '', html: r => N.bankButtons(r, 'ach') }], { search: false, download: false }) +
        `<p class="small muted pad">${files.stop ? `${esc(files.stop)} ` : ''}You upload it to the bank yourself. ${files.chief ? '<button class="linkbtn" id="bankid">The district\'s bank details</button>' : ''}</p>`) : '') +
      card('Payments', '<div class="pad" id="paylist"></div>', '<span class="muted small">Numbers run in order within each bank account. Bills paid together share one number. A voided number is never used again.</span>');
    bind('[data-ach]', 'click', async (e, b) => (await import('../numbers.js')).makeFile('make_bank_file', { p_source: b.dataset.ach }, 'The bank file'));
    bind('[data-achall]', 'click', async (e, b) => (await import('../numbers.js')).makeAgain('make_bank_file', { p_source: b.dataset.achall }, 'the bank file'));
    bind('#bankid', 'click', async () => (await import('../numbers.js')).filingDialog(files.filing, files.mode));
    const payment = async id => (await sel('payments', '*', q => q.eq('id', id)))[0];
    (await import('../report-list.js')).reportList($('#paylist'), { source: 'payments', screen: 'Payment runs', sort: { k: 'number', desc: true }, columns: ['number', 'vendor', 'invoice_no', 'method', 'bank', 'paid_on', 'amount', 'status'], empty: 'Nothing has been paid yet.',
      actions: p => p.status === 'Issued' ? `${p.method === 'Check' ? `<button class="ghost sm" data-check="${esc(p.key_)}">Print</button> ` : ''}<button class="ghost sm" data-void="${esc(p.key_)}">Void</button>` : '',
      ready: box => { box.querySelectorAll('[data-void]').forEach(b => b.addEventListener('click', () => askVoid(b.dataset.void))); box.querySelectorAll('[data-check]').forEach(b => b.addEventListener('click', () => printCheck(b.dataset.check))); } });
    const askVoid = async id => {
      const p = await payment(id), run = runs.find(r => r.id === p.run), all = await sel('payments', 'id,invoice,amount', q => (p.bank_account ? q.eq('bank_account', p.bank_account) : q.is('bank_account', null)).eq('run', p.run).eq('number', p.number)), total = all.reduce((t, x) => t + +x.amount, 0);
      decide(`Void payment ${p.number}`, {
        facts: [['Vendor', esc(R.$name(p.vendor))], [all.length > 1 ? 'Bills it pays' : 'Invoice', esc(all.map(x => x.invoice).join(', '))], ['Amount', money(total, true)], ['How', METHOD[p.method] || p.method],
                ['Paid', day(p.paid_on)], ['Released by', esc(P[run?.released_by] || '')]],
        rec: { verdict: 'Void only if the payment did not reach the vendor', tone: 'warn',
          summary: 'Voiding reverses the payment in the ledger, puts the invoice back as ready to pay, and reopens its purchase order if the payment closed it.',
          reasons: [{ ok: null, text: 'Whoever released the payment cannot void it. K12 Stack checks.' },
                    { ok: null, text: 'A payment the bank cleared on a signed reconciliation is not voided. Record a correcting entry instead; K12 Stack stops the void and says so.' },
                    { ok: null, text: 'If this month is closed, the reversal goes into the first open month.' }] },
        basis: [SOURCES.ownwork],
        options: [{ label: 'Void the payment', primary: true, what: 'Reverses the payment and keeps its number on the record. The invoice can be paid again.', when: 'the check was lost, stopped or returned, or the ACH came back.',
          run: () => formDialog(`Void payment ${p.number}`, [{ name: 'why', label: 'Why it is being voided', required: true, full: true, placeholder: p.method === 'ach' ? 'The bank returned it' : 'Check lost in the mail' },
              ...(p.method === 'ach' ? [{ name: 'back', label: 'If it was in a bank file, where is the money?', type: 'select', full: true, options: [{ value: '', label: 'It was not in a bank file' }, { value: 'Came back', label: 'The bank sent it back' }, { value: 'Never uploaded', label: 'The file was never uploaded' }], help: 'If the vendor has the money, don\'t void it. The bill would be paid again.' }] : [])], 'Void',
            d => act('void_payment', { p_payment: p.id, p_reason: d.why, p_returned: d.back || null }, r => `Payment ${p.number} voided. ${(r.invoices || [r.invoice]).length > 1 ? `${r.invoices.length} bills are` : `Invoice ${r.invoice} is`} ready to pay again.`),
            'The reason stays on the payment and on the reversing entry.') }],
      });
    };
    // BF-10a: a check to print on the district's stock. No signature and no MICR line: the routing and account numbers are not in the system.
    const printCheck = async id => { const c = await rpc('check_for', { p_payment: id }).catch(e => toast(e.message, 'bad')); if (!c) return;
      openDialog(`Check ${c.number}`, `<div class="pad" id="chk"><div class="row"><b>${esc(c.district)}</b><span class="grow"></span><b>No. ${esc(c.number)}</b></div>
        <p class="muted small">${esc(c.bank || '')}</p><p>Date: ${day(c.date)}</p>
        <p>Pay to the order of <b>${esc(c.payee)}</b> <span class="grow"></span> <b>${money(c.amount, true)}</b></p><p>${esc(c.amount_words)}</p>
        <p class="small">Memo: ${esc(c.memo)}</p><p class="muted small">Signature: signed by the district's authorized signer. The bank line is printed by the district's check stock or printer.</p>
        ${c.lines?.length > 1 ? `<h3 class="dh">What it pays</h3>${table(c.lines, [{ h: 'Invoice', k: 'invoice_no' }, { h: 'Date', v: x => day(x.date) }, { h: 'Amount', num: true, v: x => money(x.amount, true) }], { search: false, download: false, limit: 500 })}` : ''}</div>
        <p class="pad"><button class="primary" id="prt">Print</button></p>`);
      bind('#prt', 'click', () => window.print()); };
    bind('[data-reissue]', 'click', (e, b) => act('reissue_payment', { p_payment: b.dataset.reissue }, r => r.run ? `Added to ${r.run}.` : 'It will go in the next run.'));
    bind('#mk', 'click', () => act('create_payment_run', {}, r => `${r.id || 'Run'} built`));
    bind('[data-rel]', 'click', async (e, b) => {
      const r = runs.find(x => x.id === b.dataset.rel);
      const vc = await soft(rpc('payment_run_compliance', { p_run: r.id }), { vendors: [], holds: false }), banks = await soft(rpc('payment_run_bank_holds', { p_run: r.id }), []);   // BF-11, BF-10a
      const held = (vc.holds && vc.vendors.length > 0) || banks.length > 0;
      decide(`${r.id}: release payments`, {
        facts: [['Total', money(r.total, true)], ['Run date', day(r.run_date)], ['Built by', esc(P[r.created_by] || '')],
          ['Vendor paperwork', vc.vendors.length ? esc(vc.vendors.map(v => `${v.name}: ${v.gaps.join(' ')}`).join(' ')) : 'Nothing the district requires is missing'],
          ['Bank details', banks.length ? esc(banks.map(v => `${v.name}: ${v.why}`).join('; ')) : 'Every ACH vendor\'s details are verified']],
        rec: held ? { verdict: 'Not yet', tone: 'bad', summary: banks.length ? 'A vendor in this run has bank details nobody has verified. A second person in Purchasing confirms them with the vendor first.' : 'The district holds payments to vendors with missing paperwork, and this run has some. Fix the paperwork or take the invoice out of the run.',
            reasons: [...banks.map(v => ({ ok: false, text: `${v.name}: ${v.why}` })), ...(vc.holds ? vc.vendors.map(v => ({ ok: false, text: `${v.name}: ${v.gaps.join(' ')}` })) : [])] } : { verdict: 'Release if you did not build it', tone: 'ok', summary: 'Every invoice in the run was matched and approved before it got here. Your job is to be the second person.',
          reasons: [{ ok: null, text: 'You cannot release a run you built, pay an invoice you approved, or pay a vendor you created. K12 Stack checks all three.' }] },
        basis: [SOURCES.ownwork, SOURCES.gc2251021],
        options: held ? [] : [{ label: 'Release', primary: true, what: 'Payments go out and the ledger posts. This cannot be undone here.', when: 'the total and the run date are what you expect.',
          run: () => act('release_payment_run', { p_run: r.id }, 'Released: payments go out and the ledger posts') }],
      });
    });
  },

  // BF-12, 0607: what each vendor was paid in a calendar year, what the IRS's rules say about it, and the 1099 files.
  async 'Payments by year'() {
    const yrs = [0, 1, 2].map(n => +todayIso().slice(0, 4) - n); payYear = payYear || yrs[0];
    const { paged } = await import('../paged.js'), N = await import('../numbers.js');
    let v; try { v = await rpc('vendor_tax_forms', { p_year: payYear }); } catch (e) { main().innerHTML = head('Payments by year') + problem(e); return; }
    const S = v.states, order = ['Needs a tax number', 'Ready', 'Not reported', 'Left out', 'No limit loaded'].filter(k => S[k]), tone = { Ready: 'ok', 'Needs a tax number': 'warn' };
    main().innerHTML = head('Payments to vendors by calendar year', 'Released payments that were not voided, by the date paid. Services, rents, legal and medical payments are counted toward a 1099; goods and card payments are not.',
        v.limit ? '<button class="primary" id="nec">Make the 1099-NEC file</button> <button id="misc">1099-MISC file</button> <button class="ghost" id="objs">What counts</button>' : '') +
      tabs(yrs.map(String), String(payYear)) +
      (v.limit ? `<p class="small muted">Reported from ${money(v.limit)} a year. Source: ${esc(v.source)}. Which object codes count is a starting list for your accountant to confirm.</p>` : `<div class="notice">The IRS amount for ${payYear} is not loaded here, so nothing is marked and no file is made. The totals are still right.</div>`) +
      kpis([{ label: 'Paid to vendors', value: money(v.sums.paid) }, { label: '1099-NEC', value: money(v.sums.nec) }, { label: 'Rents and medical', value: money(+v.sums.rent + +v.sums.medical) }, { label: 'Need a tax number', value: num(S['Needs a tax number'] || 0), tone: S['Needs a tax number'] ? 'warn' : 'ok' }]) +
      card('', '<div class="pad" id="vy"></div>') +
      (v.files.length ? card('Files made', table(v.files, [{ h: 'File', k: 'name' }, { h: 'Forms', num: true, v: f => num(f.lines) }, { h: 'Total', num: true, v: f => money(f.total, true) }, { h: 'Made', v: f => `${f.by || ''}, ${when(f.at)}` }], { search: false, download: false })) : '');
    bind('.tabs button', 'click', (e, b) => { payYear = +b.dataset.tab; pages['Payments by year'](); });
    paged($('#vy'), { placeholder: 'Find a vendor', show: [{ value: '', label: 'All' }, ...order.map(k => ({ value: k, label: `${k} (${num(S[k])})` }))], empty: `No payments were released in ${payYear}.`,
      load: ({ q, offset, show }) => rpc('vendor_tax_forms', { p_year: payYear, p_state: show || null, p_q: q || null, p_offset: offset }),
      cols: [{ h: 'Vendor', html: r => `<b>${esc(r.name)}</b> <span class="muted">${esc(r.vendor_key)}</span>${r.why ? `<div class="small muted">${esc(r.why)}</div>` : ''}` }, { h: 'W-9', html: r => `${esc(r.classification || 'Not recorded')}${r.tin ? `<div class="small muted">ending ${esc(r.tin)}</div>` : ''}` },
        { h: 'Paid', num: true, html: r => `<button class="linkbtn" data-pays="${esc(r.vendor_key)}">${money(r.paid, true)}</button>` }, { h: '1099-NEC', num: true, v: r => +r.nec ? money(r.nec, true) : '' }, { h: '1099-MISC', num: true, v: r => +r.rent + +r.medical ? money(+r.rent + +r.medical, true) : '' },
        { h: '', html: r => pill(r.state, tone[r.state] || '') }, { h: '', html: r => v.limit ? `${r.state === 'Needs a tax number' ? `<button class="primary sm" data-num="${esc(r.vendor_key)}">Tax ID and address</button> ` : ''}<button class="ghost sm" data-ch="${esc(r.vendor_key)}">${r.choice ? 'Change' : r.state === 'Not reported' ? 'Report it' : 'Leave out'}</button>` : '' }],
      ready: (box, x) => { const each = (q, f) => box.querySelectorAll(q).forEach(b => b.addEventListener('click', () => f(x.rows.find(r => r.vendor_key === Object.values(b.dataset)[0]))));
        each('[data-num]', r => N.numbersDialog('vendor', r.vendor_key, r.name));
        each('[data-ch]', r => formDialog(`${r.name}: 1099 for ${payYear}`, [{ name: 'c', label: 'What to do', type: 'select', value: r.choice || (r.state === 'Not reported' ? 'Report' : 'Leave out'), options: [{ value: 'Report', label: 'Report it' }, { value: 'Leave out', label: 'Leave it out' }, { value: '', label: 'Follow the rules' }] }, { name: 'why', label: 'Why', full: true, value: r.choice ? r.why : '' }], 'Save',
          f => act('choose_vendor_tax_form', { p_vendor_key: r.vendor_key, p_year: payYear, p_choice: f.c, p_reason: f.why }, 'Saved')));
        each('[data-pays]', async r => { const R = await records(['vendor']), id = R.$list('vendor').find(k => k.key === r.vendor_key)?.id;
          const ps = await sel('payments', 'id,number,paid_on,amount,method,invoice,run', q => q.eq('vendor', id).eq('status', 'Issued').gte('paid_on', `${payYear}-01-01`).lte('paid_on', `${payYear}-12-31`).order('paid_on'));
          openDialog(`${r.name}: payments in ${payYear}`, table(ps, [{ h: 'Number', k: 'number' }, { h: 'Paid', v: p => day(p.paid_on) }, { h: 'How', k: 'method' }, { h: 'Invoice', k: 'invoice' }, { h: 'Run', k: 'run' }, { h: 'Amount', num: true, v: p => money(p.amount, true) }], { search: false })); }); } });
    // The server makes the next 100 vendors not in a part yet, and remembers who is in which.
    const file = (form, part = null) => async () => { const r = await N.makeFile('make_1099_file', { p_year: payYear, p_form: form, p_part: part }, `The 1099-${form} file`);
      if (r?.pick) { openDialog(`The 1099-${form} files`, `<p>${esc(r.reason)}</p><p>${[...Array(+r.parts)].map((_, i) => `<button class="ghost" data-part="${i + 1}">Part ${i + 1}</button>`).join(' ')}</p>`); each1(form); }
      else if (+r?.more) { $('#dlg .dlgbody')?.insertAdjacentHTML('beforeend', `<p><button class="primary" id="nextpart">Make the next part, ${num(r.more)} more to go</button></p>`); $('#nextpart')?.addEventListener('click', file(form)); } };
    const each1 = form => document.querySelectorAll('#dlg [data-part]').forEach(b => b.addEventListener('click', file(form, +b.dataset.part)));
    bind('#nec', 'click', file('NEC')); bind('#misc', 'click', file('MISC'));
    bind('#objs', 'click', async () => { const BOX = { NEC: 'Services, 1099-NEC', LEGAL: 'Legal fees, 1099-NEC, corporations too', RENT: 'Rents, 1099-MISC', MEDICAL: 'Medical, 1099-MISC, corporations too' }, l = await rpc('tax_form_object_list');
      openDialog('What counts toward a 1099', table(l.rows, [{ h: 'Object code', k: 'object' }, { h: 'Goes in', v: r => BOX[r.box] }, { h: '', html: r => r.ours ? pill('Your district\'s choice', '') : '<span class="small muted">Starting list</span>' }, { h: '', html: r => `<button class="ghost sm" data-off="${esc(r.object)}">Take off</button>` }], { search: false, download: false }) +
        '<p class="pad"><button class="primary sm" id="addobj">Add an object code</button></p>');
      bind('[data-off]', 'click', (e, b) => act('set_tax_form_object', { p_object: b.dataset.off, p_box: '' }, 'Taken off the list'));
      bind('#addobj', 'click', () => formDialog('Add an object code', [{ name: 'o', label: 'Object code', required: true, placeholder: '6219' }, { name: 'b', label: 'Goes in', type: 'select', options: Object.entries(BOX).map(([value, label]) => ({ value, label })) }], 'Add', f => act('set_tax_form_object', { p_object: f.o.trim(), p_box: f.b }, 'Added'))); });
  },

  // BF-15: purchasing cards and travel. Rates are the district's settings; no policy is cited because DEE(LOCAL)
  // has not been supplied. The holder or traveler never approves their own; the server checks it.
  async 'Cards and travel'() {
    const [cards, stmts, lines, trips, reports, elines, R, P, people, rates] = await Promise.all([
      soft(sel('purchasing_cards', '*', q => q.order('id')), []), soft(sel('card_statements', '*', q => q.order('imported_at', { ascending: false })), []),
      soft(sel('card_lines', '*', q => q.order('line')), []), soft(sel('travel_requests', '*', q => q.order('created_at', { ascending: false })), []),
      soft(sel('expense_reports', '*', q => q.order('created_at', { ascending: false })), []), soft(sel('expense_lines', '*', q => q.order('line')), []),
      records(['vendor', 'account_code']), peopleNames(), soft(sel('people', 'id,full_name', q => q.eq('active', true).order('full_name')), []),
      soft(sel('settings', 'key,value', q => q.in('key', ['travel_mileage_rate', 'travel_per_diem_day'])), [])]);
    const rate = k => { const v = rates.find(x => x.key === k)?.value; return v == null ? 'not set' : money(+v, true); };
    const accts = R.$list('account_code').map(a => ({ value: a.key, label: `${a.key} ${a.name}` }));
    const card4 = id => { const c = cards.find(x => x.id === id); return c ? `${esc(c.id)} ending ${esc(c.last4)}` : esc(id); };
    main().innerHTML = head('Cards and travel', 'Purchasing card statements are coded by the cardholder with a receipt and approved by someone else; each account becomes an invoice to the bank. Travel is approved by the traveler\'s supervisor, and the expense report is reimbursed in a payment run.',
        '<button class="ghost" id="trip">Request travel</button> <button class="ghost" id="er">Start an expense report</button> <button class="primary" id="imp">Import a statement</button>') +
      card('Card statements', table(stmts, [{ h: 'Statement', html: x => `<b>${esc(x.id)}</b> <span class="muted small">${card4(x.card)}</span>` },
        { h: 'Holder', v: x => P[cards.find(c => c.id === x.card)?.holder] || '' }, { h: 'Period ending', v: x => day(x.period_end) },
        { h: 'Lines', num: true, v: x => num(lines.filter(l => l.statement === x.id).length) },
        { h: 'Coded', num: true, v: x => num(lines.filter(l => l.statement === x.id && l.account).length) },
        { h: 'Total', num: true, v: x => money(lines.filter(l => l.statement === x.id).reduce((t, l) => t + +l.amount, 0), true) },
        { h: '', html: x => status(x.status) }, { h: '', html: x => `<button class="ghost sm" data-cs="${esc(x.id)}">Open</button>` }],
        { empty: 'No statements yet. Import the bank\'s file when it arrives.' }) +
        `<p class="pad muted small">${cards.map(c => `${card4(c.id)}: ${esc(P[c.holder] || '')}${c.card_limit ? `, limit ${money(c.card_limit)}` : ''}`).join(' · ') || 'No cards issued.'}</p>
        <p class="pad"><button class="ghost sm" id="issue">Issue a card</button></p>`) +
      card('Travel', table(trips, [{ h: 'Trip', html: t => `<b>${esc(t.id)}</b> ${esc(t.purpose)}<div class="muted small">${esc(t.destination)}, ${day(t.starts)} to ${day(t.ends)}</div>` },
        { h: 'Traveler', v: t => P[t.traveler] || '' }, { h: 'Estimate', num: true, v: t => money(t.estimate, true) }, { h: '', html: t => status(t.status) },
        { h: '', html: t => t.status === 'Requested' ? `<button class="ghost sm" data-tr="${esc(t.id)}">Decide</button>` : esc(P[t.decided_by] || '') }],
        { search: false, empty: 'No trips requested.' }) +
        table(reports, [{ h: 'Expense report', html: r => `<b>${esc(r.id)}</b>${r.travel ? ` <span class="muted small">for ${esc(r.travel)}</span>` : ''}<div class="muted small">${elines.filter(l => l.report === r.id).map(l => `${esc(l.kind)} ${money(l.amount, true)}`).join(' · ')}</div>` },
          { h: 'Traveler', v: r => P[r.traveler] || '' }, { h: 'Total', num: true, v: r => money(elines.filter(l => l.report === r.id).reduce((t, l) => t + +l.amount, 0), true) },
          { h: '', html: r => status(r.status) + (r.invoice ? ` <span class="muted small">${esc(r.invoice)}</span>` : '') },
          { h: '', html: r => ['Draft', 'Returned'].includes(r.status) ? `<button class="ghost sm" data-el="${esc(r.id)}">Add a line</button> <button class="ghost sm" data-es="${esc(r.id)}">Submit</button>`
              : r.status === 'Submitted' ? `<button class="ghost sm" data-ed="${esc(r.id)}">Decide</button>` : '' }], { search: false, empty: 'No expense reports.' }) +
        `<p class="pad muted small">The district's rates: mileage ${rate('travel_mileage_rate')} a mile, meals ${rate('travel_per_diem_day')} a day (Settings). A line at a rate that is not set cannot be claimed.</p>`);
    bind('#issue', 'click', () => formDialog('Issue a purchasing card', [{ name: 'i', label: 'Card name', required: true, placeholder: 'PC-MAINT-1' },
      { name: 'h', label: 'Cardholder', type: 'select', options: people.map(p => ({ value: p.id, label: p.full_name })) },
      { name: 'l', label: 'Last four digits', required: true, placeholder: '1111' }, { name: 'b', label: 'Bank (vendor)', type: 'select', options: R.$list('vendor').map(v => ({ value: v.key, label: v.name })) },
      { name: 'm', label: 'Limit', type: 'number', step: '0.01' }], 'Issue',
      d => act('issue_purchasing_card', { p_id: d.i, p_holder: d.h, p_last4: d.l, p_issuer_key: d.b, p_limit: d.m ? +d.m : null }, 'Card issued'), 'Only the last four digits are kept, never the card number.'));
    bind('#imp', 'click', () => formDialog('Import a card statement', [{ name: 'c', label: 'Card', type: 'select', options: cards.map(c => ({ value: c.id, label: `${c.id} ending ${c.last4}` })) },
      { name: 'e', label: 'Period ending', type: 'date', required: true }, { name: 'f', label: 'The bank\'s file (CSV: date, merchant, amount, description)', type: 'file', accept: '.csv,text/csv', required: true, full: true }], 'Import',
      async d => { try {
        const rows = (await d.f.text()).split(/\r?\n/).map(l => l.split(',').map(x => x.trim().replace(/^"|"$/g, ''))).filter(r => r.length >= 3 && !isNaN(parseFloat(r[2].replace(/[$\s]/g, ''))));
        await act('import_card_statement', { p_card: d.c, p_period_end: d.e, p_lines: rows.map(r => ({ posted_on: new Date(r[0]).toISOString().slice(0, 10), merchant: r[1], amount: parseFloat(r[2].replace(/[$\s]/g, '')), description: r[3] || '' })) },
          x => `${x.id}: ${x.lines} lines`);
      } catch (e) { toast(e.message, 'bad'); } }, 'A header row, or any row without a number in the third column, is skipped.'));
    bind('[data-cs]', 'click', (e, b) => { const x = stmts.find(s => s.id === b.dataset.cs), ls = lines.filter(l => l.statement === x.id), open = x.status === 'Imported';
      openDialog(`${x.id}: ${card4(x.card)}`, table(ls, [{ h: 'Date', v: l => day(l.posted_on) }, { h: 'Merchant', html: l => `${esc(l.merchant)}<div class="muted small">${esc(l.description || '')}</div>` },
          { h: 'Amount', num: true, v: l => money(l.amount, true) }, { h: 'Account', html: l => l.account ? `${esc(R.$key(l.account))}<div class="small">${esc(l.purpose || '')}</div>${l.no_receipt ? `<div class="muted small">No receipt: ${esc(l.no_receipt)}</div>` : ''}` : '<b>Not coded</b>' },
          { h: '', html: l => open ? `<button class="ghost sm" data-code="${l.line}">Code</button>` : esc(l.invoice || '') }], { search: false }) +
        `<p class="formactions">${open ? '<button class="primary" id="appr">Approve</button>' : `Approved by ${esc(P[x.approved_by] || '')} ${day(x.approved_at)}`}</p>`, dlg => {
        dlg.querySelectorAll('[data-code]').forEach(btn => btn.addEventListener('click', () => { const l = ls.find(y => String(y.line) === btn.dataset.code);
          formDialog(`${x.id} line ${l.line}: ${l.merchant}`, [{ name: 'a', label: 'Account', type: 'select', options: accts, value: R.$key(l.account) },
            { name: 'p', label: 'What it was for', required: true, full: true, value: l.purpose || '' },
            { name: 'r', label: 'Receipt', type: 'file', accept: 'image/*,application/pdf', capture: 'environment', full: true },
            { name: 'n', label: 'No receipt? Say why', full: true }], 'Save',
            async d => { try {
              if (d.r && d.r.size) await fileDocument(d.r, { title: `Receipt, ${l.merchant}`, kind: 'receipt', links: [{ kind: 'card_line', id: `${x.id}-${l.line}` }] });
              await act('code_card_line', { p_statement: x.id, p_line: l.line, p_account_key: d.a, p_purpose: d.p, p_no_receipt: d.n || null }, 'Coded');
            } catch (err) { toast(err.message, 'bad'); } }); }));
        dlg.querySelector('#appr')?.addEventListener('click', () => act('approve_card_statement', { p_statement: x.id }, r => `Approved: ${r.invoices} invoices to the bank, ${money(r.total, true)}`));
      }); });
    bind('#trip', 'click', () => formDialog('Request travel', [{ name: 'p', label: 'Purpose', required: true, full: true }, { name: 'd', label: 'Destination', required: true },
      { name: 's', label: 'Leaving', type: 'date', required: true }, { name: 'e', label: 'Back', type: 'date', required: true }, { name: 'm', label: 'Estimated cost', type: 'number', step: '0.01', required: true },
      { name: 'a', label: 'Paid from', type: 'select', options: accts }], 'Request',
      d => act('request_travel', { p_purpose: d.p, p_destination: d.d, p_starts: d.s, p_ends: d.e, p_estimate: +d.m, p_account_key: d.a }, x => `${x.id} sent for approval`), 'Your supervisor or Accounts Payable approves it.'));
    bind('#er', 'click', () => formDialog('Start an expense report', [{ name: 't', label: 'For an approved trip', type: 'select', options: [{ value: '', label: 'No trip' }, ...trips.filter(t => t.status === 'Approved').map(t => ({ value: t.id, label: `${t.id} ${t.purpose}` }))] },
      { name: 'a', label: 'Paid from (when there is no trip)', type: 'select', options: accts }], 'Start',
      d => act('start_expense_report', { p_travel: d.t || null, p_account_key: d.t ? null : d.a }, x => `${x.id} started`)));
    bind('[data-el]', 'click', (e, b) => formDialog(`${b.dataset.el}: add a line`, [{ name: 'k', label: 'Kind', type: 'select', options: ['Mileage', 'Per diem', 'Lodging', 'Registration', 'Other'] },
      { name: 'd', label: 'Date', type: 'date', required: true }, { name: 'q', label: 'Miles or days (mileage and per diem)', type: 'number', step: '0.01' },
      { name: 'm', label: 'Amount (everything else)', type: 'number', step: '0.01' }, { name: 'w', label: 'Description', required: true, full: true }], 'Add',
      d => act('add_expense_line', { p_report: b.dataset.el, p_kind: d.k, p_on: d.d, p_quantity: d.q ? +d.q : null, p_amount: d.m ? +d.m : null, p_description: d.w }, x => `Added ${money(x.amount, true)}`)));
    bind('[data-es]', 'click', (e, b) => act('submit_expense_report', { p_report: b.dataset.es }, x => `Submitted: ${money(x.total, true)}`));
    bind('[data-tr]', 'click', (e, b) => formDialog(`${b.dataset.tr}: decide`, [{ name: 'a', label: 'Decision', type: 'select', options: [{ value: 'yes', label: 'Approve' }, { value: 'no', label: 'Deny' }] },
      { name: 'n', label: 'Note (required to deny)', full: true }], 'Save', d => act('decide_travel', { p_id: b.dataset.tr, p_approve: d.a === 'yes', p_note: d.n || null }, x => x.status)));
    bind('[data-ed]', 'click', (e, b) => formDialog(`${b.dataset.ed}: decide`, [{ name: 'a', label: 'Decision', type: 'select', options: [{ value: 'yes', label: 'Approve for reimbursement' }, { value: 'no', label: 'Return to the traveler' }] },
      { name: 'n', label: 'Note (required to return)', full: true }], 'Save',
      d => act('decide_expense_report', { p_report: b.dataset.ed, p_approve: d.a === 'yes', p_note: d.n || null }, x => x.status === 'Approved' ? `Approved; ${x.invoice} waits for a payment run` : 'Returned')));
  },
};
export default pages;
