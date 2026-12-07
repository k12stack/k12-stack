// Records the answers the Public Information screens read (app/tests/public-information-fixtures.js) from a database that has every
// migration and the demo district, through the real server functions as a demo login. Lists are cut to a few rows.
// Usage: node scripts/public-information-fixtures.mjs <database>     When a function's answer changes shape, run it again.
import { execFileSync } from 'node:child_process';
import { writeFileSync } from 'node:fs';
const db = process.argv[2]; if (!db) { console.error('database name'); process.exit(1); }
// The request's id is random and the tables are closed to a login, so it is looked up here, before the calls: the oldest open one.
const REQ = execFileSync('psql', ['-X', '-At', '-q', '-d', db, '-c', "select id from pir_requests where status not in ('Closed', 'Withdrawn') order by received_at limit 1"], { encoding: 'utf8' }).trim();
// [function, demo login, call]
const CALLS = [
  ['pir_overview', 'pio', 'pir_overview()'],
  ['pir_request_list', 'pio', "pir_request_list('open', null)"],
  ['pir_request', 'pio', `pir_request('${REQ}')`],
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
writeFileSync(new URL('../app/tests/public-information-fixtures.js', import.meta.url),
  '// Recorded by scripts/public-information-fixtures.mjs from the demo district. Do not edit by hand.\nexport const PUBLIC_INFORMATION = ' + JSON.stringify(out, null, 1) + ';\n');
console.log(`Wrote app/tests/public-information-fixtures.js (${Object.keys(out).length} functions)`);
