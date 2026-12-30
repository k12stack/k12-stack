// The screens whose lists never leave as a file from the screen: they name or describe students, families, staff or people outside
// the district, or hold closed, legal or protected matters, or hold no list worth a file (Settings, Import, a map).
// Every screen in stacks/manifest.js is here or in OFFERED (app/download.js), never both, and app/tests/download.test.mjs fails
// when a new screen is in neither. Read what the screen shows first. Nothing depends on this list at run time: a screen that is
// not in OFFERED has no Download button, and the server refuses it (_list_download_offered, 0368).
export const PRIVATE = {
  core: ['Overview', 'People', 'Settings', 'Sign-in', 'Security', 'Backups', 'Reporting', 'Access', 'Integrations', 'Connections', 'Outside tools', 'Portals', 'Signatures', 'Import', 'Audit'],
  work_orders: ['Give out work', 'Calendar', 'Procedures', 'Checklists', 'Asbestos and pests', 'Settings', 'Import'],
  facility_rentals: ['Requests', 'Calendar', 'Payments', 'Game tickets', 'Settings', 'Import', 'Book a venue', 'My bookings'],
  projects: ['Daily reports', 'Site items', 'Drawings', 'Site meetings', 'Materials', 'Contractors', 'Schedule', 'Closeout', 'Project cash', 'Capital plan', 'Facility plan', 'Settings', 'Import'],
  energy: ['Equipment', 'Settings', 'Import'],
  transportation: ['Overview', 'Riders', 'Stops and routes', 'Map', 'Drivers', 'Trips', 'Special transportation', 'Incidents', 'My bus', 'Import', 'Settings'],
  safety: ['Today', 'Calendar', 'Doors', 'Drills', 'Plans', 'Committee', 'Audits and findings', 'People', 'Equipment', 'Threat teams', 'Events', 'Incidents', 'Evidence', 'Report a problem', 'Setup', 'Import', 'Settings'],
  business_office: ["Next year's budget", 'Budget book', 'Monthly picture', 'Forecast', 'Cash flow', 'Similar districts', 'Sealed bids', 'Price lists', 'Vendor sign-ins', 'Positions to fund', 'Payroll', 'Pay runs', 'Payroll setup', 'Benefit deductions', 'Bank and tax files', 'Cards and travel', 'Payments by year', 'Receipts', 'Receivables', 'Activity funds', 'Bank accounts', 'Bank reconciliation', 'Switching over', 'Settings', 'Import'],
  planning_funding: ['Committees', 'Evidence', 'Settings', 'Import'],
  hr: ['Overview', 'People', 'Positions', 'Hiring', 'Hiring desk', 'Job descriptions', 'New hires', 'I-9 forms', 'Personnel files', 'Contracts', 'Pay plans', 'Raise options', 'Service records', 'Benefits', 'Health coverage forms', 'Credentials', 'Staff courses', 'Required training', 'Clearances', 'Pay rates', 'Leave', 'Substitutes', 'Time', 'Jobs and shifts', 'Kiosk', 'Relations', 'Onboarding', 'My HR', 'Settings', 'Import', 'My hiring'],
  campus: ['My day', 'My requests', 'My HR', 'My papers', 'My job', 'My benefits', 'Shop', 'My courses', 'Training', 'Absences', 'My team', 'Staffing', 'My tickets', 'How-to guides', 'Directory', 'Forms', 'Subs', 'Staff', 'Access', 'District policies', 'Grievances', 'Legal holds', 'Settings', 'Import', 'Sub jobs', 'My schedule', 'My profile'],
  learning: ['My classes', 'Course pages', 'Master courses', 'Easy for everyone', 'Family messages', 'Class notices', 'Gradebook', 'Grade work', 'Picture sign-in', 'Quizzes', 'District tests', 'Rubrics', 'Grading alerts', 'Falling behind', 'Progress notices', 'Class lists and grades', 'Library', 'Campus', 'Notice tracker', 'Eligibility', 'TEKS coverage', 'Material reviews', 'Class tools', 'Outside tools', 'Live class', 'Rosters', 'Connections', 'TEKS', 'Courses', 'Settings', 'Import'],
  student_records: ['Students', 'Families', 'Enrollment', 'Next year', 'Transfers', 'Enrollment outlook', 'Attendance areas', 'Attendance', 'Scheduling', 'Report cards', 'Discipline', 'Special programs', 'Athletics', 'School events', 'Check-out', 'Compare', 'Fees and lunch', 'Data protection', 'Settings', 'Import'],
  elevate: ['Overview', 'My appraisal', 'Command center', 'Visits', 'Calendar', 'Growth plan', 'Resources', 'Student growth', 'Calibration', 'Instruction', 'Frameworks', 'Walkthrough forms', 'Assignments', 'Incentive allotment', 'Reports', 'Rules', 'Settings', 'Import'],
  technology: ['Overview', 'Tickets', 'My work', 'Check-out', 'Loaners', 'Network', 'Cybersecurity', 'Team', 'Procedures', 'Ticket rules', 'Automations', 'Links', 'Import', 'Settings'],
  governance: ['Command center', 'Workspace', 'Meeting briefing', 'Recordings', 'Closed sessions', 'Closed papers', 'Packets', 'Trustee questions', 'Grievances', 'Public page', 'Records', 'Legal holds', 'Limits to confirm', 'Settings', 'Import'],
  public_information: ['Overview', 'Requests', 'Discovery', 'Review', 'Release', 'Department work', 'Legal', 'Connectors', 'Settings', 'Import'],
  communications: ['Overview', 'Compose', 'Messages', 'Alerts', 'Audiences', 'Settings', 'Import'],
};
