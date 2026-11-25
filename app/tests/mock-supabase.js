// Stand-in for supabase-js used by app/tests/smoke.mjs. Serves app/tests/snapshot.json: the tables and views the app
// reads, exported from a local database built from the migrations and supabase/seed/demo.sql (see CLAUDE.md).
// Server functions are recorded in window.__calls and answer "allowed".
const T = await (await fetch('/app/tests/snapshot.json')).json();
let persona = null;
window.__calls = [];

const CATALOG = [
  { app_id: 'work_orders', name: 'Work Order Stack', sort: 1 }, { app_id: 'purchasing', name: 'Purchasing Stack', sort: 2 },
  { app_id: 'business_office', name: 'Business Office Stack', sort: 3 }, { app_id: 'facility_rentals', name: 'Facility Rental Stack', sort: 4 },
  { app_id: 'projects', name: 'Project Management Stack', sort: 5 }];
// A signed-in pilot user (set window.__signedIn = true): no organization until create_organization runs
const pilot = { org: null, apps: [], hat: 'arch' };
function pilotWhoami() {
  const hats = [{ person: 'arch', label: 'System Architect', level: 6, active: pilot.hat === 'arch' }, { person: 'dir', label: 'Director', level: 3, active: pilot.hat === 'dir' }];
  return { signed_in: true, email: 'gina@smalltown-isd.example', district: pilot.org?.name, org: pilot.org, apps: pilot.apps, hats: pilot.org ? hats : [],
    person: pilot.org ? { id: pilot.hat, name: 'Gina Ortiz', title: pilot.hat === 'arch' ? 'System Architect' : 'Director', level: pilot.hat === 'arch' ? 6 : 3 } : null, chief_of: [], roles: [] };
}
function query(table) {
  let rows = [...(table === 'stack_catalog' ? CATALOG : (T[table] || []))];
  const q = {
    select: () => q,
    eq: (c, v) => { rows = rows.filter(r => r[c] === v); return q; },
    in: (c, vs) => { rows = rows.filter(r => vs.includes(r[c])); return q; },
    order: (c, o = {}) => { const d = o.ascending === false ? -1 : 1; rows.sort((a, b) => (a[c] > b[c] ? 1 : a[c] < b[c] ? -1 : 0) * d); return q; },
    limit: n => { rows = rows.slice(0, n); return q; },
    then: (res, rej) => Promise.resolve({ data: rows, error: null }).then(res, rej),
  };
  return q;
}
function whoami() {
  const d = T.demo_personas.find(p => p.key === persona);
  if (!d) return { persona: null };
  const person = d.person ? T.people.find(p => p.id === d.person) : null;
  const org = d.renter_org ? T.rental_orgs.find(o => o.id === d.renter_org) : null;
  return { persona, stack: d.stack, role_label: d.role_label, district: 'Demo ISD (synthetic)',
    org: { kind: 'sandbox', name: 'Demo ISD (synthetic)', expires_at: new Date(Date.now() + 7 * 864e5).toISOString() },
    person: person && { id: person.id, name: person.full_name, title: person.title, level: person.level },
    renter_org: org && { id: org.id, name: org.name, status: org.status }, chief_of: [] };
}
export function createClient() {
  return {
    auth: {
      getSession: async () => ({ data: { session: { user: { id: 'anon' } } } }),
      signInAnonymously: async () => ({ data: { session: { user: { id: 'anon' } } }, error: null }),
    },
    from: query,
    rpc: async (fn, params) => {
      window.__calls.push({ fn, params });
      if (fn === 'start_demo') { const fresh = !window.__sandbox; window.__sandbox = true; persona = params.p_persona; return { data: { allowed: true, new_sandbox: fresh }, error: null }; }
      if (fn === 'reset_sandbox') { window.__sandbox = false; persona = null; return { data: { allowed: true }, error: null }; }
      if (fn === 'end_demo') { persona = null; return { data: { allowed: true }, error: null }; }
      if (fn === 'whoami') return { data: window.__signedIn ? pilotWhoami() : whoami(), error: null };
      if (fn === 'my_organizations') return { data: pilot.org ? [{ id: 'org1', name: pilot.org.name, role: 'owner' }] : [], error: null };
      if (fn === 'create_organization') { pilot.org = { id: 'org1', name: params.p_name, kind: 'district' }; pilot.apps = params.p_stacks; return { data: { allowed: true, org: 'org1' }, error: null }; }
      if (fn === 'switch_hat') { pilot.hat = params.p_person; return { data: { allowed: true }, error: null }; }
      if (fn === 'add_stacks') { pilot.apps = [...pilot.apps, ...params.p_app_ids]; return { data: { allowed: true }, error: null }; }
      if (fn === 'import_rows') return { data: { status: params.p_commit ? 'Committed' : 'Checked', rows: params.p_rows.length, errors: 0, results: params.p_rows.map((r, i) => ({ row: i + 1, ok: true, message: 'ok' })) }, error: null };
      if (fn === 'request_reservation') return { data: { allowed: true, dates: [{ starts: params.p_starts, created: true, id: 'RES-9', total: 300 }] }, error: null };
      if (fn === 'rental_quote') return { data: { hours: 2, rate_class: 'Nonprofit', hourly: 50, rent: 100, equipment: 0, layout: 0, custodial: 120, deposit: 100, total: 320 }, error: null };
      if (fn === 'public_bond_dashboard') return { data: T.__public, error: null };
      if (fn === 'submit_pay_app') return { data: { allowed: true, id: 'PA-9', amount_due: 1000, retainage_to_date: 50 }, error: null };
      if (fn === 'submit_requisition') return { data: { allowed: true, id: 'REQ-9', status: 'Pending approval', note: 'ok' }, error: null };
      return { data: { allowed: true, id: 'X-1', status: 'OK' }, error: null };
    },
  };
}
