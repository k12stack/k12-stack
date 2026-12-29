// Need to know on the menu (work order 2026-12-10, tasks 3, 3a and 3b). The app loads this when a stack is opened
// (app/need-to-know.js), not with the first page. Focus only: the server checks every read and write, so a screen
// left off a menu is not a screen locked.
//
// needs: a screen shown only to people who play a part in the stack. The Core function stack_parts(stack) names the
//   parts of the signed-in person: staff (works in a department that runs the stack), manager, head, chief,
//   cabinet (a chief of any office), counsel (any legal role), lawyer (the district's counsel, 0375), and work:<department> for each department they work in. Several in a
//   list: any one opens the screen. A screen with no entry is open to everyone the stack opens for. These add to the
//   capability and role needs in stacks/manifest.js (menuNeeds), which stay where they are.
// brief: the short menu a reader starts on. A reader is the superintendent, who reads every screen; "All screens"
//   shows the rest.
// notice: the screens that open a protected record, each with its class ("student" or "health"). The app shows the
//   district's notice and logs the acknowledgement before the screen opens (migration 0224).
const ST = 'part:staff', MG = 'part:manager';
const FIN = ['part:work:accounts_payable', 'part:work:purchasing'];   // the ledger side of the business office
const PAY = 'part:work:payroll';
const PROJ = [ST, ...FIN];                                            // construction, and the offices that pay for it
const CAB = [ST, 'part:cabinet'];
const LEGAL = [ST, 'part:counsel'];
const each = (need, screens) => Object.fromEntries(screens.map(v => [v, need]));
const student = screens => each('student', screens);

export default {
  work_orders: {
    needs: { ...each(ST, ['Calendar', 'Assets and PM', 'Procedures', 'Inspections', 'Checklists', 'Campus health', 'Parts', 'Asbestos and pests', 'Import']), Cleanliness: MG, 'Give out work': MG, Settings: MG },
    brief: ['Overview', 'Work orders', 'Campus health', 'Cleanliness'],
  },
  facility_rentals: {
    needs: { ...each(ST, ['Calendar', 'Payments', 'Organizations', 'Venues', 'Blackouts', 'Import']), Settings: MG },
    brief: ['Overview', 'Requests', 'Calendar'],
  },
  projects: {
    needs: { ...each(PROJ, ['Projects', 'Pay applications', 'Board report', 'Funding']),
      ...each(ST, ['Change orders', 'RFIs and submittals', 'Daily reports', 'Site items', 'Drawings', 'Site meetings', 'Materials', 'Contractors', 'Schedule', 'Closeout', 'Project cash', 'Capital plan', 'Facility plan', 'Import']), Settings: MG },
    brief: ['Overview', 'Projects', 'Board report', 'Funding'],
  },
  energy: {
    needs: { ...each(CAB, ['Equipment', 'Accounts and meters', 'Bills', 'Budget and forecast']), Import: ST, Settings: MG },
    brief: ['Command center', 'Bills', 'Budget and forecast'],
  },
  // Open to every requester and budget owner: Overview, Budget, Next year's budget, Requisitions, Purchase orders,
  // Procurements, Cards and travel, Activity funds, Investments, Grants, Capital assets.
  business_office: {
    needs: { ...each(FIN, ['Chart of accounts', 'Contracts', 'Vendors', 'Inventory', 'Accounts payable', 'Payment runs',
      'Payments by year', 'Journal', 'General ledger', 'Financial statements', 'Year end', 'Receipts', 'Receivables', 'Leases',
      'Debt', 'Forecast', 'Cash flow', 'Similar districts', 'Working papers', 'Board report', 'Budget book', 'Monthly picture', 'Bank accounts', 'Bank reconciliation', 'Switching over']),
      'Sealed bids': 'part:work:purchasing', ...each(FIN, ['Price lists', 'Vendor sign-ins']), 'Positions to fund': 'part:work:accounts_payable', ...each(PAY, ['Payroll', 'Pay runs', 'Payroll setup', 'Benefit deductions', 'Bank and tax files']), 'Old checks': [...FIN, PAY], Reports: [...FIN, PAY], Import: ST, Settings: MG },
    brief: ['Overview', 'Budget', 'Forecast', 'Financial statements', 'Grants', 'Board report'],
  },
  transportation: { needs: { Import: ST, Settings: MG }, brief: ['Overview', 'Riders', 'Stops and routes', 'Map', 'Fleet'], notice: student(['Riders']) },
  safety: { needs: { People: ST, Setup: ST, Import: ST, Settings: MG }, brief: ['Today', 'Calendar', 'Doors', 'Drills'] },
  planning_funding: { brief: ['Overview', 'Plans', 'Progress', 'Compliance'] },
  hr: { brief: ['Overview', 'People', 'Positions', 'Hiring', 'Contracts'] },
  campus: { needs: { Shop: 'part:shopper', 'My team': 'part:supervisor', Staffing: 'part:supervisor', Grievances: 'part:hearer', 'Legal holds': 'part:custodian' }, brief: ['My day', 'Absences', 'Staff'] },   // people or a job under them (0323)
  learning: {
    brief: ['Campus', 'Notice tracker', 'Eligibility', 'TEKS coverage'],
    notice: student(['My classes', 'Course pages', 'Master courses', 'Gradebook', 'Grade work', 'Quizzes', 'District tests', 'Grading alerts', 'Falling behind', 'Progress notices', 'Class lists and grades', 'Campus', 'Notice tracker', 'Eligibility',
      'Class tools', 'Rosters']),
  },
  student_records: {
    brief: ['Students', 'Enrollment', 'Attendance', 'Discipline'],
    notice: student(['Students', 'Families', 'Enrollment', 'Next year', 'Transfers', 'Attendance', 'Scheduling', 'Report cards', 'Discipline',
      'Special programs', 'Athletics', 'Check-out', 'Compare', 'Data protection']),
  },
  elevate: { brief: ['Overview', 'Command center', 'Reports'] },
  technology: { needs: { Links: MG }, brief: ['Overview', 'Tickets', 'Replacement plan', 'Cybersecurity'], notice: student(['Check-out']) },
  // Closed sessions stays with the board office's managers on the menu; the server decides who reads one.
  governance: {
    needs: { ...each(CAB, ['Workspace', 'Meeting briefing', 'Agendas']),
      ...each(ST, ['Meetings', 'Directives', 'Policies', 'Recordings', 'Packets', 'Trustee questions', 'Training', 'Public page',
        'Law changes', 'Policy audit', 'Calendar', 'Import']),
      'Closed sessions': MG, 'Closed papers': MG, Grievances: [MG, 'part:counsel'], Records: [...CAB, 'part:counsel'], 'Legal holds': 'part:counsel', 'Limits to confirm': 'part:lawyer', Settings: MG },
    brief: ['Command center', 'Meeting briefing', 'Agendas', 'Directives'],
  },
  public_information: {
    needs: { ...each(LEGAL, ['Requests', 'Review', 'Release', 'Legal']), ...each(ST, ['Discovery', 'Connectors', 'Import']), Settings: MG },
    brief: ['Overview', 'Requests', 'Legal'],
  },
  communications: {
    // Import also opens for the campus offices that keep students and families: with Student Records off, this is where they load them
    needs: { Audiences: ST, Import: [ST, 'campus.family.manage'], Settings: MG },
    brief: ['Overview', 'Messages', 'Alerts'],
  },
};
