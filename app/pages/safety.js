// Safety and Security Stack, phases 1 to 3 (0260 to 0263): what the rules ask, the calendar of duties, doors and the weekly
// inspection, reports followed to their repair and re-check, and drills. Every screen reads a server function; the browser
// never reads an ss_ table. The words on each screen are app/safety-screens.js; this file asks the server and binds buttons.
// Design: docs/design/safety.md. Nothing here names a student, and no screen says the district meets the law.
import { main, esc, day, rpc, act, head, bind, openDialog, closeDialog, formDialog, toast, peopleNames } from '../ui.js';
import * as S from '../safety-screens.js';

const soft = async (p, d) => { try { const v = await p; return v ?? d; } catch { return d; } };
const blank = v => v === '' || v == null ? null : v;
const YES_NO = ['Yes', 'No'];
const yn = v => v === true ? 'Yes' : v === false ? 'No' : '';
const opt = list => list.map(([value, label]) => ({ value, label }));
// Kept while a screen redraws after a save.
let campus = null, doorTab = 'Inspections', reportShow = 'Open', calShow = 'Open', calCampus = '', setupTab = 'Campuses';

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
    maintenance ? 'Each item that does not work becomes a report, and a repair opens in Maintenance.'
      : 'Every exterior door in use is on this list. A door that is not closed, latched and locked becomes a report, and a broken one opens a repair in Maintenance.');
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
    <form id="ssinsp"><select name="people" multiple size="12" style="width:100%">${list.map(p => `<option value="${esc(p.value)}" ${named.has(p.value) ? 'selected' : ''}>${esc(p.label)}</option>`).join('')}</select>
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
            act('ss_recheck_deficiency', { p_id: d.id, p_ok: f.ok === 'Yes', p_note: blank(f.note) }, r => r.status === 'Closed' ? 'Re-checked. The report is closed.' : 'Re-checked. The repair goes back to Maintenance.'),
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

  async 'Report a problem'() {
    const o = await soft(rpc('ss_report_options'), null);
    main().innerHTML = S.reportHtml(o);
    bind('#ssreport', 'submit', (e, el) => { const f = Object.fromEntries(new FormData(el).entries());
      act('ss_report_deficiency', { p_campus: f.campus, p_problem: f.problem, p_detail: f.detail, p_where: f.where, p_door: null },
        'Report sent. The principal is told, and a broken door or lock opens a repair in Maintenance.'); });
  },

  async 'What the rules ask'() {
    main().innerHTML = S.rulesHtml(await soft(rpc('ss_rules'), null));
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
export default pages;
