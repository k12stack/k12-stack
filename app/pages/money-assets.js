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
};
export default pages;
