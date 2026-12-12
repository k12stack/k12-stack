// Records the answers the Energy screens read (app/tests/energy-fixtures.js) from a database that has every migration and
// the demo district, through the real server functions as a demo login. Lists are cut to a few rows.
// Usage: node scripts/energy-fixtures.mjs <database>     When a function's answer changes shape, run it again.
import { execFileSync } from 'node:child_process';
import { writeFileSync } from 'node:fs';
const db = process.argv[2]; if (!db) { console.error('database name'); process.exit(1); }
// [function, demo login, call]
const CALLS = [
  ['energy_command_center', 'energy_manager', 'energy_command_center()'],
  ['energy_accounts_overview', 'energy_manager', 'energy_accounts_overview()'],
  ['energy_bills_overview', 'energy_manager', 'energy_bills_overview()'],
  ['energy_equipment_overview', 'energy_manager', 'energy_equipment_overview()'],
  ['point_history', 'energy_manager', "point_history((select (p ->> 'id')::uuid from jsonb_array_elements(energy_equipment_overview() -> 'equipment' -> 0 -> 'points') p limit 1), 24)"],
  ['energy_budget_overview', 'energy_manager', 'energy_budget_overview()'],
  ['meter_profile', 'energy_manager', "meter_profile((select (x ->> 'meter_id')::uuid from jsonb_array_elements(energy_command_center() -> 'exceptions') x where x ->> 'kind' = 'overnight' limit 1), 2)"],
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
writeFileSync(new URL('../app/tests/energy-fixtures.js', import.meta.url),
  '// Recorded by scripts/energy-fixtures.mjs from the demo district. Do not edit by hand.\nexport const ENERGY = ' + JSON.stringify(out, null, 1) + ';\n');
console.log(`Wrote app/tests/energy-fixtures.js (${Object.keys(out).length} functions)`);
