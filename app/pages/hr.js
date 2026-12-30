// Human Resource Stack (the CHRO's): people and positions, work calendars and pay dates, pay rates with a plain-language
// explainer, credentials, clearances, onboarding, leave and absences, and timekeeping with a kiosk. HR sets the rate, the calendar and the leave;
// payroll in the Business and Finance Stack pays it and docks unpaid days. Every write is a server function that
// checks who you are (supabase/migrations/0016_hr.sql, 0019_hr_leave.sql).
import { main, esc, money, num, day, when as at, sel, rpc, act, bind, pill, status, table, kpis, head, card, tabs, records, formDialog, openDialog, closeDialog, toast, stackOn, problem, redraw } from '../ui.js';
import { part, partFailed } from '../parts.js';
import { loadLeaving, lastDays, leavingCards, bindLeaving, leavingForm } from '../hr-leaving.js';
import { explainWeek, flagsCell, weekApproved, clockCard, bindClock, myTimeMore, bindMyTime, addPunch, kioskPage } from '../time-screens.js';
import { todayIso, zone, districtIso } from '../today.js';
// What to say about payroll: it is told only when it is on here. Otherwise the person's own payroll office has to be.
const told = (yes, no = 'Tell your payroll office.') => stackOn('business_office') ? yes : no;

const strip = s => String(s ?? '').replace(' (demo)', '').replace(' (synthetic)', '');
const TONE = { Active: 'ok', 'No expiration': 'ok', Expiring: 'warn', Critical: 'bad', Expired: 'bad' };
const credPill = s => pill(s || '', TONE[s] || '');
const list = v => Array.isArray(v) ? v : [];
let credTab = 'Needs attention', payTab = 'Waiting for approval', leaveTab = 'Waiting for a decision', timeTab = 'Waiting for approval', erTab = 'Discipline';
const LEAVE_TONE = { Requested: 'warn', Approved: 'ok', Denied: 'bad', Withdrawn: '' };
const COUNTS = { workdays: 'Workdays', calendar_days: 'Calendar days', workweeks: 'Workweeks' };
const days = n => { const v = +n || 0; return `${Number.isInteger(v) ? v : v.toFixed(2).replace(/0$/, '')} day${v === 1 ? '' : 's'}`; };
const charged = c => Object.entries(c || {}).map(([k, v]) => `${k} ${+v}`).join(' · ');
const TIME_TONE = { Open: '', Submitted: 'warn', Approved: 'ok', Returned: 'bad' };
const hrs = n => (+n || 0).toFixed(2).replace(/\.?0+$/, '');
const clockTime = t => new Date(t).toLocaleString('en-US', { timeZone: zone.tz, weekday: 'short', month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit' });
const store = { get: k => { try { return localStorage.getItem(k); } catch { return null; } }, set: (k, v) => { try { localStorage.setItem(k, v); } catch { /* ignore */ } } };
const when = a => a.starts === a.ends ? day(a.starts) : `${day(a.starts)} to ${day(a.ends)}`;
const CERT_TONE = { 'Not allowed': 'bad', Allowed: 'ok', Check: 'warn' };
const stamp = t => t ? new Date(t).toLocaleString('en-US', { timeZone: zone.tz, month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit' }) : '';
const CONTRACTS = ['Probationary', 'Term', 'Continuing', 'Non-Chapter 21', 'At-will'];
const SUBJECTS = ['Elementary, all subjects', 'Reading and language arts', 'Mathematics', 'Science', 'Social studies', 'Other'];
const EXCEPTIONS = ['School district teaching permit (TEC 21.055)', 'Commissioner waiver (TEC 7.056)'];
// The misconduct report on an investigation: who it goes to, when it is due, whether it is filed (TEC 22A.051, 22A.052)
const reportCell = c => !c.report_track ? '' : c.reported_at ? pill(`Reported to ${c.report_to}`, 'ok')
  : `${pill(`${c.report_to} by ${stamp(c.report_due_at)}`, c.report_overdue ? 'bad' : 'warn')}`;

async function people() {
  // The employee ID is not in the staff directory (0218): the server hands it to Human Resources, Payroll and its owner.
  const [rows, ids] = await Promise.all([sel('people', 'id,full_name,title,active'), rpc('employee_ids').catch(() => [])]);
  const eid = Object.fromEntries((ids || []).map(x => [x.person, x.employee_id]));
  rows.forEach(r => { r.employee_id = eid[r.id] || null; });
  const by = Object.fromEntries(rows.map(p => [p.id, p]));
  by.$name = id => strip(by[id]?.full_name || '');
  by.$list = () => rows.slice().sort((a, b) => a.full_name.localeCompare(b.full_name));
  return by;
}
const personOpts = P => P.$list().map(p => ({ value: p.id, label: `${strip(p.full_name)}${p.employee_id ? ' · ' + p.employee_id : ''}${p.active === false ? ' (left)' : ''}` }));

// The explainer: how a pay rate was figured, in the words the employee reads
async function explain(id) {
  let r;
  try { r = await rpc('pay_explainer', { p_id: id || null }); } catch (e) { return openDialog('How this pay was figured', problem(e)); }
  const lines = list(r?.lines);
  openDialog(`How ${esc(strip(r?.person || 'this'))} pay was figured`, lines.length
    ? `<ol class="explain">${lines.map(l => `<li>${esc(l)}</li>`).join('')}</ol><p class="small muted">HR sets the rate and the calendar. Payroll in the Business Office pays it and takes out deductions.</p>`
    : '<p class="muted">No approved pay rate to explain yet.</p>');
}

// How an absence was counted and charged, and why any pay was docked
async function explainAbsence(id) {
  let r;
  try { r = await rpc('leave_explainer', { p_id: id }); } catch (e) { return openDialog('How this absence was counted', problem(e)); }
  if (r?.allowed === false) return openDialog('How this absence was counted', `<div class="notice">${esc(r.reason)}</div>`);
  const lines = list(r?.lines);
  openDialog('How this absence was counted', lines.length ? `<ol class="explain">${lines.map(l => `<li>${esc(l)}</li>`).join('')}</ol>
    <p class="small muted">HR counts the days and charges your balances. Payroll in the Business Office takes any unpaid days out of your next check.</p>` : '<p class="muted">Nothing to explain yet.</p>');
}

// How a week of hours adds up, and any overtime
// One case: what happened, every note, and what the reader may do next
const STEPS = ['Documented verbal warning', 'Written warning', 'Final written warning', 'Suspension without pay', 'Recommendation to terminate'];
const ER_TONE = s => /Closed|Acknowledged|Approved|Granted/.test(s) ? 'ok' : /Pending|Requested|Level|New|Recommended/.test(s) ? 'warn' : /Not approved|Denied|Rescinded/.test(s) ? 'bad' : '';
async function caseDialog(id, P) {
  const [c] = await sel('er_case_status', '*', q => q.eq('id', id));
  const notes = await sel('er_notes', 'kind,body,entered_at,entered_by,visible_to_employee', q => q.eq('case_id', id).order('entered_at'));
  if (!c) return;
  const facts = [['Status', c.status], ['Opened', day(c.opened_on)], c.due && ['Due', day(c.due)], c.assigned_name && ['Assigned to', strip(c.assigned_name)],
    c.step && ['Step', `${c.step}. ${c.step_name}${c.days_suspended ? ` (${c.days_suspended} days)` : ''}`], c.category && ['Category', c.category],
    c.board_action && ['Board action', 'Required (Chapter 21 contract)'], c.dock_amount && ['Docked', money(c.dock_amount, true)],
    c.allegation && ['Allegation', c.allegation], c.involves_student && ['Student involved', 'Yes (not named here)'], c.finding && ['Finding', c.finding],
    c.report_track && ['Misconduct report', `To ${c.report_to}, due ${stamp(c.report_due_at)} (${c.report_track})${c.reported_at ? `. Filed ${stamp(c.reported_at)}` : c.report_overdue ? '. Past due' : ''}`], c.level && ['Level', `${c.level}${c.untimely ? ' (filed late)' : ''}`],
    c.basis && ['Basis', c.basis], c.granted && ['Provided', c.granted], c.review_on && ['Review', day(c.review_on)], c.outcome && ['Outcome', c.outcome]].filter(Boolean);
  openDialog(`${c.case_no} · ${strip(c.full_name)}`, `<p><b>${esc(c.title)}</b></p><dl class="facts">${facts.map(([k, v]) => `<dt>${esc(k)}</dt><dd>${esc(v)}</dd>`).join('')}</dl>
    <h3>Record</h3>${notes.length ? `<ol class="explain">${notes.map(n => `<li><b>${esc(n.kind)}</b> · ${day(n.entered_at)}${P ? ` · ${esc(P.$name(n.entered_by))}` : ''}${n.visible_to_employee ? ' · <span class="small muted">employee sees this</span>' : ''}<br>${esc(n.body)}</li>`).join('')}</ol>` : '<p class="muted">No notes yet.</p>'}
    ${c.status !== 'Closed' ? '<p><button class="ghost" id="cnote">Add a note, interview or evidence</button></p>' : ''}`, d => {
    d.querySelector('#cnote')?.addEventListener('click', () => formDialog(`Add to ${c.case_no}`, [
      { name: 'k', label: 'What', type: 'select', options: ['Note', 'Interview', 'Evidence'] }, { name: 'b', label: 'What was said or found', type: 'textarea', required: true, full: true },
      ...(c.kind !== 'Investigation' ? [{ name: 'v', label: 'Show to the employee', type: 'select', options: [{ value: '', label: 'No' }, { value: '1', label: 'Yes' }] }] : [])],
      'Add', f => act('add_case_note', { p_id: id, p_kind: f.k, p_body: f.b, p_visible_to_employee: !!f.v }, 'Added'),
      c.kind === 'Investigation' ? 'Confidential. Don’t name students; say a student was involved.' : ''));
  });
}

// Request leave: for yourself (My HR) or, for HR, for anyone
function requestDialog(types, P, self, defaultOrder) {
  const bal = types.filter(t => t.balance && t.active).map(t => t.id);
  formDialog(self ? 'Request leave' : 'Record an absence', [
    ...(self ? [] : [{ name: 'p', label: 'Employee', type: 'select', options: personOpts(P), full: true }]),
    { name: 't', label: 'Leave', type: 'select', full: true, options: types.filter(t => t.active).map(t => ({ value: t.id, label: `${t.name} (${COUNTS[t.counts] || t.counts})` })) },
    { name: 's', label: 'First day', type: 'date', required: true }, { name: 'e', label: 'Last day', type: 'date', help: 'Blank for one day.' },
    { name: 'h', label: 'Part of a day', type: 'select', blank: 'Whole day(s)', options: [{ value: '0.5', label: 'Half day' }, { value: '0.25', label: 'Quarter day' }] },
    { name: 'o', label: 'Use my balances in this order', type: 'select', blank: `District default (${list(defaultOrder).join(', ') || bal.join(', ')})`,
      options: [['LSL', 'STPB'], ['STPB', 'LSL'], ['VAC', 'LSL', 'STPB'], ['VAC', 'STPB', 'LSL']].filter(o => o.every(x => bal.includes(x))).map(o => ({ value: o.join(','), label: o.join(', then ') })) },
    { name: 'v', label: 'Date of the assault (assault leave only)', type: 'date' }, { name: 'n', label: 'Note', full: true }],
    self ? 'Send to my supervisor' : 'Record for approval', f => act('request_absence', { p_person: self || f.p, p_leave_type: f.t, p_starts: f.s, p_ends: f.e || null,
      p_partial_days: f.h ? +f.h : null, p_use_order: f.o ? f.o.split(',') : null, p_note: f.n || null, p_event_date: f.v || null },
    r => r.unpaid_days > 0 ? `Sent. ${days(r.unpaid_days)} aren't covered by leave and would be docked ${money(r.dock_amount, true)}.` : `Sent: ${days(r.workdays)}, covered by leave.`),
    'Sick and personal leave count workdays on your calendar, so weekends and holidays don’t use leave. Temporary disability leave counts calendar days. Your supervisor or HR approves it; no one approves their own.');
}

const pages = {
  async Overview() {
    const [roster, creds, pos, rates, cals, onb] = await Promise.all([sel('hr_roster', '*'), sel('credential_status', '*'), sel('position_status', '*'),
      sel('pay_rates', 'id,status'), sel('calendar_summary', '*'), sel('onboarding_items', 'id,person,done_at')]);
    const missing = pos.filter(p => p.missing_credential), barred = missing.filter(p => p.cert_status === 'Not allowed');
    const n = s => creds.filter(c => c.status === s).length;
    const active = roster.filter(r => r.status !== 'Terminated');
    main().innerHTML = head('Human resources overview', 'People, positions, pay and credential compliance. HR sets calendars and pay rates; payroll in Business and Finance pays them.') +
      kpis([{ label: 'Employees', value: active.length }, { label: 'Vacant positions', value: pos.filter(p => p.status === 'Vacant').length, sub: `of ${pos.length} positions` },
        { label: 'Credentials expiring', value: n('Expiring') + n('Critical'), sub: `${n('Critical')} within 30 days`, tone: n('Critical') ? 'warn' : '' },
        { label: 'Expired', value: n('Expired'), tone: n('Expired') ? 'bad' : 'ok' },
        { label: 'Missing a required certificate', value: missing.length, sub: barred.length ? `${barred.length} not allowed (TEC 21.0032)` : 'TEC 21.003', tone: barred.length ? 'bad' : missing.length ? 'warn' : 'ok' },
        { label: 'No contract recorded', value: active.filter(r => !r.contract_type).length, sub: 'record it in People', tone: active.some(r => !r.contract_type) ? 'warn' : 'ok' },
        { label: 'Pay rates waiting', value: rates.filter(r => r.status === 'Pending').length },
        { label: 'Onboarding items open', value: onb.filter(o => !o.done_at).length }]) +
      `<div class="cols">` + card('Credentials needing attention', table(creds.filter(c => ['Expired', 'Critical', 'Expiring'].includes(c.status)).sort((a, b) => a.days_left - b.days_left).slice(0, 10),
        [{ h: 'Employee', v: c => strip(c.full_name) }, { h: 'Credential', k: 'credential' }, { h: 'Expires', v: c => day(c.expires) }, { h: '', html: c => credPill(c.status) }],
        { empty: 'Nothing expiring in the next 90 days.' })) +
      card('Work calendars', table(cals, [{ h: 'Calendar', html: c => `<b>${esc(c.code)}</b> ${esc(c.name)}` }, { h: 'Year', k: 'school_year' },
        { h: 'Days', num: true, k: 'contract_days' }, { h: 'Checks', num: true, k: 'checks' }, { h: 'Next payday', v: c => day(c.next_pay) }], { empty: 'No calendars yet.' })) + `</div>`;
  },

  async People() {
    const [roster, R] = await Promise.all([sel('hr_roster', '*', q => q.order('full_name')), records(['location'])]);
    const P = Object.fromEntries(roster.map(r => [r.person, r]));
    main().innerHTML = head('People', 'Employees, the position each holds, and what needs attention. Click a name for their record.') +
      table(roster, [{ h: 'Employee', html: r => `<a href="#" data-emp="${r.person}"><b>${esc(strip(r.full_name))}</b></a><div class="small muted">${esc(r.employee_id || '')}</div>` },
        { h: 'Position', html: r => r.position_code ? `${esc(r.position_title)}<div class="small muted">${esc(r.position_code)} · ${esc(strip(R.$name(r.campus)))}</div>` : '<span class="muted">None</span>' },
        { h: 'Supervisor', v: r => strip(P[r.supervisor]?.full_name || '') }, { h: 'Hired', v: r => day(r.hire_date) }, { h: 'Type', v: r => `${r.employment_type} · ${r.pay_type}` },
        { h: 'Contract', html: r => r.contract_type ? `${esc(r.contract_type)}${r.contract_ends ? `<div class="small muted">to ${day(r.contract_ends)}</div>` : ''}` : r.status === 'Terminated' ? '' : pill('Not recorded', 'warn') },
        { h: 'Cleared', v: r => day(r.cleared_on) }, { h: 'Credentials due', num: true, html: r => r.credentials_due ? pill(r.credentials_due, 'warn') : '0' },
        { h: '', html: r => status(r.status) }], { empty: 'No employees yet. Hire into a position from Positions.' });
    bind('[data-emp]', 'click', (e, a) => employeeDialog(a.dataset.emp, P[a.dataset.emp]));
  },

  async Positions() {
    const [pos, R, P, creds, cals, going] = await Promise.all([sel('position_status', '*', q => q.order('code')), records(['location', 'account_code']), people(),
      sel('credential_types', 'id,name'), sel('calendar_summary', 'code,school_year'), loadLeaving()]);
    const last = lastDays(going);
    main().innerHTML = head('Positions', 'Budgeted positions by campus, filled or vacant, with the account that pays each and the certificate it requires (TEC 21.003).',
      '<button class="ghost" id="hire">Hire into a position</button><button class="primary" id="add">Add position</button>') +
      kpis([{ label: 'Positions', value: pos.length }, { label: 'Filled', value: pos.filter(p => p.status === 'Filled').length },
        { label: 'Vacant', value: pos.filter(p => p.status === 'Vacant').length }, { label: 'Missing a required certificate', value: pos.filter(p => p.missing_credential).length, tone: pos.some(p => p.missing_credential) ? 'bad' : 'ok' }]) +
      table(pos, [{ h: 'Position', html: p => `<b>${esc(p.code)}</b> ${esc(p.title)}<div class="small muted">${esc(strip(R.$name(p.campus)) || p.department_id || '')}</div>` },
        { h: 'Calendar', k: 'calendar_code' }, { h: 'Account', v: p => strip(R.$name(p.account)) },
        { h: 'Requires', html: p => `${esc(p.credential || '')}${p.subject_area ? `<div class="small muted">${esc(p.subject_area)}${p.grade_band ? `, ${esc(p.grade_band)}` : ''}</div>` : ''}` },
        { h: 'Held by', html: p => p.holder ? `${esc(strip(p.holder_name))}<div class="small muted">since ${day(p.holder_since)}</div>${last[p.holder] ? pill(`Leaving ${day(last[p.holder])}`, 'warn') : ''}` : '<span class="muted">Vacant</span>' },
        { h: '', html: p => p.missing_credential ? `${pill(p.cert_status === 'Not allowed' ? 'Missing certificate: not allowed' : p.cert_status === 'Allowed' ? 'Missing certificate: allowed' : 'Missing certificate: check', CERT_TONE[p.cert_status] || 'bad')}<div class="small muted">${esc(p.cert_reason || '')}</div>` : status(p.status) },
        { h: '', html: p => `${p.credential ? `<button class="ghost sm" data-subj="${esc(p.code)}">Subject</button> ` : ''}${p.missing_credential ? `<button class="ghost sm" data-exc="${esc(p.code)}">Permit or waiver</button> ` : ''}${p.holder ? `<button class="ghost sm" data-end="${p.holder}">Leaving</button>` : ''}` }]) +
      leavingCards(going);
    bindLeaving(going);
    bind('[data-subj]', 'click', (e, b) => { const x = pos.find(q => q.code === b.dataset.subj) || {};
      formDialog(`Subject and grades: ${x.code} ${x.title}`, [
        { name: 's', label: 'Subject', type: 'select', blank: 'Not a teaching position', options: SUBJECTS, value: x.subject_area || '' },
        { name: 'g', label: 'Grades', type: 'select', blank: 'Not set', options: ['K-5', '6-8', '9-12'], value: x.grade_band || '' }],
        'Save', f => act('set_position_subject', { p_code: x.code, p_subject: f.s || null, p_grade_band: f.g || null }, 'Saved'),
        'Reading, mathematics, science and social studies are the foundation subjects. K-5 reading and mathematics teachers must hold the certificate from 2026-2027 (TEC 21.0032).'); });
    bind('[data-exc]', 'click', (e, b) => { const x = pos.find(q => q.code === b.dataset.exc) || {};
      formDialog(`Permit or waiver: ${strip(x.holder_name || '')}`, [
        { name: 'x', label: 'What covers this assignment', type: 'select', blank: 'Nothing (clear it)', options: EXCEPTIONS, value: x.cert_exception || '', full: true },
        { name: 'u', label: 'Good through', type: 'date', value: x.cert_exception_until || '' }, { name: 'n', label: 'Where it is on file (board action or approval)', full: true }],
        'Save', f => act('record_cert_exception', { p_position_code: x.code, p_exception: f.x || null, p_until: f.u || null, p_note: f.n || null }, 'Saved'),
        'It covers this person in this position and ends when they leave it. The position still shows as missing the certificate.'); });
    const calOpts = [...new Set(cals.map(c => c.code))];
    bind('#add', 'click', () => formDialog('Add a position', [
      { name: 'c', label: 'Position number', required: true }, { name: 't', label: 'Title', required: true },
      { name: 'l', label: 'Campus', type: 'select', blank: 'Central office', options: R.$list('location').map(l => ({ value: l.key, label: strip(l.name) })) },
      { name: 'cal', label: 'Work calendar', type: 'select', options: calOpts }, { name: 'a', label: 'Account that pays it', type: 'select', blank: 'None yet', options: R.$list('account_code').map(a => ({ value: a.key, label: strip(a.name) })) },
      { name: 'cr', label: 'Requires (TEC 21.003)', type: 'select', blank: 'Nothing', options: creds.map(c => ({ value: c.id, label: c.name })) },
      { name: 'g', label: 'Pay grade' }, { name: 'b', label: 'Reports to position', type: 'select', blank: 'Nobody', options: pos.map(p => ({ value: p.code, label: `${p.code} ${p.title}` })) }],
      'Save position', f => act('save_position', { p_code: f.c, p_title: f.t, p_campus_key: f.l || null, p_calendar_code: f.cal || null, p_account_key: f.a || null,
        p_credential_type: f.cr || null, p_pay_grade: f.g || null, p_reports_to_code: f.b || null }, 'Position saved')));
    bind('#hire', 'click', () => formDialog('Hire into a position', [
      { name: 'p', label: 'Person', type: 'select', options: personOpts(P), full: true },
      { name: 'c', label: 'Vacant position', type: 'select', options: pos.filter(p => p.status === 'Vacant').map(p => ({ value: p.code, label: `${p.code} ${p.title}` })) },
      { name: 's', label: 'Start date', type: 'date', required: true },
      { name: 'e', label: 'Employment', type: 'select', options: ['Full time', 'Part time', 'Substitute', 'Temporary'] },
      { name: 't', label: 'Pay type', type: 'select', options: ['Salaried', 'Hourly'] }, { name: 'x', label: 'FLSA', type: 'select', options: ['Exempt', 'Nonexempt'] }],
      'Hire', f => act('hire_employee', { p_person: f.p, p_position_code: f.c, p_starts: f.s, p_employment_type: f.e, p_pay_type: f.t, p_flsa: f.x },
        r => [r.warning || 'Hired.', told('Payroll was told.'), stackOn('technology') ? 'Technology has a ticket for their accounts.' : 'Ask Technology to set up their accounts.'].join(' ')),
      'A cleared fingerprint check (TEC 22.0831, 22.0833) and a Do Not Hire Registry check (TEC 22A.151) must be on file. Someone who worked here before is in the list, marked “left”: hire them again on their own record. Add a new person in Core › People first.'));
    bind('[data-end]', 'click', (e, b) => leavingForm(b.dataset.end, P.$name(b.dataset.end), going));
  },

  async Credentials() {
    const [creds, types, P] = await Promise.all([sel('credential_status', '*', q => q.order('expires')), sel('credential_types', '*', q => q.order('id')), people()]);
    const T = ['Needs attention', 'Not verified', 'All', 'Catalog'];
    const shown = credTab === 'Needs attention' ? creds.filter(c => ['Expired', 'Critical', 'Expiring'].includes(c.status))
      : credTab === 'Not verified' ? creds.filter(c => !c.verified) : creds;
    main().innerHTML = head('Credentials', 'Certificates, licenses and trainings. Expiring within 90 days, Critical within 30. The hourly sweep gives the employee and their supervisor a task at each stage.',
      '<button class="ghost" id="type">Add credential type</button><button class="primary" id="add">Add credential</button>') +
      tabs(T, credTab) + (credTab === 'Catalog'
        ? table(types, [{ h: 'Id', k: 'id' }, { h: 'Credential', html: t => `<b>${esc(t.name)}</b>` }, { h: 'Kind', k: 'kind' },
            { h: 'Renews', v: t => t.renew_years ? `every ${t.renew_years} years` : 'Never' }, { h: 'CPE hours', num: true, v: t => t.cpe_hours ?? '' }, { h: 'Basis', k: 'basis' },
            { h: 'SBEC certificate', html: t => t.kind !== 'Certificate' ? '' : `${t.sbec ? pill('Yes', 'ok') : '<span class="muted">No</span>'} <button class="ghost sm" data-sbec="${esc(t.id)}" data-on="${t.sbec ? '' : '1'}">${t.sbec ? 'Not SBEC' : 'It is SBEC'}</button>` }])
          + '<p class="small muted">An SBEC certificate is one issued under TEC chapter 21, subchapter B. It decides whether a misconduct report goes to SBEC or to TEA (TEC 22A.051, 22A.052).</p>'
        : table(shown, [{ h: 'Employee', html: c => `<b>${esc(strip(c.full_name))}</b><div class="small muted">${esc(c.employee_id || '')}</div>` },
            { h: 'Credential', html: c => `${esc(c.credential)}<div class="small muted">${esc(c.number || '')}</div>` }, { h: 'Expires', v: c => day(c.expires) },
            { h: 'Days left', num: true, v: c => c.days_left ?? '' }, { h: '', html: c => credPill(c.status) },
            { h: 'Verified', html: c => c.verified ? pill('Verified', 'ok') : `<button class="ghost sm" data-ver="${c.id}">Verify</button>` }],
            { empty: credTab === 'Needs attention' ? 'Nothing expiring in the next 90 days.' : 'Nothing here.' }));
    bind('.tabs button', 'click', (e, b) => { credTab = b.dataset.tab; pages.Credentials(); });
    bind('[data-ver]', 'click', (e, b) => act('verify_credential', { p_id: b.dataset.ver }, 'Verified'));
    bind('[data-sbec]', 'click', (e, b) => act('mark_sbec_certificate', { p_id: b.dataset.sbec, p_sbec: !!b.dataset.on }, 'Saved'));
    bind('#add', 'click', () => formDialog('Add a credential', [
      { name: 'p', label: 'Employee', type: 'select', options: personOpts(P), full: true },
      { name: 't', label: 'Credential', type: 'select', options: types.filter(t => t.active).map(t => ({ value: t.id, label: t.name })) },
      { name: 'n', label: 'Number' }, { name: 'i', label: 'Issued', type: 'date' }, { name: 'x', label: 'Expires', type: 'date' }, { name: 'h', label: 'CPE hours completed', type: 'number', step: '0.5' }],
      'Save', f => act('save_credential', { p_person: f.p, p_type: f.t, p_number: f.n || null, p_issued: f.i || null, p_expires: f.x || null, p_cpe_hours: f.h ? +f.h : null }, 'Saved. A Specialist verifies it next.')));
    bind('#type', 'click', () => formDialog('Add a credential type', [
      { name: 'id', label: 'Id', required: true, placeholder: 'SBEC-CLASS' }, { name: 'n', label: 'Name', required: true },
      { name: 'k', label: 'Kind', type: 'select', options: ['Certificate', 'License', 'Training', 'Endorsement'] }, { name: 'r', label: 'Renews every (years)', type: 'number' },
      { name: 'c', label: 'CPE hours to renew', type: 'number' }, { name: 'b', label: 'Law or policy that requires it', required: true, full: true }],
      'Save', f => act('save_credential_type', { p_id: f.id.toUpperCase(), p_name: f.n, p_kind: f.k, p_basis: f.b, p_renew_years: f.r ? +f.r : null, p_cpe_hours: f.c ? +f.c : null }, 'Saved')));
  },

  async Clearances() {
    const [checks, P, reg] = await Promise.all([sel('background_checks', '*', q => q.order('checked_on', { ascending: false })), people(),
      sel('registry_checks', '*', q => q.order('checked_on', { ascending: false }))]);
    main().innerHTML = head('Clearances', 'The date and result of each fingerprint check. The criminal history record itself stays in DPS’s system (TEC 22.083); only Cleared or Needs review is kept here.',
      '<button class="ghost" id="addreg">Record a registry check</button><button class="primary" id="add">Record a clearance</button>') +
      card('Fingerprint checks', table(checks, [{ h: 'Employee', v: c => P.$name(c.person) }, { h: 'Check', k: 'kind' }, { h: 'Came back', v: c => day(c.checked_on) },
        { h: '', html: c => pill(c.result, c.result === 'Cleared' ? 'ok' : 'warn') }, { h: 'Recorded by', v: c => P.$name(c.entered_by) }], { empty: 'No clearances recorded.' })) +
      card('Do Not Hire Registry checks', table(reg, [{ h: 'Person', v: c => P.$name(c.person) }, { h: 'Checked', v: c => day(c.checked_on) },
        { h: '', html: c => pill(c.result, c.result === 'Not listed' ? 'ok' : 'bad') }, { h: 'Recorded by', v: c => P.$name(c.entered_by) }], { empty: 'No registry checks recorded.' }) +
        '<p class="small muted">A person on the Texas Education Agency’s registry can’t be hired, and a listed employee must be discharged (TEC 22A.151). Only HR sees these.</p>');
    bind('#addreg', 'click', () => formDialog('Record a registry check', [
      { name: 'p', label: 'Person', type: 'select', options: personOpts(P), full: true }, { name: 'd', label: 'Date you checked', type: 'date', required: true },
      { name: 'r', label: 'Result', type: 'select', options: ['Not listed', 'Listed'] }],
      'Record', f => act('record_registry_check', { p_person: f.p, p_checked_on: f.d, p_result: f.r }, r => r.warning || 'Recorded'),
      'Look the person up in the Do Not Hire Registry on the Texas Education Agency’s site, then record what you found. A check must be on file to hire (TEC 22A.151).'));
    bind('#add', 'click', () => formDialog('Record a clearance', [
      { name: 'p', label: 'Person', type: 'select', options: personOpts(P), full: true }, { name: 'd', label: 'Date it came back', type: 'date', required: true },
      { name: 'r', label: 'Result', type: 'select', options: ['Cleared', 'Needs review'] }, { name: 'k', label: 'Check', type: 'select', options: ['Fingerprint (FAST)', 'Name-based (DPS)'] }],
      'Record', f => act('record_background_check', { p_person: f.p, p_checked_on: f.d, p_result: f.r, p_kind: f.k }, 'Recorded'),
      'A cleared check must be on file before a new hire starts (TEC 22.0831 for certified staff, 22.0833 for everyone else).'));
  },

  async Calendars() {
    const cals = await sel('calendar_summary', '*', q => q.order('code'));
    main().innerHTML = head('Work calendars', 'Which days each group works (contract days) and which days they are paid. Payroll loads the pay dates from here.',
      '<button class="primary" id="add">Add or replace a calendar</button>') +
      table(cals, [{ h: 'Calendar', html: c => `<a href="#" data-cal="${c.id}"><b>${esc(c.code)}</b></a> ${esc(c.name)}` }, { h: 'School year', k: 'school_year' },
        { h: 'First day', v: c => day(c.first_day) }, { h: 'Last day', v: c => day(c.last_day) }, { h: 'Contract days', num: true, k: 'contract_days' },
        { h: 'Checks', num: true, k: 'checks' }, { h: 'Paid', v: c => `${day(c.first_pay)} to ${day(c.last_pay)}` }, { h: 'Next payday', v: c => day(c.next_pay) }], { empty: 'No calendars yet.' });
    bind('[data-cal]', 'click', async (e, a) => {
      const [days, pays] = await Promise.all([sel('calendar_workdays', 'day', q => q.eq('calendar', a.dataset.cal).order('day')), sel('pay_dates', 'pay_date', q => q.eq('calendar', a.dataset.cal).order('pay_date'))]);
      const c = cals.find(x => x.id === a.dataset.cal) || {};
      openDialog(`${c.code} · ${c.school_year}`, `<p>${days.length} workdays, ${pays.length} pay dates.</p><h3>Pay dates</h3><p class="small">${pays.map(p => day(p.pay_date)).join(' · ')}</p>
        <h3>Workdays by month</h3>${table(Object.entries(days.reduce((m, d) => { const k = String(d.day).slice(0, 7); m[k] = (m[k] || 0) + 1; return m; }, {})),
          [{ h: 'Month', v: r => new Date(r[0] + '-15T12:00').toLocaleDateString('en-US', { month: 'long', year: 'numeric' }) }, { h: 'Workdays', num: true, v: r => r[1] }])}`);
    });
    bind('#add', 'click', () => formDialog('Add or replace a work calendar', [
      { name: 'c', label: 'Code', required: true, placeholder: '187SEP' }, { name: 'y', label: 'School year', required: true, placeholder: '2026-2027' },
      { name: 'n', label: 'Name', required: true, full: true }, { name: 'f', label: 'First day', type: 'date', required: true }, { name: 'l', label: 'Last day', type: 'date', required: true },
      { name: 'p', label: 'First payday', type: 'date' }, { name: 'q', label: 'Pay frequency', type: 'select', options: ['Semimonthly', 'Monthly', 'Biweekly'] },
      { name: 'h', label: 'Holidays and breaks (dates, comma separated)', type: 'textarea', full: true, help: 'Weekdays between the first and last day, minus these, are the contract days.' }],
      'Save calendar', f => act('save_work_calendar', { p_code: f.c, p_school_year: f.y, p_name: f.n, p_first_day: f.f, p_last_day: f.l,
        p_holidays: (f.h || '').split(/[\s,]+/).filter(Boolean), p_first_pay: f.p || null, p_pay_frequency: f.q }, r => `Saved: ${r.contract_days} workdays, ${r.checks} checks`)));
  },

  async 'Pay rates'() {
    const [rates, P, pos, cals, files] = await Promise.all([sel('pay_rates', '*', q => q.order('entered_at', { ascending: false })), people(),
      sel('position_status', 'id,code,title,calendar_code,holder'), sel('calendar_summary', 'id,code,school_year'), rpc('pay_rate_files', {}).catch(() => [])]);
    const C = Object.fromEntries(cals.map(c => [c.id, c]));
    const T = ['Waiting for approval', 'Approved', 'All'];
    const shown = payTab === 'Waiting for approval' ? rates.filter(r => r.status === 'Pending') : payTab === 'Approved' ? rates.filter(r => r.status === 'Approved') : rates;
    main().innerHTML = head('Pay rates', 'HR sets the rate; payroll in Business and Finance pays it. Someone who starts after the first day is paid the daily rate for the days left, spread over the checks left.',
      '<button class="primary" id="add">Enter a pay rate</button>') +
      tabs(T, payTab) + (payTab === 'Waiting for approval' && files?.length ? card('Files waiting for a second person', table(files, [
        { h: 'File', html: f => `<b>${esc(f.filename || 'Pay rates')}</b><div class="small muted">Sent by ${esc(f.by || '')}, ${esc(at(f.when))}</div>` },
        { h: 'Waiting', num: true, html: f => `${num(f.waiting)}<div class="small muted">${num(f.yearly)} yearly, ${num(f.hourly)} hourly</div>` },
        { h: 'This year, lowest to highest', num: true, v: f => `${money(f.lowest)} to ${money(f.highest)}` },
        { h: '', html: f => f.no ? `<span class="small muted">${esc(f.no)}</span>` : `<button class="primary sm" data-okfile="${f.file}">Approve the file</button>` }], { search: false })) : '') +
      table(shown, [{ h: 'Employee', html: r => `<b>${esc(P.$name(r.person))}</b><div class="small muted">${esc(r.basis)}</div>` },
        { h: 'Calendar', v: r => C[r.calendar]?.code || '' }, { h: 'Starts', v: r => day(r.effective) },
        { h: 'Rate', num: true, v: r => r.pay_type === 'Salaried' ? `${money(r.annual_rate)}/yr` : `${money(r.hourly_rate, true)}/hr` },
        { h: 'Days', num: true, html: r => r.days_paid < r.contract_days ? `${r.days_paid} of ${r.contract_days} ${pill('Mid-year', 'warn')}` : esc(r.contract_days) },
        { h: 'This year', num: true, v: r => money(r.contract_amount, true) }, { h: 'Per check', num: true, v: r => `${money(r.check_amount, true)} × ${r.checks}` },
        { h: 'First check', v: r => day(r.first_check) }, { h: '', html: r => status(r.status) },
        { h: '', html: r => `<button class="ghost sm" data-exp="${r.id}">Explain</button>${r.status === 'Pending' ? ` <button class="primary sm" data-ok="${r.id}">Approve</button>` : ''}` }],
        { empty: payTab === 'Waiting for approval' ? 'Nothing waiting for approval.' : 'No pay rates yet.' });
    bind('.tabs button', 'click', (e, b) => { payTab = b.dataset.tab; pages['Pay rates'](); });
    bind('[data-exp]', 'click', (e, b) => explain(b.dataset.exp));
    bind('[data-okfile]', 'click', (e, b) => {   // 200 at a time (0356)
      const f = files.find(x => x.file === b.dataset.okfile);
      formDialog('Approve this file', [], `Approve ${num(f.waiting)} pay rates`, async () => {
        const go = document.querySelector('#dlgform button.primary'); go.disabled = true;
        try {
          let done = 0, r;
          do { r = await rpc('approve_pay_rate_file', { p_file: f.file }); if (r.allowed === false) { toast(r.reason, 'bad'); break; } done += r.approved; go.textContent = `${num(done)} approved`; } while (r.left > 0 && r.approved > 0);
          if (done) toast(`${num(done)} pay rates approved.${r.own ? ' Yours waits for someone else.' : ''}`, 'ok');
        } catch (err) { toast(err.message, 'bad'); }
        closeDialog(); pages['Pay rates']();
      }, `${esc(f.filename || 'Pay rates')}, sent by ${esc(f.by || '')}. From ${money(f.lowest)} to ${money(f.highest)} this year. Payroll is told of each one. Your own rate, if it is in the file, waits for someone else.`);
    });
    bind('[data-ok]', 'click', (e, b) => act('approve_pay_rate', { p_id: b.dataset.ok }, `Approved. ${told('Payroll was told.')}`));
    const held = pos.filter(p => p.holder);
    bind('#add', 'click', () => formDialog('Enter a pay rate', [
      { name: 'p', label: 'Employee and position', type: 'select', full: true, options: held.map(p => ({ value: `${p.holder}|${p.code}|${p.calendar_code || ''}`, label: `${P.$name(p.holder)} · ${p.code} ${p.title}` })) },
      { name: 'e', label: 'Starts (first day paid at this rate)', type: 'date', required: true },
      { name: 't', label: 'Pay type', type: 'select', options: ['Salaried', 'Hourly'] }, { name: 'a', label: 'Full-year amount, or hourly rate', type: 'number', step: '0.01', required: true },
      { name: 'b', label: 'Where the rate comes from', required: true, full: true, placeholder: 'Teacher pay scale, step 5' }],
      'Enter for approval', f => { const [person, code, cal] = f.p.split('|');
        act('enter_pay_rate', { p_person: person, p_calendar_code: cal, p_effective: f.e, p_basis: f.b, p_annual: f.t === 'Salaried' ? +f.a : null,
          p_hourly: f.t === 'Hourly' ? +f.a : null, p_position_code: code }, r => r.checks ? `${money(r.check_amount, true)} × ${r.checks} checks. A Manager approves it next.` : 'Entered'); },
      'The calendar comes from the position. Someone else approves it; no one sets or approves their own pay.'));
  },

  async Leave() {
    const [abs, bals, types, P, cals] = await Promise.all([sel('absence_status', '*', q => q.order('starts', { ascending: false })), sel('leave_balances', '*', q => q.order('full_name')),
      sel('leave_types', '*', q => q.order('sort')), people(), sel('calendar_summary', 'school_year')]);
    const T = ['Waiting for a decision', 'Approved', 'All', 'Balances', 'Leave types'];
    const today = todayIso();
    const ok = abs.filter(a => a.status === 'Approved');
    const shown = leaveTab === 'Waiting for a decision' ? abs.filter(a => a.status === 'Requested') : leaveTab === 'Approved' ? ok : abs;
    const docked = ok.filter(a => +a.dock_amount > 0);
    const years = [...new Set(cals.map(c => c.school_year))].sort().reverse();
    main().innerHTML = head('Leave and absences', 'Balances, requests and what each absence costs. Sick and personal leave count workdays on the employee’s calendar; when every balance is used, the rest is unpaid at the daily rate and payroll docks it.',
      '<button class="ghost" id="grant">Grant the year’s leave</button><button class="ghost" id="adj">Carry in or adjust a balance</button><button class="primary" id="rec">Record an absence</button>') +
      kpis([{ label: 'Waiting for a decision', value: abs.filter(a => a.status === 'Requested').length, tone: abs.some(a => a.status === 'Requested') ? 'warn' : '' },
        { label: 'Out today', value: ok.filter(a => a.starts <= today && a.ends >= today).length },
        { label: 'Days used', value: +ok.reduce((n, a) => n + (+a.workdays || 0), 0).toFixed(2), sub: `${ok.length} approved absences` },
        { label: 'Docked', value: money(docked.reduce((n, a) => n + +a.dock_amount, 0), true), sub: `${docked.length} absence${docked.length === 1 ? '' : 's'} past every balance`, tone: docked.length ? 'warn' : '' },
        { label: 'On FMLA', value: ok.filter(a => a.leave_type === 'FML' && a.ends >= today).length, sub: '29 U.S.C. 2612' }]) +
      tabs(T, leaveTab) + (leaveTab === 'Balances'
        ? table(bals, [{ h: 'Employee', html: b => `<b>${esc(strip(b.full_name))}</b><div class="small muted">${esc(b.employee_id || '')}</div>` },
            { h: 'Leave', v: b => b.leave_name }, { h: 'Granted and carried in', num: true, v: b => +b.added || 0 }, { h: 'Used', num: true, v: b => +b.used || 0 },
            { h: 'Balance', num: true, html: b => +b.balance > 0 ? `<b>${+b.balance}</b>` : pill('0', 'warn') }], { empty: 'No leave granted yet. Use Grant the year’s leave.' })
        : leaveTab === 'Leave types'
        ? table(types, [{ h: 'Leave', html: t => `<b>${esc(t.name)}</b> <span class="small muted">${esc(t.id)}</span>` }, { h: 'From', k: 'source' },
            { h: 'Counts', v: t => COUNTS[t.counts] || t.counts }, { h: 'Each year', num: true, v: t => t.annual_grant ?? '' },
            { h: 'Limit', v: t => t.limit_amount ? `${+t.limit_amount} ${COUNTS[t.counts]?.toLowerCase() || ''} ${({ rolling_12_months: 'in 12 months', fiscal_year: 'a fiscal year', per_event: 'per event' })[t.limit_period] || ''}` : '' },
            { h: 'Pay', v: t => t.balance ? 'Uses a balance' : t.paid ? 'Paid' : 'Unpaid' }, { h: '', html: t => t.protects_job ? pill('Job protected', 'ok') : '' },
            { h: 'Law or policy', html: t => `${esc(t.basis)}${t.note ? `<div class="small muted">${esc(t.note)}</div>` : ''}` }])
        : table(shown, [{ h: 'Employee', html: a => `<b>${esc(strip(a.full_name))}</b><div class="small muted">${esc(a.employee_id || '')}</div>` },
            { h: 'Leave', html: a => `${esc(a.leave_name)}${a.note ? `<div class="small muted">${esc(a.note)}</div>` : ''}` }, { h: 'Dates', v: when },
            { h: 'Counts as', num: true, v: a => a.counts === 'calendar_days' ? `${a.calendar_days} calendar days` : days(a.workdays) },
            { h: 'Charged to', v: a => charged(a.charged) || (a.leave_type === 'UNPD' ? 'Unpaid' : 'Paid, no balance used') },
            { h: 'Docked', num: true, html: a => +a.dock_amount > 0 ? pill(`${days(a.unpaid_days)} · ${money(a.dock_amount, true)}`, 'bad') : '' },
            { h: '', html: a => pill(a.status, LEAVE_TONE[a.status] || '') },
            { h: 'FMLA', html: a => a.leave_type !== 'FML' ? '' : `${pill(a.fml_eligible === true ? 'Eligible' : a.fml_eligible === false ? 'Not eligible' : 'Confirm eligibility', a.fml_eligible === true ? 'ok' : a.fml_eligible === false ? 'bad' : 'warn')}
              <div class="small muted">${a.fml_designation_sent ? `Designated ${day(a.fml_designation_sent)}` : a.fml_notice_sent ? `Eligibility notice ${day(a.fml_notice_sent)}` : `Notice due ${day(a.fml_notice_due)}`}</div>
              ${a.fml_designation_sent ? '' : `<button class="ghost sm" data-fml="${a.id}">${a.fml_notice_sent ? 'Designation notice' : 'Eligibility notice'}</button>`}` },
            { h: '', html: a => `<button class="ghost sm" data-why="${a.id}">Explain</button>${a.status === 'Requested'
              ? ` <button class="ghost sm" data-no="${a.id}">Deny</button> <button class="primary sm" data-yes="${a.id}">Approve</button>`
              : a.status === 'Approved' ? ` <button class="ghost sm" data-undo="${a.id}">Cancel</button>` : ''}` }],
            { empty: leaveTab === 'Waiting for a decision' ? 'Nothing waiting for a decision.' : 'No absences yet.' }));
    bind('.tabs button', 'click', (e, b) => { leaveTab = b.dataset.tab; pages.Leave(); });
    bind('[data-why]', 'click', (e, b) => explainAbsence(b.dataset.why));
    bind('[data-fml]', 'click', (e, b) => { const a = abs.find(x => x.id === b.dataset.fml) || {}; const first = !a.fml_notice_sent;
      formDialog(first ? 'Eligibility notice' : 'Designation notice', [
        ...(first ? [{ name: 'e', label: 'Is the employee eligible?', type: 'select', full: true, value: a.fml_eligible === true ? '1' : a.fml_eligible === false ? '0' : '',
          blank: 'Choose', options: [{ value: '1', label: 'Yes' }, { value: '0', label: 'No' }] }] : []),
        { name: 'd', label: 'Day the notice was given', type: 'date', required: true, value: todayIso() }],
        'Record', f => act('record_fmla_notice', { p_absence: a.id, p_kind: first ? 'Eligibility' : 'Designation', p_on: f.d, p_eligible: first && f.e !== '' ? f.e === '1' : null }, 'Recorded'),
        first ? `${list(a.fml_basis?.lines).map(esc).join(' ')} Tell the employee in writing within five business days of the request (29 CFR 825.300(b)).`
          : 'Tell the employee in writing whether the leave counts as family and medical leave, within five business days of having enough to decide (29 CFR 825.300(d)).'); });
    bind('[data-yes]', 'click', (e, b) => act('approve_absence', { p_id: b.dataset.yes }, r => +r.dock_amount > 0
      ? `Approved. ${days(r.unpaid_days)} unpaid: ${told('payroll will dock', 'tell your payroll office to dock')} ${money(r.dock_amount, true)}.` : `Approved. ${told('Payroll was told.', '')}`));
    bind('[data-no]', 'click', (e, b) => formDialog('Deny this request', [{ name: 'n', label: 'Why (the employee sees this)', required: true, full: true }],
      'Deny', f => act('deny_absence', { p_id: b.dataset.no, p_note: f.n }, 'Denied')));
    bind('[data-undo]', 'click', (e, b) => formDialog('Cancel an approved absence', [{ name: 'n', label: 'Why', required: true, full: true }],
      'Cancel the absence', f => act('withdraw_absence', { p_id: b.dataset.undo, p_note: f.n }, `Cancelled. The days went back to the balance. ${told('Payroll was told.')}`),
      'Use this when the employee came to work after all, or the absence was entered by mistake.'));
    bind('#rec', 'click', () => requestDialog(types, P, null));
    bind('#grant', 'click', () => formDialog('Grant the year’s leave', [{ name: 'y', label: 'School year', type: 'select', options: years }],
      'Grant', f => act('grant_annual_leave', { p_school_year: f.y }, r => `Granted ${r.granted} balances${r.already_granted ? ` (${r.already_granted} were already granted)` : ''}.`),
      'Everyone with an approved pay rate on that year’s calendars gets each year’s leave. Someone who started after the first day gets it prorated by days paid, rounded to the half day. Vacation goes only to 12-month calendars.'));
    bind('#adj', 'click', () => formDialog('Carry in or adjust a balance', [
      { name: 'p', label: 'Employee', type: 'select', options: personOpts(P), full: true },
      { name: 't', label: 'Leave', type: 'select', options: types.filter(t => t.balance).map(t => ({ value: t.id, label: t.name })) },
      { name: 'k', label: 'Kind', type: 'select', options: [{ value: 'Carryover', label: 'Carried in (from another district or system)' }, { value: 'Adjustment', label: 'Correction' }] },
      { name: 'd', label: 'Days (negative to take away)', type: 'number', step: '0.25', required: true }, { name: 'n', label: 'Reason', required: true, full: true }],
      'Save', f => act('adjust_leave', { p_person: f.p, p_leave_type: f.t, p_days: +f.d, p_note: f.n, p_kind: f.k }, 'Saved'),
      'State personal leave transfers with the employee from another Texas district (TEC 22.003(a)). A Specialist carries balances in; a Manager makes corrections.'));
  },

  async Time() {
    const [sheets, punches, clocks, P, R] = await Promise.all([sel('timesheet_status', '*', q => q.order('week_start', { ascending: false })),
      sel('punch_log', '*', q => q.order('punched_at', { ascending: false }).limit(300)), sel('time_clocks', 'id,name,campus,active,last_seen'), people(), records(['location'])]);
    const T = ['Waiting for approval', 'Needs a fix', 'Approved', 'Punches', 'Time clocks'];
    const ended = t => new Date(t.week_end + 'T23:59') < new Date();
    const waiting = sheets.filter(t => t.status !== 'Approved' && ended(t) && +t.hours > 0);
    const fix = sheets.filter(t => t.problems > 0 && t.status !== 'Approved');
    const shown = timeTab === 'Waiting for approval' ? waiting.filter(t => !t.problems) : timeTab === 'Needs a fix' ? fix : sheets.filter(t => t.status === 'Approved');
    const ot = waiting.reduce((n, t) => n + +t.overtime_hours, 0);
    const onClock = new Set(); const seen = new Set();
    punches.filter(x => !x.voided_at).forEach(x => { if (seen.has(x.person)) return; seen.add(x.person); if (x.kind === 'In' && Date.now() - new Date(x.punched_at) < 16 * 3600e3) onClock.add(x.person); });
    main().innerHTML = head('Time', 'Hourly and other nonexempt staff clock in at a kiosk, from My HR or on their phone. Each workweek becomes a timesheet; the supervisor approves it and payroll pays the regular and overtime hours. Overtime is hours over 40 in the workweek (29 U.S.C. 207).',
      '<button class="ghost" id="fixp">Add a missing punch</button><button class="primary" id="kiosk">Open the kiosk</button>') +
      kpis([{ label: 'On the clock now', value: onClock.size }, { label: 'Waiting for approval', value: waiting.filter(t => !t.problems).length, tone: waiting.length ? 'warn' : '' },
        { label: 'Needs a fix', value: fix.length, sub: 'missing or extra punches', tone: fix.length ? 'bad' : 'ok' },
        { label: 'Overtime waiting', value: `${hrs(ot)} h`, sub: 'in weeks not yet approved' }, { label: 'Kiosks', value: clocks.filter(c => c.active).length }]) +
      tabs(T, timeTab) + (timeTab === 'Punches'
        ? table(punches, [{ h: 'Employee', html: x => `<b>${esc(strip(x.full_name))}</b><div class="small muted">${esc(x.employee_id || '')}</div>` },
            { h: 'When', v: x => clockTime(x.punched_at) }, { h: '', html: x => pill(x.kind === 'In' ? 'In' : 'Out', x.kind === 'In' ? 'ok' : '') },
            { h: 'How', html: x => `${esc(x.source)}${x.job ? ` · ${esc(x.job)}` : ''}<div class="small muted">${esc([x.clock, x.offline ? 'kept while offline' : '', x.place_result === 'Outside' ? 'away from the listed places' : x.place_result === 'Not shared' ? 'place not shared' : x.place].filter(Boolean).join(' · '))}</div>` },
            { h: 'Note', html: x => x.voided_at ? `<s>Removed</s> <span class="small muted">${esc(x.void_reason || '')}</span>` : esc(x.note || '') },
            { h: '', html: x => x.voided_at ? '' : `<button class="ghost sm" data-void="${x.id}">Remove</button>` }], { empty: 'No punches yet.' })
        : timeTab === 'Time clocks'
        ? table(clocks, [{ h: 'Kiosk', html: c => `<b>${esc(c.name)}</b>` }, { h: 'Campus', v: c => strip(R.$list('location').find(l => l.key === c.campus)?.name || c.campus || 'Central office') },
            { h: 'Last used', v: c => c.last_seen ? clockTime(c.last_seen) : 'Never' }, { h: '', html: c => c.active ? pill('Active', 'ok') : pill('Retired', '') },
            { h: '', html: c => c.active ? `<button class="ghost sm" data-retire="${c.id}">Retire</button>` : '' }], { empty: 'No kiosks yet.' }) +
          '<p><button class="primary" id="addclock">Register a kiosk</button></p>'
        : table(shown, [{ h: 'Employee', html: t => `<b>${esc(strip(t.full_name))}</b><div class="small muted">${esc(t.employee_id || '')}</div>` },
            { h: 'Week', v: t => `${day(t.week_start)} to ${day(t.week_end)}` }, { h: 'Hours', num: true, v: t => hrs(t.hours) },
            { h: 'Overtime', num: true, html: t => +t.overtime_hours > 0 ? pill(`${hrs(t.overtime_hours)} h`, 'warn') : '' },
            { h: 'Leave', num: true, v: t => +t.leave_days ? `${hrs(t.leave_days)} d` : '' },
            { h: 'To look at', html: flagsCell },
            { h: '', html: t => pill(t.status, TIME_TONE[t.status] || '') },
            { h: '', html: t => `<button class="ghost sm" data-why="${t.id}">Explain</button>${t.status === 'Approved' ? ` <button class="ghost sm" data-reopen="${t.id}">Reopen</button>`
              : ended(t) && !t.problems ? ` <button class="ghost sm" data-back="${t.id}">Send back</button> <button class="primary sm" data-ok="${t.id}">Approve</button>`
              : t.problems ? ` <button class="ghost sm" data-fix="${t.person}">Add punch</button>` : ''}` }],
            { empty: timeTab === 'Waiting for approval' ? 'Nothing waiting. Weeks show here after they end.' : timeTab === 'Needs a fix' ? 'No missing punches.' : 'No approved weeks yet.' }));
    bind('.tabs button', 'click', (e, b) => { timeTab = b.dataset.tab; pages.Time(); });
    bind('[data-why]', 'click', (e, b) => explainWeek(b.dataset.why));
    bind('[data-ok]', 'click', (e, b) => act('approve_timesheet', { p_id: b.dataset.ok }, weekApproved));
    bind('[data-back]', 'click', (e, b) => formDialog('Send this week back', [{ name: 'n', label: 'What needs to change', required: true, full: true }],
      'Send back', f => act('return_timesheet', { p_id: b.dataset.back, p_note: f.n }, 'Sent back to the employee')));
    bind('[data-reopen]', 'click', (e, b) => formDialog('Reopen an approved week', [{ name: 'n', label: 'Why', required: true, full: true }],
      'Reopen', f => act('reopen_timesheet', { p_id: b.dataset.reopen, p_reason: f.n }, `Reopened. ${told('Payroll was told to hold these hours.', 'Tell your payroll office to hold these hours.')}`), 'HR only. Fix the punches, then approve it again.'));
    bind('[data-void]', 'click', (e, b) => formDialog('Remove a punch', [{ name: 'n', label: 'Why', required: true, full: true }],
      'Remove', f => act('void_punch', { p_id: b.dataset.void, p_reason: f.n }, 'Removed. It stays in the log, struck through.'), 'For a duplicate or a punch on the wrong person. No one changes their own time.'));
    bind('#fixp', 'click', () => addPunch(personOpts(P)));
    bind('[data-fix]', 'click', (e, b) => addPunch(personOpts(P), b.dataset.fix));
    bind('#kiosk', 'click', () => { location.hash = '#/hr/kiosk'; });
    bind('#addclock', 'click', () => formDialog('Register a kiosk', [{ name: 'n', label: 'Where it is', required: true, full: true, placeholder: 'Riverbend front office' },
      { name: 'c', label: 'Campus', type: 'select', blank: 'Central office', options: R.$list('location').map(l => ({ value: l.key, label: strip(l.name) })) }],
      'Register', async f => { const r = await act('register_time_clock', { p_name: f.n, p_campus_key: f.c || null }, null);
        if (r?.key) openDialog('Kiosk key', `<p>Enter this key on the kiosk once. It is shown only now.</p><p class="big"><code>${esc(r.key)}</code></p>`); }));
    bind('[data-retire]', 'click', (e, b) => act('retire_time_clock', { p_id: b.dataset.retire }, 'Retired. That kiosk can\u2019t punch anymore.'));
  },

  Kiosk: () => kioskPage(),

  async Relations() {
    const [cases, P] = await Promise.all([sel('er_case_status', '*', q => q.order('opened_on', { ascending: false })), people()]);
    const T = ['Discipline', 'Investigations', 'Grievances', 'Accommodations'];
    const kind = { Discipline: 'Discipline', Investigations: 'Investigation', Grievances: 'Grievance', Accommodations: 'Accommodation' }[erTab];
    const shown = cases.filter(c => c.kind === kind);
    const open = k => cases.filter(c => c.kind === k && !c.closed_on && !['Closed', 'Rescinded'].includes(c.status));
    main().innerHTML = head('Employee relations', 'Progressive discipline, investigations, grievances and accommodations. Confidential: HR sees every case, an investigator sees what they’re assigned, and employees see their own records except investigations.',
      '<button class="ghost" id="newinv">Open an investigation</button><button class="primary" id="newdisc">Issue discipline</button>') +
      kpis([{ label: 'Waiting to be acknowledged', value: cases.filter(c => c.kind === 'Discipline' && !c.acknowledged_at && ['Issued', 'Pending board action', 'Recommended'].includes(c.status)).length },
        { label: 'Waiting on the Board', value: cases.filter(c => c.status === 'Pending board action').length, sub: 'TEC 21.104, 21.156' },
        { label: 'Open investigations', value: open('Investigation').length, sub: `${cases.filter(c => c.kind === 'Investigation' && c.overdue).length} past due`, tone: cases.some(c => c.kind === 'Investigation' && c.overdue) ? 'bad' : '' },
        { label: 'Misconduct reports due', value: cases.filter(c => c.report_track && !c.reported_at).length, sub: cases.some(c => c.report_overdue) ? `${cases.filter(c => c.report_overdue).length} past due` : 'TEC 22A.051, 22A.052', tone: cases.some(c => c.report_overdue) ? 'bad' : cases.some(c => c.report_track && !c.reported_at) ? 'warn' : '' },
        { label: 'Grievances open', value: open('Grievance').length }, { label: 'Accommodations to decide', value: cases.filter(c => c.kind === 'Accommodation' && ['Requested', 'In discussion'].includes(c.status)).length }]) +
      tabs(T, erTab) + table(shown, [{ h: 'Case', html: c => `<a href="#" data-case="${c.id}"><b>${esc(c.case_no)}</b></a><div class="small muted">${day(c.opened_on)}</div>` },
        { h: 'Employee', html: c => `${esc(strip(c.full_name))}<div class="small muted">${esc(c.employee_id || '')}</div>` },
        { h: kind === 'Discipline' ? 'Step' : kind === 'Investigation' ? 'Allegation' : kind === 'Grievance' ? 'Level' : 'Basis',
          html: c => kind === 'Discipline' ? `${c.step}. ${esc(c.step_name)}<div class="small muted">${esc(c.category)}${c.days_suspended ? ` · ${c.days_suspended} days` : ''}</div>`
            : kind === 'Investigation' ? `${esc(c.allegation || '')}${c.involves_student ? `<div class="small muted">Student involved</div>` : ''}`
            : kind === 'Grievance' ? `Level ${c.level}${c.untimely ? ` ${pill('Filed late', 'warn')}` : ''}` : esc(c.basis || '') },
        { h: 'About', html: c => `${esc(c.title)}${c.finding ? `<div class="small">${esc(c.finding)}</div>` : ''}${c.granted ? `<div class="small">${esc(c.granted)}</div>` : ''}` },
        { h: kind === 'Discipline' ? 'Acknowledged' : 'Assigned to', html: c => kind === 'Discipline' ? (c.acknowledged_at ? day(c.acknowledged_at) : pill('Not yet', 'warn')) : esc(strip(c.assigned_name || '—')) },
        { h: 'Due', html: c => c.due && !c.closed_on ? `${day(c.due)}${c.overdue ? ' ' + pill('Past due', 'bad') : ''}` : '' },
        ...(kind === 'Investigation' ? [{ h: 'Report', html: c => `${reportCell(c)}${c.report_track && !c.reported_at ? ` <button class="primary sm" data-filed="${c.id}">Record filing</button>` : ''}${c.report_track !== '48 hours' && !c.reported_at && c.status !== 'Closed' ? ` <button class="ghost sm" data-harm="${c.id}">Evidence of harm to a student</button>` : ''}` }] : []),
        { h: '', html: c => pill(c.status, ER_TONE(c.status)) },
        { h: '', html: c => kind === 'Investigation' ? (c.status === 'New' ? `<button class="primary sm" data-assign="${c.id}">Assign</button>` : c.status === 'Finding made' ? `<button class="primary sm" data-close="${c.id}">Close</button>` : ['Assigned', 'Investigating'].includes(c.status) ? `<button class="ghost sm" data-find="${c.id}">Finding</button>` : '')
          : kind === 'Grievance' ? (/^Level/.test(c.status) ? `<button class="primary sm" data-decide="${c.id}">Decide</button>` : '')
          : kind === 'Accommodation' ? (['Requested', 'In discussion'].includes(c.status) ? `<button class="primary sm" data-acc="${c.id}">Decide</button>` : '')
          : c.status === 'Pending board action' ? `<button class="primary sm" data-board="${c.id}">Board decision</button>` : !['Rescinded', 'Closed'].includes(c.status) ? `<button class="ghost sm" data-rescind="${c.id}">Rescind</button>` : '' }],
        { empty: `No ${erTab.toLowerCase()} yet.` }) +
      (kind === 'Grievance' ? '<p><button class="ghost" id="newgr">File a grievance for an employee</button></p>' : kind === 'Accommodation' ? '<p><button class="ghost" id="newacc">Record a request for an employee</button></p>' : '') +
      `<p class="small muted">${{ Discipline: 'Each step stays active for 12 months. Steps 1 and 2 can come from the supervisor; final warnings, suspensions and termination recommendations come from HR. For an employee on a probationary, term or continuing contract (recorded in People), a suspension without pay or termination goes to the Board.',
        Investigation: 'Assign an investigator who isn’t the subject, the complainant or someone who reports to the subject. Evidence of abuse, a romantic or sexual relationship, inappropriate communication or a failure to keep boundaries with a student is reported within 48 hours of the district learning of it: to SBEC for a certified educator (TEC 22A.051), to TEA for anyone else (TEC 22A.052). The clock doesn’t wait for the investigation. When an educator leaves with evidence of other misconduct, the report is due in seven business days. Have the district’s attorney confirm these deadlines.',
        Grievance: 'DGBA(LOCAL): file within 15 business days of the event; each level decided in writing within 10 business days; appeal within 10. Level One is the supervisor, Level Two the Superintendent’s designee, Level Three the Board.',
        Accommodation: 'Never record a diagnosis or medical details here. Medical documentation stays in HR’s separate confidential file (42 U.S.C. 12112(d)). The supervisor is told only what to provide.' }[kind]}</p>`;
    bind('.tabs button', 'click', (e, b) => { erTab = b.dataset.tab; pages.Relations(); });
    bind('[data-case]', 'click', (e, a) => caseDialog(a.dataset.case, P));
    bind('#newdisc', 'click', () => formDialog('Issue discipline', [
      { name: 'p', label: 'Employee', type: 'select', options: personOpts(P), full: true },
      { name: 'c', label: 'Category', type: 'select', options: ['Attendance', 'Conduct', 'Performance', 'Policy', 'Safety'] },
      { name: 's', label: 'Step', type: 'select', options: STEPS.map((n, i) => ({ value: String(i + 1), label: `${i + 1}. ${n}` })) },
      { name: 't', label: 'Title', required: true, full: true }, { name: 'd', label: 'What happened (dates, facts)', type: 'textarea', required: true, full: true },
      { name: 'x', label: 'What is expected from now on', type: 'textarea', required: true, full: true },
      { name: 'n', label: 'Days of suspension (step 4)', type: 'number', step: '1' }, { name: 'r', label: 'Reason for skipping a step', full: true }],
      'Issue', f => act('issue_discipline', { p_person: f.p, p_category: f.c, p_step: +f.s, p_title: f.t, p_description: f.d, p_expectations: f.x,
        p_days_suspended: f.n ? +f.n : null, p_skip_reason: f.r || null }, r => r.status === 'Pending board action' ? 'Issued; it waits for the Board.' : r.dock_amount ? `Issued. Payroll will dock ${money(r.dock_amount, true)}.` : 'Issued. The employee is asked to acknowledge it.'),
      'The system suggests the next step from the employee’s active record in that category; going higher needs a reason.'));
    bind('#newinv', 'click', () => formDialog('Open an investigation', [
      { name: 'p', label: 'Who it is about', type: 'select', options: personOpts(P), full: true },
      { name: 'a', label: 'Allegation', type: 'select', options: ['Harassment or discrimination', 'Educator misconduct', 'Workplace misconduct', 'Policy violation', 'Retaliation', 'Other'] },
      { name: 'c', label: 'Who reported it', type: 'select', blank: 'Anonymous or outside', options: personOpts(P) }, { name: 't', label: 'Title', required: true, full: true },
      { name: 's', label: 'What is alleged', type: 'textarea', required: true, full: true },
      { name: 'k', label: 'A student is involved', type: 'select', options: [{ value: '', label: 'No' }, { value: '1', label: 'Yes (don’t name them)' }] },
      { name: 'h', label: 'Is there evidence of abuse, a romantic or sexual relationship, inappropriate communication, or a failure to keep boundaries with a student or minor?', type: 'select', full: true,
        options: [{ value: '', label: 'No, or not known yet' }, { value: '1', label: 'Yes: start the 48-hour report' }] },
      { name: 'w', label: 'When the campus first learned of it', type: 'datetime-local', help: 'Blank means now. A principal tells the superintendent within 48 hours.' }],
      'Open', f => act('open_investigation', { p_subject: f.p, p_allegation: f.a, p_title: f.t, p_summary: f.s, p_complainant: f.c || null, p_involves_student: !!f.k,
        p_student_harm: !!f.h, p_aware_at: f.h && f.w ? districtIso(f.w) : null },
        r => r.report_due_at ? `Opened ${r.case_no}. Report to ${r.report_to} by ${stamp(r.report_due_at)}.` : `Opened ${r.case_no}. Assign an investigator next.`),
      'If you answer yes, the superintendent gets the report task now (TEC 22A.051, 22A.052). If child abuse or neglect is suspected, the report under Family Code 261.101 is also required.'));
    bind('[data-harm]', 'click', (e, b) => formDialog('Evidence of harm to a student', [
      { name: 'w', label: 'When the campus first learned of it', type: 'datetime-local', help: 'Blank means now.' }],
      'Start the 48-hour report', f => act('flag_misconduct_evidence', { p_id: b.dataset.harm, p_aware_at: f.w ? districtIso(f.w) : null },
        r => `Report to ${r.report_to} by ${stamp(r.report_due_at)}. The superintendent has the task.`),
      'Use this when there is evidence of abuse, a romantic or sexual relationship, inappropriate communication, or a failure to keep boundaries with a student or minor. The report is due 48 hours after the district learned of it and doesn’t wait for the finding (TEC 22A.051(d)(2), 22A.052(e)).'));
    bind('[data-filed]', 'click', (e, b) => formDialog('Record the filing', [
      { name: 'w', label: 'When it was filed', type: 'datetime-local', help: 'Blank means now.' }, { name: 'n', label: 'Confirmation or reference from the filing', required: true, full: true }],
      'Record', f => act('record_misconduct_report', { p_id: b.dataset.filed, p_reported_at: f.w ? districtIso(f.w) : null, p_note: f.n }, r => r.late ? 'Recorded. It was filed after the deadline.' : 'Recorded.'),
      'The superintendent files through the Texas Education Agency’s reporting portal. Record it here once it is filed.'));
    bind('[data-assign]', 'click', (e, b) => formDialog('Assign an investigator', [{ name: 'i', label: 'Investigator', type: 'select', options: personOpts(P), full: true },
      { name: 'd', label: 'Due', type: 'date' }], 'Assign', f => act('assign_investigation', { p_id: b.dataset.assign, p_investigator: f.i, p_due: f.d || null }, 'Assigned. They have a task.')));
    bind('[data-find]', 'click', (e, b) => formDialog('Record the finding', [{ name: 'f', label: 'Finding', type: 'select', options: ['Substantiated', 'Not substantiated', 'Inconclusive'] },
      { name: 's', label: 'Why', type: 'textarea', required: true, full: true }], 'Record', f => act('record_finding', { p_id: b.dataset.find, p_finding: f.f, p_summary: f.s },
      r => r.report_decision_needed ? 'Recorded. HR has a task to decide whether a misconduct report is due (TEC 22A.051).' : 'Recorded.'), 'The assigned investigator records it.'));
    bind('[data-close]', 'click', (e, b) => formDialog('Close the investigation', [{ name: 'n', label: 'What follows (discipline, training, no action)', required: true, full: true }],
      'Close', f => act('close_investigation', { p_id: b.dataset.close, p_note: f.n }, 'Closed')));
    bind('[data-decide]', 'click', (e, b) => formDialog('Decide this level', [{ name: 'o', label: 'Decision', type: 'select', options: ['Denied', 'Granted', 'Partly granted', 'Dismissed as untimely'] },
      { name: 'd', label: 'The decision in writing', type: 'textarea', required: true, full: true }], 'Decide', f => act('decide_grievance', { p_id: b.dataset.decide, p_outcome: f.o, p_decision: f.d },
      r => r.appeal_by ? `Decided. The employee may appeal by ${day(r.appeal_by)}.` : 'Decided and closed.')));
    bind('[data-acc]', 'click', (e, b) => formDialog('Decide an accommodation', [
      { name: 's', label: 'Decision', type: 'select', options: ['In discussion', 'Approved', 'Approved with an alternative', 'Not approved', 'Withdrawn'] },
      { name: 'g', label: 'What will be provided', full: true }, { name: 'n', label: 'Reasons', type: 'textarea', required: true, full: true },
      { name: 'r', label: 'Review on', type: 'date' }, { name: 'm', label: 'Medical documentation is in HR’s separate file', type: 'select', options: [{ value: '', label: 'No' }, { value: '1', label: 'Yes' }] }],
      'Save', f => act('decide_accommodation', { p_id: b.dataset.acc, p_status: f.s, p_granted: f.g || null, p_note: f.n, p_review_on: f.r || null, p_medical_on_file: !!f.m }, 'Saved'),
      'Don’t record a diagnosis or medical details. The supervisor is told only what to provide.'));
    bind('[data-board]', 'click', (e, b) => formDialog('Record the Board’s decision', [{ name: 'o', label: 'Decision', type: 'select', options: ['Board approved', 'Board declined'] },
      { name: 'n', label: 'Board action (date and item)', required: true, full: true }], 'Record', f => act('resolve_discipline', { p_id: b.dataset.board, p_outcome: f.o, p_note: f.n }, `Recorded. ${told('Payroll was told if pay changes.', 'Tell your payroll office if pay changes.')}`)));
    bind('[data-rescind]', 'click', (e, b) => formDialog('Rescind this action', [{ name: 'n', label: 'Why', required: true, full: true }],
      'Rescind', f => act('resolve_discipline', { p_id: b.dataset.rescind, p_outcome: 'Rescinded', p_note: f.n }, 'Rescinded. Any docked pay is given back.')));
    bind('#newgr', 'click', () => formDialog('File a grievance for an employee', [{ name: 'p', label: 'Employee', type: 'select', options: personOpts(P), full: true },
      { name: 'e', label: 'Date of the event', type: 'date', required: true }, { name: 't', label: 'Title', required: true, full: true },
      { name: 's', label: 'What happened', type: 'textarea', required: true, full: true }, { name: 'r', label: 'What they are asking for', required: true, full: true }],
      'File', f => act('file_grievance', { p_event_date: f.e, p_title: f.t, p_summary: f.s, p_relief: f.r, p_person: f.p }, r => r.untimely ? 'Filed, flagged as late.' : `Filed. Level One decision due ${day(r.due)}.`)));
    bind('#newacc', 'click', () => formDialog('Record an accommodation request', [{ name: 'p', label: 'Employee', type: 'select', options: personOpts(P), full: true },
      { name: 'b', label: 'Basis', type: 'select', options: ['Disability (ADA)', 'Pregnancy (PWFA)', 'Religious practice'] },
      { name: 'r', label: 'What change at work would help', type: 'textarea', required: true, full: true }],
      'Record', f => act('request_accommodation', { p_basis: f.b, p_requested: f.r, p_person: f.p }, 'Recorded'), 'No diagnosis or medical details.'));
  },

  async Onboarding() {
    const [items, P, list] = await Promise.all([sel('onboarding_items', '*', q => q.order('due')), people(), rpc('onboarding_checklist').catch(() => null)]);
    const steps = list?.steps || [], may = !!list?.can_change;
    const who = [...new Set(items.map(i => i.person))];
    main().innerHTML = head('Onboarding', 'A checklist for each new hire. Clearance and credential items close themselves when HR records them; the employee checks off their own items in My HR. Federal papers and documents to sign close themselves on <a href="#/hr/new-hires">New hires</a>.') +
      (who.length ? who.map(p => { const mine = items.filter(i => i.person === p); const done = mine.filter(i => i.done_at).length;
        return card(`${P.$name(p)} · ${done} of ${mine.length} done`, table(mine, [{ h: 'Item', k: 'label' }, { h: 'Who', v: i => i.owner === 'hr' ? 'HR' : 'Employee' },
          { h: 'Due', v: i => day(i.due) }, { h: '', html: i => i.done_at ? pill('Done', 'ok') : i.paper ? '<a href="#/hr/new-hires">New hires</a>' : i.owner === 'hr' && !['clearance', 'credential', 'registry'].includes(i.item_key)
            ? `<button class="ghost sm" data-done="${i.id}">Mark done</button>` : pill('Open', 'warn') }])); }).join('')
        : `<div class="empty">No one is onboarding right now.${steps.length ? ' Hire someone and their checklist starts here.' : ''}</div>`) +
      (list ? card('The new hire checklist', table(steps, [{ h: 'Step', html: x => `${esc(x.title)}${x.closes_itself ? '<div class="small muted">Closes by itself when HR records it</div>' : ''}` }, { h: 'Who', v: x => x.who === 'hr' ? 'HR' : 'Employee' },
        { h: 'Due', v: x => x.days === 0 ? 'The first day' : `${Math.abs(x.days)} day${Math.abs(x.days) === 1 ? '' : 's'} ${x.days < 0 ? 'before' : 'after'} the first day` },
        { h: '', html: x => may ? `<button class="ghost sm" data-step="${esc(x.key)}">Change</button> <button class="ghost sm" data-nostep="${esc(x.key)}">Take away</button>` : '' }],
        { search: false, empty: 'No steps yet, so hiring someone starts nothing. Add a step, or load the New hire checklist sheet on Import.' }) +
        '<p class="small muted">Everyone hired from now on gets these steps. People already onboarding keep the steps they have.</p>', may ? '<button id="addstep">Add a step</button>' : '') : '');
    const stepForm = x => formDialog(x ? 'Change this step' : 'Add a step', [{ name: 't', label: 'What the person reads', required: true, full: true, value: x?.title || '' },
      { name: 'w', label: 'Who does it', type: 'select', value: x?.who || 'hr', options: [{ value: 'hr', label: 'HR' }, { value: 'employee', label: 'The employee' }] },
      { name: 'd', label: 'Days after the first day', type: 'number', value: x?.days ?? 0, help: 'Less than 0 means before it.' }], 'Save',
      f => act('save_onboarding_step', { p_key: x?.key || null, p_title: f.t, p_who: f.w, p_days: Math.round(+f.d || 0) }, 'Saved'));
    bind('#addstep', 'click', () => stepForm(null));
    bind('[data-step]', 'click', (e, b) => stepForm(steps.find(x => x.key === b.dataset.step)));
    bind('[data-nostep]', 'click', (e, b) => { const x = steps.find(y => y.key === b.dataset.nostep);
      if (confirm(`Take "${x.title}" off the checklist?`)) act('save_onboarding_step', { p_key: x.key, p_title: x.title, p_who: x.who, p_days: x.days, p_remove: true }, 'Taken off the checklist'); });
    bind('[data-done]', 'click', (e, b) => act('complete_onboarding_item', { p_id: b.dataset.done }, 'Done'));
  },

  async 'My HR'() {
    let d = {};
    try { d = await rpc('my_hr') || {}; } catch (e) { main().innerHTML = head('My HR') + problem(e); return; }
    const cal = d.calendar || null, pay = d.pay || {};
    const pays = list(cal?.pay_dates), next = pays.filter(p => p >= todayIso()).slice(0, 6);
    const mine = list(d.onboarding).filter(i => !i.done);
    // Each part says so when it didn't load, and the rest of the page still shows
    const [leave, time, cases] = await Promise.all([part(rpc('my_leave'), {}), part(rpc('my_time'), {}), part(rpc('my_relations'), {})]), L = leave.v, Tm = time.v, ER = cases.v;
    const lv = list(L.balances), other = list(L.other_leave), myAbs = list(L.absences);
    const erc = list(ER.cases);
    main().innerHTML = head('My HR', `${esc(strip(d.person?.name || ''))}${d.position ? ` · ${esc(d.position.title)}` : ''}${d.supervisor ? ` · reports to ${esc(strip(d.supervisor))}` : ''}`) +
      (d.employee?.last_day && d.employee.status !== 'Terminated' ? `<div class="notice">Your last day is ${esc(day(d.employee.last_day))}. Save your pay stubs before then: your staff access ends that day.</div>` : '') +
      kpis([{ label: 'Next payday', value: cal?.next_pay ? day(cal.next_pay) : '—' },
        { label: 'Days worked this year', value: cal ? `${cal.days_worked ?? 0} of ${cal.contract_days ?? 0}` : '—', sub: cal ? `${esc(cal.code || '')} calendar` : '' },
        { label: 'Per check', value: pay.numbers?.check_amount != null ? money(pay.numbers.check_amount, true) : '—', sub: 'before deductions' },
        { label: 'Credentials', value: list(d.credentials).length, sub: list(d.credentials).some(c => ['Expired', 'Critical'].includes(c.status)) ? 'one needs renewal' : '', tone: list(d.credentials).some(c => ['Expired', 'Critical'].includes(c.status)) ? 'bad' : '' }]) +
      (mine.length ? card('To do', table(mine, [{ h: 'Item', k: 'label' }, { h: 'Due', v: i => day(i.due) },
        { h: '', html: i => i.paper ? '<a href="#/campus/my-papers">Open My papers</a>' : i.owner === 'employee' ? `<button class="primary sm" data-mine="${i.id}">Done</button>` : '<span class="small muted">HR</span>' }])) : '') +
      `<div class="cols">` + card('How my pay is figured', list(pay.lines).length ? `<ol class="explain">${list(pay.lines).map(l => `<li>${esc(l)}</li>`).join('')}</ol>` : '<p class="muted">No approved pay rate yet.</p>') +
      card('My paydays', next.length ? `<ul class="plain">${next.map(p => `<li>${day(p)}</li>`).join('')}</ul><p class="small muted">${pays.length} paydays on your calendar this year.</p>` : '<p class="muted">No calendar yet.</p>') + `</div>` + '<div id="mynumbers"></div><div id="myw2"></div>' +
      (time.e ? card('My time', problem(time.e)) : Tm.tracked ? card('My time', clockCard(Tm) + `<p><button class="ghost" id="pin">${Tm.has_pin ? 'Change my PIN' : 'Set my kiosk PIN'}</button></p>` +
        table(list(Tm.timesheets), [{ h: 'Week of', v: t => day(t.week_start) }, { h: 'Hours', num: true, v: t => hrs(t.hours) },
          { h: 'Overtime', num: true, v: t => +t.overtime_hours ? hrs(t.overtime_hours) : '' }, { h: '', html: t => pill(t.status, TIME_TONE[t.status] || '') },
          { h: '', html: t => `<button class="ghost sm" data-wk="${t.id}">Explain</button>${['Open', 'Returned'].includes(t.status) && new Date(t.week_start + 'T00:00') < new Date(Date.now() - 7 * 864e5) ? ` <button class="primary sm" data-sign="${t.week_start}">Sign</button>` : ''}` }],
          { empty: 'No timesheets yet.' })) : '') +
      myTimeMore(Tm) +
      card('My leave', leave.e ? problem(leave.e) : (lv.length ? kpis(lv.map(b => ({ label: b.name, value: +b.balance || 0, sub: `${+b.used_this_year || 0} used of ${+b.granted_this_year || 0} this year` }))) : '<p class="muted">No leave granted yet this year.</p>') +
        (other.length ? `<p class="small">${other.filter(o => o.remaining != null).map(o => `${esc(o.name)}: ${+o.remaining} ${esc(COUNTS[o.counts]?.toLowerCase() || '')} left`).join(' · ')}</p>` : '') +
        table(myAbs, [{ h: 'Leave', v: a => (other.find(o => o.id === a.leave_type) || lv.find(b => b.id === a.leave_type))?.name || a.leave_type }, { h: 'Dates', v: when },
          { h: 'Counts as', num: true, v: a => days(a.workdays) }, { h: 'Docked', num: true, html: a => +a.dock_amount > 0 ? pill(money(a.dock_amount, true), 'bad') : '' },
          { h: '', html: a => pill(a.status, LEAVE_TONE[a.status] || '') },
          { h: '', html: a => `<button class="ghost sm" data-why="${a.id}">Explain</button>${a.status === 'Requested' ? ` <button class="ghost sm" data-wd="${a.id}">Withdraw</button>` : ''}` }],
          { empty: 'No absences this year.' }) + `<p><button class="primary" id="ask">Request leave</button></p>`) +
      card('My records', cases.e ? problem(cases.e) : (erc.length ? table(erc, [{ h: 'Case', html: c => `<b>${esc(c.case_no)}</b><div class="small muted">${day(c.opened_on)}</div>` },
          { h: 'What', html: c => `${esc(c.kind === 'Discipline' ? `${c.step_name} (${c.category})` : c.kind)}<div class="small">${esc(c.title)}</div>${c.expectations ? `<div class="small muted">Expected: ${esc(c.expectations)}</div>` : ''}${c.granted ? `<div class="small muted">Provided: ${esc(c.granted)}</div>` : ''}` },
          { h: '', html: c => pill(c.status, ER_TONE(c.status)) },
          { h: '', html: c => `<button class="ghost sm" data-erv="${c.id}">Read</button>${c.kind === 'Discipline' && !c.acknowledged_at && c.status !== 'Rescinded' ? ` <button class="primary sm" data-ack="${c.id}">Acknowledge</button>` : ''}${c.kind === 'Grievance' && c.status === 'Decided' && c.due && c.due >= todayIso() ? ` <button class="primary sm" data-appeal="${c.id}">Appeal</button>` : ''}` }])
          : '<p class="muted">No discipline, grievances or accommodation requests.</p>') +
        `<p><button class="ghost" id="mygr">File a grievance</button> <button class="ghost" id="myacc">Ask for an accommodation</button></p>`) +
      card('My credentials', table(list(d.credentials), [{ h: 'Credential', k: 'credential' }, { h: 'Number', v: c => c.number || '' }, { h: 'Expires', v: c => day(c.expires) },
        { h: '', html: c => credPill(c.status) }, { h: '', html: c => c.verified ? pill('Verified', 'ok') : pill('Not verified yet', 'warn') }], { empty: 'None on file.' })) +
      `<p class="small muted">Questions about your rate or calendar go to Human Resources; questions about deductions go to payroll in the Business Office. Cleared fingerprint check on file: ${d.clearance ? day(d.clearance) : 'not yet'}.</p>`;
    import('../numbers.js').then(m => m.myNumbers(document.querySelector('#mynumbers'))).catch(() => partFailed(document.querySelector('#mynumbers'), null, () => redraw(), 'Where my pay goes'));
    import('../payroll-law.js').then(m => m.myW2(document.querySelector('#myw2'))).catch(() => {});
    bind('[data-mine]', 'click', (e, b) => act('complete_onboarding_item', { p_id: b.dataset.mine }, 'Checked off'));
    bind('[data-why]', 'click', (e, b) => explainAbsence(b.dataset.why));
    bind('[data-wd]', 'click', (e, b) => act('withdraw_absence', { p_id: b.dataset.wd }, 'Withdrawn'));
    bindClock(Tm); bindMyTime(Tm, d.person?.id);
    bind('#pin', 'click', () => formDialog('Your kiosk PIN', [{ name: 'p', label: 'PIN (4 to 8 digits)', type: 'password', required: true }],
      'Save', f => act('set_time_pin', { p_pin: f.p }, 'Saved. Use it with your employee ID at any kiosk.'), 'Don’t share it. Five wrong tries lock it for 15 minutes.'));
    bind('[data-wk]', 'click', (e, b) => explainWeek(b.dataset.wk));
    bind('[data-erv]', 'click', (e, b) => { const c = erc.find(x => x.id === b.dataset.erv) || {};
      openDialog(`${c.case_no} · ${c.kind}`, `<p><b>${esc(c.title)}</b></p>${c.summary ? `<p>${esc(c.summary)}</p>` : ''}${c.expectations ? `<p><b>Expected from now on:</b> ${esc(c.expectations)}</p>` : ''}${c.requested ? `<p><b>Asked for:</b> ${esc(c.requested)}</p>` : ''}${c.granted ? `<p><b>Provided:</b> ${esc(c.granted)}</p>` : ''}
        <ol class="explain">${list(c.notes).map(n => `<li><b>${esc(n.kind)}</b> · ${day(n.at)}<br>${esc(n.body)}</li>`).join('')}</ol>`); });
    bind('[data-ack]', 'click', (e, b) => formDialog('Acknowledge receipt', [{ name: 'r', label: 'Your written response (optional)', type: 'textarea', full: true }],
      'Acknowledge', f => act('acknowledge_discipline', { p_id: b.dataset.ack, p_response: f.r || null }, 'Acknowledged. Your response is kept with the notice.'),
      'Acknowledging means you received this notice, not that you agree with it.'));
    bind('[data-appeal]', 'click', (e, b) => formDialog('Appeal to the next level', [{ name: 'r', label: 'Why the decision should change', type: 'textarea', required: true, full: true }],
      'Appeal', f => act('appeal_grievance', { p_id: b.dataset.appeal, p_reason: f.r }, 'Appealed. The next level decides in writing.')));
    bind('#mygr', 'click', () => formDialog('File a grievance', [{ name: 'e', label: 'Date of what you\u2019re grieving', type: 'date', required: true },
      { name: 't', label: 'Title', required: true, full: true }, { name: 's', label: 'What happened', type: 'textarea', required: true, full: true },
      { name: 'r', label: 'What you are asking for', required: true, full: true }],
      'File', f => act('file_grievance', { p_event_date: f.e, p_title: f.t, p_summary: f.s, p_relief: f.r }, r => `Filed. Your supervisor decides by ${day(r.due)}.`),
      'File within 15 business days of the event (DGBA(LOCAL)). You may appeal each decision.'));
    bind('#myacc', 'click', () => formDialog('Ask for an accommodation', [{ name: 'b', label: 'Basis', type: 'select', options: ['Disability (ADA)', 'Pregnancy (PWFA)', 'Religious practice'] },
      { name: 'r', label: 'What change at work would help', type: 'textarea', required: true, full: true }],
      'Send to HR', f => act('request_accommodation', { p_basis: f.b, p_requested: f.r }, 'Sent. HR will contact you to talk it through.'),
      'Don\u2019t include a diagnosis or medical details. If HR needs medical information, they\u2019ll ask for it separately and keep it in a confidential file.'));
    bind('[data-sign]', 'click', (e, b) => act('submit_timesheet', { p_week: b.dataset.sign }, 'Signed and sent to your supervisor.'));
    bind('#ask', 'click', async () => requestDialog(await sel('leave_types', '*', q => q.order('sort')), null, d.person?.id || 'me', L.default_order));
  },
};

async function employeeDialog(id, r) {
  const [creds, checks, rates, contracts, reg] = await Promise.all([sel('credential_status', '*', q => q.eq('person', id)), sel('background_checks', '*', q => q.eq('person', id)),
    sel('pay_rates', '*', q => q.eq('person', id)), sel('employment_contracts', '*', q => q.eq('person', id).order('starts', { ascending: false })),
    sel('registry_checks', '*', q => q.eq('person', id).order('checked_on', { ascending: false }))]);
  openDialog(strip(r?.full_name || 'Employee'), `<p>${esc(r?.position_title || '')} ${r?.position_code ? `(${esc(r.position_code)})` : ''} · hired ${day(r?.hire_date)} · ${esc(r?.employment_type || '')}, ${esc(r?.flsa || '')}</p>
    <h3>Contract</h3>${table(contracts, [{ h: 'Type', k: 'contract_type' }, { h: 'From', v: c => day(c.starts) }, { h: 'To', v: c => c.ends ? day(c.ends) : '' },
      { h: 'Board action', v: c => [c.board_date && day(c.board_date), c.board_action].filter(Boolean).join(' · ') }], { empty: 'No contract recorded. Until one is, the system assumes a Chapter 21 contract when the position requires an SBEC certificate.' })}
    ${r?.status !== 'Terminated' ? `<p><button class="ghost sm" id="addcontract">Record a contract</button>${stackOn('payroll') ? ' <button class="ghost sm" id="w4">W-4</button>' : ''}</p>` : ''}
    <h3>Credentials</h3>${table(creds, [{ h: 'Credential', k: 'credential' }, { h: 'Expires', v: c => day(c.expires) }, { h: '', html: c => credPill(c.status) }], { empty: 'None on file.' })}
    <h3>Clearance</h3>${table(checks, [{ h: 'Came back', v: c => day(c.checked_on) }, { h: '', html: c => pill(c.result, c.result === 'Cleared' ? 'ok' : 'warn') }], { empty: 'None on file.' })}
    ${reg.length ? `<h3>Do Not Hire Registry</h3>${table(reg, [{ h: 'Checked', v: c => day(c.checked_on) }, { h: '', html: c => pill(c.result, c.result === 'Not listed' ? 'ok' : 'bad') }])}` : ''}
    <h3>Pay</h3>${table(rates, [{ h: 'Starts', v: x => day(x.effective) }, { h: 'This year', num: true, v: x => money(x.contract_amount, true) },
      { h: 'Per check', num: true, v: x => `${money(x.check_amount, true)} × ${x.checks}` }, { h: '', html: x => status(x.status) }, { h: '', html: x => `<button class="ghost sm" data-exp="${x.id}">Explain</button>` }],
      { empty: 'No pay rate on file, or you can’t see pay.' })}`, d => {
    d.querySelectorAll('[data-exp]').forEach(b => b.addEventListener('click', ev => { ev.preventDefault(); explain(b.dataset.exp); }));
    d.querySelector('#w4')?.addEventListener('click', async () => (await import('../payroll-law.js')).w4Dialog(id, strip(r?.full_name || 'This person')));
    d.querySelector('#addcontract')?.addEventListener('click', () => formDialog(`Contract: ${strip(r?.full_name || '')}`, [
      { name: 't', label: 'Type', type: 'select', options: CONTRACTS, full: true }, { name: 's', label: 'Starts', type: 'date', required: true }, { name: 'e', label: 'Ends', type: 'date', help: 'Required for probationary and term contracts.' },
      { name: 'bd', label: 'Board meeting', type: 'date' }, { name: 'ba', label: 'Board action (agenda item or minutes)' }, { name: 'n', label: 'Note', full: true }],
      'Save', f => act('save_contract', { p_person: id, p_type: f.t, p_starts: f.s, p_ends: f.e || null, p_board_date: f.bd || null, p_board_action: f.ba || null, p_note: f.n || null }, 'Contract recorded'),
      'Probationary, term and continuing contracts are Chapter 21 contracts: a suspension without pay or a termination goes to the Board (TEC 21.104, 21.156, 21.211). A new contract ends the one before it.'));
  });
}

// The same screen inside the Employee Stack (stacks/manifest.js mounts it there), so an employee reads their own
// pay explainer without opening the Human Resource Stack. It shows only the signed-in person's own record (my_hr).
export const myHrPage = ctx => pages['My HR'](ctx);
export default pages;
