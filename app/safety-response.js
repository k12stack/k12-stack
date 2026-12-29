// Safety and Security Stack, phases 7 and 8 (0267, 0268): what the screens for threat assessment teams, the process log,
// extracurricular events, incidents with their reports and notices, and reunification say from an answer of the server.
// As in app/safety-screens.js, the server decides and this file only words it; app/pages/safety.js asks and binds.
// Design: docs/design/safety.md.
// The process log is drawn only from an answer the server gives a person holding the grant (or the superintendent).
// Everyone else's screen says that the log opens by named grant, and nothing more: not a count, not that an entry exists.
// The log shows days and outcome categories, never a student or what was said. An incident is a line naming no student.
// A reunification roster shows only to the person named for it. Nothing here sends a message or an alert.
import { zone } from './today.js';
import { esc, day, num, pill, table, card, kpis, head, tabs, notYours, belongsTo } from './ui.js';
import { SAMPLE, ruleLine, stampLine, campusPicker, todayExtra } from './safety-screens.js';

const count = (n, one, many) => `${num(n || 0)} ${Number(n || 0) === 1 ? one : many}`;
const btn = (attr, id, text, cls = '') => `<button ${cls ? `class="${cls}" ` : ''}data-${attr}="${esc(id ?? '')}">${esc(text)}</button>`;
const label = sample => sample ? ' ' + SAMPLE : '';
const rules = list => (list || []).map(ruleLine).join('');
const when = t => t ? new Date(t).toLocaleString('en-US', { timeZone: zone.tz, month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit' }) : '';
const TONE = { Done: 'ok', Open: 'warn', Late: 'bad', 'Not needed': '', Ready: 'ok', 'Needs work': 'bad', 'No plan required': '', Planned: '', Held: 'ok',
  Cancelled: '', Closed: 'ok', 'Reports due': 'bad', 'After-action review due': 'warn', 'Ready to close': 'ok', 'Serious risk': 'bad', 'Not a serious risk': '' };
const tone = s => pill(s || 'Open', TONE[s] ?? '');
const CLOSED = 'The process log opens only to the campus team members the district named for it, and to the superintendent, who reads. Ask the Safety and Security Director.';

// ------------------------------------------------------------------------------------------------ Threat teams
export const TEAM_TABS = ['Teams', 'Process log'];

const memberRows = (t, mgr) => table(t.members || [], [
  { h: 'Member', html: m => `<b>${esc(m.name || '')}</b><br><span class="muted small">${esc(m.role || '')}${m.designation && m.designation !== 'District employee' ? ' · ' + esc(m.designation) : ''}</span>` },
  { h: 'Training', html: m => m.trained_on ? `${esc(day(m.trained_on))}, ${esc(m.trained_by || '')}` : pill('Not trained', 'warn') },
  { h: 'Joined', v: m => day(m.joined_on) },
  ...(mgr ? [{ h: 'Log grant', html: m => m.holds_grant ? pill('Named', 'ok') : '<span class="muted small">None</span>' }] : []),
  { h: '', html: m => t.can_manage ? `${btn('member', m.id, 'Change')} ${btn('leave', m.id, 'Left the team')}` : '' }],
  { empty: 'No one serves on this team yet.', search: false });

export function teamsHtml(x) {
  if (!x) return notYours(belongsTo('Safety and Security'));
  const teams = x.teams || [], none = teams.filter(t => !(t.members || []).length).length, untrained = teams.reduce((a, t) => a + Number(t.untrained || 0), 0);
  const mgr = teams.some(t => (t.members || []).some(m => m.holds_grant !== null && m.holds_grant !== undefined));
  return kpis([{ label: 'Campuses with no team', value: num(none), tone: none ? 'bad' : 'ok' },
      { label: 'Members not trained', value: num(untrained), tone: untrained ? 'warn' : 'ok' },
      { label: 'Teams with no chair', value: num(teams.filter(t => (t.members || []).length && !t.has_chair).length) }]) +
    (x.counsel ? `<p class="muted small"><i>${esc(x.counsel)}</i></p>` : '') +
    teams.map(t => card(t.campus_name || 'Campus',
      `<p class="muted small">${t.board_action_on ? `Board action ${esc(day(t.board_action_on))}` : 'No board action recorded'}${t.kept_at ? ' · roster kept at ' + esc(t.kept_at) : ''}${
        (t.members || []).length && !t.has_chair ? ' · ' + pill('No chair named', 'warn') : ''}</p>` + memberRows(t, mgr),
      t.can_manage ? `${btn('addmember', t.campus, 'Add a member')} ${btn('team', t.campus, 'Board action')}` : '')).join('') +
    card('What the rules ask of a team', rules(x.rules));
}

const STEP_TONE = s => tone(s.state);
const entryCard = (e, can) => card(`Opened ${day(e.opened_on)}${e.sentinel_ref ? ' · Sentinel ' + e.sentinel_ref : ''}`,
  `<p class="small">${e.outcome ? tone(e.outcome) + ' ' : ''}${e.closed_on ? `Closed ${esc(day(e.closed_on))}.` : `${count(e.open_steps, 'step', 'steps')} open${Number(e.late || 0) ? `, ${pill(`${num(e.late)} late`, 'bad')}` : ''}.`}</p>` +
  table(e.steps || [], [
    { h: 'Step', v: s => s.label || s.step },
    { h: 'Day', v: s => s.done_on ? day(s.done_on) : '' },
    { h: 'State', html: STEP_TONE },
    { h: '', html: s => can && !e.closed_on && s.needed ? btn('bta', `${e.id}|${s.step}`, s.done_on ? 'Change' : 'Record') : '' }], { search: false }),
  can && !e.closed_on ? `${btn('btaset', e.id, 'Outcome and answers')} ${btn('btaclose', e.id, 'Close')}` : '');

export function threatLogHtml(x, { campuses = [], campus = '', show = 'Open' } = {}) {
  const pick = `<div class="actions">${campusPicker(campuses, campus)}</div>`;
  if (!x) return pick + notYours(CLOSED);
  if (x.needs_notice) return pick + `<div class="empty">${esc(x.says || 'Acknowledge the student-record notice first.')}</div>`;
  const entries = x.entries || [];
  return pick + `<p class="small">${esc(x.says || '')}</p>` + (x.counsel ? `<p class="muted small"><i>${esc(x.counsel)}</i></p>` : '') +
    `<div class="actions">${tabs(['Open', 'Closed', 'All'], show, 'data-show')}${x.can_record ? ' <button class="primary" id="ssbtaopen">Open an entry</button>' : ''}</div>` +
    (entries.length ? entries.map(e => entryCard(e, x.can_record)).join('') : '<div class="empty">No entry to show.</div>') +
    `<p class="muted small">A step still open ${count(x.step_days, 'day', 'days')} after the entry opened shows late. That is the district's practice; the law sets no number of days except that a serious risk is reported to the superintendent at once.</p>` +
    card('What the rules ask', rules(x.rules));
}

export function threatHtml({ tab = 'Teams', body = '', sample = false } = {}) {
  return head('Threat teams', `Each campus's behavioral threat assessment team, its training, and the process log the team keeps. The case itself is in Sentinel.${label(sample)}`) +
    tabs(TEAM_TABS, tab) + body;
}

// ------------------------------------------------------------------------------------------------ Events
export function eventsHtml(x, { campuses = [], campus = '', show = 'Coming', sample = false } = {}) {
  const top = head('Events', `Extracurricular events: the security and medical plan above 250 people, the incident commander, equipment, and uniformed officers above 1,000.${label(sample)}`,
    x?.can_manage ? '<button class="primary" id="ssaddevent">Plan an event</button>' : '');
  if (!x) return top + notYours(belongsTo('Safety and Security'));
  const ev = x.events || [], work = ev.filter(e => e.state === 'Needs work').length;
  return top + stampLine(x.stamp) +
    `<div class="actions">${campusPicker(campuses, campus, 'Every campus')} ${tabs(['Coming', 'Past', 'All'], show, 'data-show')}</div>` +
    kpis([{ label: 'Events shown', value: num(ev.length) }, { label: 'Needing work', value: num(work), tone: work ? 'bad' : 'ok' }]) +
    table(ev, [
      { h: 'Event', html: e => `<b>${esc(e.title || '')}</b><br><span class="muted small">${esc(e.campus_name || '')}${e.venue ? ' · ' + esc(e.venue) : ''}</span>` },
      { h: 'Day', v: e => day(e.event_on) },
      { h: 'Expected', v: e => num(e.expected) },
      { h: 'Officers', v: e => Number(e.officers_needed || 0) ? `${num(e.officers)} of ${num(e.officers_needed)}` : num(e.officers || 0) },
      { h: 'State', html: e => `${tone(e.state)}${(e.problems || []).length ? `<br><span class="small">${(e.problems || []).map(esc).join('<br>')}</span>` : ''}` },
      { h: '', html: e => x.can_manage ? btn('event', e.id, 'Change') : '' }], { empty: 'No event to show.', search: false }) +
    `<p class="muted small">One uniformed peace officer for each 1,000 expected, a part of a thousand counting as one more. Confirm the count against the rule's text.</p>` +
    ruleLine(x.rule);
}

// ------------------------------------------------------------------------------------------------ Incidents
const noticeRow = (i, x) => n => {
  const doneBy = n.done_at ? `${esc(when(n.done_at))}${n.done_by ? ', ' + esc(n.done_by) : ''}${n.how ? ' · ' + esc(n.how) : ''}` : '';
  const can = !i.closed_on && !n.done_at && (['Parent notice', 'Staff notice'].includes(n.kind) ? x.can?.send : x.can?.record);
  return `<tr><td><b>${esc(n.kind)}</b>${n.required ? ' ' + pill('Required', 'warn') : ''}${n.note ? `<br><span class="muted small">${esc(n.note)}</span>` : ''}${
    n.counsel && !n.done_at ? `<br><span class="small"><i>${esc(n.counsel)}</i></span>` : ''}</td><td>${n.done_at ? pill('Done', 'ok') + '<br><span class="small">' + doneBy + '</span>' : pill('Not yet', n.required ? 'bad' : 'warn')}</td><td>${
    n.drafted && !n.done_at && x.can?.record && !i.closed_on ? btn('draft', n.id, 'Read and edit the draft') : ''} ${can ? btn('notice', n.id, n.drafted ? 'Record it sent' : 'Record it made') : ''}</td></tr>`;
};
const incidentCard = (i, x) => card(`${i.kind} · ${i.campus_name || ''}`,
  `<p class="small">${esc(when(i.occurred_at))} · ${tone(i.state)}${i.event_title ? ' · at ' + esc(i.event_title) : ''}</p><p>${esc(i.what || '')}</p>` +
  `<table class="tbl"><thead><tr><th>Report or notice</th><th>Made</th><th></th></tr></thead><tbody>${(i.notices || []).map(noticeRow(i, x)).join('') ||
    '<tr><td colspan="3" class="muted">No report or notice is listed yet.</td></tr>'}</tbody></table>` +
  `<p class="small">After-action review: ${i.after_action_on ? `${esc(day(i.after_action_on))}, kept at ${esc(i.after_action_kept_at || '')}` : 'not yet recorded'}.</p>` +
  ((i.reunifications || []).length ? `<p class="small">Reunification: ${(i.reunifications || []).map(r => `${esc(r.site)} from ${esc(when(r.started_at))}${r.ended_at ? ' to ' + esc(when(r.ended_at)) : ' (open)'}`).join('; ')}.</p>` : ''),
  !i.closed_on && x.can?.record ? `${btn('addnotice', i.id, 'Add a report or notice')} ${i.after_action_on ? '' : btn('afteraction', i.id, 'After-action review')} ${btn('reunify', i.id, 'Start reunification')} ${
    i.state === 'Ready to close' ? btn('closeinc', i.id, 'Close') : ''}` : '');

export const INCIDENT_TABS = ['Incidents', 'Reunification', 'Notice templates'];

export function incidentsListHtml(x, { campuses = [], campus = '', show = 'Open' } = {}) {
  if (!x) return notYours(belongsTo('Safety and Security'));
  const inc = x.incidents || [], due = inc.filter(i => i.state === 'Reports due').length;
  return `<p class="small"><b>${esc(x.says || '')}</b></p>` + stampLine(x.stamp) + (x.police ? `<p class="muted small"><i>${esc(x.police)}</i></p>` : '') +
    `<div class="actions">${campusPicker(campuses, campus, 'Every campus')} ${tabs(['Open', 'Closed', 'All'], show, 'data-show')}${x.can?.record ? ' <button class="primary" id="sslogincident">Log an incident</button>' : ''}</div>` +
    kpis([{ label: 'Incidents shown', value: num(inc.length) }, { label: 'With reports not yet made', value: num(due), tone: due ? 'bad' : 'ok' },
      { label: 'Notice templates', value: x.templates_approved ? 'Approved by counsel' : 'Not yet approved', tone: x.templates_approved ? 'ok' : 'warn' }]) +
    (inc.length ? inc.map(i => incidentCard(i, x)).join('') : '<div class="empty">No incident to show.</div>') + ruleLine(x.rule);
}

export function reunificationsHtml(x) {
  if (!x) return notYours(belongsTo('Safety and Security'));
  const list = x.reunifications || [];
  return `<p class="small">Where students are reunited with their families, and who each student went home with. The roster opens only to the person the district named for the campus. No offline copy is made.</p>` +
    (x.can?.record ? '<div class="actions"><button class="primary" id="sspractice">Start a practice reunification</button></div>' : '') +
    table(list, [
      { h: 'Where', html: r => `<b>${esc(r.site || '')}</b><br><span class="muted small">${esc(r.campus_name || '')}${r.practice ? ' · practice' : ''}</span>` },
      { h: 'Started', v: r => when(r.started_at) },
      { h: 'Ended', v: r => r.ended_at ? when(r.ended_at) : 'Open' },
      { h: 'Lead', v: r => r.lead || '' },
      { h: '', html: r => `${btn('roster', r.id, r.can_open_roster ? 'Open the roster' : 'Details')} ${!r.ended_at && x.can?.record ? btn('endreunify', r.id, 'End it') : ''}` }],
      { empty: 'No reunification to show.', search: false });
}

// Who may take this student, who the office must be asked about, and who a court order bars (0780).
const pickupHtml = s => [esc((s.pickup_adults || []).join(', ') || 'No one listed'),
  s.pickup_ask_first?.length ? `${pill('Ask the office first', 'warn')} ${esc(s.pickup_ask_first.join(', '))}` : '',
  s.pickup_not_allowed?.length ? `${pill('Not allowed: court order', 'bad')} ${esc(s.pickup_not_allowed.join(', '))}` : ''].filter(Boolean).join('<br>');

export function rosterHtml(r) {
  if (!r) return notYours(belongsTo('Safety and Security'));
  const top = `<p class="small">${esc(r.campus_name || '')} · ${esc(r.site || '')} · ${count(r.released, 'student', 'students')} released${r.ended_at ? ' · ended' : ''}</p>`;
  if (r.roster == null) return top + `<p class="muted">${esc(r.says || r.share_says || 'The roster is closed.')}</p>`;
  return top + table(r.roster, [
    { h: 'Student', html: s => `<b>${esc(s.name || '')}</b><br><span class="muted small">Grade ${esc(s.grade ?? '')}</span>` },
    { h: 'May go with', v: s => (s.pickup_adults || []).join(', ') || 'No one listed', html: pickupHtml },
    { h: 'Released', html: s => s.released_at ? `${esc(s.released_to)}, ${esc(when(s.released_at))}<br><span class="muted small">by ${esc(s.released_by || '')}</span>` : '' },
    { h: '', html: s => r.can_release && !s.released_at ? btn('release', s.student, 'Release') : '' }], { empty: 'No student on the roster.', limit: 2000 });
}

export function templatesHtml(t) {
  if (!t) return notYours(belongsTo('Safety and Security'));
  return `<p class="small">${esc(t.says || '')}</p>` + (t.approved ? `<p class="small">${pill('Approved by counsel', 'ok')}</p>` : `<p class="small">${pill('Not yet approved by counsel', 'warn')} Every draft says so until the district records counsel's approval in Settings.</p>`) +
    (t.templates || []).map(x => card(x.kind, `<p><b>${esc(x.title)}</b></p><p class="small" style="white-space:pre-wrap">${esc(x.body)}</p>${
      x.updated_at ? `<p class="muted small">Changed ${esc(day(x.updated_at))}${x.updated_by ? ' by ' + esc(x.updated_by) : ''}</p>` : ''}`, t.can_edit ? btn('template', x.kind, 'Change') : '')).join('');
}

export function incidentsHtml({ tab = 'Incidents', body = '', sample = false } = {}) {
  return head('Incidents', `What happened in a line, the reports and notices it calls for, the after-action review, and reunification. This is not an alerting tool.${label(sample)}`) +
    tabs(INCIDENT_TABS, tab) + body;
}

// What a person sees of the log on Today: only for the people who may open it.
export const todayLines = c => [
  c.team ? (c.team.has_team ? `<b>Threat team:</b> ${count(c.team.members, 'member', 'members')}${Number(c.team.untrained || 0) ? `, ${num(c.team.untrained)} not trained` : ''}.` : '<b>Threat team:</b> none recorded.') : '',
  c.threat ? `<b>Process log:</b> ${count(c.threat.open, 'open entry', 'open entries')}${Number(c.threat.late || 0) ? `, ${num(c.threat.late)} with a late step` : ''}.` : '',
  c.events?.next ? `<b>Next event:</b> ${esc(c.events.next.title || '')} on ${esc(day(c.events.next.event_on))}, ${esc(c.events.next.state || '')}.` : '',
  Number(c.events?.need_work || 0) ? `${count(c.events.need_work, 'event in the next 30 days needs', 'events in the next 30 days need')} work.` : '',
  Number(c.incidents?.open || 0) ? `${count(c.incidents.open, 'incident is', 'incidents are')} open${Number(c.incidents.reports_due || 0) ? `, ${num(c.incidents.reports_due)} report or notice not yet made` : ''}.` : '',
  c.incidents?.reunifying ? pill('Reunification open', 'bad') : ''].filter(Boolean);
// Today's campus cards carry these lines once this file is loaded (the Safety and Security page loads it).
if (!todayExtra.includes(todayLines)) todayExtra.push(todayLines);
