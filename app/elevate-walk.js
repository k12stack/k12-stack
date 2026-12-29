// The district's own walkthrough form on a visit (0833): choosing it, filling it in, and reading it once the visit is shared.
// An answer is kept beside the visit and is never a rating; the words written under a question are evidence of what was seen.
// The iPhone app has the same form (WalkthroughView). The forms themselves are written on Walkthrough forms.
import { esc, act, card, bind, pill } from './ui.js';

const list = v => Array.isArray(v) ? v : [];
const RULE = 'A look-for, not a rating. It never counts toward one, and nothing here is added up.';
const mark = () => crypto.randomUUID();
const codes = (q, dims) => list(q.codes).length ? `<small>Looks at ${esc(q.codes.map(c => [c, dims.find(d => d.code === c)?.name].filter(Boolean).join(' ')).join(', '))}</small>` : '';

/** The answers typed on the page, as elevate_walk_save takes them. */
export const answersOf = (questions, get) => list(questions).map(q => ({ question: q.id, answer: q.kind === 'words' ? null : get('a_' + q.id) || null, words: (get('w_' + q.id) || '').trim() || null }));

export function visitFormCard(o) {
  const f = o.form, dims = list(o.dimensions), mine = o.role === 'observer' && o.status === 'Draft';
  if (!mine) return f && list(f.questions).length ? card(f.name, list(f.questions).map(q => `<p><b>${esc(q.ask)}</b> ${q.answer ? pill(q.answer, '') : ''}${q.words ? `<br>${esc(q.words).replace(/\n/g, '<br>')}` : ''}</p>`).join('') + `<p class="small muted">${RULE}</p>`) : '';
  if (!f) return list(o.forms).length ? card('Walkthrough form', `<form id="wform" class="grid2"><label>Use a form<select name="f" required><option value="">Choose</option>${o.forms.map(x => `<option value="${esc(x.id)}">${esc(x.name)}</option>`).join('')}</select></label>
      <div class="formactions"><button class="ghost">Open the form</button></div></form><p class="small muted">Your district's own questions for a visit. ${RULE}</p>`) : '';
  return card(f.name, `${f.purpose ? `<p class="small muted">${esc(f.purpose)}</p>` : ''}<form id="wans" class="grid2">${list(f.questions).map(q => q.kind === 'words'
      ? `<label class="full">${esc(q.ask)}${q.required ? '' : ' (optional)'}<textarea name="w_${esc(q.id)}" rows="2">${esc(q.words || '')}</textarea>${codes(q, dims)}</label>`
      : `<label>${esc(q.ask)}${q.required ? '' : ' (optional)'}<select name="a_${esc(q.id)}"><option value="">Not answered</option>${list(q.answers).map(a => `<option ${a === q.answer ? 'selected' : ''}>${esc(a)}</option>`).join('')}</select>${codes(q, dims)}</label>
        <label>What you saw (optional)<textarea name="w_${esc(q.id)}" rows="2">${esc(q.words || '')}</textarea></label>`).join('')}
      <div class="full formactions"><button class="primary">Save the form</button></div></form>
    <p class="small muted">${RULE} What you write is kept as evidence under the dimensions the question looks at. Never name a student: write "a student".</p>`);
}
const said = r => list(r.problems).length ? `Saved, except: ${r.problems.join(' ')}` : 'Saved.';
export function bindVisitForm(o) {
  bind('#wform', 'submit', e => { e.preventDefault(); act('elevate_walk_save', { p_client: mark(), p_fields: { observation: o.id, form: e.target.f.value } }, said); });
  bind('#wans', 'submit', e => { e.preventDefault(); const v = new FormData(e.target); act('elevate_walk_save', { p_client: mark(), p_fields: { observation: o.id, answers: answersOf(o.form.questions, k => v.get(k)) } }, said); });
}
