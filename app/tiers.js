// Who starts on the five everyday choices, and what comes first on a long menu (Dec 24, 2026).
// Focus only: the server decides who may read and do what, and nobody loses a screen here. Every screen a person has stays
// one tap away under "All tools". Checked by app/tests/tiers.test.mjs.

/** The switch: false puts every everyday employee back on the full menus. */
export const EVERYDAY_MENU = true;

const CAMPUS = new Set(['Teacher', 'Instructional Aide', 'Substitute', 'Counselor', 'Administrative Assistant', 'Attendance Clerk']);
const LEADS = new Set(['Manager', 'Assistant Director', 'Director', 'Principal', 'Assistant Principal', 'Chief', 'Superintendent']);
const FIELD = /\b(teacher|coach|counselor|aide|paraprofessional|librarian|nurse|custodian|driver|monitor|mechanic|technician|electrician|plumber|carpenter|painter|groundskeeper|cook|substitute)\b/i;

/** Whether this person works in a classroom, an office at a school, a bus or a building, and leads no department.
 *  me: the server's whoami(). A person nobody can place keeps the full menu. */
export function everyday(me) {
  const p = me?.person;
  if (!EVERYDAY_MENU || !p || (p.level ?? 9) > 2 || me.architect_until || (me.chief_of || []).length) return false;
  const roles = me.roles || [], base = roles.map(r => r.base || r.role);
  if (base.some(b => LEADS.has(b))) return false;
  if (base.some(b => CAMPUS.has(b))) return true;
  return FIELD.test(String(p.title || me.role_label || '').split(',')[0]) && !/\b(supervisor|manager|director|chief)\b/i.test(p.title || '');
}

/** The five choices, in order: an id (the address on /me), its name, and what its page is called. */
export const FIVE = [
  { id: 'today', name: 'Today' },
  { id: 'requests', name: 'Requests' },
  { id: 'pay', name: 'My time & pay' },
  { id: 'work', name: 'My work' },
  { id: 'tools', name: 'Directory & tools' },
];

// The screens used every day, first on a menu of more than eight. The rest follow under "More screens", in their own order.
export const DAILY = {
  work_orders: ['Overview', 'Work orders', 'Assets and PM', 'Inspections', 'Campus health', 'Parts'],
  transportation: ['Overview', 'My bus', 'Trips', 'Stops and routes', 'Riders', 'Fleet'],
  technology: ['Overview', 'Tickets', 'My work', 'Equipment', 'Purchasing', 'Network'],
  hr: ['Overview', 'People', 'Positions', 'Hiring', 'Onboarding', 'Contracts'],
  campus: ['My day', 'My requests', 'Absences', 'Subs', 'My tickets', 'Directory'],
  student_records: ['Attendance', 'Students', 'Enrollment', 'Scheduling', 'Discipline', 'Report cards'],
  learning: ['My classes', 'Gradebook', 'Course pages', 'Grade work', 'Quizzes', 'Family messages'],
  business_office: ['Overview', 'Requisitions', 'Purchase orders', 'Accounts payable', 'Budget', 'Payroll'],
  projects: ['Overview', 'Projects', 'Pay applications', 'Change orders', 'Daily reports', 'Schedule'],
  safety: ['Today', 'Doors', 'Drills', 'Calendar', 'Report a problem', 'Incidents'],
  governance: ['Command center', 'Agendas', 'Meetings', 'Packets', 'Policies', 'Calendar'],
  public_information: ['Overview', 'Requests', 'Review', 'Release', 'Department work'],
  planning_funding: ['Overview', 'Plans', 'Progress', 'Funding', 'Grants', 'Compliance'],
  elevate: ['Overview', 'My appraisal', 'Visits', 'Growth plan', 'Calendar', 'Reports'],
  core: ['Overview', 'People', 'Org chart', 'Access', 'Stacks', 'Settings'],
};
/** A menu in two parts: [the daily screens, the rest]. A short menu, or one with fewer than three daily screens, stays whole. */
export function split(stack, menu, most = 8) {
  const first = (DAILY[stack] || []).filter(v => menu.includes(v)).slice(0, 6);
  return menu.length <= most || first.length < 3 ? [menu, []] : [first, menu.filter(v => !first.includes(v))];
}
/** My work, main job first: the stack with the most daily screens for this person, then the one with the most screens.
 *  A stack with nothing here but set-up screens is left to "All tools". areas: the server's my_app_areas(). */
const SETUP = new Set(['Settings', 'Import']);
export function mainFirst(areas) {
  const daily = a => a.screens.filter(s => DAILY[s.stack]?.includes(s.screen)).length, real = a => a.screens.filter(s => !SETUP.has(s.screen)).length;
  return areas.filter(a => real(a)).sort((a, b) => daily(b) - daily(a) || real(b) - real(a));
}
