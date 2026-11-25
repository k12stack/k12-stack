// Human Resource Stack (the CHRO's): people and positions, work calendars and pay dates, pay rates with a plain-language
// explainer, credentials, clearances and onboarding. HR sets the rate and the calendar; payroll in the Finance and Business
// Office Stack pays it. Every write is a server function that checks who you are (supabase/migrations/0016_hr.sql).
import { main, esc, money, day, sel, rpc, act, bind, pill, status, table, kpis, head, card, tabs, records, formDialog, openDialog } from '../ui.js';

const strip = s => String(s ?? '').replace(' (demo)', '').replace(' (synthetic)', '');
const TONE = { Active: 'ok', 'No expiration': 'ok', Expiring: 'warn', Critical: 'bad', Expired: 'bad' };
const credPill = s => pill(s || '', TONE[s] || '');
const list = v => Array.isArray(v) ? v : [];
let credTab = 'Needs attention', payTab = 'Waiting for approval';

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
    main().innerHTML = head('My HR', `${esc(strip(d.person?.name || ''))}${d.position ? ` · ${esc(d.position.title)}` : ''}${d.supervisor ? ` · reports to ${esc(strip(d.supervisor))}` : ''}`) +
      kpis([{ label: 'Next payday', value: cal?.next_pay ? day(cal.next_pay) : '—' },
        { label: 'Days worked this year', value: cal ? `${cal.days_worked ?? 0} of ${cal.contract_days ?? 0}` : '—', sub: cal ? `${esc(cal.code || '')} calendar` : '' },
        { label: 'Per check', value: pay.numbers?.check_amount != null ? money(pay.numbers.check_amount, true) : '—', sub: 'before deductions' },
        { label: 'Credentials', value: list(d.credentials).length, sub: list(d.credentials).some(c => ['Expired', 'Critical'].includes(c.status)) ? 'one needs renewal' : '', tone: list(d.credentials).some(c => ['Expired', 'Critical'].includes(c.status)) ? 'bad' : '' }]) +
      (mine.length ? card('To do', table(mine, [{ h: 'Item', k: 'label' }, { h: 'Due', v: i => day(i.due) },
        { h: '', html: i => i.owner === 'employee' ? `<button class="primary sm" data-mine="${i.id}">Done</button>` : '<span class="small muted">HR</span>' }])) : '') +
      `<div class="cols">` + card('How my pay is figured', list(pay.lines).length ? `<ol class="explain">${list(pay.lines).map(l => `<li>${esc(l)}</li>`).join('')}</ol>` : '<p class="muted">No approved pay rate yet.</p>') +
      card('My paydays', next.length ? `<ul class="plain">${next.map(p => `<li>${day(p)}</li>`).join('')}</ul><p class="small muted">${pays.length} paydays on your calendar this year.</p>` : '<p class="muted">No calendar yet.</p>') + `</div>` +
      card('My credentials', table(list(d.credentials), [{ h: 'Credential', k: 'credential' }, { h: 'Number', v: c => c.number || '' }, { h: 'Expires', v: c => day(c.expires) },
        { h: '', html: c => credPill(c.status) }, { h: '', html: c => c.verified ? pill('Verified', 'ok') : pill('Not verified yet', 'warn') }], { empty: 'None on file.' })) +
      `<p class="small muted">Questions about your rate or calendar go to Human Resources; questions about deductions go to payroll in the Business Office. Cleared fingerprint check on file: ${d.clearance ? day(d.clearance) : 'not yet'}.</p>`;
    bind('[data-mine]', 'click', (e, b) => act('complete_onboarding_item', { p_id: b.dataset.mine }, 'Checked off'));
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
