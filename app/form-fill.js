// The questions of a department's form (0376), drawn the same way for staff (app/forms.js) and in the family portal
// (app/family-forms.js). A question that depends on an answer shows only when that answer is given; the server checks the same.
const TYPE = { date: 'date', number: 'number', file: 'file' };
export const allQuestions = sections => (sections || []).flatMap(s => s.questions || []);

/** Which questions show, given the answers so far. A question under a hidden one is hidden too. */
export function showing(sections, answers) {
  const on = new Set(), a = {};
  for (const q of allQuestions(sections)) {
    if (q.show_if?.q && a[q.show_if.q] !== q.show_if.is) continue;
    on.add(q.id); if (answers[q.id] != null && answers[q.id] !== '') a[q.id] = answers[q.id];
  }
  return on;
}

/** The questions as fields. pre keeps names apart when one page holds several forms. */
export function questions(sections, esc, pre = 'q') {
  const must = q => q.required ? ' <span class="muted small">(required)</span>' : '';
  const one = q => { const name = `${pre}-${q.id}`, help = q.help ? `<small>${esc(q.help)}</small>` : '';
    if (q.kind === 'yesno' || q.kind === 'choice' && q.choices.length <= 4) {
      return `<fieldset class="full" data-ask="${esc(q.id)}"><legend>${esc(q.label)}${must(q)}</legend>${help}${(q.kind === 'yesno' ? ['Yes', 'No'] : q.choices).map(c =>
        `<label class="check"><input type="radio" name="${esc(name)}" value="${esc(c)}"> ${esc(c)}</label>`).join('')}</fieldset>`; }
    const at = `class="full" data-ask="${esc(q.id)}"`, words = `<span>${esc(q.label)}${must(q)}</span>`;
    if (q.kind === 'choice') return `<label ${at}>${words}<select name="${esc(name)}"><option value="">Choose</option>${q.choices.map(c => `<option>${esc(c)}</option>`).join('')}</select>${help}</label>`;
    if (q.kind === 'long') return `<label ${at}>${words}<textarea name="${esc(name)}" rows="4" maxlength="4000"></textarea>${help}</label>`;
    return `<label ${at}>${words}<input name="${esc(name)}" type="${TYPE[q.kind] || 'text'}"${q.kind === 'number' ? ' step="any"' : q.kind === 'short' ? ' maxlength="300"' : ''}>${help}</label>`; };
  return (sections || []).map(s => `${s.title ? `<h3 class="full">${esc(s.title)}</h3>` : ''}${s.help ? `<p class="full small muted">${esc(s.help)}</p>` : ''}${(s.questions || []).map(one).join('')}`).join('');
}

/** What the form holds now, as { id: answer }. A chosen file is the File itself. */
export function answersIn(form, sections, pre = 'q') {
  const out = {};
  for (const q of allQuestions(sections)) {
    const at = form.elements[`${pre}-${q.id}`]; if (!at) continue;
    const v = q.kind === 'file' ? at.files?.[0] : typeof at.value === 'string' ? at.value.trim() : '';
    if (v) out[q.id] = v;
  }
  const on = showing(sections, out);
  return Object.fromEntries(Object.entries(out).filter(([k]) => on.has(k)));
}

// The attribute alone loses to a label's own display
export const hide = (el, off) => { el.hidden = off; el.style.display = off ? 'none' : ''; };
/** Show and hide questions as the answers change. */
export function live(form, sections, pre = 'q', also = () => {}) {
  const draw = () => { const on = showing(sections, answersIn(form, sections, pre)); form.querySelectorAll('[data-ask]').forEach(el => { hide(el, !on.has(el.dataset.ask)); }); also(); };
  form.addEventListener('input', draw); form.addEventListener('change', draw); draw();
}
/** The first required question with no answer, in words, or null. The server says the same. */
export function missing(sections, answers) {
  const on = showing(sections, answers), q = allQuestions(sections).find(x => x.required && on.has(x.id) && !answers[x.id]);
  return q ? `Answer "${q.label}".` : null;
}
