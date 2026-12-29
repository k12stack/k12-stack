// Stand-in for supabase-js used by app/tests/smoke.mjs. Serves app/tests/snapshot.json: the tables and views the app
// reads, exported from a local database built from the migrations and supabase/seed/demo.sql (see CLAUDE.md).
// Server functions are recorded in window.__calls and answer "allowed".
const T = await (await fetch('/app/tests/snapshot.json')).json();
const { RPC } = await import(location.origin + '/app/tests/rpc-fixtures.js');
const { officeAnswer } = await import(location.origin + '/app/tests/office-fixtures.js');
// Rows a migration added after the snapshot was taken. Rebuilding it (scripts/app-snapshot.sh) brings them in, and then these do nothing
if (!T.capabilities.some(c => c.key === 'campus.desk.manage')) T.capabilities.push({ key: 'campus.desk.manage', app_id: 'campus', area: 'Set up', label: 'Set up leave, substitutes and calendars', description: 'Works only while the Human Resource Stack is off.', sensitive: true, sort: 50 });
for (const s of T.settings || []) if (/^subs_/.test(s.key) || ['hr_leave_default_order', 'hr_leave_round_to'].includes(s.key)) s.category = 'Leave and substitutes';
let persona = null;
window.__calls = [];

// A signed-in pilot user (set window.__signedIn = true): no organization until create_organization runs
const pilot = { org: null, apps: [], hat: 'arch' };
function pilotWhoami() {
  const hats = [{ person: 'arch', label: 'System Architect', level: 6, active: pilot.hat === 'arch' }, { person: 'dir', label: 'Director', level: 3, active: pilot.hat === 'dir' }];
  return { signed_in: true, email: 'gina@smalltown-isd.example', district: pilot.org?.name, org: pilot.org, apps: pilot.apps, hats: pilot.org ? hats : [],
    person: pilot.org ? { id: pilot.hat, name: 'Gina Ortiz', title: pilot.hat === 'arch' ? 'System Architect' : 'Director', level: pilot.hat === 'arch' ? 6 : 3 } : null, chief_of: [], roles: [] };
}
function query(table) {
  let rows = [...(T[table] || []), ...(window.__extra?.[table] || [])];   // a test can add rows the demo district doesn't have
  const q = {
    select: () => q,
    eq: (c, v) => { rows = rows.filter(r => r[c] === v); return q; },
    neq: (c, v) => { rows = rows.filter(r => r[c] !== v); return q; },
    is: (c, v) => { rows = rows.filter(r => (r[c] ?? null) === v); return q; },
    not: (c, op, v) => { if (op === 'is') rows = rows.filter(r => (r[c] ?? null) !== v); return q; },
    gte: (c, v) => { rows = rows.filter(r => r[c] >= v); return q; },
    lte: (c, v) => { rows = rows.filter(r => r[c] <= v); return q; },
    gt: (c, v) => { rows = rows.filter(r => r[c] > v); return q; },
    lt: (c, v) => { rows = rows.filter(r => r[c] < v); return q; },
    ilike: (c, v) => { const re = new RegExp('^' + String(v).replace(/[.*+?^${}()|[\]\\]/g, '\\$&').replace(/%/g, '.*') + '$', 'i'); rows = rows.filter(r => re.test(r[c] ?? '')); return q; },
    or: () => q,
    in: (c, vs) => { rows = rows.filter(r => vs.includes(r[c])); return q; },
    order: (c, o = {}) => { const d = o.ascending === false ? -1 : 1; rows.sort((a, b) => (a[c] > b[c] ? 1 : a[c] < b[c] ? -1 : 0) * d); return q; },
    limit: n => { rows = rows.slice(0, n); return q; },
    then: (res, rej) => Promise.resolve({ data: rows, error: null }).then(res, rej),
  };
  return q;
}
const demo = () => window.__demo || sessionStorage.getItem('mock.demo') || 'dede-1';
function whoami() {
  const d = T.demo_personas.find(p => p.key === persona);
  if (!d) return { persona: null };
  const person = d.person ? T.people.find(p => p.id === d.person) : null;
  const org = d.renter_org ? T.rental_orgs.find(o => o.id === d.renter_org) : null;
  if (person && window.__arch) return { persona, stack: d.stack, role_label: d.role_label, district: 'Demo ISD (synthetic)', architect_until: window.__arch, org: { id: demo(), kind: 'sandbox', shared: true, name: 'Demo ISD (synthetic)' },
    person: { id: 'backup', name: person.full_name + ' (System Architect backup)', title: 'System Architect backup', level: 6 }, renter_org: null, chief_of: [], apps: [] };   // 0354
  return { persona, stack: d.stack, role_label: d.role_label, district: 'Demo ISD (synthetic)',
    org: { id: demo(), kind: 'sandbox', shared: true, name: 'Demo ISD (synthetic)', starts_over_at: '2026-12-25T09:00:00Z' },
    roles: person ? (T.role_assignments || []).filter(a => a.person_id === person.id && !a.ends).map(a => ({ role: a.role, base: (T.roles || []).find(r => r.name === a.role)?.base || a.role, department: a.department_id })) : [],
    person: person && { id: person.id, name: person.full_name, title: person.title, level: person.level },
    renter_org: org && { id: org.id, name: org.name, status: org.status }, chief_of: [],
    lenses: d.guardian_email ? [{ kind: 'family', name: 'Maria Rivera' }] : d.student_local_id ? [{ kind: 'student', name: 'Ben', grade: '10' }] : person ? [{ kind: 'staff', name: person.full_name }] : [],
    apps: T.stack_catalog.filter(c => c.status === 'live').map(c => c.app_id) };
}
export function createClient() {
  window.__uploads = window.__uploads || [];
  return {
    storage: { from: bucket => ({   // UX-07: files go nowhere; the test reads what was sent
      upload: async (path, file) => { window.__uploads.push({ bucket, path, size: file?.size }); return { data: { path }, error: null }; },
      remove: async paths => { window.__calls.push({ fn: 'storage.remove', params: { bucket, paths } }); return { data: paths.map(name => ({ name })), error: null }; },
      createSignedUrl: async path => ({ data: { signedUrl: '#' + path }, error: null }) }) },
    auth: {
      getSession: async () => ({ data: { session: { access_token: 'mock-sign-in', user: { id: 'anon', is_anonymous: !!window.__visitor || ['family_parent', 'student_high'].includes(persona) } } } }),
      signInAnonymously: async () => ({ data: { session: { user: { id: 'anon' } } }, error: null }),
      signOut: async () => { window.__calls.push({ fn: 'auth.signOut' }); return { error: null }; },
      onAuthStateChange: () => ({ data: { subscription: { unsubscribe: () => {} } } }),   // these tests are never a demo visitor (0548): files go through as a district's do
      // Supabase Auth's MFA API (0288): one verified authenticator app unless a test sets window.__factors.
      // The code 000000 is wrong; any other six digits check out.
      mfa: {
        listFactors: async () => {
          const all = window.__factors ?? [{ id: 'f1', friendly_name: 'My phone', factor_type: 'totp', status: 'verified', created_at: '2026-12-01T15:00:00Z' }];
          return { data: { all, totp: all.filter(f => f.status === 'verified'), phone: [] }, error: null };
        },
        enroll: async p => {
          window.__calls.push({ fn: 'auth.mfa.enroll', params: p });
          return { data: { id: 'f9', type: 'totp', friendly_name: p.friendlyName, totp: { secret: 'JBSWY3DPEHPK3PXP', uri: 'otpauth://totp/K12%20Stack:demo?secret=JBSWY3DPEHPK3PXP&issuer=K12%20Stack',
            qr_code: 'data:image/svg+xml;utf-8,<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><rect width="10" height="10"/></svg>' } }, error: null };
        },
        challenge: async p => { window.__calls.push({ fn: 'auth.mfa.challenge', params: p }); return { data: { id: 'c1' }, error: null }; },
        verify: async p => { window.__calls.push({ fn: 'auth.mfa.verify', params: p });
          return p.code === '000000' ? { data: null, error: { message: 'Invalid TOTP code entered' } } : { data: { access_token: 'aal2' }, error: null }; },
        unenroll: async p => { window.__calls.push({ fn: 'auth.mfa.unenroll', params: p }); return { data: { id: p.factorId }, error: null }; },
      },
    },
    from: query,
    rpc: async (fn, params) => {
      window.__calls.push({ fn, params });
      if (window.__dropPunch && /^kiosk_/.test(fn)) return { data: null, error: { message: 'TypeError: Failed to fetch' } };
      if (fn === 'kiosk_sync') return { data: { allowed: true, results: params.p_punches.map(p => ({ ref: p.ref, taken: true })) }, error: null };
      // A test can answer a function for a while: window.__answers[fn] is the answer, or { seq: [...] } for answers in
      // turn (the last one repeats)
      const say = window.__answers?.[fn];
      if (say?.noSignal) return { data: null, error: { message: 'TypeError: Failed to fetch' } };   // the school was never reached
      if (say?.never) return new Promise(() => {});   // asked, and never answered
      if (say?.failed) return { data: null, error: say.failed, status: say.status || 500 };   // the server said no: { failed: { code, message }, status }
      if (say !== undefined) return { data: structuredClone(say?.seq ? (say.seq.length > 1 ? say.seq.shift() : say.seq[0]) : say), error: null };
      if (fn === 'start_demo') { persona = params.p_persona; return { data: { allowed: true, shared: true, new_sandbox: false }, error: null }; }
      // The shared demo (0730): set window.__demo to another id and it has started over; window.__owner is its owner's own account
      if (fn === 'demo_state') return { data: { allowed: true, demo: true, org: demo(), opened_at: '2026-12-24T09:00:03Z', starts_over_at: '2026-12-25T09:00:00Z', starting_over: false, may_start_over: !!window.__owner,
        ...(window.__owner ? { last: { why: 'night', outcome: 'Done', says: '9.1 seconds' } } : {}) }, error: null };
      if (fn === 'start_demo_over') { if (!window.__owner) return { data: { allowed: false, reason: 'Only the demo\'s owner can.' }, error: null }; window.__demo = 'dede-2'; return { data: { allowed: true, starting_over: true }, error: null }; }
      if (fn === 'end_demo') { persona = null; return { data: { allowed: true }, error: null }; }
      if (fn === 'whoami') return { data: window.__signedIn ? pilotWhoami() : whoami(), error: null };
      // Working as System Architect (0354)
      if (fn === 'my_architect') { const kind = /^supt_/.test(persona || '') ? 'Backup' : persona === 'it_director' ? 'Named' : null; return { data: { allowed: true, may: !!kind, kind, on: !!window.__arch, have: 2 }, error: null }; }
      if (fn === 'start_architect') { window.__arch = new Date(Date.now() + 36e5).toISOString(); return { data: { allowed: true, until: window.__arch, until_text: '9:40 PM' }, error: null }; }
      if (fn === 'stop_architect') { window.__arch = null; return { data: { allowed: true }, error: null }; }
      if (fn === 'my_organizations') return { data: pilot.org ? [{ id: 'org1', name: pilot.org.name, role: 'owner' }] : [], error: null };
      if (fn === 'create_organization') { pilot.org = { id: 'org1', name: params.p_name, kind: 'district' }; pilot.apps = params.p_stacks; return { data: { allowed: true, org: 'org1' }, error: null }; }
      if (fn === 'setup_board') return { data: { allowed: true, lead: true, district: pilot.org?.name, practice: false, cfo: { name: pilot.cfo || null, waits: !pilot.cfo }, stacks: [], off: [], helpers: [] }, error: null };
      if (fn === 'name_cfo') { pilot.cfo = params.p_name; return { data: { allowed: true, name: params.p_name, turned_on: true, say: 'Your CFO is named, and Business and Finance is on.' }, error: null }; }
      if (fn === 'switch_hat') { pilot.hat = params.p_person; return { data: { allowed: true }, error: null }; }
      if (fn === 'add_stacks') { pilot.apps = [...pilot.apps, ...params.p_app_ids]; return { data: { allowed: true }, error: null }; }
      // Large files (0356)
      if (fn === 'start_load') { window.__loads = [{ id: 'L-1', kind: params.p_kind, title: 'Devices', filename: params.p_filename, mine: true, total: params.p_total, loaded: 0, skipped: 0, problems: 0, status: 'Receiving', starts: new Date().toISOString(), created_at: new Date().toISOString(), open: true }]; return { data: { allowed: true, id: 'L-1', part: 2000 }, error: null }; }
      if (fn === 'add_load_rows') { const l = window.__loads[0]; if (params.p_from + params.p_rows.length > l.total) Object.assign(l, { status: 'Loading', loaded: 4000, problems: 2 }); return { data: { allowed: true }, error: null }; }
      if (fn === 'my_loads') return { data: structuredClone(window.__loads || []), error: null };
      if (fn === 'pay_rate_files') return { data: [{ file: 'F-1', filename: 'rates-2026.csv', by: 'Demo HR Specialist', when: '2026-12-20T20:00:00Z', waiting: 212, yearly: 190, hourly: 22, lowest: 18400, highest: 131000, no: null }], error: null };
      if (fn === 'approve_pay_rate_file') { const n = (window.__okd = (window.__okd || 0) + 1); return { data: { allowed: true, approved: n === 1 ? 200 : 12, left: n === 1 ? 12 : 0, own: false }, error: null }; }
      if (fn === 'import_rows') return { data: { status: params.p_commit ? 'Committed' : 'Checked', rows: params.p_rows.length, errors: 0, results: params.p_rows.map((r, i) => ({ row: i + 1, ok: true, message: 'ok' })) }, error: null };
      if (fn === 'request_reservation') return { data: { allowed: true, dates: [{ starts: params.p_starts, created: true, id: 'RES-9', total: 300 }] }, error: null };
      if (fn === 'rental_quote') return { data: { hours: 2, rate_class: 'Nonprofit', hourly: 50, rent: 100, equipment: 0, layout: 0, custodial: 120, deposit: 100, total: 320 }, error: null };
      if (fn === 'shared_screen') return { data: structuredClone(RPC.shared_screen[`${params.p_stack}/${params.p_screen}${params.p_ref && RPC.shared_screen[`${params.p_stack}/${params.p_screen}#`] ? '#' : ''}`] || { allowed: false, reason: 'Not recorded' }), error: null };   // 0450, app/tests/shared-screen-fixtures.js
      if (fn === 'bidder_home') return { data: structuredClone(RPC.bidder.home), error: null };
      if (fn === 'public_bids') return { data: structuredClone(RPC.bidder.board), error: null };
      if (fn === 'bidder_screen') return { data: structuredClone(RPC.bidder.screens[params.p_ref ? 'Out for bid#' : params.p_tab]), error: null };
      // The demo's parent and student (0553); everyone else gets the older one-page portal, as a district without 0553 does
      if (persona === 'family_parent' && fn === 'family_app') return { data: structuredClone(RPC.family.app), error: null };
      if (persona === 'family_parent' && fn === 'family_screen') return { data: structuredClone(RPC.family.screens[(params.p_student ? params.p_student + '/' : '') + params.p_screen] || { allowed: false, reason: 'Not recorded' }), error: null };
      if (persona === 'student_high' && fn === 'student_app') return { data: structuredClone(RPC.student.app), error: null };
      if (persona === 'student_high' && fn === 'student_screen') return { data: structuredClone(RPC.student.screens[params.p_screen] || { allowed: false, reason: 'Not recorded' }), error: null };
      if (fn === 'vendor_home') return { data: structuredClone(RPC.vendor.home), error: null };
      if (fn === 'vendor_screen') return { data: structuredClone(RPC.vendor.tabs[params.p_tab]), error: null };
      if (fn === 'contractor_home') return { data: structuredClone(RPC.contractor.home), error: null };
      if (fn === 'contractor_screen') return { data: structuredClone(RPC.contractor.tabs[params.p_tab]), error: null };
      const fk = [`${fn}^${params?.p_screen}^${params?.p_ref}`, `${fn}^${params?.p_screen}@${persona}`, `${fn}^${params?.p_screen}`, `${fn}#${params?.p_id}`, `${fn}~${params?.p_req}`, `${fn}|${params?.p_name}`, `${fn}/${params?.p_op}/${params?.p_args?.fact}@${persona}`, `${fn}/${params?.p_op}/${params?.p_args?.fact}`, `${fn}/${params?.p_op}@${persona}`, `${fn}@${persona}`, `${fn}:${params?.p_app}`, `${fn}/${params?.p_op}`, fn].find(k => k in RPC);   // a recorded false or [] is an answer too
      if (fk) return { data: structuredClone(RPC[fk]), error: null };
      const office = officeAnswer(fn, params, T);
      if (office !== undefined) return { data: structuredClone(office), error: null };
      if (fn === 'employee_ids') return { data: (T.people || []).filter(p => p.employee_id).map(p => ({ person: p.id, employee_id: p.employee_id })), error: null };
      if (fn === 'my_capabilities') return { data: (T.capabilities || []).filter(c => c.app_id === params.p_app).map(c => c.key), error: null };
      if (fn === 'public_bond_dashboard') return { data: T.__public, error: null };
if (fn === 'my_hr') return { data: T.__my_hr || { allowed: true }, error: null };
if (fn === 'pay_explainer') return { data: T.__my_hr?.pay || { allowed: true, lines: [] }, error: null };
      if (fn === 'submit_pay_app') return { data: { allowed: true, id: 'PA-9', amount_due: 1000, retainage_to_date: 50 }, error: null };
      if (fn === 'submit_requisition') return { data: { allowed: true, id: 'REQ-9', status: 'Pending approval', note: 'ok' }, error: null };
      return { data: { allowed: true, id: 'X-1', status: 'OK' }, error: null };
    },
  };
}
