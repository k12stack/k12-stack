// Time and pay (0320 to 0323): Jobs and shifts for Human Resources, My team for anyone who supervises people or a job,
// the kiosk, the clock-in card on My day and My HR, and a substitute's days to confirm. HR's Time page is in hr.js.
// Every write is a server function that checks who you are; this file only shows and asks.
import { zone, districtIso } from './today.js';
import { main, esc, money, day, rpc, act, bind, pill, table, kpis, head, card, tabs, sel, formDialog, openDialog, toast, stackOn, problem } from './ui.js';
import { partFailed } from './parts.js';
const told = () => stackOn('business_office') ? 'Payroll was told.' : 'Tell your payroll office.';   // payroll hears of it only when it is on here
import { code39Svg } from './code39.js';
import { keepPunch, keptCount, sendKept } from './kiosk-keep.js';
import './time-style.js';

const list = v => Array.isArray(v) ? v : [];
export const hrs = n => (+n || 0).toFixed(2).replace(/\.?0+$/, '');
const today = () => new Date().toLocaleDateString('en-CA', { timeZone: zone.tz });
const clock = t => new Date(t).toLocaleString('en-US', { timeZone: zone.tz, hour: 'numeric', minute: '2-digit' });
const span = (a, b) => a === b ? day(a) : `${day(a)} to ${day(b)}`;
const DAYS = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const JOB_TONE = { Requested: 'warn', Approved: 'ok', Confirmed: 'ok', Denied: 'bad' };
const GRANT_TONE = { 'To sign': 'warn', 'To confirm': 'warn', Confirmed: 'ok' };
const store = { get: k => { try { return localStorage.getItem(k); } catch { return null; } }, set: (k, v) => { try { localStorage.setItem(k, v); } catch { /* ignore */ } } };
let jobsTab = 'Extra duty';

export async function explainWeek(id) {
  let r;
  try { r = await rpc('timesheet_explainer', { p_id: id }); } catch (e) { return openDialog('How this week adds up', problem(e)); }
  if (r?.allowed === false) return openDialog('How this week adds up', `<div class="notice">${esc(r.reason)}</div>`);
  const lines = list(r?.lines);
  openDialog('How this week adds up', lines.length ? `<ol class="explain">${lines.map(l => `<li>${esc(l)}</li>`).join('')}</ol>
    <p class="small muted">Your supervisor approves the week. Payroll in the Business Office pays approved hours on the next check.</p>` : '<p class="muted">Nothing to explain yet.</p>');
}
export const flagsCell = t => list(t.exceptions).map(e => `<div class="small">${esc(e)}</div>`).join('') + list(t.flags).map(f => `<div class="small muted">${esc(f.text)}</div>`).join('');
export const weekApproved = r => +r.overtime_hours > 0
  ? `Approved: ${hrs(r.regular_hours)} regular and ${hrs(r.overtime_hours)} overtime hours.${+r.comp_hours ? ` ${hrs(r.comp_hours)} hours went to comp time.` : ''}${r.comp_note ? ` ${r.comp_note}` : ''} ${told()}` : `Approved. ${told()}`;

// Accounts as "INST 60, T1 40": one line people can type, checked by the server. One account needs no percent.
const readSplits = s => { const parts = String(s || '').split(',').map(x => x.trim()).filter(Boolean);
  return parts.length ? parts.map(p => { const m = p.match(/^(\S+)\s+([\d.]+)\s*%?$/); return m ? { account: m[1], percent: +m[2] } : { account: p, percent: 100 }; }) : null; };
const splitField = (accounts, value = '') => ({ name: 'acct', label: 'Accounts that pay it', full: true, value, placeholder: accounts[0] ? `${accounts[0].value}, or ${accounts[0].value} 60, ${accounts[1]?.value || 'T1'} 40` : '',
  help: `Leave blank for the person's own account. ${accounts.slice(0, 4).map(a => `${a.value} is ${a.label}`).join('; ')}${accounts.length > 4 ? '…' : ''}` });

// ------------------------------------------------------------------ extra duty: one form and one table everywhere
function askExtraDuty({ people = null, person = null, accounts = [], hr = false, campuses = [] }) {
  formDialog(hr ? 'Add extra duty or a second job' : 'Ask for extra duty', [
    ...(people ? [{ name: 'p', label: 'Who', type: 'select', full: true, options: people.map(x => ({ value: x.id, label: x.name })) }] : []),
    { name: 't', label: 'What the work is', required: true, full: true, placeholder: 'Saturday tutoring' },
    ...(hr ? [{ name: 'k', label: 'Kind', type: 'select', options: ['Extra duty', 'Second job'] }] : []),
    { name: 's', label: 'First day', type: 'date', required: true, value: today() }, { name: 'e', label: 'Last day', type: 'date', required: true, value: today() },
    { name: 'h', label: 'About how many hours', type: 'number', step: '0.25', min: 0 },
    ...(hr ? [{ name: 'r', label: 'Hourly rate, if not their own', type: 'number', step: '0.01', min: 0 },
      { name: 'f', label: 'Or one flat amount', type: 'number', step: '0.01', min: 0, help: 'Only for staff who don’t earn overtime.' },
      { name: 'c', label: 'Campus', type: 'select', blank: 'None', options: campuses },
      { name: 'sup', label: 'Who confirms the hours, if not their supervisor', type: 'select', blank: 'Their own supervisor', options: (people || []).map(x => ({ value: x.id, label: x.name })) }] : []),
    ...(accounts.length ? [splitField(accounts)] : []),
    { name: 'n', label: 'Why it is needed', full: true }],
    hr ? 'Send for approval' : 'Ask', f => act('request_extra_duty', { p_person: f.p || person, p_title: f.t, p_starts: f.s, p_ends: f.e, p_splits: readSplits(f.acct), p_hours: f.h ? +f.h : null, p_reason: f.n || null,
      p_pay_as: +f.f > 0 ? 'Flat' : 'Hourly', p_rate: +f.r > 0 ? +f.r : null, p_flat: +f.f > 0 ? +f.f : null, p_kind: f.k || 'Extra duty', p_campus_key: f.c || null, p_supervisor: f.sup || null },
    r => `Sent for approval. It should cost about ${money(r.estimate, true)}.`),
    'It is approved before the work starts, by someone other than whoever asked. Hours for staff who clock in count toward overtime with their regular job (29 CFR 778.115).');
}
const jobTable = (rows, { mine = false, empty = 'No extra duty.' } = {}) => table(rows, [
  { h: 'Work', html: j => `<b>${esc(j.title)}</b><div class="small muted">${esc([j.kind, j.campus].filter(Boolean).join(' · '))}</div>` },
  ...(mine ? [] : [{ h: 'Who', html: j => `${esc(j.name)}${j.requested_by && j.requested_by !== j.name ? `<div class="small muted">asked by ${esc(j.requested_by)}</div>` : ''}` }]),
  { h: 'Dates', v: j => span(j.starts, j.ends) },
  { h: 'Pay', html: j => `${j.pay_as === 'Flat' ? `${money(j.flat_amount, true)} in all` : `${j.planned_hours ? `about ${hrs(j.planned_hours)} h` : 'by the hour'}${j.rate ? ` at ${money(j.rate, true)}` : ''}`}<div class="small muted">${mine ? '' : `${esc(j.accounts || '')}${j.estimate ? ` · about ${money(j.estimate, true)}` : ''}`}</div>` },
  { h: '', html: j => `${pill(j.status, JOB_TONE[j.status] || '')}${j.note ? `<div class="small muted">${esc(j.note)}</div>` : ''}` },
  { h: '', html: j => `${j.can_decide ? `<button class="primary sm" data-jok="${j.id}">Approve</button> <button class="ghost sm" data-jno="${j.id}">Say no</button> ` : ''}${j.can_confirm ? `<button class="primary sm" data-jdone="${j.id}">Work is done</button> ` : ''}${j.can_cancel ? `<button class="ghost sm" data-jstop="${j.id}">${j.status === 'Requested' ? 'Withdraw' : 'End it'}</button>` : ''}` }], { empty });
function bindJobs(rows) {
  const by = Object.fromEntries(rows.map(j => [j.id, j]));
  bind('[data-jok]', 'click', (e, b) => act('decide_extra_duty', { p_id: b.dataset.jok, p_approve: true, p_note: null }, r => `Approved, about ${money(r.estimate, true)}.${r.unbudgeted ? ` No budget is entered for ${r.unbudgeted}, so room wasn’t checked.` : ''}`));
  bind('[data-jno]', 'click', (e, b) => formDialog('Say no', [{ name: 'n', label: 'Why, so they know', required: true, full: true }], 'Send',
    f => act('decide_extra_duty', { p_id: b.dataset.jno, p_approve: false, p_note: f.n }, 'Not approved. They were told why.')));
  bind('[data-jstop]', 'click', (e, b) => formDialog('Stop this work', [{ name: 'n', label: 'Why (optional)', full: true }], 'Stop it',
    f => act('cancel_extra_duty', { p_id: b.dataset.jstop, p_reason: f.n || null }, r => r.status === 'Cancelled' ? 'Cancelled.' : 'Ended today. Hours already clocked stay and are paid.')));
  bind('[data-jdone]', 'click', (e, b) => { const j = by[b.dataset.jdone]; formDialog('The work is done', [{ name: 'd', label: 'Day it was finished', type: 'date', required: true, value: j.ends < today() ? j.ends : today() },
    ...(j.pay_as === 'Hourly' ? [{ name: 'h', label: 'Hours worked', type: 'number', step: '0.25', min: 0, required: true, value: j.planned_hours }] : [])], 'Confirm and pay',
    f => act('confirm_extra_duty', { p_id: j.id, p_worked_on: f.d, p_hours: f.h ? +f.h : null }, r => `Confirmed. ${money(r.amount, true)} goes on the next check.`), `${esc(j.name)}: ${esc(j.title)}. Confirm it only if the work was done.`); });
}

// ------------------------------------------------------------------ grant time records
const lineText = g => list(g.lines).map(l => `<div class="small">${esc(l.grant || l.name)}: <b>${hrs(l.percent)}%</b>${+l.percent !== +l.planned_percent ? ` <span class="muted">charged ${hrs(l.planned_percent)}%</span>` : ''}</div>`).join('');
const grantTable = (rows, actions, empty) => table(rows, [{ h: 'Who', html: g => `<b>${esc(g.name)}</b>` }, { h: 'Period', v: g => span(g.period_start, g.period_end) }, { h: 'How the time was spent', html: lineText },
  { h: '', html: g => `${pill(g.status, GRANT_TONE[g.status] || '')}${g.differs && g.status === 'Confirmed' ? `<div class="small muted">${g.settled_at ? `Charge corrected: ${esc(g.settled_note)}` : 'The charge needs correcting'}</div>` : ''}${g.note ? `<div class="small muted">${esc(g.note)}</div>` : ''}` }, { h: '', html: actions }], { empty });
function bindGrants(rows) {
  const by = Object.fromEntries(rows.map(g => [g.id, g]));
  bind('[data-gsign]', 'click', (e, b) => { const g = by[b.dataset.gsign], L = list(g.lines);
    formDialog(`Your time, ${span(g.period_start, g.period_end)}`, L.map((l, i) => ({ name: `a${i}`, label: `${l.grant || l.name}: percent of your time`, type: 'number', step: '0.01', min: 0, required: true, value: hrs(l.percent) })), 'Sign',
      f => act('sign_grant_time', { p_id: g.id, p_percents: Object.fromEntries(L.map((l, i) => [l.account, String(f[`a${i}`])])) }, 'Signed. Your supervisor confirms it next.'),
      `${g.basis === 'Approved hours' ? 'This comes from your approved hours.' : 'This starts from how your pay was planned.'} Change the percents to the work you did. They add up to 100. By signing you say: “This is a true record of how I spent my work time in this period.”`); });
  bind('[data-gok]', 'click', (e, b) => act('confirm_grant_time', { p_id: b.dataset.gok, p_ok: true }, r => r.differs ? 'Confirmed. HR corrects the charge to match.' : 'Confirmed.'));
  bind('[data-gback]', 'click', (e, b) => formDialog('Send it back', [{ name: 'n', label: 'What doesn’t match', required: true, full: true }], 'Send back', f => act('confirm_grant_time', { p_id: b.dataset.gback, p_ok: false, p_note: f.n }, 'Sent back to them.')));
}

// ------------------------------------------------------------------ the clock-in card (My day and My HR)
const place = () => new Promise(ok => { if (!navigator.geolocation) return ok({}); navigator.geolocation.getCurrentPosition(p => ok({ p_lat: p.coords.latitude, p_lng: p.coords.longitude, p_accuracy: p.coords.accuracy }), () => ok({}), { enableHighAccuracy: true, timeout: 8000, maximumAge: 60000 }); });
export function clockCard(Tm) {
  const wk = Tm.week || {}, jobs = list(Tm.jobs), cur = Tm.current;
  const options = [{ id: '', title: 'My regular work' }, ...jobs].filter(j => !(wk.on_clock && (cur?.job || '') === j.id));
  return kpis([{ label: wk.on_clock ? 'On the clock' : 'Off the clock', value: wk.on_clock ? 'In' : 'Out', sub: wk.on_clock && jobs.length ? esc(cur?.title || '') : '', tone: wk.on_clock ? 'ok' : '' },
      { label: 'Hours this week', value: hrs(wk.hours), sub: +wk.overtime_hours ? `${hrs(wk.overtime_hours)} overtime` : 'overtime after 40' },
      ...(Tm.comp ? [{ label: 'Comp time', value: `${hrs(Tm.comp.balance)} h`, sub: 'ask for it as leave' }] : [])]) +
    (list(wk.exceptions).length ? `<div class="notice">${list(wk.exceptions).map(esc).join('<br>')} Ask your supervisor to fix it.</div>` : '') +
    (Tm.web_punch === false ? '<p>Clock in at a kiosk.</p>' : `<div class="toolbar">${jobs.length ? `<label class="inline">${wk.on_clock ? 'Change to' : 'Clock in to'} <select id="pjob">${options.map(j => `<option value="${esc(j.id)}">${esc(j.title)}</option>`).join('')}</select></label>` : ''}
      ${wk.on_clock && jobs.length ? '<button class="ghost" id="pswitch">Change jobs</button>' : ''}<button class="primary big" id="punch">${wk.on_clock ? 'Clock out' : 'Clock in'}</button></div>`);
}
export function bindClock(Tm) {
  const go = async kind => { const at = ['Flag', 'Refuse'].includes(Tm.places) ? await place() : {};
    act('punch', { p_kind: kind, p_job: kind === 'Out' ? null : document.getElementById('pjob')?.value || null, ...at }, r => r.message || 'Done'); };
  bind('#punch', 'click', () => go(Tm.week?.on_clock ? 'Out' : 'In'));
  bind('#pswitch', 'click', () => go('Switch'));
}
// My HR: extra duty I asked for or was given, comp time, and grant time records to sign
export function myTimeMore(Tm) {
  const jobs = list(Tm.extra_duty), gr = list(Tm.grant_records), c = Tm.comp;
  return (gr.length ? card('My time records for grants', '<p class="small muted">A grant pays part of your work, so you sign for how you spent your time and your supervisor confirms it.</p>' +
      grantTable(gr, g => g.status === 'To sign' ? `<button class="primary sm" data-gsign="${g.id}">Check and sign</button>` : '', '')) : '') +
    (Tm.can_ask || jobs.length ? card('Extra duty', jobTable(jobs, { mine: true, empty: 'Nothing asked for or approved.' }) + (Tm.can_ask ? '<p><button class="ghost" id="askjob">Ask for extra duty</button></p>' : '')) : '') +
    (c ? card('My comp time', `<p><b>${hrs(c.balance)} hours</b>${c.agreed_on ? ` · agreement of ${day(c.agreed_on)}, up to ${hrs(c.limit)} hours` : ' · no agreement on file, so new overtime is paid'}</p>` +
      table(list(c.entries), [{ h: 'Day', v: x => day(x.day) }, { h: 'What', k: 'kind' }, { h: 'Hours', num: true, v: x => `${+x.hours > 0 ? '+' : ''}${hrs(x.hours)}` }, { h: 'Note', v: x => x.note || '' }], { empty: 'Nothing earned yet.', search: false })) : '');
}
export function bindMyTime(Tm, person) {
  bindGrants(list(Tm.grant_records)); bindJobs(list(Tm.extra_duty));
  bind('#askjob', 'click', () => askExtraDuty({ person }));
}

// ------------------------------------------------------------------ a substitute's days, above every sub job
export async function subDays(el) {
  let r;
  try { r = await rpc('sub_days_app'); } catch (e) { return partFailed(el, e, () => subDays(el), 'Days to confirm for pay'); }
  if (!r?.allowed || !el) return;
  const w = list(r.waiting), done = list(r.confirmed);
  el.innerHTML = card(`Days to confirm for pay (${w.length})`, `${table(w, [{ h: 'Day', v: x => day(x.day) }, { h: 'Substitute', html: x => `<b>${esc(x.name)}</b><div class="small muted">${esc(x.job_no || '')} · ${esc(x.title)}</div>` }, { h: 'Campus', k: 'campus' },
      { h: 'Booked for', v: x => x.portion }, { h: 'Daily rate', num: true, v: x => x.rate ? money(x.rate, true) : '' },
      { h: '', html: (x) => `<button class="primary sm" data-sd="${w.indexOf(x)}">Worked</button> <button class="ghost sm" data-sdx="${w.indexOf(x)}">Something else</button>` }], { empty: 'Every day is confirmed.' })}
    ${done.length ? `<details><summary>Confirmed in the last 30 days (${done.length})</summary>${table(done, [{ h: 'Day', v: x => day(x.day) }, { h: 'Substitute', k: 'name' }, { h: 'Campus', k: 'campus' }, { h: '', html: x => x.worked ? `${esc(x.portion)}${x.amount ? ` · ${money(x.amount, true)}` : ''}` : pill('Not worked', '') },
      { h: '', html: x => `<button class="ghost sm" data-sdu="${x.id}">Undo</button>` }])}</details>` : ''}`);
  const on = (s, fn) => el.querySelectorAll(s).forEach(b => b.addEventListener('click', () => fn(b)));
  const send = (x, more) => act('confirm_sub_day', { p_job: x.job, p_day: x.day, ...more }, a => a.worked === false ? 'Recorded: not worked, so nothing is paid.' : `Confirmed.${a.amount ? ` ${money(a.amount, true)} ${stackOn('business_office') ? 'goes to payroll.' : 'is owed: tell your payroll office.'}` : ''}`);
  on('[data-sd]', b => send(w[+b.dataset.sd], { p_worked: true }));
  on('[data-sdx]', b => { const x = w[+b.dataset.sdx]; formDialog(`${x.name}, ${day(x.day)}`, [{ name: 'k', label: 'What happened', type: 'select', options: ['Half day', 'Full day', 'Didn’t work'] }, { name: 'n', label: 'Note', required: true, full: true }],
    'Save', f => send(x, f.k === 'Didn’t work' ? { p_worked: false, p_note: f.n } : { p_worked: true, p_portion: f.k, p_note: f.n })); });
  on('[data-sdu]', b => formDialog('Undo this day', [{ name: 'n', label: 'Why', required: true, full: true }], 'Undo', f => act('undo_sub_day', { p_id: b.dataset.sdu, p_reason: f.n }, 'Undone. Confirm it again when it is right.')));
}

// ------------------------------------------------------------------ My team
export async function teamPage() {
  let r;
  try { r = await rpc('team_time_app'); } catch (e) { main().innerHTML = head('My team') + problem(e); return; }
  if (r?.allowed === false) { main().innerHTML = head('My team') + `<div class="notice">${esc(r.reason)}</div>`; return; }
  const W = list(r.weeks), J = list(r.job_hours), X = list(r.extra_duty), G = list(r.grant_records), N = list(r.now), P = list(r.people);
  main().innerHTML = head('My team', 'The time and extra work of the people who report to you, and of anyone whose second job you run. Payroll pays from approved weeks.', '<button class="ghost" id="fixp">Add a missing punch</button><button class="primary" id="askx">Ask for extra duty</button>') +
    kpis([{ label: 'On the clock now', value: N.length, sub: `of ${P.length}` }, { label: 'Weeks to approve', value: W.length, tone: W.length ? 'warn' : 'ok' }, { label: 'Extra duty to decide', value: X.filter(j => j.can_decide).length, tone: X.some(j => j.can_decide) ? 'warn' : '' },
      ...(G.length ? [{ label: 'Time records to confirm', value: G.length, tone: 'warn' }] : [])]) +
    card('Weeks to approve', table(W, [{ h: 'Who', html: t => `<b>${esc(t.name)}</b>${t.signed ? '<div class="small muted">signed</div>' : ''}` }, { h: 'Week', v: t => span(t.week_start, t.week_end) }, { h: 'Hours', num: true, v: t => hrs(t.hours) },
      { h: 'Overtime', num: true, html: t => +t.overtime_hours > 0 ? pill(`${hrs(t.overtime_hours)} h`, 'warn') : '' }, { h: 'To look at', html: t => flagsCell(t) + list(t.waiting_on).map(w => `<div class="small">${esc(w.supervisor)} confirms ${hrs(w.hours)} h of ${esc(w.title)} first.</div>`).join('') },
      { h: '', html: t => `<button class="ghost sm" data-wk="${t.id}">Explain</button> <button class="ghost sm" data-back="${t.id}">Send back</button>${!list(t.exceptions).length && !list(t.waiting_on).length ? ` <button class="primary sm" data-ok="${t.id}">Approve</button>` : ` <button class="ghost sm" data-fix="${t.person}">Add punch</button>`}` }],
      { empty: 'Nothing waiting. Weeks show here after they end.' })) +
    (J.length ? card('Second job hours to confirm', '<p class="small muted">You confirm the hours of the job you run. Their own supervisor approves the week after you.</p>' + table(J, [{ h: 'Who', html: x => `<b>${esc(x.name)}</b>` }, { h: 'Job', k: 'title' }, { h: 'Week of', v: x => day(x.week_start) }, { h: 'Hours', num: true, v: x => hrs(x.hours) },
      { h: '', html: x => `<button class="primary sm" data-jh="${x.timesheet}|${x.job}">Confirm</button>` }])) : '') +
    card('Extra duty', jobTable(X)) +
    (G.length ? card('Grant time records to confirm', grantTable(G, g => `<button class="ghost sm" data-gback="${g.id}">Send back</button> <button class="primary sm" data-gok="${g.id}">Confirm</button>`)) : '') +
    card('On the clock now', table(N, [{ h: 'Who', html: x => `<b>${esc(x.name)}</b>` }, { h: 'Since', v: x => clock(x.since) }, { h: 'Work', k: 'job' }, { h: 'This week', num: true, v: x => `${hrs(x.week_hours)} h` },
      { h: '', html: x => x.place_result === 'Outside' ? pill('Away from the listed places', 'warn') : '' }], { empty: 'No one is on the clock.' }));
  bind('[data-wk]', 'click', (e, b) => explainWeek(b.dataset.wk));
  bind('[data-ok]', 'click', (e, b) => act('approve_timesheet', { p_id: b.dataset.ok }, weekApproved));
  bind('[data-back]', 'click', (e, b) => formDialog('Send this week back', [{ name: 'n', label: 'What needs to change', required: true, full: true }], 'Send back', f => act('return_timesheet', { p_id: b.dataset.back, p_note: f.n }, 'Sent back to them.')));
  bind('[data-jh]', 'click', (e, b) => { const [t, j] = b.dataset.jh.split('|'); act('confirm_job_hours', { p_timesheet: t, p_job: j }, a => `${hrs(a.hours)} hours confirmed.`); });
  bindJobs(X); bindGrants(G);
  const add = person => addPunch(P.filter(p => p.clocks_in), person, X);
  bind('#fixp', 'click', () => add()); bind('[data-fix]', 'click', (e, b) => add(b.dataset.fix));
  bind('#askx', 'click', () => askExtraDuty({ people: P, accounts: list(r.accounts) }));
}

export const addPunch = (people, person, jobs = []) => formDialog('Add a missing punch', [
  { name: 'p', label: 'Employee', type: 'select', options: people.map(p => ({ value: p.value || p.id, label: p.label || p.name })), full: true, value: person },
  { name: 'k', label: 'Clock', type: 'select', options: ['Out', 'In'] }, { name: 'd', label: 'Date', type: 'date', required: true }, { name: 't', label: 'Time', type: 'time', required: true },
  ...(jobs.length ? [{ name: 'j', label: 'Job, for a clock-in', type: 'select', blank: 'Their regular work', options: jobs.filter(j => j.status === 'Approved' && j.pay_as === 'Hourly').map(j => ({ value: j.id, label: `${j.title} (${j.name})` })) }] : []),
  { name: 'r', label: 'Reason', required: true, full: true, placeholder: 'Forgot to clock out; supervisor confirmed 3:30 PM' }],
  'Add punch', f => act('correct_punch', { p_person: f.p, p_at: districtIso(`${f.d}T${f.t}`), p_kind: f.k, p_reason: f.r, p_job: f.k === 'In' && f.j ? f.j : null }, 'Added. The week was recounted.'),
  'The supervisor or HR adds it, with a reason, and it is marked as a correction. No one corrects their own time.');

// ------------------------------------------------------------------ Jobs and shifts (HR)
export async function hrJobsPage() {
  let r;
  try { r = await rpc('hr_jobs_app'); } catch (e) { main().innerHTML = head('Jobs and shifts') + problem(e); return; }
  if (r?.allowed === false) { main().innerHTML = head('Jobs and shifts') + `<div class="notice">${esc(r.reason)}</div>`; return; }
  const J = list(r.jobs), S = list(r.shifts), L = list(r.places), B = list(r.badges), C = list(r.comp), O = list(r.payouts), G = list(r.grant_records), A = list(r.accounts), P = list(r.people), set = r.settings || {}, may = r.may || {};
  const clockers = P.filter(p => p.clocks_in), opt = a => a.map(p => ({ value: p.id, label: `${p.name}${p.employee_id ? ` · ${p.employee_id}` : ''}` }));
  const T = ['Extra duty', 'Accounts', 'Shifts', 'Places and badges', 'Comp time', 'Grant time'];
  const open = J.filter(j => j.status === 'Requested').length, due = G.filter(g => g.status !== 'Confirmed').length, fix = G.filter(g => g.differs && g.status === 'Confirmed' && !g.settled_at).length;
  const body = {
    'Extra duty': () => jobTable(J, { empty: 'No extra duty or second jobs.' }) + (may.jobs ? '<p><button class="primary" id="addj">Add extra duty or a second job</button></p>' : ''),
    Accounts: () => '<p class="muted">Where a person’s regular pay is charged when it isn’t all to their position’s account. A new split starts on its day; the one before it stays with the weeks it covered.</p>' +
      table(list(r.splits), [{ h: 'Who', html: s => `<b>${esc(s.name)}</b>` }, { h: 'From', v: s => day(s.starts) }, { h: 'Accounts', k: 'accounts' }, { h: 'Note', v: s => s.note || '' }], { empty: 'Everyone is charged to their position’s account.' }) + (may.jobs ? '<p><button class="primary" id="adds">Split someone’s pay</button></p>' : ''),
    Shifts: () => '<p class="muted">A shift says when someone is expected. Late, early and missed punches show to their supervisor. Pay always follows the punches.</p>' +
      table(S, [{ h: 'Who', html: s => `<b>${esc(s.who)}</b>` }, { h: 'Days', v: s => list(s.weekdays).map(d => DAYS[d - 1]).join(', ') }, { h: 'Hours', v: s => `${s.start} to ${s.end}${s.overnight ? ' the next day' : ''}` }, { h: 'From', v: s => day(s.starts) }, { h: 'To', v: s => s.ends ? day(s.ends) : 'No end' },
        { h: '', html: s => may.jobs && !s.ends ? `<button class="ghost sm" data-ends="${s.id}">End</button>` : '' }], { empty: 'No shifts yet.' }) + (may.jobs ? '<p><button class="primary" id="addw">Add a shift</button></p>' : ''),
    'Places and badges': () => `<p class="muted">Clocking in away from a listed place: <b>${set.places === 'Flag' ? 'taken, and shown to the supervisor' : set.places === 'Refuse' ? 'refused' : 'not checked'}</b>. Face ID on a phone: <b>${set.face_id ? 'asked for' : 'not asked for'}</b>. A badge at the kiosk ${set.badge_pin ? 'also needs the PIN' : 'works by itself'}. Change these in Settings.</p>` +
      `<div class="cols">${card('Places', table(L, [{ h: 'Place', html: x => `<b>${esc(x.name)}</b>` }, { h: 'Within', v: x => `${x.radius} m` }, { h: '', html: x => may.jobs ? `<button class="ghost sm" data-rp="${x.id}">Remove</button>` : '' }], { empty: 'No places yet. Until there is one, nothing is compared.' }) +
        '<p class="small muted">Only the place’s name and whether the phone was there are kept. The phone’s own location is not.</p>' + (may.jobs ? '<p><button class="primary" id="addp">Add a place</button></p>' : ''))}
      ${card('Badges', table(B, [{ h: 'Who', html: x => `<b>${esc(x.name)}</b>` }, { h: 'Made', v: x => day(x.made_at) }, { h: '', html: x => may.jobs ? `<button class="ghost sm" data-sb="${x.person}">Stop it</button>` : '' }], { empty: 'No badges yet.' }) + (may.jobs ? '<p><button class="primary" id="addb">Print a badge</button></p>' : ''))}</div>`,
    'Comp time': () => `<p class="muted">${set.overtime_as === 'Comp time' ? 'Overtime is given as comp time, 1.5 hours for each hour, for anyone with an agreement on file from before the work. Everyone else is paid for it, and so are hours past a person’s limit (29 U.S.C. 207(o)).' : 'This district pays overtime in money. To give comp time instead, change “Overtime is” in Settings and record each person’s agreement here.'}</p>` +
      (O.some(o => o.status === 'Draft') ? card('Payouts to approve', table(O.filter(o => o.status === 'Draft'), [{ h: 'Who', html: o => `<b>${esc(o.name)}</b>` }, { h: 'Why', k: 'reason' }, { h: 'Hours', num: true, v: o => hrs(o.hours) }, { h: 'Amount', num: true, html: o => `${money(o.amount, true)}<div class="small muted">at ${esc(o.used || '')}</div>` },
        { h: '', html: o => o.can_decide ? `<button class="ghost sm" data-pno="${o.id}">Cancel</button> <button class="primary sm" data-pok="${o.id}">Approve</button>` : '<span class="small muted">Someone else approves it</span>' }])) : '') +
      table(C, [{ h: 'Who', html: c => `<b>${esc(c.name)}</b>` }, { h: 'Hours', num: true, v: c => hrs(c.balance) }, { h: 'Agreement', v: c => c.agreed_on ? `${day(c.agreed_on)}, up to ${hrs(c.limit)} h` : 'None on file' },
        { h: '', html: c => may.comp ? `${+c.balance > 0 ? `<button class="ghost sm" data-cash="${c.person}">Pay out</button> ` : ''}<button class="ghost sm" data-corr="${c.person}">Correct</button>${c.agreed_on ? ` <button class="ghost sm" data-eag="${c.person}">End</button>` : ''}` : '' }], { empty: 'No agreements yet.' }) +
      (may.comp ? '<p><button class="primary" id="adda">Record an agreement</button></p>' : ''),
    'Grant time': () => `<p class="muted">Pay charged to a federal grant has to rest on records of the work that was done; a planned split alone isn’t enough (2 CFR 200.430(g)). Draft the records for a period that is over. Each person corrects and signs their own, and their supervisor confirms it. The rule names no interval, so the district chooses.</p>` +
      grantTable(G, g => g.differs && g.status === 'Confirmed' && !g.settled_at && may.grants ? `<button class="ghost sm" data-gset="${g.id}">Charge corrected</button>` : '', 'No records yet.') + (may.grants ? '<p><button class="primary" id="addg">Draft records for a period</button></p>' : ''),
  };
  if (!body[jobsTab]) jobsTab = T[0];
  main().innerHTML = head('Jobs and shifts', 'Extra duty and second jobs, where pay is charged, expected shifts, where phones clock in, badges, comp time, and time records for grant-paid work.') +
    kpis([{ label: 'Extra duty waiting', value: open, tone: open ? 'warn' : '' }, { label: 'Comp time held', value: `${hrs(C.reduce((n, c) => n + +c.balance, 0))} h` }, { label: 'Time records out', value: due, sub: 'to sign or confirm' }, { label: 'Charges to correct', value: fix, tone: fix ? 'bad' : '' }]) + tabs(T, jobsTab) + body[jobsTab]();
  bind('.tabs button', 'click', (e, b) => { jobsTab = b.dataset.tab; hrJobsPage(); });
  bindJobs(J); bindGrants(G);
  bind('#addj', 'click', () => askExtraDuty({ people: P, accounts: A, hr: true, campuses: list(r.campuses) }));
  bind('#adds', 'click', () => formDialog('Split someone’s pay', [{ name: 'p', label: 'Who', type: 'select', options: opt(P), full: true }, { name: 's', label: 'From', type: 'date', required: true, value: today() }, { ...splitField(A), required: true, help: 'Each account and its percent, separated by commas. They add up to 100.' }, { name: 'n', label: 'Why', full: true }],
    'Save', f => act('save_pay_split', { p_person: f.p, p_starts: f.s, p_splits: readSplits(f.acct), p_note: f.n || null }, `Saved. ${told()}`)));
  bind('#addw', 'click', () => formDialog('Add a shift', [{ name: 'p', label: 'One person', type: 'select', blank: 'Or choose a position', options: opt(clockers) }, { name: 'c', label: 'Everyone in a position', type: 'select', blank: 'Or choose a person', options: list(r.positions) },
    { name: 'w', label: 'Days', type: 'select', options: [{ value: '1,2,3,4,5', label: 'Monday to Friday' }, { value: '1,2,3,4', label: 'Monday to Thursday' }, { value: '7,1,2,3,4', label: 'Sunday to Thursday' }, { value: '6,7', label: 'Saturday and Sunday' }, ...DAYS.map((d, i) => ({ value: String(i + 1), label: `${d} only` }))] },
    { name: 'a', label: 'Starts at', type: 'time', required: true }, { name: 'b', label: 'Ends at', type: 'time', required: true, help: 'Earlier than the start means the next day.' }, { name: 's', label: 'First day', type: 'date', required: true, value: today() }],
    'Save', f => act('save_work_shift', { p_weekdays: f.w.split(',').map(Number), p_start: f.a, p_end: f.b, p_starts: f.s, p_person: f.p || null, p_position_code: f.c || null }, 'Saved')));
  bind('[data-ends]', 'click', (e, b) => act('end_work_shift', { p_id: b.dataset.ends }, 'Ended today.'));
  bind('#addp', 'click', () => formDialog('Add a place', [{ name: 'c', label: 'Campus', type: 'select', blank: 'Somewhere else', options: list(r.campuses) }, { name: 'n', label: 'Name, if not a campus' }, { name: 'r', label: 'Within how many meters', type: 'number', min: 50, value: 200 },
    { name: 'la', label: 'Latitude', type: 'number', step: 'any', help: 'Blank uses the campus’s point.' }, { name: 'ln', label: 'Longitude', type: 'number', step: 'any' }],
    'Save', f => act('save_time_place', { p_name: f.n || null, p_campus_key: f.c || null, p_lat: f.la ? +f.la : null, p_lng: f.ln ? +f.ln : null, p_radius: +f.r || 200 }, 'Saved')));
  bind('[data-rp]', 'click', (e, b) => act('retire_time_place', { p_id: b.dataset.rp }, 'Removed'));
  bind('#addb', 'click', () => formDialog('Print a badge', [{ name: 'p', label: 'Who', type: 'select', options: opt(clockers), full: true }], 'Make it', async f => { const b = await act('make_time_badge', { p_person: f.p }, null); if (b?.code) badgeDialog(b); },
    'A badge holds a random code, not the employee number. A new one stops the old one, so a lost badge is replaced here.'));
  bind('[data-sb]', 'click', (e, b) => act('stop_time_badge', { p_person: b.dataset.sb }, 'Stopped. It no longer clocks anyone in.'));
  bind('#adda', 'click', () => formDialog('Record a comp time agreement', [{ name: 'p', label: 'Who', type: 'select', options: opt(clockers), full: true }, { name: 'd', label: 'Day it was agreed', type: 'date', required: true, value: today() }, { name: 'h', label: 'Their limit in hours', type: 'number', min: 1, value: 240 },
    { name: 'w', label: 'Why more than 240, if it is', type: 'select', blank: 'Not more than 240', options: ['Public safety', 'Emergency response', 'Seasonal'] }, { name: 'n', label: 'Where the signed form is kept', full: true }],
    'Record it', f => act('save_comp_agreement', { p_person: f.p, p_agreed_on: f.d, p_limit_hours: +f.h || null, p_limit_reason: f.w || null, p_note: f.n || null }, 'Recorded. It covers work after that day.'), 'The agreement comes before the work (29 U.S.C. 207(o)(2)). This records it; it doesn’t replace the form your counsel approved.'));
  bind('[data-eag]', 'click', (e, b) => act('end_comp_agreement', { p_person: b.dataset.eag }, 'Ended. New overtime is paid, and the hours already held stay.'));
  bind('[data-cash]', 'click', (e, b) => formDialog('Pay out comp time', [{ name: 'h', label: 'Hours', type: 'number', step: '0.25', min: 0, required: true, value: hrs(C.find(c => c.person === b.dataset.cash)?.balance) }], 'Send for approval', f => act('cash_out_comp', { p_person: b.dataset.cash, p_hours: +f.h }, 'Sent. Someone else approves it.')));
  bind('[data-corr]', 'click', (e, b) => formDialog('Correct comp time', [{ name: 'h', label: 'Hours to add, or minus to take away', type: 'number', step: '0.25', required: true }, { name: 'n', label: 'Why', required: true, full: true }], 'Save', f => act('correct_comp_time', { p_person: b.dataset.corr, p_hours: +f.h, p_reason: f.n }, a => `Saved. The balance is ${hrs(a.balance)} hours.`)));
  bind('[data-pok]', 'click', (e, b) => act('decide_comp_payout', { p_id: b.dataset.pok, p_approve: true }, a => `Approved. ${money(a.amount, true)} ${stackOn('business_office') ? 'goes to payroll.' : 'is owed: tell your payroll office.'}`));
  bind('[data-pno]', 'click', (e, b) => act('decide_comp_payout', { p_id: b.dataset.pno, p_approve: false }, 'Cancelled. The hours stay.'));
  bind('#addg', 'click', () => formDialog('Draft time records', [{ name: 'a', label: 'First day', type: 'date', required: true }, { name: 'b', label: 'Last day', type: 'date', required: true }], 'Draft them', f => act('build_grant_time_records', { p_from: f.a, p_to: f.b },
    a => `${a.built} drafted.${a.already_signed ? ` ${a.already_signed} already signed were left alone.` : ''}${a.weeks_open ? ` ${a.weeks_open} wait for their weeks to be approved.` : ''}`), 'Everyone with pay charged to a federal grant in the period gets a record to sign.'));
  bind('[data-gset]', 'click', (e, b) => formDialog('The charge was corrected', [{ name: 'n', label: 'How, like the journal entry number', required: true, full: true }], 'Save', f => act('settle_grant_time', { p_id: b.dataset.gset, p_note: f.n }, 'Saved')));
}

function badgeDialog(b) {
  const name = String(b.name || '').replace(/ \((synthetic|demo)\)/g, '');
  openDialog('Print this badge now', `<p>The code is shown only now. Any badge ${esc(name)} had stops working.</p><div id="badge" style="border:1px solid var(--line);border-radius:10px;padding:14px;max-width:340px;background:white;color:black"><b>${esc(name)}</b>${code39Svg(b.code)}<div style="letter-spacing:.12em;text-align:center">${esc(b.code)}</div></div>
    <p><button class="primary" id="pb">Print</button></p>`, d => d.querySelector('#pb').addEventListener('click', () => {
    const w = window.open('', '_blank', 'width=420,height=320'); if (!w) return toast('Allow pop-ups to print the badge.', 'bad');
    w.document.write(`<title>Time badge</title><body style="font-family:system-ui;margin:12px;width:3.2in">${d.querySelector('#badge').innerHTML}</body>`); w.document.close(); w.focus(); w.print();
  }));
}

// ------------------------------------------------------------------ the kiosk
export async function kioskPage() {
  const clocks = (await sel('time_clocks', 'id,name,campus,active')).filter(c => c.active);
  const c = clocks.find(x => x.id === store.get('k12.kiosk.clock')) || clocks[0];
  if (!c) { main().innerHTML = head('Kiosk') + '<div class="empty">Register a kiosk in Time › Time clocks first.</div>'; return; }
  const saved = store.get('k12.kiosk.key.' + c.id) || '', demo = /\(demo\)/.test(c.name);
  main().innerHTML = head('Kiosk', 'Put this screen on a shared device by the door. Staff scan a badge, or enter their employee ID and PIN. If the connection drops, punches are kept on this device and sent when it is back.') +
    card('', `<form class="row" id="kset"><label>Kiosk<select name="c">${clocks.map(x => `<option value="${x.id}" ${x.id === c.id ? 'selected' : ''}>${esc(x.name)}</option>`).join('')}</select></label>
      <label>Kiosk key<input name="k" type="password" value="${esc(saved)}" autocomplete="off" placeholder="From HR, entered once"></label></form>
      ${demo ? '<p class="small muted">Demo: the key is DEMO-KIOSK. Try employee ID DEMO-0019 with PIN 2580, or DEMO-1115 with 1357.</p>' : ''}`) +
    `<div class="kiosk"><div class="kclock" id="know"></div>
      <form id="kpunch" class="kform"><label>Badge or employee ID<input name="e" inputmode="text" autocomplete="off" required></label>
      <label>PIN<input name="p" type="password" inputmode="numeric" autocomplete="off" pattern="\\d{4,8}"></label>
      <button class="primary big" type="submit">Clock in or out</button></form><div id="kask"></div><div id="kmsg" class="kmsg" role="status"></div><p class="small muted" id="kkept"></p></div>`;
  const $id = id => document.getElementById(id), msg = $id('kmsg'), form = $id('kpunch'), ask = $id('kask');
  const key = () => document.querySelector('#kset input').value.trim();
  const say = (ok, t) => { msg.className = 'kmsg ' + (ok ? 'ok' : 'bad'); msg.textContent = t; setTimeout(() => { if (msg.isConnected && msg.textContent === t) { msg.textContent = ''; msg.className = 'kmsg'; } }, 8000); };
  const reset = () => { ask.innerHTML = ''; form.hidden = false; form.reset(); form.e.focus(); };
  const kept = async () => { try { const n = await keptCount(c.id); if ($id('kkept')) $id('kkept').textContent = n ? `${n} punch${n === 1 ? '' : 'es'} kept on this device, sent when the connection is back.` : ''; return n; } catch { return 0; } };
  const flush = async () => { if (!(await kept())) return;
    try { const r = await sendKept(c.id, (at, punches) => rpc('kiosk_sync', { p_clock: c.id, p_key: key(), p_sent_at: at, p_punches: punches })); await kept();
      if (r.sent || r.refused.length) say(!r.refused.length, `${r.sent} kept punch${r.sent === 1 ? '' : 'es'} sent.${r.refused.length ? ` ${r.refused.length} could not be taken: ${r.refused[0].reason} Tell HR.` : ''}`); } catch { /* still no connection */ } };
  const tick = () => { const el = $id('know'); if (el) el.textContent = new Date().toLocaleTimeString('en-US', { timeZone: zone.tz, hour: 'numeric', minute: '2-digit' }); };
  tick(); let n = 0; const timer = setInterval(() => { if (!$id('know')) return clearInterval(timer); tick(); if (++n % 4 === 0) flush(); }, 15000);
  const buttons = (title, items) => { form.hidden = true; ask.innerHTML = `<h2>${esc(title)}</h2><div class="kform">${items.map((x, i) => `<button class="${i ? 'ghost' : 'primary'} big" data-k="${i}">${esc(x[0])}</button>`).join('')}</div>`; ask.querySelectorAll('[data-k]').forEach(b => b.addEventListener('click', () => items[+b.dataset.k][1]())); };
  const punch = async (who, more = {}) => {
    let r;
    try { r = await rpc('kiosk_punch', { p_clock: c.id, p_key: key(), p_employee_id: who.employee_id || null, p_pin: who.pin || null, ...(who.badge ? { p_badge: who.badge } : {}), ...more }); }
    catch (err) {
      if (navigator.onLine !== false && !/fetch|network|load failed|connection/i.test(err.message)) { say(false, err.message); return reset(); }
      // No connection: the kiosk can't tell whether they are in or out, so it asks, keeps the punch and says so
      const keep = kind => async () => { try { await keepPunch(c.id, { ...who, kind }); say(true, `Clocked ${kind.toLowerCase()} at ${clock(new Date())}. Kept on this device until the connection is back.`); } catch { say(false, 'This device couldn’t keep the punch. Tell your supervisor the time.'); } kept(); reset(); };
      return buttons('No connection right now', [['Clock in', keep('In')], ['Clock out', keep('Out')], ['Cancel', reset]]);
    }
    if (r?.needs_pin) { say(false, r.reason); form.p.focus(); return; }
    if (r?.choose) {
      const jobs = list(r.jobs), to = (id, kind) => () => punch(who, { p_job: id, p_kind: kind });
      return buttons(`${r.name}: ${r.message}`, r.on_clock ? [['Clock out', () => punch(who, { p_kind: 'Out' })], ...[{ id: 'regular', title: 'my regular work' }, ...jobs].filter(j => (r.current || 'regular') !== j.id).map(j => [`Change to ${j.title}`, to(j.id, 'Switch')]), ['Cancel', reset]]
        : [['My regular work', to('regular', 'In')], ...jobs.map(j => [j.title, to(j.id, 'In')]), ['Cancel', reset]]);
    }
    say(r?.allowed !== false, r?.allowed === false ? r.reason : `${r?.name ? r.name + ': ' : ''}${r?.message || 'Done.'}`); reset();
  };
  bind('#kset select', 'change', (e, s) => { store.set('k12.kiosk.clock', s.value); kioskPage(); });
  bind('#kset input', 'change', (e, i) => store.set('k12.kiosk.key.' + c.id, i.value.trim()));
  bind('#kpunch', 'submit', (e, f) => { e.preventDefault(); store.set('k12.kiosk.key.' + c.id, key());
    const v = f.e.value.trim(), badge = /^[2-9A-HJ-NP-Z]{14}$/i.test(v);
    if (!badge && !f.p.value) { say(false, 'Now enter your PIN.'); return f.p.focus(); }
    punch(badge ? { badge: v.toUpperCase(), pin: f.p.value } : { employee_id: v, pin: f.p.value }); });
  flush();
}
