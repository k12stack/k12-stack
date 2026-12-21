// Website and phone in step (Thomas, Dec 19: "I never want anything to be available on the web and not the app. I
// need them both to be in sync always." Then: "Native only", and "Anything extremely sensitive like sending money out
// stays on the site", and "Once it hits business and finance it's got to be on the site").
//
// Every screen on a stack's website menu (stacks/manifest.js) must be one of:
//   1. on the phone, registered with _register_app_screen in a migration, with its view in AreaScreenView;
//   2. on the phone already, through one of the app's own screens (NATIVE below, with the route that opens it);
//   3. kept on the website on purpose (WEB_ONLY below, each with its reason, as Thomas confirmed it); or
//   4. not on the phone yet (NOT_YET below), the backlog being rebuilt stack by stack.
// A new website screen that is none of these fails the build. NOT_YET only shrinks: when a screen comes to the phone,
// take it off NOT_YET and lower BACKLOG_MOST to the new count. Never raise it.
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
import manifest from '../../stacks/manifest.js';

const root = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const read = (p) => readFileSync(join(root, p), 'utf8');

// The app's own screens that do a website screen's work (route in ios/K12Stack/App/AppModel.swift).
const NATIVE = {
  'work_orders/Work orders': 'workOrders',
  'technology/Tickets': 'tickets',
  'technology/My work': 'tickets',
  'transportation/My bus': 'inspection',
  'elevate/My appraisal': 'myAppraisal',
};

// Kept on the website on purpose. The phone shows where each one stands and who has it next.
const WEB_ONLY = {
  'business_office/Accounts payable': 'Business and Finance: invoice entry, coding, exceptions and approvals stay on the website, where the district keeps its tighter security for money.',
  'business_office/Payment runs': 'Sending money out: building, releasing and voiding a payment run stay on the website.',
  'business_office/Journal': 'Business and Finance: journal entries stay on the website.',
  'transportation/State reports': 'A state report is filed in the State\'s own system, so it stays on the website (Dec 16).',
};

// Not on the phone yet. Some already have their steps on the phone as to-dos (requisition approval, pay applications,
// plan reviews, federal evidence, trips, bus incidents, appraisal steps); the screen itself is still to come.
const NOT_YET = {
  work_orders: ["Overview", "Assets and PM", "Inspections", "Campus health", "Parts"],
  facility_rentals: ["Overview", "Requests", "Calendar", "Payments", "Organizations", "Venues", "Blackouts", "Book a venue", "My bookings"],
  projects: ["Overview", "Projects", "Change orders", "Pay applications", "RFIs and submittals", "Board report", "Funding"],
  energy: ["Command center", "Equipment", "Accounts and meters", "Bills", "Budget and forecast"],
  transportation: ["Overview", "Riders", "Stops and routes", "Map", "Drivers", "Fleet", "Trips", "Special transportation", "Incidents", "What the rules ask"],
  safety: ["Calendar", "Drills", "Plans", "Committee", "Audits and findings", "People", "Equipment", "Threat teams", "Events", "Incidents", "Evidence", "What the rules ask"],
  business_office: ["Overview", "Budget", "Next year's budget", "Chart of accounts", "Requisitions", "Purchase orders", "Contracts", "Procurements", "Vendors", "Inventory", "Cards and travel", "Payments by year", "General ledger", "Financial statements", "Year end", "Receipts", "Receivables", "Activity funds", "Investments", "Grants", "Capital assets", "Leases", "Debt", "Working papers", "Board report", "Bank accounts", "Bank reconciliation", "Switching over"],
  planning_funding: ["Overview", "Plans", "Funding", "Progress", "Reviews", "Committees", "What the law asks", "Compliance", "Grants", "Evidence", "Requirement library", "Priorities"],
  hr: ["Overview", "People", "Positions", "Hiring", "Credentials", "Clearances", "Calendars", "Pay rates", "Leave", "Substitutes", "Time", "Kiosk", "Relations", "Onboarding", "My HR", "Jobs", "My hiring"],
  campus: ["My day", "My HR", "Absences", "Subs", "Staff", "Access", "Sub jobs", "My schedule", "My profile"],
  learning: ["My classes", "Gradebook", "Grading alerts", "Progress notices", "Library", "Campus", "Notice tracker", "Eligibility", "TEKS coverage", "Material reviews", "Class tools", "Rosters", "Connections", "TEKS", "Courses"],
  student_records: ["Students", "Families", "Enrollment", "Attendance", "Scheduling", "Report cards", "Discipline", "Special programs", "Data protection"],
  elevate: ["Overview", "Command center", "Visits", "Calendar", "Growth plan", "Resources", "Student growth", "Calibration", "Instruction", "Frameworks", "Assignments", "Incentive allotment", "Reports", "Rules"],
  technology: ["Overview", "Equipment", "Supplies", "Replacement plan", "Purchasing", "Network", "Cybersecurity", "Team", "Automations"],
  governance: ["Command center", "Workspace", "Meeting briefing", "Agendas", "Meetings", "Directives", "Policies", "Recordings", "Closed sessions", "Packets", "Trustee questions", "Training", "Public page", "Law changes", "Policy audit", "Calendar"],
  public_information: ["Overview", "Requests", "Discovery", "Review", "Department work", "Legal", "Connectors"],
  communications: ["Overview", "Compose", "Messages", "Alerts", "Audiences"],
};
const BACKLOG_MOST = 189;

const menuScreens = () => manifest.stacks.flatMap((s) =>
  [...new Set(Object.values(s.menus || {}).flat())].map((screen) => `${s.id}/${screen}`));

const registered = () => {
  const out = new Set();
  const dir = join(root, 'supabase', 'migrations');
  for (const f of readdirSync(dir).filter((n) => n.endsWith('.sql'))) {
    for (const m of readFileSync(join(dir, f), 'utf8').matchAll(/_register_app_screen\('([^']+)',\s*'((?:[^']|'')+)'/g)) {
      out.add(`${m[1]}/${m[2].replace(/''/g, "'")}`);
    }
  }
  return out;
};

const notYet = () => Object.entries(NOT_YET).flatMap(([stack, screens]) => screens.map((s) => `${stack}/${s}`));

test('every website screen is on the phone, kept on the website on purpose, or on the backlog', () => {
  const reg = registered();
  const backlog = new Set(notYet());
  const missing = menuScreens().filter((k) => !reg.has(k) && !(k in NATIVE) && !(k in WEB_ONLY) && !backlog.has(k));
  assert.deepEqual(missing, [], 'A website screen has no phone screen and no reason it stays on the website');
});

test('a screen is in one place only, and every name is a real website screen', () => {
  const all = new Set(menuScreens());
  const reg = registered();
  const places = [...reg, ...Object.keys(NATIVE), ...Object.keys(WEB_ONLY), ...notYet()];
  const seen = new Map();
  for (const k of places) seen.set(k, (seen.get(k) || 0) + 1);
  assert.deepEqual([...seen].filter(([, n]) => n > 1).map(([k]) => k), [], 'A screen is listed twice: take it off NOT_YET when it comes to the phone');
  assert.deepEqual(places.filter((k) => !all.has(k)), [], 'A listed screen is not on any website menu');
});

test('the backlog only shrinks', () => {
  assert.ok(notYet().length <= BACKLOG_MOST, `NOT_YET has ${notYet().length} screens; it may have at most ${BACKLOG_MOST}`);
});

test('every screen registered for the phone has its view', () => {
  const views = read('ios/K12Stack/Views/PayrollViews.swift');
  for (const k of registered()) {
    const [stack, screen] = [k.slice(0, k.indexOf('/')), k.slice(k.indexOf('/') + 1)];
    // The screens every stack shares (Settings, Import, Signatures) have one view for all stacks: case (_, "Settings").
    assert.ok(views.includes(`case (${JSON.stringify(stack)}, ${JSON.stringify(screen)}):`) || views.includes(`case (_, ${JSON.stringify(screen)}):`),
      `${k} is registered but AreaScreenView has no view for it`);
  }
});

test('every route the NATIVE list names is a route of the app', () => {
  const model = read('ios/K12Stack/App/AppModel.swift');
  for (const [k, route] of Object.entries(NATIVE)) {
    assert.match(model, new RegExp(`^\\s*case ${route}\\b`, 'm'), `${k}: the app has no route ${route}`);
  }
});

test('every screen kept on the website says why', () => {
  for (const [k, why] of Object.entries(WEB_ONLY)) assert.ok(why.length > 20, `${k} needs its reason`);
});

test('the shared screens follow each stack\'s own settings, imports and menu rules', async () => {
  const sql = read('supabase/migrations/0278_shared_screens_app.sql');
  const rules = (await import('../menu-rules.js')).default;
  const shared = ['Settings', 'Import', 'Signatures', 'Setup'];
  const q = (x) => `'${String(x).replace(/'/g, "''")}'`;
  for (const s of manifest.stacks) {
    for (const c of s.settingsCategories || []) assert.ok(sql.includes(`(${q(s.id)}, ${q(c)})`), `${s.id}: settings category ${c} is missing`);
    for (const k of s.importKinds || []) assert.ok(sql.includes(`(${q(s.id)}, ${q(k)})`), `${s.id}: import kind ${k} is missing`);
    for (const screen of (s.menus.default || []).filter((x) => shared.includes(x))) {
      const needs = [(rules[s.id]?.needs || {})[screen], (s.menuNeeds || {})[screen]].filter(Boolean).flat();
      assert.match(sql, new RegExp(`\\(${q(s.id)}, ${q(screen)}, '[^']+', array\\[${needs.map(q).join(', ').replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}\\]::text\\[\\]`),
        `${s.id}/${screen}: who sees it differs from the website's menu rule`);
    }
  }
  const cats = [...sql.matchAll(/^  \('([a-z_]+)', '([^']+)'\)[,;]$/gm)].map((m) => `${m[1]}/${m[2]}`);
  const known = new Set(manifest.stacks.flatMap((s) => [...(s.settingsCategories || []), ...(s.importKinds || [])].map((x) => `${s.id}/${x}`)));
  assert.deepEqual(cats.filter((k) => !known.has(k)), [], 'A category or import kind is listed that the stack no longer has');
});

test('who each phone screen is for follows the website menu (0281 and scripts/app-menu-screens.mjs)', async () => {
  const { insertSql } = await import('../../scripts/app-menu-screens.mjs');
  const mig = read('supabase/migrations/0281_app_menu_screens.sql');
  assert.ok(mig.includes(insertSql()), 'app_menu_screens in 0281 no longer matches the website menus: run node scripts/app-menu-screens.mjs and update the migration (or a later one)');
});
