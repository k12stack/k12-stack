// Teaching and Learning: quizzes that the key marks, their results, and question banks (0402). The key stays on the
// server: a student's paper never has it. K12 Stack records no other activity on a student's computer during a quiz.
// The iPhone app has the same screens (QuizzesViews.swift).
import { zone } from '../today.js';
import '../class-style.js';
import { easyCheck } from '../easy-check.js';
import { main, esc, rpc, sel, act, pill, table, head, card, kpis, day, when, bind, openDialog, closeDialog, toast, opts, problem } from '../ui.js';
import { unlessRefused } from '../parts.js';
import { KINDS, questionForm, questionMarked, wireQuestions, readAnswers, answerWords, shownPrompt, numbers } from '../quiz-view.js';
import { gather } from '../class-files.js';
import { richText, plainWords } from '../rich-text.js';
import { dialogForm } from './classroom.js';
import { draftQuestions, aiPill, AI_NOTE } from '../ai-draft.js';

const list = v => Array.isArray(v) ? v : [];
const strip = s => String(s || '').replace(/ \((demo|synthetic)\)/g, '');
const at = n => location.hash.split('/')[2 + n] || '';
const n1 = (n, one, many = one + 's') => `${n} ${n === 1 ? one : many}`;
const go = h => { location.hash = `#/learning/quizzes${h ? '/' + h : ''}`; };
const guard = async (title, work) => { try { return await work(); } catch (e) { main().innerHTML = head(title) + problem(e); return null; } };
const SHOW = { score: 'Their score', answers: 'Their score, and the right answers when no tries are left', answers_after_due: 'Their score now, the right answers after the due date when no tries are left' };
let teksList = null;
const teks = async () => (teksList ||= (await unlessRefused(sel('standards', 'id,code,statement,active', q => q.order('code')), [])).filter(s => s.active));

async function quizzes() {
  // A described screen opens a quiz by its number: ?ref=<quiz>, or <quiz>|edit for its questions (0680)
  const ref = new URLSearchParams(location.hash.split('?')[1] || '').get('ref'); if (ref && /^[0-9a-f-]{36}(\|edit)?$/.test(ref)) return location.replace(`#/learning/quizzes/${ref.replace('|', '/')}`);
  if (at(1) === 'banks') return at(2) ? bank(at(2)) : banks();
  if (at(1) === 'new') return editor(null, at(2));
  if (at(1)) return at(2) === 'edit' ? editor(at(1)) : results(at(1));
  const r = await guard('Quizzes', () => rpc('my_quizzes')); if (!r) return;
  const mine = await guard('Quizzes', () => unlessRefused(rpc('my_classes'), {})); if (!mine) return; const all = list(r.quizzes), teaching = list(mine.teaching);
  main().innerHTML = head('Quizzes', 'The answer key does the marking. Written answers wait for you, and nothing counts until every answer is marked.', `<a class="btn ghost" href="#/learning/quizzes/banks">Question banks</a>${teaching.length ? '<button class="primary" id="new">New quiz</button>' : ''}`) +
    (all.length ? table(all, [{ h: 'Quiz', html: q => `<a href="#/learning/quizzes/${esc(q.id)}${q.status === 'draft' && !q.district ? '/edit' : ''}"><b>${esc(q.title)}</b></a>${q.district ? ' ' + pill('District test') : ''}<div class="small muted">${n1(+q.questions, 'question')} · ${+q.points} points${q.minutes ? ` · ${q.minutes} minutes` : ''}</div>` }, { h: 'Class', v: q => strip(q.class_name) },
      { h: 'Due', v: q => day(q.due_at) }, { h: 'Turned in', html: q => q.status === 'draft' ? pill('Draft') : `${q.done} of ${q.students}` }, { h: 'To mark', num: true, html: q => +q.to_mark ? `<a href="#/learning/quizzes/${esc(q.id)}"><b>${q.to_mark}</b></a>` : '0' }, { h: 'Average', num: true, v: q => q.average != null ? `${+q.average}%` : '' }])
      : card('', '<p>No quizzes yet. Make one, or bring one in with a course on Course pages.</p>')) +
    '<p class="small muted">K12 Stack doesn\'t watch or record what else a student does on their computer during a quiz.</p>';
  bind('#new', 'click', () => teaching.length === 1 ? go(`new/${teaching[0].id}`) : dialogForm('New quiz', `<label class="full">Class<select name="c">${opts(teaching, '', c => strip(c.name), c => c.id)}</select></label>`, 'Next', f => { closeDialog(); go(`new/${f.c.value}`); }));
}

// ---------------------------------------------------------------- results and marking
async function results(id) {
  const r = await guard('Quiz', () => rpc('quiz_results', { p_assignment: id })); if (!r) return;
  const st = list(r.students), teacher = r.viewer === 'teacher', done = st.filter(s => list(s.attempts).some(a => a.submitted_at)), scored = done.filter(s => s.score != null);
  const avg = scored.length ? Math.round(scored.reduce((n, s) => n + s.score / r.points, 0) / scored.length * 100) : null;
  const best = s => list(s.attempts).filter(a => a.submitted_at).at(-1);
  main().innerHTML = head(r.title, `<a href="#/learning/quizzes">Quizzes</a> · ${esc(strip(r.class_name))} · ${r.due_at ? `Due ${esc(when(r.due_at))}` : 'No due date'}${teacher ? '' : ' · <b>read-only, logged</b>'}`, `<button class="ghost" id="try">Try it yourself</button>${teacher ? '<button class="ghost" id="more">Extra time or tries</button>' : ''}${teacher && !r.district ? '<button class="ghost" id="who4">Who gets it</button><button class="ghost" id="edit">Edit</button>' : ''}`) +
    (r.district ? `<div class="notice ok">${esc(r.district.reason)} ${r.district.released ? 'Results are released.' : 'You see results now. Students see them when Curriculum and Instruction releases them.'}</div>` : '') +
    (r.status === 'draft' ? '<div class="notice">This quiz is a draft. Students can\'t see it yet.</div>' : '') +
    kpis([{ label: 'Turned in', value: `${done.length} of ${st.length}` }, { label: 'Average', value: avg == null ? 'None yet' : `${avg}%` }, { label: 'Answers to mark', value: list(r.to_mark).length, tone: list(r.to_mark).length ? 'warn' : '' }]) +
    (list(r.to_mark).length && teacher ? card('Written answers to mark', r.to_mark.map((m, i) => `<form class="qbox" data-mark="${i}"><p class="small muted">${esc(m.name)}</p><div class="qprompt">${richText(m.prompt)}</div><p>${esc(m.answer || 'No answer').replace(/\n/g, '<br>')}</p>${m.guide ? `<p class="small muted">Look for: ${esc(m.guide)}</p>` : ''}
      <div class="gatherbar"><label>Points out of ${+m.points}<input class="scorecol" type="number" name="p" min="0" max="${+m.points}" step="0.5" required></label><label>Note, if you want<input name="n" maxlength="600"></label><button class="primary">Save</button></div></form>`).join('')) : '') +
    card('Students', table(st, [{ h: 'Student', html: s => `${esc(s.name)}${s.extra_time ? `<div class="small muted">${s.extra_time}% more time</div>` : ''}${s.read_aloud ? '<div class="small muted">Always read aloud</div>' : ''}` }, { h: 'Score', num: true, html: s => s.score != null ? `<b>${Math.round((s.counts ?? s.score) / r.points * 100)}%</b><div class="small muted">${+(s.counts ?? s.score)} of ${+r.points}${+s.late_percent ? ` · ${+s.late_percent}% off, late` : ''}${s.source === 'teacher' ? ' · your score' : ''}</div>` : '' },
      { h: 'Tries', html: s => list(s.attempts).map(a => a.submitted_at ? `<button class="linkbtn" data-try="${esc(a.id)}">Try ${a.number}${a.waiting ? ' (to mark)' : ''}</button>${a.ran_out ? ' <span class="small muted">time ran out</span>' : ''}` : `<span class="small muted">Try ${a.number}, working now</span>`).join('<br>') || '<span class="small muted">Not started</span>' },
      { h: 'Turned in', v: s => best(s) ? when(best(s).submitted_at) : '' }], { search: st.length > 12 })) +
    (list(r.teks).length ? card('By TEKS', table(r.teks, [{ h: 'TEKS', html: t => `<b>${esc(t.code)}</b><div class="small muted">${esc(t.statement)}</div>` }, { h: 'Questions', num: true, v: t => t.questions }, { h: 'Right', num: true, html: t => `<b class="${+t.percent < 70 ? 'bad' : ''}">${t.percent}%</b>` }], { search: false })) : '') +
    (list(r.questions).length ? card('By question', r.questions.map((q, i) => { const most = Math.max(1, ...list(q.choices).map(c => c.count));
      return `<section class="qbox"><p class="qtop"><b>${i + 1}.</b> ${q.percent != null ? `<span class="${+q.percent < 60 ? 'bad' : ''}">${q.percent}% of the points earned</span>` : 'Not marked yet'} · <span class="small muted">${n1(q.answered, 'student')}${list(q.teks).length ? ' · ' + q.teks.map(esc).join(', ') : ''}</span></p><p>${esc(plainWords(shownPrompt(q), 220))}</p>
      ${list(q.choices).length ? `<div class="dist">${q.choices.map(c => `<div class="${c.right ? 'right' : ''}"><span>${esc(c.text)}${c.right ? ' <b>(right)</b>' : ''}</span><i style="width:${Math.round(c.count / most * 100)}%"></i><span>${c.count}</span></div>`).join('')}</div>` : ''}
      ${list(q.common_wrong).length ? `<p class="small">Common wrong answers: ${q.common_wrong.map(w => { let t = w.text; try { const j = JSON.parse(t); if (Array.isArray(j)) t = j.join('; '); } catch { /* plain words */ } return `${esc(t)} (${w.count})`; }).join(', ')}</p>` : ''}</section>`; }).join('')) : '');
  bind('#who4', 'click', async () => (await import('../class-steps.js')).whoGets({ id, title: r.title, class: r.class }));
  bind('#try', 'click', () => preview(id)); bind('#edit', 'click', () => go(`${id}/edit`));
  bind('[data-try]', 'click', (e, b) => showTry(b.dataset.try, teacher));
  bind('[data-mark]', 'submit', (e, f) => { const m = r.to_mark[+f.dataset.mark]; act('score_quiz_answer', { p_attempt: m.attempt, p_question: m.question, p_points: +f.p.value, p_note: f.n.value || null }, x => x.waiting ? 'Saved' : 'Saved. That try is all marked, so its grade is in.'); });
  bind('#more', 'click', () => dialogForm('Extra time or another try', `<label class="full">Student<select name="s">${opts(st, '', s => s.name, s => s.id)}</select></label><label>What<select name="w"><option value="time">More time on every timed quiz in this class</option><option value="try">One more try on this quiz</option><option value="read">Questions read aloud, on every quiz in this class</option><option value="noread">Take reading aloud away again</option></select></label>
    <label data-time>How much more<select name="p"><option value="50">Half again (50%)</option><option value="100">Double (100%)</option><option value="25">A quarter (25%)</option><option value="0">None: take it away</option></select></label><p class="full small muted">The student sees their own time limit. Nobody else in the class sees it. Reading aloud works even on a quiz where you turned it off.</p>`, 'Save',
    f => f.w.value === 'time' ? act('set_extra_time', { p_class: r.class, p_student: f.s.value, p_percent: +f.p.value }, 'Saved') : f.w.value.endsWith('read') ? act('set_read_aloud', { p_class: r.class, p_student: f.s.value, p_on: f.w.value === 'read' }, 'Saved') : act('allow_quiz_try', { p_assignment: id, p_student: f.s.value }, 'They have one more try'),
    f => f.w.addEventListener('change', () => { f.querySelector('[data-time]').hidden = f.w.value !== 'time'; })));
}
async function showTry(id, teacher) {
  let r; try { r = await rpc('quiz_attempt', { p_attempt: id }); } catch (e) { return toast(e.message, 'bad'); }
  const t = r.attempt, qs = list(t.questions);
  openDialog(`${r.student}, try ${t.number}`, `<p class="small muted">Turned in ${esc(when(t.submitted_at))}${t.ran_out ? ' when time ran out' : ''} · ${t.waiting ? `${n1(t.waiting, 'answer')} to mark` : `${+t.score} of ${+t.possible}`}</p>` + qs.map((q, i) => questionMarked(q, numbers(qs)[i], t.answers?.[q.id],
    teacher ? `<form class="gatherbar" data-change="${esc(q.id)}"><label>Points<input class="scorecol" type="number" name="p" min="0" max="${+q.points}" step="0.5" value="${q.mark ? +q.mark.points : ''}"></label><label>Note<input name="n" value="${esc(q.mark?.note || '')}"></label><button class="ghost sm">Change</button></form>` : '')).join(''), d => {
    wireQuestions(d, qs);
    d.querySelectorAll('[data-change]').forEach(f => f.addEventListener('submit', async e => { e.preventDefault(); if (f.p.value === '') return;
      try { await rpc('score_quiz_answer', { p_attempt: id, p_question: f.dataset.change, p_points: +f.p.value, p_note: f.n.value || null }); toast('Saved', 'ok'); await results(at(1)); showTry(id, teacher); } catch (x) { toast(x.message, 'bad'); } }));
  });
}
async function preview(id) {
  let r; try { r = await rpc('preview_quiz', { p_assignment: id }); } catch (e) { return toast(e.message, 'bad'); }
  const qs = list(r.questions);
  openDialog(`Try it: ${r.title}`, `<p class="small muted">This is what a student sees. Nothing you answer is saved.</p>${r.instructions ? richText(r.instructions) : ''}<form id="pv">${qs.map((q, i) => questionForm(q, numbers(qs)[i])).join('')}<div class="formactions"><button class="primary">Check it</button></div></form>`, d => {
    const f = d.querySelector('#pv'); wireQuestions(f, qs);
    f.addEventListener('submit', async e => { e.preventDefault(); const a = readAnswers(f, qs);
      try { const x = await rpc('check_quiz_preview', { p_assignment: id, p_answers: a }); f.innerHTML = `<div class="notice ok">${+x.score} of ${+x.possible}${+x.waiting ? `, with ${n1(+x.waiting, 'written answer')} for you to mark` : ''}.</div>` +
        qs.map((q, i) => { const m = x.marks[q.id]; return questionMarked({ ...q, answer: m?.answer, feedback: m?.feedback, mark: m?.points == null ? null : { points: m.points } }, numbers(qs)[i], a[q.id]); }).join(''); d.querySelector('.dlgbody').scrollTop = 0; } catch (x) { toast(x.message, 'bad'); } });
  });
}

// ---------------------------------------------------------------- writing questions (a quiz's, or a bank's)
const newId = (used, p) => { let n = 1; while (used.includes(p + n)) n++; return p + n; };
const blankQ = (kind, id) => ({ id, kind, prompt: '', points: kind === 'passage' ? 0 : 1, standards: [], files: [], feedback: '', ...(['choice', 'multi', 'match', 'order'].includes(kind) ? { choices: [1, 2, 3].map(n => ({ id: 'c' + n, text: '' })) } : {}), answer: kind === 'multi' ? [] : kind === 'blank' ? [['']] : kind === 'number' ? { value: '', within: 0 } : kind === 'match' ? {} : null });
function questionEdit(q, i, std, { draws = true, n = 1 } = {}) {
  if (q.draw) return `<section class="qedit" data-i="${i}"><div class="cardhead"><b>${i + 1}. Draw from ${esc(q.draw.title || 'a bank')}</b>${mover(i, n)}</div><div class="gatherbar"><label>How many questions<input class="scorecol" type="number" min="1" data-count value="${+q.draw.count}"></label><label>Points each<input class="scorecol" type="number" min="0" step="0.5" data-pts value="${+q.draw.points}"></label></div><p class="small muted">Each student gets their own set.</p></section>`;
  if (q.kind === 'passage') return `<section class="qedit" data-i="${i}"><div class="cardhead"><b>${i + 1}. ${esc(KINDS.passage)}</b>${mover(i, n)}</div><label>What students read<textarea rows="8" data-p>${esc(q.prompt)}</textarea></label><div data-files></div><p class="small muted">The questions after this one, up to the next thing to read, are about it. It has no points.</p></section>`;
  const ch = list(q.choices), row = (c, j, mark) => `<div class="row">${mark}<input type="text" data-c="${esc(c.id)}" aria-label="Choice ${j + 1}" placeholder="Choice ${j + 1}" value="${esc(c.text)}"><button type="button" class="linkbtn small" data-noc="${j}" aria-label="Remove choice ${j + 1}">Remove</button></div>`;
  const extra = q.kind === 'match' ? list(q.options).filter(o => !Object.values(q.answer || {}).includes(o.id)).map(o => o.text).join('\n') : '';
  const body = {
    choice: () => `<p class="small muted">Mark the right one.</p>${ch.map((c, j) => row(c, j, `<input type="radio" name="a${i}" value="${esc(c.id)}" aria-label="Choice ${j + 1} is right" ${q.answer === c.id ? 'checked' : ''}>`)).join('')}`,
    multi: () => `<p class="small muted">Mark every right one.</p>${ch.map((c, j) => row(c, j, `<input type="checkbox" name="a${i}" value="${esc(c.id)}" aria-label="Choice ${j + 1} is right" ${list(q.answer).includes(c.id) ? 'checked' : ''}>`)).join('')}`,
    order: () => `<p class="small muted">Write them in the right order. Students get them mixed.</p>${ch.map((c, j) => row(c, j, `<span class="cno">${j + 1}</span>`)).join('')}`,
    match: () => `<p class="small muted">Each item and what it goes with.</p>${ch.map((c, j) => `<div class="row"><input type="text" data-c="${esc(c.id)}" aria-label="Item ${j + 1}" placeholder="Item ${j + 1}" value="${esc(c.text)}"><input type="text" data-r aria-label="Match for item ${j + 1}" placeholder="Its match" value="${esc(list(q.options).find(o => o.id === q.answer?.[c.id])?.text || '')}"><button type="button" class="linkbtn small" data-noc="${j}" aria-label="Remove item ${j + 1}">Remove</button></div>`).join('')}<label>Extra wrong matches, one on a line<textarea rows="2" data-extra>${esc(extra)}</textarea></label>`,
    true_false: () => [['true', 'True'], ['false', 'False']].map(([v, t]) => `<label class="check"><input type="radio" name="a${i}" value="${v}" ${String(q.answer) === v ? 'checked' : ''}> ${t} is right</label>`).join(''),
    blank: () => `<p class="small muted">Put [[1]], [[2]] in the question where each blank goes. Separate answers that are both right with a semicolon.</p>${list(q.answer).map((a, j) => `<label>Blank ${j + 1}<input type="text" data-b value="${esc(list(a).join('; '))}"></label>`).join('')}<p class="gatherbar"><button type="button" class="ghost sm" data-blank>Another blank</button><label class="check"><input type="checkbox" data-case ${q.exact_case ? 'checked' : ''}> Capital letters count</label></p>`,
    number: () => `<div class="grid2"><label>The number<input type="text" data-num value="${esc(q.answer?.value ?? '')}" placeholder="12, 0.75 or 3/4"></label><label>Also right within<input type="text" data-within value="${esc(q.answer?.within ?? 0)}"></label></div>`,
    essay: () => `<p class="small muted">You mark this one. What you write under "Why" is your own guide. Students don't see it.</p>` }[q.kind]();
  return `<section class="qedit${q.ai ? ' ai' : ''}" data-i="${i}"><div class="cardhead"><b>${i + 1}. ${esc(KINDS[q.kind])}</b>${q.ai ? aiPill() : ''}${mover(i, n)}</div><label>Question<textarea rows="2" data-p>${esc(q.prompt)}</textarea></label><div data-files></div>${body}
    ${['choice', 'multi', 'order', 'match'].includes(q.kind) ? '<p><button type="button" class="ghost sm" data-addc>Add one more</button></p>' : ''}
    <div class="grid2"><label>Points<input type="number" min="0" step="0.5" data-pts value="${+q.points}"></label><label>TEKS<select data-std><option value="">None</option>${list(q.standards)[0] && !std.some(s => s.id === q.standards[0]) ? `<option value="${esc(q.standards[0])}" selected>The one it has</option>` : ''}${opts(std, list(q.standards)[0], s => `${s.code} · ${s.statement.slice(0, 60)}`, s => s.id)}</select></label>
      <label class="full">Why (shown with the right answer)<input type="text" data-why value="${esc(q.feedback || '')}"></label>${['multi', 'blank', 'match', 'order'].includes(q.kind) ? `<label class="check full"><input type="checkbox" data-part ${q.partial !== false ? 'checked' : ''}> Part right earns part of the points</label>` : ''}</div></section>`;
}
const mover = (i, n) => `<div class="gatherbar">${i > 0 ? `<button type="button" class="ghost sm" data-up="${i}" aria-label="Move question ${i + 1} up">Up</button>` : ''}${i < n - 1 ? `<button type="button" class="ghost sm" data-dn="${i}" aria-label="Move question ${i + 1} down">Down</button>` : ''}<button type="button" class="linkbtn small" data-gone="${i}" aria-label="Remove question ${i + 1}">Remove</button></div>`;
function readEdit(box, q) {
  const v = s => box.querySelector(s), out = { ...q };
  if (q.draw) { out.draw = { ...q.draw, count: +v('[data-count]').value, points: +v('[data-pts]').value }; return out; }
  if (q.kind === 'passage') { out.prompt = v('[data-p]').value; return out; }
  Object.assign(out, { prompt: v('[data-p]').value, points: +v('[data-pts]').value || 0, feedback: v('[data-why]').value, standards: v('[data-std]').value ? [v('[data-std]').value, ...list(q.standards).slice(1).filter(s => s !== v('[data-std]').value)] : [] });
  if (v('[data-part]')) out.partial = v('[data-part]').checked;
  if (q.choices) out.choices = [...box.querySelectorAll('[data-c]')].map(x => ({ id: x.dataset.c, text: x.value }));
  if (q.kind === 'choice') out.answer = v('input[type=radio]:checked')?.value ?? null;
  if (q.kind === 'multi') out.answer = [...box.querySelectorAll('.row input[type=checkbox]:checked')].map(x => x.value);
  if (q.kind === 'true_false') out.answer = v('input[type=radio]:checked') ? v('input[type=radio]:checked').value === 'true' : null;
  if (q.kind === 'order') out.answer = out.choices.map(c => c.id);
  if (q.kind === 'blank') { out.answer = [...box.querySelectorAll('[data-b]')].map(x => x.value.split(';').map(s => s.trim()).filter(Boolean)); out.exact_case = v('[data-case]').checked; }
  if (q.kind === 'number') out.answer = { value: v('[data-num]').value.trim(), within: v('[data-within]').value.trim() || 0 };
  if (q.kind === 'match') { const opt = [], put = t => { let o = opt.find(x => x.text === t); if (!o) { o = { id: list(q.options).find(x => x.text === t && !opt.some(y => y.id === x.id))?.id || newId([...opt, ...list(q.options)].map(x => x.id), 'm'), text: t }; opt.push(o); } return o.id; };
    out.answer = {}; box.querySelectorAll('.row').forEach(r => { const t = r.querySelector('[data-r]').value.trim(); if (t) out.answer[r.querySelector('[data-c]').dataset.c] = put(t); });
    v('[data-extra]').value.split('\n').map(s => s.trim()).filter(Boolean).forEach(put); out.options = opt; }
  return out;
}
/** Draws the questions being written inside `box` and keeps `qs` up to date. cls: where a picture is stored. */
function questionList(box, qs, std, cls, changed = () => {}) {
  const read = () => box.querySelectorAll('.qedit').forEach(s => { const i = +s.dataset.i; qs[i] = { ...readEdit(s, qs[i]), ...(qs[i].draw ? {} : { files: qs[i].files }) }; });
  const draw = () => { box.innerHTML = qs.map((q, i) => questionEdit(q, i, std, { n: qs.length })).join('') || '<p class="muted">No questions yet.</p>';
    const re = fn => () => { read(); fn(); draw(); changed(); };
    box.querySelectorAll('.qedit').forEach(s => { const i = +s.dataset.i, q = qs[i], on = (sel, fn) => s.querySelectorAll(sel).forEach(b => b.addEventListener('click', re(() => fn(b))));
      on('[data-up]', () => { [qs[i - 1], qs[i]] = [qs[i], qs[i - 1]]; }); on('[data-dn]', () => { [qs[i + 1], qs[i]] = [qs[i], qs[i + 1]]; }); on('[data-gone]', () => qs.splice(i, 1));
      on('[data-addc]', () => qs[i].choices.push({ id: newId(qs[i].choices.map(c => c.id), 'c'), text: '' })); on('[data-noc]', b => qs[i].choices.splice(+b.dataset.noc, 1)); on('[data-blank]', () => qs[i].answer.push(['']));
      if (!q.draw && cls) gather(s.querySelector('[data-files]'), { files: q.files }, { class: cls }, { links: false, onChange: g => { qs[i].files = g.files.map(({ id, name, ext, bytes, path, sha256, url }) => ({ id, name, ext, bytes, path, sha256, ...(url ? { url } : {}) })); } });
      s.addEventListener('input', changed); }); };
  draw();
  return { read, draw, add: q => { read(); qs.push(q); draw(); changed(); box.lastElementChild?.querySelector('textarea')?.focus(); } };
}
const kindPicker = (bank = false) => '<label>Add a question<select id="kind"><option value="">Choose the kind</option>' + Object.entries(KINDS).filter(([k]) => !bank || k !== 'passage').map(([k, t]) => `<option value="${k}">${t}</option>`).join('') + '</select></label>';

async function editor(id, cls) {
  const std = await teks(), q = id ? await guard('Quiz', () => rpc('quiz_editor', { p_assignment: id })) : { class: cls, title: '', settings: { attempts: 1, keep: 'highest', show: 'score' }, items: [], status: 'draft', begun: 0 }; if (!q) return;
  if (q.district?.role === 'copy') return go(id);      // a class's copy of a district test (0680) is read, not changed
  const [bk, gb] = await Promise.all([unlessRefused(rpc('my_question_banks'), {}), unlessRefused(rpc('class_gradebook', { p_class: q.class }), {})]), s = q.settings || {}, qs = list(q.items);
  // What the district writes for every class has no category, days or posting of its own here: a district test (0680), a master course (0681)
  const tie = q.district || (gb.class?.master ? { role: 'master', class: q.class } : null), whole = !!tie, back = tie?.role === 'test' ? `#/learning/district-tests?ref=${tie.test}` : `#/learning/course-pages/${q.class}`;
  main().innerHTML = head(id ? `Edit ${q.title}` : 'New quiz', whole ? `<a href="${esc(back)}">Back to the ${tie.role === 'test' ? 'district test' : 'master course'}</a>` : `<a href="#/learning/quizzes">Quizzes</a>${gb.class ? ` · ${esc(strip(gb.class.name || gb.class.course))}` : ''}`, id ? '<button class="ghost" id="try">Try it yourself</button>' : '') +
    (+q.begun ? `<div class="notice">${n1(+q.begun, 'student')} started this quiz. You can still fix words, answers and points, and every try is marked again. Questions can't be added or taken out.</div>` : '') + (whole && +tie.classes ? `<div class="notice">${n1(+tie.classes, 'class has', 'classes have')} this test. What you save here changes every copy.</div>` : '') +
    `<form id="qf">${card('', `<div class="grid2"><label class="full">Title<input name="t" required maxlength="200" value="${esc(q.title)}"></label><label class="full">Instructions<textarea name="i" rows="2">${esc(q.instructions || '')}</textarea></label>
      ${whole ? '' : `<label>Category<select name="c"><option value="">None</option>${opts(list(gb.categories), q.category, c => `${c.name} (${+c.weight}%)`, c => c.name)}</select></label><label>Due date<input type="date" name="d" value="${q.due_at ? esc(new Date(q.due_at).toLocaleDateString('en-CA', { timeZone: zone.tz })) : ''}"></label>`}
      <label>Points in the gradebook<input type="number" min="1" step="0.5" name="p" value="${q.points != null && +q.points !== +q.question_points ? +q.points : ''}" placeholder="Same as the questions"></label><label>Time limit, in minutes<input type="number" min="1" max="600" name="m" value="${esc(s.minutes ?? '')}" placeholder="No limit"></label>
      <label>Tries<input type="number" min="1" max="50" name="a" value="${esc(s.attempts ?? '')}" placeholder="As many as they like"></label><label>Which try counts<select name="k"><option value="highest">The best one</option><option value="latest" ${s.keep === 'latest' ? 'selected' : ''}>The last one</option></select></label>
      <label>After it is marked, students see<select name="sh">${Object.entries(SHOW).map(([k, t]) => `<option value="${k}" ${s.show === k ? 'selected' : ''}>${t}</option>`).join('')}</select></label><label>A word to open it, if you want one<input name="w" maxlength="40" value="${esc(s.code || '')}"><small>Say it aloud in the room.</small></label>
      <label class="check"><input type="checkbox" name="sq" ${s.shuffle_questions ? 'checked' : ''}> Mix the questions</label><label class="check"><input type="checkbox" name="sc" ${s.shuffle_choices ? 'checked' : ''}> Mix the choices</label>
      <label class="check full"><input type="checkbox" name="ra" ${s.read_aloud_off ? 'checked' : ''}> Turn reading aloud off, because this quiz tests reading</label><p class="full small muted">Students can have questions read aloud unless you turn it off here. A student you gave it to, under More for a student on the results, always has it.</p>
      ${whole ? '' : `<p class="full small muted">Locked-down test: ${id ? `<a href="#/learning/outside-tools?ref=${encodeURIComponent('work/' + id)}">see what it does and whether your district has connected one</a>.` : 'save the quiz first, and then see whether your district has connected one.'}</p>`}</div>`)}
      <h2>Questions <span class="small muted" id="qsum" role="status"></span></h2><div id="qs"></div>${+q.begun ? '' : `<div class="gatherbar">${kindPicker()}<button type="button" class="ghost" id="frombank">Take from a bank</button><button type="button" class="ghost" id="ai">Draft questions with AI</button></div>`}<div id="airead" class="notice" hidden><p>${aiPill()} ${esc(AI_NOTE)} Check every question and its right answer.</p><label class="check"><input type="checkbox" name="read"> I read every question and its right answer</label></div>
      <div class="formactions"><button type="button" class="ghost" id="tobank">Save the questions to a bank</button>${q.status === 'draft' && !whole ? '<button type="button" class="ghost" data-save="no">Save as a draft</button><button class="primary" data-save="yes">Post to students</button>' : '<button class="primary" data-save="no">Save</button>'}</div></form>`;
  const f = main().querySelector('#qf'), sum = () => { main().querySelector('#qsum').textContent = `${n1(qs.reduce((n, x) => n + (x.draw ? +x.draw.count : x.kind === 'passage' ? 0 : 1), 0), 'question')}, ${qs.reduce((n, x) => n + (x.draw ? x.draw.count * x.draw.points : +x.points || 0), 0)} points`; };
  const ed = questionList(main().querySelector('#qs'), qs, std, q.class, () => { ed?.read(); sum(); }); sum();
  const nextId = () => newId(qs.map(x => x.id), 'q'), aiBox = main().querySelector('#airead'), needRead = () => { aiBox.hidden = !qs.some(x => x.ai); };
  bind('#ai', 'click', () => draftQuestions(q.class, std, got => { ed.read(); for (const x of got) qs.push({ ...x, id: nextId() }); ed.draw(); sum(); f.read.checked = false; needRead(); main().querySelector('.qedit.ai')?.scrollIntoView({ block: 'start' }); toast(`${n1(got.length, 'question')} to read. Nothing is saved yet.`, 'ok'); }));
  f.querySelector('#kind')?.addEventListener('change', e => { if (e.target.value) ed.add(blankQ(e.target.value, nextId())); e.target.value = ''; });
  bind('#try', 'click', () => preview(id));
  bind('#frombank', 'click', () => { const banks = list(bk.banks); if (!banks.length) return toast('You have no question banks yet.', 'bad');
    dialogForm('Take from a bank', `<label class="full">Bank<select name="b">${opts(banks, '', b => `${b.title} (${n1(+b.questions, 'question')})`, b => b.id)}</select></label><div class="full" id="pickq"></div><div class="full grid2"><label>Or let each student draw this many<input type="number" min="1" name="n"></label><label>Points each<input type="number" min="0" step="0.5" name="p" value="1"></label></div>`, 'Add them', g => {
      ed.read(); const b = banks.find(x => x.id === g.b.value);
      if (g.n.value) { if (+g.n.value > +b.questions) return toast(`That bank has ${n1(+b.questions, 'question')}.`, 'bad'); qs.push({ id: nextId(), draw: { bank: b.id, title: b.title, count: +g.n.value, points: +g.p.value || 1 } }); }
      else { const picked = [...g.querySelectorAll('[data-qid]:checked')].map(x => got.find(y => y.id === x.dataset.qid)); if (!picked.length) return toast('Choose the questions, or how many to draw.', 'bad'); for (const { teks: _, id: from, ...x } of picked) qs.push({ ...x, id: nextId(), from }); }
      closeDialog(); ed.draw(); sum(); }, g => { const load = async () => { try { got = list((await rpc('question_bank', { p_id: g.b.value })).questions); } catch (e) { got = []; toast(e.message, 'bad'); }
        g.querySelector('#pickq').innerHTML = got.map(x => `<label class="check full"><input type="checkbox" data-qid="${esc(x.id)}"> ${esc(plainWords(x.prompt, 120))} <span class="small muted">${esc(KINDS[x.kind])}</span></label>`).join('<br>'); }; g.b.addEventListener('change', load); load(); }); });
  let got = [];
  bind('#tobank', 'click', () => { ed.read(); if (qs.some(x => x.ai) && !f.read.checked) return toast('Read the questions AI drafted and their right answers first, then tick the box.', 'bad'); const own = qs.filter(x => !x.draw && x.kind !== 'passage').map(({ id: _, from: __, files: ___, ai: ____, ...x }) => x); if (!own.length) return toast('Write a question first.', 'bad');
    dialogForm('Save to a bank', `<label class="full">Bank<select name="b"><option value="">A new bank</option>${opts(list(bk.banks).filter(b => b.mine), '', b => b.title, b => b.id)}</select></label><label class="full">Name of the new bank<input name="t" value="${esc(f.t.value)}"></label><p class="full small muted">Pictures stay with the quiz.</p>`, 'Save', async g => {
      try { const b = g.b.value || (await rpc('save_question_bank', { p_title: g.t.value })).id, r = await rpc('save_questions', { p_bank: b, p_questions: own }); closeDialog(); toast(`${n1(r.saved, 'question')} saved to the bank`, 'ok'); } catch (e) { toast(e.message, 'bad'); } }); });
  const save = async post => { if (!f.reportValidity()) return; ed.read(); needRead(); const ai = qs.some(x => x.ai);
    if (ai && !f.read.checked) { f.read.focus(); return toast('Read the questions AI drafted and their right answers first, then tick the box.', 'bad'); }
    const r = await rpc('save_quiz', { p_class: q.class, p_title: f.t.value, p_items: qs.map(({ ai: _, ...x }) => x), p_settings: { minutes: f.m.value || null, attempts: f.a.value || null, keep: f.k.value, show: f.sh.value, code: f.w.value || null, shuffle_questions: f.sq.checked, shuffle_choices: f.sc.checked, read_aloud_off: f.ra.checked, ...(ai ? { ai_drafted: true } : {}) },
      p_instructions: f.i.value || null, p_category: f.c?.value || null, p_points: f.p.value ? +f.p.value : null, p_due_date: f.d?.value || null, p_publish: post, p_id: id || null }).catch(e => { toast(e.message, 'bad'); });
    if (r) { toast(r.marked_again ? `Saved. ${n1(r.marked_again, 'try', 'tries')} marked again.` : post ? 'Posted to students' : 'Saved', 'ok'); if (whole) { location.hash = back; return; } go(post || q.status !== 'draft' ? r.id : `${r.id}/edit`); } };
  f.addEventListener('submit', e => { e.preventDefault(); save(e.submitter?.dataset.save === 'yes'); });
  easyCheck(f, { cls: q.class, text: () => { ed.read(); return [f.i.value, ...qs.map(x => x.prompt || '')].join('\n\n'); }, files: () => qs.flatMap(x => list(x.files)) });
  f.querySelectorAll('button[type=button][data-save]').forEach(b => b.addEventListener('click', () => save(false)));
}

// ---------------------------------------------------------------- question banks
async function banks() {
  const r = await guard('Question banks', () => rpc('my_question_banks')); if (!r) return;
  main().innerHTML = head('Question banks', '<a href="#/learning/quizzes">Quizzes</a> · Questions you keep and use again, with their keys and TEKS.', '<button class="primary" id="new">New bank</button>') +
    (list(r.banks).length ? table(r.banks, [{ h: 'Bank', html: b => `<a href="#/learning/quizzes/banks/${esc(b.id)}"><b>${esc(b.title)}</b></a>` }, { h: 'Course', v: b => strip(b.course) }, { h: 'Questions', num: true, v: b => b.questions }, { h: 'Who uses it', v: b => b.mine ? (b.shared ? 'Every teacher in the district' : 'Only you') : `Shared by ${strip(b.owner)}` }]) : card('', '<p>No banks yet. Make one here, or save a quiz\'s questions to one.</p>'));
  bind('#new', 'click', () => bankForm());
}
async function bankForm(b) {
  const courses = (await unlessRefused(sel('courses', 'code,title,active', q => q.order('title')), [])).filter(c => c.active !== false);
  dialogForm(b ? 'Bank settings' : 'New question bank', `<label class="full">Name<input name="t" required maxlength="200" value="${esc(b?.title || '')}"></label><label class="full">Course<select name="c"><option value="">Any course</option>${opts(courses, b?.course_code, c => c.title, c => c.code)}</select></label><label class="check full"><input type="checkbox" name="s" ${b?.shared ? 'checked' : ''}> Every teacher in the district may use it</label>`, 'Save', async f => {
    const r = await rpc('save_question_bank', { p_title: f.t.value, p_course_code: f.c.value || null, p_shared: f.s.checked, p_id: b?.id || null }).catch(e => { toast(e.message, 'bad'); }); if (!r) return; closeDialog(); toast('Saved', 'ok'); if (b) bank(b.id); else go(`banks/${r.id}`); });
}
async function bank(id) {
  const std = await teks(), r = await guard('Question bank', () => rpc('question_bank', { p_id: id })); if (!r) return;
  const b = r.bank, qs = list(r.questions);
  main().innerHTML = head(b.title, `<a href="#/learning/quizzes/banks">Question banks</a> · ${n1(qs.length, 'question')} · ${b.shared ? 'shared with every teacher' : 'only you'}`, b.mine ? '<button class="ghost" id="set">Settings</button><button class="ghost" id="ret">Retire</button>' : '') +
    (b.mine ? `<p class="gatherbar">${kindPicker(true)}</p>` : '') + (qs.length ? qs.map((q, i) => `<section class="qbox"><p class="qtop"><b>${i + 1}.</b> <span class="small muted">${esc(KINDS[q.kind])} · ${n1(+q.points, 'point')}${list(q.teks).length ? ' · ' + q.teks.map(esc).join(', ') : ''}</span></p><div class="qprompt">${richText(shownPrompt(q))}</div>
      ${q.kind === 'essay' ? '' : `<p><span class="small muted">Right answer</span><br>${esc(answerWords(q, q.answer))}</p>`}${b.mine ? `<p class="gatherbar"><button class="ghost sm" data-edit="${i}">Edit</button><button class="linkbtn small" data-gone="${esc(q.id)}">Take it out</button></p>` : ''}</section>`).join('') : card('', '<p>No questions yet.</p>'));
  const one = q => { const box = [q]; let ed; dialogForm(q.prompt ? 'Edit the question' : 'New question', '<div class="full" id="one"></div>', 'Save', () => { ed.read(); const { teks: _, ...x } = box[0]; return act('save_questions', { p_bank: id, p_questions: [x] }, 'Saved'); }, f => { ed = questionList(f.querySelector('#one'), box, std, null); f.querySelectorAll('[data-gone]').forEach(x => x.remove()); }); };
  bind('#kind', 'change', (e, s) => { if (s.value) one(blankQ(s.value, undefined)); s.value = ''; });
  bind('[data-edit]', 'click', (e, x) => one(structuredClone(qs[+x.dataset.edit])));
  bind('[data-gone]', 'click', (e, x) => act('retire_question', { p_id: x.dataset.gone }, 'Out of the bank. Quizzes that have it keep it.'));
  bind('#set', 'click', () => bankForm(b)); bind('#ret', 'click', () => dialogForm(`Retire ${b.title}?`, '<p class="full">It comes off the list. Quizzes made from it keep their questions.</p>', 'Retire it', async () => { try { await rpc('retire_question_bank', { p_id: id }); closeDialog(); toast('Retired', 'ok'); go('banks'); } catch (e) { toast(e.message, 'bad'); } }));
}

export default { Quizzes: quizzes };
