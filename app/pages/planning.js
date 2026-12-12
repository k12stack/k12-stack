// Planning and Funding Stack, phase 2 (0214): priorities, plans, needs, goals, objectives, strategies, action steps,
// planned funding and progress. Every screen reads a server function; the browser never reads a pf_ table.
// Design: docs/design/planning-funding.md.
import '../planning-style.js';
import { main, esc, day, money, num, rpc, act, head, card, kpis, table, status, pill, bind, checks, openDialog, closeDialog, formDialog, toast } from '../ui.js';

const soft = async (p, d) => { try { const v = await p; return v ?? d; } catch { return d; } };
const go = (v, n) => `<a href="#/planning_funding/${v}">${n}</a>`;
const planLink = (id, n) => go('plans?plan=' + encodeURIComponent(id), n);
const SAMPLE = pill('Sample data', 'warn');
const sampleNote = 'These plans, numbers and names are made up for the demo. They are sample data.';
const NOT_YOURS = 'Your role does not include Planning and Funding.';
const CHAIN = '<div class="pf-chain"><b>Priority</b> › <b>Goal</b> › <b>Objective</b> › <b>Strategy</b> › <b>Action step</b> › <b>Person</b> › <b>Funding</b> › <b>Outcome</b></div>';
const CATEGORIES = ['Student achievement', 'Student growth', 'Attendance', 'Discipline', 'Graduation and dropout', 'Demographics', 'Special populations', 'Staffing',
  'Stakeholder feedback', 'Campus processes', 'Program evaluation', 'Other'];
const standTone = l => l === 'Met' || l === 'On track' ? 'ok' : l === 'Behind' ? 'bad' : 'warn';
const val = (v, unit) => v == null ? '' : num(v) + (unit === '%' ? '%' : unit ? ' ' + unit : '');
const people = (list, v) => list.map(p => ({ value: p.id, label: p.name + (p.title ? ', ' + p.title : '') }));

// Where an objective stands, with the numbers it was worked out from, so nobody has to trust a label.
function standing(o) {
  const s = o.standing || {}, p = s.progress == null ? null : Math.max(0, Math.min(1, +s.progress));
  const meter = p == null ? '' : `<div class="pf-meter ${standTone(s.label)}" title="Progress from baseline to target"><i style="width:${Math.round(p * 100)}%"></i>${
    s.elapsed != null ? `<u style="left:${Math.round(s.elapsed * 100)}%" title="Where the calendar is"></u>` : ''}</div>`;
  const why = s.label === 'Not measured' ? 'No measurement has been recorded.'
    : s.label === 'Not measurable yet' ? '' : `${val(s.latest, o.unit)} on ${day(s.latest_on)}: ${Math.round((+s.progress || 0) * 100)}% of the way from baseline to target${
      s.elapsed != null ? `, with ${Math.round(s.elapsed * 100)}% of the time gone` : ''}.`;
  return `${pill(s.label || 'Not measured', standTone(s.label))}${meter}${why ? `<div class="muted small">${esc(why)}</div>` : ''}`;
}

const lawPicker = (title, reqs, chosen, save) => openDialog(title, `<p class="muted">Tick what this addresses. It records what you pointed at. It does not decide whether the plan meets the law.</p>
  <form id="pfpick"><div class="pf-pick">${reqs.map(r => `<label><input type="checkbox" name="c" value="${esc(r.code)}" ${chosen.includes(r.code) ? 'checked' : ''}>
    <span><b>${esc(r.label)}</b> <span class="muted">Educ. Code ${esc(r.cite)}</span><small>${esc(r.asks)}</small></span></label>`).join('')}</div>
  <div class="formactions"><button type="button" class="ghost" id="pfcancel">Cancel</button><button class="primary">Save</button></div></form>`, d => {
  d.querySelector('#pfcancel').addEventListener('click', closeDialog);
  d.querySelector('#pfpick').addEventListener('submit', e => { e.preventDefault(); save([...new FormData(e.target).getAll('c')]); });
});

async function onePlan(id) {
  const [p, more] = await Promise.all([soft(rpc('pf_plan', { p_id: id }), null), soft(rpc('pf_plan_more', { p_id: id }), {})]);
  if (!p) { main().innerHTML = head('Plan', 'This plan is not one you can open, or it does not exist. ' + go('plans', 'Back to plans')); return; }
  const E = p.can_edit, L = p.leads, reqs = p.requirements || [], cites = Object.fromEntries(reqs.map(r => [r.code, r.cite]));
  const addr = (kind, x) => (x.addresses || []).map(c => pill(cites[c] || c)).join(' ') + (E && reqs.length ? ` <a href="#" data-law="${kind}:${x.id}">${(x.addresses || []).length ? 'change' : 'Point at what the law asks'}</a>` : '');
  const gapList = (p.gaps || []).map(g => ({ ok: false, text: g }));
  const flow = p.status === 'Approved'
    ? `Approved by ${esc(p.approved_by || '')} on ${day(p.approved_at)} and sealed. Fingerprint ${esc((p.sha256 || '').slice(0, 12))}. A change is a new version.`
    : p.status === 'Superseded' ? `This is version ${esc(p.version)}, replaced by a newer version. It is kept as it was approved, fingerprint ${esc((p.sha256 || '').slice(0, 12))}, and does not change.`
    : p.status === 'Submitted' ? `Submitted by ${esc(p.submitted_by || '')} on ${day(p.submitted_at)}. It is approved by someone other than the person who submitted it.`
    : p.status === 'Returned' ? `Returned: ${esc(p.return_reason || '')}` : 'A draft decides nothing. Submit it when the list below is clear.';
  const buttons = [
    E ? `<button id="submit" class="primary" ${gapList.length ? 'disabled title="Clear the list first"' : ''}>Submit for approval</button>` : '',
    p.can_approve ? '<button id="approve" class="primary">Approve and seal</button><button id="return">Return with a reason</button>' : '',
    p.can_board && p.status !== 'Superseded' ? '<button id="board">Record the board\'s action</button>' : '',
    more.can_revise ? '<button id="revise">Start a new version</button>' : '',
    more.can_copy_forward ? '<button id="forward">Copy to next year</button>' : ''].join(' ');
  const versions = more.versions || [], filed = more.reviews || [];
  const versionNote = (more.draft_version ? `<p>${pill('New version in draft', 'warn')} Version ${esc(more.draft_version.version)} is being drafted. This version stays in force until that one is approved. ${planLink(more.draft_version.id, 'Open the draft')}</p>` : '') +
    (p.revises ? `<p class="muted">This is version ${esc(p.version)}. ${p.status === 'Approved' ? 'It replaced' : 'When approved it replaces'} ${planLink(p.revises, 'version ' + (p.version - 1))}${p.status === 'Approved' ? '' : ', and the action steps, measurements and reviews move across'}.</p>` : '') +
    (more.copied_from ? `<p class="muted">Copied forward from ${planLink(more.copied_from, esc(more.copied_from_title || 'last year\'s plan'))}. Dates and fiscal years were moved a year. Check each baseline against this year's data before submitting.</p>` : '');

  const strategy = (o, s) => `<div class="pf-str"><p>${esc(s.description)}</p>
    <div class="pf-meta"><span>${status(s.status)}</span><span>Responsible: <b>${esc(s.owner_name || 'no one yet')}</b></span>${s.department ? `<span>${esc(s.department)}</span>` : ''}
      ${s.starts_on || s.ends_on ? `<span>${day(s.starts_on)} to ${day(s.ends_on)}</span>` : ''}${s.monitoring ? `<span>Monitored: ${esc(s.monitoring)}</span>` : ''}${s.formative ? `<span>Formative check: ${esc(s.formative)}</span>` : ''}</div>
    <div class="pf-meta">${addr('strategy', s)}</div>
    <ul class="pf-list">${(s.funding || []).map(f => `<li><span class="amt">${esc(money(f.planned))}</span><span>${esc(f.source)}, planned for ${esc(f.fiscal_year)}</span>
      ${f.account_key ? `<span class="muted">account ${esc(f.account_key)}</span>` : ''}${f.grant_ref ? `<span class="muted">grant ${esc(f.grant_ref)}</span>` : ''}${f.note ? `<span class="muted">${esc(f.note)}</span>` : ''}
      ${E ? `<a href="#" data-unfund="${f.id}">withdraw</a>` : ''}</li>`).join('') || '<li class="muted">No funding planned for this strategy.</li>'}
      ${(s.funding || []).length > 1 ? `<li><span class="amt">${esc(money(s.planned))}</span><b>planned in all</b></li>` : ''}</ul>
    <ul class="pf-list">${(s.actions || []).map(a => `<li>${a.status === 'Done' ? pill('Done', 'ok') : a.late ? pill('Late', 'bad') : pill('Open')}<span>${esc(a.title)}</span>
      <span class="muted">${esc(a.owner_name || 'unassigned')}${a.due_on ? ', due ' + day(a.due_on) : ''}${a.note ? ' · ' + esc(a.note) : ''}</span>
      ${a.status === 'Open' && (L || a.owner === p.me || s.owner === p.me) ? `<a href="#" data-done="${a.id}">mark done</a>` : ''}</li>`).join('')}</ul>
    <div class="pf-acts">${E ? `<button data-edit-str="${s.id}" data-obj="${o.id}">Edit</button><button data-fund="${s.id}">Add planned funding</button>` : ''}
      ${L || s.owner === p.me ? `<button data-act="${s.id}">Add an action step</button><button data-sstatus="${s.id}" data-now="${esc(s.status)}">Set status</button>` : ''}</div></div>`;

  const objective = (g, o) => `<div class="pf-obj"><h4>${esc(o.statement)}</h4>
    <div class="pf-nums"><span>Baseline <b>${esc(val(o.baseline, o.unit)) || '—'}</b></span><span>Target <b>${esc(val(o.target, o.unit)) || '—'}</b></span>
      <span>By <b>${day(o.due_on) || '—'}</b></span><span>Measured by <b>${esc(o.measure || '—')}</b></span><span>For <b>${esc(o.population || '—')}</b></span><span>Responsible <b>${esc(o.owner_name || '—')}</b></span></div>
    ${(o.still_needs || []).length ? `<div>${pill('Not measurable yet', 'warn')} <span class="muted">Still needs ${esc(o.still_needs.join('; '))}.</span></div>` : standing(o)}
    <div class="pf-meta">${addr('objective', o)}</div>
    <div class="pf-acts">${E ? `<button data-edit-obj="${o.id}" data-goal="${g.id}">Edit</button><button data-add-str="${o.id}">Add a strategy</button>` : ''}
      ${!(o.still_needs || []).length && (L || o.owner === p.me) ? `<button data-measure="${o.id}">Record a measurement</button>` : ''}
      ${(o.measurements || []).length ? `<a href="#" data-hist="${o.id}">${o.measurements.length} measurement${o.measurements.length === 1 ? '' : 's'}</a>` : ''}
      ${filed.filter(r => r.objective === o.id).map((r, i) => `<a href="#" data-rev="${o.id}:${i}">${esc(r.window_name)}</a>`).join(' ')}</div>
    ${(o.strategies || []).map(s => strategy(o, s)).join('') || '<p class="muted small">No strategy yet.</p>'}</div>`;

  main().innerHTML = head(p.title, `${status(p.status)} ${p.kind === 'District' ? 'District plan' : esc(p.kind) + ' plan for ' + esc(p.unit_name)}, ${esc(p.school_year)}. Owner: ${esc(p.owner_name || 'no one')}. ${p.sample ? SAMPLE : ''} ${go('plans', 'All plans')}`, buttons) + CHAIN +
    card('Where this plan stands', `<p>${flow}</p>${versionNote}${p.board_action ? `<p class="muted">Board action recorded: ${esc(p.board_action)}, ${day(p.board_action_on)}. Educ. Code 11.251(a) has the board approve performance objectives each year.</p>` : ''}
      ${E || p.status === 'Submitted' ? (gapList.length ? `<p><b>Before it can be submitted:</b></p>${checks(gapList)}` : checks([{ ok: true, text: 'Nothing is missing. Every objective is measurable and every strategy has a responsible person.' }])) : ''}
      ${!E && p.edit_note && p.status !== 'Approved' ? `<p class="muted">${esc(p.edit_note)}</p>` : ''}`) +
    card('Needs assessment', ((p.needs || []).map(n => `<div class="pf-need">${pill(n.kind, n.kind === 'Strength' ? 'ok' : 'warn')} ${n.priority ? pill('Priority') : ''} <b>${esc(n.category)}</b>
      <div>${esc(n.statement)}</div><div class="muted small">Source: ${esc(n.data_source)}${n.root_cause ? ' · Root cause: ' + esc(n.root_cause) : ''}</div>
      <div class="pf-meta">${addr('need', n)} ${E ? `<a href="#" data-edit-need="${n.id}">edit</a>` : ''}</div></div>`).join('') || '<p class="muted">No findings yet. Each finding names the data it comes from.</p>'),
      E ? '<button id="addneed">Add a finding</button>' : '') +
    card('Goals, objectives and strategies', ((p.goals || []).map(g => `<div class="pf-goal"><h3>${esc(g.title)}</h3>
      <div class="pf-meta">${g.priority_name ? `<span>Priority: ${esc(g.priority_name)}</span>` : ''}${g.supports_title ? `<span>Supports the district goal: ${esc(g.supports_title)}</span>` : ''}
        ${g.required_for_campuses ? `<span>${pill('Required for every campus')}</span>` : ''}${g.description ? `<span>${esc(g.description)}</span>` : ''}</div>
      <div class="pf-acts">${E ? `<button data-edit-goal="${g.id}">Edit goal</button><button data-add-obj="${g.id}">Add an objective</button>` : ''}</div>
      ${(g.objectives || []).map(o => objective(g, o)).join('') || '<p class="muted small">No objective yet.</p>'}</div>`).join('') || '<p class="muted">No goals yet.</p>'),
      E ? '<button id="addgoal">Add a goal</button>' : '') +
    (reqs.length ? card('What the law asks of this plan', `<p class="muted">Educ. Code ${p.kind === 'District' ? '11.252(a)' : '11.253(d)'}, read on the State's page on Dec 11, 2026. This shows what a person pointed a finding, objective or strategy at.
      It does not say the plan meets the law, and no attorney has reviewed the reading. ${go('what-the-law-asks', 'Sources')}</p>` +
      reqs.map(r => `<div class="pf-law"><span class="muted">${esc(r.cite)}</span><span><b>${esc(r.label)}</b><small>${esc(r.asks)}</small></span>
        <span>${r.addressed_by ? pill(`${r.addressed_by} pointed here`, 'ok') : pill('Nothing points here', 'warn')}</span></div>`).join('')) : '') +
    (versions.length > 1 ? card('Versions', table(versions, [{ h: 'Version', html: v => v.id === p.id ? `<b>Version ${esc(v.version)}</b> (this one)` : planLink(v.id, 'Version ' + esc(v.version)) },
      { h: 'Status', html: v => status(v.status === 'Approved' ? 'In force' : v.status) }, { h: 'Approved', v: v => v.approved_at ? `${day(v.approved_at)} by ${v.approved_by || ''}` : '' },
      { h: 'Fingerprint', v: v => (v.sha256 || '').slice(0, 12) }], { search: false })) : '');

  const all = (p.goals || []).flatMap(g => (g.objectives || []).map(o => ({ g, o })));
  const findObj = oid => all.find(x => x.o.id === oid)?.o, findStr = sid => all.flatMap(x => x.o.strategies || []).find(s => s.id === sid);
  const who = people(p.people || []);
  bind('#submit', 'click', () => act('pf_submit_plan', { p_id: id }, 'Submitted for approval'));
  const openNew = async (fn, done) => { try { const r = await rpc(fn, { p_id: id }); toast(done(r), 'ok'); location.hash = '#/planning_funding/plans?plan=' + r.id; } catch (e) { toast(e.message, 'bad'); } };
  bind('#revise', 'click', () => { if (confirm('Start a new version? You get a draft copy to change. This version stays in force and sealed until the new one is approved; then the action steps, measurements and reviews move to it.')) openNew('pf_revise_plan', r => `Version ${r.version} started`); });
  bind('#forward', 'click', () => { if (confirm('Copy this plan to next school year as a draft? Dates and fiscal years move a year. This year\'s plan and its measurements are not touched.')) openNew('pf_copy_plan_forward', r => `Copied to ${r.school_year}`); });
  bind('[data-rev]', 'click', (e, b) => { e.preventDefault(); const [oid, i] = b.dataset.rev.split(':'), o = findObj(oid), r = filed.filter(x => x.objective === oid)[+i]; reviewCard(o, r); });
  bind('#approve', 'click', () => { if (confirm('Approve this plan? Its needs, goals, objectives, strategies and planned funding are sealed and cannot be edited afterwards.')) act('pf_decide_plan', { p_id: id, p_approve: true }, 'Approved and sealed'); });
  bind('#return', 'click', () => formDialog('Return this plan', [{ name: 'reason', label: 'What needs to change', type: 'textarea', required: true, full: true }], 'Return',
    f => act('pf_decide_plan', { p_id: id, p_approve: false, p_reason: f.reason }, 'Returned'), 'The person who submitted it reads this.'));
  bind('#board', 'click', () => formDialog('Record the board\'s action', [{ name: 'action', label: 'The action, as the minutes read', required: true, full: true, value: p.board_action || '' },
    { name: 'on', label: 'Meeting date', type: 'date', required: true, value: p.board_action_on || '' }], 'Save',
    f => act('pf_record_board_action', { p_id: id, p_action: f.action, p_on: f.on }, 'Saved'),
    'Educ. Code 11.251(a): the board approves district and campus performance objectives each year. This records that it did; it does not hold the plan back.'));

  const needForm = n => formDialog(n ? 'Edit this finding' : 'Add a finding', [
    { name: 'category', label: 'Category', type: 'select', options: CATEGORIES, value: n?.category || 'Student achievement' },
    { name: 'kind', label: 'Need or strength', type: 'select', options: ['Need', 'Strength'], value: n?.kind || 'Need' },
    { name: 'statement', label: 'What the data shows', type: 'textarea', required: true, full: true, value: n?.statement, help: 'About groups of students or staff. Never name a student.' },
    { name: 'data_source', label: 'Where it comes from', required: true, full: true, value: n?.data_source, help: 'The report, assessment or survey. A finding with no source is not kept.' },
    { name: 'root_cause', label: 'Root cause, if known', full: true, value: n?.root_cause },
    { name: 'priority', label: 'A priority need', type: 'select', options: [{ value: 'false', label: 'No' }, { value: 'true', label: 'Yes' }], value: String(!!n?.priority) }], 'Save',
    f => act('pf_save_need', { p_plan: id, p_id: n?.id || null, p_fields: { ...f, priority: f.priority === 'true' } }, 'Saved'));
  bind('#addneed', 'click', () => needForm(null));
  bind('[data-edit-need]', 'click', (e, b) => { e.preventDefault(); needForm(p.needs.find(n => n.id === b.dataset.editNeed)); });

  const goalForm = g => formDialog(g ? 'Edit this goal' : 'Add a goal', [
    { name: 'title', label: 'Goal', required: true, full: true, value: g?.title },
    { name: 'description', label: 'Description', type: 'textarea', full: true, value: g?.description },
    { name: 'priority', label: 'District priority it serves', type: 'select', blank: 'None', options: (p.priorities || []).map(x => ({ value: x.id, label: x.name })), value: g?.priority || '' },
    ...(p.kind === 'District' ? [{ name: 'required_for_campuses', label: 'Required for every campus', type: 'select', options: [{ value: 'false', label: 'No' }, { value: 'true', label: 'Yes: every campus plan carries a goal under it' }], value: String(!!g?.required_for_campuses) }]
      : [{ name: 'supports', label: 'District goal it supports', type: 'select', blank: 'None', options: (p.district_goals || []).map(x => ({ value: x.id, label: x.title + (x.required ? ' (required)' : '') })), value: g?.supports || '' }])], 'Save',
    f => act('pf_save_goal', { p_plan: id, p_id: g?.id || null, p_fields: { ...f, required_for_campuses: f.required_for_campuses === 'true' } }, 'Saved'));
  bind('#addgoal', 'click', () => goalForm(null));
  bind('[data-edit-goal]', 'click', (e, b) => goalForm(p.goals.find(g => g.id === b.dataset.editGoal)));

  const objForm = (goal, o) => formDialog(o ? 'Edit this objective' : 'Add a performance objective', [
    { name: 'statement', label: 'Objective', type: 'textarea', required: true, full: true, value: o?.statement, help: 'For example: raise grade 3 reading at Meets or above from 58 percent to 70 percent.' },
    { name: 'baseline', label: 'Baseline: where things stand', type: 'number', step: 'any', value: o?.baseline }, { name: 'target', label: 'Target: the number to reach', type: 'number', step: 'any', value: o?.target },
    { name: 'unit', label: 'Unit', value: o?.unit ?? '%', help: '%, days, students' }, { name: 'measure', label: 'How it is measured', value: o?.measure },
    { name: 'population', label: 'Which students or staff', value: o?.population, help: 'A group. Never a named student.' },
    { name: 'owner', label: 'Responsible person', type: 'select', blank: 'Choose', options: who, value: o?.owner || '' },
    { name: 'starts_on', label: 'Start', type: 'date', value: o?.starts_on }, { name: 'due_on', label: 'Reach it by', type: 'date', value: o?.due_on }], 'Save',
    f => act('pf_save_objective', { p_goal: goal, p_id: o?.id || null, p_fields: f }, r => (r.still_needs || []).length ? `Saved. Still needs ${r.still_needs.join('; ')}.` : 'Saved. This objective is measurable.'),
    'An objective is measurable when it has a baseline, a target, a measure, a group, a date and a responsible person. Save what you have; the plan lists what is missing.');
  bind('[data-add-obj]', 'click', (e, b) => objForm(b.dataset.addObj, null));
  bind('[data-edit-obj]', 'click', (e, b) => objForm(b.dataset.goal, findObj(b.dataset.editObj)));

  const strForm = (obj, s) => formDialog(s ? 'Edit this strategy' : 'Add a strategy', [
    { name: 'description', label: 'Strategy', type: 'textarea', required: true, full: true, value: s?.description },
    { name: 'owner', label: 'Responsible person', type: 'select', blank: 'Choose', options: who, value: s?.owner || '' }, { name: 'department', label: 'Supporting department', value: s?.department },
    { name: 'starts_on', label: 'Start', type: 'date', value: s?.starts_on }, { name: 'ends_on', label: 'End', type: 'date', value: s?.ends_on },
    { name: 'monitoring', label: 'When it is monitored', value: s?.monitoring, help: 'For example: every six weeks.' }, { name: 'formative', label: 'What shows it is working', value: s?.formative }], 'Save',
    f => act('pf_save_strategy', { p_objective: obj, p_id: s?.id || null, p_fields: f }, 'Saved'));
  bind('[data-add-str]', 'click', (e, b) => strForm(b.dataset.addStr, null));
  bind('[data-edit-str]', 'click', (e, b) => strForm(b.dataset.obj, findStr(b.dataset.editStr)));

  bind('[data-fund]', 'click', (e, b) => formDialog('Add planned funding', [
    { name: 'source', label: 'Funding source', required: true, value: 'General Fund', help: 'General Fund, Title I, Part A, and so on.' },
    { name: 'planned', label: 'Planned amount', type: 'number', step: '0.01', min: 0, required: true },
    { name: 'fy', label: 'Fiscal year', type: 'number', required: true, value: 2000 + Number(p.school_year.slice(5)) },
    { name: 'account', label: 'Account code, if known', help: 'The code as Business and Finance lists it.' }, { name: 'grant', label: 'Grant id, if there is one' }, { name: 'note', label: 'What it pays for', full: true }], 'Save',
    f => act('pf_save_funding', { p_strategy: b.dataset.fund, p_source: f.source, p_planned: Number(f.planned), p_fiscal_year: Number(f.fy), p_account_key: f.account || null, p_grant_ref: f.grant || null, p_note: f.note || null }, 'Saved'),
    'This is a plan, not a budget entry. It creates no purchase order and moves no money. Actual spending stays in Business and Finance.'));
  bind('[data-unfund]', 'click', (e, b) => { e.preventDefault(); if (confirm('Withdraw this planned amount?')) act('pf_withdraw_funding', { p_id: b.dataset.unfund }, 'Withdrawn'); });
  bind('[data-act]', 'click', (e, b) => formDialog('Add an action step', [{ name: 'title', label: 'The step', required: true, full: true },
    { name: 'owner', label: 'Who does it', type: 'select', blank: 'Choose', options: who }, { name: 'due', label: 'Due', type: 'date' }], 'Save',
    f => act('pf_save_action', { p_strategy: b.dataset.act, p_id: null, p_title: f.title, p_owner: f.owner || null, p_due_on: f.due || null }, 'Saved. The person is told.')));
  bind('[data-done]', 'click', (e, b) => { e.preventDefault(); formDialog('Mark this step done', [{ name: 'note', label: 'What was done', type: 'textarea', full: true }], 'Mark done',
    f => act('pf_complete_action', { p_id: b.dataset.done, p_note: f.note || null }, 'Done')); });
  bind('[data-sstatus]', 'click', (e, b) => formDialog('Set the strategy\'s status', [{ name: 'status', label: 'Status', type: 'select', options: ['Not started', 'Under way', 'Done', 'Stopped'], value: b.dataset.now }], 'Save',
    f => act('pf_set_strategy_status', { p_id: b.dataset.sstatus, p_status: f.status }, 'Saved')));
  bind('[data-measure]', 'click', (e, b) => { const o = findObj(b.dataset.measure); measureForm(o); });
  bind('[data-hist]', 'click', (e, b) => { e.preventDefault(); const o = findObj(b.dataset.hist);
    openDialog('Measurements', `<p>${esc(o.statement)}</p>` + table(o.measurements, [{ h: 'Date', v: m => day(m.on_date) }, { h: 'Value', num: true, v: m => val(m.value, o.unit) }, { h: 'Note', k: 'note' }, { h: 'Entered by', k: 'by' }], { search: false })); });
  bind('[data-law]', 'click', (e, b) => { e.preventDefault(); const [kind, xid] = b.dataset.law.split(':');
    const x = kind === 'need' ? p.needs.find(n => n.id === xid) : kind === 'objective' ? findObj(xid) : findStr(xid);
    lawPicker('What does this address?', reqs, x.addresses || [], codes => act('pf_set_addresses', { p_kind: kind, p_id: xid, p_codes: codes }, 'Saved')); });
}

// A filed review, read-only: the numbers on file when it was filed and what the reviewer wrote.
const reviewCard = (o, r) => openDialog(`${r.window_name || r.kind + ' review'}`, `<p>${esc(o.statement)}</p>
  <div class="pf-nums"><span>Expected by now <b>${esc(val(r.expected, o.unit)) || '—'}</b></span><span>Latest measurement on file <b>${esc(val(r.actual, o.unit)) || 'none'}</b>${r.actual_on ? ' on ' + day(r.actual_on) : ''}</span>
    <span>Target <b>${esc(val(o.target, o.unit))}</b></span><span>Implementation <b>${esc(r.implementation || '—')}</b></span></div>
  ${[['Evidence', r.evidence], ['Obstacles', r.obstacles], ['Corrective actions', r.corrective], ['Recommended changes', r.changes]].filter(x => x[1]).map(x => `<p><b>${x[0]}.</b> ${esc(x[1])}</p>`).join('')}
  <p class="muted small">${r.status === 'Filed' ? `Filed ${day(r.filed_at)} by ${esc(r.reviewer || '')}. A filed review is not edited.` : 'Draft, not filed.'}${r.next_review_on ? ' Next review ' + day(r.next_review_on) + '.' : ''}
    "Expected by now" is a straight line from baseline to target; it is arithmetic, not a judgment.</p>`);

const measureForm = o => formDialog('Record a measurement', [
  { name: 'value', label: `Value${o.unit ? ' (' + o.unit + ')' : ''}`, type: 'number', step: 'any', required: true }, { name: 'on', label: 'Measured on', type: 'date', required: true, value: new Date().toLocaleDateString('en-CA') },
  { name: 'note', label: 'Where the number comes from', full: true }], 'Save',
  f => act('pf_record_measurement', { p_objective: o.id, p_on_date: f.on, p_value: Number(f.value), p_note: f.note || null }, r => `Recorded. ${r.standing?.label || ''}`),
  `${esc(o.statement)} Baseline ${esc(val(o.baseline, o.unit))}, target ${esc(val(o.target, o.unit))}. Measurements are added, never changed.`);

const planCols = [{ h: 'Plan', html: p => planLink(p.id, esc(p.title)) + (p.version > 1 ? ` <span class="muted">version ${esc(p.version)}</span>` : '') + (p.sample ? ' ' + SAMPLE : '') }, { h: 'For', k: 'unit_name' }, { h: 'Year', k: 'school_year' }, { h: 'Status', html: p => status(p.status) },
  { h: 'Owner', k: 'owner_name' }, { h: 'Objectives', num: true, html: p => planLink(p.id, num(p.objectives)) }, { h: 'Strategies', num: true, html: p => planLink(p.id, num(p.strategies)) },
  { h: 'Planned', num: true, html: p => planLink(p.id, esc(money(p.planned))) }];

const pages = {
  async Overview() {
    const o = await soft(rpc('pf_overview'), null);
    if (!o) { main().innerHTML = head('Planning and funding overview', NOT_YOURS); return; }
    const st = o.by_standing || {}, bs = o.by_status || {}, behind = st.Behind || 0, notm = (st['Not measured'] || 0) + (st['Not measurable yet'] || 0);
    main().innerHTML = head('Planning and funding overview', `One record from a district priority to a measured outcome. ${o.sample ? SAMPLE + ' ' + esc(sampleNote) : ''}`,
      o.can_start ? `<a class="btn primary" href="#/planning_funding/plans">Start or open a plan</a>` : '') + CHAIN +
      kpis([
        { label: 'Waiting for approval', value: go('plans', bs.Submitted || 0), tone: bs.Submitted ? 'warn' : 'ok', sub: `${bs.Approved || 0} approved, ${(bs.Draft || 0) + (bs.Returned || 0)} in draft` },
        { label: 'Objectives on track or met', value: go('progress', (st['On track'] || 0) + (st.Met || 0)), tone: 'ok', sub: `of ${o.objectives || 0} objectives` },
        { label: 'Objectives behind', value: go('progress', behind), tone: behind ? 'bad' : 'ok', sub: `${notm} not measured yet` },
        { label: 'Need a new measurement', value: go('progress', o.stale || 0), tone: o.stale ? 'warn' : 'ok', sub: 'no recent measurement' },
        { label: 'Strategies with no funding', value: go('funding', o.unfunded || 0), tone: o.unfunded ? 'warn' : 'ok', sub: `of ${o.strategies || 0} strategies` },
        { label: 'Planned funding', value: go('funding', esc(money(o.planned))), sub: 'planned, not spent' },
        { label: 'Action steps overdue', value: go('plans', o.overdue || 0), tone: o.overdue ? 'bad' : 'ok', sub: 'open past their due date' }]) +
      ((o.waiting || []).length && o.can_approve ? card('Waiting for your decision', table(o.waiting, [{ h: 'Plan', html: p => planLink(p.id, esc(p.title)) }, { h: 'Submitted', v: p => day(p.submitted_at) },
        { h: 'Owner', k: 'owner_name' }, { h: '', html: p => planLink(p.id, 'Open and decide') }], { search: false })) : '') +
      card('Assigned to you', table(o.mine || [], [{ h: 'What', k: 'kind' }, { h: 'Item', html: m => planLink(m.plan, esc(m.title)) }, { h: 'Plan', k: 'plan_title' },
        { h: 'Due', html: m => m.due ? (m.late ? pill('Late', 'bad') + ' ' : '') + day(m.due) : '' }], { empty: 'Nothing is assigned to you.', search: false })) +
      card('Plans', table(o.plans || [], planCols, { empty: 'No plans yet.', search: false }));
  },

  async Plans() {
    const id = decodeURIComponent(location.hash.split('?plan=')[1] || '');
    if (id) return onePlan(id);
    const o = await soft(rpc('pf_plan_list'), null);
    if (!o) { main().innerHTML = head('Plans', NOT_YOURS); return; }
    const units = o.units || [];
    main().innerHTML = head('Plans', 'District, campus and department improvement plans. You see the plans you lead or have work in, and every approved plan.',
      o.office || units.length ? '<button id="newplan" class="primary">Start a plan</button>' : '') +
      card('', table(o.plans || [], planCols, { empty: 'No plans yet.' }));
    bind('#newplan', 'click', () => formDialog('Start a plan', [
      { name: 'what', label: 'Plan for', type: 'select', required: true, options: [...(o.office ? [{ value: 'District:', label: 'The district' }] : []),
        ...units.map(u => ({ value: (u.kind === 'campus' ? 'Campus:' : 'Department:') + u.id, label: u.name + (u.kind === 'campus' ? ' (campus)' : ' (department)') }))] },
      { name: 'year', label: 'School year', required: true, value: o.this_year, help: 'Written like 2026-27.' }], 'Start',
      async f => { const [kind, unit] = f.what.split(':');
        try { const r = await rpc('pf_create_plan', { p_kind: kind, p_unit: unit || null, p_school_year: f.year }); closeDialog(); toast('Plan started', 'ok'); location.hash = '#/planning_funding/plans?plan=' + r.id; }
        catch (e) { toast(e.message, 'bad'); } },
      'Educ. Code 11.252(a): the superintendent develops the district plan with the district-level committee. 11.253(c): the principal develops the campus plan with the campus-level committee.'));
  },

  async Funding() {
    const o = await soft(rpc('pf_funding_overview'), null);
    if (!o) { main().innerHTML = head('Funding', NOT_YOURS); return; }
    main().innerHTML = head('Funding', `Money planned behind each strategy. ${o.sample ? SAMPLE : ''}`) +
      `<p class="muted">These are planned amounts entered in the plans. Actual spending, encumbrances and balances stay in Business and Finance and are not connected to this screen yet.</p>` +
      kpis([{ label: 'Planned in all', value: esc(money(o.planned)), sub: 'across the plans you can see' },
        { label: 'Funding sources', value: (o.by_source || []).length }, { label: 'Strategies with no funding', value: (o.unfunded || []).length, tone: (o.unfunded || []).length ? 'warn' : 'ok' }]) +
      card('By funding source', table(o.by_source || [], [{ h: 'Source', k: 'source' }, { h: 'Lines', num: true, k: 'lines' }, { h: 'Planned', num: true, v: s => money(s.planned) }], { empty: 'No funding planned yet.', search: false })) +
      card('By plan', table(o.by_plan || [], [{ h: 'Plan', html: p => planLink(p.plan, esc(p.title)) }, { h: 'For', k: 'unit_name' }, { h: 'Year', k: 'school_year' },
        { h: 'Planned', num: true, html: p => planLink(p.plan, esc(money(p.planned))) }], { empty: 'No funding planned yet.', search: false })) +
      card('Every planned line', table(o.lines || [], [{ h: 'Plan', html: l => planLink(l.plan, esc(l.plan_title)) }, { h: 'Strategy', k: 'strategy' }, { h: 'Source', k: 'source' }, { h: 'Fund', k: 'fund' },
        { h: 'Account', k: 'account_key' }, { h: 'Grant', k: 'grant_ref' }, { h: 'Fiscal year', k: 'fiscal_year' }, { h: 'Planned', num: true, v: l => money(l.planned) }], { empty: 'No funding planned yet.' })) +
      card('Strategies with no funding planned', table(o.unfunded || [], [{ h: 'Strategy', k: 'strategy' }, { h: 'Plan', html: u => planLink(u.plan, esc(u.plan_title)) }, { h: 'Responsible', k: 'owner_name' }],
        { empty: 'Every strategy has funding planned.', search: false }));
  },

  async Progress() {
    const o = await soft(rpc('pf_progress_overview'), null);
    if (!o) { main().innerHTML = head('Progress', NOT_YOURS); return; }
    const rows = o.objectives || [];
    main().innerHTML = head('Progress', `Every objective, where it started, where it is going and the latest measurement. An objective with no measurement in ${esc(o.stale_days)} days needs an update. ${o.sample ? SAMPLE : ''}`) +
      card('', table(rows, [{ h: 'Objective', html: r => planLink(r.plan, esc(r.statement)) + `<div class="muted small">${esc(r.unit_name)} · ${esc(r.goal)}</div>` },
        { h: 'Baseline', num: true, v: r => val(r.baseline, r.unit) }, { h: 'Latest', num: true, html: r => r.standing?.latest == null ? '' : esc(val(r.standing.latest, r.unit)) + `<div class="muted small">${day(r.standing.latest_on)}</div>` },
        { h: 'Target', num: true, v: r => val(r.target, r.unit) }, { h: 'By', v: r => day(r.due_on) }, { h: 'Standing', html: r => standing(r) + (r.standing?.stale && !['Met', 'Not measurable yet'].includes(r.standing?.label) ? ' ' + pill('Needs an update', 'warn') : '') },
        { h: 'Responsible', k: 'owner_name' }, { h: '', html: r => r.can_measure && r.standing?.label !== 'Not measurable yet' ? `<button data-m="${r.id}">Record</button>` : '' }], { empty: 'No objectives yet.' }));
    bind('[data-m]', 'click', (e, b) => measureForm(rows.find(r => r.id === b.dataset.m)));
  },

  async Reviews() {
    const o = await soft(rpc('pf_reviews_overview'), null);
    if (!o) { main().innerHTML = head('Reviews', NOT_YOURS); return; }
    const rows = o.reviews || [], wins = o.windows || [], due = rows.filter(r => r.status !== 'Filed'), mineDue = due.filter(r => r.can_write);
    main().innerHTML = head('Reviews', `Formative and summative reviews of each objective, on the dates the district sets. ${o.sample ? SAMPLE : ''}`,
      o.can_manage ? '<button id="addwin" class="primary">Add a review window</button>' : '') +
      `<p class="muted">Educ. Code 11.252(a)(8) asks a district plan for formative evaluation criteria and 11.253(d)(7) asks a campus to measure progress periodically. Neither sets dates: these are the district's own.</p>` +
      kpis([{ label: 'Reviews for you to write', value: mineDue.length, tone: mineDue.length ? 'warn' : 'ok', sub: `${mineDue.filter(r => r.late).length} past due` },
        { label: 'Filed', value: rows.length - due.length, sub: `of ${rows.length} open reviews` },
        { label: 'Action steps long overdue', value: (o.overdue || []).length, tone: (o.overdue || []).length ? 'bad' : 'ok', sub: `${esc(o.escalate_days)} days or more past due` }]) +
      card('Reviews', table(rows, [{ h: 'Review', html: r => `<b>${esc(r.window_name)}</b><div class="muted small">${esc(r.kind)}, due ${day(r.due_on)}</div>` },
        { h: 'Objective', html: r => planLink(r.plan, esc(r.statement)) + `<div class="muted small">${esc(r.unit_name)} · ${esc(r.owner_name || 'no owner')}</div>` },
        { h: 'Expected by now', num: true, v: r => val(r.expected, r.unit) }, { h: 'Latest measurement', num: true, html: r => r.actual == null ? '<span class="muted">none</span>' : esc(val(r.actual, r.unit)) + `<div class="muted small">${day(r.actual_on)}</div>` },
        { h: 'Status', html: r => r.status === 'Filed' ? pill('Filed', 'ok') : (r.late ? pill('Past due', 'bad') + ' ' : '') + pill(r.status, r.status === 'Draft' ? 'warn' : '') },
        { h: '', html: (r, i) => r.status === 'Filed' ? `<button data-read="${rows.indexOf(r)}">Read</button>` : r.can_write ? `<button data-write="${rows.indexOf(r)}">${r.status === 'Draft' ? 'Continue' : 'Write'}</button>` : '' }],
        { empty: wins.length ? 'No review is open yet.' : 'No review windows yet. Planning and Accountability sets them.' })) +
      card('Review windows', table(wins, [{ h: 'Window', html: w => `<b>${esc(w.name)}</b>${w.sample ? ' ' + SAMPLE : ''}` }, { h: 'Year', k: 'school_year' }, { h: 'Kind', k: 'kind' }, { h: 'Opens', v: w => day(w.opens_on) }, { h: 'Due', v: w => day(w.due_on) },
        { h: 'Filed', num: true, v: w => w.open ? `${w.filed} of ${w.objectives}` : 'not open yet' }, { h: '', html: w => o.can_manage ? `<button data-win="${w.id}">Edit</button>` : '' }], { empty: 'No review windows yet.', search: false })) +
      card('Action steps long overdue in plans you lead', table(o.overdue || [], [{ h: 'Step', html: x => planLink(x.plan, esc(x.title)) }, { h: 'Assigned to', k: 'owner_name' }, { h: 'Due', v: x => day(x.due_on) },
        { h: 'Days late', num: true, k: 'days' }, { h: 'Plan', k: 'plan_title' }], { empty: 'Nothing is long overdue.', search: false }) + '<p class="muted small">Shown to whoever leads the plan. Nothing is reassigned by the system.</p>');
    const winForm = w => formDialog(w ? 'Edit this review window' : 'Add a review window', [{ name: 'name', label: 'Name', required: true, value: w?.name, placeholder: 'Fall formative review' },
      { name: 'year', label: 'School year', required: true, value: w?.school_year || o.this_year }, { name: 'kind', label: 'Kind', type: 'select', options: ['Formative', 'Summative'], value: w?.kind || 'Formative' },
      { name: 'opens', label: 'Opens', type: 'date', required: true, value: w?.opens_on }, { name: 'due', label: 'Due', type: 'date', required: true, value: w?.due_on }], 'Save',
      f => act('pf_save_review_window', { p_id: w?.id || null, p_school_year: f.year, p_name: f.name, p_kind: f.kind, p_opens_on: f.opens, p_due_on: f.due }, 'Saved'),
      'The dates are the district\'s choice. Every objective in an approved plan for that year gets a review in the window.');
    bind('#addwin', 'click', () => winForm(null));
    bind('[data-win]', 'click', (e, b) => winForm(wins.find(w => w.id === b.dataset.win)));
    bind('[data-read]', 'click', (e, b) => { const r = rows[+b.dataset.read]; reviewCard(r, r); });
    bind('[data-write]', 'click', (e, b) => { const r = rows[+b.dataset.write];
      openDialog(`${r.window_name}`, `<p>${esc(r.statement)}</p>
        <div class="pf-nums"><span>Baseline <b>${esc(val(r.baseline, r.unit))}</b></span><span>Expected by now <b>${esc(val(r.expected, r.unit)) || '—'}</b></span>
          <span>Latest measurement on file <b>${r.actual == null ? 'none' : esc(val(r.actual, r.unit))}</b>${r.actual_on ? ' on ' + day(r.actual_on) : ''}</span><span>Target <b>${esc(val(r.target, r.unit))}</b></span></div>
        <p class="muted small">The review records the latest measurement on file as its actual value. To change it, record a new measurement first. ${r.actual == null ? '<b>No measurement is on file for this objective.</b>' : ''}</p>
        <form class="grid2" id="pfrev">
          <label>Implementation<select name="implementation"><option value="">Choose</option>${['Not started', 'Under way', 'Done', 'Stopped'].map(x => `<option ${r.implementation === x ? 'selected' : ''}>${x}</option>`).join('')}</select></label>
          <label>Next review<input type="date" name="next_review_on" value="${esc(r.next_review_on || '')}"></label>
          <label class="full">Evidence the review rests on<textarea name="evidence" rows="2">${esc(r.evidence || '')}</textarea><small>The report, benchmark or record. Needed to file.</small></label>
          <label class="full">Obstacles<textarea name="obstacles" rows="2">${esc(r.obstacles || '')}</textarea></label>
          <label class="full">Corrective actions<textarea name="corrective" rows="2">${esc(r.corrective || '')}</textarea></label>
          <label class="full">Recommended changes to the plan<textarea name="changes" rows="2">${esc(r.changes || '')}</textarea><small>A change to an approved plan is made in a new version.</small></label>
          <div class="full formactions"><button type="button" class="ghost" id="pfrevcancel">Cancel</button><button type="button" class="ghost" id="pfrevdraft">Save draft</button><button class="primary">File the review</button></div></form>`, d => {
        const send = file => act('pf_save_review', { p_objective: r.objective, p_window: r.window, p_fields: Object.fromEntries(new FormData(d.querySelector('#pfrev')).entries()), p_file: file }, file ? 'Filed. It is not edited from here on.' : 'Draft saved');
        d.querySelector('#pfrevcancel').addEventListener('click', closeDialog);
        d.querySelector('#pfrevdraft').addEventListener('click', () => send(false));
        d.querySelector('#pfrev').addEventListener('submit', e => { e.preventDefault(); if (confirm('File this review? A filed review is not edited.')) send(true); });
      }); });
  },

  async 'What the law asks'() {
    const o = await soft(rpc('pf_requirements_overview'), null);
    if (!o) { main().innerHTML = head('What the law asks', NOT_YOURS); return; }
    const group = k => (o.requirements || []).filter(r => r.applies_to === k);
    const list = k => group(k).map(r => `<div class="pf-law"><span class="muted">${esc(r.cite)}</span><span><b>${esc(r.label)}</b><small>${esc(r.asks)}</small></span>
      <span>${r.plans ? go('plans', `${r.plans_addressing} of ${r.plans} plans point here`) : '<span class="muted">No plans yet</span>'}</span></div>`).join('');
    main().innerHTML = head('What the law asks', 'What a district and a campus improvement plan must provide for, as read at the source. A plan shows which of these a person has pointed a finding, an objective or a strategy at.') +
      `<p class="muted">This is a reading aid, not a compliance finding. It never says a plan meets the law. No attorney has reviewed these readings and they are not legal advice. Pause and confirm with your board policy and counsel.</p>` +
      card('A district improvement plan: Educ. Code 11.252(a)', list('District')) + card('A campus improvement plan: Educ. Code 11.253(d)', list('Campus')) +
      card('Sources, and what was read', table(o.sources || [], [{ h: 'Source', html: s => `<a href="${esc(s.url)}" target="_blank" rel="noopener">${esc(s.citation)}</a><div class="muted small">${esc(s.title)}</div>` },
        { h: 'Standing', html: s => pill(s.kind, s.kind === 'Agency guidance' ? 'warn' : '') }, { h: 'Read on', v: s => day(s.read_on) }, { h: 'What was read', k: 'read' }, { h: 'What the system takes from it', k: 'says' }], { search: false }));
  },

  async Priorities() {
    const o = await soft(rpc('pf_priorities_overview'), null);
    if (!o) { main().innerHTML = head('Priorities', NOT_YOURS); return; }
    const rows = o.priorities || [];
    main().innerHTML = head('Priorities', 'The district\'s strategic priorities. A goal in any plan can serve one, so the money and the results under a priority add up.',
      o.can_manage ? '<button id="addpri" class="primary">Add a priority</button>' : '') +
      card('', table(rows, [{ h: 'Priority', html: r => `<b>${esc(r.name)}</b>${r.sample ? ' ' + SAMPLE : ''}<div class="muted small">${esc(r.description || '')}</div>` }, { h: 'Goals under it', num: true, html: r => go('plans', num(r.goals)) },
        { h: 'Planned funding', num: true, html: r => go('funding', esc(money(r.planned))) }, { h: 'In use', html: r => r.active ? pill('Active', 'ok') : pill('Retired') },
        { h: '', html: r => o.can_manage ? `<button data-pri="${r.id}">Edit</button>` : '' }], { empty: 'No priorities yet.', search: false }));
    const form = r => formDialog(r ? 'Edit this priority' : 'Add a priority', [{ name: 'name', label: 'Priority', required: true, full: true, value: r?.name },
      { name: 'description', label: 'What it means', type: 'textarea', full: true, value: r?.description }, { name: 'sort', label: 'Order', type: 'number', value: r?.sort ?? rows.length + 1 },
      { name: 'active', label: 'In use', type: 'select', options: [{ value: 'true', label: 'Active' }, { value: 'false', label: 'Retired' }], value: String(r?.active ?? true) }], 'Save',
      f => act('pf_save_priority', { p_id: r?.id || null, p_name: f.name, p_description: f.description || null, p_sort: Number(f.sort) || 0, p_active: f.active === 'true' }, 'Saved'));
    bind('#addpri', 'click', () => form(null));
    bind('[data-pri]', 'click', (e, b) => form(rows.find(r => r.id === b.dataset.pri)));
  },
};
export default pages;
