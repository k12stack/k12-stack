// Student Records: transfers between the district's campuses, and athletic teams with their checklist (0374). Loaded with
// the stack. A family's reason opens only for the people who decide, and each opening is logged by the server.
import { zone } from '../today.js';
import { main, esc, day, rpc, bind, toast, pill, status, table, kpis, head, card, formDialog, openDialog, closeDialog, whyNot, loadWords } from '../ui.js';
import { list, load, pick, send } from './sis.js';

const today = () => new Date().toLocaleDateString('en-CA', { timeZone: zone.tz });
export const room = r => !r || r.seats == null ? 'Not entered' : `${r.left} of ${r.seats} left`;
const settingsLink = '<a href="#/student_records/settings">Settings, Enrollment</a>';

async function transfersPage() {
  const r = await load('Transfers', 'transfers_overview'); if (!r) return;
  const reqs = list(r.requests), seats = list(r.seats), years = list(r.years), camps = list(r.campuses), kids = list(r.students), mine = camps.filter(c => c.mine), again = transfersPage;
  const waiting = reqs.filter(x => x.status === 'Asked');
  main().innerHTML = head('Transfers', 'Families ask for another campus. Someone who covers both campuses decides, with a reason the family reads. The student moves only after the family says yes.',
      r.can_manage ? '<button class="ghost" id="seat">Set seats</button> <button class="primary" id="paper">Enter a paper request</button>' : '') +
    (r.open ? '' : `<div class="notice">Families can't ask online yet. ${r.rules_written ? 'The rules are written; requests are switched off' : 'The district writes its own transfer rules first, and families read them before they ask'}. Student Services sets both on ${settingsLink}.</div>`) +
    kpis([{ label: 'Waiting for a decision', value: waiting.length, tone: waiting.length ? 'warn' : 'ok' }, { label: 'Offered, waiting for the family', value: reqs.filter(x => x.status === 'Offered').length },
      { label: 'Said yes, not moved yet', value: reqs.filter(x => x.status === 'Accepted').length }, { label: 'Moved', value: reqs.filter(x => x.status === 'Moved').length }]) +
    card('Requests', table(reqs, [{ h: 'Student', html: x => `<b>${esc(x.student)}</b><div class="small muted">Grade ${esc(x.grade || '?')} · ${x.by_family ? 'asked in the family portal' : 'paper request'}, ${esc(day(x.asked_at))}</div>` },
      { h: 'From', v: x => x.from }, { h: 'To', v: x => x.to }, { h: 'For', v: x => x.year }, { h: 'Seats', html: x => x.room?.seats == null ? '<span class="small muted">Not entered</span>' : pill(room(x.room), x.room.left > 0 ? 'ok' : 'warn') },
      { h: 'Status', html: x => status(x.status) + (x.starts_on ? `<div class="small muted">First day ${esc(day(x.starts_on))}</div>` : '') + (x.status === 'Offered' && x.answer_by ? `<div class="small muted">Answer by ${esc(day(x.answer_by))}</div>` : '') },
      { h: '', html: x => (x.can_decide ? `<button class="primary sm" data-decide="${esc(x.id)}" aria-label="Decide the request for ${esc(x.student)}">Decide</button>` : `<button class="ghost sm" data-open="${esc(x.id)}" aria-label="Open the request for ${esc(x.student)}">Open</button>`)
          + (x.can_answer ? ` <button class="ghost sm" data-answer="${esc(x.id)}" aria-label="Record the answer for ${esc(x.student)}">Record the answer</button>` : '') }], { empty: 'No transfer requests.' })) +
    card('Seats open to transfers', table(seats, [{ h: 'Campus', v: x => x.campus_name }, { h: 'School year', v: x => x.year_name }, { h: 'Grade', v: x => x.grade }, { h: 'Seats', num: true, v: x => x.seats }, { h: 'Offered or taken', num: true, v: x => x.taken },
      { h: 'Left', html: x => x.left > 0 ? esc(x.left) : pill(x.left, 'warn') }], { empty: 'No campus has entered seats. Set them here, or load them on Import.' }) +
      '<p class="small muted">Each campus enters its own. K12 Stack works out no capacity and puts no family ahead of another. Transfers a law requires, and transfers from other districts, are not built: UNVERIFIED — LEGAL REVIEW REQUIRED.</p>');
  bind('#seat', 'click', () => formDialog('Seats open to transfers', [{ name: 'campus', label: 'Campus', type: 'select', options: pick(mine) }, { name: 'year', label: 'School year', type: 'select', options: pick(years) },
    { name: 'grade', label: 'Grade', required: true, placeholder: 'K, 1, 2 ...' }, { name: 'seats', label: 'Seats', type: 'number', min: 0, required: true }], 'Save',
    f => send('save_transfer_seats', { p_campus: f.campus, p_year: f.year, p_grade: f.grade, p_seats: +f.seats }, 'Saved', again), 'How many students from other campuses this grade can take. Families are not shown the number.'));
  bind('#paper', 'click', () => formDialog('Enter a paper request', [{ name: 's', label: 'Student', type: 'select', options: pick(kids) }, { name: 'c', label: 'To campus', type: 'select', options: pick(camps) }, { name: 'y', label: 'School year', type: 'select', options: pick(years) },
    { name: 'w', label: 'Why the family is asking', type: 'textarea', required: true, full: true, help: 'Encrypted. Read only by the people who decide.' }], 'Enter',
    f => send('enter_transfer', { p_student: f.s, p_campus: f.c, p_year: f.y, p_reason: f.w }, 'Entered. Someone else decides it.', again)));
  bind('[data-open]', 'click', (e, b) => openTransfer(b.dataset.open, again)); bind('[data-decide]', 'click', (e, b) => openTransfer(b.dataset.decide, again));
  bind('[data-answer]', 'click', (e, b) => formDialog('Record the family’s answer', [{ name: 'a', label: 'They said', type: 'select', options: [{ value: 'yes', label: 'Yes, move the student' }, { value: 'no', label: 'No' }] },
    { name: 'h', label: 'How they answered', required: true, full: true, placeholder: 'Signed form, December 20' }], 'Record', f => send('answer_transfer', { p_id: b.dataset.answer, p_accept: f.a === 'yes', p_how: f.h },
      x => x.status === 'Moved' ? 'Recorded. The student has moved.' : x.status === 'Accepted' ? `Recorded. The student moves on ${day(x.starts_on)}.` : 'Recorded.', again), 'For a family that answered on paper. A yes changes the student’s enrollment.'));
}

async function openTransfer(id, again) {
  let d; try { d = await rpc('transfer_detail', { p_id: id }); } catch (e) { return toast(e.message, 'bad'); }
  if (!d?.allowed) return toast(d?.reason || whyNot('That request isn’t yours to open.'), 'bad');
  openDialog(`${d.student}: ${d.from} to ${d.to}`, `<p>${status(d.status)} <span class="small muted">Grade ${esc(d.grade || '?')}, ${esc(d.year)} · Seats: ${esc(room(d.room))}</span></p>
    ${d.check_orders ? '<div class="notice">A court order is on file for this student. Read it on Students before you decide.</div>' : ''}
    <h3>What the family wrote</h3><p>${esc(d.reason || 'Nothing on file.')}</p><p class="small muted">${esc([d.asked_by && `From ${d.asked_by}`, d.entered_by && `entered by ${d.entered_by}`].filter(Boolean).join(', '))}. Opening this was logged.</p>
    ${d.decision ? `<h3>What the family was told</h3><p>${esc(d.decision)}</p><p class="small muted">${esc(d.decided_by || '')}, ${esc(day(d.decided_at))}${d.starts_on ? ` · first day ${esc(day(d.starts_on))}` : ''}${d.answered_how ? ` · answered: ${esc(d.answered_how)}` : ''}</p>` : ''}
    ${d.office_note ? `<h3>Office note</h3><p>${esc(d.office_note)}</p>` : ''}
    ${d.can_decide ? `<form class="grid2" id="tdec"><label>Decision<select name="a"><option value="yes">Offer a place</option><option value="no">Do not approve</option></select></label>
      <label>First day at the new campus<input name="on" type="date" min="${today()}"><small>Needed to offer a place.</small></label>
      <label class="full">Reason the family reads<textarea name="why" rows="3" required></textarea></label><label class="full">Note for the office<textarea name="note" rows="2"></textarea><small>Encrypted. The family never sees it.</small></label>
      <div class="full formactions"><button type="button" class="ghost" id="tcan">Cancel</button><button class="primary">Send the decision</button></div></form>` : ''}`, dlg => {
    dlg.querySelector('#tcan')?.addEventListener('click', closeDialog);
    dlg.querySelector('#tdec')?.addEventListener('submit', e => { e.preventDefault(); const f = Object.fromEntries(new FormData(e.target).entries());
      send('decide_transfer', { p_id: d.id, p_approve: f.a === 'yes', p_reason: f.why, p_starts: f.a === 'yes' ? f.on || null : null, p_note: f.note || null },
        x => x.status === 'Offered' ? `Offered. Nobody moves until the family says yes.${x.room?.left < 0 ? ' That is more than the seats entered.' : ''}` : 'The family is told.', again); });
  });
}

// ---------------------------------------------------------------- Athletics
const STATE = { 'On file': 'ok', Missing: 'bad', Expired: 'bad' }, GRADES = { Yes: 'ok', No: 'bad', 'Not known': 'warn' };
const NOT_STATE = 'This is the district’s own checklist, not a ruling. State athletic rules are not read here: UNVERIFIED — LEGAL REVIEW REQUIRED.';
const SEASON = v => ({ name: 'w', label: 'First day of the season', type: 'date', value: v || '', help: 'Families hear by email in the days before it if a form is missing. Leave it empty for no email.' });
let openTeam = null;

async function athleticsPage() {
  const r = await load('Athletics', 'athletics_overview'); if (!r) return;
  const teams = list(r.teams), again = athleticsPage;
  main().innerHTML = head('Athletics', `Teams, who is on them, and what is on file for each student. ${NOT_STATE}`, r.can_manage ? '<button class="ghost" id="nform">Add a form</button> <button class="primary" id="nteam">Add a team</button>' : '') +
    (r.can_manage && !r.physical_days ? '<div class="notice">The district hasn’t said how many days a physical counts for, so none is ever shown as out of date. Student Services sets it on <a href="#/student_records/settings">Settings, Athletics</a>.</div>' : '') +
    card('Teams', table(teams, [{ h: 'Team', html: t => `<b>${esc(t.name)}</b><div class="small muted">${esc(t.sport)} · ${esc(t.campus)}</div>` }, { h: 'School year', html: t => esc(t.year) + (t.season_on ? `<div class="small muted">Starts ${esc(day(t.season_on))}</div>` : '') }, { h: 'Coaches', v: t => list(t.coaches).join(', ') || 'None yet' },
      { h: 'Students', num: true, v: t => t.players }, { h: 'Checklist complete', html: t => pill(`${t.ready} of ${t.players}`, t.ready === t.players ? 'ok' : 'warn') }, { h: 'Status', html: t => status(t.status) },
      { h: '', html: t => `<button class="ghost sm" data-team="${esc(t.id)}" aria-label="Open ${esc(t.name)}">Open</button>${r.can_manage ? ` <button class="ghost sm" data-chteam="${esc(t.id)}" aria-label="Change ${esc(t.name)}">Change</button>` : ''}` }], { empty: r.can_manage ? 'No teams yet. Add one.' : 'You are not on a team yet. A campus leader adds coaches.' })) +
    card('What the district asks for', table([{ label: 'Physical', days: r.physical_days, active: true }, ...list(r.forms)], [{ h: 'Item', html: f => `<b>${esc(f.label)}</b>` }, { h: 'Counts for', v: f => f.days ? `${f.days} days` : 'No end set' }, { h: 'Asked for', v: f => f.active ? 'Yes' : 'No longer' },
      ...(r.can_manage ? [{ h: '', html: f => f.key ? `<button class="ghost sm" data-chform="${esc(f.key)}" aria-label="Change ${esc(f.label)}">Change</button>` : '' }] : [])], { search: false }) +
      '<p class="small muted">For a physical, K12 Stack keeps that it is on file and its date. Never what it found: the paper stays with the people who keep it.</p>');
  bind('[data-team]', 'click', (e, b) => { openTeam = b.dataset.team; teamPage(openTeam); });
  bind('#nteam', 'click', () => formDialog('Add a team', [{ name: 'c', label: 'Campus', type: 'select', options: pick(list(r.campuses)) }, { name: 'y', label: 'School year', type: 'select', options: pick(list(r.years)) },
    { name: 's', label: 'Sport or activity', required: true }, { name: 'n', label: 'Team name', required: true }, SEASON()], 'Add', f => send('save_athletic_team', { p_id: null, p_campus: f.c, p_year: f.y, p_sport: f.s, p_name: f.n, p_season: f.w || '' }, 'Team added', again)));
  bind('[data-chteam]', 'click', (e, b) => { const t = teams.find(x => x.id === b.dataset.chteam);
    formDialog('Change a team', [{ name: 's', label: 'Sport or activity', required: true, value: t.sport }, { name: 'n', label: 'Team name', required: true, value: t.name }, { name: 'st', label: 'Status', type: 'select', value: t.status, options: ['Active', 'Closed'] }, SEASON(t.season_on)], 'Save',
      f => send('save_athletic_team', { p_id: t.id, p_campus: t.campus_id, p_year: t.year_id, p_sport: f.s, p_name: f.n, p_status: f.st, p_season: f.w || '' }, 'Saved', again), `${esc(t.campus)}, ${esc(t.year)}. A closed team keeps its roster, and it can be opened again.`); });
  bind('[data-chform]', 'click', (e, b) => { const x = list(r.forms).find(q => q.key === b.dataset.chform);
    formDialog('Change a form', [{ name: 'l', label: 'What the form is', required: true, value: x.label }, { name: 'd', label: 'Days it counts for', type: 'number', min: 0, value: String(x.days || 0), help: '0 means it does not run out.' },
      { name: 'a', label: 'Asked for', type: 'select', value: x.active ? 'Yes' : 'No longer', options: ['Yes', 'No longer'] }], 'Save',
      f => send('save_athletic_form', { p_key: x.key, p_label: f.l, p_days: +f.d || 0, p_active: f.a === 'Yes' }, 'Saved', again), 'A form no longer asked for comes off every checklist. The dates already recorded stay.'); });
  bind('#nform', 'click', () => formDialog('Add a form', [{ name: 'l', label: 'What the form is', required: true, placeholder: 'Parent permission' }, { name: 'd', label: 'Days it counts for', type: 'number', min: 0, value: '0', help: '0 means it does not run out.' }], 'Add',
    f => send('save_athletic_form', { p_key: null, p_label: f.l, p_days: +f.d || 0 }, 'Added', again), 'One list for the whole district. The district decides what is on it.'));
}

async function teamPage(id) {
  let t; try { t = await rpc('athletic_team', { p_team: id }); } catch (e) { t = { reason: e.kind === 'denied' ? '' : loadWords(e) }; }
  if (!t?.allowed) { openTeam = null; toast(t?.reason || whyNot('That team isn’t yours to open.'), 'bad'); return athleticsPage(); }
  const rows = list(t.roster), again = () => teamPage(id), items = rows[0]?.items || [];
  const cell = (r, k) => { const i = r.items.find(x => x.item === k) || {}; const p = pill(i.state || 'Missing', STATE[i.state] || 'bad') + (i.dated ? `<div class="small muted">${esc(day(i.dated))}${i.ends ? ` to ${esc(day(i.ends))}` : ''}</div>` : '');
    return t.can_manage ? `${p} <button class="ghost sm" data-rec="${esc(r.student)}|${esc(k)}" aria-label="Record ${esc(i.label)} for ${esc(r.name)}">Record</button>` : p; };
  main().innerHTML = head(t.name, `${esc(t.sport)}, ${esc(t.campus)}, ${esc(t.year)}. ${NOT_STATE}`, '<button class="ghost" id="back">All teams</button>' + (t.can_manage ? ' <button class="ghost" id="coach">Coaches</button> <button class="primary" id="player">Add a student</button>' : '')) +
    `<p>Coaches: ${esc(list(t.coaches).map(c => c.name).join(', ') || 'none yet')}</p>` +
    table(rows, [{ h: 'Student', html: r => `<b>${esc(r.name)}</b><div class="small muted">Grade ${esc(r.grade || '?')}</div>` }, ...items.map(i => ({ h: i.label, html: r => cell(r, i.item) })),
      { h: 'Passing every class', html: r => pill(r.grades, GRADES[r.grades]) }, { h: 'Checklist', html: r => r.ready ? pill('Complete', 'ok') : pill('Not complete', 'warn') },
      ...(t.can_manage ? [{ h: '', html: r => `<button class="ghost sm" data-off="${esc(r.student)}" aria-label="Take ${esc(r.name)} off the team">Take off</button>` }] : [])], { empty: 'Nobody on this team yet.' }) +
    '<p class="small muted">Passing every class is yes or no, from the last report card that closed. No grade is shown here.</p>';
  bind('#back', 'click', () => { openTeam = null; athleticsPage(); });
  bind('#player', 'click', () => formDialog('Add a student', [{ name: 's', label: 'Student', type: 'select', options: pick(list(t.students), s => `${s.name} (grade ${s.grade || '?'})`) }], 'Add', f => send('set_team_player', { p_team: id, p_student: f.s, p_on: true }, 'Added', again)));
  bind('[data-off]', 'click', (e, b) => formDialog('Take this student off the team', [], 'Take off', () => send('set_team_player', { p_team: id, p_student: b.dataset.off, p_on: false }, 'Taken off', again)));
  bind('#coach', 'click', () => { const on = list(t.coaches).map(c => c.id);
    formDialog('Coaches', [{ name: 'p', label: 'Person', type: 'select', options: pick(list(t.staff), s => s.name + (on.includes(s.id) ? ' (coach)' : '')) }, { name: 'a', label: 'Change', type: 'select', options: [{ value: 'on', label: 'Make a coach' }, { value: 'off', label: 'Remove as a coach' }] }], 'Save',
      f => send('set_team_coach', { p_team: id, p_person: f.p, p_on: f.a === 'on' }, 'Saved', again), 'A coach sees this team’s checklist and nothing else in Student Records.'); });
  bind('[data-rec]', 'click', (e, b) => { const [s, k] = b.dataset.rec.split('|'), i = rows.find(r => r.student === s).items.find(x => x.item === k) || {};
    formDialog(`${i.label} on file`, [{ name: 'd', label: 'Date on the form', type: 'date', value: i.dated || today(), help: 'Leave it empty to say it is not on file.' }], 'Save', f => send('record_athletic_item', { p_student: s, p_item: k, p_dated: f.d || null }, 'Saved', again),
      'Record the date only. Nothing about what the form says is kept.'); });
}

export default { Transfers: transfersPage, Athletics: () => { openTeam = null; return athleticsPage(); } };
