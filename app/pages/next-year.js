// Student Records Stack: Next year and Compare (0404, 0407; work order docs/work-orders/2026-12-23-student-record.md).
// Next year moves every student at once: a plan, a rehearsal that saves nothing, a second person, then the start.
// Compare reads the old system's file here in the browser and sends it 1,000 students at a time; no file is kept.
import { main, esc, day, when, rpc, bind, toast, pill, table, kpis, head, card, formDialog, closeDialog } from '../ui.js';
import { list, load, pick, send } from './sis.js';

export const ACTIONS = { next: 'Next grade', same_grade: 'Same grade again', finished: 'Finished here', leaving: 'Leaving the district' };
const SHOW = { changed: 'Set by hand', problems: 'Needs a campus', leaving: 'Leaving', same_grade: 'Same grade again', finished: 'Finishing', all: 'Everyone' };
const s = (n, one, many = one + 's') => `${Number(n || 0).toLocaleString('en-US')} ${n === 1 ? one : many}`;
export const countsLine = c => c ? [s(c.students, 'student'), `${s(c.next, 'moves', 'move')} up`, c.new_campus ? `${s(c.new_campus, 'goes', 'go')} to a new campus` : '', c.same_grade ? `${s(c.same_grade, 'repeats', 'repeat')} a grade` : '', c.finished ? `${s(c.finished, 'finishes', 'finish')}` : '', c.leaving ? `${s(c.leaving, 'leaves', 'leave')}` : ''].filter(Boolean).join(', ') : '';

export async function nextYearPage(at = {}) {
  const r = await load('Next year', 'next_year_overview', { p_year: null, p_campus: at.campus || null, p_show: at.show || 'changed', p_find: at.find || null }); if (!r) return;
  const y = r.year, p = r.plan, from = r.from, kids = list(r.students), paths = list(r.paths), totals = list(r.totals), camps = list(r.campuses), problems = list(p?.problems);
  const again = () => nextYearPage(at);
  const open = p && p.status !== 'Started', openPaths = paths.filter(x => !x.to_id);
  if (!y) { main().innerHTML = head('Next year', 'Moves every student to the next year at once.') + `<div class="notice">There is no year to plan yet. ${r.can_plan ? 'Add next year under Enrollment, then come back here.' : 'Student Services adds it first.'}</div>`; return; }
  const step = !p ? 1 : p.status === 'Draft' ? (problems.length ? 1 : 2) : p.status === 'Approved' ? 3 : 4;
  const says = !p ? (r.can_plan ? `Make the plan for ${y.name}. It changes no student.` : `Student Services hasn't started the plan for ${y.name}.`)
    : p.status === 'Started' ? `${y.name} started ${when(p.started_at)}. ${p.no_undo ? p.no_undo : 'It can still be undone.'}`
    : problems.length ? 'Settle what is listed below, then someone else approves the plan.'
    : p.status === 'Approved' ? (from?.over ? `Approved. Start ${y.name} when the last day's records are in.` : `Approved. ${y.name} can start after ${day(from?.ends_on)}. Rehearse it any time.`)
    : p.mine ? 'Ready to approve. You made or changed it, so someone else approves it.' : 'Ready to approve.';
  const buttons = !r.can_plan ? '' : !p ? '<button class="primary" id="plan">Make the plan</button>'
    : p.status === 'Started' ? (p.no_undo ? '' : '<button class="ghost" id="undo">Undo the start</button>')
    : `<button class="ghost" id="plan">Refresh the plan</button> ${problems.length ? '' : '<button class="ghost" id="rehearse">Rehearse</button>'}
       ${p.status === 'Draft' && !problems.length && !p.mine ? '<button class="primary" id="approve">Approve</button>' : ''}${p.status === 'Approved' && from?.over ? '<button class="primary" id="start">Start the year</button>' : ''}`;
  main().innerHTML = head(`Next year: ${y.name}`, 'Moves every student up a grade, or to the next campus, at once. Rehearse it as often as you like: a rehearsal saves nothing.', buttons) +
    `<ol class="steps">${['Plan', 'Approve', 'Start', 'Done'].map((t, i) => `<li ${i + 1 < step || p?.status === 'Started' ? 'class="done"' : i + 1 === step ? 'class="on" aria-current="step"' : ''}>${t}</li>`).join('')}</ol>
     <p id="ny-say"><b>${esc(says)}</b></p>` +
    (problems.length ? `<div class="alertbar high" role="status">${problems.map(x => `${esc(x.count)} ${esc(x.what)}`).join('<br>')}</div>` : '') +
    `<div id="rehearsed" role="status"></div>` +
    (p ? kpis([{ label: 'Moving up', value: totals.reduce((a, t) => a + t.next, 0) }, { label: 'Same grade again', value: totals.reduce((a, t) => a + t.same_grade, 0) },
      { label: 'Finishing', value: totals.reduce((a, t) => a + t.finished, 0) }, { label: 'Leaving', value: totals.reduce((a, t) => a + t.leaving, 0) }]) : '') +
    (open && (r.grades_open || r.unconfirmed) ? card('Worth finishing first', `<ul>${r.grades_open ? `<li>${s(r.grades_open, 'grading period')} in ${esc(from?.name || 'this year')} still open. Final grades post from closed periods.</li>` : ''}
      ${r.unconfirmed ? `<li>${s(r.unconfirmed, 'family has', 'families have')} not confirmed next year yet. Their students still move.</li>` : ''}</ul>`) : '') +
    (paths.length && open ? card('Where each grade goes', table(paths, [{ h: 'From', v: x => x.campus }, { h: 'Next year\'s grade', v: x => x.grade }, { h: 'Students', v: x => x.students },
      { h: 'Goes to', html: x => x.to_id ? esc(x.to) : pill('Choose a campus', 'bad') },
      { h: '', html: x => r.can_plan ? `<button class="ghost sm" data-path="${x.campus_id}|${esc(x.grade)}|${x.to_id || ''}" aria-label="${x.to_id ? 'Change' : 'Choose'} where grade ${esc(x.grade)} from ${esc(x.campus)} goes">${x.to_id ? 'Change' : 'Choose'}</button>` : '' }], { search: false })) : '') +
    (p ? card('Students', `<form class="row" id="ny-find"><label>Show<select id="ny-show">${Object.entries(SHOW).map(([k, v]) => `<option value="${k}" ${k === (at.show || 'changed') ? 'selected' : ''}>${v}</option>`).join('')}</select></label>
        ${camps.length > 1 ? `<label>Campus<select id="ny-campus"><option value="">All</option>${camps.map(c => `<option value="${c.id}" ${c.id === at.campus ? 'selected' : ''}>${esc(c.name)}</option>`).join('')}</select></label>` : ''}
        <label>Name or number<input id="ny-name" value="${esc(at.find || '')}"></label><button class="ghost">Find</button></form>` +
      table(kids, [{ h: 'Student', html: x => `<b>${esc(x.name)}</b><div class="small muted">${esc(x.number || '')}</div>` }, { h: 'This year', v: x => `Grade ${x.grade || '?'}, ${x.campus}` },
        { h: 'Next year', html: x => `${x.action === 'next' ? `Grade ${esc(x.to_grade || '?')}, ${x.to ? esc(x.to) : pill('No campus yet', 'bad')}` : esc(ACTIONS[x.action])}${x.by_hand ? ' ' + pill('By hand') : ''}` },
        { h: '', html: x => open && r.can_change ? `<button class="ghost sm" data-move="${x.id}" aria-label="Change next year for ${esc(x.name)}">Change</button>` : '' }], { search: false, empty: at.find ? 'Nobody by that name in the plan.' : 'Nobody in this list. Choose another list, or find a student by name.' }) +
      (kids.length >= 300 ? '<p class="small muted">The first 300 are shown. Find a student by name to see the rest.</p>' : '') +
      '<p class="small muted">The reason for keeping a student in a grade is kept with the record. The rules for keeping a student in a grade, and for who may decide it, come from state law and board policy: Pause and confirm.</p>') : '');
  bind('#plan', 'click', () => send('plan_next_year', { p_year: y.id }, x => `${s(x.students, 'student')} in the plan. Choices made by hand were kept.`, again));
  bind('#rehearse', 'click', async (e, b) => {
    b.disabled = true;
    try { const x = await rpc('rehearse_next_year', { p_year: y.id }); if (x.allowed === false) return toast(x.reason, 'bad');
      document.getElementById('rehearsed').innerHTML = card('Rehearsal', `<p><b>It works.</b> ${esc(countsLine(x.counts))}. Nothing was saved.</p>${table(list(x.counts.by_campus), [{ h: 'Campus', v: c => c.campus }, { h: `Students in ${y.name}`, v: c => c.students }], { search: false })}`);
    } catch (err) { toast(err.message, 'bad'); } finally { b.disabled = false; } });
  bind('#approve', 'click', () => send('approve_next_year', { p_year: y.id }, 'Approved', again));
  const typed = (title, word, fn, ok, note) => formDialog(title, [{ name: 'y', label: `Type ${y.name} to go on`, required: true, full: true }], word, f => f.y.trim() !== y.name ? toast(`Type ${y.name} exactly.`, 'bad') : send(fn, { p_year: y.id }, ok, again), note);
  bind('#start', 'click', () => typed(`Start ${esc(y.name)}`, 'Start the year', 'start_next_year', x => `${y.name} started. ${countsLine(x.counts)}.`, `Every student in the plan moves now, last year's classes are put away, and ${esc(y.name)} becomes the current year. It can be undone until attendance or grades are entered in the new year.`));
  bind('#undo', 'click', () => typed(`Undo the start of ${esc(y.name)}`, 'Undo', 'undo_next_year', 'Undone. Everyone is back where they were.', 'Every student goes back to the grade and campus they had. The plan stays, and goes back for approval.'));
  bind('[data-path]', 'click', (e, b) => { const [c, g, to] = b.dataset.path.split('|');
    formDialog(`Where grade ${esc(g)} goes`, [{ name: 'to', label: 'Campus', type: 'select', options: pick(camps), value: to }], 'Save', f => send('set_campus_feeder', { p_year: y.id, p_campus: c, p_grade: g, p_to_campus: f.to }, x => `${s(x.students, 'student')} set`, again), 'Students set by hand keep their own campus.'); });
  bind('[data-move]', 'click', (e, b) => { const x = kids.find(k => k.id === b.dataset.move);
    formDialog(`${esc(x.name)}: ${esc(y.name)}`, [{ name: 'action', label: 'Next year', type: 'select', value: x.action, options: [...Object.entries(ACTIONS).map(([value, label]) => ({ value, label })), ...(x.by_hand ? [{ value: 'auto', label: 'Follow the plan again' }] : [])] },
      { name: 'to', label: 'Campus', type: 'select', blank: 'As the plan has it', options: pick(camps), value: x.by_hand ? x.to_id : '', help: 'Only when the student moves up or stays.' }, { name: 'reason', label: 'Why', type: 'textarea', full: true, help: 'Needed unless the student moves up. Kept with the record.' }], 'Save',
      f => send('set_next_year', { p_year: y.id, p_student: x.id, p_action: f.action, p_to_campus: ['next', 'same_grade'].includes(f.action) ? f.to || null : null, p_reason: f.reason || null }, 'Saved. An approved plan goes back for approval.', again)); });
  const show = () => nextYearPage({ show: document.getElementById('ny-show').value, campus: document.getElementById('ny-campus')?.value || '', find: document.getElementById('ny-name').value.trim() });
  bind('#ny-show', 'change', show); bind('#ny-campus', 'change', show); bind('#ny-find', 'submit', e => { e.preventDefault(); show(); });
}

// ---------------------------------------------------------------- Compare
// The columns we look for, and what other systems tend to call them. Headings are matched without case, spaces or marks.
const COLUMNS = [
  ['student_number', 'Student number', ['studentnumber', 'studentid', 'localid', 'localstudentid', 'otherid', 'namekey', 'id', 'schoolid', 'studentno']],
  ['first_name', 'First name', ['firstname', 'first', 'studentfirstname', 'legalfirstname', 'givenname']],
  ['last_name', 'Last name', ['lastname', 'last', 'studentlastname', 'legallastname', 'surname', 'familyname']],
  ['birth_date', 'Birth date', ['birthdate', 'dateofbirth', 'dob', 'birthday']],
  ['grade', 'Grade', ['grade', 'gradelevel', 'currentgrade', 'gradelvl', 'gr']],
  ['campus_key', 'Campus', ['campuskey', 'campus', 'school', 'campusid', 'entity', 'entityid', 'building', 'schoolcode', 'campuscode']],
  ['status', 'Status', ['status', 'enrollmentstatus', 'studentstatus', 'active', 'activestatus']],
  ['credits_earned', 'Credits earned', ['creditsearned', 'earnedcredits', 'totalcredits', 'credits', 'creditearned', 'totalcreditsearned']]];
const plain = k => k.toLowerCase().replace(/[^a-z0-9]/g, '');
export const matchColumns = heads => Object.fromEntries(COLUMNS.map(([key, , names]) => { const hit = names.map(n => heads.find(h => plain(h) === n)).find(Boolean); return [key, hit || '']; }));
// 8/3/2015, 2015-08-03 and 08-03-15 all become 2015-08-03. Anything else goes as it is, so a person sees it.
export const isoDate = v => { const t = String(v || '').trim(); let m;
  if ((m = /^(\d{4})-(\d{1,2})-(\d{1,2})(?:[T ].*)?$/.exec(t))) return `${m[1]}-${m[2].padStart(2, '0')}-${m[3].padStart(2, '0')}`;
  if ((m = /^(\d{1,2})[/-](\d{1,2})[/-](\d{4}|\d{2})(?: .*)?$/.exec(t))) return `${m[3].length === 4 ? m[3] : (Number(m[3]) > 50 ? '19' : '20') + m[3]}-${m[1].padStart(2, '0')}-${m[2].padStart(2, '0')}`;
  return t; };
export const toCompare = (rows, map) => rows.map(r => Object.fromEntries(Object.entries(map).filter(([, h]) => h).map(([k, h]) => [k, k === 'birth_date' ? isoDate(r[h]) : r[h] ?? '']))).filter(r => r.student_number);
const PIECE = 1000;

export async function comparePage() {
  const r = await load('Compare', 'comparison_history'); if (!r) return;
  const past = list(r.checks);
  main().innerHTML = head('Compare with the old system', 'While two systems run side by side, bring each week\'s student list from the old one. You see what differs, student by student. Nothing is changed, and the file isn\'t kept.') +
    card('This week\'s file', `<form class="row" id="cmp"><label>Student list (CSV or Excel)<input type="file" id="cmpfile" accept=".csv,.xlsx,.xls"></label></form><div id="cmpmap"></div><div id="cmpout" role="status"></div>`) +
    card('Earlier checks', table(past, [{ h: 'When', v: x => when(x.at) }, { h: 'By', v: x => x.by || '' }, { h: 'Students', v: x => x.rows, num: true }, { h: 'Same', html: x => `${x.same} ${pill(`${Math.floor(100 * x.same / Math.max(x.rows, 1))}%`, x.same === x.rows ? 'ok' : 'warn')}` },
      { h: 'Different', html: x => `${x.different}${Object.keys(x.fields || {}).length ? `<div class="small muted">${esc(Object.entries(x.fields).sort((a, b) => b[1] - a[1]).map(([k, n]) => `${k} ${n}`).join(', '))}</div>` : ''}` },
      { h: 'Not here', v: x => x.not_here, num: true }, { h: 'Not in the file', v: x => x.not_there, num: true }], { search: false, empty: 'No checks yet.' }) +
      '<p class="small muted">Names, birth date, grade, campus, status and credits are compared. Accents, spaces and capitals don\'t count as a difference.</p>');
  bind('#cmpfile', 'change', async e => {
    const f = e.target.files[0], box = document.getElementById('cmpmap'), out = document.getElementById('cmpout'); if (!f) return; out.innerHTML = '';
    let rows; try { rows = await (await import('../app.js')).readSheet(f); } catch (err) { box.innerHTML = `<div class="notice">${esc(err.message)}</div>`; return; }
    if (!rows.length) { box.innerHTML = '<div class="notice">That file has no rows.</div>'; return; }
    const heads = Object.keys(rows[0]), map = matchColumns(heads);
    box.innerHTML = `<p>${s(rows.length, 'row')} read. Check which column is which.</p><form class="grid2" id="cmpgo">${COLUMNS.map(([k, label]) => `<label>${label}<select name="${k}"><option value="">Not in this file</option>${heads.map(h => `<option ${h === map[k] ? 'selected' : ''}>${esc(h)}</option>`).join('')}</select></label>`).join('')}
      <div class="full formactions"><button class="primary">Compare</button></div></form>`;
    bind('#cmpgo', 'submit', async (ev, form) => { ev.preventDefault();
      const pairs = Object.fromEntries(new FormData(form)); if (!pairs.student_number) return toast('Pick the column with the student number.', 'bad');
      const all = toCompare(rows, pairs), sum = { same: 0, different: 0, not_here: 0, fields: {} }; let lines = []; if (!all.length) return toast('No student numbers in that column.', 'bad');
      const go = form.querySelector('.primary'); go.disabled = true;
      try {
        for (let i = 0; i < all.length; i += PIECE) {
          const x = await rpc('compare_students', { p_rows: all.slice(i, i + PIECE) }); if (x.allowed === false) throw new Error(x.reason);
          for (const k of ['same', 'different', 'not_here']) sum[k] += x[k]; for (const [k, n] of Object.entries(x.fields)) sum.fields[k] = (sum.fields[k] || 0) + n;
          lines = lines.concat(list(x.lines)); out.innerHTML = `<p>${Math.min(i + PIECE, all.length).toLocaleString('en-US')} of ${s(all.length, 'student')} compared.</p>`;
        }
        const end = await rpc('finish_comparison', { p_numbers: all.map(a => a.student_number), p_filename: f.name, p_counts: sum }); if (end.allowed === false) throw new Error(end.reason);
        lines = lines.concat(list(end.lines));
        out.innerHTML = `<p><b>${sum.same === all.length && !end.not_there ? 'Everything matches.' : `${s(sum.same, 'student matches', 'students match')}. ${s(sum.different, 'differs', 'differ')}, ${sum.not_here} not here, ${end.not_there} not in the file.`}</b></p>` +
          (lines.length ? table(lines, [{ h: 'Student', html: l => l.student ? `<a href="#/student_records/students/${esc(l.student)}">${esc(l.name)}</a><div class="small muted">${esc(l.number)}</div>` : esc(l.number) }, { h: 'What', v: l => l.what },
            { h: 'Old system', v: l => l.there || '' }, { h: 'Here', v: l => l.here || (l.what === 'Birth date' ? 'Different' : '') }], { empty: '' }) : '');
      } catch (err) { out.innerHTML = `<div class="notice">${esc(err.message)}</div>`; } finally { go.disabled = false; } });
  });
}
