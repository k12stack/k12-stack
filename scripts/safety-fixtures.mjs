// Records the answers the Safety and Security screens read (app/tests/safety-fixtures.js) from a database that has every migration and
// the demo district, through the real server functions as a demo login. Lists are cut to a few rows.
// Usage: node scripts/safety-fixtures.mjs <database>     When a function's answer changes shape, run it again.
// Build the database with PGTZ=America/Chicago. Every call here only reads: nothing is written to the database it runs against.
import { execFileSync } from 'node:child_process';
import { writeFileSync } from 'node:fs';
const db = process.argv[2]; if (!db) { console.error('database name'); process.exit(1); }
// The campus the per-campus screens open on: the first one the director's Today lists, as the page does.
const CAMPUS = "(ss_today() -> 'campuses' -> 0 ->> 'campus')::uuid";
// The campus whose site plan the demo records (Riverbend Elementary), so the site plan screen has one to show.
const RBE = "(select c ->> 'campus' from jsonb_array_elements(ss_today() -> 'campuses') c where c ->> 'name' like 'Riverbend%')::uuid";
// [key the mock answers to, demo login, call]
const CALLS = [
  ['ss_today', 'safety_director', 'ss_today()'],
  ['ss_today@safety_principal', 'safety_principal', 'ss_today()'],
  ['ss_sample', 'safety_director', 'to_jsonb(ss_sample())'],
  ['ss_calendar', 'safety_director', "ss_calendar(null, null, 'Open')"],
  ['ss_campuses', 'safety_director', 'ss_campuses()'],
  ['ss_counsel', 'safety_director', 'ss_counsel()'],
  ['ss_grants', 'safety_director', 'ss_grants()'],
  ['ss_rules', 'safety_director', 'ss_rules()'],
  ['ss_report_options', 'safety_director', 'ss_report_options()'],
  ['ss_door_walk', 'safety_director', `ss_door_walk(${CAMPUS})`],
  ['ss_door_weeks', 'safety_director', `ss_door_weeks(${CAMPUS}, 8)`],
  ['ss_doors', 'safety_director', `ss_doors(${CAMPUS})`],
  ['ss_deficiencies', 'safety_director', `ss_deficiencies(${CAMPUS}, 'Open')`],
  ['ss_drills', 'safety_director', `ss_drills(${CAMPUS})`],
  ['ss_exercises', 'safety_director', 'ss_exercises(null)'],
  ['ss_plans', 'safety_director', 'ss_plans(null)'],
  ['ss_plans@safety_principal', 'safety_principal', 'ss_plans(null)'],
  ['ss_site_plans', 'safety_director', `ss_site_plans(${RBE})`],
  ['ss_committee', 'safety_director', 'ss_committee()'],
  ['ss_audits', 'safety_director', 'ss_audits()'],
  ['ss_findings', 'safety_director', "ss_findings(null, 'All')"],
  ['ss_findings@safety_principal', 'safety_principal', "ss_findings(null, 'Open')"],
  ['ss_people', 'safety_director', 'ss_people()'],
  ['ss_equipment', 'safety_director', 'ss_equipment(null)'],
  ['ss_teams', 'safety_director', 'ss_teams(null)'],
  ['ss_threat_log', 'safety_director', `coalesce(ss_threat_log(${RBE}, 'Open'), 'null')`],
  ['ss_threat_log@safety_principal', 'safety_principal', `ss_threat_log(${RBE}, 'All')`],
  ['ss_events', 'safety_director', "ss_events(null, 'All')"],
  ['ss_incidents', 'safety_director', "ss_incidents(null, 'All')"],
  ['ss_notice_templates', 'safety_director', 'ss_notice_templates()'],
  ['ss_reunification@safety_principal', 'safety_principal', "ss_reunification((ss_incidents(null, 'All') #>> '{reunifications,0,id}')::uuid)"],
  ['ss_report_list', 'safety_director', 'ss_report_list()'],
  ['ss_report_list@safety_principal', 'safety_principal', 'ss_report_list()'],
  ['ss_evidence', 'safety_director', "ss_evidence(null, 'Filed')"],
  ['ss_evidence@safety_principal', 'safety_principal', `ss_evidence(${RBE}, 'Filed')`],
  ['ss_report_binder', 'safety_director', `ss_report('Vulnerability assessment binder', ${RBE}, null)`],
  ['ss_report_board', 'safety_director', "ss_report('Board safety report', null, null)"],
  ['ss_report_workbook', 'safety_director', "ss_report('Three-year audit workbook', null, null)"],
  ['ss_report_sheet', 'safety_director', "ss_report('Public verification sheet', null, null)"],
  ['ss_public_sheet', 'safety_director', 'ss_public_sheet(null)'],
];
const U = 'ef000000-0000-0000-0000-000000000013';
const ask = (persona, call) => JSON.parse(execFileSync('psql', ['-X', '-At', '-q', '-d', db], { input: `
insert into auth.users (id) values ('${U}') on conflict do nothing;
delete from demo_sessions where auth_user_id = '${U}';
insert into demo_sessions (auth_user_id, persona) values ('${U}', '${persona}');
select set_config('request.jwt.claims', '{"sub":"${U}"}', false) \\g /dev/null
select set_config('request.jwt.claim.sub', '${U}', false) \\g /dev/null
set role authenticated;
select ${call};`, encoding: 'utf8', maxBuffer: 1 << 28, env: { ...process.env, PGTZ: 'America/Chicago' } }).trim());
const cut = v => Array.isArray(v) ? v.slice(0, 48).map(cut) : v && typeof v === 'object' ? Object.fromEntries(Object.entries(v).map(([k, x]) => [k, cut(x)])) : v;
const out = {};
for (const [key, persona, call] of CALLS) out[key] = cut(ask(persona, call));
writeFileSync(new URL('../app/tests/safety-fixtures.js', import.meta.url),
  '// Recorded by scripts/safety-fixtures.mjs from the demo district. Do not edit by hand.\nexport const SAFETY = ' + JSON.stringify(out, null, 1) + ';\n');
console.log(`Wrote app/tests/safety-fixtures.js (${Object.keys(out).length} answers)`);
