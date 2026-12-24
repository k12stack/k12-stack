// Transportation, roads and addresses (0761 to 0763): what Homes and distance, the Map's Roads and addresses card and Turn by turn say.
// Run: node --test app/tests/transportation-roads.test.mjs
import test from 'node:test';
import assert from 'node:assert/strict';
globalThis.document ??= { querySelector: () => null, querySelectorAll: () => [], documentElement: {}, addEventListener() {}, createElement: () => ({ style: {}, setAttribute() {}, append() {} }) };
globalThis.localStorage ??= { getItem: () => null, setItem() {}, removeItem() {} };
const W = await import('../transportation-roads.js');
const { geo } = await import('../maps.js');
const { TRANSPORTATION: TR } = await import('./transportation-fixtures.js');

test('a smaller district opens every rider, and a large one opens a campus at a time', () => {
  const few = { riders: 70, campuses: [{ id: 'a' }, { id: 'b' }] }, many = { ...few, riders: 30000 };
  assert.equal(W.campusFor(few, null), null); assert.equal(W.campusFor(few, 'b'), 'b'); assert.equal(W.campusFor(few, 'gone'), null);
  assert.equal(W.campusFor(many, null), 'a'); assert.equal(W.campusFor(many, 'b'), 'b'); assert.equal(W.campusFor(null, 'b'), null);
});

test('a campus says what it still needs, and offers only what can be done now', () => {
  const c = { id: 'x', name: 'Oak', has_point: true, riders: 100, homes: 90, measured: 80, look: 1, not_found: 4, no_address: 5, close: 2, problems: 1, differs: 0, to_record: 30, to_confirm: 12, yours: 12 };
  assert.deepEqual(W.campusNeeds(c), ['10 riders have no home point', '10 homes are not measured', '8 riders need a person to look', '30 riders are two miles or more and not recorded', '12 records wait to be confirmed']);
  const all = { can_place: true, can_measure: true, can_confirm: true, map: {}, book: {} }, b = W.campusButtons(c, all);
  assert.match(b, /Place homes/); assert.match(b, /Measure homes/); assert.match(b, /Record 30/); assert.match(b, /Who to look at/);
  assert.doesNotMatch(b, /Confirm/, 'no one is offered the ones they recorded themselves');
  assert.match(W.campusButtons({ ...c, yours: 2 }, all), /Confirm 10/);
  assert.doesNotMatch(W.campusButtons(c, { ...all, map: null, book: null }), /Place homes|Measure homes/, 'nothing is placed or measured with no map in use');
  assert.equal(W.campusButtons({ ...c, look: 0, not_found: 0, no_address: 0, close: 0, problems: 0 }, {}), '');
  assert.match(W.campusNeeds({ ...c, has_point: false })[0], /No campus point/);
});

test('the demo\'s Homes and distance names no rider, shows no point and never says a rider qualifies', () => {
  const h = W.homesHtml(TR.tr_homes);
  assert.match(h, /Lakeview Middle/); assert.match(h, /inside|own database/); assert.match(h, /Handbook, section 6\.1/);
  assert.doesNotMatch(h, /-9[67]\.\d{2}|qualif|compliant|eligible for/i);
  assert.match(W.homesHtml({ ...TR.tr_homes, road_maps: [], address_books: [] }), /No road map and no address book is in use yet/);
  for (const r of TR.tr_homes_to_look.riders) assert.doesNotMatch(r.why, /\d+ \w+ (St|Street|Rd|Road|Ln)\b|-9[67]\.\d/);
});

test('a road map or an address book is put in use only when it is ready, and its credit is shown as words', () => {
  const h = W.mapsHtml({ can_place: true, can_load: true, road_maps: [{ id: 'm1', source: 'OpenStreetMap', credit: '© OpenStreetMap <b>contributors</b>', state: 'Ready', roads: 90000, miles: 5400.4, made_on: '2026-12-01' }, { id: 'm2', source: 'Old', state: 'In use', roads: 1, miles: 1 }], address_books: [{ id: 'b1', source: 'County', state: 'Loading', addresses: 0, streets: 0 }] });
  assert.match(h, /data-roaduse="m1"/); assert.doesNotMatch(h, /data-roaduse="m2"|data-bookuse="b1"/); assert.match(h, /90,000 stretches of road, 5,400 miles\. © OpenStreetMap &lt;b&gt;/); assert.match(h, /Get a setup code/);
  assert.doesNotMatch(W.mapsHtml({ road_maps: [{ id: 'm1', source: 'X', state: 'Ready' }], address_books: [] }), /data-roaduse|data-roadrm|setup code for/);
});

test('a description reads turn by turn, with each part\'s miles and the miles so far, and names no rider', () => {
  const d = TR.tr_directions.description, h = W.legsHtml(d.legs), p = W.paperPage(d, TR.tr_directions);
  assert.match(h, /1\. Central bus barn to /); assert.match(h, /Go north on Sample/); assert.match(h, /Turn (left|right) on Sample/); assert.match(h, /under 0\.1/); assert.match(h, /No riders on board/);
  assert.ok(d.legs.at(-1).to === 'Central bus barn', 'it ends where the bus is parked');
  assert.match(p, /<title>Route 1, Riverbend north, description 1<\/title>/); assert.match(p, /Not checked by a person yet/); assert.match(p, /not rounded up/);
  for (const r of TR.tr_riders.riders) assert.ok(!r.name || !p.includes(r.name));
  assert.match(W.legsHtml([{ from: 'A', to: 'B', steps: [], note: 'No way was found on the road map for this part. A person writes it.' }]), /A person writes it/);
  assert.match(W.legsHtml([{ from: '<img>', to: 'B', steps: [{ say: '<b>', tenths: '1.0', so_far: '1.0' }] }]), /&lt;img&gt;.*&lt;b&gt;/s);
});

test('the way is drawn longitude first, and the map opens around all of it', () => {
  const w = W.wayData([{ from: 'A', to: 'B', run: 'R', line: [31000000, -97000000, 31010000, -97020000] }, { from: 'B', to: 'C', line: [] }]);
  assert.deepEqual(w.runs, [{ id: '0', name: 'A to B', route: 'R', line: [[-97, 31], [-97.02, 31.01]] }]);
  assert.deepEqual(geo({ ...w, road: true }).points, [[-97, 31], [-97.02, 31.01]]); assert.deepEqual(geo(w).points, []);
});

test('the list of routes says where each description stands', () => {
  const h = W.listHtml({ has_map: true, can_write: true, routes: [{ route: 'a', name: 'Route 1', state: 'None yet' }, { route: 'b', name: 'Route 2', state: 'Out of date', miles: '44.5', whole: false }, { route: 'c', name: 'Route 3', state: 'Checked', miles: '30.0', daily_miles: 30 }] });
  assert.match(h, /data-dwrite="a">Write it</); assert.match(h, /data-dwrite="b">Write it again</); assert.doesNotMatch(h, /data-dwrite="c"|data-dopen="a"/); assert.match(h, /A part is missing/);
  assert.doesNotMatch(W.listHtml({ has_map: false, can_write: true, routes: [{ route: 'a', name: 'Route 1', state: 'None yet' }] }), /data-dwrite/);
});
