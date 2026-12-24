// Transportation Stack, phase 2 (0238): riders, stops, runs, routes, drivers and the fleet, built by hand.
// Phase 3 (0239): the Map. Stops move by dragging or by typing a point; every move is kept and can be undone.
// Phase 4 (0240): distance and eligibility. A rider's check card, the built-in estimate, hazardous areas and the campus
// points distance is measured to. The card says what the record shows and what was read, never that a rider qualifies.
// Phase 8 (0245): Trips. Any staff member asks for a bus for a field trip or an activity; Transportation puts buses and
// drivers on it; the requester's supervisor or principal, a chief or the superintendent approves it. The check card reads 34.003.
// Phase 10 (0247): State reports. Worksheets worked out from the year's records, cost per mile and per rider, and due dates a
// person confirmed; the system reminds and never files (app/transportation-reports.js).
// Every screen reads a server function; the browser never reads a tr_ table. Design: docs/design/transportation.md.
// A rider's home and stop are restricted: no list shows them. They open one rider at a time, with a reason that is kept.
import { main, esc, stackOn, day, when, num, rpc, act, head, card, kpis, table, pill, bind, tabs, openDialog, closeDialog, formDialog, toast, checks, rec, noAccess, whyNot } from '../ui.js';
import { draw, corners, cornersText } from '../maps.js';
import * as T from '../transportation-trips.js';   // field and activity trips (phase 8)
import * as S from '../transportation-special.js'; // special transportation and incidents (phase 9)
import * as R from '../transportation-reports.js'; // State report worksheets, cost and due dates (phase 10)
import * as RD from '../transportation-roads.js';   // homes and distance, road maps and turn by turn (0761 to 0763)
import * as F from '../transportation-fleet.js';   // drivers, coverage, inspections and readings (phase 7)   // small; the map library itself loads only when a map is drawn

const soft = async (p, d) => { try { const v = await p; return v ?? d; } catch { return d; } };
const go = (v, n) => `<a href="#/transportation/${v}">${n}</a>`;
const SAMPLE = pill('Sample data', 'warn');
const sampleNote = 'These buses, stops, runs and points are made up for the demo. They are sample data.';
const NOT_YOURS = 'Your role does not include the Transportation office screens.';
const READING = 'This is what was read at the source, shown beside the record. It is a reading aid, not a finding, and no attorney has reviewed it.';
const blank = v => v === '' || v == null ? null : v;
const rule = r => r ? `<p class="muted small"><b>${esc(R.citeText(r))}.</b> ${esc(r.asks || '')}${r.confirm ? ' <i>Confirm first: ' + esc(r.confirm) + '</i>' : ''}</p>` : '';
const point = x => x.lat == null ? '<span class="muted">No point yet</span>' : `${esc(x.lat)}, ${esc(x.lng)}`;
const belts = v => v === true ? pill('Yes', 'ok') : v === false ? pill('No') : pill('Not recorded', 'warn');
const options = (list, label = x => x.name) => list.map(x => ({ value: x.id, label: label(x) }));
const MAPBOX = 'border:1px solid var(--line);border-radius:8px;overflow:hidden;background:var(--surface-subtle)';
let mapStop = null;   // the stop picked on the Map screen, kept while the screen redraws after a save
let riderTab = 'Riders', riderCampus = null;   // Riders: the list or homes and distance, and the campus it is open on. A large district opens one campus at a time
let srTab = 'In force';   // Stops and routes: what is in force, or the scenarios (phase 5). Kept while the screen redraws
let coverDay = null;       // the day the Drivers screen shows coverage for; today when null
// The inspection dialog, from Fleet (office staff) and My bus (the driver): every item passed or failed, and the odometer.
const inspect = (vehicle, number, kind, items) => {
  if (!items.length) { toast(`There is no ${kind.toLowerCase()} checklist yet. Transportation office staff add its items on Fleet.`, 'bad'); return; }
  formDialog(`Bus ${number}: ${kind.toLowerCase()} inspection`, [...F.inspectionFields(items),
    { name: 'odometer', label: 'Odometer', type: 'number', min: 0 }, { name: 'note', label: 'Note', full: true }], 'Send the inspection',
    f => { const a = F.answersFrom(f, items), miss = F.answersMissing(a, items); if (miss) { toast(miss, 'bad'); return; }
      act('tr_submit_inspection', { p_vehicle: vehicle, p_kind: kind, p_answers: a, p_odometer: blank(f.odometer), p_note: blank(f.note) },
        r => r.result === 'Passed' ? 'Inspection sent: passed' : `Inspection sent: ${r.failed} failed. A repair is opened in Work Order${r.out_of_service ? ', and the bus is out of service' : ''}.`); },
    'Answer every item. Say what is wrong with each item that failed.'); };
let mapTab = 'Map';       // Map: the map of stops and runs, or the live buses (phase 6). Kept while the screen redraws

// ---------- riders ----------
const elig = r => { const e = r.eligibility;
  if (!e) return '<span class="muted">Not assessed</span>';
  return `${pill(e.category)} ${pill(e.state, e.state === 'Confirmed' ? 'ok' : 'warn')}
    <div class="muted small">${e.distance != null ? `${esc(e.distance)} miles, ${esc(String(e.measured_how).toLowerCase())}. ` : ''}${e.cite ? `As read: ${esc(R.citeText(e))}. ` : ''}${
      e.state === 'Confirmed' ? `Confirmed by ${esc(e.confirmed_by || '')}.` : 'A Manager or above confirms it.'}</div>`; };
const runCell = (r, k, can) => { const a = r[k];
  return a ? `${esc(a.run)}${can ? ` <a href="#" data-end="${a.assignment}" class="small">end</a>` : ''}` : '<span class="muted">None</span>'; };

async function reveal(r, can) {
  formDialog('Open this rider\'s home and stop', [{ name: 'reason', label: 'Why are you opening it?', type: 'textarea', required: true, full: true,
    help: 'A few words someone could read later. Your name, the time and this reason are kept.' }], 'Open', async f => {
    try {
      const x = await rpc('tr_rider_reveal', { p_rider: r.id, p_reason: f.reason });
      openDialog(x.name || 'Rider', `<p class="muted">Opened for: ${esc(f.reason)}. This opening is on record.</p>
        ${table([{ k: 'Address on file in Student Records', v: x.address || x.address_note || 'None' },
          { k: 'Home point', v: x.home_lat == null ? 'No point yet' : `${x.home_lat}, ${x.home_lng} (${x.home_source})` },
          { k: 'Adults who may pick up', v: (x.pickup_adults || []).join(', ') || 'None listed' },
          ...(x.review_detail ? [{ k: 'Why this rider is listed to look at', v: x.review_detail }] : []),
          ...(x.stops || []).map(s => ({ k: s.direction, v: `${s.run}: ${s.stop}${s.at ? ' at ' + s.at : ''}` }))],
          [{ h: 'What', k: 'k' }, { h: 'On record', k: 'v' }], { search: false })}
        ${x.home_lat == null ? '' : `<div id="trhomemap" aria-label="Map of this rider's home point, with the stops around it" style="height:240px;margin-top:12px;${MAPBOX}"></div><p id="trhomenote" class="muted small" role="status"></p>`}
        <div class="formactions">${can ? '<button id="trhome">Set the home point</button>' : ''}<button class="primary" id="trclose">Close</button></div>`, d => {
        d.querySelector('#trclose').addEventListener('click', closeDialog);
        // The home point goes on a map only here: after the opening above is on record, for this one rider, and the view is not remembered.
        const box = d.querySelector('#trhomemap'), homeNote = t => { const n = d.querySelector('#trhomenote'); if (n && t) n.textContent = t; };
        if (box) soft(rpc('tr_map'), {}).then(m => draw(box, m, { mark: { lat: x.home_lat, lng: x.home_lng }, onNote: homeNote,
          onCredit: t => { const n = d.querySelector('#trhomenote'); if (n && t) n.textContent = `${n.textContent} Map background: ${t}`.trim(); } }))
          .then(m => {
            if (m.ok && (!d.open || !box.isConnected)) { m.remove(); return; }   // closed while the map was loading: the home point does not stay drawn
            if (m.ok) d.addEventListener('close', () => m.remove(), { once: true }); else { box.remove(); homeNote(m.note); }
          }).catch(() => { box.remove(); homeNote('The map did not load. Everything here still works without it.'); });
        d.querySelector('#trhome')?.addEventListener('click', () => formDialog('Set the home point', [
          { name: 'lat', label: 'Latitude', type: 'number', step: 'any', value: x.home_lat, help: 'Decimal degrees. Leave both blank to clear the point.' },
          { name: 'lng', label: 'Longitude', type: 'number', step: 'any', value: x.home_lng }], 'Save',
          g => act('tr_set_home_point', { p_rider: r.id, p_lat: blank(g.lat), p_lng: blank(g.lng), p_source: 'Entered by a person' }, 'Home point saved'),
          'A point a person enters is never replaced by an address lookup.'));
      });
    } catch (e) { toast(e.message, 'bad'); }
  }, 'A rider\'s home, stop and pickup adults are restricted. They are not shown in any list.');
}

// ---------- the eligibility check card (0240) ----------
// Recording: the estimate is never typed. Choosing "Built-in estimate" sends no distance, and the server works it out.
const worked = how => ['Built-in estimate', 'Measured on the road map'].includes(how);   // the server works these out
function recordForm(r, k) {
  const c = k.record || {}, areas = (k.areas || []).map(a => ({ value: a.id, label: a.counts ? a.name : `${a.name} (cannot be confirmed today)` }));
  formDialog('Record the category', [
    { name: 'category', label: 'Category', type: 'select', options: k.categories || [], value: c.category, required: true },
    { name: 'how', label: 'How it was measured', type: 'select', blank: 'Not measured', options: k.measures || [], value: c.measured_how,
      help: 'With Measured on the road map or Built-in estimate, leave the distance blank: it is worked out from the points on the map. An estimate is never enough to confirm.' },
    { name: 'distance', label: 'Distance in miles', type: 'number', step: '0.01', min: 0, value: worked(c.measured_how) ? '' : c.distance,
      help: 'Along the shortest route on public roads, as a person measured it. Leave blank if it was not measured.' },
    { name: 'area', label: 'Hazardous area', type: 'select', blank: 'None', options: areas, value: c.area?.id,
      help: areas.length ? 'Only with the Hazardous area category: the area in the board\'s adopted policy.' : 'No area is on record yet. Areas are entered on the Map screen, from the board\'s adopted policy.' },
    { name: 'note', label: 'Note', type: 'textarea', value: c.note, full: true }], 'Record',
    f => act('tr_record_eligibility', { p_rider: r.id, p_category: f.category, p_distance: worked(f.how) ? null : blank(f.distance), p_measured_how: blank(f.how),
      p_note: blank(f.note), p_area: blank(f.area) }, 'Recorded. It waits for a Manager or above to confirm.'),
    'Recording replaces the current answer and keeps the earlier ones.');
}
function confirmForm(r, k) {
  const c = k.record || {};
  formDialog('Confirm the category', [{ name: 'basis', label: 'What you relied on', type: 'textarea', full: true, help: 'Optional: the document or check you relied on.' }], 'Confirm',
    f => act('tr_confirm_eligibility', { p_rider: r.id, p_basis: blank(f.basis) }, 'Confirmed'),
    `${esc(c.category || '')}${c.distance != null ? `, ${esc(c.distance)} miles, ${esc(String(c.measured_how).toLowerCase())}` : ''}${c.area ? `, in ${esc(c.area.name)}` : ''}. Your name goes on it.`);
}
async function checkCard(r) {
  const k = await soft(rpc('tr_eligibility_check', { p_rider: r.id }), null);
  if (!k) { toast(whyNot('Your role does not include recording why a rider rides.'), 'bad'); return; }
  const e = k.estimate, c = k.record;
  openDialog(r.name || 'Rider', `<p class="muted">What the record shows, beside what was read. This card is a reading aid: it does not decide anything, and a person confirms.</p>
    ${checks(k.checks)}
    ${k.road?.can_measure && !k.road.miles ? '<p><button id="trmeasure">Measure this home on the road map</button></p>' : ''}
    ${e ? `<p>Built-in estimate: <b>${esc(e.miles)} miles</b>, from a straight line of ${esc(e.straight_miles)} miles times ${esc(e.factor)}. It is an estimate, not a measured road distance, and is never enough to confirm.</p>`
        : k.estimate_note ? `<p class="muted">${esc(k.estimate_note)}</p>` : ''}
    ${(k.rules || []).map(rule).join('')}
    <p class="muted small">${READING}</p>
    <div class="formactions">${k.can_record ? '<button id="trrec">Record the category</button>' : ''}${
      k.can_confirm && c?.state === 'Pause and confirm' ? '<button id="trconf">Confirm</button>' : ''}<button class="primary" id="trclose">Close</button></div>`, d => {
    d.querySelector('#trclose').addEventListener('click', closeDialog);
    d.querySelector('#trrec')?.addEventListener('click', () => recordForm(r, k));
    d.querySelector('#trmeasure')?.addEventListener('click', async () => { try { await rpc('tr_measure_homes', { p_campus: k.campus, p_rider: r.id }); checkCard(r); } catch (er) { toast(er.message, 'bad'); } });
    d.querySelector('#trconf')?.addEventListener('click', () => confirmForm(r, k));
  });
}

const checkCard1 = r => checkCard({ id: r.rider, name: r.name });   // from Who to look at, which has no more than that

// ---------- trips ----------
async function openTrip(id) {
  const d = await soft(rpc('tr_trip', { p_id: id }), null);
  if (!d) { toast('That trip is not one you can see.', 'bad'); return; }
  const t = d.trip, can = d.can || {};
  openDialog(`${t.purpose}`, `<dl class="facts">${T.tripFacts(t, d.estimate).map(([k, v]) => `<div><dt>${esc(k)}</dt><dd>${v}</dd></div>`).join('')}</dl>
    ${['Requested', 'Approved'].includes(t.status) ? rec(d.rec, 'The trip') : ''}
    ${(d.assigned || []).length ? table(d.assigned, [{ h: 'Vehicle', v: a => `${a.kind} ${a.number}` }, { h: 'Driver', v: a => a.driver_name || 'No driver yet' },
      { h: 'Students', v: a => num(a.students), num: true }, { h: 'Adults', v: a => num(a.adults), num: true }], { search: false }) : ''}
    <p class="muted small">${READING}</p>${rule(d.rule)}${rule(d.cost_rule)}
    <div class="formactions">${can.schedule ? '<button id="trassign">Put buses on it</button>' : ''}${can.decide ? '<button id="trdeny">Deny</button> <button class="primary" id="trapprove">Approve</button>' : ''}
      ${can.complete ? '<button id="trdone">Record how it went</button>' : ''}${can.cancel ? '<button id="trcancel">Cancel the trip</button>' : ''}<button id="trclose">Close</button></div>`, dl => {
    const on = (sel, f) => { const b = dl.querySelector(sel); if (b) b.addEventListener('click', f); };
    on('#trclose', closeDialog);
    on('#trapprove', () => act('tr_decide_trip', { p_id: t.id, p_approve: true, p_note: null }, r => `Approved. ${T.money(r.estimate) ? 'The estimate kept is ' + T.money(r.estimate) + '.' : ''}`));
    on('#trdeny', () => formDialog(`Deny ${t.id}`, [{ name: 'note', label: 'Why', type: 'textarea', required: true, full: true, help: 'The requester reads it.' }], 'Deny',
      f => act('tr_decide_trip', { p_id: t.id, p_approve: false, p_note: f.note }, 'Denied')));
    on('#trcancel', () => formDialog(`Cancel ${t.id}`, [{ name: 'reason', label: 'Why', type: 'textarea', required: true, full: true }], 'Cancel the trip',
      f => act('tr_cancel_trip', { p_id: t.id, p_reason: f.reason }, 'Cancelled')));
    on('#trdone', () => formDialog(`How ${t.id} went`, [
      { name: 'miles', label: 'Miles driven, all vehicles together', type: 'number', step: '0.1', min: 0, required: true },
      { name: 'hours', label: 'Driver hours, all drivers together', type: 'number', step: '0.25', min: 0, required: true }, { name: 'note', label: 'Note', full: true }], 'Save',
      f => act('tr_complete_trip', { p_id: t.id, p_miles: +f.miles, p_hours: +f.hours, p_note: blank(f.note) }, r => `Recorded. The trip cost ${T.money(r.cost)}.`)));
    on('#trassign', () => { const rows = Math.max(3, (d.assigned || []).length + 1);
      formDialog(`Buses for ${t.id}`, T.assignFields(t, d, rows), 'Save', f => { const list = T.vehiclesFrom(f, rows), miss = T.assignMissing(list, t);
        if (miss && t.status === 'Approved') { toast(miss, 'bad'); return; }
        act('tr_assign_trip', { p_id: t.id, p_vehicles: list }, miss ? `Saved. ${miss}` : 'Saved. Every rider has a seat.'); },
        `${T.riders(t)}. Leave a row's vehicle as None to leave it out. An approved trip takes no change that would stop it.`); });
  });
}

// The way a description drives, on a map in its window. The window closing takes the map with it.
const way = (box, data, note, dl) => soft(rpc('tr_map'), {}).then(m => draw(box, { ...data, road: true, tiles: m.tiles, stops: [], depots: m.depots }, { road: true, onNote: note }))
  .then(m => { if (m.ok && (!dl.open || !box.isConnected)) { m.remove(); return; } if (m.ok) dl.addEventListener('close', () => m.remove(), { once: true }); else { box.remove(); note(m.note); } })
  .catch(() => { box.remove(); note('The map did not load. The turns below are whole without it.'); });

// ---------- special transportation and incidents (phase 9, 0246) ----------
const facts = list => `<dl class="facts">${list.map(([k, v]) => `<div><dt>${esc(k)}</dt><dd>${v}</dd></div>`).join('')}</dl>`;
const why = (title, help, go) => formDialog(title, [{ name: 'reason', label: 'Why are you opening it?', type: 'textarea', required: true, full: true,
  help: help || 'A few words someone could read later. Your name, the time and this reason are kept.' }], 'Open', f => go(f.reason));
// One rider's record, opened with a reason: what the ride needs, the plan it comes from, and the note. The office can change or end it.
function openNeed(r, o) {
  why(`Open what ${r.name || 'this rider'}'s ride needs`, null, async reason => {
    let x; try { x = await rpc('tr_need_reveal', { p_rider: r.rider, p_reason: reason }); } catch (e) { toast(e.message, 'bad'); return; }
    openDialog(r.name || 'Rider', `<p class="muted">Opened for: ${esc(reason)}. This opening is on record.</p>
      ${facts([['The ride needs', esc(S.needText({ ...x, has_note: false }))], ['From', esc(x.plan) + (x.plan_date ? `, dated ${day(x.plan_date)}` : '')],
        ['Since', day(x.starts_on)], ['Note', x.note ? esc(x.note) : '<span class="muted">None</span>']])}
      ${o ? '<p><button id="needchange" class="primary">Change</button> <button id="needend">End this record</button></p>' : ''}`, dl => {
      dl.querySelector('#needchange')?.addEventListener('click', () => needForm(r, o, x));
      dl.querySelector('#needend')?.addEventListener('click', () => formDialog('End this record', [{ name: 'reason', label: 'Why does it end?', type: 'textarea', required: true, full: true,
        help: 'Such as "the plan of 1/12 no longer requires it". The record is kept.' }], 'End it', f => act('tr_end_need', { p_rider: r.rider, p_reason: f.reason }, 'Ended')));
    });
  });
}
const needForm = (r, o, n) => formDialog(`What ${r.name || 'this rider'}'s ride needs`, S.needFields(o, n), 'Save',
  f => act('tr_record_need', { p_rider: r.rider, p: S.needFrom(f) }, 'Saved'),
  'Record only what the plan in Student Records requires of the ride. Saving again replaces the record, and the earlier one is kept.');
// Report an incident: on a run (its riders can be named) or on a bus alone.
async function reportIncident(o, where) {
  const go = async w => {
    const rr = w.run ? await soft(rpc('tr_run_riders', { p_run: w.run }), { riders: [] }) : { riders: [] };
    formDialog('Report an incident', S.incidentFields(o, rr.riders), 'Report', f => act('tr_report_incident', { p: S.incidentFrom(f, w) },
      x => `Reported as ${x.number}.${f.kind === 'Student behavior' && (f.student_1 || f.student_2 || f.student_3) ? ' It goes to each student\'s campus for discipline.' : ''}`),
      'Write what happened here and nowhere else: it is kept locked. A behavior incident goes to the students\' campus, where an administrator decides.');
  };
  if (where) return go(where);
  const pick = [...(o.runs || []).map(n => ({ value: 'run|' + n.id, label: `${n.name}${n.bus ? ', bus ' + n.bus : ''}` })), ...(o.buses || []).map(v => ({ value: 'bus|' + v.id, label: `Bus ${v.number}, not on a run` }))];
  if (!pick.length) { toast('You are not on a run or a bus today.', 'bad'); return; }
  formDialog('Report an incident', [{ name: 'on', label: 'Run or bus', type: 'select', options: pick, required: true, full: true }], 'Next',
    f => { const [k, id] = f.on.split('|'); go(k === 'run' ? { run: id } : { vehicle: id }); });
}
async function openIncident(id) {
  let i; try { i = await rpc('tr_incident', { p_id: id }); } catch (e) { toast(e.message, 'bad'); return; }
  const c = i.collision, file = (i.referrals || []).filter(x => x.mine && !x.filed);
  openDialog(`${i.number}, ${i.kind}`, `<p class="muted small">Opening this is on record for each student named.</p>${facts(S.incidentFacts(i))}
    ${(i.students || []).length ? `<h3>Students</h3><p>${(i.students || []).map(s => esc(s.name)).join(', ')}</p>` : ''}
    ${(i.referrals || []).length ? `<h3>Sent to the campus</h3>${table(i.referrals, [{ h: 'Campus', k: 'campus_name' },
      { h: 'Discipline', html: x => x.filed ? `Filed by ${esc(x.filed_by || '')}` : pill('Not filed yet', 'warn') }], { search: false })}` : ''}
    ${file.length ? '<p><button id="incfile" class="primary">File the discipline referral</button></p>' : ''}
    ${c ? `<h3>Collision</h3>${c.complete ? facts([['Bus', esc(c.bus_type || '')], ['Seat belts', esc(c.belts)], ['Involved', `${c.students} students, ${c.adults} adults`],
      ['Injuries', (c.injuries || []).length ? esc(S.injuriesText(c.injuries)).replace(/\n/g, '<br>') : 'None']]) : '<p class="muted">The collision facts are not recorded yet.</p>'}` : ''}
    <p>${i.can?.collision ? `<button id="inccol">${c?.complete ? 'Change the collision facts' : 'Record the collision facts'}</button> ` : ''}${i.can?.close ? '<button id="incclose">Close it</button>' : ''}</p>`, dl => {
    dl.querySelector('#incfile')?.addEventListener('click', () => formDialog('File the discipline referral', [{ name: 'behavior', label: 'Behavior', type: 'select', required: true, full: true,
      options: (i.behaviors || []).map(b => ({ value: b.code, label: b.label })) }], 'File it', f => act('tr_file_referral', { p_incident: i.id, p_behavior: f.behavior }, 'Filed in Discipline'),
      'This files the incident in Discipline for the students at your campus, where you decide what follows.'));
    dl.querySelector('#inccol')?.addEventListener('click', () => formDialog('Collision facts', S.collisionFields(c), 'Save', f => { const x = S.collisionFrom(f);
      if (x.bad) { toast(x.bad, 'bad'); return; } return act('tr_record_collision', { p_incident: i.id, p: x.p }, 'Saved'); }, 'What Education Code 34.015 asks after a school bus collision, as read. Name no one.'));
    dl.querySelector('#incclose')?.addEventListener('click', () => formDialog('Close this incident', [{ name: 'note', label: 'What was done', type: 'textarea', required: true, full: true }], 'Close it',
      f => act('tr_close_incident', { p_id: i.id, p_note: f.note }, 'Closed')));
  });
}

const pages = {
  async Overview() {
    const o = await soft(rpc('tr_overview'), null);
    if (!o) { noAccess('Transportation overview', NOT_YOURS); return; }
    main().innerHTML = head('Transportation overview', `Who rides, from which stop, on which run, on which bus, with which driver. ${o.sample ? SAMPLE + ' ' + esc(sampleNote) : ''}`) +
      kpis([
        { label: 'Riders with no run', value: go('riders', num(o.unassigned)), tone: o.unassigned ? 'warn' : 'ok', sub: `${num(o.assigned)} of ${num(o.riders)} riders have a run` },
        { label: 'For a person to look at', value: go('riders', num(o.to_review)), tone: o.to_review ? 'bad' : 'ok', sub: 'a campus change or a reviewed court order' },
        { label: 'Waiting to be confirmed', value: go('riders', num(o.to_confirm)), tone: o.to_confirm ? 'warn' : 'ok', sub: `${num(o.not_assessed)} riders not assessed yet` },
        { label: 'Runs over their seats', value: go('stops-and-routes', num(o.runs_over)), tone: o.runs_over ? 'bad' : 'ok', sub: `of ${num(o.runs)} runs` },
        { label: 'Routes with no driver', value: go('stops-and-routes', num(o.routes_no_driver)), tone: o.routes_no_driver ? 'warn' : 'ok', sub: `${num(o.routes_no_vehicle)} with no vehicle, of ${num(o.routes)} routes` },
        { label: 'Vehicles in service', value: go('fleet', num(o.vehicles)), sub: `${num(o.vehicles_out)} out of service` },
        { label: 'Seat belts not recorded', value: go('fleet', num(o.belts_unrecorded)), tone: o.belts_unrecorded ? 'warn' : 'ok', sub: 'vehicles with no answer on three-point belts' },
        { label: 'Active drivers', value: go('drivers', num(o.drivers)), sub: `${num(o.stops)} stops in use` },
        { label: 'Routes to cover today', value: go('drivers', num(o.routes_to_cover ?? 0)), tone: o.routes_to_cover ? 'bad' : 'ok', sub: `${num(o.drivers_not_ready ?? 0)} drivers not ready to drive` },
        { label: 'Failed inspections today', value: go('fleet', num(o.inspections_failed_today ?? 0)), tone: o.inspections_failed_today ? 'bad' : 'ok', sub: 'each opens a repair in Work Order' }]) +
      (o.runs_over ? card('More riders than seats', `<p>${num(o.runs_over)} run${o.runs_over === 1 ? ' has' : 's have'} more riders assigned than the vehicle has seats. ${go('stops-and-routes', 'Open stops and routes')}</p>${rule(o.capacity_rule)}`) : '') +
      card('What this does not do yet', `<p class="muted">Routes are built by hand. The Map draws straight lines between stops; the way a bus drives is on Turn by turn, under Stops and routes. Distance is a person's measurement, the district's road map once one is in use, or an estimate from a straight line. The road map does not know every turn that is not allowed, or traffic. State report worksheets are for a person to check, and nothing is filed from here. Categories say "Pause and confirm" until a Manager or above confirms them, and nothing here decides state funding.</p>`);
  },

  async Riders() {
    const hm = await soft(rpc('tr_homes'), null), at = RD.campusFor(hm, riderCampus);
    const tab = tabs(['Riders', 'Homes and distance'], riderTab), retab = () => bind('.tabs button', 'click', (e, b) => { riderTab = b.dataset.tab; pages.Riders(); });
    if (hm && riderTab === 'Homes and distance') {
      main().innerHTML = head('Riders', `Where riders live and how far that is from the campus, by the district's own roads. ${hm.road_maps?.some(x => x.sample) ? SAMPLE + ' ' + esc(sampleNote) : ''}`) + tab + '<div id="trhomes"></div>';
      retab(); await RD.homes(document.querySelector('#trhomes'), pages.Riders, checkCard1); return; }
    const [o, rt] = await Promise.all([soft(rpc('tr_riders', at ? { p_campus: at } : {}), null), soft(rpc('tr_routes'), {})]);
    if (!o) { noAccess('Riders', NOT_YOURS); return; }
    const big = Number(hm?.riders || 0) > RD.BIG;
    const sis = stackOn('student_records'), stackMayLoad = !sis && o.can_confirm;   // a Manager or above; the server decides
    const riders = o.riders || [], by = Object.fromEntries(riders.map(r => [r.id, r]));
    const runs = (rt.routes || []).filter(x => x.active).flatMap(x => (x.runs || []).filter(n => n.active).map(n => ({ ...n, route: x.name })));
    const acts = r => [
      o.can_record ? `<button data-check="${r.id}">${o.can_confirm && r.eligibility?.state === 'Pause and confirm' ? 'Check and confirm' : 'Check'}</button>` : '',
      o.can_record ? `<button data-cat="${r.id}">Category</button>` : '',
      o.can_route && r.enrolled ? `<button data-assign="${r.id}">Assign</button>` : '',
      o.can_reveal ? `<button data-reveal="${r.id}">Home and stop</button>` : '',
      o.can_route && r.review ? `<button data-clear="${r.id}">Checked</button>` : ''].join(' ');
    main().innerHTML = head('Riders', `${sis ? 'Each rider is a student in Student Records. Names are read from there when this screen opens; nothing is copied.' : 'Who rides, from the list you load from your student system: number, name, grade and campus, and nothing else about a student.'} ${o.sample ? SAMPLE + ' ' + esc(sampleNote) : ''}`,
      !sis ? (stackMayLoad ? '<button class="primary" id="addrider">Add a rider</button>' : '') : o.can_route ? '<button id="sync">Bring in enrolled students</button>' : '') + (hm ? tab : '') +
      ((hm?.campuses || []).length > 1 ? `<p><label>Campus <select id="trcampus">${big ? '' : '<option value="">All campuses</option>'}${hm.campuses.map(c => `<option value="${esc(c.id)}" ${c.id === at ? 'selected' : ''}>${esc(c.name)} (${num(c.riders)})</option>`).join('')}</select></label>${big ? ' <span class="small muted">A district this size opens one campus at a time.</span>' : ''}</p>` : '') +
      (o.share_on || !sis ? '' : card('Names are not shared', `<p>${esc(o.share_note || '')} Student Records turns the share on. Until then this list shows riders without names, and no new student becomes a rider by this button.</p>`)) +
      card('Riders', table(riders, [
        { h: 'Rider', html: r => `${r.name ? esc(r.name) : '<span class="muted">Name not shared</span>'}${r.enrolled ? '' : ' ' + pill('No longer enrolled', 'warn')}${
          r.review ? `<div class="small">${pill('Look at this', 'bad')} ${esc(r.review)}</div>` : ''}` },
        { h: 'Grade', k: 'grade' }, { h: 'Campus', k: 'campus_name' },
        { h: 'Category', html: elig },
        { h: 'To school', html: r => runCell(r, 'to_school', o.can_route) }, { h: 'From school', html: r => runCell(r, 'from_school', o.can_route) },
        { h: 'Home point', html: r => r.has_home ? pill('On file') : '<span class="muted">None</span>' },
        { h: '', html: acts }], { empty: sis ? 'No riders yet. A student becomes a rider when Student Records enrolls them, once the share is on.' : 'No riders yet. Load Bus riders from your student system on Import, or press Add a rider.' })) +
      card('About the category', `<p class="muted">The category is a person's answer: what it rests on, the measurement and how it was made. It says "Pause and confirm" until a Manager or above confirms it. A built-in estimate is never enough to confirm. Check opens what the record shows for one rider, beside what was read, and is where a Manager or above confirms. Plan-required transportation is recorded on Special transportation. School of origin is not recorded here yet. ${READING}</p>`);
    retab(); bind('#trcampus', 'change', (e, el) => { riderCampus = el.value || null; pages.Riders(); });
    bind('#sync', 'click', () => act('tr_sync_riders', {}, r => `${r.added} added, ${r.ended} ended`));
    bind('#addrider', 'click', () => formDialog('Add a rider', [{ name: 'n', label: 'Student number', required: true, full: true }, { name: 'f', label: 'First name', required: true }, { name: 'l', label: 'Last name', required: true },
      { name: 'g', label: 'Grade' }, { name: 'c', label: 'Campus', type: 'select', options: (o.campuses || []).map(c => c.name), required: true }],
      'Add the rider', f => act('tr_load_rider', { p_student_id: f.n, p_first: f.f, p_last: f.l, p_grade: f.g || null, p_campus: f.c }, r => r?.new === false ? 'That student was already here. The rider is updated.' : 'Rider added. Assign a run next.'),
      'Only what a ride needs. Never write a health need, an address or a family matter here.'));
    bind('[data-check]', 'click', (e, el) => checkCard(by[el.dataset.check]));
    bind('[data-cat]', 'click', async (e, el) => { const r = by[el.dataset.cat], k = await soft(rpc('tr_eligibility_check', { p_rider: r.id }), null);
      if (k) recordForm(r, k); else toast(whyNot('Your role does not include recording why a rider rides.'), 'bad'); });
    bind('[data-assign]', 'click', (e, el) => { const r = by[el.dataset.assign];
      const choices = runs.filter(n => n.campus === r.campus).flatMap(n => (n.stops || []).map(s => ({ value: n.id + '|' + s.stop, label: `${n.name} (${n.direction}): ${s.name}${s.at ? ' at ' + s.at : ''}` })));
      if (!choices.length) { toast('No run with stops serves this rider\'s campus yet. Add one on Stops and routes.', 'bad'); return; }
      formDialog('Assign to a run and a stop', [{ name: 'pick', label: 'Run and stop', type: 'select', options: choices, required: true, full: true }], 'Assign',
        f => { const [run, stop] = f.pick.split('|'); return act('tr_assign_rider', { p_rider: r.id, p_run: run, p_stop: stop }, 'Assigned'); },
        'Only runs that serve the rider\'s campus are listed. Assigning again in the same direction moves the rider and keeps the earlier assignment on record.'); });
    bind('[data-end]', 'click', (e, el) => formDialog('End this assignment', [{ name: 'reason', label: 'Why does it end?', type: 'textarea', required: true, full: true }], 'End it',
      f => act('tr_end_assignment', { p_id: el.dataset.end, p_on: null, p_reason: f.reason }, 'Ended')));
    bind('[data-reveal]', 'click', (e, el) => reveal(by[el.dataset.reveal], o.can_route));
    bind('[data-clear]', 'click', (e, el) => formDialog('Say what you checked', [{ name: 'note', label: 'What did you check?', type: 'textarea', required: true, full: true }], 'Clear the flag',
      f => act('tr_clear_review', { p_rider: el.dataset.clear, p_note: f.note }, 'Cleared'), esc(by[el.dataset.clear].review)));
  },

  async 'Stops and routes'() {
    const o = await soft(rpc('tr_routes'), null);
    if (!o) { noAccess('Stops and routes', NOT_YOURS); return; }
    const tab = tabs(['In force', 'Turn by turn', 'Scenarios'], srTab), retab = () => bind('.tabs button', 'click', (e, b) => { srTab = b.dataset.tab; pages['Stops and routes'](); });
    if (srTab === 'Scenarios') {                                   // the scenario code loads only when this tab is opened
      main().innerHTML = head('Stops and routes', 'A scenario is a proposed set of runs. It is compared, driven as a dry run, and published a campus or a tier at a time. Until then nothing here reaches a bus or a rider.') + tab + '<div id="scn"></div>';
      retab(); const S = await import('../transportation-scenarios.js'); await S.draw(document.querySelector('#scn'), pages['Stops and routes']); return; }
    if (srTab === 'Turn by turn') {
      main().innerHTML = head('Stops and routes', `The way each bus drives its day on the district's road map, written turn by turn with the miles. ${o.sample ? SAMPLE + ' ' + esc(sampleNote) : ''}`) + tab + '<div id="trturns"></div>';
      retab(); await RD.turns(document.querySelector('#trturns'), pages['Stops and routes'], way); return; }
    const E = o.can_route, routes = o.routes || [], stops = o.stops || [], tiers = o.tiers || [];
    const runBy = Object.fromEntries(routes.flatMap(r => (r.runs || []).map(n => [n.id, { ...n, route: r.id }])));
    const routeBy = Object.fromEntries(routes.map(r => [r.id, r])), stopBy = Object.fromEntries(stops.map(s => [s.id, s])), tierBy = Object.fromEntries(tiers.map(t => [t.id, t]));
    const seats = n => n.seats == null ? `${num(n.riders)} riders, no vehicle` : `${num(n.riders)} of ${num(n.seats)} seats${n.over ? ' ' + pill('Over', 'bad') : ''}`;
    const route = r => card(r.name, `<p>${r.active ? '' : pill('Not in use') + ' '}Vehicle: <b>${esc(r.vehicle_number || 'none yet')}</b>. Driver: <b>${esc(r.driver_name || 'none yet')}</b>. Depot: <b>${esc(r.depot_name || 'none')}</b>.</p>` +
      table(r.runs || [], [{ h: 'Run', html: n => `${esc(n.name)}${n.active ? '' : ' ' + pill('Not in use')}` }, { h: 'Direction', k: 'direction' }, { h: 'Campus', k: 'campus_name' }, { h: 'Tier', k: 'tier_name' },
        { h: 'Riders', html: seats },
        { h: 'Stops, in order', html: n => (n.stops || []).map(s => `${s.at ? esc(s.at) + ' ' : ''}${esc(s.name)}`).join(' › ') || '<span class="muted">No stops yet</span>' },
        { h: '', html: n => `<button data-board="${n.id}">Who boards</button>${E ? ` <button data-run="${n.id}">Edit</button> <button data-rstops="${n.id}">Stops</button>` : ''}` }],
        { empty: 'No runs yet. A run is one bus, one direction, one bell.', search: false }),
      E ? `<span><button data-route="${r.id}">Edit route</button> <button data-addrun="${r.id}">Add a run</button></span>` : '');
    main().innerHTML = head('Stops and routes', `A route is one vehicle's day. A run is one bus, one direction, one bell. Built by hand here, and drawn on the ${go('map', 'Map')}. ${o.sample ? SAMPLE + ' ' + esc(sampleNote) : ''}`,
      E ? '<button id="addroute" class="primary">Add a route</button> <button id="addstop">Add a stop</button> <button id="addtier">Add a tier</button>' : '') + tab +
      (routes.map(route).join('') || card('Routes', '<div class="empty">No routes yet.</div>')) +
      card('Stops', table(stops, [{ h: 'Stop', html: s => `${esc(s.name)}${s.active ? '' : ' ' + pill('Not in use')}` }, { h: 'Where the bus stops', k: 'description' }, { h: 'Point', html: point },
        { h: 'Runs', v: s => num(s.runs), num: true }, { h: '', html: s => E ? `<button data-stop="${s.id}">Edit</button>` : '' }], { empty: 'No stops yet.' }) +
        '<p class="muted small">A stop\'s name and description never carry a student\'s name or a home address.</p>') +
      card('Tiers', table(tiers, [{ h: 'Tier', k: 'name' }, { h: 'Morning bell', k: 'morning_bell' }, { h: 'Afternoon bell', k: 'afternoon_bell' },
        { h: 'Campuses', v: t => (t.campus_names || []).join(', ') }, { h: 'Note', k: 'note' }, { h: '', html: t => E ? `<button data-tier="${t.id}">Edit</button>` : '' }],
        { empty: 'No tiers yet. A tier is a group of campuses that share bell times.', search: false }) +
        '<p class="muted small">Bell times here are entered by Transportation. Campus bell schedules are not in the system yet, so check them with each campus.</p>');

    retab();
    const routeForm = r => formDialog(r ? 'Edit route' : 'Add a route', [
      { name: 'name', label: 'Name', value: r?.name, required: true },
      { name: 'vehicle', label: 'Vehicle', type: 'select', blank: 'None yet', options: (o.vehicles || []).map(v => ({ value: v.id, label: v.label })), value: r?.vehicle },
      { name: 'driver', label: 'Driver', type: 'select', blank: 'None yet', options: options(o.drivers || []), value: r?.driver },
      { name: 'depot', label: 'Depot', type: 'select', blank: 'None', options: options(o.depots || []), value: r?.depot },
      { name: 'active', label: 'In use', type: 'select', options: ['Yes', 'No'], value: r && !r.active ? 'No' : 'Yes' }], 'Save',
      f => act('tr_save_route', { p_id: r?.id || null, p_name: f.name, p_vehicle: blank(f.vehicle), p_driver: blank(f.driver), p_depot: blank(f.depot), p_active: f.active === 'Yes' }));
    const runForm = (routeId, n) => formDialog(n ? 'Edit run' : 'Add a run', [
      { name: 'name', label: 'Name', value: n?.name, required: true },
      { name: 'direction', label: 'Direction', type: 'select', options: ['To school', 'From school'], value: n?.direction },
      { name: 'campus', label: 'Campus', type: 'select', options: options(o.campuses || []), value: n?.campus, required: true },
      { name: 'tier', label: 'Tier', type: 'select', blank: 'None', options: options(tiers), value: n?.tier, help: 'The campus has to be in the tier.' },
      { name: 'active', label: 'In use', type: 'select', options: ['Yes', 'No'], value: n && !n.active ? 'No' : 'Yes' }], 'Save',
      f => act('tr_save_run', { p_id: n?.id || null, p_route: routeId, p_name: f.name, p_direction: f.direction, p_tier: blank(f.tier), p_campus: f.campus, p_active: f.active === 'Yes' }));
    const stopForm = s => { formDialog(s ? 'Edit stop' : 'Add a stop', [
      { name: 'name', label: 'Name', value: s?.name, required: true, help: 'What drivers and the office call it. Never a student\'s name.' },
      { name: 'description', label: 'Where the bus stops', value: s?.description },
      { name: 'lat', label: 'Latitude', type: 'number', step: 'any', value: s?.lat, help: 'Decimal degrees.' }, { name: 'lng', label: 'Longitude', type: 'number', step: 'any', value: s?.lng },
      { name: 'active', label: 'In use', type: 'select', options: ['Yes', 'No'], value: s && !s.active ? 'No' : 'Yes' }], 'Save',
      f => act('tr_save_stop', { p_id: s?.id || null, p_name: f.name, p_description: blank(f.description), p_lat: blank(f.lat), p_lng: blank(f.lng), p_active: f.active === 'Yes' }));
      const dl = document.querySelector('#dlg'), form = dl?.querySelector('#dlgform'); if (!form) return;      // an address or a corner fills the point in
      form.insertAdjacentHTML('beforebegin', '<p class="findplace"><label>Find the point by an address or a corner <input id="trfind" placeholder="Elm St and 3rd St"></label> <button type="button" id="trfindgo">Find it</button></p>');
      const find = () => RD.findPlace(dl.querySelector('#trfind').value, p => { form.elements.lat.value = p.lat; form.elements.lng.value = p.lng; });
      bind('#trfindgo', 'click', find, dl); dl.querySelector('#trfind').addEventListener('keydown', e => { if (e.key === 'Enter') { e.preventDefault(); find(); } }); };
    const tierForm = t => openDialog(t ? 'Edit tier' : 'Add a tier', `<form class="grid2" id="trtier">
      <label>Name<input name="name" value="${esc(t?.name ?? '')}" required></label><label>Note<input name="note" value="${esc(t?.note ?? '')}"></label>
      <label>Morning bell<input name="morning" type="time" value="${esc(t?.morning_bell ?? '')}"></label><label>Afternoon bell<input name="afternoon" type="time" value="${esc(t?.afternoon_bell ?? '')}"></label>
      <fieldset class="full"><legend>Campuses in this tier</legend>${(o.campuses || []).map(c => `<label><input type="checkbox" name="c" value="${esc(c.id)}" ${(t?.campuses || []).includes(c.id) ? 'checked' : ''}> ${esc(c.name)}</label>`).join(' ')}</fieldset>
      <div class="full formactions"><button type="button" class="ghost" id="trcancel">Cancel</button><button class="primary">Save</button></div></form>`, d => {
      d.querySelector('#trcancel').addEventListener('click', closeDialog);
      d.querySelector('#trtier').addEventListener('submit', e => { e.preventDefault(); const f = new FormData(e.target);
        act('tr_save_tier', { p_id: t?.id || null, p_name: f.get('name'), p_morning: blank(f.get('morning')), p_afternoon: blank(f.get('afternoon')), p_campuses: f.getAll('c'), p_note: blank(f.get('note')) }); });
    });
    // The run's stops: give each stop the run makes its place in the order, and a time.
    const stopsForm = n => { const on = Object.fromEntries((n.stops || []).map((s, i) => [s.stop, { i: i + 1, at: s.at }]));
      openDialog(`Stops of ${n.name}`, `<p class="muted">Number the stops this run makes, in the order the bus makes them. Leave a stop without a number to leave it off.</p>
        <form id="trstops"><div class="tablewrap"><table><thead><tr><th>Order</th><th>Stop</th><th>Time</th></tr></thead><tbody>${stops.filter(s => s.active || on[s.id]).map(s => `<tr>
          <td><input type="number" min="1" name="o:${esc(s.id)}" value="${on[s.id]?.i ?? ''}" aria-label="Order of ${esc(s.name)}"></td><td>${esc(s.name)}</td>
          <td><input type="time" name="t:${esc(s.id)}" value="${esc(on[s.id]?.at ?? '')}" aria-label="Time at ${esc(s.name)}"></td></tr>`).join('')}</tbody></table></div>
        <div class="formactions"><button type="button" class="ghost" id="trcancel">Cancel</button><button class="primary">Save the stops</button></div></form>`, d => {
        d.querySelector('#trcancel').addEventListener('click', closeDialog);
        d.querySelector('#trstops').addEventListener('submit', e => { e.preventDefault(); const f = new FormData(e.target);
          const list = stops.map(s => ({ stop: s.id, n: +f.get('o:' + s.id) || 0, at: f.get('t:' + s.id) || null })).filter(x => x.n > 0).sort((a, b) => a.n - b.n);
          act('tr_set_run_stops', { p_run: n.id, p_stops: list.map(x => ({ stop: x.stop, at: x.at })) }, 'Stops saved'); });
      }); };
    bind('#addroute', 'click', () => routeForm(null)); bind('#addstop', 'click', () => stopForm(null)); bind('#addtier', 'click', () => tierForm(null));
    bind('[data-route]', 'click', (e, el) => routeForm(routeBy[el.dataset.route])); bind('[data-addrun]', 'click', (e, el) => runForm(el.dataset.addrun, null));
    bind('[data-run]', 'click', (e, el) => runForm(runBy[el.dataset.run].route, runBy[el.dataset.run])); bind('[data-rstops]', 'click', (e, el) => stopsForm(runBy[el.dataset.rstops]));
    bind('[data-stop]', 'click', (e, el) => stopForm(stopBy[el.dataset.stop])); bind('[data-tier]', 'click', (e, el) => tierForm(tierBy[el.dataset.tier]));
    bind('[data-board]', 'click', async (e, el) => { const x = await soft(rpc('tr_run', { p_id: el.dataset.board }), null);
      if (!x) { toast('That run could not be opened.', 'bad'); return; }
      openDialog(x.name, `<p>${esc(x.direction)}, ${esc(x.campus_name || '')}. Vehicle ${esc(x.vehicle_number || 'none yet')}${x.seats != null ? `, ${num(x.seats)} seats` : ''}. Driver: ${esc(x.driver_name || 'none yet')}.
        ${num(x.riders)} rider${x.riders === 1 ? '' : 's'} assigned${x.seats != null && x.riders > x.seats ? ' ' + pill('Over its seats', 'bad') : ''}.</p>${x.seats != null && x.riders > x.seats ? rule(x.capacity_rule) : ''}
        ${table(x.stops || [], [{ h: 'Order', k: 'seq' }, { h: 'Time', k: 'at' }, { h: 'Stop', k: 'name' }, { h: 'Where', k: 'description' }, { h: 'Riders boarding', v: s => num(s.riders), num: true }], { empty: 'No stops yet.', search: false })}
        <p class="muted small">This shows how many board at each stop. Which rider boards where opens on the Riders screen, one rider at a time, with a reason.</p>`); });
  },

  async Map() {
    const tab = tabs(['Map', 'Live buses'], mapTab), retab = () => bind('.tabs button', 'click', (e, b) => { mapTab = b.dataset.tab; pages.Map(); });
    if (mapTab === 'Live buses') {                                  // the live code loads only when this tab is opened
      main().innerHTML = head('Map', 'Where each bus is now and how each run of the day stands. No rider and no stop is drawn here; a run\'s stops open one run at a time.') + tab + '<div id="trlivebox"></div>';
      retab(); const L = await import('../transportation-live.js'); await L.draw(document.querySelector('#trlivebox'), pages.Map); return; }
    const [o, hz] = await Promise.all([soft(rpc('tr_map'), null), soft(rpc('tr_hazards'), null)]);
    if (!o) { noAccess('Map', NOT_YOURS); return; }
    const H = hz || {}, pols = H.policies || [], areas = H.areas || [], camps = H.campuses || [], W = H.can_write;
    const polBy = Object.fromEntries(pols.map(x => [x.id, x])), areaBy = Object.fromEntries(areas.map(x => [x.id, x])), campBy = Object.fromEntries(camps.map(x => [x.id, x]));
    const E = o.can_route, stops = o.stops || [], by = Object.fromEntries(stops.map(s => [s.id, s])), without = Number(o.stops_without_point || 0);
    if (!by[mapStop]) mapStop = null;
    main().innerHTML = head('Map', `Depots, stops and runs, with the hazardous areas and the campus points distance is measured to. No rider is on this map: a rider's home and stop open one rider at a time, from ${go('riders', 'Riders')}. ${o.sample ? SAMPLE + ' ' + esc(sampleNote) : ''}`) + tab +
      card('', `<div id="trmap" aria-label="Map of depots, stops, runs, hazardous areas and campus points" style="height:460px;${MAPBOX}"></div>
        <p id="trmapnote" class="muted small" role="status">${esc(o.tiles?.problem || '')}</p>
        <p id="trmapcredit" class="muted small"></p>
        <p class="muted small">${esc(o.line_note || '')}${without ? ` ${num(without)} ${without === 1 ? 'stop has' : 'stops have'} no point yet and ${without === 1 ? 'is' : 'are'} not drawn.` : ''} Everything the map does is also in the lists below.</p>
        <div id="trstop"></div>`) +
      card('Stops', table(stops, [{ h: 'Stop', k: 'name' }, { h: 'Where the bus stops', k: 'description' }, { h: 'Point', html: point },
        { h: 'Riders boarding', v: s => num(s.boarding), num: true }, { h: 'Runs', v: s => num(s.runs), num: true },
        { h: '', html: s => `<button data-show="${s.id}">Show</button>${E ? ` <button data-type="${s.id}">Move by typing</button>` : ''}` }], { empty: 'No stops yet. Add them on Stops and routes.' })) +
      (hz ? card('Hazardous areas', `<p class="muted">An area is drawn from a policy the board adopted. A person enters the policy and its date, a second person confirms it and its areas against the board's record, and only then is a rider's category confirmed on one of its areas. A change to the policy or to any of its areas waits for a second person again. ${READING}</p>
        ${Number(H.to_review) ? `<p class="notice">${num(H.to_review)} confirmed ${Number(H.to_review) === 1 ? 'rider rests' : 'riders rest'} on an area that cannot be confirmed on today, or on no chosen area. Open each on ${go('riders', 'Riders')} and record the category again.</p>` : ''}
        ${table(pols, [{ h: 'Policy', k: 'title' }, { h: 'Adopted', v: x => day(x.adopted_on) }, { h: 'Where it is kept', k: 'kept_at' },
          { h: 'State', html: x => `${pill(x.state, x.state === 'Confirmed' ? 'ok' : 'warn')}${x.ended_on ? ` ${pill('Ended ' + day(x.ended_on))}` : ''}
            <div class="muted small">Entered by ${esc(x.recorded_by || '')}${x.confirmed_by ? `, confirmed by ${esc(x.confirmed_by)}` : ''}.</div>` },
          { h: 'Areas', v: x => num(x.areas), num: true },
          { h: '', html: x => [W ? `<button data-pol="${x.id}">Change</button>` : '', H.can_confirm && x.state !== 'Confirmed' && !x.mine ? `<button data-polok="${x.id}">Confirm</button>` : '',
            W ? `<button data-polend="${x.id}">${x.ended_on ? 'Take the end date off' : 'End'}</button>` : ''].join(' ') }],
          { empty: 'No policy is on record. Until one is entered and confirmed, no rider is confirmed in the Hazardous area category.', search: false })}
        ${table(areas, [{ h: 'Area', html: x => `${esc(x.name)}${x.active ? '' : ' ' + pill('Out of use')}` }, { h: 'Kind', k: 'kind' }, { h: 'What the board said makes it so', k: 'conditions' }, { h: 'Policy', k: 'policy_title' },
          { h: 'Today', html: x => x.counts ? pill('Confirmed, in use', 'ok') : `${pill('Not confirmed today', 'warn')}<div class="muted small">${esc(x.why_not || '')}</div>` },
          { h: 'Riders', v: x => num(x.riders), num: true },
          { h: '', html: x => W ? `<button data-area="${x.id}">Change</button> <button data-areaoff="${x.id}">${x.active ? 'Take out of use' : 'Put back in use'}</button>` : '' }],
          { empty: 'No area yet.', search: false })}
        ${W ? `<div class="formactions"><button id="trpol">Add a policy</button>${pols.length ? '<button id="trarea">Add an area</button>' : ''}</div>` : ''}
        ${(H.rules || []).map(rule).join('')}`) +
      card('Where distance is measured to', `<p class="muted">The built-in estimate runs from a rider's home point to one point at the campus. Transportation can set the landmark it measures to, so every distance is measured to the same place. Where none is set, the point on the campus's own record is used. Each change is kept in the audit log with the point and who made it, because moving it changes every estimate for that campus.</p>
        ${table(camps, [{ h: 'Campus', k: 'name' }, { h: 'Point', html: point }, { h: 'Landmark', html: x => x.landmark ? esc(x.landmark) : '<span class="muted">None set</span>' },
          { h: 'From', html: x => x.source ? `${esc(x.source === 'Transportation' ? 'Set by Transportation' : 'The campus\'s own record')}${x.set_by ? `<div class="muted small">${esc(x.set_by)}, ${esc(day(x.set_at))}</div>` : ''}` : pill('No point', 'warn') },
          { h: '', html: x => H.can_route ? `<button data-camp="${x.id}">Set</button>` : '' }], { empty: 'No campus is on record.', search: false })}`) : '') +
      '<div id="trmaps"></div>' +
      card('Recent changes', table(o.history || [], [{ h: 'Change', html: h => `${esc(h.label)}${h.undone ? ' ' + pill('Undone') : ''}` }, { h: 'By', k: 'by' }, { h: 'When', v: h => when(h.at) },
        { h: '', html: h => h.can_undo ? `<button data-undo="${h.id}">Undo</button>` : '' }], { empty: 'No changes yet.', search: false }) +
        '<p class="muted small">Every move of a stop and every change to a run\'s stops is kept here, with who made it. Undo puts it back as it was, and the undo is kept too. A change is undone only while the stop or run is still as that change left it.</p>');

    retab(); RD.maps(document.querySelector('#trmaps'));
    let map = null, pin = null;   // pin: where the dragged pin sits now, not saved until the person says so
    const say = t => { const n = document.querySelector('#trmapnote'); if (n && t) n.textContent = t; };
    const typed = s => formDialog(`Move ${s.name}`, [
      { name: 'lat', label: 'Latitude', type: 'number', step: 'any', value: s.lat, required: true, help: 'Decimal degrees.' },
      { name: 'lng', label: 'Longitude', type: 'number', step: 'any', value: s.lng, required: true }], 'Save',
      f => act('tr_move_stop', { p_stop: s.id, p_lat: Number(f.lat), p_lng: Number(f.lng) }, 'Moved'),
      `${Number(s.boarding) ? `${num(s.boarding)} ${Number(s.boarding) === 1 ? 'rider boards' : 'riders board'} here, so this moves where they wait. ` : ''}The move is kept in Recent changes and can be undone.`);
    const panel = () => { const el = document.querySelector('#trstop'), s = by[mapStop]; if (!el) return;
      const boards = s && Number(s.boarding) ? `${num(s.boarding)} ${Number(s.boarding) === 1 ? 'rider boards' : 'riders board'} here` : 'No rider boards here';
      el.innerHTML = !s ? `<p class="muted">Pick a stop on the map or in the list${E ? ' to see it or move it' : ''}.</p>`
        : pin ? `<p><b>Moving ${esc(s.name)}.</b> Drag the pin to where the bus stops, then save. ${Number(s.boarding) ? esc(boards) + ', so this moves where they wait. ' : ''}The pin is at <span id="trpin">${esc(pin.lat)}, ${esc(pin.lng)}</span>.</p>
            <div class="formactions"><button id="trcancel">Cancel</button><button id="trsave" class="primary">Save this place</button></div>`
        : `<p><b>${esc(s.name)}.</b> ${s.description ? esc(s.description) + '. ' : ''}${esc(boards)}, on ${num(s.runs)} ${Number(s.runs) === 1 ? 'run' : 'runs'}. Point: ${point(s)}.</p>
            ${E ? `<div class="formactions">${map ? '<button id="trmove" class="primary">Move this stop on the map</button>' : ''}<button id="trtype">Move by typing a point</button></div>` : ''}`;
      el.querySelector('#trmove')?.addEventListener('click', () => map.move(s.id));
      el.querySelector('#trtype')?.addEventListener('click', () => typed(s));
      el.querySelector('#trcancel')?.addEventListener('click', () => { map.cancel(); pin = null; panel(); });
      el.querySelector('#trsave')?.addEventListener('click', () => act('tr_move_stop', { p_stop: s.id, p_lat: pin.lat, p_lng: pin.lng }, 'Moved')); };
    const pick = id => { if (pin) return; mapStop = id; if (map) map.select(id); panel(); };
    panel();
    bind('[data-show]', 'click', (e, el) => { pick(el.dataset.show); document.querySelector('#trmap')?.scrollIntoView({ block: 'nearest' }); });
    bind('[data-type]', 'click', (e, el) => typed(by[el.dataset.type]));
    bind('[data-undo]', 'click', (e, el) => act('tr_undo', { p_version: el.dataset.undo }, 'Undone'));

    // Hazardous areas (0240). A policy is entered by one person and confirmed by another; an area is typed as its corners.
    const polForm = x => formDialog(x ? 'Change the policy' : 'Add a hazardous-area policy', [
      { name: 'title', label: 'Title of the policy', value: x?.title, required: true, full: true },
      { name: 'adopted', label: 'Date the board adopted it', type: 'date', value: x?.adopted_on, required: true },
      { name: 'kept', label: 'Where the adopted document is kept', value: x?.kept_at, required: true, help: 'The meeting and agenda item, or the policy code.' }], 'Save',
      f => act('tr_save_hazard_policy', { p_id: x?.id || null, p_title: f.title, p_adopted_on: f.adopted, p_kept_at: f.kept }, 'Saved. It waits for a second person to confirm it against the board\'s record.'),
      x ? 'A change sends the policy back to wait for a second person. Until it is confirmed again, no rider is confirmed on its areas.' : 'Enter it as the board adopted it. A Manager or above who did not enter it confirms it.');
    const areaForm = x => formDialog(x ? 'Change the area' : 'Add a hazardous area', [
      { name: 'policy', label: 'Policy that names it', type: 'select', options: options(pols, p => p.title), value: x?.policy, required: true },
      { name: 'name', label: 'Name of the area', value: x?.name, required: true },
      { name: 'kind', label: 'Kind', type: 'select', options: H.kinds || [], value: x?.kind, required: true },
      { name: 'conditions', label: 'What the board said makes it so', type: 'textarea', value: x?.conditions, required: true, full: true },
      { name: 'corners', label: 'Corners of the area', type: 'textarea', value: cornersText(x?.shape), required: true, full: true,
        help: 'One corner to a line, latitude then longitude, in order around the area. At least three. Example: 29.6012, -95.6205' }], 'Save',
      f => { const c = corners(f.corners); if (!c.ok) { toast(c.problem, 'bad'); return null; }
        return act('tr_save_hazard_area', { p_id: x?.id || null, p_policy: f.policy, p_name: f.name, p_kind: f.kind, p_conditions: f.conditions, p_shape: c.shape }, 'Saved'); },
      'The area is drawn on the map from its corners. Drawing it by clicking on the map is not built yet. Adding or changing an area sends its policy back to wait for a second person, because the areas are part of what that person confirmed.');
    bind('#trpol', 'click', () => polForm(null));
    bind('#trarea', 'click', () => areaForm(null));
    bind('[data-pol]', 'click', (e, el) => polForm(polBy[el.dataset.pol]));
    bind('[data-area]', 'click', (e, el) => areaForm(areaBy[el.dataset.area]));
    bind('[data-polok]', 'click', (e, el) => { const x = polBy[el.dataset.polok];
      formDialog('Confirm the policy', [], 'Confirm', () => act('tr_confirm_hazard_policy', { p_id: x.id }, 'Confirmed'),
        `You are saying you checked "${esc(x.title)}", adopted ${esc(day(x.adopted_on))}, and its ${num(x.areas)} ${Number(x.areas) === 1 ? 'area' : 'areas'} in use as listed and drawn here, against the board's record (${esc(x.kept_at)}). Your name goes on it.`); });
    bind('[data-polend]', 'click', (e, el) => { const x = polBy[el.dataset.polend];
      if (x.ended_on) { act('tr_end_hazard_policy', { p_id: x.id, p_ended_on: null }, 'The end date is off. The policy waits for a second person again.'); return; }
      formDialog('End the policy', [{ name: 'on', label: 'Last day it is in effect', type: 'date', required: true }], 'End it',
        f => act('tr_end_hazard_policy', { p_id: x.id, p_ended_on: f.on }, 'Ended'), 'After that day no rider is confirmed on its areas. Riders already confirmed are counted to look at again. Taking the end date off later waits for a second person.'); });
    bind('[data-areaoff]', 'click', (e, el) => { const x = areaBy[el.dataset.areaoff];
      act('tr_retire_hazard_area', { p_id: x.id, p_active: !x.active }, x.active ? 'Out of use' : 'Back in use'); });
    bind('[data-camp]', 'click', (e, el) => { const x = campBy[el.dataset.camp], set = x.source === 'Transportation';
      formDialog(`Where ${x.name} is measured to`, [
        { name: 'lat', label: 'Latitude', type: 'number', step: 'any', value: set ? x.lat : '', help: 'Decimal degrees. Leave both blank to use the point on the campus\'s own record.' },
        { name: 'lng', label: 'Longitude', type: 'number', step: 'any', value: set ? x.lng : '' },
        { name: 'landmark', label: 'The landmark the point stands for', value: x.landmark, full: true, help: 'For example: the flagpole at the front door.' }], 'Save',
        f => act('tr_set_campus_point', { p_campus: x.id, p_lat: blank(f.lat) == null ? null : Number(f.lat), p_lng: blank(f.lng) == null ? null : Number(f.lng), p_landmark: blank(f.landmark) }, 'Saved'),
        'Every estimate for this campus is worked out to this point from now on. Distances already on record do not change.'); });

    const box = document.querySelector('#trmap');
    const credit = t => { const n = document.querySelector('#trmapcredit'); if (n) n.textContent = t ? `Map background: ${t}` : ''; };
    // Whatever goes wrong in the map, the lists below stay: a failed drawing is a note, never the whole screen.
    const m = await draw(box, { ...o, areas, campuses: camps }, { key: 'transportation', selected: mapStop, onPick: pick, onNote: say, onCredit: credit,
      onDrag: p => { const first = !pin; pin = p; if (first) panel(); else { const el = document.querySelector('#trpin'); if (el) el.textContent = `${p.lat}, ${p.lng}`; } } })
      .catch(() => ({ ok: false, note: 'The map did not load. Everything below still works without it.' }));
    if (m.ok) { map = m; if (mapStop) map.select(mapStop); panel(); } else if (box.isConnected) { box.remove(); say(m.note); }
  },

  async Drivers() {
    const o = await soft(rpc('tr_drivers'), null);
    if (!o) { noAccess('Drivers', NOT_YOURS); return; }
    const hr = stackOn('hr'), E = o.can_drivers, by = Object.fromEntries((o.drivers || []).map(d => [d.id, d]));
    const cov = await soft(rpc('tr_coverage', { p_day: coverDay }), null);
    const req = (o.required || []).map(r => esc(r.name)).join(', ');
    const covRows = cov ? (cov.routes || []) : [], rBy = Object.fromEntries(covRows.map(r => [r.id, r]));
    main().innerHTML = head('Drivers', `A driver is a person in the Transportation department. ${hr ? 'The name and the credentials come from Human Resource; nothing is copied and no number is shown.' : 'Record what each one holds and when it runs out. Never write a licence number here.'} ${o.sample ? SAMPLE + ' ' + esc(sampleNote) : ''}`,
      E ? '<button id="adddriver" class="primary">Name a driver</button>' : '') +
      card('Drivers', `<p class="muted small">${req ? `A driver needs: ${req}. A driver missing one, or holding one that has expired, is not put on a route or a day's coverage. The district names these in Settings.` : `No credential is named in Settings, so nobody is checked. ${hr ? 'Name the Human Resource credentials a driver needs there.' : 'Record what each driver holds first, then name the ones a driver must have in Settings.'}`}</p>` +
        table(o.drivers || [], [{ h: 'Driver', k: 'name' }, { h: 'Depot', k: 'depot_name' }, { h: 'Route', html: d => d.route ? esc(d.route) : '<span class="muted">None</span>' },
        { h: 'May drive today', html: d => F.checkCell(d.check) }, { h: 'Background check', html: d => F.clearedCell(d.check) },
        { h: 'Status', html: d => pill(d.status, d.status === 'Active' ? 'ok' : '') }, { h: 'Note', k: 'note' }, { h: '', html: d => E ? `<button data-driver="${d.id}">Edit</button>${hr ? '' : ` <button data-cred="${d.id}">Credential</button>`}` : '' }],
        { empty: 'No drivers named yet.' })) +
      (cov ? card('Who drives each route', `<p class="muted small">${hr ? 'From Human Resource\'s absences: a driver who is off leaves the route to cover. Why a driver is off is not shown here.' : 'Name a cover driver for a day when someone is off. Nothing here knows who is absent.'}</p>
        <label class="small">Day <input type="date" id="coverday" value="${esc(cov.day)}"></label>${cov.school_day ? '' : ' ' + pill('Not a school day')}` +
        table(covRows, [{ h: 'Route', k: 'name' }, { h: 'Driver', html: r => r.driver_name ? esc(r.driver_name) : '<span class="muted">None</span>' }, { h: 'That day', html: F.coverState },
          { h: '', html: r => cov.can_cover ? (F.hasCover(r) ? (F.needsCover(r) ? `<button data-cover="${r.id}">Cover</button> ` : '') + `<button data-uncover="${r.id}">Remove cover</button>` : F.needsCover(r) ? `<button data-cover="${r.id}">Cover</button>` : '') : '' }],
          { empty: 'No routes in use.', search: false })) : '') +
      card('What was read about drivers', `<p class="muted">Licences, certificates, physicals and record checks stay in Human Resource. This screen reads whether each credential the district names is on file and in date, and whether a background check is on file as cleared. It does not say a driver meets the law. ${READING}</p>` +
        (o.rules || []).map(rule).join(''));
    bind('[data-cred]', 'click', (e, el) => { const d = by[el.dataset.cred]; formDialog(`What ${d.name} holds`, [{ name: 'c', label: 'Credential', required: true, full: true, placeholder: 'School bus certificate' },
      { name: 'e', label: 'Expires', type: 'date' }, { name: 'i', label: 'Issued', type: 'date' }], 'Save',
      f => act('tr_save_driver_credential', { p_driver: d.id, p_credential: f.c, p_expires: f.e || null, p_issued: f.i || null }, 'On file'), 'The name and the dates only. Never the number.'); });
    bind('#coverday', 'change', (e, el) => { coverDay = el.value || null; pages.Drivers(); });
    bind('[data-cover]', 'click', (e, el) => { const r = rBy[el.dataset.cover], opts = F.coverCandidates(cov, r);
      if (!opts.length) { toast('No driver is ready and free that day. A driver with a route of their own needs that route covered first.', 'bad'); return; }
      formDialog(`Cover ${r.name} on ${day(cov.day)}`, [
        { name: 'driver', label: 'Driver', type: 'select', options: opts, required: true },
        { name: 'note', label: 'Note', full: true, help: 'Nothing about why a driver is off goes here.' }], 'Cover the route',
        f => act('tr_cover_route', { p_route: r.id, p_day: cov.day, p_driver: f.driver, p_note: blank(f.note) }, 'Route covered'),
        'Only drivers who are ready and not off that day are listed.'); });
    bind('[data-uncover]', 'click', (e, el) => act('tr_cover_route', { p_route: el.dataset.uncover, p_day: cov.day, p_driver: null }, 'Cover removed'));
    bind('#adddriver', 'click', () => { if (!(o.people || []).length) { toast('Everyone in the Transportation department is already a driver. Human Resource adds a person to the department first.', 'bad'); return; }
      formDialog('Name a driver', [
        { name: 'person', label: 'Person', type: 'select', options: (o.people || []).map(p => ({ value: p.id, label: p.name + (p.title ? ', ' + p.title : '') })), required: true },
        { name: 'depot', label: 'Depot', type: 'select', blank: 'None', options: options(o.depots || []) }], 'Name as a driver',
        f => act('tr_save_driver', { p_id: null, p_person: f.person, p_depot: blank(f.depot) }, 'Driver named'), 'Only people who work in the Transportation department are listed.'); });
    bind('[data-driver]', 'click', (e, el) => { const d = by[el.dataset.driver];
      formDialog(`Edit ${d.name}`, [
        { name: 'depot', label: 'Depot', type: 'select', blank: 'None', options: options(o.depots || []), value: d.depot },
        { name: 'status', label: 'Status', type: 'select', options: ['Active', 'Inactive'], value: d.status },
        { name: 'note', label: 'Note', type: 'textarea', value: d.note, full: true, help: 'Nothing about health or credentials goes here.' }], 'Save',
        f => act('tr_save_driver', { p_id: d.id, p_person: d.person, p_depot: blank(f.depot), p_status: f.status, p_note: blank(f.note) })); });
  },

  async Trips() {
    const o = await soft(rpc('tr_trips'), null);
    if (!o) { main().innerHTML = head('Trips', 'Trips are for district staff. Sign in with your staff account.'); return; }
    const can = o.can || {}, g = T.groups(o.trips || []), byId = Object.fromEntries((o.trips || []).map(t => [t.id, t]));
    const rates = can.office ? await soft(rpc('tr_trip_rates'), null) : null;
    const cols = [{ h: 'Trip', html: t => `<b>${esc(t.purpose)}</b><div class="muted small">${esc(t.id)}, ${esc(t.kind)}${t.sample ? ' ' + SAMPLE : ''}</div>` },
      { h: 'Where', k: 'destination' }, { h: 'When', v: T.tripWhen }, { h: 'From', k: 'campus_name' }, { h: 'Who is going', v: T.riders },
      { h: 'Status', html: t => T.statusPill(t.status) + (t.status === 'Requested' ? `<div class="muted small">${t.seated ? 'Buses on it; waiting for approval' : 'Waiting for a bus'}</div>` : '') },
      { h: 'Cost', v: t => T.money(t.actual_cost ?? t.estimate) }, { h: '', html: t => `<button data-trip="${esc(t.id)}">Open</button>` }];
    main().innerHTML = head('Trips', esc(T.tripsSays(o)), '<button id="asktrip" class="primary">Ask for a bus</button>') +
      card('Waiting', table(g.waiting, cols, { empty: 'No trip is waiting.' })) +
      card('Approved', table(g.ahead, cols, { empty: 'No approved trip is ahead.', search: false })) +
      card('Earlier, denied or cancelled', table(g.earlier, cols, { empty: 'None yet.' })) +
      (rates ? card('What a trip costs', `<p class="muted small">A trip's estimate counts each vehicle at the round-trip miles and the rate per mile, and a driver for each vehicle for the hours the trip is out at the rate per driver hour, from the rates in force on the trip day. Trip costs are kept apart from home-to-school transportation. Nothing is set aside in a budget: Finance hears each approved, cancelled and completed trip.</p>` +
        table(T.rateRows(rates.rates), [{ h: 'Rate', k: 'kind' }, { h: 'Amount', k: 'amount_text' }, { h: 'From', k: 'from' }, { h: 'Confirmed by', k: 'confirmed_by' }, { h: 'Note', k: 'note' }],
          { empty: 'No rates yet. Until a manager sets them, trips have no estimate.', search: false }) +
        (rates.can_set ? '<p><button id="setrate">Set a rate</button></p>' : '')) : '');
    bind('#asktrip', 'click', () => formDialog('Ask for a bus for a trip', T.requestFields(o), 'Send to Transportation',
      f => act('tr_request_trip', { p_fields: T.requestFrom(f) }, r => `Sent. ${r.id} waits for a bus.`),
      'Transportation puts a bus and a driver on it, then your supervisor or principal approves it. You can also ask the assistant: "I need a bus for a field trip".'));
    bind('#setrate', 'click', () => formDialog('Set a trip rate', [
      { name: 'kind', label: 'Rate', type: 'select', options: ['Per mile', 'Driver per hour'] }, { name: 'amount', label: 'Amount in dollars', type: 'number', step: '0.01', min: 0, required: true },
      { name: 'starts', label: 'From', type: 'date', required: true }, { name: 'note', label: 'Note', full: true, help: 'Where the rate comes from, such as the board\'s fee schedule.' }], 'Save',
      f => act('tr_save_trip_rate', { p_kind: f.kind, p_amount: +f.amount, p_starts_on: f.starts, p_note: blank(f.note) }, 'Rate saved')));
    bind('[data-trip]', 'click', (e, el) => openTrip(byId[el.dataset.trip].id));
  },

  async Fleet() {
    const o = await soft(rpc('tr_fleet'), null);
    if (!o) { noAccess('Fleet', NOT_YOURS); return; }
    const E = o.can_fleet, vBy = Object.fromEntries((o.vehicles || []).map(v => [v.id, v])), dBy = Object.fromEntries((o.depots || []).map(d => [d.id, d]));
    main().innerHTML = head('Fleet', `The vehicles that carry students, and where they are kept. ${o.sample ? SAMPLE + ' ' + esc(sampleNote) : ''}`,
      E ? '<button id="addvehicle" class="primary">Add a vehicle</button> <button id="adddepot">Add a depot</button>' : '') +
      card('Vehicles', table(o.vehicles || [], [{ h: 'Number', k: 'number' }, { h: 'Kind', k: 'kind' }, { h: 'Seats', v: v => num(v.capacity), num: true },
        { h: 'Wheelchair positions', v: v => num(v.wheelchair_positions), num: true }, { h: 'Three-point belts', html: v => belts(v.three_point_belts) }, { h: 'Model year', k: 'model_year' },
        { h: 'Depot', k: 'depot_name' }, { h: 'Route', html: v => v.route ? esc(v.route) : '<span class="muted">None</span>' },
        { h: 'Status', html: v => pill(v.status, v.status === 'In service' ? 'ok' : v.status === 'Out of service' ? 'warn' : '') },
        { h: 'Odometer', html: F.odometerCell }, { h: 'Fuel this school year', v: v => Number(v.gallons_this_year) ? num(v.gallons_this_year) + ' gal' : '', num: true },
        { h: 'Inspections today', html: F.todayCell },
        { h: '', html: v => E ? `<button data-vehicle="${v.id}">Edit</button> <button data-reading="${v.id}">Reading</button> <button data-inspect="${v.id}">Inspect</button>` : '' }],
        { empty: 'No vehicles yet. Add one, or load a sheet on Import.' }) +
        `<p class="muted small">${READING}</p>${rule(o.rule)}${rule(o.kinds_rule)}${rule(o.records_rule)}`) +
      card('Failed inspections, last 30 days', table((o.failed || []).map(F.failedRow), [{ h: 'Day', v: f => day(f.day) }, { h: 'Bus', k: 'number' }, { h: 'Inspection', k: 'kind' },
        { h: 'What failed', html: f => esc(f.what) + (f.critical ? ' ' + pill('Took the bus out of service', 'bad') : '') }, { h: 'By', k: 'by' }, { h: 'Repair in Work Order', k: 'repair' }],
        { empty: 'No failed inspections in the last 30 days.', search: false })) +
      card('Inspection checklist', `<p class="muted small">The district's own checklist. A driver answers every item before and after each day's driving, in the App. A failed item opens a repair in Work Order; a failed item marked critical takes the bus out of service until a person puts it back. No inspection rule was read for this checklist, and it does not say a bus is safe.</p>` +
        table(o.checklist || [], [{ h: 'Inspection', k: 'kind' }, { h: 'Item', html: i => esc(i.label) + (i.active ? '' : ' ' + pill('Not in use')) },
          { h: 'Critical', html: i => i.critical ? pill('Takes the bus out of service', 'warn') : '' }, { h: 'Order', v: i => num(i.sort), num: true },
          { h: '', html: i => E ? `<button data-item="${i.id}">Edit</button>` : '' }], { empty: 'No checklist yet. Until there is one, no inspection waits for a driver.', search: false }) +
        (E ? '<p><button id="additem">Add an item</button></p>' : '')) +
      card('Depots', table(o.depots || [], [{ h: 'Depot', html: d => `${esc(d.name)}${d.active ? '' : ' ' + pill('Not in use')}` }, { h: 'Address', k: 'address' }, { h: 'Point', html: point },
        { h: 'Vehicles', v: d => num(d.vehicles), num: true }, { h: '', html: d => E ? `<button data-depot="${d.id}">Edit</button>` : '' }], { empty: 'No depots yet.', search: false }));
    const vehicleForm = v => formDialog(v ? `Edit vehicle ${v.number}` : 'Add a vehicle', [
      { name: 'number', label: 'Number', value: v?.number, required: true }, { name: 'kind', label: 'Kind', type: 'select', options: o.kinds || [], value: v?.kind || 'School bus' },
      { name: 'capacity', label: 'Seats', type: 'number', min: 1, value: v?.capacity, required: true, help: 'Passengers the maker designed it for.' },
      { name: 'wheelchair_positions', label: 'Wheelchair positions', type: 'number', min: 0, value: v?.wheelchair_positions ?? 0 },
      { name: 'three_point_belts', label: 'Three-point seat belts', type: 'select', blank: 'Not recorded', options: [{ value: 'yes', label: 'Yes' }, { value: 'no', label: 'No' }],
        value: v?.three_point_belts === true ? 'yes' : v?.three_point_belts === false ? 'no' : '', help: 'Leave it as not recorded when you do not know.' },
      { name: 'model_year', label: 'Model year', type: 'number', value: v?.model_year }, { name: 'make', label: 'Make', value: v?.make }, { name: 'plate', label: 'Plate', value: v?.plate },
      { name: 'depot', label: 'Depot', type: 'select', blank: 'None', options: options(o.depots || []), value: v?.depot },
      { name: 'status', label: 'Status', type: 'select', options: ['In service', 'Out of service', 'Retired'], value: v?.status || 'In service' },
      { name: 'note', label: 'Note', type: 'textarea', value: v?.note, full: true }], 'Save', f => act('tr_save_vehicle', { p_id: v?.id || null, p_fields: f }));
    const depotForm = d => formDialog(d ? 'Edit depot' : 'Add a depot', [
      { name: 'name', label: 'Name', value: d?.name, required: true }, { name: 'address', label: 'Address', value: d?.address },
      { name: 'lat', label: 'Latitude', type: 'number', step: 'any', value: d?.lat, help: 'Decimal degrees.' }, { name: 'lng', label: 'Longitude', type: 'number', step: 'any', value: d?.lng },
      { name: 'active', label: 'In use', type: 'select', options: ['Yes', 'No'], value: d && !d.active ? 'No' : 'Yes' }], 'Save',
      f => act('tr_save_depot', { p_id: d?.id || null, p_name: f.name, p_address: blank(f.address), p_lat: blank(f.lat), p_lng: blank(f.lng), p_active: f.active === 'Yes' }));
    const itemForm = i => formDialog(i ? 'Edit checklist item' : 'Add a checklist item', [
      { name: 'kind', label: 'Inspection', type: 'select', options: ['Pre-trip', 'Post-trip'], value: i?.kind || 'Pre-trip' },
      { name: 'label', label: 'What is checked', value: i?.label, required: true, full: true },
      { name: 'critical', label: 'If it fails', type: 'select', options: [{ value: 'no', label: 'Open a repair' }, { value: 'yes', label: 'Open a repair and take the bus out of service' }], value: i?.critical ? 'yes' : 'no' },
      { name: 'sort', label: 'Order', type: 'number', value: i?.sort ?? 100 },
      { name: 'active', label: 'In use', type: 'select', options: ['Yes', 'No'], value: i && !i.active ? 'No' : 'Yes' }], 'Save',
      f => act('tr_save_inspection_item', { p_id: i?.id || null, p_kind: f.kind, p_label: f.label, p_critical: f.critical === 'yes', p_sort: blank(f.sort), p_active: f.active === 'Yes' }));
    const readingForm = v => formDialog(`Reading for bus ${v.number}`, [
      { name: 'odometer', label: 'Odometer', type: 'number', min: 0, help: v.odometer != null ? `Last read ${num(v.odometer)}.` : 'No reading yet.' },
      { name: 'gallons', label: 'Fuel put in (gallons)', type: 'number', step: '0.1', min: 0 },
      { name: 'note', label: 'Note', full: true, help: 'Needed when the odometer reads less than the last reading, such as when it was replaced.' }], 'Save',
      f => act('tr_record_reading', { p_vehicle: v.id, p_odometer: blank(f.odometer), p_gallons: blank(f.gallons), p_note: blank(f.note) }, 'Reading saved'));
    bind('#addvehicle', 'click', () => vehicleForm(null)); bind('#adddepot', 'click', () => depotForm(null)); bind('#additem', 'click', () => itemForm(null));
    const iBy = Object.fromEntries((o.checklist || []).map(i => [i.id, i]));
    bind('[data-item]', 'click', (e, el) => itemForm(iBy[el.dataset.item])); bind('[data-reading]', 'click', (e, el) => readingForm(vBy[el.dataset.reading]));
    bind('[data-inspect]', 'click', (e, el) => { const v = vBy[el.dataset.inspect], next = (v.today || {})['Pre-trip'] ? 'Post-trip' : 'Pre-trip';
      inspect(v.id, v.number, next, (o.checklist || []).filter(i => i.kind === next && i.active)); });
    bind('[data-vehicle]', 'click', (e, el) => vehicleForm(vBy[el.dataset.vehicle])); bind('[data-depot]', 'click', (e, el) => depotForm(dBy[el.dataset.depot]));
  },

  async 'My bus'() {
    const d = await soft(rpc('tr_my_bus'), null);
    if (!d || d.allowed === false) { main().innerHTML = head('My bus', 'My bus is for a driver or aide named in Transportation. The office names drivers on the Drivers screen and aides on Special transportation.'); return; }
    const list = d.checklist || {}, inc = await soft(rpc('tr_incidents'), {});
    main().innerHTML = head('My bus', esc(S.myBusLine(d) || F.myBusSays(d)), '<button id="myinc">Report an incident</button>') +
      (d.runs || []).map(n => card(n.name, `<p>${num(n.riders)} rider${n.riders === 1 ? '' : 's'} today.${n.needs ? ` ${num(n.needs)} with needs from a plan.` : ''}</p>
        <p>${n.needs ? `<button class="primary" data-needs="${n.id}" data-name="${esc(n.name)}">What riders need</button> ` : ''}<button data-runinc="${n.id}">Report an incident</button> <button data-drill="${n.id}" data-name="${esc(n.name)}">Record a drill</button></p>`, n.as_aide ? pill('Aide') : '')).join('') +
      (d.buses || []).map(b => { const next = F.nextInspection(b, list);
        return card(`Bus ${esc(b.number)}`, `<p>${esc(b.route_name)}${b.covering ? ' ' + pill('Covering') : ''}${b.status !== 'In service' ? ' ' + pill(b.status, 'warn') : ''}</p>
          <p>${F.doneCell(b, 'Pre-trip')} ${F.doneCell(b, 'Post-trip')}</p>
          <p class="muted small">${b.odometer != null ? `Last odometer reading ${num(b.odometer)}.` : 'No odometer reading yet.'}</p>
          <p>${next ? `<button class="primary" data-inspect="${b.vehicle}" data-kind="${next}" data-number="${esc(b.number)}">Do the ${next.toLowerCase()}</button> ` : ''}<button data-fuel="${b.vehicle}" data-number="${esc(b.number)}">Fuel or odometer</button></p>`); }).join('');
    bind('[data-inspect]', 'click', (e, el) => inspect(el.dataset.inspect, el.dataset.number, el.dataset.kind, list[el.dataset.kind] || []));
    bind('[data-fuel]', 'click', (e, el) => formDialog(`Bus ${el.dataset.number}`, [
      { name: 'odometer', label: 'Odometer', type: 'number', min: 0 }, { name: 'gallons', label: 'Fuel put in (gallons)', type: 'number', step: '0.1', min: 0 }], 'Save',
      f => act('tr_record_reading', { p_vehicle: el.dataset.fuel, p_odometer: blank(f.odometer), p_gallons: blank(f.gallons) }, 'Saved')));
    bind('#myinc', 'click', () => reportIncident(inc));
    bind('[data-runinc]', 'click', (e, el) => reportIncident(inc, { run: el.dataset.runinc }));
    bind('[data-drill]', 'click', (e, el) => formDialog(`Drill on ${el.dataset.name}`, S.drillFields([{ id: el.dataset.drill, name: el.dataset.name }]), 'Save',
      f => act('tr_record_drill', { p_day: f.day, p_run: f.run, p_riders: +f.riders, p_note: blank(f.note) }, 'Drill recorded')));
    bind('[data-needs]', 'click', async (e, el) => {
      let x; try { x = await rpc('tr_my_run_needs', { p_run: el.dataset.needs }); } catch (er) { toast(er.message, 'bad'); return; }
      const by = Object.fromEntries((x.riders || []).map(r => [r.rider, r]));
      openDialog(`What riders need on ${el.dataset.name}`, `<p class="muted small">Opening this is on record. Keep it to yourself and the people on the bus.</p>` +
        table(x.riders || [], [{ h: 'Rider', k: 'name' }, { h: 'The ride needs', v: r => S.needText(r) },
          { h: '', html: r => r.has_note ? `<button data-note="${r.rider}">Open the note</button>` : '' }], { empty: 'No rider on this run has needs from a plan today.', search: false }), dl =>
        dl.querySelectorAll('[data-note]').forEach(b => b.addEventListener('click', () => why('Open the note', null, async reason => {
          try { const n = await rpc('tr_need_reveal', { p_rider: b.dataset.note, p_reason: reason });
            openDialog(by[b.dataset.note].name || 'Note', `<p class="muted">Opened for: ${esc(reason)}. This opening is on record.</p><p>${esc(n.note || 'No note.')}</p>`); }
          catch (er) { toast(er.message, 'bad'); } }))));
    });
  },

  async 'Special transportation'() {
    const [o, hm, dr] = await Promise.all([soft(rpc('tr_special'), null), soft(rpc('tr_homes'), null), soft(rpc('tr_drills'), {})]);
    const big = Number(hm?.riders || 0) > RD.BIG, rd = big ? {} : await soft(rpc('tr_riders'), {});
    if (!o) { noAccess('Special transportation', NOT_YOURS); return; }
    const byR = Object.fromEntries((o.riders || []).map(r => [r.rider, r])), enrolled = x => (x.riders || []).filter(r => r.enrolled), allR = enrolled(rd);
    main().innerHTML = head('Special transportation', esc(S.specialSays()), '<button id="addneed" class="primary">Record what a plan requires</button>') +
      card('Riders with needs from a plan', table(o.riders || [], [{ h: 'Rider', html: r => esc(r.name || 'Name not shared') + (r.sample ? ' ' + SAMPLE : '') }, { h: 'Campus', k: 'campus_name' }, { h: 'Since', v: r => day(r.since) },
        { h: 'Runs today', v: r => (r.runs || []).join(', ') || 'Not on a run' }, { h: '', html: r => `<button data-need="${r.rider}">Open</button>` }],
        { empty: 'No rider has needs recorded from a plan.' })) +
      (o.runs || []).map(n => card(`${n.name}`, `<p class="muted small">${esc(n.route || '')}${n.bus ? `, bus ${esc(n.bus)}` : ', no bus'}</p>${checks(S.runChecks(n))}`)).join('') +
      card('Aides', table(o.all_runs || [], [{ h: 'Run', k: 'name' }, { h: 'Aide', html: n => n.aide ? esc(n.aide) : '<span class="muted">None</span>' },
        { h: '', html: n => `<button data-aide="${n.id}" data-name="${esc(n.name)}">Name an aide</button>` }], { empty: 'No runs yet.' })) +
      card('Bus evacuation drills', `<p class="muted small">${esc(dr.rule || '')}</p>` + table(dr.drills || [], [{ h: 'Day', v: x => day(x.day) }, { h: 'Run', k: 'run' }, { h: 'Bus', k: 'bus' },
        { h: 'Riders', v: x => num(x.riders), num: true }, { h: 'By', k: 'by' }, { h: 'Note', html: x => esc(x.note || '') + (x.sample ? ' ' + SAMPLE : '') }], { empty: 'No drill recorded in the last year.' }) +
        ((dr.runs_without || []).length ? `<p>${pill(`${dr.runs_without.length} run${dr.runs_without.length === 1 ? '' : 's'} with no drill this year`, 'warn')} ${esc(dr.runs_without.join(', '))}</p>` : '') +
        '<p><button id="adddrill">Record a drill</button></p>');
    const pickRider = list => formDialog('Which rider?', [{ name: 'rider', label: 'Rider', type: 'select', required: true, full: true,
      options: list.map(r => ({ value: r.id, label: `${r.name || 'Name not shared'}, ${r.campus_name || ''}` })) }], 'Next',
      f => { const r = list.find(x => x.id === f.rider); needForm({ rider: r.id, name: r.name }, o, null); });
    bind('#addneed', 'click', () => {
      if (big) { formDialog('Which campus?', [{ name: 'campus', label: 'Campus', type: 'select', required: true, full: true, options: options(hm.campuses) }], 'Next',
        async f => { const list = enrolled(await soft(rpc('tr_riders', { p_campus: f.campus }), {})); if (list.length) pickRider(list); else toast('No enrolled rider is listed at that campus.', 'bad'); }); return; }
      if (!allR.length) { toast(stackOn('student_records') ? 'No enrolled rider is listed yet. Riders come from Student Records.' : 'No rider is listed yet. Load Bus riders on Import.', 'bad'); return; }
      pickRider(allR);
    });
    bind('[data-need]', 'click', (e, el) => openNeed(byR[el.dataset.need], o));
    bind('[data-aide]', 'click', (e, el) => formDialog(`Aide on ${el.dataset.name}`, [
      { name: 'person', label: 'Aide', type: 'select', blank: 'No aide', options: (o.people || []).map(p => ({ value: p.id, label: p.title ? `${p.name}, ${p.title}` : p.name })) },
      { name: 'from', label: 'From', type: 'date', help: 'Today when left empty.' }], 'Save',
      f => act('tr_set_run_aide', { p_run: el.dataset.aide, p_person: blank(f.person), p_from: blank(f.from) }, 'Saved'),
      'An aide sees this run on My bus, and what its riders need. Someone works in the Transportation department before they can be named.'));
    bind('#adddrill', 'click', () => formDialog('Record a drill', S.drillFields(o.all_runs), 'Save',
      f => act('tr_record_drill', { p_day: f.day, p_run: f.run, p_riders: +f.riders, p_note: blank(f.note) }, 'Drill recorded')));
  },

  async Incidents() {
    const o = await soft(rpc('tr_incidents'), null);
    if (!o) { main().innerHTML = head('Incidents', 'Incidents are for district staff. Sign in with your staff account.'); return; }
    const g = S.incidentGroups(o.incidents || []);
    const cols = [{ h: 'Incident', html: i => `<b>${esc(i.number)}</b><div class="muted small">${esc(i.kind)}${i.sample ? ' ' + SAMPLE : ''}</div>` }, { h: 'When', v: i => when(i.at) },
      { h: 'Run or bus', v: i => [i.run, i.bus && `bus ${i.bus}`].filter(Boolean).join(', ') }, { h: 'Students', v: i => num(i.students), num: true },
      { h: 'Status', html: i => S.incidentPill(i.status) + (i.to_file ? ` ${pill(`${i.to_file} to file`, 'bad')}` : '') + (i.collision === 'To complete' ? ` ${pill('Collision facts to record', 'warn')}` : '') },
      { h: '', html: i => `<button data-inc="${i.id}">Open</button>` }];
    main().innerHTML = head('Incidents', esc(S.incidentsSays(o)), '<button id="addinc" class="primary">Report an incident</button>' + (o.office ? ' <button id="colrep">Collision worksheet</button>' : '')) +
      card('Open', table(g.open, cols, { empty: 'No open incident.' })) + card('Closed', table(g.closed, cols, { empty: 'None in the last year.' }));
    bind('#addinc', 'click', () => reportIncident(o));
    bind('[data-inc]', 'click', (e, el) => openIncident(el.dataset.inc));
    bind('#colrep', 'click', () => formDialog('Collision worksheet', [{ name: 'from', label: 'First day', type: 'date', required: true }, { name: 'to', label: 'Last day', type: 'date', required: true }], 'Show',
      async f => { let w; try { w = await rpc('tr_collision_report', { p_from: f.from, p_to: f.to }); } catch (er) { toast(er.message, 'bad'); return; }
        openDialog('Collision worksheet', `<p>${pill(w.state, 'warn')} ${esc(w.note)}</p><p class="muted small">${esc(w.asks || '')}</p>` +
          table(w.collisions || [], [{ h: 'Incident', k: 'number' }, { h: 'Day', v: c => day(c.day) }, { h: 'Bus', k: 'bus' }, { h: 'Kind of bus', k: 'bus_type' }, { h: 'Seat belts', k: 'belts' },
            { h: 'Students', v: c => num(c.students), num: true }, { h: 'Adults', v: c => num(c.adults), num: true },
            { h: 'Injuries', v: c => (c.injuries || []).map(j => `${j.who}, ${j.injury}, belt ${j.belt.toLowerCase()}`).join('; ') || 'None' }],
            { empty: 'No collision between these days.', search: false })); }));
  },

  'State reports'() { return R.screen(soft, NOT_YOURS); },

  async 'What the rules ask'() {
    const o = await soft(rpc('tr_rules_overview'), null);
    if (!o) { noAccess('What the rules ask', NOT_YOURS); return; }
    const list = t => (o.requirements || []).filter(r => r.topic === t).map(r => ({ ...r, where: R.citeText(r) }));
    main().innerHTML = head('What the rules ask', 'What Texas and federal sources ask of student transportation, as read at the source, with the ones that could not be read marked.') +
      `<p class="muted">This is a reading aid, not a finding. It never says the district meets a rule or that a rider counts for funding. No attorney has reviewed these readings and they are not legal advice. Pause and confirm with your board policy and counsel.</p>` +
      (o.not_read ? card('Not read', `<p>${pill(o.not_read + ' not read', 'warn')} ${num(o.not_read)} of ${num((o.sources || []).length)} sources could not be read at the source by this build. Each says NOT READ below. Nothing in the system rests on them.</p>`) : '') +
      (o.topics || []).map(t => card(t, table(list(t), [{ h: 'Where', k: 'where' }, { h: 'Item', html: r => `<b>${esc(r.label)}</b><div class="small">${esc(r.asks)}</div>` },
        { h: 'Confirm before relying on it', html: r => r.confirm ? esc(r.confirm) : '<span class="muted">Read in full</span>' }], { empty: 'Nothing read on this yet.', search: false }))).join('') +
      card('Sources, and what was read', table(o.sources || [], [{ h: 'Source', html: s => `<a href="${esc(s.url)}" target="_blank" rel="noopener">${esc(s.citation)}</a><div class="muted small">${esc(s.title)}</div>` },
        { h: 'Standing', html: s => pill(s.kind, s.kind === 'Agency guidance' || s.kind === 'Provider terms' ? 'warn' : '') },
        { h: 'Read on', html: s => s.read_on ? day(s.read_on) : pill('Not read', 'warn') }, { h: 'What was read', k: 'read' }, { h: 'What the system takes from it', k: 'says' }], { search: false }));
  },
};
export default pages;
