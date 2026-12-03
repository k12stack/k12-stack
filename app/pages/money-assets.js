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
};
export default pages;
