// Teaching and Learning Stack (Chief Academic Officer): the teacher's daily loop, the gradebook with TEKS, grading
// alerts, the principal's campus view, and the district's TEKS and course catalog.
// The rule this stack keeps: work a teacher hasn't graded yet never counts against a student and never shows as a zero.
// Every write is a server function that checks the person; this file only shows and asks.
import { main, esc, rpc, sel, act, pill, table, head, card, kpis, day, when, bind, formDialog, openDialog, closeDialog, toast } from '../ui.js';

const list = v => Array.isArray(v) ? v : [];
const strip = s => String(s || '').replace(/ \((demo|synthetic)\)/g, '');
const STATE = {
  graded: ['', ''], excused: ['Excused', ''], missing: ['Missing', 'bad'], submitted: ['Turned in', 'warn'], submitted_late: ['Turned in late', 'warn'],
  returned: ['Returned', ''], not_graded: ['Not graded yet', 'warn'], draft: ['Draft', ''], not_started: ['', ''],
};
const TURNED_IN = { online: 'Online', in_class: 'In class (paper)', none: 'Nothing to turn in' };
const short = d => d ? new Date(d).toLocaleDateString('en-US', { month: 'short', day: 'numeric' }) : '';
let current = null;   // the class open in the gradebook

// A cell: the score if graded; otherwise what is happening, never a zero
function cell(w, a) {
  if (!w) return '';
  if (w.state === 'graded' && w.score != null) return `<b>${esc(Number(w.score))}</b>${w.late ? ' <span class="small muted">late</span>' : ''}`;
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
  const [c, al] = await Promise.all([classesFor(), rpc('my_grading_alerts').catch(() => ({ items: [] }))]);
  const high = list(al.items).filter(i => i.severity === 'high');
  main().innerHTML = head('My classes', 'Post, collect and grade from here. Work you haven\'t graded yet never counts against a student.') +
    (high.length ? `<div class="alertbar high"><b>${high.length} assignment${high.length === 1 ? '' : 's'} past the ${al.window_days}-day grading window.</b>
       Families and students are waiting. <a href="#/learning/grading-alerts">See what to grade</a></div>` : '') +
    (c.teaching.length ? `<div class="classgrid">${c.teaching.map(k => `<a class="card classcard" href="#" data-open="${esc(k.id)}">
        <h2>${esc(strip(k.name))}</h2><p class="small">${esc(strip(k.campus))}${k.period ? ` · Period ${esc(k.period)}` : ''}</p>
        <p>${k.students} student${k.students === 1 ? '' : 's'}${k.to_grade ? ` · <b>${k.to_grade} to grade</b>` : ''}</p></a>`).join('')}</div>`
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
  const overdue = as.filter(a => a.overdue).length;
  main().innerHTML = head('Gradebook', `${esc(strip(g.class.course))} · ${esc(strip(g.class.campus))}${g.class.period ? ` · Period ${esc(g.class.period)}` : ''}${teacher ? '' : ' · <b>read-only, logged</b>'}`,
      `<select id="pick">${all.map(x => `<option value="${esc(x.id)}" ${x.id === current ? 'selected' : ''}>${esc(strip(x.name))}</option>`).join('')}</select>
       ${teacher ? '<button class="primary" id="new">New assignment</button>' : ''}`) +
    (overdue ? `<div class="alertbar high"><b>${overdue} assignment${overdue === 1 ? '' : 's'} with work waiting more than ${g.window_days} days for a grade.</b> Ungraded work isn't in any average.</div>` : '') +
    kpis([{ label: 'Students', value: st.length }, { label: 'Assignments', value: as.length },
          { label: 'Below passing', value: `<a href="#" id="low">${st.filter(s => s.average != null && s.average < g.passing).length}</a>`, sub: `under ${g.passing}` },
          { label: 'Missing work', value: `<a href="#" id="miss">${st.reduce((n, s) => n + (+s.missing || 0), 0)}</a>` }]) +
    `<div class="tablewrap gbwrap"><table class="gb"><thead><tr><th class="sticky">Student</th><th class="num">Average</th>
      ${as.map(a => `<th class="${a.overdue ? 'overdue' : ''}" title="${esc(a.category || '')} · ${a.points ?? ''} pts · ${esc(TURNED_IN[a.submission_type] || '')}">
        ${teacher ? `<a href="#" data-asg="${esc(a.id)}">${esc(a.title)}</a>` : esc(a.title)}<div class="small">${a.due_at ? 'Due ' + short(a.due_at) : 'No due date'}${a.status === 'draft' ? ' · draft' : ''}</div>
        ${list(a.teks).length ? `<div class="small teks">${list(a.teks).map(esc).join(', ')}</div>` : ''}${a.overdue ? '<div class="small bad">Grading overdue</div>' : ''}</th>`).join('')}</tr></thead>
    <tbody>${st.map(s => `<tr><th class="sticky">${esc(s.name)}${s.missing ? ` <span class="small bad">${s.missing} missing</span>` : ''}</th>
      <td class="num ${s.average != null && s.average < g.passing ? 'bad' : ''}">${s.average ?? '<span class="small muted">no grades yet</span>'}</td>
      ${as.map(a => `<td class="gbc ${teacher ? 'edit' : ''}" ${teacher ? `data-g="${esc(a.id)}|${esc(s.id)}"` : ''}>${cell(s.work?.[a.id], a)}</td>`).join('')}</tr>`).join('')}</tbody></table></div>
    <p class="small muted">Averages count only grades you've entered${'' /* plus missing work if the district counts it */}. "Not graded yet" and "Turned in" never count as zero.
      Grades reflect mastery and no minimum grade is required (TEC §28.0216). Below ${g.passing} at the end of a grading period affects extracurricular eligibility (TEC §33.081).</p>` +
    (st.some(s => list(s.mastery).length) ? card('TEKS mastery', table(st, [{ h: 'Student', v: s => s.name },
      ...[...new Map(st.flatMap(s => list(s.mastery)).map(m => [m.code, m])).values()].map(m => ({ h: m.code, html: s => {
        const x = list(s.mastery).find(y => y.code === m.code); return x ? `<span title="${x.evidence} piece${x.evidence === 1 ? '' : 's'} of evidence">${esc(x.level)}</span>` : ''; } }))],
      { search: false })) : '');
  bind('#pick', 'change', (e, el) => { current = el.value; gradebook(); });
  bind('#low', 'click', () => openDialog('Below passing', table(st.filter(s => s.average != null && s.average < g.passing), [{ h: 'Student', v: s => s.name }, { h: 'Average', num: true, v: s => s.average }])));
  bind('#miss', 'click', () => openDialog('Missing work', table(st.flatMap(s => as.filter(a => s.work?.[a.id]?.state === 'missing').map(a => ({ s: s.name, a: a.title, d: a.due_at }))),
    [{ h: 'Student', k: 's' }, { h: 'Assignment', k: 'a' }, { h: 'Due', v: r => day(r.d) }])));
  if (!teacher) return;
  bind('#new', 'click', () => newAssignment(g));
  bind('[data-asg]', 'click', (e, b) => assignmentMenu(g, as.find(a => a.id === b.dataset.asg)));
  bind('[data-g]', 'click', (e, el) => { const [aid, sid] = el.dataset.g.split('|'); gradeDialog(g, as.find(a => a.id === aid), st.find(s => s.id === sid)); });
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
    { name: 'pub', label: 'Post now?', type: 'select', options: [{ value: 'yes', label: 'Post to students now' }, { value: 'no', label: 'Save as a draft' }] }],
    'Save', async f => {
      const picked = [...document.querySelectorAll('#dlgform select[name=s] option:checked')].map(o => o.value);
      act('save_assignment', { p_class: g.class.id, p_title: f.t, p_instructions: f.i || null, p_category: f.c || null, p_points: f.p === '' ? null : +f.p,
        p_due_date: f.d || null, p_standards: picked, p_publish: f.pub === 'yes', p_submission_type: f.k }, f.pub === 'yes' ? 'Posted' : 'Saved as a draft');
    });
  document.querySelector('#dlgform select[name=s]')?.setAttribute('multiple', '');
}

function assignmentMenu(g, a) {
  openDialog(a.title, `<p class="small">${esc(a.category || 'No category')} · ${a.points ?? 'not scored'} pts · ${esc(TURNED_IN[a.submission_type] || '')} · ${a.due_at ? 'due ' + esc(when(a.due_at)) : 'no due date'}</p>
    ${list(a.teks).length ? `<p class="small">TEKS: ${list(a.teks).map(esc).join(', ')}</p>` : ''}
    <p class="formactions">${a.status === 'draft' ? '<button class="primary" id="pub">Post to students</button>' : ''}
      ${!a.released ? '<button class="ghost" id="rel">Release grades to students and families</button>' : ''}</p>`, d => {
    d.querySelector('#pub')?.addEventListener('click', () => act('publish_assignment', { p_id: a.id }, 'Posted'));
    d.querySelector('#rel')?.addEventListener('click', () => act('release_grades', { p_assignment: a.id }, 'Released'));
  });
}

function gradeDialog(g, a, s) {
  const w = s.work?.[a.id] || {};
  const teks = list(a.teks), ids = list(a.standards);
  formDialog(`${s.name}: ${a.title}`, [
    ...(a.points != null ? [{ name: 'sc', label: `Score (out of ${Number(a.points)})`, type: 'number', step: '0.5', min: 0, value: w.score ?? '' }] : []),
    { name: 'st', label: 'Or', type: 'select', value: w.state === 'missing' ? 'missing' : w.excused ? 'excused' : '',
      options: [{ value: '', label: 'Use the score' }, { value: 'missing', label: 'Mark missing' }, { value: 'excused', label: 'Excuse it (not counted)' }] },
    ...ids.map((id, i) => ({ name: 'm_' + id, label: `TEKS ${teks[i] || ''} mastery`, type: 'select', blank: 'No evidence',
      options: ['1', '2', '3', '4'].map(v => ({ value: v, label: { 1: '1 Beginning', 2: '2 Approaching', 3: '3 Meets', 4: '4 Masters' }[v] })) })),
    { name: 'fb', label: 'Feedback', type: 'textarea', full: true }],
    'Save grade', f => {
      const levels = Object.fromEntries(Object.entries(f).filter(([k, v]) => k.startsWith('m_') && v).map(([k, v]) => [k.slice(2), +v]));
      act('grade_work', { p_assignment: a.id, p_student: s.id, p_score: f.st || f.sc === '' || f.sc == null ? null : +f.sc, p_feedback: f.fb || null,
        p_levels: levels, p_excused: f.st === 'excused', p_missing: f.st === 'missing' }, 'Saved');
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
      { h: 'Students waiting', num: true, v: x => x.overdue_students }, { h: 'Oldest', v: x => x.oldest_days ? `${x.oldest_days} days` : '' }]) +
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
      '<a class="btn ghost" href="#/learning/import">Load TEKS from a file</a>') +
    table(rows, [{ h: 'Code', html: s => `<b>${esc(s.code)}</b>${s.framework !== 'TEKS' ? `<div class="small muted">${esc(s.framework)}</div>` : ''}` },
      { h: '19 TAC', v: s => [s.tac_section, s.knowledge_skill, s.student_expectation, s.breakout].filter(Boolean).join('') },
      { h: 'Course', v: s => s.course_title || [s.subject, s.grade && `Grade ${s.grade}`].filter(Boolean).join(', ') },
      { h: 'STAAR', html: s => s.staar_designation ? pill(s.staar_designation === 'readiness' ? 'Readiness' : 'Supporting', s.staar_designation === 'readiness' ? 'ok' : '') : '' },
      { h: 'Student expectation', html: s => `${esc(s.statement)}${s.source_url ? ` <a href="${esc(s.source_url)}" target="_blank" rel="noopener" class="small">source</a>` : ''}` }],
      { empty: 'No standards loaded yet. Curriculum and Instruction loads the TEKS from TEA\'s published files (Import › Standards).' }) +
    '<p class="small muted">Load the official text with its 19 TAC section and, when TEA publishes one, its CASE identifier. STAAR readiness and supporting designations come from TEA\'s assessed curriculum documents.</p>';
}
async function courses() {
  const rows = await sel('courses', 'id,code,title,subject,grade_levels,credit,active', q => q.order('code'));
  main().innerHTML = head('Courses', 'The district\'s course catalog. Classes at each campus are sections of these courses.', '<a class="btn ghost" href="#/learning/import">Load courses</a>') +
    table(rows, [{ h: 'Course', html: c => `<b>${esc(c.code)}</b>` }, { h: 'Title', v: c => c.title }, { h: 'Subject', v: c => c.subject },
      { h: 'Grades', v: c => list(c.grade_levels).join(', ') }, { h: 'Credit', num: true, v: c => c.credit ?? '' }], { empty: 'No courses yet.' });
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
      `<select id="per">${list(r.periods).map(x => `<option value="${esc(x.id)}" ${p && x.id === p.id ? 'selected' : ''}>${esc(x.name)}</option>`).join('')}</select>`) +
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
  TEKS: teks,
  Courses: courses,
};
