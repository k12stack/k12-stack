// Work orders for a whole district (0360) and the asbestos and pest registers (0361): the screens draw from recorded answers,
// and the forms offer only what the database takes. The first test is the one that would have caught "Critical".
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { WORK_ORDERS as W } from './work-orders-fixtures.js';
import { hoursText, minutesFrom, costText, jobHtml, photosHtml, joinedHtml, stepsHtml, updatesHtml, costHtml, requestsHtml } from '../wo-job.js';
import { listHtml } from '../wo-list.js';
import { stockHtml, linesFrom } from '../wo-stock.js';
import { calendarHtml, span } from '../wo-calendar.js';
import { registersHtml } from '../wo-registers.js';

const root = new URL('../../', import.meta.url), read = p => readFileSync(new URL(p, root), 'utf8');
const words = t => [...t.matchAll(/'([^']+)'/g)].map(m => m[1]);
const whole = html => assert.doesNotMatch(html, /undefined|NaN|\[object Object\]|>null</, 'a value fell through unformatted');

test('every place that asks how urgent a work order is offers what the database takes', () => {
  const sql = readdirSync(new URL('supabase/migrations/', root)).sort().map(f => read('supabase/migrations/' + f)).join('\n');
  const allowed = words(sql.match(/priority text not null default 'Medium' check \(priority in \(([^)]*)\)/)[1]).sort();
  assert.deepEqual(allowed, ['Emergency', 'High', 'Low', 'Medium']);
  const campus = read('app/pages/campus.js'), form = campus.slice(campus.indexOf('async function quickWorkOrder'), campus.indexOf('async function quickTicket'));
  assert.deepEqual(words(form.match(/label: 'How urgent'[^[]*\[([^\]]*)\]/)[1]).sort(), allowed, 'the campus form');
  assert.deepEqual(words(read('app/pages/workorders.js').match(/const PRIORITIES = \[([^\]]*)\]/)[1]).sort(), allowed, 'Maintenance\'s form');
  assert.deepEqual(words(read('app/wo-job.js').match(/const PRIORITIES = \[([^\]]*)\]/)[1]).sort(), allowed, 'the update form');
  const swift = read('ios/Packages/K12StackCore/Sources/K12StackCore/CampusScreens.swift');
  assert.deepEqual([...swift.match(/workOrderUrgencies = \[([^\]]*)\]/)[1].matchAll(/"([^"]+)"/g)].map(m => m[1]).sort(), allowed, 'the iPhone app');
});

test('hours are read the way people write them', () => {
  assert.equal(minutesFrom('1.5'), 90); assert.equal(minutesFrom('1:30'), 90); assert.equal(minutesFrom('.25'), 15); assert.equal(minutesFrom('24'), 1440);
  for (const bad of ['', '0', '25', '1:75', 'two', '-1']) assert.equal(minutesFrom(bad), null, bad);
  assert.equal(hoursText(75), '1 h 15 min'); assert.equal(hoursText(60), '1 h'); assert.equal(hoursText(20), '20 min');
});

test('Maintenance\'s work order shows labor, parts, vendors and the messages, and what it costs adds up', () => {
  const j = W.job_tech, html = jobHtml(W.work_order_card, W.work_order_job); whole(html); whole(costHtml(j));
  assert.equal(+j.costs.total, +j.costs.labor + +j.costs.parts + +j.costs.vendor); assert.match(costText(j.costs), /^\$[\d,.]+: labor/);
  assert.match(html, /id="upd"/); assert.match(html, /id="plan"/); assert.match(html, /id="tovendor"/); assert.match(html, /id="part"/);
  assert.match(html, /Job sheet to give the vendor/); assert.match(html, /Nothing is paid from here/); assert.match(html, /pay comes from the time clock/);
  assert.match(html, /TRUCK-7/, 'a part can come from the truck');
});

test('the person who asked sees the updates and can answer, and no cost', () => {
  assert.equal(W.job_asker.costs, undefined); assert.equal(costHtml(W.job_asker), '');
  const open = updatesHtml(W.job_asker); whole(open); assert.match(open, /id="reply"/); assert.doesNotMatch(open, /id="reopen"/); assert.match(open, /Waiting on a part/);
  assert.match(updatesHtml(W.job_done), /id="reopen"/, 'a finished one can be reopened');
  const mine = requestsHtml(W.my_requests); whole(mine); for (const w of W.my_requests.requests) assert.ok(mine.includes(w.id));
});

test('the list pages, filters and says how many there are', () => {
  const r = W.work_orders_list, html = listHtml(r); whole(html);
  assert.ok(html.includes(`${r.total} work orders`)); assert.doesNotMatch(html, /id="next"/, 'one page needs no buttons');
  assert.match(listHtml({ ...r, total: 41207, pages: 825, page: 3 }), /41,207 work orders, page 3 of 825[\s\S]*id="next"/);
  assert.match(listHtml({ ...r, views: [{ id: 'v', name: 'Mine <b>', filter: {} }] }), /Mine &lt;b&gt;/);
});

test('Parts shows every place, moves and counts', () => {
  const html = stockHtml(W.stock_app); whole(html);
  for (const p of W.stock_app.places) assert.ok(html.includes(p.name)); assert.match(html, /data-yes=/, 'the waiting count can be decided');
  assert.deepEqual(linesFrom({ 'q:P-A': '3', 'q:P-B': '', 'q:P-C': '0', note: 'x' }, 'counted'), [{ item: 'P-A', counted: 3 }, { item: 'P-C', counted: 0 }], 'a zero is a count, a blank is not');
});

test('the registers draw every tab, and an unverified rule says so', () => {
  for (const t of ['Asbestos', 'Pests', 'People', 'Notices', 'Rules']) whole(registersHtml(W.building_registers, t));
  assert.match(registersHtml(W.building_registers, 'Rules'), /UNVERIFIED — LEGAL REVIEW REQUIRED/);
  assert.match(registersHtml(W.building_registers, 'Asbestos'), /Overdue/); assert.match(registersHtml(W.building_registers, 'Pests'), /Sign given/);
  const reader = registersHtml({ ...W.building_registers, may_record: false, may_manage: false }, 'Pests'); assert.doesNotMatch(reader, /data-done|addpest/);
  for (const t of ['Asbestos', 'Pests', 'People', 'Notices', 'Rules']) assert.doesNotMatch(registersHtml(W.building_registers, t).replace(/does not say a building complies/, ''), /complian|complies/i, 'no screen says a building complies');
});

test('photos on a work order show on the website, and adding one follows the server (0783)', () => {
  assert.match(jobHtml(W.work_order_card, W.work_order_job), /id="wophotos"/);
  const p = { allowed: true, may_add: true, most: 6, photos: [{ path: 'o/WO-1/a.jpg', at: '2026-12-01T15:00:00Z', mine: true }, { path: 'o/WO-1/b.heic', at: '2026-12-01T15:00:00Z', mine: false }] };
  const html = photosHtml(p, { 'o/WO-1/a.jpg': 'https://x/a', 'o/WO-1/b.heic': 'https://x/b' });
  assert.match(html, /<img src="https:\/\/x\/a" alt="Photo added [^"]+ by you"/); assert.match(html, /Open the photo/); assert.match(html, /id="addphoto"/);
  assert.match(photosHtml(p, {}), /didn’t load/);
  assert.match(photosHtml(p, {}, 'ticket'), /Open the ticket again/);
  assert.doesNotMatch(photosHtml({ ...p, may_add: false }, {}), /addphoto/);
  assert.equal(photosHtml({ allowed: false }), '');
});

test('a job says which requests were joined to it, and only a manager is offered to join one (0828)', () => {
  const html = joinedHtml({ id: 'WO-1', joined: [{ id: 'WO-2', title: '<b>Leak</b>', by: 'Pat Lee' }], may_give_out: true });
  assert.match(html, /Joined to it: WO-2, &lt;b&gt;Leak&lt;\/b&gt; \(Pat Lee\)/); assert.match(html, /give-out-work\?ref=WO-1/);
  assert.match(joinedHtml({ id: 'WO-2', joined_into: 'WO-1' }), /joined with WO-1/);
  assert.equal(joinedHtml({ id: 'WO-3', joined: [] }), '');
});

test('a job shows its steps, who answered each, and what can still be put on it', () => {
  const steps = [{ n: 1, text: 'Turn it off <now>', state: 'Done', by: 'Demo HVAC Technician', at: '2026-12-29T15:00:00Z' }, { n: 2, text: 'Swap the filters', state: 'Does not apply', by: 'Demo HVAC Technician', at: '2026-12-29T15:05:00Z' }, { n: 3, text: 'Turn it on', state: null }];
  const html = stepsHtml({ checklist: { title: 'Change the filters', safety: ['Lock out the disconnect'], left: 1, may_answer: true, steps }, procedures: [] }); whole(html);
  assert.match(html, /1 of 3 left/); assert.match(html, /data-step="1" checked/); assert.match(html, /Turn it off &lt;now&gt;/); assert.match(html, /Safety first/); assert.doesNotMatch(html, /id="putsteps"/);
  const read = stepsHtml({ checklist: { title: 'x', safety: [], left: 1, may_answer: false, steps }, procedures: [] }); whole(read);
  assert.doesNotMatch(read, /data-step/); assert.match(read, /Not answered/);
  assert.equal(stepsHtml({ checklist: null, procedures: [] }), ''); assert.match(stepsHtml({ checklist: null, procedures: [{ id: 'p', title: 'Roof access' }] }), /id="putsteps"[\s\S]*Roof access/);
});

test('the calendar draws a week by technician and a month by day, with everything on it', () => {
  const job = (day, person, who, extra = {}) => ({ day, what: 'job', ref: 'WO-1', title: 'Paint <the> hall', place: 'Riverbend', person, who, status: 'Dispatched', open: true, ...extra });
  const g = { kind: 'week', from: '2027-01-03', to: '2027-01-09', today: '2027-01-05', who: 'all', before: 'week:2026-12-27:all', after: 'week:2027-01-10:all', now: 'week:2027-01-05:all', other: 'month:2027-01-05:all',
    people: [{ id: 'a', name: 'Demo HVAC Technician' }, { id: 'b', name: 'Demo Electrician' }],
    items: [job('2027-01-05', 'a', 'Demo HVAC Technician', { time: '9:00 AM' }), job('2027-01-06', null, null), job('2027-01-07', 'z', 'Someone who left'), { day: '2027-01-08', what: 'inspection', ref: 'aed', title: 'AED, 3 places', place: 'Riverbend', status: 'Inspection due' }] };
  const week = calendarHtml({ grid: g }); whole(week);
  assert.equal((week.match(/scope="row"/g) || []).length, 5, 'both technicians, the one who left, nobody, and upkeep'); assert.match(week, /9:00 AM/); assert.match(week, /Paint &lt;the&gt; hall/); assert.match(week, /Tuesday<span class="small muted"> Jan 5, today/); assert.match(week, /ref=week%3A2027-01-10%3Aall/);
  const month = calendarHtml({ grid: { ...g, kind: 'month', from: '2027-02-01', to: '2027-02-28', items: Array.from({ length: 6 }, () => job('2027-02-28', 'a', 'Demo HVAC Technician')) } }); whole(month);
  assert.equal((month.match(/<tr>/g) || []).length, 6, 'a heading and five weeks'); assert.match(month, /2 more/); assert.equal((month.match(/WO-1/g) || []).length, 6);
  assert.equal(calendarHtml({}), ''); assert.equal(span('2027-03-13', '2027-03-15').length, 3, 'the day the clocks change is one day');
});
