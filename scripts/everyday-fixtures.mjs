// Records what the everyday home page asks the server (app/me/, 0740) for five people who use it, as the demo's own people
// (app/tests/everyday-fixtures.js), from a database that has every migration and the demo district. Reads only.
// Usage: node scripts/everyday-fixtures.mjs <database>     When an answer changes shape, run it again.
import { execFileSync } from 'node:child_process';
import { writeFileSync } from 'node:fs';
const db = process.argv[2]; if (!db) { console.error('database name'); process.exit(1); }
const PEOPLE = ['campus_teacher', 'campus_custodian', 'campus_secretary', 'transportation_driver', 'transportation_director', 'learning_teacher'];
const CALLS = ['my_work', 'my_processes', 'my_request_tracker', 'my_app_areas'];
const U = 'ef000000-0000-0000-0000-000000000040';
const ask = (persona, call) => JSON.parse(execFileSync('psql', ['-X', '-At', '-q', '-d', db], { input: `
insert into auth.users (id) values ('${U}') on conflict do nothing;
delete from demo_sessions where auth_user_id = '${U}';
insert into demo_sessions (auth_user_id, persona) values ('${U}', '${persona}');
select set_config('request.jwt.claims', '{"sub":"${U}"}', false) \\g /dev/null
select set_config('request.jwt.claim.sub', '${U}', false) \\g /dev/null
set role authenticated;
select ${call}();`, encoding: 'utf8', maxBuffer: 1 << 28 }).trim());
const out = {};
for (const p of PEOPLE) for (const c of CALLS) { const a = out[`${c}@${p}`] = ask(p, c); if (a.allowed === false) throw new Error(`${c} as ${p}: ${a.reason}`); }
writeFileSync(new URL('../app/tests/everyday-fixtures.js', import.meta.url),
  '// Recorded by scripts/everyday-fixtures.mjs from the demo district. Do not edit by hand.\nexport const EVERYDAY = {\n' + Object.entries(out).map(([k, v]) => ` ${JSON.stringify(k)}: ${JSON.stringify(v)},\n`).join('') + '};\n');
console.log(`Wrote app/tests/everyday-fixtures.js (${Object.keys(out).length} answers)`);
