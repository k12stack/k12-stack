// Drivers and the fleet (Transportation phase 7, 0244): what the Drivers, Fleet and My bus screens say from an answer
// of the server. The server decides everything (tr_driver_check, tr_coverage, tr_fleet, tr_my_bus); this only words it.
// A driver's check names each credential the district asks for and its state, never a number. Why a driver is off is
// never shown: the server does not send it.
import { esc, num, day, pill } from './ui.js';

const STATE_TONE = { Valid: 'ok', Expiring: 'warn', 'Not verified': 'warn', Missing: 'bad', Expired: 'bad', "Not in Human Resource's list": 'bad' };
const BLOCKS = new Set(['Missing', 'Expired', "Not in Human Resource's list"]);

// One credential in words: "Medical examiner's certificate expired Dec 11, 2026".
export const itemText = i => {
  const n = i.name || i.type, on = i.expires ? day(i.expires) : '';
  switch (i.state) {
    case 'Missing': return `No ${n} on file`;
    case 'Expired': return `${n} expired${on ? ' ' + on : ''}`;
    case 'Expiring': return `${n} expires ${on}`;
    case 'Not verified': return `${n} not yet verified by Human Resource`;
    case 'Valid': return `${n}${on ? ', to ' + on : ''}`;
    default: return `${n} is not in Human Resource's list of credentials`;
  }
};

// A driver's check, for a table cell: a pill that says whether the driver may be put on a route, then what to look at.
export const checkCell = c => {
  if (!c) return '<span class="muted">Not checked</span>';
  const items = c.items || [], off = c.absence ? ' ' + pill(c.absence === 'Absent' ? 'Off today' : 'Asked off', 'warn') : '';
  if (c.inactive) return pill('Inactive') + off;
  if (c.none_required) return pill('Nothing checked') + off + '<div class="small muted">No credential is named in Settings.</div>';
  const look = items.filter(i => i.state !== 'Valid');
  const head = c.ready ? pill(look.length ? 'Ready, look ahead' : 'Ready', look.length ? 'warn' : 'ok') : pill('Not ready', 'bad');
  return head + off + (look.length ? `<div class="small">${look.map(i => esc(itemText(i))).join('<br>')}</div>` : '');
};

// The background check is shown as on file and cleared, or not, and nothing else of it.
export const clearedCell = c => c && c.cleared ? pill('On file, cleared', 'ok') : pill('Not on file as cleared', 'warn');

const COVER_TONE = { Driving: 'ok', Covered: 'ok', 'Asked off': 'warn', 'No driver': 'warn', Absent: 'bad', 'Not ready': 'bad', 'Cover is off': 'bad', 'Cover not ready': 'bad' };
const COVER_SAYS = { Absent: 'The driver is off. Choose who covers it.', 'Not ready': 'The driver is not ready to drive.',
  'Asked off': 'The driver asked to be off; it is not decided yet.', 'No driver': 'No driver is named for this route.' };
// One route's day, in words.
export const coverState = r => {
  const p = pill(r.state, COVER_TONE[r.state] || '');
  if (r.state === 'Covered') return p + `<div class="small">${esc(r.covering_name || '')}${r.driver_name ? ' covers for ' + esc(r.driver_name) : ''}${r.note ? ': ' + esc(r.note) : ''}</div>`;
  // A cover is read again each day it is shown: its driver may since be off, or no longer ready.
  if (r.state === 'Cover is off') return p + `<div class="small muted">${esc(`${r.covering_name || 'The covering driver'} is off that day. Choose someone else.`)}</div>`;
  if (r.state === 'Cover not ready') return p + `<div class="small muted">${esc(`${r.covering_name || 'The covering driver'} is not ready to drive${r.why ? ': ' + r.why : ''}.`)}</div>`;
  const why = r.state === 'Not ready' && r.why ? ' ' + r.why.charAt(0).toUpperCase() + r.why.slice(1) + '.' : '';
  return p + (COVER_SAYS[r.state] ? `<div class="small muted">${esc(COVER_SAYS[r.state] + why)}</div>` : '');
};
export const needsCover = r => ['Absent', 'Not ready', 'No driver', 'Asked off', 'Cover is off', 'Cover not ready'].includes(r.state);
export const hasCover = r => ['Covered', 'Cover is off', 'Cover not ready'].includes(r.state);
// Who could cover a route that day: ready, not off, not already covering, and not the route's own driver. A driver with
// a route of their own is listed with it; the server refuses them unless their route is covered too.
export const coverCandidates = (cov, route) => (cov.drivers || [])
  .filter(d => d.ready && d.absence !== 'Absent' && !d.covering && d.id !== route.driver)
  .map(d => ({ value: d.id, label: d.name + (d.route ? ` (drives ${d.route})` : '') + (d.absence ? ', asked off' : '') }));

// The fleet: the odometer as last read, and miles since the school year began when both readings are on file.
export const odometerCell = v => {
  if (v.odometer == null) return '<span class="muted">No reading</span>';
  const miles = v.year_start_odometer != null ? v.odometer - v.year_start_odometer : null;
  return `${num(v.odometer)}<div class="small muted">${v.odometer_on ? 'Read ' + esc(day(v.odometer_on)) : ''}${miles != null && miles > 0 ? `; ${num(miles)} miles this school year` : ''}</div>`;
};
export const todayCell = v => {
  const t = v.today || {}, k = ['Pre-trip', 'Post-trip'].filter(x => t[x]);
  return k.length ? k.map(x => pill(`${x} ${t[x].toLowerCase()}`, t[x] === 'Passed' ? 'ok' : 'bad')).join(' ') : '<span class="muted">None yet today</span>';
};
export const failedRow = f => ({ ...f, what: f.items || '', repair: f.work_order ? `${f.work_order}${f.work_order_status ? ', ' + f.work_order_status : ''}` : 'Not opened' });

// The inspection form: every item passed or failed, and a few words on each that failed. Critical items say so.
export const inspectionFields = items => items.flatMap(i => [
  // No item starts out passed: the driver answers each one.
  { name: `ok_${i.id}`, label: i.label + (i.critical ? ' (takes the bus out of service if it fails)' : ''), type: 'select', options: ['Passed', 'Failed'], blank: 'Choose', required: true },
  { name: `note_${i.id}`, label: 'What is wrong, if it failed', placeholder: 'Only if it failed' }]);
export const answersFrom = (f, items) => items.map(i => ({ item: i.id, ok: f[`ok_${i.id}`] === 'Passed' ? true : f[`ok_${i.id}`] === 'Failed' ? false : null,
  note: (f[`note_${i.id}`] || '').trim() || null }));
// Said before the server is asked, so the driver fixes it on the form.
export const answersMissing = (answers, items) => {
  const lab = Object.fromEntries(items.map(i => [i.id, i.label]));
  const blank = answers.filter(a => a.ok == null).map(a => lab[a.item]);
  if (blank.length) return `Say whether ${blank.join(', ')} passed or failed.`;
  const bad = answers.filter(a => a.ok === false && (a.note || '').length < 3).map(a => lab[a.item]);
  return bad.length ? `Say what is wrong with ${bad.join(', ')}.` : '';
};

// My bus: for each bus the driver drives today, what is done and what comes next.
export const nextInspection = (bus, checklist) => {
  const done = bus.done || {};
  if (!done['Pre-trip']) return (checklist['Pre-trip'] || []).length ? 'Pre-trip' : null;
  if (!done['Post-trip']) return (checklist['Post-trip'] || []).length ? 'Post-trip' : null;
  return null;
};
export const myBusSays = d => {
  if (!d.school_day) return 'Today is not a school day, so no inspection waits.';
  if (!(d.buses || []).length) return 'You are not driving a bus today. When you cover a route or are named on one, it shows here.';
  const c = d.check || {};
  if (c.ready === false && !c.none_required) return 'Transportation shows you as not ready to drive. Talk with your supervisor.';
  return 'Do the pre-trip before you leave, and the post-trip when the bus is back.';
};
export const doneCell = (bus, kind) => { const r = (bus.done || {})[kind]; return r ? pill(`${kind} ${r.toLowerCase()}`, r === 'Passed' ? 'ok' : 'bad') : pill(`${kind} to do`, 'warn'); };
