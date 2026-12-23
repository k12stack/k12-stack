// The demo's front door: its people, grouped by their work. A demo login belongs to one stack, so a person in several
// stacks has several logins; here they show once. Labels come from the database. The phone app lists
// the same groups (DemoPeople.swift). Checked by app/tests/roles.test.mjs.
export const ROLES = [
  { group: 'District leadership', list: [
    ['supt_business_office', 'The whole district at a glance, and every record when you ask for it.'],
    ['bo_finance_chief', 'Budgets, second approvals and releasing payments.'],
    ['wo_chief', 'Maintenance, rentals and construction in one view.'],
    ['hr_chief', 'Staffing, absences and coverage at every campus.'],
    ['it_chief', 'The technology department and what it owes the schools.'],
    ['learning_cao', 'Instruction, grading and growth across campuses.'],
  ] },
  { group: 'At a school', list: [
    ['campus_principal', 'Your campus: who is out, attendance, safety checks and your campus plan.'],
    ['campus_ap', 'Absences, sub coverage and the appraisals you carry.'],
    ['campus_teacher', 'Your classes and gradebook, your pay and leave, and a quick way to report a problem.'],
    ['elevate_coach', 'Coaching visits and growth plans for the teachers you support.'],
    ['campus_counselor', 'Your day and your campus staff list.'],
    ['campus_secretary', 'Open sub jobs, who can fill them, and the front office student records.'],
    ['campus_attendance', 'Who is out today.'],
    ['campus_custodian', 'Clock in and out, paydays and leave.'],
    ['hr_hourly', 'Clock in and out, this week\'s hours, timesheets and leave.'],
    ['campus_sub', 'Jobs you can accept, your availability, schedule and earnings.'],
    ['hr_hiring_manager', 'Hiring for your campus: applicants, interviews and references.'],
  ] },
  { group: 'Buildings, rentals and construction', list: [
    ['wo_director', 'Every open work order, what is late, and the condition of each campus.'],
    ['wo_supervisor', 'How clean each campus is, area by area, and which one needs attention.'],
    ['wo_tech', 'The jobs assigned to you, the parts they need and the inspections due.'],
    ['fr_director', 'Requests to approve, fee waivers, venues and rates.'],
    ['fr_coordinator', 'Bookings, insurance checks and payments.'],
    ['pm_director', 'The bond program: budgets, transfers and commitments.'],
    ['pm_manager', 'Your projects, their budgets and what they have committed.'],
    ['energy_manager', 'The energy problems worth your time, with the evidence for each.'],
    ['energy_specialist', 'The exception list, bills and meter data.'],
  ] },
  { group: 'Transportation and safety', list: [
    ['transportation_director', 'Runs over capacity, routes with no driver and riders to confirm.'],
    ['transportation_specialist', 'Riders, runs and stops.'],
    ['transportation_driver', 'Your bus: the pre-trip, the run and the post-trip.'],
    ['safety_director', 'What each campus owes this week, and the rule behind it.'],
    ['safety_specialist', 'Door inspections, repairs and re-checks.'],
  ] },
  { group: 'Business office and grants', list: [
    ['pur_manager', 'Contracts, vendors and inventory.'],
    ['pur_buyer', 'Vendors, contracts and stock.'],
    ['bo_ap_manager', 'Invoices to approve and payment runs to build.'],
    ['bo_ap_clerk', 'Invoices to enter and code.'],
    ['pay_director', 'Pay runs waiting for a second person, and paychecks to void.'],
    ['pay_manager', 'Pay runs to approve and release, and one-time adjustments.'],
    ['pay_specialist', 'Pay runs to draft, adjustments, deductions and deposit choices.'],
    ['planning_director', 'Improvement plans waiting for you and what they still need.'],
    ['planning_specialist', 'Objectives, measurements and the money planned behind them.'],
    ['planning_federal', 'Grant requirements and the campus files to review.'],
  ] },
  { group: 'Human resources and student services', list: [
    ['hr_director', 'Positions, hiring, calendars and pay approvals.'],
    ['hr_specialist', 'Pay rates, clearances and credentials.'],
    ['hr_clerk', 'Credentials to enter and onboarding to check off.'],
    ['student_records_director', 'Student records, who opened them and what may leave the district.'],
    ['elevate_director', 'Appraisal dates and the frameworks they follow.'],
    ['elevate_specialist', 'Where each appraisal stands, by count and date.'],
  ] },
  { group: 'Technology', list: [
    ['it_director', 'Purchases to approve, the team map and the team\'s access.'],
    ['it_network', 'The live network map, alerts and battery backup.'],
    ['it_tech', 'Your tickets in the field, with time and supplies.'],
    ['it_helpdesk', 'Tickets to open and send to the right person.'],
    ['it_purchaser', 'Approved orders to place and deliveries to receive.'],
    ['core', 'Setting the district up: people, org chart, approval paths and settings.'],
  ] },
  { group: 'Board, legal and communications', list: [
    ['board_secretary', 'What the next board meeting still needs.'],
    ['board_specialist', 'Agenda items, what each is missing and the calendar.'],
    ['student_records_counsel', 'Court orders to read and the rules the district follows.'],
    ['pio', 'Open records requests and how long each has been here.'],
    ['records_specialist', 'Requests to enter and move along.'],
    ['comm_director', 'Messages to approve and alerts to send.'],
    ['comm_specialist', 'Messages and alerts to draft.'],
  ] },
  { group: 'Students and families', list: [
    ['family_parent', 'Two children at one campus: grades, messages with teachers, the calendar, fees and lunch money.'],
    ['student_high', 'What is due, your grades, the school calendar and the library books you still have.'],
  ] },
  { group: 'From the community', list: [
    ['fr_renter', 'You want to book the gym for your group.'],
  ] },
];

// The logins that open a family's or a student's own page, #/d/demo/<this>, and no staff screen (0550)
export const LENS = { family_parent: 'family', student_high: 'student' };

// Who a login is: the person, or the login itself for someone outside the district (the renter has no staff record)
const who = p => p.person || p.key;
const SEES = Object.fromEntries(ROLES.flatMap(g => g.list));

// The front door's groups, from the logins this demo really has. A person nobody placed above still shows, at the end.
export function roleGroups(personas) {
  const seen = new Set(), one = p => { seen.add(who(p)); return { ...p, sees: SEES[p.key] || p.description || '', stacks: stacksOf(personas, p) }; };
  const out = ROLES.map(g => ({ group: g.group, list: g.list.map(([k]) => personas.find(p => p.key === k)).filter(p => p && !seen.has(who(p))).map(one) }));
  const rest = personas.filter(p => !seen.has(who(p)) && seen.add(who(p))).map(one);
  if (rest.length) out.push({ group: 'More roles', list: rest });
  return out.filter(g => g.list.length);
}
// Every stack one person works in, by id, in the order their logins are listed
export const stacksOf = (personas, p) => p ? [...new Set(personas.filter(x => who(x) === who(p)).map(x => x.stack))].filter(Boolean) : [];
// The entry on the front door for the login in use (a person's second login shows as the same person)
export const roleOf = (groups, personas, key) => { const p = personas.find(x => x.key === key); return p && groups.flatMap(g => g.list).find(x => who(x) === who(p)); };
