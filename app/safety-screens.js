// Safety and Security Stack (0260 to 0263): what each screen says from an answer of the server. The server decides
// everything: who sees a campus, what is due, what a week's inspection counts for, when a report may close. This file
// only words it, and app/pages/safety.js only asks and binds. Design: docs/design/safety.md.
// Nothing here says a district meets the law. A screen shows what is recorded and the rule that asks for it, with the
// day that rule was read. A week with no inspection stays a week with no inspection; a reason can sit beside it.
// No screen names a student. Door registers and reports carry the district's "Security confidential" mark.
import { stackOn, esc, day, num, pill, table, card, kpis, head, tabs, checks } from './ui.js';

export const SAMPLE = pill('Sample data', 'warn');
export const TITLE = 'Safety and Security today';
const NOT_A_FINDING = 'This shows what is recorded and the rule that asks for it. It is not a finding that the district meets the law.';
const go = (view, text) => `<a href="#/safety/${view}">${esc(text)}</a>`;
const count = (n, one, many) => `${num(n || 0)} ${Number(n || 0) === 1 ? one : many}`;
const sum = (list, f) => list.reduce((a, x) => a + Number(f(x) || 0), 0);
const none = text => `<span class="muted">${esc(text)}</span>`;
const yesNo = (v, unknown = 'Not answered') => v === true ? pill('Yes', 'ok') : v === false ? pill('No') : pill(unknown, 'warn');
const btn = (attr, id, text, cls = '') => `<button ${cls ? `class="${cls}" ` : ''}data-${attr}="${esc(id ?? '')}">${esc(text)}</button>`;
const label = sample => sample ? ' ' + SAMPLE : '';

const STATE_TONE = { Overdue: 'bad', 'Due soon': 'warn', Done: 'ok', 'Fixed, awaiting re-check': 'warn', Closed: 'ok', Inspected: 'ok', 'Due this week': 'warn',
  'No inspection recorded': 'bad', 'Not during school hours': 'bad', Held: 'ok', Planned: '', Cancelled: '', 'Repair opened': '', Reported: 'warn' };
export const statePill = s => pill(s || 'Open', STATE_TONE[s] ?? '');

// The rule behind a duty: who says so, what it asks, and the day it was read at its source.
export const ruleLine = r => !r ? '' : `<p class="muted small"><b>${esc(r.standing || 'Source')}: ${esc(r.citation || '')}${r.cite ? ' (' + esc(r.cite) + ')' : ''}.</b> ${esc(r.asks || '')} ${
  r.read_on ? `Read ${esc(day(r.read_on))}.` : 'Not yet read at its source.'}${r.url ? ` <a href="${esc(r.url)}" target="_blank" rel="noopener">Source</a>` : ''}${
  r.confirm ? ` <i>Confirm first: ${esc(r.confirm)}</i>` : ''}</p>`;
export const stampLine = s => !s ? '' : `<p class="muted small">${pill(s.label || 'Security confidential', 'warn')} ${esc(s.says || '')}${s.counsel ? ' ' + esc(s.counsel) : ''}</p>`;
const ruleShort = r => !r ? '' : `<span class="muted small">${esc(r.citation || '')}${r.cite ? ' (' + esc(r.cite) + ')' : ''}</span>`;

// A campus picker: every screen that works one campus at a time starts with it.
export const campusPicker = (campuses, current, all = null) => campuses.length < 2 && !all ? '' :
  `<label class="small">Campus <select id="sscampus">${all ? `<option value="">${esc(all)}</option>` : ''}${
    campuses.map(c => `<option value="${esc(c.campus)}" ${c.campus === current ? 'selected' : ''}>${esc(c.name)}</option>`).join('')}</select></label>`;

// ------------------------------------------------------------------------------------------------ Today
// This week's door inspection in words.
export const weekSays = w => {
  if (!w) return 'No doors on the register yet';
  const who = w.by ? ` by ${w.by}` : '';
  if (w.state === 'Inspected') return `Inspected ${day(w.day)}${who}: ${count(w.checked, 'door', 'doors')}, ${Number(w.failed || 0) ? count(w.failed, 'problem', 'problems') : 'no problems'}`;
  if (w.state === 'Not during school hours') return `Walked ${day(w.day)}${who}, not during school hours. The rule asks for school hours, so this week has no inspection that counts`;
  if (w.state === 'Due this week') return 'Not recorded yet';
  return w.reason ? `No inspection recorded. Reason given: ${w.reason}` : 'No inspection recorded, and no reason given';
};
const itemRows = (items, withCampus) => table(items || [], [
  { h: 'Duty', html: i => `${esc(i.title || '')}<br>${ruleShort(i.rule)}` },
  ...(withCampus ? [{ h: 'Campus', v: i => i.campus_name || 'District' }] : []),
  { h: 'Due', v: i => day(i.due_on) },
  { h: 'State', html: i => statePill(i.state) },
  { h: 'Owner', v: i => i.owner_name || 'Nobody yet' }], { empty: 'Nothing open.', search: false });

// Later phases add their own lines to a campus card (app/safety-response.js); each takes the campus and returns lines.
export const todayExtra = [];
const campusCard = c => {
  const d = c.doors || {}, dr = c.drills || {}, cal = c.calendar || {}, w = d.week;
  const lines = [
    `<b>Door inspection this week:</b> ${statePill(w?.state || 'No doors yet')} ${esc(weekSays(d.doors ? w : null))}.`,
    Number(d.weeks_without || 0) ? `<b>${count(d.weeks_without, 'week', 'weeks')} with no inspection that counts</b> in the weeks shown on ${go('doors', 'Doors')}.` : '',
    Number(d.not_numbered || 0) ? `${count(d.not_numbered, 'door is', 'doors are')} not recorded as numbered inside and out.` : '',
    Number(d.open_reports || 0) ? `${count(d.open_reports, 'report', 'reports')} open${Number(d.to_recheck || 0) ? `, ${num(d.to_recheck)} fixed and waiting for a re-check${Number(d.recheck_late || 0) ? ` (${num(d.recheck_late)} late)` : ''}` : ''}.` : 'No open reports.',
    dr.next ? `<b>Next drill:</b> ${esc(dr.next.kind || '')} on ${esc(day(dr.next.day))}${dr.next.led_by ? ', led by ' + esc(dr.next.led_by) : ''}.` : 'No drill is planned.',
    Number(dr.to_log || 0) ? `${count(dr.to_log, 'planned drill has', 'planned drills have')} passed its day and is not logged.` : '',
    Number(dr.followups || 0) ? `${count(dr.followups, 'drill follow-up', 'drill follow-ups')} open.` : '', ...todayExtra.flatMap(f => f(c))].filter(Boolean);
  return card(c.name || 'Campus', `<p class="muted small">Principal: ${esc(c.principal || 'Not named')} · ${count(d.doors, 'exterior door', 'exterior doors')} on the register · ${
    num(cal.overdue || 0)} overdue, ${num(cal.due_soon || 0)} due soon, ${num(cal.done || 0)} done this year</p>${lines.map(l => `<p>${l}</p>`).join('')}${itemRows(cal.next, false)}`);
};

export function todayHtml(t, { sample = false } = {}) {
  if (!t) return head(TITLE, 'Your role has no campus or department duties here.') +
    `<div class="empty">Nothing here is yours to see. Anyone on staff can still say that a door or lock does not work on ${go('report-a-problem', 'Report a problem')}.</div>`;
  const cs = t.campuses || [], dist = t.district;
  const overdue = sum(cs, c => c.calendar?.overdue) + Number(dist?.overdue || 0), soon = sum(cs, c => c.calendar?.due_soon) + Number(dist?.due_soon || 0);
  const notYet = cs.filter(c => c.doors?.doors && c.doors?.week?.state !== 'Inspected').length;
  const recheck = sum(cs, c => c.doors?.to_recheck), late = sum(cs, c => c.doors?.recheck_late), toLog = sum(cs, c => c.drills?.to_log);
  return head(TITLE, `${esc(day(t.today))} · ${esc(t.year || '')} school year, ${esc(t.term || '')}.${label(sample)} ${NOT_A_FINDING}`,
      t.can?.calendar && !t.calendar_built ? '<button class="primary" id="ssbuild">Build this year\'s calendar</button>' : '') +
    (t.calendar_built ? '' : `<div class="empty">This school year has no calendar of duties yet.${t.can?.calendar ? ' Build it once each campus has a profile on ' + go('setup', 'Setup') + '.' : ' Safety and Security staff build it.'}</div>`) +
    kpis([{ label: 'Overdue duties', value: num(overdue), tone: overdue ? 'bad' : 'ok' }, { label: 'Due soon', value: num(soon), tone: soon ? 'warn' : '' },
      { label: 'Door inspection not recorded this week', value: num(notYet), sub: `of ${count(cs.length, 'campus', 'campuses')}`, tone: notYet ? 'warn' : 'ok' },
      { label: 'Repairs waiting for a re-check', value: num(recheck), sub: late ? `${num(late)} late` : '', tone: late ? 'bad' : recheck ? 'warn' : '' },
      { label: 'Planned drills not logged', value: num(toLog), tone: toLog ? 'warn' : '' }]) +
    (t.whole_district && Number(t.counsel_open || 0) ? `<p class="muted small">${count(t.counsel_open, 'counsel question is', 'counsel questions are')} on the design's default. The district's counsel has not confirmed ${
      Number(t.counsel_open) === 1 ? 'it' : 'them'}. See ${go('setup', 'Setup')}.</p>` : '') +
    (dist ? card('The district\'s own duties', `<p class="muted small">${num(dist.overdue || 0)} overdue, ${num(dist.due_soon || 0)} due soon, ${num(dist.open || 0)} open, ${num(dist.done || 0)} done. All of them are on ${go('calendar', 'Calendar')}.</p>${itemRows(dist.next, false)}`) : '') +
    (cs.length ? cs.map(campusCard).join('') : '<div class="empty">No campus is set up yet.</div>');
}

// ------------------------------------------------------------------------------------------------ Calendar
export function calendarHtml(c, { show = 'Open', campus = '', campuses = [], sample = false } = {}) {
  if (!c) return head('Calendar', 'Your role has no duties on the calendar.') + '<div class="empty">Nothing here is yours to see.</div>';
  const canDo = i => i.status === 'Open' && (i.campus ? true : c.can_complete_district);
  return head('Calendar', `Every duty the rules put on a date for the ${esc(c.year || '')} school year, with who owns it and what proves it was done.${label(sample)} ${NOT_A_FINDING}`,
      c.can_manage ? '<button id="ssbuild">Add what is missing for this year</button>' : '') +
    `<div class="actions">${campusPicker(campuses, campus, campuses.length > 1 ? 'Every campus and the district' : null)}</div>` + tabs(['Open', 'Done', 'All'], show) +
    table(c.items || [], [
      { h: 'Duty', html: i => `${esc(i.title || '')}<br>${ruleShort(i.rule)}` },
      { h: 'For', v: i => i.campus_name || 'District' },
      { h: 'Period', v: i => i.period || '' },
      { h: 'Due', v: i => day(i.due_on) },
      { h: 'State', html: i => statePill(i.state) },
      { h: 'Owner', v: i => i.owner_name || 'Nobody yet' },
      { h: 'What proves it', html: i => i.status === 'Done' ? `${esc(i.evidence || '')}<br><span class="muted small">${esc(day(i.done_on))}${i.done_by ? ', ' + esc(i.done_by) : ''}</span>`
          : i.status === 'Not applicable' ? `<span class="muted">Does not apply: ${esc(i.note || '')}</span>` : '' },
      { h: '', html: i => [canDo(i) ? btn('done', i.id, 'Mark done') : '', c.can_manage ? btn('item', i.id, 'Change') : ''].filter(Boolean).join(' ') }],
      { empty: show === 'Open' ? 'Nothing is open.' : 'Nothing here yet.' }) +
    '<p class="muted small">A drill, a maintenance check and other records in this stack close their own item when they are logged. Anything else is marked done with the day and what proves it.</p>';
}

// ------------------------------------------------------------------------------------------------ Doors
export const DOOR_TABS = ['Inspections', 'Register', 'Reports'];
const weekRow = (w, can) => ({ ...w, can });
export function inspectionsHtml(wk, walk) {
  if (!wk) return '<div class="empty">You do not see this campus\'s inspections.</div>';
  const now = (wk.weeks || [])[0], canWalk = !!wk.can?.inspect && walk && (walk.doors || []).length > 0;
  return ruleLine(wk.rule) +
    `<p><b>This week:</b> ${statePill(now?.state)} ${esc(weekSays(now))}. ${canWalk ? '<button class="primary" id="sswalk">Record a weekly inspection</button>' : ''} ${
      wk.can?.inspect ? '<button id="ssmaint">Record a maintenance check</button>' : ''}</p>` +
    (wk.can?.inspect && walk && !(walk.doors || []).length ? '<p class="muted">This campus has no exterior doors on its register yet. Add them on the Register tab first.</p>' : '') +
    table((wk.weeks || []).map(w => weekRow(w, wk.can?.note)), [
      { h: 'Week of', v: w => day(w.week) },
      { h: 'State', html: w => statePill(w.state) },
      { h: 'What is recorded', html: w => `${esc(weekSays(w))}${w.reason && w.noted_by ? `<br><span class="muted small">Reason written by ${esc(w.noted_by)}, ${esc(day(w.noted_on))}</span>` : ''}` },
      { h: 'Entered', v: w => w.entered ? day(w.entered) : '' },
      { h: '', html: w => [w.inspection ? btn('insp', w.inspection, 'Open') : '',
          w.can && (w.state === 'No inspection recorded' || w.state === 'Not during school hours') ? btn('weeknote', w.week, w.reason ? 'Change the reason' : 'Write the reason') : ''].filter(Boolean).join(' ') }],
      { empty: 'No weeks to show.', search: false }) +
    '<p class="muted small">A week is never filled in later. An inspection is entered within the days set in Settings, and a week without one keeps saying so, with the reason beside it.</p>' +
    card('Maintenance checks this year', ruleLine((walk?.rules || [])[1]) + table(wk.checks || [], [
      { h: 'Day', v: x => day(x.day) }, { h: 'By', v: x => x.by || '' }, { h: 'Checked', v: x => num(x.checked), num: true }, { h: 'Not working', v: x => num(x.failed), num: true },
      { h: '', html: x => btn('insp', x.id, 'Open') }], { empty: 'No maintenance check is recorded this school year.', search: false }));
}
export function registerHtml(r) {
  if (!r) return '<div class="empty">You do not see this campus\'s door register.</div>';
  const m = !!r.can?.manage;
  return stampLine(r.stamp) + (r.rules || []).slice(0, 2).map(ruleLine).join('') +
    `<p>${m ? '<button class="primary" data-door="">Add a door</button> ' : ''}<span class="muted small">A register can also be loaded from a spreadsheet on ${go('import', 'Import')}.</span></p>` +
    table(r.doors || [], [
      { h: 'Number', v: d => d.number || '' }, { h: 'Kind', v: d => d.kind || '' },
      { h: 'Where', html: d => `${esc(d.location || '')}${d.primary_entrance ? ' ' + pill('Primary entrance') : ''}${d.in_use === false ? ' ' + pill('Not in use') : ''}${d.note ? `<br><span class="muted small">${esc(d.note)}</span>` : ''}` },
      { h: 'Numbered outside', html: d => yesNo(d.numbered_outside) }, { h: 'Numbered inside', html: d => yesNo(d.numbered_inside) },
      { h: 'In the weekly walk', html: d => d.weekly ? 'Yes' : none('No') },
      { h: 'Last inspected', v: d => d.last_checked ? day(d.last_checked) : 'Never' },
      { h: 'Open reports', html: d => Number(d.open_reports || 0) ? pill(num(d.open_reports), 'warn') : none('None') },
      { h: '', html: d => m ? btn('door', d.id, 'Change') : '' }], { empty: 'No doors yet. Add each exterior door with the number painted on it.' }) +
    card('Who walks the weekly inspection', `<p class="muted small">The principal names them. Safety and Security staff can walk any campus.</p>${
      table(r.inspectors || [], [{ h: 'Name', v: i => i.name || '' }, { h: 'Named by', v: i => i.named_by || '' }, { h: 'Since', v: i => day(i.named_on) }],
        { empty: 'Nobody is named yet. Until someone is, the principal and assistant principals walk it.', search: false })}${m ? '<p><button id="ssinspectors">Name the inspectors</button></p>' : ''}`);
}
// What happens next to a report, in words. A report closes only after someone other than the fixer checks it again.
export const reportNext = d => d.status === 'Fixed, awaiting re-check'
    ? `Fixed ${day(d.fixed_on)}${d.fixed_by ? ' by ' + d.fixed_by : ''}. Waits for a re-check by someone else${d.recheck_due ? ', due ' + day(d.recheck_due) : ''}${d.recheck_late ? ' (late)' : ''}`
  : d.status === 'Repair opened' && stackOn('work_orders') ? `Work order ${d.work_order || ''} is open in Maintenance`
  : d.status === 'Reported' || d.status === 'Repair opened' ? (d.needs_repair ? (stackOn('work_orders') ? 'Waiting for Maintenance to open the repair' : 'Needs a repair. Press Mark fixed when it is done') : 'A practice to correct. No repair is asked for')
  : d.status === 'Closed' ? `Re-checked ${day(d.rechecked_on)}${d.rechecked_by ? ' by ' + d.rechecked_by : ''}: works`
  : d.status === 'Not a deficiency' ? `Closed as not a deficiency: ${d.closed_reason || ''}` : '';
export function reportsHtml(x, { show = 'Open', withCampus = false } = {}) {
  if (!x) return '<div class="empty">You do not see this campus\'s reports.</div>';
  const w = !!x.can?.work;
  return stampLine(x.stamp) + tabs(['Open', 'Closed', 'All'], show, 'data-show') +
    table(x.reports || [], [
      { h: 'What', html: d => `<b>${esc(d.what || d.door || 'A door or lock')}</b>: ${esc(String(d.problem || '').toLowerCase())}${d.attempt > 1 ? ' ' + pill('Repair ' + d.attempt, 'warn') : ''}<br><span class="muted small">${esc(d.detail || '')}${d.where ? ' · ' + esc(d.where) : ''}</span>` },
      ...(withCampus ? [{ h: 'Campus', v: d => d.campus_name || '' }] : []),
      { h: 'From', html: d => `${esc(d.source || '')}<br><span class="muted small">${esc(day(d.reported_on))}${d.reported_by ? ', ' + esc(d.reported_by) : ''}</span>` },
      { h: 'State', html: d => statePill(d.status) },
      { h: 'What happens next', html: d => `${esc(reportNext(d))}${d.fix_note ? `<br><span class="muted small">${esc(d.fix_note)}</span>` : ''}` },
      { h: 'Days open', v: d => d.days_open == null ? '' : num(d.days_open), num: true },
      { h: '', html: d => [d.status === 'Fixed, awaiting re-check' && (d.mine_to_recheck || w) ? btn('recheck', d.id, 'Re-check', 'primary') : '',
          w && (d.status === 'Reported' || d.status === 'Repair opened') ? btn('fixed', d.id, 'Mark fixed') : '',
          w && stackOn('work_orders') && d.status === 'Reported' && d.needs_repair ? btn('resend', d.id, 'Send again') : '',
          w && d.status !== 'Closed' && d.status !== 'Not a deficiency' ? btn('notdef', d.id, 'Not a deficiency') : '', btn('steps', d.id, 'History')].filter(Boolean).join(' ') }],
      { empty: show === 'Open' ? 'No open reports.' : 'Nothing here yet.' }) +
    `<p class="muted small">${stackOn('work_orders') ? 'A repair is fixed when Maintenance completes its work order, and the' : 'Ask whoever does your repairs, then mark it fixed here. The'} report closes only when someone other than the fixer checks the door again${
      x.recheck_days ? `, asked for within ${count(x.recheck_days, 'day', 'days')} (the district's own number)` : ''}. A re-check that fails sends the repair back.</p>`;
}
export function doorsHtml({ campuses = [], campus = '', tab = 'Inspections', body = '', sample = false } = {}) {
  if (!campuses.length) return head('Doors', 'Exterior doors, the weekly inspection, and what gets fixed.') + '<div class="empty">You have no campus to open here.</div>';
  return head('Doors', `Each campus's numbered doors, the weekly inspection of every exterior door, and each problem followed to its repair and its re-check.${label(sample)}`) +
    `<div class="actions">${campusPicker(campuses, campus)}</div>` + tabs(DOOR_TABS, tab) + body;
}
// The inspection dialog: one line for each exterior door. The answer is closed, latched and locked, or what was wrong.
export const walkFields = (walk, maintenance = false) => maintenance
  ? (walk.maintenance_items || []).flatMap((it, i) => [
      { name: 'ok' + i, label: it, type: 'select', options: ['Works', 'Does not work'], blank: 'Choose', required: true },
      { name: 'note' + i, label: 'If it does not work, what is wrong', help: 'At least a few words. Never a person\'s name.' }])
  : (walk.doors || []).flatMap(d => [
      { name: 'p_' + d.id, label: `Door ${d.number}${d.location ? ', ' + d.location : ''}${d.open_report ? ' (open report: ' + String(d.open_report).toLowerCase() + ')' : ''}`,
        type: 'select', options: ['Closed, latched and locked', ...(walk.problems || [])], blank: 'Choose', required: true },
      { name: 'n_' + d.id, label: 'Note', help: 'Only if something was wrong' }]);
export const walkResults = (walk, f, maintenance = false) => maintenance
  ? (walk.maintenance_items || []).map((it, i) => ({ item: it, ok: f['ok' + i] === 'Works', note: f['note' + i] || null }))
  : (walk.doors || []).map(d => { const ok = f['p_' + d.id] === 'Closed, latched and locked';
      return { door: d.id, ok, problem: ok ? null : f['p_' + d.id], note: f['n_' + d.id] || null }; });
export const inspectionHtml = i => !i ? '<p class="muted">This inspection is not yours to open.</p>' :
  `<p>${esc(i.kind || 'Inspection')} at ${esc(i.name || i.campus_name || 'the campus')}, ${esc(day(i.day))}${i.by ? ', by ' + esc(i.by) : ''}.${
    i.during_school_hours === false ? ' ' + pill('Not during school hours', 'bad') : ''}${i.note ? ' ' + esc(i.note) : ''}</p>` +
  table(i.results || [], [{ h: 'What', v: r => r.what || '' }, { h: 'Result', html: r => r.ok ? pill('No problem', 'ok') : pill(r.problem || 'Problem', 'bad') }, { h: 'Note', v: r => r.note || '' },
    { h: 'Report', html: r => r.report ? pill('Reported', 'warn') : '' }], { empty: 'No answers were kept.', search: false });
export const stepsHtml = d => table(d?.steps || [], [{ h: 'When', v: s => day(s.at) }, { h: 'Step', v: s => s.step || '' }, { h: 'By', v: s => s.by || s.person || '' }, { h: 'Note', v: s => s.note || '' }],
  { empty: 'No history yet.', search: false });

// ------------------------------------------------------------------------------------------------ Drills
export const drillNext = (k, canRecord) => {
  const open = (k.items || []).filter(i => i.status === 'Open');
  if (!open.length) return none('Nothing open this year');
  return open.map(i => `${esc(i.period || '')}: due ${esc(day(i.due_on))} ${statePill(i.state)} ${i.planned ? `planned for ${esc(day(i.planned.day))}`
    : canRecord && i.proposed ? `<button data-plan="${esc(k.kind)}" data-day="${esc(i.proposed)}">Plan it for ${esc(day(i.proposed))}</button>` : none('not planned')}`).join('<br>');
};
export function drillsHtml(x, { campuses = [], campus = '', exercises = null, sample = false } = {}) {
  const top = head('Drills', `What each campus owes this school year, what is planned, and what was held.${label(sample)} A drill is logged with counts and what was learned. No student is named.`,
    x?.can?.record ? '<button class="primary" id="sslog">Log a drill</button> <button id="ssplan">Plan a drill</button>' : '');
  if (!campuses.length) return top + '<div class="empty">You have no campus to open here.</div>';
  if (!x) return top + `<div class="actions">${campusPicker(campuses, campus)}</div><div class="empty">You do not see this campus's drills.</div>`;
  const rec = !!x.can?.record;
  return top + `<div class="actions">${campusPicker(campuses, campus)}</div>` +
    (x.calendar_built ? '' : '<p class="muted">This school year has no calendar yet, so nothing is counted against a duty. Drills can still be logged.</p>') +
    card(`${x.name || 'Campus'}: ${x.year || ''}, ${x.term || ''}`, table(x.asks || [], [
      { h: 'Drill', html: k => `<b>${esc(k.kind || '')}</b><br>${ruleShort(k.rule)}` },
      { h: 'Held', v: k => `${num(k.held || 0)} of ${num(k.asked || 0)}` },
      { h: 'Overdue', html: k => Number(k.overdue || 0) ? pill(num(k.overdue), 'bad') : none('None') },
      { h: 'Still to hold', html: k => drillNext(k, rec) }], { empty: 'The rules put no drill on this campus this year.', search: false }) +
      (x.accommodations ? `${ruleLine(x.accommodations.rule)}<p class="muted small">${esc(x.accommodations.records || '')}${x.accommodations.counsel ? ' ' + esc(x.accommodations.counsel) : ''}</p>` : '')) +
    card('Planned and held', table(x.drills || [], [
      { h: 'Drill', html: d => `<b>${esc(d.kind || '')}</b> ${statePill(d.status)}${d.late ? ' ' + pill('Not logged', 'bad') : ''}` },
      { h: 'Day', v: d => day(d.day || d.planned_on) },
      { h: 'What is recorded', html: d => d.status === 'Held' ? `${d.minutes == null ? '' : count(d.minutes, 'minute', 'minutes') + ', '}${d.participants == null ? '' : num(d.participants) + ' taking part, '}${
            d.announced === true ? 'announced' : d.announced === false ? 'unannounced' : 'not said whether announced'}${d.led_by_name ? ', led by ' + esc(d.led_by_name) : ''}.${
            d.counted_for ? ` Counts for: ${esc(d.counted_for)}.` : ' Counts for no open duty.'}${d.notes ? `<br><span class="muted small">${esc(d.notes)}</span>` : ''}${
            d.accommodations_reviewed ? `<br><span class="muted small">Accommodations reviewed${d.accommodations_count == null ? '' : ': ' + num(d.accommodations_count) + ' planned for'}.</span>` : ''}`
          : d.status === 'Cancelled' ? `<span class="muted">Cancelled: ${esc(d.cancelled_reason || '')}</span>` : `${d.led_by_name ? 'Led by ' + esc(d.led_by_name) : 'No leader named'}` },
      { h: 'Follow-ups', html: d => (d.followups || []).length ? d.followups.map(f => `${f.open ? pill('Open', 'warn') : pill('Done', 'ok')} ${esc(f.kind || '')}: ${esc(f.issue || '')}${
            f.report ? ` <span class="muted small">(report: ${esc(String(f.report_status || '').toLowerCase())})</span>` : ''}${f.open && !f.report && rec ? ' ' + btn('follow', f.id, 'Close') : ''}`).join('<br>') : none('None') },
      { h: '', html: d => [rec && d.status === 'Planned' ? btn('logplanned', d.id, 'Log it', 'primary') + ' ' + btn('move', d.id, 'Move') + ' ' + btn('cancel', d.id, 'Cancel') : '',
          x.can?.take_back && d.status === 'Held' ? btn('void', d.id, 'Take back') : ''].filter(Boolean).join(' ') }], { empty: 'No drill is planned or logged yet.' })) +
    exercisesHtml(exercises) +
    card('How long these records are kept', table(x.retention || [], [{ h: 'Record', v: r => r.what || '' }, { h: 'Kept', v: r => r.period || '' }, { h: 'Series', v: r => r.series || '' }, { h: 'Basis', v: r => r.basis || '' }],
      { empty: 'No retention period is recorded.', search: false }));
}
export const exercisesHtml = e => !e ? '' : card('Active threat exercises (optional)', ruleLine(e.rule) +
  (e.notices ? `<p class="muted small">${esc(e.notices)}</p>` : '') +
  ((e.exercises || []).length ? e.exercises.map(x => `<div><p><b>${esc(x.campus_name || '')}</b> ${statePill(x.state || 'Planned')} planned for ${esc(day(x.planned_on))}${
      x.held_on ? ', held ' + esc(day(x.held_on)) : ''}. ${e.can?.manage ? btn('exercise', x.id, 'Change') : ''}</p>${
      checks((x.checks || []).map(c => ({ name: c.asks, text: c.shows, ok: c.ok === true ? true : c.ok === false ? false : null })))}</div>`).join('')
    : '<div class="empty">No exercise is planned. The rules do not require one.</div>') +
  (e.can?.manage ? '<p><button id="ssexercise">Plan an exercise</button></p>' : ''));
export const DRILL_FIELDS = (x, d = {}, people = []) => [
  { name: 'kind', label: 'Drill', type: 'select', options: x.kinds || [], value: d.kind, required: true },
  { name: 'day', label: 'Day held', type: 'date', value: d.day || d.planned_on || x.today || '', required: true },
  { name: 'started_at', label: 'Started at', type: 'time' },
  { name: 'minutes', label: 'Minutes it took', type: 'number', min: 0, required: true },
  { name: 'participants', label: 'How many took part', type: 'number', min: 0 },
  { name: 'announced', label: 'Were staff and students told beforehand', type: 'select', options: ['Yes', 'No'], blank: 'Choose', required: true },
  { name: 'led_by', label: 'Led by', type: 'select', options: people, blank: 'Me', value: d.led_by },
  { name: 'accommodations_reviewed', label: 'Were students\' safety accommodations reviewed for it', type: 'select', options: ['Yes', 'No'], blank: 'Choose' },
  { name: 'accommodations_count', label: 'How many accommodations were planned for', type: 'number', min: 0, help: 'A count only. Never whose.' },
  { name: 'notes', label: 'What happened', type: 'textarea', full: true, help: 'Never a student\'s name.' },
  { name: 'issue_kind', label: 'Something to fix? What kind', type: 'select', options: x.followup_kinds || [], blank: 'Nothing to fix' },
  { name: 'issue', label: 'What needs fixing', help: 'A Building problem becomes a report to follow until it is fixed.' },
  { name: 'issue_where', label: 'Where (for a Building problem)' }];
const yn = v => v === 'Yes' ? true : v === 'No' ? false : null;
export const drillFields = f => ({ day: f.day, started_at: f.started_at || null, minutes: f.minutes === '' ? null : f.minutes, announced: yn(f.announced), participants: f.participants === '' ? null : f.participants,
  led_by: f.led_by || null, notes: f.notes || null, accommodations_reviewed: yn(f.accommodations_reviewed), accommodations_count: f.accommodations_count === '' ? null : f.accommodations_count,
  issues: f.issue_kind && f.issue ? [{ kind: f.issue_kind, issue: f.issue, item: f.issue_kind === 'Building' ? f.issue : null, where: f.issue_where || null }] : [] });

// ------------------------------------------------------------------------------------------------ Report a problem
export function reportHtml(o) {
  const top = head('Report a problem', 'A door that will not latch, a lock that is broken, a gate left open. Say what and where. Do not name anyone.');
  if (!o) return top + '<div class="empty">Your role cannot send a report here. Tell your principal instead.</div>';
  return top + card('', `<form class="grid2" id="ssreport">
    <label>Campus<select name="campus" required>${(o.campuses || []).length === 1 ? '' : '<option value="">Choose</option>'}${(o.campuses || []).map(c => `<option value="${esc(c.campus)}">${esc(c.name)}</option>`).join('')}</select></label>
    <label>What is wrong<select name="problem" required><option value="">Choose</option>${(o.problems || []).map(p => `<option>${esc(p)}</option>`).join('')}</select></label>
    <label class="full">Where it is<input name="where" required maxlength="200" placeholder="The door number if you know it, or the nearest room"></label>
    <label class="full">What you saw<textarea name="detail" rows="3" required maxlength="500"></textarea><small>One or two sentences. Never a person's name.</small></label>
    <div class="full formactions"><button class="primary">Send the report</button></div></form>
    <p class="muted small">The principal is told. ${stackOn('work_orders') ? 'A broken door or lock becomes a work order in Maintenance, and the' : 'The Safety office follows the repair, and the'} report closes only after someone checks it again. If someone is in danger now, call 9-1-1.</p>`);
}

// ------------------------------------------------------------------------------------------------ What the rules ask
export function rulesHtml(r) {
  if (!r) return head('What the rules ask', '') + '<div class="empty">Nothing to show.</div>';
  return head('What the rules ask', `Each duty this stack tracks, the law, rule or guidance it comes from, and the day that source was read. ${esc(r.note || '')}`) +
    (r.topics || []).map(t => card(t.topic || 'Other', table(t.items || [], [
      { h: 'Duty', html: i => `<b>${esc(i.label || '')}</b><br><span class="muted small">${esc(i.asks || '')}</span>${i.confirm ? `<br><i class="muted small">Confirm first: ${esc(i.confirm)}</i>` : ''}` },
      { h: 'Standing', html: i => pill(i.standing || 'Guidance', i.standing === 'Law' ? 'ok' : '') },
      { h: 'Source', html: i => `${i.url ? `<a href="${esc(i.url)}" target="_blank" rel="noopener">${esc(i.citation || 'Source')}</a>` : esc(i.citation || '')}${i.cite ? '<br><span class="muted small">' + esc(i.cite) + '</span>' : ''}` },
      { h: 'How often', v: i => i.cadence ? `${i.cadence}${Number(i.times || 1) > 1 ? ', ' + i.times + ' times' : ''}${i.scope ? ' (' + String(i.scope).toLowerCase() + ')' : ''}` : 'Not on a date' },
      { h: 'Read', v: i => i.read_on ? day(i.read_on) : 'Not yet read' }], { search: false }))).join('') +
    card('Sources', table(r.sources || [], [
      { h: 'Source', html: s => `${s.url ? `<a href="${esc(s.url)}" target="_blank" rel="noopener">${esc(s.citation || s.title || 'Source')}</a>` : esc(s.citation || s.title || '')}<br><span class="muted small">${esc(s.title || '')}</span>` },
      { h: 'Kind', v: s => s.kind || '' }, { h: 'Read', v: s => s.read_on ? day(s.read_on) : 'Not read' },
      { h: 'How it was read', html: s => s.read ? esc(s.read) : pill('Not read at its source. Nothing is built on it until it is.', 'warn') }], { search: false })) +
    card('How long records are kept', `<p class="muted small">${esc(r.retention_action || '')}</p>` + table(r.retention || [], [
      { h: 'Record', v: x => x.what || x.record || '' }, { h: 'Kept', v: x => x.period || '' }, { h: 'Series', v: x => x.series || '' }, { h: 'Basis', v: x => x.basis || '' }], { search: false }));
}

// ------------------------------------------------------------------------------------------------ Setup
export const SETUP_TABS = ['Campuses', 'Counsel questions', 'Named access'];
export function campusesHtml(x) {
  if (!x) return '<div class="empty">Your role does not include campus profiles.</div>';
  return '<p class="muted small">A profile decides which duties the calendar makes for a campus: a railroad nearby adds the train derailment annex, a polling place adds its own, and the local fire authority can set the number of fire drills.</p>' +
    table(x.campuses || [], [
      { h: 'Campus', html: c => `<b>${esc(c.name || '')}</b><br><span class="muted small">${esc(c.principal || 'No principal named')}</span>` },
      { h: 'In use', html: c => c.in_use === false ? pill('No') : 'Yes' },
      { h: 'Within 1,000 yards of a railroad', html: c => yesNo(c.near_rail) }, { h: 'Polling place', html: c => yesNo(c.polling_place) },
      { h: 'Fire drills each semester', html: c => c.fire_drills_per_semester == null ? none('The rule\'s number') : `${num(c.fire_drills_per_semester)}<br><span class="muted small">${esc(c.fire_authority || '')}</span>` },
      { h: 'Profile', html: c => c.profile_saved ? pill('Saved', 'ok') : pill('Not saved', 'warn') },
      { h: '', html: c => x.can_setup ? btn('profile', c.campus, 'Change') : '' }], { empty: 'No campus is set up in Core yet.', search: false }) +
    [x.rules?.rail, x.rules?.polling, x.rules?.fire].map(ruleLine).join('');
}
export function counselHtml(x) {
  if (!x) return '<div class="empty">Your role does not include the counsel questions.</div>';
  return `<p class="muted">${esc(x.note || '')} The settings below are changed on ${go('settings', 'Settings')}.</p>` +
    table(x.questions || [], [
      { h: '', v: q => q.id || '' },
      { h: 'Question for the district\'s counsel', v: q => q.question || '' },
      { h: 'What the stack does until counsel answers', html: q => `${esc(q.default || '')}${(q.settings || []).map(s => `<br><span class="muted small">${esc(s.label || s.key || '')}: ${esc(typeof s.value === 'string' ? s.value : JSON.stringify(s.value ?? null))}</span>`).join('')}` },
      { h: 'Counsel', html: q => q.confirmed ? pill('Confirmed', 'ok') : pill('Not confirmed', 'warn') }], { search: false });
}
export function grantsHtml(x) {
  if (!x) return '<div class="empty">Your role does not include named access.</div>';
  return '<p class="muted small">A few records open only to people named here, for a reason and until a day: the threat process log, restricted plan annexes and reunification rosters. Being Safety and Security staff is not enough.</p>' +
    (x.can_manage ? '<p><button class="primary" id="ssgrant">Name a person</button></p>' : '') +
    table(x.grants || [], [
      { h: 'Person', v: g => g.person_name || '' }, { h: 'May open', v: g => g.kind || '' }, { h: 'Campus', v: g => g.campus_name || 'Every campus' }, { h: 'Why', v: g => g.reason || '' },
      { h: 'Named', html: g => `${esc(day(g.granted_on))}<br><span class="muted small">${esc(g.granted_by || '')}</span>` }, { h: 'Until', v: g => day(g.ends_on) },
      { h: 'State', html: g => pill(g.state || 'In force', g.state === 'In force' ? 'ok' : '') },
      { h: '', html: g => x.can_manage && g.state === 'In force' ? btn('revoke', g.id, 'End it') : '' }], { empty: 'Nobody is named. The records this covers arrive with later phases.', search: false }) +
    card('Reads by the superintendent', '<p class="muted small">The superintendent reads every campus. Each read is kept here: who, what screen and when, never what it showed.</p>' +
      table(x.reads || [], [{ h: 'Who', v: r => r.person || '' }, { h: 'What', v: r => r.what || '' }, { h: 'Campus', v: r => r.campus_name || 'District' }, { h: 'When', v: r => day(r.at) }],
        { empty: 'No reads are recorded.', search: false }));
}
export function setupHtml({ tab = 'Campuses', body = '', sample = false } = {}) {
  return head('Setup', `Campus profiles, the questions that wait for the district's counsel, and who is named to open the most restricted records.${label(sample)}`) + tabs(SETUP_TABS, tab) + body;
}
