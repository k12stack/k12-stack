// Answers for the server functions the newer screens read (IT, Campus, Access, Integrations), so app/tests/smoke.mjs can
// render them. Recorded from the demo district through the real functions as each stack's demo login, cut to a few rows each.
// When a function's answer changes shape, record it again.
const tech = { roles: [{ base: 'Director', role: 'Director', department: 'technology' }], person: 'd0000000-0000-0000-0000-000000000014', allowed: true,
  capabilities: [
    { by: null, key: 'technology.ticket.view', area: 'Tickets', label: 'See tickets', reason: null, override: null, effective: true, from_role: true, sensitive: false, description: 'See every IT ticket, its time and supplies.' },
    { by: null, key: 'technology.ticket.assign', area: 'Tickets', label: 'Assign and reassign tickets', reason: null, override: null, effective: true, from_role: true, sensitive: false, description: 'Dispatch tickets to technicians and change priority.' },
    { by: null, key: 'technology.team.manage', area: 'Team', label: "Manage the team's access", reason: null, override: 'grant', effective: true, from_role: false, sensitive: true, description: 'Grant or remove these permissions.' }] };
const campus = { roles: [{ base: 'Principal', role: 'Principal', department: 'campus_rbe' }], person: 'd1000000-0000-0000-0000-000000000001', allowed: true,
  capabilities: [
    { by: null, key: 'campus.staff.view', area: 'My campus', label: 'See the campus staff', reason: null, override: null, effective: true, from_role: true, sensitive: false, description: 'The staff list for the campuses this person serves.' },
    { by: null, key: 'campus.absence.approve', area: 'Absences', label: 'Approve staff absences', reason: null, override: null, effective: true, from_role: true, sensitive: true, description: 'Approve or deny absence requests from campus staff.' },
    { by: null, key: 'campus.sub.contact', area: 'Substitutes', label: 'See sub phone numbers', reason: null, override: 'deny', effective: false, from_role: true, sensitive: true, description: 'Phone numbers and email of eligible substitutes.' }] };

const device = { age: 4.8, due: '2026-02-03', ref: '4e93d61d-43b6-497d-b7b5-1120165bb631', tag: 'CB-CCE-0305', cost: 259, flag: 'Past expected life', name: 'Chromebook, Grade 3 cart A #5',
  site: 'Cypress Creek Elementary (demo)', model: 'Dell Chromebook 3100', score: 96, due_fy: 2026, serial: 'SN6D836F61F', source: 'device', status: 'In service', repairs: 913,
  assigned: 'Grade 3 cart A', category: 'Chromebook', purchased: '2022-02-03', life_years: 4, criticality: 2, warranty_ends: '2025-02-02', replacement_cost: 310 };
const server = { ...device, age: 7.7, due: '2024-03-21', ref: '88ed3d9b-9ab6-46b8-b3c5-0111c3f55474', tag: 'DC-SRV-01', cost: 11000, name: 'PowerEdge R750', site: 'District data center (demo)',
  model: 'PowerEdge R750', score: 91, due_fy: 2024, serial: 'SRV-59943', source: 'network', status: 'Up', repairs: 0, assigned: 'Data center', category: 'Server', purchased: '2019-03-21',
  life_years: 5, criticality: 4, warranty_ends: '2024-03-20', replacement_cost: 12000 };
const supply = (key, name, used90, onHand, cover, verdict, tone) => ({ key, item: key, name, used90, on_hand: onHand, cover_days: cover, lead_days: 7, unit_cost: 2.8, reorder_qty: 200,
  reorder_point: 60, suggested_reorder_point: 10, open_req: null, action: tone === 'warn' ? 'adjust' : null,
  rec: { tone, verdict, summary: 'Stock and reorder point fit how fast it is used.', reasons: [{ ok: null, text: `Use: ${used90} in the last 90 days.` }, { ok: true, text: `Cover: ${onHand} on hand lasts about ${cover} days.` }] } });

export const RPC = {
  'capability_matrix:technology': tech,
  'capability_matrix:campus': campus,
  'capability_matrix:core': tech,
  equipment_search: { allowed: true, total: 2, current_fy: 2027, rows: [device, server],
    facets: { flag: [{ n: 789, v: 'Past expected life' }, { n: 318, v: 'Due this year' }], site: [{ n: 42, v: 'Aspen Elementary (demo)' }, { n: 115, v: 'Bayou City High (demo)' }],
      category: [{ n: 1857, v: 'Wireless' }, { n: 538, v: 'Network' }] },
    summary: { count: 2658, value: 4865300, due_next: 318, past_life: 789, warranty_90: 7, due_next_cost: 757400, past_life_cost: 1685240, warranty_expired: 1026 } },
  replacement_forecast: { allowed: true, current_fy: 2027, categories: ['Chromebook', 'Classroom AV'],
    years: [{ fy: 2027, cost: 757400, count: 318, by_category: { Power: 74750, Server: 12000, Network: 531200, Wireless: 137280, Chromebook: 620 } },
      { fy: 2028, cost: 438350, count: 249, by_category: { Power: 40500, Server: 12000, Network: 251400, Wireless: 132600, Chromebook: 900 } }],
    backlog: { cost: 1685240, count: 789, critical: 41 },
    by_site: [{ site: 'Lakeshore Middle (demo)', backlog: 63, due_cost: 0, backlog_cost: 105150 }, { site: 'Northgate Middle (demo)', backlog: 63, due_cost: 0, backlog_cost: 105150 }],
    top_risk: [device, server], backlog_by_category: { Power: 117950, Server: 48000, Network: 1139900, Wireless: 379080, Chromebook: 310 } },
  recommend_supply_actions: { allowed: true, items: [supply('T-CAT6-3', 'Cat6 patch cable, 3 ft', 84, 176, 189, 'Healthy', 'ok'), supply('T-CB-CHG', 'Chromebook charger, USB-C 45W', 47, 260, 498, 'Overstocked', 'warn')] },
  team_locations: { allowed: true,
    team: [{ lat: null, lng: null, name: 'Demo Field Technician', open: 3, role: 'Specialist', title: 'Field Technician', person: 'd0000000-0000-0000-0000-000000000016', source: null, sharing: false, updated_at: null, working_on: null }],
    campuses: [{ key: 'CCE', lat: 29.5701, lng: -95.6022, name: 'Cypress Creek Elementary (demo)', open: 3 }, { key: 'FHS', lat: 29.6197, lng: -95.6336, name: 'Founders High (demo)', open: 3 }] },
};

const rec = (tone, verdict, summary, text) => ({ tone, verdict, summary, reasons: [{ ok: true, text }] });
const ups = { id: '1f6f0aaa-5b9d-4dd7-8371-51a804', site: 'Pecan Grove Elementary (demo)', site_id: '9fe5ed1d-9446-49e5-86a1-113ea8', closet: 'MDF', hostname: 'PGE-MDF-UPS',
  model: 'Smart-UPS SMT3000RM2U', status: 'Up', load_pct: 46.2, charge_pct: 71, on_battery: true, capacity_va: 3000, runtime_min: 17, last_self_test: '2026-11-26', self_test_result: 'Passed',
  battery_installed: '2022-08-31', battery_life_months: 48,
  eval: { rec: rec('bad', 'On battery', 'Running on battery for 9 minutes', 'Load: 46% of 3000 VA, powering 7 devices.'), protects: 7, age_months: 51, health_pct: 39, battery_cost: 420, projected_min: 7 } };
Object.assign(RPC, {
  net_overview: { allowed: true, demo: true, can_manage: true, at: '2026-11-29T04:14:30Z', health: 97.4, availability: 99.984,
    ups: { low: 15, total: 242, on_battery: 1, battery_due: 5 }, wan: { mbps: 101565, capacity: 282000 }, live: { links: [], nodes: [] },
    kinds: { UPS: { n: 242, bad: 1 }, Core: { n: 2, bad: 0 }, Router: { n: 2, bad: 0 }, 'Access point': { n: 1857, bad: 12 }, 'Access switch': { n: 478, bad: 3 } },
    sites: [{ id: 'f988bd19-cbb7-41d6-9f80-2f66b0', key: 'ASP23', lat: 29.4898, lng: -95.5583, down: 0, kind: 'Campus', name: 'Aspen Elementary (demo)', level: 'Elementary', nodes: 42, clients: 466, degraded: 0, on_battery: 0 }],
    counts: { up: 2621, down: 4, sites: 49, total: 2638, clients: 28496, degraded: 1, maintenance: 0, unreachable: 12 },
    samples: [{ at: '2026-11-28T19:28:41Z', down: 4, health: 97.27, degraded: 1, wan_mbps: 14044.6, unreachable: 12 }, { at: '2026-11-28T19:33:41Z', down: 4, health: 97.4, degraded: 1, wan_mbps: 15010.2, unreachable: 12 }],
    incidents: [{ id: '06558aeb-37ab-4fd4-bbe8-54cff8', kind: 'Down', node: 'b9772956-0d13-4b0d-a69a-d4e645', site: 'Founders High (demo)', closet: 'IDF-3', ticket: null,
      message: 'Switch stopped responding.', site_id: 'fec3be94-07e9-4cd5-8c34-1005a3', hostname: 'FHS-IDF3-SW1', severity: 'Critical', node_kind: 'Access switch',
      started_at: '2026-11-28T19:16:31Z', suppressed: 12, acknowledged: false }],
    top_links: [{ a: 'DC-CORE-2', b: 'RID36-MDF-DS1', id: '0d3fa98f-add9-4e21-bd93-a4c708', site: 'Ridgemont High (demo)', util: 93, media: 'WAN', speed_mbps: 1000 }],
    ups_watch: [{ ...ups, ord: 0, proj: 7 }] },
  net_topology: { allowed: true, links: [], nodes: [], sites: [{ i: 0, id: '5a5acb99-2792-4b0c-8310-f1abb7', key: 'DC', lat: 29.6125, lng: -95.6141, kind: 'Data center', name: 'District data center (demo)', level: 'Other' }] },
  net_ups_list: { allowed: true, rows: [ups], facets: [{ n: 196, v: 'Healthy' }, { n: 29, v: 'Replace battery' }],
    summary: { plan: 16, total: 242, replace: 29, plan_cost: 4320, protected: 2396, on_battery: 1, min_runtime: 5, replace_cost: 5700, median_runtime: 30 } },
  net_discovery_state: { allowed: true, demo: true, can_manage: true, runs: [], pending: 0, last_run: null, collectors: [], pending_codes: [],
    sites: [{ id: '5a5acb99-2792-4b0c-8310-f1abb7', name: 'District data center (demo)' }],
    config: { ranges: null, exclude: null, schedule: null, updated_at: null, updated_by: null, snmp_version: null } },
  cyber_overview: { allowed: true, can_manage: true,
    apps: [{ id: 'b6827dd3-ff65-4ee9-bba4-25ada71785db', name: 'AI Writing Coach', status: 'Pending review', vendor: 'Scribe Labs', used_by: 'Students', student_data: true,
      dpa_signed_on: null, dpa_expires_on: null, consent_on_file: false, consent_required: true }],
    live: { id: null, score: 72.7, run_at: '2026-11-29T04:14:41Z', best_met: 3, best_total: 9, required_met: 15, required_total: 22,
      results: [{ id: '07eff9fe-3bdd-4430-81a9-5c3ee3d964bb', due: null, fix: 'Have the superintendent designate a coordinator.', code: 'G1', hint: null, check: 'coordinator',
        owner: 'Superintendent', plain: 'The superintendent names a cybersecurity coordinator.', title: 'Cybersecurity coordinator designated', detail: 'Demo IT Director, designated Aug 1, 2024',
        source: 'Texas law', status: 'Met', applies: true, category: 'Governance', citation: 'Tex. Educ. Code §11.175(d)', evidence: [], required: true, frequency: 'Keep current' },
        { id: '17eff9fe-3bdd-4430-81a9-5c3ee3d964bb', due: '2026-12-31', fix: 'Patch the two overdue known-exploited vulnerabilities.', code: 'T4', hint: null, check: 'kev_overdue',
        owner: 'IT', plain: 'Known-exploited vulnerabilities are patched on time.', title: 'Known-exploited vulnerabilities patched', detail: '2 overdue',
        source: 'Federal guidance', status: 'Not met', applies: true, category: 'Technical', citation: 'CISA BOD 22-01', evidence: [], required: false, frequency: 'Monthly' }] },
    history: [{ id: 'eefef531-7847-4794-9da6-0a1d23025543', score: 64.5, run_at: '2026-08-25T15:00:00Z', required_met: 13, required_total: 22 }],
    metrics: { edr_pct: { text: null, as_of: '2026-11-17', value: 91, source: 'EDR console' }, mfa_pct: { text: null, as_of: '2026-11-17', value: 96.4, source: 'email admin console' },
      kev_overdue: { text: null, as_of: '2026-11-18', value: 2, source: 'vulnerability scanner' }, dmarc_policy: { text: 'quarantine', as_of: '2026-11-17', value: null, source: 'DNS' } },
    last_run: { by: 'Demo IT Director', id: 'd044e3ae-12dd-4632-a4ae-5847a444fe67', score: 72.7, run_at: '2026-11-17T15:00:00Z', best_met: 3, best_total: 9, required_met: 15, required_total: 22 },
    settings: { erate: true, coordinator: 'd0000000-0000-0000-0000-000000000014', designated_on: '2024-08-01', coordinator_name: 'Demo IT Director', staff_target_pct: 95, staff_frequency_months: 12 },
    training: [{ id: '4a347117-2e53-42f2-9d49-407f03cc0562', name: 'Demo IT Director', person: 'd0000000-0000-0000-0000-000000000014', program: 'Texas AI Awareness Training',
      group_kind: 'Coordinator', course_kind: 'AI', completed_on: '2026-03-02' }],
    incidents: [{ id: 'f455beb5-a448-4e89-96eb-6399c2d2b04f', ref: 'CI-2026-04', kind: 'Phishing or account takeover', title: 'Staff mailbox takeover from a phishing email',
      summary: "A counselor's account was taken over.", closed_at: '2026-11-20T15:00:00Z', logged_by: 'd0000000-0000-0000-0000-000000000014', created_at: '2026-11-28T20:55:14Z',
      detected_at: '2026-10-27T14:10:00Z', recovered_at: '2026-11-13T21:00:00Z', student_data: true, txcc_final_at: '2026-11-20T15:00:00Z', ag_notified_at: null, tea_reported_at: '2026-10-28T20:30:00Z',
      texans_affected: 38, txcc_reported_at: '2026-10-28T20:30:00Z', parents_notified_at: '2026-11-04T18:00:00Z', individuals_notified_at: '2026-11-04T18:00:00Z' }],
    prohibited: [{ id: 'd6650980-9f06-4c24-b675-642f538f6c17', app: 'TikTok', note: 'District-issued staff phones', found_on: '2026-11-18', cleared_on: null, device_count: 3 }],
    training_year: { end: '2027-08-31', start: '2026-09-01' },
    staff_training: { id: '244ca27f-d84e-486f-80e9-cec7ab2a1751', as_of: '2026-11-20', source: 'the district training system', required: 6840, completed: 6012 } },
  cyber_people_options: [],
});

// Campus and Student Services
const stub = (id, payDate) => ({ id, net: 1565.64, ytd: null, gross: 2180.08, hours: null, source: 'Demo payroll', pay_date: payDate, period_start: null, period_end: null,
  earnings: [{ code: 'REG', name: 'Regular salary', hours: null, amount: 2180.08 }],
  deductions: [{ code: 'TRS', name: 'TRS member contribution (8.25%)', amount: 179.86, pretax: true }, { code: 'HLTH', name: 'TRS-ActiveCare health', amount: 245, pretax: true },
    { code: 'FIT', name: 'Federal income tax', amount: 189.58, pretax: false }] });
Object.assign(RPC, {
  my_day: { allowed: true, caps: ['campus.staff.view'], time: null, clock: false, roles: ['Teacher'], is_sub: false, leader: null, sources: {},
    campus: 'Riverbend Elementary', campus_id: '4ce6ebff-48bb-4a63-bf96-8494d701e028', supervisor: 'Maya Ellison (synthetic)',
    person: { id: 'd0000000-0000-0000-0000-000000000012', name: 'Demo Teacher', title: 'Teacher, Grade 3', employee_id: 'DEMO-0018' },
    stubs: [stub('c944ca97-dfc7-4980-9780-573e2c777a27', '2026-11-15'), stub('cee86df9-7135-4561-a621-36ec976ed545', '2026-10-31')],
    absences: [{ id: '24da089b-147d-4421-8ca9-c56296e0277e', sub: null, ends: '2026-12-10', leave: 'State personal leave', starts: '2026-12-10', status: 'Requested', portion: 'Full day', workdays: 1, needs_sub: false, unpaid_days: 0 },
      { id: 'e52079be-35fb-454c-b9ef-f1f2a8001146', sub: { sub: 'Pat Okafor (synthetic)', job_no: 'SUB-1005', status: 'Filled' }, ends: '2026-11-20', leave: 'State personal leave', starts: '2026-11-20',
        status: 'Approved', portion: 'Full day', workdays: 1, needs_sub: true, unpaid_days: 0 }],
    calendar: { code: '187SEP', name: 'Teachers, 187 days', last_day: '2027-05-27', next_pay: '2026-11-30', first_day: '2026-08-10', pay_dates: ['2026-11-15', '2026-11-30'], days_worked: 74, school_year: '2026-2027', contract_days: 187 },
    employee: { pay_type: 'Salaried', hire_date: '2026-11-03', trs_member: true, years_here: 0.1, trs_service_years: 7 },
    position: { code: 'T-RBE-101', since: '2026-11-03', title: 'Teacher, Grade 3', campus: 'Riverbend Elementary (demo)' },
    training: [{ id: 'TITLE-IX', due: '2026-11-01', basis: '34 CFR 106.45(b)(1)(iii)', title: 'Title IX: sexual harassment', renews: 'Yearly', source: null, status: 'Overdue', completed_on: null },
      { id: 'CHILD-ABUSE', due: '2026-10-01', basis: 'TEC 38.0041', title: 'Child abuse prevention', renews: 'Yearly', source: 'Demo', status: 'Complete', completed_on: '2026-08-28' }],
    favorites: [{ id: 'd2000000-0000-0000-0000-000000000011', name: 'Pat Okafor (synthetic)' }],
    credentials: [{ id: '507df339-eff9-4cbd-a5a4-c17b6b5ec165', kind: 'Certificate', number: '3100448', status: 'Active', expires: '2030-09-29', verified: true, days_left: 1400, credential: 'Standard Classroom Teacher certificate' }],
    pay: { allowed: true, person: 'Demo Teacher', status: 'Approved', lines: ['Your position pays $64,200.00 for a full year of 187 workdays.'],
      numbers: { checks: 20, calendar: '187SEP', days_paid: 127, daily_rate: 343.32, annual_rate: 64200, first_check: '2026-11-15', check_amount: 2180.08, contract_days: 187, contract_amount: 43601.64, full_year_checks: 24 } },
    leave: { allowed: true, school_year: '2026-2027', default_order: ['LSL', 'STPB'], absences: [], other_leave: [],
      balances: [{ id: 'LSL', name: 'Local sick leave', basis: 'DEC(LOCAL)', counts: 'workdays', source: 'Local', balance: 3.5, used_this_year: 0, granted_this_year: 3.5 },
        { id: 'STPB', name: 'State personal leave', basis: 'TEC 22.003(a)', counts: 'workdays', source: 'State', balance: 3.5, used_this_year: 0, granted_this_year: 3.5 }] } },
  campus_absences: { allowed: true, rows: [
    { id: '24da089b-147d-4421-8ca9-c56296e0277e', sub: null, ends: '2026-12-10', name: 'Demo Teacher', leave: 'State personal leave', title: 'Teacher, Grade 3', person: 'd0000000-0000-0000-0000-000000000012',
      starts: '2026-12-10', status: 'Requested', portion: 'Full day', workdays: 1, needs_sub: false, unpaid_days: 0 },
    { id: '1a203d4a-4804-4507-b443-8962b2449cb5', sub: { sub: 'Linda Garza (synthetic)', job_no: 'SUB-1006', status: 'Filled' }, ends: '2026-12-02', name: 'Sam Rivera (synthetic)', leave: 'Local sick leave',
      title: 'Teacher, Special Education', person: 'd1000000-0000-0000-0000-000000000006', starts: '2026-12-02', status: 'Approved', portion: 'Full day', workdays: 1, needs_sub: true, unpaid_days: 0 }] },
  campus_fill_board: { allowed: true, contact: true, from: '2026-11-29', to: '2026-12-13', campuses: ['Riverbend Elementary'],
    jobs: [{ id: 'af597100-100a-4342-9e44-952021b69535', pay: 100, sub: null, via: null, starts: '2026-11-30', ends: '2026-11-30', kind: 'Custodian', notes: 'Cafeteria after lunch, then halls B and C.',
      stage: 'Everyone', title: 'Lead Custodian, Riverbend', absent: 'Rosa Mendez (synthetic)', campus: 'Riverbend Elementary', job_no: 'SUB-1007', offers: 2, opened: 0, reason: 'Absence',
      status: 'Open', history: [], portion: 'Full day', declined: 0, start_time: '7:30 AM', end_time: '3:30 PM', sub_phone: null, confirm_code: null, favorites_until: null },
      { id: '757a3e09-18c5-4780-8b2f-7e3d61a5fc44', pay: 130, sub: 'Linda Garza (synthetic)', via: 'App', starts: '2026-12-02', ends: '2026-12-02', kind: 'Teacher', notes: 'Math block 8:00-9:30.',
      stage: 'Everyone', title: 'Teacher, Special Education', absent: 'Sam Rivera (synthetic)', campus: 'Riverbend Elementary', job_no: 'SUB-1006', offers: 3, opened: 1, reason: 'Absence',
      status: 'Filled', history: [], portion: 'Full day', declined: 0, start_time: '7:30 AM', end_time: '3:30 PM', sub_phone: '281-555-0112', confirm_code: 'B48434', favorites_until: null }],
    positions: [{ id: '1225bb10-8e79-47e4-a451-b5a31edc33a2', kind: 'Office', title: 'Administrative Assistant, Riverbend', campus: 'Riverbend Elementary', holder: 'Gloria Pham (synthetic)' }] },
  campus_staff_list: { allowed: true, rows: [
    { id: 'd2000000-0000-0000-0000-000000000005', out: false, name: 'Bettye Morales (synthetic)', email: null, roles: [], title: 'Cafeteria Worker, Riverbend', campus: 'Riverbend Elementary' },
    { id: 'd2000000-0000-0000-0000-000000000001', out: true, name: 'Carmen Ruiz (synthetic)', email: null, roles: ['Assistant Principal'], title: 'Assistant Principal, Riverbend', campus: 'Riverbend Elementary' }] },
});

// A sub's one-time link (no sign-in)
Object.assign(RPC, {
  sub_offer_view: { allowed: true, district: 'Demo ISD (synthetic)', sub: 'Joy Nguyen (synthetic)', status: 'Open', mine: false, why_not: null, texts_on: true, favorites_until: null,
    job: { job_no: 'SUB-1011', campus: 'Riverbend Elementary', starts: '2026-12-01', ends: '2026-12-01', start_time: '7:30 AM', end_time: '3:30 PM', portion: 'Full day',
      title: 'Administrative Assistant, Riverbend', covering: null, pay: 95, notes: 'Front office coverage.' } },
  sub_offer_respond: { allowed: true, confirm_code: 'C49C5C' },
});

// The same My day as the principal: a leader with requests to approve and an absence pattern
RPC['my_day@campus_principal'] = { ...RPC.my_day, roles: ['Principal'], favorites: [], absences: [],
  caps: ['campus.staff.view', 'campus.absence.view', 'campus.absence.enter', 'campus.absence.approve', 'campus.sub.fill', 'campus.sub.contact', 'campus.team.manage'],
  person: { id: 'd1000000-0000-0000-0000-000000000001', name: 'Maya Ellison (synthetic)', title: 'Principal, Riverbend', employee_id: 'DEMO-1001' },
  leader: { may_approve: true,
    pending: [{ id: '24da089b-147d-4421-8ca9-c56296e0277e', name: 'Lena Ortiz (synthetic)', title: 'Teacher, Kindergarten', starts: '2026-12-01', ends: '2026-12-01', portion: 'Morning',
      leave: 'State personal leave', workdays: 0.5, unpaid_days: 0, needs_sub: true, sub: { job_no: 'SUB-1008', status: 'Open', sub: null }, note: 'Doctor appointment' }],
    patterns: [{ name: 'Jordan Patel (synthetic)', title: 'Teacher, Grade 4', days: 7, absences: 6, mon_fri: 5, unpaid: 0 }] } };
RPC.campus_post_job = { allowed: true, job_no: 'SUB-1012', offered: 4 };

// District portals and the family portal (0075), recorded from the demo district
export const PORTAL = {"district_portals": {"base": "https://app.k12stack.org", "city": "Cedar Springs", "logo": null, "slug": "demo", "color": "#1F4E79", "found": true, "state": "TX", "accent": "#C8102E", "sample": true, "portals": [{"key": "family", "name": "Family portal", "open": true, "blurb": "Parents and guardians: your students, and family members you invite. Sign in with the email the campus has on file."}, {"key": "staff", "name": "Staff sign-in", "open": true, "blurb": "District employees: sign in with your district account."}, {"key": "jobs", "name": "Jobs", "open": true, "blurb": "Open positions. One profile works for every district on K12 Stack.", "count": 5}, {"key": "rentals", "name": "Facility rentals", "open": true, "blurb": "Community groups: request a gym, field or room. The district confirms insurance and rates."}, {"key": "bond", "name": "Bond dashboard", "open": true, "blurb": "How bond money is being spent, project by project."}], "website": "https://www.k12stack.org", "district": "Demo ISD"}, "district_portal_links": {"allowed": true, "portals": [{"key": "family", "url": "https://app.k12stack.org/#/d/demo/family", "name": "Family portal", "open": true, "blurb": "Parents and guardians: your students, and family members you invite. Sign in with the email the campus has on file.", "snippet": "<a href=\"https://app.k12stack.org/#/d/demo/family\" target=\"_blank\" rel=\"noopener\">Family portal</a>"}, {"key": "staff", "url": "https://app.k12stack.org/#/d/demo/staff", "name": "Staff sign-in", "open": true, "blurb": "District employees: sign in with your district account.", "snippet": "<a href=\"https://app.k12stack.org/#/d/demo/staff\" target=\"_blank\" rel=\"noopener\">Staff sign-in</a>"}, {"key": "jobs", "url": "https://app.k12stack.org/#/d/demo/jobs", "name": "Jobs", "open": true, "blurb": "Open positions. One profile works for every district on K12 Stack.", "count": 5, "snippet": "<a href=\"https://app.k12stack.org/#/d/demo/jobs\" target=\"_blank\" rel=\"noopener\">Jobs</a>"}, {"key": "rentals", "url": "https://app.k12stack.org/#/d/demo/rentals", "name": "Facility rentals", "open": true, "blurb": "Community groups: request a gym, field or room. The district confirms insurance and rates.", "snippet": "<a href=\"https://app.k12stack.org/#/d/demo/rentals\" target=\"_blank\" rel=\"noopener\">Facility rentals</a>"}, {"key": "bond", "url": "https://app.k12stack.org/#/d/demo/bond", "name": "Bond dashboard", "open": true, "blurb": "How bond money is being spent, project by project.", "snippet": "<a href=\"https://app.k12stack.org/#/d/demo/bond\" target=\"_blank\" rel=\"noopener\">Bond dashboard</a>"}], "district": "Demo ISD", "directory": "https://app.k12stack.org/#/d/demo", "directory_snippet": "<a href=\"https://app.k12stack.org/#/d/demo\" target=\"_blank\" rel=\"noopener\">Demo ISD portals</a>"}, "family_registration_status": {"link": "https://app.k12stack.org/#/d/demo/family", "mode": "manual", "allowed": true, "families": [{"name": "Daniel Rivera", "email": "daniel.rivera@demo.example", "campus": "RBE", "status": "Not invited yet", "guardian": "d6000000-0000-0000-0000-000000000002", "students": "Eli Rivera, Mia Rivera", "last_sent": null}, {"name": "Maria Rivera", "email": "maria.rivera@demo.example", "campus": "RBE", "status": "Not invited yet", "guardian": "d6000000-0000-0000-0000-000000000001", "students": "Eli Rivera, Mia Rivera", "last_sent": null}]}, "family_home": {"name": "Maria Rivera", "email": "maria.rivera@demo.example", "scopes": ["grades", "attendance", "fees_view", "fees_pay", "discipline", "messages", "transportation"], "allowed": true, "district": "Demo ISD", "students": [{"id": "d5000000-0000-0000-0000-000000000002", "name": "Eli Rivera", "age18": false, "areas": {"fees": {"open": true, "basis": "Full information and required notices (Educ. Code §26.008)"}, "grades": {"open": true, "basis": "Either parent has full rights unless specifically revoked (34 CFR §99.4)"}, "messages": {"open": true, "basis": "Consult school officials (Fam. Code §153.073)"}, "attendance": {"open": true, "basis": "Either parent has full rights unless specifically revoked (34 CFR §99.4)"}, "discipline": {"open": true, "basis": "Disciplinary records are written records a parent may access (Educ. Code §26.004)"}, "transportation": {"open": true, "basis": "Full information and required notices (Educ. Code §26.008)"}}, "grade": "K", "campus": "Riverbend Elementary (demo)", "family": [], "pending": [], "primary": true, "relationship": "parent"}, {"id": "d5000000-0000-0000-0000-000000000001", "name": "Mia Rivera", "age18": false, "areas": {"fees": {"open": true, "basis": "Full information and required notices (Educ. Code §26.008)"}, "grades": {"open": true, "basis": "Either parent has full rights unless specifically revoked (34 CFR §99.4)"}, "messages": {"open": true, "basis": "Consult school officials (Fam. Code §153.073)"}, "attendance": {"open": true, "basis": "Either parent has full rights unless specifically revoked (34 CFR §99.4)"}, "discipline": {"open": true, "basis": "Disciplinary records are written records a parent may access (Educ. Code §26.004)"}, "transportation": {"open": true, "basis": "Full information and required notices (Educ. Code §26.008)"}}, "grade": "3", "campus": "Riverbend Elementary (demo)", "family": [{"name": "Rosa Rivera", "email": "rosa.rivera@demo.example", "grant": "d8000000-0000-0000-0000-000000000002", "since": "2026-10-31T15:11:17.106391-05:00", "scopes": ["grades", "attendance"]}], "pending": [], "primary": true, "relationship": "parent"}], "registered": true}};
Object.assign(RPC, PORTAL);
