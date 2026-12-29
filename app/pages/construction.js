// Project Management phase 2: construction contracts, change orders, pay applications, RFIs, submittals, board report.
// Server rules: supabase/migrations/0010_capital_phase2.sql (TEC 44.0411, CV(LOCAL), Gov't Code 2252.032 and 2251.021).
import { sigStrip, sigButton } from '../sigsend.js';
import { main, $, esc, stackOn, money, big, day, when, pct, sel, act, rpc, bind, toast, pill, status, bar, share, table, kpis, head, card, tabs,
         peopleNames, formDialog, openDialog, formData, fileDocument } from '../ui.js';
import { saveCsv } from '../csv.js';
import { todayIso, zone } from '../today.js';

export const CO_REASONS = ['Owner request', 'Unforeseen condition', 'Design error or omission', 'Code or regulatory', 'Value engineering', 'Allowance reconciliation'];
const daysTo = d => d ? Math.round((new Date(d + 'T12:00') - new Date()) / 864e5) : null;
// The server says when the limit applies and how much of it is used, the way it counts when a change order is entered (0783)
const capPill = c => c.cap_applies
  ? pill(`${c.change_pct}% of 25% cap`, c.change_pct >= 20 ? 'bad' : c.change_pct >= 15 ? 'warn' : 'ok') : pill('Under $1M');
export const dueTag = (p, invStatus) => {
  if (p.status === 'Paid' || invStatus === 'Paid') return pill('Paid', 'ok');
  if (!p.due_on) return '';
  const n = daysTo(p.due_on);
  return n < 0 ? pill(`${-n} days past due`, 'bad') : pill(`Due in ${n} days`, n <= 7 ? 'warn' : '');
};

// Files on a question, a submittal and a pay application: the contractor's and the staff's
export const paperFiles = async () => { try { const f = await rpc('project_paper_files'); return f?.allowed ? f : { files: {} }; } catch { return { files: {} }; } };
export const filesCell = (F, about, id) => (F.files?.[`${about}:${id}`] || []).map((f, i) => `<button type="button" class="linkbtn" data-pf="${esc(about)}:${esc(id)}" data-i="${i}" title="From ${esc(f.by)}">${esc(f.title)}</button>`).join('<br>') +
  (F.may_add ? ` <button type="button" class="ghost sm" data-addf="${esc(about)}" data-ref="${esc(id)}" aria-label="Add a file to ${esc(id)}">Add a file</button>` : '');
// The newest email to the contractor about it, or why none went (0806)
export const toldCell = (F, about, id) => F?.told?.[`${about}:${id}`] ? `<div class="small muted">${esc(F.told[`${about}:${id}`])}</div>` : '';
export function bindFiles(F) {
  bind('[data-pf]', 'click', async (e, b) => (await import('../shared-screen.js')).openFile(F.files[b.dataset.pf][+b.dataset.i]));
  bind('[data-addf]', 'click', (e, b) => formDialog(`Add a file to ${b.dataset.ref}`, [{ name: 'f', label: 'PDF, photo or Office file', type: 'file', required: true, full: true }, { name: 'c', label: 'What it is', full: true }], 'Add it',
    async f => { try { const d = await fileDocument(f.f, { title: f.f.name, kind: 'project_file' }); await act('add_project_file', { p_about: b.dataset.addf, p_ref: b.dataset.ref, p_document: d.id, p_caption: f.c || null }, 'File added'); } catch (x) { toast(x.message, 'bad'); } },
    'The contractor on the contract can open it too.'));
}

export async function contracts(project = null) {
  return sel('construction_contract_status', '*', q => project ? q.eq('project', project) : q);
}

// ---------- change orders ----------
export function newChangeOrder(ccs, codes) {
  formDialog('New change order', [
    { name: 'cc', label: 'Contract', type: 'select', options: ccs.filter(c => !/accepted|Closed/i.test(c.status)).map(c => ({ value: c.id, label: `${c.id} ${c.vendor} (${c.project})` })), full: true },
    { name: 't', label: 'Title', required: true, full: true }, { name: 'r', label: 'Reason', type: 'select', options: CO_REASONS },
    { name: 'm', label: 'Change in price (negative for a deduct)', type: 'number', step: '0.01', value: '0', required: true, help: 'Leave 0 when only the days change.' },
    { name: 'd', label: 'Days added', type: 'number', value: '0' },
    { name: 'k', label: 'Cost code', type: 'select', blank: '(contract’s line)', options: codes.map(c => ({ value: c.code, label: `${c.code} ${c.name}` })) },
    { name: 'x', label: 'Description', type: 'textarea', full: true }],
    'Submit', f => act('submit_change_order', { p_cc: f.cc, p_title: f.t, p_reason: f.r, p_amount: +f.m, p_days: +f.d || 0, p_cost_code: f.k || null, p_description: f.x || null },
      r => `${r.id}: ${r.status}${r.note ? ' — ' + r.note : ''}`),
    'Checked against the 25 percent limit (Tex. Educ. Code 44.0411) and the Board-approved project budget (CV(LOCAL)) as soon as you submit.');
}
export function bindChangeOrderActions() {
  bind('[data-coa]', 'click', (e, b) => b.dataset.board === 'true'
    ? formDialog(`Approve ${b.dataset.coa} with Board action`, [{ name: 'ba', label: 'Board action (meeting and item)', required: true, full: true, placeholder: 'Minutes 2026-12-14, item 7', value: b.dataset.ba || '' }],
        'Approve', f => act('approve_change_order', { p_id: b.dataset.coa, p_board_action: f.ba }, 'Approved; project budget amended'),
        'This change order raises the Board-approved project budget, so the Board must act first (CV(LOCAL)).')
    : act('approve_change_order', { p_id: b.dataset.coa }, b.dataset.days ? 'Approved. The days are on the contract and the price is the same.' : 'Approved and committed; the schedule of values gets a new line'));
  bind('[data-cor]', 'click', (e, b) => formDialog(`Reject ${b.dataset.cor}`, [{ name: 'why', label: 'Reason', required: true, full: true }], 'Reject',
    f => act('reject_change_order', { p_id: b.dataset.cor, p_reason: f.why }, 'Rejected')));
}
export function changeOrderTable(cos, ccs, P, { project = true, files = null } = {}) {
  const C = Object.fromEntries(ccs.map(c => [c.id, c]));
  return table(cos, [{ h: 'CO', html: c => `<b>${esc(c.id)}</b><div class="small muted">#${c.number} on ${esc(c.cc)}</div>` },
    ...(project ? [{ h: 'Project', k: 'project' }] : []),
    { h: 'Change', html: c => `<b>${esc(c.title)}</b><div class="small muted">${esc(c.reason)}${c.days ? ` · ${c.days} days` : ''} · ${esc(C[c.cc]?.vendor || '')}</div>` },
    { h: 'Amount', num: true, v: c => +c.amount ? money(c.amount) : 'Days only' }, { h: 'Entered', v: c => `${day(c.submitted_at)} · ${P[c.submitted_by] || ''}` },
    { h: 'Status', html: c => status(c.status) + (c.board_action ? `<div class="small muted">Board: ${esc(c.board_action)}</div>` : '') + (c.note ? `<div class="small muted">${esc(c.note)}</div>` : '') + toldCell(files, 'change_order', c.id) },
    { h: '', html: c => /Pending|Needs board/.test(c.status) ? `<button class="ghost sm" data-coa="${c.id}" data-board="${c.status === 'Needs board approval'}" data-ba="${esc(c.board_action || '')}"${+c.amount ? '' : ' data-days="1"'}>Approve</button> <button class="ghost sm" data-cor="${c.id}">Reject</button>` : '' }],
    { empty: 'No change orders.' });
}

// ---------- pay applications ----------
export async function newPayApp(ccs, ccId = null) {
  const open = ccs.filter(c => !/accepted|Closed/i.test(c.status));
  const pick = ccId || open[0]?.id;
  if (!pick) return toast('No open contracts.', 'bad');
  const [lines, billed] = await Promise.all([sel('sov_lines', '*', q => q.eq('cc', pick).order('line_no')), sel('pay_app_lines', 'sov_line,this_period,pay_app')]);
  const apps = await sel('pay_apps', 'id,status', q => q.eq('cc', pick));
  const live = new Set(apps.filter(a => a.status !== 'Returned').map(a => a.id));
  const prior = id => billed.filter(b => b.sov_line === id && live.has(b.pay_app)).reduce((a, b) => a + +b.this_period, 0);
  openDialog(`Pay application: ${pick}`, `<form id="pa" class="grid2">
      <label class="full">Contract<select name="cc" id="pacc">${open.map(c => `<option value="${c.id}" ${c.id === pick ? 'selected' : ''}>${esc(c.id)} ${esc(c.vendor)} (${esc(c.project)})</option>`).join('')}</select></label>
      <label>Period ending<input type="date" name="period" required value="${todayIso()}"></label><div></div>
      <div class="full">${table(lines, [{ h: '#', k: 'line_no' }, { h: 'Line', k: 'description' }, { h: 'Scheduled', num: true, v: l => money(l.scheduled_value) },
        { h: 'Billed before', num: true, v: l => l.scheduled_value < 0 ? 'credited' : money(prior(l.id)) },
        { h: 'This period', html: l => l.scheduled_value < 0 ? '' : `<input type="number" step="0.01" min="0" name="t_${l.id}" aria-label="This period: ${esc(l.description)}" style="min-width:110px">` },
        { h: 'Stored', html: l => l.scheduled_value < 0 ? '' : `<input type="number" step="0.01" min="0" name="s_${l.id}" aria-label="Stored: ${esc(l.description)}" style="min-width:90px">` }], { empty: 'Set up the schedule of values first.' })}</div>
      <div class="full formactions"><button type="button" class="ghost" id="pacancel">Cancel</button><button class="primary">Submit pay application</button></div></form>
      <p class="muted small">Retainage is held at the contract’s rate. One open pay application per contract; no line can bill past its scheduled value.</p>`, d => {
    d.querySelector('#pacc').addEventListener('change', e => newPayApp(ccs, e.target.value));
    d.querySelector('#pacancel').addEventListener('click', () => d.close());
    d.querySelector('#pa').addEventListener('submit', e => {
      e.preventDefault(); const f = formData(e.target);
      const rows = lines.filter(l => l.scheduled_value >= 0).map(l => ({ sov_line: l.id, this_period: +f[`t_${l.id}`] || 0, stored: +f[`s_${l.id}`] || 0 })).filter(r => r.this_period || r.stored);
      act('submit_pay_app', { p_cc: pick, p_period_to: f.period, p_lines: rows }, r => `${r.id}: ${money(r.amount_due, true)} due after ${money(r.retainage_to_date, true)} retainage held`);
    });
  });
}
export function bindPayAppActions() {
  bind('[data-pac]', 'click', (e, b) => act('certify_pay_app', { p_id: b.dataset.pac }, 'Certified'));
  bind('[data-paa]', 'click', (e, b) => act('approve_pay_app', { p_id: b.dataset.paa }, r => r?.invoice ? `Approved; ${r.invoice} sent to Accounts Payable` : 'Approved. Send it to your finance office to pay, then record the payment here.'));
  bind('[data-pay]', 'click', (e, b) => formDialog(`Record the payment of ${b.dataset.pay}`, [{ name: 'r', label: 'Check or payment number', required: true }, { name: 'd', label: 'Paid on', type: 'date', required: true, value: new Date().toLocaleDateString('en-CA', { timeZone: zone.tz }) }],
    'Mark it paid', f => act('record_pay_app_paid', { p_id: b.dataset.pay, p_reference: f.r, p_paid_on: f.d, p_amount: null }, 'Marked paid. The money now counts as spent on the project.'),
    `Your finance office paid ${money(b.dataset.due, true)}. Record it once the payment has gone out.`));
  bind('[data-par]', 'click', (e, b) => formDialog(`Return ${b.dataset.par}`, [{ name: 'why', label: 'What to fix', required: true, full: true }], 'Return',
    f => act('return_pay_app', { p_id: b.dataset.par, p_reason: f.why }, 'Returned to the contractor')));
}
export function payAppTable(pas, ccs, inv, P, { project = true, files = null } = {}) {
  const C = Object.fromEntries(ccs.map(c => [c.id, c])), I = Object.fromEntries(inv.map(i => [i.id, i]));
  return table(pas, [{ h: 'Pay app', html: p => `<b>${esc(p.id)}</b><div class="small muted">#${p.number} · ${esc(p.kind)}</div>` },
    ...(project ? [{ h: 'Project', v: p => C[p.cc]?.project || '' }] : []),
    { h: 'Contractor', html: p => `${esc(C[p.cc]?.vendor || '')}<div class="small muted">${esc(p.cc)} · period to ${day(p.period_to)}</div>` },
    { h: 'Work to date', num: true, v: p => p.kind === 'Progress' ? money(+p.work_to_date + +p.stored_to_date) : '' },
    { h: 'Retainage', num: true, v: p => p.kind === 'Progress' ? money(p.retainage_to_date) : '' },
    { h: 'Due', num: true, html: p => `<b>${money(p.amount_due, true)}</b>` },
    { h: 'Status', html: p => status(p.status) + (p.invoice ? `<div class="small muted">${esc(p.invoice)}: ${esc(I[p.invoice]?.status || '')}</div>` : '') + (p.note && p.status === 'Returned' ? `<div class="small muted">${esc(p.note)}</div>` : '') + toldCell(files, 'pay_app', p.id) },
    { h: 'Prompt pay', html: p => dueTag(p, I[p.invoice]?.status) },
    ...(files ? [{ h: 'Files', html: p => filesCell(files, 'pay_app', p.id) }] : []),
    { h: '', html: p => p.status === 'Submitted' ? `<button class="ghost sm" data-pac="${p.id}">Certify</button> <button class="ghost sm" data-par="${p.id}">Return</button>`
        : p.status === 'Certified' ? `<button class="ghost sm" data-paa="${p.id}">Approve</button> <button class="ghost sm" data-par="${p.id}">Return</button>`
        : p.status === 'Approved' && !stackOn('business_office') ? `<button class="primary sm" data-pay="${p.id}" data-due="${p.amount_due}">Record the payment</button>` : '' }],
    { empty: 'No pay applications.' });
}

// ---------- a contract ----------
// Where Purchasing is on, the contract is already on its list; where it is off, Construction records it here (0512)
export async function newContract(project, lineOpts, save = act) {
  if (!lineOpts.length) return toast('Set a budget line on this project first. A contract is committed against one.', 'bad');
  const buying = stackOn('business_office'), known = buying ? await sel('records', 'key,name', q => q.eq('kind', 'contract').order('name')) : [];
  if (buying && !known.length) return toast('Purchasing loads the contract first. Then set it up on this project.', 'bad');
  formDialog(`Set up a contract on ${project.id}`, [
    buying ? { name: 'k', label: 'Contract', type: 'select', full: true, options: known.map(c => ({ value: c.key, label: `${c.key} ${c.name}` })) } : { name: 'k', label: 'Contract number', required: true, placeholder: '26-014' },
    ...(buying ? [] : [{ name: 'v', label: 'Contractor', required: true }]),
    { name: 'kd', label: 'Kind', type: 'select', options: ['Construction', 'Professional services'] }, { name: 'm', label: 'Original amount', type: 'number', step: '0.01', min: 0, required: true },
    { name: 'rt', label: 'Retainage percent', type: 'number', step: '0.01', min: 0, value: '5' }, { name: 'l', label: 'Budget line', type: 'select', options: lineOpts, full: true },
    ...(buying ? [] : [{ name: 's', label: 'Starts', type: 'date', required: true }, { name: 'e', label: 'Ends', type: 'date', required: true }, { name: 'b', label: 'Board action that approved it', required: true, full: true, placeholder: 'Minutes 2026-08-13, item 11' }])],
    'Set up the contract', f => { const [cc, fund] = f.l.split('|');
      save('set_up_contract', { p_project: project.id, p_contract_number: f.k, p_vendor_name: f.v || null, p_kind: f.kd, p_amount: +f.m, p_retainage_pct: +f.rt || 0, p_cost_code: cc, p_fund: fund, p_starts: f.s || null, p_ends: f.e || null, p_board_action: f.b || null },
        r => `${r?.id || 'The contract'} is set up. Open it under Contracts to enter its schedule of values.`); },
    'The amount is committed against the budget line. Change orders and pay applications start from here.');
}
/** The lines a contractor bills against. They must add up to the contract; the server checks again. */
export async function sovDialog(c, lines, after) {
  const codes = await sel('cost_codes', 'code,name', q => q.order('code'));
  const row = (l = {}) => `<tr><td><input name="d" aria-label="Line" style="width:100%;min-width:120px" value="${esc(l.description || '')}" placeholder="Mobilization"></td>
    <td><select name="k" aria-label="Cost code" style="width:100%;min-width:220px">${codes.map(x => `<option value="${esc(x.code)}" ${x.code === (l.cost_code || c.cost_code) ? 'selected' : ''}>${esc(x.code)} ${esc(x.name)}</option>`).join('')}</select></td>
    <td><input name="v" aria-label="Value" type="number" step="0.01" min="0" value="${esc(l.scheduled_value ?? '')}" style="width:110px;min-width:0"></td></tr>`;
  openDialog(`Schedule of values: ${c.id}`, `<p class="muted">List the lines of the contract. They add up to ${money(c.original_amount, true)} before the first pay application. To load a long one, use Schedule of values on Import.</p>
    <form id="sovf"><div class="tablewrap"><table><thead><tr><th scope="col">Line</th><th scope="col">Cost code</th><th scope="col">Value</th></tr></thead><tbody>${(lines.length ? lines : [{}, {}, {}, {}]).map(row).join('')}</tbody></table></div>
    <p id="sovleft" role="status" aria-live="polite"></p>
    <div class="formactions"><button type="button" class="ghost" id="sovadd">Add a line</button><button class="primary">Save the schedule</button></div></form>`, d => {
    const read = () => [...d.querySelectorAll('tbody tr')].map(tr => ({ description: tr.querySelector('[name=d]').value.trim(), cost_code: tr.querySelector('[name=k]').value, value: +tr.querySelector('[name=v]').value || 0 }));
    const tell = () => { const left = Math.round((+c.original_amount - read().reduce((a, l) => a + l.value, 0)) * 100) / 100;
      d.querySelector('#sovleft').textContent = !left ? 'The lines add up to the contract.' : left > 0 ? `${money(left, true)} left to list.` : `${money(-left, true)} over the contract.`; };
    tell(); d.querySelector('#sovf').addEventListener('input', tell);
    d.querySelector('#sovadd').addEventListener('click', () => { d.querySelector('tbody').insertAdjacentHTML('beforeend', row()); d.querySelector('tbody tr:last-child input').focus(); });
    d.querySelector('#sovf').addEventListener('submit', e => { e.preventDefault(); const L = read().filter(l => l.description || l.value);
      if (L.some(l => !l.description)) return toast('Name every line.', 'bad');
      act('save_schedule_of_values', { p_cc: c.id, p_lines: L }, 'Schedule of values saved').then(r => r && after?.()); });
  });
}
export async function contractDialog(id, after) {
  const [[c], lines, cos, pas, plines, P] = await Promise.all([sel('construction_contract_status', '*', q => q.eq('id', id)), sel('sov_lines', '*', q => q.eq('cc', id).order('line_no')),
    sel('change_orders', '*', q => q.eq('cc', id).order('number')), sel('pay_apps', '*', q => q.eq('cc', id).order('number')), sel('pay_app_lines', '*'), peopleNames()]);
  const live = new Set(pas.filter(p => p.status !== 'Returned').map(p => p.id));
  const billed = l => l.scheduled_value < 0 ? +l.scheduled_value : plines.filter(x => x.sov_line === l.id && live.has(x.pay_app)).reduce((a, x) => a + +x.this_period, 0);
  openDialog(`${c.id} · ${c.vendor}`, `<div class="facts">
      <div><span>Contract</span>${esc(c.contract_key)} · ${esc(c.kind)}</div><div><span>Status</span>${status(c.status)}</div>
      <div><span>Original</span>${money(c.original_amount)}</div><div><span>Approved changes</span>${money(c.approved_changes)} ${capPill(c)}</div>
      <div><span>Revised</span><b>${money(c.revised_amount)}</b></div><div><span>Billed to date</span>${money(c.billed_to_date)} (${c.pct_complete ?? 0}%)</div>
      <div><span>Retainage</span>${c.retainage_pct}% · ${money(c.retainage_held)} held</div><div><span>Paid</span>${money(c.paid_to_date)}</div>
      ${c.sbe_goal_pct != null ? `<div><span>SBE goal</span>${c.sbe_goal_pct}%</div>` : ''}</div>
    <div class="row">${c.status === 'Active' ? '<button class="ghost sm" id="sc">Mark substantially complete</button>' : ''}
      ${c.status !== 'Active' && +c.retainage_held > 0 ? '<button class="ghost sm" id="rr">Release retainage</button>' : ''}
      ${/Active|Substantially/.test(c.status) ? '<button class="ghost sm" id="fa">Accept the work (final)</button>' : ''}</div>
    ${c.status === 'Final accepted' && +c.retainage_held > 0 ? `<div class="notice">The work is accepted and ${money(c.retainage_held)} retainage is still held. After completion it may be held only over a bona fide dispute, with written notice (Gov’t Code 2252.032).</div>` : ''}
    <h3>Schedule of values</h3>${pas.some(p => p.status !== 'Returned') ? '' : `<p><button class="ghost sm" id="sov">${lines.some(l => !l.change_order) ? 'Change the schedule of values' : 'Set up the schedule of values'}</button> <span class="muted small">The lines the contractor bills against. They close once billing starts.</span></p>`}${table(lines, [{ h: '#', k: 'line_no' }, { h: 'Line', html: l => esc(l.description) + (l.change_order ? ' ' + pill('CO') : '') }, { h: 'Cost code', k: 'cost_code' },
      { h: 'Scheduled', num: true, v: l => money(l.scheduled_value) }, { h: 'Billed', num: true, v: l => money(billed(l)) }, { h: 'Share billed', html: l => l.scheduled_value > 0 ? share(billed(l), l.scheduled_value, 101) : '' }])}
    ${sigStrip({ title: `Construction contract ${c.contract_key}: ${c.vendor}`, stack: 'capital', kind: 'construction_contract', id: c.id, ref: '#/projects/projects', why: 'The contractor and the district sign the contract.' })}
    <h3>Change orders</h3>${table(cos, [{ h: '#', k: 'number' }, { h: 'Change', k: 'title' }, { h: 'Amount', num: true, v: x => money(x.amount) }, { h: '', html: x => status(x.status) },
      { h: '', html: x => sigButton({ title: `Change order ${x.number} on ${c.contract_key}: ${x.title}`, stack: 'capital', kind: 'change_order', id: x.id, ref: '#/projects/change-orders', why: 'The contractor, the architect and the district sign the change order.' }) }], { empty: 'None.' })}
    <h3>Pay applications</h3>${table(pas, [{ h: '#', k: 'number' }, { h: 'Period', v: p => day(p.period_to) }, { h: 'Kind', k: 'kind' }, { h: 'Due', num: true, v: p => money(p.amount_due, true) }, { h: '', html: p => status(p.status) }], { empty: 'None yet.' })}`, d => {
    d.querySelector('#sov')?.addEventListener('click', () => sovDialog(c, lines.filter(l => !l.change_order), after));
    d.querySelector('#sc')?.addEventListener('click', () => act('mark_substantial_completion', { p_cc: id, p_date: todayIso() }, 'Substantial completion recorded').then(after));
    d.querySelector('#fa')?.addEventListener('click', () => act('accept_final', { p_cc: id }, r => `Work accepted. Retainage still held: ${money(r.retainage_held, true)}`).then(after));
    d.querySelector('#rr')?.addEventListener('click', () => formDialog(`Release retainage on ${id}`, [{ name: 'm', label: `Amount (held: ${money(c.retainage_held, true)})`, type: 'number', step: '0.01', value: c.retainage_held, required: true },
      { name: 'n', label: 'Note', full: true }], 'Release', f => act('release_retainage', { p_cc: id, p_amount: +f.m, p_note: f.n || null }, r => r?.invoice ? `${r.id} sent to Accounts Payable as ${r.invoice}` : `${r?.id || 'It'} is approved. Send it to your finance office to pay, then record the payment.`)));
  });
}

// ---------- pages ----------
export const constructionPages = {
  async 'Change orders'() {
    const [cos, ccs, codes, P, F] = await Promise.all([sel('change_orders', '*', q => q.order('submitted_at', { ascending: false })), contracts(), sel('cost_codes', 'code,name'), peopleNames(), paperFiles()]);
    const waiting = cos.filter(c => /Pending|Needs board/.test(c.status));
    main().innerHTML = head('Change orders', 'Approved administratively when the project stays within its Board-approved budget; anything that raises the budget needs the Board first (CV(LOCAL)). On contracts of $1 million or more, change orders can add at most 25 percent (Tex. Educ. Code 44.0411). One that change orders bring to $1 million gets the limit from there on.',
        '<button class="primary" id="new">New change order</button>') +
      kpis([{ label: 'Waiting for approval', value: waiting.filter(c => c.status === 'Pending approval').length, sub: money(waiting.filter(c => c.status === 'Pending approval').reduce((a, c) => a + +c.amount, 0)), tone: 'warn' },
            { label: 'Needs the Board', value: cos.filter(c => c.status === 'Needs board approval').length, tone: 'bad' },
            { label: 'Approved, net', value: money(cos.filter(c => c.status === 'Approved').reduce((a, c) => a + +c.amount, 0)) },
            { label: 'Approved count', value: cos.filter(c => c.status === 'Approved').length }]) +
      card('By contract', table(ccs, [{ h: 'Contract', html: c => `<b>${esc(c.id)}</b> ${esc(c.vendor)}<div class="small muted">${esc(c.project)} · ${esc(c.contract_key)}</div>` },
        { h: 'Original', num: true, v: c => money(c.original_amount) }, { h: 'Approved', num: true, v: c => money(c.approved_changes) }, { h: 'Pending', num: true, v: c => money(c.pending_changes) },
        { h: 'Revised', num: true, v: c => money(c.revised_amount) }, { h: '25% rule', html: capPill }])) +
      changeOrderTable(cos, ccs, P, { files: F });
    bind('#new', 'click', () => newChangeOrder(ccs, codes));
    bindChangeOrderActions();
  },

  async 'Pay applications'() {
    const [pas, ccs, inv, P, F] = await Promise.all([sel('pay_apps', '*', q => q.order('submitted_at', { ascending: false })), contracts(),
      sel('invoices', 'id,status', q => q.eq('category', 'Construction pay application')), peopleNames(), paperFiles()]);
    const I = Object.fromEntries(inv.map(i => [i.id, i.status]));
    const ap = stackOn('business_office'), unpaid = pas.filter(p => ap ? p.invoice && I[p.invoice] !== 'Paid' : p.status === 'Approved');
    main().innerHTML = head('Pay applications', 'Contractor billing against the schedule of values. Construction certifies the work is in place, the director approves, and ' + (ap ? 'the pay application becomes an Accounts Payable invoice with its prompt-payment date (Gov’t Code 2251.021).' : 'your finance office pays it by its prompt-payment date (Gov’t Code 2251.021). Record the payment here.'),
        '<button class="primary" id="new">New pay application</button>' + (!ap && unpaid.length ? '<button class="ghost" id="topay">Download what to pay</button>' : '')) +
      kpis([{ label: 'To certify', value: pas.filter(p => p.status === 'Submitted').length, tone: 'warn' }, { label: 'To approve', value: pas.filter(p => p.status === 'Certified').length, tone: 'warn' },
            { label: ap ? 'In Accounts Payable' : 'Waiting to be paid', value: unpaid.length, sub: money(unpaid.reduce((a, p) => a + +p.amount_due, 0)) },
            { label: 'Past the prompt-pay date', value: unpaid.filter(p => daysTo(p.due_on) < 0).length, tone: unpaid.some(p => daysTo(p.due_on) < 0) ? 'bad' : 'ok' },
            { label: 'Retainage held', value: money(ccs.reduce((a, c) => a + +c.retainage_held, 0)) }]) +
      card('Contracts', table(ccs, [{ h: 'Contract', html: c => `<a href="#" data-cc="${c.id}"><b>${esc(c.id)}</b> ${esc(c.vendor)}</a><div class="small muted">${esc(c.project)} · ${esc(c.kind)}</div>` },
        { h: 'Revised', num: true, v: c => money(c.revised_amount) }, { h: 'Billed', html: c => `${bar(c.billed_to_date, c.revised_amount, 101)}<span class="small">${c.pct_complete ?? 0}%</span>` },
        { h: 'Retainage held', num: true, v: c => `${money(c.retainage_held)} (${c.retainage_pct}%)` }, { h: 'Paid', num: true, v: c => money(c.paid_to_date) }, { h: '', html: c => status(c.status) }])) +
      payAppTable(pas, ccs, inv, P, { files: F });
    bindFiles(F);
    const C = Object.fromEntries(ccs.map(c => [c.id, c]));
    bind('#topay', 'click', () => saveCsv('pay-applications-to-pay.csv', [['pay_app', p => p.id], ['contract_number', p => C[p.cc]?.contract_key], ['vendor_name', p => C[p.cc]?.vendor], ['project', p => C[p.cc]?.project],
      ['period_to', p => p.period_to], ['work_to_date', p => p.work_to_date], ['retainage_to_date', p => p.retainage_to_date], ['amount_due', p => p.amount_due], ['due_on', p => p.due_on], ['approved_at', p => String(p.approved_at || '').slice(0, 10)]], unpaid));
    bind('#new', 'click', () => newPayApp(ccs));
    bind('[data-cc]', 'click', (e, a) => contractDialog(a.dataset.cc, () => constructionPages['Pay applications']()));
    bindPayAppActions();
  },

  async 'RFIs and submittals'() {
    const [rfis, subs, projects, ccs, P, F] = await Promise.all([sel('rfis', '*', q => q.order('created_at', { ascending: false })), sel('submittals', '*', q => q.order('created_at', { ascending: false })),
      sel('capital_projects', 'id,name', q => q.order('id')), contracts(), peopleNames(), paperFiles()]);
    const late = d => d && daysTo(d) < 0;
    main().innerHTML = head('RFIs and submittals', 'Questions to the design team and the contractor’s product submittals, with who has the ball and when it is due.',
        '<button class="primary" id="rfi">New RFI</button><button class="ghost" id="sub">New submittal</button>') +
      kpis([{ label: 'Open RFIs', value: rfis.filter(r => r.status === 'Open').length }, { label: 'RFIs overdue', value: rfis.filter(r => r.status === 'Open' && late(r.due_on)).length, tone: 'bad' },
            { label: 'Submittals in review', value: subs.filter(s => s.status === 'Submitted').length }, { label: 'Returned to contractor', value: subs.filter(s => /Revise|Rejected/.test(s.status)).length, tone: 'warn' }]) +
      card('RFIs', table(rfis, [{ h: 'RFI', html: r => `<b>${esc(r.id)}</b><div class="small muted">${esc(r.project)}</div>` },
        { h: 'Question', html: r => `<b>${esc(r.subject)}</b><div class="small">${esc(r.question)}</div>${r.answer ? `<div class="small muted">Answer: ${esc(r.answer)}</div>` : ''}` },
        { h: 'Ball in court', k: 'ball_in_court' }, { h: 'Due', html: r => `${day(r.due_on)}${r.status === 'Open' && late(r.due_on) ? ' ' + pill('Overdue', 'bad') : ''}` },
        { h: 'Impact', html: r => (r.cost_impact ? pill('Cost', 'warn') + ' ' : '') + (r.schedule_impact ? pill('Schedule', 'warn') : '') },
        { h: 'Files', html: r => filesCell(F, 'question', r.id) }, { h: 'Status', html: r => status(r.status === 'Answered' ? 'Answered' : r.status) + toldCell(F, 'question', r.id) }, { h: '', html: r => r.status !== 'Closed' ? `<button class="ghost sm" data-ans="${r.id}">Answer</button>` : '' }], { empty: 'No RFIs.' })) +
      card('Submittals', table(subs, [{ h: 'Submittal', html: s => `<b>${esc(s.id)}</b><div class="small muted">${esc(s.project)}</div>` }, { h: 'Spec', k: 'spec_section' },
        { h: 'Item', html: s => `<b>${esc(s.title)}</b>${s.revision ? ` <span class="muted small">rev ${s.revision}</span>` : ''}${s.note ? `<div class="small muted">${esc(s.note)}</div>` : ''}` },
        { h: 'Ball in court', k: 'ball_in_court' }, { h: 'Due', html: s => `${day(s.due_on)}${s.status === 'Submitted' && late(s.due_on) ? ' ' + pill('Overdue', 'bad') : ''}` },
        { h: 'Files', html: s => filesCell(F, 'submittal', s.id) }, { h: 'Status', html: s => status(s.status) + (s.sent_by_contact ? '<div class="small muted">From the contractor</div>' : '') + toldCell(F, 'submittal', s.id) },
        { h: '', html: s => s.status === 'Submitted' ? `<button class="ghost sm" data-rev="${s.id}">Review</button>` : /Revise|Rejected/.test(s.status) ? `<button class="ghost sm" data-resub="${s.id}">Resubmitted</button>` : '' }], { empty: 'No submittals.' }));
    bindFiles(F);
    const projOpts = projects.map(p => ({ value: p.id, label: `${p.id} ${p.name}` }));
    bind('#rfi', 'click', () => formDialog('New RFI', [{ name: 'p', label: 'Project', type: 'select', options: projOpts, full: true }, { name: 's', label: 'Subject', required: true, full: true },
      { name: 'q', label: 'Question', type: 'textarea', required: true, full: true }, { name: 'b', label: 'Ball in court', type: 'select', options: ['Architect', 'Engineer', 'District', 'Contractor'] },
      { name: 'd', label: 'Answer needed by', type: 'date' }, { name: 'c', label: 'Cost impact?', type: 'select', options: [{ value: 'false', label: 'No' }, { value: 'true', label: 'Possible' }] },
      { name: 'h', label: 'Schedule impact?', type: 'select', options: [{ value: 'false', label: 'No' }, { value: 'true', label: 'Possible' }] }],
      'Log RFI', f => act('save_rfi', { p_project: f.p, p_subject: f.s, p_question: f.q, p_due_on: f.d || null, p_ball: f.b, p_cc: ccs.find(c => c.project === f.p)?.id || null, p_cost: f.c === 'true', p_schedule: f.h === 'true' }, r => `${r.id} logged`)));
    bind('[data-ans]', 'click', (e, b) => formDialog(`Answer ${b.dataset.ans}`, [{ name: 'a', label: 'Answer', type: 'textarea', required: true, full: true },
      { name: 'c', label: 'Close it?', type: 'select', options: [{ value: 'false', label: 'Answered, keep open' }, { value: 'true', label: 'Close' }] }], 'Save',
      f => act('answer_rfi', { p_id: b.dataset.ans, p_answer: f.a, p_close: f.c === 'true' }, 'Answer recorded'), 'A contractor with a sign-in is emailed that the answer is there.'));
    bind('#sub', 'click', () => formDialog('New submittal', [{ name: 'p', label: 'Project', type: 'select', options: projOpts, full: true }, { name: 'sp', label: 'Spec section', required: true, placeholder: '08 71 00' },
      { name: 't', label: 'Item', required: true }, { name: 'd', label: 'Review due', type: 'date' }],
      'Log submittal', f => act('save_submittal', { p_project: f.p, p_spec: f.sp, p_title: f.t, p_due_on: f.d || null, p_cc: ccs.find(c => c.project === f.p)?.id || null }, r => `${r.id} logged`)));
    bind('[data-rev]', 'click', (e, b) => formDialog(`Review ${b.dataset.rev}`, [{ name: 's', label: 'Action', type: 'select', options: ['Approved', 'Approved as noted', 'Revise and resubmit', 'Rejected'] },
      { name: 'n', label: 'Comments', full: true }], 'Save', f => act('review_submittal', { p_id: b.dataset.rev, p_status: f.s, p_note: f.n || null }, 'Review recorded')));
    bind('[data-resub]', 'click', (e, b) => act('review_submittal', { p_id: b.dataset.resub, p_status: 'Submitted', p_note: null }, 'Resubmittal logged as the next revision'));
  },

  async 'Board report'() {
    const items = await sel('board_report_items', '*', q => q.order('on_date', { ascending: false }));
    const months = [...new Set(items.map(i => i.month))].sort().reverse();
    const m = boardMonth && months.includes(boardMonth) ? boardMonth : months[0];
    const shown = items.filter(i => i.month === m);
    const label = d => d ? new Date(d + 'T12:00').toLocaleDateString('en-US', { month: 'long', year: 'numeric' }) : '';
    main().innerHTML = head('Monthly board report', 'CV(LOCAL): the Superintendent reports all change orders and project budget adjustments to the Board each month as a written information report.',
        `<label class="inline">Month <select id="mon">${months.map(x => `<option value="${x}" ${x === m ? 'selected' : ''}>${label(x)}</option>`).join('')}</select></label><button class="ghost" id="print">Print</button>`) +
      `<div class="card report"><h2>Construction change orders and project budget adjustments, ${esc(label(m))}</h2><p class="muted small">Information report. Prepared from the K12 Stack Project Management Stack.</p>
        ${['Change order', 'Budget increase (Board)', 'Budget adjustment'].map(kind => {
          const rows = shown.filter(i => i.item === kind);
          return rows.length ? `<h3>${esc(kind === 'Change order' ? 'Change orders' : kind === 'Budget adjustment' ? 'Budget adjustments within project budgets' : 'Project budget increases approved by the Board')}</h3>` +
            table(rows, [{ h: 'Date', v: i => day(i.on_date) }, { h: 'Project', html: i => `<b>${esc(i.project)}</b> ${esc(i.project_name)}` }, { h: 'Item', k: 'ref' },
              { h: 'Description', html: i => `${esc(i.description)}${i.board_action ? `<div class="small muted">Board action ${esc(i.board_action)}</div>` : ''}` }, { h: 'Amount', num: true, v: i => money(i.amount) }]) +
            `<p class="small"><b>Total: ${money(rows.reduce((a, i) => a + +i.amount, 0))}</b></p>` : '';
        }).join('') || '<div class="empty">Nothing to report this month.</div>'}</div>`;
    bind('#mon', 'change', (e, s) => { boardMonth = s.value; constructionPages['Board report'](); });
    bind('#print', 'click', () => window.print());
  },
};
let boardMonth = null;
