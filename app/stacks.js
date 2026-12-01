// The Stackverse, as on k12stack.org: Core underneath, the Operations Stack's repositories on top.
// `id` matches demo_personas.stack. Stacks without `live` show as in progress and don't open.
export const CORE = {
  id: 'core', name: 'Core Stack', tag: 'The foundation',
  blurb: 'One district-owned framework under every stack: people and accounts, the org chart, job titles, approval paths, settings, bulk import, the event bus and a hash-chained audit log.',
  modules: ['People', 'Org chart', 'Approval paths', 'Settings', 'Bulk import', 'Audit'],
};
// The chief offices. Every stack belongs to exactly one (supabase/migrations/0015_chiefs_and_stacks.sql).
export const CHIEFS = [
  { id: 'coo', short: 'COO', title: 'Chief Operations Officer' },
  { id: 'cfo', short: 'CFO', title: 'Chief Financial Officer' },
  { id: 'chro', short: 'CHRO', title: 'Chief Human Resources Officer' },
  { id: 'cto', short: 'CTO', title: 'Chief Technology Officer' },
  { id: 'cos', short: 'Chief of Staff', title: 'Chief of Staff' },
  { id: 'cco', short: 'CCO', title: 'Chief Communications Officer' },
  { id: 'cao', short: 'CAO', title: 'Chief Academic Officer' },
];

export const OPERATIONS = [
  { id: 'work_orders', no: '01', defaultChief: 'coo', name: 'Work Order Stack', tag: 'Maintenance', live: true,
    blurb: 'Work orders with response deadlines and escalation, assets and preventive maintenance, inspections, parts and campus health with FCI.',
    modules: ['Work orders', 'Assets and PM', 'Inspections', 'Campus health', 'Parts'] },
  { id: 'facility_rentals', no: '02', defaultChief: 'coo', name: 'Facility Rental Stack', tag: 'Community use', live: true,
    blurb: 'Community-use requests, insurance checks, approvals, fees and waivers, payments, and setup work orders sent to Maintenance automatically.',
    modules: ['Requests', 'Calendar', 'Payments', 'Organizations', 'Venues', 'Renter portal'] },
  { id: 'projects', no: '03', defaultChief: 'coo', name: 'Project Management Stack', tag: 'Capital and bond', live: true,
    blurb: 'Bond program tracking from authorization to closeout: budgets by cost code, change orders under the 25 percent rule, pay applications with retainage paid through AP, RFIs, submittals and the monthly board report.',
    modules: ['Bond program', 'Projects', 'Change orders', 'Pay applications', 'RFIs and submittals', 'Board report', 'Public dashboard'] },
  { id: 'energy', no: '04', defaultChief: 'coo', name: 'Energy Management Stack', tag: 'Coming soon',
    blurb: 'Utility usage, demand monitoring and savings opportunity flagging.' },
  { id: 'transportation', no: '05', defaultChief: 'coo', name: 'Transportation Stack', tag: 'Coming soon',
    blurb: 'Routing, fleet and rider-cost intelligence for student transportation.' },
  { id: 'business_office', no: '06', defaultChief: 'cfo', name: 'Business and Finance Stack', tag: 'Purchasing and finance', live: true,
    blurb: 'Purchasing and finance in one stack: requisitions and purchase orders checked against contracts and Texas procurement law (TEC 44.031), vendors and inventory, then budget, accounts payable with three-way match, payment runs and the general ledger (TASBO, FASRG).',
    modules: ['Budget', 'Requisitions and POs', 'Contracts', 'Vendors', 'Inventory', 'Accounts payable', 'Payment runs', 'General ledger'] },
  { id: 'hr', no: '07', defaultChief: 'chro', name: 'Human Resource Stack', tag: 'People and positions', live: true,
    blurb: 'Positions, work calendars and pay dates, pay rates with a plain-language explainer (including mid-year hires), credentials with expiry alerts, fingerprint clearances, onboarding, leave balances with docking when they run out, a kiosk time clock with weekly timesheets and overtime, progressive discipline, investigations, grievances and accommodations, hiring from job description to hire with a job board on k12stack.org, and an employee view. HR sets the pay; payroll in the Business Office pays it.',
    modules: ['People', 'Positions', 'Credentials', 'Clearances', 'Calendars', 'Pay rates', 'Leave', 'Time and kiosk', 'Employee relations', 'Hiring and job board', 'Onboarding', 'My HR'] },
  { id: 'campus', no: '12', defaultChief: 'chro', name: 'Employee Stack', tag: 'Employee self-service and substitutes', live: true,
    blurb: 'Every campus employee opens on My day, built from their role: pay, TRS service, paydays, paychecks and deductions, leave, absences with a sub, the time clock, required training, certificates, and one-tap work orders and tech tickets. Principals approve absences and see coverage and patterns; the office fills sub jobs with phone numbers in hand; substitutes get a calendar, their availability, and one-tap accept by text or email, first come, first served, for any position.',
    modules: ['My day', 'Absences and leave', 'Sub jobs and fill board', 'Substitute calendar', 'Campus staff', 'Campus access'] },
  { id: 'learning', no: '13', defaultChief: 'cao', name: 'Teaching and Learning Stack', tag: 'Classes, TEKS and grades', live: true,
    blurb: 'The LMS in Texas terms: classes and rosters, assignments aligned to the TEKS, a gradebook with averages and TEKS mastery from the same grades, grading alerts when work waits more than a week, a student to-do list, and grades in the family portal. Work not yet graded never counts against a student.',
    modules: ['My classes', 'Gradebook', 'TEKS mastery', 'Grading alerts', 'Progress notices (TEC 28.022)', 'Eligibility (TEC 33.081)', 'Curriculum library (HB 1605)', 'LTI 1.3 tools', 'OneRoster', 'Google, Microsoft 365, Canva and Claude', 'Campus timeliness', 'Student portal', 'Teacher portal', 'Family grades'] },
  { id: 'student_records', no: '14', defaultChief: 'cao', name: 'Student Records Stack', tag: 'Students, families and custody', live: true,
    blurb: 'The records a student keeps across every class and every year: the student, the adults recorded against them, identity verification, who may collect them, court orders read by counsel before anything changes, confidential addresses, family members a caregiver invites and what each may see, and a disclosure log of every read. Separate from the classroom on purpose, because transportation, nutrition, safety and child find all need a student without reaching into the LMS. This is where the SIS grows.',
    modules: ['Students', 'Families', 'Custody and court orders', 'Family invitations', 'Disclosure log'] },
  { id: 'technology', no: '08', defaultChief: 'cto', name: 'Information Technology Stack', tag: 'Help desk and devices', live: true,
    blurb: 'Help desk tickets tied to time and supplies, devices with age, warranty and repair cost, depot stock that reorders itself, purchasing that runs Director, Finance, then IT purchaser with a recommendation at every step, per-person access built from the org chart, opt-in location so technicians see open tickets nearby, and a network command center with a live map, alerts folded to root cause and UPS runtime, and a cybersecurity compliance dashboard checked against Texas and federal law.',
    modules: ['Tickets', 'Equipment', 'Supplies', 'Replacement plans', 'Purchasing', 'Network command center', 'Cybersecurity compliance', 'Team'] },
  { id: 'governance', no: '09', defaultChief: 'cos', name: 'Board and Governance Stack', tag: 'Coming soon',
    blurb: 'Board agendas, meetings and votes, policy library, public information requests and records retention.' },
  { id: 'communications', no: '10', defaultChief: 'cco', name: 'Communications Stack', tag: 'Coming soon',
    blurb: 'Templated, multi-channel district communications and notifications.' },
  { id: 'assistant', no: '11', defaultChief: 'cto', name: 'District AI Assistant', tag: 'Coming soon',
    blurb: 'A chat assistant inside every stack, on a model the district can host itself and trained for school operations. Until then, subscribers can connect an assistant they already use.' },
];
export const STACK_NAMES = Object.fromEntries([CORE, ...OPERATIONS].map(s => [s.id, s.name]));
// Old links: the Purchasing Stack is part of the Business and Finance Stack now
export const ALIASES = { purchasing: 'business_office' };
// The office a stack is suggested to sit under at setup. A district's real answer comes from the server
// (stack_chiefs(), which reads its own org chart); this is only the fallback before a district has placed it.
export const defaultChiefOf = id => CHIEFS.find(c => c.id === OPERATIONS.find(s => s.id === id)?.defaultChief);

// Screens in each stack, in menu order. The renter sees only the renter portal.
export const MENUS = {
  core: ['Overview', 'People', 'Org chart', 'Job titles', 'Approval paths', 'Settings', 'Stacks', 'Access', 'Integrations', 'Connections', 'Portals', 'Import', 'Audit'],
  business_office: ['Overview', 'Budget', 'Chart of accounts', 'Requisitions', 'Purchase orders', 'Contracts', 'Vendors', 'Inventory', 'Accounts payable', 'Payment runs', 'Journal', 'General ledger', 'Receipts', 'Bank accounts', 'Bank reconciliation', 'Import'],
  work_orders: ['Overview', 'Work orders', 'Assets and PM', 'Inspections', 'Campus health', 'Parts', 'Import'],
  facility_rentals: ['Overview', 'Requests', 'Calendar', 'Payments', 'Organizations', 'Venues', 'Blackouts', 'Import'],
  facility_rentals_renter: ['Book a venue', 'My bookings'],
  projects: ['Overview', 'Projects', 'Change orders', 'Pay applications', 'RFIs and submittals', 'Board report', 'Funding', 'Import'],
  hr: ['Overview', 'People', 'Positions', 'Hiring', 'Credentials', 'Clearances', 'Calendars', 'Pay rates', 'Leave', 'Substitutes', 'Time', 'Kiosk', 'Relations', 'Onboarding', 'My HR', 'Import'],
  hr_employee: ['My HR', 'Jobs', 'My hiring'],
  campus: ['My day', 'Absences', 'Subs', 'Staff', 'Access'],
  student_records: ['Students', 'Families', 'Import'],
  campus_sub: ['Sub jobs', 'My schedule', 'My profile'],
  learning: ['My classes', 'Gradebook', 'Grading alerts', 'Progress notices', 'Library', 'Campus', 'Notice tracker', 'Eligibility', 'TEKS coverage', 'Material reviews', 'Class tools', 'Rosters', 'Connections', 'TEKS', 'Courses', 'Import'],
  technology: ['Overview', 'Tickets', 'My work', 'Equipment', 'Supplies', 'Replacement plan', 'Purchasing', 'Network', 'Cybersecurity', 'Team', 'Automations'],
};
// Screens that need a permission; people without it don't see them in the menu
export const MENU_NEEDS = {
  technology: { Network: 'technology.network.view', Cybersecurity: 'technology.cyber.view' },
  campus: { Subs: 'campus.sub.fill', Staff: 'campus.staff.view', Access: 'campus.team.manage' },
  // The keys still read `campus.` (0103 moved the capabilities, not their spelling); both belong to Student Records.
  student_records: { Students: 'campus.students.view', Families: 'campus.family.manage' },
  hr: { Substitutes: 'hr.sub.manage' },
  learning: { Campus: 'learning.campus.view', 'Notice tracker': ['learning.campus.view', 'learning.schedule.manage'], Eligibility: 'learning.campus.view', 'TEKS coverage': ['learning.content.manage', 'learning.library.approve'], 'Material reviews': ['learning.content.manage', 'learning.library.approve'], 'Class tools': 'learning.class.teach', Rosters: 'learning.content.manage', Courses: 'learning.content.manage' },
};

// What each stack can bulk load (Core can load everything)
export const IMPORT_KINDS = {
  business_office: ['account_codes', 'bank_accounts', 'budgets', 'vendors', 'contracts', 'inventory', 'records'],
  work_orders: ['assets', 'inspection_points', 'records'],
  facility_rentals: ['venues', 'blackouts', 'reservations'],
  projects: ['capital_projects', 'project_budgets'],
  // students and student_families were in scripts/import_spec.py with no stack offering them; the Student
  // Records Stack is where they belong (0099).
  student_records: ['students', 'student_families'],
  learning: ['courses', 'standards', 'academic_sessions', 'classes', 'enrollments', 'library_items'],
  hr: ['credential_types', 'positions', 'credentials', 'clearances', 'leave_balances', 'substitutes', 'pay_stubs', 'training_requirements', 'training_records'],
};
