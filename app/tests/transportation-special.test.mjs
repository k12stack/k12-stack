// Special transportation and incidents (app/transportation-special.js), Transportation phase 9 (0246). What is tested is
// what each says and gathers from an answer of the server; the dialogs and clicks run only in a browser.
// The answers are made up here in the shape the server sends (stacks/transportation/tests/special.test.sql checks the server).
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { needText, needFields, needFrom, runChecks, specialSays, incidentFields, incidentFrom, injuriesFrom, injuriesText, collisionFields,
  collisionFrom, incidentGroups, incidentPill, incidentFacts, drillFields, myBusLine, incidentsSays } from '../transportation-special.js';

const src = readFileSync(new URL('../transportation-special.js', import.meta.url), 'utf8');
const page = readFileSync(new URL('../pages/transportation.js', import.meta.url), 'utf8');

test('what a plan requires reads in plain words, without the plan or the note', () => {
  assert.equal(needText({ wheelchair: true, restraint: 'Safety vest', aide: true, door_to_door: true, has_note: false }),
    'A wheelchair spot, a safety vest, an aide on the bus, and pickup and drop-off at home.');
  assert.equal(needText({ restraint: 'Car seat' }), 'A car seat.');
  assert.equal(needText({ restraint: 'Other restraint', has_note: true }), 'Another kind of restraint. The note says more.');
  assert.equal(needText({}), 'Nothing recorded.');
  assert.doesNotMatch(needText({ plan: 'Section 504', aide: true }), /504/);
});

test('the record form asks the plan and each need, and sends yes or no as true or false', () => {
  const f = needFields({ plans: ['Special education', 'Section 504'], restraints: ['Car seat', 'Safety vest', 'Other restraint'] }, null);
  assert.deepEqual(f.map(x => x.name), ['plan', 'plan_date', 'wheelchair', 'restraint', 'aide', 'door_to_door', 'note']);
  assert.match(f.find(x => x.name === 'note').help, /no diagnosis/i);
  const kept = needFields({ plans: ['Special education'], restraints: ['Car seat'] }, { plan: 'Special education', wheelchair: true, restraint: 'Car seat', aide: false });
  assert.equal(kept.find(x => x.name === 'wheelchair').value, 'Yes'); assert.equal(kept.find(x => x.name === 'aide').value, 'No');
  assert.deepEqual(needFrom({ plan: 'Section 504', plan_date: '', wheelchair: 'Yes', restraint: '', aide: 'No', door_to_door: 'Yes', note: ' ' }),
    { plan: 'Section 504', wheelchair: true, aide: false, door_to_door: true });
});

test('a run\'s checks become the check list, a stop for a missing wheelchair spot and a look for a missing aide', () => {
  const c = runChecks({ checks: [{ label: 'Wheelchair spots', tone: 'bad', detail: '1 rider needs one, and bus 14 has 0.' },
    { label: 'Aide', tone: 'warn', detail: 'No aide is named.' }, { label: 'Door-to-door', tone: 'ok', detail: '1 rider.' }] });
  assert.deepEqual(c.map(x => x.ok), [false, undefined, true]);
  assert.equal(c[0].name, 'Wheelchair spots'); assert.match(c[0].fix, /bus with enough wheelchair spots/);
  assert.match(c[1].fix, /Name an aide/);
  assert.deepEqual(runChecks({}), []);
});

test('the incident form names up to three riders of the run and sends ids, never names', () => {
  const o = { kinds: ['Student behavior', 'Injury', 'Collision'] };
  const f = incidentFields(o, [{ student: 's1', name: 'Ava Diaz' }, { student: 's2', name: 'Cal Ruiz' }]);
  assert.ok(f.some(x => x.name === 'student_1' && x.options.length === 2 && x.blank));
  assert.ok(f.some(x => x.name === 'what' && /what happened/i.test(x.label)));
  const at = '2026-12-16T07:30';
  const p = incidentFrom({ kind: 'Student behavior', at, where: 'Back seats', what: 'Shouting', student_1: 's1', student_2: '', student_3: 's1' }, { run: 'r1' });
  assert.deepEqual(p.students, ['s1']); assert.equal(p.run, 'r1'); assert.equal(p.at, '2026-12-16T13:30:00.000Z', 'half past seven at the district, whatever clock this device keeps');
  assert.doesNotMatch(JSON.stringify(p), /Ava/);
  assert.equal(incidentFrom({ kind: 'Equipment', at, what: 'Door stuck' }, { vehicle: 'v1' }).vehicle, 'v1');
});

test('injuries are typed one a line and read back the same way', () => {
  assert.deepEqual(injuriesFrom('Student, bruised arm, yes\nadult, cut hand, not known\n\n'),
    { list: [{ who: 'Student', injury: 'bruised arm', belt: 'Yes' }, { who: 'Adult', injury: 'cut hand', belt: 'Not known' }] });
  assert.match(injuriesFrom('Ava, broken arm, yes').bad, /Ava/);
  assert.match(injuriesFrom('Student, cut').bad, /cut/);
  assert.deepEqual(injuriesFrom(''), { list: [] });
  assert.equal(injuriesText([{ who: 'Student', injury: 'bruised arm', belt: 'Yes' }]), 'Student, bruised arm, Yes');
  const c = collisionFields({ belts: 'Lap only', students: 12, adults: 1, injuries: [] });
  assert.equal(c.find(x => x.name === 'belts').value, 'Lap only');
  assert.deepEqual(collisionFrom({ belts: 'None', students: '3', adults: '1', injuries: 'Student, bump, no' }),
    { p: { belts: 'None', students: 3, adults: 1, injuries: [{ who: 'Student', injury: 'bump', belt: 'No' }] } });
  assert.match(collisionFrom({ belts: 'None', students: '3', adults: '1', injuries: 'oops' }).bad, /oops/);
});

test('incidents split into open and closed, and read their status plainly', () => {
  const g = incidentGroups([{ status: 'Open' }, { status: 'Referred' }, { status: 'Closed' }]);
  assert.equal(g.open.length, 2); assert.equal(g.closed.length, 1);
  assert.match(incidentPill('Referred'), /Sent to the campus/); assert.match(incidentPill('Closed'), /Closed/);
  const facts = incidentFacts({ number: 'TI-1', kind: 'Student behavior', status: 'Referred', at: '2026-12-16T13:00:00Z', where: 'Back seats',
    run: 'Route 14 AM', bus: '14', campus_name: 'Riverbend Elementary', reported_by: 'Dev Patel', what: 'Shouting <b>' });
  assert.ok(facts.some(([k, v]) => k === 'What happened' && v.includes('&lt;b&gt;')));
  assert.ok(facts.some(([k]) => k === 'Bus'));
});

test('the drill form lists runs, and the screens say who they are for', () => {
  const f = drillFields([{ id: 'r1', name: 'Route 14 AM' }]);
  assert.deepEqual(f.map(x => x.name), ['run', 'day', 'riders', 'note']);
  assert.match(specialSays(), /one rider at a time, with a reason/);
  assert.match(incidentsSays({ office: true }), /Transportation office/);
  assert.match(incidentsSays({ office: false }), /you reported|your campus/);
  assert.equal(myBusLine({ driver: false, runs: [{}] }), 'You are the aide on the runs below. Open a run to see what its riders need.');
  assert.equal(myBusLine({ driver: true, runs: [] }), null);
});

test('nothing here names a student or reads a plan by itself, and the page uses it', () => {
  assert.doesNotMatch(src, /Ava|Cal |diagnos(is|ed) of/);
  assert.match(page, /transportation-special\.js/);
  for (const k of ['Special transportation', 'Incidents']) assert.match(page, new RegExp(`'${k}'`));
  for (const fn of ['tr_special', 'tr_record_need', 'tr_need_reveal', 'tr_end_need', 'tr_set_run_aide', 'tr_incidents', 'tr_incident', 'tr_report_incident',
    'tr_file_referral', 'tr_record_collision', 'tr_collision_report', 'tr_close_incident', 'tr_record_drill', 'tr_drills', 'tr_my_run_needs', 'tr_run_riders'])
    assert.match(page, new RegExp(`'${fn}'`), fn);
});

test('changing a record keeps its note, and the collision counts read as the law does', () => {
  const f = needFields({ plans: ['Special education'], restraints: [] }, { plan: 'Special education', note: 'Clip the blue vest' });
  assert.equal(f.find(x => x.name === 'note').value, 'Clip the blue vest');
  assert.doesNotMatch(collisionFields({}).map(x => x.label).join(' '), /driver/i);
  assert.doesNotMatch(page, /card\(`[^`]*\$\{[^}]*pill\(/, 'a pill goes in the card\'s third part, not its escaped title');
});
