// A class's grading categories and what percent of the average each is (0831). The iPhone app has the same form
// (LearningScreens.categoriesForm). The server checks that the percents add up to 100 and works out every average.
import { esc, rpc, act, toast, opts, table, openDialog, closeDialog } from './ui.js';

const list = v => Array.isArray(v) ? v : [];
/** What the percents typed so far add up to, to two places. */
export const totalOf = ws => Math.round(ws.reduce((n, w) => n + (+w || 0), 0) * 100) / 100;
const asText = ks => ks.map(k => `${k.name} ${+k.weight}%`).join(', ');
const saved = r => +r.changed ? `Saved. ${+r.changed} average${+r.changed === 1 ? '' : 's'} changed.` : 'Saved. No average changed.';

export async function categoriesDialog(cls) {
  let k; try { k = await rpc('class_categories', { p_class: cls }); } catch (e) { return toast(e.message, 'bad'); }
  const mine = list(k.categories), theirs = list(k.district), names = new Set(theirs.map(d => d.name.toLowerCase())), leaving = mine.filter(c => !names.has(c.name.toLowerCase()) && +c.work);
  const district = `<p class="small muted">The district's categories: ${esc(asText(theirs))}.</p>${k.same ? '' : `<form id="useds">${leaving.length ? `<label>Work in ${esc(leaving.map(c => c.name).join(', '))} goes to<select name="to">${opts(theirs, '', d => d.name, d => d.name)}</select></label>` : ''}
    <p class="formactions"><button class="${k.locked ? 'primary' : 'ghost'}">Use the district's categories</button></p></form>`}`;
  const none = +k.no_category ? `<p class="small muted">Work with no category: ${+k.no_category}. It counts in no average until you choose one for it.</p>` : '';
  const useDistrict = d => d.querySelector('#useds')?.addEventListener('submit', e => { e.preventDefault(); act('save_categories', { p_class: cls, p_categories: null, p_move_to: e.target.to?.value || null }, saved); });
  if (k.locked) return openDialog('Categories and weights', `<p>Your district sets these for every class.</p>${table(mine, [{ h: 'Category', v: c => c.name }, { h: 'Percent', num: true, v: c => +c.weight }, { h: 'Assignments', num: true, v: c => +c.work }], { search: false, download: false })}${none}${district}`, useDistrict);
  let rows = mine.map(c => ({ ...c })), n = 0;
  openDialog('Categories and weights', `<p>Each student's average is made of these. Work you haven't graded never counts, and a category with no grades yet is left out until it has some.</p>
    <form id="cats"><div id="catrows"></div><p><button type="button" class="ghost sm" id="catadd">Add a category</button></p><p id="catsum" role="status"></p><div id="catmove"></div>
    <p class="small muted">Averages change as soon as you save. Grades already posted to a report card stay until you post them again.</p>
    <div class="formactions"><button type="button" class="ghost" data-cancel>Cancel</button><button class="primary">Save</button></div></form>${none}${district}`, d => {
    useDistrict(d); const f = d.querySelector('#cats'), box = d.querySelector('#catrows'), sum = d.querySelector('#catsum'), move = d.querySelector('#catmove');
    const keep = () => box.querySelectorAll('[data-r]').forEach((el, i) => { rows[i].name = el.querySelector('[data-n]').value; rows[i].weight = el.querySelector('[data-w]').value; });
    const gone = () => mine.filter(c => +c.work && !rows.some(r => r.id === c.id));
    const add = () => { const t = totalOf([...box.querySelectorAll('[data-w]')].map(x => x.value)); sum.innerHTML = t === 100 ? 'The percents add up to 100.' : `<span class="bad">The percents add up to ${t}. Make them add up to 100.</span>`; };
    const draw = () => {
      box.innerHTML = rows.map((r, i) => `<div class="grid2" data-r><label>Category<input data-n required maxlength="60" value="${esc(r.name)}"></label><label>Percent<input data-w type="number" min="0" max="100" step="0.01" required value="${esc(r.weight === '' ? '' : +r.weight)}">
        <small>${r.id ? `Assignments: ${+r.work}` : 'New'}${rows.length > 1 ? ` · <button type="button" class="linkbtn small" data-out="${i}">Take it out</button>` : ''}</small></label></div>`).join('');
      const g = gone(); move.innerHTML = g.length ? `<label>Work in ${esc(g.map(c => c.name).join(', '))} goes to<select id="catto">${opts(rows.filter(r => r.name), '', r => r.name, r => r.name)}</select></label>` : '';
      box.querySelectorAll('[data-out]').forEach(b => b.addEventListener('click', () => { keep(); rows.splice(+b.dataset.out, 1); draw(); })); add();
    };
    box.addEventListener('input', () => { add(); if (gone().length) { keep(); const to = d.querySelector('#catto'), at = to?.selectedIndex ?? 0; if (to) { to.innerHTML = opts(rows.filter(r => r.name), '', r => r.name, r => r.name); to.selectedIndex = Math.min(at, to.options.length - 1); } } });
    d.querySelector('#catadd').addEventListener('click', () => { keep(); if (rows.length >= 12) return toast('A class has 1 to 12 categories.', 'bad'); rows.push({ name: '', weight: '', work: 0, key: ++n }); draw(); box.querySelector('[data-r]:last-child [data-n]').focus(); });
    d.querySelector('[data-cancel]').addEventListener('click', closeDialog);
    f.addEventListener('submit', async e => { e.preventDefault(); keep(); const b = f.querySelector('.primary'); b.disabled = true;
      await act('save_categories', { p_class: cls, p_categories: rows.map(r => ({ ...(r.id ? { id: r.id, drop: +r.drop || 0 } : {}), name: r.name.trim(), weight: +r.weight })), p_move_to: d.querySelector('#catto')?.value || null }, saved); b.disabled = false; });
    draw();
  });
}
