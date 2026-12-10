// Records the answers the Elevate screens read (app/tests/elevate-fixtures.js) from a database that has every migration
// and the demo district, through the real server functions as a demo login. Lists are cut to a few rows.
// Usage: node scripts/elevate-fixtures.mjs <database>     When a function's answer changes shape, run it again.
// Each function is recorded as the demo role whose screen shows the most: the teacher's own appraisal, the principal's
// command center and draft visit, the Chief Academic Officer's trends, the Director's frameworks and assignments.
import { execFileSync } from 'node:child_process';
import { writeFileSync } from 'node:fs';
const db = process.argv[2]; if (!db) { console.error('database name'); process.exit(1); }
const one = sql => execFileSync('psql', ['-X', '-At', '-q', '-d', db, '-c', sql], { encoding: 'utf8' }).trim();
// The demo teacher's appraisal in the open cycle, the principal's draft walkthrough, and the drafted pilot framework.
const EVAL = one("select e.id from elv_evaluations e join elv_cycles c on c.id = e.cycle where c.status = 'Open' and e.status = 'In progress' and exists (select 1 from elv_goals g where g.evaluation = e.id) limit 1");
const DRAFT = one("select o.id from elv_observations o where o.status = 'Draft' order by o.started_at limit 1");
const PILOT = one("select f.id from elv_frameworks f where f.status = 'Draft' and f.library_key = 'ttess2-pilot' limit 1");
// Last year's closed appraisal of the demo teacher, and its cycle, for the report and the service center summary.
const CLOSED = one("select e.id from elv_evaluations e where e.status = 'Closed' order by e.closed_at limit 1");
const LASTCYCLE = one("select e.cycle from elv_evaluations e where e.status = 'Closed' order by e.closed_at limit 1");
// [function, demo login, call]
const CALLS = [
  ['elevate_overview', 'elevate_principal', 'elevate_overview()'],
  ['ai_my_key_status', 'elevate_principal', 'ai_my_key_status()'],
  ['elevate_my', 'elevate_teacher', 'elevate_my()'],
  ['elevate_evaluation', 'elevate_teacher', `elevate_evaluation('${EVAL}')`],
  ['elevate_command_center', 'elevate_principal', 'elevate_command_center()'],
  ['elevate_observations', 'elevate_principal', 'elevate_observations()'],
  ['elevate_observation', 'elevate_principal', `elevate_observation('${DRAFT}')`],
  ['elevate_instruction', 'elevate_cao', 'elevate_instruction()'],
  ['elevate_frameworks', 'elevate_director', 'elevate_frameworks()'],
  ['elevate_framework', 'elevate_director', `elevate_framework('${PILOT}')`],
  ['elevate_office', 'elevate_director', 'elevate_office()'],
  ['elevate_rules', 'elevate_director', 'elevate_rules()'],
  ['elevate_plan', 'elevate_teacher', 'elevate_plan()'],
  ['elevate_resources', 'elevate_director', 'elevate_resources()'],
  ['elevate_coaches', 'elevate_director', 'elevate_coaches()'],
  ['elevate_calendar', 'elevate_director', 'elevate_calendar()'],
  ['elevate_growth', 'elevate_director', 'elevate_growth()'],
  ['elevate_calibration', 'elevate_director', 'elevate_calibration()'],
  ['elevate_tia', 'elevate_director', 'elevate_tia()'],
  ['elevate_trends', 'elevate_director', 'elevate_trends()'],
  ['elevate_retention', 'elevate_director', 'elevate_retention()'],
  ['elevate_esc_summary', 'elevate_director', `elevate_esc_summary('${LASTCYCLE}')`],
  ['elevate_curriculum', 'elevate_director', 'elevate_curriculum()'],
  ['elevate_suggestions', 'elevate_principal', `elevate_suggestions('${DRAFT}')`],
  ['elevate_report', 'elevate_teacher', `elevate_report('${CLOSED}')`],
];
const U = 'ee000000-0000-0000-0000-000000000001';
const ask = (persona, call) => JSON.parse(execFileSync('psql', ['-X', '-At', '-q', '-d', db], { input: `
insert into auth.users (id) values ('${U}') on conflict do nothing;
delete from demo_sessions where auth_user_id = '${U}';
insert into demo_sessions (auth_user_id, persona) values ('${U}', '${persona}');
select set_config('request.jwt.claims', '{"sub":"${U}"}', false) \\g /dev/null
select set_config('request.jwt.claim.sub', '${U}', false) \\g /dev/null
set role authenticated;
select ${call};`, encoding: 'utf8', maxBuffer: 1 << 28 }).trim());
const cut = v => Array.isArray(v) ? v.slice(0, 48).map(cut) : v && typeof v === 'object' ? Object.fromEntries(Object.entries(v).map(([k, x]) => [k, cut(x)])) : v;
const out = {};
for (const [fn, persona, call] of CALLS) out[fn] = cut(ask(persona, call));
// The mock plays every part, so the smoke test can open every screen: the menu's parts are all of them, and the home
// screen is each demo login's own section put together.
out.elevate_roles = ['employee', 'appraiser', 'coach', 'lead', 'instruction', 'office'];
out.elevate_home = Object.assign({}, ...['elevate_teacher', 'elevate_principal', 'elevate_coach', 'elevate_director', 'elevate_cao'].map(p => cut(ask(p, 'elevate_home()'))));
out.elevate_home.roles = out.elevate_roles;
writeFileSync(new URL('../app/tests/elevate-fixtures.js', import.meta.url),
  '// Recorded by scripts/elevate-fixtures.mjs from the demo district. Do not edit by hand.\nexport const ELEVATE = ' + JSON.stringify(out, null, 1) + ';\n');
console.log(`Wrote app/tests/elevate-fixtures.js (${Object.keys(out).length} functions)`);
