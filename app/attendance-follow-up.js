// Attendance follow-up (0366): who reached one of the district's counts, what was done, letters and the referral file.
// Shown on Student Records › Attendance and loaded with it. The server decides who may, and never sends a file anywhere.
import { $, esc, day, when, rpc, bind, toast, pill, table, card, openDialog, closeDialog, formDialog } from './ui.js';
import { list, today, send, limitsCard, bindLimits, UNVERIFIED } from './student-limits.js';

const STEPS = ['Call', 'Meeting', 'Prevention plan', 'Notice', 'Referral review', 'Other'];
const HOW = ['Handed to the parent', 'Mail', 'Certified mail', 'Sent home with the student'];
const TONE = { Draft: 'warn', 'Sent back': 'bad', Approved: 'warn', Delivered: 'ok', Reviewed: 'warn', 'Filed by a person': 'ok' };
// The wording a district starts from. It cites nothing, and Student Services changes it to fit.
const STARTER = 'Dear {parent},\n\n{student}, grade {grade}, has been absent from {campus} {absences} days this school year with no note: {days}.\n\nPlease call the campus attendance office so we can help.';

export async function followUp(box) {
  if (!box) return;
  let d; try { d = await rpc('attendance_follow_up'); } catch (e) { box.innerHTML = `<div class="notice">${esc(e.message)}</div>`; return; }
  if (!d?.allowed) { box.innerHTML = ''; return; }
  const again = () => followUp($('#followup') || box), open = id => studentDialog(id, again);
  box.innerHTML = card('Attendance follow-up',
      (d.in_force ? '' : `<div class="notice">No count is in force, so nobody is listed by a count yet. The counts in Tex. Educ. Code ch. 25: ${UNVERIFIED}. ${d.can_rules ? 'Enter what you read under Counts and papers.' : 'Student Services enters them.'}</div>`) +
      table(list(d.list), [
        { h: 'Student', html: s => `<b>${esc(s.name)}</b><div class="small muted">Grade ${esc(s.grade || '?')} · ${esc(s.campus || '')}</div>` },
        { h: 'Unexcused this year', html: s => `<a href="#" data-kid="${s.student}" aria-label="${s.unexcused} unexcused absences, open ${esc(s.name)}">${s.unexcused}</a><div class="small muted">${s.last ? `last ${esc(day(s.last))}` : ''}</div>` },
        { h: 'Count reached', html: s => list(s.reached).map(r => `<div class="small">${esc(r.words)} ${r.answered_on ? pill('Done', 'ok') : ''}<span class="muted"> ${esc(day(r.on))}</span></div>`).join('') || '<span class="small muted">None</span>' },
        { h: 'Done so far', html: s => list(s.done).slice(0, 3).map(x => `<div class="small">${esc(x.kind)}, ${esc(day(x.on))} <span class="muted">${esc(x.by || '')}</span></div>`).join('') || pill('Nothing yet', 'warn') },
        { h: 'Next', html: s => s.next ? `<b>${esc(s.next)}</b><div class="small ${s.late ? 'bad' : 'muted'}">${s.next_on ? esc(day(s.next_on)) : ''}${s.late ? ' · past due' : ''}</div>` : '<span class="small muted">Nothing set</span>' },
        { h: '', html: s => `<button class="ghost sm" data-kid="${s.student}" aria-label="Open ${esc(s.name)}">Open</button>` }], { empty: 'Nobody has reached a count, and no follow-up is open.' }) +
      '<p class="small muted">Counted from the official record since the first day of this school year. A corrected or excused absence comes off by itself.</p>',
      '<button class="ghost sm" id="fustart">Start for another student</button>') +
    (list(d.letters).length || list(d.packets).length ? card('Letters and files to finish', table([...list(d.letters).map(l => ({ ...l, letter: true })), ...list(d.packets).map(p => ({ ...p, title: 'Referral file' }))], [
        { h: 'What', html: x => `<b>${esc(x.title)}</b><div class="small muted">${esc(x.student)}${x.to ? `, to ${esc(x.to)}` : ''}</div>` }, { h: 'By', html: x => `${esc(x.by || '')}<div class="small muted">${esc(when(x.on))}</div>` },
        { h: 'Status', html: x => pill(x.status, TONE[x.status]) }, { h: '', html: x => `<button class="ghost sm" data-${x.letter ? 'letter' : 'packet'}="${x.id}" aria-label="Open ${esc(x.title)} for ${esc(x.student)}">Open</button>` }], { search: false })) : '') +
    limitsCard('Counts and papers', d, 'How many unexcused absences ask for which step, and what a referral file must hold.') +
    card('Letters the district wrote', table(list(d.templates), [{ h: 'Letter', html: t => `<b>${esc(t.name)}</b><div class="small muted">${esc(t.title)}</div>` }, { h: 'Language', v: t => t.language },
        { h: 'Counsel', html: t => t.counsel ? esc(t.counsel) : `<span class="small muted">${UNVERIFIED}</span>` },
        { h: '', html: t => d.can_rules ? `<button class="ghost sm" data-tpl="${t.id}" aria-label="Change ${esc(t.name)}">Change</button>` : '' }], { search: false, empty: 'No letter yet. Student Services writes the wording.' }) +
      `<p class="small muted">Email to parents is <b>${d.email_on ? 'on' : 'off'}</b> (Settings › Attendance). The email says a letter is waiting and names no student.</p>`,
      d.can_rules ? '<button class="ghost sm" id="newtpl">Add</button>' : '');
  bindLimits('attendance', d, again);
  bind('[data-kid]', 'click', (e, b) => open(b.dataset.kid), box);
  bind('[data-letter]', 'click', (e, b) => letterDialog(b.dataset.letter, again), box);
  bind('[data-packet]', 'click', (e, b) => packetDialog(b.dataset.packet, again), box);
  bind('#fustart', 'click', () => formDialog('Start attendance follow-up', [{ name: 's', label: 'Student', type: 'select', options: list(d.students).map(s => ({ value: s.id, label: s.name })) }], 'Open', f => open(f.s)));
  const tpl = t => formDialog(t ? 'Change a letter' : 'Add a letter', [{ name: 'name', label: 'Name', required: true, value: t?.name }, { name: 'language', label: 'Language, such as en or es', required: true, value: t?.language || 'en' },
    { name: 'title', label: 'Title on the letter', required: true, full: true, value: t?.title || 'Attendance of {student}' }, { name: 'body', label: 'Wording', type: 'textarea', rows: 10, full: true, required: true, value: t?.body || STARTER, help: 'Blanks: {parent}, {student}, {grade}, {campus}, {district}, {date}, {absences}, {days}.' },
    { name: 'basis', label: 'Law or policy it rests on', value: t?.basis }, { name: 'counsel', label: 'Who in counsel read it, and when', value: t?.counsel, help: `Blank shows ${UNVERIFIED} to whoever approves a letter.` }], 'Save',
    f => send('save_attendance_template', { p: { ...f, id: t?.id || null } }, 'Saved', again));
  bind('#newtpl', 'click', () => tpl(null));
  bind('[data-tpl]', 'click', (e, b) => tpl(d.templates.find(t => t.id === b.dataset.tpl)), box);
}

async function read(fn, params) { try { const x = await rpc(fn, params); if (x?.allowed === false) { toast(x.reason, 'bad'); return null; } return x; } catch (e) { toast(e.message, 'bad'); return null; } }

async function studentDialog(id, again) {
  const s = await read('attendance_follow_up_student', { p_student: id }); if (!s) return;
  const back = () => { again(); studentDialog(id, again); };
  openDialog(`${s.name} · attendance`, `<p class="small muted">Grade ${esc(s.grade || '?')} · ${esc(s.campus || '')} · this opening was logged</p>
    <p><b>${s.absences.length}</b> unexcused absences this school year: ${list(s.absences).map(d => esc(day(d))).join('; ') || 'none'}.</p>
    ${list(s.reached).map(r => `<p class="${r.answered_on ? 'small' : 'notice'}">${esc(r.words)}. Reached ${esc(day(r.on))}${r.answered_on ? `, done ${esc(day(r.answered_on))}` : r.due ? `, due ${esc(day(r.due))}` : ''}.</p>`).join('')}
    <h3>What was done</h3>${table(list(s.steps), [{ h: 'When', v: x => day(x.on) }, { h: 'Step', v: x => x.kind }, { h: 'What happened', v: x => x.note || '' }, { h: 'By', v: x => x.by || '' }], { search: false, empty: 'Nothing yet.' })}
    ${list(s.letters).length || list(s.packets).length ? `<h3>Letters and files</h3>${table([...list(s.letters).map(l => ({ ...l, letter: true })), ...list(s.packets).map(p => ({ ...p, title: 'Referral file' }))], [{ h: 'What', html: x => `${esc(x.title)}${x.to ? `<div class="small muted">to ${esc(x.to)}</div>` : ''}` },
      { h: 'Status', html: x => `${pill(x.status, TONE[x.status])}${x.delivered_on ? `<div class="small muted">${esc(x.how)}, ${esc(day(x.delivered_on))}</div>` : ''}` }, { h: '', html: x => `<button class="ghost sm" data-${x.letter ? 'dl' : 'dp'}="${x.id}" aria-label="Open ${esc(x.title)}">Open</button>` }], { search: false })}` : ''}
    ${s.no_adults ? `<p class="notice">${esc(s.no_adults)}</p>` : ''}
    <p class="formactions"><button class="primary" id="fstep">Record a step</button>${list(s.adults).length ? '<button class="ghost" id="fletter">Write a letter</button>' : ''}
      ${s.open ? '<button class="ghost" id="ffile">Put together a referral file</button><button class="ghost" id="fclose">Close the follow-up</button>' : ''}</p>`, dlg => {
    const on = (q, f) => dlg.querySelectorAll(q).forEach(b => b.addEventListener('click', () => f(b)));
    on('[data-dl]', b => letterDialog(b.dataset.dl, back)); on('[data-dp]', b => packetDialog(b.dataset.dp, back));
    on('#fstep', () => formDialog('Record a step', [{ name: 'kind', label: 'What was done', type: 'select', options: STEPS }, { name: 'on', label: 'When', type: 'date', value: today(), required: true },
      { name: 'note', label: 'What happened, or for a plan what was agreed', type: 'textarea', full: true, required: true, help: 'Encrypted. Write only what the school needs.' }, { name: 'next', label: 'What is next' }, { name: 'nexton', label: 'By', type: 'date', min: today() }], 'Record',
      f => send('record_attendance_step', { p_student: id, p_kind: f.kind, p_on: f.on, p_note: f.note, p_next_step: f.next || null, p_next_on: f.nexton || null }, 'Recorded', back)));
    on('#fletter', () => !list(s.templates).length ? toast('The district has no letter yet. Student Services writes the wording.', 'bad') : formDialog('Write a letter', [
      { name: 'g', label: 'To', type: 'select', options: s.adults.map(a => ({ value: a.id, label: `${a.name}, ${a.relationship}${a.confidential ? ' (address confidential)' : ''}` })) },
      { name: 't', label: 'Letter', type: 'select', options: s.templates.map(t => ({ value: t.id, label: `${t.name}, ${t.language}` })) }], 'Draft it',
      f => send('draft_attendance_letter', { p_student: id, p_guardian: f.g, p_template: f.t }, 'Drafted', x => { again(); letterDialog(x.id, again); }), 'Only adults who may receive this student\'s information are listed. Court orders are followed.'));
    on('#ffile', () => send('prepare_attendance_packet', { p_student: id }, 'Put together', x => { again(); packetDialog(x.id, again); }));
    on('#fclose', () => formDialog('Close the follow-up', [{ name: 'o', label: 'How it ended', type: 'select', options: ['Attendance improved', 'Absences were excused', 'Left the district', 'Referred by the district', 'Other'] }], 'Close it',
      f => send('close_attendance_follow_up', { p_student: id, p_outcome: f.o }, 'Closed', again)));
  });
}

function print(title, html) {
  const w = window.open('', '_blank'); if (!w) return toast('Allow pop-ups to print.', 'bad');
  w.document.write(`<title>${esc(title)}</title><style>body{font:13pt Georgia,serif;margin:1in;line-height:1.45}.w{white-space:pre-wrap}table{border-collapse:collapse;width:100%}td,th{border:1px solid gray;padding:4px 8px;text-align:left}</style>${html}`);
  w.document.close(); w.print();
}
async function letterDialog(id, again) {
  const l = await read('attendance_letter', { p_id: id }); if (!l) return;
  const back = () => { again(); letterDialog(id, again); }, live = ['Approved', 'Delivered'].includes(l.status) && l.may_receive;
  openDialog(l.title, `<p>${pill(l.sent_back ? 'Sent back' : l.status, TONE[l.status])} <span class="small muted">Written by ${esc(l.drafted_by || '')}, ${esc(when(l.drafted_at))}${l.approved_by ? `. Approved by ${esc(l.approved_by)}, ${esc(when(l.approved_at))}` : ''}${l.delivered_on ? `. ${esc(l.delivered_how)}, ${esc(day(l.delivered_on))}` : ''}. This opening was logged.</span></p>
    ${l.unverified ? `<p class="notice">This wording: ${UNVERIFIED}.</p>` : ''}${l.sent_back ? `<p class="notice">Sent back: ${esc(l.sent_back)}</p>` : ''}${l.address_note ? `<p class="notice">${esc(l.address_note)}</p>` : ''}
    <p class="small">To <b>${esc(l.parent)}</b>${l.address ? `, ${esc(l.address)}` : ''}</p><p style="white-space:pre-wrap">${esc(l.body)}</p>
    <p class="formactions">${l.can_approve ? '<button class="primary" id="lok">Approve</button><button class="ghost" id="lback">Send back</button>' : ''}${l.can_edit ? '<button class="ghost" id="ledit">Change the words</button>' : ''}
      ${live ? '<button class="ghost" id="lprint">Print</button>' : ''}${live && l.status === 'Approved' ? '<button class="primary" id="lsent">Record delivery</button>' : ''}${live && l.email_on && !l.emailed_at ? '<button class="ghost" id="lmail">Email that it is waiting</button>' : ''}
      ${['Draft', 'Approved'].includes(l.status) ? '<button class="ghost" id="lkill">Withdraw</button>' : ''}</p>
    ${l.status === 'Draft' && l.mine ? '<p class="small muted">You wrote it, so someone else approves it.</p>' : ''}`, dlg => {
    const on = (q, f) => dlg.querySelector(q)?.addEventListener('click', f), decide = (d, n) => send('decide_attendance_letter', { p_id: id, p_decision: d, p_note: n || null }, d, d === 'Withdrawn' ? again : back);
    on('#lok', () => decide('Approved')); on('#lkill', () => decide('Withdrawn'));
    on('#lback', () => formDialog('Send it back', [{ name: 'n', label: 'What to change', type: 'textarea', full: true, required: true }], 'Send back', f => decide('Sent back', f.n)));
    on('#ledit', () => formDialog('Change the words', [{ name: 't', label: 'Title', required: true, full: true, value: l.title }, { name: 'b', label: 'Letter', type: 'textarea', rows: 12, full: true, required: true, value: l.body }], 'Save',
      f => send('save_attendance_letter', { p_id: id, p_title: f.t, p_body: f.b }, 'Saved', back), 'Whoever changes the words last can\'t be the one who approves them.'));
    on('#lprint', () => print(l.title, `<p>${esc(l.district || '')}<br>${esc(l.campus || '')}</p><p>${esc(l.parent)}${l.address ? `<br>${esc(l.address)}` : ''}</p><h1 style="font-size:15pt">${esc(l.title)}</h1><div class="w">${esc(l.body)}</div>`));
    on('#lsent', () => formDialog('Record delivery', [{ name: 'h', label: 'How it went', type: 'select', options: HOW }, { name: 'o', label: 'When', type: 'date', value: today(), required: true }], 'Record',
      f => send('record_letter_delivery', { p_id: id, p_how: f.h, p_on: f.o }, 'Recorded', back)));
    on('#lmail', () => formDialog('Email the parent', [], 'Send the email', () => send('email_attendance_letter', { p_id: id }, 'Sent', back), `${esc(l.parent)} gets an email that a letter is waiting. It names no student. They sign in to read it.`));
  });
}

const packetHtml = c => `<p><b>${esc(c.student)}</b>, ${esc(c.student_number || '')} · grade ${esc(c.grade || '?')} · ${esc(c.campus || '')} · as of ${esc(day(c.as_of))}</p>
  <h3>Unexcused absences this school year: ${list(c.absences).length}</h3><p>${list(c.absences).map(d => esc(day(d))).join('; ')}</p>
  <h3>Counts reached</h3><ul>${list(c.counts).map(r => `<li>${esc(r.words)}. Reached ${esc(day(r.reached_on))}${r.answered_on ? `, done ${esc(day(r.answered_on))}` : ''}. <small>${esc(r.basis || '')}</small></li>`).join('') || '<li>None</li>'}</ul>
  <h3>What was tried</h3><table class="worktable"><thead><tr><th scope="col">When</th><th scope="col">Step</th><th scope="col">What happened</th><th scope="col">By</th></tr></thead><tbody>${list(c.steps).map(s => `<tr><td>${esc(day(s.on))}</td><td>${esc(s.kind)}</td><td>${esc(s.note || '')}</td><td>${esc(s.by || '')}</td></tr>`).join('')}</tbody></table>
  <h3>Letters delivered</h3><ul>${list(c.letters).map(l => `<li>${esc(l.title)}, to ${esc(l.to)}: ${esc(l.how)}, ${esc(day(l.delivered_on))}</li>`).join('') || '<li>None</li>'}</ul>
  <h3>Papers</h3><ul>${list(c.papers).map(p => `<li>${esc(p.label)}: ${p.kept_at ? `${esc(day(p.dated))}, ${esc(p.kept_at)}` : '<b>missing</b>'}</li>`).join('') || '<li>The district lists none.</li>'}</ul>`;
async function packetDialog(id, again) {
  const p = await read('attendance_packet', { p_id: id }); if (!p) return;
  const back = () => { again(); packetDialog(id, again); }, c = p.content || {}, missing = list(c.papers).filter(x => !x.kept_at);
  openDialog('Referral file', `<p>${pill(p.status, TONE[p.status])} <span class="small muted">Put together by ${esc(p.prepared_by || '')}${p.reviewed_by ? `. Reviewed by ${esc(p.reviewed_by)}, ${esc(when(p.reviewed_at))}` : ''}${p.result_on ? `. ${esc(day(p.result_on))}: ${esc(p.result_note || '')}` : ''}. This opening was logged.</span></p>
    <p class="notice">${esc(p.warning)}</p>${packetHtml(c)}
    <p class="formactions"><button class="ghost" id="pprint">Print</button>${p.status === 'Draft' && missing.length ? '<button class="ghost" id="ppaper">Add a paper</button>' : ''}${p.can_review ? '<button class="primary" id="pok">Mark reviewed</button>' : ''}
      ${p.status === 'Reviewed' ? '<button class="primary" id="pres">Record what happened</button>' : ''}</p>${p.status === 'Draft' && p.mine ? '<p class="small muted">You put it together, so someone else reviews it.</p>' : ''}`, dlg => {
    const on = (q, f) => dlg.querySelector(q)?.addEventListener('click', f);
    on('#pprint', () => print('Referral file', `<h1 style="font-size:15pt">Attendance referral file: ${esc(p.status)}</h1>${packetHtml(c)}<p><small>${esc(p.warning)}</small></p>`));
    on('#ppaper', () => formDialog('Add a paper', [{ name: 'l', label: 'Paper', type: 'select', options: missing.map(x => ({ value: x.limit, label: x.label })) }, { name: 'd', label: 'Dated', type: 'date', value: today(), required: true }, { name: 'k', label: 'Where it is kept', required: true, full: true }], 'Add',
      f => send('add_packet_paper', { p_packet: id, p_limit: f.l, p_dated: f.d, p_kept_at: f.k }, 'Added', back)));
    on('#pok', () => send('review_attendance_packet', { p_id: id }, 'Reviewed', back));
    on('#pres', () => formDialog('Record what happened', [{ name: 'f', label: 'What the district decided', type: 'select', options: [{ value: 'no', label: 'Not filed' }, { value: 'yes', label: 'A person filed it' }] }, { name: 'o', label: 'When', type: 'date', value: today(), required: true },
      { name: 'n', label: 'Who filed it and where, or why not', type: 'textarea', full: true, required: true }], 'Record', f => send('record_packet_result', { p_id: id, p_filed: f.f === 'yes', p_on: f.o, p_note: f.n }, 'Recorded', back), 'K12 Stack never files anything. This records what a person did.'));
  });
}
