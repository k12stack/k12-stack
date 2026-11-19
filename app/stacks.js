// The Stackverse, as on k12stack.org: Core underneath, the Operations Stack's repositories on top.
// `id` matches demo_personas.stack. Stacks without `live` show as in progress and don't open.
export const CORE = {
  id: 'core', name: 'Core Stack', tag: 'The foundation',
  blurb: 'One district-owned framework under every stack: people and accounts, the org chart, job titles, approval paths, settings, bulk import, the event bus and a hash-chained audit log.',
  modules: ['People', 'Org chart', 'Approval paths', 'Settings', 'Bulk import', 'Audit'],
};
export const OPERATIONS = [
  { id: 'business_office', no: '01', name: 'Business Office Stack', tag: 'Finance ERP', live: true,
    blurb: 'Budget, encumbrances, accounts payable with three-way match, payment runs and the general ledger, aligned to TASBO and FASRG.',
    modules: ['Budget', 'Requisitions and POs', 'Accounts payable', 'Payment runs', 'General ledger', 'Vendors'] },
  { id: 'purchasing', no: '02', name: 'Purchasing Stack', tag: 'Procurement', live: true,
    blurb: 'Requisitions, approvals, contracts and vendor compliance built for Texas procurement law (TEC 44.031).',
    modules: ['Requisitions', 'Purchase orders', 'Contracts', 'Vendors', 'Inventory'] },
  { id: 'work_orders', no: '03', name: 'Work Order Stack', tag: 'Maintenance', live: true,
    blurb: 'Work orders with response deadlines and escalation, assets and preventive maintenance, inspections, parts and campus health with FCI.',
    modules: ['Work orders', 'Assets and PM', 'Inspections', 'Campus health', 'Parts'] },
  { id: 'facility_rentals', no: '04', name: 'Facility Rental Stack', tag: 'Community use', live: true,
    blurb: 'Community-use requests, insurance checks, approvals, fees and waivers, payments, and setup work orders sent to Maintenance automatically.',
    modules: ['Requests', 'Calendar', 'Payments', 'Organizations', 'Venues', 'Renter portal'] },
  { id: 'projects', no: '05', name: 'Project Management Stack', tag: 'Capital and bond', live: true,
    blurb: 'Bond program tracking from authorization to closeout: budgets by cost code, change orders under the 25 percent rule, pay applications with retainage paid through AP, RFIs, submittals and the monthly board report.',
    modules: ['Bond program', 'Projects', 'Change orders', 'Pay applications', 'RFIs and submittals', 'Board report', 'Public dashboard'] },
  { id: 'energy', no: '06', name: 'Energy Management Stack', tag: 'In progress',
    blurb: 'Utility usage, demand monitoring and savings opportunity flagging.' },
  { id: 'hr', no: '07', name: 'Human Resource Stack', tag: 'In progress',
    blurb: 'Staffing, onboarding and credential compliance tracking.' },
  { id: 'communications', no: '08', name: 'Communications Stack', tag: 'In progress',
    blurb: 'Templated, multi-channel district communications and notifications.' },
  { id: 'transportation', no: '09', name: 'Transportation Stack', tag: 'In progress',
    blurb: 'Routing, fleet and rider-cost intelligence for student transportation.' },
];
export const STACK_NAMES = Object.fromEntries([CORE, ...OPERATIONS].map(s => [s.id, s.name]));

// Screens in each stack, in menu order. The renter sees only the renter portal.
export const MENUS = {
  core: ['Overview', 'People', 'Org chart', 'Job titles', 'Approval paths', 'Settings', 'Stacks', 'Import', 'Audit'],
  business_office: ['Overview', 'Budget', 'Requisitions', 'Purchase orders', 'Accounts payable', 'Payment runs', 'General ledger', 'Vendors', 'Contracts', 'Import'],
  purchasing: ['Overview', 'Requisitions', 'Purchase orders', 'Contracts', 'Vendors', 'Inventory', 'Import'],
  work_orders: ['Overview', 'Work orders', 'Assets and PM', 'Inspections', 'Campus health', 'Parts', 'Import'],
  facility_rentals: ['Overview', 'Requests', 'Calendar', 'Payments', 'Organizations', 'Venues', 'Blackouts', 'Import'],
  facility_rentals_renter: ['Book a venue', 'My bookings'],
  projects: ['Overview', 'Projects', 'Change orders', 'Pay applications', 'RFIs and submittals', 'Board report', 'Funding', 'Import'],
};
// What each stack can bulk load (Core can load everything)
export const IMPORT_KINDS = {
  business_office: ['budgets', 'vendors', 'contracts', 'records'],
  purchasing: ['vendors', 'contracts', 'inventory', 'records'],
  work_orders: ['assets', 'inspection_points', 'records'],
  facility_rentals: ['venues', 'blackouts', 'reservations'],
  projects: ['capital_projects', 'project_budgets'],
};
