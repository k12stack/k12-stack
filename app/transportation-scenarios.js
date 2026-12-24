// Transportation Stack, phase 5 (0241): the Scenarios tab of Stops and routes. Loaded only when the tab is opened.
// A scenario is a whole proposed set of runs, kept apart from what is in force. It is compared, driven as a dry run,
// published a campus or a tier at a time, and can be rolled back. The planner proposes inside a draft; a person
// publishes. What the screen holds to: it shows how many board at a stop and never who; a number that is an estimate
// says so; a publish goes through its check card; and the screen sends no notice, it shows one for a person to send.
// Road routing (0242): a draft can ask the district's routing worker for a drive on real roads. The worker gets points
// and counts and no name; its answer waits here until a person applies it to the draft.
// The first half is plain functions (tested in app/tests/transportation-scenarios.test.mjs). The second half draws.
import { zone } from './today.js';
import { esc, day, when, num, rpc, act, card, kpis, table, pill, bind, openDialog, closeDialog, formDialog, toast, checks, notYours } from './ui.js';

const blank = v => v === '' || v == null ? null : v;
const count = (n, one, many) => `${num(n)} ${+n === 1 ? one : many}`;
const options = (list, label = x => x.name) => (list || []).map(x => ({ value: x.id, label: label(x) }));

// ---------------------------------------------------------------- what the screen says
/** A run's stops in order: the time, the stop and how many board there. Never who. */
export const stopsLine = n => (n.stops || []).map(s => `${s.at ? esc(s.at) + ' ' : ''}${esc(s.name)} (${num(s.riders)})`).join(' › ') || '<span class="muted">No stops yet</span>';

/** How a run of the scenario stands beside what is in force, and whether its stops or times are a proposal. */
export const kind = n => [
  n.kind === 'Published' ? pill('In force', 'ok') : n.kind === 'Closing' ? pill('Closes', 'warn') : n.kind === 'New' ? pill('New') : n.kind === 'Changed' ? pill('Changed') : '',
  n.proposed_by && n.proposed_by !== 'A person' ? pill(n.proposed_by) : '',
  n.times_estimated ? pill('Estimated times', 'warn') : ''].filter(Boolean).join(' ');

/** Whether a driver has driven the run since it last changed. */
export const drive = n => { const r = n.dry_run, who = r ? `<div class="small muted">${esc(r.driver_name || '')}${r.driven_on ? ', ' + esc(day(r.driven_on)) : ''}</div>` : '';
  return n.drive === 'Works' ? pill('Works', 'ok') + who
    : n.drive === 'Problem' ? `${pill('Problem', 'bad')}<div class="small">${esc(r?.note || '')}</div>${who}`
    : n.drive === 'Driven before the last change' ? `${pill('Drive it again', 'warn')}<div class="small muted">It changed after the last dry run.</div>`
    : n.drive === 'Not driven' ? pill('Not driven yet', 'warn') : '<span class="muted">Not needed</span>'; };

const miles = (x, where) => x?.miles == null ? `Not known${where}` : `${num(x.miles)} estimated miles${where}, for ${num(x.miles_known_for)} of ${count(x.runs, 'run', 'runs')}`;
const mins = v => v == null ? 'Not known' : `${num(v)} min`;
/** The scenario beside what is in force. Miles are an estimate and say so. */
export const beside = c => { const f = c.in_force || {}, s = c.scenario || {};
  return kpis([
    { label: 'Riders moved', value: num(c.riders_moved), sub: 'get another run or stop' },
    { label: 'Riders left without a seat', value: num(c.riders_without_seat), tone: c.riders_without_seat ? 'bad' : 'ok', sub: c.riders_without_seat ? 'on a run that closes, or at a stop their run drops' : 'every rider keeps a run and a stop' },
    { label: 'Runs', value: num(s.runs), sub: `${num(f.runs)} in force. ${num(c.runs_changed)} changed, ${num(c.runs_new)} new, ${num(c.runs_closed)} closing` },
    { label: 'Buses', value: num(s.buses), sub: `${num(f.buses)} in force` },
    { label: 'Estimated miles', value: s.miles == null ? 'Not known' : num(s.miles), sub: `${s.miles == null ? '' : `for ${num(s.miles_known_for)} of ${count(s.runs, 'run', 'runs')}. `}${miles(f, ' in force')}` },
    { label: 'Longest run', value: mins(s.longest_minutes), sub: `${mins(f.longest_minutes)} in force` }]) +
    `<p class="muted small">${esc(c.miles_note || '')} ${esc(c.minutes_note || '')}</p>`; };

/** One row for each campus: what a publish would do there. */
export const stageRows = c => (c.stages || []).map(g => { const parts = [g.runs_changed && `${num(g.runs_changed)} changed`, g.runs_new && `${num(g.runs_new)} new`, g.runs_closed && `${num(g.runs_closed)} closing`].filter(Boolean);
  const ready = g.runs > 0 && (parts.length > 0 || g.riders_moved > 0);
  return { campus: g.campus, name: g.campus_name, riders_moved: g.riders_moved, without: g.riders_without_seat, ready,
    what: parts.length ? parts.join(', ') : g.riders_moved > 0 && g.runs > 0 ? 'Riders move, runs stay' : g.runs_published > 0 ? 'In force' : 'Nothing changes here' }; });

/** The check card before a publish. Publish is offered only when the server says every check passed for this role. */
export const checkBody = k => { const s = k.stage || {}, stop = (k.checks || []).some(x => x.ok === false);
  return `<p><b>${esc([s.campus_name, s.tier_name].filter(Boolean).join(', '))}</b>: ${count(s.runs, 'run', 'runs')} of the scenario, ${count(s.riders_moved, 'rider', 'riders')} moved.</p>${checks(k.checks)}
    <p class="muted small">A publish takes effect today. Each rider it moves gets a new assignment from today, and each run whose stops change keeps what stood before. It can be rolled back, with a reason that is kept.</p>` +
    (k.can_publish ? '<div class="formactions"><button type="button" class="ghost" id="scncancel">Not now</button><button class="primary" id="scnpublish">Publish this stage</button></div>'
      : `<p>${stop ? 'A check above stops the publish. Nothing in force has changed.' : k.your_role_publishes ? '' : 'A Manager or above in Transportation publishes a stage.'}</p>`); };

/** What a person may do to one run of the scenario. */
export const runButtons = (d, n) => { if (!d.can_manage || !d.open || n.published) return '';
  const b = [`<button data-sedit="${esc(n.id)}">Edit</button>`];
  if (n.keep) b.push(`<button data-sstops="${esc(n.id)}">Stops</button>`, `<button data-smove="${esc(n.id)}">Move a stop</button>`);
  if (n.keep && ['Dry run', 'Published in part'].includes(d.state) && n.drive !== 'Not needed') b.push(`<button data-sdrive="${esc(n.id)}">Record a dry run</button>`);
  return b.join(' '); };

// A notice is written and sent after a publish as often as before it, so it stays editable once the scenario is published.
export const noticeEditable = (d, x) => !!d.can_manage && x.state === 'Draft';

// ---------------------------------------------------------------- road routing (0242)
const driving = (miles, minutes) => [miles != null && `${num(miles)} road miles`, minutes != null && `${num(minutes)} min of driving`].filter(Boolean).join(', ');
export const roadMiles = (r, run) => { const x = (r?.road || []).find(y => y.run === run);
  return x ? `<div class="small muted">${esc(driving(x.miles, x.minutes))}${x.fresh ? '' : ', measured for another stop order'}</div>` : ''; };
export const roadWorkers = r => { const w = r.workers || [];
  const codes = +r.codes_waiting ? `<p class="small muted">${count(r.codes_waiting, 'setup code is', 'setup codes are')} waiting to be used.</p>` : '';
  if (!w.length) return '<div class="empty">No routing worker yet. Until one is added, the built-in planner\'s estimate is what a draft has.</div>' + codes;
  return table(w, [{ h: 'Routing worker', html: x => `${esc(x.name)}<div class="small muted">${esc([x.engine, x.version && 'version ' + x.version, x.host].filter(Boolean).join(', '))}</div>` },
    { h: 'Now', html: x => x.removed ? pill('Removed') : x.connected ? pill('Connected', 'ok')
      : `${pill('Not heard from', 'warn')}<div class="small muted">${x.last_seen ? 'Last heard from ' + esc(when(x.last_seen)) : 'It has not called yet'}</div>` },
    { h: '', html: x => r.can_manage && !x.removed ? `<button data-rwrm="${esc(x.id)}">Remove</button>` : '' }], { search: false }) + codes; };
const small = t => `<div class="small muted">${t}</div>`;
const jobNow = (j, draft) => {
  if (j.state === 'Waiting') return pill('Waits for a routing worker', 'warn');
  if (j.state === 'Taken') return pill('A worker is solving it', 'warn') + small(esc(j.worker_name || ''));
  if (j.state === 'Failed') return pill('Failed', 'bad') + small(esc(j.problem || ''));
  if (j.state === 'Cancelled') return pill('Cancelled') + small(esc(j.decided_by || ''));
  const what = `${count(j.runs_used, 'run', 'runs')}, ${esc(driving(j.road_miles, j.drive_minutes))}. ${esc([j.engine, j.worker_name].filter(Boolean).join(', from '))}`;
  if (j.state === 'Applied') return pill('Applied', 'ok') + small(`${what}. ${esc(j.decided_by || '')}${j.decided_at ? ', ' + esc(when(j.decided_at)) : ''}`);
  if (j.stale) return pill('Out of date', 'warn') + small('The scenario changed since this was asked, so the answer no longer fits it. Cancel it and ask again.');
  return pill('Answered', 'ok') + small(what) + (draft ? '' : small('Put the scenario back to Draft to apply it.')); };
export const roadJobs = (r, draft) => table(r.jobs || [], [
  { h: 'Asked for', html: j => `${esc(j.campus_name || '')}, ${esc(j.direction)}${small(`${count(j.stops, 'stop', 'stops')}, ${count(j.riders, 'rider', 'riders')}, ${count(j.vehicles, 'bus', 'buses')}. ${esc(j.requested_by || '')}${j.requested_at ? ', ' + esc(when(j.requested_at)) : ''}`)}` },
  { h: 'Where it stands', html: j => jobNow(j, draft) },
  { h: '', html: j => !r.can_ask ? '' : [j.state === 'Answered' && !j.stale && draft && `<button data-rjapply="${esc(j.id)}">Apply to the draft</button>`,
      ['Waiting', 'Taken', 'Answered'].includes(j.state) && `<button data-rjcancel="${esc(j.id)}">Cancel</button>`].filter(Boolean).join(' ') }],
  { empty: 'No road routing has been asked for in this scenario.', search: false });
export const roadActions = (r, d) => { const b = [];
  if (r.can_ask && d.open && d.state === 'Draft' && (r.workers || []).some(w => !w.removed)) b.push('<button id="roadask">Ask for road routing</button>');
  if (r.can_manage) b.push('<button id="roadworker">Add a routing worker</button>');
  return b.length ? `<span>${b.join(' ')}</span>` : ''; };
export const roadCard = (r, d) => !r ? '' : `<p class="muted">${esc(r.note || '')}</p>
  <p class="muted small">The built-in planner works from straight lines. A routing worker is a program the district runs on its own server that measures the drive on real roads. It proposes; a person applies its answer to a draft, and a person publishes.</p>` +
  roadWorkers(r) + '<p class="small"><b>Requests</b></p>' + roadJobs(r, d.state === 'Draft' && !!d.open);
export const setupCode = (r, endpoint) => `<p>Run the routing worker on the district's server with this code. ${esc(r.note || '')}</p>
  <dl class="facts"><dt>Code</dt><dd><b>${esc(r.code)}</b></dd><dt>Address</dt><dd>${esc(endpoint)}</dd></dl>
  <p class="small muted">The worker receives points and counts only: no name, no rider and no home. Setting it up is in routing-worker/README.md in the repository.</p>`;

// ---------------------------------------------------------------- the drawing (browser only)
let open = null;                                                   // the scenario that is open; kept across redraws
const soft = async p => { try { return await p; } catch { return null; } };
const STATE = { Draft: '', 'Dry run': 'warn', 'Published in part': 'warn', Published: 'ok', 'Set aside': '' };

async function list(el, again) {
  const o = await soft(rpc('tr_scenarios'));
  if (!o) { el.innerHTML = card('Scenarios', notYours('Your role does not include the Transportation office screens.')); return; }
  el.innerHTML = card('Scenarios', `<p class="muted">A scenario is a whole proposed set of runs, kept apart from what is in force. Nothing a scenario holds reaches a bus or a rider until a stage of it is published.
      ${o.sample ? pill('Sample data', 'warn') + ' The scenario here is made up for the demo.' : ''}</p>` +
    table(o.scenarios || [], [{ h: 'Scenario', html: s => `<b>${esc(s.name)}</b>${s.note ? `<div class="small muted">${esc(s.note)}</div>` : ''}` }, { h: 'Where it stands', html: s => pill(s.state, STATE[s.state]) },
      { h: 'Planned to start', v: s => day(s.planned_on) }, { h: 'Runs', v: s => num(s.runs), num: true }, { h: 'Started by', k: 'created_by' },
      { h: '', html: s => `<button data-sopen="${esc(s.id)}">Open</button>` }], { empty: 'No scenario yet.', search: false }),
    o.can_manage ? '<button id="scnnew" class="primary">Start a scenario</button>' : '');
  bind('[data-sopen]', 'click', (e, b) => { open = b.dataset.sopen; again(); }, el);
  bind('#scnnew', 'click', () => formDialog('Start a scenario', [
    { name: 'name', label: 'Name', required: true }, { name: 'planned_on', label: 'Planned to start', type: 'date', help: 'Said in the notices. A publish still takes effect the day it is published.' },
    { name: 'note', label: 'What it is for', full: true }], 'Copy what is in force', async f => {
    try { const r = await rpc('tr_create_scenario', { p_name: f.name, p_note: blank(f.note), p_planned_on: blank(f.planned_on) });
      open = r.id; closeDialog(); toast(`Copied ${count(r.runs, 'run', 'runs')} and where ${count(r.riders, 'rider boards', 'riders board')}`, 'ok'); again(); }
    catch (e) { toast(e.message, 'bad'); } },
    'It starts as a copy of every run in use, its stops, and where each rider boards. Changing the copy changes nothing in force.'), el);
}

/** Draws the Scenarios tab into el. again() redraws the screen, as a save does. */
export async function draw(el, again) {
  if (!open) return list(el, again);
  const [d, c, r] = await Promise.all([soft(rpc('tr_scenario', { p_id: open })), soft(rpc('tr_scenario_compare', { p_id: open })), soft(rpc('tr_routing', { p_scenario: open }))]);
  if (!d || !c) { open = null; return list(el, again); }
  const E = d.can_manage && d.open, runs = d.runs || [], runBy = Object.fromEntries(runs.map(n => [n.id, n])), noteBy = Object.fromEntries((d.notices || []).map(x => [x.id, x]));
  const stages = stageRows(c), seats = n => n.seats == null ? `${num(n.riders)}, no bus` : `${num(n.riders)} of ${num(n.seats)} seats${n.over ? ' ' + pill('Over', 'bad') : ''}`;
  const moves = { Draft: [['Dry run', 'Start the dry run']], 'Dry run': [['Draft', 'Back to draft']] }[d.state] || [];
  el.innerHTML = `<p><button id="scnback">All scenarios</button></p>` +
    card(d.name, `<p>${pill(d.state, STATE[d.state])} ${d.note ? esc(d.note) + ' ' : ''}Copied from what was in force on ${esc(when(d.copied_at))}${d.planned_on ? `. Planned to start ${esc(day(d.planned_on))}` : ''}.</p>
      <p class="muted small">Draft: build and plan. Dry run: drivers drive the changed runs and someone writes down how it went. Then a Manager or above publishes one campus or one tier at a time.</p>`,
      E ? `<span>${moves.map(([s, l]) => `<button data-sstate="${s}">${l}</button>`).join(' ')}${d.state === 'Draft' || d.state === 'Dry run' ? ' <button data-saside>Set aside</button>' : ''}</span>` : '') +
    card('Beside what is in force', beside(c)) +
    card('Runs in this scenario', table(runs, [
      { h: 'Run', html: n => `${n.keep ? esc(n.name) : `<s>${esc(n.name)}</s>`} ${kind(n)}<div class="small muted">${esc(n.direction)}, ${esc(n.campus_name || '')}${n.tier_name ? ', ' + esc(n.tier_name) : ''}</div>` },
      { h: 'Route and bus', html: n => n.route_name ? `${esc(n.route_name)}<div class="small muted">Bus ${esc(n.vehicle_number || 'none yet')}. Driver: ${esc(n.driver_name || 'none yet')}</div>` : pill('No route yet', 'warn') },
      { h: 'Riders', html: seats }, { h: 'Stops in order, with how many board', html: n => stopsLine(n) + roadMiles(r, n.id) }, { h: 'Dry run', html: drive }, { h: '', html: n => runButtons(d, n) }],
      { empty: 'This scenario has no runs.', search: false }) +
      '<p class="muted small">This shows how many board at each stop. Which rider boards where opens on the Riders screen, one rider at a time, with a reason.</p>',
      E ? `<span><button id="scnadd">Add a run</button>${d.state === 'Draft' ? ' <button id="scnplan">Plan with the built-in estimate</button>' : ''}</span>` : '') +
    (r ? card('Road routing', roadCard(r, d), roadActions(r, d)) : '') +
    card('Publish a stage', table(stages, [{ h: 'Campus', k: 'name' }, { h: 'What a publish would do', k: 'what' }, { h: 'Riders moved', v: g => num(g.riders_moved), num: true },
      { h: '', html: g => g.ready ? `<button data-scheck="${esc(g.campus)}">${d.can_publish ? 'Check and publish' : 'Check'}</button>` : '' }], { empty: 'Nothing to publish.', search: false }) +
      ((d.tiers || []).length ? `<p class="small">Or check a whole tier: <select id="scntier" aria-label="Tier">${d.tiers.map(t => `<option value="${esc(t.id)}">${esc(t.name)}</option>`).join('')}</select> <button id="scntiercheck">Check</button></p>` : '') +
      '<p class="muted small">A scenario is never published in one step. Each stage has its own check card, and nothing is published past a check that stops.</p>') +
    ((d.publishes || []).length ? card('Published stages', table(d.publishes, [
      { h: 'Stage', v: p => [p.campus_name, p.tier_name].filter(Boolean).join(', ') }, { h: 'Published', html: p => `${esc(when(p.published_at))}<div class="small muted">${esc(p.published_by || '')}</div>` },
      { h: 'Runs', v: p => num(p.runs), num: true }, { h: 'Riders moved', v: p => num(p.riders_moved), num: true },
      { h: 'Now', html: p => p.rolled_back ? `${pill('Rolled back')}<div class="small muted">${esc(p.rollback_reason || '')} ${esc(p.rolled_back_by || '')}, ${esc(when(p.rolled_back_at))}</div>` : pill('In force', 'ok') },
      { h: '', html: p => d.can_publish && !p.rolled_back ? `<button data-sroll="${esc(p.id)}">Roll back</button>` : '' }], { search: false })) : '') +
    card('Notices', `<p class="muted">${esc(d.notices_note || '')}</p>` + table(d.notices || [], [
      { h: 'For', html: x => `${esc(x.audience)}${x.route_name ? `<div class="small muted">${esc(x.route_name)}</div>` : ''}` }, { h: 'Campus', k: 'campus_name' }, { h: 'Subject', k: 'subject' },
      { h: 'Where it stands', html: x => x.state === 'Marked sent' ? `${pill('Marked sent', 'ok')}<div class="small muted">${esc(x.sent_how || '')}</div>` : pill('Draft', 'warn') },
      { h: '', html: x => `<button data-snote="${esc(x.id)}">Open</button>` }], { empty: 'No notice drafted yet.', search: false }),
      E ? `<span>${stages.filter(g => g.ready).map(g => `<button data-sdraft="${esc(g.campus)}">Draft for ${esc(g.name)}</button>`).join(' ')}</span>` : '');

  const P = { p_scenario: d.id }, tierOf = n => (d.tiers || []).filter(t => !n?.campus || (t.campuses || []).includes(n.campus));
  const check = async (campus, tier) => { const k = await soft(rpc('tr_publish_check', { ...P, p_campus: campus, p_tier: tier }));
    if (!k) { toast('That stage could not be checked.', 'bad'); return; }
    openDialog('Before this stage is published', checkBody(k), g => { g.querySelector('#scncancel')?.addEventListener('click', closeDialog);
      g.querySelector('#scnpublish')?.addEventListener('click', () => act('tr_publish', { ...P, p_campus: campus, p_tier: tier }, r => `Published. ${count(r.riders_moved, 'rider', 'riders')} moved.`)); }); };
  const runForm = n => formDialog(n ? `Edit ${n.name}` : 'Add a run to the scenario', [
    { name: 'name', label: 'Name', value: n?.name, required: true },
    { name: 'route', label: 'Route', type: 'select', blank: 'None yet', options: options(d.routes, r => r.label), value: n?.route, help: 'A run needs a route with a bus before it is published.' },
    { name: 'direction', label: 'Direction', type: 'select', options: ['To school', 'From school'], value: n?.direction },
    { name: 'campus', label: 'Campus', type: 'select', options: options(d.campuses), value: n?.campus, required: true },
    { name: 'tier', label: 'Tier', type: 'select', blank: 'None', options: options(tierOf(n)), value: n?.tier, help: 'The campus has to be in the tier.' },
    ...(n ? [{ name: 'keep', label: 'In the scenario', type: 'select', options: ['Stays', n.kind === 'New' ? 'Take it out' : 'Closes'], value: n.keep ? 'Stays' : 'Closes' }] : [])], 'Save',
    f => act('tr_scenario_save_run', { ...P, p_id: n?.id || null, p_route: blank(f.route), p_name: f.name, p_direction: f.direction, p_tier: blank(f.tier), p_campus: f.campus, p_keep: !n || f.keep === 'Stays' }),
    n && n.kind !== 'New' ? 'A run that stands for one in force keeps its direction and its campus.' : '');
  const stopsForm = n => { const on = Object.fromEntries((n.stops || []).map((s, i) => [s.stop, { i: i + 1, at: s.at }]));
    openDialog(`Stops of ${n.name} in the scenario`, `<p class="muted">Number the stops this run makes, in the order the bus makes them. Leave a stop without a number to leave it off. A stop where riders board in the scenario stays until they are moved.</p>
      <form id="scnstops"><div class="tablewrap"><table><thead><tr><th>Order</th><th>Stop</th><th>Time</th></tr></thead><tbody>${(d.stops || []).map(s => `<tr>
        <td><input type="number" min="1" name="o:${esc(s.id)}" value="${on[s.id]?.i ?? ''}" aria-label="Order of ${esc(s.name)}"></td><td>${esc(s.name)}</td>
        <td><input type="time" name="t:${esc(s.id)}" value="${esc(on[s.id]?.at ?? '')}" aria-label="Time at ${esc(s.name)}"></td></tr>`).join('')}</tbody></table></div>
      <div class="formactions"><button type="button" class="ghost" id="scncancel">Cancel</button><button class="primary">Save the stops</button></div></form>`, g => {
      g.querySelector('#scncancel').addEventListener('click', closeDialog);
      g.querySelector('#scnstops').addEventListener('submit', e => { e.preventDefault(); const f = new FormData(e.target);
        const l = (d.stops || []).map(s => ({ stop: s.id, n: +f.get('o:' + s.id) || 0, at: f.get('t:' + s.id) || null })).filter(x => x.n > 0).sort((a, b) => a.n - b.n);
        act('tr_scenario_set_stops', { p_run: n.id, p_stops: l.map(x => ({ stop: x.stop, at: x.at })) }, 'Stops saved in the scenario'); }); }); };

  bind('#scnback', 'click', () => { open = null; again(); }, el);
  bind('[data-sstate]', 'click', (e, b) => act('tr_scenario_set_state', { ...P, p_state: b.dataset.sstate }, b.dataset.sstate === 'Dry run' ? 'The dry run has started' : 'Back to draft'), el);
  bind('[data-saside]', 'click', () => formDialog('Set this scenario aside', [], 'Set aside', () => act('tr_scenario_set_state', { ...P, p_state: 'Set aside' }, 'Set aside'),
    'It closes for good and is kept to read. Nothing in force changes.'), el);
  bind('#scnadd', 'click', () => runForm(null), el);
  bind('[data-sedit]', 'click', (e, b) => runForm(runBy[b.dataset.sedit]), el);
  bind('[data-sstops]', 'click', (e, b) => stopsForm(runBy[b.dataset.sstops]), el);
  bind('[data-smove]', 'click', (e, b) => { const n = runBy[b.dataset.smove], to = runs.filter(x => x.id !== n.id && x.keep && !x.published);
    if (!(n.stops || []).length || !to.length) { toast(to.length ? 'This run has no stop to move.' : 'There is no other run to move a stop to.', 'bad'); return; }
    formDialog(`Move a stop off ${n.name}`, [
      { name: 'stop', label: 'Stop', type: 'select', options: n.stops.map(s => ({ value: s.stop, label: `${s.name} (${count(s.riders, 'rider', 'riders')})` })) },
      { name: 'to', label: 'To the run', type: 'select', options: to.map(x => ({ value: x.id, label: `${x.name}, ${x.campus_name || ''}` })) }], 'Move it',
      f => act('tr_scenario_move_stop', { p_from: n.id, p_stop: f.stop, p_to: f.to }, r => `Moved, with ${count(r.riders, 'rider', 'riders')}`),
      'The stop goes last on the other run, with the riders who board there. Give it a time on that run afterwards.'); }, el);
  bind('[data-sdrive]', 'click', (e, b) => { const n = runBy[b.dataset.sdrive];
    formDialog(`Dry run of ${n.name}`, [
      { name: 'driver', label: 'Driven by', type: 'select', options: options(d.drivers), required: true }, { name: 'on', label: 'Driven on', type: 'date', value: new Date().toLocaleDateString('en-CA', { timeZone: zone.tz }), required: true },
      { name: 'result', label: 'How it went', type: 'select', options: ['Works', 'Problem'] }, { name: 'note', label: 'What the driver found', type: 'textarea', full: true, help: 'Needed when there was a problem.' }], 'Write it down',
      f => act('tr_record_dry_run', { p_run: n.id, p_driver: f.driver, p_driven_on: f.on, p_result: f.result, p_note: blank(f.note) }, 'Dry run written down')); }, el);
  bind('#scnplan', 'click', () => formDialog('Plan with the built-in estimate', [
    { name: 'campus', label: 'Campus', type: 'select', options: options(d.campuses), required: true }, { name: 'direction', label: 'Direction', type: 'select', options: ['To school', 'From school'] }], 'Propose runs',
    f => act('tr_scenario_optimise', { ...P, p_campus: f.campus, p_direction: f.direction }, r => `Proposed: ${count(r.riders, 'rider', 'riders')} on ${count(r.runs_used, 'run', 'runs')}. An estimate, not road miles.`),
    'It rewrites the stops of this campus\'s runs in the draft: which run makes which stop, in what order, with an estimated time. It works from straight lines and a district speed, so its miles and times are estimates, not road miles or drive times. Riders stay at their own stops. Nothing in force changes.'), el);
  const endpoint = ((typeof window !== 'undefined' && window.K12_CONFIG?.supabaseUrl) || '') + '/functions/v1/routing-worker';
  bind('#roadask', 'click', () => formDialog('Ask for road routing', [
    { name: 'campus', label: 'Campus', type: 'select', options: options(d.campuses), required: true }, { name: 'direction', label: 'Direction', type: 'select', options: ['To school', 'From school'] }], 'Ask',
    f => act('tr_request_routing', { ...P, p_campus: f.campus, p_direction: f.direction }, x => x.note || 'Asked. The answer shows here once the worker sends it.'),
    'The routing worker gets the campus\'s point, each stop where riders board with how many, and each bus with its seats and its bell. No name and no rider goes with it. Its answer waits here for a person to apply.'), el);
  bind('#roadworker', 'click', () => formDialog('Add a routing worker', [{ name: 'name', label: 'Where it runs', required: true, full: true, placeholder: 'District server' }], 'Get a setup code', async f => {
    const x = await rpc('tr_create_worker_enrollment', { p_name: f.name }).catch(e => (toast(e.message, 'bad'), null)); if (!x) return;
    openDialog('Setup code', setupCode(x, endpoint)); },
    'A routing worker is a program the district runs on its own server, beside a routing engine. The cloud never reaches into it.'), el);
  bind('[data-rwrm]', 'click', (e, b) => formDialog('Remove this routing worker', [], 'Remove', () => act('tr_revoke_worker', { p_id: b.dataset.rwrm }, 'Removed'),
    'It is refused from now on. A request it had taken goes back to waiting for another worker.'), el);
  bind('[data-rjapply]', 'click', (e, b) => formDialog('Apply this answer to the draft', [], 'Apply', () => act('tr_apply_routing', { p_job: b.dataset.rjapply }, x => x.label || 'Applied to the draft'),
    'It rewrites the stops of this campus\'s runs in the draft: which run makes which stop, in what order, with times worked from the drive. Riders stay at their own stops. Nothing in force changes, and the dry run and the publish check still come before a publish.'), el);
  bind('[data-rjcancel]', 'click', (e, b) => act('tr_cancel_routing', { p_job: b.dataset.rjcancel }, 'Cancelled'), el);
  bind('[data-scheck]', 'click', (e, b) => check(b.dataset.scheck, null), el);
  bind('#scntiercheck', 'click', () => check(null, el.querySelector('#scntier').value), el);
  bind('[data-sroll]', 'click', (e, b) => formDialog('Roll this publish back', [{ name: 'reason', label: 'Why', type: 'textarea', full: true, required: true }], 'Roll it back',
    f => act('tr_roll_back', { p_publication: b.dataset.sroll, p_reason: f.reason }, r => r.note || `Rolled back. ${count(r.riders_returned, 'rider', 'riders')} returned.`),
    'The runs go back to what stood before this publish, and the riders it moved go back from today. A rider someone moved by hand since then stays where that person put them.'), el);
  bind('[data-sdraft]', 'click', (e, b) => act('tr_draft_notices', { ...P, p_campus: b.dataset.sdraft }, r => `${count(r.drafted, 'notice', 'notices')} drafted. Nothing was sent.`), el);
  bind('[data-snote]', 'click', (e, b) => { const x = noteBy[b.dataset.snote], draft = noticeEditable(d, x);
    openDialog(`${x.audience}: ${x.campus_name || ''}${x.route_name ? ', ' + x.route_name : ''}`, `<form class="grid2" id="scnnote">
      <label class="full">Subject<input name="subject" value="${esc(x.subject)}" ${draft ? '' : 'readonly'} required></label>
      <label class="full">Notice<textarea name="body" rows="12" ${draft ? '' : 'readonly'} required>${esc(x.body)}</textarea></label>
      <p class="full muted small">Nothing here is sent by the system. Copy it, send it your own way, then mark it sent and say how.</p>
      <div class="full formactions"><button type="button" class="ghost" id="scncopy">Copy</button>${draft ? '<button type="button" id="scnsent">Mark sent</button><button class="primary">Save the draft</button>' : ''}</div></form>`, g => {
      const f = g.querySelector('#scnnote');
      g.querySelector('#scncopy').addEventListener('click', async () => { try { await navigator.clipboard.writeText(`${f.subject.value}\n\n${f.body.value}`); toast('Copied', 'ok'); } catch { f.body.select(); toast('Select the text and copy it.'); } });
      f.addEventListener('submit', e => { e.preventDefault(); if (draft) act('tr_save_notice', { p_id: x.id, p_subject: f.subject.value, p_body: f.body.value }, 'Draft saved'); });
      g.querySelector('#scnsent')?.addEventListener('click', () => formDialog('Mark this notice sent', [{ name: 'how', label: 'How it was sent, and by whom', full: true, required: true, placeholder: 'Emailed by the campus office' }], 'Mark sent',
        h => act('tr_mark_notice_sent', { p_id: x.id, p_how: h.how }, 'Marked sent'), 'A notice marked sent is kept as it is and is not edited again.')); }); }, el);
}
