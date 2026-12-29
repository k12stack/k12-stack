// Safety and Security screens (app/safety-screens.js), phases 1 to 3 (0260 to 0263). Each screen is rendered from the answers
// recorded from the demo district through the real server functions (app/tests/safety-fixtures.js, scripts/safety-fixtures.mjs).
// The server is checked by stacks/safety/tests/*.test.sql; this checks what the screens say from what it sends.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import * as S from '../safety-screens.js';
import * as R from '../safety-records.js';
import * as X from '../safety-response.js';
import * as V from '../safety-evidence.js';
import { SAFETY as F } from './safety-fixtures.js';
import MANIFEST from '../../stacks/manifest.js';

const src = readFileSync(new URL('../safety-screens.js', import.meta.url), 'utf8') + readFileSync(new URL('../safety-records.js', import.meta.url), 'utf8')
  + readFileSync(new URL('../safety-response.js', import.meta.url), 'utf8') + readFileSync(new URL('../safety-evidence.js', import.meta.url), 'utf8');
const page = readFileSync(new URL('../pages/safety.js', import.meta.url), 'utf8');
const campuses = F.ss_today.campuses.map(c => ({ campus: c.campus, name: c.name }));
const campus = F.campus || campuses[0].campus;
const text = h => h.replace(/<[^>]+>/g, ' ');
const clean = (name, html) => {
  assert.ok(html.length > 200, `${name} renders something`);
  assert.doesNotMatch(text(html), /undefined|NaN|\[object Object\]|null/, `${name} shows no missing value`);
  assert.doesNotMatch(html, /\bcomplian(t|ce)\b/i, `${name} never says the district is compliant`);
};
const SCREENS = {
  Today: () => S.todayHtml(F.ss_today, { sample: true }),
  'Today, as a principal': () => S.todayHtml(F['ss_today@safety_principal'], { sample: true }),
  Calendar: () => S.calendarHtml(F.ss_calendar, { campuses, sample: true }),
  'Doors, inspections': () => S.doorsHtml({ campuses, campus, body: S.inspectionsHtml(F.ss_door_weeks, F.ss_door_walk) }),
  'Doors, register': () => S.doorsHtml({ campuses, campus, tab: 'Register', body: S.registerHtml(F.ss_doors) }),
  'Doors, reports': () => S.doorsHtml({ campuses, campus, tab: 'Reports', body: S.reportsHtml(F.ss_deficiencies) }),
  Drills: () => S.drillsHtml(F.ss_drills, { campuses, campus, exercises: F.ss_exercises, sample: true }),
  'Report a problem': () => S.reportHtml(F.ss_report_options),
  'What the rules ask': () => S.rulesHtml(F.ss_rules),
  'Setup, campuses': () => S.setupHtml({ body: S.campusesHtml(F.ss_campuses) }),
  'Setup, counsel questions': () => S.setupHtml({ tab: 'Counsel questions', body: S.counselHtml(F.ss_counsel) }),
  'Setup, named access': () => S.setupHtml({ tab: 'Named access', body: S.grantsHtml(F.ss_grants) }),
  Plans: () => R.plansHtml({ x: F.ss_plans, body: R.plansListHtml(F.ss_plans), sample: true }),
  'Plans, as a principal': () => R.plansHtml({ x: F['ss_plans@safety_principal'], body: R.plansListHtml(F['ss_plans@safety_principal']) }),
  'Plans, site plans': () => R.plansHtml({ x: F.ss_plans, tab: 'Site plans', campuses, campus: F.ss_site_plans.campus, body: R.siteHtml(F.ss_site_plans) }),
  'Plans, Center review': () => R.plansHtml({ x: F.ss_plans, tab: 'Center review', body: R.requestsHtml(F.ss_plans) }),
  Committee: () => R.committeeHtml(F.ss_committee, { sample: true }),
  'Audits and findings': () => R.auditsHtml({ a: F.ss_audits, body: R.findingsHtml(F.ss_findings, { show: 'All' }), sample: true }),
  'Audits and findings, as a principal': () => R.auditsHtml({ body: R.findingsHtml(F['ss_findings@safety_principal']) }),
  'Audits and findings, audits': () => R.auditsHtml({ a: F.ss_audits, tab: 'Audits', body: R.auditListHtml(F.ss_audits) }),
  'Audits and findings, certification': () => R.auditsHtml({ a: F.ss_audits, tab: 'Certification', body: R.certHtml(F.ss_audits) }),
  People: () => R.peopleHtml(F.ss_people, { sample: true }),
  Equipment: () => R.equipmentHtml(F.ss_equipment, { campuses, sample: true }),
  'Threat teams': () => X.threatHtml({ body: X.teamsHtml(F.ss_teams), sample: true }),
  'Threat teams, process log without a grant': () => X.threatHtml({ tab: 'Process log', body: X.threatLogHtml(F.ss_threat_log, { campuses, campus }) + X.teamsHtml(F.ss_teams) }),
  'Threat teams, process log': () => X.threatHtml({ tab: 'Process log', body: X.threatLogHtml(F['ss_threat_log@safety_principal'], { show: 'All' }) }),
  Events: () => X.eventsHtml(F.ss_events, { campuses, show: 'All', sample: true }),
  Incidents: () => X.incidentsHtml({ body: X.incidentsListHtml(F.ss_incidents, { campuses, show: 'All' }), sample: true }),
  'Incidents, reunification': () => X.incidentsHtml({ tab: 'Reunification', body: X.reunificationsHtml(F.ss_incidents) }),
  'Incidents, notice templates': () => X.incidentsHtml({ tab: 'Notice templates', body: X.templatesHtml(F.ss_notice_templates) }),
  Evidence: () => V.evidenceHtml({ body: V.reportListHtml(F.ss_report_list, { campuses, campus }), sample: true }),
  'Evidence, as a principal': () => V.evidenceHtml({ body: V.reportListHtml(F['ss_report_list@safety_principal']) }),
  'Evidence, binder index': () => V.evidenceHtml({ tab: 'Binder index', body: V.binderHtml(F.ss_evidence, { campuses }) }),
  'Evidence, binder index as a principal': () => V.evidenceHtml({ tab: 'Binder index', body: V.binderHtml(F['ss_evidence@safety_principal']) }),
  'Evidence, public verification sheet': () => V.evidenceHtml({ tab: 'Public verification sheet', body: V.publicSheetHtml(F.ss_public_sheet) }),
  'Vulnerability assessment binder': () => V.reportViewHtml(F.ss_report_binder),
  'Board safety report': () => V.reportViewHtml(F.ss_report_board),
  'Three-year audit workbook': () => V.reportViewHtml(F.ss_report_workbook),
  'Public verification sheet, to print': () => V.reportViewHtml(F.ss_report_sheet),
};

for (const [name, render] of Object.entries(SCREENS)) test(`${name} renders the recorded answer with nothing missing`, () => clean(name, render()));

test('Today opens on its title, says it is not a finding, and marks the sample data', () => {
  const h = S.todayHtml(F.ss_today, { sample: true });
  assert.match(h, /<h1>Safety and Security today<\/h1>/);
  assert.match(h, /not a finding/);
  assert.match(h, /Sample data/);
  for (const c of F.ss_today.campuses) assert.ok(h.includes(c.name.replace(/&/g, '&amp;')), `${c.name} has a card`);
});

test('a principal sees one campus and none of the district\'s own duties', () => {
  const p = F['ss_today@safety_principal'];
  assert.equal(p.campuses.length, 1);
  assert.ok(!p.district, 'no district card');
  assert.doesNotMatch(S.todayHtml(p), /The district's own duties|The district&#39;s own duties/);
});

test('a week with no inspection says so, and a walk outside school hours does not count', () => {
  assert.match(S.weekSays({ state: 'No inspection recorded' }), /no reason given/);
  assert.match(S.weekSays({ state: 'No inspection recorded', reason: 'Campus closed' }), /Reason given: Campus closed/);
  assert.match(S.weekSays({ state: 'Not during school hours', day: '2026-12-01', by: 'Eli' }), /has no inspection that counts/);
  assert.match(S.weekSays({ state: 'Inspected', day: '2026-12-15', checked: 9, failed: 1 }), /9 doors, 1 problem/);
  const weeks = F.ss_door_weeks.weeks.map(w => w.state);
  assert.ok(weeks.every(s => ['Inspected', 'Due this week', 'Not during school hours', 'No inspection recorded'].includes(s)), weeks.join(', '));
});

test('the weekly inspection asks about every exterior door, and its answers go back one per door', () => {
  const walk = F.ss_door_walk, fields = S.walkFields(walk);
  assert.equal(fields.filter(f => f.name.startsWith('p_')).length, walk.doors.length);
  const f = Object.fromEntries(walk.doors.map((d, i) => [`p_${d.id}`, i === 0 ? 'Does not latch' : 'Closed, latched and locked']));
  const r = S.walkResults(walk, f);
  assert.equal(r.length, walk.doors.length);
  assert.deepEqual(r[0], { door: walk.doors[0].id, ok: false, problem: 'Does not latch', note: null });
  assert.ok(r.slice(1).every(x => x.ok && x.problem === null));
  const m = S.walkResults(walk, { ok0: 'Does not work', note0: 'The crash bar sticks.' }, true);
  assert.equal(m.length, walk.maintenance_items.length);
  assert.deepEqual(m[0], { item: walk.maintenance_items[0], ok: false, note: 'The crash bar sticks.' });
});

test('a report says what happens next, and only someone other than the fixer re-checks it', () => {
  assert.match(S.reportNext({ status: 'Fixed, awaiting re-check', fixed_on: '2026-12-14', fixed_by: 'A', recheck_due: '2026-12-19' }), /Waits for a re-check by someone else, due/);
  assert.match(S.reportNext({ status: 'Repair opened', work_order: 'WO-1' }), /WO-1/);
  assert.match(S.reportNext({ status: 'Reported', needs_repair: false }), /No repair is asked for/);
  const fixed = { id: 'x', status: 'Fixed, awaiting re-check', mine_to_recheck: false, steps: [] };
  assert.doesNotMatch(S.reportsHtml({ can: { work: false }, reports: [fixed] }), /data-recheck/);
  assert.match(S.reportsHtml({ can: { work: false }, reports: [{ ...fixed, mine_to_recheck: true }] }), /data-recheck/);
});

test('a drill is logged with counts only, never a student', () => {
  const f = S.DRILL_FIELDS(F.ss_drills);
  assert.ok(f.some(x => x.name === 'accommodations_count' && /never whose/i.test(x.help)));
  assert.ok(!f.some(x => /student_?name|student$/i.test(x.name)));
  const p = S.drillFields({ day: '2026-12-10', minutes: '6', announced: 'No', participants: '', led_by: '', accommodations_reviewed: 'Yes', accommodations_count: '3',
    issue_kind: 'Building', issue: 'Gym speaker silent', issue_where: 'Gym' });
  assert.equal(p.announced, false); assert.equal(p.participants, null); assert.equal(p.accommodations_reviewed, true);
  assert.deepEqual(p.issues, [{ kind: 'Building', issue: 'Gym speaker silent', item: 'Gym speaker silent', where: 'Gym' }]);
});

test('every rule shown carries its source and the day it was read, or says it was not read', () => {
  const h = S.rulesHtml(F.ss_rules);
  for (const t of F.ss_rules.topics) for (const i of t.items) assert.ok(i.citation, `${i.label} has a citation`);
  assert.match(h, /Read|Not yet read/);
  assert.equal(S.ruleLine(null), '');
  assert.match(S.ruleLine({ citation: '19 TAC 103.1209', cite: '103.1209', asks: 'x', standing: 'Rule' }), /Not yet read at its source/);
  assert.match(S.ruleLine({ citation: 'TEC 37.108', asks: 'x', read_on: '2026-12-16' }), /Read Dec 16, 2026/);
});

test('the counsel questions show the default in force and that counsel has not confirmed it', () => {
  const h = S.counselHtml(F.ss_counsel);
  assert.equal(F.ss_counsel.questions.length, 8);
  assert.match(h, /Not confirmed/);
  for (const q of F.ss_counsel.questions) assert.ok(q.default, `${q.id} has a default`);
});

test('no screen invents a retention period', () => {
  for (const r of [...F.ss_rules.retention, ...F.ss_drills.retention]) assert.ok(r.period, `${r.what || r.record} has a period or the legal-review marker`);
  assert.ok(F.ss_rules.retention.some(r => /UNVERIFIED|LEGAL REVIEW/i.test(`${r.period} ${r.basis}`)) || F.ss_rules.retention.every(r => r.basis), 'each period has a basis');
});

test('the page reads only server functions and binds every button the screens draw', () => {
  assert.doesNotMatch(page, /sel\('ss_|from\('ss_/, 'the browser never reads an ss_ table');
  for (const attr of src.matchAll(/(?:btn\('|data-)([a-z]+)/g)) {
    if (['tab', 'show', 'day'].includes(attr[1])) continue;
    assert.ok(page.includes(`[data-${attr[1]}]`), `data-${attr[1]} has a handler in app/pages/safety.js`);
  }
  for (const id of src.matchAll(/id="(ss[a-z]+)"/g)) assert.ok(page.includes(`#${id[1]}`), `#${id[1]} has a handler`);
  assert.doesNotMatch(src + page, /\bcomplian(t|ce)\b/i);
});

test('the page has a screen for every menu entry', () => {
  const st = MANIFEST.stacks.find(s => s.id === 'safety');
  for (const v of st.menus.default) if (!['Import', 'Settings'].includes(v)) assert.ok(page.includes(/^[A-Za-z]+$/.test(v) ? `async ${v}()` : `async '${v}'()`), v);
});

test('a plan shows each topic the rules name as covered, not covered or not answered', () => {
  const d = F.ss_plans.plans.find(p => p.kind === 'District plan'), h = R.plansListHtml(F.ss_plans);
  for (const t of F.ss_plans.covers) assert.ok(h.includes(t.label.slice(0, 20).replace(/'/g, '&#39;')), t.label);
  assert.match(h, /not recorded as covered/);
  assert.equal(d.covers.extracurricular, false, 'the demo district plan leaves one topic uncovered');
  assert.ok(F.ss_plans.campuses_without_plan.length >= 1);
  assert.match(h, /Campuses with no plan/);
});

test('a principal sees only their campus plan and no request from the Center', () => {
  const p = F['ss_plans@safety_principal'];
  assert.ok(p.plans.every(x => x.kind === 'Campus plan'), 'no district plan or restricted annex');
  assert.match(R.requestsHtml(p), /kept by Safety and Security staff/);
});

test('the site plan says which agencies have not had a copy and when the door register changed', () => {
  const h = R.siteHtml(F.ss_site_plans), cur = F.ss_site_plans.plans.find(p => p.current);
  for (const a of cur.not_sent) assert.ok(h.includes(a), a);
  assert.match(h, /Not yet sent to/);
});

test('the committee shows empty seats the rule names and a term with no meeting', () => {
  const h = R.committeeHtml(F.ss_committee);
  assert.ok(F.ss_committee.vacant.includes('Special education administrator'));
  assert.match(h, /Special education administrator/);
  assert.match(h, /Closed/);
  assert.match(R.committeeHtml(null), /This screen belongs to the Safety and Security office\. Contact Safety and Security if you need access\./);
});

test('a state finding shows its open steps and how many days are left', () => {
  const h = R.findingsHtml({ ...F.ss_findings, show: 'Open' });
  const open = F.ss_findings.findings.find(f => f.status === 'Open' && f.state_finding);
  assert.ok(open, 'the demo has an open state finding');
  for (const s of open.open_steps) assert.ok(h.includes(s), s);
  assert.match(h, /days left|Late/);
  assert.match(R.findingsHtml({ can: { work: false }, findings: [open] }), /^(?![\s\S]*data-closefinding)/);
});

test('staff training is a count and a share, never a list of names', () => {
  const h = R.peopleHtml(F.ss_people), t = F.ss_people.training;
  assert.match(h, new RegExp(`${t.trained} of ${t.in_scope} staff`));
  assert.ok(!('people' in t) && !('names' in t), 'the server sends no names');
  assert.match(h, /Board renewal due/);
});

test('a failed test shows on the equipment list, and every campus says how many alerts it has for its classrooms', () => {
  const h = R.equipmentHtml(F.ss_equipment, { campuses });
  assert.match(h, /Failed its last test/);
  for (const c of F.ss_equipment.campuses) assert.ok(h.includes(c.name.replace(/&/g, '&amp;')), c.name);
  assert.match(h, /district's practice, not a number in the rules/);
});

test('without a grant the process log says only that it opens by name: no count, no entry, not that one exists', () => {
  assert.equal(F.ss_threat_log, null, 'the director without a grant gets nothing from the server');
  const h = text(X.threatLogHtml(null, { campuses, campus }));
  assert.match(h, /opens only to the campus team members the district named/);
  assert.doesNotMatch(h, /entr(y|ies)|Opened|open step|Sentinel/i);
  for (const c of F.ss_today.campuses) assert.ok(!('threat' in c), `${c.name}: Today carries no log count for the director`);
});

test('the process log holds days and categories only, never a student or what was said', () => {
  const x = F['ss_threat_log@safety_principal'];
  assert.ok(x.entries.length >= 2, 'the demo has an open and a closed entry');
  const keys = new Set(x.entries.flatMap(e => Object.keys(e)));
  for (const k of keys) assert.doesNotMatch(k, /student|^name$|narrative|^what|detail|^note/i, k);
  const h = X.threatLogHtml(x, { show: 'All' });
  assert.match(h, /data-bta=/); assert.match(h, /Not a serious risk/);
  assert.match(text(h), /reported to the superintendent at once/);
});

test('a team shows who is not trained, and only the director sees who holds a log grant', () => {
  const h = X.teamsHtml(F.ss_teams);
  assert.match(h, /Not trained/);
  assert.match(h, /Campuses with no team/);
  const noGrant = { ...F.ss_teams, teams: F.ss_teams.teams.map(t => ({ ...t, members: (t.members || []).map(({ holds_grant, ...m }) => m) })) };
  assert.doesNotMatch(X.teamsHtml(noGrant), /Log grant/);
});

test('an event says what it lacks: the plan above 250, the commander, and an officer for each 1,000', () => {
  const h = text(X.eventsHtml(F.ss_events, { show: 'All' }));
  assert.match(h, /2 of 4/);
  assert.match(h, /No written security and medical plan/);
  assert.match(h, /Needs work/);
});

test('a bomb threat lists its two reports, and a parent notice is a draft until someone records it sent', () => {
  const i = F.ss_incidents.incidents.find(v => v.kind === 'Bomb threat');
  assert.equal(i.state, 'Reports due');
  const h = X.incidentsListHtml(F.ss_incidents, { show: 'All' });
  assert.match(h, /Law enforcement report/); assert.match(h, /Sentinel event report/);
  assert.match(h, /data-draft=/); assert.match(h, /data-afteraction=/);
  assert.match(text(h), /not an alerting tool|Not yet approved/);
  const n = i.notices.find(v => v.kind === 'Parent notice');
  assert.ok(n.counsel && /C8/.test(n.counsel), 'the draft carries counsel\'s question until the template is approved');
});

test('the reunification roster stays closed until Student Records turns the share on, and then only for the person named', () => {
  const r = F['ss_reunification@safety_principal'];
  assert.equal(r.roster, null);
  assert.match(X.rosterHtml(r), /not turned on|closed/);
  assert.match(X.rosterHtml({ ...r, roster: [{ student: 's1', name: 'Sample Student', grade: 3, pickup_adults: ['Sample Parent'] }], can_release: true }), /data-release="s1"/);
  const held = X.rosterHtml({ ...r, roster: [{ student: 's1', name: 'Sample Student', grade: 3, pickup_adults: [], pickup_ask_first: ['Sample Aunt'], pickup_not_allowed: ['Sample Parent'] }], can_release: true });
  assert.match(held, /No one listed/); assert.match(held, /Ask the office first[^]*Sample Aunt/); assert.match(held, /Not allowed: court order[^]*Sample Parent/);
  assert.match(X.rosterHtml(null), /belongs to the Safety and Security office/);
});

test('Today carries the team, the log and the events for the person who may see them', () => {
  const c = F['ss_today@safety_principal'].campuses[0], lines = X.todayLines(c).join(' ');
  assert.match(lines, /Threat team:/); assert.match(lines, /Process log:/); assert.match(lines, /Next event:/);
  assert.match(S.todayHtml(F['ss_today@safety_principal']), /Process log:/);
  assert.doesNotMatch(S.todayHtml(F.ss_today), /Process log:/);
});

test('a confidential report carries the stamp and a watermark naming who made it; the public sheet carries neither', () => {
  const b = V.reportViewHtml(F.ss_report_binder);
  assert.match(b, /Security confidential/);
  assert.match(b, /made for [^.]+ on /);
  assert.match(b, /does not say whether the district meets the law/);
  assert.equal(F.ss_report_sheet.stamp, null);
  assert.equal(F.ss_report_sheet.watermark, null);
  assert.doesNotMatch(V.reportViewHtml(F.ss_report_sheet), /made for/);
});

test('the board report gives counts by campus and no names, door numbers or findings in words', () => {
  const c = F.ss_report_board.body.campuses;
  assert.ok(c.length >= 1);
  for (const r of c) assert.ok(!('findings' in r) && !('doors' in r) && !('people' in r), r.campus_name);
  assert.match(V.reportViewHtml(F.ss_report_board), /closed session/i);
});

test('a principal makes only the campus reports, and files only for their own campus', () => {
  const kinds = F['ss_report_list@safety_principal'].reports.map(r => r.kind).sort();
  assert.deepEqual(kinds, ['Drill log', 'Vulnerability assessment binder']);
  assert.equal(F.ss_report_list.reports.length, 9);
  assert.ok(F['ss_evidence@safety_principal'].lines.every(l => l.campus === null || l.campus === F['ss_evidence@safety_principal'].campus));
});

test('the public verification sheet answers its nine items and names no door, finding or person', () => {
  const s = F.ss_public_sheet, h = V.publicSheetHtml(s);
  assert.equal(s.items.length, 9);
  assert.equal(s.rule.cite, '37.108(c-2)');
  for (const i of s.items) assert.ok(i.answer, `item ${i.n} has an answer`);
  assert.doesNotMatch(h, /Door [A-Z0-9-]+ |finding:/i);
  assert.match(h, /records officer/);
});

test('filing a paper asks what it is and where it is kept, never its text, and defaults to confidential', () => {
  const f = V.FILE_FIELDS(F.ss_evidence);
  assert.ok(f.some(x => x.name === 'held_at') && f.some(x => x.name === 'file'));
  assert.equal(f.find(x => x.name === 'confidential').value, 'Yes');
  assert.ok(!f.some(x => /text|body|content/i.test(x.name)));
});
