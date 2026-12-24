// The student portal's class page, work and quizzes, and what a family sees of them (0400 to 0402). Loaded by portal.js
// when one is opened. A comment from the teacher shows here once the work is graded or sent back; there is no messaging
// between a student and one adult anywhere in this file, on purpose (docs/design/lms.md).
import { zone } from './today.js';
import './class-style.js';
import { $, esc, rpc, toast, day, when, pill, openDialog, closeDialog } from './ui.js';
import { richText, plainWords } from './rich-text.js';
import { fileList, linkList, bindFiles, gather, showPages } from './class-files.js';
import { drawInk, inkOf } from './work-ink.js';
import { listenButton, bindListen } from './voice-note.js';
import { keep, kept, drop, noSignal, newMark, sendKept, saidLine } from './work-keep.js';
import { studentGroup, addedBy, clash, putAside, together } from './class-groups.js';
import { studentCopy } from './class-copies.js';
import { questionForm, questionMarked, wireQuestions, readAnswers, numbers } from './quiz-view.js';
import { readButton } from './read-aloud.js';
import { doorCard, doorRows, bindDoors } from './outside.js';

const list = v => Array.isArray(v) ? v : [];
const n1 = (n, one, many = one + 's') => `${n} ${n === 1 ? one : many}`;
const SAY = { graded: ['Graded', 'ok'], excused: ['Excused', ''], missing: ['Missing', 'bad'], submitted: ['Turned in, not graded yet', 'warn'], submitted_late: ['Turned in late, not graded yet', 'warn'],
  returned: ['Sent back to fix', 'warn'], not_graded: ['Not graded yet', ''], draft: ['Started', ''], not_started: ['Not started', ''], not_open: ['Not open yet', ''] };
export const stateWord = s => { const [t, tone] = SAY[s] || [s, '']; return pill(t, tone); };

// ---------------------------------------------------------------- one piece of work, for a student or a family
const rubricTable = (rub, marks) => list(rub).length ? `<details ${marks ? 'open' : ''}><summary>How it is scored</summary><div class="tablewrap" tabindex="0" role="region" aria-label="Rubric"><table class="worktable"><thead><tr><th>What the teacher looks at</th><th>Levels</th></tr></thead><tbody>${rub.map(c => { const m = marks?.[c.id];
  return `<tr><th scope="row">${esc(c.title)}${c.about ? `<div class="small muted">${esc(c.about)}</div>` : ''}</th><td>${c.levels.map(l => { const on = m && +m.points === +l.points; return `<div class="small">${on ? '<b>✓ ' : ''}${esc(l.label)}, ${n1(+l.points, 'point')}${l.about ? `: ${esc(l.about)}` : ''}${on ? '</b>' : ''}</div>`; }).join('')}${m?.note ? `<div class="small"><b>Note:</b> <span data-own>${esc(m.note)}</span></div>` : ''}</td></tr>`; }).join('')}</tbody></table></div></details>` : '';
function asked(w) { const a = w.assignment;
  return `${a.instructions ? richText(a.instructions) : '<p class="muted">No written instructions.</p>'}${fileList(a.files)}${linkList(a.links)}${list(a.teks).length ? `<p class="small muted">TEKS: ${a.teks.map(t => `<span title="${esc(t.statement)}">${esc(t.code)}</span>`).join(', ')}</p>` : ''}${rubricTable(a.rubric, w.grade?.rubric && Object.keys(w.grade.rubric).length ? w.grade.rubric : null)}`; }
function result(w) { const g = w.grade, a = w.assignment, com = list(w.comments);
  return (g ? `<section class="card" data-read><h2>${g.excused ? 'Excused' : g.missing ? 'Marked missing' : g.score != null ? `${+a.points ? `${Math.round((g.counts ?? g.score) / a.points * 1000) / 10}%, ` : ''}${+(g.counts ?? g.score)}${+a.points ? ` of ${+a.points}` : ''}` : 'Graded'}</h2>${+g.late_percent ? `<p>The work earned ${+g.score}. It came in late, and the district's rule takes ${+g.late_percent}% of the points off.</p>` : ''}${g.dropped ? '<p>This is one of the lowest scores, so it is left out of the average.</p>' : ''}${g.feedback ? `<p data-own>${esc(g.feedback).replace(/\n/g, '<br>')}</p>${readButton()}` : ''}</section>` : '') +
    (com.length ? `<section class="card" data-read><h2>Comments on the work</h2>${readButton()}<ul class="comments">${com.map((c, i) => `<li data-c="${esc(c.id)}"><span class="cno">${i + 1}</span><div><span data-own>${esc(c.body)}</span>${c.audio ? `<div class="voice">${listenButton(c)}</div>` : ''}<div class="small muted">${c.file ? esc(list(w.work?.files).find(f => f.id === c.file)?.name || 'An earlier file') + (c.page ? `, page ${c.page}` : '') : 'The whole piece'}</div></div></li>`).join('')}</ul></section>` : ''); }
function handedIn(w, title = 'What was turned in') { const s = w.work; if (!s?.submitted_at) return '';
  return `<section class="card"><h2>${title}</h2><p class="small muted">${esc(when(s.submitted_at))}${s.late ? ' · late' : ''}${s.receipt ? ` · receipt ${esc(s.receipt)}` : ''}</p>${saidLine(s)}${s.note ? `<p><b>Note:</b> <span data-own>${esc(s.note)}</span></p>` : ''}${s.body ? richText(s.body) : ''}${linkList(s.links)}
    ${list(s.files).map(f => `<h3>${esc(f.name)} <button type="button" class="linkbtn small" data-file="${esc(f.id)}">Open</button>${addedBy(w, f.id)}</h3><div data-pages="${esc(f.id)}"></div>`).join('')}</section>`; }
/** Shows the pages of what was turned in, with the teacher's comments on the spots they are about. */
function drawPages(root, w) {
  for (const f of list(w.work?.files)) { const box = root.querySelector(`[data-pages="${CSS.escape(f.id)}"]`); if (box) showPages(box, f, (frame, n) => { drawInk(frame, inkOf(w.marks, f.id, n)); list(w.comments).forEach((c, i) => {
    if (c.file !== f.id || +c.page !== n || c.x == null) return; const b = document.createElement('button'); b.type = 'button'; b.className = 'pin'; b.style.left = `${c.x * 100}%`; b.style.top = `${c.y * 100}%`; b.textContent = i + 1; b.setAttribute('aria-label', `Comment ${i + 1}: ${c.body}`);
    b.addEventListener('click', () => toast(c.body)); frame.append(b); }); }); }
  bindListen(root, list(w.comments));
  bindFiles(root, [...list(w.assignment.files), ...list(w.work?.files)]);
}

/** Saves what is waiting when the person leaves: another page here, another tab, or the phone put away. */
function onLeave(form, save) {
  const go = e => { if (e.type === 'hashchange' || document.hidden) save(); if (!form.isConnected || e.type === 'hashchange') { document.removeEventListener('visibilitychange', go); window.removeEventListener('hashchange', go); } };
  document.addEventListener('visibilitychange', go); window.addEventListener('hashchange', go);
}

/** The student portal's inner pages. ctx: { d, s, shell } from portal.js. */
export async function studentPage(ctx, kind, id) {
  const home = `#/d/${ctx.d.slug}/student`, back = '<p><a href="' + esc(home) + '">Back to my classes</a></p>';
  const page = html => ctx.shell(ctx.d, html, ctx.s), fail = e => page(`${back}<section class="hero"><h1>That didn't open</h1><p>${esc(e.message)}</p></section>`);
  try { return await ({ work: workPage, quiz: quizPage, class: classPage }[kind])({ ...ctx, home, back, page }, id); } catch (e) { fail(e); }
}

async function workPage(x, id) {
  const w = await rpc('my_work_detail', { p_assignment: id }), a = w.assignment, s = w.work || {};
  if (a.kind === 'quiz') return quizPage(x, id);
  const again = () => workPage(x, id), online = a.submission_type === 'online', shared = !!w.group?.id, aside = putAside(w.put_aside);
  x.page(`<p><a href="${esc(x.home)}/class/${esc(a.class)}">${esc(a.class_name)}</a> · <a href="${esc(x.home)}">My classes</a></p><section class="hero"><h1>${esc(a.title)}</h1><p>${a.due_at ? `Due ${esc(when(a.due_at))}` : 'No due date'}${a.points != null ? ` · ${+a.points} points` : ''} ${stateWord(w.state)}</p></section>
    ${studentGroup(w)}${s.returned_note && w.can_turn_in ? `<div class="notice"><b>Your teacher sent this back:</b> <span data-own>${esc(s.returned_note)}</span></div>` : ''}
    <section class="card" data-read><h2>What to do</h2>${readButton()}${asked(w)}</section>${studentCopy(w)}${doorCard(w.doors, 'Outside K12 Stack')}${result(w)}
    ${w.can_turn_in ? `<section class="card"><h2>Your work</h2><form id="ti"><label>Write here, if you want to<textarea name="body" rows="8">${esc(s.body || '')}</textarea></label><div id="gat"></div>
      <label>A note to go with it<input name="note" maxlength="1000" value="${esc(s.note || '')}" placeholder="Anything your teacher should know about this work"></label><p class="small muted" id="saved" role="status">Your work saves by itself until you turn it in.</p>
      <div class="formactions"><button class="primary">Turn it in${shared ? ' for the group' : ''}</button></div></form><div id="met"></div></section>${aside ? `<section class="card"><details><summary>${esc(aside.said)}</summary><p class="small muted">Only you and your teacher see this. Add what you want to the group's work yourself.</p>${aside.body ? richText(aside.body) : ''}${fileList(aside.files)}${linkList(aside.links)}</details></section>` : ''}${handedIn({ ...w, work: { ...s, ...(list(w.history)[0] || {}) } }, 'What you turned in before')}` : handedIn(w)}
    ${w.can_take_back ? '<p><button class="ghost" id="takeback">Take it back to change it</button> <span class="small muted">You can do this until your teacher grades it.</span></p>' : ''}
    ${!online ? `<p class="muted">${a.submission_type === 'in_class' ? 'You turn this one in at school, on paper.' : 'There is nothing to turn in for this one.'}</p>` : ''}
    <p class="small muted">Work your teacher hasn't graded yet never counts against you.</p>`);
  const root = $('#app'); bindDoors(root); if (aside) bindFiles(root, list(aside.files)); drawPages(root, w.can_turn_in ? { ...w, work: { ...s, ...(list(w.history)[0] || {}) } } : w);
  root.querySelector('#takeback')?.addEventListener('click', async () => { try { await rpc('unsubmit_work', { p_assignment: id }); toast('You have it back. Turn it in again when it is ready.', 'ok'); again(); } catch (e) { toast(e.message, 'bad'); } });
  const f = root.querySelector('#ti'), uid = x.s?.user?.id || 'here', me = w.student.id; let was = kept(uid, me, id);
  if (was && !was.pressed && (was.body || '') === (s.body || '') && (was.note || '') === (s.note || '')) { drop(was); was = null; }   // the school has these words already
  const used = () => { was = null; };
  if (was) keptHere(root, w, was, again, used);
  if (!f) return;
  let timer = null, sending = false, going = Promise.resolve(), stopped = false, meets = 0, edits = w.group?.edits ?? 0, seen = s.saved_at || new Date(0).toISOString();
  const args = () => ({ p_assignment: id, p_body: f.body.value, p_files: got.files.map(y => ({ id: y.id })), p_links: got.links, p_note: f.note.value });
  const here = (more = {}) => keep({ uid, student: me, assignment: id, title: a.title, body: f.body.value, note: f.note.value, files: got.files.map(y => y.id), links: got.links, seen, at: new Date().toISOString(), ...more });
  const said = () => new Date().toLocaleTimeString('en-US', { timeZone: zone.tz, hour: 'numeric', minute: '2-digit' });
  let start = s;                                                     // the work as it came, to tell what this person added
  const gathered = (files, links) => gather(f.querySelector('#gat'), { files, links }, { assignment: id }, { onChange: soon, note: `Up to ${w.file_mb || 25} MB each. A photo of your paper is fine.` });
  // Someone in the group saved first: their work comes in, files added here are kept with it, and the words typed here stay on the screen
  const met = r => { const box = root.querySelector('#met'), words = f.body.value.trim() !== (r.work.body || '').trim() ? f.body.value : ''; clearTimeout(timer); timer = null; meets++; edits = r.work.edits; root.querySelector('#gfresh')?.parentElement.remove(); box.innerHTML = clash(r, words);
    if (r.turned_in) { stopped = true; f.hidden = true; box.querySelector('#seeit').addEventListener('click', again); }
    else { const files = together(r.work.files, got.files, start.files, 'id'), links = together(r.work.links, got.links, start.links, 'url'), more = files.length + links.length > list(r.work.files).length + list(r.work.links).length;
      f.body.value = r.work.body || ''; f.note.value = r.work.note || ''; start = r.work; got = gathered(files, links); if (more) soon(); }
    box.querySelector('#clash').focus(); };
  const once = async leaving => { if (stopped || sending || !(leaving || f.isConnected)) return; const say = f.querySelector('#saved');
    try { const r = await rpc(shared ? 'save_group_work' : 'save_draft', { ...args(), ...(shared ? { p_edits: edits } : {}) }); if (r.changed) return met(r); edits = r.edits ?? edits; seen = r?.saved_at || seen; if (!was) drop({ uid, student: me, assignment: id }); say.textContent = `Saved ${said()}. Not turned in yet.`; }
    catch (e) { if (!noSignal(e)) { say.textContent = `Not saved: ${e.message}`; return; }
      say.textContent = !was && here() ? 'No signal. Your words are kept on this computer. Not turned in yet.' : 'No signal, and this browser can\'t keep your words. Copy them before you close the page.'; } };
  // One save at a time, so this screen never meets its own last change
  const save = (leaving = false) => { clearTimeout(timer); timer = null; return going = going.then(() => once(leaving)); };
  const soon = () => { clearTimeout(timer); timer = setTimeout(save, 1500); };
  onLeave(f, () => { if (timer) save(true); });
  let got = gathered(s.files, s.links);
  root.querySelector('#gfresh')?.addEventListener('click', async () => { const n = meets; if (timer) await save(); if (!stopped && meets === n) again(); });
  f.addEventListener('input', e => { if (e.target.name) soon(); });
  // Back in signal with the page still open: what was only kept here is saved with the school
  const back = () => { if (!f.isConnected) return window.removeEventListener('online', back); if (!sending) save(); }; window.addEventListener('online', back);
  const inNow = r => { f.innerHTML = `<div class="okbox"><b>Turned in${shared ? ' for the group' : ''}${r.late ? ', late' : ''}.</b><p>${esc(when(r.submitted_at))} · receipt ${esc(r.receipt)}</p>${list(r.files).length || list(r.links).length ? `<p class="small">With it: ${esc([...list(r.files), ...list(r.links)].join(', '))}</p>` : ''}<p><button type="button" class="ghost" id="ok">See it</button></p></div>`; f.querySelector('#ok').addEventListener('click', again); f.querySelector('#ok').focus(); };
  f.addEventListener('submit', async e => { e.preventDefault(); if (got.busy) return toast('A file is still uploading. Wait a moment.', 'bad');
    const b = f.querySelector('button.primary'); clearTimeout(timer); timer = null; const n = meets; b.disabled = true; await going; if (stopped) return; if (meets !== n) { b.disabled = false; return; } sending = true;
    try { const r = await rpc(shared ? 'save_group_work' : 'submit_work', { ...args(), ...(shared ? { p_edits: edits, p_turn_in: true } : {}) });
      if (r.changed) { sending = false; b.disabled = false; return met(r); }
      drop({ uid, student: me, assignment: id }); inNow(r); }
    catch (err) { sending = false; b.disabled = false; if (!noSignal(err)) return toast(err.message, 'bad');
      if (shared) { if (!was) here(); return toast('Group work is turned in with a signal, so nobody writes over anybody. Try again when you have one.', 'bad'); }
      if (here({ pressed: new Date().toISOString(), mark: newMark() })) { was = kept(uid, me, id); keptHere(root, w, was, again, used); } else toast('No signal, and this browser can\'t keep your work. Copy it, then try again later.', 'bad'); } });
}

/** Work this browser kept: say plainly that it is not turned in, send it when there is a signal, and never throw it away unasked. */
function keptHere(root, w, r, again, used) {
  let el = root.querySelector('#kept'); if (!el) { el = document.createElement('section'); el.id = 'kept'; el.className = 'card'; el.setAttribute('role', 'status'); root.querySelector('.hero').after(el); }
  const f = root.querySelector('#ti'), shared = !!w.group?.id; if (f && !shared) f.closest('section').hidden = true;        // one copy to work on at a time
  const words = `<details><summary>What you wrote</summary>${richText(r.body)}${r.note ? `<p><b>Note:</b> ${esc(r.note)}</p>` : ''}</details>`, gone = '<button type="button" class="ghost" data-gone>Throw this copy away</button>';
  const on = (sel, go) => el.querySelector(sel)?.addEventListener('click', go);
  const wire = () => { on('[data-gone]', () => openDialog('Throw this copy away?', '<p>What you wrote here is deleted. What your school already has stays.</p><div class="formactions"><button type="button" class="primary" data-yes>Throw it away</button></div>', d => d.querySelector('[data-yes]').addEventListener('click', () => { drop(r); closeDialog(); again(); })));
    on('[data-edit]', () => { drop(r); used(); if (f) { f.closest('section').hidden = false; f.body.value = r.body || ''; f.note.value = r.note || ''; el.remove(); f.body.focus(); f.body.dispatchEvent(new Event('input', { bubbles: true })); } else again(); });
    on('[data-send]', () => send(false)); on('[data-mine]', () => send(true)); };
  const send = async anyway => { el.querySelectorAll('button').forEach(b => { b.disabled = true; });
    const out = await sendKept(r, anyway); if (!el.isConnected) return;
    if (out.state === 'in') { toast(`Turned in${out.reply.late ? ', late' : ''}. Receipt ${out.reply.receipt}`, 'ok'); return again(); }
    if (out.state === 'waiting') return draw();
    r = { ...r, refused: out.reason, why: out.reply?.why || null }; keep(r); draw(out.reply); };
  // Group work is never sent from a kept copy: someone in the group may have changed it since
  const draw = (reply = null) => { el.innerHTML = shared ? `<h2>What you wrote without a signal</h2><p>It was kept on this computer ${esc(when(r.at || r.pressed))}. Your group may have changed the work since. Copy what you still need into it.</p>${words.replace('<details>', '<details open>')}<div class="formactions">${gone}</div>`
      : r.refused ? `<h2>Kept on this computer. Not turned in.</h2><p>${esc(r.refused)}</p>${reply?.theirs ? `<details open><summary>What your school has</summary>${richText(reply.theirs)}</details>` : ''}${words}<div class="formactions">${r.why === 'changed' ? '<button type="button" class="primary" data-mine>Turn in this one</button>' : w.can_turn_in ? '<button type="button" class="primary" data-send>Try again</button>' : ''}${w.can_turn_in ? '<button type="button" class="ghost" data-edit>Go on writing with it</button>' : ''}${gone}</div>`
      : r.pressed ? `<h2>Kept on this computer. Not turned in yet.</h2><p>You pressed Turn it in ${esc(when(r.pressed))}, and there was no signal. It goes in by itself when there is one, while this page is open or the next time you open it here. The time you pressed goes with it.</p>${words}<div class="formactions"><button type="button" class="primary" data-send>Send it now</button>${gone}</div>`
      : `<h2>You wrote something here without a signal</h2><p>It was kept on this computer ${esc(when(r.at))}. It is not turned in, and your teacher can't see it.</p>${words}<div class="formactions">${w.can_turn_in ? '<button type="button" class="primary" data-edit>Use these words</button>' : ''}${gone}</div>`; wire(); };
  draw();
  if (r.pressed && !r.refused && !shared) { const go = () => { if (!el.isConnected) return window.removeEventListener('online', go); send(false); }; window.addEventListener('online', go); if (navigator.onLine !== false) send(false); }
}

// ---------------------------------------------------------------- a quiz
async function quizPage(x, id) {
  const q = await rpc('my_quiz', { p_assignment: id });
  if (q.open) return takeQuiz(x, id, q, q.open);
  const left = q.tries == null || q.tries > 1000 ? 'As many tries as you like' : `${n1(q.tries, 'try', 'tries')}${q.used ? `, ${q.used} used` : ''}`;
  x.page(`${x.back}<section class="hero"><h1>${esc(q.title)}</h1><p>${q.due_at ? `Due ${esc(when(q.due_at))}` : 'No due date'} · ${n1(q.questions, 'question')}${q.points != null ? ` · ${+q.points} points` : ''}</p></section>
    ${doorCard(q.doors, 'Outside K12 Stack')}<section class="card" data-read>${q.instructions ? richText(q.instructions) : ''}${readButton()}<ul><li>${left}${q.tries > 1 ? `. Your ${q.keep === 'latest' ? 'last' : 'best'} one counts` : ''}.</li>${q.minutes ? `<li>You have ${q.minutes} minutes from when you start. The clock keeps going if you leave, and your answers are turned in when it runs out.</li>` : '<li>There is no time limit.</li>'}<li>Your answers save as you go.</li>${q.read_aloud === false ? '<li>Your teacher turned reading aloud off for this quiz, because it tests reading.</li>' : ''}</ul>
      ${q.may_start ? `<form id="go">${q.needs_code ? '<label>The word your teacher gave you<input name="code" autocomplete="off" required></label>' : ''}<div class="formactions"><button class="primary">${q.used ? 'Try again' : 'Start'}</button></div></form>` : `<p><b>${esc(q.why_not || '')}</b></p>`}</section>
    ${q.grade?.score != null ? `<section class="card"><h2>${Math.round((q.grade.counts ?? q.grade.score) / q.points * 1000) / 10}%, ${+(q.grade.counts ?? q.grade.score)} of ${+q.points}</h2>${+q.grade.late_percent ? `<p>You earned ${+q.grade.score}. You started late, and the district's rule takes ${+q.grade.late_percent}% of the points off.</p>` : ''}${q.grade.feedback ? `<p data-own>${esc(q.grade.feedback)}</p>` : ''}</section>` : ''}
    ${list(q.attempts).map(t => `<section class="card"><h2>Try ${t.number}</h2><p class="small muted">Turned in ${esc(when(t.submitted_at))}${t.ran_out ? ', when time ran out' : ''}${t.score != null ? ` · ${+t.score} of ${+t.possible}` : t.waiting ? ` · ${n1(t.waiting, 'answer')} waiting for your teacher` : ''}</p>${list(t.questions).length ? `<details><summary>See your answers and the key</summary>${t.questions.map((k, i) => questionMarked(k, numbers(t.questions)[i], t.answers?.[k.id])).join('')}</details>` : ''}</section>`).join('')}`);
  const f = $('#go'); bindDoors($('#app')); wireQuestions($('#app'), list(q.attempts).flatMap(t => list(t.questions)));
  f?.addEventListener('submit', async e => { e.preventDefault(); const b = f.querySelector('button'); b.disabled = true;
    try { const r = await rpc('start_quiz', { p_assignment: id, p_code: f.code?.value || null }); takeQuiz(x, id, q, r.attempt); } catch (err) { b.disabled = false; toast(err.message, 'bad'); } });
}
function takeQuiz(x, id, q, t) {
  const qs = list(t.questions), num = numbers(qs); let left = t.seconds_left ?? null, dirty = new Set(), timer = null, tick = null, done = false;
  x.page(`<section class="hero"><h1>${esc(q.title)}</h1></section><div class="qclock"><span>${left != null ? '<b id="left"></b> left' : 'No time limit'}</span><span class="small muted" id="qsave" role="status">Your answers save as you go.</span></div>
    <form id="quiz">${qs.map((k, i) => questionForm(k, num[i], t.answers?.[k.id])).join('')}<p id="empty" class="notice" hidden></p><div class="formactions"><button class="primary">Turn it in</button></div></form>`);
  // Each question can be read aloud, unless the teacher turned it off because the quiz tests reading (0682)
  if (q.read_aloud !== false) $('#quiz').querySelectorAll('.qbox').forEach(b => { b.dataset.read = ''; b.querySelector('.qprompt')?.insertAdjacentHTML('beforebegin', readButton()); });
  const f = $('#quiz'), say = m => { const s = $('#qsave'); if (s) s.textContent = m; }, live = () => f.isConnected && !done;
  const ended = () => { done = true; clearInterval(tick); clearTimeout(timer); };
  const clock = () => { const c = $('#left'); if (c) c.textContent = `${Math.floor(left / 60)}:${String(left % 60).padStart(2, '0')}`; };
  const save = async (leaving = false) => { clearTimeout(timer); if (done || !(leaving || f.isConnected)) return; const all = readAnswers(f, qs), send = Object.fromEntries([...dirty].map(k => [k, all[k] ?? null])); dirty = new Set();
    try { const r = await rpc('save_quiz_answers', { p_attempt: t.id, p_answers: send }); if (r.seconds_left != null) { left = r.seconds_left; clock(); } say(`Saved ${new Date().toLocaleTimeString('en-US', { timeZone: zone.tz, hour: 'numeric', minute: '2-digit' })}`); }
    catch (e) { if (/turned in/i.test(e.message)) { ended(); toast(e.message); return quizPage(x, id); } Object.keys(send).forEach(k => dirty.add(k)); say('Not saved. Check your connection. We will keep trying.'); timer = setTimeout(save, 5000); } };
  const hand = async () => { if (done) return; const all = readAnswers(f, qs); ended(); f.querySelector('button.primary').disabled = true;
    try { const r = await rpc('hand_in_quiz', { p_attempt: t.id, p_answers: Object.fromEntries(qs.map(k => [k.id, all[k.id] ?? null])) });
      toast(r.ran_out ? 'Time is up. Your answers are turned in.' : `Turned in. Receipt ${r.receipt}`, 'ok'); quizPage(x, id); }
    catch (e) { done = false; f.querySelector('button.primary').disabled = false; toast(`${e.message} Your answers are still here. Try again.`, 'bad'); start(); } };
  const start = () => { if (left == null) return; clock(); tick = setInterval(() => { if (!f.isConnected) return ended(); left = Math.max(0, left - 1); clock(); if (left === 300) say('Five minutes left'); if (left === 0) hand(); }, 1000); };
  wireQuestions(f, qs, k => { dirty.add(k); clearTimeout(timer); timer = setTimeout(save, 1200); }); start(); if (left != null) save();
  onLeave(f, () => { if (dirty.size) save(true); });
  // Enter in a box is not turning it in
  f.addEventListener('keydown', e => { if (e.key === 'Enter' && e.target.matches('input')) e.preventDefault(); });
  f.addEventListener('submit', e => { e.preventDefault(); const have = readAnswers(f, qs), none = qs.map((k, i) => k.id in have ? null : num[i]).filter(Boolean), box = $('#empty');
    if (none.length && box.hidden) { box.hidden = false; box.textContent = `You haven't answered ${none.length === 1 ? 'question' : 'questions'} ${none.join(', ')}. Press Turn it in again if you are done.`; return; } hand(); });
}

// ---------------------------------------------------------------- the class page
const dueWord = w => w.due_at ? `Due ${when(w.due_at)}` : 'No due date';
function pageBody(p, link) {
  // Marking a page done is the student's own word
  const doneButton = i => p.viewer === 'student' ? `<button type="button" class="ghost sm" data-done="${esc(i.id)}" data-was="${i.done ? 1 : ''}" aria-pressed="${!!i.done}">${i.done ? 'Done' : 'Mark as done'}</button>` : i.done ? pill('Done', 'ok') : '';
  const item = i => i.waits ? `<li class="waits"><div class="what"><h3>${esc(i.title)}</h3><p class="small muted">${esc(i.waits.reason)}</p></div>${stateWord('not_open')}</li>` : i.kind === 'heading' ? `<li><h3>${esc(i.title)}</h3></li>` : i.kind === 'work' ? `<li><div class="what"><h3>${link(i.work, i.title)}</h3><p class="small muted">${i.work?.kind === 'quiz' ? 'Quiz' : 'Work'} · ${esc(dueWord(i.work || {}))}</p></div>${i.work?.state ? stateWord(i.work.state) : ''}</li>`
    : i.kind === 'material' ? `<li><div class="what"><h3>${esc(i.title)}</h3>${i.material?.summary ? `<p>${esc(i.material.summary)}</p>` : ''}${linkList(i.material?.links)}</div>${doneButton(i)}</li>`
    : `<li><details class="what"><summary><b>${esc(i.title)}</b> <span class="small muted">${esc(plainWords(i.body, 90))}</span></summary><div data-read>${i.body ? readButton() : ''}${richText(i.body, 3)}</div>${fileList(i.files)}${linkList(i.links)}</details>${doneButton(i)}</li>${doorRows(i.doors)}`;
  const items = xs => `<ul class="uitems">${list(xs).map(item).join('')}</ul>`;
  return `${doorCard(p.doors)}<section class="card"><h2>Updates</h2>${list(p.updates).length ? `<div class="updates">${p.updates.map(u => `<div class="update ${u.pinned ? 'pinned' : ''}" data-read><p class="small muted">${u.pinned ? '<b>Pinned</b> · ' : ''}${esc(u.by)} · ${esc(day(u.at))}</p>${richText(u.body)}${readButton()}${fileList(u.files)}${linkList(u.links)}</div>`).join('')}</div>` : '<p class="muted">No updates yet.</p>'}</section>
    ${p.class.intro ? `<section class="card" data-read>${richText(p.class.intro)}${readButton()}</section>` : ''}${list(p.top).length ? `<section class="card">${items(p.top)}</section>` : ''}
    ${list(p.units).map(u => `<section class="unit"><h2>${esc(u.title)}</h2>${u.summary ? `<p class="muted">${esc(u.summary)}</p>` : ''}${u.waits ? `<p class="notice">${esc(u.waits.reason)}</p>` : ''}${list(u.items).length ? items(u.items) : '<p class="small muted">Nothing here yet.</p>'}</section>`).join('')}
    ${list(p.other_work).length ? `<section class="card"><h2>Other work</h2><ul class="uitems">${p.other_work.map(w => `<li><div class="what"><h3>${link(w, w.title)}</h3><p class="small muted">${esc(dueWord(w))}</p></div>${w.state ? stateWord(w.state) : ''}</li>`).join('')}</ul></section>` : ''}${p.opened_said ? `<p class="small muted">${esc(p.opened_said)}</p>` : ''}`;
}
const pageFiles = p => [...list(p.updates), ...list(p.top), ...list(p.units).flatMap(u => list(u.items))].flatMap(i => list(i.files));
async function classPage(x, id) {
  const p = await rpc('class_page', { p_class: id });
  x.page(`${x.back}<section class="hero"><h1>${esc(p.class.name)}</h1><p>${esc(p.class.teacher || '')}</p></section>${pageBody(p, (w, t) => `<a href="${esc(x.home)}/${w?.kind === 'quiz' ? 'quiz' : 'work'}/${esc(w?.id)}">${esc(t)}</a>`)}`);
  bindFiles($('#app'), pageFiles(p)); bindDoors($('#app'));
  $('#app').querySelectorAll('[data-done]').forEach(b => b.addEventListener('click', async () => { b.disabled = true;
    try { await rpc('mark_item_done', { p_item: b.dataset.done, p_done: !b.dataset.was }); await classPage(x, id); document.querySelector(`[data-done="${CSS.escape(b.dataset.done)}"]`)?.focus(); } catch (e) { b.disabled = false; toast(e.message, 'bad'); } }));
}

// ---------------------------------------------------------------- what a family opens, in a dialog
export async function familyWork(student, id) {
  const w = await rpc('family_work_detail', { p_student: student, p_assignment: id }), a = w.assignment, s = w.work || {};
  openDialog(a.title, `<p class="small muted">${esc(a.class_name)} · ${a.due_at ? `Due ${esc(when(a.due_at))}` : 'No due date'} ${stateWord(w.state)}</p>${w.group?.id ? `<p class="small">Done in a group with ${n1(+w.group.others, 'other student')}.${s.submitted_at && w.group.turned_in_by ? ` Turned in by ${esc(w.group.turned_in_by)}.` : ''}</p>` : ''}${s.returned_note ? `<div class="notice"><b>The teacher sent this back:</b> <span data-own>${esc(s.returned_note)}</span></div>` : ''}<section class="card" data-read><h2>What to do</h2>${readButton()}${asked(w)}</section>${studentCopy(w)}${result(w)}${handedIn(w)}`, d => drawPages(d, w));
}
export async function familyClass(student, id) {
  const p = await rpc('family_class_page', { p_student: student, p_class: id });
  openDialog(p.class.name, `<p class="small muted">${esc(p.class.teacher || '')}</p>${pageBody(p, (w, t) => `<button type="button" class="linkbtn" data-fw="${esc(w?.id)}">${esc(t)}</button>`)}${p.page_shared === false ? '<p class="small muted">The teacher shares updates here. The rest of the class page is for students.</p>' : ''}`, d => {
    bindFiles(d, pageFiles(p)); d.querySelectorAll('[data-fw]').forEach(b => b.addEventListener('click', () => familyWork(student, b.dataset.fw).catch(e => toast(e.message, 'bad')))); });
}
