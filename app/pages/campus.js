// Employee Stack (app id `campus`, Chief Academic Officer; renamed in 0096). Everyone who works at a campus opens on "My day", built from
// their own lens: pay, TRS service, paydays, paychecks and deductions, leave, absences with a sub, the time clock when the
// district requires it, required training, certificates, and quick work orders and tech tickets. Campus leaders also see who
// is out, sub coverage, approvals and absence patterns; the office fills sub jobs; substitutes get their own calendar.
// Every write is a server function that checks the person; this file only shows and asks.
import { zone } from '../today.js';
import '../campus-style.js';
import { main, esc, rpc, sel, act, stackOn, pill, table, head, card, kpis, money, day, when, bind, formDialog, openDialog, closeDialog, toast, problem, plainError } from '../ui.js';
import { part, unlessRefused } from '../parts.js';
import { accessPanel } from './access.js';
import { callFunction } from '../cloud.js';
import { clockCard, bindClock, subDays } from '../time-screens.js';
import { myTicketsPage, guidesPage, directoryPage, offerGuides, photoField, withPhoto } from '../staff-help.js';

const list = v => Array.isArray(v) ? v : (typeof v === 'string' ? JSON.parse(v || '[]') : []);
const strip = s => String(s || '').replace(/ \(synthetic\)/g, '');
const first = s => strip(s).replace(/^(Dr\.|Mr\.|Ms\.|Mrs\.)\s+/, '').split(' ')[0];
const iso = d => new Date(d.getTime() - d.getTimezoneOffset() * 6e4).toISOString().slice(0, 10);
const todayIso = () => iso(new Date());
const addDays = (s, n) => { const d = new Date(s + 'T12:00'); d.setDate(d.getDate() + n); return iso(d); };
// The next school weekday after a date (skips Saturday and Sunday)
const nextWeekday = s => { let d = addDays(s, 1); while ([0, 6].includes(new Date(d + 'T12:00').getDay())) d = addDays(d, 1); return d; };
const span = (a, b) => (!b || a === b) ? day(a) : `${day(a)} to ${day(b)}`;
const days = n => `${+n || 0} day${+n === 1 ? '' : 's'}`;
const greet = () => { const h = new Date().getHours(); return h < 12 ? 'Good morning' : h < 17 ? 'Good afternoon' : 'Good evening'; };
const tel = p => p ? `<a href="tel:${esc(String(p).replace(/[^\d+]/g, ''))}" class="tel">${esc(p)}</a>` : '<span class="muted">no phone</span>';
const SUB_TONE = { Open: 'warn', Filled: 'ok', Unfilled: 'bad' };
const subPill = s => !s ? '' : s.status === 'Filled' ? pill(`Sub: ${strip(s.sub)}`, 'ok') : s.status === 'Open' ? pill('Finding a sub', 'warn') : pill(s.status, SUB_TONE[s.status] || '');
const ABS_TONE = { Approved: 'ok', Requested: 'warn', Denied: 'bad', Withdrawn: '' };
const TRAIN_TONE = { Complete: 'ok', Overdue: 'bad', 'Due soon': 'warn', 'To do': '' };
const from = (d, domain) => d?.sources?.[domain] ? `<span class="srcnote" title="This district keeps it in ${esc(d.sources[domain].connector)}">From ${esc(d.sources[domain].connector)}</span>` : '';
const ROLE_WORDS = { Principal: 'principal', 'Assistant Principal': 'assistant principal', 'Administrative Assistant': 'campus office', 'Attendance Clerk': 'attendance', Counselor: 'counseling', Teacher: 'classroom', 'Instructional Aide': 'classroom' };

// ---------------------------------------------------------------- shared dialogs
async function requestLeave(d, forPerson = null, staff = null) {
  const types = (await sel('leave_types', 'id,name,active,sort', q => q.order('sort'))).filter(t => t.active);
  const favs = list(d?.favorites);
  formDialog(forPerson === null && staff ? 'Enter an absence for staff' : 'Request leave', [
    ...(staff ? [{ name: 'p', label: 'Staff member', type: 'select', full: true, options: staff.map(s => ({ value: s.id, label: `${strip(s.name)} · ${s.title}` })) }] : []),
    { name: 't', label: 'Leave', type: 'select', full: true, options: types.map(t => ({ value: t.id, label: t.name })) },
    { name: 's', label: 'First day', type: 'date', required: true, value: nextWeekday(todayIso()) },
    { name: 'e', label: 'Last day', type: 'date', help: 'Blank for one day.' },
    { name: 'h', label: 'Part of the day', type: 'select', options: ['Full day', 'Morning', 'Afternoon'] },
    { name: 'sub', label: 'Do you need a sub?', type: 'select', options: [{ value: 'yes', label: 'Yes, find a sub' }, { value: 'no', label: 'No sub needed' }] },
    ...(favs.length && !staff ? [{ name: 'pre', label: 'A sub already agreed to come (optional)', type: 'select', blank: 'No, send it to subs', options: favs.map(f => ({ value: f.id, label: strip(f.name) })) }] : []),
    { name: 'sn', label: 'Notes for the sub', type: 'textarea', full: true, placeholder: 'Where the plans are, duties, anything they should know' },
    { name: 'n', label: 'Note for your supervisor', full: true }],
    staff ? 'Enter the absence' : 'Send request', f => act('campus_request_absence', {
      p_person: f.p || null, p_leave_type: f.t, p_starts: f.s, p_ends: f.e || null, p_portion: f.h, p_note: f.n || null,
      p_needs_sub: f.sub === 'yes', p_sub_notes: f.sn || null, p_prearranged: f.pre || null, p_event_date: null },
    r => {
      const j = r.sub_job;
      const subLine = j ? (j.status === 'Filled' ? ` ${strip(j.sub)} is booked (${j.job_no}).` : ` Sub job ${j.job_no} went out by email, and as a phone notice to subs who turned those on.`)
        : r.needs_sub ? ' The sub job goes out when it is approved.' : '';
      return (+r.unpaid_days > 0 ? `Sent. ${days(r.unpaid_days)} aren't covered by leave and would be docked ${money(r.dock_amount, true)}.` : `Sent: ${days(r.workdays)}, covered by leave.`) + subLine;
    }),
    'Weekends and holidays on your work calendar don\'t count. A half day is for a single date and takes half a day of leave. Your supervisor or a campus administrator approves it; no one approves their own. The sub job goes out right away so subs can plan, and it\'s cancelled if the request is denied.');
}

function stubDialog(s) {
  const ded = list(s.deductions), earn = list(s.earnings);
  const mine = ded.filter(x => !x.employer), er = ded.filter(x => x.employer);
  openDialog(`Paycheck, ${day(s.pay_date)}`, `${kpis([{ label: 'Gross', value: money(s.gross, true) }, { label: 'Taken out', value: money(mine.reduce((n, x) => n + +x.amount, 0), true) },
    { label: 'Net pay', value: money(s.net, true), tone: 'ok' }])}
    ${s.period_start ? `<p class="small muted">Pay period ${span(s.period_start, s.period_end)}${s.hours ? ` · ${s.hours} hours` : ''}</p>` : ''}
    <h3>Earnings</h3>${table(earn, [{ h: 'What', k: 'name' }, { h: 'Hours', num: true, v: x => x.hours || '' }, { h: 'Amount', num: true, v: x => money(x.amount, true) }], { search: false })}
    <h3>Taken out of your pay</h3>${table(mine, [{ h: 'Deduction', html: x => `${esc(x.name)}${x.pretax ? ' <span class="small muted">before tax</span>' : ''}` }, { h: 'Amount', num: true, v: x => money(x.amount, true) }], { search: false })}
    ${er.length ? `<h3>Paid by the district for you</h3>${table(er, [{ h: 'What', k: 'name' }, { h: 'Amount', num: true, v: x => money(x.amount, true) }], { search: false })}` : ''}
    <p class="small muted">From ${esc(s.source)}. Questions about deductions go to payroll; questions about your rate go to Human Resources. Texas districts in TRS usually don't withhold Social Security; Medicare applies to staff hired after March 1986.</p>`);
}

// ---------------------------------------------------------------- the leader panel (principal, AP, office, attendance)
function leaderPanel(L, menu = []) {
  const canFill = !menu.length || menu.includes('Subs');   // only link to the fill board for roles that have it
  if (!L) return '';
  const cov = L.coverage || {}, out = list(L.out), pend = list(L.pending), pat = list(L.patterns);
  return card(`${day(L.day)} at ${esc((L.campuses || []).join(', '))}`, kpis([
    { label: 'Out today', value: out.length, sub: `of ${L.staff || 0} staff` },
    { label: 'Subs today', value: `${cov.filled || 0} of ${cov.jobs || 0}`, sub: cov.open ? `${cov.open} still open` : 'all covered', tone: cov.open || cov.unfilled ? 'warn' : 'ok' },
    { label: 'Open sub jobs, next 2 weeks', value: canFill ? `<a href="#/campus/subs">${L.open_next_2_weeks || 0}</a>` : (L.open_next_2_weeks || 0) },
    ...(L.may_approve ? [{ label: 'Waiting for you', value: `<a href="#/campus/absences">${pend.length}</a>`, tone: pend.length ? 'warn' : '' }] : [])]) +
    (out.length ? table(out, [{ h: 'Out today', html: a => `<b>${esc(strip(a.name))}</b><div class="small muted">${esc(a.title || '')}</div>` },
      { h: 'Leave', html: a => `${esc(a.leave || '')}${a.portion !== 'Full day' ? ` · ${esc(a.portion.toLowerCase())}` : ''}` },
      { h: 'Status', html: a => pill(a.status, ABS_TONE[a.status]) }, { h: 'Coverage', html: a => a.needs_sub ? subPill(a.sub) || pill('No job posted', 'bad') : '<span class="small muted">No sub needed</span>' }], { search: false })
      : '<p class="muted">Everyone is in today.</p>') +
    (pat.length ? `<p class="small muted">Absence patterns this school year are on the <a href="#/campus/absences">Absences</a> screen.</p>` : ''));
}

function approvalsTable(pend) {
  return table(pend, [{ h: 'Who', html: a => `<b>${esc(strip(a.name))}</b><div class="small muted">${esc(a.title || '')}</div>` },
    { h: 'When', html: a => `${span(a.starts, a.ends)}${a.portion !== 'Full day' ? `<div class="small">${esc(a.portion)}</div>` : ''}` },
    { h: 'Leave', html: a => `${esc(a.leave || '')}<div class="small muted">${days(a.workdays)}${+a.unpaid_days > 0 ? `, <span class="bad">${days(a.unpaid_days)} unpaid</span>` : ''}</div>${a.note ? `<div class="small">“${esc(a.note)}”</div>` : ''}` },
    { h: 'Sub', html: a => a.needs_sub ? subPill(a.sub) || pill('Posts on approval', 'warn') : '<span class="small muted">None needed</span>' },
    { h: '', html: a => `<button class="primary sm" data-yes="${a.id}">Approve</button> <button class="ghost sm" data-no="${a.id}">Deny</button>` }],
    { empty: 'Nothing waiting for you.', search: false });
}
function bindApprovals() {
  bind('[data-yes]', 'click', (e, b) => act('approve_absence', { p_id: b.dataset.yes, p_note: null }, r => +r.dock_amount > 0 ? `Approved. ${stackOn('business_office') ? 'Payroll was told to dock' : 'Tell your payroll office to dock'} ${money(r.dock_amount, true)}.` : +r.unpaid_days > 0 && !stackOn('business_office') ? `Approved. ${days(r.unpaid_days)} unpaid: tell your payroll office.` : 'Approved.'));
  bind('[data-no]', 'click', (e, b) => formDialog('Deny the request', [{ name: 'n', label: 'Why (the employee sees this)', required: true, full: true }],
    'Deny', f => act('deny_absence', { p_id: b.dataset.no, p_note: f.n }, 'Denied. Any sub job for it was cancelled and the sub was told.')));
}

// ---------------------------------------------------------------- the fill board, shared by the campus office and HR
async function fillBoard(el, { scopeLabel = '', from = todayIso(), to = addDays(todayIso(), 14) } = {}) {
  let b;
  try { b = await rpc('campus_fill_board', { p_from: from, p_to: to }); } catch (e) { el.innerHTML = problem(e); return; }
  const jobs = list(b.jobs), t = todayIso();
  const todays = jobs.filter(j => j.starts <= t && j.ends >= t);
  const byDay = {};
  jobs.forEach(j => { (byDay[j.starts] = byDay[j.starts] || []).push(j); });
  el.innerHTML = kpis([
    { label: 'Open now', value: jobs.filter(j => j.status === 'Open').length, tone: jobs.some(j => j.status === 'Open') ? 'warn' : 'ok' },
    { label: 'Filled', value: jobs.filter(j => j.status === 'Filled').length },
    { label: 'Today', value: `${todays.filter(j => j.status === 'Filled').length} of ${todays.length} filled` },
    { label: 'Missed (unfilled)', value: jobs.filter(j => j.status === 'Unfilled').length, tone: jobs.some(j => j.status === 'Unfilled') ? 'bad' : '' }]) +
    `<div class="toolbar"><label class="inline">From <input type="date" id="fbfrom" value="${from}"></label><label class="inline">To <input type="date" id="fbto" value="${to}"></label>
     <button class="primary" id="post">Post a sub job</button>${scopeLabel ? `<span class="small muted">${esc(scopeLabel)}</span>` : ''}</div>` +
    (Object.keys(byDay).length ? Object.keys(byDay).sort().map(dd => card(new Date(dd + 'T12:00').toLocaleDateString('en-US', { weekday: 'long', month: 'long', day: 'numeric' }),
      `<div class="jobs">${byDay[dd].map(j => `<div class="jobrow ${j.status === 'Open' ? 'open' : ''}">
        <div class="jobmain"><b>${esc(j.title)}</b> <span class="small muted">${esc(j.job_no)} · ${esc(j.campus)}</span>
          <div>${span(j.starts, j.ends)} · ${esc(j.start_time)} to ${esc(j.end_time)}${j.portion !== 'Full day' ? ` (${esc(j.portion.toLowerCase())})` : ''} · ${esc(j.reason === 'Absence' ? `for ${strip(j.absent)}` : j.reason)}</div>
          ${j.notes ? `<div class="small muted">Notes for the sub: ${esc(j.notes)}</div>` : ''}
          <div class="small muted">${j.status === 'Open' ? `Sent to ${j.offers} sub${j.offers === 1 ? '' : 's'} · ${j.opened} opened · ${j.declined} passed${j.stage === 'Favorites' && j.favorites_until ? ` · favorites only until ${new Date(j.favorites_until).toLocaleTimeString('en-US', { timeZone: zone.tz, hour: 'numeric', minute: '2-digit' })}` : ''}${j.next_group ? ` · next group is told ${esc(j.next_group)}` : j.all_told ? ' · everyone who can take it has it' : ''}`
            : j.status === 'Filled' ? `${strip(j.sub)} ${j.sub_phone ? '· ' + tel(j.sub_phone) : ''} · accepted by ${esc(String(j.via || '').toLowerCase() === 'office' ? 'the office' : (j.via || '').toLowerCase())} · confirmation ${esc(j.confirm_code || '')}` : ''}</div></div>
        <div class="jobside">${pill(j.status === 'Open' ? 'Open' : j.status, SUB_TONE[j.status] || '')}${j.pay ? `<div class="small muted">${money(j.pay)} a day</div>` : ''}
          <div class="jobbtns">${j.status === 'Open' ? `<button class="primary sm" data-call="${j.id}">Call a sub</button> <button class="ghost sm" data-resend="${j.id}">Tell more subs now</button>` : ''}
          ${j.status === 'Filled' ? `<button class="ghost sm" data-release="${j.id}">Sub can't come</button>` : ''}
          ${['Open', 'Filled'].includes(j.status) ? `<button class="ghost sm" data-cancel="${j.id}">Cancel</button>` : ''}</div></div></div>`).join('')}</div>`)).join('')
      : '<div class="empty">No sub jobs in these dates.</div>');
  const redraw = (f = $v('#fbfrom') || from, tt = $v('#fbto') || to) => fillBoard(el, { scopeLabel, from: f, to: tt });
  el.querySelector('#fbfrom').addEventListener('change', () => redraw());
  el.querySelector('#fbto').addEventListener('change', () => redraw());
  el.querySelectorAll('[data-call]').forEach(x => x.addEventListener('click', () => callList(x.dataset.call, jobs.find(j => j.id === x.dataset.call), () => redraw())));
  el.querySelectorAll('[data-resend]').forEach(x => x.addEventListener('click', async () => {
    try { const r = await rpc('campus_job_action', { p_job: x.dataset.resend, p_action: 'resend' }); toast(r.offered ? `Sent to ${r.offered} more sub${r.offered === 1 ? '' : 's'}.` : 'Every eligible sub already has it. Call down the list instead.', 'ok'); redraw(); }
    catch (e) { toast(e.message, 'bad'); } }));
  el.querySelectorAll('[data-release]').forEach(x => x.addEventListener('click', () => formDialog('The sub can\'t come', [{ name: 'n', label: 'What happened', required: true, full: true }],
    'Reopen the job', async f => { try { const r = await rpc('campus_job_action', { p_job: x.dataset.release, p_action: 'release', p_note: f.n }); closeDialog(); toast(`Reopened and sent to ${r.offered} sub${r.offered === 1 ? '' : 's'}.`, 'ok'); redraw(); } catch (e) { toast(e.message, 'bad'); } },
    'The job goes back out to every eligible sub right away.')));
  el.querySelectorAll('[data-cancel]').forEach(x => x.addEventListener('click', () => formDialog('Cancel the sub job', [
    { name: 'a', label: 'Why', type: 'select', options: [{ value: 'no_sub_needed', label: 'No sub needed after all (covered in house)' }, { value: 'cancel', label: 'Cancel the job' }] },
    { name: 'n', label: 'Note', required: true, full: true }],
    'Cancel the job', async f => { try { await rpc('campus_job_action', { p_job: x.dataset.cancel, p_action: f.a, p_note: f.n }); closeDialog(); toast('Done. A booked sub was told by email, and by a phone notice if they turned those on.', 'ok'); redraw(); } catch (e) { toast(e.message, 'bad'); } })));
  el.querySelector('#post').addEventListener('click', () => {
    const pos = list(b.positions);
    if (!pos.length) return toast(stackOn('hr') ? 'No positions with a sub type yet. HR sets the sub type on each position.' : 'No positions yet that a sub can fill. Load the Positions sheet first.', 'bad');
    formDialog('Post a sub job', [
      { name: 'p', label: 'Position', type: 'select', full: true, options: pos.map(p => ({ value: p.id, label: `${p.title} · ${p.campus}${p.holder ? ` (${strip(p.holder)})` : ' (vacant)'}` })) },
      { name: 'r', label: 'Why', type: 'select', options: ['Vacancy', 'Duty coverage', 'Absence'] },
      { name: 's', label: 'First day', type: 'date', required: true, value: nextWeekday(todayIso()) }, { name: 'e', label: 'Last day', type: 'date' },
      { name: 'h', label: 'Part of the day', type: 'select', options: ['Full day', 'Morning', 'Afternoon'] },
      { name: 'n', label: 'Notes for the sub', type: 'textarea', full: true }],
      'Post and send to subs', async f => { try { const r = await rpc('campus_post_job', { p_position: f.p, p_starts: f.s, p_ends: f.e || null, p_portion: f.h, p_notes: f.n || null, p_reason: f.r });
        closeDialog(); toast(`${r.job_no} posted and sent to ${r.offered} eligible sub${r.offered === 1 ? '' : 's'}.`, 'ok'); redraw(); } catch (e) { toast(e.message, 'bad'); } },
      'For a vacancy or extra coverage. Staff absences post their own sub jobs. Any position can have a sub: teacher, aide, custodian, cafeteria, office, nurse.');
  });
}
const $v = s => document.querySelector(s)?.value;

// Call down the list: eligible subs with phone numbers, favorites first, then those who've worked here
async function callList(jobId, job, after) {
  let r;
  try { r = await rpc('campus_job_subs', { p_job: jobId }); } catch (e) { return toast(e.message, 'bad'); }
  const subs = list(r.subs), ok = subs.filter(s => !s.why_not), no = subs.filter(s => s.why_not);
  openDialog(`Call a sub: ${job?.title || ''}`, `<p>${esc(job ? `${span(job.starts, job.ends)}, ${job.start_time} to ${job.end_time} at ${job.campus}` : '')}</p>
    <p class="small muted">Favorites first, then subs who've worked here. When someone says yes on the phone, assign them here; they get an email, and a phone notice if they turned those on. ${r.contact ? '' : 'You can\'t see phone numbers; ask a campus administrator.'}</p>
    ${table(ok, [{ h: 'Sub', html: s => `<b>${esc(strip(s.name))}</b>${s.favorite ? ' ' + pill('Favorite', 'ok') : ''}${s.certified ? ' <span class="small muted">certified</span>' : ''}<div class="small muted">${esc(list(s.kinds).join(', '))}</div>` },
      { h: 'Phone', html: s => tel(s.phone) }, { h: 'Worked here', num: true, v: s => s.worked_here || '' },
      { h: 'Offer', html: s => s.response ? pill(s.response, s.response === 'Declined' ? 'bad' : '') : s.opened ? pill('Opened', 'warn') : s.offer === 'Queued' ? '<span class="small muted" title="Goes out when the favorites window or quiet hours end">queued</span>' : s.offer ? '<span class="small muted">sent</span>' : '<span class="small muted">not sent</span>' },
      { h: '', html: s => `<button class="primary sm" data-assign="${s.id}" data-name="${esc(strip(s.name))}">They said yes</button> <button class="ghost sm" data-keep="${s.id}">Don't offer here</button>` }], { empty: 'No eligible subs. Check the ones below.' })}
    ${no.length ? `<details><summary>${no.length} sub${no.length === 1 ? '' : 's'} can't take it, and why</summary>${table(no, [{ h: 'Sub', v: s => strip(s.name) }, { h: 'Why not', html: s => `${esc(s.why_not)}${s.kept_away_why ? `<div class="small muted">The reason given: ${esc(s.kept_away_why)}</div>` : ''}` },
      { h: '', html: s => s.kept_away ? `<button class="ghost sm" data-again="${s.id}">Offer here again</button>` : '' }], { search: false })}</details>` : ''}`, d => {
    const again = () => callList(jobId, job, after), named = id => strip(subs.find(s => s.id === id)?.name);
    bind('[data-keep]', 'click', (e, b) => formDialog(`Don't offer jobs here to ${named(b.dataset.keep)}`, [{ name: 'w', label: 'Why', type: 'textarea', required: true, full: true }], 'Stop offers', async f => {
      try { const x = await rpc('sub_keep_away', { p_job: jobId, p_sub: b.dataset.keep, p_on: true, p_why: f.w }); toast(x.say, 'ok'); await again(); } catch (err) { toast(err.message, 'bad'); }
    }, `They get no more offers from ${job?.campus || 'this campus'} and can't take its jobs. Other campuses aren't affected. The campus office and Human Resources can read the reason; the substitute can't.`), d);
    bind('[data-again]', 'click', async (e, b) => { try { const x = await rpc('sub_keep_away', { p_job: jobId, p_sub: b.dataset.again, p_on: false }); toast(x.say, 'ok'); await again(); } catch (err) { toast(err.message, 'bad'); } }, d);
    d.querySelectorAll('[data-assign]').forEach(b => b.addEventListener('click', async () => {
      try { const x = await rpc('campus_assign_sub', { p_job: jobId, p_sub: b.dataset.assign, p_note: 'Confirmed by phone' });
        closeDialog(); toast(`${b.dataset.name} is booked. Confirmation ${x.confirm_code}.`, 'ok'); after && after(); } catch (e) { toast(e.message, 'bad'); }
    }));
  });
}

// ---------------------------------------------------------------- substitute screens
const DOW = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const subState = { month: null, picked: new Set(), day: null };
async function subHome() {
  let h;
  try { h = await rpc('my_sub_home', { p_month: subState.month }); } catch (e) { main().innerHTML = head('Sub jobs') + problem(e); return null; }
  return h;
}
function jobCard(j, { accept = false, cancel = false } = {}) {
  return `<div class="jobrow open"><div class="jobmain"><b>${esc(j.title)}</b> <span class="small muted">${esc(j.job_no)}</span>
    <div>${esc(j.campus)} · ${span(j.starts, j.ends)} · ${esc(j.start_time)} to ${esc(j.end_time)}${j.portion && j.portion !== 'Full day' ? ` (${esc(j.portion.toLowerCase())})` : ''}</div>
    ${j.covering ? `<div class="small muted">Covering for ${esc(strip(j.covering))}</div>` : j.reason && j.reason !== 'Absence' ? `<div class="small muted">${esc(j.reason)}</div>` : ''}
    ${j.notes ? `<div class="small">${esc(j.notes)}</div>` : ''}${j.confirm_code ? `<div class="small">Confirmation <b>${esc(j.confirm_code)}</b></div>` : ''}</div>
    <div class="jobside">${j.pay != null ? `<div class="pay">${money(j.pay)}</div><div class="small muted">a day</div>` : ''}
    ${accept ? `<button class="primary" data-take="${j.id}">Accept</button>` : ''}${cancel ? `<button class="ghost sm" data-drop="${j.id}">Cancel this job</button>` : ''}</div></div>`;
}
function bindTake(after) {
  bind('[data-take]', 'click', async (e, b) => {
    b.disabled = true;
    try { const r = await rpc('sub_accept', { p_job: b.dataset.take }); toast(`It's yours. Confirmation ${r.confirm_code}. Check in at the front office.`, 'ok'); }
    catch (err) { toast(err.message, 'bad'); }
    await after();
  });
}

const subPages = {
  async 'Sub jobs'() {
    const h = await subHome(); if (!h) return;
    const m = new Date(h.month + 'T12:00'), dd = list(h.days), jobs = list(h.open_jobs), t = todayIso();
    const lead = (m.getDay() + 6) % 7;   // Monday first
    const cells = [...Array(lead).fill(null), ...dd];
    const pick = subState.day;
    const shown = pick ? jobs.filter(j => j.starts <= pick && j.ends >= pick) : jobs;
    main().innerHTML = head('Sub jobs', 'Days you can work are white. Gray days are off. A number means jobs are open for you that day; tap the day to see them. The first sub to accept gets the job.',
      `<button class="ghost" id="avail">${subState.picked.size ? `Save ${subState.picked.size} day${subState.picked.size === 1 ? '' : 's'}` : 'Set my availability'}</button>`) +
      kpis([{ label: 'Open for you', value: jobs.length }, { label: 'Booked', value: list(h.upcoming).length, sub: '<a href="#/campus/my-schedule">My schedule</a>' },
        { label: 'Earned this school year', value: money(h.earned_this_year) }]) + (h.hold ? `<div class="notice">No jobs can come to you yet. ${esc(h.hold)}</div>` : '') +
      `<section class="card"><div class="cardhead"><h2>${m.toLocaleDateString('en-US', { month: 'long', year: 'numeric' })}</h2>
        <span><button class="ghost sm" id="prev" aria-label="Previous month">‹</button> <button class="ghost sm" id="now">This month</button> <button class="ghost sm" id="next" aria-label="Next month">›</button></span></div>
        <div class="subcal" role="grid">${DOW.map(x => `<div class="dow">${x}</div>`).join('')}
        ${cells.map(c => !c ? '<div class="subday blank"></div>' : `<button class="subday ${c.off ? 'off' : ''} ${c.dow >= 6 ? 'wknd' : ''} ${c.day < t ? 'past' : ''} ${c.day === t ? 'today' : ''} ${pick === c.day ? 'sel' : ''} ${subState.picked.has(c.day) ? 'picked' : ''}"
            data-day="${c.day}" ${c.day < t ? 'disabled' : ''} aria-label="${day(c.day)}${c.off ? ', off' : ''}${c.open ? `, ${c.open} jobs open` : ''}">
          <span class="dn">${+c.day.slice(8)}</span>${c.open && !list(c.booked).length ? `<span class="openn">${c.open} open</span>` : ''}
          ${list(c.booked).map(b => `<span class="booked" title="${esc(b.title)}">${esc(b.campus)}<br>${esc(b.time)}</span>`).join('')}</button>`).join('')}</div>
        <p class="small muted" id="availhelp">${subState.picked.size ? 'Tap more days, then save them as off or as days you can work.' : 'To mark days off, choose "Set my availability", tap the days, then save.'}</p></section>` +
      card(pick ? `Open jobs on ${day(pick)}` : 'Open jobs for you', `${pick ? '<p><button class="ghost sm" id="all">Show every open job</button></p>' : ''}<div class="jobs">${shown.map(j => jobCard(j, { accept: true })).join('') || '<div class="empty">No open jobs you can take. You\'ll get an email when one comes in, and a phone notice if you turned those on.</div>'}</div>`);
    const redraw = () => subPages['Sub jobs']();
    const shift = n => { const x = new Date(h.month + 'T12:00'); x.setMonth(x.getMonth() + n); subState.month = iso(x).slice(0, 8) + '01'; subState.day = null; redraw(); };
    bind('#prev', 'click', () => shift(-1)); bind('#next', 'click', () => shift(1)); bind('#now', 'click', () => { subState.month = null; subState.day = null; redraw(); });
    bind('#all', 'click', () => { subState.day = null; redraw(); });
    let picking = subState.picked.size > 0;
    bind('.subday[data-day]', 'click', (e, b) => {
      if (picking) { subState.picked.has(b.dataset.day) ? subState.picked.delete(b.dataset.day) : subState.picked.add(b.dataset.day); redraw(); }
      else { subState.day = subState.day === b.dataset.day ? null : b.dataset.day; redraw(); }
    });
    bind('#avail', 'click', () => {
      if (!subState.picked.size) { picking = true; toast('Tap the days to change, then choose Save.', ''); document.querySelector('#avail').textContent = 'Tap days, then save'; subState.picked = new Set(); return; }
      const daysSel = [...subState.picked];
      openDialog(`Save ${daysSel.length} day${daysSel.length === 1 ? '' : 's'}`, `<p>${daysSel.sort().map(x => day(x)).join(', ')}</p>
        <div class="formactions"><button class="ghost" id="clr">Start over</button><button class="ghost" id="on">I can work these days</button><button class="primary" id="offb">Mark these days off</button></div>`, d => {
        const save = async avail => { try { await rpc('sub_set_days', { p_days: daysSel, p_available: avail }); closeDialog(); subState.picked = new Set(); toast(avail ? 'Saved. Jobs on those days will come to you.' : 'Saved. You won\'t get offers for those days.', 'ok'); redraw(); } catch (err) { toast(err.message, 'bad'); } };
        d.querySelector('#on').addEventListener('click', () => save(true));
        d.querySelector('#offb').addEventListener('click', () => save(false));
        d.querySelector('#clr').addEventListener('click', () => { closeDialog(); subState.picked = new Set(); redraw(); });
      });
    });
    bindTake(redraw);
  },

  async 'My schedule'() {
    const h = await subHome(); if (!h) return;
    const up = list(h.upcoming), hist = list(h.history);
    main().innerHTML = head('My schedule', `Jobs you've accepted. You can cancel online up to ${h.cancel_hours} hours before a job starts; after that, call the campus.`) +
      kpis([{ label: 'Booked', value: up.length }, { label: 'Worked, last 4 months', value: hist.reduce((n, x) => n + (+x.days || 0), 0), sub: 'days' },
        { label: 'Earned this school year', value: money(h.earned_this_year), sub: 'paid through district payroll' }]) +
      card('Coming up', `<div class="jobs">${up.map(j => jobCard(j, { cancel: true })).join('') || '<div class="empty">Nothing booked. <a href="#/campus/sub-jobs">Find a job</a>.</div>'}</div>`) +
      card('Worked', table(hist, [{ h: 'Job', html: x => `<b>${esc(x.title)}</b><div class="small muted">${esc(x.job_no)} · ${esc(x.campus)}</div>` }, { h: 'When', v: x => span(x.starts, x.ends) },
        { h: 'Days', num: true, v: x => x.days }, { h: 'Pay', num: true, v: x => money(x.amount ?? +x.pay * +x.days) }], { empty: 'No jobs worked yet.' }));
    bind('[data-drop]', 'click', (e, b) => formDialog('Cancel this job', [{ name: 'r', label: 'Why (the campus sees this)', required: true, full: true }],
      'Cancel the job', f => act('sub_drop', { p_job: b.dataset.drop, p_reason: f.r }, 'Cancelled. The campus was told and the job went back out to other subs.'),
      'Cancel as early as you can. Late cancellations leave a class without a teacher.'));
  },

  async 'My profile'() {
    const h = await subHome(); if (!h) return;
    const p = h.profile || {}, camps = list(h.campuses), wk = list(p.weekdays).map(Number), mine = list(p.campuses);
    main().innerHTML = head('My profile', 'How the district reaches you, and which days and campuses you want offers for. HR sets which kinds of jobs you can take.') +
      card('', `<form id="pf" class="grid2">
        <label>Mobile phone<input name="phone" value="${esc(p.phone || '')}" inputmode="tel" placeholder="281-555-0142"></label>
        <label>Email<input name="email" type="email" value="${esc(p.email || '')}"></label>
        <label class="check"><input type="checkbox" name="sms" ${p.sms_ok ? 'checked' : ''}> Text me job offers, when the district sends texts</label>
        <label class="check"><input type="checkbox" name="em" ${p.email_ok ? 'checked' : ''}> Email me job offers</label>
        <fieldset class="full"><legend>Days I work</legend>${DOW.map((x, i) => `<label class="check inline"><input type="checkbox" name="wd" value="${i + 1}" ${wk.includes(i + 1) ? 'checked' : ''}> ${x}</label>`).join('')}</fieldset>
        <fieldset class="full"><legend>Campuses (leave all unchecked for any campus)</legend>${camps.map(c => `<label class="check inline"><input type="checkbox" name="cp" value="${c.id}" ${mine.includes(c.id) ? 'checked' : ''}> ${esc(c.name)}</label>`).join('')}</fieldset>
        <p class="full small muted">Jobs you can take: ${esc(list(p.kinds).join(', '))}${p.certified ? ' · certified teacher' : ''}. Messages say who they're from and never ask for a password. Reply STOP to any text to turn texts off.</p>
        <div class="full formactions"><button class="primary">Save</button></div></form>`);
    document.querySelector('#pf').addEventListener('submit', e => { e.preventDefault(); const f = e.target;
      act('sub_save_profile', { p_phone: f.phone.value, p_email: f.email.value, p_sms_ok: f.sms.checked, p_email_ok: f.em.checked,
        p_weekdays: [...f.querySelectorAll('[name=wd]:checked')].map(x => +x.value), p_campuses: [...f.querySelectorAll('[name=cp]:checked')].map(x => x.value) }, 'Saved'); });
  },
};

// ---------------------------------------------------------------- staff screens

export default {
  async 'My day'(ctx) {
    let d;
    try { d = await rpc('my_day'); } catch (e) { main().innerHTML = head('My day') + problem(e); return; }
    if (d.is_sub && !d.position) { location.hash = '#/campus/sub-jobs'; return; }
    const L = d.leave || {}, bal = list(L.balances), stubs = list(d.stubs), cal = d.calendar || {}, e = d.employee || {}, pay = d.pay || {};
    const tr = list(d.training), creds = list(d.credentials), abs = list(d.absences), caps = list(d.caps), Tm = d.time || {};
    const trDone = tr.filter(x => x.status === 'Complete').length, trBad = tr.filter(x => x.status === 'Overdue').length;
    const credBad = creds.filter(c => ['Expired', 'Critical'].includes(c.status)).length, credSoon = creds.filter(c => c.status === 'Expiring').length;
    const upcoming = abs.filter(a => a.ends >= todayIso() && ['Requested', 'Approved'].includes(a.status));
    const roles = list(d.roles), lens = roles.map(r => ROLE_WORDS[r]).filter(Boolean)[0];
    main().innerHTML = head(`${greet()}, ${esc(first(d.person?.name))}`,
      `${esc(d.position?.title || d.person?.title || '')}${d.campus && d.campus !== 'District office' ? ` · ${esc(d.campus)}` : ''}${d.supervisor ? ` · reports to ${esc(strip(d.supervisor))}` : ''}`,
      `<button class="primary" id="leave">Request leave</button><button class="ghost" id="wo">Work order</button><button class="ghost" id="tk">Tech ticket</button>`) +
      kpis([
        { label: 'Next payday', value: cal.next_pay ? day(cal.next_pay) : '—', sub: stubs[0] ? `Last check: ${money(stubs[0].net, true)} net` : '' },
        { label: 'Pay', value: pay.numbers?.contract_amount != null ? money(pay.numbers.contract_amount) : pay.numbers?.check_amount != null ? money(pay.numbers.check_amount, true) : '—',
          sub: pay.numbers?.contract_amount != null ? `this year · ${money(pay.numbers.check_amount, true)} per check` : e.pay_type || '' },
        { label: 'TRS service', value: e.trs_service_years != null ? `${+e.trs_service_years} years` : '—', sub: e.years_here != null ? `${e.years_here} years with the district${from(d, 'pay') ? '' : ''}` : '' },
        { label: 'Required training', value: tr.length ? `${trDone} of ${tr.length}` : '—', sub: trBad ? `${trBad} overdue` : tr.length ? 'done this year' : '', tone: trBad ? 'bad' : tr.length && trDone === tr.length ? 'ok' : '' },
        { label: 'Certificates', value: creds.length || '—', sub: credBad ? `${credBad} need renewal` : credSoon ? `${credSoon} ending soon` : creds.length ? 'current' : '', tone: credBad ? 'bad' : credSoon ? 'warn' : '' }]) +
      (d.leader ? leaderPanel(d.leader, ctx?.menu) : '') +
      (d.clock ? card('Time clock', clockCard(Tm) + '<p><a class="small" href="#/campus/my-hr">Timesheets, extra duty and comp time</a></p>') : '') +
      `<div class="cols">` +
      card('My absences', `${table(upcoming.length ? upcoming : abs.slice(0, 4), [{ h: 'When', html: a => `${span(a.starts, a.ends)}${a.portion !== 'Full day' ? `<div class="small">${esc(a.portion)}</div>` : ''}` },
          { h: 'Leave', v: a => a.leave || '' }, { h: '', html: a => pill(a.status, ABS_TONE[a.status]) },
          { h: 'Sub', html: a => a.needs_sub ? subPill(a.sub) || '<span class="small muted">posts on approval</span>' : '' }], { empty: 'Nothing coming up.', search: false })}
        <p><button class="primary sm" id="leave2">Request leave</button> <a class="small" href="#/campus/absences">All my absences</a></p>`) +
      card('My leave', `${bal.length ? kpis(bal.map(b => ({ label: b.name, value: +b.balance || 0, sub: `${+b.used_this_year || 0} used this year` }))) : '<p class="muted">No leave granted yet this year.</p>'}
        <p class="small muted">State personal leave carries over (TEC 22.003). ${from(d, 'leave')}</p>`) + `</div>` +
      `<div class="cols">` +
      card('Paychecks', `${table(stubs, [{ h: 'Payday', v: s => day(s.pay_date) }, { h: 'Gross', num: true, v: s => money(s.gross, true) }, { h: 'Net', num: true, v: s => money(s.net, true) },
          { h: '', html: s => `<button class="ghost sm" data-stub="${s.id}">Deductions</button>` }], { empty: 'No paychecks loaded yet. They come from the payroll system.', search: false })}
        <p class="small muted">${from(d, 'pay') || 'Loaded from payroll after each pay run.'} <a href="#/campus/my-hr">How my pay is figured</a></p>`) +
      card('Required training', table(tr, [{ h: 'Training', html: x => `${esc(x.title)}<div class="small muted">${esc(x.basis || '')}</div>` },
          { h: 'Due', v: x => x.status === 'Complete' ? `Done ${day(x.completed_on)}` : day(x.due) }, { h: '', html: x => pill(x.status, TRAIN_TONE[x.status]) }],
        { empty: 'No required training set up.', search: false }) + '<p><a href="#/campus/my-courses">My courses</a></p>') + `</div>` +
      card('My certificates and licenses', table(creds, [{ h: 'Credential', k: 'credential' }, { h: 'Number', v: c => c.number || '' }, { h: 'Expires', v: c => c.expires ? day(c.expires) : 'Doesn\'t expire' },
        { h: '', html: c => pill(c.status || 'Current', ['Expired', 'Critical'].includes(c.status) ? 'bad' : c.status === 'Expiring' ? 'warn' : 'ok') }], { empty: 'None on file.', search: false })) +
      (list(d.favorites).length ? card('My favorite subs', `<p class="small muted">Your favorites get the first look at your sub jobs before they go to every sub.</p>
        <p>${list(d.favorites).map(f => `<span class="chip">${esc(strip(f.name))} <button class="linkbtn" data-unfav="${f.id}" aria-label="Remove ${esc(strip(f.name))}">×</button></span>`).join(' ')}</p>`) : '') +
      `<p class="small muted">${lens ? `This page is set up for ${esc(lens)} staff. ` : ''}Pay, leave and training may come from the district's payroll and training systems; the source is shown where it applies.</p>`;
    bind('#leave', 'click', () => requestLeave(d)); bind('#leave2', 'click', () => requestLeave(d));
    if (d.clock) bindClock(Tm);
    bind('[data-stub]', 'click', (ev, b) => stubDialog(stubs.find(s => s.id === b.dataset.stub)));
    bind('[data-unfav]', 'click', (ev, b) => act('sub_favorite', { p_sub: b.dataset.unfav, p_scope: 'me', p_on: false }, 'Removed from your favorites'));
    bind('#wo', 'click', () => quickWorkOrder(d));
    bind('#tk', 'click', () => quickTicket(d));
    if (d.leader?.may_approve && list(d.leader.pending).length) { /* approvals live on the Absences screen */ }
    void caps; void ctx;
  },

  // What I asked Maintenance for: updates, replies, reopening (0360)
  async 'My requests'() {
    const { requestsScreen } = await import('../wo-job.js');
    await requestsScreen(async () => { let d; try { d = await rpc('my_day'); } catch (e) { toast(e.message, 'bad'); return; } quickWorkOrder(d); });
  },

  async Absences(ctx) {
    let d = {}, ov = null, rows = [];
    try { d = await rpc('my_day'); } catch (e) { main().innerHTML = head('Absences') + problem(e); return; }
    const caps = list(d.caps), leader = caps.includes('campus.absence.view');
    ov = d.leader;
    const f = todayIso(), t = addDays(f, 14);
    if (leader) rows = list((await unlessRefused(rpc('campus_absences', { p_from: addDays(f, -7), p_to: t }), {})).rows);
    const mine = list(d.absences), pend = list(ov?.pending), pat = list(ov?.patterns);
    let staff = null;
    if (caps.includes('campus.absence.enter')) { const s = await part(rpc('campus_staff_list')); staff = s.v ? list(s.v.rows).filter(x => x.id !== d.person?.id) : null; }
    main().innerHTML = head('Absences', leader ? 'Requests waiting for you, who is out, and patterns worth a conversation. Leave that protects the job (FMLA, assault leave, jury duty, military) never counts toward a pattern.' : 'Your absences and their subs.',
      `<button class="primary" id="ask">Request leave</button>${staff ? '<button class="ghost" id="enter">Enter for staff</button>' : ''}`) +
      (leader && ov?.may_approve ? card(`Waiting for your approval (${pend.length})`, approvalsTable(pend)) : '') +
      (leader ? card('Who is out, last week through the next two weeks', table(rows, [{ h: 'Who', html: a => `<b>${esc(strip(a.name))}</b><div class="small muted">${esc(a.title || '')}</div>` },
          { h: 'When', html: a => `${span(a.starts, a.ends)}${a.portion !== 'Full day' ? `<div class="small">${esc(a.portion)}</div>` : ''}` },
          { h: 'Leave', html: a => `${esc(a.leave || '')}<div class="small muted">${days(a.workdays)}</div>` }, { h: 'Status', html: a => pill(a.status, ABS_TONE[a.status]) },
          { h: 'Sub', html: a => a.needs_sub ? subPill(a.sub) || '<span class="small muted">posts on approval</span>' : '<span class="small muted">none needed</span>' }], { empty: 'No absences in these dates.' })) : '') +
      (leader ? card('Patterns this school year', `${table(pat, [{ h: 'Staff member', html: x => `<b>${esc(strip(x.name))}</b><div class="small muted">${esc(x.title || '')}</div>` },
          { h: 'Days', num: true, v: x => +x.days }, { h: 'Absences', num: true, v: x => x.absences },
          { h: 'Next to a weekend', html: x => +x.mon_fri / +x.absences >= 0.5 ? pill(`${x.mon_fri} of ${x.absences}`, 'warn') : `${x.mon_fri} of ${x.absences}` },
          { h: 'Unpaid', num: true, v: x => +x.unpaid || '' }], { empty: 'No patterns: no one has three or more absences this year.', search: false })}
          <p class="small muted">A pattern is a reason to check in, not a finding. Before any action, talk with HR about leave the person may be entitled to (FMLA, 29 U.S.C. 2612; ADA). Human Resources handles progressive discipline, under Employee relations.</p>`) : '') +
      card('My absences', table(mine, [{ h: 'When', html: a => `${span(a.starts, a.ends)}${a.portion !== 'Full day' ? `<div class="small">${esc(a.portion)}</div>` : ''}` },
        { h: 'Leave', v: a => a.leave || '' }, { h: 'Counts as', num: true, v: a => days(a.workdays) }, { h: '', html: a => pill(a.status, ABS_TONE[a.status]) },
        { h: 'Sub', html: a => a.needs_sub ? subPill(a.sub) || '<span class="small muted">posts on approval</span>' : '' },
        { h: '', html: a => a.status === 'Requested' || (a.status === 'Approved' && a.starts > todayIso()) ? `<button class="ghost sm" data-wd="${a.id}">Withdraw</button>` : '' }], { empty: 'No absences in the last 90 days.' }));
    bindApprovals();
    bind('#ask', 'click', () => requestLeave(d));
    bind('#enter', 'click', () => requestLeave(d, null, staff));
    bind('[data-wd]', 'click', (e, b) => formDialog('Withdraw the absence', [{ name: 'n', label: 'Note (optional)', full: true }], 'Withdraw',
      f => act('withdraw_absence', { p_id: b.dataset.wd, p_note: f.n || null }, 'Withdrawn. Any sub job was cancelled and the sub was told.')));
    void ctx;
  },

  async Subs(ctx) {
    // With Human Resource off, whoever sets up leave here keeps the substitute list too (0520)
    if (!stackOn('hr') && (await rpc('my_capabilities', { p_app: 'campus' }).catch(() => [])).includes('campus.desk.manage')) return hrSubstitutesPage(ctx);
    main().innerHTML = head('Sub jobs', 'Every sub job for your campus. Jobs go out by email, and as a phone notice to subs who turned those on: favorites first, then everyone else in groups until someone takes it. If a job is still open close to the day, call down the list: eligible subs, with phone numbers, favorites first.') + '<div id="sdays"></div><div id="board"></div>';
    await Promise.all([subDays(document.querySelector('#sdays')), fillBoard(document.querySelector('#board'))]);
  },

  async Staff() {
    let r;
    try { r = await rpc('campus_staff_list'); } catch (e) { main().innerHTML = head('Campus staff') + problem(e); return; }
    const rows = list(r.rows);
    main().innerHTML = head('Campus staff', 'Everyone assigned to a position at your campus, with who is out today.') +
      kpis([{ label: 'Staff', value: rows.length }, { label: 'Out today', value: rows.filter(x => x.out).length }]) +
      card('', table(rows, [{ h: 'Name', html: x => `<b>${esc(strip(x.name))}</b>${x.email ? `<div class="small"><a href="mailto:${esc(x.email)}">${esc(x.email)}</a></div>` : ''}` },
        { h: 'Position', v: x => x.title }, { h: 'Campus', v: x => x.campus }, { h: 'Campus role', v: x => list(x.roles).join(', ') }, { h: 'Today', html: x => x.out ? pill('Out', 'warn') : pill('In', 'ok') }], { empty: 'No one is placed at your campus yet. Load Positions, then Employees already on staff.' }));
  },

  async Access(ctx) {
    const unit = (ctx.me.roles || []).find(r => /^campus_/.test(r.department) && r.department !== 'campus_services')?.department;
    main().innerHTML = head('Campus access', 'What each person on your campus can do here. A campus role gives a set of permissions; you can allow or block single permissions for one person. Your district admin sets the defaults for each role.') +
      card('', '<div id="acc"></div>');
    await accessPanel(document.querySelector('#acc'), { app: 'campus', department: unit || null, all: !unit, me: ctx.me });
  },

  // Help for every employee (0358, 0359), in app/staff-help.js
  'My tickets': myTicketsPage(async () => { try { await quickTicket(await rpc('my_day')); } catch (e) { toast(e.message, 'bad'); } }),
  'How-to guides': guidesPage,
  Directory: directoryPage,
  // Forms a department makes, and the ones sent to you (0376), loaded when the screen is opened
  Forms: async ctx => (await import('../forms.js')).formsPage(ctx),
  ...subPages,
};

// ---------------------------------------------------------------- quick work order and tech ticket from My day
async function campusRecords() {
  return (await sel('records', 'id,kind,key,name,data', q => q.eq('kind', 'location'))).filter(r => r.data?.lat).sort((a, b) => a.name.localeCompare(b.name));
}
async function quickWorkOrder(d) {
  const locs = await campusRecords(), mine = locs.find(l => l.id === d.campus_id);
  const cats = (await sel('settings', 'value', q => q.eq('key', 'wo_categories')))[0]?.value || ['HVAC', 'Electrical', 'Plumbing', 'General'];
  formDialog('Work order for Maintenance', [
    { name: 't', label: 'What\'s wrong', required: true, full: true, placeholder: 'Room 118 is too warm' },
    { name: 'l', label: 'Campus', type: 'select', value: mine?.key, options: locs.map(l => ({ value: l.key, label: strip(l.name.replace(' (demo)', '')) })) },
    { name: 'room', label: 'Room or area', required: true }, { name: 'c', label: 'Kind of problem', type: 'select', options: cats },
    { name: 'p', label: 'How urgent', type: 'select', value: 'Medium', options: ['Low', 'Medium', 'High', 'Emergency'] }, { name: 'dt', label: 'Details', type: 'textarea', full: true }],
    'Send to Maintenance', f => act('create_work_order', { p_title: f.t, p_detail: f.dt || null, p_location_key: f.l, p_asset_key: null, p_priority: f.p,
      p_requested_by: strip(d.person?.name), p_channel: 'Web form', p_assign_to: null, p_category: f.c, p_room: f.room, p_client_ref: crypto.randomUUID(), p_estimated_cost: null },
    r => `${r.id || 'Work order'} sent to Maintenance. You'll hear as it moves, in the app and by email.`),
    'Emergency means a safety problem: water, gas, power, a broken lock on an outside door. Maintenance sets the response time from how urgent it is.');
  offerGuides('work_orders');
}
async function quickTicket(d) {
  const locs = await campusRecords(), mine = locs.find(l => l.id === d.campus_id);
  const cats = (await sel('settings', 'value', q => q.eq('key', 'it_categories')))[0]?.value || ['Device', 'Network', 'Account and access', 'Software', 'Classroom AV', 'Printing'];
  formDialog('Tech ticket for IT', [
    { name: 't', label: 'What\'s wrong', required: true, full: true, placeholder: 'Projector in Room 104 won\'t turn on' },
    { name: 'l', label: 'Campus', type: 'select', value: mine?.key, options: locs.map(l => ({ value: l.key, label: strip(l.name.replace(' (demo)', '')) })) },
    { name: 'room', label: 'Room or area' }, { name: 'c', label: 'Kind of problem', type: 'select', options: cats },
    { name: 'p', label: 'How urgent', type: 'select', value: 'Medium', options: ['Low', 'Medium', 'High', 'Critical'] }, { name: 'dt', label: 'Details', type: 'textarea', full: true }, photoField],
    'Send to IT', async f => withPhoto(await act('create_it_ticket', { p_title: f.t, p_detail: f.dt || null, p_category: f.c, p_priority: f.p, p_location_key: f.l, p_room: f.room || null,
      p_device_key: null, p_requester: null, p_channel: 'Web form', p_assign_to: null }, r => `${r.id} opened with IT. It is under My tickets.`), f.photo),
    'Never put a password in a ticket. For a locked account, choose "Account and access".');
  offerGuides('technology');
}

// ---------------------------------------------------------------- HR stack: the substitute pool
export async function hrSubstitutesPage(ctx) {
  let r;
  try { r = await rpc('hr_subs'); } catch (e) { main().innerHTML = head('Substitutes') + problem(e); return; }
  const subs = list(r.subs), fr = r.fill_rate || {};
  const rate = fr.jobs ? Math.round(fr.filled / fr.jobs * 100) : null;
  main().innerHTML = head('Substitutes', 'The substitute pool and every sub job in the district. Subs sign in with their email and get offers by email, and by a phone notice if they turned those on; the first to accept gets the job. Load a whole roster from Import.',
    '<button class="primary" id="addsub">Add a substitute</button><a class="btn ghost" href="#/' + (ctx?.stack === 'campus' ? 'campus' : 'hr') + '/import">Import a roster</a>') +
    kpis([{ label: 'Active subs', value: subs.filter(s => s.status === 'Active').length }, { label: 'Fill rate, last 30 days', value: rate == null ? '—' : `${rate}%`, sub: `${fr.filled || 0} of ${fr.jobs || 0} jobs`, tone: rate == null ? '' : rate >= 90 ? 'ok' : rate >= 75 ? 'warn' : 'bad' },
      { label: 'Booked ahead', value: subs.reduce((n, s) => n + (+s.booked || 0), 0) }, { label: 'Texts on', value: subs.filter(s => s.sms_ok && s.phone).length, sub: 'of ' + subs.length }]) +
    '<div id="sdays"></div>' +
    card('Pool', table(subs, [{ h: 'Substitute', html: s => `<b>${esc(strip(s.name))}</b><div class="small muted">${esc(s.email || '')}</div>` }, { h: 'Phone', html: s => tel(s.phone) },
      { h: 'Can take', html: s => `${esc(list(s.kinds).join(', '))}${s.certified ? '<div class="small muted">certified teacher</div>' : ''}` },
      { h: 'Cleared', html: s => `${s.cleared_on ? day(s.cleared_on) : 'Not on file'}${s.hold ? `<div>${pill('No offers yet', 'bad')}</div><div class="small muted">${esc(s.hold)}</div>` : ''}` }, { h: 'Jobs, last 12 months', num: true, v: s => s.jobs_this_year },
      { h: 'Last worked', v: s => s.last_worked ? day(s.last_worked) : '' }, { h: '', html: s => pill(s.status, s.status === 'Active' ? 'ok' : s.status === 'Do not use' ? 'bad' : '') },
      { h: '', html: s => `<button class="ghost sm" data-edit="${s.id}">Edit</button>` }], { empty: 'No substitutes yet. Load the Substitutes sheet, or add one person.' })) +
    card('Every sub job', '<div id="board"></div>');
  const form = (s = {}) => formDialog(s.id ? `Edit ${strip(s.name)}` : 'Add a substitute', [
    { name: 'e', label: 'Email (they sign in with it)', type: 'email', required: true, value: s.email || '' }, { name: 'n', label: 'Full name', required: true, value: strip(s.name || '') },
    { name: 'p', label: 'Mobile phone', value: s.phone || '' }, { name: 'c', label: 'Texas teaching certificate', type: 'select', value: s.certified ? 'yes' : 'no', options: [{ value: 'no', label: 'No' }, { value: 'yes', label: 'Yes' }] },
    { name: 'k', label: 'Jobs they can take (separate with commas)', full: true, value: list(s.kinds).join(', ') || 'Teacher',
      help: 'Teacher, Special education teacher, Instructional aide, Custodian, Cafeteria, Office, Nurse, Bus driver' },
    { name: 'd', label: 'Fingerprint clearance date (TEC 22.0834)', type: 'date', value: s.cleared_on || '' },
    { name: 's', label: 'Status', type: 'select', value: s.status || 'Active', options: ['Active', 'Inactive', 'Do not use'] }, { name: 'sn', label: 'Status note', full: true }],
    'Save', f => act('save_substitute', { p_email: f.e, p_full_name: f.n, p_phone: f.p || null, p_kinds: f.k.split(',').map(x => x.trim()).filter(Boolean),
      p_certified: f.c === 'yes', p_status: f.s, p_cleared_on: f.d || null, p_employee_id: null, p_status_note: f.sn || null }, r => r.note || 'Saved'),
    'A sub must have a cleared fingerprint check before working with students (TEC 22.0834). No job is offered until the date is on file, and it has to be on or before the job\'s first day. "Do not use" stops all offers; the reason stays with the record.');
  bind('#addsub', 'click', () => form());
  bind('[data-edit]', 'click', (e, b) => form(subs.find(s => s.id === b.dataset.edit)));
  await Promise.all([subDays(document.querySelector('#sdays')), fillBoard(document.querySelector('#board'), { scopeLabel: 'All campuses' })]);
}

// ---------------------------------------------------------------- the link in a sub's email (no sign-in)
export async function acceptRoute(token, { logo, themeBtn }) {
  document.body.className = 'public';
  const app = document.getElementById('app');
  const shell = inner => `<div class="acceptwrap"><header class="acchead"><span class="logo">${logo()}</span>${themeBtn}</header>${inner}
    <p class="small muted acfoot">This page came from a job offer sent to you. It never asks for a password. If you didn't expect it, ignore it.</p></div>`;
  let v;
  try { v = await rpc('sub_offer_view', { p_token: token }); }
  catch (e) { app.innerHTML = shell(`<h1>This link doesn't work</h1>${problem(e)}`); return; }
  const j = v.job || {};
  const facts = `<dl class="facts"><dt>Where</dt><dd>${esc(j.campus)}${j.address ? `<br><span class="small muted">${esc(j.address)}</span>` : ''}</dd>
    <dt>When</dt><dd>${span(j.starts, j.ends)}<br>${esc(j.start_time)} to ${esc(j.end_time)}${j.portion !== 'Full day' ? ` (${esc(String(j.portion).toLowerCase())})` : ''}</dd>
    <dt>Job</dt><dd>${esc(j.title)}${j.covering ? `<br><span class="small muted">Covering for ${esc(j.covering)}</span>` : ''}</dd>
    ${j.pay != null ? `<dt>Pay</dt><dd><b>${money(j.pay, true)}</b> for the day</dd>` : ''}
    ${j.notes ? `<dt>Notes</dt><dd>${esc(j.notes)}</dd>` : ''}</dl>`;
  let body;
  if (v.mine) body = `<h1>You have this job</h1><div class="okbox">Confirmation <b>${esc(v.confirm_code)}</b>. Check in at the front office.</div>${facts}`;
  else if (v.status === 'Filled') body = `<h1>This job was taken</h1><p>Another sub accepted it first. You'll get the next one by email; sign in to see every open job.</p>${facts}`;
  else if (v.status !== 'Open') body = `<h1>This job is closed</h1><p>The campus ${v.status === 'Cancelled' || v.status === 'No sub needed' ? 'no longer needs a sub' : 'closed it'}.</p>${facts}`;
  else if (v.why_not) body = `<h1>You can't take this job</h1><div class="notice">${esc(v.why_not)}</div>${facts}`;
  else body = `<h1>${esc(first(v.sub))}, want this job?</h1>${v.favorites_until ? `<p class="small">The campus's favorite subs get first look until ${new Date(v.favorites_until).toLocaleTimeString('en-US', { timeZone: zone.tz, hour: 'numeric', minute: '2-digit' })}.</p>` : ''}
    ${facts}<p class="accbtns"><button class="primary big" id="yes">Accept the job</button> <button class="ghost big" id="no">Not this one</button></p>
    <p class="small muted">The first sub to accept gets it.</p>`;
  app.innerHTML = shell(`<div class="eyebrow">${esc(v.district || 'Sub job')} · ${esc(j.job_no)}</div>${body}
    ${v.texts_on ? '<p class="small"><button class="linkbtn" id="stop">Stop job texts</button></p>' : ''}`);
  const respond = async action => {
    try { const r = await rpc('sub_offer_respond', { p_token: token, p_action: action });
      if (action === 'accept') { app.querySelector('h1').textContent = 'It\'s yours'; app.querySelector('.accbtns').outerHTML = `<div class="okbox">Confirmation <b>${esc(r.confirm_code)}</b>. We sent it to you by email. Check in at the front office.</div>`; }
      else toast(r.note || 'Done', 'ok');
      if (action === 'decline') app.querySelector('.accbtns')?.remove();
      if (action === 'stop_texts') app.querySelector('#stop')?.remove();
    } catch (e) { toast(e.message, 'bad'); if (/first|taken/i.test(e.message)) acceptRoute(token, { logo, themeBtn }); }
  };
  app.querySelector('#yes')?.addEventListener('click', e => { const b = e.target; b.disabled = true; respond('accept').finally(() => { b.disabled = false; }); });
  app.querySelector('#no')?.addEventListener('click', () => respond('decline'));
  app.querySelector('#stop')?.addEventListener('click', () => respond('stop_texts'));
}

// ---------------------------------------------------------------- Core › Integrations
export async function integrationsPage() {
  let s;
  try { s = await rpc('integrations_state'); } catch (e) { main().innerHTML = head('Integrations') + problem(e); return; }
  const doms = list(s.domains), cons = list(s.connectors), set = list(s.settings), runs = list(s.runs);
  const of = id => set.find(x => x.domain === id), cname = id => cons.find(c => c.id === id)?.name || id;
  const MODE = { native: 'K12 Stack is the record', read: 'Read from', two_way: 'Two-way' };
  main().innerHTML = head('Integrations', 'For each kind of data, choose where the record lives. Start with K12 Stack as a front end for the systems you have, and move one area at a time when you\'re ready. Credentials are stored as server secrets, never in these settings.') +
    `<div class="cols">${card('K12 Stack is the record', '<p class="small">Entered and kept here. Other systems can still export it.</p>')}
      ${card('Read from', '<p class="small">Your existing system stays the record. K12 Stack pulls it on a schedule and shows it; staff change it there.</p>')}
      ${card('Two-way', '<p class="small">Changes made here are written back, so staff can work in K12 Stack while the old system stays in sync.</p>')}</div>` +
    card('Where each kind of data lives', table(doms, [{ h: 'Data', html: x => `<b>${esc(x.label)}</b>` },
      { h: 'Record lives in', html: x => of(x.id) ? esc(cname(of(x.id).connector)) : 'K12 Stack' },
      { h: 'Mode', html: x => pill(MODE[of(x.id)?.mode || 'native'], of(x.id) ? 'warn' : 'ok') },
      { h: 'Schedule', v: x => of(x.id) ? of(x.id).schedule : '' }, { h: 'Status', v: x => of(x.id) ? `${of(x.id).status}${of(x.id).last_run ? ` · ${when(of(x.id).last_run)}` : ''}` : '' },
      { h: '', html: x => s.architect ? `<button class="ghost sm" data-dom="${x.id}">Change</button>` : '' }], { search: false })) +
    card('Systems K12 Stack can connect to', table(cons, [{ h: 'System', html: c => `<b>${esc(c.name)}</b>${c.note ? `<div class="small muted">${esc(c.note)}</div>` : ''}` },
      { h: 'Kind', v: c => c.kind }, { h: 'Holds', v: c => list(c.domains).join(', ') }, { h: 'How', v: c => list(c.methods).map(m => ({ api: 'API', sftp_csv: 'SFTP file', ed_fi: 'Ed-Fi', oneroster: 'OneRoster', manual_csv: 'Spreadsheet' }[m] || m)).join(', ') }])) +
    card('Sync log', table(runs, [{ h: 'Started', v: r => when(r.started_at) }, { h: 'Data', v: r => r.domain }, { h: 'System', v: r => cname(r.connector) },
      { h: 'Direction', v: r => r.direction === 'in' ? 'In' : 'Out' }, { h: 'Rows', num: true, v: r => r.direction === 'in' ? r.rows_in : r.rows_out },
      { h: 'Problems', num: true, v: r => r.errors || '' }, { h: '', html: r => pill(r.status, r.status === 'Done' ? 'ok' : r.status === 'Failed' ? 'bad' : 'warn') }],
      { empty: 'No syncs yet. Until a connector runs, load files from Import; every row goes through the same rules as the screens.' })) +
    await aiKeyCard() + await syncPanel(s.architect);
  wireSync(); wireAiKey();
  bind('[data-dom]', 'click', (e, b) => {
    const dom = doms.find(x => x.id === b.dataset.dom), cur = of(dom.id) || {};
    const fits = cons.filter(c => list(c.domains).includes(dom.id));
    formDialog(`Where ${dom.label.toLowerCase()} live`, [
      { name: 'm', label: 'Mode', type: 'select', value: cur.mode || 'native', options: Object.entries(MODE).map(([value, label]) => ({ value, label })) },
      { name: 'c', label: 'System', type: 'select', value: cur.connector, blank: '(K12 Stack)', options: fits.map(c => ({ value: c.id, label: c.name })) },
      { name: 's', label: 'How often', type: 'select', value: cur.schedule || 'nightly', options: ['manual', 'hourly', 'nightly', 'weekly'] },
      { name: 'u', label: 'Address of the system (no passwords)', full: true, value: cur.config?.base_url || '', placeholder: 'https://skyward.district.example' },
      { name: 'k', label: 'Name of the server secret that holds the credential', full: true, value: cur.secret_name || '', placeholder: 'SKYWARD_API' }],
      'Save', f => act('set_integration', { p_domain: dom.id, p_connector: f.c || null, p_mode: f.m, p_schedule: f.s, p_config: f.u ? { base_url: f.u } : {}, p_secret_name: f.k || null }, 'Saved'),
      'Only the System Architect connects outside systems. Every sync is logged here; every row goes through the same rules as the screens.');
  });
}

// ---------------------------------------------------------------- Core › Integrations: the district's AI key (0229)
// Each district brings its own key (rule R7). The same calls as the phone's Settings: anyone on staff sees whether a key
// is set and whose model; only a chief, the CTO, the privacy officer or the Superintendent saves or removes it. The key
// is sent once, stored encrypted, and never shown again.
let aiKey = null;
async function aiKeyCard() {
  const got = await part(rpc('ai_district_key_status')); aiKey = got.v; if (got.e) return card("The district's AI key", problem(got.e));
  if (!aiKey) return '';
  const k = aiKey, who = { anthropic: 'Anthropic (Claude)', openai: 'OpenAI (ChatGPT)' };
  const now = k.has_key ? `<p><b>${esc(who[k.provider] || k.provider)}</b>, model ${esc(k.model || '')}, key ending ${esc(k.last4 || '')}. Set ${esc(when(k.set_at))}${k.used_at ? `; last used ${esc(when(k.used_at))}` : ''}.</p>`
    : '<p>No key is set, so help on a work order uses no outside model. Personal information is filtered out of anything sent, as always.</p>';
  const btns = k.may_set ? `<p><button class="primary sm" id="aikeyset">${k.has_key ? 'Replace the key' : 'Set the key'}</button>${k.has_key ? ' <button class="ghost sm" id="aikeyrm">Remove the key</button>' : ''}</p>`
    : '<p class="small muted">A chief, the CTO, the privacy officer or the Superintendent sets the key.</p>';
  return card("The district's AI key", now + `<p class="small muted">${esc(k.says || '')}</p>` + btns);
}
function wireAiKey() {
  bind('#aikeyset', 'click', () => formDialog("Set the district's AI key", [
    { name: 'p', label: 'Provider', type: 'select', value: aiKey?.provider || 'anthropic', options: [{ value: 'anthropic', label: 'Anthropic (Claude)' }, { value: 'openai', label: 'OpenAI (ChatGPT)' }] },
    { name: 'm', label: 'Model, as the provider spells it', required: true, value: aiKey?.model || '' },
    { name: 'k', label: 'API key', type: 'password', required: true, full: true }],
    'Save', f => act('ai_district_key_save', { p_provider: f.p, p_model: f.m, p_key: f.k }, 'Saved. The key is stored encrypted and is not shown again.'),
    "The district's own key, from its own account with the provider. It is used only for help on a work order, under the district's AI policy."));
  bind('#aikeyrm', 'click', () => { if (confirm("Remove the district's AI key? Help on a work order stops using an outside model until a key is set again.")) act('ai_district_key_remove', {}, 'Removed'); });
}

// ---------------------------------------------------------------- Core › Integrations: the sync engine (Wave 1, ID-04 to ID-06)
// A domain kept in another system is read-only on its own screens. A run is previewed, then a person applies it; the
// latest run can be undone. A feed in K12 Stack's own layout is a CSV with the columns key and name.
let syncState = null;
const csvRows = text => { const [h, ...lines] = text.trim().split(/\r?\n/); const cols = h.split(',').map(x => x.trim());
  return lines.filter(Boolean).map(l => Object.fromEntries(l.split(',').map((v, i) => [cols[i], v.trim()]))); };
async function syncPanel(architect) {
  const got = await part(rpc('sync_overview')); syncState = got.v; if (got.e) return card('Records kept in another system', problem(got.e));
  const doms = list(syncState?.domains);
  if (!doms.length) return '';
  syncState.architect = architect;
  return card('Syncs you can review', table(doms, [{ h: 'Data', html: d => `<b>${esc(d.label)}</b><div class="small muted">${esc(d.kept_in || 'Kept in K12 Stack.')}</div>` },
    { h: 'Applies on its own', html: d => d.auto_apply ? pill(`Yes, up to ${d.end_limit_percent}% ended`, 'warn') : pill('No, a person reviews') },
    { h: 'Waiting', num: true, v: d => d.waiting }, { h: 'Conflicts', num: true, html: d => d.conflicts ? pill(String(d.conflicts), 'bad') : '0' },
    { h: '', html: d => architect && d.mode !== 'native' ? `<button class="sm" data-feed="${esc(d.domain)}">Load a feed</button> <button class="ghost sm" data-rules="${esc(d.domain)}">Rules</button>` : '' }], { search: false }) +
    table(doms.flatMap(d => list(d.runs).map(r => ({ ...r, label: d.label }))), [{ h: 'Run', v: r => `${r.label} · ${when(r.started_at)}` }, { h: 'Rows', num: true, v: r => r.rows_in ?? '' },
      { h: 'What it does', v: r => Object.entries(r.counts || {}).map(([k, n]) => `${n} ${k}`).join(', ') }, { h: '', html: r => pill(r.status, r.status === 'Applied' ? 'ok' : r.status === 'Failed' ? 'bad' : 'warn') + (r.over_limit ? ' ' + pill('Over the end limit', 'bad') : '') },
      { h: '', html: r => !architect ? '' : r.status === 'Preview' ? `<button class="sm primary" data-apply="${r.id}" data-over="${r.over_limit ? 1 : 0}">Apply</button>` : r.status === 'Applied' ? `<button class="ghost sm" data-undo="${r.id}">Undo</button>` : '' }],
      { search: false, empty: 'No runs yet.' }) +
    (architect ? '<p class="small"><button class="sm" id="pullroster">Pull rosters now (ClassLink or Clever)</button> Rosters are previewed with the same check as a OneRoster file, and applied by a person.</p>' : ''));
}
function wireSync() {
  bind('[data-feed]', 'click', (e, b) => formDialog('Load a feed', [{ name: 'f', label: 'CSV with columns key and name', type: 'file', required: true },
    { name: 'full', label: 'This is the whole list (anything missing is marked ended)', type: 'checkbox', value: true }], 'Preview',
    async f => { const text = await (f.f instanceof File ? f.f.text() : Promise.resolve(String(f.f || '')));
      const r = await act('preview_sync', { p_domain: b.dataset.feed, p_rows: csvRows(text), p_full: !!f.full }, x => `Preview: ${Object.entries(x.counts || {}).map(([k, n]) => `${n} ${k}`).join(', ')}`);
      if (r?.allowed) integrationsPage(); }));
  bind('[data-rules]', 'click', (e, b) => { const d = list(syncState.domains).find(x => x.domain === b.dataset.rules);
    formDialog('Sync rules', [{ name: 'auto', label: 'A scheduled run may apply without review', type: 'checkbox', value: d.auto_apply },
      { name: 'lim', label: 'But never if it would end more than this percent', type: 'number', value: d.end_limit_percent }], 'Save',
      f => act('save_sync_rules', { p_domain: d.domain, p_auto_apply: !!f.auto, p_end_limit: +f.lim }, 'Saved')); });
  bind('[data-apply]', 'click', async (e, b) => { const over = b.dataset.over === '1';
    if (over && !confirm('This run would end more records than the limit allows. Apply it anyway?')) return;
    await act('apply_sync', { p_run: b.dataset.apply, p_confirm_ends: over }, x => `Applied${x.conflicts ? `; ${x.conflicts} conflict(s) wait for you` : ''}`); integrationsPage(); });
  bind('[data-undo]', 'click', async (e, b) => { await act('undo_sync_run', { p_run: b.dataset.undo }, 'Undone'); integrationsPage(); });
  bind('#pullroster', 'click', () => formDialog('Pull rosters', [{ name: 'c', label: 'From', type: 'select', options: [{ value: 'classlink', label: 'ClassLink' }, { value: 'clever', label: 'Clever' }] }], 'Preview',
    async f => { try { const r = await callFunction('oneroster-pull', '/rosters', { connector: f.c });
      if (r.run && confirm(`Preview ready (${Object.entries(r.counts || {}).map(([k, n]) => `${n} ${k}`).join(', ')}). Apply it now?`)) await act('apply_roster_pull', { p_run: r.run }, 'Rosters applied');
    } catch (err) { toast(/Not connected|database/.test(err.message) ? 'Not connected in this demo.' : plainError(err), 'bad'); } }));
}
