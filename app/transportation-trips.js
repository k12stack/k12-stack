// Field and activity trips (Transportation phase 8, 0245): what the Trips screen says from an answer of the server, and
// the forms it asks with. The server decides everything (tr_trips, tr_trip, tr_request_trip, tr_assign_trip,
// tr_decide_trip, tr_cancel_trip, tr_complete_trip, tr_save_trip_rate); this only words it and gathers what a person types.
// A trip carries ids, counts and money. No student is named on it, and nothing here asks for one.
import { zone } from './today.js';
import { esc, num, day, when, pill, stackOn } from './ui.js';

export const STATUS_TONE = { Requested: 'warn', Approved: 'ok', Denied: 'bad', Cancelled: '', Completed: 'ok' };
export const statusPill = s => pill(s === 'Requested' ? 'Waiting' : s, STATUS_TONE[s] ?? '');

// Money as the server stores it, in dollars: "$1,234.50". Nothing when there is no amount.
export const money = v => v == null || v === '' || Number.isNaN(Number(v)) ? ''
  : '$' + Number(v).toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 });

const clock = d => new Date(d).toLocaleTimeString('en-US', { timeZone: zone.tz, hour: 'numeric', minute: '2-digit' });
const sameDay = (a, b) => new Date(a).toDateString() === new Date(b).toDateString();
// When a trip goes: "Thu, Jan 7, 9:00 AM to 2:00 PM", or both days in full when it comes back another day.
export const tripWhen = t => !t?.leaves_at ? '' : sameDay(t.leaves_at, t.returns_at)
  ? `${when(t.leaves_at)} to ${clock(t.returns_at)}` : `${when(t.leaves_at)} to ${when(t.returns_at)}`;

// Who is going, in counts: "50 students, 6 adults, 1 needing a wheelchair spot".
export const riders = t => [`${num(t.students)} student${t.students === 1 ? '' : 's'}`, `${num(t.adults)} adult${t.adults === 1 ? '' : 's'}`,
  ...(t.wheelchair ? [`${num(t.wheelchair)} needing a wheelchair spot`] : [])].join(', ');

// The estimate in words, from the server's estimate: what it counts and what it leaves out.
export const estimateText = e => {
  if (!e) return 'No estimate.';
  if (e.amount == null) return 'No estimate yet: Transportation has not set what a trip costs.';
  const miss = e.missing || [], left = [miss.includes('miles') && 'mileage, since the request gives no miles',
    miss.includes('mile_rate') && 'mileage, since no rate per mile is set', miss.includes('hour_rate') && 'driver time, since no rate per hour is set',
    miss.includes('overnight') && 'driver time, since the trip is out overnight'].filter(Boolean);
  return `About ${money(e.amount)}, for ${num(e.vehicles)} vehicle${e.vehicles === 1 ? '' : 's'} ${e.basis === 'Buses assigned' ? 'on the trip' : 'it would take'}.` +
    (left.length ? ` It leaves out ${left.join(' and ')}.` : '');
};

// The line under the screen's title, for the person reading it.
export const tripsSays = o => o.can?.schedule
  ? 'Trips any campus asks a bus for. Put buses and drivers on each, and the requester\'s supervisor or principal, a chief or the superintendent approves it.'
  : 'Ask for a bus for a field trip or an activity. Transportation puts a bus and a driver on it, then your supervisor or principal approves it.';

// The trips, split as a person looks for them: waiting, approved and still ahead, and the rest.
export const groups = trips => ({
  waiting: trips.filter(t => t.status === 'Requested'),
  ahead: trips.filter(t => t.status === 'Approved'),
  earlier: trips.filter(t => !['Requested', 'Approved'].includes(t.status)),
});

// The request form. Campuses and budget accounts come from the server's answer.
export const requestFields = o => [
  { name: 'purpose', label: 'What the trip is for', required: true, full: true, help: 'A few words, such as "Science museum, 5th grade". Name no student.' },
  { name: 'destination', label: 'Where it goes', required: true, full: true },
  { name: 'campus', label: 'Campus it leaves from', type: 'select', options: (o.campuses || []).map(c => ({ value: c.id, label: c.name })), required: true },
  { name: 'kind', label: 'Kind of trip', type: 'select', options: [{ value: 'Field trip', label: 'Field trip' }, { value: 'Extracurricular', label: 'Extracurricular activity' }], value: 'Field trip' },
  { name: 'day', label: 'Day', type: 'date', required: true }, { name: 'return_day', label: 'Day it comes back', type: 'date', help: 'Only when it is not the same day.' },
  { name: 'leaves', label: 'Leaves at', type: 'time', required: true }, { name: 'returns', label: 'Back at', type: 'time', required: true },
  { name: 'students', label: 'Students', type: 'number', min: 0, required: true }, { name: 'adults', label: 'Adults', type: 'number', min: 0, value: 0 },
  { name: 'wheelchair', label: 'Riders needing a wheelchair spot', type: 'number', min: 0, value: 0 },
  { name: 'miles', label: 'Round-trip miles', type: 'number', min: 0, step: '0.1', help: 'There and back, about. It makes the estimate fuller.' },
  // With no chart of accounts here, the account is written the way the finance office writes it (0513)
  stackOn('business_office') ? { name: 'account', label: 'Budget account that pays', type: 'select', required: true,
    options: (o.accounts || []).map(a => ({ value: a.id, label: `${a.key} ${a.name || ''}`.trim() })) }
    : { name: 'account', label: 'Budget account that pays', required: true, full: true, help: 'As your finance office writes it, such as 199-11-6412.' }];
export const requestFrom = f => Object.fromEntries(Object.entries(f).filter(([, v]) => v !== '' && v != null));

// The assign form: one row of vehicle, driver and counts for each vehicle, up to `rows` of them.
export const assignFields = (trip, d, rows) => {
  const vs = (d.choices?.vehicles || []).map(v => ({ value: v.id, label: v.label + (v.status !== 'In service' ? ` (${v.status.toLowerCase()})` : '') }));
  const ds = (d.choices?.drivers || []).map(x => ({ value: x.id, label: x.label }));
  const a = d.assigned || [];
  return Array.from({ length: rows }, (_, i) => [
    { name: `vehicle_${i}`, label: `Vehicle ${i + 1}`, type: 'select', blank: 'None', options: vs, value: a[i]?.vehicle },
    { name: `driver_${i}`, label: 'Driver', type: 'select', blank: 'No driver yet', options: ds, value: a[i]?.driver },
    { name: `students_${i}`, label: 'Students on it', type: 'number', min: 0, value: a[i]?.students ?? (i === 0 && !a.length ? trip.students : 0) },
    { name: `adults_${i}`, label: 'Adults on it', type: 'number', min: 0, value: a[i]?.adults ?? (i === 0 && !a.length ? trip.adults : 0) }]).flat();
};
export const vehiclesFrom = (f, rows) => Array.from({ length: rows }, (_, i) => i).filter(i => f[`vehicle_${i}`])
  .map(i => ({ vehicle: f[`vehicle_${i}`], driver: f[`driver_${i}`] || null, students: Number(f[`students_${i}`] || 0), adults: Number(f[`adults_${i}`] || 0) }));
// A hint before sending; the server checks again and decides.
export const assignMissing = (list, trip) => {
  if (!list.length) return 'Choose at least one vehicle.';
  const s = list.reduce((n, v) => n + v.students, 0), a = list.reduce((n, v) => n + v.adults, 0);
  if (s !== trip.students || a !== trip.adults) return `The vehicles carry ${s} students and ${a} adults. The trip has ${trip.students} and ${trip.adults}.`;
  return '';
};

// The facts at the top of a trip.
export const tripFacts = (t, e) => [
  ['Trip', `${esc(t.id)}, ${esc(t.kind)} ${statusPill(t.status)}`], ['What for', esc(t.purpose)], ['Where', esc(t.destination)],
  ['When', esc(tripWhen(t))], ['From', esc(t.campus_name || '')], ['Who is going', esc(riders(t))],
  ['Round-trip miles', t.miles == null ? '<span class="muted">Not given</span>' : esc(num(t.miles))],
  ['Budget account', esc(t.account_name || '')], ['Asked by', esc(t.requested_by || '')],
  ['Cost', t.status === 'Completed' ? `${esc(money(t.actual_cost))} for ${esc(num(t.actual_miles))} miles and ${esc(num(t.actual_hours))} driver hours`
    : t.estimate != null ? `${esc(money(t.estimate))}, the estimate kept at approval` : esc(estimateText(e))],
  ...(t.decided_by ? [[t.status === 'Denied' ? 'Denied by' : 'Approved by', esc(t.decided_by) + (t.decision_note ? `: ${esc(t.decision_note)}` : '')]] : []),
  ...(t.cancel_reason ? [['Cancelled', `${esc(t.cancelled_by || '')}: ${esc(t.cancel_reason)}`]] : [])];

// The rates, newest first within each kind, for the office.
export const rateRows = rates => (rates || []).map(r => ({ ...r, amount_text: money(r.amount) + (r.kind === 'Per mile' ? ' a mile' : ' an hour'), from: day(r.starts_on) }));
