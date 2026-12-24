// Connections (0080): Core › Connections for the System Architect, and in Teaching and Learning: Class tools (LTI),
// Rosters (OneRoster import) and Connections (what is open, and the Claude connector).
import { main, esc, rpc, act, pill, table, head, card, day, when, bind, formDialog, openDialog, closeDialog, toast, plainError } from '../ui.js';
import { partFailed } from '../parts.js';
import { parseCSV } from '/stacks/rentals/index.js';
import { openTool, functionUrl, callFunction } from '../cloud.js';
import { drawScreen, openAt, sharedPage } from '../shared-screen.js';

const list = v => Array.isArray(v) ? v : [];
const strip = s => String(s || '').replace(/ \((demo|synthetic)\)/g, '');
const NAMES = { microsoft_files: 'Microsoft 365 files', google_files: 'Google Drive files', canva: 'Canva', live_class: 'Live class by video', class_video: 'Videos on a class page', lti: 'LTI 1.3 tools', claude_mcp: 'Claude connector (MCP)' };
const WHAT = {
  microsoft_files: 'Teachers attach OneDrive and SharePoint files to materials and assignments, and can make a copy of a Word, Excel or PowerPoint file for each student.',
  google_files: 'Teachers attach Drive files, and can make a copy of a Doc, Sheet or Slides file for each student.',
  canva: 'Teachers create a Canva design from a library material. Each teacher signs in to Canva once.',
  live_class: 'Teachers put a Zoom, Google Meet or Teams meeting on a class. Students see Join only near the time. Nothing is sent to those companies.',
  class_video: 'A YouTube or Vimeo video plays inside a class page once someone presses Play.',
  lti: 'Outside learning tools open from a class, with scores held for the teacher to accept (LTI 1.3, AGS, NRPS).',
  claude_mcp: 'Teachers use Claude with the TEKS and the library. It reads curriculum and saves drafts. No student information.',
};
const SETUP = {
  microsoft_files: 'Register a single-page app in Microsoft Entra with redirect /app/index.html. Settings: client_id, tenant_id, sharepoint_url (https://<tenant>.sharepoint.com). For a copy for each student, add a web redirect to the class-copies function\'s /callback, the delegated permission Files.ReadWrite and a client secret, set MICROSOFT_FILES_CLIENT_SECRET and TOKEN_ENCRYPTION_KEY, and have district policy list curriculum and student_email. Steps: docs/work-orders/2026-12-24-google-and-microsoft-copies.md.',
  google_files: 'Create an OAuth client (web) and enable the Picker API in Google Cloud. Settings: client_id, app_id (project number), browser_key (restrict it to this site). For a copy for each student, set the user type to Internal, enable the Drive API, add the class-copies function\'s /callback as a redirect, set GOOGLE_FILES_CLIENT_SECRET and TOKEN_ENCRYPTION_KEY, and have district policy list curriculum and student_email. Steps: docs/work-orders/2026-12-24-google-and-microsoft-copies.md.',
  canva: 'Create an integration in Canva\'s Developer Portal with the canva function\'s /callback as its redirect. Setting: client_id. Secrets: CANVA_CLIENT_SECRET, TOKEN_ENCRYPTION_KEY.',
  live_class: 'Setting: services, with commas between: zoom, google_meet, teams. There is no account to make and no secret.',
  class_video: 'Setting: services, with commas between: youtube, vimeo.',
  lti: 'Make a key with scripts/lti-key.mjs and set LTI_PRIVATE_JWK. Setting: issuer (the lti function\'s address). Then register each tool below.',
  claude_mcp: 'Turn on Supabase Auth\'s OAuth 2.1 server with the consent page /app/oauth-consent.html. Settings: vendor (as recorded in AI vendors), model, client_ids (optional: only these apps).',
};

// ---------------------------------------------------------------- Core › Connections
export async function connectionsCore() {
  const s = await rpc('lms_connections_state'), who = s.architect ? list((await rpc('file_sign_ins').catch(() => ({}))).people) : [];
  const cs = list(s.connections), tools = list(s.tools);
  const lti = cs.find(c => c.kind === 'lti');
  const iss = lti?.config?.issuer || functionUrl('lti');
  main().innerHTML = head('Connections', 'Two keys open each one: the System Architect turns it on here, and district policy lists it with the data it may receive (ai.connectors, set by the Chief of Staff in Legal settings). Credentials are server secrets; only their names appear here.') +
    table(cs, [{ h: 'Connection', html: c => `<b>${esc(NAMES[c.kind])}</b><div class="small muted">${esc(WHAT[c.kind])}</div>` },
      { h: 'Architect', html: c => c.status === 'on' ? pill('On', 'ok') : pill('Off') },
      { h: 'District policy', html: c => (s.policy || {})[c.kind] ? pill('Listed: ' + list((s.policy[c.kind] || {}).data).join(', '), 'ok') : pill('Not listed', 'warn') },
      { h: 'Open', html: c => list(c.reasons).length ? `<span class="small">${esc(list(c.reasons).join(' '))}</span>` : pill('Open', 'ok') },
      { h: 'Secrets to set', html: c => list(c.secret_names).length ? list(c.secret_names).map(n => `<code>${esc(n)}</code>`).join(' ') : '<span class="muted">none</span>' },
      { h: '', html: c => s.architect ? `<button class="ghost sm" data-edit="${esc(c.kind)}">Settings</button>` : '' }], { search: false }) +
    (who.length ? card('Teachers signed in to Google or Microsoft', '<p class="small">So that K12 Stack can make and share their copies for students. Their sign-in is never shown to anyone. It ends by itself when their access to K12 Stack ends.</p>' + table(who, [{ h: 'Teacher', v: p => p.name }, { h: 'Service', v: p => p.provider === 'microsoft_files' ? 'Microsoft' : 'Google' }, { h: 'Work with copies', num: true, v: p => p.sets },
      { h: '', html: p => `<button class="ghost sm" data-end="${esc(p.person)}" data-p="${esc(p.provider)}" aria-label="End the sign-in of ${esc(p.name)}">End it</button>` }], { search: false })) : '') +
    card('LTI tools', `<p>Who approved each tool, for whom, its contract and one press to stop it are in <a href="#/core/outside-tools">Outside tools</a>.</p><p class="small">Give each tool's maker these platform values: issuer <code>${esc(iss)}</code>, keys <code>${esc(iss)}/jwks</code>,
        authentication <code>${esc(iss)}/auth</code>, token <code>${esc(iss)}/token</code>.</p>` +
      table(tools, [{ h: 'Tool', html: t => `<b>${esc(t.name)}</b><div class="small muted">${esc(t.vendor || '')}</div>` },
        { h: 'Client id', html: t => `<code class="small">${esc(t.client_id)}</code>` }, { h: 'Deployment', v: t => t.deployment_id },
        { h: 'Sends', v: t => [t.send_name && 'names', t.send_email && 'email'].filter(Boolean).join(', ') || 'pseudonymous ids only' },
        { h: 'Students', html: t => t.student_launch ? `${pill('Allowed', 'ok')}<div class="small">${esc(t.dpa_reference)}</div>` : pill('Teachers only') },
        { h: 'Services', v: t => list(t.scopes).join(', ') }, { h: 'Status', html: t => t.status === 'active' ? pill('Registered', 'ok') : pill('Stopped') },
        { h: 'Deletion requests', html: t => list(t.deletion_requests).map(d => `${esc(day(d.requested_at))} → due ${esc(day(d.due_on))}${d.confirmed_at ? ' ✓' : ''}`).join('<br>') },
        { h: '', html: t => s.architect ? `<button class="ghost sm" data-del="${esc(t.id)}">Ask to delete student data</button> <button class="ghost sm" data-tool="${esc(t.id)}" data-st="${t.status === 'active' ? 'disabled' : 'active'}">${t.status === 'active' ? 'Disable' : 'Enable'}</button>` : '' }],
        { empty: 'No tools registered.' }) + (s.architect ? '<p><button class="primary" id="newtool">Register a tool</button></p>' : '')) +
    '<p class="small muted">TEC §32.153(d): a tool that receives student information needs a district contract that bars other uses. TEC §32.156: the operator deletes it within 60 days of the district\'s request unless the contract says otherwise. Scores never enter the gradebook until a teacher accepts them.</p>';
  studentSystem(s.architect);
  bind('[data-edit]', 'click', (e, b) => { const c = cs.find(x => x.kind === b.dataset.edit);
    formDialog(NAMES[c.kind], [{ name: 'on', label: 'Status', type: 'select', options: [{ value: 'on', label: 'On' }, { value: 'off', label: 'Off' }], value: c.status },
      ...list(c.fields).map(f => ({ name: f, label: f.replace(/_/g, ' '), full: true, value: Array.isArray(c.config[f]) ? c.config[f].join(', ') : (c.config[f] || ''),
        placeholder: f === 'client_ids' ? 'comma-separated' : '' }))], 'Save',
      f => { const conf = {}; for (const k of list(c.fields)) if (f[k]) conf[k] = k === 'client_ids' ? f[k].split(',').map(x => x.trim()).filter(Boolean) : f[k];
        return act('set_lms_connection', { p_kind: c.kind, p_on: f.on === 'on', p_config: conf }, 'Saved'); }, esc(SETUP[c.kind])); });
  bind('[data-end]', 'click', (e, b) => act('end_file_sign_in', { p_person: b.dataset.end, p_provider: b.dataset.p }, 'Ended'));
  bind('#newtool', 'click', () => formDialog('Register an LTI 1.3 tool', [
    { name: 'n', label: 'Name', required: true }, { name: 'v', label: 'Maker' }, { name: 'd', label: 'Deployment id', required: true },
    { name: 'l', label: 'OIDC login address', type: 'url', required: true, full: true }, { name: 't', label: 'Launch address (target link)', type: 'url', required: true, full: true },
    { name: 'j', label: 'Tool keys (JWKS) address', type: 'url', required: true, full: true }, { name: 'r', label: 'Redirect addresses (comma-separated)', required: true, full: true },
    { name: 's', label: 'Services', type: 'select', options: [{ value: '', label: 'Launch only' }, { value: 'ags_lineitem,ags_score', label: 'Launch and scores' }, { value: 'ags_lineitem,ags_score,nrps', label: 'Launch, scores and roster' }] },
    { name: 'pn', label: 'Send names', type: 'select', options: [{ value: 'no', label: 'No (pseudonymous ids)' }, { value: 'yes', label: 'Yes' }] },
    { name: 'pe', label: 'Send email', type: 'select', options: [{ value: 'no', label: 'No' }, { value: 'yes', label: 'Yes' }] },
    { name: 'sl', label: 'Students can open it', type: 'select', options: [{ value: 'no', label: 'No, teachers only' }, { value: 'yes', label: 'Yes' }] },
    { name: 'dpa', label: 'District contract on file', full: true, help: 'Required for students (TEC §32.153(d)).' }],
    'Register', f => act('save_lti_tool', { p_name: f.n, p_vendor: f.v || null, p_deployment_id: f.d, p_oidc_login_url: f.l, p_target_link_uri: f.t, p_jwks_url: f.j,
      p_redirect_uris: f.r.split(',').map(x => x.trim()).filter(Boolean), p_scopes: f.s ? f.s.split(',') : [], p_send_name: f.pn === 'yes', p_send_email: f.pe === 'yes',
      p_student_launch: f.sl === 'yes', p_dpa_reference: f.dpa || null }, r => `Registered. Client id: ${r.client_id}`)));
  bind('[data-tool]', 'click', (e, b) => act('set_lti_tool_status', { p_id: b.dataset.tool, p_status: b.dataset.st }, 'Saved'));
  bind('[data-del]', 'click', (e, b) => formDialog('Ask the tool to delete student information', [
    { name: 'd', label: 'Days the contract allows', type: 'number', value: 60, min: 1 }, { name: 'n', label: 'Note', type: 'textarea', full: true }],
    'Record the request', f => act('request_lti_deletion', { p_tool: b.dataset.del, p_days: +f.d || 60, p_note: f.n || null }, r => `Recorded. Due ${day(r.due_on)}.`),
    'TEC §32.156: 60 days unless the contract says otherwise. Send the request to the maker, then record their confirmation.'));
}

/** The student system's link and how students sign in (0690): the same answer the phone draws under Core. The id and secret go straight to the
 *  server function, which keeps them encrypted; they never pass through a screen that can show them again. */
async function studentSystem(architect) {
  const box = document.createElement('section'); box.id = 'student-system'; main().append(box);
  let j; try { j = await rpc('core_app_screen', { p_screen: 'Connections' }); } catch (e) { return e.kind === 'denied' ? box.remove() : partFailed(box, e, () => { box.remove(); studentSystem(architect); }, 'Student system'); }
  if (!box.isConnected || !j?.sections) return box.remove();
  drawScreen(box, j, { redraw: connectionsCore, href: () => '#/core/connections', title: 'Student system', heading: (x, top) => `<h2>Student system</h2><p class="muted">${esc(String(x.intro || '').replace(' The other connections are set on the website.', ''))}</p>${top}`, extras: architect ? {
    after: () => '<p><button type="button" class="ghost" data-keys>Enter the id and secret</button></p>',
    wire: () => box.querySelector('[data-keys]')?.addEventListener('click', () => formDialog('The student system\'s id and secret', [
      { name: 'i', label: 'Id', required: true, full: true }, { name: 's', label: 'Secret', type: 'password', required: true, full: true }], 'Save',
      async f => { try { await callFunction('oneroster-pull', '/student-system-keys', { client_id: f.i, client_secret: f.s }); closeDialog(); toast('Saved. It is kept encrypted and never shown again.', 'ok'); connectionsCore(); }
        catch (err) { toast(/Not connected|database|fetch/i.test(err.message) ? 'Not connected in this demo.' : plainError(err), 'bad'); } },
      'From the student system\'s own settings. It is used only at the token address saved here.')) } : {} });
}

// ---------------------------------------------------------------- Teaching and Learning › Class tools
let toolClass = null, watching = null;
export async function classTools() {
  const mine = list((await rpc('my_classes')).teaching), asked = new URLSearchParams(location.hash.split('?')[1] || '').get('class');
  if (!toolClass && asked) toolClass = asked;
  if (!mine.length) { main().innerHTML = head('Class tools') + '<div class="empty">You don\'t teach a class yet.</div>'; return; }
  toolClass = mine.find(c => c.id === toolClass)?.id || mine[0].id;
  const r = await rpc('class_tools', { p_class: toolClass });
  const links = list(r.links), avail = list(r.available);
  const pending = links.flatMap(l => list(l.pending).map(p => ({ ...p, link: l.title, points: l.points }))), picks = list(r.picks), pickers = avail.filter(a => a.picks);
  main().innerHTML = head('Class tools', 'Learning tools that open from your class with LTI 1.3. Tools get a private id for each person, not names, unless the district set them up otherwise. Scores a tool sends wait for you.',
      `<select id="tc" aria-label="Class">${mine.map(c => `<option value="${esc(c.id)}" ${c.id === toolClass ? 'selected' : ''}>${esc(strip(c.name))}</option>`).join('')}</select>
       <a class="btn ghost" href="#/learning/outside-tools">Approved tools, and ask for one</a>${pickers.length ? '<button class="ghost" id="pickin">Pick something in a tool</button>' : ''}${avail.length ? '<button class="primary" id="addtool">Add a tool</button>' : ''}`) +
    (r.off ? `<div class="notice">${esc(r.off)}</div>` : '') +
    (picks.length ? card(`Picked, and waiting for you (${picks.length})`, table(picks, [{ h: 'What', html: p => `<b>${esc(p.title)}</b><div class="small muted">${esc([p.tool, p.about].filter(Boolean).join(' · '))}</div>` }, { h: 'Points', v: p => p.points == null ? 'None' : `${Number(p.points)}` },
        { h: '', html: p => `<button class="primary sm" data-place="${esc(p.id)}">Put it in the class</button> <button class="ghost sm" data-drop="${esc(p.id)}">Leave it out</button>` }], { search: false })) : '') +
    (pending.length ? card(`Scores waiting for you (${pending.length})`, table(pending, [{ h: 'Student', v: p => p.student }, { h: 'Tool', v: p => p.link },
        { h: 'Score', v: p => p.given == null ? '' : `${Number(p.given)} of ${Number(p.maximum)}` },
        { h: 'In the gradebook', v: p => p.given == null || !p.points ? '' : `${(p.given / p.maximum * p.points).toFixed(2).replace(/\.00$/, '')} of ${Number(p.points)}` },
        { h: 'Received', v: p => when(p.received_at) }, { h: 'Comment', v: p => p.comment || '' }, { h: 'Look at this first', html: p => p.look ? `${pill('Look first', 'warn')} <span class="small">${esc(p.look)}</span> <button class="ghost sm" data-take="${esc(p.id)}">Accept this one</button>` : '' }], { search: false }) +
        `<p><button class="primary" id="acceptall">Accept all</button> <button class="ghost" id="dismissall">Dismiss all</button></p>`) : '') +
    table(links, [{ h: 'Tool', html: l => `<b>${esc(l.title)}</b><div class="small muted">${esc(l.tool)}</div>` },
      { h: 'Gradebook column', v: l => l.assignment ? `${Number(l.points)} points` : 'No scores' },
      { h: 'Students', html: l => l.students ? pill('Can open it', 'ok') : pill('Teachers only') },
      ...(links.some(l => l.why) ? [{ h: 'Why it is shut', v: l => l.why || '' }] : []),
      { h: '', html: l => `<button class="ghost sm" data-open="${esc(l.id)}">Open</button> <button class="ghost sm" data-rm="${esc(l.id)}">Remove</button>` }],
      { empty: 'No tools in this class yet.' });
  bind('#tc', 'change', (e, el) => { toolClass = el.value; classTools(); });
  bind('[data-open]', 'click', async (e, b) => { try { openTool(await rpc('lti_begin_launch', { p_link: b.dataset.open })); } catch (err) { toast(err.message, 'bad'); } });
  bind('[data-rm]', 'click', (e, b) => act('remove_lti_link', { p_id: b.dataset.rm }, 'Removed'));
  bind('[data-take]', 'click', (e, b) => act('decide_lti_scores', { p_ids: [b.dataset.take], p_accept: true }, 'In the gradebook'));
  bind('[data-drop]', 'click', (e, b) => act('place_lti_pick', { p_id: b.dataset.drop, p_as: 'drop' }, 'Left out'));
  bind('[data-place]', 'click', (e, b) => { const p = picks.find(x => x.id === b.dataset.place);
    formDialog(p.title, [{ name: 'as', label: 'Where it goes', type: 'select', options: [{ value: 'page', label: 'On the class page' }, { value: 'work', label: 'As an assignment' }], value: p.points != null ? 'work' : 'page' }, { name: 'n', label: 'Title', required: true, full: true, value: p.title },
      { name: 'u', label: 'Unit', type: 'select', options: [{ value: '', label: 'Not in a unit' }, ...list(r.units).map(u => ({ value: u.id, label: u.title }))] }, { name: 'p', label: 'Points, for an assignment', type: 'number', min: 0, value: p.points ?? '' }, { name: 'd', label: 'Due, for an assignment', type: 'date' },
      { name: 'post', label: 'Students see it', type: 'select', options: [{ value: 'no', label: 'Not yet' }, { value: 'yes', label: 'Now' }] }],
      'Put it in the class', f => act('place_lti_pick', { p_id: p.id, p_as: f.as, p_title: f.n, p_unit: f.u || null, p_points: f.as === 'work' && f.p ? +f.p : null, p_due_date: f.as === 'work' && f.d ? f.d : null, p_publish: f.post === 'yes' }, 'It is in the class')); });
  const pickIn = async t => { try { openTool(await rpc('lti_begin_pick', { p_class: toolClass, p_tool: t })); toast('Pick in the tool, then come back here. What you picked waits for you.'); } catch (err) { toast(err.message, 'bad'); } };
  bind('#pickin', 'click', () => pickers.length === 1 ? pickIn(pickers[0].id) : openDialog('Pick something in a tool', `<div class="formactions">${pickers.map(a => `<button type="button" class="ghost" data-in="${esc(a.id)}">${esc(a.name)}</button>`).join('')}</div>`, d => d.querySelectorAll('[data-in]').forEach(b => b.addEventListener('click', () => { closeDialog(); pickIn(b.dataset.in); }))));
  // Back from the tool: what was picked is there
  watching?.(); watching = null;
  if (pickers.length) { const back = () => { const here = location.hash.startsWith('#/learning/class-tools'); if (document.hidden || (here && document.querySelector('dialog[open]'))) return; watching?.(); watching = null; if (here) classTools(); };
    document.addEventListener('visibilitychange', back); watching = () => document.removeEventListener('visibilitychange', back); }
  bind('#acceptall', 'click', () => act('decide_lti_scores', { p_ids: pending.map(p => p.id), p_accept: true }, r => `${r.count} scores in the gradebook${r.left ? `. ${r.left} left for you to look at` : ''}`));
  bind('#dismissall', 'click', () => act('decide_lti_scores', { p_ids: pending.map(p => p.id), p_accept: false }, 'Dismissed'));
  bind('#addtool', 'click', () => formDialog('Add a tool to the class', [
    { name: 't', label: 'Tool', type: 'select', options: avail.map(a => ({ value: a.id, label: a.name + (a.scores ? '' : ' (no scores)') })) },
    { name: 'n', label: 'Title in the class', required: true, full: true },
    { name: 'p', label: 'Points (leave blank for no gradebook column)', type: 'number', min: 0 }, { name: 'd', label: 'Due', type: 'date' }],
    'Add', f => act('add_lti_link', { p_class: toolClass, p_tool: f.t, p_title: f.n, p_points: f.p ? +f.p : null, p_due: f.d ? `${f.d}T16:00:00` : null }, 'Added')));
}

// ---------------------------------------------------------------- Teaching and Learning › Rosters (OneRoster 1.2 CSV)
let roster = null;
const OR_FILES = ['orgs.csv', 'academicSessions.csv', 'courses.csv', 'classes.csv', 'users.csv', 'enrollments.csv'];
export async function rosters() {
  main().innerHTML = head('Rosters', 'Load classes and rosters from your student information system in OneRoster 1.2 CSV form. Unzip the bundle and choose its CSV files. Campuses and staff are matched, never created. Load students first, on <a href="#/learning/import">Import</a>.') +
    card('Files', `<input type="file" id="orf" aria-label="OneRoster files" accept=".csv" multiple><p class="small">Reads ${OR_FILES.map(f => `<code>${f}</code>`).join(', ')}. Other files are ignored.</p>
      ${roster ? `<p>${Object.entries(roster.files).map(([k, v]) => `${esc(k)}: ${v.length} rows`).join(' · ')}</p>
        <button class="ghost" id="prev">Preview</button> <button class="primary" id="load" ${roster.previewed ? '' : 'disabled'}>Load</button>` : ''}`) +
    (roster?.report ? card(roster.report.dry_run ? 'Preview: nothing has changed yet' : 'Loaded', `<p>${Object.entries(roster.report.loaded || {}).map(([k, v]) => `${esc(k.replace(/_/g, ' '))}: <b>${esc(v)}</b>`).join(' · ')}</p>
      ${table(list(roster.report.problems), [{ h: 'File', v: p => p.file }, { h: 'Row', v: p => p.id }, { h: 'Problem', v: p => p.problem }], { empty: 'No problems.' })}`) : '') +
    '<p class="small muted">Lists that load themselves each night, and grades going back, are under <a href="#/learning/class-lists-and-grades">Class lists and grades</a>.</p>';
  bind('#orf', 'change', async (e, el) => {
    const files = {};
    for (const f of el.files) if (OR_FILES.includes(f.name)) files[f.name] = parseCSV(await f.text());
    if (!Object.keys(files).length) return toast('None of those are OneRoster files.', 'bad');
    roster = { files }; rosters();
  });
  bind('#prev', 'click', async () => { try { roster.report = await rpc('oneroster_import', { p_files: roster.files, p_dry_run: true }); roster.previewed = true; rosters(); }
    catch (err) { toast(err.message, 'bad'); } });
  bind('#load', 'click', async () => { try { roster.report = await rpc('oneroster_import', { p_files: roster.files, p_dry_run: false }); roster.previewed = false; toast('Loaded', 'ok'); rosters(); }
    catch (err) { toast(err.message, 'bad'); } });
}

// ---------------------------------------------------------------- Teaching and Learning › Connections
export async function connectionsLearning() {
  const r = await rpc('my_connections'); const cs = r.connections || {};
  main().innerHTML = head('Connections', 'What your district has connected. Your district admin turns each on, and district policy says what data it may receive.') +
    table(Object.keys(NAMES).map(k => ({ k, ...(cs[k] || {}) })), [{ h: 'Connection', html: c => `<b>${esc(NAMES[c.k])}</b><div class="small muted">${esc(WHAT[c.k])}</div>` },
      { h: 'Status', html: c => (c.open ? pill('Open', 'ok') : `${pill('Not available')}<div class="small muted">${esc(list(c.reasons).join(' '))}</div>`) + (c.signed_in ? ` <button class="ghost sm" data-out="${esc(c.k)}">Disconnect</button><div class="small muted">You are signed in.</div>` : '') }], { search: false }) +
    (cs.claude_mcp?.open ? card('Use Claude with K12 Stack', `<ol class="numlist"><li>In Claude, open Settings › Connectors and add a custom connector.</li>
        <li>Use this address: <code>${esc(functionUrl('mcp'))}</code></li><li>Sign in with your district account when asked, and allow access.</li></ol>
        <p class="small">Claude can read the TEKS for your courses, search the library, see your classes as counts, and save drafts to your library or gradebook. Drafts stay private until you review them. It never sees student names, and nothing it does is published, graded or sent. Every call is logged.</p>`) : '');
  bind('[data-out]', 'click', (e, b) => act('disconnect_provider', { p_provider: b.dataset.out }, 'Disconnected'));
}

// Core › Outside tools for the System Architect: the server's own description, as on the phone (core_app_screen, 0694)
export async function outsideCore() {
  const j = await rpc('core_app_screen', { p_screen: 'Outside tools' });
  drawScreen(main(), j, { redraw: outsideCore, title: 'Outside tools', href: o => openAt('core', 'Outside tools', o) });
}

export default { 'Outside tools': sharedPage('learning', 'Outside tools'), 'Live class': sharedPage('learning', 'Live class'), 'Class tools': classTools, Rosters: rosters, Connections: connectionsLearning, 'Class lists and grades': sharedPage('learning', 'Class lists and grades') };
