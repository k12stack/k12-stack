// Business and Finance: Overview, Budget and Chart of accounts, and the helpers the stack's other page files share
// (money-purchasing.js, money-payables.js, money-ledger.js). The server decides who may do what.
import { $, main, esc, money, big, num, day, when, pct, sel, act, rpc, bind, pill, status, bar, table, kpis, head, card, records, peopleNames, formDialog, decide, explainBtn, toRows } from '../ui.js';
import { SOURCES } from '../sources.js';

export const LOOK = ['vendor', 'account_code', 'contract', 'location', 'item'];
export const fy = () => { const d = new Date(); return d.getMonth() >= 6 ? d.getFullYear() + 1 : d.getFullYear(); };   // FY ends June 30
export const AP_OPEN = ['Needs coding', 'Waiting on receiving', 'Match exception', 'Possible duplicate', 'Ready for approval', 'Needs second approval', 'On hold'];
export const CAPITAL = 'Construction pay application';   // paid through AP from bond funds, not the operating budget
const RULES = ['board_threshold', 'competitive_threshold', 'ap_second_approval', 'ap_match_tolerance', 'prompt_pay_days'];
/** The district's own settings behind Finance decisions, by key: { value, basis, label } */
export const rules = async () => Object.fromEntries((await sel('settings', 'key,value,basis,label', q => q.in('key', RULES))).map(x => [x.key, x]));
export const amt = s => s == null ? null : Number(typeof s.value === 'object' ? NaN : s.value);
export const link = (page, html) => `<a href="#/business_office/${page}">${html}</a>`;
export const soft = async (p, d) => { try { return await p; } catch { return d; } };   // a table or function the database doesn't have yet
export const reason = (title, label, run) => formDialog(title, [{ name: 'r', label, type: 'textarea', required: true, full: true }], 'Save', d => run(d.r));
/** The full state account code, from the segments saved with the account and the budget year's last digit */
export const stateCode = (rec, fyr) => { const f = rec?.data?.fasrg; return f ? `${f.fund}-${f.function}-${f.object}.${f.sub}-${f.org}-${String(fyr).slice(-1)}${f.pic}` : ''; };
export const exact = n => `<span title="${money(n, true)}">${big(n)}</span>`;
/** What the ledger calls money arriving, by the FASRG object class of the account it is coded to (BF-01, BF-21) */
export const CALLS = { revenue: 'Revenue', other_source: 'An other resource', expenditure: 'A refund of an expenditure',
                liability: 'Held for someone else', asset: 'An amount already owed', clearing: 'Not sorted yet' };

// UX-02: what needs me today. Everyone but the finance chiefs and the superintendent sees this instead of the tiles;
// they see it above them. needs_me() lists only what the person may decide, never their own work.
let fullOverview = false;
const needsMe = (items, chief) => {
  const kinds = [...new Set(items.map(i => i.kind))];
  const due = i => i.days_left == null ? '' : +i.days_left < 0 ? pill(`${-i.days_left} days late`, 'bad') : +i.days_left <= 5 ? pill(`${i.days_left} days left`, 'warn') : `<span class="muted small">${i.days_left} days left</span>`;
  return card(`What needs you today${items.length ? ` (${items.length})` : ''}`,
    (items.length ? `<div class="needs">${kpis(kinds.map(k => ({ label: k, value: toRows(items.filter(i => i.kind === k).length) })))}</div>` : '') +
    table(items, [{ h: '', html: i => pill(i.kind) }, { h: 'What', html: i => `<b>${esc(i.title || i.id)}</b><div class="muted small">${esc(i.id)}</div>` },
      { h: 'Why', html: i => `<span class="small">${esc(i.why || '')}</span>` }, { h: 'Due', html: due }, { h: '', html: i => link(i.link, 'Open') }],
      { search: false, empty: 'Nothing is waiting on you. Anything that needs your decision will show up here.' }) +
    (chief ? '' : `<p class="pad"><button class="ghost sm" id="fullov">${fullOverview ? 'Hide' : 'Show'} the whole overview</button></p>`));
};

// UX-09: guided setup. Shown on the Overview until every step is done; each step says what it unlocks.
const setupCard = sc => !sc?.allowed || sc.complete ? '' : card(`Set up Business and Finance (${sc.done} of ${sc.total} done)`,
  table(sc.steps, [{ h: '', html: x => x.done ? pill('Done', 'ok') : pill('To do', 'warn') },
    { h: 'Step', html: x => `<b>${esc(x.title)}</b><div class="muted small">${esc(x.detail)}</div>` },
    { h: 'Unlocks', html: x => `<span class="small">${esc(x.unlocks)}</span>` },
    { h: '', html: x => x.done ? '' : `${link(x.page, 'Open')}<div class="muted small">${esc(x.how)}</div>` }], { search: false }));

const pages = {
  async Overview() {
    const [mine, chief, sc] = await Promise.all([soft(rpc('needs_me'), []), soft(rpc('finance_chief'), true), soft(rpc('finance_setup_checklist'), null)]);
    if (!chief && !fullOverview) {
      main().innerHTML = head('Business and Finance', 'What is waiting on you, most urgent first. Only decisions you are allowed to make are listed, never your own work.') + setupCard(sc) + needsMe(mine || [], false);
      bind('#fullov', 'click', () => { fullOverview = true; pages.Overview(); });
      return;
    }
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
      setupCard(sc) + needsMe(mine || [], chief) +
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
          { empty: 'No bank accounts recorded yet.', download: false }) +
        table(cashFund, [
          { h: 'Fund', html: f => `<b>${esc(f.fund)}</b> <span class="muted">${esc(f.fund_name || '')}</span>` },
          { h: 'Cash account', k: 'account_key' },
          { h: 'Received', num: true, html: f => link('journal', money(f.received, true)) },
          { h: 'Paid out', num: true, html: f => link('journal', money(f.paid_out, true)) },
          { h: 'Cash', num: true, html: f => link('journal', money(f.balance, true)) + explainBtn('cash', f.fund) },
          { h: '', html: f => f.bank_account ? '' : pill('Not in a bank account', 'bad') }]) +
        (unbanked && unbanked.length ? `<p class="small" style="padding:0 16px">${pill('Needs attention', 'bad')}
            ${unbanked.length} cash ${unbanked.length === 1 ? 'account holds' : 'accounts hold'} money that no bank account claims, so it cannot be reconciled. Say which bank it is in on ${link('bank-accounts', 'Bank accounts')}.</p>` : '') +
        (cashFund.some(f => +f.balance < 0) ? `<p class="muted small" style="padding:0 16px 12px">Cash reads negative because the ledger holds more payments going out than receipts coming in. Receipts and deposits are built, on ${link('receipts', 'Receipts')} \u2014 what is missing is the balance the district starts with, which arrives at switch-over, and the tax and state-aid revenue a full year brings in.</p>` : '<p class="muted small" style="padding:0 16px 12px">&nbsp;</p>')) : '') +
      kpis([{ label: 'Operating budget', value: link('budget', exact(B)), sub: `${ops.length} accounts · ${money(B)}` },
            { label: 'Encumbered (open POs)', value: link('purchase-orders', exact(E)), sub: `${pct(E, B)}% of budget · ${money(E)}` },
            { label: 'Spent', value: link('general-ledger', exact(S)), sub: `${pct(S, B)}% of budget · ${money(S)}` },
            { label: 'Available', value: link('budget', exact(B - E - S)), sub: `${money(B - E - S)} · budget less encumbrances and spending`, tone: 'ok' },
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
    bind('#fullov', 'click', () => { fullOverview = false; pages.Overview(); });
  },

  // BF-16: next year's budget, built in versions. A campus or department sees and asks for only its own lines.
  async "Next year's budget"() {
    const [vers, orgs, R, P] = await Promise.all([
      soft(sel('budget_versions', '*', q => q.order('fiscal_year', { ascending: false }).order('created_at', { ascending: false })), []),
      soft(sel('budget_organizations', '*', q => q.order('code')), []), records(['account_code', 'location']), peopleNames()]);
    const v = vers.find(x => x.status === 'Open') || vers[0];
    const [lines, roll] = v ? await Promise.all([soft(sel('budget_version_lines', '*', q => q.eq('version', v.id)), []), soft(rpc('budget_rollup', { p_version: v.id }), [])]) : [[], []];
    const acct = id => R.$list('account_code').find(a => a.id === id) || {};
    const total = roll.find(r => r.level === 'total');
    const [proj, posns] = await Promise.all([soft(rpc('position_projection'), []), soft(sel('position_budget', '*', q => q.order('position')), [])]);   // BF-17
    const [steps, adopt] = v && v.kind !== 'Working' ? await Promise.all([soft(rpc('budget_adoption_steps', { p_version: v.id }), []),   // BF-18
      soft(sel('budget_adoptions', '*', q => q.eq('version', v.id)), [])]) : [[], []];
    const ad = adopt[0], isProp = v?.kind === 'Proposed' && v.status === 'Open', isAdopted = v?.kind === 'Adopted';
    const law = ['tec44002', 'tec44004b', 'tec440041', 'tec44004f', 'tec440051', 'tec44005'].map(k => SOURCES[k]);
    const adoptCard = !v ? '' : v.kind === 'Working'
      ? (v.status === 'Open' ? card('Taking it to the board', `<p class="pad">When the lines are ready, this working version becomes the proposed budget the superintendent presents (${esc(SOURCES.tec44002.cite)}). The working version is then locked; campuses and departments can still ask for changes on the proposed one until the board adopts it.</p><p class="pad"><button class="ghost sm" id="propose">Make this the proposed budget</button></p>`) : '')
      : card('Adoption', table(steps, [
          { h: 'Step', html: r => `<b>${esc(r.name)}</b><div class="muted small">${esc(r.law)}</div>` },
          { h: '', html: r => status(r.done ? 'Done' : r.problem ? 'Needs attention' : 'Not yet') },
          { h: 'Date', v: r => r.on_date ? day(r.on_date) : '' },
          { h: 'Details', html: r => [r.detail && `<span class="small">${esc(r.detail)}</span>`, r.problem && `<div class="small"><b>${esc(r.problem)}</b></div>`, r.note && `<div class="muted small">${esc(r.note)}</div>`].filter(Boolean).join('') }],
          { search: false, empty: 'The checklist is not available.' }) +
        `<p class="pad">${isProp ? '<button class="ghost sm" id="notice">Record the meeting and notice</button> <button class="ghost sm" id="adopt">Record the board\'s adoption</button>' : ''}
          ${isAdopted ? '<button class="ghost sm" id="posted">Record the website posting</button> <button class="ghost sm" id="filed">Record filing with TEA</button> <button class="ghost sm" id="adoc">Download the adopted budget</button>' : ''}</p>` +
        (ad?.document_sha256 ? `<p class="muted small pad">The adopted budget was archived when it was recorded. Its SHA-256 is <span style="font-variant-numeric:tabular-nums;word-break:break-all">${esc(ad.document_sha256)}</span>. A downloaded copy that hashes to anything else has been changed.</p>` : '') +
        `<p class="muted small pad">${law.map(x => esc(x.cite)).join(' · ')}. Checked ${esc(SOURCES.tec44004b.verified)} against the Education Code the owner supplied. The State Board of Education's dates and the Comptroller's notice form are not in that file, so no deadline is computed and the notice's wording is not checked.</p>`);
    main().innerHTML = head("Next year's budget", 'Built in versions before the board adopts it. Each campus and department sees and asks for its own lines, with a reason; finance sees all of them and the roll-up. Nothing here changes this year\'s available budget.',
        '<button class="primary" id="startbv">Start a version</button>') +
      (v ? kpis([{ label: `${v.id}, fiscal year ${v.fiscal_year - 1}–${String(v.fiscal_year).slice(2)}`, value: `${esc(v.kind)}, ${esc(v.status.toLowerCase())}`, sub: esc(v.note || '') },
                 { label: 'Lines', value: toRows(lines.length) }, { label: 'Total', value: toRows(money(total?.amount || 0, true)) },
                 { label: 'Asked for, with a reason', value: toRows(lines.filter(l => l.justification).length) }]) : '') +
      adoptCard +
      (v ? card('Lines', table(lines, [
          { h: 'Account', html: l => `<b>${esc(acct(l.account).key || '')}</b> <span class="muted">${esc(acct(l.account).name || '')}</span>` },
          { h: 'Organization', v: l => orgs.find(o => o.code === l.organization)?.name || l.organization || '' },
          { h: 'Amount', num: true, v: l => money(l.amount, true) },
          { h: 'Why', html: l => l.justification ? `<span class="small">${esc(l.justification)}</span><div class="muted small">${esc(P[l.requested_by] || '')} ${day(l.requested_at)}</div>` : '' },
          { h: '', html: l => v.status === 'Open' ? `<button class="ghost sm" data-ask="${esc(acct(l.account).key)}">Ask</button>` : '' }],
          { empty: 'No lines you can see. A campus or department sees only its own organization\'s lines.' })) +
        card('Roll-up', ['fund', 'function', 'organization'].map(k => `<h3 class="dh">By ${k}</h3>` + table(roll.filter(r => r.level === k),
          [{ h: '', k: 'name' }, { h: 'Lines', num: true, v: r => num(r.lines) }, { h: 'Amount', num: true, v: r => money(r.amount, true) }], { search: false })).join(''))
        : card('No version yet', '<p class="pad">Finance starts next year\'s budget from this year\'s adopted budget, from last year\'s actuals, or from zero.</p>')) +
      card('Positions', `<p class="muted small pad">Salaries are most of the budget. Positions and pay come from the Human Resource Stack, as it announces them: each position's FTE, account and status, and each approved pay rate. Finance estimates a vacancy's cost and proposes new positions. Benefits and retirement use the district's own rates (Settings).</p>` +
        (proj.length ? table(proj, [{ h: 'Account', html: r => `<b>${esc(r.account_key || 'No account')}</b> <span class="muted">${esc(r.account_name || '')}</span>` },
          { h: 'Filled', num: true, v: r => num(r.filled) }, { h: 'Vacant', num: true, v: r => num(r.vacant) }, { h: 'Proposed', num: true, v: r => num(r.proposed) },
          { h: 'FTE', num: true, v: r => (+r.fte).toFixed(2) }, { h: 'Salaries', num: true, v: r => money(r.salaries, true) },
          { h: 'Benefits', num: true, v: r => r.benefits == null ? 'Rate not set' : money(r.benefits, true) }, { h: 'Retirement', num: true, v: r => r.retirement == null ? 'Rate not set' : money(r.retirement, true) },
          { h: 'Total', num: true, html: r => `<b>${money(r.total, true)}</b>` }, { h: '', html: r => r.note ? `<span class="small">${esc(r.note)}</span>` : '' }], { search: false })
          + table(posns.filter(p => ['Vacant', 'Proposed'].includes(p.status)), [{ h: 'Position', html: p => `<b>${esc(p.title)}</b> <span class="muted small">${esc(p.position)}</span>` },
              { h: 'Status', html: p => status(p.status) }, { h: 'FTE', num: true, v: p => (+p.fte).toFixed(2) },
              { h: 'Cost for the year', num: true, v: p => p.annual_rate == null ? 'Not estimated' : money(p.annual_rate, true) }, { h: 'Why', k: 'justification' },
              { h: '', html: p => p.status === 'Vacant' && p.rate_source !== 'approved pay rate' ? `<button class="ghost sm" data-est="${esc(p.position)}">Estimate</button>` : '' }],
              { search: false, empty: 'No vacancies or proposals.' })
          : '<p class="pad">No positions yet. They come from the Human Resource Stack as it announces them; if that stack is off for this district, there are none to show.</p>') +
        '<p class="pad"><button class="ghost sm" id="newpos">Propose a position</button></p>') +
      card('Organizations', table(orgs, [{ h: 'Code', k: 'code' }, { h: 'Name', k: 'name' }, { h: 'Campus', v: o => R.$name(o.location) || '' }, { h: 'Department', v: o => o.department || '' }],
        { search: false, empty: 'No organization codes mapped yet. Until they are, only finance sees the lines.' }) + '<p class="pad"><button class="ghost sm" id="neworg">Map an organization</button></p>');
    bind('[data-ask]', 'click', (e, b) => { const l = lines.find(x => acct(x.account).key === b.dataset.ask);
      formDialog(`Ask for ${b.dataset.ask}`, [{ name: 'a', label: 'Amount for the year', type: 'number', step: '0.01', min: 0, required: true, value: l?.amount },
        { name: 'j', label: 'Why', required: true, full: true, placeholder: 'What the money is for, so finance and the board can weigh it' }], 'Save request',
        d => act('save_budget_request', { p_version: v.id, p_account_key: b.dataset.ask, p_amount: +d.a, p_justification: d.j }, 'Saved')); });
    bind('#propose', 'click', () => act('propose_budget', { p_version: v.id }, x => `${x.id} is the proposed budget`));
    bind('#notice', 'click', () => formDialog('The meeting and the notice', [
      { name: 'm', label: 'Meeting date and time', type: 'datetime-local', required: true, value: ad?.meeting_at ? ad.meeting_at.slice(0, 16) : '' },
      { name: 'p', label: 'Where', required: true, value: ad?.meeting_place || '', placeholder: 'Board room, central office' },
      { name: 'n', label: 'Newspaper', required: true, value: ad?.notice_newspaper || '' },
      { name: 'd', label: 'Date the notice ran', type: 'date', required: true, value: ad?.notice_published_on || '' },
      { name: 's', label: 'Date the summary was posted', type: 'date', value: ad?.summary_posted_on || '' },
      { name: 'w', label: 'Where the summary is posted', value: ad?.summary_where || '', placeholder: 'Web address' },
      { name: 't', label: 'Tax rate', type: 'select', value: ad?.tax_rate_first ? 'first' : 'after', options: [{ value: 'after', label: 'Adopted after the budget, or not yet' }, { value: 'first', label: 'Adopted first (§ 44.004(j))' }] },
      { name: 'r', label: 'Date the tax rate was adopted, if it was', type: 'date', value: ad?.tax_rate_adopted_on || '' }], 'Save',
      d => act('record_budget_notice', { p_version: v.id, p_meeting_at: new Date(d.m).toISOString(), p_meeting_place: d.p, p_published_on: d.d, p_newspaper: d.n,
        p_summary_posted_on: d.s || null, p_summary_where: d.w || null, p_tax_rate_first: d.t === 'first', p_tax_rate_adopted_on: d.r || null },
        x => (x.warnings || []).length ? x.warnings.join(' ') : `Saved. The notice ran ${x.days_before} days before the meeting.`),
      `${esc(SOURCES.tec44004b.text)} ${esc(SOURCES.tec440041.text)}`));
    bind('#adopt', 'click', () => formDialog('The board adopted the budget', [
      { name: 'd', label: 'Date the board adopted it', type: 'date', required: true },
      { name: 'b', label: 'Board action', required: true, placeholder: 'Minutes item, for example MIN 2027-06-18 item 9', full: true }], 'Record the adoption',
      d => act('adopt_budget', { p_version: v.id, p_adopted_on: d.d, p_board_action: d.b }, x => `Adopted: ${x.lines} lines, ${money(x.total, true)}. Keep it posted until ${day(x.keep_posted_until)}.`),
      'Recording it locks the version for good, writes its lines into the adopted budget for the year, and archives the budget as a sealed document. Changes after this are amendments (Tex. Educ. Code § 44.006).'));
    bind('#posted', 'click', () => formDialog('Posted on the website', [{ name: 'd', label: 'Date posted', type: 'date', required: true }, { name: 'w', label: 'Web address', required: true, full: true }], 'Save',
      d => act('record_adopted_budget_step', { p_version: v.id, p_step: 'posted', p_on: d.d, p_where: d.w }, 'Saved'), esc(SOURCES.tec440051.text)));
    bind('#filed', 'click', () => formDialog('Filed with TEA', [{ name: 'd', label: 'Date filed', type: 'date', required: true }], 'Save',
      d => act('record_adopted_budget_step', { p_version: v.id, p_step: 'filed', p_on: d.d }, 'Saved'), esc(SOURCES.tec44005.text)));
    bind('#adoc', 'click', () => { const a = document.createElement('a');
      a.href = URL.createObjectURL(new Blob([ad.document_text], { type: 'text/plain;charset=utf-8' })); a.download = `adopted-budget-${v.fiscal_year}-${v.id}.txt`; a.click(); });
    bind('#startbv', 'click', () => formDialog('Start a budget version', [
      { name: 'y', label: 'Fiscal year (the year it ends)', type: 'number', required: true, value: fy() + 1 },
      { name: 'f', label: 'Start from', type: 'select', options: [{ value: 'adopted', label: "This year's adopted budget" }, { value: 'actuals', label: "Last year's actuals" }, { value: 'zero', label: 'Zero: every line is asked for' }] }],
      'Start', d => act('start_budget', { p_fiscal_year: +d.y, p_from: d.f }, x => `${x.id}: ${x.lines} lines`)));
    bind('[data-est]', 'click', (e, b) => formDialog(`Estimate ${b.dataset.est}`, [{ name: 'a', label: 'Cost for the year', type: 'number', step: '0.01', min: 0.01, required: true }],
      'Save', d => act('estimate_position_cost', { p_position: b.dataset.est, p_annual_rate: +d.a }, 'Saved'), 'An approved pay rate from Human Resource replaces the estimate when the position is filled.'));
    bind('#newpos', 'click', () => formDialog('Propose a position', [
      { name: 't', label: 'Title', required: true }, { name: 'a', label: 'Paid from', type: 'select', options: R.$list('account_code').map(x => ({ value: x.key, label: `${x.key} ${x.name}` })) },
      { name: 'f', label: 'FTE', type: 'number', step: '0.05', min: 0.05, max: 1, value: 1 }, { name: 'r', label: 'Cost for the year', type: 'number', step: '0.01', min: 0.01, required: true },
      { name: 'j', label: 'Why the district needs it', required: true, full: true }], 'Propose',
      d => act('save_position_proposal', { p_title: d.t, p_account_key: d.a, p_fte: +d.f, p_annual_rate: +d.r, p_justification: d.j, p_position: null }, x => `${x.position} proposed`),
      'A proposal is next year\'s budget only. Human Resource creates the position if the board funds it.'));
    bind('#neworg', 'click', () => formDialog('Map an organization code', [
      { name: 'c', label: 'Organization code', required: true, placeholder: '101' }, { name: 'n', label: 'Name', required: true },
      { name: 'l', label: 'Campus', type: 'select', options: [{ value: '', label: 'Not a campus' }, ...R.$list('location').map(x => ({ value: x.key, label: x.name }))] },
      { name: 'd', label: 'Department (org unit id)', placeholder: 'maintenance' }], 'Save',
      d => act('save_budget_organization', { p_code: d.c, p_name: d.n, p_location_key: d.l || null, p_department: d.d || null }, 'Saved')));
  },

  async Budget() {
    const [rows, ledger, accts, transfers, P] = await Promise.all([sel('budget_status', '*', q => q.order('key')), sel('ledger', 'account,kind,amount'),
      soft(sel('records', 'id,key,name,data', q => q.eq('kind', 'account_code')), []), soft(sel('budget_transfers', '*', q => q.order('created_at', { ascending: false })), null), peopleNames()]);
    const byKey = Object.fromEntries(accts.map(a => [a.key, a])), byId = Object.fromEntries(accts.map(a => [a.id, a]));
    const fn = a => a?.data?.fasrg?.function || (a?.name || '').split('-')[1] || '';
    // BF-19: amendments. Revenue or expenditure comes from the object code (5xxx and 7xxx revenue and other sources).
    const [amends, amLines, needSet] = await Promise.all([soft(sel('budget_amendments', '*', q => q.order('prepared_at', { ascending: false })), null),
      soft(sel('budget_amendment_lines', '*'), []), soft(sel('settings', 'value', q => q.eq('key', 'amendment_needs_board')), [])]);
    const isRev = a => ['5', '7'].includes(String(a?.data?.fasrg?.object || '').slice(0, 1));
    const effect = id => { const ls = amLines.filter(l => l.amendment === id), e = ls.filter(l => !isRev(byId[l.account])).reduce((t, l) => t + +l.change, 0),
      r = ls.filter(l => isRev(byId[l.account])).reduce((t, l) => t + +l.change, 0); return { e, r, fb: Math.max(e - r, 0), supported: e > 0 && r >= e, lines: ls }; };
    const needDefault = needSet[0]?.value;
    const years = [...new Set(rows.map(r => r.fiscal_year))].sort();
    main().innerHTML = head('Budget', 'Budget, encumbrances from open purchase orders, and spending, by account code. A requisition that would overspend an account stops at submission.',
        `${amends ? '<button class="ghost" id="amend">Prepare an amendment</button> ' : ''}${transfers ? '<button class="ghost" id="xfer">Ask for a transfer</button> ' : ''}<button class="primary" id="set">Set a budget</button>`) +
      (amends ? card('Budget amendments', `<p class="muted small pad">${esc(SOURCES.tec44006.cite)}: ${esc(SOURCES.tec44006.text)} Which changes need a board vote is set by the district's own policy, CE(LOCAL), which has not been uploaded. Whoever prepares an amendment says whether it needs one; one that does moves no budget until the board action is recorded.</p>` +
        table(amends, [{ h: 'Id', k: 'id' }, { h: 'What', html: m => `<b>${esc(m.kind)}</b><div class="small">${esc(m.reason)}</div><div class="muted small">${effect(m.id).lines.map(l => `${esc(byId[l.account]?.key || '')} ${+l.change > 0 ? '+' : ''}${money(l.change, true)}`).join(' · ')}</div>` },
          { h: 'Spending', num: true, v: m => money(effect(m.id).e, true) }, { h: 'Revenue', num: true, v: m => money(effect(m.id).r, true) },
          { h: 'From fund balance', num: true, html: m => effect(m.id).supported ? pill('Revenue-supported') : money(effect(m.id).fb, true) },
          { h: 'Board action', html: m => m.board_action ? `${esc(m.board_action)}<div class="muted small">${day(m.board_action_on)}</div>` : m.needs_board ? '<b>Needed</b>' : '<span class="muted">Not needed</span>' },
          { h: '', html: m => status(m.status) },
          { h: '', html: m => m.status === 'Prepared' ? `<button class="ghost sm" data-amrec="${m.id}">Record</button> <button class="ghost sm" data-amwd="${m.id}">Withdraw</button>` : '' }],
          { empty: 'No amendments yet. After the board adopts the budget, changes to it are made here.' })) : '') +
      (transfers ? card('Budget transfers', table(transfers, [{ h: 'Id', k: 'id' }, { h: 'From', v: t => byId[t.from_account]?.name || '' }, { h: 'To', v: t => byId[t.to_account]?.name || '' },
        { h: 'Amount', num: true, v: t => money(t.amount, true) }, { h: 'Why', k: 'reason' }, { h: 'Asked by', v: t => P[t.requested_by] || '' }, { h: 'Status', html: t => status(t.status) },
        { h: '', html: t => t.status === 'Requested' ? `<button class="ghost sm" data-bt="${t.id}">Review</button>` : `<span class="small muted">${esc(t.decision_note || '')}</span>` }],
        { empty: 'No transfers have been asked for. When an account runs short, ask for a transfer here.' })) : '') +
      years.map(y => card(`Fiscal year ${y}`, table(rows.filter(r => r.fiscal_year === y), [
        { h: 'Account', html: b => `<b>${esc(b.name)}</b> <span class="muted">${esc(b.key)}</span>${b.is_grant ? ' ' + pill('Grant') : ''}` },
        { h: 'State account code', html: b => `<span style="font-variant-numeric:tabular-nums;white-space:nowrap">${esc(stateCode(byKey[b.key], b.fiscal_year))}</span>` },
        { h: 'Budget', num: true, v: b => money(b.budget) }, { h: 'Encumbered', num: true, html: b => money(b.encumbered) + (b.fiscal_year === fy() ? explainBtn('encumbrance', b.key) : '') }, { h: 'Spent', num: true, v: b => money(b.spent) },
        { h: 'Available', num: true, html: b => `<b>${money(b.available)}</b>` + (b.fiscal_year === fy() ? explainBtn('budget_available', b.key) : '') }, { h: '', html: b => bar(+b.encumbered + +b.spent, b.budget) }]))).join('') +
      card('How to read a state account code', `<p style="padding:0 16px">Fund (3 digits) · function (2) · object (4) . sub-object · organization (3) · fiscal year (1) and program intent (2).
        For example <b>199-51-6319.01-999-799</b> is the general fund, facilities maintenance and operations, supplies for maintenance and operations, the district's own sub-object 01, organization 999, fiscal year 2027, program intent 99.
        The sub-object is local option code 1, which the state leaves optional. ${link('chart-of-accounts', 'See the whole chart of accounts')}.</p>
        <p class="muted small" style="padding:0 16px 12px">${esc(SOURCES.fasrgCode.cite)}. Checked ${SOURCES.fasrgCode.verified}. Organization 999 and program intent 99 are the undistributed codes. ${esc(SOURCES.fasrgObjects.text)}</p>`) +
      `<p class="muted small">${ledger.length} ledger entries behind these numbers. See General ledger.</p>`;
    bind('#amend', 'click', () => formDialog('Prepare a budget amendment', [
      { name: 'y', label: 'Fiscal year (the year it ends)', type: 'number', required: true, value: fy() },
      { name: 'k', label: 'Kind', type: 'select', options: ['Amendment', 'Supplementary emergency budget'] },
      { name: 'b', label: 'Needs a board action?', type: 'select', required: true, blank: 'Choose, from the district\'s policy', value: needDefault === true ? 'yes' : needDefault === false ? 'no' : '',
        options: [{ value: 'yes', label: 'Yes: no budget moves until it is recorded' }, { value: 'no', label: 'No' }] },
      { name: 'r', label: 'Why', type: 'textarea', required: true, full: true },
      { name: 'l', label: 'Changes, one per line: account, amount (negative to reduce)', type: 'textarea', required: true, full: true, placeholder: '199-11-6399.00-101, 2500\n199-00-5749.00-999, 2500' }],
      'Prepare', d => act('prepare_budget_amendment', { p_fiscal_year: +d.y, p_kind: d.k, p_reason: d.r, p_needs_board: d.b === 'yes',
        p_lines: d.l.split('\n').map(x => x.split(',').map(y => y.trim())).filter(x => x[0]).map(([account, change]) => ({ account, change: +String(change).replace(/[$\s]/g, '') })) },
        x => `${x.id} prepared. ${x.effect?.revenue_supported ? 'Revenue-supported.' : `$${(+(x.effect?.from_fund_balance || 0)).toLocaleString()} from fund balance.`}`),
      'A revenue-supported increase raises spending and the revenue that pays for it by the same amount. Someone other than you records it.'));
    bind('[data-amrec]', 'click', (e, b) => { const m = amends.find(x => x.id === b.dataset.amrec);
      formDialog(`${m.id}: record the amendment`, [
        { name: 'a', label: m.needs_board ? 'Board action' : 'Board action, if there was one', required: m.needs_board, placeholder: 'Minutes item' },
        { name: 'd', label: 'Date of the board action', type: 'date', required: m.needs_board }], 'Record',
        d => act('record_budget_amendment', { p_id: m.id, p_board_action: d.a || null, p_board_action_on: d.d || null }, 'Recorded. The budget has moved.'),
        'Recording it changes the budget now. You cannot record an amendment you prepared.'); });
    bind('[data-amwd]', 'click', (e, b) => reason(`${b.dataset.amwd}: withdraw`, 'Why it is no longer needed', why => act('withdraw_budget_amendment', { p_id: b.dataset.amwd, p_note: why }, 'Withdrawn')));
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

  async ['Chart of accounts']() {
    const [accts, budgets, funds, fns, classes, pics, ed] = await Promise.all([
      sel('records', 'id,key,name,data,created_at', q => q.eq('kind', 'account_code').order('key')),
      soft(sel('budget_lines', 'account,fiscal_year,amount'), []),
      soft(sel('fasrg_funds', 'low,high,group_code,name,basis', q => q.order('low')), []),
      soft(sel('fasrg_functions', 'code,name,area_code,area_name,available', q => q.order('code')), []),
      soft(sel('fasrg_object_classes', 'first_digit,class,name', q => q.order('first_digit')), []),
      soft(sel('fasrg_program_intents', 'low,high,name,status', q => q.order('low')), []),
      soft(sel('fasrg_editions', 'edition,title,year,adopted_by,read_on'), [])]);
    const codingRules = await soft(sel('coding_rules', '*', q => q.eq('active', true).order('category')), []);   // UX-01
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
      kpis([{ label: 'Accounts', value: toRows(accts.length) },
            { label: 'With a budget line', value: link('budget', accts.filter(a => budgeted.has(a.id)).length), sub: `fiscal year ${fy()}` },
            { label: 'Funds in use', value: toRows(new Set(accts.map(a => seg(a).fund).filter(Boolean)).size) },
            { label: 'FASRG edition', value: edition ? `Update ${edition.year ? edition.edition.replace('v', '') : ''}` : '—',
              sub: edition ? `read ${day(edition.read_on)}` : 'not loaded' }]) +
      card('Search', `<div style="padding:0 16px 12px;display:flex;gap:12px;align-items:center">
          <input id="coasearch" aria-label="Search account codes" type="search" placeholder="199, 6319, instructional, Title I…" style="flex:1;max-width:420px">
          <span class="muted small" id="coacount"></span></div>`) +
      `<div id="coatable"></div>` +
      card('Coding rules', `<p class="muted small pad">How a requester's purchase becomes an account code, so nobody outside finance types one. The most specific rule wins; with no rule, Accounts Payable codes the request and can make that the rule.</p>` +
        table(codingRules, [{ h: 'What is bought', html: c => `<b>${esc(c.category)}</b>` }, { h: 'Where', v: c => c.organization || 'Anywhere' }, { h: 'Paid from', v: c => c.funding || 'Anything' },
          { h: 'Account', v: c => accts.find(a => a.id === c.account)?.key || '' }, { h: 'Why', html: c => `<span class="small">${esc(c.note)}</span>` }],
          { search: false, empty: 'No rules yet. Every request goes to Accounts Payable to code until there are some.' }) +
        `<p class="pad"><button class="ghost sm" id="newrule">Add a rule</button></p>`) +
      card('What these codes rest on', `<ul class="basis" style="padding:0 16px 12px">
          ${[SOURCES.fasrgEdition, SOURCES.fasrgCode, SOURCES.fasrgFunds, SOURCES.fasrgFunctions, SOURCES.fasrgObjects, SOURCES.fasrgPic,
             SOURCES.fasrgOrganization, SOURCES.fasrgCombination].map(b => `<li><div><b>${esc(b.kind)}</b> · ${esc(b.cite)}
            ${b.verified === null ? pill('Pause and confirm', 'warn') : `<span class="muted small">Checked ${esc(b.verified)}</span>`}</div>
            <div class="small">${esc(b.text)}${b.note ? ` <span class="muted">${esc(b.note)}</span>` : ''}</div></li>`).join('')}</ul>
        ${edition ? `<p class="muted small" style="padding:0 16px 12px">${esc(edition.title)}. Adopted by ${esc(edition.adopted_by)}.</p>` : ''}`);
    draw();
    bind('#coasearch', 'input', draw);
    bind('#newrule', 'click', () => formDialog('New coding rule', [
      { name: 'c', label: 'What is bought', required: true, placeholder: 'Classroom supplies' },
      { name: 'a', label: 'Account', type: 'select', options: accts.map(a => ({ value: a.key, label: `${a.key} ${a.name}` })) },
      { name: 'o', label: 'Where (a location key, or blank for anywhere)', placeholder: 'RBE' },
      { name: 'f', label: 'Paid from (blank for anything)', placeholder: 'Title I' },
      { name: 'n', label: 'Why (requesters see it)', required: true, full: true }],
      'Save rule', d => act('save_coding_rule', { p_category: d.c, p_organization: d.o || null, p_funding: d.f || null, p_account_key: d.a, p_note: d.n }, r => `${r.id} saved`),
      'The account must pass the state account code check. A rule for the same purchase, place and funding replaces the old one.'));
    bind('#newacct', 'click', () => formDialog('New account', [
      { name: 'k', label: 'Account key', required: true, placeholder: 'SUP', help: 'The district\'s own short key.' },
      { name: 'n', label: 'What it is for', required: true, full: true, placeholder: 'Maintenance supplies' },
      { name: 'fund', label: 'Fund', required: true, placeholder: '199' },
      { name: 'fn', label: 'Function', required: true, placeholder: '51', help: '00 for an account that is not a cost.' },
      { name: 'obj', label: 'Object', required: true, placeholder: '6319' },
      { name: 'sub', label: 'Sub-object', placeholder: '00', help: 'Local option code 1. Leave it out if the district does not use it.' },
      { name: 'org', label: 'Organization', required: true, value: '999', placeholder: '999' },
      { name: 'pic', label: 'Program intent', required: true, value: '99', placeholder: '99' },
      { name: 'yr', label: 'Award year', placeholder: '7', help: 'Only for a grant account that belongs to one award year: the last digit of that year.' }],
      'Save account',
      d => act('save_account_code', { p_key: d.k, p_name: d.n, p_fund: d.fund, p_function: d.fn, p_object: d.obj,
                                      p_org: d.org, p_pic: d.pic, p_sub: d.sub || null, p_year: d.yr || null },
               r => `${d.k} saved as ${r.code}`),
      `Each segment is checked against the state's code lists, and a segment the state does not define is refused with the rule behind it. Whether the segments are allowed together comes from the Appendix B matrices, which have not been checked: pause and confirm that part.`));
  },

  // BF-02. The general ledger: entries, their lines, and what the ledger adds up to. Posting is Manager and
  // above and never your own entry; a posted entry is never edited, only reversed.
};
export default pages;
