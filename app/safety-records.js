// Safety and Security Stack, phases 4 to 6 (0264 to 0266): what the screens for plans, site plans, the committee, audits and
// findings, people and equipment say from an answer of the server. As in app/safety-screens.js, the server decides and this
// file only words it; app/pages/safety.js asks and binds. Design: docs/design/safety.md.
// Nothing here says a district meets the law. A finding shows what is still open on it; a count of trained staff is a count,
// never a list of names; an officer's coverage is a kind and a number, never who. Plans and site plans carry the district's
// "Security confidential" mark, and a restricted annex shows only to people the district named for it.
import { esc, day, num, pill, table, card, kpis, head, tabs } from './ui.js';
import { SAMPLE, statePill, ruleLine, stampLine, campusPicker } from './safety-screens.js';

const go = (view, text) => `<a href="#/safety/${view}">${esc(text)}</a>`;
const count = (n, one, many) => `${num(n || 0)} ${Number(n || 0) === 1 ? one : many}`;
const none = text => `<span class="muted">${esc(text)}</span>`;
const yesNo = (v, unknown = 'Not answered') => v === true ? pill('Yes', 'ok') : v === false ? pill('No', 'bad') : pill(unknown, 'warn');
const btn = (attr, id, text, cls = '') => `<button ${cls ? `class="${cls}" ` : ''}data-${attr}="${esc(id ?? '')}">${esc(text)}</button>`;
const label = sample => sample ? ' ' + SAMPLE : '';
const rules = list => (list || []).map(ruleLine).join('');
const TONE = { 'Board renewal due': 'bad', 'Not recorded': 'warn', 'Officer present': 'ok', 'Exception renewed': 'ok', Ready: 'ok', 'Never tested': 'warn',
  'Test due': 'warn', 'Expires soon': 'warn', Expired: 'bad', 'Failed its last test': 'bad', 'Out of service': 'bad', Removed: '', 'Review due': 'warn',
  Reviewed: 'ok', Certified: 'ok', 'Certification due': 'warn', Late: 'bad', Open: 'warn', Closed: 'ok', Adopted: 'ok', Draft: 'warn', Replaced: '',
  Scheduled: '', Held: 'ok', Cancelled: '' };
const tone = s => pill(s || 'Open', TONE[s] ?? (/overdue|late|missed/i.test(s || '') ? 'bad' : /due|waiting/i.test(s || '') ? 'warn' : ''));

// ------------------------------------------------------------------------------------------------ Plans
export const PLAN_TABS = ['Plans', 'Site plans', 'Center review'];

// What a plan covers: each topic the rules name, answered yes, no or not yet.
const coversHtml = (p, topics) => p.kind === 'Annex' ? '' : `<p class="small">${topics.map(t => `${yesNo(p.covers?.[t.key])} ${esc(t.label)}`).join('<br>')}</p>${
  Number(p.missing || 0) ? `<p class="small"><b>${count(p.missing, 'topic is', 'topics are')} not recorded as covered.</b></p>` : '<p class="small">Every topic the rules name is recorded as covered.</p>'}`;
const reviewLine = p => p.status !== 'Adopted' ? '' : p.reviewed_this_year
  ? `<p class="small">Reviewed this school year${p.last_review ? ' on ' + esc(day(p.last_review.reviewed_on)) : ''}.</p>`
  : `<p class="small">${pill('Not reviewed this school year', 'warn')}${p.last_review ? ` Last reviewed ${esc(day(p.last_review.reviewed_on))}.` : ''}</p>`;
const planCard = (p, topics) => card(`${p.title || p.kind}${p.campus_name && p.kind !== 'District plan' ? ' · ' + p.campus_name : ''}`,
  `<p class="muted small">${esc(p.kind)} ${tone(p.status)}${p.restricted ? ' ' + pill('Restricted', 'warn') : ''} · version ${esc(p.version || 'not given')}${
    p.adopted_on ? ` · adopted ${esc(day(p.adopted_on))}${p.adopted_by ? ' by ' + esc(p.adopted_by) : ''}` : ''} · kept at ${esc(p.held_at || 'not said')}</p>` +
  reviewLine(p) + coversHtml(p, topics) +
  ((p.annexes || []).length ? `<h3>Annexes</h3>` + table(p.annexes, [
    { h: 'Annex', html: a => `${esc(a.title || '')}${a.restricted ? ' ' + pill('Restricted', 'warn') : ''}` },
    { h: 'State', html: a => tone(a.status) },
    { h: '', html: a => a.can?.manage ? btn('plan', a.id, 'Change') : '' }], { search: false }) : '') +
  (Number(p.restricted_hidden || 0) ? `<p class="muted small">${count(p.restricted_hidden, 'restricted annex is', 'restricted annexes are')} kept from this view. Only people the district named may open them.</p>` : ''),
  p.can?.manage ? `${btn('plan', p.id, 'Change')} ${p.status === 'Adopted' ? btn('review', p.id, 'Record a review') : ''} ${p.kind !== 'Annex' ? btn('annex', p.id, 'Add an annex') : ''}` : '');

export function plansListHtml(x) {
  if (!x) return '<div class="empty">Plans are not yours to see.</div>';
  const plans = x.plans || [], adopted = plans.filter(p => p.status === 'Adopted'), notRev = adopted.filter(p => !p.reviewed_this_year).length;
  const missing = adopted.reduce((a, p) => a + Number(p.missing || 0), 0), without = x.campuses_without_plan || [];
  return kpis([{ label: 'Plans adopted', value: num(adopted.length) }, { label: 'Not reviewed this year', value: num(notRev), tone: notRev ? 'warn' : 'ok' },
      { label: 'Topics not recorded as covered', value: num(missing), tone: missing ? 'warn' : 'ok' },
      { label: 'Campuses with no plan', value: num(without.length), sub: without.length ? esc(without.join(', ')) : '', tone: without.length ? 'bad' : 'ok' }]) +
    (x.near_rail?.length ? `<p class="small">Near a railroad, so a derailment is in the plan: ${esc(x.near_rail.join(', '))}.</p>` : '') +
    (x.polling?.length ? `<p class="small">Used as a polling place, so the plan covers election days: ${esc(x.polling.join(', '))}.</p>` : '') +
    (plans.length ? plans.map(p => planCard(p, x.covers || [])).join('') : '<div class="empty">No plan is recorded yet.</div>') +
    card('What the rules ask of a plan', rules(x.rules));
}

export function siteHtml(s) {
  if (!s) return '<div class="empty">This campus\'s site plans are not yours to see.</div>';
  const plans = s.plans || [], cur = plans.find(p => p.current);
  return (s.storage ? '' : '<p class="small">This district keeps site plans outside the stack. A record says where the file is kept, without a link.</p>') +
    (s.storage_counsel ? `<p class="muted small"><i>${esc(s.storage_counsel)}</i></p>` : '') +
    card(`Site plan: ${s.name || 'Campus'}`, !cur ? '<div class="empty">No site plan is recorded for this campus.</div>' :
      `<p>Drawn or last corrected ${esc(day(cur.drawn_on))}${cur.version ? ', version ' + esc(cur.version) : ''}. Oriented to true north ${yesNo(cur.true_north)} Door numbers shown ${
        yesNo(cur.door_numbers)} A copy in the main office ${yesNo(cur.in_main_office)}</p>` +
      (Number(cur.doors_changed_since || 0) ? `<p class="small">${pill('Check it', 'warn')} ${count(cur.doors_changed_since, 'door on the register has', 'doors on the register have')} changed since this plan was drawn.</p>` : '') +
      `<p class="small">${count(cur.doors_on_register, 'door is', 'doors are')} in use on the register.${cur.file_ref ? ' File: ' + esc(cur.file_ref) + '.' : ''}</p>` +
      (cur.not_sent?.length ? `<p class="small"><b>Not yet sent to:</b> ${esc(cur.not_sent.join(', '))}.</p>` : '<p class="small">Sent to every agency the rule names.</p>') +
      table(cur.shares || [], [{ h: 'Sent to', v: h => h.agency_name ? `${h.agency} (${h.agency_name})` : h.agency }, { h: 'Sent', v: h => day(h.sent_on) },
        { h: 'Walk-through', v: h => h.walkthrough_on ? 'Held ' + day(h.walkthrough_on) : h.walkthrough_offered_on ? 'Offered ' + day(h.walkthrough_offered_on) : 'Not offered' }],
        { empty: 'Not sent to any agency yet.', search: false }),
      s.can?.manage ? `${cur ? btn('site', cur.id, 'Change') + ' ' + btn('share', cur.id, 'Record a copy sent') + ' ' : ''}<button id="ssaddsite">${cur ? 'Record a new plan' : 'Record the site plan'}</button>` : '') +
    card('New, acquired or renovated space', table(s.spaces || [], [
      { h: 'Space', html: v => `${esc(v.space || '')}<br><span class="muted small">${esc(v.kind || '')}</span>` },
      { h: 'Students first use it', v: v => day(v.occupancy_on) },
      { h: 'Security review', html: v => `${tone(v.state)} ${v.reviewed_on ? esc(day(v.reviewed_on)) + (v.reviewed_by ? ', ' + esc(v.reviewed_by) : '') : ''}${
          v.needs_certification ? `<br><span class="muted small">${v.certified_on ? 'Certified ' + esc(day(v.certified_on)) : 'Certification to the agency not recorded'}</span>` : ''}` },
      { h: '', html: v => s.can?.manage ? btn('space', v.id, 'Change') : '' }], { empty: 'No new space is recorded.', search: false }),
      s.can?.manage ? '<button id="ssaddspace">Add a space</button>' : '') +
    rules(s.rules);
}

export function requestsHtml(x) {
  if (!x) return '<div class="empty">Plans are not yours to see.</div>';
  if (!x.can?.requests) return '<div class="empty">Requests from the Texas School Safety Center are kept by Safety and Security staff.</div>';
  return card('Requests from the Texas School Safety Center', table(x.requests || [], [
    { h: 'Came', v: r => day(r.received_on) },
    { h: 'State', html: r => `${tone(r.state)}${r.escalation ? `<br><span class="small">${esc(r.escalation)}</span>` : ''}` },
    { h: 'Plan sent', v: r => r.sent_on ? day(r.sent_on) : `Not yet${r.due_on ? ', due ' + day(r.due_on) : ''}` },
    { h: 'What the Center found', v: r => r.findings_on ? `${count(r.findings, 'finding', 'findings')} on ${day(r.findings_on)}${r.fixed_on ? ', corrected ' + day(r.fixed_on) : ''}` : 'Nothing yet' },
    { h: '', html: r => btn('request', r.id, 'Change') }], { empty: 'No request has come.', search: false }), '<button id="ssaddrequest">Record a request</button>') +
    rules((x.rules || []).filter(r => r.code === 'plan.txssc_request'));
}

export function plansHtml({ x = null, tab = 'Plans', body = '', campuses = [], campus = '', sample = false } = {}) {
  const add = x?.can?.district || (x?.plans || []).some(p => p.can?.manage);
  return head('Plans', `The district's emergency operations plan, each campus's plan and its annexes, site plans for first responders, and new space reviewed before students use it.${label(sample)}`,
      tab === 'Plans' && add ? '<button class="primary" id="ssaddplan">Add a plan</button>' : '') +
    stampLine(x?.stamp) + tabs(PLAN_TABS, tab) + (tab === 'Site plans' ? `<div class="actions">${campusPicker(campuses, campus)}</div>` : '') + body;
}

// ------------------------------------------------------------------------------------------------ Committee
export function committeeHtml(c, { sample = false } = {}) {
  const top = head('Committee', `The district's school safety and security committee: who sits on it, when it meets, and what it heard.${label(sample)}`,
    c?.can?.manage ? '<button class="primary" id="ssmeeting">Schedule a meeting</button> <button id="ssseats">Change the seats</button>' : '');
  if (!c) return top + '<div class="empty">The committee is not yours to see.</div>';
  return top +
    kpis([{ label: 'Seats filled', value: num((c.seats || []).length) }, { label: 'Seats the rule names that are empty', value: num((c.vacant || []).length), sub: esc((c.vacant || []).join(', ')), tone: (c.vacant || []).length ? 'bad' : 'ok' },
      ...(c.terms || []).map(t => ({ label: `${t.term} meeting`, value: t.held ? 'Held' : t.scheduled ? 'Scheduled' : 'None yet', tone: t.held ? 'ok' : t.scheduled ? '' : String(t.ends_on) < String(c.today) ? 'bad' : 'warn' }))]) +
    card('Seats', table(c.seats || [], [{ h: 'Seat', v: s => s.seat }, { h: 'Held by', v: s => s.holder }, { h: 'Since', v: s => day(s.starts_on) }], { empty: 'No seat is recorded.', search: false })) +
    card('Meetings', (c.meetings || []).length ? c.meetings.map(m => `<h3>${esc(day(m.meets_on))} · ${esc(m.term || '')} ${esc(m.year || '')} ${tone(m.status)}</h3>
      <p class="small">${m.notice_posted_on ? `Notice posted ${esc(day(m.notice_posted_on))}, ${count(m.notice_days, 'day', 'days')} ahead.` : m.no_notice ? pill('No notice posted yet', 'warn') : 'No notice recorded.'}${
        m.status === 'Held' ? ` Held ${esc(day(m.held_on))}. ${m.minutes_approved_on ? 'Minutes approved ' + esc(day(m.minutes_approved_on)) + '.' : 'Minutes not yet approved.'}` : ''}</p>` +
      table(m.items || [], [{ h: 'Item', v: i => i.title }, { h: 'Session', html: i => i.session === 'Closed' ? `${pill('Closed', 'warn')} <span class="small">${esc(i.closed_basis || '')}</span>` : 'Open' },
        { h: 'Outcome', v: i => i.outcome || '' }], { empty: 'No agenda items.', search: false }) +
      (c.can?.manage ? `<p>${m.status === 'Scheduled' ? btn('meeting', m.id, 'Change') + ' ' + btn('close', m.id, 'Record what happened') : ''}${m.status === 'Held' && !m.minutes_approved_on ? btn('minutes', m.id, 'Minutes approved') : ''}</p>` : '')).join('')
      : '<div class="empty">No meeting is recorded for this year or last.</div>') +
    (c.notice_counsel ? `<p class="muted small"><i>${esc(c.notice_counsel)}</i></p>` : '') +
    `<p class="muted small">Notice follows the district's setting: ${esc(c.notice || 'not set')}.</p>` + card('What the rules ask', rules(c.rules));
}

// ------------------------------------------------------------------------------------------------ Audits and findings
export const AUDIT_TABS = ['Findings', 'Audits', 'Certification'];
const steps = f => (f.open_steps || []).length ? f.open_steps.map(s => `${pill('Open', 'warn')} ${esc(s)}`).join('<br>') : none('Every step is recorded');
export function findingsHtml(x, { show = 'Open', withCampus = true } = {}) {
  if (!x) return '<div class="empty">Findings are not yours to see.</div>';
  const can = !!x.can?.work;
  return tabs(['Open', 'Closed', 'All'], show, 'data-show') + table(x.findings || [], [
    { h: 'Finding', html: f => `<b>${esc(f.area || '')}</b>${f.state_finding ? ' ' + pill('State finding', 'warn') : ''} ${tone(f.status)}<br>${esc(f.summary || '')}<br><span class="muted small">${
        esc(f.audit_kind || '')}, found ${esc(day(f.found_on))}</span>` },
    ...(withCampus ? [{ h: 'Campus', v: f => f.campus_name || 'District' }] : []),
    { h: 'Due', html: f => f.status === 'Closed' ? `Closed ${esc(day(f.closed_on))}` : `${esc(day(f.due_on))}<br>${f.late ? pill('Late', 'bad') : `<span class="small">${count(f.days_left, 'day', 'days')} left</span>`}` },
    { h: 'Still open', html: f => f.status === 'Closed' ? `<span class="small">${esc(f.proof || '')}</span>` : steps(f) + (f.deficiency ? `<br><span class="small">Door report: ${esc(String(f.deficiency_status || '').toLowerCase())}</span>` : '') +
        (f.actions || []).map(a => `<br>${a.done_on ? pill('Done', 'ok') : pill('Action', 'warn')} ${esc(a.what || '')}${!a.done_on && can ? ' ' + btn('finish', a.id, 'Done') : ''}`).join('') },
    { h: 'Owner', v: f => f.owner_name || 'Nobody yet' },
    { h: '', html: f => can && f.status === 'Open' ? `${btn('step', f.id, 'Record a step')} ${btn('action', f.id, 'Add an action')} ${btn('closefinding', f.id, 'Close')}` : '' }],
    { empty: show === 'Open' ? 'No open findings.' : 'Nothing here yet.' }) + ruleLine(x.rule);
}
export function auditListHtml(a) {
  if (!a) return '<div class="empty">Audits are kept by Safety and Security staff. Findings at your campus show on Findings.</div>';
  return `<p class="small">This audit cycle runs ${esc(day(a.cycle?.starts_on))} to ${esc(day(a.cycle?.ends_on))}. A state finding is followed up within ${count(a.finding_days, 'day', 'days')}.</p>` +
    table(a.audits || [], [
      { h: 'Audit', html: x => `<b>${esc(x.title || x.kind || '')}</b>${x.title ? `<br><span class="muted small">${esc(x.kind)}</span>` : ''}${x.state ? ' ' + pill('By the state', 'warn') : ''}` },
      { h: 'Campus', v: x => x.campus_name || 'District' },
      { h: 'Dates', v: x => [x.notice_on && 'notice ' + day(x.notice_on), x.started_on && 'started ' + day(x.started_on), x.finished_on && 'finished ' + day(x.finished_on),
          x.report_on && 'report ' + day(x.report_on), x.board_reported_on && 'to the board ' + day(x.board_reported_on), x.center_reported_on && 'to the Center ' + day(x.center_reported_on)].filter(Boolean).join(', ') || 'None yet' },
      { h: 'Findings', v: x => `${(x.findings || []).filter(f => f.status === 'Open').length} open of ${(x.findings || []).length}` },
      { h: '', html: x => a.can?.manage ? `${btn('audit', x.id, 'Change')} ${btn('finding', x.id, 'Add a finding')}` : '' }], { empty: 'No audit is recorded.' }) + rules(a.rules);
}
export function certHtml(a) {
  if (!a) return '<div class="empty">The yearly certification is kept by Safety and Security staff.</div>';
  return `<p>${a.certified_this_year ? pill('Certified this year', 'ok') : pill('Not certified this year', 'warn')}</p>` +
    table(a.certifications || [], [{ h: 'Year', v: c => c.year }, { h: 'Certified', v: c => day(c.certified_on) }, { h: 'By', v: c => c.certified_by },
      { h: 'Allotment used as the law allows', html: c => yesNo(c.allotment_used_as_allowed) }, { h: 'Kept at', v: c => c.kept_at || '' }], { empty: 'No certification is recorded.', search: false }) +
    rules((a.rules || []).filter(r => /^cert|^money/.test(r.code || '')));
}
export function auditsHtml({ a = null, tab = 'Findings', body = '', sample = false } = {}) {
  return head('Audits and findings', `Audits, what each one found, and every finding followed to its proof.${label(sample)}`,
      a?.can?.manage && tab === 'Audits' ? '<button class="primary" id="ssaddaudit">Record an audit</button>' : a?.can?.manage && tab === 'Certification' ? '<button class="primary" id="sscertify">Record the certification</button>' : '') +
    stampLine(a?.stamp) + (a ? tabs(AUDIT_TABS, tab) : '') + body;
}

// ------------------------------------------------------------------------------------------------ People
export function peopleHtml(p, { sample = false } = {}) {
  const top = head('People', `An armed officer at each campus or the board's good cause exception, staff mental health training by count, and the officers the law names.${label(sample)} No screen here lists a person who was trained.`,
    p?.can?.manage ? '<button class="primary" id="sstraining">Record a training count</button> <button id="sslogpeople">Record an appointment or meeting</button>' : '');
  if (!p) return top + '<div class="empty">This is kept by Safety and Security staff.</div>';
  const t = p.training || {}, pio = p.pio || {};
  return top +
    kpis([{ label: 'Campuses with an officer or a renewed exception', value: `${num((p.coverage || []).filter(c => ['Officer present', 'Exception renewed'].includes(c.state)).length)} of ${num((p.coverage || []).length)}` },
      { label: `Staff trained, ${p.year || ''}`, value: t.share == null ? 'Not recorded' : `${num(t.share)}%`, sub: t.target ? `target ${num(t.target)}%${Number(t.short_by || 0) > 0 ? `, ${num(t.short_by)} points short` : ''}` : '',
        tone: t.share == null ? 'warn' : Number(t.short_by || 0) > 0 ? 'warn' : 'ok' }]) +
    card(`Officers at each campus, ${p.year || ''}`, table(p.coverage || [], [
      { h: 'Campus', v: c => c.name },
      { h: 'How', html: c => `${tone(c.state)}<br><span class="small">${esc(c.how === 'Armed officer present' ? `${count(c.officers, 'officer', 'officers')}${c.officer_kind ? ', ' + c.officer_kind.toLowerCase() : ''}`
          : c.how === 'Good cause exception' ? `Good cause exception${c.board_claimed_on ? ', board ' + day(c.board_claimed_on) : ', board renewal not recorded'}` : 'Nothing recorded')}</span>` },
      { h: 'Alternative standard', v: c => c.alternative_standard || '' },
      { h: '', html: c => p.can?.manage ? btn('coverage', c.campus, 'Change') : '' }], { empty: 'No campus.', search: false })) +
    card('Mental health training', `<p>${t.as_of ? `As of ${esc(day(t.as_of))}: ${num(t.trained)} of ${num(t.in_scope)} staff in scope trained.` : 'No count is recorded.'} The target this year is ${num(t.target || 0)}%.</p>` +
      table(t.history || [], [{ h: 'As of', v: h => day(h.as_of) }, { h: 'Trained', v: h => num(h.trained) }, { h: 'In scope', v: h => num(h.in_scope) }], { empty: 'No count yet.', search: false })) +
    card('Officers the law names', `<p><b>Public information officer:</b> ${pio.person ? `${esc(pio.person)}, appointed ${esc(day(pio.appointed_on))}. ${
        pio.certified_on ? 'Certified ' + esc(day(pio.certified_on)) + '.' : `${pill('Not certified', 'warn')} Certification is due by ${esc(day(pio.certify_by))}.`}${pio.continuing_on ? ' Continuing education ' + esc(day(pio.continuing_on)) + '.' : ''}` : pill('None appointed', 'warn')}</p>` +
      `<p><b>School marshal regulations:</b> ${p.marshal_regs_on ? 'adopted ' + esc(day(p.marshal_regs_on)) : 'none recorded'}.</p>` +
      `<p><b>Meetings with the sheriff:</b> ${(p.sheriff_meetings || []).length ? p.sheriff_meetings.map(m => `${esc(day(m.on))}${m.person ? ' (' + esc(m.person) + ')' : ''}`).join(', ') : 'none recorded'}.</p>`) +
    card('What the rules ask', rules(p.rules));
}

// ------------------------------------------------------------------------------------------------ Equipment
export function equipmentHtml(e, { campuses = [], campus = '', sample = false } = {}) {
  const any = (e?.campuses || []).some(c => c.can?.manage);
  const top = head('Equipment', `Silent panic alerts, radios, breaching tools and the rest, each with its last test. A failed test opens a report and a repair.${label(sample)}`,
    any ? '<button class="primary" id="ssaddequip">Add equipment</button>' : '');
  if (!e) return top + '<div class="empty">Equipment is not yours to see.</div>';
  return top + `<div class="actions">${campusPicker(campuses, campus, 'Every campus')}</div>` +
    (e.campuses || []).map(c => card(c.name || 'Campus', `<p class="small">${count(c.panic_alerts, 'silent panic alert', 'silent panic alerts')} for ${count(c.classrooms, 'classroom', 'classrooms')} on the door register${
        Number(c.panic_alerts || 0) < Number(c.classrooms || 0) ? ' ' + pill('Fewer alerts than classrooms', 'warn') : ''}. Breaching tool ${yesNo(c.has_breaching_tool)} Ballistic shield ${yesNo(c.has_ballistic_shield)}</p>` +
      table(c.items || [], [
        { h: 'Item', html: i => `<b>${esc(i.label || i.kind || '')}</b>${i.label ? `<br><span class="muted small">${esc(i.kind)}</span>` : ''}` },
        { h: 'Where', v: i => i.location || '' },
        { h: 'State', html: i => tone(i.state) },
        { h: 'Last test', v: i => i.last_test ? `${day(i.last_test.on)}, ${i.last_test.passed ? 'passed' : 'failed'}` : 'None' },
        { h: 'Expires', v: i => i.expires_on ? day(i.expires_on) : '' },
        { h: '', html: i => `${c.can?.test && i.status === 'In service' ? btn('test', i.id, 'Record a test') : ''} ${c.can?.manage ? btn('equip', i.id, 'Change') : ''}` }],
        { empty: 'No equipment is recorded at this campus.', search: false }))).join('') +
    `<p class="muted small">Each item is tested every ${count(e.test_days, 'day', 'days')} unless it has its own number. That is the district's practice, not a number in the rules.</p>` + rules(e.rules);
}
