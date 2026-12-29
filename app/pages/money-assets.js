// Business and Finance: grants, capital assets, leases and debt (Phase 7). Split from money.js so no screen file grows past the size budget (app/tests/budget.test.mjs).
import { $, main, esc, money, num, day, sel, act, rpc, bind, toast, pill, status, table, kpis, head, card, records, peopleNames, formDialog, decide, openDialog } from '../ui.js';
import { SOURCES } from '../sources.js';
import { soft, reason } from './money.js';
import { todayIso, zone } from '../today.js';

const pages = {
  // BF-25: grants. The federal rules (V-12) have not been read: the award, budget to actual from the journal, and the reimbursement
  // worksheet. The period of availability is shown, not enforced; allowability is the district's own checklist.
  // Two awards may share a fund (0357): the date and the award year on the account say whose a cost is. The grant record in
  // Planning and Funding is the same grant; each side is offered what the other recorded, and nothing is typed twice.
  async Grants() {
    const [gs, lines, draws, said] = await Promise.all([soft(sel('grants', '*', q => q.order('period_end', { ascending: false })), []),
      soft(sel('grant_budget_lines', '*'), []), soft(sel('grant_draws', '*', q => q.order('requested_at', { ascending: false })), []), soft(rpc('finance_grant_records'), {})]);
    const heard = said || {}, today = todayIso(), recs = heard.records || [], recOf = g => recs.find(r => r.award === g.id), waiting = recs.filter(r => !r.award && r.status === 'Active');
    const recWords = r => `${esc(r.name)}, ${esc(r.school_year || '')}`, recLink = r => heard.opens ? `<a href="#/planning_funding/grants?grant=${encodeURIComponent(r.record)}">${recWords(r)}</a>` : recWords(r);
    main().innerHTML = head('Grants', 'Each award with its period, budget by object and funding source. What was spent comes from the journal; the worksheet says what to request.',
        '<button class="primary" id="newg">Add a grant</button>') +
      `<p class="pad muted small">${pill('Unverified', 'warn')} K12 Stack has not checked this screen against the federal grant rules (2 C.F.R. part 200) or TEA's grants handbook. Dates of availability are shown, never enforced, and allowability is the district's own checklist. The award's own terms govern.</p>` +
      (waiting.length ? card('Recorded by Planning and Funding, no award yet', table(waiting, [{ h: 'Grant', html: r => `<b>${recLink(r)}</b><div class="muted small">${[r.agency, r.identifier].filter(Boolean).map(esc).join(' · ')}</div>` },
        { h: 'Who answers for it', k: 'director_name' }, { h: 'Amount, as entered there', num: true, v: r => r.amount == null ? '' : money(r.amount) },
        { h: '', html: r => heard.can_manage ? `<button class="primary sm" data-from="${esc(r.record)}">Set up the award</button>` : '' }], { search: false })) : '') +
      table(gs, [{ h: 'Grant', html: g => `<b>${esc(g.id)}</b> ${esc(g.name)}<div class="muted small">Fund ${esc(g.fund)}${g.year_code ? `, award year ${esc(g.year_code)}` : ''}${g.local_code ? `, local code ${esc(g.local_code)}` : ''} · ${esc(g.funding_source)}${g.listing_number ? ` · ${esc(g.listing_number)}` : ''}</div>` },
        { h: 'Grant record', html: g => { const r = recOf(g); return r ? `${recLink(r)}${r.director_name ? `<div class="muted small">${esc(r.director_name)}</div>` : ''}` : '<span class="muted small">None in Planning and Funding yet</span>'; } },
        { h: 'Period', html: g => `${day(g.period_start)} to ${day(g.period_end)}${g.status === 'Closed' ? ' ' + pill('Closed') : g.period_end < today ? ' ' + pill('Ended', 'warn') : ''}` }, { h: 'Award', num: true, v: g => money(g.award_amount) },
        { h: 'Requested', num: true, v: g => money(draws.filter(d => d.grant_id === g.id).reduce((t, d) => t + +d.amount, 0)) },
        { h: '', html: g => `<button class="ghost sm" data-g="${esc(g.id)}">Budget to actual</button> <button class="ghost sm" data-w="${esc(g.id)}">Worksheet</button>${heard.can_manage ? ` <button class="ghost sm" data-e="${esc(g.id)}">Edit</button>` : ''}` }],
        { empty: 'No grants yet.' });
    const budget = g => lines.filter(l => l.grant_id === g.id).map(l => `${l.object}, ${l.amount}`).join('\n');
    const form = (g, r) => formDialog(g ? `Edit ${g.id}` : r ? `Set up the award for ${r.name}` : 'Add a grant', [...(g ? [] : [{ name: 'i', label: 'Code', required: true, placeholder: 'T1-2027' }]), { name: 'n', label: 'Name', required: true, value: g?.name || r?.name },
      { name: 'f', label: 'Fund (three digits)', required: true, value: g?.fund }, { name: 's', label: 'Funding source', type: 'select', value: g?.funding_source, options: ['Federal', 'Federal through the state', 'State', 'Local', 'Private'] },
      { name: 'a', label: 'Award amount', type: 'number', step: '0.01', required: true, value: g?.award_amount ?? r?.amount }, { name: 'p1', label: 'Period starts', type: 'date', required: true, value: g?.period_start || r?.period_start }, { name: 'p2', label: 'Period ends', type: 'date', required: true, value: g?.period_end || r?.period_end },
      { name: 'y', label: 'Award year on its accounts', value: g?.year_code, placeholder: '7', help: 'One digit. Needed when another award in this fund covers some of the same days. Each account of this award carries it.' },
      { name: 'lc', label: 'Local code on its accounts', value: g?.local_code, help: 'Only for a fund that holds two programs in the same year.' },
      { name: 'ag', label: 'Agency', value: g?.agency || r?.agency }, { name: 'l', label: 'Assistance listing', value: g?.listing_number }, { name: 'an', label: 'Award number', value: g?.award_number || r?.identifier }, { name: 'ad', label: 'Award date', type: 'date', value: g?.award_date },
      { name: 'ir', label: 'Indirect cost rate (decimal)', type: 'number', step: '0.0001', value: g?.indirect_rate, help: 'Kept on the record. The request worksheet does not work indirect cost out.' }, { name: 'rs', label: 'Rules that govern this award, as the award states them', full: true, value: g?.rule_set },
      { name: 'al', label: 'Allowability checklist', type: 'textarea', full: true, value: g?.allowability }, { name: 'b', label: 'Budget, one per line: object, amount', type: 'textarea', full: true, placeholder: '6119, 400000\n6399, 100000', value: g ? budget(g) : '' },
      ...(g ? [{ name: 'c', label: 'Status', type: 'select', value: g.status, options: ['Active', 'Closed'] }] : [])], 'Save',
      d => act('save_grant', { p_id: g?.id || d.i, p_name: d.n, p_fund: d.f, p_funding_source: d.s, p_period_start: d.p1, p_period_end: d.p2, p_award_amount: +d.a, p_agency: d.ag || null,
        p_listing_number: d.l || null, p_award_number: d.an || null, p_award_date: d.ad || null, p_indirect_rate: d.ir ? +d.ir : null, p_rule_set: d.rs || null, p_allowability: d.al || null,
        p_budget: Object.fromEntries(d.b.split('\n').map(x => x.split(',').map(y => y.trim())).filter(x => x[0]).map(([o, a]) => [o, +a])), p_year_code: d.y || null, p_local_code: d.lc || null, p_record: r?.record || null, p_closed: g ? d.c === 'Closed' : null }, x => `${x.id} saved`),
      r ? 'Filled in from the grant record in Planning and Funding. Once it is saved, the two are one grant.' : '');
    const costs = async (g, mine, through) => { let c; try { c = await rpc('grant_costs', { p_grant: g, p_award: mine, p_through: through || null }); } catch (err) { return toast(err.message, 'bad'); }
      openDialog(mine ? `${g}: what was spent` : `${g}: costs no award could be told for`, (mine ? '' : `<p class="small">These are in the same fund on days that more than one award covers, and their account does not say which award year it is for. They are counted on neither award. In Chart of accounts, give the account its award year, or move the cost to an account that has one.</p>`) +
        table(c.rows || [], [{ h: 'Date', v: x => day(x.date) }, { h: 'Entry', html: x => `${esc(x.entry)}${x.reverses ? `<div class="muted small">reverses ${esc(x.reverses)}</div>` : x.status === 'Reversed' ? '<div class="muted small">reversed</div>' : ''}` }, { h: 'Account', html: x => `${esc(x.account)}<div class="muted small">${esc(x.account_name)}</div>` },
          { h: 'What for', k: 'what' }, { h: 'Amount', num: true, v: x => money(x.amount, true) }], { empty: 'Nothing here.' })); };
    bind('#newg', 'click', () => form(null, null));
    bind('[data-e]', 'click', (e, b) => form(gs.find(x => x.id === b.dataset.e), null));
    bind('[data-from]', 'click', (e, b) => form(null, recs.find(x => x.record === b.dataset.from)));
    const actual = async g => { const rows = await soft(rpc('grant_budget_to_actual', { p_grant: g.id }), []);
      openDialog(`${g.id}: budget to actual`, `<p class="muted small">Costs in fund ${esc(g.fund)}${g.year_code ? ` with award year ${esc(g.year_code)}` : ''}, ${day(g.period_start)} to ${day(g.period_end)}. A reversal takes its entry off. The entry that closes the fiscal year is left out.</p>` +
        table(Array.isArray(rows) ? rows : [], [{ h: 'Object', k: 'object' }, { h: 'Budget', num: true, v: r => money(r.budget, true) }, { h: 'Actual', num: true, v: r => money(r.actual, true) },
          { h: 'Left', num: true, html: r => +r.remaining < 0 ? `<b>${money(r.remaining, true)}</b>` : money(r.remaining, true) }], { search: false }) +
        '<p class="formactions"><button class="ghost" id="gcost">The entries behind it</button></p>' + (g.allowability ? `<h3 class="dh">The district's allowability checklist</h3><p class="small">${esc(g.allowability)}</p>` : ''), dlg => dlg.querySelector('#gcost').addEventListener('click', () => costs(g.id, true))); };
    bind('[data-g]', 'click', (e, b) => actual(gs.find(x => x.id === b.dataset.g)));
    bind('[data-w]', 'click', async (e, b) => { let w; try { w = await rpc('grant_reimbursement', { p_grant: b.dataset.w }); } catch (err) { return toast(err.message, 'bad'); }
      openDialog(`${w.grant}: reimbursement worksheet`, `<dl class="facts"><div><dt>Spent to date</dt><dd><button class="linkbtn" id="wspent">${money(w.spent, true)}</button></dd></div><div><dt>Already requested</dt><dd>${money(w.requested, true)}</dd></div>
        <div><dt>Received</dt><dd>${money(w.received, true)}</dd></div><div><dt>Request now</dt><dd><b>${money(w.request_now, true)}</b></dd></div></dl>
        ${+w.requested_over > 0 ? `<p>${pill('Requested too much', 'bad')} ${money(w.requested_over, true)} more was requested than the award's costs support now. A cost was reversed or moved after the request. Settle it with the agency as the award says.</p>` : ''}
        ${+w.no_award_entries > 0 ? `<p>${pill('Not counted', 'warn')} <button class="linkbtn" id="wloose">${money(w.no_award, true)} in ${num(w.no_award_entries)} ${w.no_award_entries === 1 ? 'entry' : 'entries'}</button> could belong to more than one award in this fund.</p>` : ''}
        ${w.outside_period ? `<p>${pill('After the period', 'warn')} The grant period ended ${day(w.period_end)}.</p>` : ''}<p class="muted small">${esc(w.note)}</p>
        <p class="formactions"><button class="primary" id="draw" ${+w.request_now > 0 ? '' : 'disabled'}>Record the request</button></p>`, dlg => {
        dlg.querySelector('#wspent').addEventListener('click', () => costs(w.grant, true, w.through)); dlg.querySelector('#wloose')?.addEventListener('click', () => costs(w.grant, false, w.through));
        dlg.querySelector('#draw').addEventListener('click', () =>
          formDialog('Record the request', [{ name: 'a', label: 'Amount', type: 'number', step: '0.01', value: w.request_now, required: true }], 'Save',
            d => act('request_grant_draw', { p_grant: w.grant, p_through: w.through, p_amount: +d.a }, x => `${x.id} recorded`))); }); });
    const asked = decodeURIComponent((location.hash.split('?grant=')[1] || '').split('&')[0]), one = asked && gs.find(x => x.id === asked);   // opened from the grant record
    if (one) await actual(one);
  },

  // BF-26: the capital asset register. An asset is the shared asset record IT and Work Order use; this is its accounting
  // view. Depreciation and the one list over all three stacks are in app/asset-tools.js (0369).
  async 'Capital assets'() {
    const T = await import('../asset-tools.js'), at = new URLSearchParams(location.hash.split('?')[1] || ''), view = at.get('view');
    if (view === 'depreciation') return T.depreciation(+at.get('fy') || null);
    if (view === 'every-list') return T.everyList();
    const [rows, counts, R, P, people, th] = await Promise.all([soft(sel('capital_assets', '*', q => q.order('acquired_on', { ascending: false })), []),
      soft(sel('capital_asset_counts', '*', q => q.order('counted_at', { ascending: false })), []), records(['asset', 'device', 'location', 'account_code']), peopleNames(),
      soft(sel('people', 'id,full_name', q => q.eq('active', true).order('full_name')), []), soft(sel('settings', 'value', q => q.eq('key', 'capital_asset_threshold')), [])]);
    const thv = th[0]?.value, active = rows.filter(r => r.status === 'Active'), counted = new Set(counts.map(c => c.asset));
    main().innerHTML = head('Capital assets', 'The register: what the district owns above its threshold, where it is, who keeps it, and how it left. A received order at or above the threshold proposes an asset.',
        '<button class="ghost" id="addx">Add an existing asset</button> <button class="primary" id="cnt">Count</button>') + T.viewLinks('Register') +
      `<p class="pad muted small">${thv == null ? `${pill('Threshold not set', 'warn')} Set the district's capital asset threshold in Settings; nothing is proposed until then.` : `Threshold: ${money(+thv)} (the district's own).`}
        The register keeps cost. What each asset has lost in value is under Depreciation.</p>` +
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
    bind('#addx', 'click', () => formDialog('Add an asset another office keeps', [{ name: 'a', label: 'Asset', type: 'select', options: [...R.$list('asset'), ...R.$list('device')].map(a => ({ value: a.key, label: `${a.key} ${a.name}` })) },
      { name: 'c', label: 'Cost', type: 'number', step: '0.01', required: true }, { name: 'd', label: 'Acquired', type: 'date', required: true }, { name: 't', label: 'Tag', required: true },
      { name: 'p', label: 'Custodian', type: 'select', options: ppl }], 'Add',
      d => act('add_capital_asset', { p_asset_key: d.a, p_cost: +d.c, p_acquired_on: d.d, p_tag: d.t, p_custodian: d.p || null }, 'Added to the register'), 'It stays the same record that office uses.'));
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

  // BF-31: the papers an auditor asks the district to prepare, each tied to the ledger where the ledger holds it.
  async 'Working papers'() {
    const asOf = (location.hash.split('?as=')[1] || todayIso()).slice(0, 10);
    const wp = await soft(rpc('audit_working_papers', { p_as_of: asOf }), null);
    if (!wp?.allowed) { main().innerHTML = head('Working papers', wp?.reason || 'Not available.'); return; }
    const csv = (name, rows) => { if (!rows?.length) return toast('Nothing to download', 'bad'); const keys = Object.keys(rows[0]);
      const body = [keys.join(','), ...rows.map(r => keys.map(k => JSON.stringify(r[k] ?? '')).join(','))].join('\n');
      const a = document.createElement('a'); a.href = URL.createObjectURL(new Blob([body], { type: 'text/csv' })); a.download = `${name}-${asOf}.csv`; a.click(); };
    const tie = (list, ledger) => +list === +ledger ? pill('Ties to the ledger') : pill(`Ledger ${money(ledger, true)}: differs by ${money(+ledger - +list, true)}`, 'warn');
    const fa = wp.capital_assets || {};
    main().innerHTML = head('Working papers', `Prepared by client, as of ${day(asOf)}. ${wp.note}`, `<input type="date" id="asof" aria-label="As of" value="${asOf}">`) +
      card('Trial balance', `<p class="pad">${wp.trial_balance.balanced ? pill('Debits equal credits') : pill('Out of balance', 'bad')} Debits ${money(wp.trial_balance.debits, true)}, credits ${money(wp.trial_balance.credits, true)}.
        <button class="ghost sm" data-csv="tb">Download</button></p>`) +
      card('Bank reconciliations', table(wp.bank_reconciliations || [], [{ h: 'Account', v: r => `${r.bank_account} ${r.name}` }, { h: 'Statement', v: r => r.statement_date ? day(r.statement_date) : 'None' },
        { h: 'Adjusted bank', num: true, v: r => r.adjusted_balance == null ? '' : money(r.adjusted_balance, true) }, { h: 'Book', num: true, v: r => r.book_balance == null ? '' : money(r.book_balance, true) },
        { h: '', html: r => r.statement_date ? (+r.difference === 0 && r.signed ? pill('Reconciled and signed') : pill(r.signed ? `Differs by ${money(r.difference, true)}` : 'Not signed', 'warn')) : '' }], { search: false })) +
      card('Open payables', `<p class="pad">${num(wp.payables.rows.length)} invoices, ${money(wp.payables.total, true)}. ${tie(wp.payables.total, wp.payables.ledger)} <button class="ghost sm" data-csv="ap">Download</button></p>`) +
      card('Open receivables', `<p class="pad">${num(wp.receivables.rows.length)} ${wp.receivables.rows.length === 1 ? 'receivable' : 'receivables'}; ${money(wp.receivables.total, true)} posted, ${money(wp.receivables.tracked_only, true)} tracked from Facility Rental.
        ${tie(wp.receivables.total, wp.receivables.ledger)} <button class="ghost sm" data-csv="ar">Download</button></p>`) +
      card(`Capital assets, fiscal year ${esc(fa.fiscal_year)}`, `<dl class="facts"><div><dt>Beginning</dt><dd>${money(fa.beginning, true)}</dd></div><div><dt>Additions</dt><dd>${money(fa.additions, true)}</dd></div>
        <div><dt>Disposals</dt><dd>${money(fa.disposals, true)}</dd></div><div><dt>Ending</dt><dd>${money(fa.ending, true)}</dd></div></dl><p class="pad muted small">${esc(fa.note)}</p>`);
    bind('#asof', 'change', (e, el) => { location.hash = `#/business_office/working-papers?as=${el.value}`; });
    bind('[data-csv]', 'click', (e, b) => csv(b.dataset.csv, b.dataset.csv === 'tb' ? wp.trial_balance.rows : b.dataset.csv === 'ap' ? wp.payables.rows : wp.receivables.rows));
  },

  // BF-33: the monthly board financial report, produced at the district's choice, and its public page setting.
  async 'Board report'() {
    const m = (location.hash.split('?m=')[1] || new Date().toLocaleDateString('en-CA', { timeZone: zone.tz }).slice(0, 7)).slice(0, 7);
    const [r, saved] = await Promise.all([soft(rpc('board_financial_report', { p_month: `${m}-01` }), null), soft(sel('board_financial_reports', 'id,month,sha256,saved_at', q => q.order('saved_at', { ascending: false })), [])]);
    if (!r?.allowed) { main().innerHTML = head('Board report', r?.reason || 'Not available.'); return; }
    main().innerHTML = head('Monthly board financial report', `${day(r.month)} through ${day(r.through)}. ${r.note}`,
        `<input type="month" id="mon" aria-label="Month" value="${m}"> <button class="ghost" id="printbr">Print</button> <button class="primary" id="savebr">Save to the record</button>`) +
      card('Budget to actual by fund', table(r.budget_to_actual, [{ h: 'Fund', k: 'fund' }, { h: 'Budget', num: true, v: x => money(x.budget) }, { h: 'Encumbered', num: true, v: x => money(x.encumbered) },
        { h: 'Spent', num: true, v: x => money(x.actual) }, { h: 'Left', num: true, v: x => money(x.remaining) }], { search: false })) +
      card('Cash by bank account', table(r.cash, [{ h: 'Account', k: 'bank_account' }, { h: 'Balance', num: true, v: x => money(x.balance, true) }], { search: false })) +
      card('Payments', r.payments_threshold == null ? '<p class="pad muted">The district has not set a reporting amount (Settings), so no payments are listed.</p>'
        : table(r.payments, [{ h: 'Paid', v: x => day(x.paid_on) }, { h: 'To', k: 'payee' }, { h: 'Amount', num: true, v: x => money(x.amount, true) }], { search: false, empty: `No payments of ${money(r.payments_threshold)} or more.` })) +
      card('Saved reports', table(saved, [{ h: 'Month', v: x => day(x.month) }, { h: 'Saved', v: x => day(x.saved_at) }, { h: 'SHA-256', html: x => `<span class="small" style="word-break:break-all">${esc(x.sha256)}</span>` }],
        { search: false, empty: 'None saved yet.' }) + '<p class="pad muted small">The public spending page is off unless the district turns it on in Settings (Public spending page). It never shows bank details, tax ids or payments to employees.</p>');
    bind('#mon', 'change', (e, el) => { location.hash = `#/business_office/board-report?m=${el.value}`; });
    bind('#printbr', 'click', () => window.print());
    bind('#savebr', 'click', () => act('save_board_financial_report', { p_month: `${m}-01` }, x => `Saved as ${x.id}`));
  },
};
export default pages;
