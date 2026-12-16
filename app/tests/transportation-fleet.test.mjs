// Drivers, coverage, inspections and readings (app/transportation-fleet.js), Transportation phase 7 (0244). What is
// tested is what each says and offers from an answer of the server; the dialogs and clicks run only in a browser.
// The answers are made up here in the shape the server sends (stacks/transportation/tests/fleet.test.sql checks the server).
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { itemText, checkCell, clearedCell, coverState, needsCover, hasCover, coverCandidates, odometerCell, todayCell, failedRow,
  inspectionFields, answersFrom, answersMissing, nextInspection, myBusSays, doneCell } from '../transportation-fleet.js';

const src = readFileSync(new URL('../transportation-fleet.js', import.meta.url), 'utf8');
const page = readFileSync(new URL('../pages/transportation.js', import.meta.url), 'utf8');
const SBD = { type: 'SBD', name: 'School bus driver certificate', state: 'Valid', expires: '2028-01-20' };
const MED = { type: 'MED', name: "Medical examiner's certificate", state: 'Expired', expires: '2026-12-11' };

test('each state of a credential reads in words, and none carries a number', () => {
  assert.match(itemText(MED), /Medical examiner's certificate expired Dec 11, 2026/);
  assert.match(itemText({ ...SBD, state: 'Expiring' }), /School bus driver certificate expires Jan 20, 2028/);
  assert.match(itemText({ ...SBD, state: 'Missing' }), /^No School bus driver certificate on file$/);
  assert.match(itemText({ ...SBD, state: 'Not verified' }), /not yet verified by Human Resource/);
  assert.match(itemText({ type: 'XYZ', name: 'XYZ', state: "Not in Human Resource's list" }), /not in Human Resource's list/);
  assert.doesNotMatch(src, /\.number\b(?!\))/, 'the module never reads a credential number');
});

test("a driver's check says ready or not, and lists only what to look at", () => {
  const notReady = checkCell({ ready: false, items: [SBD, MED] });
  assert.match(notReady, /bad.*Not ready/s); assert.match(notReady, /expired/); assert.doesNotMatch(notReady, /School bus/);
  assert.match(checkCell({ ready: true, items: [SBD] }), /ok">Ready</);
  assert.match(checkCell({ ready: true, items: [SBD, { ...MED, state: 'Expiring' }] }), /warn">Ready, look ahead/);
  assert.match(checkCell({ ready: true, none_required: true, items: [] }), /Nothing checked.*No credential is named in Settings/s);
  assert.match(checkCell({ ready: false, inactive: true, items: [] }), /Inactive/);
  assert.match(checkCell({ ready: true, items: [SBD], absence: 'Absent' }), /Off today/);
  assert.match(checkCell(null), /Not checked/);
});

test('the background check is shown only as cleared or not', () => {
  assert.match(clearedCell({ cleared: true }), /On file, cleared/);
  assert.match(clearedCell({ cleared: false }), /Not on file as cleared/);
});

test("a route's day reads in words, and never says why a driver is off", () => {
  const absent = { id: 'r1', name: 'Route 3', driver: 'd3', driver_name: 'Hana Kowalski', state: 'Absent' };
  assert.match(coverState(absent), /bad.*Absent.*Choose who covers it/s);
  assert.doesNotMatch(coverState(absent), /sick|leave|LSL/i);
  assert.match(coverState({ ...absent, state: 'Covered', covering_name: 'Ruth Castillo', note: 'Hana is off' }), /Ruth Castillo covers for Hana Kowalski: Hana is off/);
  assert.match(coverState({ ...absent, state: 'Not ready', why: "medical examiner's certificate expired" }), /Medical examiner&#39;s certificate expired\./);
  assert.equal(needsCover(absent), true); assert.equal(needsCover({ state: 'Driving' }), false); assert.equal(needsCover({ state: 'Covered' }), false);
});

test('only a ready driver who is not off or covering is offered to cover, with their own route named', () => {
  const cov = { drivers: [
    { id: 'd1', name: 'Ruth', ready: true, route: 'Route 1' }, { id: 'd2', name: 'Devon', ready: false },
    { id: 'd3', name: 'Hana', ready: true, absence: 'Absent' }, { id: 'd5', name: 'Pat', ready: true, covering: 'Route 2' },
    { id: 'd6', name: 'Lee', ready: true }, { id: 'd7', name: 'Ann', ready: true, absence: 'Asked off' }] };
  const got = coverCandidates(cov, { driver: 'd6' });
  assert.deepEqual(got.map(x => x.value), ['d1', 'd7']);
  assert.match(got[0].label, /drives Route 1/); assert.match(got[1].label, /asked off/);
});

test('the fleet shows the odometer, miles this school year and today\'s inspections', () => {
  const v = { odometer: 52040, odometer_on: '2026-12-15', year_start_odometer: 49000 };
  assert.match(odometerCell(v), /52,040.*Read Dec 15, 2026; 3,040 miles this school year/s);
  assert.match(odometerCell({ odometer: null }), /No reading/);
  assert.doesNotMatch(odometerCell({ odometer: 10, year_start_odometer: 10 }), /miles this/);
  assert.match(todayCell({ today: { 'Pre-trip': 'Passed', 'Post-trip': 'Failed' } }), /ok">Pre-trip passed.*bad">Post-trip failed/s);
  assert.match(todayCell({ today: {} }), /None yet today/);
  assert.equal(failedRow({ items: 'Brakes: Soft pedal', work_order: 'WO-12', work_order_status: 'Open' }).repair, 'WO-12, Open');
  assert.equal(failedRow({ items: 'x' }).repair, 'Not opened');
});

test('the inspection form asks every item, and a failed item needs a few words', () => {
  const items = [{ id: 'a', label: 'Brakes', critical: true }, { id: 'b', label: 'Mirrors', critical: false }];
  const f = inspectionFields(items);
  assert.equal(f.length, 4); assert.match(f[0].label, /out of service/); assert.doesNotMatch(f[2].label, /out of service/);
  const ans = answersFrom({ ok_a: 'Failed', note_a: ' Soft pedal ', ok_b: 'Passed', note_b: '' }, items);
  assert.deepEqual(ans, [{ item: 'a', ok: false, note: 'Soft pedal' }, { item: 'b', ok: true, note: null }]);
  assert.equal(answersMissing(ans, items), '');
  assert.equal(answersMissing(answersFrom({ ok_a: 'Failed', note_a: '', ok_b: 'Failed', note_b: 'no' }, items), items), 'Say what is wrong with Brakes, Mirrors.');
});

test('a cover whose driver is since off or not ready says so, and can be changed or taken off', () => {
  const r = { id: 'r', name: 'Route 3', driver_name: 'Hana Kowalski', covering_name: 'Ruth Castillo' };
  assert.match(coverState({ ...r, state: 'Cover is off' }), /bad.*Cover is off.*Ruth Castillo is off that day\. Choose someone else\./s);
  assert.match(coverState({ ...r, state: 'Cover not ready', why: 'school bus driver certificate expired' }), /Ruth Castillo is not ready to drive: school bus driver certificate expired\./);
  assert.equal(needsCover({ state: 'Cover is off' }), true); assert.equal(needsCover({ state: 'Cover not ready' }), true);
  assert.match(page, /F\.hasCover\(r\)/);
  assert.equal(hasCover({ state: 'Cover is off' }), true); assert.equal(hasCover({ state: 'Driving' }), false);
});

test('no item starts out passed: the driver answers each one, and a blank one is named', () => {
  const items = [{ id: 'a', label: 'Brakes', critical: true }, { id: 'b', label: 'Mirrors', critical: false }];
  const f = inspectionFields(items);
  assert.ok(f.filter(x => x.name.startsWith('ok_')).every(x => !x.value && x.blank && x.required));
  const ans = answersFrom({ ok_a: '', note_a: '', ok_b: 'Passed', note_b: '' }, items);
  assert.equal(ans[0].ok, null);
  assert.equal(answersMissing(ans, items), 'Say whether Brakes passed or failed.');
});

test('My bus says what comes next, and the post-trip follows the pre-trip', () => {
  const list = { 'Pre-trip': [{ id: 'a' }], 'Post-trip': [{ id: 'b' }] };
  assert.equal(nextInspection({ done: {} }, list), 'Pre-trip');
  assert.equal(nextInspection({ done: { 'Pre-trip': 'Passed' } }, list), 'Post-trip');
  assert.equal(nextInspection({ done: { 'Pre-trip': 'Failed', 'Post-trip': 'Passed' } }, list), null);
  assert.equal(nextInspection({ done: {} }, { 'Pre-trip': [], 'Post-trip': [] }), null);
  assert.match(myBusSays({ school_day: false }), /not a school day/);
  assert.match(myBusSays({ school_day: true, buses: [] }), /not driving a bus today/);
  assert.match(myBusSays({ school_day: true, buses: [{}], check: { ready: false } }), /not ready to drive/);
  assert.match(myBusSays({ school_day: true, buses: [{}], check: { ready: true } }), /pre-trip before you leave/);
  assert.match(doneCell({ done: {} }, 'Pre-trip'), /warn">Pre-trip to do/);
});

test('the screens use the module and the driver screen exists', () => {
  assert.match(page, /from '\.\.\/transportation-fleet\.js'/);
  assert.match(page, /async 'My bus'\(\)/);
  assert.doesNotMatch(page, /that check is not built yet/);
  for (const fn of ['tr_coverage', 'tr_cover_route', 'tr_save_inspection_item', 'tr_my_bus', 'tr_submit_inspection', 'tr_record_reading'])
    assert.match(page, new RegExp(`'${fn}'`), fn);
});
