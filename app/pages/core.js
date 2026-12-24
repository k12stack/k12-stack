// Core Stack: the framework every district configures. The System Architect sets structure and approves nothing.
import { main, esc, money, when, rpc, sel, act, bind, toast, pill, status, table, kpis, head, card, opts, records, formDialog, $$, stackOn } from '../ui.js';
import { todayIso } from '../today.js';

const levelName = l => ['Trustee', 'Staff', 'Staff', 'Staff', 'Chief', 'Superintendent', 'System Architect'][l] ?? l;
const BASES = ['Clerk', 'Specialist', 'Manager', 'Assistant Director', 'Director'];
const CAMPUS_BASES = ['Principal', 'Assistant Principal', 'Counselor', 'Administrative Assistant', 'Attendance Clerk', 'Teacher', 'Instructional Aide', 'Substitute'];
const soft = async (p, d) => { try { return await p; } catch { return d; } };   // a table or function the database doesn't have yet

// The links a district puts on its website: one directory page and one link per portal
async function portalsPage() {
  let r;
  try { r = await rpc('district_portal_links'); } catch (e) { main().innerHTML = head('Portals') + `<div class="notice">${esc(e.message)}</div>`; return; }
  if (r.allowed === false) { main().innerHTML = head('Portals') + `<div class="notice">${esc(r.reason)}</div>`; return; }
  const copy = t => `<button class="ghost sm" data-copy="${esc(t)}">Copy</button>`;
  main().innerHTML = head('Portals', 'Links for the district website. Each one opens a page with the district\'s name and colors. Links stay the same as long as the district\'s short name (slug) does.') +
    card('All portals on one page', `<p><code>${esc(r.directory)}</code> ${copy(r.directory)}</p>
      <p class="small">For the website: <code>${esc(r.directory_snippet)}</code> ${copy(r.directory_snippet)}</p>`) +
    card('One link per portal', table(r.portals || [], [{ h: 'Portal', html: p => `<b>${esc(p.name)}</b><div class="small muted">${esc(p.blurb)}</div>` },
      { h: 'Open', html: p => pill(p.open ? 'Open' : 'Not open', p.open ? 'ok' : '') },
      { h: 'Link', html: p => `<code>${esc(p.url)}</code> ${copy(p.url)}` },
      { h: 'Website snippet', html: p => copy(p.snippet) }], { search: false })) +
    `<p class="small muted">A portal opens when its stack is on (Family portal: the Employee Stack; Facility rentals; Jobs when a job is posted). The bond dashboard opens when the district publishes it. A district on its own server sets Settings › Portals › Portal web address.</p>`;
  bind('[data-copy]', 'click', async (e, b) => { try { await navigator.clipboard.writeText(b.dataset.copy); toast('Copied.', 'ok'); } catch { toast(b.dataset.copy); } });
}

export default {
  Portals: portalsPage,
  async Overview() {
    const [people, units, rules, settings, stacks, batches, audit] = await Promise.all([
      sel('people', 'id,level,active,demo'), sel('org_units', 'id,kind'), sel('authority_rules', 'id'), sel('settings', 'key,category'),
      rpc('whoami').then(w => w.apps || []).catch(() => []), sel('import_batches', 'id,kind,filename,status,row_count,error_count,created_at', q => q.order('created_at', { ascending: false }).limit(6)).catch(() => []),
      sel('audit_log', 'id,at,action,outcome,detail', q => q.order('id', { ascending: false }).limit(8))]);
    const arch = await import('../architect.js'), two = await rpc('architects_overview').catch(() => null);   // at least two (0354)
    const stuck = (await rpc('failed_hand_offs').catch(() => null))?.failed || [];   // between stacks (0355)
    // The System Architect's own measures (0382): how the system is set up, never a record of anyone's work
    const setup = ((await rpc('my_measures').catch(() => null))?.items || []).filter(x => x.id.startsWith('core.setup:'));
    const cats = [...new Set(settings.map(s => s.category))];
    main().innerHTML = head('Core overview', 'The district’s framework. Set it up once here and every stack uses it: who works where, who may approve what, and how the district wants things done.') +
      kpis([{ label: 'People', value: people.filter(p => p.active).length, sub: `${people.filter(p => p.level === 4).length} chiefs` },
            { label: 'Departments', value: units.filter(u => u.kind === 'department').length, sub: `${units.filter(u => u.kind === 'chief').length} chief offices` },
            { label: 'Approval rules', value: rules.length, sub: 'plus limits and no self-approval' },
            { label: 'Settings', value: settings.length, sub: `${cats.length} areas` },
            { label: 'Stacks on', value: stacks.length, sub: 'see Core › Stacks' }]) +
      (stuck.length ? card('Hand-offs that failed', `<p class="small">One stack told another, and the other couldn't finish. Nothing is lost: fix what stopped it, then try again.</p>` + table(stuck, [
        { h: 'What it does', html: s => `${esc(s.purpose || s.name)}<div class="small muted">${esc(when(s.at))}</div>` }, { h: 'What stopped it', html: s => `<span class="small">${esc(s.why || '')}</span>` },
        { h: '', html: s => `<button class="ghost sm" data-again="${s.event}" data-stack="${esc(s.stack)}">Try again</button>` }], { search: false })) : '') +
      (setup.length ? card('How the setup is going', kpis(setup.map(x => ({ label: x.label, value: esc(x.value), tone: x.tone, sub: esc(x.next || x.change || x.waiting || '') })))) : '') +
      (two ? arch.architectCard(two) : '') +
      `<div class="cols">` + card('Set up a district in this order', `<p><a class="btn primary" href="#/setup">Open the setup board</a> <a class="btn ghost" href="#/api">API</a></p><ol class="numlist">
          <li><b>System Architects</b>: name a second one. The district keeps at least two.</li>
          <li><b>Settings</b>: district name, branding, sign-in, fiscal year, thresholds.</li>
          <li><b>Org chart</b>: chief offices, departments and campuses; give each one to a chief.</li>
          <li><b>Job titles</b>: the district’s titles, each at one base role.</li>
          <li><b>People</b>: load staff from the HR export (Import › Staff and accounts).</li>
          <li><b>Approval paths</b>: who approves what, by department.</li>
          <li><b>Stacks</b>: turn on what the district uses, then load each stack’s data.</li></ol>`) +
      card('Recent imports', table(batches, [{ h: 'When', v: r => when(r.created_at) }, { h: 'What', k: 'kind' }, { h: 'File', k: 'filename' }, { h: 'Rows', k: 'row_count', num: true }, { h: '', html: r => status(r.status) }], { empty: 'No imports yet. Templates are on the Import screen.' })) + `</div>` +
      card('Latest audit entries', table(audit, [{ h: 'When', v: r => when(r.at) }, { h: 'Action', html: r => `<code>${esc(r.action)}</code>` }, { h: 'Outcome', html: r => pill(r.outcome, r.outcome === 'Allowed' ? 'ok' : 'bad') }, { h: 'Detail', k: 'detail' }]));
    if (two) arch.wireArchitects(two);
    bind('[data-again]', 'click', (e, b) => act('retry_hand_off', { p_event: +b.dataset.again, p_stack: b.dataset.stack }, r => r.worked ? 'It went through.' : `Still stopped: ${r.why}`));
  },

  async People() {
    const [people, roles, units, titles] = await Promise.all([
      sel('people', 'id,full_name,title,email,level,active,demo', q => q.order('full_name')),
      sel('role_assignments', 'person_id,department_id,role,ends'), sel('org_units', 'id,name,kind', q => q.order('name')),
      sel('roles', 'name,base', q => q.order('name'))]);
    // Campuses are staffed like departments (0351): the job titles offered follow the place
    const places = [...units.filter(u => u.kind === 'campus'), ...units.filter(u => u.kind === 'department')], today = todayIso();
    const place = id => units.find(u => u.id === id)?.name || id;
    const rolesOf = id => roles.filter(r => r.person_id === id && (!r.ends || r.ends >= today));
    const fits = kind => titles.filter(t => kind !== 'campus' || CAMPUS_BASES.includes(t.base) || t.base === 'Clerk' || t.base === 'Specialist');
    main().innerHTML = head('People and accounts', 'Add staff by email. The first time they sign in with that email, the account links to their record. Load many at once on Import › Staff and accounts.',
        '<button class="primary" id="add">Add person</button><button class="ghost" id="staff">Give a role</button>') +
      table(people, [{ h: 'Name', html: r => `<b>${esc(r.full_name)}</b>` }, { h: 'Email', k: 'email' }, { h: 'Title', k: 'title' }, { h: 'Level', v: r => levelName(r.level) },
        { h: 'Roles', v: r => rolesOf(r.id).map(x => `${x.role}, ${place(x.department_id)}`).join('; '),
          html: r => rolesOf(r.id).map(x => `<div>${esc(x.role)}, ${esc(place(x.department_id))} <button class="ghost sm" data-endrole="${r.id}" data-unit="${esc(x.department_id)}">End</button></div>`).join('') }, { h: '', html: r => (r.active ? '' : pill('Inactive', 'bad')) + (r.demo ? pill('Demo') : '') }]);
    bind('#add', 'click', () => formDialog('Add a person', [
      { name: 'email', label: 'Work email', type: 'email', required: true }, { name: 'name', label: 'Full name', required: true },
      { name: 'title', label: 'Title' }, { name: 'eid', label: 'Employee number' },
      { name: 'level', label: 'Level', type: 'select', options: [1, 4, 5, 0].map(l => ({ value: String(l), label: `${l} · ${l === 1 ? 'Staff (roles come from departments)' : levelName(l)}` })) }],
      'Save person', d => act('save_person', { p_email: d.email, p_full_name: d.name, p_level: +d.level, p_title: d.title || null, p_employee_id: d.eid || null }, 'Person saved')));
    bind('#staff', 'click', () => {
      formDialog('Give a role', [
        { name: 'p', label: 'Person', type: 'select', options: people.filter(p => p.active && p.level >= 1 && p.level < 6).map(p => ({ value: p.id, label: p.full_name })) },
        { name: 'd', label: 'Campus or department', type: 'select', options: places.map(d => ({ value: d.id, label: d.name })) },
        { name: 'r', label: 'Job title', type: 'select', options: fits(places[0]?.kind).map(t => ({ value: t.name, label: `${t.name} (${t.base})` })) },
        { name: 's', label: 'Reports to', type: 'select', blank: '(none)', options: people.map(p => ({ value: p.id, label: p.full_name })) },
        { name: 'e', label: 'Ends (blank = no end)', type: 'date' }],
        'Give the role', d => act('staff_department', { p_person: d.p, p_department: d.d, p_role: d.r, p_supervisor: d.s || null, p_ends: d.e || null }, 'Role given'),
        'Someone who works at two campuses gets a role at each. The System Architect, the chief over the place, or its Director or principal gives a role below their own, never to themselves.');
      const f = document.querySelector('#dlgform');
      f?.elements.d.addEventListener('change', () => { f.elements.r.innerHTML = opts(fits(units.find(u => u.id === f.elements.d.value)?.kind), null, t => `${t.name} (${t.base})`, t => t.name); });
    });
    bind('[data-endrole]', 'click', (e, b) => formDialog(`End a role: ${people.find(p => p.id === b.dataset.endrole)?.full_name || ''}`, [], 'End the role',
      () => act('end_staff_role', { p_person: b.dataset.endrole, p_department: b.dataset.unit }, r => r.note || 'Ended. What the role opened is closed today.'),
      `They stop working in ${place(b.dataset.unit)} today. Their account, other roles and everything they did stay. If they are leaving the district, use Human Resource › Positions instead.`));
  },

  async 'Org chart'() {
    const [units, people] = await Promise.all([sel('org_units', 'id,name,kind,reports_to,head_person', q => q.order('name')), sel('people', 'id,full_name')]);
    const chiefs = units.filter(u => u.kind === 'chief' || u.kind === 'superintendent');
    const spots = (await soft(records(['location']), { $list: () => [] })).$list('location');
    const under = id => units.filter(u => u.reports_to === id);
    const nm = id => people.find(p => p.id === id)?.full_name || '';
    const node = u => `<li><div class="node ${u.kind}"><span class="kind">${esc(u.kind)}</span><b>${esc(u.name)}</b>${u.head_person ? `<span class="muted"> · ${esc(nm(u.head_person))}</span>` : ''}
        ${u.kind === 'department' || u.kind === 'campus' ? `<label class="inline">Chief <select data-dept="${esc(u.id)}">${chiefs.map(c => `<option value="${c.id}" ${c.id === u.reports_to ? 'selected' : ''}>${esc(c.name)}</option>`).join('')}</select></label>` : ''}</div>
        ${under(u.id).length ? `<ul>${under(u.id).map(node).join('')}</ul>` : ''}</li>`;
    main().innerHTML = head('Org chart', 'Departments and campuses move between chiefs only here. Chiefs then staff and approve within what they own.', '<button class="primary" id="campus">Add campus</button><button class="ghost" id="unit">Add unit</button>') +
      card('', `<ul class="tree">${units.filter(u => !u.reports_to).map(node).join('')}</ul>`);
    $$('select[data-dept]').forEach(s => s.addEventListener('change', () => act('assign_department_to_chief', { p_department: s.dataset.dept, p_chief: s.value }, 'Moved')));
    bind('#campus', 'click', () => formDialog('Add a campus', [
      { name: 'loc', label: 'Its place', type: 'select', options: spots.map(l => ({ value: l.key, label: `${l.name} (${l.key})` })), help: 'From Shared records. Load the campuses there first.' },
      { name: 'name', label: 'Name', required: true }, { name: 'to', label: 'Reports to', type: 'select', options: chiefs.map(u => ({ value: u.id, label: u.name })), value: 'cao' }],
      'Add campus', d => act('save_org_unit', { p_id: 'campus_' + d.loc.toLowerCase().replace(/[^a-z0-9]+/g, '_'), p_name: d.name, p_kind: 'campus', p_reports_to: d.to, p_location_key: d.loc }, 'Campus added. Give its principal a role on People next.')));
    bind('#unit', 'click', () => formDialog('Add an org unit', [
      { name: 'id', label: 'Short id', required: true, placeholder: 'grounds' }, { name: 'name', label: 'Name', required: true },
      { name: 'kind', label: 'Kind', type: 'select', options: ['department', 'chief', 'superintendent', 'board'] },
      { name: 'to', label: 'Reports to', type: 'select', blank: '(none)', options: units.map(u => ({ value: u.id, label: u.name })) }],
      'Save unit', d => act('save_org_unit', { p_id: d.id, p_name: d.name, p_kind: d.kind, p_reports_to: d.to || null }, 'Unit saved')));
  },

  async 'Job titles'() {
    const roles = await sel('roles', 'name,base,approval_limit,is_base', q => q.order('base').order('name'));
    main().innerHTML = head('Job titles', 'Use the district’s own titles. Each one works at one base role, which sets what it may do: five for departments, eight for campuses. Approval limits are set by the finance chief.', '<button class="primary" id="add">Add title</button>') +
      `<div class="cols">${[...BASES, ...CAMPUS_BASES].map(b => card(b, table(roles.filter(r => r.base === b), [{ h: 'Title', k: 'name' }, { h: 'Approval limit', num: true, v: r => r.approval_limit ? money(r.approval_limit) : 'default' }]))).join('')}</div>`;
    bind('#add', 'click', () => formDialog('Add a job title', [{ name: 't', label: 'Job title', required: true, placeholder: 'HVAC Supervisor' },
      { name: 'b', label: 'Base role', type: 'select', options: [...BASES, ...CAMPUS_BASES] }], 'Save title', d => act('save_role', { p_title: d.t, p_base: d.b }, 'Title saved')));
  },

  async 'Approval paths'({ me }) {
    const [rules, people, units, roles] = await Promise.all([
      sel('authority_rules', 'id,action,department,person_id,role_min,level_min,note', q => q.order('action')),
      sel('people', 'id,full_name,email'), sel('org_units', 'id,name'), sel('roles', 'name')]);
    const who = r => r.person_id ? (people.find(p => p.id === r.person_id)?.full_name || 'a named person') : r.role_min ? `${r.role_min} or above` : `Level ${r.level_min}+`;
    const canEdit = (me.person?.level ?? 0) === 6;
    const area = a => a.split('.')[0];
    const groups = [...new Set(rules.map(r => area(r.action)))];
    main().innerHTML = head('Approval paths', 'Who may take each official action. Approval limits, the board threshold and “no one approves their own work” always apply on top.',
        canEdit ? '<button class="primary" id="add">Add rule</button>' : '') +
      groups.map(g => card(g[0].toUpperCase() + g.slice(1), table(rules.filter(r => area(r.action) === g), [
        { h: 'Action', html: r => `<code>${esc(r.action)}</code>` }, { h: 'Department', v: r => units.find(u => u.id === r.department)?.name || 'Any' },
        { h: 'Approver', v: who }, { h: 'Note', k: 'note' }, { h: '', html: r => canEdit ? `<button class="ghost sm" data-del="${r.id}">Remove</button>` : '' }]))).join('');
    bind('#add', 'click', () => formDialog('Add an approval rule', [
      { name: 'a', label: 'Action', required: true, placeholder: 'procurement.po.approve', full: true },
      { name: 'd', label: 'Department', type: 'select', blank: '(any)', options: units.map(u => ({ value: u.id, label: u.name })) },
      { name: 'e', label: 'Named approver', type: 'select', blank: '(none)', options: people.filter(p => p.email).map(p => ({ value: p.email, label: p.full_name })) },
      { name: 'r', label: 'or minimum role', type: 'select', blank: '(none)', options: roles.map(r => r.name) },
      { name: 'l', label: 'or minimum level', type: 'select', blank: '(none)', options: ['1', '2', '3', '4', '5'] },
      { name: 'n', label: 'Note', full: true }], 'Add rule',
      d => act('save_approval_rule', { p_action: d.a, p_department: d.d || null, p_approver_email: d.e || null, p_role_min: d.r || null, p_level_min: d.l ? +d.l : null, p_note: d.n || null }, 'Rule added'),
      'Pick one kind of approver: a named person, a minimum role, or a minimum level.'));
    bind('[data-del]', 'click', (e, b) => act('remove_approval_rule', { p_id: +b.dataset.del }, 'Rule removed'));
  },

  Settings: () => settingsScreen(),

  async Stacks() {
    // The chief for each stack comes from this district's own org chart (stack_chiefs, 0098), not from the catalog.
    // chief_defaults is only the suggested office list, used to label a stack this district has not placed yet.
    const [catalog, depts, defaults, mine, links, apps] = await Promise.all([
      sel('stack_catalog', 'app_id,name,default_chief,status,sort', q => q.order('sort')), sel('catalog_departments', 'app_id,department_id,department_name,sort', q => q.order('sort')),
      soft(sel('chief_defaults', 'id,title,short,sort', q => q.order('sort')), []),
      soft(rpc('stack_chiefs'), []), sel('stack_relationships', '*'),
      rpc('whoami').then(w => w.apps || []).catch(() => [])]);
    const defaultOf = id => defaults.find(c => c.id === id);
    // every office this district has the stack under; usually one
    const heldBy = app => (mine || []).filter(m => m.app_id === app);
    const nameOf = id => catalog.find(c => c.app_id === id)?.name || (id === 'core' ? 'Core Stack' : id);
    const off = catalog.filter(c => c.status === 'live' && !apps.includes(c.app_id));
    main().innerHTML = head('Stacks', 'Your district decides who runs each stack and which departments do its work. The chief shown is the one your own org chart puts it under \u2014 rename an office or move a department and this follows. Inside each department people hold one of five roles: Clerk, Specialist, Manager, Assistant Director, Director. No two stacks share a screen or a department.',
        (off.length ? '<button class="primary" id="add">Add a stack</button>' : '') + '<a class="btn ghost" href="#/setup">Set up or turn off a stack</a>') +
      card('Who owns what', table(catalog, [
        { h: 'Chief', html: c => { const held = heldBy(c.app_id);
            if (held.length) return held.map(h => `<b>${esc(defaultOf(h.chief)?.short || h.chief)}</b> <span class="muted">${esc(h.chief_name)}</span>`).join('<br>');
            const d = defaultOf(c.default_chief);
            return c.default_chief ? `<span class="muted">${esc(d?.short || c.default_chief)} suggested</span>` : '<span class="muted">Not assigned</span>'; } },
        { h: 'Stack', html: c => `<b>${esc(c.name)}</b>` },
        { h: 'Departments', v: c => depts.filter(d => d.app_id === c.app_id).map(d => d.department_name).join(', ') },
        { h: 'Here', html: c => c.status !== 'live' ? pill('Coming soon') : apps.includes(c.app_id) ? pill('On', 'ok') : pill('Off') }])) +
      card('How the stacks work together', table(links.filter(l => l.from_app !== l.to_app).sort((a, b) => nameOf(a.from_app).localeCompare(nameOf(b.from_app))), [
        { h: 'When this stack…', html: l => `<b>${esc(nameOf(l.from_app))}</b>` }, { h: 'publishes', html: l => `<code>${esc(l.event)}</code>` },
        { h: 'this stack…', html: l => `<b>${esc(nameOf(l.to_app))}</b>` }, { h: 'does this', k: 'purpose' }], { empty: 'No links yet.' })) +
      `<p class="muted small">Stacks never call each other. One publishes an event; the other subscribes and acts, inside the same server rules and audit log.</p>`;
    bind('#add', 'click', () => formDialog('Add a stack', [{ name: 'app', label: 'Stack', type: 'select', options: off.map(c => ({ value: c.app_id, label: `${c.name}${c.default_chief ? ` (${defaultOf(c.default_chief)?.short || c.default_chief} suggested)` : ''}` })) }],
      'Add stack', d => act('add_stacks', { p_app_ids: [d.app] }, 'Stack added. You run it as the Director.')));
  },

  async Audit() {
    const rows = await sel('audit_log', 'id,at,action,outcome,detail', q => q.order('id', { ascending: false }).limit(200));
    main().innerHTML = head('Audit log', 'Every change and every refusal, in a hash chain: altering any past row breaks every row after it.', '<button class="primary" id="verify">Verify the chain</button>') +
      table(rows, [{ h: '#', k: 'id', num: true }, { h: 'When', v: r => when(r.at) }, { h: 'Action', html: r => `<code>${esc(r.action)}</code>` },
        { h: 'Outcome', html: r => pill(r.outcome, r.outcome === 'Allowed' ? 'ok' : 'bad') }, { h: 'Detail', k: 'detail' }]);
    bind('#verify', 'click', async () => { try { const r = await rpc('verify_audit_chain'); const x = Array.isArray(r) ? r[0] : r; toast(x.ok ? `Chain verified: ${x.rows_checked} rows intact` : `Altered at row ${x.first_broken}`, x.ok ? 'ok' : 'bad'); } catch (e) { toast(e.message, 'bad'); } });
  },
};

// The settings registry, as a screen. Core shows every category; each stack's Settings screen shows its own
// (stacks/manifest.js › settingsCategories, work order task 8). Saving goes through set_setting, which checks the
// owner and the limits on the server.
export async function settingsScreen({ categories = null, title = 'District settings',
  intro = 'Every district choice in one place, each with an owner. You can change the ones you own; the server checks the owner and the limits.' } = {}) {
  const all = await sel('settings', 'key,label,category,value,value_type,owner,options,min_value,max_value,basis,description', q => q.order('category').order('key'));
  const units = await sel('org_units', 'id,name').catch(() => []);
  const rows = categories ? all.filter(r => categories.includes(r.category)) : all;
    const input = s => {
      const v = s.value;
      if (s.value_type === 'boolean') return `<select name="v" aria-label="${esc(s.label)}"><option value="true" ${v === true ? 'selected' : ''}>Yes</option><option value="false" ${v === false ? 'selected' : ''}>No</option></select>`;
      // A list of named amounts (substitute pay by job) is a row per name, not JSON
      if (amounts(v)) return `<div class="amounts">${Object.entries(v).map(([k, n]) => `<span>${esc(k)}</span><input name="amt:${esc(k)}" aria-label="${esc(k)}" type="number" step="any" min="0" value="${esc(n)}">`).join('')}</div>`;
      if (s.value_type === 'number') return `<input name="v" aria-label="${esc(s.label)}" type="number" step="any" value="${esc(v)}" ${s.min_value != null ? `min="${s.min_value}"` : ''} ${s.max_value != null ? `max="${s.max_value}"` : ''}>`;
      if (s.options) return `<select name="v" aria-label="${esc(s.label)}">${opts(s.options, v)}</select>`;
      if (s.value_type === 'text' || s.value_type === 'timezone') return `<input name="v" aria-label="${esc(s.label)}" value="${esc(v ?? '')}">`;
      if (s.value_type === 'list') return `<textarea name="v" aria-label="${esc(s.label)}" rows="2">${esc((v || []).join('\n'))}</textarea>`;
      return `<textarea name="v" aria-label="${esc(s.label)}" rows="2">${esc(JSON.stringify(v))}</textarea>`;
    };
    const amounts = v => v && typeof v === 'object' && !Array.isArray(v) && Object.keys(v).length > 0 && Object.values(v).every(n => typeof n === 'number');
    const unit = id => (units.find(u => u.id === id)?.name) || id.replace(/_/g, ' ').replace(/^./, c => c.toUpperCase());
    const parse = (s, raw) => s.value_type === 'number' ? Number(raw) : s.value_type === 'boolean' ? raw === 'true'
      : (s.value_type === 'text' || s.value_type === 'timezone') ? raw
      : s.value_type === 'list' ? raw.split('\n').map(x => x.trim()).filter(Boolean) : JSON.parse(raw);
    const owner = o => o === 'architect' ? 'System Architect' : o === 'cfo' ? 'Finance chief' : o === 'board' ? 'Board action' : o === 'department:human_resources' && categories?.includes('Leave and substitutes') && !stackOn('hr') ? 'Director of the Employee Stack' : (o || '').startsWith('department:') ? `Director or chief of ${unit(o.slice(11))}` : (o || '');
    const cats = [...new Set(rows.map(r => r.category))];
    main().innerHTML = head(title, intro) +
      (rows.length ? '' : '<div class="notice">This stack has no settings of its own yet.</div>') +
      cats.map(c => card(c, table(rows.filter(r => r.category === c), [
        { h: 'Setting', html: s => `<b>${esc(s.label || s.key)}</b><div class="muted small">${esc(s.description || '')}</div>${s.basis && s.basis !== s.description ? `<div class="muted small">Basis: ${esc(s.basis)}</div>` : ''}` },
        { h: 'Owner', v: s => owner(s.owner) },
        { h: 'Value', html: s => `<form class="row tight" data-key="${esc(s.key)}">${input(s)}<button class="ghost sm">Save</button></form>` }]))).join('');
    $$('form[data-key]').forEach(f => f.addEventListener('submit', e => {
      e.preventDefault();
      const s = rows.find(r => r.key === f.dataset.key);
      const fd = new FormData(f);
      let value; try { value = amounts(s.value) ? Object.fromEntries(Object.keys(s.value).map(k => [k, Number(fd.get('amt:' + k))])) : parse(s, fd.get('v')); } catch { return toast('That isn’t valid JSON.', 'bad'); }
      if (amounts(s.value) && Object.values(value).some(n => !Number.isFinite(n) || n < 0)) return toast('Enter an amount for each row.', 'bad');
      act('set_setting', { p_key: s.key, p_value: value }, 'Setting saved');
    }));
  }
