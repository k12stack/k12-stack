// Human Resource Stack (the CHRO's): people and positions, work calendars and pay dates, pay rates with a plain-language
// explainer, credentials, clearances, onboarding, leave and absences, and timekeeping with a kiosk. HR sets the rate, the calendar and the leave;
// payroll in the Finance and Business Office Stack pays it and docks unpaid days. Every write is a server function that
// checks who you are (supabase/migrations/0016_hr.sql, 0019_hr_leave.sql).
import { main, esc, money, day, sel, rpc, act, bind, pill, status, table, kpis, head, card, tabs, records, formDialog, openDialog } from '../ui.js';

const strip = s => String(s ?? '').replace(' (demo)', '').replace(' (synthetic)', '');
const TONE = { Active: 'ok', 'No expiration': 'ok', Expiring: 'warn', Critical: 'bad', Expired: 'bad' };
const credPill = s => pill(s || '', TONE[s] || '');
const list = v => Array.isArray(v) ? v : [];
let credTab = 'Needs attention', payTab = 'Waiting for approval', leaveTab = 'Waiting for a decision', timeTab = 'Waiting for approval';
const LEAVE_TONE = { Requested: 'warn', Approved: 'ok', Denied: 'bad', Withdrawn: '' };
const COUNTS = { workdays: 'Workdays', calendar_days: 'Calendar days', workweeks: 'Workweeks' };
const days = n => { const v = +n || 0; return `${Number.isInteger(v) ? v : v.toFixed(2).replace(/0$/, '')} day${v === 1 ? '' : 's'}`; };
const charged = c => Object.entries(c || {}).map(([k, v]) => `${k} ${+v}`).join(' · ');
const TIME_TONE = { Open: '', Submitted: 'warn', Approved: 'ok', Returned: 'bad' };
const hrs = n => (+n || 0).toFixed(2).replace(/\.?0+$/, '');
const clockTime = t => new Date(t).toLocaleString('en-US', { weekday: 'short', month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit' });
const store = { get: k => { try { return localStorage.getItem(k); } catch { return null; } }, set: (k, v) => { try { localStorage.setItem(k, v); } catch { /* ignore */ } } };
const when = a => a.starts === a.ends ? day(a.starts) : `${day(a.starts)} to ${day(a.ends)}`;

async function people() {
  const rows = await sel('people', 'id,full_name,employee_id,title');
  const by = Object.fromEntries(rows.map(p => [p.id, p]));
  by.$name = id => strip(by[id]?.full_name || '');
  by.$list = () => rows.slice().sort((a, b) => a.full_name.localeCompare(b.full_name));
  return by;
}
const personOpts = P => P.$list().map(p => ({ value: p.id, label: `${strip(p.full_name)}${p.employee_id ? ' · ' + p.employee_id : ''}` }));

// The explainer: how a pay rate was figured, in the words the employee reads
async function explain(id) {
  let r;
  try { r = await rpc('pay_explainer', { p_id: id || null }); } catch (e) { return openDialog('How this pay was figured', `<div class="notice">${esc(e.message)}</div>`); }
  const lines = list(r?.lines);
  openDialog(`How ${esc(strip(r?.person || 'this'))} pay was figured`, lines.length
    ? `<ol class="explain">${lines.map(l => `<li>${esc(l)}</li>`).join('')}</ol><p class="small muted">HR sets the rate and the calendar. Payroll in the Business Office pays it and takes out deductions.</p>`
    : '<p class="muted">No approved pay rate to explain yet.</p>');
}

// How an absence was counted and charged, and why any pay was docked
async function explainAbsence(id) {
  let r;
  try { r = await rpc('leave_explainer', { p_id: id }); } catch (e) { return openDialog('How this absence was counted', `<div class="notice">${esc(e.message)}</div>`); }
  if (r?.allowed === false) return openDialog('How this absence was counted', `<div class="notice">${esc(r.reason)}</div>`);
  const lines = list(r?.lines);
  openDialog('How this absence was counted', lines.length ? `<ol class="explain">${lines.map(l => `<li>${esc(l)}</li>`).join('')}</ol>
    <p class="small muted">HR counts the days and charges your balances. Payroll in the Business Office takes any unpaid days out of your next check.</p>` : '<p class="muted">Nothing to explain yet.</p>');
}

// How a week of hours adds up, and any overtime
async function explainWeek(id) {
  let r;
  try { r = await rpc('timesheet_explainer', { p_id: id }); } catch (e) { return openDialog('How this week adds up', `<div class="notice">${esc(e.message)}</div>`); }
  if (r?.allowed === false) return openDialog('How this week adds up', `<div class="notice">${esc(r.reason)}</div>`);
  const lines = list(r?.lines);
  openDialog('How this week adds up', lines.length ? `<ol class="explain">${lines.map(l => `<li>${esc(l)}</li>`).join('')}</ol>
    <p class="small muted">Your supervisor approves the week. Payroll in the Business Office pays approved hours on the next check.</p>` : '<p class="muted">Nothing to explain yet.</p>');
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
    const n = s => creds.filter(c => c.status === s).length;
    const active = roster.filter(r => r.status !== 'Terminated');
    main().innerHTML = head('Human resources overview', 'People, positions, pay and credential compliance. HR sets calendars and pay rates; payroll in the Finance and Business Office Stack pays them.') +
      kpis([{ label: 'Employees', value: active.length }, { label: 'Vacant positions', value: pos.filter(p => p.status === 'Vacant').length, sub: `of ${pos.length} positions` },
        { label: 'Credentials expiring', value: n('Expiring') + n('Critical'), sub: `${n('Critical')} within 30 days`, tone: n('Critical') ? 'warn' : '' },
        { label: 'Expired', value: n('Expired'), tone: n('Expired') ? 'bad' : 'ok' },
        { label: 'Missing a required certificate', value: pos.filter(p => p.missing_credential).length, sub: 'TEC 21.003', tone: pos.some(p => p.missing_credential) ? 'bad' : 'ok' },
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
        { h: 'Cleared', v: r => day(r.cleared_on) }, { h: 'Credentials due', num: true, html: r => r.credentials_due ? pill(r.credentials_due, 'warn') : '0' },
        { h: '', html: r => status(r.status) }], { empty: 'No employees yet. Hire into a position from Positions.' });
    bind('[data-emp]', 'click', (e, a) => employeeDialog(a.dataset.emp, P[a.dataset.emp]));
  },

  async Positions() {
    const [pos, R, P, creds, cals] = await Promise.all([sel('position_status', '*', q => q.order('code')), records(['location', 'account_code']), people(),
      sel('credential_types', 'id,name'), sel('calendar_summary', 'code,school_year')]);
    main().innerHTML = head('Positions', 'Budgeted positions by campus, filled or vacant, with the account that pays each and the certificate it requires (TEC 21.003).',
      '<button class="ghost" id="hire">Hire into a position</button><button class="primary" id="add">Add position</button>') +
      kpis([{ label: 'Positions', value: pos.length }, { label: 'Filled', value: pos.filter(p => p.status === 'Filled').length },
        { label: 'Vacant', value: pos.filter(p => p.status === 'Vacant').length }, { label: 'Missing a required certificate', value: pos.filter(p => p.missing_credential).length, tone: pos.some(p => p.missing_credential) ? 'bad' : 'ok' }]) +
      table(pos, [{ h: 'Position', html: p => `<b>${esc(p.code)}</b> ${esc(p.title)}<div class="small muted">${esc(strip(R.$name(p.campus)) || p.department_id || '')}</div>` },
        { h: 'Calendar', k: 'calendar_code' }, { h: 'Account', v: p => strip(R.$name(p.account)) }, { h: 'Requires', v: p => p.credential || '' },
        { h: 'Held by', html: p => p.holder ? `${esc(strip(p.holder_name))}<div class="small muted">since ${day(p.holder_since)}</div>` : '<span class="muted">Vacant</span>' },
        { h: '', html: p => p.missing_credential ? pill('Missing certificate', 'bad') : status(p.status) },
        { h: '', html: p => p.holder ? `<button class="ghost sm" data-end="${p.holder}">Separation</button>` : '' }]);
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
        r => r.warning || 'Hired. Payroll and Technology were told.'),
      'A cleared fingerprint check must be on file before the start date (TEC 22.0831, 22.0833). Add the person in Core › People first.'));
    bind('[data-end]', 'click', (e, b) => formDialog(`Separation: ${P.$name(b.dataset.end)}`, [
      { name: 'd', label: 'Last day worked', type: 'date', required: true },
      { name: 'r', label: 'Reason', type: 'select', options: ['Resignation', 'Retirement', 'End of contract', 'Non-renewal', 'Termination', 'Other'] }],
      'Record separation', f => act('terminate_employee', { p_person: b.dataset.end, p_last_day: f.d, p_reason: f.r }, 'Recorded. Payroll and Technology were told.'),
      'The position becomes vacant. Payroll gets the last day for the final check; Technology removes access.'));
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
            { h: 'Renews', v: t => t.renew_years ? `every ${t.renew_years} years` : 'Never' }, { h: 'CPE hours', num: true, v: t => t.cpe_hours ?? '' }, { h: 'Basis', k: 'basis' }])
        : table(shown, [{ h: 'Employee', html: c => `<b>${esc(strip(c.full_name))}</b><div class="small muted">${esc(c.employee_id || '')}</div>` },
            { h: 'Credential', html: c => `${esc(c.credential)}<div class="small muted">${esc(c.number || '')}</div>` }, { h: 'Expires', v: c => day(c.expires) },
            { h: 'Days left', num: true, v: c => c.days_left ?? '' }, { h: '', html: c => credPill(c.status) },
            { h: 'Verified', html: c => c.verified ? pill('Verified', 'ok') : `<button class="ghost sm" data-ver="${c.id}">Verify</button>` }],
            { empty: credTab === 'Needs attention' ? 'Nothing expiring in the next 90 days.' : 'Nothing here.' }));
    bind('.tabs button', 'click', (e, b) => { credTab = b.dataset.tab; pages.Credentials(); });
    bind('[data-ver]', 'click', (e, b) => act('verify_credential', { p_id: b.dataset.ver }, 'Verified'));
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
    const [checks, P] = await Promise.all([sel('background_checks', '*', q => q.order('checked_on', { ascending: false })), people()]);
    main().innerHTML = head('Clearances', 'The date and result of each fingerprint check. The criminal history record itself stays in DPS’s system (TEC 22.083); only Cleared or Needs review is kept here.',
      '<button class="primary" id="add">Record a clearance</button>') +
      table(checks, [{ h: 'Employee', v: c => P.$name(c.person) }, { h: 'Check', k: 'kind' }, { h: 'Came back', v: c => day(c.checked_on) },
        { h: '', html: c => pill(c.result, c.result === 'Cleared' ? 'ok' : 'warn') }, { h: 'Recorded by', v: c => P.$name(c.entered_by) }], { empty: 'No clearances recorded.' });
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
    const [rates, P, pos, cals] = await Promise.all([sel('pay_rates', '*', q => q.order('entered_at', { ascending: false })), people(),
      sel('position_status', 'id,code,title,calendar_code,holder'), sel('calendar_summary', 'id,code,school_year')]);
    const C = Object.fromEntries(cals.map(c => [c.id, c]));
    const T = ['Waiting for approval', 'Approved', 'All'];
    const shown = payTab === 'Waiting for approval' ? rates.filter(r => r.status === 'Pending') : payTab === 'Approved' ? rates.filter(r => r.status === 'Approved') : rates;
    main().innerHTML = head('Pay rates', 'HR sets the rate; payroll in the Finance and Business Office Stack pays it. Someone who starts after the first day is paid the daily rate for the days left, spread over the checks left.',
      '<button class="primary" id="add">Enter a pay rate</button>') +
      tabs(T, payTab) + table(shown, [{ h: 'Employee', html: r => `<b>${esc(P.$name(r.person))}</b><div class="small muted">${esc(r.basis)}</div>` },
        { h: 'Calendar', v: r => C[r.calendar]?.code || '' }, { h: 'Starts', v: r => day(r.effective) },
        { h: 'Rate', num: true, v: r => r.pay_type === 'Salaried' ? `${money(r.annual_rate)}/yr` : `${money(r.hourly_rate, true)}/hr` },
        { h: 'Days', num: true, html: r => r.days_paid < r.contract_days ? `${r.days_paid} of ${r.contract_days} ${pill('Mid-year', 'warn')}` : esc(r.contract_days) },
        { h: 'This year', num: true, v: r => money(r.contract_amount, true) }, { h: 'Per check', num: true, v: r => `${money(r.check_amount, true)} × ${r.checks}` },
        { h: 'First check', v: r => day(r.first_check) }, { h: '', html: r => status(r.status) },
        { h: '', html: r => `<button class="ghost sm" data-exp="${r.id}">Explain</button>${r.status === 'Pending' ? ` <button class="primary sm" data-ok="${r.id}">Approve</button>` : ''}` }],
        { empty: payTab === 'Waiting for approval' ? 'Nothing waiting for approval.' : 'No pay rates yet.' });
    bind('.tabs button', 'click', (e, b) => { payTab = b.dataset.tab; pages['Pay rates'](); });
    bind('[data-exp]', 'click', (e, b) => explain(b.dataset.exp));
    bind('[data-ok]', 'click', (e, b) => act('approve_pay_rate', { p_id: b.dataset.ok }, 'Approved. Payroll was told.'));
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
    const today = new Date().toISOString().slice(0, 10);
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
            { h: '', html: a => `<button class="ghost sm" data-why="${a.id}">Explain</button>${a.status === 'Requested'
              ? ` <button class="ghost sm" data-no="${a.id}">Deny</button> <button class="primary sm" data-yes="${a.id}">Approve</button>`
              : a.status === 'Approved' ? ` <button class="ghost sm" data-undo="${a.id}">Cancel</button>` : ''}` }],
            { empty: leaveTab === 'Waiting for a decision' ? 'Nothing waiting for a decision.' : 'No absences yet.' }));
    bind('.tabs button', 'click', (e, b) => { leaveTab = b.dataset.tab; pages.Leave(); });
    bind('[data-why]', 'click', (e, b) => explainAbsence(b.dataset.why));
    bind('[data-yes]', 'click', (e, b) => act('approve_absence', { p_id: b.dataset.yes }, r => +r.dock_amount > 0
      ? `Approved. ${days(r.unpaid_days)} unpaid: payroll will dock ${money(r.dock_amount, true)}.` : 'Approved. Payroll was told.'));
    bind('[data-no]', 'click', (e, b) => formDialog('Deny this request', [{ name: 'n', label: 'Why (the employee sees this)', required: true, full: true }],
      'Deny', f => act('deny_absence', { p_id: b.dataset.no, p_note: f.n }, 'Denied')));
    bind('[data-undo]', 'click', (e, b) => formDialog('Cancel an approved absence', [{ name: 'n', label: 'Why', required: true, full: true }],
      'Cancel the absence', f => act('withdraw_absence', { p_id: b.dataset.undo, p_note: f.n }, 'Cancelled. The days went back to the balance; payroll was told.'),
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
    main().innerHTML = head('Time', 'Hourly and other nonexempt staff clock in at a kiosk or from My HR. Each workweek becomes a timesheet; the supervisor approves it and payroll pays the regular and overtime hours. Overtime is hours over 40 in the workweek (29 U.S.C. 207).',
      '<button class="ghost" id="fixp">Add a missing punch</button><button class="primary" id="kiosk">Open the kiosk</button>') +
      kpis([{ label: 'On the clock now', value: onClock.size }, { label: 'Waiting for approval', value: waiting.filter(t => !t.problems).length, tone: waiting.length ? 'warn' : '' },
        { label: 'Needs a fix', value: fix.length, sub: 'missing or extra punches', tone: fix.length ? 'bad' : 'ok' },
        { label: 'Overtime waiting', value: `${hrs(ot)} h`, sub: 'in weeks not yet approved' }, { label: 'Kiosks', value: clocks.filter(c => c.active).length }]) +
      tabs(T, timeTab) + (timeTab === 'Punches'
        ? table(punches, [{ h: 'Employee', html: x => `<b>${esc(strip(x.full_name))}</b><div class="small muted">${esc(x.employee_id || '')}</div>` },
            { h: 'When', v: x => clockTime(x.punched_at) }, { h: '', html: x => pill(x.kind === 'In' ? 'In' : 'Out', x.kind === 'In' ? 'ok' : '') },
            { h: 'How', html: x => `${esc(x.source)}${x.clock ? `<div class="small muted">${esc(x.clock)}</div>` : ''}` },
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
            { h: 'To fix', html: t => t.problems ? list(t.exceptions).map(e => `<div class="small">${esc(e)}</div>`).join('') : '' },
            { h: '', html: t => pill(t.status, TIME_TONE[t.status] || '') },
            { h: '', html: t => `<button class="ghost sm" data-why="${t.id}">Explain</button>${t.status === 'Approved' ? ` <button class="ghost sm" data-reopen="${t.id}">Reopen</button>`
              : ended(t) && !t.problems ? ` <button class="ghost sm" data-back="${t.id}">Send back</button> <button class="primary sm" data-ok="${t.id}">Approve</button>`
              : t.problems ? ` <button class="ghost sm" data-fix="${t.person}">Add punch</button>` : ''}` }],
            { empty: timeTab === 'Waiting for approval' ? 'Nothing waiting. Weeks show here after they end.' : timeTab === 'Needs a fix' ? 'No missing punches.' : 'No approved weeks yet.' }));
    bind('.tabs button', 'click', (e, b) => { timeTab = b.dataset.tab; pages.Time(); });
    bind('[data-why]', 'click', (e, b) => explainWeek(b.dataset.why));
    bind('[data-ok]', 'click', (e, b) => act('approve_timesheet', { p_id: b.dataset.ok }, r => +r.overtime_hours > 0
      ? `Approved: ${hrs(r.regular_hours)} regular and ${hrs(r.overtime_hours)} overtime hours${+r.comp_hours ? ` (${hrs(r.comp_hours)} h comp time)` : ''}. Payroll was told.` : 'Approved. Payroll was told.'));
    bind('[data-back]', 'click', (e, b) => formDialog('Send this week back', [{ name: 'n', label: 'What needs to change', required: true, full: true }],
      'Send back', f => act('return_timesheet', { p_id: b.dataset.back, p_note: f.n }, 'Sent back to the employee')));
    bind('[data-reopen]', 'click', (e, b) => formDialog('Reopen an approved week', [{ name: 'n', label: 'Why', required: true, full: true }],
      'Reopen', f => act('reopen_timesheet', { p_id: b.dataset.reopen, p_reason: f.n }, 'Reopened. Payroll was told to hold these hours.'), 'HR only. Fix the punches, then approve it again.'));
    bind('[data-void]', 'click', (e, b) => formDialog('Remove a punch', [{ name: 'n', label: 'Why', required: true, full: true }],
      'Remove', f => act('void_punch', { p_id: b.dataset.void, p_reason: f.n }, 'Removed. It stays in the log, struck through.'), 'For a duplicate or a punch on the wrong person. No one changes their own time.'));
    const addPunch = person => formDialog('Add a missing punch', [
      { name: 'p', label: 'Employee', type: 'select', options: personOpts(P), full: true, value: person },
      { name: 'k', label: 'Clock', type: 'select', options: [{ value: 'Out', label: 'Out' }, { value: 'In', label: 'In' }] },
      { name: 'd', label: 'Date', type: 'date', required: true }, { name: 't', label: 'Time', type: 'time', required: true },
      { name: 'r', label: 'Reason', required: true, full: true, placeholder: 'Forgot to clock out; supervisor confirmed 3:30 PM' }],
      'Add punch', f => act('correct_punch', { p_person: f.p, p_at: new Date(`${f.d}T${f.t}`).toISOString(), p_kind: f.k, p_reason: f.r }, 'Added. The week was recounted.'),
      'The supervisor or HR adds it, with a reason, and it is marked as a correction. No one corrects their own time.');
    bind('#fixp', 'click', () => addPunch());
    bind('[data-fix]', 'click', (e, b) => addPunch(b.dataset.fix));
    bind('#kiosk', 'click', () => { location.hash = '#/hr/kiosk'; });
    bind('#addclock', 'click', () => formDialog('Register a kiosk', [{ name: 'n', label: 'Where it is', required: true, full: true, placeholder: 'Riverbend front office' },
      { name: 'c', label: 'Campus', type: 'select', blank: 'Central office', options: R.$list('location').map(l => ({ value: l.key, label: strip(l.name) })) }],
      'Register', async f => { const r = await act('register_time_clock', { p_name: f.n, p_campus_key: f.c || null }, null);
        if (r?.key) openDialog('Kiosk key', `<p>Enter this key on the kiosk once. It is shown only now.</p><p class="big"><code>${esc(r.key)}</code></p>`); }));
    bind('[data-retire]', 'click', (e, b) => act('retire_time_clock', { p_id: b.dataset.retire }, 'Retired. That kiosk can\u2019t punch anymore.'));
  },

  async Kiosk() {
    const clocks = (await sel('time_clocks', 'id,name,campus,active')).filter(c => c.active);
    const saved = store.get('k12.kiosk.clock');
    const c = clocks.find(x => x.id === saved) || clocks[0];
    if (!c) { main().innerHTML = head('Kiosk') + '<div class="empty">Register a kiosk in Time › Time clocks first.</div>'; return; }
    const key = store.get('k12.kiosk.key.' + c.id) || '';
    const demo = /\(demo\)/.test(c.name);
    main().innerHTML = head('Kiosk', 'Put this screen on a shared device by the door. Staff enter their employee ID and PIN; the kiosk knows whether they are clocking in or out.') +
      card('', `<form class="row" id="kset"><label>Kiosk<select name="c">${clocks.map(x => `<option value="${x.id}" ${x.id === c.id ? 'selected' : ''}>${esc(x.name)}</option>`).join('')}</select></label>
        <label>Kiosk key<input name="k" type="password" value="${esc(key)}" autocomplete="off" placeholder="From HR, entered once"></label></form>
        ${demo ? '<p class="small muted">Demo: the key is DEMO-KIOSK. Try employee ID DEMO-0019 with PIN 2580, or DEMO-1115 with 1357.</p>' : ''}`) +
      `<div class="kiosk"><div class="kclock" id="know"></div>
        <form id="kpunch" class="kform"><label>Employee ID<input name="e" inputmode="text" autocomplete="off" required></label>
        <label>PIN<input name="p" type="password" inputmode="numeric" autocomplete="off" required pattern="\\d{4,8}"></label>
        <button class="primary big" type="submit">Clock in or out</button></form><div id="kmsg" class="kmsg"></div></div>`;
    const tick = () => { const el = document.getElementById('know'); if (el) el.textContent = new Date().toLocaleTimeString('en-US', { hour: 'numeric', minute: '2-digit' }); };
    tick(); const timer = setInterval(() => { if (!document.getElementById('know')) clearInterval(timer); else tick(); }, 15000);
    bind('#kset select', 'change', (e, s) => { store.set('k12.kiosk.clock', s.value); pages.Kiosk(); });
    bind('#kset input', 'change', (e, i) => store.set('k12.kiosk.key.' + c.id, i.value.trim()));
    bind('#kpunch', 'submit', async (e, f) => {
      e.preventDefault();
      const msg = document.getElementById('kmsg');
      const k = document.querySelector('#kset input').value.trim(); store.set('k12.kiosk.key.' + c.id, k);
      let r;
      try { r = await rpc('kiosk_punch', { p_clock: c.id, p_key: k, p_employee_id: f.e.value.trim(), p_pin: f.p.value }); } catch (err) { r = { allowed: false, reason: err.message }; }
      msg.className = 'kmsg ' + (r?.allowed === false ? 'bad' : 'ok');
      msg.textContent = r?.allowed === false ? r.reason : `${r?.name ? r.name + ': ' : ''}${r?.message || 'Done.'}`;
      f.reset(); f.e.focus();
      setTimeout(() => { if (msg.isConnected) { msg.textContent = ''; msg.className = 'kmsg'; } }, 8000);
    });
  },

  async Onboarding() {
    const [items, P] = await Promise.all([sel('onboarding_items', '*', q => q.order('due')), people()]);
    const who = [...new Set(items.map(i => i.person))];
    main().innerHTML = head('Onboarding', 'A checklist for each new hire. Clearance and credential items close themselves when HR records them; the employee checks off their own items in My HR.') +
      (who.length ? who.map(p => { const mine = items.filter(i => i.person === p); const done = mine.filter(i => i.done_at).length;
        return card(`${P.$name(p)} · ${done} of ${mine.length} done`, table(mine, [{ h: 'Item', k: 'label' }, { h: 'Who', v: i => i.owner === 'hr' ? 'HR' : 'Employee' },
          { h: 'Due', v: i => day(i.due) }, { h: '', html: i => i.done_at ? pill('Done', 'ok') : i.owner === 'hr' && !['clearance', 'credential'].includes(i.item_key)
            ? `<button class="ghost sm" data-done="${i.id}">Mark done</button>` : pill('Open', 'warn') }])); }).join('')
        : '<div class="empty">No one is onboarding right now.</div>');
    bind('[data-done]', 'click', (e, b) => act('complete_onboarding_item', { p_id: b.dataset.done }, 'Done'));
  },

  async 'My HR'() {
    let d = {};
    try { d = await rpc('my_hr') || {}; } catch (e) { main().innerHTML = head('My HR') + `<div class="notice">${esc(e.message)}</div>`; return; }
    const cal = d.calendar || null, pay = d.pay || {};
    const pays = list(cal?.pay_dates), next = pays.filter(p => p >= new Date().toISOString().slice(0, 10)).slice(0, 6);
    const mine = list(d.onboarding).filter(i => !i.done);
    let L = {};
    try { L = await rpc('my_leave') || {}; } catch { /* leave isn't set up */ }
    const lv = list(L.balances), other = list(L.other_leave), myAbs = list(L.absences);
    let Tm = {};
    try { Tm = await rpc('my_time') || {}; } catch { /* timekeeping isn't set up */ }
    const wkT = Tm.week || {};
    main().innerHTML = head('My HR', `${esc(strip(d.person?.name || ''))}${d.position ? ` · ${esc(d.position.title)}` : ''}${d.supervisor ? ` · reports to ${esc(strip(d.supervisor))}` : ''}`) +
      kpis([{ label: 'Next payday', value: cal?.next_pay ? day(cal.next_pay) : '—' },
        { label: 'Days worked this year', value: cal ? `${cal.days_worked ?? 0} of ${cal.contract_days ?? 0}` : '—', sub: cal ? `${esc(cal.code || '')} calendar` : '' },
        { label: 'Per check', value: pay.numbers?.check_amount != null ? money(pay.numbers.check_amount, true) : '—', sub: 'before deductions' },
        { label: 'Credentials', value: list(d.credentials).length, sub: list(d.credentials).some(c => ['Expired', 'Critical'].includes(c.status)) ? 'one needs renewal' : '', tone: list(d.credentials).some(c => ['Expired', 'Critical'].includes(c.status)) ? 'bad' : '' }]) +
      (mine.length ? card('To do', table(mine, [{ h: 'Item', k: 'label' }, { h: 'Due', v: i => day(i.due) },
        { h: '', html: i => i.owner === 'employee' ? `<button class="primary sm" data-mine="${i.id}">Done</button>` : '<span class="small muted">HR</span>' }])) : '') +
      `<div class="cols">` + card('How my pay is figured', list(pay.lines).length ? `<ol class="explain">${list(pay.lines).map(l => `<li>${esc(l)}</li>`).join('')}</ol>` : '<p class="muted">No approved pay rate yet.</p>') +
      card('My paydays', next.length ? `<ul class="plain">${next.map(p => `<li>${day(p)}</li>`).join('')}</ul><p class="small muted">${pays.length} paydays on your calendar this year.</p>` : '<p class="muted">No calendar yet.</p>') + `</div>` +
      (Tm.tracked ? card('My time', kpis([{ label: wkT.on_clock ? 'On the clock' : 'Off the clock', value: wkT.on_clock ? 'In' : 'Out', tone: wkT.on_clock ? 'ok' : '' },
          { label: 'Hours this week', value: hrs(wkT.hours), sub: +wkT.overtime_hours ? `${hrs(wkT.overtime_hours)} overtime` : 'overtime after 40' }]) +
        (list(wkT.exceptions).length ? `<div class="notice">${list(wkT.exceptions).map(esc).join('<br>')} Ask your supervisor to fix it.</div>` : '') +
        `<p>${Tm.web_punch ? `<button class="primary" id="punch">${wkT.on_clock ? 'Clock out' : 'Clock in'}</button> ` : '<span class="small muted">Clock in at a kiosk. </span>'}<button class="ghost" id="pin">${Tm.has_pin ? 'Change my PIN' : 'Set my kiosk PIN'}</button></p>` +
        table(list(Tm.timesheets), [{ h: 'Week of', v: t => day(t.week_start) }, { h: 'Hours', num: true, v: t => hrs(t.hours) },
          { h: 'Overtime', num: true, v: t => +t.overtime_hours ? hrs(t.overtime_hours) : '' }, { h: '', html: t => pill(t.status, TIME_TONE[t.status] || '') },
          { h: '', html: t => `<button class="ghost sm" data-wk="${t.id}">Explain</button>${['Open', 'Returned'].includes(t.status) && new Date(t.week_start + 'T00:00') < new Date(Date.now() - 7 * 864e5) ? ` <button class="primary sm" data-sign="${t.week_start}">Sign</button>` : ''}` }],
          { empty: 'No timesheets yet.' })) : '') +
      card('My leave', (lv.length ? kpis(lv.map(b => ({ label: b.name, value: +b.balance || 0, sub: `${+b.used_this_year || 0} used of ${+b.granted_this_year || 0} this year` }))) : '<p class="muted">No leave granted yet this year.</p>') +
        (other.length ? `<p class="small">${other.filter(o => o.remaining != null).map(o => `${esc(o.name)}: ${+o.remaining} ${esc(COUNTS[o.counts]?.toLowerCase() || '')} left`).join(' · ')}</p>` : '') +
        table(myAbs, [{ h: 'Leave', v: a => (other.find(o => o.id === a.leave_type) || lv.find(b => b.id === a.leave_type))?.name || a.leave_type }, { h: 'Dates', v: when },
          { h: 'Counts as', num: true, v: a => days(a.workdays) }, { h: 'Docked', num: true, html: a => +a.dock_amount > 0 ? pill(money(a.dock_amount, true), 'bad') : '' },
          { h: '', html: a => pill(a.status, LEAVE_TONE[a.status] || '') },
          { h: '', html: a => `<button class="ghost sm" data-why="${a.id}">Explain</button>${a.status === 'Requested' ? ` <button class="ghost sm" data-wd="${a.id}">Withdraw</button>` : ''}` }],
          { empty: 'No absences this year.' }) + `<p><button class="primary" id="ask">Request leave</button></p>`) +
      card('My credentials', table(list(d.credentials), [{ h: 'Credential', k: 'credential' }, { h: 'Number', v: c => c.number || '' }, { h: 'Expires', v: c => day(c.expires) },
        { h: '', html: c => credPill(c.status) }, { h: '', html: c => c.verified ? pill('Verified', 'ok') : pill('Not verified yet', 'warn') }], { empty: 'None on file.' })) +
      `<p class="small muted">Questions about your rate or calendar go to Human Resources; questions about deductions go to payroll in the Business Office. Cleared fingerprint check on file: ${d.clearance ? day(d.clearance) : 'not yet'}.</p>`;
    bind('[data-mine]', 'click', (e, b) => act('complete_onboarding_item', { p_id: b.dataset.mine }, 'Checked off'));
    bind('[data-why]', 'click', (e, b) => explainAbsence(b.dataset.why));
    bind('[data-wd]', 'click', (e, b) => act('withdraw_absence', { p_id: b.dataset.wd }, 'Withdrawn'));
    bind('#punch', 'click', () => act('punch', {}, r => r.message || 'Done'));
    bind('#pin', 'click', () => formDialog('Your kiosk PIN', [{ name: 'p', label: 'PIN (4 to 8 digits)', type: 'password', required: true }],
      'Save', f => act('set_time_pin', { p_pin: f.p }, 'Saved. Use it with your employee ID at any kiosk.'), 'Don’t share it. Five wrong tries lock it for 15 minutes.'));
    bind('[data-wk]', 'click', (e, b) => explainWeek(b.dataset.wk));
    bind('[data-sign]', 'click', (e, b) => act('submit_timesheet', { p_week: b.dataset.sign }, 'Signed and sent to your supervisor.'));
    bind('#ask', 'click', async () => requestDialog(await sel('leave_types', '*', q => q.order('sort')), null, d.person?.id || 'me', L.default_order));
  },
};

async function employeeDialog(id, r) {
  const [creds, checks, rates] = await Promise.all([sel('credential_status', '*', q => q.eq('person', id)), sel('background_checks', '*', q => q.eq('person', id)),
    sel('pay_rates', '*', q => q.eq('person', id))]);
  openDialog(strip(r?.full_name || 'Employee'), `<p>${esc(r?.position_title || '')} ${r?.position_code ? `(${esc(r.position_code)})` : ''} · hired ${day(r?.hire_date)} · ${esc(r?.employment_type || '')}, ${esc(r?.flsa || '')}</p>
    <h3>Credentials</h3>${table(creds, [{ h: 'Credential', k: 'credential' }, { h: 'Expires', v: c => day(c.expires) }, { h: '', html: c => credPill(c.status) }], { empty: 'None on file.' })}
    <h3>Clearance</h3>${table(checks, [{ h: 'Came back', v: c => day(c.checked_on) }, { h: '', html: c => pill(c.result, c.result === 'Cleared' ? 'ok' : 'warn') }], { empty: 'None on file.' })}
    <h3>Pay</h3>${table(rates, [{ h: 'Starts', v: x => day(x.effective) }, { h: 'This year', num: true, v: x => money(x.contract_amount, true) },
      { h: 'Per check', num: true, v: x => `${money(x.check_amount, true)} × ${x.checks}` }, { h: '', html: x => status(x.status) }, { h: '', html: x => `<button class="ghost sm" data-exp="${x.id}">Explain</button>` }],
      { empty: 'No pay rate on file, or you can’t see pay.' })}`, d => {
    d.querySelectorAll('[data-exp]').forEach(b => b.addEventListener('click', ev => { ev.preventDefault(); explain(b.dataset.exp); }));
  });
}

export default pages;
