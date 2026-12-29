// Project Management Stack: the bond program from voter authorization to spend, project budgets by cost code, commitments and transfers.
import { main, esc, stackOn, money, big, day, when, pct, sel, act, bind, pill, status, bar, table, kpis, head, card, tabs, records, peopleNames, formDialog, openDialog, toast, share } from '../ui.js';
import { constructionPages, contracts, contractDialog, changeOrderTable, bindChangeOrderActions, newChangeOrder, payAppTable, bindPayAppActions, paperFiles, filesCell, bindFiles, newPayApp, newContract } from './construction.js';

const PHASES = ['Planning', 'Design', 'Procurement', 'Construction', 'Closeout', 'Complete'];
let openProject = null, detailTab = 'Budget', keepOpen = false;
// Saved from inside a project: stay on it
const stay = async (...a) => { keepOpen = true; const r = await act(...a); if (!r) keepOpen = false; return r; };
const DETAIL_TABS = ['Budget', 'Contracts', 'Change orders', 'Pay applications', 'RFIs and submittals'];
const strip = s => String(s || '').replace(' (demo)', '').replace(' (synthetic)', '');

async function projectDetail(id) {
  const [[p], lines, commits, actuals, changes, codes, R, P] = await Promise.all([
    sel('capital_projects', '*', q => q.eq('id', id)), sel('project_cost_summary', '*', q => q.eq('project', id)),
    sel('project_commitments', '*', q => q.eq('project', id)), sel('project_actuals', '*', q => q.eq('project', id)),
    sel('budget_changes', '*', q => q.eq('project', id).order('created_at', { ascending: false })), sel('cost_codes', 'code,name,category'),
    records(['location', 'contract', 'vendor', 'account_code']), peopleNames()]);
  const [ccs, cos, pasAll, inv, rfis, subs] = await Promise.all([contracts(id), sel('change_orders', '*', q => q.eq('project', id).order('submitted_at', { ascending: false })),
    sel('pay_apps', '*', q => q.order('submitted_at', { ascending: false })), sel('invoices', 'id,status', q => q.eq('category', 'Construction pay application')),
    sel('rfis', '*', q => q.eq('project', id).order('created_at', { ascending: false })), sel('submittals', '*', q => q.eq('project', id).order('created_at', { ascending: false }))]);
  const pas = pasAll.filter(x => ccs.some(c => c.id === x.cc));
  const F = /Pay app|RFIs|Change/.test(detailTab) ? await paperFiles() : { files: {} };
  const C = Object.fromEntries(codes.map(c => [c.code, c]));
  const B = lines.reduce((a, l) => a + +l.budget, 0), K = lines.reduce((a, l) => a + +l.committed, 0), S = lines.reduce((a, l) => a + +l.spent, 0);
  main().innerHTML = head(`${p.id} · ${p.name}`, `${esc(strip(R.$name(p.location)))} · ${esc(p.delivery_method)} · managed by ${esc(P[p.manager] || '—')} · substantial completion ${day(p.substantial_completion)}`,
      `<button class="ghost" id="back">← All projects</button><button class="ghost" id="line">Set a budget line</button><button class="ghost" id="xfer">Transfer budget</button><button class="ghost" id="newcc">Set up a contract</button>` +
      (stackOn('business_office') ? `<button class="ghost" id="commit">Commit a contract</button><button class="ghost" id="req">Capital requisition</button>` : `<button class="ghost" id="spend">Record spending</button>`) +
      (ccs.length ? `<button class="ghost" id="co">Change order</button><button class="primary" id="pa">Pay application</button>` : '')) +
    `<div class="phases">${PHASES.map(ph => `<span class="${ph === p.phase ? 'on' : PHASES.indexOf(ph) < PHASES.indexOf(p.phase) ? 'done' : ''}">${ph}</span>`).join('')}</div>` +
    kpis([{ label: 'Budget', value: big(B) }, { label: 'Committed', value: big(K), sub: `${pct(K, B)}% of budget` }, { label: 'Spent', value: big(S), sub: `${pct(S, B)}% of budget` },
          { label: 'Uncommitted', value: big(B - K), tone: 'ok' }]) +
    tabs(DETAIL_TABS, detailTab) + ({
      Budget: () => card('Budget by cost code and funding source', table(lines, [{ h: 'Cost code', html: l => `<b>${esc(l.cost_code)}</b> ${esc(C[l.cost_code]?.name || '')}<div class="small muted">${esc(C[l.cost_code]?.category || '')}</div>` },
      { h: 'Fund', k: 'funding_source' }, { h: 'Budget', num: true, v: l => money(l.budget) }, { h: 'Committed', num: true, v: l => money(l.committed) },
      { h: 'Spent', num: true, v: l => money(l.spent) }, { h: 'Uncommitted', num: true, html: l => `<b>${money(l.uncommitted)}</b>` }, { h: 'Of budget', html: l => share(l.committed, l.budget) }])) +
    `<div class="cols">` + card('Commitments', table(commits, [{ h: 'Cost code', k: 'cost_code' }, { h: 'Contract or PO', v: c => c.contract ? R.$key(c.contract) : c.po }, { h: 'Note', k: 'note' }, { h: 'Amount', num: true, v: c => money(c.amount) }], { empty: 'No commitments yet.' })) +
    card('Budget history', table(changes, [{ h: 'When', v: c => day(c.created_at) }, { h: 'Kind', html: c => pill(c.kind, c.kind === 'Original' ? '' : 'warn') }, { h: 'Cost code', k: 'cost_code' },
      { h: 'Change', num: true, v: c => (c.delta > 0 ? '+' : '') + money(c.delta) }, { h: 'Reason', k: 'reason' }])) + `</div>` +
    card('Spending posted', table(actuals, [{ h: 'When', v: a => day(a.paid_on || a.created_at) }, { h: 'Cost code', k: 'cost_code' }, { h: 'Fund', k: 'funding_source' }, { h: 'Paid by', v: a => a.invoice || a.reference || 'Pay application' }, { h: 'Amount', num: true, v: a => money(a.amount) }], { empty: 'Nothing spent yet.' })),
      Contracts: () => card('Construction and professional services contracts', table(ccs, [{ h: 'Contract', html: c => `<a href="#" data-cc="${c.id}"><b>${esc(c.id)}</b> ${esc(c.vendor)}</a><div class="small muted">${esc(c.contract_key)} · ${esc(c.kind)}</div>` },
          { h: 'Original', num: true, v: c => money(c.original_amount) }, { h: 'Changes', num: true, v: c => money(c.approved_changes) }, { h: 'Revised', num: true, v: c => money(c.revised_amount) },
          { h: 'Billed', html: c => `${bar(c.billed_to_date, c.revised_amount, 101)}<span class="small">${c.pct_complete ?? 0}%</span>` }, { h: 'Retainage held', num: true, v: c => money(c.retainage_held) },
          { h: '', html: c => status(c.status) }], { empty: 'No construction contracts set up for this project yet.' })),
      'Change orders': () => changeOrderTable(cos, ccs, P, { project: false, files: F }),
      'Pay applications': () => payAppTable(pas, ccs, inv, P, { project: false, files: F }),
      'RFIs and submittals': () => `<div class="cols">` + card('RFIs', table(rfis, [{ h: 'RFI', k: 'id' }, { h: 'Subject', k: 'subject' }, { h: 'Ball in court', k: 'ball_in_court' }, { h: 'Due', v: r => day(r.due_on) }, { h: 'Files', html: r => filesCell(F, 'question', r.id) }, { h: '', html: r => status(r.status) }], { empty: 'No RFIs.' })) +
        card('Submittals', table(subs, [{ h: 'Spec', k: 'spec_section' }, { h: 'Item', k: 'title' }, { h: 'Rev', k: 'revision', num: true }, { h: 'Files', html: s => filesCell(F, 'submittal', s.id) }, { h: '', html: s => status(s.status) }], { empty: 'No submittals.' })) + `</div>`,
    }[detailTab] || (() => ''))();
  const lineOpts = lines.map(l => ({ value: `${l.cost_code}|${l.funding_source}`, label: `${l.cost_code} ${C[l.cost_code]?.name || ''} · ${l.funding_source} · ${money(l.uncommitted)} uncommitted` }));
  bind('#back', 'click', () => { openProject = null; pages.Projects(); });
  bind('.tabs button', 'click', (e, b) => { detailTab = b.dataset.tab; projectDetail(id); });
  bind('[data-cc]', 'click', (e, a) => contractDialog(a.dataset.cc, () => projectDetail(id)));
  bindChangeOrderActions(); bindPayAppActions(); bindFiles(F);
  const codeOpts = codes.map(c => ({ value: c.code, label: `${c.code} ${c.name}` })), funds = await sel('funding_sources', 'id,name,program', q => q.eq('program', p.program));
  const fundOpts = funds.map(f => ({ value: f.id, label: f.name }));
  bind('#line', 'click', () => formDialog('Set a budget line', [
    { name: 'c', label: 'Cost code', type: 'select', options: codeOpts }, { name: 'f', label: 'Funding source', type: 'select', options: fundOpts },
    { name: 'm', label: 'Budget for this line', type: 'number', step: '0.01', min: 0, required: true }, { name: 'r', label: 'Reason', required: true, full: true, placeholder: 'Original budget' }],
    'Set the budget', f => stay('set_project_budget', { p_project: id, p_cost_code: f.c, p_fund: f.f, p_amount: +f.m, p_reason: f.r }, 'Budget set'),
    funds.length ? 'A line can’t go below what is already committed, and all the lines from a source can’t go over what it was authorized.' : 'Add a funding source on Funding first.'));
  bind('#newcc', 'click', () => newContract(p, lineOpts, stay));
  bind('#spend', 'click', () => formDialog('Record spending from your finance program', [
    { name: 'l', label: 'Budget line', type: 'select', options: lineOpts, full: true }, { name: 'm', label: 'Amount', type: 'number', step: '0.01', required: true }, { name: 'd', label: 'Paid on', type: 'date', required: true },
    { name: 'r', label: 'Check, voucher or journal number', required: true, full: true }],
    'Record it', f => { const [cc, fund] = f.l.split('|'); stay('record_project_spending', { p_project: id, p_cost_code: cc, p_fund: fund, p_amount: +f.m, p_paid_on: f.d, p_reference: f.r }, r => r?.already ? 'That one was already on file.' : 'Spending recorded'); },
    'For a contractor’s pay application, open Pay applications and press Record the payment. To load many at once, use Project spending from finance on Import.'));
  bind('#xfer', 'click', () => formDialog('Transfer budget between cost codes', [
    { name: 'f', label: 'From cost code', type: 'select', options: lines.map(l => l.cost_code) }, { name: 't', label: 'To cost code', type: 'select', options: codes.map(c => ({ value: c.code, label: `${c.code} ${c.name}` })) },
    { name: 'fund', label: 'Funding source', type: 'select', options: [...new Set(lines.map(l => l.funding_source))] }, { name: 'm', label: 'Amount', type: 'number', required: true },
    { name: 'r', label: 'Reason', required: true, full: true }], 'Transfer',
    f => stay('transfer_project_budget', { p_project: id, p_from_code: f.f, p_to_code: f.t, p_fund: f.fund, p_amount: +f.m, p_reason: f.r }, 'Budget transferred'),
    'Transfers stay within one funding source (bond money stays with its proposition) and can’t take a line below what is already committed.'));
  bind('#commit', 'click', () => formDialog('Commit a contract to this project', [
    { name: 'k', label: 'Contract', type: 'select', options: R.$list('contract').map(c => ({ value: c.key, label: `${c.key} ${c.name}` })) },
    { name: 'l', label: 'Budget line', type: 'select', options: lineOpts }, { name: 'm', label: 'Amount', type: 'number', required: true }, { name: 'n', label: 'Note', full: true }],
    'Commit', f => { const [cc, fund] = f.l.split('|'); stay('commit_contract_to_project', { p_contract_key: f.k, p_project: id, p_cost_code: cc, p_fund: fund, p_amount: +f.m, p_note: f.n || null }, 'Committed'); }));
  bind('#co', 'click', () => newChangeOrder(ccs, codes));
  bind('#pa', 'click', () => newPayApp(ccs));
  bind('#req', 'click', () => formDialog('Capital requisition', [
    { name: 't', label: 'What is it for', required: true, full: true }, { name: 'l', label: 'Budget line', type: 'select', options: lineOpts },
    { name: 'a', label: 'Account code', type: 'select', options: R.$list('account_code').filter(a => /BOND/.test(a.key)).map(a => ({ value: a.key, label: a.name })) },
    { name: 'v', label: 'Vendor', type: 'select', options: R.$list('vendor').map(v => ({ value: v.key, label: v.name })) }, { name: 'm', label: 'Amount', type: 'number', required: true }],
    'Submit', f => { const [cc, fund] = f.l.split('|'); act('submit_capital_requisition', { p_project: id, p_cost_code: cc, p_fund: fund, p_title: f.t, p_account_key: f.a, p_vendor_key: f.v, p_amount: +f.m },
      r => `${r.requisition || r.id || 'Requisition'}: ${r.status || 'submitted'}`); }, 'Checked against the project line first, then the usual contract, threshold and budget checks in Purchasing. The PO commits the line when it is issued.'));
}

const pages = {
  ...constructionPages,
  async Overview() {
    const [prog, projects, lines] = await Promise.all([sel('program_summary', '*'), sel('capital_projects', 'id,name,phase,substantial_completion'), sel('project_cost_summary', '*')]);
    const T = k => prog.reduce((a, r) => a + +r[k], 0);
    main().innerHTML = head('Bond program', 'From what voters authorized to what is spent, by proposition. Bond money stays with the proposition it was approved for.',
        '<a class="btn ghost" href="#/public" target="_blank">Public dashboard ↗</a>') +
      kpis([{ label: 'Authorized by voters', value: big(T('authorized')) }, { label: 'Bonds sold', value: big(T('sold')), sub: `${pct(T('sold'), T('authorized'))}% of authorization` },
            { label: 'Budgeted to projects', value: big(T('budgeted')) }, { label: 'Committed', value: big(T('committed')), sub: `${pct(T('committed'), T('budgeted'))}% of budgets` },
            { label: 'Spent', value: big(T('spent')), sub: `${pct(T('spent'), T('budgeted'))}% of budgets`, tone: 'ok' }, { label: 'Projects', value: projects.length }]) +
      card('By proposition', table(prog, [{ h: 'Proposition', html: r => `<b>${esc(r.name)}</b>` }, { h: 'Authorized', num: true, v: r => big(r.authorized) }, { h: 'Sold', num: true, v: r => big(r.sold) },
        { h: 'Budgeted', num: true, v: r => big(r.budgeted) }, { h: 'Committed', num: true, v: r => big(r.committed) }, { h: 'Spent', num: true, v: r => big(r.spent) }, { h: 'Spent of authorized', html: r => share(r.spent, r.authorized, 101) }])) +
      card('Projects', projectTable(projects, lines));
    bind('[data-p]', 'click', (e, a) => { openProject = a.dataset.p; detailTab = 'Budget'; keepOpen = true; location.hash = '#/projects/projects'; });
  },
  async Projects(ctx) {
    if (ctx && !keepOpen) openProject = null;   // opened from the menu: the list
    keepOpen = false;
    if (openProject) return projectDetail(openProject);
    const [projects, lines, prog] = await Promise.all([sel('capital_projects', '*', q => q.order('id')), sel('project_cost_summary', '*'), sel('capital_programs', 'id,name')]);
    const R = await records(['location']);
    const methods = (await sel('settings', 'value', q => q.eq('key', 'capital_delivery_methods')))[0]?.value || [];
    main().innerHTML = head('Projects', 'Click a project for its budget by cost code, commitments, transfers and spend.', '<button class="primary" id="add">Add project</button>') + projectTable(projects, lines);
    bind('[data-p]', 'click', (e, a) => { openProject = a.dataset.p; detailTab = 'Budget'; projectDetail(openProject); });
    bind('#add', 'click', () => !prog.length ? toast('Add a program on Funding first.', 'bad') : formDialog('Add a project', [
      { name: 'pg', label: 'Program', type: 'select', options: prog.map(p => ({ value: p.id, label: p.name })) }, { name: 'n', label: 'Name', required: true },
      { name: 'l', label: 'Campus', type: 'select', options: R.$list('location').map(l => ({ value: l.key, label: l.name })) }, { name: 'dm', label: 'Delivery method (Gov’t Code 2269)', type: 'select', options: methods },
      { name: 's', label: 'Starts', type: 'date' }, { name: 'sc', label: 'Substantial completion', type: 'date' }],
      'Save project', f => act('save_capital_project', { p_program: f.pg, p_name: f.n, p_location_key: f.l, p_delivery_method: f.dm, p_starts: f.s || null, p_substantial_completion: f.sc || null }, r => `${r.id || 'Project'} saved`)));
  },
  async Funding() {
    const [srcs, series, prog] = await Promise.all([sel('funding_sources', '*'), sel('bond_series', '*', q => q.order('sale_date')), sel('capital_programs', '*')]);
    main().innerHTML = head('Funding', 'Programs, the propositions or grants that fund them, and bond sales.', '<button class="primary" id="prog">Add a program</button><button class="ghost" id="src">Add a funding source</button><button class="ghost" id="sale">Record a bond sale</button>') +
      card('Programs', table(prog, [{ h: 'Program', html: p => `<b>${esc(p.name)}</b>` }, { h: 'Kind', k: 'kind' }, { h: 'Election', v: p => day(p.election_date) }, { h: 'Board action', k: 'board_action' }], { empty: 'No programs yet. Add the bond or fund, then what pays for it.' })) +
      card('Funding sources', table(srcs, [{ h: 'Id', k: 'id' }, { h: 'Name', html: s => `<b>${esc(s.name)}</b><div class="small muted">${esc(s.purpose)}</div>` }, { h: 'Kind', k: 'kind' }, { h: 'Authorized', num: true, v: s => money(s.authorized) }], { empty: 'No funding sources yet. Add each proposition and the amount voters approved.' })) +
      card('Bond sales', table(series, [{ h: 'Series', k: 'id' }, { h: 'Proposition', k: 'funding_source' }, { h: 'Sold', v: s => day(s.sale_date) }, { h: 'Par', num: true, v: s => money(s.par_amount) }, { h: 'Note', k: 'note' }]));
    bind('#prog', 'click', () => formDialog('Add a program', [{ name: 'id', label: 'Short id', required: true, placeholder: 'BOND26', help: 'It never changes.' }, { name: 'n', label: 'Name', required: true, placeholder: 'Bond 2026' },
      { name: 'k', label: 'Kind', type: 'select', options: ['Bond', 'Capital fund', 'Grant program', 'Other'] }, { name: 'e', label: 'Election day', type: 'date' },
      { name: 'b', label: 'Board action (meeting and item)', required: true, full: true, placeholder: 'Minutes 2026-02-12, item 8' }],
      'Add program', f => act('save_capital_program', { p_id: f.id, p_name: f.n, p_kind: f.k, p_board_action: f.b, p_election_date: f.e || null }, 'Program saved'), 'The bond or fund your projects belong to.'));
    bind('#src', 'click', () => !prog.length ? toast('Add a program first.', 'bad') : formDialog('Add a funding source', [
      { name: 'pg', label: 'Program', type: 'select', options: prog.map(p => ({ value: p.id, label: p.name })) }, { name: 'id', label: 'Short id', required: true, placeholder: 'PROP-A', help: 'It never changes.' },
      { name: 'n', label: 'Name', required: true, full: true, placeholder: 'Proposition A, school buildings' }, { name: 'k', label: 'Kind', type: 'select', options: ['Bond proposition', 'Grant', 'Fund balance', 'Other'] },
      { name: 'm', label: 'Amount authorized', type: 'number', min: 0, required: true }, { name: 'u', label: 'What it may be used for', required: true, full: true }],
      'Add funding source', f => act('save_funding_source', { p_id: f.id, p_program: f.pg, p_name: f.n, p_kind: f.k, p_authorized: +f.m, p_purpose: f.u }, 'Funding source saved'), 'Such as each proposition and what voters approved for it.'));
    bind('#sale', 'click', () => formDialog('Record a bond sale', [{ name: 'id', label: 'Series id', required: true, placeholder: '2027A' },
      { name: 'f', label: 'Proposition', type: 'select', options: srcs.map(s => ({ value: s.id, label: s.name })) }, { name: 'd', label: 'Sale date', type: 'date', required: true },
      { name: 'p', label: 'Par amount', type: 'number', required: true }, { name: 'n', label: 'Note', full: true }],
      'Record sale', f => act('record_bond_sale', { p_id: f.id, p_funding_source: f.f, p_sale_date: f.d, p_par: +f.p, p_note: f.n || null }, 'Bond sale recorded'),
      'Sales can’t exceed what voters authorized for the proposition. The finance chief records them.'));
  },
};
function projectTable(projects, lines) {
  const by = id => lines.filter(l => l.project === id);
  const s = (id, k) => by(id).reduce((a, l) => a + +l[k], 0);
  return table(projects, [{ h: 'Project', html: p => `<a href="#" data-p="${p.id}"><b>${esc(p.id)}</b> ${esc(p.name)}</a>` }, { h: 'Phase', html: p => status(p.phase) },
    { h: 'Budget', num: true, v: p => big(s(p.id, 'budget')) }, { h: 'Committed', html: p => share(s(p.id, 'committed'), s(p.id, 'budget'), 101) },
    { h: 'Spent', num: true, v: p => big(s(p.id, 'spent')) }, { h: 'Substantial completion', v: p => day(p.substantial_completion) }]);
}
export default pages;
