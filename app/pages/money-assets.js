// Business and Finance: grants, capital assets, leases and debt (Phase 7). Split from money.js so no screen file grows past the size budget (app/tests/budget.test.mjs).
import { $, main, esc, money, num, day, sel, act, rpc, bind, toast, pill, status, table, kpis, head, card, records, peopleNames, formDialog, decide, openDialog } from '../ui.js';
import { SOURCES } from '../sources.js';
import { soft, reason } from './money.js';

const pages = {
  // BF-25: grants. V-12 is not supplied: the award, budget to actual from the journal, and the reimbursement
  // worksheet. The period of availability is shown, not enforced; allowability is the district's own checklist.
  async Grants() {
    const [gs, lines, draws, R] = await Promise.all([soft(sel('grants', '*', q => q.order('period_end', { ascending: false })), []),
      soft(sel('grant_budget_lines', '*'), []), soft(sel('grant_draws', '*', q => q.order('requested_at', { ascending: false })), []), records(['account_code'])]);
    const today = new Date().toISOString().slice(0, 10);
    main().innerHTML = head('Grants', 'Each award with its period, budget by object and funding source. Budget to actual comes from the journal for the grant\'s fund; the worksheet says what to request.',
        '<button class="primary" id="newg">Add a grant</button>') +
      `<p class="pad muted small">${pill('Unverified', 'warn')} The federal grant rules and TEA's grants handbook have not been supplied. Dates of availability are shown, never enforced, and allowability is the district's own checklist. The award's own terms govern.</p>` +
      table(gs, [{ h: 'Grant', html: g => `<b>${esc(g.id)}</b> ${esc(g.name)}<div class="muted small">Fund ${esc(g.fund)} · ${esc(g.funding_source)}${g.listing_number ? ` · ${esc(g.listing_number)}` : ''}</div>` },
        { h: 'Period', html: g => `${day(g.period_start)} to ${day(g.period_end)}${g.period_end < today ? ' ' + pill('Ended', 'warn') : ''}` }, { h: 'Award', num: true, v: g => money(g.award_amount) },
        { h: 'Requested', num: true, v: g => money(draws.filter(d => d.grant_id === g.id).reduce((t, d) => t + +d.amount, 0)) },
        { h: '', html: g => `<button class="ghost sm" data-g="${esc(g.id)}">Budget to actual</button> <button class="ghost sm" data-w="${esc(g.id)}">Worksheet</button>` }],
        { empty: 'No grants yet.' });
    bind('#newg', 'click', () => formDialog('Add a grant', [{ name: 'i', label: 'Code', required: true, placeholder: 'T1-2027' }, { name: 'n', label: 'Name', required: true },
      { name: 'f', label: 'Fund (three digits)', required: true }, { name: 's', label: 'Funding source', type: 'select', options: ['Federal', 'Federal through the state', 'State', 'Local', 'Private'] },
      { name: 'a', label: 'Award amount', type: 'number', step: '0.01', required: true }, { name: 'p1', label: 'Period starts', type: 'date', required: true }, { name: 'p2', label: 'Period ends', type: 'date', required: true },
      { name: 'ag', label: 'Agency' }, { name: 'l', label: 'Assistance listing' }, { name: 'an', label: 'Award number' }, { name: 'ad', label: 'Award date', type: 'date' },
      { name: 'ir', label: 'Indirect cost rate (decimal)', type: 'number', step: '0.0001' }, { name: 'rs', label: 'Rules that govern this award, as the award states them', full: true },
      { name: 'al', label: 'Allowability checklist', type: 'textarea', full: true }, { name: 'b', label: 'Budget, one per line: object, amount', type: 'textarea', full: true, placeholder: '6119, 400000\n6399, 100000' }], 'Save',
      d => act('save_grant', { p_id: d.i, p_name: d.n, p_fund: d.f, p_funding_source: d.s, p_period_start: d.p1, p_period_end: d.p2, p_award_amount: +d.a, p_agency: d.ag || null,
        p_listing_number: d.l || null, p_award_number: d.an || null, p_award_date: d.ad || null, p_indirect_rate: d.ir ? +d.ir : null, p_rule_set: d.rs || null, p_allowability: d.al || null,
        p_budget: Object.fromEntries(d.b.split('\n').map(x => x.split(',').map(y => y.trim())).filter(x => x[0]).map(([o, a]) => [o, +a])) }, x => `${x.id} saved`)));
    bind('[data-g]', 'click', async (e, b) => { const g = gs.find(x => x.id === b.dataset.g), rows = await soft(rpc('grant_budget_to_actual', { p_grant: g.id }), []);
      openDialog(`${g.id}: budget to actual`, `<p class="muted small">Posted journal activity in fund ${esc(g.fund)} from ${day(g.period_start)} to ${day(g.period_end)}.</p>` +
        table(Array.isArray(rows) ? rows : [], [{ h: 'Object', k: 'object' }, { h: 'Budget', num: true, v: r => money(r.budget, true) }, { h: 'Actual', num: true, v: r => money(r.actual, true) },
          { h: 'Left', num: true, html: r => +r.remaining < 0 ? `<b>${money(r.remaining, true)}</b>` : money(r.remaining, true) }], { search: false }) +
        (g.allowability ? `<h3 class="dh">The district's allowability checklist</h3><p class="small">${esc(g.allowability)}</p>` : '')); });
    bind('[data-w]', 'click', async (e, b) => { const w = await rpc('grant_reimbursement', { p_grant: b.dataset.w });
      if (!w?.allowed) return toast(w?.reason || 'Not available', 'bad');
      openDialog(`${w.grant}: reimbursement worksheet`, `<dl class="facts"><div><dt>Spent to date</dt><dd>${money(w.spent, true)}</dd></div><div><dt>Already requested</dt><dd>${money(w.requested, true)}</dd></div>
        <div><dt>Received</dt><dd>${money(w.received, true)}</dd></div><div><dt>Request now</dt><dd><b>${money(w.request_now, true)}</b></dd></div></dl>
        ${w.outside_period ? `<p>${pill('After the period', 'warn')} The grant period ended ${day(w.period_end)}.</p>` : ''}<p class="muted small">${esc(w.note)}</p>
        <p class="formactions"><button class="primary" id="draw">Record the request</button></p>`, dlg => dlg.querySelector('#draw').addEventListener('click', () =>
        formDialog('Record the request', [{ name: 'a', label: 'Amount', type: 'number', step: '0.01', value: w.request_now, required: true }], 'Save',
          d => act('request_grant_draw', { p_grant: w.grant, p_through: w.through, p_amount: +d.a }, x => `${x.id} recorded`)))); });
  },

  // BF-26: the capital asset register. No depreciation: FASRG and GASB guidance (V-10) are not supplied. An asset is
  // the shared asset record IT and Work Order use; this is its accounting view.
  async 'Capital assets'() {
    const [rows, counts, R, P, people, th] = await Promise.all([soft(sel('capital_assets', '*', q => q.order('acquired_on', { ascending: false })), []),
      soft(sel('capital_asset_counts', '*', q => q.order('counted_at', { ascending: false })), []), records(['asset', 'location', 'account_code']), peopleNames(),
      soft(sel('people', 'id,full_name', q => q.eq('active', true).order('full_name')), []), soft(sel('settings', 'value', q => q.eq('key', 'capital_asset_threshold')), [])]);
    const thv = th[0]?.value, active = rows.filter(r => r.status === 'Active'), counted = new Set(counts.map(c => c.asset));
    main().innerHTML = head('Capital assets', 'The register: what the district owns above its threshold, where it is, who keeps it, and how it left. A received order at or above the threshold proposes an asset.',
        '<button class="ghost" id="addx">Add an existing asset</button> <button class="primary" id="cnt">Count</button>') +
      `<p class="pad muted small">${thv == null ? `${pill('Threshold not set', 'warn')} Set the district's capital asset threshold in Settings; nothing is proposed until then.` : `Threshold: ${money(+thv)} (the district's own).`}
        ${pill('No depreciation', 'warn')} The FASRG capital asset section and the GASB guidance have not been supplied, so this register records cost only.</p>` +
      kpis([{ label: 'On the register', value: num(active.length) }, { label: 'Cost', value: money(active.reduce((t, r) => t + +r.cost, 0)) },
        { label: 'Not yet counted this year', value: num(active.filter(r => !counted.has(r.asset)).length) }, { label: 'Waiting to be confirmed', value: num(rows.filter(r => r.status === 'Proposed').length) }]) +
      card('Waiting to be confirmed', table(rows.filter(r => r.status === 'Proposed'), [{ h: 'Asset', v: r => R.$name(r.asset) }, { h: 'From', k: 'source_po' }, { h: 'Cost', num: true, v: r => money(r.cost, true) },
        { h: '', html: r => `<button class="ghost sm" data-cf="${r.asset}">Confirm</button>` }], { search: false, empty: 'Nothing waiting.' })) +
      table(rows.filter(r => r.status !== 'Proposed'), [{ h: 'Tag', k: 'tag' }, { h: 'Asset', v: r => R.$name(r.asset) }, { h: 'Cost', num: true, v: r => money(r.cost, true) },
        { h: 'Acquired', v: r => day(r.acquired_on) }, { h: 'Custodian', v: r => P[r.custodian] || '' }, { h: '', html: r => status(r.status) + (r.disposal_board_action ? `<div class="muted small">${esc(r.disposal_method)}, ${esc(r.disposal_board_action)}</div>` : '') },
        { h: '', html: r => r.status === 'Active' ? `<button class="ghost sm" data-dp="${r.asset}">Dispose</button>` : '' }], { empty: 'Nothing on the register yet.' });
    const locs = R.$list('location').map(l => ({ value: l.key, label: l.name })), ppl = [{ value: '', label: 'Nobody yet' }, ...people.map(p => ({ value: p.id, label: p.full_name }))];
    bind('[data-cf]', 'click', (e, b) => formDialog('Confirm the asset', [{ name: 'y', label: 'Is it a capital asset?', type: 'select', options: [{ value: 'yes', label: 'Yes' }, { value: 'no', label: 'No' }] },
      { name: 't', label: 'Tag' }, { name: 'l', label: 'Where it is', type: 'select', options: locs }, { name: 'c', label: 'Custodian', type: 'select', options: ppl }, { name: 'n', label: 'Note (required if not an asset)', full: true }], 'Save',
      d => act('confirm_capital_asset', { p_asset: b.dataset.cf, p_is_asset: d.y === 'yes', p_tag: d.t || null, p_location_key: d.l || null, p_custodian: d.c || null, p_note: d.n || null }, x => x.status)));
    bind('#addx', 'click', () => formDialog('Add an asset another stack keeps', [{ name: 'a', label: 'Asset', type: 'select', options: R.$list('asset').map(a => ({ value: a.key, label: `${a.key} ${a.name}` })) },
      { name: 'c', label: 'Cost', type: 'number', step: '0.01', required: true }, { name: 'd', label: 'Acquired', type: 'date', required: true }, { name: 't', label: 'Tag', required: true },
      { name: 'p', label: 'Custodian', type: 'select', options: ppl }], 'Add',
      d => act('add_capital_asset', { p_asset_key: d.a, p_cost: +d.c, p_acquired_on: d.d, p_tag: d.t, p_custodian: d.p || null }, 'Added to the register'), 'It stays the same record its own stack uses.'));
    bind('#cnt', 'click', () => formDialog('Count an asset', [{ name: 't', label: 'Tag', required: true }, { name: 'f', label: 'Found?', type: 'select', options: [{ value: 'yes', label: 'Found' }, { value: 'no', label: 'Not found' }] },
      { name: 'l', label: 'Where', type: 'select', options: locs }, { name: 'n', label: 'Note (required if not found)', full: true }], 'Save',
      d => act('count_capital_asset', { p_tag: d.t, p_found: d.f === 'yes', p_location_key: d.l || null, p_note: d.n || null }, x => x.found ? 'Counted' : 'Recorded as not found')));
    bind('[data-dp]', 'click', (e, b) => formDialog('Dispose of the asset', [{ name: 'd', label: 'Date', type: 'date', required: true }, { name: 'm', label: 'How', required: true, placeholder: 'Auction, trade-in, scrap' },
      { name: 'b', label: 'Board action', required: true }], 'Dispose', d => act('dispose_capital_asset', { p_asset: b.dataset.dp, p_on: d.d, p_method: d.m, p_board_action: d.b }, 'Disposed'),
      'Someone other than the person who confirmed it, under the board\'s action.'));
  },

  // BF-27: leases and subscriptions, schedule only. GASB 87/96 guidance (V-10) is not supplied: no amortization.
  async 'Leases'() {
    const [rows, R] = await Promise.all([soft(sel('leases', '*', q => q.order('ends')), []), records(['vendor', 'account_code', 'contract'])]);
    main().innerHTML = head('Leases and subscriptions', 'Each lease or subscription with its terms and payment schedule.', '<button class="primary" id="addl">Add one</button>') +
      `<p class="pad">${pill('LEGAL REVIEW REQUIRED', 'bad')} The accounting guidance for leases and subscriptions has not been confirmed by an accountant, so no amortization, liability or right-to-use entry is made. This is the schedule only.</p>` +
      table(rows, [{ h: 'Code', k: 'id' }, { h: 'What', html: l => `${esc(l.what)}<div class="muted small">${esc(l.kind)} · ${esc(R.$name(l.vendor) || '')}</div>` },
        { h: 'Term', v: l => `${day(l.starts)} to ${day(l.ends)}` }, { h: 'Payment', num: true, v: l => `${money(l.payment, true)} ${l.frequency.toLowerCase()}` },
        { h: '', html: l => `<button class="ghost sm" data-sch="${esc(l.id)}">Schedule</button>` }], { empty: 'None recorded.' });
    bind('#addl', 'click', () => formDialog('Add a lease or subscription', [{ name: 'i', label: 'Code', required: true }, { name: 'k', label: 'Kind', type: 'select', options: ['Lease', 'Subscription'] },
      { name: 'w', label: 'What', required: true, full: true }, { name: 'v', label: 'Vendor', type: 'select', options: R.$list('vendor').map(v => ({ value: v.key, label: v.name })) },
      { name: 'a', label: 'Payments coded to', type: 'select', options: R.$list('account_code').map(a => ({ value: a.key, label: `${a.key} ${a.name}` })) },
      { name: 's', label: 'Starts', type: 'date', required: true }, { name: 'e', label: 'Ends', type: 'date', required: true }, { name: 'p', label: 'Payment', type: 'number', step: '0.01', required: true },
      { name: 'f', label: 'How often', type: 'select', options: ['Monthly', 'Quarterly', 'Annually'] }], 'Save',
      d => act('save_lease', { p_id: d.i, p_kind: d.k, p_what: d.w, p_vendor_key: d.v, p_account_key: d.a, p_starts: d.s, p_ends: d.e, p_payment: +d.p, p_frequency: d.f }, 'Saved')));
    bind('[data-sch]', 'click', async (e, b) => { const rows2 = await soft(rpc('lease_schedule', { p_id: b.dataset.sch }), []);
      openDialog(`${b.dataset.sch}: payment schedule`, table(Array.isArray(rows2) ? rows2 : [], [{ h: '#', k: 'n' }, { h: 'Due', v: r => day(r.due_on) }, { h: 'Payment', num: true, v: r => money(r.payment, true) },
        { h: 'Still to pay after this', num: true, v: r => money(r.remaining, true) }], { search: false }) + '<p class="muted small">LEGAL REVIEW REQUIRED: schedule only.</p>'); });
  },

  // BF-28: debt service. Bond sales come from Project Management as events; the district picks its own debt service
  // fund and accounts; payments post from that fund's cash.
  async Debt() {
    const [rows, sched, R] = await Promise.all([soft(rpc('outstanding_debt'), []), soft(sel('debt_schedule', '*', q => q.order('due_on')), []), records(['account_code'])]);
    const list = Array.isArray(rows) ? rows : [];
    main().innerHTML = head('Debt', 'Each bond series or note, its debt service schedule, and what is still owed. Payments come from the district\'s own debt service fund.', '<button class="primary" id="adddebt">Add or set up an issue</button>') +
      kpis([{ label: 'Outstanding principal', value: money(list.reduce((t, r) => t + +r.outstanding, 0)) },
        { label: 'Due in the next 90 days', value: money(sched.filter(s => !s.paid_on && (new Date(s.due_on) - Date.now()) / 864e5 <= 90).reduce((t, s) => t + +s.principal + +s.interest, 0)) }]) +
      table(list, [{ h: 'Issue', html: r => `<b>${esc(r.issue)}</b><div class="muted small">${esc(r.description || '')}</div>` }, { h: 'Par', num: true, v: r => money(r.par) },
        { h: 'Principal paid', num: true, v: r => money(r.principal_paid) }, { h: 'Outstanding', num: true, v: r => money(r.outstanding) },
        { h: 'Next', v: r => r.next_due ? `${day(r.next_due)}: ${money(r.next_amount, true)}` : 'Nothing scheduled' },
        { h: '', html: r => `<button class="ghost sm" data-sch="${esc(r.issue)}">Schedule</button>` }], { empty: 'No debt recorded.' });
    const fundAcct = R.$list('account_code').map(a => ({ value: a.key, label: `${a.key} ${a.name}` }));
    bind('#adddebt', 'click', () => formDialog('Debt issue', [{ name: 'i', label: 'Name (a bond series from Project Management keeps its name)', required: true }, { name: 'd', label: 'Description' },
      { name: 'p', label: 'Par', type: 'number', step: '0.01', required: true }, { name: 's', label: 'Sold or signed on', type: 'date' }, { name: 'f', label: 'Debt service fund (three digits)', required: true },
      { name: 'pa', label: 'Principal account', type: 'select', options: fundAcct }, { name: 'ia', label: 'Interest account', type: 'select', options: fundAcct }], 'Save',
      d => act('save_debt_issue', { p_id: d.i, p_description: d.d || null, p_par: +d.p, p_sale_date: d.s || null, p_fund: d.f, p_principal_key: d.pa, p_interest_key: d.ia }, 'Saved')));
    bind('[data-sch]', 'click', (e, b) => { const mine = sched.filter(s => s.issue === b.dataset.sch);
      openDialog(`${b.dataset.sch}: debt service`, table(mine, [{ h: 'Due', v: s => day(s.due_on) }, { h: 'Principal', num: true, v: s => money(s.principal, true) }, { h: 'Interest', num: true, v: s => money(s.interest, true) },
        { h: '', html: s => s.paid_on ? `Paid ${day(s.paid_on)}` : `<button class="ghost sm" data-pay="${s.due_on}">Pay</button>` }], { search: false, empty: 'No schedule yet.' }) +
        `<p class="formactions"><button class="ghost" id="setsch">Enter the schedule</button></p>`, dlg => {
        dlg.querySelectorAll('[data-pay]').forEach(x => x.addEventListener('click', () => formDialog('Pay debt service', [{ name: 'd', label: 'Paid on', type: 'date', required: true }], 'Pay',
          d => act('pay_debt_service', { p_issue: b.dataset.sch, p_due_on: x.dataset.pay, p_paid_on: d.d }, 'Paid and posted from the debt service fund'))));
        dlg.querySelector('#setsch').addEventListener('click', () => formDialog('Debt service schedule', [{ name: 'l', label: 'One per line: due date, principal, interest', type: 'textarea', required: true, full: true, placeholder: '2027-02-15, 0, 2500\n2027-08-15, 50000, 2500' }], 'Save',
          d => act('save_debt_schedule', { p_issue: b.dataset.sch, p_lines: d.l.split('\n').map(x => x.split(',').map(y => y.trim())).filter(x => x[0]).map(([due_on, p, i]) => ({ due_on, principal: +p || 0, interest: +i || 0 })) }, 'Schedule saved'),
          'The principal must add up to the par. Payments already made are kept.'));
      }); });
  },
};
export default pages;
