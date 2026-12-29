// Teaching and Learning Stack (Chief Academic Officer): the teacher's daily loop, the gradebook with TEKS, grading
// alerts, the principal's campus view, and the district's TEKS and course catalog.
// The rule this stack keeps: work a teacher hasn't graded yet never counts against a student and never shows as a zero.
// Every write is a server function that checks the person; this file only shows and asks.
import { zone } from '../today.js';
import '../learning-style.js';
import { pickFile, callFunction, PROVIDERS, linkList } from '../cloud.js';
import { parseCasePackage, parseCaseCsv } from '../teks.js';
import { parseCSV } from '/stacks/rentals/index.js';
import { main, esc, rpc, sel, act, pill, table, head, card, kpis, day, when, bind, formDialog, openDialog, closeDialog, toast, tabs, problem } from '../ui.js';
import { part } from '../parts.js';
import { keepFile } from '../csv.js';
import { categoriesDialog } from '../class-weights.js';
import { changeWork, takeBack, giveAgain, studentDates, copyWork } from '../class-change.js';

const list = v => Array.isArray(v) ? v : [];
const strip = s => String(s || '').replace(/ \((demo|synthetic)\)/g, '');
const STATE = {
  graded: ['', ''], excused: ['Excused', ''], missing: ['Missing', 'bad'], submitted: ['Turned in', 'warn'], submitted_late: ['Turned in late', 'warn'],
  returned: ['Returned', ''], not_graded: ['Not graded yet', 'warn'], draft: ['Draft', ''], not_started: ['', ''], not_open: ['Not open yet', ''],
};
const TURNED_IN = { online: 'Online', in_class: 'In class (paper)', none: 'Nothing to turn in' };
const short = d => d ? new Date(d).toLocaleDateString('en-US', { timeZone: zone.tz, month: 'short', day: 'numeric' }) : '';
let current = null;   // the class open in the gradebook

// A cell: the score if graded; otherwise what is happening, never a zero
// A score reads as a percent, the same scale as the average beside it, with the points underneath: 17 of 20 is 85%.
// What lateness takes off, and a score left out of the average, are said under it.
function cell(w, a, passing, out) {
  if (!w) return a?.only_some ? '<span class="small muted">Not for them</span>' : '';
  if (w.state === 'graded' && w.score != null) {
    const pts = Number(a?.points), pct = pts > 0 ? Math.round(Number(w.counts ?? w.score) / pts * 1000) / 10 : null;
    const late = w.late ? ` <span class="small muted">late${+w.late_percent ? `, ${+w.late_percent}% off` : ''}</span>` : '', gone = out ? '<div class="small muted">Left out</div>' : '';
    if (pct == null) return `<b>${esc(Number(w.score))}</b>${late}`;
    return `<b class="${passing != null && pct < passing && !out ? 'bad' : ''}${out ? ' gbout' : ''}">${pct}%</b>${late}<div class="small muted">${esc(Number(w.counts ?? w.score))} of ${esc(pts)}</div>${gone}`;
  }
  if (w.state === 'graded') return '✓';
  const [label, tone] = STATE[w.state] || [w.state, ''];
  if (!label) return w.override ? '<span class="small muted" title="Extra time or a new due date">⏱</span>' : '';
  return `<span class="pill ${w.overdue ? 'bad' : tone}" title="${w.overdue ? 'Past the grading window. Not counted in the average.' : ''}">${esc(label)}${w.overdue ? ' !' : ''}</span>`;
}

async function classesFor() {
  const r = await rpc('my_classes');
  return { teaching: list(r.teaching), campus: list(r.campus) };
}

// ---------------------------------------------------------------- My classes
async function myClasses() {
  const [c, { v: al, e: noAlerts }] = await Promise.all([classesFor(), part(rpc('my_grading_alerts'), { items: [] })]);
  const high = list(al.items).filter(i => i.severity === 'high');
  main().innerHTML = head('My classes', 'Post, collect and grade from here. Work you haven\'t graded yet never counts against a student.') +
    (noAlerts ? problem(noAlerts) : '') + (high.length ? `<div class="alertbar high"><b>${high.length} assignment${high.length === 1 ? '' : 's'} past the ${al.window_days}-day grading window.</b>
       Families and students are waiting. <a href="#/learning/grading-alerts">See what to grade</a></div>` : '') +
    (c.teaching.length ? `<div class="classgrid">${c.teaching.map(k => `<a class="card classcard" href="#" data-open="${esc(k.id)}">
        <h2>${esc(strip(k.name))}</h2><p class="small">${esc(strip(k.campus))}${k.period ? ` · Period ${esc(k.period)}` : ''}</p>
        <p>${k.students} student${k.students === 1 ? '' : 's'}${k.to_grade ? ` · <b>${k.to_grade} to grade</b>` : ''}</p></a>`).join('')}</div>
      <p class="formactions"><a class="btn ghost" href="#/learning/course-pages">Course pages</a><a class="btn ghost" href="#/learning/grade-work">Grade work</a><a class="btn ghost" href="#/learning/quizzes">Quizzes</a></p>`
      : card('', '<p>You don\'t teach any classes this term. Campus schedulers assign teachers to classes.</p>')) +
    (c.campus?.length ? card('Every class at your campus', table(c.campus, [{ h: 'Class', html: k => `<a href="#" data-open="${esc(k.id)}">${esc(strip(k.name))}</a>` },
      { h: 'Teacher', v: k => strip(k.teacher) }, { h: 'Period', v: k => k.period }, { h: 'Campus', v: k => strip(k.campus) }]) +
      '<p class="small muted">Opening a class you don\'t teach is read-only and logged (FERPA, 34 CFR §99.32).</p>') : '');
  bind('[data-open]', 'click', (e, b) => { current = b.dataset.open; location.hash = '#/learning/gradebook'; });
}

// ---------------------------------------------------------------- Gradebook
async function gradebook() {
  const c = await classesFor();
  const all = [...c.teaching, ...c.campus.filter(x => !c.teaching.some(t => t.id === x.id))];
  if (!all.length) { main().innerHTML = head('Gradebook', 'No classes yet.'); return; }
  if (!all.some(x => x.id === current)) current = all[0].id;
  const g = await rpc('class_gradebook', { p_class: current });
  if (g.allowed === false) { main().innerHTML = head('Gradebook') + `<div class="notice">${esc(g.reason)}</div>`; return; }
  const teacher = g.viewer === 'teacher';
  const as = list(g.assignments), st = list(g.students);
  const { v: due, e: noPosting } = teacher ? await part(rpc('grade_posting', { p_class: current }), {}) : { v: {} };   // only while Student Records is off
  const overdue = as.filter(a => a.overdue).length;
  main().innerHTML = head('Gradebook', `${esc(strip(g.class.course))} · ${esc(strip(g.class.campus))}${g.class.period ? ` · Period ${esc(g.class.period)}` : ''}${teacher ? '' : ' · <b>read-only, logged</b>'}`,
      `<select id="pick" aria-label="Class">${all.map(x => `<option value="${esc(x.id)}" ${x.id === current ? 'selected' : ''}>${esc(strip(x.name))}</option>`).join('')}</select>
       ${st.length ? '<button class="ghost" id="gbfile">Download</button> ' : ''}${due.here ? '<button class="ghost" id="post">Post grades</button> ' : ''}${teacher ? '<button class="ghost" id="cats">Categories and weights</button> ' : ''}${teacher && list(g.categories).length ? '<button class="ghost" id="drops">Lowest scores</button> ' : ''}${teacher ? '<button class="primary" id="new">New assignment</button>' : ''}`) +
    (noPosting ? problem(noPosting) : '') + (overdue ? `<div class="alertbar high"><b>${overdue} assignment${overdue === 1 ? '' : 's'} with work waiting more than ${g.window_days} days for a grade.</b> Ungraded work isn't in any average.</div>` : '') +
    kpis([{ label: 'Students', value: st.length }, { label: 'Assignments', value: as.length },
          { label: 'Below passing', value: `<a href="#" id="low">${st.filter(s => s.average != null && s.average < g.passing).length}</a>`, sub: `under ${g.passing}` },
          { label: 'Missing work', value: `<a href="#" id="miss">${st.reduce((n, s) => n + (+s.missing || 0), 0)}</a>` }]) +
    `<div class="tablewrap gbwrap" tabindex="0" role="region" aria-label="Gradebook"><table class="gb"><thead><tr><th class="sticky">Student</th><th class="num">Average</th>
      ${as.map(a => `<th class="${a.overdue ? 'overdue' : ''}" title="${esc(a.category || '')} · ${a.points ?? ''} pts · ${esc(TURNED_IN[a.submission_type] || '')}">
        ${teacher ? `<a href="#" data-asg="${esc(a.id)}">${esc(a.title)}</a>` : esc(a.title)}<div class="small">${a.due_at ? 'Due ' + short(a.due_at) : 'No due date'}${a.points != null ? ` · ${Number(a.points)} pts` : ''}${a.status === 'draft' ? ' · draft' : ''}${a.stopped ? ' · stopped' : ''}${a.only_some && !a.stopped ? ` · for ${list(a.for).length} student${list(a.for).length === 1 ? '' : 's'}` : ''}${a.group_work ? ' · in groups' : ''}</div>
        ${list(a.teks).length ? `<div class="small teks">${list(a.teks).map(esc).join(', ')}</div>` : ''}${a.overdue ? '<div class="small bad">Grading overdue</div>' : ''}</th>`).join('')}</tr></thead>
    <tbody>${st.map(s => `<tr><th scope="row" class="sticky">${esc(s.name)}${s.missing ? ` <span class="small bad">${s.missing} missing</span>` : ''}</th>
      <td class="num ${s.average != null && s.average < g.passing ? 'bad' : ''}">${s.average != null ? `<b>${s.average}%</b>${s.letter ? ` ${esc(s.letter)}` : ''}` : '<span class="small muted">no grades yet</span>'}</td>
      ${as.map(a => `<td class="gbc ${teacher ? 'edit' : ''}" ${teacher ? `data-g="${esc(a.id)}|${esc(s.id)}"` : ''}>${teacher ? `<button type="button" class="linkbtn gbcell" aria-label="${esc(s.name)}, ${esc(a.title)}: ${cell(s.work?.[a.id], a, g.passing, list(s.dropped).includes(a.id)).replace(/<[^>]*>/g, ' ').trim() || 'nothing yet'}">${cell(s.work?.[a.id], a, g.passing, list(s.dropped).includes(a.id)) || '…'}</button>` : cell(s.work?.[a.id], a, g.passing, list(s.dropped).includes(a.id))}</td>`).join('')}</tr>`).join('')}</tbody></table></div>
    <p class="small muted"><span>${g.missing_zero ? 'Averages count the grades you\'ve entered, and missing work counts as zero. "Not graded yet" and "Turned in" never count as zero.'
      : 'Averages count only grades you\'ve entered. "Not graded yet" and "Turned in" never count as zero.'}</span>${dropLine(g)}${g.late_rule ? ` Late work turned in online loses ${+g.late_rule.per_day}% of the points a day, ${+g.late_rule.most}% at most, unless you take nothing off.` : ''}${g.letters ? ` Letters: ${esc(g.letters)}.` : ''}
      Grades reflect mastery and no minimum grade is required (TEC §28.0216). Below ${g.passing} at the end of a grading period affects extracurricular eligibility (TEC §33.081).</p>` +
    (st.some(s => list(s.mastery).length) ? card('TEKS mastery', table(st, [{ h: 'Student', v: s => s.name },
      ...[...new Map(st.flatMap(s => list(s.mastery)).map(m => [m.code, m])).values()].map(m => ({ h: m.code, html: s => {
        const x = list(s.mastery).find(y => y.code === m.code); return x ? `<span title="${x.evidence} piece${x.evidence === 1 ? '' : 's'} of evidence">${esc(x.level)}</span>` : ''; } }))],
      { search: false })) : '');
  bind('#pick', 'change', (e, el) => { current = el.value; gradebook(); });
  bind('#low', 'click', () => openDialog('Below passing', table(st.filter(s => s.average != null && s.average < g.passing), [{ h: 'Student', v: s => s.name }, { h: 'Average', num: true, v: s => s.average }])));
  bind('#miss', 'click', () => openDialog('Missing work', table(st.flatMap(s => as.filter(a => s.work?.[a.id]?.state === 'missing').map(a => ({ s: s.name, a: a.title, d: a.due_at }))),
    [{ h: 'Student', k: 's' }, { h: 'Assignment', k: 'a' }, { h: 'Due', v: r => day(r.d) }])));
  bind('#gbfile', 'click', async () => { try { const r = await rpc('gradebook_file', { p_class: g.class.id }); keepFile(r.name, r.text); toast('The file is saved. Scores in it are what counts after lateness. This download was recorded.', 'ok'); } catch (e) { toast(e.message, 'bad'); } });
  if (!teacher) return;
  bind('#new', 'click', () => newAssignment(g)); bind('#drops', 'click', () => dropDialog(g)); bind('#cats', 'click', () => categoriesDialog(g.class.id));
  bind('#post', 'click', () => formDialog('Post grades for a grading period', [{ name: 'p', label: 'Grading period', type: 'select', required: true, options: list(due.periods).map(x => ({ value: x.id,
      label: x.name + (x.posted_at ? `, posted ${day(x.posted_at)}` : '') })) }], 'Post', async f => { if (!f.p) return toast('Load School year and grading periods on Import first.', 'bad');
    const r = await rpc('post_class_grades', { p_class: current, p_period: f.p }); closeDialog(); toast(`${r.posted} posted${r.ungraded ? `, ${r.ungraded} with no grade yet` : ''}.`, 'ok'); gradebook(); },
    'Sends each student\'s average for the work due in that period to your student records office. You can post again if a grade changes.'));
  bind('[data-asg]', 'click', (e, b) => assignmentMenu(g, as.find(a => a.id === b.dataset.asg)));
  bind('[data-g]', 'click', (e, el) => { const [aid, sid] = el.dataset.g.split('|'); gradeDialog(g, as.find(a => a.id === aid), st.find(s => s.id === sid)); });
}

const dropLine = g => { const d = list(g.categories).filter(c => +c.drop); return d.length ? ` Left out of each average: the lowest ${d.map(c => `${+c.drop} in ${esc(c.name)}`).join(', ')}.` : ''; };
function dropDialog(g) {
  formDialog('Leave out the lowest scores', list(g.categories).map((c, i) => ({ name: 'c' + i, label: `${c.name} (${Number(c.weight)}%)`, type: 'number', min: 0, max: 10, step: '1', value: +c.drop || 0 })), 'Save', async f => {
    try { for (const [i, c] of list(g.categories).entries()) { const n = Math.round(+f['c' + i] || 0); if (n !== (+c.drop || 0)) await rpc('set_drop_lowest', { p_category: c.id, p_drop: n }); } }
    catch (e) { return toast(e.message, 'bad'); }
    closeDialog(); toast('Saved', 'ok'); gradebook();
  }, 'How many of each student\'s lowest scores don\'t count. Work you haven\'t graded and excused work are never what is left out, and one score in each category always counts.');
}

async function newAssignment(g) {
  const teks = await sel('standards', 'id,code,statement,staar_designation,active', q => q.order('code'));
  formDialog('New assignment', [
    { name: 't', label: 'Title', required: true, full: true },
    { name: 'c', label: 'Category', type: 'select', options: list(g.categories).map(c => ({ value: c.name, label: `${c.name} (${Number(c.weight)}%)` })) },
    { name: 'p', label: 'Points', type: 'number', value: 100, min: 0, help: 'Leave empty to grade by TEKS mastery or feedback only.' },
    { name: 'd', label: 'Due date', type: 'date', help: 'Due at the district\'s default time.' },
    { name: 'k', label: 'Turned in', type: 'select', options: Object.entries(TURNED_IN).map(([value, label]) => ({ value, label })),
      help: 'In class or nothing to turn in: it is never marked missing automatically.' },
    { name: 's', label: 'TEKS (hold Ctrl or ⌘ to pick several)', type: 'select', full: true, options: teks.filter(x => x.active).map(x => ({ value: x.id,
        label: `${x.code}${x.staar_designation ? ' · ' + x.staar_designation : ''} · ${String(x.statement).slice(0, 80)}` })) },
    { name: 'i', label: 'Instructions', type: 'textarea', full: true },
    { name: 'x', label: 'Files, links or a rubric?', type: 'select', options: [{ value: 'no', label: 'No' }, { value: 'yes', label: 'Add them next' }] },
    { name: 'w', label: 'Who gets it', type: 'select', options: [{ value: 'all', label: 'Everyone in the class' }, { value: 'some', label: 'Students I choose next' }] },
    { name: 'pub', label: 'Post now?', type: 'select', options: [{ value: 'yes', label: 'Post to students now' }, { value: 'no', label: 'Save as a draft' }] }],
    'Save', async f => {
      const picked = [...document.querySelectorAll('#dlgform select[name=s] option:checked')].map(o => o.value);
      const some = f.w === 'some', post = f.pub === 'yes';                    // chosen students: a draft until they are chosen, so nobody else sees it first
      act('save_assignment', { p_class: g.class.id, p_title: f.t, p_instructions: f.i || null, p_category: f.c || null, p_points: f.p === '' ? null : +f.p,
        p_due_date: f.d || null, p_standards: picked, p_publish: post && !some, p_submission_type: f.k }, post && !some ? 'Posted' : 'Saved as a draft')
        .then(async r => { if (!r) return; const next = async () => { if (f.x === 'yes') (await import('./classroom.js')).setUpWork(r.id); };
          if (some) (await import('../class-steps.js')).whoGets({ id: r.id, title: f.t, class: g.class.id }, async () => { if (post) await act('publish_assignment', { p_id: r.id }, 'Posted'); next(); }); else next(); });
    }, 'For a quiz that marks itself, use <a href="#/learning/quizzes">Quizzes</a>.');
  document.querySelector('#dlgform select[name=s]')?.setAttribute('multiple', '');
}

function assignmentMenu(g, a) {
  openDialog(a.title, `<p class="small">${esc(a.category || 'No category')} · ${a.points ?? 'not scored'} pts · ${esc(TURNED_IN[a.submission_type] || '')} · ${a.due_at ? 'due ' + esc(when(a.due_at)) : 'no due date'}</p>
    ${list(a.teks).length ? `<p class="small">TEKS: ${list(a.teks).map(esc).join(', ')}</p>` : ''}
    <p class="formactions">${a.status === 'draft' ? '<button class="primary" id="pub">Post to students</button>' : ''}
      <a class="btn ghost" href="#/learning/${a.kind === 'quiz' ? 'quizzes' : 'grade-work'}/${esc(a.id)}">${a.kind === 'quiz' ? 'Open the quiz' : 'Grade the work'}</a>${a.kind === 'quiz' ? '' : '<button class="ghost" id="files">Files and rubric</button>'}
      <button class="ghost" id="change4">Change it</button>${a.stopped ? '<button class="ghost" id="again4">Give it again</button>' : ''}<button class="ghost" id="who4">Who gets it</button><button class="ghost" id="date4">Another due date for one student</button><button class="ghost" id="copy4">Copy it</button>${a.kind === 'quiz' ? '' : '<button class="ghost" id="groups4">Groups</button>'}${a.kind !== 'quiz' && a.submission_type === 'online' ? '<button class="ghost" id="copies4">A copy for each student</button>' : ''}
      ${!a.released ? '<button class="ghost" id="rel">Release grades to students and families</button>' : ''}${a.stopped ? '' : '<button class="ghost danger" id="gone4">Delete or stop giving it</button>'}</p>`, d => {
    for (const [k, f] of [['change4', changeWork], ['again4', giveAgain], ['date4', studentDates], ['copy4', copyWork], ['gone4', takeBack]]) d.querySelector('#' + k)?.addEventListener('click', () => f(a.id));
    d.querySelector('a.btn').addEventListener('click', closeDialog);
    d.querySelector('#files')?.addEventListener('click', async () => (await import('./classroom.js')).setUpWork(a.id));
    d.querySelector('#who4').addEventListener('click', async () => (await import('../class-steps.js')).whoGets({ id: a.id, title: a.title, class: g.class.id }));
    d.querySelector('#groups4')?.addEventListener('click', async () => (await import('../class-groups.js')).groupsDialog({ id: a.id, title: a.title }));
    d.querySelector('#copies4')?.addEventListener('click', async () => (await import('../class-copies.js')).copiesDialog({ id: a.id, title: a.title }));
    d.querySelector('#pub')?.addEventListener('click', () => act('publish_assignment', { p_id: a.id }, 'Posted'));
    d.querySelector('#rel')?.addEventListener('click', () => act('release_grades', { p_assignment: a.id }, 'Released'));
  });
}

// The district sets how many levels there are (2 to 10). The four words are the four-level scale's; any other scale is numbered
export const masteryLevels = n => Array.from({ length: n }, (_, i) => ({ value: String(i + 1),
  label: n === 4 ? ['1 Beginning', '2 Approaching', '3 Meets', '4 Masters'][i] : i === 0 ? '1 Lowest' : i === n - 1 ? `${n} Highest` : String(i + 1) }));

function gradeDialog(g, a, s) {
  const w = s.work?.[a.id] || {};
  if (a.only_some && !list(a.for).includes(s.id)) return toast(`${a.title} isn't for ${s.name}. Add them under Who gets it.`);
  const teks = list(a.teks), ids = list(a.standards);
  formDialog(`${s.name}: ${a.title}${a.group_work ? ', for this student alone' : ''}`, [
    ...(a.points != null ? [{ name: 'sc', label: `Score (out of ${Number(a.points)})`, type: 'number', step: '0.5', min: 0, value: w.score ?? '' }] : []),
    { name: 'st', label: 'Or', type: 'select', value: w.state === 'missing' ? 'missing' : w.excused ? 'excused' : '',
      options: [{ value: '', label: 'Use the score' }, { value: 'missing', label: 'Mark missing' }, { value: 'excused', label: 'Excuse it (not counted)' }] },
    ...(g.late_rule && (w.late || w.late_waived) ? [{ name: 'lw', label: 'It came in late', type: 'select', value: w.late_waived ? 'no' : 'yes', options: [{ value: 'yes', label: 'Follow the district\'s late rule' }, { value: 'no', label: 'Take nothing off' }] }] : []),
    ...ids.map((id, i) => ({ name: 'm_' + id, label: `TEKS ${teks[i] || ''} mastery`, type: 'select', blank: 'No evidence',
      options: masteryLevels(+g.levels || 4) })),
    { name: 'fb', label: 'Feedback', type: 'textarea', full: true }],
    'Save grade', f => {
      const levels = Object.fromEntries(Object.entries(f).filter(([k, v]) => k.startsWith('m_') && v).map(([k, v]) => [k.slice(2), +v]));
      act('grade_work', { p_assignment: a.id, p_student: s.id, p_score: f.st || f.sc === '' || f.sc == null ? null : +f.sc, p_feedback: f.fb || null,
        p_levels: levels, p_excused: f.st === 'excused', p_missing: f.st === 'missing' }, r => +r.late_percent && f.lw !== 'no' ? `Saved. It counts ${+r.counts} after ${+r.late_percent}% off for lateness.` : 'Saved')
        .then(r => { if (r && f.lw && (f.lw === 'no') !== !!w.late_waived) act('waive_late', { p_assignment: a.id, p_student: s.id, p_waive: f.lw === 'no' }, f.lw === 'no' ? 'Saved. Nothing taken off.' : 'Saved with the late rule'); });
    }, w.state && STATE[w.state]?.[0] ? `Now: ${STATE[w.state][0]}${w.overdue ? ', past the grading window' : ''}.` : '');
}

// ---------------------------------------------------------------- Grading alerts (the teacher's own)
async function gradingAlerts() {
  const r = await rpc('my_grading_alerts');
  const items = list(r.items);
  main().innerHTML = head('Grading alerts', `Work waiting more than ${r.window_days} days for a grade. It doesn't count against students, but they and their families are waiting.`) +
    (items.length ? table(items, [{ h: '', html: i => pill(i.severity === 'high' ? 'Overdue' : 'Due soon', i.severity === 'high' ? 'bad' : 'warn') },
      { h: 'Class', v: i => strip(i.class_name) }, { h: 'Assignment', html: i => `<a href="#" data-c="${esc(i.class)}">${esc(i.title)}</a>` },
      { h: 'Students waiting', num: true, v: i => i.students }, { h: 'Oldest', num: true, v: i => `${i.oldest_days} days` }], { search: false })
      : card('', '<p>Nothing waiting past the window. Thank you.</p>')) +
    `<p class="small muted">${esc(r.basis || '')}</p>`;
  bind('[data-c]', 'click', (e, b) => { current = b.dataset.c; location.hash = '#/learning/gradebook'; });
}

// ---------------------------------------------------------------- Campus (principals and the CAO)
async function campusView() {
  const r = await rpc('campus_grading_timeliness');
  if (r.allowed === false) { main().innerHTML = head('Campus') + `<div class="notice">${esc(r.reason)}</div>`; return; }
  const t = list(r.teachers);
  const late = t.filter(x => +x.overdue_items > 0);
  main().innerHTML = head('Campus', `Grading timeliness by teacher. Work waiting more than ${r.window_days} days for a grade is overdue. It never counts against students.`) +
    kpis([{ label: 'Teachers', value: t.length }, { label: 'Teachers with overdue grading', value: late.length, tone: late.length ? 'warn' : '' },
          { label: 'Assignments overdue', value: `<a href="#" id="allover">${late.reduce((n, x) => n + +x.overdue_items, 0)}</a>` },
          { label: 'Students waiting', value: late.reduce((n, x) => n + +x.overdue_students, 0) }]) +
    table(t, [{ h: 'Teacher', html: x => `<b>${esc(strip(x.teacher))}</b>` }, { h: 'Classes', num: true, v: x => x.classes },
      { h: 'Overdue assignments', html: x => +x.overdue_items ? `<a href="#" class="bad" data-t="${esc(x.person)}">${x.overdue_items}</a>` : '0' },
      { h: 'Students waiting', num: true, v: x => x.overdue_students }, { h: 'Oldest', v: x => x.oldest_days ? `${x.oldest_days} days` : '' }],
      { empty: 'No teachers to show. You see the campuses you work at or lead. If you should see one, ask the Curriculum and Instruction office or your district admin to add you.' }) +
    '<p class="small muted">The window is a district setting (Settings › Teaching and Learning). Texas sets no statewide deadline for entering grades.</p>';
  bind('#allover', 'click', () => openDialog('Overdue grading at your campus', table(late.flatMap(x => list(x.items).map(i => ({ ...i, teacher: x.teacher }))),
    [{ h: 'Teacher', v: i => strip(i.teacher) }, { h: 'Class', v: i => strip(i.class_name) }, { h: 'Assignment', v: i => i.title }, { h: 'Waiting', num: true, v: i => `${i.days} days` }])));
  bind('[data-t]', 'click', (e, b) => { const x = t.find(y => y.person === b.dataset.t);
    openDialog(`${strip(x.teacher)}: overdue grading`, table(list(x.items), [{ h: 'Class', v: i => strip(i.class_name) }, { h: 'Assignment', html: i => `<a href="#" data-c="${esc(i.class)}">${esc(i.title)}</a>` },
      { h: 'Waiting', num: true, v: i => `${i.days} days` }], { search: false }), d => d.querySelectorAll('[data-c]').forEach(a => a.addEventListener('click', ev => {
        ev.preventDefault(); closeDialog(); current = a.dataset.c; location.hash = '#/learning/gradebook'; }))); });
}

// ---------------------------------------------------------------- TEKS and courses
async function teks() {
  const rows = await sel('standards', 'id,framework,code,statement,subject,grade,tac_section,knowledge_skill,student_expectation,breakout,standard_type,staar_designation,course_title,source_url,active', q => q.order('code'));
  main().innerHTML = head('TEKS', 'The standards teachers align work to. The Texas Essential Knowledge and Skills are adopted in 19 TAC (for example Chapter 111, Mathematics): each course is a section with knowledge and skills statements and lettered student expectations.',
      '<button class="primary" id="teaload">Load from TEA</button> <a class="btn ghost" href="#/learning/import">Load from a spreadsheet</a>') +
    table(rows, [{ h: 'Code', html: s => `<b>${esc(s.code)}</b>${s.framework !== 'TEKS' ? `<div class="small muted">${esc(s.framework)}</div>` : ''}` },
      { h: '19 TAC', v: s => [s.tac_section, s.knowledge_skill, s.student_expectation, s.breakout].filter(Boolean).join('') },
      { h: 'Course', v: s => s.course_title || [s.subject, s.grade && `Grade ${s.grade}`].filter(Boolean).join(', ') },
      { h: 'STAAR', html: s => s.staar_designation ? pill(s.staar_designation === 'readiness' ? 'Readiness' : 'Supporting', s.staar_designation === 'readiness' ? 'ok' : '') : '' },
      { h: 'Student expectation', html: s => `${esc(s.statement)}${s.source_url ? ` <a href="${esc(s.source_url)}" target="_blank" rel="noopener" class="small">source</a>` : ''}` }],
      { empty: 'No standards loaded yet. Curriculum and Instruction loads the TEKS from TEA\'s published files (Import › Standards).' }) +
    '<p class="small muted">Load the official text with its 19 TAC section and, when TEA publishes one, its CASE identifier. STAAR readiness and supporting designations come from TEA\'s assessed curriculum documents.</p>';
  bind('#teaload', 'click', () => teaDialog());
}
// TEA's machine-readable TEKS (CASE): the JSON package from TEA's API or the CSV download, read in the browser, then
// loaded through the standards import, which checks every row on the server (save_standard, 0077)
function teaDialog() {
  let parsed = null;
  openDialog('Load the TEKS from TEA', `<p>Download the TEKS for a course or subject from TEA's machine-readable TEKS site,
      <a href="https://teks.texasgateway.org" target="_blank" rel="noopener">teks.texasgateway.org</a>, with the district's account: the CASE JSON package or the CSV.
      Then choose the file here. The official text is loaded exactly as TEA publishes it.</p>
    <p><input type="file" id="teaf" aria-label="TEKS file" accept=".json,.csv,application/json,text/csv"></p><div id="teasum"></div>`, d => {
    const sum = d.querySelector('#teasum');
    const load = async commit => {
      const rows = parsed.rows; let done = 0, errors = 0, bad = [];
      for (let i = 0; i < rows.length; i += 5000) {
        const r = await rpc('import_rows', { p_kind: 'standards', p_rows: rows.slice(i, i + 5000), p_commit: commit, p_filename: parsed.file });
        done += r.rows || 0; errors += r.errors || 0;
        bad = bad.concat(list(r.results).filter(x => !x.ok).slice(0, 10));
      }
      sum.querySelector('#teares').innerHTML = errors ? `<div class="notice">${errors} rows have problems${bad.length ? ': ' + bad.map(x => `row ${x.row}: ${esc(x.message)}`).join('; ') : ''}</div>`
        : `<p>${commit ? `Loaded ${done} standards.` : `All ${done} rows check out.`}</p>`;
      if (!commit && !errors) sum.querySelector('#teago').disabled = false;
      if (commit) toast(`Loaded ${done} TEKS`, 'ok');
    };
    d.querySelector('#teaf').addEventListener('change', async e => {
      const f = e.target.files[0]; if (!f) return;
      try {
        const text = await f.text();
        parsed = /\.json$/i.test(f.name) || /^\s*\{/.test(text) ? parseCasePackage(JSON.parse(text)) : parseCaseCsv(parseCSV(text));
        parsed.file = f.name;
      } catch (err) { sum.innerHTML = problem(err); return; }
      const c = parsed.counts, doc = parsed.document;
      sum.innerHTML = `<p><b>${esc(doc.title || f.name)}</b>${doc.adoption_status ? ' · ' + esc(doc.adoption_status) : ''}${doc.starts ? ' · in effect from ' + esc(day(doc.starts)) : ''}</p>
        <p>${c.knowledge_skill} knowledge and skills statements · ${c.student_expectation} student expectations · ${c.breakout} breakouts
          <span class="small muted">(left out: ${parsed.skipped.container} headings, ${parsed.skipped.other} introductions and notes, ${parsed.skipped.ended} no longer in effect)</span></p>
        ${parsed.warnings.map(w => `<div class="notice">${esc(w)}</div>`).join('')}
        ${table(parsed.rows.slice(0, 6), [{ h: 'Code', v: r => r.code }, { h: '19 TAC', v: r => [r.tac_section, r.knowledge_skill, r.student_expectation, r.breakout].join('') },
          { h: 'Course', v: r => r.course_title || r.grade }, { h: 'Text', v: r => r.statement }], { search: false })}
        <div class="formactions"><button class="ghost" id="teachk">Check</button><button class="primary" id="teago" disabled>Load ${parsed.rows.length}</button></div><div id="teares"></div>`;
      sum.querySelector('#teachk').addEventListener('click', () => load(false).catch(err => toast(err.message, 'bad')));
      sum.querySelector('#teago').addEventListener('click', () => load(true).catch(err => toast(err.message, 'bad')));
    });
  });
}
async function courses() {
  const rows = await sel('courses', 'id,code,title,subject,grade_levels,credit,active', q => q.order('code'));
  main().innerHTML = head('Courses', 'The district\'s course catalog. Classes at each campus are sections of these courses.', '<a class="btn ghost" href="#/learning/import">Load courses</a>') +
    table(rows, [{ h: 'Course', html: c => `<b>${esc(c.code)}</b>` }, { h: 'Title', v: c => c.title }, { h: 'Subject', v: c => c.subject },
      { h: 'Grades', v: c => list(c.grade_levels).join(', ') }, { h: 'Credit', num: true, v: c => c.credit ?? '' }], { empty: 'No courses yet.' });
}

// ---------------------------------------------------------------- Curriculum library (HB 1605)
const TIER = { district: ['District Approved', 'ok'], campus: ['Campus Shared', 'info'], personal: ['Personal', ''] };
const SOURCE = { teacher_developed: 'Teacher-developed', district_developed: 'District-developed', adopted: 'Adopted',
  open_education_resource: 'Open education resource', state_developed: 'State-developed (Bluebonnet)' };
const KINDS = ['unit', 'lesson', 'activity', 'assessment', 'resource', 'scope_and_sequence'];
const kindWord = k => k.replace(/_/g, ' ');
const tierPill = i => i.status === 'pending' ? pill(`Waiting for ${i.requested_tier === 'district' ? 'district' : 'campus'} approval`, 'warn')
  : i.status === 'returned' ? pill('Returned', 'bad') : pill(...TIER[i.tier]);
let libTier = 'All', libQ = '';
async function library() {
  const tierKey = { 'All': null, 'District Approved': 'district', 'Campus Shared': 'campus', 'Mine': 'personal' }[libTier];
  const r = await rpc('curriculum_library', { p_q: libQ || null, p_tier: tierKey });
  const { v: mineOn, e: noConns } = await part(rpc('my_connections'), {});
  r.conns = mineOn.connections || {};
  const items = list(r.items), approve = list(r.to_approve), mine = list(r.mine_pending), reqs = list(r.requests), agr = list(r.agreements);
  const offered = agr.filter(a => a.mine && a.status === 'offered'), running = agr.filter(a => a.can_end && !offered.includes(a));
  main().innerHTML = head('Library', 'District Approved materials, what your campus shares, and your own. Copy anything to make it yours. Each copy says where it came from.',
      `${r.can_write ? '<button class="primary" id="newitem">New material</button>' : ''}
       ${r.can_approve || r.can_manage ? '<button class="ghost" id="askdev">Ask for materials</button> <button class="ghost" id="offer">Offer an agreement</button>' : ''}`) +
    (noConns ? problem(noConns) : '') + (offered.length ? card('Supplemental agreement to sign', offered.map(a => `<div class="needrow"><b>${esc(a.description)}</b>
        <div class="small">${esc(a.scope.map(kindWord).join(' and '))}${a.courses.length ? ' · ' + esc(a.courses.join(', ')) : ''} · ${esc(day(a.starts_on))} to ${esc(day(a.ends_on))}
        ${a.compensation ? ' · ' + esc(a.compensation) : ''} · offered by ${esc(strip(a.offered_by))}</div>
        ${a.extra_duties ? `<div class="small">Extra duties: ${esc(a.extra_duties)}</div>` : ''}
        <button class="primary sm" data-sign="${esc(a.id)}">Sign</button> <button class="ghost sm" data-decline="${esc(a.id)}">Decline</button></div>`).join('') +
        '<p class="small muted">TEC §21.4045: you can\'t be required to use planning time to create or select materials that first cover the TEKS unless you sign an agreement like this. You may always choose to share your own work.</p>') : '') +
    (running.length ? card('Supplemental agreements', table(running, [{ h: 'Agreement', html: a => `<b>${esc(a.description)}</b><div class="small muted">${esc(a.scope.map(kindWord).join(' and '))}${a.courses.length ? ' · ' + esc(a.courses.join(', ')) : ''}</div>` },
      { h: 'Teacher', v: a => strip(a.teacher) }, { h: 'Dates', v: a => `${day(a.starts_on)} to ${day(a.ends_on)}` }, { h: 'Status', html: a => a.status === 'active' ? pill('Signed', 'ok') : pill('Waiting for the teacher', 'warn') },
      { h: '', html: a => `<button class="ghost sm" data-endagr="${esc(a.id)}">End it</button>` }], { search: false })) : '') +
    (approve.length ? card(`Waiting for your approval (${approve.length})`, table(approve, [{ h: 'Material', html: i => `<a href="#" data-open="${esc(i.id)}"><b>${esc(i.title)}</b></a><div class="small muted">${esc(kindWord(i.kind))} · ${esc(i.course || '')}</div>` },
      { h: 'From', v: i => strip(i.owner) }, { h: 'For', v: i => i.requested_tier === 'district' ? 'District Approved' : 'Campus Shared' },
      { h: 'TEKS', v: i => list(i.teks).join(', ') },
      { h: '', html: i => `<button class="primary sm" data-approve="${esc(i.id)}">Approve</button> <button class="ghost sm" data-return="${esc(i.id)}">Return</button>` }], { search: false })) : '') +
    (mine.length ? card('Your submissions', table(mine, [{ h: 'Material', html: i => `<a href="#" data-open="${esc(i.id)}">${esc(i.title)}</a>` }, { h: 'Status', html: tierPill }], { search: false })) : '') +
    (reqs.length ? card('Requests for materials', table(reqs, [{ h: 'What', html: x => `<b>${esc(x.title)}</b>${x.note ? `<div class="small">${esc(x.note)}</div>` : ''}` },
      { h: 'Course', v: x => x.course || '' }, { h: 'Teacher', v: x => strip(x.teacher) }, { h: 'Due', v: x => x.due_on ? day(x.due_on) : '' },
      { h: 'Basis', html: x => x.under_agreement ? pill('Under a signed agreement', 'ok') : '' }, { h: 'Status', v: x => x.status },
      { h: '', html: x => x.status === 'open' && x.mine ? `<button class="ghost sm" data-done="${esc(x.id)}">Done</button>` : '' }], { search: false })) : '') +
    `<div class="libbar">${tabs(['All', 'District Approved', 'Campus Shared', 'Mine'], libTier)}
       <input type="search" id="libq" aria-label="Search the library" placeholder="Search titles, courses or TEKS codes" value="${esc(libQ)}"></div>` +
    (items.length ? `<div class="libgrid">${items.map(i => `<button class="libcard" data-open="${esc(i.id)}">
        <div class="cardhead">${tierPill(i)}${i.sboe_approved ? pill('SBOE approved', 'ok') : ''}</div>
        <h3>${esc(i.title)}</h3><p class="small muted">${esc(kindWord(i.kind))}${i.course ? ' · ' + esc(i.course_title || i.course) : ''} · ${esc(strip(i.owner))}</p>
        ${i.summary ? `<p class="small">${esc(i.summary)}</p>` : ''}
        <p class="small">${list(i.teks).map(c => `<span class="teks">${esc(c)}</span>`).join(' ')}${+i.forks ? ` · ${i.forks} cop${+i.forks === 1 ? 'y' : 'ies'}` : ''}</p></button>`).join('')}</div>`
      : '<div class="empty">Nothing in the library matches.</div>');
  bind('[data-tab]', 'click', (e, b) => { libTier = b.dataset.tab; library(); });
  bind('#libq', 'change', (e, el) => { libQ = el.value.trim(); library(); });
  bind('[data-open]', 'click', (e, b) => openItem(b.dataset.open, r));
  bind('#newitem', 'click', () => itemForm(null));
  bind('[data-approve]', 'click', (e, b) => act('decide_curriculum_item', { p_id: b.dataset.approve, p_decision: 'approve' }, 'Approved and sealed'));
  bind('[data-return]', 'click', (e, b) => formDialog('Return to the author', [{ name: 'n', label: 'What should change', type: 'textarea', full: true, required: true }],
    'Return', f => act('decide_curriculum_item', { p_id: b.dataset.return, p_decision: 'return', p_note: f.n }, 'Returned')));
  bind('[data-done]', 'click', (e, b) => act('finish_development_request', { p_id: b.dataset.done }, 'Marked done'));
  bind('[data-sign]', 'click', (e, b) => formDialog('Sign the agreement', [{ name: 'n', label: 'Type your full name to sign', required: true, full: true }], 'Sign',
    f => act('respond_supplemental_agreement', { p_id: b.dataset.sign, p_accept: true, p_typed_name: f.n }, 'Signed')));
  bind('[data-decline]', 'click', (e, b) => act('respond_supplemental_agreement', { p_id: b.dataset.decline, p_accept: false }, 'Declined'));
  bind('[data-endagr]', 'click', (e, b) => formDialog('End this agreement', [], 'End it', () => act('end_supplemental_agreement', { p_id: b.dataset.endagr }, 'Ended'),
    'It stops today. Work already asked for under it stays on the list. A new agreement can be offered later.'));
  bind('#askdev', 'click', () => formDialog('Ask a teacher for materials', [
    { name: 'e', label: 'Teacher\'s email', type: 'email', required: true }, { name: 'c', label: 'Course number' },
    { name: 't', label: 'What is needed', required: true, full: true }, { name: 'd', label: 'Due', type: 'date' }, { name: 'n', label: 'Note', type: 'textarea', full: true }],
    'Send the request', f => act('request_material_development', { p_teacher_email: f.e, p_course_code: f.c || null, p_title: f.t, p_due: f.d || null, p_note: f.n || null }, 'Requested'),
    'For a foundation course, the teacher needs a signed supplemental agreement first (TEC §21.4045(b)).'));
  bind('#offer', 'click', () => formDialog('Offer a supplemental agreement', [
    { name: 'e', label: 'Teacher\'s email', type: 'email', required: true },
    { name: 's', label: 'Work', type: 'select', options: [{ value: 'initial_lesson_design', label: 'Initial lesson design' }, { value: 'material_selection', label: 'Instructional material selection' }, { value: 'both', label: 'Both' }] },
    { name: 'd', label: 'Description', type: 'textarea', full: true, required: true }, { name: 'c', label: 'Courses (comma-separated numbers)' },
    { name: 'p', label: 'Compensation' }, { name: 'a', label: 'Starts', type: 'date', required: true }, { name: 'b', label: 'Ends', type: 'date', required: true },
    { name: 'x', label: 'Extra noninstructional duties, if any', type: 'textarea', full: true, help: 'TEC §21.4045(c): list them when the teacher carries more than others at the grade.' }],
    'Offer', f => act('offer_supplemental_agreement', { p_teacher_email: f.e, p_scope: f.s === 'both' ? ['initial_lesson_design', 'material_selection'] : [f.s],
      p_description: f.d, p_starts: f.a, p_ends: f.b, p_courses: f.c ? f.c.split(',').map(x => x.trim()).filter(Boolean) : [], p_extra_duties: f.x || null, p_compensation: f.p || null }, 'Offered. The teacher signs it in their library.'),
    'TEC §21.4045(a): for work not normally done during the instructional day and not assigned to every teacher of the subject and grade.'));
}
async function openItem(id, lib) {
  const r = await rpc('curriculum_item', { p_id: id }); const i = r.item;
  const sealed = i.sealed ? `<p class="small">${r.sealed_matches ? '🔒 Sealed' : '⚠ Changed since sealing'} when approved by ${esc(strip(i.approved_by))} on ${esc(day(i.approved_at))} · <code>${esc(i.sealed.slice(0, 12))}</code></p>` : '';
  openDialog(i.title, `<p>${tierPill(i)} ${pill(SOURCE[i.source] || i.source)} ${i.sboe_approved ? pill('SBOE approved (IMRA)', 'ok') : ''}</p>
    <p class="small muted">${esc(kindWord(i.kind))}${i.course ? ' · ' + esc(i.course_title || i.course) : ''} · by ${esc(strip(i.owner))}${i.campus ? ' · ' + esc(strip(i.campus)) : ''}
      · ${i.parent_visible && i.kind !== 'assessment' ? 'parents can review it (TEC §26.006)' : 'not shown to parents'}</p>
    ${i.summary ? `<p>${esc(i.summary)}</p>` : ''}${i.body ? `<div class="itembody">${esc(i.body)}</div>` : ''}
    ${list(i.links).length ? `<p>${linkList(i.links)}</p>` : ''}
    <p class="small">TEKS: ${list(i.teks).map(c => `<span class="teks">${esc(c)}</span>`).join(' ') || 'none tagged'}</p>${sealed}
    ${list(r.lineage).length ? `<p class="small">Copied from ${list(r.lineage).map(a => `${esc(a.title)} (${esc(TIER[a.tier][0])}, ${esc(strip(a.owner))})`).join(' ← ')}</p>` : ''}
    ${+r.forks_total ? `<p class="small">${r.forks_total} fork${+r.forks_total === 1 ? '' : 's'}${list(r.forks).length ? ': ' + list(r.forks).map(f => esc(strip(f.owner))).join(', ') : ''}</p>` : ''}
    <details><summary class="small">History</summary>${table(list(r.history), [{ h: 'When', v: h => day(h.at) }, { h: 'What', v: h => h.action }, { h: 'Who', v: h => strip(h.by) },
      { h: 'Note', v: h => h.note || '' }], { search: false })}</details>
    <div class="formactions">${lib?.can_write ? '<button class="ghost" id="fork">Make my own copy</button>' : ''}
      ${list(lib?.my_classes).length && i.status === 'active' ? `<select id="usecls" aria-label="Class to use it in">${list(lib.my_classes).map(c => `<option value="${esc(c.id)}">${esc(strip(c.name))}</option>`).join('')}</select><button class="ghost" id="use">Use in class</button>` : ''}
      ${i.mine && i.tier === 'personal' && i.status !== 'pending' ? '<button class="ghost" id="edit">Edit</button>' : ''}
      ${i.mine && i.status !== 'pending' && i.tier === 'personal' ? '<button class="ghost" id="subc">Share with my campus</button>' : ''}
      ${i.mine && i.status !== 'pending' && i.tier !== 'district' ? '<button class="ghost" id="subd">Submit for District Approved</button>' : ''}
      ${i.can_approve ? '<button class="primary" id="appr">Approve</button>' : ''}${i.can_retire ? '<button class="ghost" id="retire">Take it off the list</button>' : ''}</div>
    ${i.mine && i.tier === 'personal' && i.status !== 'pending' ? `<div class="formactions attachbar">${Object.keys(PROVIDERS).filter(p => lib?.conns?.[p]?.open).map(p =>
        p === 'canva' ? '<button class="ghost sm" id="canva">New Canva design</button> <button class="ghost sm" data-paste="canva">Link a Canva design</button>'
        : `<button class="ghost sm" data-pick="${p}">Attach from ${PROVIDERS[p]}</button> <button class="ghost sm" data-paste="${p}">Paste a ${PROVIDERS[p]} link</button>`).join(' ')}</div>` : ''}`, d => {
    const on = (sel, fn) => d.querySelector(sel)?.addEventListener('click', fn);
    on('#fork', () => act('fork_curriculum_item', { p_id: id }, 'Copied into your library'));
    on('#use', () => act('use_curriculum_item', { p_item: id, p_class: d.querySelector('#usecls').value }, 'Draft assignment created in the gradebook'));
    on('#edit', () => itemForm(i));
    on('#subc', () => act('submit_curriculum_item', { p_id: id, p_tier: 'campus' }, 'Sent to your campus leader'));
    on('#subd', () => act('submit_curriculum_item', { p_id: id, p_tier: 'district' }, 'Sent to Curriculum and Instruction'));
    on('#retire', () => formDialog('Take it off the list', [{ name: 'n', label: 'Why', full: true }], 'Take it off', f => act('retire_curriculum_item', { p_id: id, p_note: f.n || null }, 'Taken off the list'),
      'Nobody finds it in the library any more. Copies people made, and work already given to a class, stay as they are.'));
    on('#appr', () => act('decide_curriculum_item', { p_id: id, p_decision: 'approve' }, 'Approved and sealed'));
    const attach = async (p, paste) => { const f = await pickFile(p, lib.conns[p], paste); if (f) act('attach_cloud_file', { p_target: 'library_item', p_id: id, p_provider: p, p_file: f }, 'Attached'); };
    d.querySelectorAll('[data-pick]').forEach(b => b.addEventListener('click', () => attach(b.dataset.pick, false)));
    d.querySelectorAll('[data-paste]').forEach(b => b.addEventListener('click', () => attach(b.dataset.paste, true)));
    on('#canva', async () => {
      try { const r = await callFunction('canva', '/design', { item: id, title: i.title, type: i.kind === 'unit' ? 'presentation' : 'doc' }); window.open(r.url, '_blank', 'noopener'); toast('Canva design attached', 'ok'); }
      catch (e) { if (e.detail?.connect) { const s = await callFunction('canva', '/start', { return_to: location.href }); location.href = s.url; } else toast(e.message, 'bad'); }
    });
  });
}
function itemForm(i) {
  formDialog(i ? 'Edit material' : 'New material', [
    { name: 't', label: 'Title', required: true, full: true, value: i?.title },
    { name: 'k', label: 'Kind', type: 'select', options: KINDS.map(k => ({ value: k, label: kindWord(k) })), value: i?.kind || 'lesson' },
    { name: 'c', label: 'Course number', value: i?.course || '' },
    { name: 's', label: 'Summary', type: 'textarea', full: true, value: i?.summary || '' },
    { name: 'b', label: 'Lesson details', type: 'textarea', full: true, value: i?.body || '' },
    { name: 'x', label: 'TEKS codes (comma-separated)', full: true, value: list(i?.teks).join(', ') },
    { name: 'u', label: 'Link (https)', value: list(i?.links)[0]?.url || '' }, { name: 'ul', label: 'Link label', value: list(i?.links)[0]?.label || '' },
    { name: 'o', label: 'Order in the course', type: 'number', value: i?.unit_order ?? '' },
    { name: 'v', label: 'Parents can review it', type: 'select', options: [{ value: 'no', label: 'No (my own work stays private)' }, { value: 'yes', label: 'Yes' }], value: i?.parent_visible ? 'yes' : 'no' }],
    'Save', f => act('save_curriculum_item', { p_id: i?.id || null, p_title: f.t, p_kind: f.k, p_course_code: f.c || null, p_summary: f.s || null, p_body: f.b || null,
      p_links: f.u ? [{ url: f.u, label: f.ul || 'Open' }] : null, p_teks: f.x ? f.x.split(',').map(x => x.trim()).filter(Boolean) : null,
      p_unit_order: f.o ? +f.o : null, p_parent_visible: f.v === 'yes' }, 'Saved to your library'),
    'Your materials are yours. No one can require you to publish what you made to the parent portal (TEC §31.154(c)).');
}

// ---------------------------------------------------------------- TEKS coverage and the annual certification (TEC §31.1011)
async function coverage() {
  const r = await rpc('materials_coverage'); const cs = list(r.courses);
  const full = cs.filter(c => +c.standards && +c.covered === +c.standards).length;
  main().innerHTML = head('TEKS coverage', esc(r.basis), '<button class="primary" id="cert">Record the certification</button>') +
    kpis([{ label: 'Courses with standards', value: cs.length }, { label: 'Fully covered', value: full, tone: full === cs.length ? 'ok' : '' },
          { label: 'TEKS not covered', value: cs.reduce((n, c) => n + list(c.missing).length, 0), tone: cs.some(c => list(c.missing).length) ? 'warn' : '' }]) +
    table(cs, [{ h: 'Course', html: c => `<b>${esc(c.title)}</b><div class="small muted">${esc(c.course)} · ${esc(c.subject || '')}${c.foundation ? ' · foundation' : ''}</div>` },
      { h: 'Covered', html: c => `<a href="#" data-cov="${esc(c.course)}" class="${+c.covered < +c.standards ? 'bad' : ''}">${c.covered} of ${c.standards}</a>` },
      { h: 'District Approved materials', html: c => list(c.materials).map(m => `${esc(m.title)}${m.sboe_approved ? ' ' + pill('SBOE', 'ok') : ''}`).join('<br>') || '<span class="muted">none</span>' }]) +
    card('Certifications on record', table(list(r.certifications), [{ h: 'Year', v: x => x.year }, { h: 'Subject', v: x => x.subject }, { h: 'Grades', v: x => x.grade_band },
      { h: 'All TEKS covered', html: x => x.covers_all ? pill('Yes', 'ok') : pill('No', 'warn') }, { h: 'Board meeting', v: x => x.board_meeting ? day(x.board_meeting) : '' },
      { h: 'By', v: x => strip(x.by) }], { empty: 'None recorded this year.' })) +
    '<p class="small muted">TEA asks districts to discuss the certification with the board in an open, public-noticed meeting, recommended by May 1 (TEA guidance). This records what the district certified; it does not file with TEA.</p>';
  bind('[data-cov]', 'click', (e, b) => { const c = cs.find(x => x.course === b.dataset.cov);
    openDialog(`${c.title}: TEKS not covered`, list(c.missing).length ? table(list(c.missing), [{ h: 'Code', v: m => m.code }, { h: 'Statement', v: m => m.statement }], { search: false })
      : '<p>Every standard for this course is tagged in a District Approved material.</p>'); });
  bind('#cert', 'click', () => formDialog('Record the certification', [
    { name: 's', label: 'Subject', required: true, value: cs[0]?.subject || '' }, { name: 'g', label: 'Grade band', required: true, placeholder: 'K-5, 6-8 or 9-12' },
    { name: 'c', label: 'Materials cover every TEKS', type: 'select', options: [{ value: 'yes', label: 'Yes' }, { value: 'no', label: 'No' }] },
    { name: 'm', label: 'Board meeting', type: 'date' }, { name: 'n', label: 'Note', type: 'textarea', full: true }],
    'Record', f => act('record_materials_certification', { p_subject: f.s, p_grade_band: f.g, p_covers_all: f.c === 'yes', p_board_meeting: f.m || null, p_note: f.n || null }, 'Recorded'),
    'The coverage shown now is saved with the record.'));
}

// ---------------------------------------------------------------- Material reviews (TEC §26.0061, §31.0252)
const REVIEW = { received: ['Waiting for the board', 'warn'], granted: ['Review granted', 'info'], denied: ['Denied', ''], completed: ['Completed', 'ok'] };
async function materialReviews() {
  const r = await rpc('material_reviews'); const rq = list(r.requests);
  main().innerHTML = head('Material reviews', esc(r.basis), r.can_decide ? '<button class="ghost" id="pet">Record a petition</button>' : '') +
    table(rq, [{ h: 'No.', v: x => x.no }, { h: 'From', html: x => x.source === 'petition' ? `Petition · ${esc(x.percent)}%` : esc(x.parent || 'Parent') },
      { h: 'Campus', v: x => strip(x.campus) }, { h: 'Subject', v: x => `${x.subject}, grade ${x.grade}` },
      { h: 'Reason', html: x => `${esc(x.reason || '')}${x.reviewed_this_year && x.status === 'received' ? '<div class="small warn">Already reviewed this school year (TEC §26.0061(d))</div>' : ''}${x.required && x.status === 'granted' ? '<div class="small">Required by petition</div>' : ''}` },
      { h: 'Status', html: x => pill(...(REVIEW[x.status] || [x.status, ''])) },
      { h: 'Decision or result', html: x => `${esc(x.decision || '')}${x.outcome ? `<div class="small"><b>${esc(x.reviewer)}:</b> ${esc(x.outcome)}</div>` : ''}` },
      { h: '', html: x => !r.can_decide ? '' : x.status === 'received' ? `<button class="ghost sm" data-dec="${esc(x.id)}">Board decision</button>`
          : x.status === 'granted' ? `<button class="ghost sm" data-done="${esc(x.id)}">Record result</button>` : '' }], { empty: 'No review requests.' });
  bind('[data-dec]', 'click', (e, b) => formDialog('The board\'s decision', [
    { name: 's', label: 'Decision', type: 'select', options: [{ value: 'granted', label: 'Granted' }, { value: 'denied', label: 'Denied' }] },
    { name: 'm', label: 'Board meeting', type: 'date' }, { name: 'n', label: 'Reason', type: 'textarea', full: true, required: true }],
    'Record', f => act('decide_material_review', { p_id: b.dataset.dec, p_status: f.s, p_board_meeting: f.m || null, p_note: f.n }, 'Recorded')));
  bind('[data-done]', 'click', (e, b) => formDialog('Review result', [
    { name: 'w', label: 'Reviewer', required: true, placeholder: 'Education service center or approved provider' },
    { name: 'o', label: 'Result', type: 'textarea', full: true, required: true }],
    'Record', f => act('complete_material_review', { p_id: b.dataset.done, p_reviewer: f.w, p_outcome: f.o }, 'Recorded'), 'TEC §31.0252(d).'));
  bind('#pet', 'click', () => formDialog('Record a petition', [
    { name: 'c', label: 'Campus', type: 'select', options: list(r.campuses).map(c => ({ value: c.key, label: strip(c.name) })) },
    { name: 's', label: 'Subject', required: true }, { name: 'g', label: 'Grade', required: true },
    { name: 'p', label: 'Share of the campus\'s students whose parents signed (%)', type: 'number', required: true, min: 0 },
    { name: 'd', label: 'A majority of the board denied it', type: 'select', options: [{ value: 'no', label: 'No' }, { value: 'yes', label: 'Yes' }] },
    { name: 'm', label: 'Board meeting', type: 'date' }],
    'Record', f => act('record_review_petition', { p_campus_key: f.c, p_subject: f.s, p_grade: f.g, p_percent: +f.p, p_board_denied: f.d === 'yes', p_board_meeting: f.m || null },
      x => x.required ? 'Recorded. The review is required (TEC §26.0061(c)).' : 'Recorded'),
    'At 25 percent or more the board must review, unless the petition is from fewer than half and a majority of the board denies it.'));
}

// ---------------------------------------------------------------- Progress notices (TEC §28.022), the teacher's side
const NOTICE = { draft: ['Draft', ''], sent: ['Waiting for signature', 'warn'], acknowledged: ['Signed', 'ok'], exempt: ['Exempt', ''] };
const noticePill = n => n.overdue ? pill('Signature overdue', 'bad') : pill(...(NOTICE[n.status] || [n.status, '']));
async function progressNotices() {
  const r = await rpc('my_progress_notices');
  const needed = list(r.needed), notices = list(r.notices);
  const byClass = [...new Map(needed.map(n => [n.class, n.class_name])).entries()];
  const drafts = notices.filter(n => n.status === 'draft');
  main().innerHTML = head('Progress notices', `Students below ${r.threshold} in a foundation subject get a notice for a parent to sign, ${r.schedule === 'fourth_week_of_nine_weeks' ? 'during the fourth week of each nine-week grading period' : 'at least every three weeks'} (TEC §28.022(a)(3)). Only grades you've entered count.`,
      drafts.length ? `<button class="primary" id="sendall">Send ${drafts.length} draft${drafts.length === 1 ? '' : 's'}</button>` : '') +
    (needed.length ? card('Need a notice', `${byClass.map(([cid, name]) => `<div class="needrow"><b>${esc(strip(name))}</b>: ${needed.filter(n => n.class === cid).map(n => `${esc(n.student)} (${n.average})`).join(', ')}
        <button class="ghost sm" data-draft="${esc(cid)}">Draft notices</button></div>`).join('')}<p class="small muted">Drafts go nowhere until you send them. Add a comment first if you like.</p>`)
      : card('', '<p>No student needs a notice right now.</p>')) +
    card('Notices', table(notices, [{ h: 'No.', v: n => n.no }, { h: 'Student', v: n => n.student }, { h: 'Class', v: n => strip(n.class_name) },
      { h: 'Average', num: true, v: n => n.average }, { h: 'Status', html: n => noticePill(n) },
      { h: 'Sent', v: n => n.sent_at ? day(n.sent_at) : '' },
      { h: 'Signed', html: n => n.ack_at ? `${esc(day(n.ack_at))} <span class="small muted">${esc(n.ack_method || '')}</span>` : '' },
      { h: 'Parent', html: n => `${n.conference ? pill('Asked for a conference', 'warn') : ''}${n.parent_comment ? `<div class="small">"${esc(n.parent_comment)}"</div>` : ''}` },
      { h: '', html: n => n.status === 'draft' ? `<button class="ghost sm" data-edit="${esc(n.id)}">Comment</button> <button class="ghost sm" data-send="${esc(n.id)}">Send</button>`
          : n.status === 'sent' ? `<button class="ghost sm" data-paper="${esc(n.id)}">Paper returned</button>` : '' }], { empty: 'No notices in the last 120 days.' })) +
    `<p class="small muted">Parents sign in the family portal (TEC §28.022(e)) or on paper (§28.022(b)). After ${r.return_days} days an unsigned notice shows as overdue.</p>`;
  bind('[data-draft]', 'click', (e, b) => act('draft_progress_notices', { p_class: b.dataset.draft }, 'Drafted'));
  bind('#sendall', 'click', () => act('send_progress_notices', { p_ids: drafts.map(n => n.id) }, 'Sent to parents'));
  bind('[data-send]', 'click', (e, b) => act('send_progress_notices', { p_ids: [b.dataset.send] }, 'Sent to parents'));
  bind('[data-edit]', 'click', (e, b) => { const n = notices.find(x => x.id === b.dataset.edit);
    formDialog('Comment for the parent', [{ name: 'c', label: 'Comment', type: 'textarea', full: true, value: n.comment || '' }], 'Save',
      f => act('update_progress_notice', { p_id: n.id, p_comment: f.c }, 'Saved')); });
  bind('[data-paper]', 'click', (e, b) => paperDialog(b.dataset.paper));
}
function paperDialog(id) {
  formDialog('Paper notice returned', [{ name: 's', label: 'Parent who signed', required: true, full: true },
    { name: 'k', label: 'They asked for a conference', type: 'select', options: [{ value: 'no', label: 'No' }, { value: 'yes', label: 'Yes' }] }],
    'Record it', f => act('record_handwritten_notice', { p_id: id, p_signer: f.s, p_conference: f.k === 'yes' }, 'Recorded'),
    'The handwritten option is always available (TEC §28.022(e)). Scan the signed page into the student\'s folder if your campus does.');
}

// ---------------------------------------------------------------- Notice tracker (campus office and leaders)
async function noticeTracker() {
  const r = await rpc('notice_tracker');
  if (r.allowed === false) { main().innerHTML = head('Notice tracker') + `<div class="notice">${esc(r.reason)}</div>`; return; }
  const t = list(r.teachers), tw = list(r.twelve_week);
  const sum = k => t.reduce((n, x) => n + +x[k], 0);
  main().innerHTML = head('Notice tracker', 'Three-week notices by teacher and the 12-week notices for every student (TEC §28.022). Every count opens the notices behind it.',
      list(r.campuses).map(c => `<button class="ghost" data-tw="${esc(c.key)}">Draft 12-week notices: ${esc(strip(c.name))}</button>`).join(' ')) +
    kpis([{ label: 'Students needing a notice', value: sum('needed'), tone: sum('needed') ? 'warn' : '' }, { label: 'Waiting for signature', value: sum('sent') },
          { label: 'Signature overdue', value: sum('overdue'), tone: sum('overdue') ? 'warn' : '' }, { label: 'Signed', value: sum('signed') }]) +
    table(t, [{ h: 'Teacher', html: x => `<b>${esc(strip(x.teacher))}</b>` },
      { h: 'Need a notice', html: x => +x.needed ? `<span class="bad">${x.needed}</span>` : '0' }, { h: 'Drafts', num: true, v: x => x.draft },
      { h: 'Waiting', num: true, v: x => x.sent }, { h: 'Overdue', html: x => +x.overdue ? `<a href="#" class="bad" data-t="${esc(x.person)}">${x.overdue}</a>` : '0' },
      { h: 'Signed', html: x => +x.signed ? `<a href="#" data-t="${esc(x.person)}">${x.signed}</a>` : '0' }]) +
    card('12-week notices', table(tw, [{ h: 'No.', v: n => n.no }, { h: 'Student', v: n => n.student }, { h: 'Status', html: n => noticePill(n) },
      { h: 'Sent', v: n => n.sent_at ? day(n.sent_at) : '' },
      { h: '', html: n => n.status === 'draft' ? `<button class="ghost sm" data-send="${esc(n.id)}">Send</button>`
          : n.status === 'sent' ? `<button class="ghost sm" data-paper="${esc(n.id)}">Paper returned</button> <button class="ghost sm" data-ex="${esc(n.id)}">Exempt</button>` : '' }],
      { empty: 'None in the last 120 days.' }));
  bind('[data-tw]', 'click', (e, b) => act('draft_twelve_week_notices', { p_campus_key: b.dataset.tw }, 'Drafted'));
  bind('[data-send]', 'click', (e, b) => act('send_progress_notices', { p_ids: [b.dataset.send] }, 'Sent to parents'));
  bind('[data-paper]', 'click', (e, b) => paperDialog(b.dataset.paper));
  bind('[data-ex]', 'click', (e, b) => formDialog('Exempt from the notice', [{ name: 'r', label: 'TEC §28.022(c)', type: 'select', full: true, options: [
      { value: '18_living_apart', label: '18 or older and lives apart from parents' }, { value: 'married', label: 'Married' },
      { value: 'minority_removed', label: 'Disabilities of minority removed' }] }], 'Mark exempt',
    f => act('exempt_progress_notice', { p_id: b.dataset.ex, p_reason: f.r }, 'Marked exempt')));
  bind('[data-t]', 'click', (e, b) => { const x = t.find(y => y.person === b.dataset.t);
    openDialog(`${strip(x.teacher)}: notices`, table(list(x.items), [{ h: 'No.', v: n => n.no }, { h: 'Student', v: n => n.student }, { h: 'Class', v: n => strip(n.class_name) },
      { h: 'Average', num: true, v: n => n.average }, { h: 'Status', html: n => noticePill(n) }, { h: 'Sent', v: n => n.sent_at ? day(n.sent_at) : '' }], { search: false })); });
}

// ---------------------------------------------------------------- Eligibility (TEC §33.081)
let period = null;
async function eligibility() {
  const r = await rpc('eligibility_watch', { p_session: period });
  if (r.allowed === false) { main().innerHTML = head('Eligibility') + `<div class="notice">${esc(r.reason)}</div>`; return; }
  const p = r.period, st = list(r.students);
  main().innerHTML = head('Eligibility', esc(r.basis),
      `<select id="per" aria-label="Grading period">${list(r.periods).map(x => `<option value="${esc(x.id)}" ${p && x.id === p.id ? 'selected' : ''}>${esc(x.name)}</option>`).join('')}</select>`) +
    (p ? `<p>${esc(p.name)}: ${esc(day(p.starts_on))} to ${esc(day(p.ends_on))}. ${p.ended ? '<b>Ended: review each student.</b>' : 'In progress: this is a watch list. Decisions come after the period ends.'}</p>` : '<p>No grading periods yet.</p>') +
    table(st, [{ h: 'Student', html: x => `<b>${esc(x.name)}</b><div class="small muted">${esc(x.local_id)} · grade ${esc(x.grade || '')}</div>` },
      { h: 'Below 70', html: x => list(x.classes).map(c => `${esc(strip(c.class))}: <b class="bad">${esc(c.average)}</b>`).join('<br>') },
      { h: 'Decision', html: x => x.decision ? `${pill(x.decision.status === 'ineligible' ? 'Ineligible' : 'Eligible', x.decision.status === 'ineligible' ? 'bad' : 'ok')}<div class="small">${esc(x.decision.note)} · ${esc(strip(x.decision.by))}</div>` : '' },
      { h: '', html: x => p?.ended ? `<button class="ghost sm" data-dec="${esc(x.student)}">${x.decision ? 'Change' : 'Decide'}</button>` : '' }],
      { empty: 'No student is below 70 in an academic class.' }) +
    '<p class="small muted">Courses the district identifies under TEC §33.081(d-1) aren\'t counted. A suspension lasts at least three school weeks; UIL counts a school week as five class days. Grades not entered yet never count.</p>';
  bind('#per', 'change', (e, el) => { period = el.value; eligibility(); });
  bind('[data-dec]', 'click', (e, b) => formDialog('Eligibility decision', [
    { name: 's', label: 'Decision', type: 'select', options: [{ value: 'ineligible', label: 'Ineligible for at least three school weeks' }, { value: 'eligible', label: 'Eligible' }] },
    { name: 'n', label: 'Basis', type: 'textarea', full: true, required: true, placeholder: 'For example: Math average 62 at the end of Six weeks 2.' }],
    'Record', f => act('decide_eligibility', { p_student: b.dataset.dec, p_session: p.id, p_status: f.s, p_note: f.n }, 'Recorded')));
}

export default {
  'My classes': myClasses,
  Gradebook: gradebook,
  'Grading alerts': gradingAlerts,
  Campus: campusView,
  'Progress notices': progressNotices,
  'Notice tracker': noticeTracker,
  Eligibility: eligibility,
  Library: library,
  'TEKS coverage': coverage,
  'Material reviews': materialReviews,
  TEKS: teks,
  Courses: courses,
};
