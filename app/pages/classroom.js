// Teaching and Learning: a page for every class (units, pages, work, updates), grading on the work itself with a rubric,
// and the teacher's rubrics (0400, 0401, 0403). Every write is a server function that checks the person; this file
// only shows and asks. The iPhone app has the same three screens (ClassroomViews.swift).
import { zone, districtIso } from '../today.js';
import '../class-style.js';
import { main, esc, rpc, sel, act, pill, table, head, card, day, when, bind, openDialog, closeDialog, toast, opts, problem } from '../ui.js';
import { unlessRefused } from '../parts.js';
import { richText, plainWords } from '../rich-text.js';
import { fileList, linkList, bindFiles, gather, showPages } from '../class-files.js';
import { doorCard, doorRows, bindDoors } from '../outside.js';
import { inkTools, drawInk, inkOf } from '../work-ink.js';
import { recorder, sendVoice, listenButton, bindListen } from '../voice-note.js';
import { saidLine } from '../work-keep.js';
import { draftRubric, draftFeedback, aiPill, AI_NOTE } from '../ai-draft.js';
import { whoGets, stepDialog, stepNote } from '../class-steps.js';
import { offDays } from '../class-change.js';
import { easyCheck } from '../easy-check.js';
import { groupsDialog, deskGroup, gradeFor, addedBy } from '../class-groups.js';
import { copiesDialog, deskCopy, comeBack } from '../class-copies.js';

const list = v => Array.isArray(v) ? v : [];
const strip = s => String(s || '').replace(/ \((demo|synthetic)\)/g, '');
const at = n => (location.hash.split('?')[0].split('/')[2 + n]) || '';            // #/learning/screen/<1>/<2>
const n1 = (n, one, many = one + 's') => `${n} ${n === 1 ? one : many}`;
const dueLine = d => d ? `Due ${when(d)}` : 'No due date';
const words = { graded: 'Graded', excused: 'Excused', missing: 'Missing', submitted: 'Turned in', submitted_late: 'Turned in late', returned: 'Sent back', not_graded: 'Not graded yet', draft: 'Started', not_started: 'Not started', not_open: 'Not open yet' };
const tone = { missing: 'bad', submitted: 'warn', submitted_late: 'warn', not_graded: 'warn', graded: 'ok' };
const guard = async (title, work) => { try { return await work(); } catch (e) { main().innerHTML = head(title) + problem(e); return null; } };
let seen = null, asStudent = false;                                // the class page last open

/** A form in a dialog whose parts are written out here (uploads, lists that grow). save() answers false to stay open. */
export function dialogForm(title, body, label, save, ready = () => {}) {
  openDialog(title, `<form id="cform" class="grid2">${body}<div class="full formactions"><button type="button" class="ghost" data-cancel>Cancel</button><button class="primary">${esc(label)}</button></div></form>`, d => {
    const f = d.querySelector('#cform');
    f.querySelector('[data-cancel]').addEventListener('click', closeDialog);
    f.addEventListener('submit', async e => { e.preventDefault(); const b = f.querySelector('button.primary'); b.disabled = true; try { await save(f); } finally { b.disabled = false; } });
    ready(f);
  });
}
const MARKS = '<small>A line that starts with # is a heading, - is a list, **two stars** make words bold, and [words](https://address) is a link.</small>';

// ---------------------------------------------------------------- Course pages
async function coursePages() {
  // Master courses (0681) opens one class's page: ?ref=<class>
  const ref = new URLSearchParams(location.hash.split('?')[1] || '').get('ref'); if (ref && /^[0-9a-f-]{36}$/.test(ref)) return location.replace(`#/learning/course-pages/${ref}`);
  const mine = await guard('Course pages', () => rpc('my_classes')); if (!mine) return;
  const all = [...list(mine.teaching), ...list(mine.campus).filter(c => !list(mine.teaching).some(t => t.id === c.id))];
  if (!all.length) { main().innerHTML = head('Course pages', 'You don\'t have a class this term.'); return; }
  const id = all.some(c => c.id === at(1)) ? at(1) : all.some(c => c.id === seen) ? seen : all[0].id; seen = id;
  const p = await guard('Course pages', () => rpc('class_page', { p_class: id })); if (!p) return;
  const teacher = p.viewer === 'teacher', edit = teacher && !asStudent, master = !!p.class.master;
  const files = [];
  const item = (i, k, of) => { if (asStudent && !i.open && !(i.work && i.work.status !== 'draft')) return '';
    files.push(...list(i.files));
    const w = i.work, open = w ? w.status !== 'draft' : i.open;
    const tools = edit ? `<div class="tools">${k > 0 ? `<button class="ghost sm" data-move="${esc(i.id)}|-1" aria-label="Move ${esc(i.title)} up">Up</button>` : ''}${k < of - 1 ? `<button class="ghost sm" data-move="${esc(i.id)}|1" aria-label="Move ${esc(i.title)} down">Down</button>` : ''}
      ${w ? (w.kind === 'quiz' ? '' : `<button class="ghost sm" data-change="${esc(w.id)}" aria-label="Change ${esc(i.title)}">Change</button>`) + (master ? '' : `<button class="ghost sm" data-who="${esc(w.id)}" aria-label="Who gets ${esc(i.title)}">Who gets it</button>`) : `<button class="ghost sm" data-edit="${esc(i.id)}">Edit</button>`}${i.kind === 'heading' ? '' : `<button class="ghost sm" data-step="${esc(i.id)}" aria-label="What ${esc(i.title)} waits for">Opens after</button>`}<button class="ghost sm" data-off="${esc(i.id)}" aria-label="Take ${esc(i.title)} off the page">Take off</button></div>` : '';
    const body = i.kind === 'heading' ? `<h3>${esc(i.title)}</h3>`
      : i.kind === 'work' ? `<h3>${teacher ? `<a href="#/learning/${w?.kind === 'quiz' ? 'quizzes' : 'grade-work'}/${esc(w?.id)}">${esc(i.title)}</a>` : esc(i.title)}</h3><p class="small muted">${w?.kind === 'quiz' ? 'Quiz' : 'Work'} · ${dueLine(w?.due_at)}${w?.points != null ? ` · ${+w.points} points` : ''}</p>`
      : i.kind === 'material' ? `<h3>${esc(i.title)}</h3><p class="small muted">From the library</p>${i.material?.summary ? `<p>${esc(i.material.summary)}</p>` : ''}${linkList(i.material?.links)}`
      : `<details><summary><b>${esc(i.title)}</b> <span class="small muted">${esc(plainWords(i.body, 90))}</span></summary>${richText(i.body, 3)}${fileList(i.files)}${linkList(i.links)}</details>`;
    return `<li><div class="what">${body}${stepNote(i.after)}${teacher && list(i.doors).length ? `<ul class="uitems">${doorRows(i.doors)}</ul>` : ''}</div>${teacher && w?.only_some ? pill('Some students') : ''}${teacher && !asStudent && !open ? pill(later(i.publish_at) ? `Opens ${day(i.publish_at)}` : w ? 'Draft' : 'Hidden') : ''}${tools}</li>`; };
  const items = xs => list(xs).length ? `<ul class="uitems">${list(xs).map((x, k, a) => item(x, k, a.length)).join('')}</ul>` : `<p class="small muted">Nothing in it yet.</p>`;
  const units = list(p.units).filter(u => !asStudent || u.open);
  const loose = list(p.other_work).filter(w => !asStudent || w.status !== 'draft');
  list(p.updates).forEach(u => files.push(...list(u.files)));
  main().innerHTML = head(strip(p.class.name), `${esc(strip(p.class.campus))} · ${esc(strip(p.class.teacher))}${teacher ? '' : ' · <b>read-only, logged</b>'}`,
      `${all.length > 1 ? `<select id="pick" aria-label="Class">${opts(all, id, c => strip(c.name), c => c.id)}</select>` : ''}${teacher ? `<button class="ghost" id="as">${asStudent ? 'Back to editing' : 'See it as a student'}</button>` : ''}${edit ? '<button class="ghost" id="bring">Bring in a course</button><button class="ghost" id="setup">Page settings</button>' : ''}${edit && !master ? '<button class="primary" id="upd">Post an update</button>' : ''}`) +
    (master ? `<div class="notice ok">This is a master course. What is on this page goes to the classes that follow it when you press Send the changes in <a href="#/learning/master-courses?ref=${esc(id)}">Master courses</a>. Hidden or posted here makes no difference: it always arrives as a draft.</div>` : '') +
    (asStudent ? '<div class="notice ok">This is what your students see.</div>' : '') +
    (master ? '' : card('Updates', list(p.updates).length ? `<div class="updates">${list(p.updates).map(u => `<div class="update ${u.pinned ? 'pinned' : ''}"><p class="small muted">${u.pinned ? '<b>Pinned</b> · ' : ''}${esc(strip(u.by))} · ${esc(when(u.at))}${edit ? ` · <button class="linkbtn small" data-down-upd="${esc(u.id)}">Take down</button>` : ''}</p>${richText(u.body)}${fileList(u.files)}${linkList(u.links)}</div>`).join('')}</div>`
      : '<p class="muted">No updates yet. Students and families see what you post here.</p>')) +
    (teacher ? doorCard(p.doors) : '') + (p.class.intro ? card('', richText(p.class.intro, 2)) : '') +
    (list(p.top).length ? card('', items(p.top)) : '') +
    (edit ? '<p class="gatherbar"><button class="ghost" id="addunit">Add a unit</button><button class="ghost" id="additem">Add to the page</button></p>' : '') +
    units.map((u, k) => `<section class="unit ${u.open ? '' : 'closed'}"><div class="cardhead"><h2>${esc(u.title)}</h2>${edit ? `<div class="gatherbar">${u.open ? '' : pill(later(u.publish_at) ? `Opens ${day(u.publish_at)}` : 'Hidden from students')}
        ${k > 0 ? `<button class="ghost sm" data-umove="${esc(u.id)}|-1" aria-label="Move ${esc(u.title)} up">Up</button>` : ''}${k < units.length - 1 ? `<button class="ghost sm" data-umove="${esc(u.id)}|1" aria-label="Move ${esc(u.title)} down">Down</button>` : ''}
        <button class="ghost sm" data-uadd="${esc(u.id)}">Add</button><button class="ghost sm" data-uedit="${esc(u.id)}">Edit</button><button class="ghost sm" data-ustep="${esc(u.id)}" aria-label="What ${esc(u.title)} waits for">Opens after</button>${u.open && !list(u.items).some(i => i.kind === 'work' ? i.work?.status === 'draft' : !i.open) || master ? '' : `<button class="primary sm" data-upost="${esc(u.id)}">Post it</button>`}</div>` : ''}</div>
      ${u.summary ? `<p class="muted">${esc(u.summary)}</p>` : ''}${stepNote(u.after)}${items(u.items)}</section>`).join('') +
    (loose.length ? card('Work not in a unit', `<ul class="uitems">${loose.map(w => `<li><div class="what"><h3>${teacher ? `<a href="#/learning/${w.kind === 'quiz' ? 'quizzes' : 'grade-work'}/${esc(w.id)}">${esc(w.title)}</a>` : esc(w.title)}</h3><p class="small muted">${w.kind === 'quiz' ? 'Quiz' : 'Work'} · ${dueLine(w.due_at)}</p></div>${w.status === 'draft' ? pill('Draft') : ''}${edit && units.length ? `<button class="ghost sm" data-place="${esc(w.id)}">Put it in a unit</button>` : ''}</li>`).join('')}</ul>`) : '') +
    (master ? '' : `<p class="small muted">${p.class.family_page ? 'Families can read this page and the updates.' : 'Families see the updates. The page itself is for students until you share it in Page settings.'}</p>`);
  bindFiles(main(), files);
  bind('#pick', 'change', (e, s) => { asStudent = false; location.hash = `#/learning/course-pages/${s.value}`; });
  bind('#as', 'click', () => { asStudent = !asStudent; coursePages(); });
  if (!edit) return;
  const every = [...list(p.top), ...list(p.units).flatMap(u => list(u.items))], find = x => every.find(i => i.id === x);
  bind('#upd', 'click', () => postUpdate(p.class, list(mine.teaching).filter(t => !t.master)));
  bind('#setup', 'click', () => pageSettings(p.class)); bindDoors(main());
  bind('#bring', 'click', () => bringCourse(p.class));
  bind('#addunit', 'click', () => unitForm(p.class));
  bind('#additem', 'click', () => itemForm(p, null, units.at(0)?.id || ''));
  bind('[data-uadd]', 'click', (e, b) => itemForm(p, null, b.dataset.uadd));
  bind('[data-uedit]', 'click', (e, b) => unitForm(p.class, p.units.find(u => u.id === b.dataset.uedit)));
  bind('[data-who]', 'click', (e, b) => { const w = every.find(i => i.work?.id === b.dataset.who).work; whoGets({ id: w.id, title: every.find(i => i.work === w).title, class: id }); });
  bind('[data-change]', 'click', async (e, b) => (await import('../class-change.js')).changeWork(b.dataset.change));
  bind('[data-step]', 'click', (e, b) => stepDialog(p, { item: find(b.dataset.step) })); bind('[data-ustep]', 'click', (e, b) => stepDialog(p, { unit: p.units.find(u => u.id === b.dataset.ustep) }));
  bind('[data-upost]', 'click', (e, b) => postUnit(p.units.find(u => u.id === b.dataset.upost)));
  bind('[data-edit]', 'click', (e, b) => itemForm(p, find(b.dataset.edit)));
  bind('[data-place]', 'click', (e, b) => { const w = loose.find(x => x.id === b.dataset.place);
    dialogForm(`Put ${w.title} in a unit`, `<label class="full">Unit<select name="u">${opts(p.units, '', u => u.title, u => u.id)}</select></label>`, 'Put it there', f => act('save_class_item', { p_class: id, p_kind: 'work', p_title: w.title, p_unit: f.u.value, p_assignment: w.id, p_published: true }, 'On the page')); });
  bind('[data-off]', 'click', (e, b) => { const i = find(b.dataset.off);
    dialogForm(`Take ${i.title} off the page?`, `<p class="full">${i.kind === 'work' ? 'The assignment, the work turned in and the grades stay in the gradebook.' : i.kind === 'material' ? 'It stays in the library.' : 'Its words are deleted. A file it holds is kept.'}</p>`, 'Take it off', () => act('remove_class_item', { p_id: i.id }, 'Off the page')); });
  bind('[data-down-upd]', 'click', (e, b) => act('remove_class_update', { p_id: b.dataset.downUpd }, 'Taken down'));
  const shift = (xs, x, by) => { const o = [...xs], i = o.indexOf(x), j = i + +by; if (i < 0 || j < 0 || j >= o.length) return null; [o[i], o[j]] = [o[j], o[i]]; return o; };
  bind('[data-umove]', 'click', (e, b) => { const [u, by] = b.dataset.umove.split('|'), o = shift(p.units.map(x => x.id), u, by); if (o) act('arrange_class_page', { p_class: id, p_units: o }, 'Moved'); });
  bind('[data-move]', 'click', (e, b) => { const [x, by] = b.dataset.move.split('|'), i = find(x), group = i.unit ? p.units.find(u => u.id === i.unit).items : p.top, o = shift(group.map(y => y.id), x, by);
    if (o) act('arrange_class_page', { p_class: id, p_items: o.map(y => ({ id: y, unit: i.unit || null })) }, 'Moved'); });
}

const later = at => !!at && new Date(at) > new Date();
const openChoice = (i, what) => `<label>Who sees it<select name="open"><option value="no" ${i && !i.published ? 'selected' : ''}>Hidden for now</option><option value="yes" ${!i || (i.published && !later(i.publish_at)) ? 'selected' : ''}>Students see ${what} now</option><option value="on" ${i?.published && later(i.publish_at) ? 'selected' : ''}>Open it on a date</option></select></label>
  <label>Opens on<input type="date" name="on" value="${later(i?.publish_at) ? esc(new Date(i.publish_at).toLocaleDateString('en-CA', { timeZone: zone.tz })) : ''}"></label>`;
const openArgs = f => ({ p_published: f.open.value !== 'no', p_publish_at: f.open.value === 'on' && f.on.value ? districtIso(f.on.value + 'T06:00:00') : null });
const dated = f => f.open.value !== 'on' || f.on.value || (toast('Choose the day it opens.', 'bad'), false);

function unitForm(c, u) {
  dialogForm(u ? 'Edit the unit' : 'Add a unit', `<label class="full">Title<input name="t" required maxlength="200" value="${esc(u?.title || '')}"></label><label class="full">What it is about<textarea name="s" rows="2">${esc(u?.summary || '')}</textarea></label>${openChoice(u, 'the unit')}
    ${u ? '<p class="full"><button type="button" class="linkbtn bad" data-gone>Remove this unit</button></p>' : ''}`, 'Save', f => dated(f) && act('save_unit', { p_class: c.id, p_title: f.t.value, p_summary: f.s.value || null, ...openArgs(f), p_id: u?.id || null }, 'Saved'),
  f => f.querySelector('[data-gone]')?.addEventListener('click', () => dialogForm(`Remove ${u.title}?`, `<p class="full">Its ${n1(list(u.items).length, 'item')} come off the page and its pages are deleted. Assignments, work and grades stay in the gradebook.</p>`, 'Remove it', () => act('remove_unit', { p_id: u.id }, 'Removed'))));
}
function postUnit(u) {
  const drafts = list(u.items).filter(i => i.kind === 'work' && i.work?.status === 'draft');
  dialogForm(`Post ${u.title}`, `<p class="full">Students see the unit and its pages now.</p>${drafts.length ? `<label class="check full"><input type="checkbox" name="w"> Also post its ${n1(drafts.length, 'draft assignment')}: ${esc(drafts.map(d => d.title).join(', '))}</label>` : ''}`, 'Post it',
    f => act('post_unit', { p_id: u.id, p_with_work: !!f.w?.checked }, r => r.work_waiting ? `Posted. ${n1(r.work_waiting, 'assignment')} still a draft.` : 'Posted'));
}
async function itemForm(p, i, unit = '') {
  const lib = i ? [] : list((await unlessRefused(rpc('curriculum_library'), {})).items).filter(m => m.status === 'active' || m.mine);
  const loose = list(p.other_work); let got = null;
  const kinds = i ? [[i.kind, '']] : [['page', 'A page to read'], ['heading', 'A heading'], ...(loose.length ? [['work', 'Work or a quiz you already made']] : []), ...(lib.length ? [['material', 'Something from the library']] : [])];
  dialogForm(i ? `Edit ${i.title}` : 'Add to the page', `${i ? '' : `<label>Add<select name="k">${kinds.map(([v, t]) => `<option value="${v}">${t}</option>`).join('')}</select></label>`}
    <label>Where<select name="u"><option value="">At the top</option>${opts(list(p.units), i ? i.unit : unit, u => u.title, u => u.id)}</select></label>
    <label class="full" data-for="page heading">Title<input name="t" maxlength="300" value="${esc(i?.title || '')}"></label>
    <label class="full" data-for="work">Work<select name="w">${opts(loose, '', w => w.title + (w.status === 'draft' ? ' (draft)' : ''), w => w.id)}</select></label>
    <label class="full" data-for="material">Material<select name="m">${opts(lib, '', m => m.title, m => m.id)}</select></label>
    <label class="full" data-for="page">Words<textarea name="b" rows="10">${esc(i?.body || '')}</textarea>${MARKS}</label><div class="full" data-for="page" id="gat"></div>
    <div class="full grid2" data-for="page heading material">${openChoice(i, 'it')}</div><p class="full small muted">New work starts in the <a href="#/learning/gradebook">gradebook</a>, and a quiz in <a href="#/learning/quizzes">Quizzes</a>.</p>`, 'Save', f => {
      const k = i ? i.kind : f.k.value;
      if (got?.busy) return toast('A file is still uploading.', 'bad');
      if (k !== 'work' && !dated(f)) return;
      if ((k === 'page' || k === 'heading') && !f.t.value.trim()) return toast('Give it a title.', 'bad');
      return act('save_class_item', { p_class: p.class.id, p_kind: k, p_title: k === 'material' ? (i?.title || lib.find(m => m.id === f.m.value)?.title) : k === 'work' ? 'Work' : f.t.value, p_unit: f.u.value || null, p_body: k === 'page' ? f.b.value : null,
        p_files: k === 'page' ? got.files.map(x => ({ id: x.id })) : [], p_links: k === 'page' ? got.links : [], p_assignment: k === 'work' ? f.w.value : null, p_material: k === 'material' ? (i?.material?.id || f.m.value) : null,
        ...(k === 'work' ? { p_published: true } : openArgs(f)), p_id: i?.id || null }, 'Saved');
    }, f => {
      got = gather(f.querySelector('#gat'), { files: i?.files, links: i?.links }, { class: p.class.id });
      const show = () => { const k = i ? i.kind : f.k.value; f.querySelectorAll('[data-for]').forEach(x => { x.hidden = !x.dataset.for.split(' ').includes(k) || (i && x.querySelector('[name=m],[name=w]')); }); };
      f.k?.addEventListener('change', show); show();
      const page = () => (i ? i.kind : f.k.value) === 'page';
      easyCheck(f, { cls: p.class.id, text: () => page() ? f.b.value : '', put: v => { f.b.value = v; }, files: () => page() ? got.files : [], links: () => page() ? got.links : [] });
    });
}
function pageSettings(c) {
  dialogForm('Page settings', `<label class="full">Welcome words, at the top<textarea name="i" rows="6">${esc(c.intro || '')}</textarea>${MARKS}</label>
    <label class="check full"><input type="checkbox" name="f" ${c.family_page ? 'checked' : ''}> Families can read this page too (they always see the updates)</label>
    <label class="check full"><input type="checkbox" name="s" ${c.share_copy ? 'checked' : ''}> Other teachers of ${esc(strip(c.course))} may copy this course. Copies never carry a student's name, work or grades.</label>`, 'Save',
  f => act('save_class_page', { p_class: c.id, p_intro: f.i.value || null, p_family: f.f.checked, p_share: f.s.checked }, 'Saved'),
  f => easyCheck(f, { cls: c.id, text: () => f.i.value, put: v => { f.i.value = v; } }));
}
function postUpdate(c, teaching) {
  let got = null;
  dialogForm('Post an update', `<label class="full">What to tell the class<textarea name="b" rows="5" required></textarea><small>Students and their families see it. It isn't a private message, and nobody can answer it here.</small></label><div class="full" id="gat"></div>
    ${teaching.length > 1 ? `<fieldset class="full"><legend>Post it to</legend>${teaching.map(t => `<label class="check"><input type="checkbox" name="to" value="${esc(t.id)}" ${t.id === c.id ? 'checked' : ''}> ${esc(strip(t.name))}</label>`).join('')}</fieldset>` : ''}
    <label class="check full"><input type="checkbox" name="p"> Pin it to the top</label>`, 'Post', f => { if (got.busy) return toast('A file is still uploading.', 'bad');
      const to = teaching.length > 1 ? [...f.querySelectorAll('[name=to]:checked')].map(x => x.value) : [c.id];
      return act('post_class_update', { p_classes: to, p_body: f.b.value, p_links: got.links, p_files: got.files.map(x => ({ id: x.id })), p_pinned: f.p.checked }, r => `Posted to ${n1(r.posted, 'class', 'classes')}`); },
  f => { got = gather(f.querySelector('#gat'), {}, { class: c.id }); easyCheck(f, { cls: c.id, text: () => f.b.value, put: v => { f.b.value = v; }, files: () => got.files, links: () => got.links }); });
}

// Copy a class, or bring in a course file from another system
async function bringCourse(c) {
  let r; try { r = await rpc('course_sources', { p_class: c.id }); } catch (e) { return toast(e.message, 'bad'); }
  const src = list(r.sources), tally = x => [['units', 'unit'], ['pages', 'page'], ['work', 'assignment'], ['quizzes', 'quiz', 'quizzes'], ['banks', 'question bank']].filter(([k]) => +x?.[k]).map(([k, a, b]) => n1(+x[k], a, b)).join(', ') || 'nothing yet';
  openDialog('Bring in a course', `<h3>Copy one of your classes</h3><p class="small muted">Units, pages, assignments, quizzes and rubrics come across as drafts. Students, work and grades never do.</p>
    ${src.length ? `<form id="cp" class="grid2"><label class="full">From<select name="from">${src.map(s => `<option value="${esc(s.id)}">${esc(strip(s.name))}, ${esc(s.session)} (${esc(tally(s))})</option>`).join('')}</select></label>
      <label>First day of that class<input type="date" name="a" value="${esc(src[0].starts_on || '')}"></label><label>First day of this one<input type="date" name="b"></label><label>Move every due date by this many days<input type="number" name="n" step="1" min="-1500" max="1500"></label><p class="full small muted">Choose both first days and the days between them are filled in, or type your own number. Leave it empty to bring the work in with no due dates.</p>
      <div class="full formactions"><button class="primary">Copy it</button></div></form>` : '<p>You have no other class to copy yet.</p>'}
    <h3>Bring in a course from Schoology or another system</h3><p class="small">In Schoology, save the course to a collection in <b>Resources</b>, then choose <b>Export</b> there and <b>Common Cartridge</b>. Canvas, Moodle and Blackboard export the same kind of file. Then choose it here.</p>
    <p class="gatherbar"><label class="btn ghost filebtn">Choose the course file<input type="file" id="cc" accept=".imscc,.zip,.cc"></label><span class="small muted" id="ccsay" role="status">It is read on this computer first, and you see what came out before anything is saved.</span></p><div id="ccbox"></div>
    ${list(r.imports).length ? `<h3>Brought in before</h3>${table(r.imports, [{ h: 'When', v: i => day(i.at) }, { h: 'From', v: i => strip(i.source) }, { h: 'What', v: i => i.undone ? 'Undone' : tally(i.counts) + (i.finished ? '' : ', not finished') },
      { h: '', html: i => i.undone || i.kind === 'copy' ? '' : `<button class="ghost sm" data-undo="${esc(i.id)}">Undo</button>` }], { search: false })}` : ''}`, d => {
    const cp = d.querySelector('#cp');
    cp?.from.addEventListener('change', () => { cp.a.value = src.find(s => s.id === cp.from.value)?.starts_on || ''; days(); });
    const days = () => { if (cp.a.value && cp.b.value) cp.n.value = Math.round((new Date(cp.b.value) - new Date(cp.a.value)) / 864e5); };
    cp?.a.addEventListener('change', days); cp?.b.addEventListener('change', days);
    cp?.addEventListener('submit', async e => { e.preventDefault(); const go = cp.querySelector('.primary'); go.disabled = true;
      await act('copy_class', { p_from: cp.from.value, p_to: c.id, p_shift_days: cp.n.value === '' ? null : Math.round(+cp.n.value) }, x => `Copied ${tally(x)}. It is all still a draft.${+x.no_category ? ` ${n1(+x.no_category, 'assignment')} came in with no category. Choose one in the gradebook, or it counts in no average.` : ''}${offDays(x)}`); go.disabled = false; });
    d.querySelectorAll('[data-undo]').forEach(b => b.addEventListener('click', () => dialogForm('Take this import back out?', '<p class="full">The pages, work, quizzes and question banks it brought in are deleted. Anything a student has started, and anything you have posted or changed since, stays.</p>', 'Take it out', () => act('undo_course_import', { p_import: b.dataset.undo }, x => x.work_kept ? `Taken out. ${n1(x.work_kept, 'assignment')} stayed, because you have posted or changed them, or students have started them.` : 'Taken out'))));
    d.querySelector('#cc').addEventListener('change', async e => { const f = e.target.files[0]; if (!f) return; const say = d.querySelector('#ccsay'); say.textContent = 'Reading the file…';
      try { const { importScreen } = await import('../course-import.js'); await importScreen(f, c, d.querySelector('#ccbox'), t => { say.textContent = t; }, () => { closeDialog(); coursePages(); }); }
      catch (err) { say.textContent = ''; d.querySelector('#ccbox').innerHTML = problem(err); } });
  });
}

// ---------------------------------------------------------------- Grade work
async function gradeWork() {
  if (location.hash.includes('?')) comeBack(at(1));                                             // back from choosing a Google or Microsoft file
  if (at(1)) return desk(at(1), at(2));
  const r = await guard('Grade work', () => rpc('my_grading_queue')); if (!r) return;
  const all = list(r.work), wait = all.filter(w => +w.waiting), rest = all.filter(w => !+w.waiting);
  const cols = [{ h: 'Work', html: w => `<a href="#/learning/${w.kind === 'quiz' ? 'quizzes' : 'grade-work'}/${esc(w.id)}"><b>${esc(w.title)}</b></a><div class="small muted">${w.kind === 'quiz' ? 'Quiz' : w.group_work ? 'Group work' : 'Work'}${w.rubric ? ' · rubric' : ''}</div>` }, { h: 'Class', v: w => strip(w.class_name) },
    { h: 'Due', v: w => day(w.due_at) }, { h: 'Waiting', num: true, html: w => +w.waiting ? `<b class="${w.overdue ? 'bad' : ''}">${w.waiting}</b>` : '0' }, { h: 'Oldest', v: w => w.oldest_days != null ? n1(+w.oldest_days, 'day') : '' }, { h: 'Graded', v: w => `${w.graded} of ${w.students}` }];
  main().innerHTML = head('Grade work', `Work your students have turned in. Anything waiting more than ${r.window_days} days for a grade is shown in red. It never counts against a student.`) +
    (wait.length ? table(wait, cols) : card('', '<p>Nothing is waiting for a grade. Thank you.</p>')) + (rest.length ? `<h2>Everything else, last 45 days</h2>${table(rest, cols, { search: rest.length > 10 })}` : '');
}

async function desk(id, sid) {
  const d = await guard('Grade work', () => rpc('grading_desk', { p_assignment: id })); if (!d) return;
  const a = d.assignment, st = list(d.students), teacher = d.viewer === 'teacher';
  if (a.kind === 'quiz') { location.replace(`#/learning/quizzes/${id}`); return; }
  const waits = s => ['submitted', 'submitted_late', 'not_graded'].includes(s.state);
  const cur = st.find(s => s.id === sid) || st.find(waits) || st[0];
  if (!cur) { main().innerHTML = head(a.title, 'No students in this class yet.'); return; }
  let w = await guard(a.title, () => rpc('student_work', { p_assignment: id, p_student: cur.id })); if (!w) return;
  const g = w.grade || {}, k = st.indexOf(cur), rub = list(a.rubric), sub = w.work || {}, go = s => { location.hash = `#/learning/grade-work/${id}/${s.id}`; };
  // What the rubric alone would give, so a score or a level the teacher set by hand is put back in its box and kept
  const most = c => Math.max(...c.levels.map(l => +l.points)), rubDone = rub.some(c => g.rubric?.[c.id]), rubAll = rub.length && rub.every(c => g.rubric?.[c.id]);
  const fromRub = rubAll && a.points != null ? Math.round(rub.reduce((n, c) => n + +g.rubric[c.id].points, 0) / rub.reduce((n, c) => n + most(c), 0) * +a.points * 100) / 100 : null;
  const typedScore = g.score != null && !(rubDone && fromRub != null && Math.abs(fromRub - +g.score) < 0.005) ? +g.score : '';
  const rubLevel = t => { const c = rub.filter(x => x.standard === t && g.rubric?.[x.id]).pop(); return c && most(c) > 0 ? Math.max(1, Math.round(+g.rubric[c.id].points / most(c) * (+d.levels || 4))) : null; };
  const handLevel = t => { const v = +g.levels?.[t] || null; return v && v !== rubLevel(t) ? v : null; };
  const first = cur.name.split(', ')[1] || cur.name, shared = !!w.group?.id;
  let spot = null;                                                  // where the comment being written points
  main().innerHTML = head(a.title, `<a href="#/learning/grade-work">Grade work</a> · ${esc(strip(a.class_name))} · ${esc(dueLine(a.due_at))}${a.points != null ? ` · ${+a.points} points` : ''}${teacher ? '' : ' · <b>read-only, logged</b>'}`,
      teacher ? '<button class="ghost" id="scores">Enter a column of scores</button><button class="ghost" id="who4">Who gets it</button><button class="ghost" id="groups4">Groups</button>' + (a.submission_type === 'online' ? '<button class="ghost" id="copies4">A copy for each student</button>' : '') + '<button class="ghost" id="setup">Files and rubric</button>' + (a.submission_type === 'online' && a.kind !== 'quiz' ? ` <a class="btn ghost" href="#/learning/outside-tools?ref=${encodeURIComponent('work/' + a.id)}">Check for copying</a>` : '') : '') +
    `<div class="gatherbar desklist"><button class="ghost" id="prev" ${k ? '' : 'disabled'}>Previous</button><select id="who" aria-label="Student">${st.map(s => `<option value="${esc(s.id)}" ${s === cur ? 'selected' : ''}>${esc(s.name)}${a.group_work ? `, ${esc(s.group || 'no group yet')}` : ''} · ${esc(words[s.state] || s.state)}${s.score != null ? ` · ${+(s.counts ?? s.score)}` : ''}</option>`).join('')}</select>
      <button class="ghost" id="next" ${k < st.length - 1 ? '' : 'disabled'}>Next</button>${pill(words[w.state] || w.state, tone[w.state] || '')}<span class="small muted">${n1(st.filter(waits).length, 'student')} waiting</span></div>
    <div class="desk"><div>${card(cur.name, `${deskGroup(w, first)}${deskCopy(w)}${sub.submitted_at ? `<p class="small muted">Turned in ${esc(when(sub.submitted_at))}${sub.late ? ' · <b class="bad">late</b>' : ''}${sub.attempt > 1 ? ` · try ${sub.attempt}` : ''}</p>${saidLine(sub)}` : '<p class="muted">Nothing turned in yet.</p>'}
        ${sub.state === 'returned' && sub.returned_note && w.state === 'returned' ? `<div class="notice"><b>Sent back:</b> ${esc(sub.returned_note)}</div>` : ''}
        ${sub.note ? `<div class="notice ok"><b>${w.group?.id ? 'The group says' : `${esc(first)} says`}:</b> ${esc(sub.note)}</div>` : ''}${sub.body ? richText(sub.body) : ''}${linkList(sub.links)}
        <div id="inkbar"></div>${list(sub.files).map(f => `<h3>${esc(f.name)} <button class="linkbtn small" data-file="${esc(f.id)}">Open</button>${addedBy(w, f.id)}</h3><div class="fpages" data-pages="${esc(f.id)}"></div>`).join('')}
        ${list(w.history).length > 1 ? `<details><summary>Earlier tries</summary>${list(w.history).filter(h => h.attempt !== sub.attempt).map(h => `<div class="gradeclass"><p class="small muted">Try ${h.attempt} · ${esc(when(h.submitted_at))}</p>${h.body ? richText(h.body) : ''}${fileList(h.files)}${linkList(h.links)}</div>`).join('')}</details>` : ''}`)}</div>
      <div class="deskside">${teacher ? card('Grade', `<form id="gf">${gradeFor(w, first)}${rub.map(c => `<fieldset class="rub"><legend>${esc(c.title)}</legend>${c.about ? `<span class="small muted">${esc(c.about)}</span>` : ''}<div class="rublevels">${c.levels.map(l => `<label title="${esc(l.about || '')}"><input type="radio" name="r_${esc(c.id)}" value="${+l.points}" ${g.rubric?.[c.id] && +g.rubric[c.id].points === +l.points ? 'checked' : ''}> <b>${esc(l.label)}</b><span class="small">${+l.points}${l.about ? ` · ${esc(l.about)}` : ''}</span></label>`).join('')}</div></fieldset>`).join('')}
          ${a.points != null ? `<label>Score out of ${+a.points}<input type="number" name="sc" min="0" step="0.5" value="${esc(typedScore)}" placeholder="${rub.length ? 'From the rubric' : ''}"></label>${rub.length ? `<p class="small muted" id="rsum" role="status"></p>` : ''}` : ''}
          ${+w.late_off || g.late_waived ? `<label class="check"><input type="checkbox" name="lw" ${g.late_waived ? 'checked' : ''}> Take nothing off for lateness${shared ? `, for ${esc(first)} alone` : ''}</label><p class="small muted">${+w.late_off ? `This came in late${shared ? ` for ${esc(first)}, by their own due date` : ''}. The district's rule takes ${+w.late_off}% of the points off, which is ${Math.round(w.late_off * a.points) / 100} of ${+a.points}. Give the score the work earned.` : ''}</p>` : ''}
          ${list(a.teks).map(t => `<label title="${esc(t.statement)}">${esc(t.code)} level<select name="t_${esc(t.id)}" data-was="${esc(g.levels?.[t.id] ?? '')}"><option value="">${rub.some(c => c.standard === t.id) ? 'From the rubric' : 'No evidence'}</option>${Array.from({ length: +d.levels || 4 }, (_, i) => `<option ${handLevel(t.id) === i + 1 ? 'selected' : ''}>${i + 1}</option>`).join('')}</select></label>`).join('')}
          <label>Feedback<textarea name="fb" rows="4">${esc(g.feedback || '')}</textarea></label>
          <p class="small"><button type="button" class="ghost sm" id="aifb">Draft feedback with AI</button> <span class="muted">From your rubric marks and your words. The student's work is not sent.</span></p><p class="small" id="aifbsay" role="status"></p>
          <label>Or<select name="st"><option value="">Use the score</option><option value="missing" ${g.missing ? 'selected' : ''}>Mark it missing</option><option value="excused" ${g.excused ? 'selected' : ''}>Excuse it (not counted)</option></select></label>
          <div class="formactions">${sub.attempt ? '<button type="button" class="ghost" id="back">Send it back</button>' : ''}<button class="primary">Save${st.some(s => s !== cur && waits(s)) ? ' and next' : ''}</button></div>
          <p class="small muted">${d.release === 'manual' ? 'Students and families see grades when you release them.' : 'The student and family see it as soon as you save.'}</p></form>`)
        : card('Grade', `<p>${g.score != null ? `<b>${+(g.counts ?? g.score)}</b> of ${+a.points}${+g.late_percent ? `, after ${+g.late_percent}% off for lateness (${+g.score} before)` : ''}` : 'Not graded'}</p>${g.feedback ? `<p>${esc(g.feedback)}</p>` : ''}`)}
        <section class="card"><div class="cardhead"><h2>Comments on the work</h2></div>${shared ? '<p class="small muted">Everyone in the group gets each comment. Write what is only for one student in their feedback.</p>' : ''}<div id="cbox"></div>${teacher ? `<form id="cf"><label>Where<select name="where"><option value="">The whole piece</option>${list(sub.files).map(f => `<option value="${esc(f.id)}">${esc(f.name)}</option>`).join('')}</select></label>
          <p class="small muted" id="spot">${list(sub.files).length ? 'Or press a spot on a page.' : ''}</p><label>Comment<textarea name="b" rows="3" required></textarea></label><div class="voice" id="rec"></div>
          ${list(d.saved_comments).length ? `<details><summary class="small">Comments you use often</summary><div class="savedlines">${d.saved_comments.map(s => `<button type="button" class="ghost sm" data-say="${esc(s.body)}">${esc(s.body.length > 70 ? s.body.slice(0, 68) + '…' : s.body)}</button><button type="button" class="linkbtn small" data-forget="${esc(s.id)}" aria-label="Forget ${esc(s.body)}">Forget</button>`).join('')}</div></details>` : ''}
          <label class="check" id="keepit"><input type="checkbox" name="keep"> Keep it to use again</label><div class="formactions"><button class="ghost">Add comment</button></div></form>` : ''}</section></div></div>`;

  const files = [...list(sub.files), ...list(w.history).flatMap(h => list(h.files))], frames = {};
  bindFiles(main(), files);
  const pins = f => { for (const [n, frame] of Object.entries(frames[f.id] || {})) { frame.querySelectorAll('.pin').forEach(x => x.remove());
    list(w.comments).forEach((c, i) => { if (c.file === f.id && +c.page === +n && c.x != null) { const b = document.createElement('button'); b.type = 'button'; b.className = 'pin'; b.style.left = `${c.x * 100}%`; b.style.top = `${c.y * 100}%`; b.textContent = i + 1; b.setAttribute('aria-label', `Comment ${i + 1}: ${c.body}`);
      b.addEventListener('click', e => { e.stopPropagation(); const li = main().querySelector(`[data-c="${c.id}"]`); main().querySelectorAll('[data-c]').forEach(x => x.classList.toggle('on', x === li)); li?.scrollIntoView({ block: 'center' }); }); frame.append(b); } });
    if (spot && spot.file === f.id && spot.page === +n) { const m = document.createElement('span'); m.className = 'pin on'; m.style.left = `${spot.x * 100}%`; m.style.top = `${spot.y * 100}%`; m.textContent = '+'; frame.append(m); } } };
  const comments = () => { const box = main().querySelector('#cbox'); if (!box) return;
    box.innerHTML = list(w.comments).length ? `<ul class="comments">${w.comments.map((c, i) => `<li data-c="${esc(c.id)}"><span class="cno">${i + 1}</span><div>${esc(c.body)}${c.audio ? `<div class="voice">${listenButton(c)}</div>` : ''}<div class="small muted">${c.file ? esc(files.find(f => f.id === c.file)?.name || 'A file') + (c.page ? `, page ${c.page}` : '') : 'The whole piece'}${teacher ? ` · <button class="linkbtn small" data-nocom="${esc(c.id)}">Take down</button>` : ''}</div></div></li>`).join('')}</ul>` : '<p class="small muted">None yet.</p>';
    bind('[data-nocom]', 'click', async (e, b) => { try { await rpc('remove_work_comment', { p_id: b.dataset.nocom }); await again(); } catch (x) { toast(x.message, 'bad'); } }, box);
    bindListen(box, list(w.comments)); list(sub.files).forEach(pins); };
  const again = async () => { w = await rpc('student_work', { p_assignment: id, p_student: cur.id }); comments(); };
  comments();
  const ink = teacher && list(sub.files).some(f => f.ext === 'pdf' || ['jpg', 'png', 'webp', 'gif'].includes(f.ext)) ? inkTools({ assignment: a.id, student: cur.id }, list(w.marks)) : null;
  if (ink) main().querySelector('#inkbar').append(ink.bar);
  for (const f of list(sub.files)) showPages(main().querySelector(`[data-pages="${CSS.escape(f.id)}"]`), f, (frame, n) => { (frames[f.id] ||= {})[n] = frame; pins(f);
    if (ink) ink.page(frame, f.id, n); else drawInk(frame, inkOf(w.marks, f.id, n));
    if (teacher) { frame.classList.add('placing'); frame.addEventListener('click', e => { if (ink?.pen()) return; const r = frame.getBoundingClientRect(); spot = { file: f.id, page: n, x: +((e.clientX - r.left) / r.width).toFixed(4), y: +((e.clientY - r.top) / r.height).toFixed(4) };
      const cf = main().querySelector('#cf'); cf.where.value = f.id; main().querySelector('#spot').innerHTML = `On ${esc(f.name)}, page ${n}, where you pressed.`; list(sub.files).forEach(pins); cf.b.focus(); }); } });
  bind('#who', 'change', (e, s) => go({ id: s.value })); bind('[data-mate]', 'click', (e, b) => go({ id: b.dataset.mate })); bind('#prev', 'click', () => go(st[k - 1])); bind('#next', 'click', () => go(st[k + 1]));
  if (!teacher) return;
  bind('#who4', 'click', () => whoGets({ id: a.id, title: a.title, class: a.class })); bind('#groups4', 'click', () => groupsDialog({ id: a.id, title: a.title })); bind('#copies4', 'click', () => copiesDialog({ id: a.id, title: a.title }));
  const voice = recorder(main().querySelector('#rec'), () => { const k = main().querySelector('#keepit'); if (k) k.hidden = !!voice.got(); main().querySelector('#cf').b.placeholder = voice.got() ? 'The main point in a line, for anyone who can\'t listen' : ''; });
  bind('#setup', 'click', () => setUpWork(a.id)); bind('#scores', 'click', () => scoreColumn(a, st));
  bind('[data-say]', 'click', (e, b) => { const t = main().querySelector('#cf').b; t.value = (t.value ? t.value + ' ' : '') + b.dataset.say; t.focus(); });
  bind('[data-forget]', 'click', (e, b) => rpc('forget_saved_comment', { p_id: b.dataset.forget }).then(() => { b.previousElementSibling.remove(); b.remove(); }, x => toast(x.message, 'bad')));
  bind('#cf select', 'change', () => { spot = null; main().querySelector('#spot').textContent = ''; list(sub.files).forEach(pins); });
  bind('#cf', 'submit', async (e, f) => { const where = f.where.value, sound = voice.got(), go_ = f.querySelector('.formactions button'); if (voice.busy()) return toast('Stop the recording first.', 'bad');
    go_.disabled = true;
    try { if (sound) await sendVoice(sound, f.b.value, { assignment: a.id, student: cur.id, file: where, page: spot?.page, x: spot?.x, y: spot?.y }); else await rpc('add_work_comment', { p_assignment: a.id, p_student: cur.id, p_body: f.b.value, p_file: where || null, p_page: where ? (spot?.page || 1) : null, p_x: spot?.x ?? null, p_y: spot?.y ?? null, p_keep: f.keep.checked });
      f.reset(); voice.clear(); main().querySelector('#keepit').hidden = false; f.b.placeholder = ''; spot = null; main().querySelector('#spot').textContent = 'Added. Press another spot, or save the grade.'; await again(); } catch (x) { toast(x.message, 'bad'); } finally { go_.disabled = false; } });
  const gf = main().querySelector('#gf'), marks = () => Object.fromEntries(rub.map(c => [c.id, gf.elements[`r_${c.id}`]?.value]).filter(([, v]) => v !== '' && v != null).map(([c, v]) => [c, { points: +v, ...(g.rubric?.[c]?.note ? { note: g.rubric[c].note } : {}) }]));
  const top = rub.reduce((n, c) => n + Math.max(...c.levels.map(l => +l.points)), 0);
  const sum = () => { const m = marks(), box = gf.querySelector('#rsum'); if (!box) return; const got = Object.values(m).reduce((n, x) => n + x.points, 0), left = rub.length - Object.keys(m).length;
    box.textContent = left ? `${got} of ${top} so far. ${n1(left, 'row')} left.` : `${got} of ${top}, which is ${Math.round(got / top * +a.points * 100) / 100} of ${+a.points}.`;
    if (gf.sc?.value && Object.keys(m).length) box.textContent += ' The score you typed counts instead. Empty that box to use the rubric.'; };
  gf.addEventListener('input', sum); sum();
  gf.addEventListener('submit', async e => { e.preventDefault(); const m = marks(), typed = gf.sc?.value ?? '', how = gf.st.value;
    const levels = Object.fromEntries(list(a.teks).map(t => [t.id, gf.elements[`t_${t.id}`].value]).filter(([, v]) => v).map(([t, v]) => [t, +v]));
    ink?.flush();
    const all = shared && gf.forwho.value === 'all';
    let r = await rpc(all ? 'grade_group' : 'grade_work', { ...(all ? { p_everyone: !!gf.also?.checked } : {}), p_assignment: a.id, p_student: cur.id, p_score: how || typed === '' ? null : +typed, p_feedback: gf.fb.value || null, p_levels: levels, p_excused: how === 'excused', p_missing: how === 'missing', p_rubric: !how && Object.keys(m).length ? m : null }).catch(x => { toast(x.message, 'bad'); });
    if (r && gf.lw && gf.lw.checked !== !!g.late_waived) r = await rpc('waive_late', { p_assignment: a.id, p_student: cur.id, p_waive: gf.lw.checked }).then(x => ({ ...r, ...x }), x => { toast(`The grade is saved. ${x.message}`, 'bad'); });
    if (!r) return; toast(`Saved ${all ? `${w.group.name}, ${n1(r.students, 'student')}${list(r.kept).length ? `. ${r.kept.join(', ')} kept a score of their own` : ''}` : cur.name}${r.score != null ? `: ${+(r.counts ?? r.score)} of ${+a.points}${+r.late_percent ? `, after ${+r.late_percent}% off for lateness` : ''}` : ''}`, 'ok');
    const nx = [...st.slice(k + 1), ...st.slice(0, k)].find(waits); if (nx) go(nx); else desk(id, cur.id); });
  bind('#aifb', 'click', (e, b) => { const gf = main().querySelector('#gf'), marks = {}; rub.forEach(c => { const v = gf.querySelector(`input[name="r_${CSS.escape(c.id)}"]:checked`)?.value; if (v != null) marks[c.id] = +v; });
    draftFeedback(a.id, cur.id, marks, gf.fb, main().querySelector('#aifbsay'), b); });
  bind('#back', 'click', () => dialogForm(`Send it back to ${shared ? w.group.name : cur.name}`, `<label class="full">What to fix<textarea name="n" rows="4" required></textarea><small>${shared ? 'Everyone in the group and their families see this.' : 'The student and family see this.'}</small></label><label>New due date, if you want one<input type="date" name="d"></label>`, 'Send it back',
    f => act('return_work', { p_assignment: a.id, p_student: cur.id, p_note: f.n.value, p_due_date: f.d.value || null }, 'Sent back')));
}

function scoreColumn(a, st) {
  dialogForm(`Scores: ${a.title}`, `<p class="full small muted">For work on paper. Leave a student empty to skip them. Feedback and rubric marks you already gave stay.</p><div class="full">${table(st, [{ h: 'Student', v: s => s.name }, { h: 'Now', v: s => s.score != null ? +s.score : words[s.state] || '' },
    { h: `Score of ${a.points != null ? +a.points : '-'}`, html: s => `<input class="scorecol" type="number" min="0" step="0.5" data-s="${esc(s.id)}" aria-label="Score for ${esc(s.name)}">` }], { search: false, limit: 500 })}</div>`, 'Save scores', f => {
      const rows = [...f.querySelectorAll('[data-s]')].filter(i => i.value !== '').map(i => ({ student: i.dataset.s, score: +i.value }));
      if (!rows.length) return toast('Type at least one score.', 'bad');
      return act('enter_scores', { p_assignment: a.id, p_rows: rows }, r => `Saved ${n1(r.saved ?? rows.length, 'score')}`); });
}

/** Files, links and a rubric for one assignment. The gradebook opens this too. */
export async function setUpWork(id) {
  let d, r; try { [d, r] = await Promise.all([rpc('grading_desk', { p_assignment: id }), rpc('my_rubrics')]); } catch (e) { return toast(e.message, 'bad'); }
  const a = d.assignment, rub = list(r.rubrics), now = list(a.rubric).length; let got;
  dialogForm(`Files and rubric: ${a.title}`, `<div class="full"><h3>Hand out with it</h3><div id="gat"></div></div><label class="full">Rubric<select name="r">${now ? '<option value="keep" selected>Keep the one it has</option>' : ''}<option value="">No rubric</option>${opts(rub, '', x => `${x.title} (${+x.points} points)`, x => x.id)}</select><small>The assignment keeps its own copy, so changing the rubric later never changes a grade. <a href="#/learning/rubrics">Make a rubric</a></small></label><p class="full"><button type="button" class="ghost sm" id="airub">Draft a rubric with AI</button> <span class="small muted">From this assignment's directions. It opens in the rubric editor for you to read, and this window closes, so save your files first. Once the rubric is saved, choose it here.</span></p><p class="full small" id="airubsay" role="status"></p>`, 'Save', async f => {
    if (got.busy) return toast('A file is still uploading.', 'bad');
    try { await rpc('set_assignment_files', { p_assignment: id, p_files: got.files.map(x => ({ id: x.id })), p_links: got.links }); } catch (e) { return toast(e.message, 'bad'); }
    if (f.r.value === 'keep' || (!f.r.value && !now)) return act('grading_desk', { p_assignment: id }, 'Saved');
    return act('set_assignment_rubric', { p_assignment: id, p_rubric: f.r.value || null }, 'Saved');
  }, f => { got = gather(f.querySelector('#gat'), a, { class: a.class }); easyCheck(f, { cls: a.class, files: () => got.files, links: () => got.links }); f.querySelector('#airub').addEventListener('click', e => draftRubric(id, rubricForm, e.currentTarget, f.querySelector('#airubsay'))); });
}

// ---------------------------------------------------------------- Rubrics
async function rubrics() {
  const r = await guard('Rubrics', () => rpc('my_rubrics')); if (!r) return;
  const all = list(r.rubrics);
  main().innerHTML = head('Rubrics', 'What good work looks like, in rows. Score with a tap for each row, and the points add up by themselves.', '<button class="primary" id="new">New rubric</button>') +
    (all.length ? all.map(x => card(x.title, `<p class="small muted">${n1(list(x.criteria).length, 'row')} · ${+x.points} points · ${x.mine ? (x.shared ? 'Shared with every teacher in the district' : 'Only you') : `Shared by ${esc(strip(x.owner))}`}${+x.used ? ` · on ${n1(+x.used, 'assignment')}` : ''}</p>
      <div class="tablewrap" tabindex="0" role="region" aria-label="${esc(x.title)}"><table><thead><tr><th>Row</th><th>Levels, best first</th></tr></thead><tbody>${list(x.criteria).map(c => `<tr><th scope="row">${esc(c.title)}${c.about ? `<div class="small muted">${esc(c.about)}</div>` : ''}</th><td>${c.levels.map(l => `<b>${+l.points}</b> ${esc(l.label)}`).join(' · ')}</td></tr>`).join('')}</tbody></table></div>`,
      `<div class="gatherbar"><button class="ghost sm" data-copy="${esc(x.id)}">Copy</button>${x.mine ? `<button class="ghost sm" data-edit="${esc(x.id)}">Edit</button><button class="ghost sm" data-retire="${esc(x.id)}">Retire</button>` : ''}</div>`)).join('')
      : card('', '<p>No rubrics yet. Make one, then put it on an assignment from the gradebook or Grade work.</p>'));
  const by = id => all.find(x => x.id === id);
  bind('#new', 'click', () => rubricForm(null)); bind('[data-edit]', 'click', (e, b) => rubricForm(by(b.dataset.edit)));
  bind('[data-copy]', 'click', (e, b) => { const x = by(b.dataset.copy); rubricForm({ ...x, id: null, title: `${x.title} (copy)`, shared: false }); });
  bind('[data-retire]', 'click', (e, b) => act('retire_rubric', { p_id: b.dataset.retire }, 'Off the list. Work already scored with it keeps its marks.'));
}
async function rubricForm(x) {
  const teks = (await unlessRefused(sel('standards', 'id,code,statement,active', q => q.order('code')), [])).filter(s => s.active);
  const rows = x ? structuredClone(list(x.criteria)) : [{ title: '', about: '', levels: [{ points: 4, label: 'Masters' }, { points: 3, label: 'Meets' }, { points: 2, label: 'Approaching' }, { points: 1, label: 'Beginning' }] }];
  const read = f => f.querySelectorAll('.rubedit').forEach((box, i) => { rows[i] = { id: rows[i].id, title: box.querySelector('[data-t]').value, about: box.querySelector('[data-a]').value, standard: box.querySelector('[data-k]').value || null,
    levels: [...box.querySelectorAll('.lv')].map(l => { const [p, n, a] = l.querySelectorAll('input'); return { points: p.value, label: n.value, about: a.value }; }) }; });
  dialogForm(x?.id ? 'Edit the rubric' : 'New rubric', `${x?.ai ? `<div class="notice full"><p>${aiPill()} ${esc(AI_NOTE)} Nothing is saved yet.</p><label class="check"><input type="checkbox" name="read" required> I read every row</label></div>` : ''}<label class="full">Name<input name="t" required maxlength="200" value="${esc(x?.title || '')}"></label><div class="full" id="rows"></div><p class="full"><button type="button" class="ghost" id="addrow">Add a row</button></p>
    <label class="check full"><input type="checkbox" name="s" ${x?.shared ? 'checked' : ''}> Every teacher in the district may use and copy it</label>`, 'Save', f => { read(f); return act('save_rubric', { p_title: f.t.value, p_criteria: rows, p_shared: f.s.checked, p_id: x?.id || null }, 'Saved'); }, f => {
    const draw = () => { f.querySelector('#rows').innerHTML = rows.map((c, i) => `<section class="qedit rubedit"><div class="grid2"><label>Row ${i + 1}: what you look at<input data-t maxlength="160" value="${esc(c.title)}"></label><label>TEKS it shows<select data-k><option value="">None</option>${opts(teks, c.standard, s => `${s.code} · ${s.statement.slice(0, 60)}`, s => s.id)}</select></label>
        <label class="full">More about it<input data-a maxlength="600" value="${esc(c.about || '')}"></label></div>${c.levels.map((l, j) => `<div class="lv"><input type="number" min="0" step="0.5" aria-label="Points, row ${i + 1} level ${j + 1}" value="${esc(l.points)}"><input aria-label="Name of level ${j + 1}, row ${i + 1}" value="${esc(l.label)}"><input aria-label="What level ${j + 1} looks like, row ${i + 1}" placeholder="What it looks like" value="${esc(l.about || '')}"><button type="button" class="linkbtn small" data-nolv="${i}|${j}" aria-label="Remove level ${j + 1} of row ${i + 1}">Remove</button></div>`).join('')}
        <p class="gatherbar"><button type="button" class="ghost sm" data-lv="${i}">Add a level</button>${rows.length > 1 ? `<button type="button" class="linkbtn small" data-norow="${i}">Remove the row</button>` : ''}</p></section>`).join('');
      const re = fn => () => { read(f); fn(); draw(); };
      f.querySelectorAll('[data-lv]').forEach(b => b.addEventListener('click', re(() => rows[+b.dataset.lv].levels.push({ points: 0, label: '', about: '' }))));
      f.querySelectorAll('[data-nolv]').forEach(b => b.addEventListener('click', re(() => { const [i, j] = b.dataset.nolv.split('|'); rows[i].levels.splice(j, 1); })));
      f.querySelectorAll('[data-norow]').forEach(b => b.addEventListener('click', re(() => rows.splice(+b.dataset.norow, 1)))); };
    f.querySelector('#addrow').addEventListener('click', () => { read(f); rows.push({ title: '', about: '', levels: structuredClone(rows.at(-1).levels).map(l => ({ ...l, about: '' })) }); draw(); }); draw();
  });
}

export default { 'Course pages': coursePages, 'Grade work': gradeWork, Rubrics: rubrics };
