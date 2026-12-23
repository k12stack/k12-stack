// Records the answers the work order list, a work order, My requests, Parts and the asbestos and pest registers read
// (app/tests/work-orders-fixtures.js) from a database that has every migration and the demo district, through the real
// server functions as the demo's own people. Reads only.
// Usage: node scripts/work-orders-fixtures.mjs <database>     When a function's answer changes shape, run it again.
import { execFileSync } from 'node:child_process';
import { writeFileSync } from 'node:fs';
const db = process.argv[2]; if (!db) { console.error('database name'); process.exit(1); }
// [name, demo login, call, the work order it asks about]
const CALLS = [
  ['work_orders_list', 'wo_director', 'work_orders_list()'], ['work_order_job', 'wo_director', "work_order_job(:'wo')", 'panel'], ['work_order_card', 'wo_director', "work_order_card(:'wo')", 'panel'],
  ['job_tech', 'wo_tech', "work_order_job(:'wo')", 'gas'], ['job_asker', 'campus_teacher', "work_order_job(:'wo')", 'gas'], ['job_done', 'campus_teacher', "work_order_job(:'wo')", 'fan'],
  ['my_requests', 'campus_teacher', 'my_requests()'], ['stock_app', 'wo_director', 'stock_app()'], ['building_registers', 'wo_director', 'building_registers()'], ['wo_app_overview', 'wo_director', 'wo_app_overview()'],
];
const U = 'ef000000-0000-0000-0000-000000000006';
const ask = (persona, call, which = '') => JSON.parse(execFileSync('psql', ['-X', '-At', '-q', '-d', db], { input: `
insert into auth.users (id) values ('${U}') on conflict do nothing;
delete from demo_sessions where auth_user_id = '${U}';
insert into demo_sessions (auth_user_id, persona) values ('${U}', '${persona}');
select coalesce(max(id), '') as wo from work_orders where client_ref = 'demo-wo-${which}' and org_id = 'a0000000-0000-0000-0000-000000000001' \\gset
select set_config('request.jwt.claims', '{"sub":"${U}"}', false) \\g /dev/null
select set_config('request.jwt.claim.sub', '${U}', false) \\g /dev/null
set role authenticated;
select ${call};`, encoding: 'utf8', maxBuffer: 1 << 28 }).trim());
const out = {};
for (const [name, persona, call, which] of CALLS) { out[name] = ask(persona, call, which); if (out[name].allowed === false) throw new Error(`${name}: ${out[name].reason}`); }
writeFileSync(new URL('../app/tests/work-orders-fixtures.js', import.meta.url),
  '// Recorded by scripts/work-orders-fixtures.mjs from the demo district. Do not edit by hand.\nexport const WORK_ORDERS = ' + JSON.stringify(out, null, 1) + ';\n');
console.log(`Wrote app/tests/work-orders-fixtures.js (${Object.keys(out).length} answers)`);
