// Business Office (finance ERP) and Purchasing. Both read the same tables; the server decides who may do what.
import { $, main, esc, money, big, num, day, when, pct, sel, act, rpc, bind, toast, pill, status, bar, table, kpis, head, card, tabs,
         records, peopleNames, formDialog, closeDialog, sb, decide, opts } from '../ui.js';
import { SOURCES, fromSetting } from '../sources.js';

const LOOK = ['vendor', 'account_code', 'contract', 'location', 'item'];
const fy = () => { const d = new Date(); return d.getMonth() >= 6 ? d.getFullYear() + 1 : d.getFullYear(); };   // FY ends June 30
const AP_OPEN = ['Needs coding', 'Waiting on receiving', 'Match exception', 'Possible duplicate', 'Ready for approval', 'Needs second approval', 'On hold'];
let apTab = 'Needs action', reqTab = 'All', recStmt = null, depShown = null;   // which bank statement, and which deposit, each screen is showing
const CAPITAL = 'Construction pay application';   // paid through AP from bond funds, not the operating budget
const RULES = ['board_threshold', 'competitive_threshold', 'ap_second_approval', 'ap_match_tolerance', 'prompt_pay_days'];
/** The district's own settings behind Finance decisions, by key: { value, basis, label } */
const rules = async () => Object.fromEntries((await sel('settings', 'key,value,basis,label', q => q.in('key', RULES))).map(x => [x.key, x]));
const amt = s => s == null ? null : Number(typeof s.value === 'object' ? NaN : s.value);
const link = (page, html) => `<a href="#/business_office/${page}">${html}</a>`;
const soft = async (p, d) => { try { return await p; } catch { return d; } };   // a table or function the database doesn't have yet
const reason = (title, label, run) => formDialog(title, [{ name: 'r', label, type: 'textarea', required: true, full: true }], 'Save', d => run(d.r));
/** The full state account code, from the segments saved with the account and the budget year's last digit */
const stateCode = (rec, fyr) => { const f = rec?.data?.fasrg; return f ? `${f.fund}-${f.function}-${f.object}.${f.sub}-${f.org}-${String(fyr).slice(-1)}${f.pic}` : ''; };
const exact = n => `<span title="${money(n, true)}">${big(n)}</span>`;
/** What the ledger calls money arriving, by the FASRG object class of the account it is coded to (BF-01, BF-21) */
const CALLS = { revenue: 'Revenue', other_source: 'An other resource', expenditure: 'A refund of an expenditure',
                liability: 'Held for someone else', asset: 'An amount already owed', clearing: 'Not sorted yet' };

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
    const [budget, reqs, pos, inv, runs, contracts, cashBank, cashFund, unbanked] = await Promise.all([
      sel('budget_status', '*', q => q.eq('fiscal_year', fy())), sel('requisitions', 'id,status,amount'), sel('purchase_orders', 'id,status,amount'),
      sel('invoices', 'id,status,amount,pay_amount,category'), sel('payment_runs', 'id,status,total,run_date', q => q.order('run_date', { ascending: false })),
      sel('contract_status', '*'),
      soft(sel('cash_by_bank_account', '*', q => q.order('key')), []),
      soft(sel('cash_by_fund', '*', q => q.order('fund')), []),
      soft(rpc('cash_not_in_a_bank_account', {}), [])]);
    const sum = (rows, f = r => r.amount) => rows.reduce((a, r) => a + +f(r), 0);
    const ops = budget.filter(b => !/^BOND/.test(b.key));
    const B = sum(ops, r => r.budget), E = sum(ops, r => r.encumbered), S = sum(ops, r => r.spent);
    const isCap = i => i.category === CAPITAL, notCap = i => !isCap(i);
    const apOpen = inv.filter(i => AP_OPEN.includes(i.status));
    const ready = inv.filter(i => i.status === 'Ready to pay');
    const pending = reqs.filter(r => r.status === 'Pending approval'), stopped = reqs.filter(r => /Stopped|Held/.test(r.status));
    main().innerHTML = head('Business and Finance overview', `Fiscal year ${fy() - 1}–${String(fy()).slice(2)} (July to June). Purchasing (Purchasing department) and the operating budget, payables and cash going out (Accounts Payable).`) +
      kpis([{ label: 'Requisitions waiting for approval', value: link('requisitions', pending.length), sub: money(sum(pending)), tone: pending.length ? 'warn' : '' },
            { label: 'Stopped or held by a check', value: link('requisitions', stopped.length), sub: 'contract, threshold or budget', tone: stopped.length ? 'bad' : '' },
            { label: 'Open purchase orders', value: link('purchase-orders', pos.filter(p => p.status === 'Issued').length), sub: money(sum(pos.filter(p => p.status === 'Issued'))) },
            { label: 'Contracts ending in 90 days', value: link('contracts', contracts.filter(c => c.state !== 'Active').length), tone: contracts.some(c => c.state !== 'Active') ? 'warn' : '' }]) +
      (cashBank.length ? card('Cash', `<p class="muted small" style="padding:8px 16px 0">
          Every figure comes from posted journal lines, not from a balance kept anywhere, so there is nothing here that can go stale. A bank account holds the cash of as many funds as the district pools in it.</p>` +
        table(cashBank, [
          { h: 'Bank account', html: b => `<b>${esc(b.name)}</b>${b.last4 ? ` <span class="muted small">ending ${esc(b.last4)}</span>` : ''}` },
          { h: 'Bank', k: 'bank' }, { h: 'Purpose', k: 'purpose' },
          { h: 'Funds in it', num: true, html: b => link('journal', String(b.cash_accounts)) },
          { h: 'Cash', num: true, html: b => link('journal', money(b.balance, true)) }],
          { empty: 'No bank accounts recorded yet.' }) +
        table(cashFund, [
          { h: 'Fund', html: f => `<b>${esc(f.fund)}</b> <span class="muted">${esc(f.fund_name || '')}</span>` },
          { h: 'Cash account', k: 'account_key' },
          { h: 'Received', num: true, html: f => link('journal', money(f.received, true)) },
          { h: 'Paid out', num: true, html: f => link('journal', money(f.paid_out, true)) },
          { h: 'Cash', num: true, html: f => link('journal', money(f.balance, true)) },
          { h: '', html: f => f.bank_account ? '' : pill('Not in a bank account', 'bad') }]) +
        (unbanked && unbanked.length ? `<p class="small" style="padding:0 16px">${pill('Needs attention', 'bad')}
            ${unbanked.length} cash ${unbanked.length === 1 ? 'account holds' : 'accounts hold'} money that no bank account claims, so it cannot be reconciled. Say which bank it is in on ${link('bank-accounts', 'Bank accounts')}.</p>` : '') +
        (cashFund.some(f => +f.balance < 0) ? `<p class="muted small" style="padding:0 16px 12px">Cash reads negative because the ledger holds more payments going out than receipts coming in. Receipts and deposits are built, on ${link('receipts', 'Receipts')} \u2014 what is missing is the balance the district starts with, which arrives at switch-over, and the tax and state-aid revenue a full year brings in.</p>` : '<p class="muted small" style="padding:0 16px 12px">&nbsp;</p>')) : '') +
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
    const [rows, ledger, accts, transfers, P] = await Promise.all([sel('budget_status', '*', q => q.order('key')), sel('ledger', 'account,kind,amount'),
      soft(sel('records', 'id,key,name,data', q => q.eq('kind', 'account_code')), []), soft(sel('budget_transfers', '*', q => q.order('created_at', { ascending: false })), null), peopleNames()]);
    const byKey = Object.fromEntries(accts.map(a => [a.key, a])), byId = Object.fromEntries(accts.map(a => [a.id, a]));
    const fn = a => a?.data?.fasrg?.function || (a?.name || '').split('-')[1] || '';
    const years = [...new Set(rows.map(r => r.fiscal_year))].sort();
    main().innerHTML = head('Budget', 'Budget, encumbrances from open purchase orders, and spending, by account code. A requisition that would overspend an account stops at submission.',
        `${transfers ? '<button class="ghost" id="xfer">Ask for a transfer</button> ' : ''}<button class="primary" id="set">Set a budget</button>`) +
      (transfers ? card('Budget transfers', table(transfers, [{ h: 'Id', k: 'id' }, { h: 'From', v: t => byId[t.from_account]?.name || '' }, { h: 'To', v: t => byId[t.to_account]?.name || '' },
        { h: 'Amount', num: true, v: t => money(t.amount, true) }, { h: 'Why', k: 'reason' }, { h: 'Asked by', v: t => P[t.requested_by] || '' }, { h: 'Status', html: t => status(t.status) },
        { h: '', html: t => t.status === 'Requested' ? `<button class="ghost sm" data-bt="${t.id}">Review</button>` : `<span class="small muted">${esc(t.decision_note || '')}</span>` }],
        { empty: 'No transfers have been asked for. When an account runs short, ask for a transfer here.' })) : '') +
      years.map(y => card(`Fiscal year ${y}`, table(rows.filter(r => r.fiscal_year === y), [
        { h: 'Account', html: b => `<b>${esc(b.name)}</b> <span class="muted">${esc(b.key)}</span>${b.is_grant ? ' ' + pill('Grant') : ''}` },
        { h: 'State account code', html: b => `<span style="font-variant-numeric:tabular-nums;white-space:nowrap">${esc(stateCode(byKey[b.key], b.fiscal_year))}</span>` },
        { h: 'Budget', num: true, v: b => money(b.budget) }, { h: 'Encumbered', num: true, v: b => money(b.encumbered) }, { h: 'Spent', num: true, v: b => money(b.spent) },
        { h: 'Available', num: true, html: b => `<b>${money(b.available)}</b>` }, { h: '', html: b => bar(+b.encumbered + +b.spent, b.budget) }]))).join('') +
      card('How to read a state account code', `<p style="padding:0 16px">Fund (3 digits) · function (2) · object (4) . sub-object · organization (3) · fiscal year (1) and program intent (2).
        For example <b>199-51-6319.01-999-799</b> is the general fund, facilities maintenance and operations, supplies for maintenance and operations, the district's own sub-object 01, organization 999, fiscal year 2027, program intent 99.
        The sub-object is local option code 1, which the state leaves optional. ${link('chart-of-accounts', 'See the whole chart of accounts')}.</p>
        <p class="muted small" style="padding:0 16px 12px">${esc(SOURCES.fasrgCode.cite)}. Checked ${SOURCES.fasrgCode.verified}. Organization 999 and program intent 99 are the undistributed codes. ${esc(SOURCES.fasrgObjects.text)}</p>`) +
      `<p class="muted small">${ledger.length} ledger entries behind these numbers. See General ledger.</p>`;
    bind('#xfer', 'click', () => formDialog('Ask for a budget transfer', [
      { name: 'f', label: 'Move money from', type: 'select', options: rows.filter(r => r.fiscal_year === fy()).map(r => ({ value: r.key, label: `${r.name} · ${money(r.available)} available` })) },
      { name: 't', label: 'To', type: 'select', options: rows.filter(r => r.fiscal_year === fy()).map(r => ({ value: r.key, label: r.name })) },
      { name: 'm', label: 'Amount', type: 'number', step: '0.01', min: 0.01, required: true }, { name: 'r', label: 'Why it is needed', type: 'textarea', required: true, full: true }],
      'Ask for the transfer', d => act('request_budget_transfer', { p_from_key: d.f, p_to_key: d.t, p_amount: +d.m, p_reason: d.r }, x => `${x.id} sent to the budget office`), 'The budget office decides. You cannot approve your own request.'));
    bind('[data-bt]', 'click', (e, b) => {
      const t = transfers.find(x => x.id === b.dataset.bt), from = byId[t.from_account], to = byId[t.to_account];
      const line = rows.find(r => r.key === from?.key && r.fiscal_year === t.fiscal_year), left = line ? +line.available - +t.amount : null, cross = fn(from) !== fn(to);
      decide(`${t.id}: budget transfer`, {
        facts: [['Amount', money(t.amount, true)], ['From', esc(from?.name || '')], ['To', esc(to?.name || '')], ['Left in the first account after', left == null ? 'Unknown' : money(left)],
          ['Asked by', esc(P[t.requested_by] || '')], ['Why', esc(t.reason)]],
        rec: left != null && left < 0 ? { verdict: 'Do not approve', tone: 'bad', summary: 'The account it comes from does not have that much available.', reasons: [{ ok: false, text: `${money(-left)} short.` }] }
          : { verdict: 'Approve', tone: 'ok', summary: 'Both accounts are in the same function, and the money is available.', reasons: [{ ok: true, text: `${money(left ?? 0)} stays available in the account it comes from.` }] },
        basis: [cross ? SOURCES.budgetAmend : null, SOURCES.ownwork],
        options: [{ label: 'Approve', primary: true, what: 'Moves the budget from one account to the other now.', when: 'the need is real and the first account can spare it.', run: () => act('decide_budget_transfer', { p_id: t.id, p_approve: true }, 'Transfer approved') },
          { label: 'Deny', what: 'Leaves both budgets as they are and records why.', when: 'the first account needs the money or the request is not justified.',
            run: () => reason(`${t.id}: deny the transfer`, 'Why it is denied', why => act('decide_budget_transfer', { p_id: t.id, p_approve: false, p_note: why }, 'Transfer denied')) }],
      });
    });
    bind('#set', 'click', () => formDialog('Set an account budget', [
      { name: 'a', label: 'Account code key', required: true, placeholder: 'SUP' }, { name: 'm', label: 'Amount', type: 'number', required: true, step: '1' },
      { name: 'g', label: 'Grant account?', type: 'select', options: [{ value: 'false', label: 'No' }, { value: 'true', label: 'Yes: warn instead of stopping' }] }],
      'Save budget', d => act('set_budget', { p_account_key: d.a, p_amount: +d.m, p_is_grant: d.g === 'true' }, 'Budget saved'), 'The budget office (Director and above) sets budgets.'));
  },

  async Requisitions() {
    const [rows, R, P, S, budget] = await Promise.all([sel('requisitions', '*', q => q.order('created_at', { ascending: false })), records(LOOK), peopleNames(), rules(), sel('budget_status', '*', q => q.eq('fiscal_year', fy()))]);
    const T = ['All', 'Pending approval', 'PO issued', 'Returned', 'Stopped or held'];
    const shown = rows.filter(r => reqTab === 'All' || (reqTab === 'Stopped or held' ? /Stopped|Held/.test(r.status) : r.status === reqTab));
    main().innerHTML = head('Requisitions', 'Requests to buy. Each runs three checks in order: is there a contract with room left; would 12 months of spending with the vendor reach the district threshold in CH(LOCAL) or the state competitive threshold (Tex. Educ. Code § 44.031(a)); and is there budget.',
        '<button class="primary" id="new">New requisition</button>') + tabs(T, reqTab) +
      table(shown, [{ h: 'Id', k: 'id' }, { h: 'What', html: r => `<b>${esc(r.title)}</b><div class="muted small">${esc(R.$name(r.vendor))} · ${esc(R.$name(r.account))}</div>` },
        { h: 'Requested by', v: r => P[r.requested_by] || '' }, { h: 'Amount', num: true, v: r => money(r.amount) }, { h: 'Status', html: r => status(r.status) },
        { h: 'Check result', html: r => `<span class="small">${esc(r.note || '')}</span>` },
        { h: '', html: r => r.status === 'Pending approval' ? `<button class="ghost sm" data-ok="${r.id}">Review</button>` : r.status === 'Returned' ? `<button class="ghost sm" data-again="${r.id}">Fix and send again</button>` : '' }]);
    bind('[data-again]', 'click', (e, b) => { const r = rows.find(x => x.id === b.dataset.again);
      formDialog(`${r.id}: fix and send again`, [{ name: 't', label: 'What is it for', value: r.title, required: true, full: true }, { name: 'm', label: 'Amount', type: 'number', step: '0.01', min: 0.01, value: r.amount, required: true }],
        'Send again', d => act('resubmit_requisition', { p_req: r.id, p_amount: +d.m, p_title: d.t }, x => `${r.id}: ${x.status}`), `Returned because: ${esc(r.note || '')}. The three checks run again when you send it.`); });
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
          run: () => act('approve_requisition', { p_req: r.id }, x => `${x.po || 'PO'} issued`) },
          { label: 'Return to requester', what: 'Sends it back with your reason. The requester can fix it and send it again.', when: 'the amount, vendor or description needs to change.',
            run: () => reason(`${r.id}: return to requester`, 'What needs to change', why => act('decide_requisition', { p_req: r.id, p_decision: 'Returned', p_reason: why }, 'Returned to the requester')) },
          { label: 'Deny', what: 'Closes the request. It cannot be sent again.', when: 'the purchase should not happen.',
            run: () => reason(`${r.id}: deny`, 'Why it is denied', why => act('decide_requisition', { p_req: r.id, p_decision: 'Denied', p_reason: why }, 'Denied')) }],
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
      'On hold': `<button class="ghost sm" data-rel="${r.id}">Release from hold</button>`,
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
    const last = new Date(new Date().getFullYear(), new Date().getMonth() - 1, 1), lastIso = `${last.getFullYear()}-${String(last.getMonth() + 1).padStart(2, '0')}-01`;
    const [rows, R, periods, chk, P] = await Promise.all([sel('ledger', '*', q => q.order('id', { ascending: false }).limit(300)), records(['account_code']),
      soft(sel('fiscal_periods', '*', q => q.order('month_start', { ascending: false })), null), soft(rpc('period_checklist', { p_month: lastIso }), null), peopleNames()]);
    const monthName = d => new Date(d + 'T12:00:00').toLocaleDateString('en-US', { month: 'long', year: 'numeric' });
    const c = chk && chk.month ? chk : null;
    main().innerHTML = head('Budget ledger', `Every encumbrance, liquidation and expense by budget account, posted by events from Purchasing and Accounts payable. Nothing here is typed in by hand. This is the budget side of the books; the double-entry side, with cash and payables, is in ${link('journal', 'Journal')}. Cash is checked against the bank on ${link('bank-reconciliation', 'Bank reconciliation')}.`) +
      (periods ? card('Month-end close', (c ? `<dl class="facts" style="padding:12px 16px 0">${[['Month', monthName(c.month)], ['Status', c.closed ? 'Closed' : 'Open'], ['Draft payment runs', c.draft_runs], ['Budget transfers waiting', c.transfers_waiting],
          ['Invoices still open', c.invoices_open], ['Ready but unpaid', c.ready_unpaid], ['Orders not received', c.pos_not_received], ['Expenses posted', money(c.expense_total, true)],
          ['Journal entries left as drafts', c.journal_drafts ?? '—'], ['Funds out of balance', c.funds_out_of_balance ?? '—']].map(([k, v]) => `<div><dt>${esc(k)}</dt><dd>${esc(String(v))}</dd></div>`).join('')}</dl>
          <p style="padding:0 16px 12px">${c.closed ? '' : `<button class="primary" id="close">Review and close ${esc(monthName(c.month))}</button>`}</p>` : '') +
        table(periods, [{ h: 'Month', v: p => monthName(p.month_start) }, { h: 'Status', html: p => status(p.status) }, { h: 'Closed by', v: p => P[p.closed_by] || '' }, { h: 'When', v: p => when(p.closed_at) }, { h: 'Note', v: p => p.reopen_reason || p.note || '' },
          { h: '', html: p => p.status === 'Closed' ? `<button class="ghost sm" data-reopen="${p.month_start}">Reopen</button>` : '' }], { empty: 'No month has been closed yet.' })) : '') +
      table(rows, [{ h: '#', k: 'id', num: true }, { h: 'When', v: r => when(r.created_at) }, { h: 'Account', v: r => R.$name(r.account) }, { h: 'FY', k: 'fiscal_year' },
        { h: 'Kind', html: r => pill(r.kind, r.kind === 'expense' ? 'ok' : r.kind === 'encumbrance' ? 'warn' : '') }, { h: 'Amount', num: true, v: r => money(r.amount, true) }, { h: 'Source', k: 'source' }]);
    bind('#close', 'click', () => { const blocked = +c.draft_runs > 0 || +c.transfers_waiting > 0;
      decide(`Close ${monthName(c.month)}`, {
        facts: [['Draft payment runs', String(c.draft_runs)], ['Budget transfers waiting', String(c.transfers_waiting)], ['Invoices still open', String(c.invoices_open)], ['Ready but unpaid', String(c.ready_unpaid)], ['Orders not received', String(c.pos_not_received)], ['Ledger entries', String(c.ledger_entries)], ['Journal entries left as drafts', String(c.journal_drafts ?? 0)], ['Funds out of balance', String(c.funds_out_of_balance ?? 0)]],
        rec: blocked ? { verdict: 'Not yet', tone: 'bad', summary: 'Release or cancel the draft payment runs and decide the waiting transfers first.', reasons: [{ ok: +c.draft_runs === 0, text: `${c.draft_runs} draft payment runs.` }, { ok: +c.transfers_waiting === 0, text: `${c.transfers_waiting} budget transfers waiting.` }] }
          : { verdict: 'Close the month', tone: 'ok', summary: 'Nothing is blocking. What is still open is carried forward and recorded with the close.',
              reasons: [{ ok: true, text: 'No draft payment runs and no transfers waiting.' },
                        { ok: null, text: `${c.invoices_open} open invoices and ${c.pos_not_received} orders not yet received carry into next month.` },
                        { ok: +(c.journal_drafts ?? 0) === 0, text: +(c.journal_drafts ?? 0) === 0 ? 'No journal entries are sitting as drafts in this month.' : `${c.journal_drafts} journal entries are still drafts, so they are not in the trial balance.` },
                        { ok: +(c.funds_out_of_balance ?? 0) === 0, text: +(c.funds_out_of_balance ?? 0) === 0 ? 'Every fund balances.' : `${c.funds_out_of_balance} funds do not balance.` },
                        { ok: null, text: 'Once it is closed, nothing posts into it and the budget ledger will not take a new row. Anything that happens afterwards is dated into the next open month and says so.' }] },
        basis: [{ kind: 'District procedure', cite: 'Month-end close checklist', verified: 'built-in', text: 'This checklist is K12 Stack\'s starting point. A district replaces it with its own close procedure.' }, SOURCES.ownwork],
        options: blocked ? [] : [{ label: 'Close the month', primary: true, what: 'Records the close, who did it, and what was carried forward. It can be reopened with a reason.', when: 'the numbers above are what you expect.', run: () => act('close_period', { p_month: c.month }, `${monthName(c.month)} closed`) }] }); });
    bind('[data-reopen]', 'click', (e, b) => reason(`Reopen ${monthName(b.dataset.reopen)}`, 'Why it is being reopened', why => act('reopen_period', { p_month: b.dataset.reopen, p_reason: why }, 'Reopened')));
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

  // BF-01. Every account the district codes money to, with its state account code and the class the object
  // code puts it in. Search matches any segment, the key or the name.
  async ['Chart of accounts']() {
    const [accts, budgets, funds, fns, classes, pics, ed] = await Promise.all([
      sel('records', 'id,key,name,data,created_at', q => q.eq('kind', 'account_code').order('key')),
      soft(sel('budget_lines', 'account,fiscal_year,amount'), []),
      soft(sel('fasrg_funds', 'low,high,group_code,name,basis', q => q.order('low')), []),
      soft(sel('fasrg_functions', 'code,name,area_code,area_name,available', q => q.order('code')), []),
      soft(sel('fasrg_object_classes', 'first_digit,class,name', q => q.order('first_digit')), []),
      soft(sel('fasrg_program_intents', 'low,high,name,status', q => q.order('low')), []),
      soft(sel('fasrg_editions', 'edition,title,year,adopted_by,read_on'), [])]);
    const seg = a => a?.data?.fasrg || {};
    const fundOf = a => funds.filter(f => +seg(a).fund >= f.low && +seg(a).fund <= f.high).sort((x, y) => (x.high - x.low) - (y.high - y.low))[0];
    const fnOf = a => fns.find(f => f.code === seg(a).function);
    const classOf = a => classes.find(c => c.first_digit === String(seg(a).object || '').slice(0, 1));
    const picOf = a => pics.filter(pi => +seg(a).pic >= pi.low && +seg(a).pic <= pi.high).sort((x, y) => (x.high - x.low) - (y.high - y.low))[0];
    const budgeted = new Set(budgets.map(b => b.account));
    const edition = ed[0];
    const CLASS_TONE = { revenue: 'ok', expenditure: '', asset: '', liability: '', fund_balance: '', clearing: 'warn', other_source: 'ok', other_use: '' };

    const rows = () => {
      const q = ($('#coasearch')?.value || '').trim().toLowerCase();
      return !q ? accts : accts.filter(a => {
        const s = seg(a);
        return [a.key, a.name, s.fund, s.function, s.object, s.sub, s.org, s.pic, stateCode(a, fy()),
                fundOf(a)?.name, fnOf(a)?.name, classOf(a)?.name, picOf(a)?.name].filter(Boolean).join(' ').toLowerCase().includes(q);
      });
    };
    const draw = () => {
      const list = rows();
      $('#coatable').innerHTML = table(list, [
        { h: 'Account', html: a => `<b>${esc(a.key)}</b> <span class="muted">${esc(a.name)}</span>` },
        { h: 'State account code', html: a => `<span style="font-variant-numeric:tabular-nums;white-space:nowrap">${esc(stateCode(a, fy()))}</span>` },
        { h: 'Fund', html: a => `${esc(seg(a).fund || '')} <span class="muted small">${esc(fundOf(a)?.name || 'not in a defined group')}</span>` },
        { h: 'Function', html: a => seg(a).function === '00' ? '<span class="muted">00 · not a cost</span>'
            : `${esc(seg(a).function || '')} <span class="muted small">${esc(fnOf(a)?.name || 'not in the state list')}</span>` },
        { h: 'Class', html: a => pill(classOf(a)?.name || 'unknown', CLASS_TONE[classOf(a)?.class] ?? 'bad') },
        { h: 'Program intent', html: a => `${esc(seg(a).pic || '')} <span class="muted small">${esc(picOf(a)?.name || 'not in the state list')}</span>` },
        { h: '', html: a => budgeted.has(a.id) ? link('Budget', pill('Budgeted', 'ok')) : '<span class="muted small">No budget line</span>' }],
        { empty: 'No accounts match. Clear the search, or load a chart of accounts from Import.' });
      $('#coacount').textContent = `${list.length} of ${accts.length}`;
    };

    main().innerHTML = head('Chart of accounts',
        `Every account the district codes money to. Each one carries its full state account code, and the object code's first digit decides which class it falls in. Search matches any segment.`,
        '<button class="primary" id="newacct">New account</button>') +
      kpis([{ label: 'Accounts', value: accts.length },
            { label: 'With a budget line', value: accts.filter(a => budgeted.has(a.id)).length, sub: `fiscal year ${fy()}` },
            { label: 'Funds in use', value: new Set(accts.map(a => seg(a).fund).filter(Boolean)).size },
            { label: 'FASRG edition', value: edition ? `Update ${edition.year ? edition.edition.replace('v', '') : ''}` : '—',
              sub: edition ? `read ${day(edition.read_on)}` : 'not loaded' }]) +
      card('Search', `<div style="padding:0 16px 12px;display:flex;gap:12px;align-items:center">
          <input id="coasearch" type="search" placeholder="199, 6319, instructional, Title I…" style="flex:1;max-width:420px">
          <span class="muted small" id="coacount"></span></div>`) +
      `<div id="coatable"></div>` +
      card('What these codes rest on', `<ul class="basis" style="padding:0 16px 12px">
          ${[SOURCES.fasrgEdition, SOURCES.fasrgCode, SOURCES.fasrgFunds, SOURCES.fasrgFunctions, SOURCES.fasrgObjects, SOURCES.fasrgPic,
             SOURCES.fasrgOrganization, SOURCES.fasrgCombination].map(b => `<li><div><b>${esc(b.kind)}</b> · ${esc(b.cite)}
            ${b.verified === null ? pill('Pause and confirm', 'warn') : `<span class="muted small">Checked ${esc(b.verified)}</span>`}</div>
            <div class="small">${esc(b.text)}${b.note ? ` <span class="muted">${esc(b.note)}</span>` : ''}</div></li>`).join('')}</ul>
        ${edition ? `<p class="muted small" style="padding:0 16px 12px">${esc(edition.title)}. Adopted by ${esc(edition.adopted_by)}.</p>` : ''}`);
    draw();
    bind('#coasearch', 'input', draw);
    bind('#newacct', 'click', () => formDialog('New account', [
      { name: 'k', label: 'Account key', required: true, placeholder: 'SUP', help: 'The district\'s own short key.' },
      { name: 'n', label: 'What it is for', required: true, full: true, placeholder: 'Maintenance supplies' },
      { name: 'fund', label: 'Fund', required: true, placeholder: '199' },
      { name: 'fn', label: 'Function', required: true, placeholder: '51', help: '00 for an account that is not a cost.' },
      { name: 'obj', label: 'Object', required: true, placeholder: '6319' },
      { name: 'sub', label: 'Sub-object', placeholder: '00', help: 'Local option code 1. Leave it out if the district does not use it.' },
      { name: 'org', label: 'Organization', required: true, value: '999', placeholder: '999' },
      { name: 'pic', label: 'Program intent', required: true, value: '99', placeholder: '99' }],
      'Save account',
      d => act('save_account_code', { p_key: d.k, p_name: d.n, p_fund: d.fund, p_function: d.fn, p_object: d.obj,
                                      p_org: d.org, p_pic: d.pic, p_sub: d.sub || null },
               r => `${d.k} saved as ${r.code}`),
      `Each segment is checked against the state's code lists, and a segment the state does not define is refused with the rule behind it. Whether the segments are allowed together comes from the Appendix B matrices, which have not been checked: pause and confirm that part.`));
  },

  // BF-02. The general ledger: entries, their lines, and what the ledger adds up to. Posting is Manager and
  // above and never your own entry; a posted entry is never edited, only reversed.
  async Journal() {
    const [entries, lines, accts, chk, ps, rules, P] = await Promise.all([
      soft(sel('journal_entries', '*', q => q.order('id', { ascending: false }).limit(200)), []),
      soft(sel('journal_lines', 'entry,account,fund,debit,credit,memo'), []),
      soft(sel('records', 'id,key,name,data', q => q.eq('kind', 'account_code')), []),
      soft(rpc('trial_balance_check', {}), []),
      soft(rpc('period_status', {}), null),
      soft(sel('posting_rules', 'event,line_no,side,account_rule,active,note', q => q.order('event').order('line_no')), []),
      peopleNames()]);
    const shut = ps && ps.closed ? ps : null;
    const A = Object.fromEntries(accts.map(a => [a.id, a]));
    const byEntry = lines.reduce((m, l) => ((m[l.entry] ??= []).push(l), m), {});
    const sum = (ls, k) => (ls || []).reduce((a, l) => a + +l[k], 0);
    const off = (chk || []).filter(f => +f.difference !== 0);
    const drafts = entries.filter(e => e.status === 'Draft');

    main().innerHTML = head('Journal',
        `Every debit and credit the district has posted. Most of it is posted automatically by the rules below, from an approved invoice or a released payment; nothing is keyed twice. A posted entry is never edited — it is corrected by a reversing entry, and both stay here.`,
        '<button class="primary" id="newje">New entry</button>') +
      kpis([{ label: 'Posted entries', value: entries.filter(e => e.status === 'Posted').length },
            { label: 'Drafts waiting to post', value: drafts.length, tone: drafts.length ? 'warn' : '' },
            { label: 'Funds in balance', value: `${(chk || []).length - off.length} of ${(chk || []).length}`, tone: off.length ? 'bad' : 'ok' },
            { label: 'Reversed', value: entries.filter(e => e.status === 'Reversed').length }]) +
      (shut ? card('This month is closed', `<p style="padding:0 16px">${esc(day(shut.month))} is closed${shut.closed_by_name ? `, by ${esc(shut.closed_by_name)}` : ''}${shut.closed_at ? ` on ${esc(day(shut.closed_at))}` : ''}.
          Nothing new posts into it, and the budget ledger will not take a new row either. Reopen the month on ${link('general-ledger', 'the budget ledger screen')} if something has to go in.</p>
          <p class="muted small" style="padding:0 16px 12px">An invoice or payment that happens while a month is closed is still recorded: it is dated into the earliest open month and says so on its face, because the money moved whatever the calendar says.</p>`) : '') +
      card('Trial balance by fund', table(chk || [], [
        { h: 'Fund', k: 'fund' }, { h: 'Debits', num: true, v: f => money(f.debits, true) },
        { h: 'Credits', num: true, v: f => money(f.credits, true) },
        { h: 'Difference', num: true, html: f => +f.difference === 0 ? pill('In balance', 'ok') : `<b>${money(f.difference, true)}</b>` }],
        { empty: 'Nothing has been posted yet.' }) +
        `<p class="muted small" style="padding:0 16px 12px">Every fund has to balance on its own, not just the ledger as a whole: a fund statement is per fund. Revenue and expenditure are not yet closed to fund balance — that is year-end close.</p>`) +
      table(entries, [
        { h: 'Entry', html: e => `<b>${esc(e.id)}</b>${e.reverses ? ` <span class="muted small">reverses ${esc(e.reverses)}</span>` : ''}${e.reversed_by ? ` <span class="muted small">reversed by ${esc(e.reversed_by)}</span>` : ''}` },
        { h: 'Date', v: e => day(e.entry_date) },
        { h: 'What', html: e => `${esc(e.description)}${e.source ? ` <span class="muted small">${esc(e.source)}</span>` : ''}`
            + (/was already closed/.test(e.description) ? ` ${pill('Redated', 'warn')}` : '')
            + (/Waiting:/.test(e.description) ? ` ${pill('Nowhere open to post', 'bad')}` : '') },
        { h: 'Debits', num: true, v: e => money(sum(byEntry[e.id], 'debit'), true) },
        { h: 'Status', html: e => status(e.status) },
        { h: 'Posted by', v: e => P[e.posted_by] || (e.trace ? 'Automatically' : '') },
        { h: '', html: e => e.status === 'Draft' ? `<button class="ghost sm" data-post="${e.id}">Post</button>`
            : e.status === 'Posted' ? `<button class="ghost sm" data-rev="${e.id}">Reverse</button>` : '' }],
        { empty: 'No entries yet. Approving an invoice posts the first one.' }) +
      card('Entry detail', (entries[0] ? `<p class="muted small" style="padding:8px 16px 0">${esc(entries[0].id)}, the most recent entry.</p>` +
        table(byEntry[entries[0].id] || [], [
          { h: 'Account', html: l => `<b>${esc(A[l.account]?.key || '')}</b> <span class="muted">${esc(A[l.account]?.name || '')}</span>` },
          { h: 'Fund', k: 'fund' },
          { h: 'Debit', num: true, v: l => +l.debit ? money(l.debit, true) : '' },
          { h: 'Credit', num: true, v: l => +l.credit ? money(l.credit, true) : '' },
          { h: 'Memo', k: 'memo' }]) : '<p class="muted" style="padding:12px 16px">Nothing posted yet.</p>')) +
      card('What posts automatically', table(rules, [
        { h: 'When this happens', k: 'event' },
        { h: 'Side', html: r => pill(r.side, r.side === 'debit' ? '' : 'warn') },
        { h: 'Account', v: r => ({ source: 'the account the document is coded to', 'control:ap': 'that fund\'s accounts payable',
                                   'control:cash': 'that fund\'s cash', 'control:accrual': 'that fund\'s accrued expenditures' })[r.account_rule] || r.account_rule },
        { h: '', html: r => r.active ? pill('On', 'ok') : pill('Off') },
        { h: 'Why', v: r => r.note || '' }], { empty: 'No posting rules are set up.' }) +
        `<p class="muted small" style="padding:0 16px 12px">These are rows in a table, not code. Turning one off stops that posting with no change to the system.
          ${esc(SOURCES.fasrgObjects.cite)} for the control object codes; checked ${SOURCES.fasrgObjects.verified}.
          Whether a combination of segments is allowed comes from ${esc(SOURCES.fasrgCombination.cite)}, which has not been checked — ${pill('Pause and confirm', 'warn')}</p>`);

    bind('#newje', 'click', () => formDialog('New journal entry', [
      { name: 'd', label: 'Date', type: 'date', required: true, value: new Date().toISOString().slice(0, 10) },
      { name: 'w', label: 'What it is for', required: true, full: true, placeholder: 'Reclassify legal fees coded to supplies' },
      { name: 'a1', label: 'Debit this account', type: 'select', options: accts.map(a => ({ value: a.key, label: `${a.key} · ${a.name}` })) },
      { name: 'm1', label: 'Amount to debit', type: 'number', step: '0.01', min: 0.01, required: true },
      { name: 'a2', label: 'Credit this account', type: 'select', options: accts.map(a => ({ value: a.key, label: `${a.key} · ${a.name}` })) },
      { name: 'm2', label: 'Amount to credit', type: 'number', step: '0.01', min: 0.01, required: true }],
      'Save draft',
      d => act('create_journal_entry', { p_date: d.d, p_description: d.w,
                 p_lines: [{ account: d.a1, debit: +d.m1 }, { account: d.a2, credit: +d.m2 }] },
               r => r.balanced ? `${r.id} saved. Someone else posts it.` : `${r.id} saved, but it does not balance yet: ${r.reason_unbalanced}`),
      'It saves as a draft. Someone other than you posts it, and every fund in it has to balance on its own.'));

    bind('[data-post]', 'click', (e, b) => {
      const je = entries.find(x => x.id === b.dataset.post), ls = byEntry[je.id] || [];
      const funds = [...new Set(ls.map(l => l.fund))];
      const bad = funds.filter(f => sum(ls.filter(l => l.fund === f), 'debit') !== sum(ls.filter(l => l.fund === f), 'credit'));
      decide(`Post ${je.id}`, {
        facts: [['What', je.description], ['Date', day(je.entry_date)], ['Lines', String(ls.length)],
                ['Funds', funds.join(', ') || '—'],
                ['Debits', money(sum(ls, 'debit'), true)], ['Credits', money(sum(ls, 'credit'), true)],
                ['Written by', P[je.created_by] || 'the system']],
        rec: bad.length ? { verdict: 'Not yet', tone: 'bad',
              summary: `Fund ${bad.join(' and ')} does not balance. Fix the draft first — every fund has to balance on its own.`,
              reasons: bad.map(f => ({ ok: false, text: `Fund ${f}: ${money(sum(ls.filter(l => l.fund === f), 'debit'), true)} debited, ${money(sum(ls.filter(l => l.fund === f), 'credit'), true)} credited.` })) }
          : { verdict: 'Post it', tone: 'ok', summary: 'Every fund balances. Once posted it cannot be edited, only reversed.',
              reasons: funds.map(f => ({ ok: true, text: `Fund ${f} balances.` })) },
        basis: [SOURCES.fasrgCode, SOURCES.ownwork,
                { kind: 'Built-in control', cite: 'Checked on the server', verified: 'built-in',
                  text: 'A posted entry is never edited or deleted. A correction is a reversing entry, and both stay in the ledger.' }],
        options: bad.length ? [] : [{ label: 'Post it', primary: true,
          what: 'Writes it into the general ledger for good. It can be corrected later by a reversing entry.',
          when: 'the lines and the funds above are what you expect.',
          run: () => act('post_journal_entry', { p_entry: je.id }, `${je.id} posted`) }] });
    });

    bind('[data-rev]', 'click', (e, b) => reason(`Reverse ${b.dataset.rev}`, 'Why it is being reversed',
      why => act('reverse_journal_entry', { p_entry: b.dataset.rev, p_reason: why },
                 r => `${b.dataset.rev} reversed by ${r.id}`)));
  },

  // BF-05. The bank accounts, the depository contract behind each one, and which fund cash they hold.
  async ['Bank accounts']() {
    const [banks, cashAccts, mapped, unbanked] = await Promise.all([
      soft(sel('records', 'id,key,name,data', q => q.eq('kind', 'bank_account').order('key')), []),
      soft(sel('cash_by_fund', '*', q => q.order('fund')), []),
      soft(sel('bank_cash_accounts', 'bank_account,account'), []),
      soft(rpc('cash_not_in_a_bank_account', {}), [])]);
    const held = b => cashAccts.filter(c => mapped.some(m => m.bank_account === b.id && m.account === c.account));

    main().innerHTML = head('Bank accounts',
        `Where the district's cash actually sits. A bank account holds the cash of as many funds as the district pools in it, so the ledger can show cash by fund for reporting and by bank account for reconciling. Balances always come from posted journal lines.`,
        '<button class="primary" id="newbank">Record a bank account</button>') +
      (unbanked && unbanked.length ? card('Cash no bank account claims', table(unbanked, [
          { h: 'Fund', k: 'fund' }, { h: 'Cash account', k: 'account_key' },
          { h: 'Cash', num: true, html: u => link('journal', money(u.balance, true)) }]) +
          `<p class="small" style="padding:0 16px 12px">This money is in the ledger but nobody has said which bank it is in, so it cannot be reconciled. Add it to a bank account below.</p>`) : '') +
      table(banks, [
        { h: 'Account', html: b => `<b>${esc(b.key)}</b> <span class="muted">${esc(b.name)}</span>` },
        { h: 'Bank', v: b => b.data?.bank || '' },
        { h: 'Purpose', v: b => b.data?.purpose || '' },
        { h: 'Number', html: b => b.data?.last4 ? `<span class="muted">ending ${esc(b.data.last4)}</span>` : '<span class="muted small">not recorded</span>' },
        { h: 'Funds in it', num: true, html: b => link('journal', String(held(b).length)) },
        { h: 'Cash', num: true, html: b => link('journal', money(held(b).reduce((a, c) => a + +c.balance, 0), true)) },
        { h: 'Depository term', html: b => b.data?.depository_term_start
            ? `${day(b.data.depository_term_start)} to ${day(b.data.depository_term_end)}` : '<span class="muted small">not recorded</span>' }],
        { empty: 'No bank accounts recorded yet. Record one, or load them from Import.' }) +
      card('What the depository fields rest on', `<ul class="basis" style="padding:0 16px 12px">
          ${[SOURCES.depository, SOURCES.depositoryTerm, SOURCES.depositorySelection, SOURCES.depositoryBond,
             SOURCES.depositoryCollateral, SOURCES.depositoryFiling]
            .map(b => `<li><div><b>${esc(b.kind)}</b> · ${esc(b.cite)}
            ${b.verified === null ? pill('Pause and confirm', 'warn') : `<span class="muted small">Checked ${esc(b.verified)}</span>`}</div>
            <div class="small">${esc(b.text)}</div></li>`).join('')}</ul>
        <p class="muted small" style="padding:0 16px 12px">Nothing here is enforced: these fields record what the district did and cite the law behind each one. No date is worked out from them.</p>`) +
      card('Why the full account number is not here', `<p style="padding:0 16px 12px">
          The last four digits are the only part of a bank account number this system stores, anywhere, in any form. There is no encrypted copy and no hidden column.
          A record that is given anything longer is refused. Bank files (BF-10) are where a real need for the whole number would be decided, and that will be its own reviewed change.</p>`);

    bind('#newbank', 'click', () => formDialog('Record a bank account', [
      { name: 'k', label: 'Short key', required: true, placeholder: 'OPER' },
      { name: 'n', label: 'What it is', required: true, full: true, placeholder: 'Operating account' },
      { name: 'b', label: 'Bank', required: true, placeholder: 'First National Bank' },
      { name: 'p', label: 'Purpose', type: 'select', options: ['Operating', 'Payroll', 'Bond and construction', 'Activity funds', 'Investment', 'Other'] },
      { name: 'l4', label: 'Last four digits', placeholder: '4417', help: 'The last four only. Anything longer is refused.' },
      { name: 'ca', label: 'Fund cash accounts it holds', full: true, placeholder: '199-1110,101-1110',
        help: 'Keys separated by commas. A cash account belongs to one bank account.' },
      { name: 'ts', label: 'Depository term starts', type: 'date', help: 'The term coincides with the fiscal year and runs two years (TEC 45.205).' },
      { name: 'te', label: 'Depository term ends', type: 'date' },
      { name: 'sb', label: 'Selected by', type: 'select', options: ['', 'Bid', 'Request for proposals'],
        help: 'On the uniform form the State Board prescribes (TEC 45.206; 19 TAC 109.51).' },
      { name: 'ba', label: 'Board selected it on', type: 'date' },
      { name: 'cm', label: 'Collateral method elected', full: true, help: 'Free text: the list of methods is not verified in this system (Gov\'t Code ch. 2257).' }],
      'Record it',
      d => act('save_bank_account', { p_key: d.k, p_name: d.n, p_bank: d.b, p_purpose: d.p, p_last4: d.l4 || null,
                 p_cash_accounts: d.ca ? d.ca.split(',').map(s => s.trim()).filter(Boolean) : null,
                 p_depository_term_start: d.ts || null, p_depository_term_end: d.te || null,
                 p_selected_by: d.sb || null, p_board_action: d.ba || null, p_collateral_method: d.cm || null },
               r => r.accounts_not_cash ? `${d.k} recorded, but these are not cash accounts and were skipped: ${r.accounts_not_cash.join(', ')}`
                      : `${d.k} recorded, holding ${r.cash_accounts} fund cash ${r.cash_accounts === 1 ? 'account' : 'accounts'}`),
      'The board selects the depository (TEC ch. 45, subch. G). This records what it decided; it does not approve anything.'));
  },


  // BF-21. Money coming in. A receipt is one payment arriving; a deposit is the trip to the bank carrying many
  // of them, and the bank shows it as one credit. So the deposit is what posts to the ledger, which is what
  // makes a reconciliation possible at all. Nothing here is typed in twice.
  async Receipts() {
    const [open, deps, R, P, S, stranded, clearing] = await Promise.all([
      soft(rpc('undeposited_receipts'), []),
      soft(sel('deposits', '*', q => q.order('deposit_date', { ascending: false })), []),
      records(LOOK), peopleNames(),
      soft(sel('settings', 'key,value,basis,label', q => q.eq('key', 'deposit_within_days')), []),
      soft(rpc('stranded_deposits'), []), soft(rpc('clearing_receipts'), [])]);
    const rule = Number(S[0]?.value ?? 3);
    const waiting = open.reduce((a, r) => a + +r.amount, 0);
    const late = open.filter(r => r.past_district_rule);
    const drafts = deps.filter(d => d.status === 'Draft');
    const banked = deps.filter(d => d.status === 'Recorded');
    const d = deps.find(x => x.id === depShown) || null;

    main().innerHTML = head('Receipts and deposits',
      `Write a receipt for every payment that arrives, then bank them together. The deposit is what posts to the ledger — one entry for one bank credit — so it can be matched on ${link('bank-reconciliation', 'Bank reconciliation')} without anyone entering the money twice. Where each receipt is coded decides what the ledger calls it, and ${link('chart-of-accounts', 'Chart of accounts')} holds the codes.`,
      `<button class="primary" id="newrc">Write a receipt</button> <button class="ghost" id="newdep">New deposit</button>`) +
      kpis([
        { label: 'Waiting to be banked', value: exact(waiting), sub: `${open.length} receipt${open.length === 1 ? '' : 's'}` },
        { label: `Held more than ${rule} day${rule === 1 ? '' : 's'}`, value: late.length, tone: late.length ? 'warn' : '',
          sub: late.length ? 'The district’s own rule, not a state one' : 'None past the district’s rule' },
        { label: 'Deposits being built', value: drafts.length },
        { label: 'Held up by a closed month', value: stranded.length ? exact(stranded.reduce((a, x) => a + +x.amount, 0)) : 0,
          tone: stranded.length ? 'bad' : '',
          sub: stranded.length ? `${stranded.length} deposit${stranded.length === 1 ? '' : 's'} cannot post until the month is reopened` : 'Nothing waiting on a closed month' },
        { label: 'Banked and posted', value: banked.length, sub: banked.filter(x => !x.entry).length ? 'One posted nothing \u2014 see below' : banked.length ? 'All on the ledger' : '' }]) +
      card('Money waiting to be banked',
        table(open, [
          { h: 'Receipt', k: 'id' },
          { h: 'Received', v: r => day(r.received_on) },
          { h: 'Held', num: true, html: r => r.past_district_rule
              ? `${pill(r.days_held + ' days', 'warn')}` : `<span class="small muted">${r.days_held} days</span>` },
          { h: 'From', k: 'payer' },
          { h: 'How', k: 'method' },
          { h: 'Amount', num: true, v: r => money(r.amount, true) },
          { h: 'Coded to', html: r => `<span title="${esc(r.account || '')}">${esc(r.account || '')}</span>` },
          { h: 'Fund', k: 'fund' },
          { h: 'What for', k: 'description' },
          { h: 'Deposit', html: r => r.deposit ? `<button class="ghost sm" data-dep="${esc(r.deposit)}">${esc(r.deposit)}</button>` : '<span class="small muted">Not in one yet</span>' },
          { h: '', html: r => `<button class="ghost sm" data-void="${esc(r.id)}">Void</button>` }],
          { empty: 'Nothing is waiting. Every receipt written has reached the bank.' }),
        late.length ? `<span class="small">${pill(late.length + ' past the district’s rule', 'warn')}</span>` : '') +
      (stranded.length ? card('Money a closed month is holding out of the ledger',
        `<p class="pad small">This cash is at the bank, or on its way, and the ledger cannot see it because the month it belongs to is closed. That means the closed month’s trial balance is wrong. Reopen the month on ${link('general-ledger', 'General ledger')} and record these, rather than dating them into an open one — the month they belong in would then be wrong instead.</p>` +
        table(stranded, [
          { h: 'Deposit', html: x => `<button class="ghost sm" data-dep="${esc(x.id)}">${esc(x.id)}</button>` },
          { h: 'To the bank', v: x => day(x.deposit_date) },
          { h: 'Month', v: x => day(x.period) },
          { h: 'Receipts', num: true, k: 'receipts' },
          { h: 'Amount', num: true, v: x => money(x.amount, true) },
          { h: 'Why it is closed', k: 'period_reason' }], { search: false }),
        pill(exact(stranded.reduce((a, x) => a + +x.amount, 0)) + ' stranded', 'bad')) : '') +
      (clearing.length ? card('Parked in a clearing account',
        `<p class="pad small">Money coded to a clearing account is money nobody has sorted yet. It should not stay there — an unexplained balance in a clearing account at year end is an audit finding — so it is listed here with how long it has sat.</p>` +
        table(clearing, [
          { h: 'Receipt', k: 'id' },
          { h: 'Received', v: r => day(r.received_on) },
          { h: 'Parked', num: true, v: r => `${r.days_held} days` },
          { h: 'From', k: 'payer' },
          { h: 'Amount', num: true, v: r => money(r.amount, true) },
          { h: 'Coded to', k: 'account' },
          { h: 'Fund', k: 'fund' },
          { h: 'What for', k: 'description' }], { search: false })) : '') +
      card('Deposits',
        table(deps, [
          { h: 'Deposit', html: x => `<button class="ghost sm" data-dep="${esc(x.id)}">${esc(x.id)}</button>` },
          { h: 'To the bank', v: x => day(x.deposit_date) },
          { h: 'Bank account', v: x => R.$name(x.bank_account) },
          { h: 'Slip', v: x => x.slip_reference || '' },
          { h: 'Receipts', num: true, html: x => String(open.filter(r => r.deposit === x.id).length || (x.status === 'Recorded' ? '' : 0)) },
          { h: 'Status', html: x => status(x.status) },
          { h: 'Posted as', html: x => x.entry ? link('journal', esc(x.entry)) : x.status === 'Recorded' ? pill('Nothing posted', 'warn') : '' },
          { h: 'Banked by', v: x => P[x.recorded_by] || '' }],
          { empty: 'No deposit yet. Write receipts, then open a deposit to take them to the bank.' })) +
      (d ? card(`${esc(d.id)}`, '<div class="pad" id="depbody">Loading…</div>') : '');

    if (d) {
      const st = await soft(rpc('deposit_state', { p_deposit: d.id }), null);
      const rcs = st?.receipts || [];
      const missing = st?.funds_not_in_this_bank_account || [];
      $('#depbody').innerHTML =
        `<dl class="facts">
          <div><dt>To the bank</dt><dd>${day(st?.deposit_date)}</dd></div>
          <div><dt>Bank account</dt><dd>${esc(st?.bank_account || '')}</dd></div>
          <div><dt>Deposit slip</dt><dd>${esc(st?.slip_reference || 'Not recorded')}</dd></div>
          <div><dt>Total</dt><dd>${money(st?.total, true)} in ${st?.count ?? 0} receipt${st?.count === 1 ? '' : 's'}</dd></div>
          <div><dt>Status</dt><dd>${status(st?.status || '')}</dd></div>
          <div><dt>Posted as</dt><dd>${st?.entry ? link('journal', esc(st.entry)) : 'Not posted yet'}</dd></div>
        </dl>` +
        (missing.length ? `<p class="warn pad">${esc(st.bank_account_key)} does not hold the cash account for fund ${esc(missing.join(', '))}. Money banked there could never be reconciled against this account, so this deposit cannot be recorded until the cash account is linked on <a href="#/business_office/bank-accounts">Bank accounts</a>.</p>` : '') +
        (st?.period_closed ? `<p class="warn pad">${esc(st.period_reason || 'That month is closed.')} Reopen the month before recording this deposit — it is not dated into an open one instead, because the month it belongs in would then be wrong.</p>` : '') +
        table(rcs, [
          { h: 'Receipt', k: 'id' }, { h: 'Received', v: r => day(r.received_on) }, { h: 'From', k: 'payer' },
          { h: 'How', k: 'method' }, { h: 'Reference', v: r => r.reference || '' },
          { h: 'Amount', num: true, v: r => money(r.amount, true) },
          { h: 'Coded to', v: r => r.account }, { h: 'Fund', k: 'fund' },
          { h: 'The ledger calls it', v: r => CALLS[r.class] || r.class || '' },
          { h: 'What for', k: 'description' },
          { h: '', html: r => st?.status === 'Draft' ? `<button class="ghost sm" data-out="${esc(r.id)}">Take out</button>` : '' }],
          { empty: 'Nothing in this deposit yet. Put a receipt in it from the list above.', search: false }) +
        (st?.status === 'Draft'
          ? `<div class="pad"><button class="primary" id="record" ${st?.count ? '' : 'disabled'}>Record it as banked</button>
             <span class="small muted">Recording it posts the ledger entry. It cannot be changed afterwards — a correction is a reversing entry.</span></div>`
          : `<p class="pad small muted">Banked by ${esc(P[d.recorded_by] || 'someone')}. A recorded deposit is settled: correct it with a reversing entry on Journal, not by changing the receipts.</p>`);

      bind('[data-out]', 'click', (e, b) => act('remove_from_deposit', { p_receipt: b.dataset.out }, 'Taken out of the deposit'));
      bind('#record', 'click', () => decide(`Record ${d.id} as banked`, {
        facts: [['Deposit', esc(d.id)], ['To the bank', day(st?.deposit_date)], ['Bank account', esc(st?.bank_account || '')],
                ['Total', money(st?.total, true)], ['Receipts', String(st?.count ?? 0)],
                ['Funds in it', esc([...new Set(rcs.map(r => r.fund))].join(', '))]],
        rec: { verdict: 'Ready to record', tone: 'ok',
               summary: 'The bank will show this as one credit, and the ledger will show one entry for it, so the two can be matched.' },
        basis: [{ kind: 'Posting rule', cite: 'posting_rules, finance.deposit.recorded', verified: 'built-in',
                  text: 'Cash is debited and each receipt’s own account is credited, inside that receipt’s fund. Turning this off is a data change, not a code change.' },
                { kind: 'District setting', cite: 'deposit_within_days', verified: 'district',
                  text: `The district expects money banked within ${rule} day${rule === 1 ? '' : 's'}. No state rule has been verified.` }],
        options: [{ label: 'Record it', primary: true, what: 'Posts one balanced entry and closes the deposit.',
                    when: 'the money is actually at the bank',
                    run: () => act('record_deposit', { p_deposit: d.id }, 'Banked and posted') }]
      }));
    }

    bind('[data-dep]', 'click', (e, b) => { depShown = b.dataset.dep; pages.Receipts(); });
    bind('[data-void]', 'click', (e, b) => reason('Void this receipt', 'Why is it being voided?',
      r => act('void_receipt', { p_receipt: b.dataset.void, p_reason: r }, 'Voided; the receipt number stays on file')));
    bind('#newdep', 'click', async () => {
      const banks = R.$list('bank_account');
      if (!banks.length) { toast('Record a bank account first, on Bank accounts.'); return; }
      formDialog('New deposit', [
        { name: 'b', label: 'Bank account', type: 'select', options: banks.map(x => ({ value: x.key, label: x.name })) },
        { name: 'd', label: 'Date it goes to the bank', type: 'date', value: new Date().toISOString().slice(0, 10), required: true },
        { name: 's', label: 'Deposit slip number', help: 'The bank usually shows this as the credit’s reference, which is what matches it automatically.' },
        { name: 'n', label: 'Note', full: true }],
        'Open it', async f => { const r = await act('open_deposit', { p_bank_account: f.b, p_deposit_date: f.d, p_slip_reference: f.s, p_note: f.n }, 'Deposit opened');
          if (r) { depShown = r.id; pages.Receipts(); } },
        'A clerk opens a deposit and puts receipts in it. A manager records it once the money is at the bank.');
    });
    bind('#newrc', 'click', () => {
      const accts = R.$list('account_code');
      formDialog('Write a receipt', [
        { name: 'd', label: 'Received on', type: 'date', value: new Date().toISOString().slice(0, 10), required: true },
        { name: 'p', label: 'From whom', required: true, placeholder: 'Riverbend Booster Club' },
        { name: 'm', label: 'How it arrived', type: 'select', options: ['Cash', 'Check', 'Money order', 'ACH', 'Wire', 'Card', 'Other'], value: 'Check' },
        { name: 'r', label: 'Reference', help: 'Check number, confirmation number or terminal batch.' },
        { name: 'a', label: 'Amount', type: 'number', step: '0.01', min: 0.01, required: true },
        { name: 'c', label: 'Coded to', type: 'select', options: accts.map(x => ({ value: x.key, label: `${x.key} — ${x.name}` })) },
        { name: 'w', label: 'What it was for', required: true, full: true, placeholder: 'Gate receipts, October 18 game' },
        { name: 'l', label: 'Collected at', type: 'select', blank: 'Not at a campus', options: R.$list('location').map(x => ({ value: x.key, label: x.name })) }],
        'Write it', async f => { const r = await act('save_receipt', { p_received_on: f.d, p_payer: f.p, p_method: f.m, p_amount: +f.a,
            p_account_code: f.c, p_description: f.w, p_reference: f.r, p_campus_key: f.l || null }, 'Receipt written');
          if (r?.confirm) toast(r.confirm, 'warn'); else if (r?.note) toast(r.note);
          pages.Receipts(); },
        'Money arriving is not always revenue. The code you pick decides what the ledger calls it, and the answer says which.');
    });
  },

  // BF-06. Reconciliation by exception: the matched lines collapse to a count, and only what did not match asks
  // for a person, with its likeliest matches and the reason each one is a candidate.
  async ['Bank reconciliation']() {
    const [stmts, banks, who] = await Promise.all([
      soft(sel('bank_statements', '*', q => q.order('statement_date', { ascending: false })), []),
      soft(sel('records', 'id,key,name,data', q => q.eq('kind', 'bank_account')), []),
      peopleNames()]);
    const B = Object.fromEntries(banks.map(b => [b.id, b]));
    const s = stmts.find(x => x.id === recStmt) || stmts[0];
    if (!s) {
      main().innerHTML = head('Bank reconciliation',
        'Load the statement your bank already gives you and the system matches what it can. Only what it could not match asks for a person.') +
        card('No statement yet', `<p class="pad">Load one from ${link('import', 'Import')} \u2014 the bank statement lines kind \u2014 or record a bank account first on ${link('bank-accounts', 'Bank accounts')}.</p>`);
      return;
    }

    const [lines, st, recs, oc, dt] = await Promise.all([
      soft(sel('bank_lines', '*', q => q.eq('statement', s.id).order('id')), []),
      soft(rpc('reconciliation_state', { p_statement: s.id }), null),
      soft(sel('reconciliations', '*', q => q.eq('statement', s.id)), []),
      soft(rpc('outstanding_checks', { p_bank_account: s.bank_account, p_as_of: s.statement_date }), []),
      soft(rpc('deposits_in_transit', { p_bank_account: s.bank_account, p_as_of: s.statement_date }), [])]);
    const unmatched = lines.filter(l => !l.matched_entry), matched = lines.filter(l => l.matched_entry);
    const auto = matched.filter(l => l.match_kind === 'Automatic').length;
    const signed = recs[0];
    const diff = Number(st?.difference ?? 0);
    // Each unmatched line gets its own shortlist, with the strongest marked so the screen can lead with it.
    const cands = Object.fromEntries(await Promise.all(unmatched.map(async l =>
      [l.id, (await soft(rpc('bank_line_candidates', { p_line: l.id }), [])).map((c, i) => ({ ...c, top: i === 0 }))])));
    const owed = r => [{ h: 'Entry', html: c => link('journal', esc(c.entry)) }, { h: 'Date', v: c => day(c.entry_date) },
      { h: 'What', k: 'description' }, { h: 'Amount', num: true, v: c => money(c.amount, true) }];

    main().innerHTML = head(`Bank reconciliation \u2014 ${esc(B[s.bank_account]?.name || '')}`,
        `Statement to ${day(s.statement_date)}. The system matched what it could be sure of; the rest is below. Outstanding checks and deposits in transit are worked out from the ledger, not typed in.`,
        stmts.length > 1 ? `<select id="pickstmt" aria-label="Statement">${opts(stmts, s.id,
          x => `${B[x.bank_account]?.key || ''} \u00b7 ${day(x.statement_date)}`, x => x.id)}</select>` : '') +
      kpis([{ label: 'Lines on the statement', value: lines.length, sub: esc(s.filename || '') },
            { label: 'Matched without a person', value: auto, tone: 'ok' },
            { label: 'Needing a person', value: unmatched.length, tone: unmatched.length ? 'warn' : 'ok' },
            { label: 'Bank against books', value: money(diff, true), tone: diff === 0 ? 'ok' : 'bad',
              sub: diff === 0 ? 'in balance' : 'has to be nothing to sign' }]) +
      (signed ? card('Signed', `<p class="pad">${esc(day(signed.signed_at))}, by ${esc(who[signed.signed_by] || 'someone')}. The difference was ${money(signed.difference, true)}.
          ${signed.small_office ? `${pill('Separation of duties waived', 'warn')} This district has the small-office setting on, so the person who released the payments signed the reconciliation. It is recorded on the reconciliation for good.` : ''}</p>`) : '') +
      card('How the bank and the books tie together', table([
          { what: 'What the bank says it holds', amount: st?.statement_balance, note: `closing balance on ${day(s.statement_date)}` },
          { what: 'Less payments the bank has not made yet', amount: st?.outstanding_checks, note: `${st?.outstanding_check_count ?? 0} outstanding ${Number(st?.outstanding_check_count) === 1 ? 'check' : 'checks'}, from the ledger` },
          { what: 'Plus money it has not received yet', amount: st?.deposits_in_transit, note: `${st?.deposits_in_transit_count ?? 0} in transit, from the ledger` },
          { what: 'So the bank should agree with', amount: st?.adjusted_balance, note: 'the adjusted bank balance' },
          { what: 'And the books say', amount: st?.book_balance, note: 'posted cash in the ledger for this bank account' },
          { what: 'Difference', amount: diff, note: diff === 0 ? 'nothing left to explain' : 'this is what has to be explained' }],
        [{ h: '', html: r => r.what === 'Difference' ? `<b>${esc(r.what)}</b>` : esc(r.what) },
         { h: 'Amount', num: true, html: r => r.what === 'Difference' ? `<b>${money(r.amount, true)}</b>` : money(r.amount, true) },
         { h: '', v: r => r.note }], { search: false }) +
        (diff !== 0 && unmatched.length === 1 ? `<p class="pad small">${pill('Worth noticing', 'warn')}
            The difference is ${money(diff, true)} and there is exactly one line nobody has accounted for. That is usually the same thing.</p>` : '')) +
      (unmatched.length ? card(`${unmatched.length} ${unmatched.length === 1 ? 'line needs' : 'lines need'} a person`,
        unmatched.map(l => `<div class="exception">
            <div><b>${money(l.amount, true)}</b> \u00b7 ${day(l.posted_date)} \u00b7 ${esc(l.description || '')}${l.reference ? ` <span class="muted small">ref ${esc(l.reference)}</span>` : ''}</div>
            ${l.note ? `<div class="muted small">Unmatched because: ${esc(l.note)}</div>` : ''}
            ${cands[l.id].length
              ? `<div class="small">Most likely ${cands[l.id].length === 1 ? 'match' : 'matches'}:</div>` +
                table(cands[l.id], [
                  { h: 'Entry', html: c => `<b>${esc(c.entry)}</b> <span class="muted">${esc(c.description || '')}</span>` },
                  { h: 'Amount', num: true, v: c => money(c.amount, true) },
                  { h: 'Why it is a candidate', k: 'reason' },
                  { h: '', html: c => `<button class="${c.top ? 'primary' : 'ghost'} sm" data-match="${l.id}" data-entry="${esc(c.entry)}">${c.top ? 'Match this one' : 'Match'}</button>` }],
                  { search: false }) +
                (cands[l.id].length > 1 ? `<p class="muted small">Two candidates at the same amount usually means the district paid twice, or paid the same amount twice on one day. The system will not choose between them.</p>` : '')
              : `<p class="muted small">Nothing in the ledger looks like this. If it is a bank charge or interest, record it in ${link('journal', 'the journal')} first \u2014 the ledger is where it belongs \u2014 and it will match.</p>`}
          </div>`).join('')) : card('Nothing left to match', '<p class="pad">Every line on the statement is accounted for.</p>')) +
      (matched.length ? card(`${matched.length} matched ${matched.length === 1 ? 'line' : 'lines'}`,
        `<p class="muted small pad">Collapsed on purpose. ${auto} matched ${auto === 1 ? 'itself' : 'themselves'}; ${matched.length - auto} matched by hand.</p>
         <details class="pad"><summary class="small">Show them</summary>` +
        table(matched, [{ h: 'Amount', num: true, v: l => money(l.amount, true) }, { h: 'Posted', v: l => day(l.posted_date) },
          { h: 'What the bank printed', k: 'description' },
          { h: 'Ledger entry', html: l => link('journal', esc(l.matched_entry)) },
          { h: 'How', html: l => pill(l.match_kind, l.match_kind === 'Automatic' ? 'ok' : '') },
          { h: '', html: l => signed ? '' : `<button class="ghost sm" data-unmatch="${l.id}">Not this one</button>` }],
          { search: false }) + '</details>') : '') +
      card('Outstanding checks and deposits in transit',
        `<p class="muted small pad">Worked out from the ledger. Nothing here is typed in, and nothing needs a decision.</p>
         <h3 class="dh pad">Payments the bank has not made yet</h3>` +
        table(oc || [], owed(), { search: false, empty: 'No outstanding checks.' }) +
        `<h3 class="dh pad">Money the bank has not received yet</h3>` +
        table(dt || [], owed(), { search: false, empty: 'Nothing in transit.' })) +
      (signed ? '' : `<div class="pad"><button class="primary" id="signrec"${diff !== 0 || unmatched.length ? ' disabled' : ''}>Reconcile and sign</button>
        ${diff !== 0 || unmatched.length ? `<span class="muted small"> \u2014 ${unmatched.length ? 'every line has to be accounted for' : 'the bank and the books have to agree'} first</span>` : ''}</div>`);

    bind('#pickstmt', 'change', (e, el) => { recStmt = el.value; pages['Bank reconciliation'](); });
    bind('[data-match]', 'click', (e, b) => act('match_bank_line',
      { p_line: Number(b.dataset.match), p_entry: b.dataset.entry }, `Matched to ${b.dataset.entry}`));
    bind('[data-unmatch]', 'click', (e, b) => reason('Not this one', 'Why the match is wrong',
      why => act('unmatch_bank_line', { p_line: Number(b.dataset.unmatch), p_reason: why }, 'Unmatched')));
    bind('#signrec', 'click', () => decide(`Reconcile ${B[s.bank_account]?.name || ''} to ${day(s.statement_date)}`, {
      facts: [['What the bank says', money(st?.statement_balance, true)],
              ['Outstanding checks', `${money(st?.outstanding_checks, true)} (${st?.outstanding_check_count ?? 0})`],
              ['Deposits in transit', `${money(st?.deposits_in_transit, true)} (${st?.deposits_in_transit_count ?? 0})`],
              ['Adjusted bank balance', money(st?.adjusted_balance, true)],
              ['What the books say', money(st?.book_balance, true)],
              ['Difference', money(diff, true)],
              ['Lines accounted for', `${matched.length} of ${lines.length}`]],
      rec: { verdict: 'Sign it', tone: 'ok',
             summary: 'The bank and the books agree once the outstanding items are allowed for, and every line on the statement is accounted for.',
             reasons: [{ ok: true, text: 'The difference is nothing.' },
                       { ok: true, text: `Every one of the ${lines.length} lines is matched to a ledger entry.` },
                       { ok: null, text: 'Once signed, this statement and its matches are settled and cannot be changed.' }] },
      basis: [{ kind: 'Built-in control', cite: 'Checked on the server', verified: 'built-in',
                text: 'A reconciliation cannot be signed while the bank and the books disagree, or while any statement line is unaccounted for.' },
              { kind: 'District policy', cite: 'Separation of duties', verified: 'built-in',
                text: 'Whoever released the payments on this statement cannot sign its reconciliation, unless the district has turned on the small-office setting \u2014 which the reconciliation then records.' }],
      options: [{ label: 'Reconcile and sign', primary: true,
        what: 'Records that the books were checked against the bank on this date, with the outstanding items as they stood.',
        when: 'the numbers above are what you expect.',
        run: () => act('sign_reconciliation', { p_statement: s.id },
                       r => r.separation_waived ? 'Signed, with separation of duties waived and recorded' : 'Reconciled and signed') }] }));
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
