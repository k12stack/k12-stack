// Changing work after it was saved (0830): the form, deleting or stopping it, a copy with a moved date, and another due date for one
// student. Shared by the gradebook, Course pages and Who gets it. The iPhone app has the same forms (LearningScreens.changeForm and the
// rest of ClassChange.swift). The server checks every step again and works out lateness and scores.
import { esc, rpc, sel, act, toast, day, opts, table, openDialog, closeDialog } from './ui.js';

const list = v => Array.isArray(v) ? v : [];
const HOW = { online: 'Online', in_class: 'In class (paper)', none: 'Nothing to turn in' };
const n1 = (n, one, many = one + 's') => `${n} ${n === 1 ? one : many}`;
const get = async id => { try { return await rpc('assignment_editor', { p_id: id }); } catch (e) { toast(e.message, 'bad'); return null; } };
const cancel = d => d.querySelectorAll('[data-cancel]').forEach(b => b.addEventListener('click', closeDialog));

/** What happens to what students already did, before the form: "Turned in: 3 · Graded: 2". Empty when nobody has started. */
export function soFar(e) {
  const s = e.so_far || {}; if (!+s.started) return '';
  return `<div class="notice"><p><b>Students have started this.</b> Turned in: ${+s.turned_in} · Graded: ${+s.graded}</p>
    <p>If you change the due date, lateness is worked out again for work already turned in. If you change the points, averages change right away. Grades already posted to a report card stay until you post them again.</p></div>`;
}

/** Change a piece of work. A quiz is changed where its questions are. */
export async function changeWork(id, then) {
  const [e, teks] = await Promise.all([get(id), sel('standards', 'id,code,statement,staar_designation,active', q => q.order('code')).catch(() => [])]); if (!e) return;
  if (e.locked) return toast(e.locked, 'bad');
  if (e.work.kind === 'quiz') { closeDialog(); location.hash = `#/learning/quizzes/${id}`; return; }
  const w = e.work, on = new Set(list(w.standards)), scored = +e.so_far.scored > 0, turned = +e.so_far.turned_in > 0;
  openDialog(`Change ${w.title}`, `${soFar(e)}<form id="chg" class="grid2">
    <label class="full">Title<input name="t" required maxlength="300" value="${esc(w.title)}"></label>
    <label>Category<select name="c"><option value="">None</option>${opts(list(e.categories), w.category, c => `${c.name} (${Number(c.weight)}%)`, c => c.name)}</select></label>
    <label>Points<input name="p" type="number" min="0" step="any" value="${w.points == null ? '' : Number(w.points)}"><small>Leave empty to grade by TEKS mastery or feedback only.</small></label>
    ${scored ? `<label class="full" id="chgs" hidden>Scores already given<select name="s"><option value="keep">Keep the points: 17 stays 17</option><option value="percent">Keep the percent: 17 of 20 becomes 34 of 40</option></select></label>` : ''}
    <label>Due date<input name="d" type="date" value="${esc(w.due_on || '')}"><small>Leave empty for no due date.</small></label>
    <label>Turned in<select name="k" ${turned ? 'disabled' : ''}>${Object.entries(HOW).map(([v, t]) => `<option value="${v}" ${v === w.submission_type ? 'selected' : ''}>${esc(t)}</option>`).join('')}</select>${turned ? '<small>It stays as it is, because students have turned it in.</small>' : ''}</label>
    <label class="full">TEKS (hold Ctrl or ⌘ to pick several)<select name="k2" multiple size="6">${teks.filter(x => x.active || on.has(x.id)).sort((a, b) => on.has(b.id) - on.has(a.id)).map(x => `<option value="${esc(x.id)}" ${on.has(x.id) ? 'selected' : ''}>${esc(x.code)}${x.staar_designation ? ' · ' + esc(x.staar_designation) : ''} · ${esc(String(x.statement).slice(0, 80))}</option>`).join('')}</select></label>
    <label class="full">Instructions<textarea name="i" rows="5">${esc(w.instructions || '')}</textarea></label>
    <div class="full formactions"><button type="button" class="ghost" data-cancel>Cancel</button><button class="primary">Save the change</button></div></form>`, d => {
    cancel(d); const f = d.querySelector('#chg'), box = d.querySelector('#chgs');
    if (box) f.p.addEventListener('input', () => { box.hidden = !f.p.value || +f.p.value === Number(w.points); });
    f.addEventListener('submit', async ev => { ev.preventDefault(); const b = f.querySelector('.primary'); b.disabled = true;
      const r = await act('change_assignment', { p_id: id, p_title: f.t.value, p_instructions: f.i.value || null, p_category: f.c.value || null, p_points: f.p.value === '' ? null : +f.p.value, p_due_date: f.d.value || null,
        p_standards: [...f.k2.selectedOptions].map(o => o.value), p_submission_type: f.k.value, p_scores: box && !box.hidden ? f.s.value : 'keep' }, x => +x.regraded ? `Saved. Worked out again for ${n1(+x.regraded, 'student')}.` : 'Saved');
      b.disabled = false; if (r) then?.(r); });
  });
}

/** Delete work nobody has started, or stop giving work that somebody has. */
export async function takeBack(id) {
  const e = await get(id); if (!e) return;
  if (e.locked) return toast(e.locked, 'bad');
  const w = e.work, s = e.so_far;
  if (e.can_delete) return openDialog(`Delete ${w.title}?`, `<p>Nobody has started it. It leaves the gradebook and the class page, and it can't be brought back.</p>
    <div class="formactions"><button type="button" class="ghost" data-cancel>Cancel</button><button type="button" class="danger" id="gone">Delete it</button></div>`, d => {
    cancel(d); d.querySelector('#gone').addEventListener('click', () => act('delete_assignment', { p_id: id }, 'Deleted')); });
  openDialog(`Stop giving ${w.title}?`, `<p>Turned in: ${+s.turned_in} · Graded: ${+s.graded}. Work that students have started or that has a grade can't be deleted.</p>
    <p>If you stop giving it, those students keep their work and their grades, and the grades still count. Nobody else is asked for it any more, and it is no longer missing for them. You can give it again later.</p>
    <div class="formactions"><button type="button" class="ghost" data-cancel>Cancel</button>${w.status === 'published' ? '<button type="button" class="primary" id="stop">Stop giving it</button>' : ''}</div>`, d => {
    cancel(d); d.querySelector('#stop')?.addEventListener('click', () => act('stop_assignment', { p_id: id }, 'Stopped')); });
}
export const giveAgain = id => act('stop_assignment', { p_id: id, p_stop: false }, r => r.choose ? 'It is open again for the students who have it. Add others under Who gets it.' : 'Everyone has it again');

/** Another due date for one student, before the work is due or after. */
export async function studentDates(id) {
  const e = await get(id); if (!e) return;
  if (e.locked) return toast(e.locked, 'bad');
  const w = e.work, all = list(e.students).filter(s => s.for), own = all.filter(s => s.due_on);
  openDialog('Another due date for one student', `<p>${w.due_on ? `The class's due date is ${esc(day(w.due_on))}.` : 'The class has no due date.'} Only this student and their family see the other date.</p>
    <form id="sdate" class="grid2"><label>Student<select name="s" required><option value="">Choose</option>${opts(all, '', s => s.name, s => s.id)}</select></label>
      <label>Due date<input type="date" name="d" required></label>
      <div class="full formactions"><button type="button" class="ghost" data-cancel>Cancel</button><button class="primary">Give this date</button></div></form>
    ${own.length ? `<h3>Dates you have given</h3>${table(own, [{ h: 'Student', v: s => s.name }, { h: 'Due', v: s => day(s.due_on) }, { h: '', html: s => `<button type="button" class="ghost sm" data-back="${esc(s.id)}">Take it back</button>` }], { search: false, download: false })}` : ''}
    <p class="small muted">If the work already came in, whether it was late is worked out again.</p>`, d => {
    cancel(d); const f = d.querySelector('#sdate');
    f.addEventListener('submit', ev => { ev.preventDefault(); act('give_student_date', { p_assignment: id, p_student: f.s.value, p_due_date: f.d.value }, r => `Saved. Due ${day(r.due_at)}.`); });
    d.querySelectorAll('[data-back]').forEach(b => b.addEventListener('click', () => act('give_student_date', { p_assignment: id, p_student: b.dataset.back, p_due_date: null }, 'Back to the class\'s date')));
  });
}

/** "2 due dates fall on a day without school: Essay (Nov 27)." for the words after a copy, or "". */
export const offDays = r => { const o = list(r?.off_days); return o.length ? ` Check these dates, there is no school that day: ${o.slice(0, 5).map(x => `${x.title} (${day(x.due_on)})`).join(', ')}.` : ''; };

/** Copy one piece of work into one of the teacher's classes, its due date moved by the days they pick. */
export async function copyWork(id) {
  const e = await get(id); if (!e) return;
  if (e.locked) return toast(e.locked, 'bad');
  const w = e.work, strip = s => String(s || '').replace(/ \((demo|synthetic)\)/g, '');
  const moved = n => { const t = new Date(w.due_on + 'T12:00:00'); t.setDate(t.getDate() + n); return day(t); };
  openDialog(`Copy ${w.title}`, `<p>The copy is a draft. Students, work and grades are not copied.</p><form id="cpw" class="grid2">
    <label>To<select name="to">${opts(list(e.classes), w.class, c => strip(c.name), c => c.id)}</select></label>
    ${w.due_on ? `<label>Move the due date by this many days<input type="number" name="n" step="1" min="-1500" max="1500" value="7"><small id="cpsay">${esc(moved(7))}</small></label>` : '<p class="muted">It has no due date to move.</p>'}
    <div class="full formactions"><button type="button" class="ghost" data-cancel>Cancel</button><button class="primary">Copy it</button></div></form>`, d => {
    cancel(d); const f = d.querySelector('#cpw');
    f.n?.addEventListener('input', () => { d.querySelector('#cpsay').textContent = f.n.value === '' ? 'No due date' : Number.isInteger(+f.n.value) ? moved(+f.n.value) : ''; });
    f.addEventListener('submit', ev => { ev.preventDefault(); act('copy_assignment', { p_id: id, p_to: f.to.value, p_shift_days: f.n && f.n.value !== '' ? Math.round(+f.n.value) : null },
      r => `Copied as a draft.${r.no_category ? ' That class has no category by the same name, so choose one.' : ''}${offDays(r)}`); });
  });
}
