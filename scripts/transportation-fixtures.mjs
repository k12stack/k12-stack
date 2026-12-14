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
  // One rider's check card (0229): a hazardous-area rider, so the card shows the area, the estimate and the record together. It carries no point.
  ['tr_eligibility_check', 'transportation_specialist', "(select k from (select tr_eligibility_check((r ->> 'id')::uuid) k, r ->> 'name' n from jsonb_array_elements(tr_riders() -> 'riders') r where r -> 'eligibility' ->> 'category' = 'Hazardous area') x order by n limit 1)"],
  // Opening one rider writes a line in the opening log of the database this runs against: a test database, never a district's.
  ['tr_rider_reveal', 'transportation_specialist', "tr_rider_reveal((select (r ->> 'id')::uuid from jsonb_array_elements(tr_riders() -> 'riders') r where r -> 'to_school' ->> 'run' is not null order by r ->> 'name' limit 1), 'Recording what the screen reads for the screen checks')"],
];
const U = 'ef000000-0000-0000-0000-000000000002';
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
