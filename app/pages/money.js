// Business Office (finance ERP) and Purchasing. Both read the same tables; the server decides who may do what.
import { main, esc, money, big, num, day, when, pct, sel, act, rpc, bind, toast, pill, status, bar, table, kpis, head, card, tabs,
         records, peopleNames, formDialog, closeDialog, sb, decide } from '../ui.js';
import { SOURCES, fromSetting } from '../sources.js';

const LOOK = ['vendor', 'account_code', 'contract', 'location', 'item'];
const fy = () => { const d = new Date(); return d.getMonth() >= 6 ? d.getFullYear() + 1 : d.getFullYear(); };   // FY ends June 30
const AP_OPEN = ['Needs coding', 'Waiting on receiving', 'Match exception', 'Possible duplicate', 'Ready for approval', 'Needs second approval', 'On hold'];
let apTab = 'Needs action', reqTab = 'All';
const CAPITAL = 'Construction pay application';   // paid through AP from bond funds, not the operating budget
const RULES = ['board_threshold', 'competitive_threshold', 'ap_second_approval', 'ap_match_tolerance', 'prompt_pay_days'];
/** The district's own settings behind Finance decisions, by key: { value, basis, label } */
const rules = async () => Object.fromEntries((await sel('settings', 'key,value,basis,label', q => q.in('key', RULES))).map(x => [x.key, x]));
const amt = s => s == null ? null : Number(typeof s.value === 'object' ? NaN : s.value);
const link = (page, html) => `<a href="#/business_office/${page}">${html}</a>`;
const exact = n => `<span title="${money(n, true)}">${big(n)}</span>`;

async function newRequisition(R) {
  const units = await sel('org_units', 'id,name,kind', q => q.eq('kind', 'department').order('name'));
  formDialog('New requisition', [
    { name: 't', label: 'What is it for', required: true, full: true, placeholder: 'HVAC filters for spring PM' },
    { name: 'd', label: 'Department', type: 'select', options: units.map(u => ({ value: u.id, label: u.name })), value: 'maintenance' },
    { name: 'a', label: 'Account code', type: 'select', options: R.$list('account_code').map(a => ({ value: a.key, label: a.name })) },
    { name: 'v', label: 'Vendor', type: 'select', options: R.$list('vendor').map(v => ({ value: v.key, label: v.name })) },
    { name: 'm', label: 'Amount', type: 'number', step: '0.01', min: 0.01, required: true }],
    'Submit', async d => {
      try {
        const { data, error } = await sb.rpc('submit_requisition', { p_title: d.t, p_department: d.d, p_account_key: d.a, p_vendor_key: d.v, p_amount: +d.m });
        if (error) throw new Error(error.message);
        if (!data.id) throw new Error(data.reason || 'Not allowed');
        closeDialog();
        toast(`${data.id}: ${data.status}${data.note ? ' — ' + data.note : ''}`, data.allowed ? 'ok' : 'bad');
        await pages.Requisitions();
      } catch (e) { toast(e.message, 'bad'); }
    }, 'Every request runs the contract, competitive-procurement and budget checks before anyone approves it.');
}

const pages = {
  async Overview() {
    const [budget, reqs, pos, inv, runs, contracts] = await Promise.all([
      sel('budget_status', '*', q => q.eq('fiscal_year', fy())), sel('requisitions', 'id,status,amount'), sel('purchase_orders', 'id,status,amount'),
      sel('invoices', 'id,status,amount,pay_amount,category'), sel('payment_runs', 'id,status,total,run_date', q => q.order('run_date', { ascending: false })),
      sel('contract_status', '*')]);
    const sum = (rows, f = r => r.amount) => rows.reduce((a, r) => a + +f(r), 0);
    const ops = budget.filter(b => !/^BOND/.test(b.key));
    const B = sum(ops, r => r.budget), E = sum(ops, r => r.encumbered), S = sum(ops, r => r.spent);
    const isCap = i => i.category === CAPITAL, notCap = i => !isCap(i);
    const apOpen = inv.filter(i => AP_OPEN.includes(i.status));
    const ready = inv.filter(i => i.status === 'Ready to pay');
    const pending = reqs.filter(r => r.status === 'Pending approval'), stopped = reqs.filter(r => /Stopped|Held/.test(r.status));
    main().innerHTML = head('Finance and Business Office overview', `Fiscal year ${fy() - 1}–${String(fy()).slice(2)} (July to June). Purchasing (Purchasing department) and the operating budget, payables and cash going out (Accounts Payable).`) +
      kpis([{ label: 'Requisitions waiting for approval', value: link('requisitions', pending.length), sub: money(sum(pending)), tone: pending.length ? 'warn' : '' },
            { label: 'Stopped or held by a check', value: link('requisitions', stopped.length), sub: 'contract, threshold or budget', tone: stopped.length ? 'bad' : '' },
            { label: 'Open purchase orders', value: link('purchase-orders', pos.filter(p => p.status === 'Issued').length), sub: money(sum(pos.filter(p => p.status === 'Issued'))) },
            { label: 'Contracts ending in 90 days', value: link('contracts', contracts.filter(c => c.state !== 'Active').length), tone: contracts.some(c => c.state !== 'Active') ? 'warn' : '' }]) +
      kpis([{ label: 'Operating budget', value: link('budget', exact(B)), sub: `${ops.length} accounts · ${money(B)}` },
            { label: 'Encumbered (open POs)', value: exact(E), sub: `${pct(E, B)}% of budget · ${money(E)}` },
            { label: 'Spent', value: exact(S), sub: `${pct(S, B)}% of budget · ${money(S)}` },
            { label: 'Available', value: exact(B - E - S), sub: `${money(B - E - S)} · budget less encumbrances and spending`, tone: 'ok' },
            { label: 'Operating invoices needing action', value: link('accounts-payable', apOpen.filter(notCap).length), sub: money(sum(apOpen.filter(notCap))), tone: apOpen.filter(notCap).length ? 'warn' : '' },
            { label: 'Construction pay applications needing action', value: link('accounts-payable', apOpen.filter(isCap).length), sub: `${money(sum(apOpen.filter(isCap)))} · bond funds`, tone: apOpen.filter(isCap).length ? 'warn' : '' },
            { label: 'Ready to pay', value: link('payment-runs', ready.length), sub: money(sum(ready, r => r.pay_amount ?? r.amount)) }]) +
      `<div class="cols">` + card('Budget by account', table(ops, [
          { h: 'Account', html: b => `<b>${esc(b.name)}</b>` }, { h: 'Budget', num: true, v: b => money(b.budget) },
          { h: 'Used', html: b => bar(+b.encumbered + +b.spent, b.budget) }, { h: 'Available', num: true, v: b => money(b.available) }])) +
      card('Accounts payable pipeline', table(AP_OPEN.concat(['Ready to pay', 'Paid']).map(s => ({ s, rows: inv.filter(i => i.status === s) })).filter(x => x.rows.length), [
          { h: 'Status', html: x => status(x.s) }, { h: 'Invoices', num: true, v: x => x.rows.length }, { h: 'Operating', num: true, v: x => money(sum(x.rows.filter(notCap))) },
          { h: 'Construction (bond)', num: true, v: x => money(sum(x.rows.filter(isCap))) }]) +
          `<p class="muted small" style="padding:0 16px 12px">Construction pay applications are paid through Accounts Payable from bond funds. They are not part of the operating budget above.</p>`) + `</div>` +
      `<div class="cols">` + card('Contracts by room left under the board limit', table(contracts.sort((a, b) => a.remaining / a.nte - b.remaining / b.nte).slice(0, 8), [
          { h: 'Contract', html: c => `<b>${esc(c.key)}</b> ${esc(c.what)}` }, { h: 'Vendor', k: 'vendor' },
          { h: 'Used', html: c => bar(c.used, c.nte) }, { h: 'Left', num: true, v: c => money(c.remaining) }, { h: '', html: c => status(c.state) }])) +
      card('Payment runs', table(runs.slice(0, 5), [{ h: 'Run', k: 'id' }, { h: 'Date', v: r => day(r.run_date) }, { h: 'Total', num: true, v: r => money(r.total, true) }, { h: '', html: r => status(r.status) }])) + `</div>`;
  },

  async Budget() {
    const [rows, ledger] = await Promise.all([sel('budget_status', '*', q => q.order('key')), sel('ledger', 'account,kind,amount')]);
    const years = [...new Set(rows.map(r => r.fiscal_year))].sort();
    main().innerHTML = head('Budget', 'Budget, encumbrances from open purchase orders, and spending, by account code. A requisition that would overspend an account stops at submission.',
        '<button class="primary" id="set">Set a budget</button>') +
      years.map(y => card(`Fiscal year ${y}`, table(rows.filter(r => r.fiscal_year === y), [
        { h: 'Account', html: b => `<b>${esc(b.name)}</b> <span class="muted">${esc(b.key)}</span>${b.is_grant ? ' ' + pill('Grant') : ''}` },
        { h: 'Budget', num: true, v: b => money(b.budget) }, { h: 'Encumbered', num: true, v: b => money(b.encumbered) }, { h: 'Spent', num: true, v: b => money(b.spent) },
        { h: 'Available', num: true, html: b => `<b>${money(b.available)}</b>` }, { h: '', html: b => bar(+b.encumbered + +b.spent, b.budget) }]))).join('') +
      `<p class="muted small">${ledger.length} ledger entries behind these numbers. See General ledger.</p>`;
    bind('#set', 'click', () => formDialog('Set an account budget', [
      { name: 'a', label: 'Account code key', required: true, placeholder: 'SUP' }, { name: 'm', label: 'Amount', type: 'number', required: true, step: '1' },
      { name: 'g', label: 'Grant account?', type: 'select', options: [{ value: 'false', label: 'No' }, { value: 'true', label: 'Yes: warn instead of stopping' }] }],
      'Save budget', d => act('set_budget', { p_account_key: d.a, p_amount: +d.m, p_is_grant: d.g === 'true' }, 'Budget saved'), 'The budget office (Director and above) sets budgets.'));
  },

  async Requisitions() {
    const [rows, R, P, S, budget] = await Promise.all([sel('requisitions', '*', q => q.order('created_at', { ascending: false })), records(LOOK), peopleNames(), rules(), sel('budget_status', '*', q => q.eq('fiscal_year', fy()))]);
    const T = ['All', 'Pending approval', 'PO issued', 'Stopped or held'];
    const shown = rows.filter(r => reqTab === 'All' || (reqTab === 'Stopped or held' ? /Stopped|Held/.test(r.status) : r.status === reqTab));
    main().innerHTML = head('Requisitions', 'Requests to buy. Each runs three checks in order: is there a contract with room left; would 12 months of spending with the vendor reach the district threshold in CH(LOCAL) or the state competitive threshold (Tex. Educ. Code § 44.031(a)); and is there budget.',
        '<button class="primary" id="new">New requisition</button>') + tabs(T, reqTab) +
      table(shown, [{ h: 'Id', k: 'id' }, { h: 'What', html: r => `<b>${esc(r.title)}</b><div class="muted small">${esc(R.$name(r.vendor))} · ${esc(R.$name(r.account))}</div>` },
        { h: 'Requested by', v: r => P[r.requested_by] || '' }, { h: 'Amount', num: true, v: r => money(r.amount) }, { h: 'Status', html: r => status(r.status) },
        { h: 'Check result', html: r => `<span class="small">${esc(r.note || '')}</span>` },
        { h: '', html: r => r.status === 'Pending approval' ? `<button class="ghost sm" data-ok="${r.id}">Review</button>` : '' }]);
    bind('.tabs button', 'click', (e, b) => { reqTab = b.dataset.tab; pages.Requisitions(); });
    bind('[data-ok]', 'click', (e, b) => {
      const r = rows.find(x => x.id === b.dataset.ok), line = budget.find(x => x.key === R.$key(r.account));
      const left = line ? +line.available - +r.amount : null, district = amt(S.board_threshold);
      decide(`${r.id}: ${r.title}`, {
        facts: [['Amount', money(r.amount, true)], ['Vendor', esc(R.$name(r.vendor))], ['Account', esc(R.$name(r.account))], ['Requested by', esc(P[r.requested_by] || '')],
          ['Budget left after this', left == null ? 'No budget line found' : money(left)], ['Contract', r.contract ? esc(R.$key(r.contract)) : 'None on file']],
        rec: left != null && left < 0
          ? { verdict: 'Do not approve yet', tone: 'bad', summary: 'The account would be overspent. Ask for a budget transfer first.', reasons: [{ ok: false, text: `${money(-left)} over what is available in ${R.$name(r.account)}.` }] }
          : { verdict: 'Approve', tone: 'ok', summary: 'It passed the contract, procurement and budget checks when it was submitted.',
              reasons: [{ ok: true, text: r.note || 'All three checks passed.' }, { ok: left != null, text: left == null ? 'No budget line was found for this account this year.' : `${money(left)} stays available in the account.` },
                { ok: null, text: 'Your own approval limit and the rule against approving your own request are checked when you approve.' }] },
        basis: [SOURCES.tec44031, fromSetting(S.board_threshold, district ? `District threshold ${money(district)}` : ''), SOURCES.ownwork],
        options: [{ label: 'Approve', primary: true, what: 'Issues the purchase order and reserves the budget.', when: 'the purchase is needed and the facts above are right.',
          run: () => act('approve_requisition', { p_req: r.id }, x => `${x.po || 'PO'} issued`) }],
      });
    });
    bind('#new', 'click', () => newRequisition(R));
  },

  async 'Purchase orders'() {
    const [rows, R, P] = await Promise.all([sel('purchase_orders', '*', q => q.order('issued_at', { ascending: false })), records(LOOK), peopleNames()]);
    main().innerHTML = head('Purchase orders', 'Approving a requisition issues the PO and encumbers the budget. Receiving is done by the requesting department, never by the approver.') +
      kpis([{ label: 'Issued, not received', value: rows.filter(r => r.status === 'Issued').length }, { label: 'Received', value: rows.filter(r => r.status === 'Received').length },
            { label: 'Open value', value: big(rows.filter(r => r.status === 'Issued').reduce((a, r) => a + +r.amount, 0)) }]) +
      table(rows, [{ h: 'PO', k: 'id' }, { h: 'Vendor', v: r => R.$name(r.vendor) }, { h: 'Account', v: r => R.$name(r.account) },
        { h: 'Contract', v: r => R.$key(r.contract) }, { h: 'Amount', num: true, v: r => money(r.amount, true) }, { h: 'Issued', v: r => day(r.issued_at) },
        { h: 'Approved by', v: r => P[r.issued_by] || '' }, { h: 'Status', html: r => status(r.status) },
        { h: '', html: r => r.status === 'Issued' ? `<button class="ghost sm" data-rcv="${r.id}">Receive</button>` : r.received_at ? `<span class="small muted">${day(r.received_at)}</span>` : '' }]);
    bind('[data-rcv]', 'click', (e, b) => act('receive_po', { p_po: b.dataset.rcv, p_note: 'Received in the demo' }, 'Received; Accounts Payable can match the invoice'));
  },

  async 'Accounts payable'() {
    const [rows, R, pos, S] = await Promise.all([sel('invoices', '*', q => q.order('received', { ascending: false })), records(LOOK), sel('purchase_orders', 'id,vendor,status,amount'), rules()]);
    const T = ['Needs action', 'Ready to pay', 'Paid', 'All'];
    const shown = rows.filter(r => apTab === 'All' || (apTab === 'Needs action' ? AP_OPEN.includes(r.status) : r.status === apTab));
    const acts = r => ({
      'Ready for approval': `<button class="ghost sm" data-ap="${r.id}">Review</button>`,
      'Needs second approval': `<button class="ghost sm" data-ap="${r.id}">Review</button>`,
      'Match exception': `<button class="ghost sm" data-res="${r.id}">Review</button>`,
      'Possible duplicate': `<button class="ghost sm" data-res="${r.id}">Review</button>`,
      'Needs coding': `<button class="ghost sm" data-code="${r.id}">Code</button>`,
    }[r.status] || '');
    main().innerHTML = head('Accounts payable', 'Three-way match (PO, receipt, invoice), duplicate detection, and approvals by limit. Invoices at or above the second-approval amount also need a chief.',
        '<button class="primary" id="enter">Enter invoice</button>') + tabs(T, apTab) +
      table(shown, [{ h: 'Id', k: 'id' }, { h: 'Vendor', html: r => `<b>${esc(R.$name(r.vendor))}</b><div class="muted small">Invoice ${esc(r.invoice_no)} · ${day(r.invoice_date)}</div>` },
        { h: 'PO', v: r => r.po || (r.category ? `Non-PO: ${r.category}` : '') }, { h: 'Amount', num: true, v: r => money(r.amount, true) },
        { h: 'Status', html: r => status(r.status) }, { h: 'Why', html: r => `<span class="small">${esc(r.note || '')}</span>` }, { h: '', html: acts }],
        { empty: apTab === 'Needs action' ? 'Nothing waiting. Enter an invoice to see the match run.' : 'Nothing here.' });
    bind('.tabs button', 'click', (e, b) => { apTab = b.dataset.tab; pages['Accounts payable'](); });
    const facts = r => { const days = amt(S.prompt_pay_days), due = days && r.received ? new Date(new Date(r.received).getTime() + days * 864e5) : null;
      const left = due ? Math.ceil((due - Date.now()) / 864e5) : null, po = pos.find(p => p.id === r.po);
      return { left, list: [['Invoice', `${esc(r.invoice_no)} · ${day(r.invoice_date)}`], ['Vendor', esc(R.$name(r.vendor))], ['Invoice amount', money(r.amount, true)],
        ['Purchase order', po ? `${esc(po.id)} · ${money(po.amount, true)}` : r.category ? `Non-PO: ${esc(r.category)}` : 'None'],
        ['Sales tax billed', +r.tax ? money(r.tax, true) : 'None'], ['Pay by', due ? `${day(due)} (${left >= 0 ? left + ' days left' : -left + ' days past'})` : 'Not set']] }; };
    const resolve = (r, how, ok) => act('resolve_invoice', { p_invoice: r.id, p_how: how, p_note: 'Resolved in the demo' }, x => x?.status ? `Now: ${x.status}` : ok);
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
          when: 'the goods or services were received and the amount is right.', run: () => act('approve_invoice', { p_invoice: r.id }, x => x?.status ? `Now: ${x.status}` : 'Approved') }],
      });
    });
    bind('[data-res]', 'click', (e, b) => {
      const r = rows.find(x => x.id === b.dataset.res), f = facts(r), dup = r.status === 'Possible duplicate';
      decide(`${r.id}: ${dup ? 'possible duplicate' : 'the invoice does not match'}`, {
        facts: f.list,
        rec: dup ? { verdict: 'Hold and compare', tone: 'warn', summary: 'Look at the earlier invoice before paying. Paying twice is harder to undo than paying a few days later.', reasons: [{ ok: false, text: r.note || 'Same vendor and a matching number or amount.' }] }
          : { verdict: 'Pay the purchase order price', tone: 'warn', summary: 'The purchase order is what the district approved. Paying more than it needs someone with authority to accept the difference.', reasons: [{ ok: false, text: r.note || 'The invoice differs from the purchase order or the receipt by more than the district allows.' }] },
        basis: [dup ? null : fromSetting(S.ap_match_tolerance, 'How far an invoice may differ before it stops'), SOURCES.gc2251021, SOURCES.ownwork],
        options: dup ? [{ label: 'Hold', primary: true, what: 'Keeps it out of payment until someone compares the two invoices.', when: 'you have not yet seen both invoices side by side.', run: () => resolve(r, 'hold', 'On hold') },
            { label: 'Not a duplicate', what: 'Sends it on to the match and approval.', when: 'you compared them and they are for different goods or periods.', run: () => resolve(r, 'not_duplicate', 'Released') }]
          : [{ label: 'Pay the purchase order price', primary: true, what: 'Pays what the district ordered. The vendor is short-paid the difference.', when: 'the vendor billed more than the agreed price.', run: () => resolve(r, 'pay_po_price', 'Resolved') },
            { label: 'Accept the difference', what: 'Pays the invoice amount. The reason is recorded and it still needs approval.', when: 'the difference is real and justified, such as freight the purchase order left out.', run: () => resolve(r, 'accept_variance', 'Resolved') }],
      });
    });
    bind('[data-code]', 'click', (e, b) => formDialog('Code a non-PO invoice', [
      { name: 'c', label: 'Category', type: 'select', options: ['Utilities', 'Refunds', 'Travel', 'Memberships', 'Legal services', 'Postage'] },
      { name: 'a', label: 'Account code', type: 'select', options: R.$list('account_code').map(a => ({ value: a.key, label: a.name })) }],
      'Save coding', d => act('code_invoice', { p_invoice: b.dataset.code, p_category: d.c, p_account_key: d.a }, 'Coded')));
    bind('#enter', 'click', () => formDialog('Enter an invoice', [
      { name: 'v', label: 'Vendor', type: 'select', options: R.$list('vendor').map(v => ({ value: v.key, label: v.name })) },
      { name: 'po', label: 'Purchase order', type: 'select', blank: '(non-PO invoice)', options: pos.filter(p => p.status !== 'Cancelled').map(p => ({ value: p.id, label: `${p.id} · ${R.$name(p.vendor)}` })) },
      { name: 'n', label: 'Invoice number', required: true }, { name: 'dt', label: 'Invoice date', type: 'date', required: true, value: new Date().toISOString().slice(0, 10) },
      { name: 'm', label: 'Amount', type: 'number', step: '0.01', required: true }, { name: 'tax', label: 'Sales tax billed', type: 'number', step: '0.01', value: '0', help: 'Districts are exempt (Tax Code 151.309); tax billed is flagged.' },
      { name: 'c', label: 'Non-PO category', type: 'select', blank: '(PO invoice)', options: ['Utilities', 'Refunds', 'Travel', 'Memberships', 'Legal services', 'Postage'] },
      { name: 'a', label: 'Non-PO account', type: 'select', blank: '(PO invoice)', options: R.$list('account_code').map(a => ({ value: a.key, label: a.name })) }],
      'Enter and match', d => act('enter_invoice', { p_vendor_key: d.v, p_invoice_no: d.n, p_invoice_date: d.dt, p_amount: +d.m, p_tax: +d.tax || 0, p_po: d.po || null, p_category: d.c || null, p_account_key: d.a || null },
        r => `${r.id}: ${r.status}${r.note ? ' — ' + r.note : ''}`), 'Accounts Payable staff enter invoices. The match runs as soon as you save.'));
  },

  async 'Payment runs'() {
    const [runs, inv, R, P] = await Promise.all([sel('payment_runs', '*', q => q.order('run_date', { ascending: false })), sel('invoices', 'id,vendor,invoice_no,pay_amount,amount,status'), records(['vendor']), peopleNames()]);
    const ready = inv.filter(i => i.status === 'Ready to pay');
    main().innerHTML = head('Payment runs', 'A run collects everything ready to pay. Release needs a second person: not whoever built the run, approved the invoices or created the vendor.',
        `<button class="primary" id="mk" ${ready.length ? '' : 'disabled'}>Build a run (${ready.length} ready)</button>`) +
      card('Ready to pay', table(ready, [{ h: 'Invoice', k: 'id' }, { h: 'Vendor', v: r => R.$name(r.vendor) }, { h: 'Number', k: 'invoice_no' }, { h: 'Pay', num: true, v: r => money(r.pay_amount ?? r.amount, true) }], { empty: 'Nothing is ready to pay. Approve invoices in Accounts payable.' })) +
      card('Runs', table(runs, [{ h: 'Run', k: 'id' }, { h: 'Date', v: r => day(r.run_date) }, { h: 'Total', num: true, v: r => money(r.total, true) },
        { h: 'Built by', v: r => P[r.created_by] || '' }, { h: 'Released by', v: r => P[r.released_by] || '' }, { h: 'Status', html: r => status(r.status) },
        { h: '', html: r => r.status === 'Draft' ? `<button class="ghost sm" data-rel="${r.id}">Release</button>` : '' }]));
    bind('#mk', 'click', () => act('create_payment_run', {}, r => `${r.id || 'Run'} built`));
    bind('[data-rel]', 'click', (e, b) => {
      const r = runs.find(x => x.id === b.dataset.rel);
      decide(`${r.id}: release payments`, {
        facts: [['Total', money(r.total, true)], ['Run date', day(r.run_date)], ['Built by', esc(P[r.created_by] || '')]],
        rec: { verdict: 'Release if you did not build it', tone: 'ok', summary: 'Every invoice in the run was matched and approved before it got here. Your job is to be the second person.',
          reasons: [{ ok: null, text: 'You cannot release a run you built, pay an invoice you approved, or pay a vendor you created. The server checks all three.' }] },
        basis: [SOURCES.ownwork, SOURCES.gc2251021],
        options: [{ label: 'Release', primary: true, what: 'Payments go out and the ledger posts. This cannot be undone here.', when: 'the total and the run date are what you expect.',
          run: () => act('release_payment_run', { p_run: r.id }, 'Released: payments go out and the ledger posts') }],
      });
    });
  },

  async 'General ledger'() {
    const [rows, R] = await Promise.all([sel('ledger', '*', q => q.order('id', { ascending: false }).limit(300)), records(['account_code'])]);
    main().innerHTML = head('General ledger', 'Every encumbrance, liquidation and expense, posted by events from Purchasing and Accounts payable. Nothing here is typed in by hand.') +
      table(rows, [{ h: '#', k: 'id', num: true }, { h: 'When', v: r => when(r.created_at) }, { h: 'Account', v: r => R.$name(r.account) }, { h: 'FY', k: 'fiscal_year' },
        { h: 'Kind', html: r => pill(r.kind, r.kind === 'expense' ? 'ok' : r.kind === 'encumbrance' ? 'warn' : '') }, { h: 'Amount', num: true, v: r => money(r.amount, true) }, { h: 'Source', k: 'source' }]);
  },

  async Vendors() {
    const rows = await sel('vendor_status', '*', q => q.order('name'));
    main().innerHTML = head('Vendors', 'Compliance on file and twelve months of orders. Spending that would reach the district threshold (CH(LOCAL)) or the state competitive threshold (Tex. Educ. Code § 44.031(a)) without a contract holds the requisition.',
        '<button class="primary" id="add">Add vendor</button>') +
      table(rows, [{ h: 'Vendor', html: v => `<b>${esc(v.name)}</b> <span class="muted">${esc(v.key)}</span>` }, { h: 'How we buy', k: 'basis' },
        { h: 'W-9', html: v => v.w9_on_file ? pill('On file', 'ok') : pill('Missing', 'bad') }, { h: 'CIQ', html: v => v.ciq_on_file ? pill('On file', 'ok') : pill('Missing', 'warn') },
        { h: 'Contracts', k: 'active_contracts', num: true }, { h: 'POs, 12 months', num: true, v: v => money(v.po_12mo) }, { h: '', html: v => v.exempt ? pill('Exempt') : '' }]);
    bind('#add', 'click', () => formDialog('Add a vendor', [
      { name: 'k', label: 'Vendor number', required: true, placeholder: 'V-ACME' }, { name: 'n', label: 'Name', required: true },
      { name: 'w9', label: 'W-9 on file', type: 'select', options: [{ value: 'true', label: 'Yes' }, { value: 'false', label: 'No' }] },
      { name: 'ciq', label: 'Conflict of interest questionnaire', type: 'select', options: [{ value: 'true', label: 'On file' }, { value: 'false', label: 'Not on file' }] },
      { name: 'b', label: 'How the district buys from them', value: 'Cooperative contract', full: true }],
      'Save vendor', d => act('save_vendor', { p_key: d.k, p_name: d.n, p_w9: d.w9 === 'true', p_ciq: d.ciq === 'true', p_basis: d.b }, 'Vendor saved')));
  },

  async Contracts() {
    const [rows, R] = await Promise.all([sel('contract_status', '*', q => q.order('ends')), records(['vendor'])]);
    main().innerHTML = head('Contracts', 'Board-approved limits and terms. A requisition under a contract is checked against what is left, and stops if it would go over or the contract has ended.',
        '<button class="primary" id="add">Add contract</button>') +
      table(rows, [{ h: 'Contract', html: c => `<b>${esc(c.key)}</b><div class="small">${esc(c.what)}</div>` }, { h: 'Vendor', k: 'vendor' }, { h: 'Method', k: 'method' },
        { h: 'Board limit', num: true, v: c => money(c.nte) }, { h: 'Used', html: c => bar(c.used, c.nte) }, { h: 'Left', num: true, v: c => money(c.remaining) },
        { h: 'Term', v: c => `${day(c.starts)} – ${day(c.ends)}` }, { h: 'Board action', k: 'board_action' }, { h: '', html: c => status(c.state) }]);
    bind('#add', 'click', () => formDialog('Add a contract', [
      { name: 'k', label: 'Contract number', required: true }, { name: 'v', label: 'Vendor', type: 'select', options: R.$list('vendor').map(v => ({ value: v.key, label: v.name })) },
      { name: 'w', label: 'What it covers', required: true, full: true },
      { name: 'm', label: 'Method', type: 'select', options: ['Cooperative contract', 'Competitive sealed proposal', 'Invitation for bids', 'Request for qualifications', 'Interlocal agreement', 'Sole source'] },
      { name: 'n', label: 'Board-approved limit', type: 'number', required: true }, { name: 's', label: 'Starts', type: 'date', required: true }, { name: 'e', label: 'Ends', type: 'date', required: true },
      { name: 'b', label: 'Board action', required: true, placeholder: 'Minutes 2026-08-14 item 9' }, { name: 'sp', label: 'Spent before (from old system)', type: 'number', value: '0' }],
      'Save contract', d => act('save_contract', { p_key: d.k, p_vendor_key: d.v, p_what: d.w, p_method: d.m, p_nte: +d.n, p_starts: d.s, p_ends: d.e, p_board_action: d.b, p_spent_before: +d.sp || 0 }, 'Contract saved')));
  },

  async Inventory() {
    const [inv, R] = await Promise.all([sel('inventory', '*'), records(['item', 'location'])]);
    const low = inv.filter(r => +r.on_hand <= +r.reorder_point);
    main().innerHTML = head('Inventory', 'Stock by item and location. Parts issued to work orders come out automatically; at the reorder point Purchasing is told.', '<button class="primary" id="adj">Adjust stock</button>') +
      kpis([{ label: 'Items stocked', value: inv.length }, { label: 'At or below reorder point', value: low.length, tone: low.length ? 'bad' : '' },
            { label: 'Value on hand', value: money(inv.reduce((a, r) => a + r.on_hand * r.unit_cost, 0)) }]) +
      table(inv.sort((a, b) => a.on_hand / (a.reorder_point || 1) - b.on_hand / (b.reorder_point || 1)), [
        { h: 'Item', html: r => `<b>${esc(R.$name(r.item))}</b> <span class="muted">${esc(R.$key(r.item))}</span>` }, { h: 'Location', v: r => R.$name(r.location) },
        { h: 'On hand', num: true, v: r => num(r.on_hand) }, { h: 'Reorder at', num: true, v: r => num(r.reorder_point) }, { h: 'Reorder qty', num: true, v: r => num(r.reorder_qty) },
        { h: 'Unit cost', num: true, v: r => money(r.unit_cost, true) }, { h: '', html: r => +r.on_hand <= +r.reorder_point ? pill('Reorder', 'bad') : pill('OK', 'ok') }]);
    bind('#adj', 'click', () => formDialog('Adjust stock', [
      { name: 'i', label: 'Item', type: 'select', options: R.$list('item').map(i => ({ value: i.key, label: i.name })) },
      { name: 'l', label: 'Location', type: 'select', options: R.$list('location').map(l => ({ value: l.key, label: l.name })), value: 'WH-MAIN' },
      { name: 'o', label: 'On hand (count)', type: 'number', required: true }, { name: 'rp', label: 'Reorder point', type: 'number', value: '0' },
      { name: 'rq', label: 'Reorder quantity', type: 'number', value: '0' }, { name: 'u', label: 'Unit cost', type: 'number', step: '0.01', value: '0' }],
      'Save count', d => act('set_inventory', { p_item_key: d.i, p_location_key: d.l, p_on_hand: +d.o, p_reorder_point: +d.rp, p_reorder_qty: +d.rq, p_unit_cost: +d.u }, 'Stock updated'),
      'Purchasing and warehouse staff (Specialist and above) adjust counts.'));
  },
};
export default pages;
