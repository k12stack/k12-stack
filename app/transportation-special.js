// Special transportation and incidents (Transportation phase 9, 0246): what the screens say from an answer of the server,
// and the forms they ask with. The server decides everything (tr_special, tr_record_need, tr_need_reveal, tr_my_run_needs,
// tr_set_run_aide, tr_incidents, tr_incident, tr_report_incident, tr_file_referral, tr_record_collision, tr_close_incident,
// tr_record_drill, tr_drills); this only words it and gathers what a person types.
// A plan's own details stay in Student Records. What the ride needs opens one rider at a time, and a student is sent as an id.
import { esc, when, pill } from './ui.js';

const YN = ['No', 'Yes'];
const yn = v => v ? 'Yes' : 'No';
const and = parts => parts.length < 2 ? parts.join('') : parts.slice(0, -1).join(', ') + ', and ' + parts[parts.length - 1];
const cap = t => t.charAt(0).toUpperCase() + t.slice(1);
const RESTRAINT = { 'Car seat': 'a car seat', 'Safety vest': 'a safety vest', 'Other restraint': 'another kind of restraint' };

// What one rider's ride needs, in words: "A wheelchair spot, a safety vest, and an aide on the bus."
export const needText = n => {
  const parts = [n?.wheelchair && 'a wheelchair spot', n?.restraint && (RESTRAINT[n.restraint] || 'a restraint'),
    n?.aide && 'an aide on the bus', n?.door_to_door && 'pickup and drop-off at home'].filter(Boolean);
  return (parts.length ? cap(and(parts)) + '.' : 'Nothing recorded.') + (n?.has_note ? ' The note says more.' : '');
};

// The record form. The plan's own pages stay in Student Records; this keeps only what the ride needs.
export const needFields = (o, n) => [
  { name: 'plan', label: 'The plan that requires it', type: 'select', options: o.plans || [], value: n?.plan, required: true,
    help: 'Student Records must show this plan in force for the student.' },
  { name: 'plan_date', label: 'Date of the plan or meeting', type: 'date', value: n?.plan_date || '' },
  { name: 'wheelchair', label: 'Rides in a wheelchair', type: 'select', options: YN, value: yn(n?.wheelchair) },
  { name: 'restraint', label: 'Car seat, vest or other restraint', type: 'select', blank: 'None', options: o.restraints || [], value: n?.restraint || '' },
  { name: 'aide', label: 'An aide rides with them', type: 'select', options: YN, value: yn(n?.aide) },
  { name: 'door_to_door', label: 'Picked up and dropped off at home', type: 'select', options: YN, value: yn(n?.door_to_door) },
  { name: 'note', label: 'Note for the driver and aide', type: 'textarea', full: true, value: n?.note || '',
    help: 'Only what the people on the bus need to do, such as how to help with the vest. Write no diagnosis. It is kept locked and opens with a reason.' }];
export const needFrom = f => Object.fromEntries(Object.entries({
  plan: f.plan, plan_date: f.plan_date || null, wheelchair: f.wheelchair === 'Yes', restraint: f.restraint || null,
  aide: f.aide === 'Yes', door_to_door: f.door_to_door === 'Yes', note: (f.note || '').trim() || null }).filter(([, v]) => v !== null && v !== undefined && v !== ''));

// A run's checks from the server, as the check list (app/ui.js checks): a stop, a look, or fine.
const FIX = { 'Wheelchair spots': 'Put a bus with enough wheelchair spots on the route, on Fleet or Stops and routes.',
  Aide: 'Name an aide on this run.', Restraints: 'Ask the driver to check before the run.' };
export const runChecks = run => (run?.checks || []).map(c => ({ name: c.label, text: c.detail, ok: c.tone === 'ok' ? true : c.tone === 'bad' ? false : undefined,
  ...(c.tone !== 'ok' && FIX[c.label] ? { fix: FIX[c.label] } : {}) }));

export const specialSays = () => 'Riders whose plan in Student Records requires something of the ride, and what each run lacks, in counts for routing. What a rider needs opens one rider at a time, with a reason, and each opening is written down.';

// The incident form: what happened, when, where on the bus, and up to three riders of the run. Students go as ids.
export const incidentFields = (o, riders) => {
  const pick = (riders || []).map(r => ({ value: r.student, label: r.name }));
  const now = new Date(Date.now() - new Date().getTimezoneOffset() * 60000).toISOString().slice(0, 16);
  return [
    { name: 'kind', label: 'Kind', type: 'select', options: o.kinds || [], required: true },
    { name: 'at', label: 'When', type: 'datetime-local', value: now, required: true },
    { name: 'where', label: 'Where on the bus or route', help: 'Such as "back seats" or "Elm and 5th stop".' },
    { name: 'what', label: 'What happened', type: 'textarea', required: true, full: true,
      help: 'What you saw and did, in a few sentences. It is kept locked. Name a student below, not here.' },
    ...(pick.length ? [1, 2, 3].map(i => ({ name: `student_${i}`, label: `Student involved ${i === 1 ? '' : i}`.trim(), type: 'select', blank: 'None', options: pick })) : [])];
};
export const incidentFrom = (f, where) => {
  const students = [...new Set([f.student_1, f.student_2, f.student_3].filter(Boolean))];
  return Object.fromEntries(Object.entries({ ...(where?.run ? { run: where.run } : { vehicle: where?.vehicle }), kind: f.kind,
    at: f.at ? new Date(f.at).toISOString() : null, where: (f.where || '').trim() || null, what: (f.what || '').trim(), students })
    .filter(([, v]) => v !== null && v !== undefined));
};

// Injuries in a collision, typed one a line as "who, injury, belt worn": "Student, bruised arm, yes". No names.
const WHO = { student: 'Student', adult: 'Adult' }, BELT = { yes: 'Yes', no: 'No', 'not known': 'Not known' };
export const injuriesFrom = text => {
  const list = [];
  for (const line of String(text || '').split('\n').map(l => l.trim()).filter(Boolean)) {
    const [w, injury, b] = line.split(',').map(x => (x || '').trim());
    const who = WHO[(w || '').toLowerCase()], belt = BELT[(b || '').toLowerCase()];
    if (!who || !injury || !belt) return { bad: `"${line}" should read like "Student, bruised arm, yes": student or adult, the injury, and yes, no or not known for a belt. No names.` };
    list.push({ who, injury, belt });
  }
  return { list };
};
export const injuriesText = list => (list || []).map(j => `${j.who}, ${j.injury}, ${j.belt}`).join('\n');
export const collisionFields = c => [
  { name: 'belts', label: 'Seat belts on the bus', type: 'select', options: ['Lap and shoulder (three-point)', 'Lap only', 'None'], value: c?.belts || '', required: true },
  { name: 'students', label: 'Students involved', type: 'number', min: 0, value: c?.students ?? '', required: true },
  { name: 'adults', label: 'Adults involved', type: 'number', min: 0, value: c?.adults ?? '', required: true },
  { name: 'injuries', label: 'Injuries, one a line', type: 'textarea', full: true, value: injuriesText(c?.injuries),
    help: 'Student or adult, the injury, and whether a belt was worn: "Student, bruised arm, yes". Leave empty when no one was hurt.' }];
export const collisionFrom = f => {
  const j = injuriesFrom(f.injuries);
  return j.bad ? { bad: j.bad } : { p: { belts: f.belts, students: Number(f.students), adults: Number(f.adults), injuries: j.list } };
};

export const incidentGroups = list => ({ open: list.filter(i => i.status !== 'Closed'), closed: list.filter(i => i.status === 'Closed') });
export const incidentPill = s => s === 'Referred' ? pill('Sent to the campus', 'warn') : s === 'Open' ? pill('Open', 'warn') : pill(s);
export const incidentFacts = i => [
  ['Incident', `${esc(i.number)}, ${esc(i.kind)} ${incidentPill(i.status)}`], ['When', esc(when(i.at))],
  ...(i.where ? [['Where', esc(i.where)]] : []), ...(i.run ? [['Run', esc(i.run)]] : []), ...(i.bus ? [['Bus', esc(i.bus)]] : []),
  ...(i.campus_name ? [['Campus', esc(i.campus_name)]] : []), ['Reported by', esc(i.reported_by || '')], ['What happened', esc(i.what || '')],
  ...(i.closed_note ? [['Closed', esc(i.closed_note)]] : [])];

export const incidentsSays = o => o.office
  ? 'Every incident on a bus or route, for the Transportation office. What happened and who opens one incident at a time, and each opening is written down.'
  : 'Incidents you reported, and those sent to your campus for discipline. What happened and who opens one at a time, and each opening is written down.';

export const drillFields = runs => [
  { name: 'run', label: 'Run', type: 'select', options: (runs || []).map(r => ({ value: r.id, label: r.name })), required: true },
  { name: 'day', label: 'Day', type: 'date', required: true }, { name: 'riders', label: 'Riders on the bus', type: 'number', min: 0, required: true },
  { name: 'note', label: 'Note', full: true, help: 'Such as which door was used, or how long it took.' }];

// The line My bus adds for an aide: what the screen is for when they drive no bus.
export const myBusLine = d => !d.driver && (d.runs || []).length ? 'You are the aide on the runs below. Open a run to see what its riders need.' : null;
