// One question on the screen: to answer, or marked with its key. Used by the teacher's preview and results and by the
// student's quiz (0402). A question never arrives here with its key unless the server decided this person may see it.
import './class-style.js';
import { esc } from './ui.js';
import { richText } from './rich-text.js';
import { fileList, bindFiles } from './class-files.js';

export const KINDS = { choice: 'One answer', multi: 'Several answers', true_false: 'True or false', blank: 'Fill in the blanks', number: 'A number', match: 'Match', order: 'Put in order', essay: 'Written answer', passage: 'Something to read first' };
/** Each question's number on the page. Something to read (0594) has none. */
export const numbers = qs => { let n = 0; return qs.map(q => q.kind === 'passage' ? null : ++n); };
const list = v => Array.isArray(v) ? v : [];
const blanks = q => Math.max(0, ...[...String(q.prompt || '').matchAll(/\[\[(\d{1,2})\]\]/g)].map(m => +m[1])) || 1;
export const shownPrompt = q => q.kind === 'blank' ? String(q.prompt).replace(/\[\[(\d{1,2})\]\]/g, '____ ($1)') : q.prompt;
const pts = n => `${+n} point${+n === 1 ? '' : 's'}`;
const text = v => richText(v).replace(/^<div class="rich"><p>([\s\S]*)<\/p><\/div>$/, '$1');

function inputs(q, a) {
  const n = esc(q.id);
  switch (q.kind) {
    case 'choice': return list(q.choices).map(c => `<label class="qopt"><input type="radio" name="${n}" value="${esc(c.id)}" ${a === c.id ? 'checked' : ''}><span data-own>${text(c.text)}</span></label>`).join('');
    case 'true_false': return [[true, 'True'], [false, 'False']].map(([v, t]) => `<label class="qopt"><input type="radio" name="${n}" value="${v}" ${a === v ? 'checked' : ''}><span>${t}</span></label>`).join('');
    case 'multi': return `<p class="small muted">Pick every one that is right.</p>` + list(q.choices).map(c => `<label class="qopt"><input type="checkbox" name="${n}" value="${esc(c.id)}" ${list(a).includes(c.id) ? 'checked' : ''}><span data-own>${text(c.text)}</span></label>`).join('');
    case 'number': return `<label class="qline">Your answer<input type="text" name="${n}" inputmode="text" autocomplete="off" value="${esc(a ?? '')}"></label>`;
    case 'blank': return Array.from({ length: blanks(q) }, (_, i) => `<label class="qline">Blank ${i + 1}<input type="text" name="${n}" autocomplete="off" value="${esc(list(a)[i] ?? '')}"></label>`).join('');
    case 'match': return list(q.choices).map(c => `<label class="qline"><span data-own>${text(c.text)}</span><select name="${n}" data-left="${esc(c.id)}"><option value="">Choose</option>${list(q.options).map(o => `<option value="${esc(o.id)}" ${a?.[c.id] === o.id ? 'selected' : ''} data-own>${esc(o.text)}</option>`).join('')}</select></label>`).join('');
    case 'order': { const by = Object.fromEntries(list(q.choices).map(c => [c.id, c])), order = list(a).length === list(q.choices).length ? list(a) : list(q.choices).map(c => c.id);
      return `<p class="small muted">Move each one up or down until the order is right.</p><ol class="qorder" data-order="${n}" ${list(a).length ? 'data-touched="1"' : ''}>${order.map(id => by[id] ? `<li data-id="${esc(id)}"><span data-own>${text(by[id].text)}</span>
        <button type="button" class="ghost sm" data-up aria-label="Move ${esc(by[id].text)} up">Up</button><button type="button" class="ghost sm" data-down aria-label="Move ${esc(by[id].text)} down">Down</button></li>` : '').join('')}</ol>`; }
    default: return `<label class="qline full">Your answer<textarea name="${n}" rows="6">${esc(a ?? '')}</textarea></label>`;
  }
}
const passage = q => `<section class="qbox passage"><p class="small muted">Read this first. The questions after it are about it.</p><div class="qprompt">${richText(q.prompt)}</div>${fileList(q.files)}</section>`;
export const questionForm = (q, n, a) => q.kind === 'passage' ? passage(q) : `<fieldset class="qbox" data-q="${esc(q.id)}"><legend><b>${n}.</b> <span class="small muted">${pts(q.points)}</span></legend>
  <div class="qprompt">${richText(shownPrompt(q))}</div>${fileList(q.files)}${inputs(q, a)}</fieldset>`;

/** Wires the Up and Down buttons and the files, and calls changed(id) whenever an answer changes. */
export function wireQuestions(root, questions, changed = () => {}) {
  bindFiles(root, questions.flatMap(q => list(q.files)));
  root.querySelectorAll('.qbox[data-q]').forEach(box => { for (const ev of ['input', 'change']) box.addEventListener(ev, () => changed(box.dataset.q)); });
  root.querySelectorAll('[data-up],[data-down]').forEach(b => b.addEventListener('click', () => {
    const li = b.closest('li'), ol = li.parentElement, to = b.hasAttribute('data-up') ? li.previousElementSibling : li.nextElementSibling;
    if (to) { if (b.hasAttribute('data-up')) ol.insertBefore(li, to); else ol.insertBefore(to, li); }
    ol.dataset.touched = '1'; b.focus(); changed(ol.dataset.order);
  }));
}
/** The answers on the screen: { question id: answer }, leaving out what hasn't been answered. */
export function readAnswers(root, questions) {
  const out = {};
  for (const q of questions) {
    const box = root.querySelector(`.qbox[data-q="${CSS.escape(q.id)}"]`); if (!box) continue;
    if (q.kind === 'choice') { const v = box.querySelector('input:checked')?.value; if (v) out[q.id] = v; }
    else if (q.kind === 'true_false') { const v = box.querySelector('input:checked')?.value; if (v) out[q.id] = v === 'true'; }
    else if (q.kind === 'multi') { const v = [...box.querySelectorAll('input:checked')].map(i => i.value); if (v.length) out[q.id] = v; }
    else if (q.kind === 'blank') { const v = [...box.querySelectorAll('input')].map(i => i.value); if (v.some(x => x.trim())) out[q.id] = v; }
    else if (q.kind === 'match') { const v = Object.fromEntries([...box.querySelectorAll('select')].filter(s => s.value).map(s => [s.dataset.left, s.value])); if (Object.keys(v).length) out[q.id] = v; }
    else if (q.kind === 'order') { const ol = box.querySelector('ol'); if (ol.dataset.touched) out[q.id] = [...ol.children].map(li => li.dataset.id); }
    else { const v = box.querySelector('input,textarea').value; if (v.trim()) out[q.id] = v; }
  }
  return out;
}

/** An answer in words, for a line in a table or beside its key. */
export function answerWords(q, a) {
  const name = id => list(q.choices).find(c => c.id === id)?.text ?? '';
  if (a == null || a === '' || (Array.isArray(a) && !a.length)) return 'No answer';
  switch (q.kind) {
    case 'choice': return name(a);
    case 'multi': return list(a).map(name).join('; ');
    case 'true_false': return a === true ? 'True' : 'False';
    case 'blank': return list(a).map(x => Array.isArray(x) ? x.join(' or ') : x).join('; ');
    case 'number': return typeof a === 'object' ? `${a.value}${a.within && +a.within !== 0 ? ` (within ${a.within})` : ''}` : String(a);
    case 'match': return list(q.choices).map(c => `${c.text}: ${list(q.options).find(o => o.id === a[c.id])?.text ?? 'no answer'}`).join('; ');
    case 'order': return list(a).map(name).join(', then ');
    default: return String(a);
  }
}
// An answer is the student's or the teacher's own words, never put in Spanish, except the words this file writes itself
const theirs = (q, a) => a == null || a === '' || (Array.isArray(a) && !a.length) || ['true_false', 'number'].includes(q.kind) ? '' : 'data-own';
/** A marked question. The key shows when the server sent it. */
export function questionMarked(q, n, a, extra = '') {
  if (q.kind === 'passage') return passage(q);
  const m = q.mark, got = m?.points, key = q.answer, hasKey = q.kind !== 'essay' && q.answer != null;
  const right = got != null && +got >= +q.points;
  return `<section class="qbox marked ${got == null ? '' : right ? 'right' : +got > 0 ? 'part' : 'wrong'}"><p class="qtop"><b>${n}.</b> <span>${got == null ? 'Waiting for a mark' : `${right ? 'Right' : +got > 0 ? 'Partly right' : 'Not right'} · ${+got} of ${pts(q.points)}`}</span></p>
    <div class="qprompt">${richText(shownPrompt(q))}</div>${fileList(q.files)}
    <p><span class="small muted">Answer</span><br><span ${theirs(q, a)}>${esc(answerWords(q, a)).replace(/\n/g, '<br>')}</span></p>
    ${hasKey && !right ? `<p><span class="small muted">Right answer</span><br><span ${theirs(q, key)}>${esc(answerWords(q, key))}</span></p>` : ''}
    ${q.feedback && q.kind !== 'essay' ? `<p class="small" data-own>${esc(q.feedback)}</p>` : ''}${m?.note ? `<p class="small"><b>Note:</b> <span data-own>${esc(m.note)}</span></p>` : ''}${extra}</section>`;
}
