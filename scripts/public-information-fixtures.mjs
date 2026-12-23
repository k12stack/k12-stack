// Records the answers the Public Information screens read (app/tests/public-information-fixtures.js) from a database that has every
// migration and the demo district, through the real server functions as a demo login. Lists are cut to a few rows.
// Usage: node scripts/public-information-fixtures.mjs <database> [release]     When a function's answer changes shape, run it again. With
// "release" it records only the Release screen's answers and the public page's (0371, 0372), in public-information-release-fixtures.js.
import { execFileSync } from 'node:child_process';
import { writeFileSync } from 'node:fs';
const db = process.argv[2]; if (!db) { console.error('database name'); process.exit(1); }
// The request's id is random and the tables are closed to a login, so it is looked up here, before the calls: the one a decision was asked for on.
const REQ = execFileSync('psql', ['-X', '-At', '-q', '-d', db, '-c', "select r.id from pir_requests r where exists (select 1 from pir_events e where e.request = r.id and e.kind = 'Ruling requested') order by received_at limit 1"], { encoding: 'utf8' }).trim();
const ASG = execFileSync('psql', ['-X', '-At', '-q', '-d', db, '-c', "select x.id from pir_assignments x where x.unit = 'human_resources' and x.status = 'Assigned' limit 1"], { encoding: 'utf8' }).trim();
// The request whose file search failed on the simulator (phase 5), for the Discovery screen.
const DISC = execFileSync('psql', ['-X', '-At', '-q', '-d', db, '-c', "select q.request from pir_searches q where q.status = 'Failed' order by asked_at limit 1"], { encoding: 'utf8' }).trim();
// [function, demo login, call]
const CALLS = [
  ['pir_overview', 'pio', 'pir_overview()'],
  ['pir_request_list', 'pio', "pir_request_list('open', null)"],
  ['pir_request', 'pio', `pir_request('${REQ}')`],
  ['pir_legal', 'pir_counsel', 'pir_legal()'],
  ['pir_department_work', 'pir_department', "pir_department_work('mine')"],
  ['pir_assignment', 'pir_department', `pir_assignment('${ASG}')`],
  ['pir_discovery_overview', 'pio', 'pir_discovery_overview()'],
  ['pir_discovery', 'pio', `pir_discovery('${DISC}')`],
  ['pir_connectors_state', 'pio', 'pir_connectors_state()'],
  ['pir_reading', 'pio', `pir_reading('${DISC}')`],
  ['pir_review_overview', 'pio', 'pir_review_overview()'],
  ['pir_review', 'pio', `pir_review('${DISC}')`],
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
// Release: the draft set that waits to be marked, the list, the ledger, and the public page
if (process.argv[3] === 'release') {
  const REL = execFileSync('psql', ['-X', '-At', '-q', '-d', db, '-c', "select s.request || ' ' || f.id from pir_sets s join pir_set_files f on f.set_id = s.id where s.status = 'Draft' limit 1"], { encoding: 'utf8' }).trim().split(' ');
  const rel = {};
  for (const [fn, persona, call] of [['pir_release_overview', 'pio', 'pir_release_overview()'], ['pir_release', 'records_specialist', `pir_release('${REL[0]}')`], ['pir_ledger', 'pio', 'pir_ledger()'],
    ['pir_file_open', 'records_specialist', `pir_file_open('${REL[1]}', 'original')`], ['public_request_page', 'pio', "public_request_page('demo')"]]) rel[fn] = cut(ask(persona, call));
  writeFileSync(new URL('../app/tests/public-information-release-fixtures.js', import.meta.url),
    '// Recorded by scripts/public-information-fixtures.mjs (release) from the demo district. Do not edit by hand.\nexport const RELEASE = ' + JSON.stringify(rel, null, 1) + ';\n');
  process.exit(0);
}
const out = {};
for (const [fn, persona, call] of CALLS) out[fn] = cut(ask(persona, call));
writeFileSync(new URL('../app/tests/public-information-fixtures.js', import.meta.url),
  '// Recorded by scripts/public-information-fixtures.mjs from the demo district. Do not edit by hand.\nexport const PUBLIC_INFORMATION = ' + JSON.stringify(out, null, 1) + ';\n');
console.log(`Wrote app/tests/public-information-fixtures.js (${Object.keys(out).length} functions)`);
