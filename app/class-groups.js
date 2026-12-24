// Group work (0685): putting students in groups, who is with whom, and what a student sees when a groupmate changed the work first.
// Shared by the gradebook, Grade work and the student's page. The iPhone app has the same (GroupWork.swift, GroupWorkViews.swift).
import { esc, rpc, act, toast, opts, openDialog, closeDialog, when } from './ui.js';

const list = v => Array.isArray(v) ? v : [];

/** What the form says, as set_assignment_groups takes it. places: { student: group's place in the list, or '' } */
export const arranged = (groups, places) => groups.map((g, i) => ({ ...(g.id ? { id: g.id } : {}), name: g.name, students: Object.keys(places).filter(s => String(places[s]) === String(i)) })).filter(g => g.students.length);
/** A suggestion keeps a group that is already there when the same students are in it, so nothing they wrote moves */
export const keepSame = (made, now) => made.map(m => { const key = [...m.students].sort().join(), old = now.find(g => g.id && [...list(g.students)].sort().join() === key); return old ? { ...m, id: old.id, name: old.name } : m; });
/** Two lists of files or links as one: the group's, and what this person added that isn't in it */
export const together = (theirs, mine, start, key) => [...list(theirs), ...list(mine).filter(x => !list(theirs).some(y => y[key] === x[key]) && !list(start).some(y => y[key] === x[key]))];

/** The groups of one assignment: a group for each student, by hand, shuffled, or the ones used before. work: { id, title } */
export async function groupsDialog(work, then) {
  let r; try { r = await rpc('assignment_groups_of', { p_assignment: work.id }); } catch (e) { return toast(e.message, 'bad'); }
  const kids = list(r.students), began = list(r.groups).filter(g => g.state);
  let groups = list(r.groups).map(g => ({ id: g.id, name: g.name, students: g.students, state: g.state })), places = Object.fromEntries(kids.map(k => [k.id, '']));
  const put = made => { groups = made; places = Object.fromEntries(kids.map(k => [k.id, ''])); made.forEach((g, i) => list(g.students).forEach(s => { if (s in places) places[s] = i; })); };
  put(groups);
  openDialog(`Groups for ${work.title}`, `<p class="small muted">Everyone in a group shares one piece of work. Any of them can add to it and turn it in, and all of them see it. They see each other as a first name and a last initial. There is no chat.</p>
    <div class="gatherbar"><label>Students in a group<input type="number" id="gsize" min="2" max="10" step="1" value="3"></label><button type="button" class="ghost" id="gmix">Shuffle</button>
      ${list(r.earlier).length ? `<label>Groups from<select id="gfrom">${opts(r.earlier, '', o => o.title, o => o.id)}</select></label><button type="button" class="ghost" id="guse">Use them</button>` : ''}</div>
    ${began.length ? `<p class="notice">${began.length === 1 ? '1 group has' : `${began.length} groups have`} already started. A student who changes groups gets the new group's work. Anyone with a grade stays where they are.</p>` : ''}
    <form id="groupf"><div id="gnames"></div><p><button type="button" class="ghost sm" id="gadd">Add a group</button></p><div id="gkids"></div><p class="small muted" id="gsay" role="status"></p>
      <div class="formactions">${r.group_work ? '<button type="button" class="ghost" id="goff">No groups</button>' : ''}<button type="button" class="ghost" data-cancel>Cancel</button><button class="primary">Save the groups</button></div></form>`, d => {
    const f = d.querySelector('#groupf'), say = () => { const none = kids.filter(k => places[k.id] === '').length; f.querySelector('#gsay').textContent = none ? `${none} ${none === 1 ? 'student is' : 'students are'} in no group. They work alone until you choose one.` : 'Everyone is in a group.'; };
    const draw = () => {
      f.querySelector('#gnames').innerHTML = groups.map((g, i) => `<label>Name of group ${i + 1}${g.state ? ` (${esc(g.state.toLowerCase())})` : ''}<input data-g="${i}" maxlength="60" value="${esc(g.name)}"></label>`).join('') || '<p class="muted">No groups yet. Shuffle, or add one.</p>';
      f.querySelector('#gkids').innerHTML = kids.map(k => `<label class="gkid">${esc(k.name)}<select data-s="${esc(k.id)}"><option value="">No group</option>${groups.map((g, i) => `<option value="${i}" ${String(places[k.id]) === String(i) ? 'selected' : ''}>${esc(g.name || `Group ${i + 1}`)}</option>`).join('')}</select></label>`).join('');
      f.querySelectorAll('[data-g]').forEach(x => x.addEventListener('change', () => { groups[+x.dataset.g].name = x.value.trim(); draw(); }));
      f.querySelectorAll('[data-s]').forEach(x => x.addEventListener('change', () => { places[x.dataset.s] = x.value; say(); }));
      say(); };
    const suggest = async (args, b) => { b.disabled = true; try { const x = await rpc('suggest_groups', { p_assignment: work.id, p_size: null, p_from: null, ...args }); put(keepSame(list(x.groups), list(r.groups))); draw(); } catch (e) { toast(e.message, 'bad'); } finally { b.disabled = false; } };
    d.querySelector('#gmix').addEventListener('click', e => suggest({ p_size: +d.querySelector('#gsize').value }, e.target));
    d.querySelector('#guse')?.addEventListener('click', e => suggest({ p_from: d.querySelector('#gfrom').value }, e.target));
    d.querySelector('#gadd').addEventListener('click', () => { groups.push({ name: `Group ${groups.length + 1}`, students: [] }); draw(); f.querySelector(`[data-g="${groups.length - 1}"]`).focus(); });
    d.querySelector('[data-cancel]').addEventListener('click', closeDialog);
    d.querySelector('#goff')?.addEventListener('click', async () => { const x = await act('set_assignment_groups', { p_assignment: work.id, p_groups: null }, 'Everyone works alone'); if (x) then?.(x); });
    f.addEventListener('submit', async e => { e.preventDefault(); const made = arranged(groups, places); if (!made.length) return toast('Put at least one student in a group.', 'bad');
      const x = await act('set_assignment_groups', { p_assignment: work.id, p_groups: made }, `${made.length} ${made.length === 1 ? 'group' : 'groups'} saved`); if (x) then?.(x); });
    draw();
  });
}

/** On the grading desk: who is in the group and where each one stands. go(student) opens one. */
export const deskGroup = (w, first) => { const g = w.group; if (!g) return '';
  if (!g.id) return `<div class="notice">${esc(first)} isn't in a group yet, and works alone until you choose one.</div>`;
  return `<div class="notice ok groupbox"><b>${esc(g.name)}</b><ul>${list(g.members).map(m => `<li><button type="button" class="linkbtn" data-mate="${esc(m.id)}" ${m.id === w.student.id ? 'aria-current="true"' : ''}>${esc(m.name)}</button>${m.excused ? ' · excused' : m.score != null ? ` · ${+m.score}${m.own ? ', their own score' : ''}` : ''}${m.late ? ' · late' : ''}</li>`).join('')}</ul>
    ${g.turned_in_by ? `<p class="small">Turned in by ${esc(g.turned_in_by)}.</p>` : g.changed_by ? `<p class="small">Last changed by ${esc(g.changed_by)}.</p>` : ''}</div>`; };
/** Who a grade is for. A student with a score of their own starts on their own. */
export const gradeFor = (w, first) => { const g = w.group; if (!g?.id) return ''; const own = list(g.members).filter(m => m.own && m.id !== w.student.id);
  return `<fieldset class="gradefor"><legend>This grade is for</legend><label class="check" data-line><input type="radio" name="forwho" value="all" ${g.own ? '' : 'checked'}> Everyone in ${esc(g.name)}</label><label class="check" data-line><input type="radio" name="forwho" value="one" ${g.own ? 'checked' : ''}> Only ${esc(first)}</label>
    ${own.length || g.own ? `<label class="check" data-also><input type="checkbox" name="also"> Also change the ones with a score of their own: ${esc([...own.map(m => m.name), ...(g.own ? [w.student.name] : [])].join('; '))}</label>` : ''}</fieldset>`; };

/** On the student's page: the others, by first name and last initial */
export const studentGroup = w => { const g = w.group; if (!g) return '';
  if (!g.id) return '<p class="notice">This is group work, and you aren\'t in a group yet. You can start on your own, or ask your teacher.</p>';
  return `<div class="notice ok groupbox"><b>${esc(g.name)}</b><p>${list(g.members).length ? `You and ${esc(list(g.members).join(', '))} share this work. Any of you can add to it and turn it in.` : 'Nobody else is in your group yet.'}</p>
    ${w.work?.submitted_at && w.state !== 'draft' && g.turned_in_by ? `<p class="small">Turned in by ${esc(g.turned_in_by === 'You' ? 'you' : g.turned_in_by)}.</p>` : g.changed_by ? `<p class="small">Last changed by ${esc(g.changed_by === 'You' ? 'you' : g.changed_by)}.</p>` : ''}${w.can_turn_in ? '<p><button type="button" class="ghost sm" id="gfresh">See if anyone changed it</button></p>' : ''}</div>`; };
export const addedBy = (w, id) => { const who = w.group?.added?.[id]; return who ? ` <span class="small muted">Added by ${esc(who === 'You' ? 'you' : who)}</span>` : ''; };
/** A groupmate saved first. Nothing is written over: the group's work comes in, and this person's words stay beside it. */
export const clash = (r, words) => `<div class="notice" id="clash" tabindex="-1"><b>${esc(r.by)} ${r.turned_in ? 'turned this in' : 'changed this'} while you were writing.</b><p>${r.turned_in ? 'It is turned in for the group. You can take it back until it is graded.' : 'The group\'s work is above now. Your words weren\'t saved. Copy in what you still want.'}</p>
  ${words ? `<label>What you had written<textarea rows="6" readonly>${esc(words)}</textarea></label>` : ''}${r.turned_in ? '<p><button type="button" class="ghost" id="seeit">See what was turned in</button></p>' : ''}</div>`;
export const putAside = p => p ? { ...p, said: `Your own draft from before you joined this group${p.at ? `, ${when(p.at)}` : ''}` } : null;
