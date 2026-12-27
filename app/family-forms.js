// The family portal: forms a campus or department sent about one of your children (0376). A yes or no here is a record of your
// answer, not a signature. Each adult sees only what they sent themselves; changing your mind adds a new answer beside the old one.
import { partFailed } from './parts.js';
import { questions, answersIn, live, missing, hide } from './form-fill.js';

export async function formsCard(box, { rpc, esc, day, pill, toast }) {
  if (!box) return;
  let r; try { r = await rpc('my_family_forms'); } catch (e) { return partFailed(box, e, () => formsCard(box, { rpc, esc, day, pill, toast }), 'Forms to read and answer'); }
  const forms = Array.isArray(r?.forms) ? r.forms : [];
  if (!r?.allowed || !forms.length) { if (box.querySelector?.('[data-redo]')) box.innerHTML = ''; return; }
  const again = () => formsCard(box, { rpc, esc, day, pill, toast });
  const said = f => !f.last ? pill('Waiting for your answer', 'warn') : f.last.status === 'Sent back' ? pill('Sent back to you', 'bad')
    : pill(f.consent ? (f.last.says ? 'You said yes' : 'You said no') : 'Answered', f.consent && !f.last.says ? '' : 'ok');
  const word = f => !f.last ? 'Read and answer' : f.last.status === 'Sent back' ? 'Fix and send again' : f.many ? 'Send another' : 'Change your answer';
  const form = (f, i) => `<form class="grid2" data-form="${i}">${f.consent ? `<fieldset class="full"><legend>${esc(f.consent)}</legend>
        <label class="check"><input type="radio" name="says" value="yes" required> Yes</label><label class="check"><input type="radio" name="says" value="no"> No</label></fieldset>` : ''}
      <div class="full grid2" data-rest>${questions(f.sections, esc, `f${i}`)}</div>
      ${f.private ? '<p class="full small muted">Some of these questions are private. Your answers are stored locked, and each time someone opens them it is recorded.</p>' : ''}
      <div class="full formactions"><button class="primary">Send</button></div></form>`;
  box.innerHTML = `<section class="card famcard"><div class="cardhead"><h2>Forms to read and answer</h2></div>${forms.map((f, i) => `<div class="gradeclass"><h3><span data-own>${esc(f.title)}</span> <span class="small muted" data-line>for ${esc(f.student_name)}</span> ${said(f)}</h3>
      <p class="small muted">From <span data-own>${esc(f.unit)}</span>${f.closes_on ? `. Answer by ${esc(day(f.closes_on))}` : ''}${f.last ? `. You answered ${esc(day(f.last.at))}` : ''}</p>${f.last?.status === 'Sent back' && f.last.note ? `<p class="small" data-own>${esc(f.last.note)}</p>` : ''}
      ${f.open ? `<details><summary>${word(f)}<span class="tsr" data-own> ${esc(f.title)}, ${esc(f.student_name)}</span></summary>${f.intro ? `<p data-own>${esc(f.intro).replace(/\n/g, '<br>')}</p>` : ''}${form(f, i)}</details>`
        : f.consent && f.last?.says ? `<p><button class="ghost" data-back="${i}">Take back your yes</button></p>` : '<p class="small muted">This form is closed.</p>'}</div>`).join('')}
    <p class="small muted">Your answer is a record, not a signature. If you change your mind, answer again. The school keeps both, with the dates.</p></section>`;
  const send = async (f, answers, says, b) => {
    if (b) b.disabled = true;
    try { const x = await rpc('send_family_form', { p_form: f.form, p_student: f.student, p_answers: answers, p_says: says, p_replaces: f.many && f.last?.status === 'Sent back' ? f.last.id : null });
      if (x.allowed === false) toast(x.reason, 'bad'); else { toast(x.status === 'Waiting' ? 'Sent. The school looks at it next.' : 'Sent. The school has your answer.', 'ok'); return again(); } }
    catch (e) { toast(e.message, 'bad'); }
    if (b) b.disabled = false;
  };
  box.querySelectorAll('[data-form]').forEach(el => { const i = +el.dataset.form, f = forms[i], no = () => f.consent && el.elements.says?.value === 'no';
    live(el, f.sections, `f${i}`, () => { hide(el.querySelector('[data-rest]'), !!no()); });
    el.addEventListener('submit', e => { e.preventDefault(); const a = no() ? {} : answersIn(el, f.sections, `f${i}`), gap = no() ? null : missing(f.sections, a);
      if (gap) return toast(gap, 'bad'); send(f, a, f.consent ? !no() : null, el.querySelector('.primary')); }); });
  box.querySelectorAll('[data-back]').forEach(b => b.addEventListener('click', () => send(forms[+b.dataset.back], {}, false, b)));
}
