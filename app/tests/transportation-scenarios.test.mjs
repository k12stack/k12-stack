// The Scenarios tab (app/transportation-scenarios.js, Transportation phase 5, 0241). What is tested here is what the
// screen says and offers from an answer of the server: the drawing into the page and the clicks run only in a browser.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { stopsLine, kind, drive, beside, checkBody, runButtons, stageRows, roadWorkers, roadJobs, roadMiles, roadActions, roadCard, setupCode, noticeEditable } from '../transportation-scenarios.js';

const src = readFileSync(new URL('../transportation-scenarios.js', import.meta.url), 'utf8');
const run = { id: 'r1', name: 'Riverbend morning A', kind: 'Changed', keep: true, published: false, drive: 'Not driven', route: 'rt1',
  stops: [{ stop: 's3', name: 'Mill <Lane>', at: '06:57', riders: 1 }, { stop: 's2', name: 'Oak Park gate', at: null, riders: 2 }] };

test('a run of a scenario lists its stops in order with a time and a count, and never an id', () => {
  const t = stopsLine(run);
  assert.match(t, /06:57 Mill &lt;Lane&gt; \(1\) › Oak Park gate \(2\)/);
  assert.doesNotMatch(t, /s3|s2/);
  assert.match(stopsLine({ stops: [] }), /No stops yet/);
});

test('each run says how it stands beside what is in force, and whether a driver has driven it', () => {
  assert.match(kind({ kind: 'Closing' }), /Closes/);
  assert.match(kind({ kind: 'New' }), /New/);
  assert.match(kind({ kind: 'Changed', proposed_by: 'Built-in estimate', times_estimated: true }), /Changed.*Built-in estimate.*Estimated times/s);
  assert.match(kind({ kind: 'Published' }), /In force/);
  assert.equal(kind({ kind: 'Same', proposed_by: 'A person' }), '');
  assert.match(drive({ drive: 'Not driven' }), /warn.*Not driven yet/s);
  assert.match(drive({ drive: 'Driven before the last change' }), /warn.*Drive it again/s);
  assert.match(drive({ drive: 'Problem', dry_run: { note: 'Turn too <tight>', driver_name: 'Dev Barton', driven_on: '2026-12-10' } }), /bad.*Problem.*Turn too &lt;tight&gt;.*Dev Barton/s);
  assert.match(drive({ drive: 'Works', dry_run: { driver_name: 'Dev Barton', driven_on: '2026-12-10' } }), /ok.*Works.*Dev Barton/s);
  assert.match(drive({ drive: 'Not needed' }), /Not needed/);
});

test('beside what is in force: miles are labelled an estimate, and a rider left without a seat stands out', () => {
  const c = { riders_moved: 1, riders_without_seat: 1, runs_new: 1, runs_changed: 1, runs_closed: 1,
    in_force: { runs: 3, buses: 2, miles: 4.2, miles_known_for: 2, longest_minutes: 10 }, scenario: { runs: 3, buses: 1, miles: null, miles_known_for: 0, longest_minutes: 14 },
    miles_note: 'Miles are a built-in estimate. They are not road miles.', minutes_note: 'Minutes run from the first stop to the last stop.' };
  const t = beside(c);
  assert.match(t, /kpi bad[^]*Riders left without a seat/);
  assert.match(t, /4\.2 estimated miles in force, for 2 of 3 runs/);
  assert.match(t, /Not known/, 'no miles are shown for the scenario when no run has every point');
  assert.match(t, /not road miles/);
  assert.match(t, /first stop to the last stop/);
  assert.match(t, /2 in force/);
  assert.doesNotMatch(beside({ ...c, riders_without_seat: 0 }), /kpi bad/);
});

test('the check card offers Publish only when every check passed and the role publishes', () => {
  const k = { can_publish: true, your_role_publishes: true, stage: { campus_name: 'Riverbend Elementary', runs: 3, riders_moved: 1 },
    checks: [{ name: 'Dry runs', ok: true, text: 'Every changed run was driven.' }, { name: 'Notices', ok: null, text: 'Drafted and not marked sent.' }] };
  const yes = checkBody(k);
  assert.match(yes, /id="scnpublish"/);
  assert.match(yes, /Riverbend Elementary/);
  assert.match(yes, /takes effect today/);
  assert.match(yes, /class="warn"/, 'a warning is shown as something to read, and does not stop the publish');
  const stopped = checkBody({ ...k, can_publish: false, checks: [{ name: 'Dry runs', ok: false, text: 'Riverbend morning A has not been driven.' }] });
  assert.doesNotMatch(stopped, /scnpublish/);
  assert.match(stopped, /stops the publish/);
  const notMine = checkBody({ ...k, can_publish: false, your_role_publishes: false });
  assert.doesNotMatch(notMine, /scnpublish/);
  assert.match(notMine, /Manager or above/);
});

test('a run is edited only in an open scenario, by a role that builds scenarios, before it is published', () => {
  const d = { can_manage: true, open: true, state: 'Draft' };
  assert.match(runButtons(d, run), /data-sedit="r1".*data-sstops="r1".*data-smove="r1"/s);
  assert.doesNotMatch(runButtons(d, run), /data-sdrive/, 'a dry run is recorded once the dry run has started');
  assert.match(runButtons({ ...d, state: 'Dry run' }, run), /data-sdrive="r1"/);
  assert.doesNotMatch(runButtons({ ...d, state: 'Dry run' }, { ...run, drive: 'Not needed' }), /data-sdrive/);
  assert.equal(runButtons({ ...d, can_manage: false }, run), '');
  assert.equal(runButtons({ ...d, open: false }, run), '');
  assert.equal(runButtons(d, { ...run, published: true }), '');
  assert.doesNotMatch(runButtons(d, { ...run, keep: false }), /data-sstops|data-smove/, 'a run that closes has no stops to set');
});

test('a stage is a campus: it shows what a publish would do there, and what is already in force', () => {
  const rows = stageRows({ stages: [{ campus: 'c1', campus_name: 'Riverbend Elementary', runs: 3, runs_new: 1, runs_changed: 1, runs_closed: 1, runs_published: 0, riders_moved: 1, riders_without_seat: 0 },
    { campus: 'c2', campus_name: 'Oak Middle', runs: 0, runs_new: 0, runs_changed: 0, runs_closed: 0, runs_published: 1, riders_moved: 0, riders_without_seat: 0 }] });
  assert.match(rows[0].what, /1 changed, 1 new, 1 closing/);
  assert.equal(rows[0].ready, true);
  assert.match(rows[1].what, /In force/);
  assert.equal(rows[1].ready, false);
});

test('the screen reads and writes through server functions, and sends no notice itself', () => {
  assert.doesNotMatch(src, /\bsel\(|\.from\(|fetch\(/, 'no table read and no request of its own');
  assert.doesNotMatch(src, /mailto:|sendEmail|notify\(/, 'a person sends a notice; the screen only shows it to be copied');
  for (const fn of ['tr_scenarios', 'tr_scenario', 'tr_scenario_compare', 'tr_publish_check', 'tr_publish', 'tr_roll_back', 'tr_create_scenario', 'tr_scenario_optimise', 'tr_record_dry_run', 'tr_draft_notices', 'tr_mark_notice_sent'])
    assert.match(src, new RegExp(`'${fn}'`), `${fn} is reachable from the screen`);
});

// ---------------------------------------------------------------- road routing (0242)
const W1 = { id: 'aaaaaaaa-0000-0000-0000-000000000001', name: 'District <server>', engine: 'vroom with osrm', version: '0.1.0', host: 'ops-1', removed: false, connected: true, last_seen: '2026-12-14T12:00:00Z' };
const ROAD = { allowed: true, can_manage: true, can_ask: true, codes_waiting: 1, note: 'A routing job holds points and counts. It holds no name and no rider.',
  workers: [W1, { ...W1, id: 'aaaaaaaa-0000-0000-0000-000000000002', name: 'Spare', connected: false }, { ...W1, id: 'aaaaaaaa-0000-0000-0000-000000000003', name: 'Old box', removed: true, connected: false }],
  jobs: [], road: [{ run: 'r1', name: 'Riverbend morning A', miles: 3.75, minutes: 10, fresh: true }, { run: 'r2', name: 'B', miles: null, minutes: 12, fresh: false }] };
const J = { id: 'bbbbbbbb-0000-0000-0000-000000000001', campus_name: 'Riverbend <Elementary>', direction: 'To school', state: 'Answered', requested_by: 'Rui Ortega', requested_at: '2026-12-14T12:00:00Z',
  stops: 2, riders: 2, vehicles: 2, worker_name: 'District <server>', engine: 'vroom <b>', runs_used: 1, drive_minutes: 10, road_miles: 3.75, stale: false };

test('road routing lists each worker with whether it has been heard from, and only a Manager removes one', () => {
  const t = roadWorkers(ROAD);
  assert.match(t, /District &lt;server&gt;/);
  assert.match(t, /ok[^<]*>Connected/); assert.match(t, /warn[^<]*>Not heard from/); assert.match(t, /Removed/);
  assert.equal((t.match(/data-rwrm=/g) || []).length, 2, 'a removed worker has no Remove button');
  assert.doesNotMatch(roadWorkers({ ...ROAD, can_manage: false }), /data-rwrm/);
  assert.match(t, /1 setup code is waiting/);
  assert.match(roadWorkers({ ...ROAD, workers: [], codes_waiting: 0 }), /No routing worker yet[^]*built-in planner/);
  assert.doesNotMatch(t.replace(/data-rwrm="[^"]*"/g, ''), /aaaaaaaa/, 'an id is never shown as text');
});

test('a routing request says where it stands, and an answer is applied only by a person, to a draft, while it still fits', () => {
  const row = (j, draft = true, r = ROAD) => roadJobs({ ...r, jobs: [j] }, draft);
  assert.match(row({ ...J, state: 'Waiting' }), /Waits for a routing worker/);
  assert.match(row({ ...J, state: 'Waiting' }), /data-rjcancel="bbbbbbbb/);
  assert.doesNotMatch(row({ ...J, state: 'Waiting' }), /data-rjapply/);
  assert.match(row({ ...J, state: 'Taken' }), /A worker is solving it/);
  const a = row(J);
  assert.match(a, /Riverbend &lt;Elementary&gt;[^]*To school/);
  assert.match(a, /1 run, 3\.75 road miles, 10 min of driving/);
  assert.match(a, /vroom &lt;b&gt;/, 'what the worker says about its engine is shown as text');
  assert.match(a, /data-rjapply="bbbbbbbb[^]*data-rjcancel="bbbbbbbb/);
  assert.match(row({ ...J, road_miles: null }), /1 run, 10 min of driving/, 'no miles are shown when the engine gave none');
  const stale = row({ ...J, stale: true });
  assert.match(stale, /warn[^<]*>Out of date/); assert.match(stale, /changed since/); assert.doesNotMatch(stale, /data-rjapply/); assert.match(stale, /data-rjcancel/);
  assert.doesNotMatch(row(J, false), /data-rjapply/, 'an answer is applied only to a draft');
  assert.match(row(J, false), /back to Draft/);
  assert.doesNotMatch(row(J, true, { ...ROAD, can_ask: false }), /data-rjapply|data-rjcancel/);
  const f = row({ ...J, state: 'Failed', problem: '1 stop is left out of the <answer>.' });
  assert.match(f, /bad[^<]*>Failed/); assert.match(f, /left out of the &lt;answer&gt;/); assert.doesNotMatch(f, /data-rj/);
  assert.match(row({ ...J, state: 'Applied', decided_by: 'Rui Ortega', decided_at: '2026-12-14T13:00:00Z' }), /ok[^<]*>Applied[^]*Rui Ortega/);
  assert.match(row({ ...J, state: 'Cancelled', decided_by: 'Rui Ortega' }), /Cancelled/);
  assert.match(roadJobs({ ...ROAD, jobs: [] }, true), /No road routing has been asked for/);
});

test('a run shows its road miles, and says so when they were measured for another stop order', () => {
  assert.match(roadMiles(ROAD, 'r1'), /3\.75 road miles, 10 min of driving/);
  assert.doesNotMatch(roadMiles(ROAD, 'r1'), /another/);
  assert.match(roadMiles(ROAD, 'r2'), /12 min of driving[^]*measured for another stop order/);
  assert.doesNotMatch(roadMiles(ROAD, 'r2'), /road miles/);
  assert.equal(roadMiles(ROAD, 'r9'), ''); assert.equal(roadMiles(null, 'r1'), '');
});

test('road routing is asked for in a draft, with a worker, by a role that builds scenarios', () => {
  const d = { state: 'Draft', open: true, can_manage: true };
  assert.match(roadActions(ROAD, d), /id="roadask"[^]*id="roadworker"/);
  assert.doesNotMatch(roadActions(ROAD, { ...d, state: 'Dry run' }), /roadask/);
  assert.doesNotMatch(roadActions({ ...ROAD, workers: [ROAD.workers[2]] }, d), /roadask/, 'a removed worker does not count');
  assert.doesNotMatch(roadActions({ ...ROAD, can_ask: false }, d), /roadask/);
  assert.doesNotMatch(roadActions({ ...ROAD, can_manage: false }, d), /roadworker/);
  assert.equal(roadActions({ ...ROAD, can_manage: false, can_ask: false }, d), '');
});

test('the road routing card says what a job holds, and that a person applies and publishes', () => {
  const t = roadCard(ROAD, { state: 'Draft', open: true });
  assert.match(t, /points and counts/); assert.match(t, /no name/);
  assert.match(t, /District &lt;server&gt;/);
  assert.equal(roadCard(null, { state: 'Draft' }), '');
  assert.match(roadCard({ ...ROAD, workers: [] }, { state: 'Draft', open: true }), /built-in planner/);
});

test('a setup code is shown once with the address the worker calls, and nothing else of the worker', () => {
  const t = setupCode({ code: 'ABCD-EFGH-JKLM', note: 'Shown once. It works one time, for one hour.' }, 'https://x.example/functions/v1/routing-worker');
  assert.match(t, /<b>ABCD-EFGH-JKLM<\/b>/); assert.match(t, /https:\/\/x\.example\/functions\/v1\/routing-worker/); assert.match(t, /Shown once/);
  assert.match(t, /no name/i);
});

test('the screen never calls the worker\'s own door', () => {
  assert.doesNotMatch(src, /tr_worker_jobs|tr_worker_answer/);
  for (const fn of ['tr_routing', 'tr_request_routing', 'tr_apply_routing', 'tr_cancel_routing', 'tr_create_worker_enrollment', 'tr_revoke_worker'])
    assert.match(src, new RegExp(`'${fn}'`), `${fn} is reachable from the screen`);
});

test('a drafted notice can still be saved and marked sent after the last stage is published', () => {
  const draft = { state: 'Draft' }, sent = { state: 'Marked sent' };
  assert.equal(noticeEditable({ can_manage: true, open: false, state: 'Published' }, draft), true, 'families are told after the publish');
  assert.equal(noticeEditable({ can_manage: true, open: true, state: 'Draft' }, draft), true);
  assert.equal(noticeEditable({ can_manage: true, open: false, state: 'Published' }, sent), false, 'a notice marked sent is kept as it is');
  assert.equal(noticeEditable({ can_manage: false, open: true, state: 'Draft' }, draft), false);
});
