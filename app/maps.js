// Maps (Transportation phase 3, 0239). One helper for every map screen.
// What it holds to: the map library loads only when a map screen opens, from this site (app/vendor), never with the
// app; a map fetches nothing but the district's own map file, and only when the district set one; a map draws places
// and lines it is handed, and nothing here ever hands it a student; and a screen with a map still works without it.
// The first half is plain functions (tested in app/tests/maps.test.mjs). The second half is the drawing, which is
// MapLibre's and runs only in a browser.

export const VENDOR = {
  map: '/app/vendor/maplibre-gl-6.22.0/maplibre-gl.mjs',
  worker: '/app/vendor/maplibre-gl-6.22.0/maplibre-gl-worker.mjs',   // MapLibre starts this itself, from beside the file above
  css: '/app/vendor/maplibre-gl-6.22.0/maplibre-gl.css',
  pmtiles: '/app/vendor/pmtiles-4.5.0.js',
};

// ---------- what goes on the map ----------
const placed = x => x && x.lat != null && x.lng != null;
const at = x => [Number(x.lng), Number(x.lat)];
const collection = features => ({ type: 'FeatureCollection', features });

// [[west, south], [east, north]] around every point, or null when nothing has a point.
export function bounds(points) {
  if (!points || !points.length) return null;
  let w = Infinity, s = Infinity, e = -Infinity, n = -Infinity;
  for (const [x, y] of points) { w = Math.min(w, x); e = Math.max(e, x); s = Math.min(s, y); n = Math.max(n, y); }
  if (w === e && s === n) { const room = 0.01; return [[w - room, s - room], [e + room, n + room]]; }
  return [[w, s], [e, n]];
}

// A hazardous area is typed as its corners, one to a line, latitude then longitude (0240). Returns { ok, shape } with the
// shape as the server keeps it, or { ok: false, problem } naming the line a person has to fix.
export function corners(text) {
  const lines = String(text || '').split('\n').map(l => l.trim()).filter(Boolean), shape = [];
  for (const [i, l] of lines.entries()) {
    const parts = l.split(/[\s,;]+/).filter(Boolean), [la, lo] = parts.map(Number);
    if (parts.length !== 2 || !Number.isFinite(la) || !Number.isFinite(lo) || Math.abs(la) > 90 || Math.abs(lo) > 180)
      return { ok: false, problem: `Line ${i + 1} is not a point. Write a latitude and a longitude, like 29.6012, -95.6205.` };
    shape.push([la, lo]);
  }
  if (shape.length < 3) return { ok: false, problem: 'An area needs at least three corners, one to a line.' };
  return { ok: true, shape };
}
export const cornersText = shape => (Array.isArray(shape) ? shape : []).map(p => `${Number(p[0])}, ${Number(p[1])}`).join('\n');

// Depots, stops and runs as map features, and, when the screen hands them over, hazardous areas, buses (0243) and the campus points
// distance is measured to. Only these are read: whatever else the data holds stays off the map.
export function geo(data) {
  const depots = (data?.depots || []).filter(placed), stops = (data?.stops || []).filter(placed);
  const runs = (data?.runs || []).filter(r => (r.line || []).length >= 2);
  const areas = (data?.areas || []).filter(a => a.active !== false && Array.isArray(a.shape) && a.shape.length >= 3)
    .map(a => ({ ...a, ring: a.shape.map(p => [Number(p[1]), Number(p[0])]) }));   // kept latitude first, drawn longitude first
  const campuses = (data?.campuses || []).filter(placed);
  // attendance areas (0480): the campus's name and a colour by campus, never a count and never a student
  const zones = (data?.zones || []).filter(z => Array.isArray(z.shape) && z.shape.length >= 3).map(z => ({ ...z, ring: z.shape.map(p => [Number(p[1]), Number(p[0])]) }));
  const lines = data?.road ? runs.flatMap(r => r.line) : [];   // a way along roads can run past every place on it
  const buses = (data?.buses || []).filter(placed);   // the Live buses tab (0243): where each bus last reported, and its number
  return {
    areas: collection(areas.map(a => ({ type: 'Feature', geometry: { type: 'Polygon', coordinates: [[...a.ring, a.ring[0]]] },
      properties: { id: a.id, name: a.name, counts: a.counts === true } }))),
    zones: collection(zones.map(z => ({ type: 'Feature', geometry: { type: 'Polygon', coordinates: [[...z.ring, z.ring[0]]] }, properties: { id: z.id, name: z.name, color: Number(z.color || 0) % 5 } }))),
    campuses: collection(campuses.map(c => ({ type: 'Feature', geometry: { type: 'Point', coordinates: at(c) }, properties: { id: c.id, name: c.name } }))),
    depots: collection(depots.map(d => ({ type: 'Feature', geometry: { type: 'Point', coordinates: at(d) }, properties: { id: d.id, name: d.name } }))),
    stops: collection(stops.map(s => ({ type: 'Feature', geometry: { type: 'Point', coordinates: at(s) },
      properties: { id: s.id, name: s.name, boarding: Number(s.boarding || 0), runs: Number(s.runs || 0) } }))),
    runs: collection(runs.map(r => ({ type: 'Feature', geometry: { type: 'LineString', coordinates: r.line.map(p => [Number(p[0]), Number(p[1])]) },
      properties: { id: r.id, name: r.name, route: r.route } }))),
    buses: collection(buses.map(b => ({ type: 'Feature', geometry: { type: 'Point', coordinates: at(b) },
      properties: { id: b.vehicle, name: String(b.bus ?? ''), late: b.late === true } }))),
    points: [...depots.map(at), ...stops.map(at), ...campuses.map(at), ...areas.flatMap(a => a.ring), ...zones.flatMap(z => z.ring), ...buses.map(at), ...lines],
  };
}

// A district map file is read only from this site or from the district's own project (its storage), over https, at a
// plain address: no query and no fragment, so nothing signed and nothing another host could stand behind.
export function fileOk(u, origins) {
  if (typeof u !== 'string' || !/^https:\/\/[^\s"'<>?#]+\.pmtiles$/.test(u)) return false;
  let o; try { o = new URL(u).origin; } catch { return false; }
  return (origins || []).includes(o);
}
// The two places a map file may live: this site, and the project the app is connected to.
export function own() {
  const out = [];
  for (const u of [globalThis.location?.origin, globalThis.K12_CONFIG?.supabaseUrl]) {
    try { const o = new URL(u).origin; if (o.startsWith('https://') && !out.includes(o)) out.push(o); } catch { /* not set */ }
  }
  return out;
}
// What a map file asks to be credited with, as plain words: a file's own text is never put on the page as markup.
export const credit = meta => String(meta?.attribution || '').replace(/<[^>]*>/g, '').replace(/[<>]/g, '').replace(/\s+/g, ' ').trim().slice(0, 200);

// The street layers this screen knows how to draw, bottom to top, in the two common namings of a street map file
// (Protomaps and OpenMapTiles). A layer the file has and this list does not is left out.
const KNOWN = [
  ['earth', 'fill', C => ({ 'fill-color': C.land })],
  ['landuse', 'fill', C => ({ 'fill-color': C.line, 'fill-opacity': 0.35 })],
  ['park', 'fill', C => ({ 'fill-color': C.line, 'fill-opacity': 0.35 })],
  ['water', 'fill', C => ({ 'fill-color': C.water })],
  ['buildings', 'fill', C => ({ 'fill-color': C.line, 'fill-opacity': 0.6 })],
  ['building', 'fill', C => ({ 'fill-color': C.line, 'fill-opacity': 0.6 })],
  ['roads', 'line', C => ({ 'line-color': C.road, 'line-width': ['interpolate', ['linear'], ['zoom'], 8, 0.4, 13, 1.2, 17, 5] })],
  ['transportation', 'line', C => ({ 'line-color': C.road, 'line-width': ['interpolate', ['linear'], ['zoom'], 8, 0.4, 13, 1.2, 17, 5] })],
  ['roads', 'symbol', C => ({ 'text-color': C.muted, 'text-halo-color': C.surface, 'text-halo-width': 1.5 })],
  ['transportation_name', 'symbol', C => ({ 'text-color': C.muted, 'text-halo-color': C.surface, 'text-halo-width': 1.5 })],
];
const FONT = ['sans-serif'];   // drawn on the device from its own fonts: no font file is fetched
export function streetLayers(ids, C) {
  const have = new Set(ids || []);
  return KNOWN.filter(([name]) => have.has(name)).map(([name, type, paint]) => ({
    id: `st-${name}-${type}`, type, source: 'streets', 'source-layer': name, paint: paint(C),
    ...(type === 'line' ? { layout: { 'line-cap': 'round', 'line-join': 'round' } } : {}),
    ...(type === 'symbol' ? { minzoom: 13, layout: { 'symbol-placement': 'line', 'text-field': ['get', 'name'], 'text-size': 11, 'text-font': FONT } } : {}),
  }));
}

// The map's style. With no district map file it is a plain background and names no address at all.
export function style(C, tiles, origins = own()) {
  const bg = { id: 'bg', type: 'background', paint: { 'background-color': C.land } };
  if (!tiles || !fileOk(tiles.file, origins)) return { version: 8, sources: {}, layers: [bg] };
  return { version: 8, sources: { streets: { type: 'vector', url: 'pmtiles://' + tiles.file } }, layers: [bg, ...streetLayers(tiles.layers, C)] };
}

// ---------- the drawing (browser only) ----------
// Colours come from the theme's tokens, so the map follows light and dark like every other screen.
function colours() {
  const css = getComputedStyle(document.documentElement), v = n => css.getPropertyValue(n).trim();
  return { land: v('--surface-subtle'), water: v('--brand-subtle'), road: v('--line-strong'), ink: v('--ink'), line: v('--line'),
    brand: v('--brand'), surface: v('--surface'), muted: v('--ink-muted'), warn: v('--warning'), bad: v('--danger'), zones: [1, 2, 3, 4, 5].map(i => v('--viz-' + i)) };
}

let libP = null, pmP = null, protocol = null;
function library() {
  return libP ||= (async () => {
    if (!document.querySelector('link[data-maps]')) {
      const l = document.createElement('link'); l.rel = 'stylesheet'; l.href = VENDOR.css; l.dataset.maps = '1';
      await new Promise(done => { l.onload = l.onerror = done; setTimeout(done, 2000); document.head.appendChild(l); });
    }
    return await import(VENDOR.map);
  })().catch(e => { libP = null; throw e; });
}
// The reader for a district map file. It is published as a plain script, so it loads as one, from this site.
function reader() {
  return pmP ||= new Promise((ok, no) => {
    if (globalThis.pmtiles) return ok(globalThis.pmtiles);
    const s = document.createElement('script'); s.src = VENDOR.pmtiles;
    s.onload = () => globalThis.pmtiles ? ok(globalThis.pmtiles) : no(new Error('The map file reader did not load.'));
    s.onerror = () => no(new Error('The map file reader did not load.'));
    document.head.appendChild(s);
  }).catch(e => { pmP = null; throw e; });
}
// Opens the district's map file far enough to learn which layers it has and where it is. Null when it cannot be read.
async function streets(ml, file) {
  if (!fileOk(file, own())) return null;
  const pm = await reader();
  if (!protocol) { protocol = new pm.Protocol(); ml.addProtocol('pmtiles', protocol.tile); }
  const p = new pm.PMTiles(file); protocol.add(p);
  const [h, meta] = await Promise.all([p.getHeader(), p.getMetadata()]);
  const layers = (meta?.vector_layers || []).map(l => l.id);
  const box = [h.minLon, h.minLat, h.maxLon, h.maxLat].every(Number.isFinite) && h.maxLon > h.minLon ? [[h.minLon, h.minLat], [h.maxLon, h.maxLat]] : null;
  return { file, layers, box, credit: credit(meta) };
}

const ELSEWHERE = 'The map file is not on this site or in the district\'s own storage, so it was not read. The map shows a plain background.';
const PLAIN = 'The district map file could not be read, so the map shows a plain background.';
let live = null;        // the one map on the page
const views = {};       // where each map was last left, so saving a change does not jump it back

// Draws a map into el. data is what tr_map returns (depots, stops, runs, tiles); the Map screen adds areas and campuses
// from tr_hazards, and they are drawn where they are there.
// opt: key (the view is remembered under it; with none it is not), selected (a stop id), onPick(stopId),
// road (the lines follow roads, so they are drawn whole and not dashed),
// onDrag({lat, lng}), onNote(text), onCredit(text: what the map file asks to be credited with), and mark ({lat, lng}): one more place to show, which the map opens on. A mark is
// the only way anything but a depot, a stop or a run reaches a map, and the screen that passes one answers for it.
// Returns { ok: true, select, move, cancel, show, remove } or { ok: false, note } when no map can be drawn.
export async function draw(el, data, opt = {}) {
  if (live) { live.remove(); live = null; }
  const note = t => { if (t && opt.onNote) opt.onNote(t); };
  let ml;
  try { ml = await library(); } catch { return { ok: false, note: 'The map did not load. Everything below still works without it.' }; }
  if (!el.isConnected) return { ok: false, note: '' };
  const C = colours(), g = geo(data);
  let tiles = null;
  if (data?.tiles?.file && !fileOk(data.tiles.file, own())) note(ELSEWHERE);
  else if (data?.tiles?.file) { try { tiles = await streets(ml, data.tiles.file); if (!tiles) note(PLAIN); } catch { note(PLAIN); } }
  if (tiles && !tiles.layers.some(n => KNOWN.some(k => k[0] === n))) { note('The district map file holds no street layers this screen knows, so the map shows a plain background.'); tiles = null; }
  const mark = placed(opt.mark) ? at(opt.mark) : null, view = opt.key ? views[opt.key] : null, box = bounds(g.points) || tiles?.box || null;
  if (!mark && !view && !box) return { ok: false, note: 'Nothing has a point yet. Give a stop or a depot a point by typing it, and the map opens there.' };
  if (!el.isConnected) return { ok: false, note: '' };
  let map;
  try {
    map = new ml.Map({ container: el, style: style(C, tiles), attributionControl: false, dragRotate: false, pitchWithRotate: false, maxPitch: 0,
      ...(mark ? { center: mark, zoom: 15 } : view ? { center: view.center, zoom: view.zoom } : { bounds: box, fitBoundsOptions: { padding: 48, maxZoom: 15 } }) });
    if (mark) new ml.Marker({ color: C.ink }).setLngLat(mark).addTo(map);
    map.addControl(new ml.NavigationControl({ showCompass: false }), 'top-right');
    if (map.touchZoomRotate?.disableRotation) map.touchZoomRotate.disableRotation();
    if (map.keyboard?.disableRotation) map.keyboard.disableRotation();   // north stays up: these maps are read like a street list, not flown over
  } catch {
    try { map?.remove(); } catch { /* it never opened */ }
    return { ok: false, note: 'This device could not draw the map. Everything below still works without it.' };
  }
  if (tiles?.credit && opt.onCredit) opt.onCredit(tiles.credit);   // the file's own credit line, as plain words
  map.on('error', () => note(tiles ? 'Part of the district map file could not be read. Stops and runs are still drawn.' : 'Part of the map could not be drawn.'));
  if (opt.key) map.on('moveend', () => { const c = map.getCenter(); views[opt.key] = { center: [c.lng, c.lat], zoom: map.getZoom() }; });

  let chosen = opt.selected || null, pin = null;
  const on = () => ['==', ['get', 'id'], chosen || ''];
  const zoneColour = ['match', ['get', 'color'], 0, C.zones[0], 1, C.zones[1], 2, C.zones[2], 3, C.zones[3], C.zones[4]];
  let outline = null;       // the corners being drawn, when someone is drawing an area
  const traced = () => { const c = outline?.points || []; return collection([...(c.length > 1 ? [{ type: 'Feature', geometry: c.length > 2 ? { type: 'Polygon', coordinates: [[...c, c[0]]] } : { type: 'LineString', coordinates: c }, properties: {} }] : []),
    ...c.map(p => ({ type: 'Feature', geometry: { type: 'Point', coordinates: p }, properties: {} }))]); };
  map.on('click', e => { if (!outline) return; outline.points.push([Number(e.lngLat.lng.toFixed(6)), Number(e.lngLat.lat.toFixed(6))]); map.getSource('trace')?.setData(traced()); outline.told(outline.points.length); });
  map.on('load', () => {
    // Attendance areas (0480), under everything: a light wash in the campus's colour, its edge, and its name.
    map.addSource('zones', { type: 'geojson', data: g.zones });
    map.addLayer({ id: 'zones', type: 'fill', source: 'zones', paint: { 'fill-color': zoneColour, 'fill-opacity': 0.2 } });
    map.addLayer({ id: 'zone-lines', type: 'line', source: 'zones', layout: { 'line-join': 'round' }, paint: { 'line-color': zoneColour, 'line-width': 2 } });
    // Hazardous areas go under everything else: an outline and a light wash. One that does not count today is dashed.
    map.addSource('areas', { type: 'geojson', data: g.areas });
    map.addSource('campuses', { type: 'geojson', data: g.campuses });
    map.addLayer({ id: 'areas', type: 'fill', source: 'areas', paint: { 'fill-color': C.warn, 'fill-opacity': ['case', ['==', ['get', 'counts'], true], 0.18, 0.06] } });
    map.addLayer({ id: 'area-lines', type: 'line', source: 'areas', filter: ['==', ['get', 'counts'], true], paint: { 'line-color': C.warn, 'line-width': 2 } });
    map.addLayer({ id: 'area-lines-off', type: 'line', source: 'areas', filter: ['!=', ['get', 'counts'], true], paint: { 'line-color': C.warn, 'line-width': 1.5, 'line-dasharray': [3, 2] } });
    map.addSource('runs', { type: 'geojson', data: g.runs });
    map.addSource('depots', { type: 'geojson', data: g.depots });
    map.addSource('stops', { type: 'geojson', data: g.stops });
    map.addLayer({ id: 'runs', type: 'line', source: 'runs', layout: { 'line-cap': 'round', 'line-join': 'round' },
      paint: opt.road ? { 'line-color': C.brand, 'line-width': 3 } : { 'line-color': C.muted, 'line-width': 2, 'line-dasharray': [2, 2] } });
    map.addLayer({ id: 'depots', type: 'circle', source: 'depots', paint: { 'circle-radius': 7, 'circle-color': C.ink, 'circle-stroke-color': C.surface, 'circle-stroke-width': 2 } });
    map.addLayer({ id: 'stop-on', type: 'circle', source: 'stops', filter: on(), paint: { 'circle-radius': 12, 'circle-color': C.brand, 'circle-opacity': 0.25 } });
    map.addLayer({ id: 'stops', type: 'circle', source: 'stops', paint: { 'circle-radius': 6, 'circle-color': C.brand, 'circle-stroke-color': C.surface, 'circle-stroke-width': 2 } });
    const label = { 'text-field': ['get', 'name'], 'text-size': 12, 'text-font': FONT, 'text-anchor': 'top', 'text-offset': [0, 0.9], 'text-optional': true };
    const ink = { 'text-color': C.ink, 'text-halo-color': C.surface, 'text-halo-width': 1.5 };
    map.addLayer({ id: 'campuses', type: 'circle', source: 'campuses', paint: { 'circle-radius': 7, 'circle-color': C.surface, 'circle-stroke-color': C.ink, 'circle-stroke-width': 3 } });
    map.addLayer({ id: 'area-names', type: 'symbol', source: 'areas', layout: { ...label, 'text-anchor': 'center', 'text-offset': [0, 0] }, paint: { ...ink, 'text-color': C.warn } });
    map.addLayer({ id: 'campus-names', type: 'symbol', source: 'campuses', layout: label, paint: ink });
    map.addLayer({ id: 'depot-names', type: 'symbol', source: 'depots', layout: label, paint: ink });
    map.addLayer({ id: 'stop-names', type: 'symbol', source: 'stops', minzoom: 11, layout: label, paint: ink });
    map.addLayer({ id: 'zone-names', type: 'symbol', source: 'zones', layout: { ...label, 'text-anchor': 'center', 'text-offset': [0, 0], 'text-size': 13 }, paint: ink });
    map.addSource('trace', { type: 'geojson', data: traced() });
    map.addLayer({ id: 'trace-fill', type: 'fill', source: 'trace', filter: ['==', ['geometry-type'], 'Polygon'], paint: { 'fill-color': C.brand, 'fill-opacity': 0.15 } });
    map.addLayer({ id: 'trace-line', type: 'line', source: 'trace', filter: ['!=', ['geometry-type'], 'Point'], paint: { 'line-color': C.brand, 'line-width': 2.5 } });
    map.addLayer({ id: 'trace-points', type: 'circle', source: 'trace', filter: ['==', ['geometry-type'], 'Point'], paint: { 'circle-radius': 5, 'circle-color': C.surface, 'circle-stroke-color': C.brand, 'circle-stroke-width': 2.5 } });
    // Buses (0243) go on top: a dot with its number, in the danger colour when its run is late.
    map.addSource('buses', { type: 'geojson', data: g.buses });
    map.addLayer({ id: 'buses', type: 'circle', source: 'buses', paint: { 'circle-radius': 9, 'circle-color': ['case', ['==', ['get', 'late'], true], C.bad, C.ink],
      'circle-stroke-color': C.surface, 'circle-stroke-width': 2 } });
    map.addLayer({ id: 'bus-names', type: 'symbol', source: 'buses', layout: { ...label, 'text-offset': [0, 1.1] }, paint: { ...ink, 'text-color': C.ink } });
    map.on('click', 'stops', e => { const f = e.features && e.features[0]; if (f && opt.onPick && !pin) opt.onPick(f.properties.id); });
    map.on('mouseenter', 'stops', () => { map.getCanvas().style.cursor = 'pointer'; });
    map.on('mouseleave', 'stops', () => { map.getCanvas().style.cursor = ''; });
  });

  // The map goes when its place on the page goes (another screen, or a dialog's next contents), so the drawing surface is let go.
  const watch = new MutationObserver(() => { if (!el.isConnected) api.remove(); });
  watch.observe(document.body, { childList: true, subtree: true });

  const stop = id => (data?.stops || []).find(s => s.id === id);
  const api = {
    ok: true,
    // Marks one stop as the chosen one and, when it has a point, brings it into view.
    select(id) { chosen = id || null; if (map.getLayer('stop-on')) map.setFilter('stop-on', on());
      const s = stop(id); if (placed(s)) map.easeTo({ center: at(s), zoom: Math.max(map.getZoom(), 14) }); },
    // Puts one pin on the map to drag. A stop with no point starts in the middle of what is showing. Nothing is saved here.
    move(id) { api.cancel(); const s = stop(id), c = map.getCenter(), start = placed(s) ? at(s) : [c.lng, c.lat];
      pin = new ml.Marker({ draggable: true, color: C.brand }).setLngLat(start).addTo(map);
      const tell = () => { const p = pin.getLngLat(); if (opt.onDrag) opt.onDrag({ lat: Number(p.lat.toFixed(6)), lng: Number(p.lng.toFixed(6)) }); };
      pin.on('dragend', tell); tell(); },
    cancel() { if (pin) { pin.remove(); pin = null; } },
    // Drawing an area: each press adds a corner. told(count) hears each one; corners() is latitude first, the way it is kept.
    trace(told) { outline = { points: [], told }; map.getCanvas().style.cursor = 'crosshair'; },
    back() { if (outline?.points.length) { outline.points.pop(); map.getSource('trace')?.setData(traced()); outline.told(outline.points.length); } },
    corners() { return (outline?.points || []).map(([x, y]) => [y, x]); },
    untrace() { outline = null; map.getCanvas().style.cursor = ''; map.getSource('trace')?.setData(traced()); },
    remove() { watch.disconnect(); api.cancel(); try { map.remove(); } catch { /* already gone */ } if (live === api) live = null; },
  };
  live = api;
  return api;
}
