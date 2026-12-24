// Granular access: what each person can do in a stack. Starts from their job title's defaults (built from the org chart),
// then allow or block single permissions for one person. Used by Core › Access and by each stack's Team screen.
import { main, esc, sel, rpc, act, pill, table, head, card, formDialog, toast, peopleNames } from '../ui.js';
import { todayIso } from '../today.js';

const STACK_NAMES = { technology: 'Information Technology Stack', campus: 'Employee Stack', hr: 'Human Resource Stack' };
// The base roles each stack's defaults are set for: the department ladder, or the campus ladder
const BASES_FOR = app => app === 'campus'
  ? ['Teacher', 'Instructional Aide', 'Attendance Clerk', 'Administrative Assistant', 'Counselor', 'Assistant Principal', 'Principal', 'Substitute', 'Director']
  : ['Clerk', 'Specialist', 'Manager', 'Assistant Director', 'Director'];
let picked = {};

function matrixHtml(m, editable) {
  const areas = [...new Set(m.capabilities.map(c => c.area))];
  return areas.map(a => `<h2 class="accarea">${esc(a)}</h2><div class="acclist">${m.capabilities.filter(c => c.area === a).map(c => `
    <div class="accrow ${c.effective ? 'on' : ''}">
      <div class="accmain"><b>${esc(c.label)}</b>${c.sensitive ? ' ' + pill('Sensitive', 'warn') : ''}<div class="small muted">${esc(c.description)}</div>
        ${c.override ? `<div class="small">${c.override === 'grant' ? 'Allowed' : 'Blocked'} for this person${c.by ? ` by ${esc(c.by)}` : ''}${c.reason ? `: “${esc(c.reason)}”` : ''}</div>` : ''}</div>
      <div class="accsrc small muted">Job title: ${c.from_role ? 'yes' : 'no'}</div>
      ${editable ? `<select class="accsel" data-cap="${esc(c.key)}" data-sensitive="${c.sensitive ? 1 : 0}" data-label="${esc(c.label)}" aria-label="${esc(c.label)}">
        <option value="" ${!c.override ? 'selected' : ''}>Job title default</option><option value="grant" ${c.override === 'grant' ? 'selected' : ''}>Allow</option>
        <option value="deny" ${c.override === 'deny' ? 'selected' : ''}>Block</option></select>` : ''}
      <div class="acceff">${c.effective ? pill('Can', 'ok') : pill('Can\'t')}</div>
    </div>`).join('')}</div>`).join('');
}

/** Render the access panel for one stack into el. */
export async function accessPanel(el, { app, department = null, self = false, me = null, all = false }) {
  me = me || await rpc('whoami');
  if (self) {
    const m = await rpc('capability_matrix', { p_person: me.person?.id, p_app: app });
    el.innerHTML = `<p class="small muted">What you can do in this stack. Your supervisor or the System Architect can change it.</p>${matrixHtml(m, false)}`;
    return;
  }
  const P = await peopleNames();
  let ids;
  if (all) ids = (await sel('people', 'id,level,active', q => q.eq('active', true))).filter(p => p.level >= 1 && p.level <= 5).map(p => p.id);
  else ids = [...new Set((await sel('role_assignments', 'person_id,ends', q => q.eq('department_id', department))).filter(r => !r.ends || r.ends >= todayIso()).map(r => r.person_id))];
  ids = ids.filter(id => id !== me.person?.id).sort((a, b) => (P[a] || '').localeCompare(P[b] || ''));
  const key = app + ':' + (department || 'all');
  const who = ids.includes(picked[key]) ? picked[key] : ids[0];
  if (!who) { el.innerHTML = '<div class="empty">No one to manage yet.</div>'; return; }
  picked[key] = who;
  let m;
  try { m = await rpc('capability_matrix', { p_person: who, p_app: app }); }
  catch (e) { el.innerHTML = `<div class="notice">${esc(e.message)}</div>`; return; }
  const roles = (m.roles || []).map(r => `${r.role} in ${r.department.replace(/^campus_/, 'campus ').replace(/_/g, ' ')}`).join(', ') || 'No job title in this stack';
  el.innerHTML = `<div class="accbar"><label>Person<select id="accwho">${ids.map(id => `<option value="${id}" ${id === who ? 'selected' : ''}>${esc(P[id] || id)}</option>`).join('')}</select></label>
      <div class="small muted">${esc(roles)}. Start from the job title's defaults, then allow or block single permissions. Sensitive ones need a reason. Every change is audited.</div>
      ${department ? '<button class="ghost sm" id="accadd">Add someone to the team</button> <button class="ghost sm" id="accend">End their role here</button>' : ''}</div>
    ${matrixHtml(m, true)}`;
  const redraw = () => accessPanel(el, { app, department, self, me, all });
  el.querySelector('#accwho').addEventListener('change', e => { picked[key] = e.target.value; redraw(); });
  el.querySelectorAll('.accsel').forEach(s => s.addEventListener('change', async () => {
    const effect = s.value || null;
    const send = async reason => { try { const r = await rpc('set_person_capability', { p_person: who, p_capability: s.dataset.cap, p_effect: effect, p_reason: reason || null });
      toast(`${s.dataset.label}: ${effect === 'grant' ? 'allowed' : effect === 'deny' ? 'blocked' : 'back to the job title default'}${r.effective ? ' (can)' : ' (can\'t)'}`, 'ok'); }
      catch (e) { toast(e.message, 'bad'); } await redraw(); };
    if (effect === 'grant' && s.dataset.sensitive === '1') {
      formDialog(`Allow “${s.dataset.label}”`, [{ name: 'r', label: 'Why does this person need it?', type: 'textarea', full: true, required: true }], 'Allow',
        f => send(f.r), 'This is a sensitive permission. The reason is kept with the change.');
      document.querySelector('#dlgcancel')?.addEventListener('click', redraw);
    } else send(null);
  }));
  el.querySelector('#accend')?.addEventListener('click', () => formDialog(`End ${P[who] || 'this person'}'s role`, [], 'End the role',
    () => act('end_staff_role', { p_person: who, p_department: department }, r => r.note || 'Ended. They are off the team.'),
    'They stop working here today. Their account and everything they did stay. If they are leaving the district, Human Resources records their last day.'));
  el.querySelector('#accadd')?.addEventListener('click', async () => {
    const [people, roles] = await Promise.all([sel('people', 'id,full_name,level,active', q => q.eq('active', true).order('full_name')), sel('roles', 'name,base')]);
    formDialog('Add someone to the team', [
      { name: 'p', label: 'Person', type: 'select', options: people.filter(p => p.level >= 1 && p.level <= 5 && !ids.includes(p.id) && p.id !== me.person?.id).map(p => ({ value: p.id, label: p.full_name })) },
      { name: 'r', label: 'Job title', type: 'select', options: roles.filter(r => !/^campus_/.test(department) || department === 'campus_services' || !['Manager', 'Assistant Director', 'Director', 'Substitute', 'Principal'].includes(r.base)).map(r => ({ value: r.name, label: r.name === r.base ? r.name : `${r.name} (${r.base})` })) }],
    'Add to team', f => act('staff_department', { p_person: f.p, p_department: department, p_role: f.r, p_supervisor: me.person?.id || null, p_ends: null },
      'Added. They start with the job title\'s defaults.'),
    'The person starts with their job title\'s permissions. Adjust single permissions after. New people are created in Core › People.');
  });
}

/** Core › Access: the System Architect sees everyone and sets the defaults for each base role. */
export async function accessPage() {
  const [caps, defaults, me] = await Promise.all([sel('capabilities', 'key,app_id,area,label,sensitive,sort', q => q.order('sort')), sel('role_capabilities', 'base,capability'), rpc('whoami')]);
  const apps = [...new Set(caps.map(c => c.app_id))];
  const app = apps.includes(picked.$app) ? picked.$app : apps[0];
  picked.$app = app;
  const architect = me.person?.level === 6;
  const BASES = BASES_FOR(app);
  const has = (b, k) => defaults.some(d => d.base === b && d.capability === k);
  main().innerHTML = head('Access', 'What each person can do, built from the org chart. A job title gives a set of permissions; you can allow or block single permissions for one person on top of that.') +
    `<div class="toolbar"><label class="inline">Stack <select id="accapp">${apps.map(a => `<option value="${a}" ${a === app ? 'selected' : ''}>${esc(STACK_NAMES[a] || a)}</option>`).join('')}</select></label></div>` +
    card('People', '<div id="accpeople"></div>') +
    card('Job title defaults', `<p class="small muted">What each base role gets in this stack before any per-person changes.${architect ? ' Only the System Architect changes these.' : ''}</p>` +
      table(caps.filter(c => c.app_id === app), [{ h: 'Permission', html: c => `<b>${esc(c.label)}</b> <span class="small muted">${esc(c.area)}</span>` },
        ...BASES.map(b => ({ h: b, html: c => architect ? `<input type="checkbox" class="defchk" data-b="${b}" data-k="${esc(c.key)}" ${has(b, c.key) ? 'checked' : ''} aria-label="${esc(b)}: ${esc(c.label)}">`
          : has(b, c.key) ? pill('Yes', 'ok') : '' }))]));
  document.querySelector('#accapp').addEventListener('change', e => { picked.$app = e.target.value; accessPage(); });
  document.querySelectorAll('.defchk').forEach(c => c.addEventListener('change', () => act('set_role_capability', { p_base: c.dataset.b, p_capability: c.dataset.k, p_on: c.checked }, 'Default saved')));
  await accessPanel(document.querySelector('#accpeople'), { app, all: true, me });
}
