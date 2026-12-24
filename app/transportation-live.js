// The Live buses tab of the Map screen (Transportation phase 6, 0243). Loaded only when the tab is opened.
// Every bus that reported in the last ten minutes, on the map and in a list, each run of the day with its state, planned
// against actual for one run, and, for a Manager, which GPS unit reports for which bus and the Zonar connection.
// The server decides everything (tr_live, tr_run_actual); this only draws and asks. No rider and no stop is on this tab:
// a bus's point is the only place drawn, and a run's stops open one run at a time.
// Where the district simulates its buses (the default), opening or refreshing the tab moves them up to now (tr_simulate_now).
// The Zonar user name and password go once to the zonar-pull Edge Function, which keeps them encrypted; this never keeps them.
import { zone } from './today.js';
import { esc, num, pill, table, card, when, rpc, act, formDialog, openDialog, closeDialog, toast, bind, notYours } from './ui.js';
import { draw as drawMap } from './maps.js';

const soft = async (p, d) => { try { const v = await p; return v ?? d; } catch { return d; } };
const MAPBOX = 'border:1px solid var(--line);border-radius:8px;overflow:hidden;background:var(--surface-subtle)';
const EVERY = 30000;   // the tab reads again every 30 seconds while it is on the page

// '06:40' or '06:40:00' from the server, on a 12-hour clock.
export const clock = t => { const m = /^(\d{1,2}):(\d{2})/.exec(String(t ?? '')); if (!m) return '';
  const h = Number(m[1]); return `${h % 12 || 12}:${m[2]} ${h < 12 ? 'AM' : 'PM'}`; };
const heard = at => { if (!at) return ''; const d = new Date(at); return isNaN(d) ? '' : d.toLocaleTimeString('en-US', { timeZone: zone.tz, hour: 'numeric', minute: '2-digit' }); };
const minutes = n => `${num(n)} ${Number(n) === 1 ? 'minute' : 'minutes'}`;

const TONE = { Late: 'bad', 'No signal': 'warn', 'Not finished': 'warn', 'No stop times': 'warn', 'On time': 'ok' };
const SAYS = { 'No signal': 'No reading from the bus in the last ten minutes while the run should be driving.',
  'Not finished': 'The last stop time has passed and the bus did not reach every stop.', 'Not started': 'The first stop time has not come yet.' };

// A run's state in words, with what was done about a late run.
export const stateCell = n => { const l = n.late, s = n.state;
  const head = s === 'Late' ? pill(`Late, ${minutes(n.minutes_late)}`, 'bad') : pill(s || 'Unknown', TONE[s] || '');
  const more = [SAYS[s] && esc(SAYS[s]), l && l.cleared && s !== 'Late' && esc(`Was ${minutes(l.minutes)} late.`), l && l.simulated && 'Simulated.',
    l && l.acknowledged_by && `Seen by ${esc(l.acknowledged_by)}${l.note ? `: ${esc(l.note)}` : '.'}`].filter(Boolean);
  return head + (more.length ? `<div class="small muted">${more.join(' ')}</div>` : ''); };

export const ackable = (n, canDispatch) => !!canDispatch && !!n.late && !n.late.acknowledged_by;

export const liveHead = d => {
  const parts = [];
  if (d.simulated) parts.push('These buses are simulated: the built-in simulator drives each run on its planned times, and one run a day runs late. Their positions are made up for trying the screen, not real.');
  else if (d.provider === 'Simulator') parts.push('No GPS provider is connected yet, so no bus is shown. A Manager connects Zonar below, then sets the GPS provider to Zonar in Settings.');
  else {
    const c = d.connection || {};
    parts.push(`Positions come from ${esc(d.provider)}.`);
    if (c.last_error) parts.push(`The last read from ${esc(d.provider)} failed: ${esc(c.last_error)}`);
    else if (c.last_pull_at) parts.push(`Last read ${esc(heard(c.last_pull_at))}, ${num(c.positions_last || 0)} positions.`);
  }
  if (d.school_day === false) parts.push('Today is not a school day, so no run is listed.');
  parts.push(`A run is late when it is ${minutes(d.late_minutes)} or more behind its stop times.`);
  return parts.join(' ');
};

export const runRows = d => table(d.runs || [], [
  { h: 'Run', html: n => `${esc(n.name)}<div class="small muted">${esc(n.route || '')}${n.direction ? ', ' + esc(n.direction).toLowerCase() : ''}${n.campus ? ', ' + esc(n.campus) : ''}</div>` },
  { h: 'Bus', k: 'bus' },
  { h: 'Stop times', v: n => n.first ? `${clock(n.first)} to ${clock(n.last)}` : '' },
  { h: 'Now', html: stateCell },
  { h: 'Last heard', v: n => heard(n.last_seen) || 'Not heard from' },
  { h: '', html: n => `<button data-actual="${esc(n.run)}">Planned and actual</button>${ackable(n, d.can_dispatch) ? ` <button data-ack="${esc(n.run)}">Mark seen</button>` : ''}` }],
  { empty: 'No run has stop times today.', search: false });

export const busRows = d => table(d.buses || [], [
  { h: 'Bus', k: 'bus' }, { h: 'Last reading', v: b => heard(b.at) }, { h: 'Speed', v: b => b.speed_mph == null ? '' : `${num(b.speed_mph)} mph` }],
  { empty: 'No bus has reported in the last ten minutes.', search: false });

export const actualBody = a => {
  const l = a.late;
  return `<p>Bus ${esc(a.bus || 'none')}, ${esc(a.route || '')}.</p>` +
    (l ? `<p>${pill(`Ran ${minutes(l.minutes)} late`, 'bad')} ${l.simulated ? pill('Simulated') : ''}${l.acknowledged_by ? ` Seen by ${esc(l.acknowledged_by)}${l.note ? ': ' + esc(l.note) : '.'}` : ''}</p>` : '') +
    table(a.stops || [], [{ h: 'Order', k: 'seq' }, { h: 'Stop', k: 'stop' }, { h: 'Planned', v: s => clock(s.planned) },
      { h: 'Reached', v: s => clock(s.reached) },
      { h: '', html: s => s.state === 'Reached' ? `${pill('Reached', Math.abs(Number(s.minutes_off)) >= 5 ? 'warn' : 'ok')}${Number(s.minutes_off) ? ` <span class="small">${Number(s.minutes_off) > 0 ? minutes(s.minutes_off) + ' late' : minutes(-s.minutes_off) + ' early'}</span>` : ''}`
        : s.state === 'Passed' ? pill('Passed', 'warn') : pill('Not yet') }], { empty: 'This run has no stop times.', search: false }) +
    '<p class="muted small">Reached means the bus came within the stop distance in Settings. Passed means the bus went on to a later stop without stopping at this one.</p>';
};

export const unitRows = d => table(d.units || [], [{ h: 'Bus', k: 'bus' }, { h: 'GPS unit', html: u => u.unit ? esc(u.unit) : '<span class="muted">None set</span>' },
  { h: '', html: u => `<button data-unit="${esc(u.vehicle)}">Set</button>` }], { empty: 'No bus is on record.', search: false });

export const connectionBody = d => { const c = d.connection;
  const head = d.provider === 'Simulator' ? '<p class="muted">The district does not read its buses from a GPS provider yet. To read them from Zonar, connect the account here, then set the GPS provider to Zonar in Settings.</p>'
    : `<p class="muted">The GPS provider in Settings is ${esc(d.provider)}.</p>`;
  if (!c) return head + '<p>No Zonar account is connected.</p>';
  return head + `<p>Account <b>${esc(c.account)}</b> at ${esc(c.base_url)}. Connected by ${esc(c.owner || 'someone no longer on record')}${c.saved_at ? `, ${esc(when(c.saved_at))}` : ''}.</p>
    <p>${c.last_error ? `${pill('Last read failed', 'bad')} ${esc(c.last_error)}` : c.last_pull_at ? `Last read ${esc(when(c.last_pull_at))}: ${num(c.positions_last || 0)} positions.` : 'Not read yet.'}</p>
    <p class="muted small">Use a read-only Zonar account. The user name and password are kept encrypted on the server and are never shown again, here or anywhere.</p>`; };

export const ZONAR_FIELDS = [
  { name: 'account', label: 'Zonar account code', required: true, help: 'As Zonar gave it, with no spaces.' },
  { name: 'base_url', label: 'Zonar address', required: true, placeholder: 'https://', help: 'An https address on zonarsystems.net, as Zonar gave it.' },
  { name: 'username', label: 'User name of a read-only Zonar account', required: true },
  { name: 'password', label: 'Password', type: 'password', required: true }];

let timer = null;
export async function draw(el, again) {
  if (timer) { clearInterval(timer); timer = null; }
  const first = await soft(rpc('tr_live'), null);
  if (first?.simulated) await soft(rpc('tr_simulate_now'), null);   // move the simulated buses up to now, then read
  const d = first?.simulated ? await soft(rpc('tr_live'), first) : first;
  if (!d) { el.innerHTML = notYours('Your role does not include the Transportation office screens.'); return; }
  const lateBus = new Set((d.runs || []).filter(n => n.state === 'Late').map(n => n.bus));
  el.innerHTML = `<p class="muted">${liveHead(d)}</p>` +
    card('', `<div id="trlive" aria-label="Map of the buses that reported in the last ten minutes" style="height:420px;${MAPBOX}"></div>
      <p id="trlivenote" class="muted small" role="status"></p>
      <p class="muted small">Read ${esc(heard(d.at))}. The tab reads again every 30 seconds while it is open. Everything the map shows is also in the lists below.</p>`,
      '<button id="trlivenow">Read now</button>') +
    card('Runs today', runRows(d)) + card('Buses', busRows(d)) +
    (d.can_manage ? card('GPS units', '<p class="muted">Each bus reports through one GPS unit. Set the unit name the provider uses for that bus.</p>' + unitRows(d)) +
      card('Zonar connection', connectionBody(d), '<button id="trzonar">Connect Zonar</button>') : '');

  const box = el.querySelector('#trlive');
  const m = await drawMap(box, { buses: (d.buses || []).map(b => ({ ...b, late: lateBus.has(b.bus) })) },
    { key: 'live', onNote: t => { const n = el.querySelector('#trlivenote'); if (n) n.textContent = t; } });
  if (m && !m.ok && m.note) { const n = el.querySelector('#trlivenote'); if (n) n.textContent = m.note.replace('Give a stop or a depot a point by typing it, and the map opens there.', 'No bus has reported in the last ten minutes.'); }

  const byRun = Object.fromEntries((d.runs || []).map(n => [n.run, n])), byUnit = Object.fromEntries((d.units || []).map(u => [u.vehicle, u]));
  el.querySelector('#trlivenow')?.addEventListener('click', () => draw(el, again));
  bind('[data-actual]', 'click', async (e, b) => { const a = await soft(rpc('tr_run_actual', { p_run: b.dataset.actual, p_day: d.day }), null);
    if (!a) { toast('That run could not be read.', 'bad'); return; }
    openDialog(`${a.name}, planned and actual`, actualBody(a)); });
  bind('[data-ack]', 'click', (e, b) => formDialog(`Mark ${byRun[b.dataset.ack]?.name || 'the run'} seen`,
    [{ name: 'note', label: 'What is being done about it? (optional)', type: 'textarea', full: true }], 'Mark seen',
    f => act('tr_acknowledge_late', { p_run: b.dataset.ack, p_day: d.day, p_note: f.note || null }, 'Marked seen'),
    'This records that the office knows the run is late, with your name and the note. It sends nothing to anyone.'));
  bind('[data-unit]', 'click', (e, b) => { const u = byUnit[b.dataset.unit];
    formDialog(`GPS unit for bus ${u?.bus || ''}`, [{ name: 'unit', label: 'Unit name', value: u?.unit, help: 'Leave it empty to take the unit off this bus.' }], 'Save',
      f => act('tr_set_gps_unit', { p_vehicle: b.dataset.unit, p_unit: f.unit || null }, 'Saved')); });
  el.querySelector('#trzonar')?.addEventListener('click', () => formDialog('Connect Zonar', ZONAR_FIELDS.map(f => ({ ...f, value: f.name === 'account' ? d.connection?.account : f.name === 'base_url' ? d.connection?.base_url : '' })), 'Connect',
    async f => { try { const { callFunction } = await import('./cloud.js');
      const r = await callFunction('zonar-pull', '/credentials', { account: f.account, base_url: f.base_url, username: f.username, password: f.password });
      if (r.allowed === false) { toast(r.reason || 'Not allowed', 'bad'); return null; }
      closeDialog(); toast('Connected. Set the GPS provider to Zonar in Settings to start reading the buses from it.', 'ok'); return draw(el, again); }
    catch (err) { toast(err.message, 'bad'); return null; } },
    'Use a read-only Zonar account. The user name and password go to the server once, encrypted there, and are never shown again. Nothing is read from Zonar until the GPS provider in Settings is Zonar.'));

  timer = setInterval(() => { if (!el.isConnected) { clearInterval(timer); timer = null; return; }
    if (!document.querySelector('dialog[open]')) draw(el, again); }, EVERY);
}
