// Field and activity trips (app/transportation-trips.js), Transportation phase 8 (0245). What is tested is what each
// says and gathers from an answer of the server; the dialogs and clicks run only in a browser.
// The answers are made up here in the shape the server sends (stacks/transportation/tests/trips.test.sql checks the server).
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { statusPill, money, tripWhen, riders, estimateText, tripsSays, groups, requestFields, requestFrom, assignFields, vehiclesFrom,
  assignMissing, tripFacts, rateRows } from '../transportation-trips.js';

const src = readFileSync(new URL('../transportation-trips.js', import.meta.url), 'utf8');
const page = readFileSync(new URL('../pages/transportation.js', import.meta.url), 'utf8');
const TRIP = { id: 'TRIP-1', kind: 'Field trip', purpose: 'Science museum', destination: 'Houston Museum of Natural Science', campus_name: 'Riverbend Elementary',
  leaves_at: '2027-01-07T15:00:00Z', returns_at: '2027-01-07T20:00:00Z', students: 50, adults: 6, wheelchair: 0, miles: 40, status: 'Requested',
  account_name: '199-11-6494.00-101 Field trips', requested_by: 'Tia Brooks', estimate: null };

test('money reads in dollars, and nothing when there is no amount', () => {
  assert.equal(money(210), '$210.00'); assert.equal(money('1234.5'), '$1,234.50'); assert.equal(money(null), ''); assert.equal(money(''), '');
});

test('a trip says when it goes, and who is going in counts only', () => {
  assert.match(tripWhen(TRIP), / to /); assert.equal(tripWhen({}), '');
  assert.match(tripWhen({ ...TRIP, returns_at: '2027-01-09T20:00:00Z' }), /Jan 7.* to .*Jan 9/);
  assert.equal(riders(TRIP), '50 students, 6 adults');
  assert.equal(riders({ students: 1, adults: 1, wheelchair: 2 }), '1 student, 1 adult, 2 needing a wheelchair spot');
});

test('the estimate says what it counts and what it leaves out', () => {
  assert.match(estimateText({ amount: 210, vehicles: 1, basis: 'Buses assigned', missing: [] }), /^About \$210\.00, for 1 vehicle on the trip\.$/);
  assert.match(estimateText({ amount: 99, vehicles: 2, basis: 'Before buses are assigned', missing: ['miles'] }), /2 vehicles it would take\. It leaves out mileage, since the request gives no miles/);
  assert.match(estimateText({ amount: null, missing: ['mile_rate', 'hour_rate'] }), /has not set what a trip costs/);
  assert.match(estimateText({ amount: 2565, vehicles: 1, basis: 'Buses assigned', missing: ['overnight'] }), /It leaves out driver time, since the trip is out overnight/);
  assert.equal(estimateText(null), 'No estimate.');
});

test('a waiting trip reads as waiting, and the screen speaks to the office or the requester', () => {
  assert.match(statusPill('Requested'), /Waiting/); assert.match(statusPill('Denied'), /Denied/);
  assert.match(tripsSays({ can: { schedule: true } }), /Put buses and drivers on each/);
  assert.match(tripsSays({ can: {} }), /Ask for a bus/);
  assert.match(tripsSays({ can: {} }), /supervisor or principal approves/);
  const g = groups([TRIP, { ...TRIP, id: 'TRIP-2', status: 'Approved' }, { ...TRIP, id: 'TRIP-3', status: 'Cancelled' }]);
  assert.deepEqual([g.waiting.length, g.ahead.length, g.earlier.length], [1, 1, 1]);
});

test('the request form offers the server\'s campuses and accounts, asks for no student, and sends only what was typed', () => {
  const f = requestFields({ campuses: [{ id: 'c1', name: 'Riverbend Elementary' }], accounts: [{ id: 'a1', key: 'TRIPS', name: 'Field trips' }] });
  assert.deepEqual(f.find(x => x.name === 'campus').options, [{ value: 'c1', label: 'Riverbend Elementary' }]);
  assert.deepEqual(f.find(x => x.name === 'account').options, [{ value: 'a1', label: 'TRIPS Field trips' }]);
  assert.ok(f.every(x => !/student name|roster/i.test(x.label)));
  assert.deepEqual(requestFrom({ purpose: 'Zoo', miles: '', adults: '0' }), { purpose: 'Zoo', adults: '0' });
});

test('the assign form starts with everyone on the first vehicle, and its rows become the list the server takes', () => {
  const d = { choices: { vehicles: [{ id: 'v1', label: 'Bus 101 (71 seats)', status: 'In service' }, { id: 'v5', label: 'Bus 105 (71 seats)', status: 'Out of service' }],
    drivers: [{ id: 'd1', label: 'Dev Barton' }] }, assigned: [] };
  const f = assignFields(TRIP, d, 2);
  assert.equal(f.find(x => x.name === 'students_0').value, 50); assert.equal(f.find(x => x.name === 'students_1').value, 0);
  assert.match(f.find(x => x.name === 'vehicle_0').options[1].label, /out of service/);
  const list = vehiclesFrom({ vehicle_0: 'v1', driver_0: 'd1', students_0: '50', adults_0: '6', vehicle_1: '', students_1: '0' }, 2);
  assert.deepEqual(list, [{ vehicle: 'v1', driver: 'd1', students: 50, adults: 6 }]);
  assert.equal(assignMissing(list, TRIP), '');
  assert.match(assignMissing([{ vehicle: 'v1', driver: null, students: 20, adults: 6 }], TRIP), /carry 20 students and 6 adults\. The trip has 50 and 6/);
  assert.match(assignMissing([], TRIP), /at least one vehicle/);
});

test('a trip\'s facts name who asked and what it cost, and never a student', () => {
  const html = tripFacts({ ...TRIP, status: 'Completed', actual_cost: 226, actual_miles: 42, actual_hours: 5.5 }, null).map(x => x.join(' ')).join(' ');
  assert.match(html, /\$226\.00 for 42 miles and 5\.5 driver hours/); assert.match(html, /Tia Brooks/);
  const denied = tripFacts({ ...TRIP, status: 'Denied', decided_by: 'Pat Ruiz', decision_note: 'Moved to spring.' }, null).map(x => x.join(' ')).join(' ');
  assert.match(denied, /Denied by Pat Ruiz: Moved to spring\./);
  assert.match(rateRows([{ kind: 'Per mile', amount: 2.5, starts_on: '2026-11-16' }])[0].amount_text, /^\$2\.50 a mile$/);
});

test('the screen reads only server functions, and the Trips menu is in the stack', () => {
  assert.doesNotMatch(src + page, /sel\('tr_trip|from\('tr_trip/);
  assert.match(page, /async Trips\(\)/); assert.match(page, /rpc\('tr_trips'\)/);
  const manifest = readFileSync(new URL('../../stacks/manifest.js', import.meta.url), 'utf8');
  assert.match(manifest, /"Fleet",\s*"Trips",\s*"Special transportation",\s*"Incidents",\s*"State reports",\s*"My bus"/);
});
