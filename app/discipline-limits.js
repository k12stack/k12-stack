// Discipline limits (0367): removals waiting for an answer, reminders, and the limits themselves. Shown on Student Records ›
// Discipline and loaded with it. The check itself is on the server, when an action is decided.
import { $, esc, day, when, rpc, bind, pill, table, card, formDialog } from './ui.js';
import { list, today, days, send, limitsCard, bindLimits, UNVERIFIED } from './student-limits.js';

export async function disciplineLimits(box, openIncident) {
  if (!box) return;
  let d; try { d = await rpc('discipline_limits'); } catch (e) { box.innerHTML = `<div class="notice">${esc(e.message)}</div>`; return; }
  if (!d?.allowed) { box.innerHTML = ''; return; }
  const again = () => disciplineLimits($('#dlimits') || box, openIncident), inc = x => `<button class="ghost sm" data-opn="${x.incident}" aria-label="Open the incident for ${esc(x.student)}">Open incident</button>`;
  box.innerHTML = (d.bounded ? '' : `<div class="notice">No longest removal is confirmed. The limits in Tex. Educ. Code ch. 37: ${UNVERIFIED}. ${d.long_check ? `Until one is, a removal of more than ${esc(d.watch_days)} days for one incident waits for Student Services. That is the district's choice, not the law.` : 'The district turned off the check on long removals, so nothing stops one.'}</div>`) +
    (list(d.waiting).length ? card('Removals waiting for an answer', table(d.waiting, [{ h: 'Student', html: w => `<b>${esc(w.student)}</b><div class="small muted">Grade ${esc(w.grade || '?')} · ${esc(w.campus || '')}</div>` },
        { h: 'Asked for', html: w => `${esc(w.action)}, ${esc(days(w.days))} from ${esc(day(w.starts_on))}<div class="small muted">${esc(w.behavior || '')}. ${esc(w.asked_by || '')}, ${esc(when(w.asked_at))}</div>` }, { h: 'Why it waits', html: w => `<span class="small">${esc(w.why)}</span>` },
        { h: '', html: w => w.can_decide ? `<button class="primary sm" data-ans="${w.id}" aria-label="Answer for ${esc(w.student)}">Answer</button> ${inc(w)}` : w.mine ? `<button class="ghost sm" data-wd="${w.id}" aria-label="Withdraw the request for ${esc(w.student)}">Withdraw</button>` : `<span class="small muted">${w.office === 'Principal' ? 'The principal' : 'Student Services'} answers</span>` }], { search: false }) +
      '<p class="small muted">The student stays in class until someone answers.</p>') : '') +
    card('Reminders', table(list(d.due), [{ h: 'Due', html: x => `${x.due_on ? esc(day(x.due_on)) : 'When the school calendar reaches it'} ${x.late ? pill('Past due', 'bad') : ''}` }, { h: 'What', html: x => `<b>${esc(x.label)}</b><div class="small muted">${esc(x.basis || '')}</div>` },
      { h: 'Student', html: x => `${esc(x.student)}<div class="small muted">${esc(x.action || '')}</div>` }, { h: '', html: x => `<button class="ghost sm" data-dn="${x.id}" aria-label="Mark done: ${esc(x.label)}, ${esc(x.student)}">Mark done</button> ${inc(x)}` }],
      { search: false, empty: 'Nothing is due. Reminders come only from the limits in force below.' })) +
    limitsCard('Limits on removing a student', d, 'Checked when an action is decided. Hearings, alternative placements, and the rules for a student with a disability are not built in.');
  bindLimits('discipline', d, again);
  bind('[data-opn]', 'click', (e, b) => openIncident(b.dataset.opn), box);
  bind('[data-ans]', 'click', (e, b) => { const w = d.waiting.find(x => x.id === b.dataset.ans);
    formDialog(`Answer: ${w.student}`, [{ name: 'a', label: 'Your answer', type: 'select', options: [{ value: 'Refused', label: 'No, it doesn\'t go ahead' }, { value: 'Approved', label: 'Yes, it goes ahead' }] }, { name: 'n', label: 'Why', type: 'textarea', full: true, required: true }], 'Answer',
      f => send('decide_discipline_request', { p_id: w.id, p_decision: f.a, p_note: f.n }, 'Answered', again), `${esc(w.action)}, ${esc(days(w.days))} from ${esc(day(w.starts_on))}. ${esc(w.why)}`); });
  bind('[data-wd]', 'click', (e, b) => send('decide_discipline_request', { p_id: b.dataset.wd, p_decision: 'Withdrawn' }, 'Withdrawn', again), box);
  bind('[data-dn]', 'click', (e, b) => formDialog('Mark it done', [{ name: 'o', label: 'When', type: 'date', value: today(), required: true }, { name: 'n', label: 'What came of it', type: 'textarea', full: true, help: 'Encrypted.' }], 'Done',
    f => send('complete_discipline_reminder', { p_id: b.dataset.dn, p_on: f.o, p_note: f.n || null }, 'Done', again)), box);
}

/** The papers the district's limits ask for, as fields on the form that decides an action. */
export const paperFields = papers => list(papers).flatMap((p, n) => [
  { name: `pd${n}`, label: `${p.label}: the day it happened`, type: 'date' }, { name: `pk${n}`, label: `${p.label}: where the paper is kept`, help: `Must exist first for: ${p.for}.` }]);
export const paperAnswers = (papers, f) => list(papers).map((p, n) => ({ limit: p.id, dated: f[`pd${n}`], kept_at: f[`pk${n}`] })).filter(p => p.dated && p.kept_at);
