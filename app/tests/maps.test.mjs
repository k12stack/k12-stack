// The map helpers (app/maps.js, Transportation phase 3). What is tested here is everything that is not the drawing:
// what goes on the map, where it opens, and what is fetched. The drawing itself is MapLibre's and runs in a browser.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { bounds, geo, style, streetLayers, fileOk, credit, VENDOR } from '../maps.js';

const root = new URL('../../', import.meta.url);
const read = p => readFileSync(new URL(p, root), 'utf8');
const C = { land: 'L', water: 'W', road: 'R', ink: 'I', line: 'N', brand: 'B', surface: 'S', muted: 'M' };
const data = {
  depots: [{ id: 'd1', name: 'North yard', lat: 29.6, lng: -95.6 }],
  stops: [{ id: 's1', name: 'Elm and 3rd', lat: 29.61, lng: -95.61, boarding: 2, runs: 1 }, { id: 's2', name: 'Oak Park gate', lat: 29.62, lng: -95.62, boarding: 0, runs: 1 },
    { id: 's3', name: 'Mill Lane', lat: null, lng: null, boarding: 0, runs: 0 }],
  runs: [{ id: 'r1', name: 'Riverbend morning', route: 'Route 14', line: [[-95.61, 29.61], [-95.62, 29.62]] }, { id: 'r2', name: 'One stop', route: 'Route 15', line: [[-95.61, 29.61]] }],
};

test('the map opens on everything that has a point', () => {
  assert.deepEqual(bounds([[-95.61, 29.61], [-95.62, 29.62], [-95.6, 29.6]]), [[-95.62, 29.6], [-95.6, 29.62]]);
  const one = bounds([[-95.61, 29.61]]);
  assert.ok(one[0][0] < -95.61 && one[1][0] > -95.61 && one[0][1] < 29.61 && one[1][1] > 29.61, 'a single point gets room around it');
  assert.equal(bounds([]), null, 'with no point there is nowhere to open on, and the screen says so');
});

test('stops, depots and runs become map features; a stop with no point is not guessed', () => {
  const g = geo(data);
  assert.deepEqual(g.stops.features.map(f => f.properties.id), ['s1', 's2']);
  assert.deepEqual(g.stops.features[0].geometry, { type: 'Point', coordinates: [-95.61, 29.61] });
  assert.equal(g.stops.features[0].properties.name, 'Elm and 3rd');
  assert.deepEqual(g.runs.features.map(f => f.properties.id), ['r1'], 'a run with fewer than two placed stops has no line');
  assert.equal(g.runs.features[0].geometry.type, 'LineString');
  assert.deepEqual(g.depots.features.map(f => f.properties.name), ['North yard']);
  assert.deepEqual(g.points, [[-95.6, 29.6], [-95.61, 29.61], [-95.62, 29.62]]);
});

test('no feature carries a rider', () => {
  const text = JSON.stringify(geo({ ...data, riders: [{ name: 'Ava', home_lat: 29.5 }] }));
  assert.doesNotMatch(text, /Ava|home|29\.5\b/);
});

test('with no background the style names no source and no address: nothing is fetched', () => {
  const s = style(C, null);
  assert.equal(s.version, 8); assert.deepEqual(s.sources, {});
  assert.deepEqual(s.layers, [{ id: 'bg', type: 'background', paint: { 'background-color': 'L' } }]);
  assert.doesNotMatch(JSON.stringify(s), /https?:|glyphs|sprite/);
});

test('with a district map file the style reads that one file and nothing else', () => {
  const s = style(C, { file: 'https://x.supabase.co/storage/v1/object/public/maps/d.pmtiles', layers: ['earth', 'water', 'roads', 'buildings', 'mystery'] }, ['https://x.supabase.co']);
  assert.deepEqual(style(C, { file: 'https://x.supabase.co/storage/v1/object/public/maps/d.pmtiles', layers: ['earth'] }, ['https://other.example']).sources, {}, 'a file from elsewhere is never a source');
  assert.deepEqual(Object.keys(s.sources), ['streets']);
  assert.equal(s.sources.streets.url, 'pmtiles://https://x.supabase.co/storage/v1/object/public/maps/d.pmtiles');
  assert.equal(s.sources.streets.type, 'vector');
  const urls = JSON.stringify(s).match(/https?:\/\/[^"]+/g);
  assert.deepEqual(urls, ['https://x.supabase.co/storage/v1/object/public/maps/d.pmtiles']);
  assert.ok(!('glyphs' in s) && !('sprite' in s), 'no fonts or icons are fetched from anywhere');
  assert.ok(s.layers.every(l => l.id === 'bg' || l.source === 'streets'));
  assert.ok(!s.layers.some(l => l['source-layer'] === 'mystery'), 'a layer the map does not know is left out, not guessed');
});

test('streets are drawn from the layers the file says it has, in either common naming', () => {
  const pm = streetLayers(['earth', 'water', 'roads', 'buildings', 'landuse'], C).map(l => l['source-layer'] + ':' + l.type);
  assert.deepEqual(pm, ['earth:fill', 'landuse:fill', 'water:fill', 'buildings:fill', 'roads:line', 'roads:symbol']);
  const omt = streetLayers(['water', 'transportation', 'transportation_name', 'building', 'park'], C).map(l => l['source-layer'] + ':' + l.type);
  assert.deepEqual(omt, ['park:fill', 'water:fill', 'building:fill', 'transportation:line', 'transportation_name:symbol']);
  assert.deepEqual(streetLayers([], C), []);
});

test('only an https .pmtiles address is ever handed to the map', () => {
  const own = ['https://x.supabase.co', 'https://x.example', 'http://x.example'];
  assert.ok(fileOk('https://x.supabase.co/storage/v1/object/public/maps/d.pmtiles', own));
  for (const bad of ['http://x.example/d.pmtiles', 'https://x.example/d.json', 'javascript:alert(1)', '', null, 'https://x.example/a b.pmtiles', 'pmtiles://https://x.example/d.pmtiles'])
    assert.ok(!fileOk(bad, own), String(bad));
});

test('a map file is read only from the district\'s own storage or this site, never another host', () => {
  const own = ['https://k12.example', 'https://abc.supabase.co'];
  assert.ok(fileOk('https://abc.supabase.co/storage/v1/object/public/maps/d.pmtiles', own));
  assert.ok(fileOk('https://k12.example/maps/d.pmtiles', own));
  for (const bad of ['https://other.supabase.co/storage/v1/object/public/maps/d.pmtiles', 'https://huggingface.co/x/d.pmtiles',
    'https://abc.supabase.co.evil.example/d.pmtiles', 'https://abc.supabase.co@evil.example/d.pmtiles',
    'https://abc.supabase.co/x?token=a&f=.pmtiles', 'https://abc.supabase.co/x?t=1#.pmtiles', 'https://abc.supabase.co/d.pmtiles#x.pmtiles'])
    assert.ok(!fileOk(bad, own), bad);
  assert.ok(!fileOk('https://abc.supabase.co/d.pmtiles', []), 'no known origin, no file');
  assert.ok(!fileOk('https://abc.supabase.co/d.pmtiles'), 'no origins given, no file');
});

test('the credit a map file asks for is shown as plain words', () => {
  assert.equal(credit({ attribution: '<a href="https://www.openstreetmap.org/copyright">© OpenStreetMap</a> contributors' }), '© OpenStreetMap contributors');
  assert.equal(credit({ attribution: '  ' }), '');
  assert.equal(credit({}), '');
  assert.equal(credit(null), '');
  assert.ok(credit({ attribution: 'x'.repeat(900) }).length <= 200);
  assert.ok(!/[<>]/.test(credit({ attribution: '<img src=x onerror=1>Map <b>data' })));
});

test('the map library in app/vendor is the published one, unchanged, and loads only from this site', () => {
  const table = read('app/vendor/README.md');
  for (const f of Object.values(VENDOR)) {
    assert.match(f, /^\/app\/vendor\//, f);
    const rel = f.replace(/^\/app\/vendor\//, '');
    const sum = createHash('sha256').update(readFileSync(new URL('app/vendor/' + rel, root))).digest('hex');
    assert.ok(table.includes('`' + rel + '`') && table.includes('`' + sum + '`'), `${rel} matches its row in app/vendor/README.md`);
  }
  // MapLibre finds its worker beside itself, so the two keep their published names in one folder.
  assert.ok(VENDOR.map.endsWith('/maplibre-gl.mjs'));
  assert.ok(read('app/vendor/maplibre-gl-6.22.0/maplibre-gl.mjs').includes('maplibre-gl-worker.mjs'));
});

test('the map loads with a map screen, never with the app', () => {
  for (const f of ['app/app.js', 'app/ui.js', 'app/stacks.js', 'app/index.html', 'stacks/manifest.js'])
    assert.doesNotMatch(read(f), /maplibre|pmtiles|maps\.js/, f);
  const m = read('app/maps.js');
  assert.doesNotMatch(m, /^import /m, 'app/maps.js imports nothing up front');
  assert.match(m, /await import\(VENDOR\.map\)/);
});
