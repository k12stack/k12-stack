// Transportation Stack, roads, addresses and turn by turn (0761 to 0763). Loaded when Riders, Homes and distance, the Map's
// Roads and addresses card, or Turn by turn is opened.
// What the screens hold to: roads and addresses are in the district's own database, so no home and no address is sent
// anywhere to be placed or measured; a list says which riders a person needs to look at and never where a home is; a
// distance never says a rider qualifies; and a turn-by-turn description is a proposal until a person says it was checked.
// The first half is plain functions (tested in app/tests/transportation-roads.test.mjs). The second half draws.
import { esc, day, num, rpc, act, card, kpis, table, pill, bind, openDialog, closeDialog, formDialog, toast, notYours } from './ui.js';
import { citeText } from './transportation-reports.js';

const count = (n, one, many) => `${num(n)} ${+n === 1 ? one : many}`;
const soft = async p => { try { return await p; } catch { return null; } };
const small = t => `<div class="small muted">${t}</div>`;
export const BIG = 3000;   // more riders than this, and Riders opens one campus at a time

// ---------------------------------------------------------------- what the screens say
/** Which campus Riders opens on: all of them in a smaller district, the first one in a large one, or the one picked. */
export const campusFor = (o, picked) => { const list = o?.campuses || [];
  if (picked && list.some(c => c.id === picked)) return picked;
  return Number(o?.riders || 0) > BIG && list.length ? list[0].id : null; };

/** A road map or an address book, in one line. */
export const fileLine = (x, kind) => `${esc(x.source)}${x.made_on ? `, as of ${esc(day(x.made_on))}` : ''}${x.sample ? ' ' + pill('Sample data', 'warn') : ''}${
  small([kind === 'road' ? `${count(x.roads, 'stretch', 'stretches')} of road, ${num(Math.round(x.miles || 0))} miles` : `${count(x.addresses, 'address', 'addresses')} on ${count(x.streets, 'street', 'streets')}`, x.credit].filter(Boolean).map(esc).join('. '))}`;
export const fileState = x => x.state === 'In use' ? pill('In use', 'ok') + (x.used_by ? small(`Put in use by ${esc(x.used_by)}, ${esc(day(x.used_at))}`) : '')
  : x.state === 'Ready' ? pill('Ready to use', 'warn') : x.state === 'Loading' ? pill('Still loading') : pill('Not in use');
const fileButtons = (x, can, kind) => !can ? '' : [['Ready', 'Replaced'].includes(x.state) && `<button data-${kind}use="${esc(x.id)}">Put in use</button>`, `<button data-${kind}rm="${esc(x.id)}">Remove</button>`].filter(Boolean).join(' ');

/** What a campus still needs, in words, most pressing first. */
export const campusNeeds = c => [
  !c.has_point && 'No campus point to measure from. Set its landmark on the Map.',
  +c.riders > +c.homes && `${count(c.riders - c.homes, 'rider has', 'riders have')} no home point`,
  +c.homes > +c.measured && c.has_point && `${count(c.homes - c.measured, 'home is', 'homes are')} not measured`,
  +c.look + +c.not_found + +c.close + +c.problems + +c.differs > 0 && `${count(+c.look + +c.not_found + +c.close + +c.problems + +c.differs, 'rider needs', 'riders need')} a person to look`,
  +c.to_record > 0 && `${count(c.to_record, 'rider is', 'riders are')} two miles or more and not recorded`,
  +c.to_confirm > 0 && `${count(c.to_confirm, 'record waits', 'records wait')} to be confirmed`].filter(Boolean);
export const campusButtons = (c, o) => [
  o.can_place && o.book && +c.riders > +c.homes && `<button data-place="${esc(c.id)}">Place homes</button>`,
  o.can_measure && o.map && c.has_point && +c.homes > +c.measured && `<button data-measure="${esc(c.id)}">Measure homes</button>`,
  o.can_measure && +c.to_record > 0 && `<button data-record="${esc(c.id)}">Record ${num(c.to_record)}</button>`,
  o.can_confirm && +c.to_confirm > +c.yours && `<button data-confirm="${esc(c.id)}">Confirm ${num(c.to_confirm - c.yours)}</button>`,
  +c.look + +c.not_found + +c.no_address + +c.close + +c.problems + +c.differs > 0 && `<button data-look="${esc(c.id)}">Who to look at</button>`].filter(Boolean).join(' ');
export const inUse = list => (list || []).find(x => x.state === 'In use') || null;
const sum = (o, k) => (o.campuses || []).reduce((n, c) => n + +(c[k] || 0), 0);

export const homesHtml = o => { const map = inUse(o.road_maps), book = inUse(o.address_books), O = { ...o, map, book };
  return (map && book ? '' : `<p class="notice">${!map && !book ? 'No road map and no address book is in use yet.' : !map ? 'No road map is in use yet, so nothing can be measured.' : 'No address book is in use yet, so homes are placed one at a time or from a file.'} Both are loaded on the <a href="#/transportation/map">Map</a> screen.</p>`) +
    kpis([{ label: 'Riders with a home point', value: num(sum(o, 'homes')), sub: `of ${num(o.riders)}` }, { label: 'Homes measured by road', value: num(sum(o, 'measured')) },
      { label: 'Two miles or more', value: num(sum(o, 'two_plus')), sub: 'on the road map' }, { label: 'Close to two miles', value: num(sum(o, 'close')), sub: `within ${num(o.close_miles)} of a mile. A person measures these`, tone: sum(o, 'close') ? 'warn' : '' }]) +
    card('Homes and distance by campus', `<p class="muted">${esc(o.note || '')}</p>` + table(o.campuses || [], [
      { h: 'Campus', html: c => `<b>${esc(c.name)}</b>${c.landmark ? small('Measured from: ' + esc(c.landmark)) : ''}` }, { h: 'Riders', v: c => num(c.riders), num: true }, { h: 'Home points', v: c => num(c.homes), num: true },
      { h: 'Measured', v: c => num(c.measured), num: true }, { h: 'Two miles or more', v: c => num(c.two_plus), num: true }, { h: 'Still to do', html: c => campusNeeds(c).map(x => `<div class="small">${esc(x)}</div>`).join('') || pill('Nothing waits', 'ok') },
      { h: '', html: c => campusButtons(c, O) }], { empty: 'No campus has riders yet.' }) +
      (o.rule ? `<p class="muted small"><b>${esc(citeText(o.rule))}.</b> ${esc(o.rule.asks || '')}${o.rule.confirm ? ' <i>Confirm first: ' + esc(o.rule.confirm) + '</i>' : ''}</p>` : '')); };

export const mapsHtml = o => card('Roads and addresses', `<p class="muted">The district's own copy of its roads and address points. Homes are placed and measured here, inside the district's database: no home and no address is sent to a map company.</p>
  <h3>Road map</h3>${table(o.road_maps || [], [{ h: 'Roads', html: x => fileLine(x, 'road') }, { h: 'Now', html: fileState }, { h: '', html: x => fileButtons(x, o.can_place, 'road') }], { empty: 'No road map yet.', search: false })}
  <h3>Address book</h3>${table(o.address_books || [], [{ h: 'Addresses', html: x => fileLine(x, 'book') }, { h: 'Now', html: fileState }, { h: '', html: x => fileButtons(x, o.can_place, 'book') }], { empty: 'No address book yet.', search: false })}
  <p class="muted small">Someone in technology loads these from a computer in the district with the map loader (routing-worker/README.md in the repository): roads from OpenStreetMap, and address points from the county, the 9-1-1 district or the State. Nothing changes until a person puts one in use here.</p>`,
  o.can_load ? '<button id="roadloader">Get a setup code for the map loader</button>' : '');

/** A turn-by-turn description, as the screen and the paper show it. */
export const legsHtml = (legs, h = 'h3') => (legs || []).map((l, i) => `<${h}>${i + 1}. ${esc(l.from)} to ${esc(l.to)}${l.at ? `, ${esc(l.at)}` : ''}</${h}>${l.run ? small(`${esc(l.run)}, ${esc((l.direction || '').toLowerCase())}`) : small('No riders on board')}${
  l.note ? `<p class="notice">${esc(l.note)}</p>` : ''}${(l.steps || []).length ? `<div class="tablewrap"><table><thead><tr><th>Turn</th><th class="num">Miles</th><th class="num">Miles so far</th></tr></thead><tbody>${
  l.steps.map(s => `<tr><td>${esc(s.say)}</td><td class="num">${esc(s.tenths)}</td><td class="num">${esc(s.so_far)}</td></tr>`).join('')}</tbody></table></div>` : ''}`).join('');
export const descriptionHead = d => `<p><b>${esc(d.miles)} miles</b> in a day, about ${count(d.minutes, 'minute', 'minutes')} of driving without the time at stops. Written ${esc(day(d.built_at))}${d.built_by ? ` by ${esc(d.built_by)}` : ''}.${d.replaced_on ? ` Replaced ${esc(day(d.replaced_on))}.` : ''}</p>
  <p class="muted small">Roads: ${esc(d.source || '')}${d.credit ? `. ${esc(d.credit)}` : ''}</p>`;
export const checkedLine = d => d.checked_at ? `${pill('Checked', 'ok')} ${esc(d.checked_how)}. ${esc(d.checked_by || '')}, ${esc(day(d.checked_at))}.` : pill('Not checked by a person yet', 'warn');
const listState = s => pill(s, s === 'Checked' ? 'ok' : s === 'None yet' ? '' : 'warn');
export const listHtml = o => (o.has_map ? '' : '<p class="notice">No road map is in use yet. One is loaded on the <a href="#/transportation/map">Map</a> screen.</p>') +
  card('Turn by turn', `<p class="muted">The way each bus drives its day, from where it is parked and back, turn by turn with the miles. The State's handbook asks a district to keep one for each route. A changed way is written as a new description, and the earlier one is kept.</p>` +
    table(o.routes || [], [{ h: 'Route', html: r => `<b>${esc(r.name)}</b>` }, { h: 'Miles a day', v: r => r.miles == null ? '' : r.miles, num: true }, { h: 'On the State worksheet', v: r => r.daily_miles == null ? '' : num(r.daily_miles), num: true },
      { h: 'Where it stands', html: r => listState(r.state) + (r.whole === false ? ' ' + pill('A part is missing', 'bad') : '') },
      { h: '', html: r => `${r.state === 'None yet' ? '' : `<button data-dopen="${esc(r.route)}">Open</button> `}${o.can_write && o.has_map && ['None yet', 'Out of date'].includes(r.state) ? `<button data-dwrite="${esc(r.route)}">${r.state === 'None yet' ? 'Write it' : 'Write it again'}</button>` : ''}` }],
      { empty: 'No route is in use yet.' }));
/** The page that prints. Its own styles, so it reads the same from any browser. */
export const paperPage = (d, route) => `<!doctype html><html lang="en"><head><meta charset="utf-8"><title>${esc(d.name)}</title><style>body{font:12pt/1.45 system-ui,sans-serif;margin:2em;color:black}h1{font-size:18pt;margin:0 0 .3em}h2{font-size:12pt;margin:1.1em 0 .2em;break-after:avoid}
  table{border-collapse:collapse;width:100%}td,th{border-bottom:1px solid silver;padding:3px 6px;text-align:left}.num{text-align:right;white-space:nowrap}.small{font-size:10pt;color:dimgray}tr{break-inside:avoid}</style></head><body>
  <h1>${esc(d.name)}</h1><p>${esc(d.miles)} miles in a day. Written ${esc(day(d.built_at))}.${d.checked_at ? ` Checked: ${esc(d.checked_how)}, ${esc(d.checked_by || '')}, ${esc(day(d.checked_at))}.` : ' Not checked by a person yet.'}</p>${legsHtml(d.legs, 'h2')}
  <p class="small">Miles are to the nearest tenth. A part under a tenth is not rounded up. Roads: ${esc(d.source || '')}${d.credit ? `. ${esc(d.credit)}` : ''}. ${esc(route.note || '')}</p></body></html>`;
/** The road a description follows, for the map: one line for each part, and the places it stops. */
export const wayData = legs => ({ runs: (legs || []).filter(l => (l.line || []).length >= 4).map((l, i) => ({ id: String(i), name: `${l.from} to ${l.to}`, route: l.run || '',
  line: l.line.reduce((a, v, k) => (k % 2 ? a.push([v / 1e6, l.line[k - 1] / 1e6]) : 0, a), []) })) });
export const ofPlace = p => `${p.label}${p.how ? ` (${p.how.toLowerCase()})` : ''}`;

// ---------------------------------------------------------------- the drawing (browser only)
// A campus at a time, and again while the server says some are left: each call stops itself well before the service's limit.
async function keepOn(fn, args, add) {
  const got = {}; let r;
  for (let i = 0; i < 40; i++) { r = await rpc(fn, args); for (const k of add) got[k] = (got[k] || 0) + +(r[k] || 0); if (!+r.left) break; }
  return got; }
const run = async go => { try { await go(); } catch (e) { toast(e.message, 'bad'); } };   // bind() shows that it is working

/** Riders, Homes and distance. */
export async function homes(el, again, openRider) {
  const o = await soft(rpc('tr_homes'));
  if (!o) { el.innerHTML = notYours('Your role does not include the Transportation office screens.'); return; }
  el.innerHTML = homesHtml(o); const by = Object.fromEntries((o.campuses || []).map(c => [c.id, c]));
  bind('[data-place]', 'click', (e, b) => run(async () => { const g = await keepOn('tr_place_homes', { p_campus: b.dataset.place }, ['placed', 'look', 'not_found', 'no_address']);
    toast(`${count(g.placed + g.look, 'home', 'homes')} placed. ${g.look ? `${num(g.look)} to look at. ` : ''}${g.not_found ? `${num(g.not_found)} not found. ` : ''}${g.no_address ? `${num(g.no_address)} with no address shared.` : ''}`, 'ok'); again(); }), el);
  bind('[data-measure]', 'click', (e, b) => run(async () => { const g = await keepOn('tr_measure_homes', { p_campus: b.dataset.measure }, ['measured']); toast(`${count(g.measured, 'home', 'homes')} measured by road`, 'ok'); again(); }), el);
  bind('[data-record]', 'click', (e, b) => { const c = by[b.dataset.record];
    formDialog(`Record ${c.name}`, [], `Record ${num(c.to_record)}`, () => act('tr_record_measured', { p_campus: c.id }, r => `${count(r.recorded, 'rider', 'riders')} recorded. A second person confirms them.`),
      `${count(c.to_record, 'rider lives', 'riders live')} two miles or more from the campus landmark on the road map, and ${+c.to_record === 1 ? 'has' : 'have'} no category yet or only an estimate. Each is recorded as Two or more miles with its distance. Close calls, private roads and shorter distances are left for you. Nothing is confirmed by this.`); }, el);
  bind('[data-confirm]', 'click', (e, b) => { const c = by[b.dataset.confirm];
    formDialog(`Confirm ${c.name}`, [{ name: 'basis', label: 'What you relied on', type: 'textarea', full: true, help: 'Optional: such as the road map and its date, or the ones you checked by hand.' }], `Confirm ${num(c.to_confirm - c.yours)}`,
      f => act('tr_confirm_measured', { p_campus: c.id, p_basis: f.basis || null }, r => `${count(r.confirmed, 'rider', 'riders')} confirmed`),
      `You are saying these road distances of two miles or more are right for ${esc(c.name)}. Your name goes on each. Ones you recorded yourself are left for another person.`); }, el);
  bind('[data-look]', 'click', async (e, b) => { const x = await soft(rpc('tr_homes_to_look', { p_campus: b.dataset.look }));
    if (!x) { toast('That list could not be opened.', 'bad'); return; }
    openDialog(`${x.campus_name}: who to look at`, `<p class="muted">Why each rider needs a person. Where a home is opens on Riders, one rider at a time, with a reason.</p>${table(x.riders || [], [
      { h: 'Rider', html: r => `${esc(r.name || 'Name not shared')}${r.grade ? small('Grade ' + esc(r.grade)) : ''}` }, { h: 'What', k: 'what' }, { h: 'Why', k: 'why' },
      { h: '', html: r => `${/its neighbors|another ZIP/.test(r.why) && o.can_place ? `<button data-homeok="${esc(r.rider)}">The point is right</button> ` : ''}${openRider && o.can_measure ? `<button data-ropen="${esc(r.rider)}">Check card</button>` : ''}` }], { empty: 'No one waits.' })}`, d => {
      bind('[data-homeok]', 'click', (e2, h) => act('tr_home_ok', { p_rider: h.dataset.homeok }, 'Kept'), d);
      bind('[data-ropen]', 'click', (e2, h) => openRider((x.riders || []).find(r => r.rider === h.dataset.ropen)), d); }); }, el);
}

/** The Map's card for road maps and address books. */
export async function maps(el) {
  const o = await soft(rpc('tr_homes')); if (!o) { el.innerHTML = ''; return; }
  el.innerHTML = mapsHtml(o);
  const use = (sel, key, fn, arg, title, says) => bind(`[data-${sel}]`, 'click', (e, b) => formDialog(title, [], title.startsWith('Remove') ? 'Remove' : 'Put in use', () => act(fn, { [arg]: b.dataset[key] }, r => +r.campuses_outside ? `In use. ${count(r.campuses_outside, 'campus is', 'campuses are')} outside the area it covers.` : title.startsWith('Remove') ? 'Removed' : 'In use'), says), el);
  use('roaduse', 'roaduse', 'tr_use_road_map', 'p_map', 'Put this road map in use', 'It takes the place of the one in use. Distances measured on the earlier map are measured again before they are recorded or confirmed. Records already confirmed do not change.');
  use('roadrm', 'roadrm', 'tr_remove_road_map', 'p_map', 'Remove this road map', 'Its roads and the distances measured on it are deleted. Categories already recorded and descriptions already written stay.');
  use('bookuse', 'bookuse', 'tr_use_address_file', 'p_book', 'Put this address book in use', 'It takes the place of the one in use. Home points already placed stay.');
  use('bookrm', 'bookrm', 'tr_remove_address_file', 'p_book', 'Remove this address book', 'Its addresses are deleted. Home points already placed stay.');
  const door = ((typeof window !== 'undefined' && window.K12_CONFIG?.supabaseUrl) || '') + '/functions/v1/routing-worker';
  bind('#roadloader', 'click', () => formDialog('Set up the map loader', [{ name: 'name', label: 'Where it runs', required: true, full: true, placeholder: 'A technology office computer' }], 'Get a setup code', async f => {
    const x = await rpc('tr_create_worker_enrollment', { p_name: f.name }).catch(e => (toast(e.message, 'bad'), null)); if (!x) return;
    openDialog('Setup code', `<p>Use this code once, on that computer. ${esc(x.note || '')}</p><dl class="facts"><dt>Code</dt><dd><b>${esc(x.code)}</b></dd><dt>Address</dt><dd>${esc(door)}</dd></dl><p class="small muted">The steps are in routing-worker/README.md in the repository.</p>`); },
    'The map loader is a small program that reads public road and address files on a computer in the district and sends them here. It reads nothing about a student.'), el);
}

/** Stops and routes, Turn by turn. */
export async function turns(el, again, drawMap) {
  const o = await soft(rpc('tr_directions_list'));
  if (!o) { el.innerHTML = notYours('Your role does not include the Transportation office screens.'); return; }
  el.innerHTML = listHtml(o);
  bind('[data-dwrite]', 'click', (e, b) => run(async () => { const r = await rpc('tr_write_directions', { p_route: b.dataset.dwrite });
    toast(r.whole === false ? `Written, ${num(r.miles)} miles. A part has no way on the road map.` : `Written, ${num(r.miles)} miles a day`, r.whole === false ? 'bad' : 'ok'); await again(); open(b.dataset.dwrite); }), el);
  bind('[data-dopen]', 'click', (e, b) => open(b.dataset.dopen), el);
  async function open(route, id = null) {
    const x = await soft(rpc('tr_directions', { p_route: route, p_id: id })), d = x?.description; if (!d) { toast('That description could not be opened.', 'bad'); return; }
    const old = (x.versions || []).filter(v => v.id !== d.id);
    openDialog(d.name, `${descriptionHead(d)}<p>${checkedLine(d)}</p>${d.state === 'Current' && !d.fresh ? '<p class="notice">The route or the road map changed since this was written. Write it again.</p>' : ''}${x.has_depot ? '' : '<p class="notice">This route has no depot with a point, so the way from where the bus is parked is left out. The handbook asks for it.</p>'}${
      +x.untimed ? `<p class="notice">${count(x.untimed, 'run has', 'runs have')} a stop with no time, so the order of the runs may be wrong.</p>` : ''}
      <div id="trway" aria-label="Map of the way this route drives" style="height:300px;border:1px solid var(--line);border-radius:8px;overflow:hidden;background:var(--surface-subtle)"></div><p id="trwaynote" class="muted small" role="status"></p>${legsHtml(d.legs)}
      <p class="muted small">${esc(x.note || '')}</p>${x.rule ? `<p class="muted small"><b>${esc(citeText(x.rule))}.</b> ${esc(x.rule.asks || '')}</p>` : ''}
      ${old.length ? `<h3>Other descriptions of this route</h3>${old.map(v => `<div><button data-dver="${esc(v.id)}">${esc(v.name)}</button> ${esc(v.miles)} miles${v.replaced_on ? `, replaced ${esc(day(v.replaced_on))}` : ''}</div>`).join('')}` : ''}
      <div class="formactions"><button id="dprint">Print</button>${x.can_check && d.state === 'Current' && d.fresh && d.whole && !d.checked_at ? '<button id="dcheck">Say it was checked</button>' : ''}<button class="primary" id="dclose">Close</button></div>`, dl => {
      dl.querySelector('#dclose').addEventListener('click', closeDialog);
      bind('[data-dver]', 'click', (e, b) => open(route, b.dataset.dver), dl);
      dl.querySelector('#dprint').addEventListener('click', () => { const w = window.open('', '_blank'); if (!w) { toast('Allow pop-ups for this site to print.', 'bad'); return; } w.document.write(paperPage(d, x)); w.document.close(); w.focus(); setTimeout(() => w.print(), 300); });
      dl.querySelector('#dcheck')?.addEventListener('click', () => formDialog(`${d.name} was checked`, [{ name: 'how', label: 'How it was checked', type: 'textarea', required: true, full: true, help: 'Such as "Driven on December 3 and read from the odometer".' }], 'Use its miles',
        f => act('tr_accept_directions', { p_id: d.id, p_how: f.how }, r => `${num(r.daily_miles)} daily miles on the State worksheet`), `This puts ${esc(d.miles)} miles a day on the route's line of the Route Services worksheet, with your name and how it was checked.`));
      const box = dl.querySelector('#trway'), note = t => { const n = dl.querySelector('#trwaynote'); if (n && t) n.textContent = t; };
      if (drawMap) drawMap(box, wayData(d.legs), note, dl); else box.remove(); });
  }
}

/** The stop form's "Find it": an address or a corner into a point. Fills the form it is on. */
export async function findPlace(text, into) {
  const r = await rpc('tr_find_place', { p_text: text }).catch(e => (toast(e.message, 'bad'), null)); if (!r) return;
  const p = r.places || []; if (p.length === 1) { into(p[0]); toast(p[0].note || `Found: ${ofPlace(p[0])}`, p[0].note ? '' : 'ok'); return; }
  toast(`${p.length} places match. The first is filled in: ${ofPlace(p[0])}. Check it on the map.`, ''); into(p[0]);
}
