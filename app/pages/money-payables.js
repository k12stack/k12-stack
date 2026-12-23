// Business and Finance: accounts payable and payment runs. Split from money.js so no screen file grows past the size budget (app/tests/budget.test.mjs).
import { $, main, esc, money, num, day, when, sel, act, bind, status, pill, table, head, card, tabs, records, peopleNames, formDialog, decide, rpc, openDialog, explainBtn, kpis, byException, fileDocument, toast } from '../ui.js';
import { addPapers } from '../papers.js';
import { SOURCES, fromSetting } from '../sources.js';
import { LOOK, AP_OPEN, rules, amt, reason, soft } from './money.js';

let apTab = 'Needs action', payYear = null;

// UX-06: unpaid invoices by age, counted from the invoice date; each bucket explains itself.
const UNPAID = [...AP_OPEN, 'Ready to pay'];
const aging = rows => { const open = rows.filter(r => UNPAID.includes(r.status)), age = r => Math.floor((Date.now() - new Date(r.invoice_date + 'T12:00:00')) / 864e5);
  const B = [['0-30', 0, 30, '0 to 30 days'], ['31-60', 31, 60, '31 to 60 days'], ['61-90', 61, 90, '61 to 90 days'], ['over-90', 91, 1e6, 'Over 90 days']]
    .map(([k, lo, hi, label]) => { const x = open.filter(r => age(r) >= lo && age(r) <= hi); return { label, value: money(x.reduce((a, r) => a + +(r.pay_amount ?? r.amount), 0), true) + explainBtn('payables_aging', k), sub: `${x.length} invoice${x.length === 1 ? '' : 's'}`, tone: k === 'over-90' && x.length ? 'warn' : '' }; });
  return kpis(B); };
const apCols = (R, acts) => [{ h: 'Id', k: 'id' }, { h: 'Vendor', html: r => `<b>${esc(R.$name(r.vendor))}</b><div class="muted small">Invoice ${esc(r.invoice_no)} · ${day(r.invoice_date)}</div>` },
  { h: 'PO', v: r => r.po || (r.category ? `Non-PO: ${r.category}` : '') }, { h: 'Amount', num: true, v: r => money(r.amount, true) },
  { h: 'Status', html: r => status(r.status) }, { h: 'Why', html: r => `<span class="small">${esc(r.note || '')}</span>` }, { h: '', html: acts }];
const pages = {
  async 'Accounts payable'() {
    const [rows, R, pos, S] = await Promise.all([sel('invoices', '*', q => q.order('received', { ascending: false })), records(LOOK), sel('purchase_orders', '*'), rules()]);
    const T = ['Needs action', 'Ready to pay', 'Paid', 'All'];
    const shown = rows.filter(r => apTab === 'All' || (apTab === 'Needs action' ? AP_OPEN.includes(r.status) : r.status === apTab));
    const acts = r => ({
      'Ready for approval': `<button class="ghost sm" data-ap="${r.id}">Review</button>`,
      'Needs second approval': `<button class="ghost sm" data-ap="${r.id}">Review</button>`,
      'Match exception': `<button class="ghost sm" data-res="${r.id}">Review</button>`,
      'Possible duplicate': `<button class="ghost sm" data-res="${r.id}">Review</button>`,
      'Needs coding': `<button class="ghost sm" data-code="${r.id}">Code</button>`,
      'On hold': `<button class="ghost sm" data-rel="${r.id}">Release from hold</button>`,
    }[r.status] || '');
    main().innerHTML = head('Accounts payable', 'Three-way match (PO, receipt, invoice), duplicate detection, and approvals by limit. Invoices at or above the second-approval amount also need a chief.',
        '<button class="primary" id="enter">Enter invoice</button>') + aging(rows) + tabs(T, apTab) +
      (apTab === 'Needs action'   // UX-03: what needs a person expanded, everything settled collapsed below it
        ? byException(rows, r => AP_OPEN.includes(r.status), apCols(R, acts), { settledLabel: 'invoices ready to pay or paid', empty: 'Nothing waiting. Enter an invoice to see the match run.', search: true })
        : table(shown, apCols(R, acts), { empty: 'Nothing here.' }));
    bind('.tabs button', 'click', (e, b) => { apTab = b.dataset.tab; pages['Accounts payable'](); });
    const facts = r => { const days = amt(S.prompt_pay_days), due = days && r.received ? new Date(new Date(r.received).getTime() + days * 864e5) : null;
      const left = due ? Math.ceil((due - Date.now()) / 864e5) : null, po = pos.find(p => p.id === r.po);
      return { left, list: [['Invoice', `${esc(r.invoice_no)} · ${day(r.invoice_date)}`], ['Vendor', esc(R.$name(r.vendor))], ['Invoice amount', money(r.amount, true)],
        ['Purchase order', po ? `${esc(po.id)} · ${money(po.amount, true)}` : r.category ? `Non-PO: ${esc(r.category)}` : 'None'],
        ['Sales tax billed', +r.tax ? money(r.tax, true) : 'None'], ['Pay by', due ? `${day(due)} (${left >= 0 ? left + ' days left' : -left + ' days past'})` : 'Not set']] }; };
    const resolve = (r, how, ok) => act('resolve_invoice', { p_invoice: r.id, p_how: how, p_note: 'Resolved in the demo' }, x => x?.status ? `Now: ${x.status}` : ok);
    const hold = r => ({ label: 'Hold', what: 'Takes it out of the queue. Anyone who can resolve invoices can release it later.', when: 'a question has to be answered before anyone can decide.',
      run: () => reason(`${r.id}: put on hold`, 'What are you waiting for', why => act('resolve_invoice', { p_invoice: r.id, p_how: 'hold', p_note: why }, 'On hold')) });
    bind('[data-rel]', 'click', (e, b) => { const r = rows.find(x => x.id === b.dataset.rel);
      decide(`${r.id}: release from hold`, { facts: facts(r).list,
        rec: { verdict: 'Release when the question is answered', tone: 'ok', summary: 'It goes back through the match and the approvals as if it had just been entered.', reasons: [{ ok: null, text: `Held because: ${r.note || 'no reason recorded'}` }] },
        basis: [SOURCES.gc2251021, SOURCES.ownwork],
        options: [{ label: 'Release from hold', primary: true, what: 'Runs the match again and puts it back in the queue.', when: 'you have what you were waiting for.', run: () => act('release_invoice_hold', { p_invoice: r.id }, x => x?.status ? `Now: ${x.status}` : 'Released') }] }); });
    bind('[data-ap]', 'click', (e, b) => {
      const r = rows.find(x => x.id === b.dataset.ap), f = facts(r), second = r.status === 'Needs second approval', tax = +r.tax > 0;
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
      const r = rows.find(x => x.id === b.dataset.res), f = facts(r), dup = r.status === 'Possible duplicate';
      if (!dup && pos.find(p => p.id === r.po)?.lined) {   // 0379: the order's price for what this bill covers, not for the whole order
        const c = await soft(rpc('invoice_exception_card', { p_invoice: r.id }), null);
        if (c) f.list.splice(4, 0, ['Order price for what is billed', money(c.po_amount, true)]);
      }
      decide(`${r.id}: ${dup ? 'possible duplicate' : 'the invoice does not match'}`, {
        facts: f.list,
        rec: dup ? { verdict: 'Hold and compare', tone: 'warn', summary: 'Look at the earlier invoice before paying. Paying twice is harder to undo than paying a few days later.', reasons: [{ ok: false, text: r.note || 'Same vendor and a matching number or amount.' }] }
          : { verdict: 'Pay the purchase order price', tone: 'warn', summary: 'The purchase order is what the district approved. Paying more than it needs someone with authority to accept the difference.', reasons: [{ ok: false, text: r.note || 'The invoice differs from the purchase order or the receipt by more than the district allows.' }] },
        basis: [dup ? null : fromSetting(S.ap_match_tolerance, 'How far an invoice may differ before it stops'), SOURCES.gc2251021, SOURCES.ownwork],
        options: dup ? [{ label: 'Hold', primary: true, what: 'Keeps it out of payment until someone compares the two invoices.', when: 'you have not yet seen both invoices side by side.', run: () => resolve(r, 'hold', 'On hold') },
            { label: 'Not a duplicate', what: 'Sends it on to the match and approval.', when: 'you compared them and they are for different goods or periods.', run: () => resolve(r, 'not_duplicate', 'Released') }]
          : [{ label: 'Pay the purchase order price', primary: true, what: 'Pays what the district ordered. The vendor is short-paid the difference.', when: 'the vendor billed more than the agreed price.', run: () => resolve(r, 'pay_po_price', 'Resolved') },
            { label: 'Accept the difference', what: 'Pays the invoice amount. The reason is recorded and it still needs approval.', when: 'the difference is real and justified, such as freight the purchase order left out.', run: () => resolve(r, 'accept_variance', 'Resolved') }, hold(r)],
      });
    });
    bind('[data-code]', 'click', (e, b) => formDialog('Code a non-PO invoice', [
      { name: 'c', label: 'Category', type: 'select', options: ['Utilities', 'Refunds', 'Travel', 'Memberships', 'Legal services', 'Postage'] },
      { name: 'a', label: 'Account code', type: 'select', options: R.$list('account_code').map(a => ({ value: a.key, label: a.name })) }],
      'Save coding', d => act('code_invoice', { p_invoice: b.dataset.code, p_category: d.c, p_account_key: d.a }, 'Coded')));
    bind('#enter', 'click', () => formDialog('Enter an invoice', [
      { name: 'v', label: 'Vendor', type: 'select', options: R.$list('vendor').map(v => ({ value: v.key, label: v.name })) },
      { name: 'po', label: 'Purchase order', type: 'select', blank: '(non-PO invoice)', options: pos.filter(p => p.status !== 'Cancelled').map(p => ({ value: p.id, label: `${p.id} · ${R.$name(p.vendor)}` })) },
      { name: 'whole', label: 'If the order has lines', type: 'select', options: [{ value: '', label: 'Match the invoice line by line' }, { value: 'yes', label: 'Match its total only' }] },
      { name: 'n', label: 'Invoice number', required: true }, { name: 'dt', label: 'Invoice date', type: 'date', required: true, value: new Date().toISOString().slice(0, 10) },
      { name: 'm', label: 'Amount', type: 'number', step: '0.01', required: true }, { name: 'tax', label: 'Sales tax billed', type: 'number', step: '0.01', value: '0', help: 'Districts are exempt (Tax Code 151.309); tax billed is flagged.' },
      { name: 'c', label: 'Non-PO category', type: 'select', blank: '(PO invoice)', options: ['Utilities', 'Refunds', 'Travel', 'Memberships', 'Legal services', 'Postage'] },
      { name: 'a', label: 'Non-PO account', type: 'select', blank: '(PO invoice)', options: R.$list('account_code').map(a => ({ value: a.key, label: a.name })) }],
      'Enter and match', async d => pos.find(p => p.id === d.po)?.lined && !d.whole
        ? (await import('../order-lines.js')).billLines(d.po, () => pages['Accounts payable'](), { no: d.n, date: d.dt, amount: +d.m, tax: +d.tax || 0 })
        : act('enter_invoice', { p_vendor_key: d.v, p_invoice_no: d.n, p_invoice_date: d.dt, p_amount: +d.m, p_tax: +d.tax || 0, p_po: d.po || null, p_category: d.c || null, p_account_key: d.a || null },
        r => `${r.id}: ${r.status}${r.note ? ' — ' + r.note : ''}`), 'Accounts Payable staff enter invoices. The match runs as soon as you save.'));
  },

  async 'Payment runs'() {
    const [runs, inv, R, P, pays, BA] = await Promise.all([sel('payment_runs', '*', q => q.order('run_date', { ascending: false })), sel('invoices', 'id,vendor,invoice_no,pay_amount,amount,status'), records(['vendor']), peopleNames(),
      soft(sel('payments', '*', q => q.order('created_at', { ascending: false }).limit(300)), []), soft(records(['bank_account']), { $name: () => '' })]);
    const METHOD = { check: 'Check', ach: 'ACH', card: 'Card' }, invNo = Object.fromEntries(inv.map(i => [i.id, i.invoice_no]));
    const ready = inv.filter(i => i.status === 'Ready to pay');
    main().innerHTML = head('Payment runs', 'A run collects everything ready to pay. Release needs a second person: not whoever built the run, approved the invoices or created the vendor.',
        `<button class="primary" id="mk" ${ready.length ? '' : 'disabled'}>Build a run (${ready.length} ready)</button>`) +
      card('Ready to pay', table(ready, [{ h: 'Invoice', k: 'id' }, { h: 'Vendor', v: r => R.$name(r.vendor) }, { h: 'Number', k: 'invoice_no' }, { h: 'Pay', num: true, v: r => money(r.pay_amount ?? r.amount, true) }], { empty: 'Nothing is ready to pay. Approve invoices in Accounts payable.' })) +
      card('Runs', byException(runs, r => r.status === 'Draft', [{ h: 'Run', k: 'id' }, { h: 'Date', v: r => day(r.run_date) }, { h: 'Total', num: true, v: r => money(r.total, true) },
        { h: 'Built by', v: r => P[r.created_by] || '' }, { h: 'Released by', v: r => P[r.released_by] || '' }, { h: 'Status', html: r => status(r.status) },
        { h: '', html: r => r.status === 'Draft' ? `<button class="ghost sm" data-rel="${r.id}">Release</button>` : '' }],
        { settledLabel: 'released runs', empty: 'No run is waiting to be released.' })) +
      // BF-09: each payment, numbered from its bank account when its run was released.
      card('Payments', byException(pays, p => p.status === 'Voided' && !p.reissued_in && inv.find(i => i.id === p.invoice)?.status === 'Ready to pay', [
        { h: 'Number', html: p => `<b>${esc(String(p.number))}</b>`, num: true },
        { h: 'Vendor', v: p => R.$name(p.vendor) }, { h: 'Invoice', html: p => `${esc(invNo[p.invoice] || '')} <span class="muted small">${esc(p.invoice)}</span>` },
        { h: 'How', v: p => METHOD[p.method] || p.method }, { h: 'From', v: p => p.bank_account ? BA.$name(p.bank_account) : 'No bank account' },
        { h: 'Paid', v: p => day(p.paid_on) }, { h: 'Amount', num: true, v: p => money(p.amount, true) },
        { h: 'Status', html: p => p.status === 'Voided' ? `${pill('Voided', 'warn')} <span class="muted small">${esc(p.void_reason || '')}</span>` : status(p.status) },
        { h: '', html: p => p.status === 'Issued' ? `${p.method === 'check' ? `<button class="ghost sm" data-check="${p.id}">Print</button> ` : ''}<button class="ghost sm" data-void="${p.id}">Void</button>`
                          : !p.reissued_in && inv.find(i => i.id === p.invoice)?.status === 'Ready to pay' ? `<button class="ghost sm" data-reissue="${p.id}">Reissue</button>` : '' }],
        { settledLabel: 'payments issued, or voided and settled', empty: 'Nothing to reissue. A voided payment whose invoice is waiting to be paid shows here.' }),
        `<span class="muted small">Numbers run in order within each bank account. A voided number stays with the voided payment and is never used again.</span>`);
    bind('[data-void]', 'click', (e, b) => {
      const p = pays.find(x => x.id === b.dataset.void), run = runs.find(r => r.id === p.run);
      decide(`Void payment ${p.number}`, {
        facts: [['Vendor', esc(R.$name(p.vendor))], ['Invoice', esc(invNo[p.invoice] || p.invoice)], ['Amount', money(p.amount, true)], ['How', METHOD[p.method] || p.method],
                ['Paid', day(p.paid_on)], ['Released by', esc(P[run?.released_by] || '')]],
        rec: { verdict: 'Void only if the payment did not reach the vendor', tone: 'warn',
          summary: 'Voiding reverses the payment in the ledger, puts the invoice back as ready to pay, and reopens its purchase order if the payment closed it.',
          reasons: [{ ok: null, text: 'Whoever released the payment cannot void it. The server checks.' },
                    { ok: null, text: 'A payment the bank cleared on a signed reconciliation is not voided. Record a correcting entry instead; the server refuses the void and says so.' },
                    { ok: null, text: 'If this month is closed, the reversal goes into the first open month.' }] },
        basis: [SOURCES.ownwork],
        options: [{ label: 'Void the payment', primary: true, what: 'Reverses the payment and keeps its number on the record. The invoice can be paid again.', when: 'the check was lost, stopped or returned, or the ACH came back.',
          run: () => formDialog(`Void payment ${p.number}`, [{ name: 'why', label: 'Why it is being voided', required: true, full: true, placeholder: 'Check lost in the mail' }], 'Void',
            d => act('void_payment', { p_payment: p.id, p_reason: d.why }, r => `${p.id} voided. Invoice ${r.invoice} is ready to pay again.`),
            'The reason stays on the payment and on the reversing entry.') }],
      });
    });
    // BF-10a: a check to print on the district's stock. No signature and no MICR line: the routing and account numbers are not in the system.
    bind('[data-check]', 'click', async (e, b) => { const c = await rpc('check_for', { p_payment: b.dataset.check }); if (!c) return;
      openDialog(`Check ${c.number}`, `<div class="pad" id="chk"><div class="row"><b>${esc(c.district)}</b><span class="grow"></span><b>No. ${esc(c.number)}</b></div>
        <p class="muted small">${esc(c.bank || '')}</p><p>Date: ${day(c.date)}</p>
        <p>Pay to the order of <b>${esc(c.payee)}</b> <span class="grow"></span> <b>${money(c.amount, true)}</b></p><p>${esc(c.amount_words)}</p>
        <p class="small">Memo: ${esc(c.memo)}</p><p class="muted small">Signature: signed by the district's authorized signer. The bank line is printed by the district's check stock or printer.</p></div>
        <p class="pad"><button class="primary" id="prt">Print</button></p>`);
      bind('#prt', 'click', () => window.print()); });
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
          reasons: [{ ok: null, text: 'You cannot release a run you built, pay an invoice you approved, or pay a vendor you created. The server checks all three.' }] },
        basis: [SOURCES.ownwork, SOURCES.gc2251021],
        options: held ? [] : [{ label: 'Release', primary: true, what: 'Payments go out and the ledger posts. This cannot be undone here.', when: 'the total and the run date are what you expect.',
          run: () => act('release_payment_run', { p_run: r.id }, 'Released: payments go out and the ledger posts') }],
      });
    });
  },

  // BF-12: payments to vendors by calendar year. A worksheet only: no form, box, threshold or export until the IRS instructions are supplied.
  async 'Payments by year'() {
    const yrs = [0, 1, 2].map(n => new Date().getFullYear() - n); payYear = payYear || yrs[0];
    const rows = await soft(rpc('vendor_payments_by_year', { p_year: payYear }), []);
    main().innerHTML = head('Payments to vendors by calendar year', 'What the district paid each vendor in the calendar year: released payments that were not voided, by the date paid, with the tax classification from the vendor\'s W-9.') +
      tabs(yrs.map(String), String(payYear)) +
      `<p class="pad">${pill('Pause and confirm', 'warn')} Which vendors and payments are reportable, and the form, box and threshold, are unverified. This screen does not decide them and exports nothing. Basis: ${esc(SOURCES.irs1099.cite)}.</p>` +
      table(rows, [{ h: 'Vendor', html: r => `<b>${esc(r.vendor_name)}</b> <span class="muted">${esc(r.vendor_key)}</span>` },
        { h: 'Tax classification', v: r => r.tax_classification || '' }, { h: 'Tax id', v: r => r.tax_id_last4 ? `ending ${r.tax_id_last4}` : '' },
        { h: 'Payments', num: true, html: r => `<button class="linkbtn" data-pays="${esc(r.vendor)}">${num(r.payments)}</button>` },
        { h: 'Paid', num: true, html: r => `<button class="linkbtn" data-pays="${esc(r.vendor)}">${money(r.total, true)}</button>` },
        { h: 'By card', num: true, v: r => +r.card_total ? money(r.card_total, true) : '' },
        { h: 'Look at', html: r => r.flags ? `<span class="small">${esc(r.flags)}</span>` : '' }],
        { empty: `No payments were released in ${payYear}.` });
    bind('.tabs button', 'click', (e, b) => { payYear = +b.dataset.tab; pages['Payments by year'](); });
    bind('[data-pays]', 'click', async (e, b) => {
      const ps = await sel('payments', 'id,number,paid_on,amount,method,invoice,run', q => q.eq('vendor', b.dataset.pays).eq('status', 'Issued').gte('paid_on', `${payYear}-01-01`).lte('paid_on', `${payYear}-12-31`).order('paid_on'));
      openDialog(`${rows.find(r => r.vendor === b.dataset.pays)?.vendor_name || ''}: payments in ${payYear}`,
        table(ps, [{ h: 'Number', k: 'number' }, { h: 'Paid', v: p => day(p.paid_on) }, { h: 'How', k: 'method' }, { h: 'Invoice', k: 'invoice' }, { h: 'Run', k: 'run' }, { h: 'Amount', num: true, v: p => money(p.amount, true) }], { search: false }));
    });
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
