// Who gets a piece of work, and what has to come first on a class page (0590). Shared by the gradebook, Grade work, Quizzes and
// Course pages. The iPhone app has the same two forms (Classroom.whoForm and Classroom.stepForm).
import { esc, rpc, act, toast, opts, openDialog, closeDialog } from './ui.js';

const list = v => Array.isArray(v) ? v : [];
/** "Opens after "Check", with at least 70%" for a teacher. after: { title, percent } */
export const stepNote = a => a ? `<span class="small muted stepnote">Opens after ${esc(a.title)}${a.percent ? `, with at least ${+a.percent}%` : ''}</span>` : '';

/** Everyone, or the students ticked. work: { id, title, class } */
export async function whoGets(work, then) {
  let g; try { g = await rpc('class_gradebook', { p_class: work.class }); } catch (e) { return toast(e.message, 'bad'); }
  const a = list(g.assignments).find(x => x.id === work.id) || {}, on = new Set(a.only_some ? list(a.for) : []);
  openDialog(`Who gets ${work.title}`, `<form id="whof"><label class="check"><input type="radio" name="who" value="all" ${a.only_some ? '' : 'checked'}> Everyone in the class</label>
    <label class="check"><input type="radio" name="who" value="some" ${a.only_some ? 'checked' : ''}> Only the students I choose</label>
    <fieldset id="whol" ${a.only_some ? '' : 'hidden'}><legend>Students</legend>${list(g.students).map(s => `<label class="check"><input type="checkbox" name="s" value="${esc(s.id)}" ${on.has(s.id) ? 'checked' : ''}> ${esc(s.name)}</label>`).join('')}</fieldset>
    <p class="small muted">The others never see it. It is never missing for them and never counts in their average. Nobody is told who else has it.</p>
    <p><button type="button" class="linkbtn" data-dates>Another due date for one student</button></p>
    <div class="formactions"><button type="button" class="ghost" data-cancel>Cancel</button><button class="primary">Save</button></div></form>`, d => {
    const f = d.querySelector('#whof'), box = f.querySelector('#whol');
    f.addEventListener('change', () => { box.hidden = f.who.value !== 'some'; });
    f.querySelector('[data-dates]').addEventListener('click', async () => (await import('./class-change.js')).studentDates(work.id));
    f.querySelector('[data-cancel]').addEventListener('click', closeDialog);
    f.addEventListener('submit', async e => { e.preventDefault(); const some = f.who.value === 'some', ids = [...f.querySelectorAll('[name=s]:checked')].map(x => x.value);
      if (some && !ids.length) return toast('Choose at least one student, or give it to everyone.', 'bad');
      const r = await act('set_assignment_students', { p_assignment: work.id, p_students: some ? ids : null }, some ? `For ${ids.length} student${ids.length === 1 ? '' : 's'}` : 'For everyone'); if (r) then?.(r); });
  });
}

/** What one thing on the page, or a whole unit, waits for. of: { item } or { unit } from class_page */
export async function stepDialog(p, of) {
  const it = of.item || of.unit, who = of.item ? { p_item: it.id } : { p_unit: it.id }, unit = u => u ? list(p.units).find(x => x.id === u)?.title : null;
  const all = [...list(p.top), ...list(p.units).flatMap(u => list(u.items))].filter(i => i.kind !== 'heading' && i.id !== of.item?.id && !(of.unit && i.unit === of.unit.id)), now = it.after;
  const w = now ? await rpc('who_waits', { p_item: null, p_unit: null, ...who }).catch(() => null) : null;
  openDialog(`When ${it.title} opens`, `<form id="stepf" class="grid2"><label class="full">Opens<select name="a"><option value="">Right away</option>${opts(all, now?.item || '', i => `After ${i.title}${unit(i.unit) ? ` (${unit(i.unit)})` : ''}`, i => i.id)}</select></label>
      <label data-score>Score needed, in percent<input type="number" name="p" min="1" max="100" step="1" value="${now?.percent ? +now.percent : ''}" placeholder="Any"><small>Leave it empty to open it when the work is turned in.</small></label>
      <p class="full small muted">Students see its title and what opens it. A score counts once the student can see the grade. Work already started stays open.</p>
      <div class="full formactions"><button type="button" class="ghost" data-cancel>Cancel</button><button class="primary">Save</button></div></form>
    ${w ? `<h3>Still waiting</h3>${list(w.waiting).length ? `<ul class="uitems">${w.waiting.map(s => `<li><div class="what">${esc(s.name)}${s.score != null ? ` <span class="small muted">${+s.score}%</span>` : ''}</div><button type="button" class="ghost sm" data-let="${esc(s.id)}">Let them go on</button></li>`).join('')}</ul>` : '<p class="small muted">Nobody. It is open to the whole class.</p>'}
      ${list(w.let_on).length ? `<p class="small muted">You let these go on: ${w.let_on.map(s => `${esc(s.name)} <button type="button" class="linkbtn small" data-back="${esc(s.id)}">Take it back</button>`).join(' · ')}</p>` : ''}` : ''}`, d => {
    const f = d.querySelector('#stepf'), score = f.querySelector('[data-score]'), show = () => { const i = all.find(x => x.id === f.a.value); score.hidden = !(i?.kind === 'work' && +i.work?.points > 0); };
    f.a.addEventListener('change', show); show();
    f.querySelector('[data-cancel]').addEventListener('click', closeDialog);
    f.addEventListener('submit', e => { e.preventDefault(); act('set_next_step', { p_item: null, p_unit: null, ...who, p_after: f.a.value || null, p_percent: f.a.value && !score.hidden && f.p.value ? +f.p.value : null }, 'Saved'); });
    const on = (attr, yes) => d.querySelectorAll(`[data-${attr}]`).forEach(b => b.addEventListener('click', () => act('let_student_on', { p_item: now.item, p_student: b.dataset[attr], p_yes: yes }, yes ? 'They can go on' : 'They wait again')));
    on('let', true); on('back', false);
  });
}
