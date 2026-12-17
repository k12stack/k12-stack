// Safety and Security screens (app/safety-screens.js), phases 1 to 3 (0260 to 0263). Each screen is rendered from the answers
// recorded from the demo district through the real server functions (app/tests/safety-fixtures.js, scripts/safety-fixtures.mjs).
// The server is checked by stacks/safety/tests/*.test.sql; this checks what the screens say from what it sends.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import * as S from '../safety-screens.js';
import { SAFETY as F } from './safety-fixtures.js';
import MANIFEST from '../../stacks/manifest.js';

const src = readFileSync(new URL('../safety-screens.js', import.meta.url), 'utf8');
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
