// A teacher's first draft with AI (0687): quiz questions, a rubric's rows, or feedback from the rubric's marks. The server says whether
// the help is there and why it isn't, and decides what the model may see (supabase/functions/teacher-draft). What comes back opens in
// the ordinary editor, marked as a draft by AI. Nothing is saved until the teacher reads it and saves it. No student ever sees a button.
import { esc, rpc, openDialog, closeDialog, toast, loadWords, plainError } from './ui.js';
import { callFunction } from './cloud.js';

const list = v => Array.isArray(v) ? v : [];
export const AI_NOTE = 'Draft by AI. Read every word before you use it. It can be wrong.';
export const aiPill = () => '<span class="pill warn">Draft by AI</span>';

/** True when the help is on. When it isn't, says why in the server's own plain words, on the page when there is a place for it. */
export async function draftReady(say) {
  let r; try { r = await rpc('teacher_draft_ready'); } catch (e) { r = { on: false, why: loadWords(e) }; }
  if (r?.on) return true;
  if (say) { say.textContent = r?.why || 'This help is not here right now.'; return false; }
  openDialog('Draft with AI', `<p>${esc(r?.why || 'This help is not here right now.')}</p><p class="small muted">Everything else on this page works without it.</p>`);
  return false;
}
/** One draft, or null after saying what went wrong. */
export async function askDraft(kind, ask) {
  try { const r = await callFunction('teacher-draft', '', { kind, ask }); if (r?.allowed && r.draft) return r.draft; toast(r?.reason || r?.error || 'There is no draft. Nothing was saved.', 'bad'); }
  catch (e) { toast(`There is no draft. Nothing was saved. ${plainError(e)}`, 'bad'); }
  return null;
}

/** Asks what the quiz is about, then hands the questions to the editor. */
export async function draftQuestions(cls, std, add) {
  if (!await draftReady()) return;
  const page = await rpc('class_page', { p_class: cls }).catch(() => ({})), pages = [...list(page.top), ...list(page.units).flatMap(u => list(u.items))].filter(i => i.kind === 'page');
  openDialog('Draft questions with AI', `<form id="aiq" class="grid2"><p class="full small muted">The model gets what you choose here and nothing about a student. The questions open in the editor for you to read and change.</p>
    <label class="full">What it is about<input name="topic" maxlength="300" placeholder="Comparing fractions with the same top number"></label>
    <label class="full">TEKS<select name="teks"><option value="">None</option>${std.map(s => `<option value="${esc(s.id)}">${esc(s.code)} · ${esc(s.statement.slice(0, 80))}</option>`).join('')}</select></label>
    ${pages.length ? `<label class="full">Ask only about a page of yours<select name="item"><option value="">No page</option>${pages.map(p => `<option value="${esc(p.id)}">${esc(p.title)}</option>`).join('')}</select></label>` : ''}
    <label class="full">Or paste your own words to ask about<textarea name="text" rows="4" maxlength="12000"></textarea></label>
    <label>How many questions<input type="number" name="count" min="1" max="15" value="5"></label>
    <fieldset><legend>Kinds</legend>${[['choice', 'One right choice'], ['multi', 'More than one right choice'], ['true_false', 'True or false'], ['number', 'A number'], ['essay', 'Written answer']].map(([v, t], i) => `<label class="check"><input type="checkbox" name="kinds" value="${v}" ${i ? '' : 'checked'}> ${t}</label>`).join('')}</fieldset>
    <p class="full small" role="status" id="aisay"></p><div class="full formactions"><button type="button" class="ghost" data-cancel>Cancel</button><button class="primary">Write a draft</button></div></form>`, d => {
    const f = d.querySelector('#aiq'); f.querySelector('[data-cancel]').addEventListener('click', closeDialog);
    f.addEventListener('submit', async e => { e.preventDefault(); const go = f.querySelector('.primary'), say = f.querySelector('#aisay'), kinds = [...f.querySelectorAll('[name=kinds]:checked')].map(x => x.value);
      if (!f.topic.value.trim() && !f.teks.value && !f.item?.value && !f.text.value.trim()) return toast('Write a topic, choose a TEKS, or give the words of your page.', 'bad');
      go.disabled = true; say.textContent = 'Writing. This can take a minute.';
      const got = await askDraft('quiz', { class: cls, topic: f.topic.value, teks: f.teks.value ? [f.teks.value] : [], item: f.item?.value || null, text: f.text.value, count: +f.count.value || 5, kinds: kinds.length ? kinds : ['choice'] });
      if (!f.isConnected) return; go.disabled = false; say.textContent = ''; if (!got) return; closeDialog(); add(list(got.questions)); });
  });
}
/** A rubric for one assignment, from its directions. Opens in the rubric editor. */
export async function draftRubric(assignment, open, button, say) {
  if (!await draftReady(say)) return;
  button.disabled = true; say.textContent = 'Writing. This can take a minute.';
  const got = await askDraft('rubric', { assignment, rows: 4 }); if (!button.isConnected) return; button.disabled = false; say.textContent = '';
  if (got) open({ id: null, title: got.title, criteria: got.criteria, shared: false, ai: true });
}
/** Feedback from the marks on the screen and what the teacher typed. What they typed can be put back. */
export async function draftFeedback(assignment, student, marks, box, note, button) {
  if (!await draftReady(note)) return;
  const typed = box.value; button.disabled = true; note.textContent = 'Writing. This can take a minute.';
  const got = await askDraft('feedback', { assignment, student, marks, words: typed }); if (!box.isConnected) return; button.disabled = false; note.textContent = ''; if (!got) return;
  box.value = got.feedback; box.focus();
  note.innerHTML = `${aiPill()} ${esc(AI_NOTE)}${typed.trim() ? ' <button type="button" class="linkbtn small" data-undo>Put my words back</button>' : ''}`;
  note.querySelector('[data-undo]')?.addEventListener('click', () => { box.value = typed; note.textContent = ''; box.focus(); });
}
