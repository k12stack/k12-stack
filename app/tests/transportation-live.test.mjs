// The Live buses tab (app/transportation-live.js) and the family portal's bus card (app/family-bus.js), Transportation
// phase 6 (0243). What is tested here is what each says and offers from an answer of the server; the drawing and the
// clicks run only in a browser. The answers come from the demo district (transportation-fixtures.js) or are made up below.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { clock, stateCell, liveHead, runRows, busRows, actualBody, unitRows, connectionBody, ZONAR_FIELDS, ackable } from '../transportation-live.js';
import { familyBus } from '../family-bus.js';
import { TRANSPORTATION as TR } from './transportation-fixtures.js';

const src = readFileSync(new URL('../transportation-live.js', import.meta.url), 'utf8');
const fam = readFileSync(new URL('../family-bus.js', import.meta.url), 'utf8');
const L = TR.tr_live;
const late = { run: 'r9', name: 'Oak <south>', route: 'Route 9', bus: '14', direction: 'To school', campus: 'Oak', first: '07:05:00', last: '07:12:00',
  state: 'Late', minutes_late: 12, last_seen: '2026-12-11T13:16:00Z', late: { minutes: 12, simulated: false, acknowledged_by: null, note: null, cleared: false } };

test('a time from the server reads on a 12-hour clock', () => {
  assert.equal(clock('06:40'), '6:40 AM');
  assert.equal(clock('13:05:00'), '1:05 PM');
  assert.equal(clock('00:10'), '12:10 AM');
  assert.equal(clock(null), '');
});

test('each state of a run reads in words, and a late run says by how much', () => {
  assert.match(stateCell(late), /bad.*Late, 12 minutes/s);
  assert.match(stateCell({ state: 'On time', minutes_late: 0 }), /ok.*On time/s);
  assert.match(stateCell({ state: 'No signal' }), /warn.*No signal/s);
  assert.match(stateCell({ state: 'No signal' }), /no reading/i);
  assert.match(stateCell({ state: 'Done' }), /Done/);
  assert.match(stateCell({ state: 'Not started' }), /Not started/);
  assert.match(stateCell({ ...late, late: { ...late.late, acknowledged_by: 'Dana <Ruiz>', note: 'Flat tire' } }), /Seen by Dana &lt;Ruiz&gt;.*Flat tire/s);
  assert.match(stateCell({ ...late, late: { ...late.late, simulated: true } }), /Simulated/);
  assert.match(stateCell({ state: 'On time', minutes_late: 3, late: { minutes: 12, cleared: true } }), /Was 12 minutes late/);
});

test('the heading says the buses are simulated when they are, and when the day is not a school day', () => {
  assert.match(liveHead(L), /simulated/i);
  assert.match(liveHead(L), /made up|not real/i);
  assert.match(liveHead({ ...L, school_day: false }), /not a school day/i);
  const z = liveHead({ ...L, provider: 'Zonar', simulated: false, connection: { last_pull_at: '2026-12-11T13:19:00Z', positions_last: 6 } });
  assert.doesNotMatch(z, /simulated/i);
  assert.match(z, /Zonar/);
  assert.match(liveHead({ ...L, provider: 'Zonar', simulated: false, connection: { last_error: 'The Zonar request answered <401>.' } }), /answered &lt;401&gt;/);
  // A real district with no feed yet: no made-up buses, and the screen says what to do.
  const none = liveHead({ ...L, provider: 'Simulator', simulated: false });
  assert.match(none, /No GPS provider is connected/);
  assert.doesNotMatch(none, /simulated|Positions come from Simulator/i);
  assert.match(connectionBody({ provider: 'Simulator', simulated: false, connection: null }), /connect the account here/);
});

test('the run list shows every run of the morning, its bus and its state, with no stop and no rider', () => {
  const t = runRows(L);
  for (const r of L.runs) { assert.ok(t.includes(r.name.replace(/&/g, '&amp;')), r.name); assert.ok(t.includes(r.bus)); }
  assert.match(t, /6:40 AM/);
  assert.doesNotMatch(t, /Sample (Quarry|Ridge|Creek|Oak)/, 'stops are not listed in the run list');
  assert.match(t, /data-actual=/);
  const withLate = runRows({ ...L, runs: [late] });
  assert.match(withLate, /Oak &lt;south&gt;/);
  assert.match(withLate, /data-ack="r9"/);
  assert.doesNotMatch(runRows({ ...L, can_dispatch: false, runs: [late] }), /data-ack/, 'only a dispatcher marks a late run seen');
  assert.doesNotMatch(runRows({ ...L, runs: [{ ...late, late: { ...late.late, acknowledged_by: 'Dana' } }] }), /data-ack/);
  assert.match(runRows({ ...L, runs: [] }), /No run has stop times today/);
});

test('a run can be marked seen only while it is late and no one has', () => {
  assert.equal(ackable(late, true), true);
  assert.equal(ackable(late, false), false);
  assert.equal(ackable({ ...late, late: null }, true), false);
  assert.equal(ackable({ ...late, late: { ...late.late, acknowledged_by: 'Dana' } }, true), false);
});

test('the bus list shows each bus heard from in the last ten minutes, and never a point', () => {
  const t = busRows(L);
  for (const b of L.buses) assert.ok(t.includes(b.bus));
  assert.doesNotMatch(t, /31\.05|-97\.04/);
  assert.match(busRows({ ...L, buses: [] }), /No bus has reported/);
});

test('planned against actual lists each stop with its planned time and when it was reached', () => {
  const a = TR.tr_run_actual, t = actualBody(a);
  assert.match(t, /6:40 AM/);
  for (const s of a.stops) assert.ok(t.includes(s.stop));
  assert.match(t, /Reached/);
  const off = actualBody({ ...a, stops: [{ seq: 1, stop: 'Mill <Lane>', planned: '07:05', reached: '07:17', state: 'Reached', minutes_off: 12 },
    { seq: 2, stop: 'Oak', planned: '07:12', reached: null, state: 'Passed', minutes_off: null }, { seq: 3, stop: 'Elm', planned: '07:20', state: 'Not yet' }],
    late: { minutes: 12, first_late_at: '2026-12-11T13:16:00Z', acknowledged_by: 'Dana', note: 'Flat <tire>' } });
  assert.match(off, /Mill &lt;Lane&gt;/);
  assert.match(off, /12 minutes late/);
  assert.match(off, /Passed/);
  assert.match(off, /without stopping|did not stop/i);
  assert.match(off, /Flat &lt;tire&gt;/);
});

test('a Manager sees the units and the Zonar connection; nothing in either is the password', () => {
  const u = unitRows(L);
  assert.match(u, /data-unit=/);
  assert.match(u, /None set/);
  const c = connectionBody({ ...L, connection: { account: 'acct<1>', base_url: 'https://omi.zonarsystems.net', owner: 'Dana', saved_at: '2026-12-10T10:00:00Z',
    last_pull_at: '2026-12-11T13:19:00Z', last_error: null, positions_last: 6 } });
  assert.match(c, /acct&lt;1&gt;/);
  assert.match(c, /zonarsystems\.net/);
  assert.match(c, /read-only/i);
  assert.match(c, /not shown|never shown/i);
  assert.match(connectionBody(L), /No Zonar account is connected/);
  assert.match(connectionBody({ ...L, simulated: false, provider: 'Zonar', connection: null }), /Settings/);
  assert.deepEqual(ZONAR_FIELDS.map(f => f.name), ['account', 'base_url', 'username', 'password']);
  assert.equal(ZONAR_FIELDS.find(f => f.name === 'password').type, 'password');
  assert.doesNotMatch(src, /localStorage|sessionStorage|console\.log/, 'the sign-in is not kept in the browser');
  assert.match(src, /callFunction\('zonar-pull', '\/credentials'/);
});

test('the tab refreshes only while it is on the page, and moves simulated buses only when the district simulates', () => {
  assert.match(src, /isConnected/);
  assert.match(src, /clearInterval/);
  assert.match(src, /simulated[^\n]*tr_simulate_now|tr_simulate_now[^\n]*simulated/);
});

// ---------- the family portal ----------
const ride = { direction: 'To school', stop: 'Oak Park <gate>', stop_lat: 29.6, stop_lng: -95.6, time: '7:12 AM', bus: '14', state: 'Late', minutes_late: 12,
  reached: null, near: { lat: 29.6, lng: -95.6, at: '2026-12-11T13:28:00Z' }, near_note: null };

test('a parent sees the bus, the stop and the time, late or not, and whether the bus is near', () => {
  const t = familyBus({ allowed: true, day: '2026-12-11', rides: [ride] });
  assert.match(t, /Bus 14/);
  assert.match(t, /Oak Park &lt;gate&gt;/);
  assert.match(t, /7:12 AM/);
  assert.match(t, /about 12 minutes late/);
  assert.match(t, /near your stop/);
  assert.doesNotMatch(t, /29\.6|-95\.6/, 'no point is written out');
  const far = familyBus({ allowed: true, rides: [{ ...ride, state: 'On time', minutes_late: 0, near: null, near_note: 'The bus is not near your stop right now.' }] });
  assert.match(far, /On time/);
  assert.match(far, /not near your stop/);
  assert.match(familyBus({ allowed: true, rides: [{ ...ride, state: 'Done', reached: '07:24', near: null }] }), /reached your stop at 7:24 AM/);
  assert.match(familyBus({ allowed: true, rides: [{ ...ride, state: 'No signal', near: null, near_note: 'No recent position from the bus.' }] }), /No recent position/);
  assert.match(familyBus({ allowed: true, rides: [] }), /No bus ride is on record for today/);
  const ahead = familyBus({ allowed: true, rides: [ride], changed_on: '2027-01-01', next: { day: '2027-01-04', rides: [{ direction: 'To school', stop: 'Mill <Lane>', time: '6:55 AM', bus: '22' }] } });
  assert.match(ahead, /The stop, the time or the bus changed on Fri, Jan 1\./);
  assert.match(ahead, /Starting Mon, Jan 4[\s\S]*Bus 22 at Mill &lt;Lane&gt;, 6:55 AM/);
  assert.doesNotMatch(t, /Starting|changed on/, 'nothing about a change when there is none');
});

test('when the parent may not see it, the card says only what the server said', () => {
  assert.equal(familyBus({ allowed: false, reason: 'Not <available>.' }), '<p class="small">Not &lt;available&gt;.</p>');
  assert.doesNotMatch(fam, /^import .*(supabase|rpc)/m, 'the card only draws; the portal asks the server');
});
