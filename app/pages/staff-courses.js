// Courses for staff (0409; docs/work-orders/2026-12-23-staff-courses.md). Human Resources writes a short course on Staff
// courses; everyone takes theirs on My courses. The server marks each question and keeps the right answers until one is
// answered. The iPhone app has the same two screens (StaffCoursesViews.swift).
import '../class-style.js';
import { main, esc, rpc, act, pill, table, head, card, kpis, day, bind, openDialog, toast, opts, problem } from '../ui.js';
import { outLink } from '../parts.js';
import { richText } from '../rich-text.js';

const list = v => Array.isArray(v) ? v : [];
const strip = s => String(s || '').replace(/ \((demo|synthetic)\)/g, '');
const at = n => location.hash.split('/')[2 + n] || '';
const n1 = (n, one, many = one + 's') => `${n} ${n === 1 ? one : many}`;
const MINE = '#/campus/my-courses', ALL = '#/hr/staff-courses';
const get = async (title, ask) => { let r; try { r = await ask(); } catch (e) { main().innerHTML = head(title) + problem(e); return null; }
  if (r?.allowed !== false) return r; main().innerHTML = head(title) + `<div class="notice">${esc(r.reason)}</div>`; return null; };
const link = u => u ? `<p>${outLink(u, 'Open the link')}</p>` : '';

// ---------------------------------------------------------------- taking them
export async function myCoursesPage() {
  if (at(1)) return take(at(1));
  const r = await get('My courses', () => rpc('my_staff_courses')); if (!r) return;
  const all = list(r.courses), due = all.filter(c => c.required && c.status !== 'Finished');
  const cols = [{ h: 'Course', html: c => `<a href="${MINE}/${esc(c.id)}"><b>${esc(strip(c.title))}</b></a><div class="small muted">${[c.minutes ? `About ${c.minutes} minutes` : '', c.about].filter(Boolean).map(esc).join(' · ')}</div>` },
    { h: 'Due', html: c => !c.required ? '<span class="muted">Not required</span>' : c.due ? `${day(c.due)}${c.due_status === 'Overdue' ? ' ' + pill('Overdue', 'bad') : ''}` : '' },
    { h: 'Status', html: c => c.status === 'Finished' ? pill(c.finished_on ? `Finished ${day(c.finished_on)}` : 'Done this year', 'ok') : c.status === 'Started' ? pill(`${c.done} of ${c.steps} done`, 'warn') : 'Not started' }];
  main().innerHTML = head('My courses', due.length ? `${n1(due.length, 'required course')} to finish. You can stop part way and come back.` : 'Nothing required is waiting for you.') +
    (all.length ? table(all, cols, { search: all.length > 12 }) : card('', '<p>There are no courses to take right now.</p>'));
}
async function take(id) {
  const r = await get('My courses', () => rpc('staff_course', { p_id: id })); if (r) show(r);
}
function show(c) {
  const steps = list(c.steps), working = c.started && !c.finished, i = working ? steps.findIndex(s => !s.done) : -1, done = steps.filter(s => s.done).length;
  const box = (s, n) => {
    const now = n === i;
    if (s.kind === 'read') return `<section class="qbox" ${now ? 'id="now"' : ''}><h2 class="qh">${n + 1}. ${esc(s.title)}</h2>${s.body ? richText(s.body) : ''}${link(s.link)}${now ? `<p class="formactions"><button class="primary" data-read="${esc(s.id)}">I've read this</button></p>` : ''}</section>`;
    if (now) return `<form class="qbox" id="now" data-answer="${esc(s.id)}"><fieldset><legend><b>${n + 1}. ${esc(s.title)}</b></legend>${list(s.choices).map((t, k) => `<label class="qopt"><input type="radio" name="a" value="${k + 1}" required><span>${esc(t)}</span></label>`).join('')}</fieldset>
      <p class="formactions"><button class="primary">Answer</button></p></form>`;
    return `<section class="qbox"><h2 class="qh">${n + 1}. ${esc(s.title)}</h2><p>${pill(s.right ? 'Right' : 'Not right', s.right ? 'ok' : 'bad')} You answered: ${esc(list(s.choices)[s.chose - 1] || '')}</p>${s.right ? '' : `<p>The right answer: <b>${esc(list(s.choices)[s.answer - 1] || '')}</b></p>`}${s.why ? `<p class="small muted">${esc(s.why)}</p>` : ''}</section>`;
  };
  const top = c.finished ? `<div class="${c.passed ? 'notice ok' : 'alertbar high'}" id="said" role="status">${c.passed ? `Finished ${day(c.finished_at)}, with ${c.score}%.` : `You got ${c.score}%, and this course needs ${c.pass_mark}%. Look over what you missed, then take it again.`}</div>` : '';
  main().innerHTML = head(strip(c.title), `<a href="${MINE}">My courses</a> · ${n1(steps.length, 'step')}${c.minutes ? ` · about ${c.minutes} minutes` : ''}${working ? ` · ${done} done` : ''}`, working && i >= 0 ? '' : `<button class="${c.finished && c.passed ? 'ghost' : 'primary'}" id="go">${working ? 'Finish' : c.started ? 'Take it again' : 'Start'}</button>`) + top +
    (c.started ? steps.filter((s, n) => s.done || n === i).map(s => box(s, steps.indexOf(s))).join('') : card('', `<p>${esc(c.about || 'Read each page and answer each question.')}</p>${steps.some(s => s.kind === 'check') ? `<p class="small muted">Your first answer to each question counts. You need ${c.pass_mark}%.</p>` : ''}`));
  const run = async ask => { try { const x = await ask(); if (x.allowed === false) return toast(x.reason, 'bad'); show(x); const el = document.querySelector(x.finished ? '#said' : '#now'); if (el) { el.tabIndex = -1; el.focus({ preventScroll: true }); el.scrollIntoView({ block: x.finished ? 'center' : 'nearest' }); } } catch (e) { toast(e.message, 'bad'); } };
  bind('#go', 'click', () => run(() => rpc('start_staff_course', { p_id: c.id })));
  bind('[data-read]', 'click', (e, b) => run(() => rpc('do_course_step', { p_id: c.id, p_step: b.dataset.read, p_choice: null })));
  bind('[data-answer]', 'submit', (e, f) => run(() => rpc('do_course_step', { p_id: c.id, p_step: f.dataset.answer, p_choice: +f.a.value })));
}

// ---------------------------------------------------------------- Human Resources
export async function staffCoursesPage() {
  if (at(1) === 'new' || at(2) === 'edit') return edit(at(1) === 'new' ? null : at(1));
  const r = await get('Staff courses', () => rpc('staff_courses_overview')); if (!r) return;
  const all = list(r.courses), tone = { Open: 'ok', Draft: 'warn', Closed: '' };
  main().innerHTML = head('Staff courses', 'Short courses your own staff take here. Finishing one counts for the required training you tie it to.', r.can_edit ? '<button class="primary" id="new">New course</button>' : '') +
    (all.length ? kpis([{ label: 'Open courses', value: all.filter(c => c.status === 'Open').length }, { label: 'People partway', value: all.reduce((a, c) => a + c.taking, 0) }, { label: 'Finished', value: all.reduce((a, c) => a + c.finished, 0) }]) +
      table(all, [{ h: 'Course', html: c => `${r.can_edit ? `<a href="${ALL}/${esc(c.id)}/edit"><b>${esc(strip(c.title))}</b></a>` : `<b>${esc(strip(c.title))}</b>`}<div class="small muted">${n1(c.pages, 'page')}, ${n1(c.questions, 'question')}${c.minutes ? `, about ${c.minutes} minutes` : ''}</div>` },
        { h: 'Counts for', v: c => c.requirement || 'Nothing required' }, { h: 'Status', html: c => pill(c.status, tone[c.status]) },
        { h: 'Finished', num: true, html: c => `<button class="linkbtn" data-people="${esc(c.id)}" aria-label="Who has taken ${esc(strip(c.title))}">${c.finished}${c.taking ? ` <span class="small muted">(${c.taking} partway)</span>` : ''}</button>` },
        { h: '', html: c => r.can_edit ? `<button class="ghost sm" data-status="${esc(c.id)}|${c.status === 'Open' ? 'Closed' : 'Open'}">${c.status === 'Open' ? 'Close' : 'Open to staff'}</button>` : '' }], { search: all.length > 12 }) : card('', '<p>No courses yet.</p>')) +
    '<p class="small muted">Where the law names who must provide or approve a training, leave the course untied and record that provider\'s certificate instead, on <a href="#/hr/required-training">Required training</a>.</p>';
  bind('#new', 'click', () => { location.hash = `${ALL}/new`; });
  bind('[data-status]', 'click', async (e, b) => { const [p_id, p_status] = b.dataset.status.split('|'); act('set_staff_course_status', { p_id, p_status }, p_status === 'Open' ? 'Open to staff' : 'Closed'); });
  bind('[data-people]', 'click', (e, b) => people(b.dataset.people));
}
async function people(id, find = '') {
  let x; try { x = await rpc('staff_course_people', { p_id: id, p_find: find || null }); } catch (err) { return toast(err.message, 'bad'); }
  const all = list(x.people);
  openDialog(strip(x.title), (x.not_started ? `<p>${n1(x.not_started, 'person', 'people')} still ${x.not_started === 1 ? 'has' : 'have'} to start it.</p>` : '') + (x.total > 12 || find ? `<form class="row" id="pf"><label>Find a person<input name="q" type="search" value="${esc(find)}"></label><button class="ghost">Find</button></form>` : '') +
    table(all, [{ h: 'Name', html: p => `${esc(strip(p.name))}<div class="small muted">${esc(p.title || '')}</div>` }, { h: 'Status', html: p => pill(p.status, p.status === 'Finished' ? 'ok' : p.status === 'Taking it' ? 'warn' : p.status === 'Not started' ? '' : 'bad') }, { h: 'On', v: p => p.on ? day(p.on) : '' },
      { h: 'Score', num: true, v: p => p.score == null ? '' : `${p.score}%` }, { h: 'Tries', num: true, v: p => p.tries || '' }], { empty: find ? 'Nobody by that name has started it.' : 'Nobody has started it yet.', search: false }) +
    (x.total > all.length ? `<p class="small muted">The first ${all.length} of ${x.total}, with whoever still has to finish at the top. Find a person by name above.</p>` : ''),
    d => d.querySelector('#pf')?.addEventListener('submit', e => { e.preventDefault(); people(id, e.target.q.value.trim()); }));
}
async function edit(id) {
  const o = await get('Staff courses', () => rpc('staff_courses_overview')); if (!o) return;
  const c = id ? await get('Staff courses', () => rpc('staff_course_edit', { p_id: id })) : { title: '', pass_mark: 80, steps: [] }; if (!c) return;
  const steps = list(c.steps).map(s => ({ ...s }));
  main().innerHTML = head(id ? strip(c.title) : 'New course', `<a href="${ALL}">Staff courses</a>`) + `<form id="cf"><div class="card grid2">
      <label class="full">Title<input name="title" maxlength="200" required value="${esc(c.title)}"></label><label class="full">What it covers<input name="about" maxlength="600" value="${esc(c.about || '')}"></label>
      <label>Finishing it counts for<select name="requirement"><option value="">Nothing required</option>${opts(list(o.requirements), c.requirement, x => x.name, x => x.id)}</select></label>
      <label>About how many minutes<input type="number" name="minutes" min="1" max="600" value="${c.minutes ?? ''}"></label><label>Percent needed to pass<input type="number" name="pass_mark" min="0" max="100" required value="${c.pass_mark}"></label></div>
    <div id="steps"></div><p class="gatherbar"><button type="button" class="ghost" data-add="read">Add a page</button><button type="button" class="ghost" data-add="check">Add a question</button></p><p class="formactions"><button class="primary">Save</button></p></form>`;
  const box = document.querySelector('#steps'), form = document.querySelector('#cf');
  const read = () => box.querySelectorAll('[data-i]').forEach(el => { const s = steps[+el.dataset.i], v = k => el.querySelector(`[data-f="${k}"]`)?.value ?? ''; s.title = v('title');
    if (s.kind === 'read') { s.body = v('body'); s.link = v('link'); } else { s.choices = [...el.querySelectorAll('[data-c]')].map(x => x.value); s.answer = +(el.querySelector('input[type=radio]:checked')?.value || 0); s.why = v('why'); } });
  const draw = () => { box.innerHTML = steps.map((s, i) => { const what = s.kind === 'read' ? 'Page' : 'Question', ch = [...list(s.choices), '', '', '', ''].slice(0, Math.max(4, list(s.choices).length));
    return `<section class="qedit" data-i="${i}"><div class="cardhead"><b>${i + 1}. ${what}</b><div class="gatherbar">${i ? `<button type="button" class="ghost sm" data-move="${i}|-1" aria-label="Move ${what.toLowerCase()} ${i + 1} up">Up</button>` : ''}${i < steps.length - 1 ? `<button type="button" class="ghost sm" data-move="${i}|1" aria-label="Move ${what.toLowerCase()} ${i + 1} down">Down</button>` : ''}<button type="button" class="linkbtn small" data-gone="${i}" aria-label="Remove ${what.toLowerCase()} ${i + 1}">Remove</button></div></div>
      <label>${s.kind === 'read' ? 'Heading' : 'Question'}<input data-f="title" value="${esc(s.title || '')}"></label>` + (s.kind === 'read' ? `<label>What it says<textarea data-f="body" rows="6">${esc(s.body || '')}</textarea></label><label>A link, such as a video<input data-f="link" type="url" value="${esc(s.link || '')}"></label>`
      : `<p class="small muted">Mark the right one. Leave any you don't need empty.</p>${ch.map((t, k) => `<div class="row"><input type="radio" name="r${i}" value="${k + 1}" aria-label="Choice ${k + 1} is right" ${s.answer === k + 1 ? 'checked' : ''}><input type="text" data-c aria-label="Choice ${k + 1}" placeholder="Choice ${k + 1}" value="${esc(t)}"></div>`).join('')}<label>Why (shown after they answer)<input data-f="why" value="${esc(s.why || '')}"></label>`) + '</section>'; }).join('') || '<p class="muted">No pages or questions yet.</p>';
    box.querySelectorAll('[data-move]').forEach(b => b.addEventListener('click', () => { read(); const [i, d] = b.dataset.move.split('|').map(Number); [steps[i], steps[i + d]] = [steps[i + d], steps[i]]; draw(); }));
    box.querySelectorAll('[data-gone]').forEach(b => b.addEventListener('click', () => { read(); steps.splice(+b.dataset.gone, 1); draw(); })); };
  draw();
  bind('[data-add]', 'click', (e, b) => { read(); steps.push({ kind: b.dataset.add }); draw(); box.lastElementChild.querySelector('[data-f="title"]').focus(); });
  form.addEventListener('submit', async e => { e.preventDefault(); read();
    // An empty choice is dropped on the way out, so the marked answer keeps pointing at the same words
    const out = steps.map(s => s.kind === 'read' ? s : { ...s, choices: s.choices.filter(t => t.trim()), answer: s.choices[s.answer - 1]?.trim() ? s.choices.slice(0, s.answer).filter(t => t.trim()).length : 0 });
    const r = await act('save_staff_course', { p_id: id, p: { title: form.title.value, about: form.about.value, requirement: form.requirement.value, minutes: form.minutes.value ? +form.minutes.value : null, pass_mark: +form.pass_mark.value, steps: out, updated_at: c.updated_at } }, id ? 'Saved' : 'Saved as a draft. Open it to staff when it is ready.');
    if (r) location.hash = ALL; });
}
