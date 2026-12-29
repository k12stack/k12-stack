// Safety and Security Stack, phases 1 to 3 (0260 to 0263): what the rules ask, the calendar of duties, doors and the weekly
// inspection, reports followed to their repair and re-check, and drills. Every screen reads a server function; the browser
// never reads an ss_ table. The words on each screen are app/safety-screens.js; this file asks the server and binds buttons.
// Design: docs/design/safety.md. Nothing here names a student, and no screen says the district meets the law.
import { main, esc, stackOn, day, rpc, act, head, bind, openDialog, closeDialog, formDialog, toast, peopleNames, fileDocument } from '../ui.js';
import * as S from '../safety-screens.js';
import * as R from '../safety-records.js';
import * as X from '../safety-response.js';
import * as V from '../safety-evidence.js';
import { todayIso, districtIso } from '../today.js';

const soft = async (p, d) => { try { const v = await p; return v ?? d; } catch { return d; } };
const blank = v => v === '' || v == null ? null : v;
const wo = words => stackOn('work_orders') ? words : '';     // only where there is a Maintenance to hear of it
const YES_NO = ['Yes', 'No'];
const yn = v => v === true ? 'Yes' : v === false ? 'No' : '';
const opt = list => list.map(([value, label]) => ({ value, label }));
// Kept while a screen redraws after a save.
let campus = null, doorTab = 'Inspections', reportShow = 'Open', calShow = 'Open', calCampus = '', setupTab = 'Campuses';
let planTab = 'Plans', auditTab = 'Findings', findShow = 'Open', equipCampus = '';
let evTab = 'Reports', evCampus = '', evYear = '', binderShow = 'Filed', binderCampus = '';
let teamTab = 'Teams', teamCampus = '', logShow = 'Open', eventShow = 'Coming', eventCampus = '', incTab = 'Incidents', incShow = 'Open', incCampus = '';

// The campuses this person may open, in the order Today lists them, and whether the district holds the sample data.
async function context() {
  const [t, sample] = await Promise.all([soft(rpc('ss_today'), null), soft(rpc('ss_sample'), false)]);
  const campuses = (t?.campuses || []).map(c => ({ campus: c.campus, name: c.name }));
  if (!campuses.some(c => c.campus === campus)) campus = campuses[0]?.campus || null;
  return { t, sample: sample === true, campuses };
}
const people = async () => Object.entries(await peopleNames()).map(([value, label]) => ({ value, label })).sort((a, b) => a.label.localeCompare(b.label));
const pickCampus = rerender => bind('#sscampus', 'change', (e, el) => { campus = el.value || null; rerender(); });
const reason = (title, fn, params, ok, label = 'Why', submit = 'Save') => formDialog(title,
  [{ name: 'r', label, type: 'textarea', required: true, full: true, help: 'A few words someone could read later. Never a student\'s name.' }], submit,
  f => act(fn, params(f.r), ok));

// ------------------------------------------------------------------------------------------------ Doors
async function inspectionDialog(walk, maintenance) {
  const fields = [
    { name: 'day', label: 'Day walked', type: 'date', value: walk.today, required: true, help: `Entered within ${walk.entry_days ?? 7} days of the walk.` },
    ...(maintenance ? [] : [{ name: 'hours', label: 'Walked during school hours', type: 'select', options: YES_NO, blank: 'Choose', required: true }]),
    ...S.walkFields(walk, maintenance),
    { name: 'note', label: 'Note', type: 'textarea', full: true, help: 'Never a person\'s name.' }];
  formDialog(maintenance ? `Maintenance check: ${walk.name}` : `Weekly exterior door inspection: ${walk.name}`, fields, 'Record it', f =>
    act('ss_record_inspection', { p_campus: walk.campus, p_kind: maintenance ? 'Twice-yearly maintenance check' : 'Weekly exterior doors', p_day: f.day,
      p_during_school_hours: maintenance ? true : f.hours === 'Yes', p_results: S.walkResults(walk, f, maintenance), p_note: blank(f.note) },
      r => Number(r.failed || 0) ? `Recorded. ${r.failed} problem${r.failed === 1 ? '' : 's'} reported, and the principal is told.` : 'Recorded. No problems.'),
    maintenance ? `Each item that does not work becomes a report${wo(', and a repair opens in Maintenance')}.`
      : `Every exterior door in use is on this list. A door that is not closed, latched and locked becomes a report${wo(', and a broken one opens a repair in Maintenance')}.`);
}
function doorDialog(r, d = {}) {
  const tri = [{ value: 'Yes', label: 'Yes' }, { value: 'No', label: 'No' }];
  formDialog(d.id ? `Door ${d.number}` : 'Add a door', [
    { name: 'number', label: 'Number', value: d.number, required: true, help: 'The number painted on the door.' },
    { name: 'kind', label: 'Kind', type: 'select', options: r.kinds || [], value: d.kind || 'Exterior', required: true },
    { name: 'location', label: 'Where it is', value: d.location, full: true },
    { name: 'numbered_outside', label: 'Numbered on the outside', type: 'select', options: tri, blank: 'Not checked', value: yn(d.numbered_outside) },
    { name: 'numbered_inside', label: 'Numbered on the inside', type: 'select', options: tri, blank: 'Not checked', value: yn(d.numbered_inside) },
    { name: 'primary_entrance', label: 'Primary entrance', type: 'select', options: tri, value: yn(d.primary_entrance) || 'No' },
    { name: 'in_use', label: 'In use', type: 'select', options: tri, value: d.in_use === false ? 'No' : 'Yes' },
    { name: 'note', label: 'Note', type: 'textarea', full: true, value: d.note }], 'Save', f =>
    act('ss_save_door', { p_id: d.id || null, p_campus: campus, p_fields: f }, 'Door saved'),
    'The door register carries the district\'s "Security confidential" mark.');
}
async function inspectorsDialog(r) {
  const list = await people(), named = new Set((r.inspectors || []).map(i => i.person));
  openDialog(`Who walks the weekly inspection: ${r.name || ''}`, `<p class="muted">Pick everyone who may record the weekly inspection here. Hold Ctrl or Command to pick more than one.</p>
    <form id="ssinsp"><select name="people" aria-label="People" multiple size="12" style="width:100%">${list.map(p => `<option value="${esc(p.value)}" ${named.has(p.value) ? 'selected' : ''}>${esc(p.label)}</option>`).join('')}</select>
    <div class="formactions"><button type="button" class="ghost" id="ssinspcancel">Cancel</button><button class="primary">Save</button></div></form>`, d => {
    d.querySelector('#ssinspcancel').addEventListener('click', closeDialog);
    d.querySelector('#ssinsp').addEventListener('submit', e => { e.preventDefault();
      act('ss_set_inspectors', { p_campus: campus, p_people: [...e.target.people.selectedOptions].map(o => o.value) }, 'Inspectors saved'); });
  });
}

// ------------------------------------------------------------------------------------------------ Drills
const drillDialog = (x, d, list) => formDialog(d?.id ? `Log the ${String(d.kind).toLowerCase()} drill` : 'Log a drill', S.DRILL_FIELDS(x, d || {}, list), 'Log it', f =>
  act('ss_log_drill', { p_id: d?.id || null, p_campus: campus, p_kind: d?.kind || f.kind, p_fields: S.drillFields(f) },
    r => r.counted ? 'Logged. It counts for this year\'s duty, which is now done.' : 'Logged. It counts for no open duty.'),
  'Counts and what was learned only. Never a student\'s name or whose accommodation it was.');
const planDialog = (x, list, { id = null, kind = '', day: when = '', led_by = '' } = {}) => formDialog(id ? 'Move the drill' : 'Plan a drill', [
  ...(id ? [] : [{ name: 'kind', label: 'Drill', type: 'select', options: x.kinds || [], value: kind, required: true }]),
  { name: 'day', label: 'Day', type: 'date', value: when, required: true },
  { name: 'led_by', label: 'Led by', type: 'select', options: list, blank: 'Not named yet', value: led_by }], id ? 'Move it' : 'Plan it', f =>
  act('ss_plan_drill', { p_id: id, p_campus: campus, p_kind: kind || f.kind, p_day: f.day, p_led_by: blank(f.led_by) }, id ? 'Drill moved' : 'Drill planned'));
const exerciseDialog = (e = {}) => formDialog(e.id ? `Exercise at ${e.campus_name}` : 'Plan an active threat exercise', [
  { name: 'planned_on', label: 'Planned for', type: 'date', value: e.planned_on, required: true },
  { name: 'notice_sent_on', label: 'Day parents were told', type: 'date', value: e.notice_sent_on },
  { name: 'notice_how', label: 'How parents were told', value: e.notice_how },
  { name: 'opt_in', label: 'Students take part only if a parent opts them in', type: 'select', options: YES_NO, blank: 'Not decided', value: yn(e.opt_in) },
  { name: 'announced', label: 'Announced to students and staff', type: 'select', options: YES_NO, blank: 'Not decided', value: yn(e.announced) },
  { name: 'held_on', label: 'Held on', type: 'date', value: e.held_on },
  { name: 'review_done_on', label: 'Review done on', type: 'date', value: e.review_done_on },
  { name: 'data_sent_on', label: 'Results sent to the Texas School Safety Center on', type: 'date', value: e.data_sent_on },
  { name: 'cancelled_on', label: 'Cancelled on', type: 'date', value: e.cancelled_on },
  { name: 'note', label: 'Note', type: 'textarea', full: true, value: e.note }], 'Save', f =>
  act('ss_save_exercise', { p_id: e.id || null, p_campus: e.campus || campus, p_fields: f }, 'Exercise saved'),
  'Nothing is sent to parents from here. The notice\'s wording waits for the district\'s counsel to approve it.');


// ------------------------------------------------------------------------------------------------ Plans, committee, audits, people, equipment (0264 to 0266)
const TRI = opt([['Yes', 'Yes'], ['No', 'No']]);
const triField = (name, label, v) => ({ name, label, type: 'select', options: TRI, blank: 'Not answered', value: yn(v) });
const today = x => x?.today || todayIso();
function planDialogFor(x, campuses, p = {}, parent = null) {
  const kind = p.kind || (parent ? 'Annex' : x.can?.district ? 'District plan' : 'Campus plan');
  const kinds = parent || p.kind === 'Annex' ? ['Annex'] : x.can?.district ? ['District plan', 'Campus plan'] : ['Campus plan'];
  formDialog(p.id ? `Change: ${p.title || p.kind}` : parent ? `Add an annex to ${parent.title}` : 'Add a plan', [
    { name: 'kind', label: 'Kind', type: 'select', options: kinds, value: kind, required: true },
    ...(kind === 'Annex' ? [] : [{ name: 'campus', label: 'Campus', type: 'select', options: opt(campuses.map(c => [c.campus, c.name])), blank: 'The district', value: p.campus || '', help: 'A campus plan names its campus. The district plan names none.' }]),
    { name: 'title', label: 'Title', value: p.title, required: true, full: true },
    { name: 'version', label: 'Version', value: p.version },
    { name: 'status', label: 'State', type: 'select', options: ['Draft', 'Adopted', 'Replaced'], value: p.status || 'Draft', required: true },
    { name: 'adopted_on', label: 'Adopted on', type: 'date', value: p.adopted_on },
    { name: 'adopted_by', label: 'Adopted by', value: p.adopted_by, help: 'A body or a title, such as "Board, regular meeting".' },
    { name: 'held_at', label: 'Where the signed copy is kept', value: p.held_at, full: true, help: 'A place, never a link.' },
    ...(kind === 'Annex' && x.can?.restricted ? [triField('restricted', 'Restricted (only people the district named may open it)', p.restricted)] : []),
    ...(kind === 'Annex' ? [] : (x.covers || []).map(t => triField('c_' + t.key, `Covers: ${t.label}`, p.covers?.[t.key]))),
    { name: 'note', label: 'Note', type: 'textarea', full: true, value: p.note }], 'Save', f => {
      const covers = Object.fromEntries((x.covers || []).filter(t => ('c_' + t.key) in f).map(t => [t.key, f['c_' + t.key] || null]));
      return act('ss_save_plan', { p_id: p.id || null, p_campus: blank(f.campus) || parent?.campus || null, p_fields: { kind: f.kind, parent: parent?.id || p.parent || null, title: f.title,
        version: blank(f.version), status: f.status, adopted_on: blank(f.adopted_on), adopted_by: blank(f.adopted_by), held_at: blank(f.held_at), restricted: f.restricted || 'No', covers, note: blank(f.note) } }, 'Plan saved');
    }, 'The plan itself stays in its signed copy. This record keeps its version, adoption, yearly review and what it covers.');
}
const requestDialog = (x, r = {}) => formDialog(r.id ? 'Change the request' : 'Record a request from the Center', [
  { name: 'received_on', label: 'Day the request came', type: 'date', value: r.received_on || today(x), required: true },
  { name: 'sent_on', label: 'Day the plan was sent', type: 'date', value: r.sent_on },
  { name: 'findings_on', label: 'Day the Center sent what it found', type: 'date', value: r.findings_on },
  { name: 'findings', label: 'How many findings', type: 'number', min: 0, value: r.findings },
  { name: 'fixed_on', label: 'Day they were corrected', type: 'date', value: r.fixed_on },
  { name: 'note', label: 'Note', type: 'textarea', full: true, value: r.note }], 'Save', f =>
  act('ss_save_plan_request', { p_id: r.id || null, p_fields: { ...f, findings: blank(f.findings) } }, 'Saved'));
const sitePlanDialog = (s, p = {}) => formDialog(p.id ? 'Change the site plan' : 'Record the site plan', [
  { name: 'drawn_on', label: 'Drawn or last corrected on', type: 'date', value: p.drawn_on || today(s), required: true },
  { name: 'version', label: 'Version', value: p.version },
  triField('true_north', 'Oriented to true north', p.true_north), triField('door_numbers', 'Door numbers shown', p.door_numbers),
  triField('in_main_office', 'A copy in the main office', p.in_main_office),
  ...(s.storage ? [{ name: 'file_ref', label: 'File name', value: p.file_ref, help: 'The name of the file the district keeps. Never a link.' }] : []),
  { name: 'note', label: 'Note', type: 'textarea', full: true, value: p.note }], 'Save', f =>
  act('ss_save_site_plan', { p_id: p.id || null, p_campus: campus, p_fields: f }, 'Site plan saved'), 'A new plan replaces the one before it.');
const shareDialog = (s, id) => formDialog('Record a copy sent', [
  { name: 'agency', label: 'Kind of agency', type: 'select', options: s.agencies || [], required: true },
  { name: 'agency_name', label: 'Agency', full: true },
  { name: 'sent_on', label: 'Sent on', type: 'date', value: today(s), required: true },
  { name: 'walkthrough_offered_on', label: 'Walk-through offered on', type: 'date' },
  { name: 'walkthrough_on', label: 'Walk-through held on', type: 'date' },
  { name: 'note', label: 'Note', type: 'textarea', full: true }], 'Save', f => act('ss_share_site_plan', { p_site_plan: id, p_fields: f }, 'Recorded'));
const spaceDialog = (s, v = {}) => formDialog(v.id ? `Change: ${v.space}` : 'Add a space', [
  { name: 'space', label: 'Space', value: v.space, required: true, full: true, help: 'For example "New wing, rooms 300 to 320".' },
  { name: 'kind', label: 'It is', type: 'select', options: ['New', 'Acquired', 'Substantially renovated'], value: v.kind, required: true },
  { name: 'occupancy_on', label: 'Day students first use it', type: 'date', value: v.occupancy_on, required: true },
  { name: 'reviewed_on', label: 'Security review on', type: 'date', value: v.reviewed_on },
  { name: 'reviewed_by', label: 'Reviewed by', value: v.reviewed_by, help: 'A title or a firm, never a link.' },
  { name: 'certified_on', label: 'Certified to the agency on', type: 'date', value: v.certified_on },
  { name: 'note', label: 'Note', type: 'textarea', full: true, value: v.note }], 'Save', f => act('ss_save_space_review', { p_id: v.id || null, p_campus: campus, p_fields: f }, 'Saved'));
// A meeting's agenda, one item to a line. "Closed: title | ground" marks an item heard in closed session.
const agenda = text => String(text || '').split('\n').map(l => l.trim()).filter(Boolean).map(l => {
  const m = l.match(/^closed:\s*(.*?)\s*\|\s*(.*)$/i);
  return m ? { title: m[1], session: 'Closed', closed_basis: m[2] } : { title: l.replace(/^open:\s*/i, ''), session: 'Open' };
});
const agendaText = items => (items || []).map(i => i.session === 'Closed' ? `Closed: ${i.title} | ${i.closed_basis || ''}` : i.title).join('\n');
function seatsDialog(c) {
  const rows = [...(c.seats || []), ...(c.vacant || []).map(seat => ({ seat, holder: '' })), { seat: '', holder: '' }, { seat: '', holder: '' }];
  formDialog('Change the seats', rows.flatMap((r, i) => [
    { name: `s${i}`, label: 'Seat', type: 'select', options: c.seat_kinds || [], blank: 'No seat', value: r.seat },
    { name: `h${i}`, label: 'Held by', value: r.holder, help: i === 0 ? 'A name or a title. Clear it to end the seat.' : '' }]), 'Save', f =>
    act('ss_set_committee', { p_seats: rows.map((r, i) => ({ seat: f[`s${i}`], holder: (f[`h${i}`] || '').trim(), person: r.person || null }))
      .filter(r => r.seat && r.holder) }, 'Seats saved'), 'A seat left out ends today.');
}
const meetingDialog = (c, m = {}) => formDialog(m.id ? 'Change the meeting' : 'Schedule a meeting', [
  { name: 'meets_on', label: 'Day', type: 'date', value: m.meets_on, required: true },
  { name: 'notice_posted_on', label: 'Notice posted on', type: 'date', value: m.notice_posted_on },
  { name: 'items', label: 'Agenda, one item to a line', type: 'textarea', full: true, value: agendaText(m.items),
    help: 'Write "Closed: title | ground" for an item heard in closed session. Closed items stay out of the public packet.' },
  { name: 'note', label: 'Note', type: 'textarea', full: true, value: m.note }], 'Save', f =>
  act('ss_save_meeting', { p_id: m.id || null, p_fields: { meets_on: f.meets_on, notice_posted_on: blank(f.notice_posted_on), note: blank(f.note), items: agenda(f.items) } }, 'Meeting saved'),
  c.notice_counsel || '');
const closeMeetingDialog = (c, m) => formDialog(`What happened on ${day(m.meets_on)}`, [
  { name: 'held', label: 'Held', type: 'select', options: opt([['Yes', 'It was held'], ['No', 'It was cancelled']]), required: true, blank: 'Choose' },
  { name: 'on', label: 'Day', type: 'date', value: m.meets_on, required: true },
  ...(m.items || []).map(i => ({ name: 'o_' + i.id, label: `Outcome: ${i.title}`, full: true })),
  { name: 'note', label: 'Note', type: 'textarea', full: true }], 'Save', f =>
  act('ss_close_meeting', { p_id: m.id, p_held: f.held === 'Yes', p_on: f.on, p_note: blank(f.note),
    p_outcomes: (m.items || []).map(i => ({ item: i.id, outcome: f['o_' + i.id] || '' })) }, 'Recorded'));
const auditDialog = (a, campuses, x = {}) => formDialog(x.id ? 'Change the audit' : 'Record an audit', [
  { name: 'kind', label: 'Kind', type: 'select', options: a.kinds || [], value: x.kind, required: true },
  { name: 'title', label: 'Title', value: x.title, full: true },
  { name: 'campus', label: 'Campus', type: 'select', options: opt(campuses.map(c => [c.campus, c.name])), blank: 'The district', value: x.campus || '' },
  ...[['notice_on', 'Notice came'], ['started_on', 'Started'], ['finished_on', 'Finished'], ['report_on', 'Report came'], ['board_reported_on', 'Reported to the board'],
    ['center_reported_on', 'Reported to the Center']].map(([name, label]) => ({ name, label, type: 'date', value: x[name] })),
  { name: 'kept_at', label: 'Where the report is kept', value: x.kept_at, full: true, help: 'A place, never the report\'s text or a link.' },
  { name: 'note', label: 'Note', type: 'textarea', full: true, value: x.note }], 'Save', f =>
  act('ss_save_audit', { p_id: x.id || null, p_fields: Object.fromEntries(Object.entries(f).map(([k, v]) => [k, blank(v)])) }, 'Audit saved'));
const findingDialog = (a, campuses, list, audit) => formDialog('Add a finding', [
  { name: 'campus', label: 'Campus', type: 'select', options: opt(campuses.map(c => [c.campus, c.name])), blank: 'The district', value: audit.campus || '' },
  { name: 'area', label: 'Area', type: 'select', options: a.areas || [], required: true },
  { name: 'summary', label: 'What was found', type: 'textarea', full: true, required: true, help: 'One or two lines. Never a person\'s name.' },
  { name: 'found_on', label: 'Found on', type: 'date', value: audit.report_on || today(a), required: true },
  { name: 'due_on', label: 'Due', type: 'date', help: `Left empty, a state finding is due ${a.finding_days || 60} days after it was found.` },
  { name: 'owner', label: 'Owner', type: 'select', options: list, blank: 'The campus principal' }], 'Add it', f =>
  act('ss_add_finding', { p_audit: audit.id, p_fields: Object.fromEntries(Object.entries(f).map(([k, v]) => [k, blank(v)])) },
    'Finding added. A state finding goes on a board agenda.'));
const STEPS = opt([['board_item', 'Put on a board agenda'], ['doors_fixed', 'Door defects fixed'], ['staff_trained', 'Staff trained'], ['plan_sent', 'Improvement plan sent to the agency'],
  ['committee_reviewed', 'Reviewed at a committee meeting']]);
const coverageDialog = (p, c) => formDialog(`Officers at ${c.name}, ${p.year}`, [
  { name: 'how', label: 'How the campus is covered', type: 'select', options: ['Armed officer present', 'Good cause exception'], value: c.how, required: true },
  { name: 'officer_kind', label: 'Kind of officer', type: 'select', options: ['District police officer', 'School resource officer', 'Contracted peace officer', 'School marshal', 'Mixed'], blank: 'None', value: c.officer_kind },
  { name: 'officers', label: 'How many officers', type: 'number', min: 0, value: c.officers, help: 'A count, never names.' },
  { name: 'alternative_standard', label: 'The board\'s alternative standard', type: 'textarea', full: true, value: c.alternative_standard, help: 'For a good cause exception: in a line, or where it is kept.' },
  { name: 'board_claimed_on', label: 'Board claimed the exception on', type: 'date', value: c.board_claimed_on },
  { name: 'note', label: 'Note', type: 'textarea', full: true, value: c.note }], 'Save', f =>
  act('ss_save_coverage', { p_campus: c.campus, p_year: p.year, p_fields: Object.fromEntries(Object.entries(f).map(([k, v]) => [k, blank(v)])) }, 'Saved'));
const equipDialog = (e, campuses, i = {}, at = null) => formDialog(i.id ? `Change: ${i.label || i.kind}` : 'Add equipment', [
  ...(i.id ? [] : [{ name: 'campus', label: 'Campus', type: 'select', options: opt(campuses.map(c => [c.campus, c.name])), value: at || campus, required: true }]),
  { name: 'kind', label: 'Kind', type: 'select', options: e.kinds || [], value: i.kind, required: true },
  { name: 'label', label: 'Name', value: i.label },
  { name: 'location', label: 'Where it is', value: i.location, full: true },
  { name: 'tag', label: 'Asset tag', value: i.tag },
  { name: 'installed_on', label: 'Installed on', type: 'date', value: i.installed_on },
  { name: 'expires_on', label: 'Expires on', type: 'date', value: i.expires_on },
  { name: 'test_days', label: 'Test every so many days', type: 'number', min: 1, value: i.test_days, help: `Left empty, the district's ${e.test_days || 90} days.` },
  { name: 'status', label: 'State', type: 'select', options: ['In service', 'Out of service', 'Removed'], value: i.status || 'In service' }], 'Save', f =>
  act('ss_save_equipment', { p_id: i.id || null, p_campus: i.id ? null : f.campus, p_fields: Object.fromEntries(Object.entries(f).filter(([k]) => k !== 'campus').map(([k, v]) => [k, blank(v)])) }, 'Saved'));


// ------------------------------------------------------------------------------------------------ Reunification roster
// The roster opens in a dialog for the one person named for the campus. Every opening is logged by the server.
async function rosterDialog(id) {
  const r = await soft(rpc('ss_reunification', { p_id: id }), null);
  openDialog(r ? `Reunification at ${r.site || ''}` : 'Reunification', X.rosterHtml(r), d => {
    const rows = Object.fromEntries((r?.roster || []).map(s => [s.student, s]));
    d.querySelectorAll('[data-release]').forEach(b => b.addEventListener('click', () => { const s = rows[b.dataset.release] || {};
      formDialog(`Release ${s.name || 'the student'}`, [
        { name: 'adult', label: 'Released to', type: 'select', options: [...(s.pickup_adults || []), ...(s.pickup_ask_first || []), 'Someone else'], blank: 'Choose', required: true },
        { name: 'other', label: 'If someone else, their name', full: true },
        { name: 'id_checked', label: 'Photo identification checked', type: 'select', options: YES_NO, blank: 'Choose', required: true },
        { name: 'reason', label: 'Why this adult', type: 'textarea', full: true, help: `Needed for someone not listed${s.pickup_ask_first?.length ? `, and for ${s.pickup_ask_first.join(' or ')}: say who in the office cleared it` : ''}.` }], 'Release', async f => {
        const to = f.adult === 'Someone else' ? f.other : f.adult;
        try { await rpc('ss_release_student', { p_id: id, p_student: s.student, p_released_to: to, p_id_checked: f.id_checked === 'Yes', p_reason: blank(f.reason) });
          toast('Released', 'ok'); rosterDialog(id); } catch (err) { toast(err.message, 'bad'); }
      }); }));
  });
}

const pages = {
  async Today() {
    const { t, sample } = await context();
    main().innerHTML = S.todayHtml(t, { sample });
    bind('#ssbuild', 'click', () => act('ss_build_calendar', {}, r => `${r.added} duties added for the ${r.year} school year`));
  },

  async Calendar() {
    const { campuses, sample } = await context();
    const c = await soft(rpc('ss_calendar', { p_campus: blank(calCampus), p_year: null, p_show: calShow }), null);
    main().innerHTML = S.calendarHtml(c, { show: calShow, campus: calCampus, campuses, sample });
    const items = Object.fromEntries((c?.items || []).map(i => [i.id, i])), list = c?.can_manage ? await people() : [];
    bind('[data-tab]', 'click', (e, el) => { calShow = el.dataset.tab; pages.Calendar(); });
    bind('#sscampus', 'change', (e, el) => { calCampus = el.value; pages.Calendar(); });
    bind('#ssbuild', 'click', () => act('ss_build_calendar', {}, r => `${r.added} duties added for the ${r.year} school year`));
    bind('[data-done]', 'click', (e, el) => { const i = items[el.dataset.done];
      formDialog(`Mark done: ${i.title}`, [
        { name: 'done_on', label: 'Day it was done', type: 'date', value: c.today, required: true },
        { name: 'evidence', label: 'What proves it was done', type: 'textarea', required: true, full: true, help: 'Where the record is kept: minutes, a signed form, a file name.' },
        { name: 'note', label: 'Note', full: true }], 'Mark done', f =>
        act('ss_complete_item', { p_id: i.id, p_done_on: f.done_on, p_evidence: f.evidence, p_note: blank(f.note) }, 'Marked done'),
        S.ruleLine(i.rule)); });
    bind('[data-item]', 'click', (e, el) => { const i = items[el.dataset.item];
      formDialog(`Change: ${i.title}`, [
        { name: 'due_on', label: 'Due', type: 'date', value: i.due_on },
        { name: 'owner', label: 'Owner', type: 'select', options: list, blank: 'Nobody yet', value: i.owner },
        { name: 'status', label: 'State', type: 'select', options: opt([['Open', 'Open'], ['Not applicable', 'Does not apply to this campus']]), value: i.status === 'Not applicable' ? 'Not applicable' : 'Open' },
        { name: 'note', label: 'Why', type: 'textarea', full: true, value: i.note, help: 'Needed when a due date moves or a duty does not apply.' }], 'Save', f =>
        act('ss_set_item', { p_id: i.id, p_fields: { due_on: f.due_on, owner: blank(f.owner), status: f.status, note: blank(f.note) } }, 'Saved'),
        S.ruleLine(i.rule)); });
  },

  async Doors() {
    const { campuses, sample } = await context();
    if (!campus) { main().innerHTML = S.doorsHtml({ campuses }); return; }
    let body = '', after = () => {};
    if (doorTab === 'Register') {
      const r = await soft(rpc('ss_doors', { p_campus: campus }), null), by = Object.fromEntries((r?.doors || []).map(d => [d.id, d]));
      body = S.registerHtml(r);
      after = () => { bind('[data-door]', 'click', (e, el) => doorDialog(r, by[el.dataset.door])); bind('#ssinspectors', 'click', () => inspectorsDialog(r)); };
    } else if (doorTab === 'Reports') {
      const x = await soft(rpc('ss_deficiencies', { p_campus: campus, p_show: reportShow }), null), by = Object.fromEntries((x?.reports || []).map(d => [d.id, d]));
      body = S.reportsHtml(x, { show: reportShow });
      after = () => {
        bind('[data-show]', 'click', (e, el) => { reportShow = el.dataset.show; pages.Doors(); });
        bind('[data-recheck]', 'click', (e, el) => { const d = by[el.dataset.recheck];
          formDialog(`Re-check: ${d.what}`, [{ name: 'ok', label: 'What you found', type: 'select', options: opt([['Yes', 'It works now'], ['No', 'It still does not work']]), blank: 'Choose', required: true },
            { name: 'note', label: 'Note', type: 'textarea', full: true, help: 'Needed when it still does not work.' }], 'Record the re-check', f =>
            act('ss_recheck_deficiency', { p_id: d.id, p_ok: f.ok === 'Yes', p_note: blank(f.note) }, r => r.status === 'Closed' ? 'Re-checked. The report is closed.' : stackOn('work_orders') ? 'Re-checked. The repair goes back to Maintenance.' : 'Re-checked. The report is open again.'),
            'Look at the door yourself. Someone other than the person who fixed it records the re-check.'); });
        bind('[data-fixed]', 'click', (e, el) => reason('Mark fixed', 'ss_mark_fixed', n => ({ p_id: el.dataset.fixed, p_note: n }), 'Marked fixed. It waits for a re-check by someone else.', 'What was done'));
        bind('[data-resend]', 'click', (e, el) => reason('Send to Maintenance again', 'ss_resend_deficiency', n => ({ p_id: el.dataset.resend, p_reason: n }), 'Sent to Maintenance'));
        bind('[data-notdef]', 'click', (e, el) => reason('Close as not a deficiency', 'ss_close_not_deficiency', n => ({ p_id: el.dataset.notdef, p_reason: n }), 'Closed'));
        bind('[data-steps]', 'click', (e, el) => openDialog(`History: ${by[el.dataset.steps]?.what || 'report'}`, S.stepsHtml(by[el.dataset.steps])));
      };
    } else {
      const [wk, walk] = await Promise.all([soft(rpc('ss_door_weeks', { p_campus: campus, p_weeks: 12 }), null), soft(rpc('ss_door_walk', { p_campus: campus }), null)]);
      body = S.inspectionsHtml(wk, walk);
      after = () => {
        bind('#sswalk', 'click', () => inspectionDialog(walk, false));
        bind('#ssmaint', 'click', () => inspectionDialog(walk, true));
        bind('[data-insp]', 'click', async (e, el) => openDialog('Inspection', S.inspectionHtml(await soft(rpc('ss_inspection', { p_id: el.dataset.insp }), null))));
        bind('[data-weeknote]', 'click', (e, el) => reason(`Week of ${day(el.dataset.weeknote)}: why no inspection counts`, 'ss_note_week',
          n => ({ p_campus: campus, p_week: el.dataset.weeknote, p_reason: n }), 'Reason saved. The week still shows no inspection.', 'Why'));
      };
    }
    main().innerHTML = S.doorsHtml({ campuses, campus, tab: doorTab, body, sample });
    pickCampus(pages.Doors);
    bind('[data-tab]', 'click', (e, el) => { doorTab = el.dataset.tab; pages.Doors(); });
    after();
  },

  async Drills() {
    const { campuses, sample } = await context();
    if (!campus) { main().innerHTML = S.drillsHtml(null, { campuses }); return; }
    const [x, ex] = await Promise.all([soft(rpc('ss_drills', { p_campus: campus }), null), soft(rpc('ss_exercises', { p_campus: campus }), null)]);
    main().innerHTML = S.drillsHtml(x, { campuses, campus, exercises: ex, sample });
    pickCampus(pages.Drills);
    if (!x) return;
    const by = Object.fromEntries((x.drills || []).map(d => [d.id, d])), exs = Object.fromEntries((ex?.exercises || []).map(e => [e.id, e]));
    const list = x.can?.record ? await people() : [];
    bind('#sslog', 'click', () => drillDialog(x, null, list));
    bind('#ssplan', 'click', () => planDialog(x, list));
    bind('[data-plan]', 'click', (e, el) => planDialog(x, list, { kind: el.dataset.plan, day: el.dataset.day }));
    bind('[data-logplanned]', 'click', (e, el) => drillDialog(x, by[el.dataset.logplanned], list));
    bind('[data-move]', 'click', (e, el) => { const d = by[el.dataset.move]; planDialog(x, list, { id: d.id, kind: d.kind, day: d.planned_on, led_by: d.led_by }); });
    bind('[data-cancel]', 'click', (e, el) => reason('Cancel the drill', 'ss_cancel_drill', n => ({ p_id: el.dataset.cancel, p_reason: n }), 'Drill cancelled'));
    bind('[data-void]', 'click', (e, el) => reason('Take back a logged drill', 'ss_void_drill', n => ({ p_id: el.dataset.void, p_reason: n }),
      'Taken back. The duty it counted for is open again.', 'Why it should not count', 'Take it back'));
    bind('[data-follow]', 'click', (e, el) => reason('Close the follow-up', 'ss_close_followup', n => ({ p_id: el.dataset.follow, p_note: n }), 'Follow-up closed', 'What was done'));
    bind('#ssexercise', 'click', () => exerciseDialog());
    bind('[data-exercise]', 'click', (e, el) => exerciseDialog(exs[el.dataset.exercise]));
  },

  async Plans() {
    const { campuses, sample } = await context();
    const x = await soft(rpc('ss_plans', { p_campus: null }), null);
    let body = '', after = () => {};
    if (planTab === 'Site plans') {
      const s = campus ? await soft(rpc('ss_site_plans', { p_campus: campus }), null) : null;
      body = campus ? R.siteHtml(s) : '<div class="empty">You have no campus to open here.</div>';
      const spaces = Object.fromEntries((s?.spaces || []).map(v => [v.id, v])), plans = Object.fromEntries((s?.plans || []).map(p => [p.id, p]));
      after = () => { pickCampus(pages.Plans); bind('#ssaddsite', 'click', () => sitePlanDialog(s)); bind('[data-site]', 'click', (e, el) => sitePlanDialog(s, plans[el.dataset.site]));
        bind('[data-share]', 'click', (e, el) => shareDialog(s, el.dataset.share)); bind('#ssaddspace', 'click', () => spaceDialog(s)); bind('[data-space]', 'click', (e, el) => spaceDialog(s, spaces[el.dataset.space])); };
    } else if (planTab === 'Center review') {
      body = R.requestsHtml(x);
      const reqs = Object.fromEntries((x?.requests || []).map(r => [r.id, r]));
      after = () => { bind('#ssaddrequest', 'click', () => requestDialog(x)); bind('[data-request]', 'click', (e, el) => requestDialog(x, reqs[el.dataset.request])); };
    } else {
      body = R.plansListHtml(x);
      const all = Object.fromEntries((x?.plans || []).flatMap(p => [p, ...(p.annexes || [])]).map(p => [p.id, p]));
      after = () => { bind('#ssaddplan', 'click', () => planDialogFor(x, campuses));
        bind('[data-plan]', 'click', (e, el) => planDialogFor(x, campuses, all[el.dataset.plan]));
        bind('[data-annex]', 'click', (e, el) => planDialogFor(x, campuses, {}, all[el.dataset.annex]));
        bind('[data-review]', 'click', (e, el) => formDialog('Record a review', [
          { name: 'on', label: 'Reviewed on', type: 'date', value: today(x), required: true },
          { name: 'changes', label: 'What changed', type: 'textarea', full: true, required: true, help: 'Or write "No changes".' }], 'Save', f =>
          act('ss_review_plan', { p_plan: el.dataset.review, p_reviewed_on: f.on, p_changes: f.changes }, 'Review recorded'))); };
    }
    main().innerHTML = R.plansHtml({ x, tab: planTab, body, campuses, campus, sample });
    bind('[data-tab]', 'click', (e, el) => { planTab = el.dataset.tab; pages.Plans(); });
    after();
  },

  async Committee() {
    const { sample } = await context();
    const c = await soft(rpc('ss_committee'), null);
    main().innerHTML = R.committeeHtml(c, { sample });
    if (!c) return;
    const ms = Object.fromEntries((c.meetings || []).map(m => [m.id, m]));
    bind('#ssseats', 'click', () => seatsDialog(c));
    bind('#ssmeeting', 'click', () => meetingDialog(c));
    bind('[data-meeting]', 'click', (e, el) => meetingDialog(c, ms[el.dataset.meeting]));
    bind('[data-close]', 'click', (e, el) => closeMeetingDialog(c, ms[el.dataset.close]));
    bind('[data-minutes]', 'click', (e, el) => formDialog('Minutes approved', [{ name: 'on', label: 'Approved on', type: 'date', value: today(c), required: true }], 'Save', f =>
      act('ss_approve_minutes', { p_id: el.dataset.minutes, p_on: f.on }, 'Recorded')));
  },

  async 'Audits and findings'() {
    const { campuses, sample } = await context();
    const a = await soft(rpc('ss_audits'), null);
    if (!a) auditTab = 'Findings';
    let body = '', after = () => {};
    if (auditTab === 'Audits') {
      body = R.auditListHtml(a);
      const by = Object.fromEntries((a?.audits || []).map(x => [x.id, x])), list = await people();
      after = () => { bind('#ssaddaudit', 'click', () => auditDialog(a, campuses)); bind('[data-audit]', 'click', (e, el) => auditDialog(a, campuses, by[el.dataset.audit]));
        bind('[data-finding]', 'click', (e, el) => findingDialog(a, campuses, list, by[el.dataset.finding])); };
    } else if (auditTab === 'Certification') {
      body = R.certHtml(a);
      after = () => bind('#sscertify', 'click', () => formDialog('Record the yearly certification', [
        { name: 'on', label: 'Certified on', type: 'date', value: today(a), required: true },
        { name: 'by', label: 'Certified by', required: true, help: 'A title, such as "Superintendent".' },
        { name: 'allotment', label: 'The school safety allotment was used as the law allows', type: 'select', options: TRI, blank: 'Choose', required: true },
        { name: 'kept_at', label: 'Where the signed copy is kept', full: true },
        { name: 'note', label: 'Note', type: 'textarea', full: true }], 'Save', f =>
        act('ss_certify', { p_on: f.on, p_certified_by: f.by, p_allotment: f.allotment === 'Yes', p_kept_at: blank(f.kept_at), p_note: blank(f.note) }, 'Certification recorded'),
        'Record what was signed. K12 Stack does not sign or file anything.'));
    } else {
      const x = await soft(rpc('ss_findings', { p_campus: null, p_show: findShow }), null), list = x?.can?.work ? await people() : [];
      body = R.findingsHtml(x, { show: findShow });
      after = () => {
        bind('[data-show]', 'click', (e, el) => { findShow = el.dataset.show; pages['Audits and findings'](); });
        bind('[data-step]', 'click', (e, el) => formDialog('Record a step', [
          { name: 'step', label: 'Step', type: 'select', options: STEPS, required: true, blank: 'Choose' },
          { name: 'on', label: 'Done on', type: 'date', value: today(x), required: true }], 'Save', f =>
          act('ss_finding_step', { p_id: el.dataset.step, p_step: f.step, p_on: f.on }, 'Step recorded')));
        bind('[data-action]', 'click', (e, el) => formDialog('Add a corrective action', [
          { name: 'what', label: 'What will be done', type: 'textarea', full: true, required: true },
          { name: 'owner', label: 'Owner', type: 'select', options: list, blank: 'Nobody yet' },
          { name: 'due_on', label: 'Due', type: 'date' }], 'Add it', f =>
          act('ss_save_action', { p_id: null, p_finding: el.dataset.action, p_what: f.what, p_owner: blank(f.owner), p_due_on: blank(f.due_on) }, 'Action added')));
        bind('[data-finish]', 'click', (e, el) => reason('Mark the action done', 'ss_finish_action', n => ({ p_id: el.dataset.finish, p_on: today(x), p_note: n }), 'Done', 'What was done'));
        bind('[data-closefinding]', 'click', (e, el) => reason('Close the finding', 'ss_close_finding', n => ({ p_id: el.dataset.closefinding, p_proof: n }),
          'Finding closed', 'What proves it is corrected', 'Close it'));
      };
    }
    main().innerHTML = R.auditsHtml({ a, tab: auditTab, body, sample });
    bind('[data-tab]', 'click', (e, el) => { auditTab = el.dataset.tab; pages['Audits and findings'](); });
    after();
  },

  async People() {
    const { sample } = await context();
    const p = await soft(rpc('ss_people'), null);
    main().innerHTML = R.peopleHtml(p, { sample });
    if (!p) return;
    const by = Object.fromEntries((p.coverage || []).map(c => [c.campus, c]));
    bind('[data-coverage]', 'click', (e, el) => coverageDialog(p, by[el.dataset.coverage]));
    bind('#sstraining', 'click', () => formDialog('Record a training count', [
      { name: 'as_of', label: 'As of', type: 'date', value: today(p), required: true },
      { name: 'in_scope', label: 'Staff in scope', type: 'number', min: 0, required: true },
      { name: 'trained', label: 'Of them, trained', type: 'number', min: 0, required: true },
      { name: 'kept_at', label: 'Where the list of names is kept', full: true, help: 'The names stay in the training system. This keeps only the count.' }], 'Save', f =>
      act('ss_save_training_count', { p_as_of: f.as_of, p_in_scope: Number(f.in_scope), p_trained: Number(f.trained), p_kept_at: blank(f.kept_at) }, 'Count recorded')));
    bind('#sslogpeople', 'click', async () => { const list = await people(); formDialog('Record an appointment or meeting', [
      { name: 'kind', label: 'What happened', type: 'select', options: ['Public information officer appointed', 'Public information officer certified', 'Public information officer continuing education',
        'Marshal regulations adopted', 'Sheriff meeting attended'], required: true },
      { name: 'on', label: 'On', type: 'date', value: today(p), required: true },
      { name: 'person', label: 'Who', type: 'select', options: list, blank: 'Nobody named' },
      { name: 'note', label: 'Note', type: 'textarea', full: true }], 'Save', f =>
      act('ss_log_people', { p_kind: f.kind, p_on: f.on, p_person: blank(f.person), p_note: blank(f.note) }, 'Recorded')); });
  },

  async Equipment() {
    const { campuses, sample } = await context();
    const e = await soft(rpc('ss_equipment', { p_campus: blank(equipCampus) }), null);
    main().innerHTML = R.equipmentHtml(e, { campuses, campus: equipCampus, sample });
    bind('#sscampus', 'change', (ev, el) => { equipCampus = el.value; pages.Equipment(); });
    if (!e) return;
    const items = Object.fromEntries((e.campuses || []).flatMap(c => c.items || []).map(i => [i.id, i]));
    bind('#ssaddequip', 'click', () => equipDialog(e, campuses.filter(c => (e.campuses || []).some(x => x.campus === c.campus && x.can?.manage)), {}, equipCampus || null));
    bind('[data-equip]', 'click', (ev, el) => equipDialog(e, campuses, items[el.dataset.equip]));
    bind('[data-test]', 'click', (ev, el) => formDialog(`Test: ${items[el.dataset.test]?.label || items[el.dataset.test]?.kind}`, [
      { name: 'on', label: 'Tested on', type: 'date', value: today(e), required: true },
      { name: 'passed', label: 'Result', type: 'select', options: opt([['Yes', 'It works'], ['No', 'It does not work']]), blank: 'Choose', required: true },
      { name: 'note', label: 'Note', type: 'textarea', full: true, help: 'Needed when it does not work.' }], 'Record the test', f =>
      act('ss_test_equipment', { p_id: el.dataset.test, p_on: f.on, p_passed: f.passed === 'Yes', p_note: blank(f.note) },
        r => f.passed === 'Yes' ? 'Recorded' : `Recorded. A report is open${wo(', and a repair opens in Maintenance')}.`)));
  },

  async 'Threat teams'() {
    const { campuses, sample } = await context();
    if (!campuses.some(c => c.campus === teamCampus)) teamCampus = campuses[0]?.campus || '';
    let body = '', after = () => {};
    if (teamTab === 'Process log') {
      const x = teamCampus ? await soft(rpc('ss_threat_log', { p_campus: teamCampus, p_show: logShow }), null) : null;
      body = X.threatLogHtml(x, { campuses, campus: teamCampus, show: logShow });
      const by = Object.fromEntries((x?.entries || []).map(e => [e.id, e]));
      after = () => {
        bind('#sscampus', 'change', (e, el) => { teamCampus = el.value; pages['Threat teams'](); });
        bind('[data-show]', 'click', (e, el) => { logShow = el.dataset.show; pages['Threat teams'](); });
        bind('#ssbtaopen', 'click', () => formDialog('Open an entry', [
          { name: 'on', label: 'Opened on', type: 'date', value: today(x), required: true },
          { name: 'ref', label: 'Sentinel case number', help: 'The case itself stays in Sentinel. Never a student\'s name here.' }], 'Open it', f =>
          act('ss_open_threat_entry', { p_campus: teamCampus, p_opened_on: f.on, p_sentinel_ref: blank(f.ref) }, 'Entry opened'),
          'The log holds days and outcome categories only: no student, no narrative.'));
        bind('[data-bta]', 'click', (e, el) => { const [id, step] = el.dataset.bta.split('|'), s = (by[id]?.steps || []).find(v => v.step === step) || {};
          formDialog(s.label || 'Record a step', [{ name: 'on', label: 'Done on', type: 'date', value: s.done_on || today(x), required: true }], 'Save', f =>
            act('ss_threat_step', { p_id: id, p_step: step, p_value: f.on }, 'Step recorded')); });
        bind('[data-btaset]', 'click', (e, el) => { const b = by[el.dataset.btaset] || {};
          formDialog('Outcome and answers', [
            { name: 'special_education', label: 'The student receives special education services', type: 'select', options: TRI, blank: 'Not answered' },
            { name: 'threat_to_campus', label: 'The threat was to a campus', type: 'select', options: TRI, blank: 'Not answered' },
            { name: 'outcome', label: 'Outcome', type: 'select', options: ['Not a serious risk', 'Serious risk'], blank: 'Not decided', value: b.outcome || '' },
            { name: 'sentinel_ref', label: 'Sentinel case number', value: b.sentinel_ref || '' }], 'Save', async f => {
            try {
              for (const k of ['special_education', 'threat_to_campus', 'outcome', 'sentinel_ref']) if (f[k]) await rpc('ss_threat_step', { p_id: b.id, p_step: k, p_value: f[k] });
              closeDialog(); toast('Saved', 'ok'); pages['Threat teams']();
            } catch (err) { toast(err.message, 'bad'); }
          }, 'A serious risk is reported to the superintendent at once. Record that day on the step.'); });
        bind('[data-btaclose]', 'click', (e, el) => formDialog('Close the entry', [
          { name: 'on', label: 'Closed on', type: 'date', value: today(x), required: true }], 'Close it', f =>
          act('ss_close_threat_entry', { p_id: el.dataset.btaclose, p_closed_on: f.on }, 'Entry closed')));
      };
    } else {
      const x = await soft(rpc('ss_teams', { p_campus: null }), null);
      body = X.teamsHtml(x);
      const members = Object.fromEntries((x?.teams || []).flatMap(t => (t.members || []).map(m => [m.id, { ...m, campus: t.campus }])));
      const teams = Object.fromEntries((x?.teams || []).map(t => [t.campus, t]));
      const memberDialog = async (campusId, m = {}) => formDialog(m.id ? `Change: ${m.name}` : `Add a member: ${teams[campusId]?.campus_name || ''}`, [
        ...(m.id ? [] : [{ name: 'person', label: 'Person', type: 'select', options: await people(), blank: 'Choose', required: true }]),
        { name: 'role', label: 'Part on the team', type: 'select', options: x.roles || [], value: m.role || '', blank: 'Choose', required: true },
        { name: 'designation', label: 'Serves as', type: 'select', options: x.designations || [], value: m.designation || 'District employee' },
        { name: 'trained_on', label: 'Training finished on', type: 'date', value: m.trained_on || '' },
        { name: 'trained_by', label: 'Training given by', type: 'select', options: x.trainers || [], blank: 'Not trained yet', value: m.trained_by || '' },
        { name: 'joined_on', label: 'Joined on', type: 'date', value: m.joined_on || today(x) }], 'Save', f =>
        act('ss_save_team_member', { p_id: m.id || null, p_campus: campusId, p_fields: f }, 'Member saved'),
        'Serving on the team does not open the process log. The Director names who may open it on Setup.');
      after = () => {
        bind('[data-addmember]', 'click', (e, el) => memberDialog(el.dataset.addmember));
        bind('[data-member]', 'click', (e, el) => { const m = members[el.dataset.member]; memberDialog(m.campus, m); });
        bind('[data-leave]', 'click', (e, el) => formDialog('Left the team', [
          { name: 'on', label: 'Left on', type: 'date', value: today(x), required: true }], 'Save', f =>
          act('ss_end_team_member', { p_id: el.dataset.leave, p_left_on: f.on }, 'Recorded. Any grant to the log stays until the Director ends it.')));
        bind('[data-team]', 'click', (e, el) => { const t = teams[el.dataset.team] || {};
          formDialog(`Board action: ${t.campus_name || ''}`, [
            { name: 'board_action_on', label: 'Day the board established the team', type: 'date', value: t.board_action_on || '' },
            { name: 'kept_at', label: 'Where the board item is kept', value: t.kept_at || '', full: true }], 'Save', f =>
            act('ss_save_team', { p_campus: el.dataset.team, p_fields: f }, 'Saved')); });
      };
    }
    main().innerHTML = X.threatHtml({ tab: teamTab, body, sample });
    bind('[data-tab]', 'click', (e, el) => { teamTab = el.dataset.tab; pages['Threat teams'](); });
    after();
  },

  async Events() {
    const { campuses, sample } = await context();
    const x = await soft(rpc('ss_events', { p_campus: blank(eventCampus), p_show: eventShow }), null);
    main().innerHTML = X.eventsHtml(x, { campuses, campus: eventCampus, show: eventShow, sample });
    bind('#sscampus', 'change', (e, el) => { eventCampus = el.value; pages.Events(); });
    bind('[data-show]', 'click', (e, el) => { eventShow = el.dataset.show; pages.Events(); });
    if (!x) return;
    const by = Object.fromEntries((x.events || []).map(e => [e.id, e]));
    const eventDialog = async (v = {}) => formDialog(v.id ? `Change: ${v.title}` : 'Plan an event', [
      ...(v.id ? [] : [{ name: 'campus', label: 'Campus', type: 'select', options: campuses.map(c => ({ value: c.campus, label: c.name })), value: eventCampus || campus || '', required: true }]),
      { name: 'title', label: 'Event', value: v.title || '', required: true },
      { name: 'event_on', label: 'Day', type: 'date', value: v.event_on || '', required: true },
      { name: 'venue', label: 'Where', value: v.venue || '' },
      { name: 'expected', label: 'People expected', type: 'number', min: 0, value: v.expected ?? '', required: true },
      { name: 'plan_kept_at', label: 'Where the security and medical plan is kept', value: v.plan_kept_at || '', full: true, help: 'Needed above 250 people expected.' },
      { name: 'commander', label: 'Incident commander', type: 'select', options: await people(), blank: 'Not named yet', value: v.commander || '' },
      { name: 'equipment_ready', label: 'Safety equipment checked', type: 'select', options: YES_NO, value: v.equipment_ready ? 'Yes' : 'No' },
      { name: 'officers', label: 'Uniformed officers scheduled', type: 'number', min: 0, value: v.officers ?? 0 },
      { name: 'status', label: 'State', type: 'select', options: ['Planned', 'Held', 'Cancelled'], value: v.status || 'Planned' },
      { name: 'attended', label: 'People who came', type: 'number', min: 0, value: v.attended ?? '', help: 'Once it is held.' },
      { name: 'note', label: 'Note', type: 'textarea', full: true, value: v.note || '' }], 'Save', f =>
      act('ss_save_event', { p_id: v.id || null, p_campus: v.campus || f.campus, p_fields: f },
        r => (r.problems || []).length ? `Saved. Still to do: ${r.problems.join(' ')}` : 'Saved. Nothing more is needed for this event.'));
    bind('#ssaddevent', 'click', () => eventDialog());
    bind('[data-event]', 'click', (e, el) => eventDialog(by[el.dataset.event]));
  },

  async Incidents() {
    const { campuses, sample } = await context();
    let body = '', after = () => {};
    if (incTab === 'Notice templates') {
      const t = await soft(rpc('ss_notice_templates'), null);
      body = X.templatesHtml(t);
      const by = Object.fromEntries((t?.templates || []).map(v => [v.kind, v]));
      after = () => bind('[data-template]', 'click', (e, el) => { const v = by[el.dataset.template] || {};
        formDialog(`Template: ${v.kind}`, [
          { name: 'title', label: 'Title', value: v.title || '', required: true, full: true },
          { name: 'body', label: 'Text', type: 'textarea', value: v.body || '', required: true, full: true, help: '{campus}, {day} and {what} are filled in from the incident.' }], 'Save', f =>
          act('ss_save_notice_template', { p_kind: v.kind, p_title: f.title, p_body: f.body }, 'Template saved'),
          'Counsel reviews these before the district relies on them. Nothing is sent from here.'); });
    } else {
      const x = await soft(rpc('ss_incidents', { p_campus: blank(incCampus), p_show: incTab === 'Reunification' ? 'All' : incShow }), null);
      const incidents = Object.fromEntries((x?.incidents || []).map(i => [i.id, i]));
      const notices = Object.fromEntries((x?.incidents || []).flatMap(i => (i.notices || []).map(n => [n.id, n])));
      const startDialog = (campusId, incident = null) => formDialog(incident ? 'Start reunification' : 'Start a practice reunification', [
        ...(campusId ? [] : [{ name: 'campus', label: 'Campus', type: 'select', options: campuses.map(c => ({ value: c.campus, label: c.name })), required: true }]),
        { name: 'site', label: 'Reunification site', required: true, full: true }], 'Start it', f =>
        act('ss_start_reunification', { p_campus: campusId || f.campus, p_site: f.site, p_incident: incident }, 'Started. The person named for the campus can open the roster.'),
        'The roster shows only to the person the district named for this campus. No offline copy is made.');
      if (incTab === 'Reunification') {
        body = X.reunificationsHtml(x);
        after = () => {
          bind('#sspractice', 'click', () => startDialog(null));
          bind('[data-endreunify]', 'click', (e, el) => act('ss_end_reunification', { p_id: el.dataset.endreunify, p_ended_at: null }, 'Reunification ended'));
          bind('[data-roster]', 'click', (e, el) => rosterDialog(el.dataset.roster));
        };
      } else {
        body = X.incidentsListHtml(x, { campuses, campus: incCampus, show: incShow });
        after = () => {
          bind('#sscampus', 'change', (e, el) => { incCampus = el.value; pages.Incidents(); });
          bind('[data-show]', 'click', (e, el) => { incShow = el.dataset.show; pages.Incidents(); });
          bind('#sslogincident', 'click', async () => { const ev = await soft(rpc('ss_events', { p_campus: null, p_show: 'All' }), null);
            formDialog('Log an incident', [
              { name: 'campus', label: 'Campus', type: 'select', options: campuses.map(c => ({ value: c.campus, label: c.name })), value: incCampus || campus || '', required: true },
              { name: 'at', label: 'When', type: 'datetime-local', required: true },
              { name: 'kind', label: 'What kind', type: 'select', options: x.kinds || [], blank: 'Choose', required: true },
              { name: 'what', label: 'What happened, in a line', type: 'textarea', required: true, full: true, help: 'Never a student\'s name. 300 characters at most.' },
              { name: 'event', label: 'At an event', type: 'select', options: (ev?.events || []).map(e => ({ value: e.id, label: `${e.title}, ${day(e.event_on)}` })), blank: 'Not at an event' }], 'Log it', f =>
              act('ss_log_incident', { p_campus: f.campus, p_occurred_at: districtIso(f.at), p_kind: f.kind, p_what: f.what, p_event_plan: blank(f.event) },
                r => (r.required || []).length ? `Logged. Required: ${r.required.join(', ')}.` : 'Logged.'),
              'This records what happened. It sends no alert and no message.'); });
          bind('[data-addnotice]', 'click', (e, el) => formDialog('Add a report or notice', [
            { name: 'kind', label: 'Kind', type: 'select', options: x.notice_kinds || [], blank: 'Choose', required: true },
            { name: 'note', label: 'Note', type: 'textarea', full: true }], 'Add it', f =>
            act('ss_add_notice', { p_incident: el.dataset.addnotice, p_kind: f.kind, p_note: blank(f.note) },
              ['Parent notice', 'Staff notice'].includes(f.kind) ? 'Added, with a draft from the template.' : 'Added')));
          bind('[data-draft]', 'click', (e, el) => { const n = notices[el.dataset.draft] || {};
            formDialog(`Draft: ${n.kind}`, [
              { name: 'title', label: 'Title', value: n.title || '', required: true, full: true },
              { name: 'body', label: 'Text', type: 'textarea', value: n.body || '', required: true, full: true }], 'Save the draft', f =>
              act('ss_edit_notice', { p_id: n.id, p_title: f.title, p_body: f.body }, 'Draft saved. Nothing was sent.'),
              esc(n.counsel || 'Send it through the district\'s own messaging, then record it sent here.')); });
          bind('[data-notice]', 'click', (e, el) => { const n = notices[el.dataset.notice] || {};
            formDialog(`Record: ${n.kind}`, [
              { name: 'at', label: 'When', type: 'datetime-local', required: true },
              { name: 'how', label: 'How', required: true, full: true, help: 'Such as "Called the police non-emergency line" or "District messaging system".' }], 'Record it', f =>
              act('ss_mark_notice_done', { p_id: n.id, p_done_at: districtIso(f.at), p_how: f.how }, 'Recorded')); });
          bind('[data-afteraction]', 'click', (e, el) => formDialog('After-action review', [
            { name: 'after_action_on', label: 'Held on', type: 'date', value: today(x), required: true },
            { name: 'after_action_kept_at', label: 'Where the review is kept', required: true, full: true }], 'Save', f =>
            act('ss_update_incident', { p_id: el.dataset.afteraction, p_fields: f }, 'Review recorded')));
          bind('[data-reunify]', 'click', (e, el) => startDialog(incidents[el.dataset.reunify]?.campus, el.dataset.reunify));
          bind('[data-closeinc]', 'click', (e, el) => formDialog('Close the incident', [
            { name: 'closed_on', label: 'Closed on', type: 'date', value: today(x), required: true }], 'Close it', f =>
            act('ss_update_incident', { p_id: el.dataset.closeinc, p_fields: f }, 'Incident closed')));
        };
      }
    }
    main().innerHTML = X.incidentsHtml({ tab: incTab, body, sample });
    bind('[data-tab]', 'click', (e, el) => { incTab = el.dataset.tab; pages.Incidents(); });
    after();
  },

  async 'Report a problem'() {
    const o = await soft(rpc('ss_report_options'), null);
    main().innerHTML = S.reportHtml(o);
    bind('#ssreport', 'submit', (e, el) => { const f = Object.fromEntries(new FormData(el).entries());
      act('ss_report_deficiency', { p_campus: f.campus, p_problem: f.problem, p_detail: f.detail, p_where: f.where, p_door: null },
        `Report sent. The principal is told${wo(', and a broken door or lock opens a repair in Maintenance')}.`); });
  },

  async 'What the rules ask'() {
    main().innerHTML = S.rulesHtml(await soft(rpc('ss_rules'), null));
  },

  // Phase 9: the evidence binder index, the reports and the public verification sheet. A report reads only; nothing is sent.
  async Evidence() {
    const { campuses, sample } = await context();
    let body = '', after = () => {};
    const open = async (kind, oneCampus = false) => {
      const r = await soft(rpc('ss_report', { p_kind: kind, p_campus: oneCampus ? blank(evCampus) || campus : null, p_year: blank(evYear) }), null);
      main().innerHTML = V.reportViewHtml(r);
      bind('#ssprint', 'click', () => window.print());
      bind('#ssback', 'click', () => pages.Evidence());
    };
    if (evTab === 'Binder index') {
      const x = await soft(rpc('ss_evidence', { p_campus: blank(binderCampus), p_show: binderShow }), null);
      body = V.binderHtml(x, { campuses, campus: binderCampus, show: binderShow });
      after = () => {
        bind('#sscampus', 'change', (e, el) => { binderCampus = el.value; pages.Evidence(); });
        bind('[data-show]', 'click', (e, el) => { binderShow = el.dataset.show; pages.Evidence(); });
        bind('#ssfile', 'click', () => formDialog(`File a paper: ${x.campus_name || 'District'}`, V.FILE_FIELDS(x), 'File it', async f => {
          let document = null;
          if (f.file && f.file.size) {
            try { document = (await fileDocument(f.file, { title: f.title, kind: 'safety_evidence' }))?.id || null; } catch (err) { toast(err.message, 'bad'); return; }
          }
          return act('ss_file_evidence', { p_id: null, p_campus: blank(binderCampus), p_fields: { requirement: blank(f.requirement), topic: blank(f.topic), title: f.title,
            dated_on: f.dated_on, held_at: blank(f.held_at), document, confidential: f.confidential !== 'No', note: blank(f.note) } }, 'Filed in the binder index');
        }, 'A line says what the paper is and where it is kept. Never copy a paper\'s text here, and never a student\'s name.'));
        bind('[data-unfile]', 'click', (e, el) => reason('Remove from the binder index', 'ss_remove_evidence', n => ({ p_id: el.dataset.unfile, p_reason: n }), 'Removed. The line stays on record as removed.', 'Why', 'Remove it'));
      };
    } else if (evTab === 'Public verification sheet') {
      body = V.publicSheetHtml(await soft(rpc('ss_public_sheet', { p_year: blank(evYear) }), null), { year: evYear });
      after = () => bind('[data-report]', 'click', (e, el) => open(el.dataset.report));
    } else {
      const x = await soft(rpc('ss_report_list'), null);
      if (!evCampus || !campuses.some(c => c.campus === evCampus)) evCampus = campus || '';
      body = V.reportListHtml(x, { campuses, campus: evCampus, year: evYear });
      after = () => {
        bind('#sscampus', 'change', (e, el) => { evCampus = el.value; });
        bind('#ssyear', 'change', (e, el) => { evYear = el.value; });
        const one = Object.fromEntries((x?.reports || []).map(r => [r.kind, r.campus === true]));
        bind('[data-report]', 'click', (e, el) => open(el.dataset.report, one[el.dataset.report]));
      };
    }
    main().innerHTML = V.evidenceHtml({ tab: evTab, body, sample });
    bind('[data-tab]', 'click', (e, el) => { evTab = el.dataset.tab; pages.Evidence(); });
    after();
  },

  async Setup() {
    const { campuses, sample } = await context();
    let body = '', after = () => {};
    if (setupTab === 'Counsel questions') body = S.counselHtml(await soft(rpc('ss_counsel'), null));
    else if (setupTab === 'Named access') {
      const x = await soft(rpc('ss_grants'), null);
      body = S.grantsHtml(x);
      after = () => {
        bind('#ssgrant', 'click', async () => formDialog('Name a person', [
          { name: 'person', label: 'Person', type: 'select', options: await people(), blank: 'Choose', required: true },
          { name: 'kind', label: 'May open', type: 'select', options: ['Threat process log', 'Restricted plan annexes', 'Reunification roster'], required: true },
          { name: 'campus', label: 'Campus', type: 'select', options: campuses.map(c => ({ value: c.campus, label: c.name })), blank: 'Every campus' },
          { name: 'ends_on', label: 'Until', type: 'date', required: true, help: 'A year at most.' },
          { name: 'reason', label: 'Why', type: 'textarea', required: true, full: true }], 'Name them', f =>
          act('ss_grant', { p_person: f.person, p_kind: f.kind, p_campus: blank(f.campus), p_reason: f.reason, p_ends_on: f.ends_on }, 'Named. The grant is on record.'),
          'Being Safety and Security staff is not enough to open these records. Each grant names one person, a reason and an end day.'));
        bind('[data-revoke]', 'click', (e, el) => reason('End the grant', 'ss_revoke_grant', n => ({ p_id: el.dataset.revoke, p_reason: n }), 'Grant ended', 'Why', 'End it'));
      };
    } else {
      const x = await soft(rpc('ss_campuses'), null), by = Object.fromEntries((x?.campuses || []).map(c => [c.campus, c]));
      body = S.campusesHtml(x);
      after = () => bind('[data-profile]', 'click', (e, el) => { const c = by[el.dataset.profile];
        formDialog(`Profile: ${c.name}`, [
          { name: 'in_use', label: 'In use this year', type: 'select', options: YES_NO, value: c.in_use === false ? 'No' : 'Yes' },
          { name: 'near_rail', label: 'Within 1,000 yards of a railroad', type: 'select', options: YES_NO, blank: 'Not answered', value: yn(c.near_rail) },
          { name: 'polling_place', label: 'Used as a polling place', type: 'select', options: YES_NO, blank: 'Not answered', value: yn(c.polling_place) },
          { name: 'fire_drills_per_semester', label: 'Fire drills each semester', type: 'number', min: 0, value: c.fire_drills_per_semester, help: 'Blank uses the rule\'s number. Fill it in only when the local fire authority set another.' },
          { name: 'fire_authority', label: 'Fire authority that set it', value: c.fire_authority },
          { name: 'note', label: 'Note', type: 'textarea', full: true, value: c.note }], 'Save', f =>
          act('ss_save_campus_profile', { p_campus: c.campus, p_fields: f }, 'Profile saved. Add what is missing on Calendar to bring in any new duty.')); });
    }
    main().innerHTML = S.setupHtml({ tab: setupTab, body, sample });
    bind('[data-tab]', 'click', (e, el) => { setupTab = el.dataset.tab; pages.Setup(); });
    after();
  },
};
// A new district has no campus on its org chart yet, and every screen below reads by campus. They say what to do first,
// where "not yours to see" would sound like a lost permission. Asked until there is a campus, then never again.
const NO_CAMPUS = { Today: 'Nothing is due yet. Load your schools first, then save a profile for each on Setup and build this year\'s calendar.',
  Calendar: 'No duties yet. Load your schools first, then add this year\'s duties here.', Doors: 'No campus yet. Load your schools, then the numbered doors at each one.',
  Drills: 'No campus yet. Load your schools, and this screen shows the drills each one owes and lets you log them.', Plans: 'No plans yet. Load your schools, then add the district plan and where it is kept.',
  'Audits and findings': 'No audits yet. Load your schools, then record your last audit and anything still open from it.', Equipment: 'No equipment yet. Load your schools, then the panic alerts, radios and AEDs at each one.',
  'Threat teams': 'No teams yet. Load your schools and staff, then add the members of each team.', Events: 'No events yet. Load your schools, then plan any event that needs one.',
  Incidents: 'No incidents. Load your schools first. This screen keeps the record and does not send alerts.', Evidence: 'Nothing is filed yet. Load your schools first. Reports fill in as you record doors, drills and plans.',
  'Report a problem': 'No campus to choose yet. Load your schools, so staff can say where the problem is.', Setup: 'No campuses yet. Load your schools first, then save a profile for each.' };
let started = false;
for (const [view, words] of Object.entries(NO_CAMPUS)) {
  const show = pages[view];
  pages[view] = async ctx => {
    if (!started && await soft(rpc('ss_no_campus'), false) === true) { main().innerHTML = head(view, 'No campus is set up yet.') + `<div class="empty">${esc(words)} <a href="#/safety/import">Open Import</a></div>`; return; }
    started = true;
    return show(ctx);
  };
}
export default pages;
