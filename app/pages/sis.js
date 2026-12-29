// Student Records Stack: the SIS screens (work order docs/work-orders/2026-12-04-sis.md). Each screen reads one
// server function and never a student table: restricted fields arrive masked, and a reveal is a logged act.
import { sigStrip } from '../sigsend.js';
import { main, esc, day, when, rpc, act, bind, toast, pill, status, table, kpis, head, card, formDialog, openDialog, closeDialog, problem, whyNot, noAccess, belongsTo } from '../ui.js';
import { part } from '../parts.js';
import { todayIso, zone, districtIso, nowBox } from '../today.js';

export const list = v => Array.isArray(v) ? v : (typeof v === 'string' ? JSON.parse(v || '[]') : []);
export const CLASS = { directory: ['Directory', ''], education: ['Education record', ''], restricted: ['Restricted', 'warn'], high: ['Highly restricted', 'bad'] };
export const cls = c => pill((CLASS[c] || [c])[0], (CLASS[c] || [])[1]);
// One overview call per screen; a refusal or an error becomes the page's notice.
export async function load(title, fn, params = {}) {
  try { const r = await rpc(fn, params); if (!r || r.allowed === false) { if (r?.reason) main().innerHTML = head(title) + `<div class="notice">${esc(r.reason)}</div>`; else noAccess(title, belongsTo('Student Services')); return null; } return r; }
  catch (e) { main().innerHTML = head(title) + problem(e); return null; }
}
// Asks why, reveals one value once, and shows it in a dialog. The server logs it.
export function reveal(tbl, col, row, label) {
  formDialog(`Show ${label}`, [{ name: 'reason', label: 'Why do you need it?', required: true, full: true, help: 'Kept with the access log.' }], 'Show', async f => {
    try { const r = await rpc('reveal_student_field', { p_tbl: tbl, p_col: col, p_row: row, p_reason: f.reason });
      if (r.allowed === false) return toast(r.reason, 'bad');
      openDialog(r.label, `<p class="big"><b>${esc(r.value ?? 'Nothing on file')}</b></p><p class="small muted">Shown once. This was logged.</p><p class="formactions"><button class="primary" id="rvx">Done</button></p>`,
        d => d.querySelector('#rvx').addEventListener('click', closeDialog));
    } catch (e) { toast(e.message, 'bad'); }
  }, 'Masked fields are shown one at a time, to people whose role needs them.');
}
const csv = rows => { const k = Object.keys(rows[0] || {}); const q = v => `"${String(v ?? '').replace(/"/g, '""')}"`;
  return [k.join(','), ...rows.map(r => k.map(c => q(Array.isArray(r[c]) ? r[c].join('; ') : r[c])).join(','))].join('\n'); };
function save(name, text) { const a = document.createElement('a'); a.href = URL.createObjectURL(new Blob([text], { type: 'text/csv' })); a.download = name; a.click(); }

async function protectionPage() {
  const r = await load('Data protection', 'sis_protection_overview'); if (!r) return;
  const exports = list(r.exports), shares = list(r.shares), fields = list(r.fields), log = list(r.log), kinds = list(r.kinds);
  const waiting = exports.filter(x => x.status === 'Waiting');
  main().innerHTML = head('Data protection',
      'Every student field has a class. Restricted fields are masked until someone with the role asks, with a reason. Exports state a purpose and a destination, and large or sensitive ones wait for a second person.',
      r.can_export ? '<button class="primary" id="newexport">Ask for an export</button>' : '') +
    kpis([{ label: 'Exports waiting', value: waiting.length, tone: waiting.length ? 'warn' : 'ok', sub: 'for a second person' },
          { label: 'Shares turned on', value: shares.filter(s => s.enabled).length, sub: `of ${shares.length} to other offices` },
          { label: 'Restricted fields', value: fields.filter(f => f.class === 'restricted' || f.class === 'high').length, sub: 'masked or encrypted' },
          { label: 'Sensitive acts logged', value: log.length, sub: r.manager ? 'latest 100' : 'visible to Student Services' }]) +
    card('Exports', table(exports, [
      { h: 'What', html: x => `<b>${esc(kinds.find(k => k.kind === x.kind)?.label || x.kind)}</b><div class="small muted">${esc(x.purpose)}</div>` },
      { h: 'Students', v: x => x.count }, { h: 'Going to', v: x => x.destination },
      { h: 'Includes', html: x => list(x.classes).map(cls).join(' ') }, { h: 'Asked by', html: x => `${esc(x.who || '')}<div class="small muted">${when(x.at)}</div>` },
      { h: 'Status', html: x => status(x.status) },
      { h: '', html: x => x.status === 'Waiting' && !x.mine && r.can_approve ? `<button class="ghost sm" data-ok="${x.id}">Approve</button> <button class="ghost sm" data-no="${x.id}">Refuse</button>`
          : x.status === 'Ready' && x.mine ? `<button class="primary sm" data-dl="${x.id}">Download</button>` : '' }],
      { empty: 'No exports yet.' })) +
    card('What other offices may read', table(shares, [
      { h: 'Share', html: s => `<b>${esc(s.label)}</b><div class="small muted">to the ${esc(s.consumer)} stack</div>` },
      { h: 'Fields', v: s => list(s.fields).join(', ') }, { h: 'Includes', html: s => list(s.classes).map(cls).join(' ') },
      { h: 'Status', html: s => pill(s.enabled ? 'On' : 'Off', s.enabled ? 'ok' : '') },
      { h: '', html: s => r.manager ? `<button class="ghost sm" data-share="${esc(s.key)}" data-on="${s.enabled ? '' : '1'}">${s.enabled ? 'Turn off' : 'Turn on'}</button>` : '' }],
      { empty: 'No shares defined.', search: false }) + '<p class="small muted">No other office opens student records themselves. Each gets a named share with the fewest details it needs, and never program or disability detail.</p>') +
    card('Field classes', table(fields, [{ h: 'Field', html: f => `<b>${esc(f.label)}</b><div class="small muted">${esc(f.tbl)}.${esc(f.col)}</div>` },
      { h: 'Class', html: f => cls(f.class) },
      { h: 'On screen', v: f => ({ none: 'Shown', year: 'Year only', last4: 'Last four', initial: 'First letter', hidden: 'Hidden' })[f.mask] }], { search: false })) +
    (r.manager ? card('Access review', r.review
        ? `<p class="small">Due ${day(r.review.due)}. Anything not confirmed by then lapses.</p>` + table(list(r.review.items), [{ h: 'Person', v: i => i.name }, { h: 'Permission', v: i => i.label },
            { h: '', html: i => i.confirmed ? pill('Confirmed', 'ok') : `<button class="ghost sm" data-confirm="${i.person}|${esc(i.capability)}">Confirm</button>` }], { search: false })
        : '<p class="small">No review is open.</p><button class="ghost" id="openreview">Start an access review</button>') +
      card('Access log', table(log, [{ h: 'When', v: l => when(l.at) }, { h: 'Who', v: l => l.who }, { h: 'Did', html: l => pill(({ reveal: 'Revealed', decrypt: 'Opened', export: 'Exported', break_glass: 'Emergency access', share: 'Shared' })[l.action] || l.action, l.action === 'break_glass' ? 'bad' : '') },
        { h: 'Student', v: l => l.student || '' }, { h: 'Field', v: l => l.field || '' }, { h: 'Reason', v: l => l.reason || '' }], { empty: 'Nothing logged yet.' })) : '');
  bind('#newexport', 'click', () => formDialog('Ask for an export', [
    { name: 'kind', label: 'What', type: 'select', options: kinds.map(k => ({ value: k.kind, label: k.label })) },
    { name: 'destination', label: 'Where is it going?', required: true, placeholder: 'Printed, a vendor, a state system' },
    { name: 'purpose', label: 'What is it for?', type: 'textarea', required: true, full: true }], 'Ask', async f => {
      const x = await rpc('request_student_export', { p_kind: f.kind, p_purpose: f.purpose, p_destination: f.destination });
      if (x.allowed === false) return toast(x.reason, 'bad');
      closeDialog(); toast(x.status === 'Ready' ? `Ready. ${x.warning}` : `Waiting for a second person. ${x.warning}`, 'ok'); protectionPage();
    }, 'You get the students at your campuses. The purpose and destination are kept with the log, and each student\'s record shows the export.'));
  bind('[data-ok]', 'click', (e, b) => act('decide_student_export', { p_id: b.dataset.ok, p_approve: true }, 'Approved'));
  bind('[data-no]', 'click', (e, b) => act('decide_student_export', { p_id: b.dataset.no, p_approve: false }, 'Refused'));
  bind('[data-dl]', 'click', async (e, b) => { const x = await rpc('download_student_export', { p_id: b.dataset.dl });
    if (x.allowed === false) return toast(x.reason, 'bad'); save(`${x.kind}.csv`, csv(list(x.rows))); protectionPage(); });
  bind('[data-share]', 'click', (e, b) => act('set_student_share', { p_key: b.dataset.share, p_on: !!b.dataset.on }, 'Saved'));
  bind('#openreview', 'click', () => act('open_sis_access_review', {}, 'Review opened'));
  bind('[data-confirm]', 'click', (e, b) => { const [p, c] = b.dataset.confirm.split('|'); act('confirm_sis_access', { p_review: r.review.id, p_person: p, p_capability: c }, 'Confirmed'); });
}

// ---------------------------------------------------------------- Enrollment (0153)
const DOC = { Missing: 'bad', Received: 'warn', Verified: 'ok' };
export const pick = (rows, label = x => x.name, value = x => x.id) => rows.map(x => ({ value: value(x), label: label(x) }));
export const send = async (fn, params, ok, again) => { try { const x = await rpc(fn, params); if (x && x.allowed === false) return toast(x.reason, 'bad'); closeDialog(); toast(typeof ok === 'function' ? ok(x) : ok, 'ok'); again(); } catch (e) { toast(e.message, 'bad'); } };

const AWAY = 'A student at another campus';
const twin = t => `${t.mine ? `<a href="#/student_records/students/${t.id}">${esc(t.name)}</a>` : `<b>${AWAY}</b>`}<div class="small muted">${esc([t.number, t.grade ? 'Grade ' + t.grade : '', t.campus, t.status].filter(Boolean).join(' · '))}</div>`;
async function enrollmentPage() {
  const r = await load('Enrollment', 'enrollment_overview'); if (!r) return;
  const twins = r.can_manage ? list((await rpc('same_students'))?.pairs) : [];
  const regs = list(r.registrations), years = list(r.years), camps = list(r.campuses), reqs = list(r.requests), kids = list(r.students);
  const cur = years.find(y => y.status === 'Current'); const waiting = regs.filter(x => x.status === 'Submitted');
  const again = enrollmentPage;
  main().innerHTML = head('Enrollment', 'Who is enrolled where, registrations waiting for the campus office, and records moving between schools. Every entry and exit is kept as history.',
      r.can_manage ? '<button class="primary" id="newreg">Register a student</button>' : '') +
    (cur ? '' : `<div class="notice">No school year is marked current. ${r.can_calendar ? 'Add one under School year below.' : 'Student Services sets it up.'}</div>`) +
    kpis([{ label: 'Enrolled', value: camps.reduce((a, c) => a + c.enrolled, 0), sub: cur ? cur.name : 'no current year' },
          { label: 'Registrations to decide', value: waiting.length, tone: waiting.length ? 'warn' : 'ok' },
          { label: 'Records requests open', value: reqs.filter(q => q.status === 'Open').length, tone: reqs.some(q => q.late) ? 'bad' : '', sub: reqs.some(q => q.late) ? 'one or more past due' : '' },
          { label: 'Students with no enrollment row', value: r.not_enrolled, tone: r.not_enrolled ? 'warn' : 'ok', sub: r.not_enrolled && r.can_calendar ? '<a href="#" id="backfill">Give each one a row</a>' : '' }]) +
    `<div class="cols">${card('By campus', table(camps, [{ h: 'Campus', v: c => c.name }, { h: 'Enrolled', v: c => c.enrolled }], { search: false, empty: 'No campuses in your scope.' }))}
      ${card('By grade', table(list(r.by_grade), [{ h: 'Grade', v: g => g.grade || 'Not set' }, { h: 'Students', v: g => g.n }], { search: false, empty: 'Nobody enrolled yet.' }))}</div>` +
    card('Registrations', table(regs, [
      { h: 'Student', html: x => `<b>${esc(x.name)}</b><div class="small muted">Grade ${esc(x.grade || '?')} · born ${esc(x.born || '')} · ${esc(x.campus || '')}</div>` },
      { h: 'Kind', html: x => pill(x.kind === 'new' ? 'New' : 'Returning') + (x.by_family ? ' ' + pill('From the family') : '') },
      { h: 'Adult', html: x => `${esc(x.adult || '')}<div class="small muted">${esc(x.adult_phone || '')} ${x.adult_phone ? `<a href="#" data-rv="registrations|adult_phone|${x.id}|phone number">Show</a>` : ''}</div>` },
      { h: 'Documents', html: x => list(x.documents).map(d => `<a href="#" data-doc="${x.id}|${d.requirement}|${esc(d.status)}" title="Change">${pill(`${d.label}: ${d.status}`, DOC[d.status])}</a>`).join(' ') || '<span class="muted small">None asked for</span>' },
      { h: 'Status', html: x => status(x.status) },
      { h: '', html: x => !r.can_manage ? '' : x.status === 'Draft' ? `<button class="ghost sm" data-submit="${x.id}">Send in</button>`
          : x.status === 'Submitted' ? (x.mine ? '<span class="small muted">Someone else decides</span>' : `<button class="primary sm" data-decide="${x.id}" data-name="${esc(x.name)}">Decide</button>`) : '' }],
      { empty: 'No registrations waiting.' }) +
      `<p class="small muted">Online registration is <b>${r.registration_open ? 'open' : 'closed'}</b> (Settings › Enrollment). Whoever enters a registration can't approve it.</p>`) +
    (twins.length ? card('Could these be the same student?', table(twins, [
      { h: 'One', html: t => twin(t.a) }, { h: 'The other', html: t => twin(t.b) }, { h: 'Why we ask', v: t => t.why },
      { h: '', html: t => `<button class="ghost sm" data-differ="${t.a.id}|${t.b.id}" aria-label="${esc(t.a.name || t.b.name)}: these are two students">Two students</button>` }], { search: false }) +
      '<p class="small muted">Records are never joined automatically. If it is one student, withdraw the extra record and keep working on the other one.</p>') : '') +
    card('Entries and exits, last 30 days', table(list(r.moves), [{ h: 'Student', v: m => m.student }, { h: 'Campus', v: m => m.campus }, { h: 'Grade', v: m => m.grade || '' },
      { h: 'Entered', v: m => day(m.entered_on) }, { h: 'Left', v: m => m.exited_on ? day(m.exited_on) : '' }, { h: 'Code', v: m => m.code || '' }], { empty: 'No one entered or left in the last 30 days.' }),
      r.can_manage ? '<button class="ghost sm" id="withdraw">Withdraw</button> <button class="ghost sm" id="transfer">Transfer</button>' : '') +
    card('Records requests', table(reqs, [{ h: 'Student', v: q => q.student }, { h: 'Direction', v: q => q.direction === 'outgoing' ? 'They asked us' : 'We asked them' }, { h: 'School', v: q => q.other_school },
      { h: 'Asked', v: q => day(q.requested_on) }, { h: 'Due', html: q => `${day(q.due_on)}${q.late ? ' ' + pill('Past due', 'bad') : ''}` }, { h: 'Status', html: q => status(q.status) },
      { h: '', html: q => q.status === 'Open' && r.can_manage ? `<button class="ghost sm" data-done="${q.id}">Mark done</button>` : '' }], { empty: 'No records requests.' }) +
      '<p class="small muted">The due date counts working days from the request (Settings › Enrollment). The number comes from state law on records transfers, which is not in the legal baseline yet: ask Student Services. The transfer file format (TREx) is not built: ask Student Services.</p>',
      r.can_manage ? '<button class="ghost sm" id="newreq">Log a request</button>' : '') +
    card('School year', table(years, [{ h: 'Year', html: y => `<b>${esc(y.name)}</b>` }, { h: 'First day', v: y => day(y.starts_on) }, { h: 'Last day', v: y => day(y.ends_on) },
      { h: 'Instruction days', v: y => y.instruction_days || 'Calendar not built' }, { h: 'Next days off', v: y => list(y.days_off).map(d => `${day(d.day)}${d.note ? ' ' + d.note : ''}`).join('; ') },
      { h: 'Status', html: y => status(y.status) },
      { h: '', html: y => !r.can_calendar ? '' : `${y.instruction_days ? '' : `<button class="ghost sm" data-build="${y.id}">Build calendar</button> `}<button class="ghost sm" data-dayoff="${y.id}">Mark a day</button>
          ${y.status === 'Planning' ? ` ${cur ? '<a class="btn ghost sm" href="#/student_records/next-year">Move students up</a>' : `<button class="ghost sm" data-current="${y.id}">Make current</button>`} <button class="ghost sm" data-rereg="${y.id}">Open re-registration</button>` : ''}` }],
      { search: false, empty: 'No school year yet.' }), r.can_calendar ? '<button class="ghost sm" id="newyear">Add a year</button>' : '') +
    `<div class="cols">${card('What registration asks for', table(list(r.requirements), [{ h: 'Document', html: q => `<b>${esc(q.label)}</b>${q.basis ? `<div class="small muted">${esc(q.basis)}</div>` : ''}` },
        { h: 'For', v: q => ({ all: 'Everyone', new: 'New students', returning: 'Returning students' })[q.applies_to] }, { h: 'Required', v: q => q.required ? 'Yes' : 'No' }],
        { search: false, empty: 'Nothing entered. The district enters its own list, with the law or policy behind each item.' }), r.can_calendar ? '<button class="ghost sm" id="newrequirement">Add</button>' : '')}
      ${card('Entry and exit codes', table(list(r.codes), [{ h: 'Kind', v: c => c.kind }, { h: 'Code', v: c => c.code }, { h: 'Label', v: c => c.label }, { h: 'State code', html: c => c.state_code ? esc(c.state_code) : '<span class="muted small">Not entered</span>' }],
        { search: false, empty: 'No codes entered yet.' }) + '<p class="small muted">State codes come from the state\'s published list. Your district enters them: ask Student Services if one is missing.</p>', r.can_calendar ? '<button class="ghost sm" id="newcode">Add</button>' : '')}</div>`;
  bind('[data-rv]', 'click', (e, a) => { e.preventDefault(); const [t, c, row, l] = a.dataset.rv.split('|'); reveal(t, c, row, l); });
  bind('#backfill', 'click', e => { e.preventDefault(); send('backfill_enrollments', {}, x => `${x.added} students given an enrollment row.`, again); });
  bind('#newreg', 'click', () => formDialog('Register a student', [
    { name: 'first_name', label: 'First name', required: true }, { name: 'last_name', label: 'Last name', required: true },
    { name: 'birth_date', label: 'Date of birth', type: 'date', required: true }, { name: 'grade', label: 'Grade' },
    { name: 'campus', label: 'Campus', type: 'select', options: pick(camps) }, { name: 'prior_school', label: 'Previous school' },
    { name: 'adult_name', label: 'Parent or guardian' }, { name: 'relationship', label: 'Relationship', type: 'select', options: [{ value: 'parent', label: 'Parent' }, { value: 'legal_guardian', label: 'Legal guardian' }, { value: 'acting_as_parent', label: 'Acting as a parent' }] },
    { name: 'adult_phone', label: 'Phone' }, { name: 'adult_email', label: 'Email', type: 'email' }, { name: 'address', label: 'Home address', full: true }],
    'Save as a draft', f => send('start_registration', { p: f }, 'Draft saved. Check the documents, then send it in.', again), 'Someone else approves it. Approval creates the student and enrolls them.'));
  bind('[data-submit]', 'click', (e, b) => send('submit_registration', { p_id: b.dataset.submit }, 'Sent in', again));
  bind('[data-doc]', 'click', (e, a) => { e.preventDefault(); const [reg, req, st] = a.dataset.doc.split('|');
    formDialog('Document', [{ name: 'status', label: 'Status', type: 'select', options: ['Missing', 'Received', 'Verified'], value: st }, { name: 'note', label: 'Note' }], 'Save',
      f => send('check_registration_document', { p_registration: reg, p_requirement: req, p_status: f.status, p_note: f.note }, 'Saved', again)); });
  bind('[data-differ]', 'click', (e, b) => { const [x, y] = b.dataset.differ.split('|'); send('mark_students_differ', { p_a: x, p_b: y }, 'Kept as two students', again); });
  bind('[data-decide]', 'click', async (e, b) => {
    let alike = []; try { alike = list((await rpc('registration_matches', { p_id: b.dataset.decide }))?.matches); } catch (err) { return toast(err.message, 'bad'); }
    const usable = alike.filter(m => m.can_use);
    formDialog(`Decide: ${esc(b.dataset.name)}`, [
      { name: 'approve', label: 'Decision', type: 'select', options: [{ value: 'yes', label: 'Approve and enroll' }, { value: 'no', label: 'Deny' }] },
      ...(alike.length ? [{ name: 'who', label: 'Who is this?', type: 'select', blank: 'Choose', full: true, options: [...usable.map(m => ({ value: m.id, label: `Coming back: ${m.name || AWAY}, ${m.number || m.campus || 'no number'}, ${m.status}${m.left_on ? ' ' + day(m.left_on) : ''}` })), { value: 'new', label: 'Someone new. None of these is the same student.' }] }] : []),
      { name: 'note', label: 'Note', type: 'textarea', full: true, help: 'Needed to deny, or to enroll while a required document is missing.' }], 'Decide',
      f => f.approve === 'yes' && alike.length && !f.who ? toast('Say whether this is a student we already have.', 'bad')
        : send('decide_registration', { p_id: b.dataset.decide, p_approve: f.approve === 'yes', p_note: f.note, p_same: f.who && f.who !== 'new' ? f.who : null, p_new: f.who === 'new' }, x => x.status, again),
      alike.length ? `<b>This may be a student we already have.</b> ${alike.map(m => `${esc(m.name || AWAY)}, ${esc(m.campus || '')}, ${esc(m.status)}: ${esc(m.why.toLowerCase())}.${m.status === 'enrolled' ? ' Enrolled now, so transfer them instead and deny this one.' : ''}`).join(' ')} Bringing a student back keeps their number, grades and history.` : '');
  });
  const student = { name: 'student', label: 'Student', type: 'select', options: pick(kids) };
  bind('#withdraw', 'click', () => formDialog('Withdraw a student', [student, { name: 'on', label: 'Last day', type: 'date', value: todayIso() },
    { name: 'code', label: 'Exit code', type: 'select', blank: 'None', options: list(r.codes).filter(c => c.kind === 'exit').map(c => ({ value: c.code, label: `${c.code} ${c.label}` })) }, { name: 'note', label: 'Note', full: true }],
    'Withdraw', f => send('withdraw_student', { p_student: f.student, p_on: f.on, p_code: f.code || null, p_note: f.note }, 'Withdrawn', again)));
  bind('#transfer', 'click', () => formDialog('Transfer inside the district', [student, { name: 'campus', label: 'To campus', type: 'select', options: pick(camps) },
    { name: 'on', label: 'First day there', type: 'date', value: todayIso() }], 'Transfer',
    f => send('transfer_student', { p_student: f.student, p_campus: f.campus, p_on: f.on }, 'Transferred', again), 'Needs someone who covers both campuses.'));
  bind('#newreq', 'click', () => formDialog('Log a records request', [student, { name: 'direction', label: 'Who asked', type: 'select', options: [{ value: 'outgoing', label: 'Another school asked us' }, { value: 'incoming', label: 'We asked another school' }] },
    { name: 'school', label: 'School or district', required: true }, { name: 'on', label: 'Date asked', type: 'date', value: todayIso() }], 'Log it',
    f => send('open_records_request', { p_student: f.student, p_direction: f.direction, p_other_school: f.school, p_requested_on: f.on }, 'Logged', again)));
  bind('[data-done]', 'click', (e, b) => send('complete_records_request', { p_id: b.dataset.done }, 'Marked done', again));
  bind('#newyear', 'click', () => formDialog('Add a school year', [{ name: 'name', label: 'Name', required: true, placeholder: '2027-28' }, { name: 's', label: 'First day', type: 'date', required: true }, { name: 'e', label: 'Last day', type: 'date', required: true }],
    'Add', f => send('save_school_year', { p_name: f.name, p_starts: f.s, p_ends: f.e }, 'Added', again)));
  bind('[data-build]', 'click', (e, b) => send('build_school_calendar', { p_year: b.dataset.build }, x => `${x.added} weekdays added. Now mark the holidays.`, again));
  bind('[data-current]', 'click', (e, b) => send('set_school_year_status', { p_id: b.dataset.current, p_status: 'Current' }, 'This is now the current year', again));
  bind('[data-rereg]', 'click', (e, b) => send('open_reregistration', { p_year: b.dataset.rereg }, x => `${x.drafts} families have a registration to confirm in the portal.`, again));
  bind('[data-dayoff]', 'click', (e, b) => formDialog('Mark a day', [{ name: 'day', label: 'Day', type: 'date', required: true },
    { name: 'kind', label: 'Kind', type: 'select', options: [{ value: 'holiday', label: 'Holiday' }, { value: 'staff_day', label: 'Staff day, no students' }, { value: 'closure', label: 'Closure' }, { value: 'instruction', label: 'Instruction day' }] },
    { name: 'note', label: 'Note' }], 'Save', f => send('set_school_day', { p_year: b.dataset.dayoff, p_day: f.day, p_kind: f.kind, p_note: f.note }, 'Saved', again)));
  bind('#newrequirement', 'click', () => formDialog('Add a registration document', [{ name: 'key', label: 'Short key', required: true }, { name: 'label', label: 'What families see', required: true },
    { name: 'applies', label: 'For', type: 'select', options: [{ value: 'new', label: 'New students' }, { value: 'returning', label: 'Returning students' }, { value: 'all', label: 'Everyone' }] },
    { name: 'required', label: 'Required', type: 'select', options: ['Yes', 'No'] }, { name: 'basis', label: 'Law or policy behind it', full: true }], 'Add',
    f => send('save_registration_requirement', { p_key: f.key, p_label: f.label, p_required: f.required === 'Yes', p_applies_to: f.applies, p_basis: f.basis }, 'Added', again)));
  bind('#newcode', 'click', () => formDialog('Add a code', [{ name: 'kind', label: 'Kind', type: 'select', options: ['entry', 'exit'] }, { name: 'code', label: 'Code', required: true }, { name: 'label', label: 'Label', required: true },
    { name: 'state', label: 'State code', help: 'From the state\'s published list. Leave blank if not confirmed.' }], 'Add',
    f => send('save_enrollment_code', { p_kind: f.kind, p_code: f.code, p_label: f.label, p_state_code: f.state }, 'Added', again)));
}

// ---------------------------------------------------------------- Attendance (0154)
const ATT = k => String(k || '').startsWith('absent') ? (String(k).endsWith('excused') ? '' : 'bad') : String(k || '').startsWith('tardy') ? 'warn' : '';
const today = () => new Date().toLocaleDateString('en-CA', { timeZone: zone.tz });
async function attendancePage(dayArg) {
  const d = dayArg || today();
  const r = await load('Attendance', 'attendance_overview', { p_day: d }); if (!r) return;
  const camps = list(r.campuses), mine = list(r.my_classes), codes = list(r.codes), again = () => attendancePage(d);
  const tot = k => camps.reduce((a, c) => a + (c[k] || 0), 0);
  const codeOpts = [{ value: '', label: 'Present' }, ...codes.map(c => ({ value: c.code, label: `${c.code} ${c.label}` }))];
  main().innerHTML = head('Attendance', 'Teachers take roll for their classes. The office enters daily attendance and corrects any entry with a reason. Every change is kept.',
      `<input type="date" id="attday" aria-label="Day" value="${esc(d)}" max="${today()}">`) +
    (codes.length ? '' : '<div class="notice">No attendance codes yet. Student Services enters the district\'s list below, or loads it from Import.</div>') +
    (mine.length ? card('My classes', table(mine, [{ h: 'Period', v: c => c.period || '' }, { h: 'Class', html: c => `<b>${esc(c.name)}</b>` }, { h: 'Students', v: c => c.students },
        { h: 'Roll', html: c => c.taken ? pill(`Taken, ${c.marked} marked`, 'ok') : pill('Not taken', 'warn') },
        { h: '', html: c => `<button class="${c.taken ? 'ghost' : 'primary'} sm" data-roll="${c.id}">${c.taken ? 'Open' : 'Take roll'}</button>` }], { search: false })) : '') +
    (r.can_manage ? kpis([{ label: 'Enrolled', value: tot('enrolled') }, { label: 'Absent', value: tot('absent'), tone: tot('absent') ? 'warn' : 'ok', sub: tot('enrolled') ? `${Math.round((1 - tot('absent') / tot('enrolled')) * 1000) / 10}% present` : '' },
          { label: 'Tardy', value: tot('tardy') }, { label: 'Rolls not taken', value: tot('rolls_due'), tone: tot('rolls_due') ? 'warn' : 'ok' }]) +
      (camps.some(c => !c.school_day) ? `<p class="small muted">Not a school day on the calendar for: ${camps.filter(c => !c.school_day).map(c => esc(c.name)).join(', ')}.</p>` : '') +
      card('Absent or tardy', table(list(r.exceptions), [{ h: 'Student', html: x => `<b>${esc(x.name)}</b>` }, { h: 'Grade', v: x => x.grade || '' }, { h: 'Official record', html: x => pill(x.label || x.code, ATT(x.kind)) },
        { h: '', html: x => `<button class="ghost sm" data-fix="${x.student}" data-name="${esc(x.name)}">Correct</button>` }], { empty: 'Everyone is marked present.' }) +
        `<p class="small muted">The official record is the office's entry, or else the mark from ${r.official_period ? `period ${esc(r.official_period)}` : 'the official period (not set: only office entries count)'}. The state's snapshot rule is not built in: ask Student Services.</p>`,
        '<button class="ghost sm" id="daily">Enter daily attendance</button>') +
      card('Absence notes from parents', table(list(r.notes), [{ h: 'Student', v: n => n.student }, { h: 'Days', v: n => n.from === n.to ? day(n.from) : `${day(n.from)} to ${day(n.to)}` }, { h: 'From', v: n => n.by || '' },
        { h: 'Reason', html: n => `<a href="#" data-rv="absence_notes|reason|${n.id}|the reason">Show</a>` },
        { h: '', html: n => `<button class="ghost sm" data-note="${n.id}" data-ok="1">Accept</button> <button class="ghost sm" data-note="${n.id}">Don't accept</button>` }], { search: false, empty: 'No notes waiting.' })) +
      card('Rolls not taken', table(list(r.not_taken), [{ h: 'Period', v: c => c.period || '' }, { h: 'Class', v: c => c.name }, { h: 'Teacher', v: c => c.teacher || '' }, { h: 'Campus', v: c => c.campus },
        { h: '', html: c => `<button class="ghost sm" data-roll="${c.id}">Take it</button>` }], { empty: 'Every roll is in.' })) +
      card('Watch list', table(list(r.watch), [{ h: 'Student', html: w => `<b>${esc(w.name)}</b>` }, { h: 'Grade', v: w => w.grade || '' }, { h: 'Unexcused absences', v: w => w.unexcused }, { h: 'Last', v: w => day(w.last) }],
        { empty: 'No one is on the watch list.' }) + `<p class="small muted">${r.watch_rule.absences} or more unexcused absences in ${r.watch_rule.days} days (Settings › Attendance). This is the district's own early warning, before any count in Attendance follow-up.</p>`) + '<div id="followup"></div>' +
      card('Corrections', table(list(r.changes), [{ h: 'When', v: c => when(c.at) }, { h: 'Student', v: c => c.student }, { h: 'Day', v: c => day(c.day) }, { h: 'Change', v: c => `${c.old} to ${c.new}` }, { h: 'Why', v: c => c.reason }, { h: 'By', v: c => c.by || '' }],
        { empty: 'No corrections.' })) : '') +
    card('Attendance codes', table(codes, [{ h: 'Code', v: c => c.code }, { h: 'Label', v: c => c.label }, { h: 'Kind', v: c => c.kind + (c.excused ? ', excused' : '') },
      { h: 'State code', html: c => c.state_code ? esc(c.state_code) : '<span class="muted small">Not entered</span>' }], { search: false, empty: 'None entered.' }), r.can_codes ? '<button class="ghost sm" id="newattcode">Add</button>' : '');
  bind('#attday', 'change', (e, el) => attendancePage(el.value));
  const fu = document.querySelector('#followup'); if (fu) import('../attendance-follow-up.js').then(m => m.followUp(fu), e => { fu.innerHTML = problem(e); });   // 0366
  bind('[data-rv]', 'click', (e, a) => { e.preventDefault(); const [t, c, row, l] = a.dataset.rv.split('|'); reveal(t, c, row, l); });
  bind('[data-roll]', 'click', async (e, b) => {
    const x = await rpc('attendance_roll', { p_class: b.dataset.roll, p_day: d });
    if (!x) return toast(whyNot('That roll isn\'t yours to take.'), 'bad');
    openDialog(`${x.class} · ${day(x.day)}`, `${x.school_day ? '' : '<p class="notice">This isn\'t a school day on the calendar.</p>'}
      <p class="small muted">Mark only who is absent or late. Everyone else is present.${x.taken ? ` Taken ${when(x.taken.at)} by ${esc(x.taken.by || '')}.` : ''}</p>
      <form id="rollform"><table class="worktable"><tbody>${list(x.students).map(s => `<tr><td>${esc(s.name)}${s.office ? ` <span class="small muted">office: ${esc(s.office)}</span>` : ''}</td>
        <td><select name="${s.id}" aria-label="${esc(s.name)}">${codeOpts.map(o => `<option value="${esc(o.value)}" ${o.value === (s.code || '') ? 'selected' : ''}>${esc(o.label)}</option>`).join('')}</select></td></tr>`).join('')}</tbody></table>
      <p class="formactions"><button type="button" class="ghost" id="rollx">Cancel</button><button class="primary">Save roll</button></p></form>`, dlg => {
        dlg.querySelector('#rollx').addEventListener('click', closeDialog);
        dlg.querySelector('#rollform').addEventListener('submit', ev => { ev.preventDefault();
          const marks = [...new FormData(ev.target).entries()].filter(([, v]) => v).map(([student, code]) => ({ student, code }));
          send('take_attendance', { p_class: b.dataset.roll, p_day: d, p_marks: marks }, y => `Roll saved. ${y.marked} marked.`, again); });
      });
  });
  const fix = (sid, name) => formDialog(name ? `Correct: ${name}` : 'Enter daily attendance', [
    ...(sid ? [] : [{ name: 'student', label: 'Student', type: 'select', options: pick(list(r.students)) }]),
    { name: 'code', label: 'Official record', type: 'select', options: codeOpts }, { name: 'reason', label: 'Why', required: true, full: true, help: 'Kept with the change.' }], 'Save',
    f => send('correct_attendance', { p_student: sid || f.student, p_day: d, p_code: f.code, p_reason: f.reason }, 'Saved', again));
  bind('[data-fix]', 'click', (e, b) => fix(b.dataset.fix, b.dataset.name));
  bind('#daily', 'click', () => fix(null));
  bind('[data-note]', 'click', (e, b) => send('decide_absence_note', { p_id: b.dataset.note, p_accept: !!b.dataset.ok }, 'Decided', again));
  bind('#newattcode', 'click', () => formDialog('Add an attendance code', [{ name: 'code', label: 'Code', required: true }, { name: 'label', label: 'Label', required: true },
    { name: 'kind', label: 'Kind', type: 'select', options: [{ value: 'absent', label: 'Absent' }, { value: 'tardy', label: 'Tardy' }, { value: 'present', label: 'Present, not in class' }] },
    { name: 'excused', label: 'Excused', type: 'select', options: ['No', 'Yes'] }, { name: 'state', label: 'State code', help: 'Leave blank if not confirmed.' }], 'Add',
    f => send('save_attendance_code', { p_code: f.code, p_label: f.label, p_kind: f.kind, p_excused: f.excused === 'Yes', p_state_code: f.state }, 'Added', again)));
}

// ---------------------------------------------------------------- Scheduling (0155)
async function schedulingPage(year) {
  const r = await load('Scheduling', 'schedule_overview', { p_year: year || null }); if (!r) return;
  const secs = list(r.sections), camps = list(r.campuses), demand = list(r.demand), unfilled = list(r.unfilled), terms = list(r.terms), clashes = list(r.clashes), again = () => schedulingPage(r.year?.id);
  const campName = id => camps.find(c => c.id === id)?.name || '';
  const secOpts = secs.map(x => ({ value: x.id, label: `${x.course} · P${x.period} · sec ${x.section} (${x.filled}/${x.seats})` }));
  const campusPick = { name: 'campus', label: 'Campus', type: 'select', options: pick(camps) };
  if (!r.year) { main().innerHTML = head('Scheduling') + '<div class="notice">Set up the school year first, under Enrollment.</div>'; return; }
  main().innerHTML = head('Scheduling', 'Course requests become a master schedule. The scheduler fills first choices first and keeps sections balanced. ' + (r.alone ? 'Publishing makes the classes, so teachers can take roll and enter grades.' : 'Publishing sends classes, teachers and rosters to Teaching and Learning.'),
      `<select id="schedyear" aria-label="School year">${list(r.years).map(y => `<option value="${y.id}" ${y.id === r.year.id ? 'selected' : ''}>${esc(y.name)}</option>`).join('')}</select>
       <button class="ghost" id="runsched">Run the scheduler</button> <button class="primary" id="pubsched">Publish</button>`) +
    kpis([{ label: 'Sections', value: secs.length, sub: `${secs.filter(x => x.status === 'Draft').length} not yet published` },
          { label: 'Seats filled', value: secs.reduce((a, x) => a + x.filled, 0), sub: `of ${secs.reduce((a, x) => a + x.seats, 0)}` },
          { label: 'Requests unfilled', value: unfilled.length, tone: unfilled.length ? 'warn' : 'ok' },
          { label: 'Double-booked', value: clashes.length, tone: clashes.length ? 'bad' : 'ok' },
          { label: 'Courses short of seats', value: demand.filter(d => d.short > 0).length, tone: demand.some(d => d.short > 0) ? 'warn' : 'ok' }]) +
    (clashes.length ? card('Double-booked', table(clashes, [{ h: 'What', html: c => `<b>${esc(c.what)}</b> <span class="small muted">${{ room: 'Room', teacher: 'Teacher' }[c.kind] || 'In both classes'}</span>` }, { h: 'Period', v: c => c.period }, { h: 'Class', v: c => c.one }, { h: 'And', v: c => c.two }], { search: false })) : '') +
    card('Master schedule', table(secs, [{ h: 'Course', html: x => `<b>${esc(x.course)}</b><div class="small muted">Section ${esc(x.section)} · ${esc(campName(x.campus))}</div>` }, { h: 'Period', v: x => x.period },
      ...(terms.length ? [{ h: 'When', v: x => x.term || 'All year' }] : []), { h: 'Teacher of record', html: x => x.teacher ? esc(x.teacher) : pill('None yet', 'warn') }, { h: 'Room', v: x => x.room || '' },
      { h: 'Seats', html: x => `${x.filled} of ${x.seats}${x.filled >= x.seats ? ' ' + pill('Full', 'warn') : ''}` }, { h: 'Status', html: x => status(x.status) },
      { h: '', html: x => x.status === 'Draft' ? `<button class="ghost sm" data-sec="${x.id}" aria-label="Change ${esc(x.course)} section ${esc(x.section)}">Change</button>` : '' }],
      { empty: 'No sections yet. Add one, or look at demand below to see what is needed.' }), (r.can_add_course ? '<button class="ghost sm" id="newcourse">Add a course</button> ' : '') + '<button class="ghost sm" id="walkin">Schedule one student</button> <button class="ghost sm" id="newsec">Add a section</button>') +
    `<div class="cols">${card('Demand by course', table(demand, [{ h: 'Course', v: d => d.course }, { h: 'Requests', v: d => d.requests }, { h: 'Sections', v: d => d.sections }, { h: 'Seats', v: d => d.seats },
        { h: 'Short', html: d => d.short ? pill(d.short, 'bad') : '' }], { search: false, empty: 'No course requests entered.' }), '<button class="ghost sm" id="newreq2">Add a request</button>')}
      ${card('Conflict report', table(unfilled, [{ h: 'Student', v: u => u.student }, { h: 'Course', v: u => u.course }, { h: 'Why', v: u => u.why }], { empty: 'Every first-choice request is scheduled.' }))}</div>` +
    card('Terms', table(terms, [{ h: 'Term', html: t => `<b>${esc(t.name)}</b>` }, { h: 'First day', v: t => day(t.starts_on) }, { h: 'Last day', v: t => day(t.ends_on) }, { h: 'Sections', v: t => t.sections },
      { h: '', html: t => r.can_terms ? `<button class="ghost sm" data-term="${t.id}" aria-label="Change ${esc(t.name)}">Change</button>${t.sections ? '' : ` <button class="ghost sm" data-unterm="${t.id}" aria-label="Remove ${esc(t.name)}">Remove</button>`}` : '' }],
      { search: false, empty: 'Every class runs all year. Add semesters to run half-year classes, two to a room and period.' }), r.can_terms ? '<button class="ghost sm" id="newterm">Add a term</button>' : '') +
    card('Schedule changes', table(list(r.changes), [{ h: 'When', v: c => when(c.at) }, { h: 'Student', v: c => c.student }, { h: 'From', v: c => c.from || '' }, { h: 'To', v: c => c.to || '' }, { h: 'Why', v: c => c.reason }, { h: 'By', v: c => c.by || '' }],
      { empty: 'No changes.' }) + '<p class="small muted">Class-size limits in law, certification for a course and state course codes are not built in: ask Student Services.</p>', '<button class="ghost sm" id="chgsched">Change a schedule</button>');
  bind('#schedyear', 'change', (e, el) => schedulingPage(el.value));
  bind('#runsched', 'click', () => formDialog('Run the scheduler', [campusPick], 'Run', f => send('run_scheduler', { p_year: r.year.id, p_campus: f.campus }, x => `${x.placed} placed, ${x.unfilled} unfilled.`, again), 'It never moves a student who is already seated.'));
  bind('#pubsched', 'click', () => formDialog('Publish the schedule', [campusPick], 'Publish', f => send('publish_schedule', { p_year: r.year.id, p_campus: f.campus }, x => x.alone ? `${x.sections} sections published. Teachers can take roll in them now.` : `${x.sections} sections sent to Teaching and Learning.`, again),
    'Teachers see their classes and rosters once it is published.'));
  bind('#newcourse', 'click', () => formDialog('Add a course', [{ name: 'code', label: 'Course number', required: true }, { name: 'title', label: 'Title', required: true }, { name: 'subject', label: 'Subject' },
    { name: 'credit', label: 'High school credit', type: 'number', step: '0.5', min: 0 }], 'Add', f => send('save_course', { p_code: f.code, p_title: f.title, p_subject: f.subject || null, p_credit: f.credit ? +f.credit : null }, 'Added', again),
    'Use the same number again to change a course. A whole catalog loads on Import.'));
  const section = x => formDialog(x ? `Change ${esc(x.course)} section ${esc(x.section)}` : 'Add a section', [{ ...campusPick, value: x?.campus }, { name: 'course', label: 'Course', type: 'select', options: pick(list(r.courses)), value: x?.course_id },
    { name: 'section', label: 'Section', required: true, placeholder: '01', value: x?.section }, { name: 'period', label: 'Period', required: true, value: x?.period },
    ...(terms.length ? [{ name: 'term', label: 'When', type: 'select', blank: 'All year', options: pick(terms), value: x?.term_id }] : []),
    { name: 'teacher', label: 'Teacher of record', type: 'select', blank: 'Decide later', options: pick(list(r.teachers)), value: x?.teacher_id }, { name: 'room', label: 'Room', value: x?.room }, { name: 'seats', label: 'Seats', type: 'number', min: 1, value: x?.seats }],
    x ? 'Save' : 'Add', f => send('save_schedule_section', { p_year: r.year.id, p_campus: f.campus, p_course: f.course, p_section: f.section, p_period: f.period, p_teacher: f.teacher || null, p_room: f.room, p_seats: f.seats ? +f.seats : null, p_id: x?.id || null, p_term: f.term || null }, x ? 'Saved' : 'Added', again),
    'Two classes can share a teacher, a room and a period when they run in different terms. Rooms that hold several classes are listed in Settings.');
  bind('#newsec', 'click', () => section());
  bind('#walkin', 'click', () => walkIn(r, again));
  bind('[data-sec]', 'click', (e, b) => section(secs.find(x => x.id === b.dataset.sec)));
  const term = t => formDialog(t ? `Change ${esc(t.name)}` : 'Add a term', [{ name: 'name', label: 'Name', required: true, placeholder: 'Fall', value: t?.name }, { name: 's', label: 'First day', type: 'date', required: true, value: t?.starts_on }, { name: 'e', label: 'Last day', type: 'date', required: true, value: t?.ends_on }],
    'Save', f => send('save_school_term', { p_year: r.year.id, p_name: f.name, p_starts: f.s, p_ends: f.e, p_id: t?.id || null }, 'Saved', again));
  bind('#newterm', 'click', () => term());
  bind('[data-term]', 'click', (e, b) => term(terms.find(t => t.id === b.dataset.term)));
  bind('[data-unterm]', 'click', (e, b) => send('remove_school_term', { p_id: b.dataset.unterm }, 'Removed', again));
  const student = { name: 'student', label: 'Student', type: 'select', options: pick(list(r.students)) };
  bind('#newreq2', 'click', () => formDialog('Add a course request', [student, { name: 'course', label: 'Course', type: 'select', options: pick(list(r.courses)) }, { name: 'priority', label: 'Priority', type: 'number', value: 1, min: 1 },
    { name: 'alt', label: 'Alternate', type: 'select', options: ['No', 'Yes'] }], 'Add', f => send('save_course_request', { p_student: f.student, p_course: f.course, p_priority: +f.priority || 1, p_alternate: f.alt === 'Yes' }, 'Added', again)));
  bind('#chgsched', 'click', () => formDialog('Change a schedule', [student, { name: 'from', label: 'Leave', type: 'select', blank: 'Nothing', options: secOpts }, { name: 'to', label: 'Join', type: 'select', blank: 'Nothing', options: secOpts },
    { name: 'reason', label: 'Why', required: true, full: true }], 'Change', f => send('change_schedule', { p_student: f.student, p_from: f.from || null, p_to: f.to || null, p_reason: f.reason }, x => x.note || 'Changed', again)));
}

// One student, all at once (0408): pick the courses, see the classes that fit together, then place them.
function walkIn(r, again) {
  const kids = list(r.students), courses = list(r.courses);
  openDialog('Schedule one student', `<form id="wf"><div class="grid2"><label>Student<select name="student" required><option value="">Choose</option>${kids.map(k => `<option value="${k.id}">${esc(k.name)}</option>`).join('')}</select></label>
      <label>Year<input value="${esc(r.year.name)}" readonly></label></div>
      <fieldset><legend>Courses</legend>${courses.map(c => `<label class="check inline"><input type="checkbox" name="c" value="${c.id}"> ${esc(c.name)}</label>`).join('') || '<p class="muted">No courses in the catalogue.</p>'}</fieldset>
      <p class="formactions"><button class="primary">Find classes that fit</button></p></form><div id="wout" role="status"></div>`, d => {
    const f = d.querySelector('#wf'), out = d.querySelector('#wout');
    // The courses the student asked for are ticked already
    f.student.addEventListener('change', async () => { const who = f.student.value; out.innerHTML = ''; let asked = []; try { asked = list((await rpc('student_schedule', { p_student: who }))?.requests).filter(q => !q.alternate && q.year_id === r.year.id).map(q => q.course_id); } catch { /* none to tick */ }
      if (f.student.value !== who) return;
      f.querySelectorAll('[name=c]').forEach(x => { x.checked = asked.includes(x.value); }); });
    f.addEventListener('change', e => { if (e.target.name === 'c') out.innerHTML = ''; });
    f.addEventListener('submit', async e => { e.preventDefault();
      const want = [...f.querySelectorAll('[name=c]:checked')].map(x => x.value), who = f.student.value; if (!want.length) return toast('Tick at least one course.', 'bad');
      let x; try { x = await rpc('suggest_schedule', { p_student: who, p_year: r.year.id, p_courses: want }); } catch (err) { return toast(err.message, 'bad'); }
      if (f.student.value !== who) return;            // someone else was picked while it looked
      if (x.allowed === false) return toast(x.reason, 'bad');
      const got = list(x.classes), left = list(x.left_out);
      out.innerHTML = (got.length ? table(got, [{ h: 'Period', v: c => c.period }, { h: 'Class', html: c => `<b>${esc(c.course)}</b> <span class="small muted">${esc(c.number)}${c.term ? ', ' + esc(c.term) : ''}</span>` }, { h: 'Teacher', v: c => c.teacher || 'None yet' }, { h: 'Seats left', v: c => c.left }], { search: false }) : '<p>None of these fit.</p>') +
        (left.length ? `<p><b>Left out:</b> ${left.map(c => `${esc(c.course)} (${esc(c.why.charAt(0).toLowerCase() + c.why.slice(1))})`).join(', ')}.</p>` : '') +
        (got.length ? '<form id="wp"><label>Why<input name="reason" required value="New to the campus"></label><p class="formactions"><button class="primary">Place the student</button></p></form>' : '');
      out.querySelector('#wp')?.addEventListener('submit', ev => { ev.preventDefault();
        send('place_student', { p_student: who, p_sections: got.map(c => c.section), p_reason: ev.target.reason.value }, y => `Placed in ${y.classes} classes.${y.sent ? ` ${y.sent} on the teachers' rosters now.` : ''}${y.waiting ? ` ${y.waiting} wait for the schedule to be published.` : ''}`, again); });
    });
  });
}

// ---------------------------------------------------------------- Report cards and transcripts (0156)
const gradeCell = (g, pass) => g == null ? '<span class="muted">No grade</span>' : `<b class="${g < pass ? 'bad' : ''}">${esc(Number(g))}</b>`;
function printable(title, html) { const w = window.open('', '_blank'); if (!w) return toast('Allow pop-ups to print.', 'bad');
  w.document.write(`<title>${esc(title)}</title><style>body{font:14px system-ui;margin:32px}table{border-collapse:collapse;width:100%;margin:8px 0}td,th{border:1px solid gray;padding:4px 8px;text-align:left}</style>${html}`); w.document.close(); w.print(); }
const transcriptHtml = t => `<h2>${esc(t.student?.name)} <small>${esc(t.student?.number || '')}</small></h2>
  <p>${esc(t.student?.campus || '')} · Grade ${esc(t.student?.grade || '')}</p>
  ${list(t.years).map(y => `<h3>${esc(y.year)}</h3><table class="worktable"><thead><tr><th>Course</th><th>Grade</th><th>Credit</th><th>From</th></tr></thead><tbody>${list(y.entries).map(e =>
    `<tr><td>${esc(e.title)}${e.term ? ` <span class="muted">${esc(e.term)}</span>` : ''}</td><td>${e.grade ?? esc(e.mark || '')}</td><td>${e.earned} of ${e.attempted}</td><td>${e.source === 'transfer' ? esc(e.school || 'Transfer') : ''}</td></tr>`).join('')}</tbody></table>`).join('') || '<p>No final grades yet.</p>'}
  <p><b>Average:</b> ${t.gpa?.average ?? 'none'}${t.gpa?.weighted != null ? ` · <b>Weighted:</b> ${t.gpa.weighted}` : ''} · <b>Credits:</b> ${t.gpa?.credits_earned ?? 0} earned of ${t.gpa?.credits_attempted ?? 0} attempted${t.rank ? ` · <b>Rank:</b> ${t.rank.rank} of ${t.rank.of}` : ''}</p>
  ${t.plan ? `<h3>Graduation plan: ${esc(t.plan.plan)}</h3><table class="worktable"><tbody>${list(t.plan.subjects).map(q => `<tr><td>${esc(q.subject)}</td><td>${q.earned} of ${q.required} credits</td></tr>`).join('')}</tbody></table>` : ''}`;

async function gradesPage() {
  const r = await load('Report cards', 'grades_overview'); if (!r) return;
  const periods = list(r.periods), mine = list(r.my_classes), again = gradesPage, kids = list(r.students), typed = list(r.to_enter);
  const student = { name: 'student', label: 'Student', type: 'select', options: pick(kids) };
  main().innerHTML = head('Report cards', (r.gradebook === false ? 'Teachers type each class\'s grades here, or the office loads them on Import. ' : 'Teachers post each grading period from their gradebook. ') + 'Closing a period sends report cards to families. Final grades, credit and the transcript follow from what was posted.',
      r.can_manage ? '<button class="ghost" id="transcript">Open a transcript</button>' : '') +
    (periods.length ? '' : `<div class="notice">No grading periods for ${esc(r.year_name || 'the current year')} yet. ${r.can_setup ? 'Add them below.' : 'Student Services sets them up.'}</div>`) +
    (r.gradebook === false && r.open ? card(`Enter grades: ${r.open.name}`, table(typed, [{ h: 'Class', html: c => `<b>${esc(c.name)}</b>` }, { h: 'Teacher', v: c => c.teacher || '' },
        { h: 'Entered', html: c => c.posted >= c.students.length ? pill('All entered', 'ok') : pill(`${c.posted} of ${c.students.length}`, 'warn') },
        { h: '', html: c => `<button class="${c.posted ? 'ghost' : 'primary'} sm" data-type="${c.id}">Enter grades</button>` }], { empty: 'No classes yet. Publish a schedule, or load Grading period grades on Import.' }),
        r.can_manage ? '<button class="ghost sm" id="onegrade">Enter one grade</button>' : '') : '') +
    (r.gradebook !== false && mine.length ? card(`My classes${r.open ? ': ' + r.open.name : ''}`, table(mine, [{ h: 'Class', html: c => `<b>${esc(c.name)}</b>` }, { h: 'Students', v: c => c.students },
        { h: 'Posted', html: c => !r.open ? '<span class="muted">No period is open</span>' : c.posted ? pill(`${c.posted} posted`, 'ok') : pill('Not posted', 'warn') },
        { h: '', html: c => r.open ? `<button class="${c.posted ? 'ghost' : 'primary'} sm" data-post="${c.id}">${c.posted ? 'Post again' : 'Post grades'}</button>` : '' }], { search: false }) +
        '<p class="small muted">Posting copies each student\'s average for the period\'s own work from your gradebook. You can post again until the period closes.</p>') : '') +
    card('Grading periods', table(periods, [{ h: 'Period', html: p => `<b>${esc(p.name)}</b>` }, { h: 'Dates', v: p => `${day(p.starts_on)} to ${day(p.ends_on)}` }, { h: 'Grades posted', v: p => p.posted },
      { h: 'Status', html: p => pill(p.status, p.status === 'Open' ? 'warn' : p.status === 'Closed' ? 'ok' : '') },
      { h: '', html: p => !r.can_manage ? '' : p.status === 'Upcoming' ? `<button class="ghost sm" data-pstat="${p.id}|Open">Open for posting</button>`
          : p.status === 'Open' ? `<button class="primary sm" data-pstat="${p.id}|Closed">Close and send report cards</button>` : `<button class="ghost sm" data-pstat="${p.id}|Open">Reopen</button>` }],
      { search: false, empty: 'None yet.' }), (r.can_setup ? '<button class="ghost sm" id="newperiod">Add a period</button> ' : '') + (r.can_manage ? '<button class="ghost sm" id="finalize">Finalize the year</button>' : '')) +
    (r.can_manage ? (r.open ? card(`Posting: ${r.open.name}`, table(list(r.classes), [{ h: 'Class', v: c => c.name }, { h: 'Teacher', v: c => c.teacher || '' }, { h: 'Campus', v: c => c.campus },
        { h: 'Posted', html: c => c.posted >= c.students ? pill('All posted', 'ok') : c.posted ? pill(`${c.posted} of ${c.students}`, 'warn') : pill('Not posted', 'bad') }], { empty: 'No classes.' })) : '') +
      card(`Below passing${r.last_period ? ': ' + r.last_period : ''}`, table(list(r.failing), [{ h: 'Student', html: x => `<a href="#" data-card="${x.student_id}"><b>${esc(x.student)}</b></a>` }, { h: 'Course', v: x => x.course }, { h: 'Teacher', v: x => x.teacher || '' },
        { h: 'Grade', html: x => gradeCell(x.grade, r.passing) }, { h: '', html: x => `<button class="ghost sm" data-chg="${x.id}" data-was="${x.grade}">Change</button>` }], { empty: 'Nobody is below passing.' }) +
        `<p class="small muted">Passing is ${r.passing} (Settings › Grades and transcripts, from the district's grading policy).</p>`) +
      card('Grade changes', table(list(r.changes), [{ h: 'When', v: c => when(c.at) }, { h: 'Student', v: c => c.student }, { h: 'Course', v: c => c.course || '' }, { h: 'Change', v: c => `${c.old ?? 'none'} to ${c.new}` }, { h: 'Why', v: c => c.reason }, { h: 'By', v: c => c.by || '' }],
        { empty: 'No grade has been changed after posting.' })) +
      card('Graduation plans', table(list(r.requirements), [{ h: 'Plan', v: q => q.plan }, { h: 'Subject', v: q => q.subject }, { h: 'Credits', v: q => q.credits }, { h: 'Basis', v: q => q.basis || '' }],
        { search: false, empty: 'No plan entered. The district enters its own requirements; the state programs are not built in.' }),
        (r.can_setup ? '<button class="ghost sm" id="newgradreq">Add a requirement</button> ' : '') + '<button class="ghost sm" id="setplan">Put a student on a plan</button> <button class="ghost sm" id="xfer">Enter transfer credit</button>') : '') +
    (r.weights ? card('Course weights', table(list(r.weights.courses).filter(c => +c.extra > 0), [{ h: 'Course', v: c => c.name }, { h: 'Extra points', num: true, v: c => Number(c.extra) }, { h: 'Why', v: c => c.label || '' }], { search: false, empty: 'No course carries extra points.' }) +
      `<p class="small muted">${r.weights.on ? 'Transcripts show a weighted average with these points added.' : 'The weighted average is off, so these change nothing yet. Turn on "Show a weighted average" in Settings › Grades and transcripts.'}</p>`,
      '<button class="ghost sm" id="newweight">Set extra points</button>') : '');
  // Every comment is sent as it stands, so one that is cleared comes off the report card
  bind('[data-post]', 'click', (e, b) => { const c = mine.find(x => x.id === b.dataset.post), who = list(c.kids);
    formDialog(`${c.posted ? 'Post again' : 'Post grades'}: ${c.name}`, who.map(s => ({ name: s.id, label: s.name + (s.grade != null ? `, posted ${Number(s.grade)}` : ''), type: 'textarea', rows: 2, full: true, value: s.comment || '' })), c.posted ? 'Post again' : 'Post grades',
      f => send('post_class_grades', { p_class: c.id, p_period: r.open.id, p_comments: Object.fromEntries(who.map(s => [s.id, String(f[s.id] ?? '').trim()])) }, x => `${x.posted} posted${x.ungraded ? `, ${x.ungraded} with no grade yet` : ''}.`, again),
      `Posting copies each student\'s average for ${esc(r.open.name)} from your gradebook. A comment is up to you: families read it on the report card.`); });
  bind('#newweight', 'click', () => formDialog('Set a course\'s extra points', [{ name: 'course', label: 'Course', type: 'select', options: pick(list(r.weights.courses)) },
    { name: 'extra', label: 'Extra points', type: 'number', step: '0.01', min: 0, required: true, help: 'Added to the course\'s final grade in the weighted average. Enter 0 to take a weight off.' }, { name: 'label', label: 'Why', placeholder: 'Honors' }], 'Save',
    f => send('set_course_weight', { p_course: f.course, p_extra: +f.extra, p_label: f.label }, 'Saved', again), 'From the district\'s own grading policy.'));
  bind('[data-type]', 'click', (e, b) => { const c = typed.find(x => x.id === b.dataset.type);
    formDialog(`${c.name}: ${r.open.name}`, c.students.map(s => ({ name: s.id, label: s.name, type: 'number', min: 0, value: s.grade != null ? Number(s.grade) : '' })), 'Save',
      f => send('enter_class_grades', { p_class: c.id, p_period: r.open.id, p_grades: Object.fromEntries(c.students.filter(s => f[s.id] !== '' && f[s.id] != null).map(s => [s.id, String(f[s.id])])) }, x => `${x.posted} saved.`, again),
      'Leave a student blank if there is no grade yet. You can change a grade here until the period closes.'); });
  bind('#onegrade', 'click', () => formDialog('Enter one grade', [{ ...student, options: kids.map(k => ({ value: k.number, label: k.name })) }, { name: 'course', label: 'Course', type: 'select', options: pick(list(r.courses)) },
    { name: 'grade', label: 'Grade', type: 'number', min: 0, required: true }, { name: 'comment', label: 'Comment for the family', full: true }], 'Save',
    f => send('enter_period_grade', { p_student: f.student, p_course: f.course, p_period: r.open.id, p_grade: +f.grade, p_comment: f.comment || null }, x => x.said, again)));
  bind('[data-pstat]', 'click', (e, b) => { const [id, st] = b.dataset.pstat.split('|'); send('set_grading_period_status', { p_id: id, p_status: st }, st === 'Closed' ? 'Closed. Families can see report cards.' : 'Open for posting', again); });
  bind('#newperiod', 'click', () => formDialog('Add a grading period', [{ name: 'seq', label: 'Order', type: 'number', value: periods.length + 1, min: 1 }, { name: 'name', label: 'Name', required: true }, { name: 's', label: 'First day', type: 'date', required: true },
    { name: 'e', label: 'Last day', type: 'date', required: true }], 'Add', f => send('save_grading_period', { p_year: r.year, p_seq: +f.seq, p_name: f.name, p_starts: f.s, p_ends: f.e }, 'Added', again)));
  bind('#finalize', 'click', () => formDialog('Finalize the year', [{ name: 'campus', label: 'Campus', type: 'select', options: pick(list(r.campuses)) }], 'Finalize',
    f => send('finalize_year_grades', { p_year: r.year, p_campus: f.campus }, x => `${x.entries} final grades written to transcripts.`, again), 'Averages each course\'s period grades and awards credit at or above passing. Every period must be closed.'));
  bind('[data-chg]', 'click', (e, b) => formDialog('Change a posted grade', [{ name: 'grade', label: `New grade (was ${b.dataset.was})`, type: 'number', required: true, min: 0 }, { name: 'reason', label: 'Why', required: true, full: true }], 'Change',
    f => send('change_posted_grade', { p_id: b.dataset.chg, p_grade: +f.grade, p_reason: f.reason }, 'Changed', again), 'Whoever posted a grade can\'t change it. The reason is kept.'));
  bind('#newgradreq', 'click', () => formDialog('Add a graduation requirement', [{ name: 'plan', label: 'Plan', required: true }, { name: 'subject', label: 'Subject', required: true, help: 'Matches the subject on the course.' },
    { name: 'credits', label: 'Credits', type: 'number', step: '0.5', required: true }, { name: 'basis', label: 'Law or policy behind it', full: true }], 'Add',
    f => send('save_graduation_requirement', { p_plan: f.plan, p_subject: f.subject, p_credits: +f.credits, p_basis: f.basis }, 'Added', again)));
  bind('#setplan', 'click', () => formDialog('Put a student on a plan', [student, { name: 'plan', label: 'Plan', type: 'select', options: [...new Set(list(r.requirements).map(q => q.plan))] }], 'Save',
    f => send('set_student_grad_plan', { p_student: f.student, p_plan: f.plan }, 'Saved', again)));
  bind('#xfer', 'click', () => formDialog('Enter transfer credit', [student, { name: 'school', label: 'School', required: true }, { name: 'year', label: 'School year', required: true, placeholder: '2025-26' }, { name: 'title', label: 'Course', required: true },
    { name: 'subject', label: 'Subject' }, { name: 'grade', label: 'Grade', type: 'number' }, { name: 'credit', label: 'Credit', type: 'number', step: '0.5', required: true }], 'Add',
    f => send('add_transfer_credit', { p_student: f.student, p_year_name: f.year, p_school: f.school, p_course_title: f.title, p_subject: f.subject, p_grade: f.grade ? +f.grade : null, p_credit: +f.credit }, 'Added', again)));
  const openTranscript = async sid => { const t = await rpc('student_transcript', { p_student: sid }); if (!t) return toast(whyNot('That transcript isn\'t yours to open.'), 'bad');
    openDialog('Transcript', `${transcriptHtml(t)}<p class="small muted">District transcript. It is not in the state's Academic Achievement Record format. Ask Student Services for that.</p>
      <p class="formactions"><button class="ghost" id="tx">Close</button>${t.can_manage ? '<button class="primary" id="tissue">Issue an official copy</button>' : ''}</p>`, dlg => {
        dlg.querySelector('#tx').addEventListener('click', closeDialog);
        dlg.querySelector('#tissue')?.addEventListener('click', () => formDialog('Issue an official copy', [{ name: 'dest', label: 'Where is it going?', required: true }, { name: 'purpose', label: 'What is it for?', required: true, full: true }], 'Issue and print', async f => {
          const x = await rpc('issue_transcript', { p_student: sid, p_purpose: f.purpose, p_destination: f.dest }); if (x.allowed === false) return toast(x.reason, 'bad');
          closeDialog(); printable('Transcript', `<h1>${esc(x.district || '')}</h1>${transcriptHtml(x)}<p><small>Issued ${new Date(x.issued_at).toLocaleDateString('en-US', { timeZone: zone.tz })} for ${esc(f.dest)}. ${esc(x.note)}</small></p>`); }, 'This is logged on the student\'s record.'));
      }); };
  bind('#transcript', 'click', () => formDialog('Open a transcript', [student], 'Open', f => { closeDialog(); openTranscript(f.student); }));
  bind('[data-card]', 'click', (e, a) => { e.preventDefault(); openTranscript(a.dataset.card); });
}

// ---------------------------------------------------------------- Discipline (0157)
const nowLocal = () => nowBox();
async function disciplinePage() {
  const r = await load('Discipline', 'discipline_overview'); if (!r) return;
  const codes = list(r.codes), beh = codes.filter(c => c.kind === 'behavior'), acts = codes.filter(c => c.kind === 'action'), again = disciplinePage, kids = list(r.students), camps = list(r.campuses);
  const incs = list(r.incidents);
  main().innerHTML = head('Discipline', 'Any staff member files a referral. An administrator reads it, decides, and records how the parent was told. Narratives are encrypted, and each time one is opened it is logged against every student in it.',
      '<button class="primary" id="newinc">File a referral</button>') +
    (beh.length ? '' : '<div class="notice">No behaviors entered yet. Student Services enters the district\'s list from the Student Code of Conduct.</div>') +
    (r.can_manage ? kpis([{ label: 'Open incidents', value: incs.filter(i => i.status === 'Open').length, tone: incs.some(i => i.status === 'Open') ? 'warn' : 'ok' },
          { label: 'Parent notice to record', value: incs.reduce((a, i) => a + i.notice_due, 0), tone: incs.some(i => i.notice_due) ? 'bad' : 'ok' },
          { label: 'On the removal watch list', value: list(r.removals).length, sub: `${r.watch_days} days or more this year` },
          { label: 'Restraints and time-outs', value: list(r.restraints).length, sub: 'this school year' }]) +
      card('Incidents', table(incs, [{ h: 'When', v: i => when(i.occurred_at) }, { h: 'Behavior', html: i => `<b>${esc(i.behavior || '')}</b><div class="small muted">${esc(i.campus || '')}</div>` },
        { h: 'Students', v: i => i.students }, { h: 'Actions', html: i => `${i.actions}${i.notice_due ? ' ' + pill('Notice due', 'bad') : ''}` }, { h: 'Filed by', v: i => i.reported_by || '' },
        { h: 'Status', html: i => pill(i.status, i.status === 'Open' ? 'warn' : 'ok') }, { h: '', html: i => `<button class="ghost sm" data-inc="${i.id}">Open</button>` }], { empty: 'No incidents.' }) +
        '<p class="small muted">Opening an incident decrypts it and is logged. Which behavior requires which action, hearings and appeals come from the Student Code of Conduct and Tex. Educ. Code ch. 37: not built in: ask Student Services.</p>') + '<div id="dlimits"></div>' +
      `<div class="cols">${card('Removal watch list', table(list(r.removals), [{ h: 'Student', v: x => x.student }, { h: 'Grade', v: x => x.grade || '' }, { h: 'Days removed', v: x => x.days }], { search: false, empty: 'Nobody is at the watch level.' }) +
          '<p class="small muted">The district\'s own early warning (Settings › Discipline). The limits on removing a student with a disability are not built in: ask Student Services.</p>')}
        ${card('By behavior, this year', table(list(r.by_behavior), [{ h: 'Behavior', v: b => b.behavior || '' }, { h: 'Incidents', v: b => b.n }], { search: false, empty: 'Nothing yet.' }))}</div>` +
      card('Restraint and time-out log', table(list(r.restraints), [{ h: 'When', v: x => when(x.occurred_at) }, { h: 'Student', v: x => x.student }, { h: 'Kind', v: x => x.kind === 'restraint' ? 'Restraint' : 'Time-out' }, { h: 'Minutes', v: x => x.minutes ?? '' },
        { h: 'Parent told', html: x => x.parent_notified_on ? day(x.parent_notified_on) : pill('Not recorded', 'bad') }, { h: 'Written notice', html: x => x.written_notice_on ? day(x.written_notice_on) : pill('Not recorded', 'warn') },
        { h: '', html: x => `<button class="ghost sm" data-rest="${x.id}">Open</button> <button class="ghost sm" data-restnotice="${x.id}">Record notice</button>` }], { empty: 'No entries this year.' }) +
        '<p class="small muted">What must be documented, and by when the parent must be told, is set by state law and rule that are not in the legal baseline yet. The deadlines are not built in: ask Student Services.</p>',
        '<button class="ghost sm" id="newrest">Add an entry</button>')
      : card('Your referrals', table(list(r.mine), [{ h: 'Filed', v: m => when(m.filed) }, { h: 'Happened', v: m => when(m.occurred_at) }, { h: 'Status', html: m => pill(m.status, m.status === 'Open' ? 'warn' : 'ok') }],
          { search: false, empty: 'You haven\'t filed a referral in the last 90 days.' }) + '<p class="small muted">An administrator decides what happens next. You see the status, not the decision.</p>')) +
    card('Behaviors and actions', table(codes, [{ h: 'Kind', v: c => c.kind }, { h: 'Code', v: c => c.code }, { h: 'Label', v: c => c.label }, { h: 'Removes from class', v: c => c.kind === 'action' ? (c.removal ? 'Yes' : 'No') : '' },
      { h: 'State code', html: c => c.state_code ? esc(c.state_code) : '<span class="muted small">Not entered</span>' }], { search: false, empty: 'None entered.' }), r.can_codes ? '<button class="ghost sm" id="newdcode">Add</button>' : '');
  bind('#newinc', 'click', () => openDialog('File a referral', `<form id="incform" class="grid2">
      <label>Campus<select name="campus">${camps.map(c => `<option value="${c.id}">${esc(c.name)}</option>`).join('')}</select></label>
      <label>When<input name="at" type="datetime-local" value="${nowLocal()}" required></label>
      <label>Behavior<select name="behavior">${beh.map(b => `<option value="${esc(b.code)}">${esc(b.label)}</option>`).join('')}</select></label><label>Where<input name="location"></label>
      <label class="full">Students involved<select name="students" multiple size="6" required>${kids.map(k => `<option value="${k.id}">${esc(k.name)}</option>`).join('')}</select><small>Hold Ctrl or Cmd to pick more than one.</small></label>
      <label class="full">What happened<textarea name="narrative" rows="4" required></textarea><small>Encrypted. Read only by the administrators who handle discipline.</small></label>
      <div class="full formactions"><button type="button" class="ghost" id="incx">Cancel</button><button class="primary">File it</button></div></form>`, dlg => {
    dlg.querySelector('#incx').addEventListener('click', closeDialog);
    dlg.querySelector('#incform').addEventListener('submit', e => { e.preventDefault(); const f = e.target;
      send('report_incident', { p_campus: f.campus.value, p_occurred_at: districtIso(f.at.value), p_behavior: f.behavior.value, p_narrative: f.narrative.value, p_location: f.location.value,
        p_students: [...f.students.selectedOptions].map(o => ({ student: o.value, role: 'involved' })) }, 'Filed. An administrator has been told.', again); }); }));
  bind('[data-inc]', 'click', (e, b) => openIncident(b.dataset.inc));
  const dl = document.querySelector('#dlimits'), limitsFile = r.can_manage ? import('../discipline-limits.js') : null;   // 0367
  limitsFile?.then(m => m.disciplineLimits(dl, openIncident), e => { dl.innerHTML = problem(e); });
  async function openIncident(id) { const x = await rpc('incident_detail', { p_id: id }); if (x.allowed === false) return toast(x.reason, 'bad');
    const { paperFields, paperAnswers } = await limitsFile;
    openDialog(`${x.behavior || 'Incident'} · ${when(x.occurred_at)}`, `<p class="small muted">${esc(x.campus || '')}${x.location ? ' · ' + esc(x.location) : ''} · filed by ${esc(x.reported_by || '')} · this opening was logged</p>
      <p>${esc(x.narrative || '')}</p>
      ${table(list(x.students), [{ h: 'Student', v: s => s.name }, { h: 'Grade', v: s => s.grade || '' }, { h: 'Part', v: s => ({ involved: 'Involved', harmed: 'Harmed', witness: 'Witness' })[s.role] }, { h: 'Days removed this year', v: s => s.removed_days }], { search: false })}
      ${table(list(x.actions), [{ h: 'Student', v: a => a.student }, { h: 'Action', html: a => `<b>${esc(a.action || '')}</b>${a.approved_by ? `<div class="small muted">Approved by ${esc(a.approved_by)}</div>` : ''}${list(a.papers).map(p => `<div class="small muted">${esc(p.label)}: ${esc(day(p.dated))}, ${esc(p.kept_at)}</div>`).join('')}${a.notes ? `<div class="small muted">${esc(a.notes)}</div>` : ''}` }, { h: 'From', v: a => day(a.starts_on) }, { h: 'Days', v: a => a.days },
        { h: 'Parent told', html: a => a.parent_notified_on ? `${day(a.parent_notified_on)}<div class="small muted">${esc(a.parent_notified_how || '')}</div>` : `<button class="ghost sm" data-notice="${a.id}">Record</button>` }], { search: false, empty: 'No action decided yet.' })}
      ${list(x.waiting).map(w => `<p class="${w.status === 'Waiting' ? 'notice' : 'small'}"><b>${w.status === 'Waiting' ? 'Waiting' : 'Refused'}:</b> ${esc(w.student)}, ${esc(w.action)}, ${esc(w.days)} ${w.days === 1 ? 'day' : 'days'}. ${esc(w.answer || w.why)}</p>`).join('')}
      ${list(x.due).filter(d => !d.done_on).map(d => `<p class="small">${esc(d.label)}: ${esc(d.student)}, ${d.due_on ? `due ${esc(day(d.due_on))}` : 'no date yet'}${d.late ? ' ' + pill('Past due', 'bad') : ''}</p>`).join('')}
      <p class="formactions"><button class="ghost" id="ix">Close window</button>${x.status === 'Open' && !x.mine ? '<button class="ghost" id="iact">Decide an action</button><button class="primary" id="iclose">Close the incident</button>' : ''}</p>
      ${x.mine ? '<p class="small muted">You filed this one, so another administrator decides it.</p>' : ''}`, dlg => {
        dlg.querySelector('#ix').addEventListener('click', closeDialog);
        dlg.querySelector('#iclose')?.addEventListener('click', () => send('close_incident', { p_id: x.id }, 'Closed', again));
        dlg.querySelectorAll('[data-notice]').forEach(n => n.addEventListener('click', () => formDialog('How was the parent told?', [{ name: 'how', label: 'How', required: true, placeholder: 'Phone call with the mother' }, { name: 'on', label: 'When', type: 'date', value: today() }], 'Save',
          f => send('record_discipline_notice', { p_action: n.dataset.notice, p_how: f.how, p_on: f.on }, 'Recorded', again))));
        dlg.querySelector('#iact')?.addEventListener('click', () => formDialog('Decide an action', [
          { name: 'student', label: 'Student', type: 'select', options: list(x.students).filter(s => s.role === 'involved').map(s => ({ value: s.student, label: s.name })) },
          { name: 'action', label: 'Action', type: 'select', options: acts.map(a => ({ value: a.code, label: a.label + (a.removal ? ' (removal)' : '') })) },
          { name: 'starts', label: 'First day', type: 'date', value: today() }, { name: 'days', label: 'Days, for a removal', type: 'number', step: '0.5', min: 0 }, ...paperFields(x.papers), { name: 'notes', label: 'Notes', type: 'textarea', full: true, help: 'Encrypted.' }], 'Decide',
          f => send('assign_discipline_action', { p_incident: x.id, p_student: f.student, p_action: f.action, p_starts: f.starts, p_days: f.days ? +f.days : 0, p_notes: f.notes, p_papers: paperAnswers(x.papers, f) }, y => y.note || 'Decided', again)));
      }); }
  bind('#newrest', 'click', () => formDialog('Restraint or time-out', [{ name: 'student', label: 'Student', type: 'select', options: pick(kids) }, { name: 'kind', label: 'Kind', type: 'select', options: [{ value: 'restraint', label: 'Restraint' }, { value: 'time_out', label: 'Time-out' }] },
    { name: 'at', label: 'When', type: 'datetime-local', value: nowLocal(), required: true }, { name: 'minutes', label: 'Minutes', type: 'number', min: 0 }, { name: 'staff', label: 'Staff who did it or watched', required: true, full: true },
    { name: 'desc', label: 'What happened', type: 'textarea', required: true, full: true, help: 'Encrypted.' }], 'Save',
    f => send('log_restraint', { p_student: f.student, p_occurred_at: districtIso(f.at), p_kind: f.kind, p_minutes: f.minutes ? +f.minutes : null, p_staff: f.staff, p_description: f.desc }, y => y.note || 'Saved', again)));
  bind('[data-rest]', 'click', async (e, b) => { const x = await rpc('restraint_detail', { p_id: b.dataset.rest }); if (!x) return toast(whyNot('That entry isn\'t yours to open.'), 'bad');
    openDialog(`${x.student} · ${when(x.occurred_at)}`, `<p class="small muted">${x.kind === 'restraint' ? 'Restraint' : 'Time-out'}${x.minutes != null ? `, ${x.minutes} minutes` : ''} · ${esc(x.staff || '')} · this opening was logged</p><p>${esc(x.description || '')}</p>
      <p class="formactions"><button class="primary" id="rx">Close</button></p>`, d => d.querySelector('#rx').addEventListener('click', closeDialog)); });
  bind('[data-restnotice]', 'click', (e, b) => formDialog('Record notice to the parent', [{ name: 'how', label: 'How the parent was told' }, { name: 'on', label: 'When', type: 'date', value: today() }, { name: 'written', label: 'Written notice sent on', type: 'date' }], 'Save',
    f => send('record_restraint_notice', { p_id: b.dataset.restnotice, p_how: f.how, p_on: f.on || null, p_written_on: f.written || null }, 'Recorded', again)));
  bind('#newdcode', 'click', () => formDialog('Add a behavior or action', [{ name: 'kind', label: 'Kind', type: 'select', options: ['behavior', 'action'] }, { name: 'code', label: 'Code', required: true }, { name: 'label', label: 'Label', required: true },
    { name: 'removal', label: 'Removes from class (actions)', type: 'select', options: ['No', 'Yes'] }, { name: 'state', label: 'State code', help: 'Leave blank if not confirmed.' }], 'Add',
    f => send('save_discipline_code', { p_kind: f.kind, p_code: f.code, p_label: f.label, p_removal: f.removal === 'Yes', p_state_code: f.state }, 'Added', again)));
}

// ---------------------------------------------------------------- Special programs (0158)
const PROGRAMS = [{ value: 'special_education', label: 'Special education' }, { value: 'section_504', label: 'Section 504' }, { value: 'emergent_bilingual', label: 'Emergent bilingual' }, { value: 'gifted', label: 'Gifted and talented' }];
const STEPS = [['consent_requested', 'Consent requested'], ['consent_received', 'Consent received'], ['consent_refused', 'Consent refused'], ['evaluation_completed', 'Evaluation completed'], ['eligible', 'Found eligible'],
  ['not_eligible', 'Found not eligible'], ['annual_review', 'Annual review held'], ['reevaluation', 'Reevaluation completed'], ['exit', 'Exited the program'], ['note', 'Note']].map(([value, label]) => ({ value, label }));
const li = (rows, f) => rows.length ? `<ul>${rows.map(x => `<li>${f(x)}</li>`).join('')}</ul>` : '<p class="small muted">None yet.</p>';

async function openCase(id, again) {
  const c = await rpc('program_case_detail', { p_case: id }); if (c.allowed === false) return toast(c.reason, 'bad');
  const reopen = () => { again(); openCase(id, again); };
  const draft = list(c.plans).find(p => p.status === 'Draft'), fin = list(c.plans).find(p => p.status === 'Final');
  const planHtml = (p, edit) => `<h3>${p.status === 'Draft' ? 'Draft plan' : c.status === 'Active' ? 'Plan in force' : 'Last plan, no longer in force'} <span class="small muted">version ${p.version}${p.starts_on ? ` · ${day(p.starts_on)} to ${day(p.ends_on)}` : ''}${p.meeting_date ? ` · meeting ${day(p.meeting_date)}` : ''}</span></h3>
    <p><b>Present levels.</b> ${esc(p.present_levels || 'Not written yet.')}</p>
    <b>Goals</b>${li(list(p.goals), g => `${g.area ? `<b>${esc(g.area)}:</b> ` : ''}${esc(g.goal)}${g.measure ? ` <span class="small muted">Measured by: ${esc(g.measure)}.</span>` : ''}${g.baseline ? ` <span class="small muted">Baseline: ${esc(g.baseline)}.</span>` : ''}
      ${g.progress ? ` ${pill(g.progress.status, g.progress.status === 'Not enough progress' ? 'bad' : g.progress.status === 'Mastered' ? 'ok' : '')} <span class="small muted">${day(g.progress.on)} ${esc(g.progress.note || '')}</span>` : ''}
      ${!edit && c.can_write && c.status === 'Active' ? ` <a href="#" data-prog="${g.id}">Record progress</a>` : ''}${edit ? ` <a href="#" data-rm="plan_goals|${g.id}">Remove</a>` : ''}`)}
    <b>Services</b>${li(list(p.services), x => `${esc(x.service)}${x.minutes ? `, ${x.minutes} minutes` : ''}${x.frequency ? `, ${esc(x.frequency)}` : ''}${x.provider ? `, ${esc(x.provider)}` : ''}${x.location ? `, ${esc(x.location)}` : ''}${edit ? ` <a href="#" data-rm="plan_services|${x.id}">Remove</a>` : ''}`)}
    <b>Accommodations</b> <span class="small muted">(teachers of the student's classes see these, and only these)</span>${li(list(p.accommodations), a => `${esc(a.text)} <span class="small muted">${esc(a.applies_to)}</span>${edit ? ` <a href="#" data-rm="plan_accommodations|${a.id}">Remove</a>` : ''}`)}
    <b>Signatures</b>${li(list(p.signatures), x => `${esc(x.name)}, ${esc(x.role)}, ${day(x.on)}${x.agreed ? '' : ' ' + pill('Disagrees', 'warn')}${edit ? ` <a href="#" data-rm="plan_signatures|${x.id}">Remove</a>` : ''}`)}
    ${p.meeting_notes ? `<p><b>Meeting notes.</b> ${esc(p.meeting_notes)}</p>` : ''}
    ${c.can_write && (p.status === 'Draft' || c.status === 'Active') ? sigStrip({ title: `${c.program} plan: ${c.student}`, stack: 'student', kind: 'plan', id: p.id, ref: '#/student_records/special-programs',
        label: 'Send the plan for signature', why: 'Parents and team members sign the plan; when it is sealed, their names are added to the plan\'s signatures.' }) : ''}`;
  openDialog(`${c.student} · ${c.program}`, `<p class="small muted">Grade ${esc(c.grade || '')} · ${status(c.status)} · case manager ${esc(c.case_manager || 'not named')} · opened ${day(c.opened_on)} · this opening was logged</p>
    ${list(c.deadlines).map(d => `<p class="${d.late ? 'notice' : 'small'}"><b>${esc(d.label)}</b> due ${d.due ? day(d.due) : 'when the calendar reaches it'}${d.late ? ' (past due)' : ''}${d.basis ? ` <span class="muted">${esc(d.basis)}</span>` : ''}</p>`).join('')}
    <p><b>Referral.</b> ${esc(c.referral_reason || '')} <span class="small muted">${esc(c.referral_source || '')}</span></p>
    <p class="small"><b>Team:</b> ${list(c.team).map(t => `${esc(t.name)} (${esc(t.role)})`).join(', ') || 'nobody else'}</p>
    ${draft ? planHtml(draft, c.can_write) : ''}${fin ? planHtml(fin, false) : ''}
    <h3>Timeline</h3>${table(list(c.events), [{ h: 'When', v: e => day(e.on) }, { h: 'Step', v: e => e.kind }, { h: 'Notes', v: e => e.notes || '' }, { h: 'By', v: e => e.by || '' }], { search: false })}
    <p class="small muted">The district's record. State forms, required committee members, notices and timelines are not built in: ask Student Services.</p>
    <p class="formactions"><button class="ghost" id="cx">Close window</button>${c.can_staff ? '<button class="ghost" id="cteam">Staff the case</button>' : ''}
      ${c.can_write ? `<button class="ghost" id="cstep">Record a step</button>${['Plan', 'Active'].includes(c.status) ? `<button class="ghost" id="cplan">${draft ? 'Edit the draft' : fin && c.status === 'Active' ? 'Start a review' : 'Start the plan'}</button>` : ''}
      ${draft ? '<button class="ghost" id="citem">Add to the draft</button><button class="primary" id="cfinal">Make the plan final</button>' : ''}` : ''}</p>`, dlg => {
    const on = (sel, fn) => dlg.querySelectorAll(sel).forEach(el => el.addEventListener('click', e => { e.preventDefault(); fn(el); }));
    on('#cx', closeDialog);
    on('#cstep', () => formDialog('Record a step', [{ name: 'kind', label: 'Step', type: 'select', options: STEPS }, { name: 'on', label: 'When', type: 'date', value: today() }, { name: 'notes', label: 'Notes', type: 'textarea', full: true, help: 'Encrypted.' }], 'Record',
      f => send('add_program_event', { p_case: id, p_kind: f.kind, p_on: f.on, p_notes: f.notes }, x => x.note || 'Recorded', reopen),
      c.status === 'Active' ? 'A reevaluation leaves the plan in force. Leaving the program, not eligible, or a parent withdrawing consent closes the case, and teachers stop seeing its accommodations.' : ''));
    on('#cteam', async () => { const o = await rpc('programs_overview'); formDialog('Staff the case', [{ name: 'person', label: 'Person', type: 'select', options: pick(list(o.staff)) },
      { name: 'role', label: 'Role', type: 'select', options: [{ value: 'case_manager', label: 'Case manager' }, { value: 'program_staff', label: 'Program staff' }, { value: 'evaluator', label: 'Evaluator' }, { value: 'administrator', label: 'Administrator' }, { value: 'remove', label: 'Take off the case' }] }], 'Save',
      f => send('set_case_team', { p_case: id, p_person: f.person, p_role: f.role }, 'Saved', reopen), 'People named here can open this case. Nobody else can, apart from the administrators over the campus.'); });
    on('#cplan', () => formDialog(draft ? 'Edit the draft' : 'Start the plan', [{ name: 'starts_on', label: 'Plan starts', type: 'date', value: draft?.starts_on || today() }, { name: 'ends_on', label: 'Plan ends (next review due)', type: 'date', value: draft?.ends_on || '' },
      { name: 'meeting_date', label: 'Meeting date', type: 'date', value: draft?.meeting_date || '' }, { name: 'present_levels', label: 'Present levels', type: 'textarea', full: true, value: draft?.present_levels || fin?.present_levels || '' },
      { name: 'meeting_notes', label: 'Meeting notes', type: 'textarea', full: true, value: draft?.meeting_notes || '' }], 'Save', f => send('save_plan', { p_case: id, p: f }, 'Saved', reopen), 'Everything typed here is encrypted.'));
    on('#citem', () => formDialog('Add to the draft', [{ name: 'kind', label: 'What', type: 'select', options: [{ value: 'goal', label: 'Goal' }, { value: 'service', label: 'Service' }, { value: 'accommodation', label: 'Accommodation' }, { value: 'signature', label: 'Signature' }] },
      { name: 'text', label: 'Goal, service, accommodation, or the signer\'s name', type: 'textarea', full: true, required: true }, { name: 'a', label: 'Area (goal) · minutes (service) · role (signature)' }, { name: 'b', label: 'How measured (goal) · how often (service)' },
      { name: 'c', label: 'Baseline (goal) · provider (service) · applies to (accommodation)' }, { name: 'where', label: 'Where it is given (service)' },
      { name: 'agreed', label: 'Agrees with the plan (signature)', type: 'select', options: ['Yes', 'No'], help: 'A parent who disagrees can still sign. The plan shows it.' }], 'Add', f => {
        const p = f.kind === 'goal' ? { goal: f.text, area: f.a, measure: f.b, baseline: f.c } : f.kind === 'service' ? { service: f.text, minutes: parseInt(f.a, 10) || null, frequency: f.b, provider: f.c, location: f.where }
          : f.kind === 'accommodation' ? { text: f.text, applies_to: f.c } : { name: f.text, role: f.a || 'Member', agreed: f.agreed !== 'No' };
        send('add_plan_item', { p_plan: draft.id, p_kind: f.kind, p }, 'Added', reopen); }));
    on('[data-rm]', el => { const [t, rid] = el.dataset.rm.split('|'); send('add_plan_item', { p_plan: draft.id, p_kind: 'remove', p: { table: t, id: rid } }, 'Removed', reopen); });
    on('#cfinal', () => send('finalize_plan', { p_plan: draft.id }, 'The plan is final. Teachers now see its accommodations.', reopen));
    on('[data-prog]', el => formDialog('Record progress', [{ name: 'status', label: 'Progress', type: 'select', options: ['Progressing', 'Mastered', 'Not enough progress', 'Not started'] }, { name: 'note', label: 'Note', full: true }], 'Record',
      f => send('record_goal_progress', { p_goal: el.dataset.prog, p_status: f.status, p_note: f.note }, 'Recorded', reopen)));
  });
}

async function programsPage() {
  const r = await load('Special programs', 'programs_overview'); if (!r) return;
  const { v: acc, e: noAcc } = await part(rpc('my_accommodations'), { students: [] });
  const cases = list(r.cases), again = programsPage;
  main().innerHTML = head('Special programs', 'Special education, Section 504, emergent bilingual and gifted, in one case file. A case is open only to the people named on it and the administrators over the campus. Teachers see the accommodations to deliver, nothing else.',
      '<button class="primary" id="refer">Refer a student</button>') +
    (noAcc ? card('Accommodations for my students', problem(noAcc)) : list(acc.students).length ? card('Accommodations for my students', table(list(acc.students), [{ h: 'Student', html: x => `<b>${esc(x.student)}</b>` }, { h: 'Class', v: x => x.class },
        { h: 'Deliver', html: x => list(x.accommodations).map(a => `${esc(a.text)} <span class="small muted">${esc(a.applies_to)}</span>`).join('<br>') }], { search: false }) +
        '<p class="small muted">From each student\'s plan. Reading this list is logged.</p>') : '') +
    (r.sees_cases ? kpis([{ label: 'Open cases', value: cases.filter(c => !['Closed', 'Not eligible', 'Exited'].includes(c.status)).length }, { label: 'Deadlines past due', value: cases.filter(c => c.late).length, tone: cases.some(c => c.late) ? 'bad' : 'ok' },
          { label: 'Waiting for a case manager', value: cases.filter(c => !c.case_manager && c.status === 'Referral').length, tone: cases.some(c => !c.case_manager && c.status === 'Referral') ? 'warn' : 'ok' },
          { label: 'Reviews due in 60 days', value: cases.filter(c => c.review_due && new Date(c.review_due) - Date.now() < 60 * 864e5).length }]) +
      card('Cases', table(cases, [{ h: 'Student', html: c => `<b>${esc(c.student)}</b>` }, { h: 'Program', v: c => c.program }, { h: 'Status', html: c => status(c.status) }, { h: 'Case manager', html: c => c.case_manager ? esc(c.case_manager) : pill('Not named', 'warn') },
        { h: 'Next deadline', html: c => c.next_label ? `${esc(c.next_label)}<div class="small ${c.late ? 'bad' : 'muted'}">${c.next_due ? day(c.next_due) : ''}${c.late ? ' · past due' : ''}</div>` : '' },
        { h: 'Review due', v: c => c.review_due ? day(c.review_due) : '' }, { h: '', html: c => `<button class="ghost sm" data-case="${c.id}">Open</button>` }], { empty: 'No cases.' }) +
        '<p class="small muted">Opening a case decrypts it and is logged on the student\'s record.</p>') +
      `<div class="cols">${card('By program', table(list(r.by_program), [{ h: 'Program', v: x => x.program }, { h: 'Open cases', v: x => x.open }, { h: 'With a plan in force', v: x => x.active }], { search: false, empty: 'Nothing yet.' }))}
        ${card('Deadline clocks', table(list(r.rules), [{ h: 'Program', v: x => x.program }, { h: 'Clock', html: x => `<b>${esc(x.label)}</b>${x.basis ? `<div class="small muted">${esc(x.basis)}</div>` : ''}` }, { h: 'Days', v: x => `${x.days} ${x.day_kind}` }],
          { search: false, empty: 'No clocks entered. The district enters each timeline with the law behind it. None are built in.' }), r.can_rules ? '<button class="ghost sm" id="newrule">Add a clock</button>' : '')}</div>` : '');
  bind('#refer', 'click', () => formDialog('Refer a student', [{ name: 'student', label: 'Student', type: 'select', options: pick(list(r.students)) }, { name: 'program', label: 'For', type: 'select', options: PROGRAMS },
    { name: 'reason', label: 'What have you seen?', type: 'textarea', required: true, full: true, help: 'Encrypted. Read only by the program staff.' }], 'Refer',
    f => send('refer_student', { p_student: f.student, p_program: f.program, p_reason: f.reason }, x => x.note || 'Referred', again), 'You won\'t see the case afterwards unless you are put on it.'));
  bind('[data-case]', 'click', (e, b) => openCase(b.dataset.case, again));
  bind('#newrule', 'click', () => formDialog('Add a deadline clock', [{ name: 'program', label: 'Program', type: 'select', options: PROGRAMS }, { name: 'label', label: 'What is due', required: true },
    { name: 'from', label: 'Starts at', type: 'select', options: [{ value: 'referral', label: 'Referral' }, { value: 'plan_final', label: 'Plan made final' }, ...STEPS.filter(s => s.value !== 'note')] }, { name: 'to', label: 'Stops at', type: 'select', options: STEPS.filter(s => s.value !== 'note') },
    { name: 'days', label: 'Days', type: 'number', min: 1, required: true }, { name: 'day_kind', label: 'Counted in', type: 'select', options: [{ value: 'school', label: 'School days' }, { value: 'calendar', label: 'Calendar days' }] },
    { name: 'basis', label: 'Law or policy behind it', full: true }], 'Add',
    f => send('save_program_deadline_rule', { p_program: f.program, p_from: f.from, p_to: f.to, p_days: +f.days, p_day_kind: f.day_kind, p_label: f.label, p_basis: f.basis }, 'Added', again),
    'For a clock that repeats, like a yearly review, pick the same step for both: each one starts the next. Add a second clock that starts at Plan made final for the first review.'));
}

const pages = { Enrollment: enrollmentPage, 'Next year': async () => (await import('./next-year.js')).nextYearPage(), Compare: async () => (await import('./next-year.js')).comparePage(), Attendance: () => attendancePage(), Scheduling: () => schedulingPage(), 'Report cards': gradesPage, Discipline: disciplinePage, 'Special programs': programsPage, 'Data protection': protectionPage };
export default pages;
