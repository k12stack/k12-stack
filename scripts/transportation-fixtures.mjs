// Records the answers the Transportation screens read (app/tests/transportation-fixtures.js) from a database that has every migration and
// the demo district, through the real server functions as a demo login. Lists are cut to a few rows.
// Usage: node scripts/transportation-fixtures.mjs <database>     When a function's answer changes shape, run it again.
import { execFileSync } from 'node:child_process';
import { writeFileSync } from 'node:fs';
const db = process.argv[2]; if (!db) { console.error('database name'); process.exit(1); }
// [function, demo login, call]
const CALLS = [
  ['tr_overview', 'transportation_director', 'tr_overview()'],
  ['tr_riders', 'transportation_specialist', 'tr_riders()'],
  ['tr_routes', 'transportation_specialist', 'tr_routes()'],
  ['tr_map', 'transportation_specialist', 'tr_map()'],
  ['tr_run', 'transportation_specialist', "tr_run((select (u ->> 'id')::uuid from jsonb_array_elements(tr_routes() -> 'routes') r, jsonb_array_elements(r -> 'runs') u where (u ->> 'riders')::int > 0 order by r ->> 'name', u ->> 'name' limit 1))"],
  ['tr_drivers', 'transportation_director', 'tr_drivers()'],
  ['tr_fleet', 'transportation_director', 'tr_fleet()'],
  ['tr_rules_overview', 'transportation_director', 'tr_rules_overview()'],
  ['tr_hazards', 'transportation_specialist', 'tr_hazards()'],
  // Special transportation and incidents (0246): the lists only. Nothing here opens a rider's record or an incident.
  ['tr_special', 'transportation_specialist', 'tr_special()'],
  ['tr_incidents', 'transportation_specialist', 'tr_incidents()'],
  ['tr_drills', 'transportation_specialist', 'tr_drills()'],
  // State reports (0247): the worksheets and due dates. Opening a route's riders by name is left out: it writes to the share log.
  ['tr_route_services', 'transportation_specialist', 'tr_route_services()'],
  ['tr_operations', 'transportation_specialist', 'tr_operations()'],
  ['tr_reports', 'transportation_specialist', 'tr_reports()'],
  // How records are kept (0248): the map and how many of each kind are filed in the demo district.
  ['tr_records_kept', 'transportation_specialist', 'tr_records_kept()'],
  // One rider's check card (0240): a hazardous-area rider, so the card shows the area, the estimate and the record together. It carries no point.
  ['tr_eligibility_check', 'transportation_specialist', "(select k from (select tr_eligibility_check((r ->> 'id')::uuid) k, r ->> 'name' n from jsonb_array_elements(tr_riders() -> 'riders') r where r -> 'eligibility' ->> 'category' = 'Hazardous area') x order by n limit 1)"],
  // Opening one rider writes a line in the opening log of the database this runs against: a test database, never a district's.
  ['tr_rider_reveal', 'transportation_specialist', "tr_rider_reveal((select (r ->> 'id')::uuid from jsonb_array_elements(tr_riders() -> 'riders') r where r -> 'to_school' ->> 'run' is not null order by r ->> 'name' limit 1), 'Recording what the screen reads for the screen checks')"],
  // Scenarios (0241): the list, the sample scenario, how it stands beside what is in force, and the check card of the stage that moves riders.
  ['tr_scenarios', 'transportation_director', 'tr_scenarios()'],
  // Homes and distance, road maps, and turn by turn (0761 to 0763): counts, who to look at and why, and a route's description. No home's point is in any of them.
  ['tr_homes', 'transportation_specialist', 'tr_homes()'],
  ['tr_homes_to_look', 'transportation_specialist', "tr_homes_to_look((select (c ->> 'id')::uuid from jsonb_array_elements(tr_homes() -> 'campuses') c where (c ->> 'measured')::int > 0 order by c ->> 'name' limit 1))"],
  ['tr_directions_list', 'transportation_specialist', 'tr_directions_list()'],
  ['tr_directions', 'transportation_specialist', "tr_directions((select (r ->> 'route')::uuid from jsonb_array_elements(tr_directions_list() -> 'routes') r where r ->> 'state' <> 'None yet' limit 1))"],
  ['tr_find_place', 'transportation_specialist', "tr_find_place('Sample Oak St and Sample 26th St')"],
  ['tr_scenario', 'transportation_director', "tr_scenario((select (s ->> 'id')::uuid from jsonb_array_elements(tr_scenarios() -> 'scenarios') s order by s ->> 'name' limit 1))"],
  ['tr_routing', 'transportation_director', "tr_routing((select (s ->> 'id')::uuid from jsonb_array_elements(tr_scenarios() -> 'scenarios') s order by s ->> 'name' limit 1))"],
  ['tr_scenario_compare', 'transportation_director', "tr_scenario_compare((select (s ->> 'id')::uuid from jsonb_array_elements(tr_scenarios() -> 'scenarios') s order by s ->> 'name' limit 1))"],
  ['tr_publish_check', 'transportation_director', "(select tr_publish_check(x.id, (select (g ->> 'campus')::uuid from jsonb_array_elements(tr_scenario_compare(x.id) -> 'stages') g where (g ->> 'riders_moved')::int > 0 order by g ->> 'campus_name' limit 1), null) from (select (select (s ->> 'id')::uuid from jsonb_array_elements(tr_scenarios() -> 'scenarios') s order by s ->> 'name' limit 1) id) x)"],
];
const U = 'ef000000-0000-0000-0000-000000000002';
// The live view (0243) reads where the buses were. The simulator drives the demo district's morning on the last school day
// before today, up to 7:20 there, so the answer is the same on every run of this script. Run as the database owner: a test database.
const [DAY, AT] = execFileSync('psql', ['-X', '-At', '-q', '-d', db], { input: `
select set_config('k12.org', (select org_id from tr_runs order by created_at limit 1)::text, false) \\g /dev/null
select d::date as day, ((d::date + time '07:20') at time zone _tr_tz()) as at from generate_series(current_date - 1, current_date - 14, '-1 day') d where is_school_day(d::date, null) limit 1 \\gset w_
select _tr_simulate(:'w_at'::timestamptz) \\g /dev/null
select :'w_day' || '|' || :'w_at';`, encoding: 'utf8' }).trim().split('|');
CALLS.push(['tr_live', 'transportation_director', `tr_live('${AT}'::timestamptz)`],
  ['tr_run_actual', 'transportation_director', `tr_run_actual((tr_live('${AT}'::timestamptz) -> 'runs' -> 0 ->> 'run')::uuid, '${DAY}')`]);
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
writeFileSync(new URL('../app/tests/transportation-fixtures.js', import.meta.url),
  '// Recorded by scripts/transportation-fixtures.mjs from the demo district. Do not edit by hand.\nexport const TRANSPORTATION = ' + JSON.stringify(out, null, 1) + ';\n');
console.log(`Wrote app/tests/transportation-fixtures.js (${Object.keys(out).length} functions)`);
