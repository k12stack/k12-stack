// Records the answers the Cleanliness screen reads (app/tests/facilities-fixtures.js) from a database that has every
// migration and the demo district, through the real server functions as the demo custodial supervisor. Reads only.
// Usage: node scripts/facilities-fixtures.mjs <database>     When a function's answer changes shape, run it again.
import { execFileSync } from 'node:child_process';
import { writeFileSync } from 'node:fs';
const db = process.argv[2]; if (!db) { console.error('database name'); process.exit(1); }
// [function, demo login, call]
const CALLS = [
  ['cleanliness_scorecard', 'wo_supervisor', 'cleanliness_scorecard(6)'],
  // The walks behind one campus's number: Lakeview Middle, whose latest walk opened follow-up work.
  ['cleanliness_walks', 'wo_supervisor', "(select jsonb_set(w, '{walks}', (select jsonb_agg(x) from (select x from jsonb_array_elements(w -> 'walks') with ordinality t(x, n) where n <= 2) y)) from (select cleanliness_walks((select id from records where kind = 'location' and key = 'LMS')) w) z)"],
];
const U = 'ef000000-0000-0000-0000-000000000003';
const ask = (persona, call) => JSON.parse(execFileSync('psql', ['-X', '-At', '-q', '-d', db], { input: `
insert into auth.users (id) values ('${U}') on conflict do nothing;
delete from demo_sessions where auth_user_id = '${U}';
insert into demo_sessions (auth_user_id, persona) values ('${U}', '${persona}');
select set_config('request.jwt.claims', '{"sub":"${U}"}', false) \\g /dev/null
select set_config('request.jwt.claim.sub', '${U}', false) \\g /dev/null
set role authenticated;
select ${call};`, encoding: 'utf8', maxBuffer: 1 << 28 }).trim());
const out = {};
for (const [fn, persona, call] of CALLS) out[fn] = ask(persona, call);
writeFileSync(new URL('../app/tests/facilities-fixtures.js', import.meta.url),
  '// Recorded by scripts/facilities-fixtures.mjs from the demo district. Do not edit by hand.\nexport const FACILITIES = ' + JSON.stringify(out, null, 1) + ';\n');
console.log(`Wrote app/tests/facilities-fixtures.js (${Object.keys(out).length} functions)`);
