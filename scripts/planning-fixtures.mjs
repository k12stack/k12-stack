// Records the answers the Planning and Funding screens read (app/tests/planning-fixtures.js) from a database that has every migration and
// the demo district, through the real server functions as a demo login. Lists are cut to a few rows.
// Usage: node scripts/planning-fixtures.mjs <database>     When a function's answer changes shape, run it again.
import { execFileSync } from 'node:child_process';
import { writeFileSync } from 'node:fs';
const db = process.argv[2]; if (!db) { console.error('database name'); process.exit(1); }
// [function, demo login, call]
const CALLS = [
  ['pf_overview', 'planning_director', 'pf_overview()'],
  ['pf_plan_list', 'planning_director', 'pf_plan_list()'],
  ['pf_plan', 'planning_director', "pf_plan((select (p ->> 'id')::uuid from jsonb_array_elements(pf_plan_list() -> 'plans') p where p ->> 'kind' = 'District' limit 1))"],
  ['pf_plan_more', 'planning_director', "pf_plan_more((select (p ->> 'id')::uuid from jsonb_array_elements(pf_plan_list() -> 'plans') p where p ->> 'kind' = 'District' limit 1))"],
  ['pf_reviews_overview', 'planning_specialist', 'pf_reviews_overview()'],
  ['pf_plan_committee', 'planning_director', "pf_plan_committee((select (p ->> 'id')::uuid from jsonb_array_elements(pf_plan_list() -> 'plans') p where p ->> 'kind' = 'Campus' limit 1))"],
  ['pf_committees_overview', 'planning_director', 'pf_committees_overview()'],
  ['pf_committee', 'planning_director', "pf_committee((select (c ->> 'id')::uuid from jsonb_array_elements(pf_committees_overview() -> 'committees') c where c ->> 'kind' = 'Campus' limit 1))"],
  ['pf_funding_overview', 'planning_director', 'pf_funding_overview()'],
  ['fp_overview', 'planning_federal', 'fp_overview()'],
  ['fp_grant_list', 'planning_federal', 'fp_grant_list()'],
  ['fp_grant', 'planning_federal', "fp_grant((select (g ->> 'id')::uuid from jsonb_array_elements(fp_grant_list() -> 'grants') g limit 1))"],
  ['fp_my_evidence', 'planning_federal', 'fp_my_evidence()'],
  ['fp_requirement', 'planning_federal', "fp_requirement((select (r ->> 'id')::uuid from jsonb_array_elements(fp_grant((select (g ->> 'id')::uuid from jsonb_array_elements(fp_grant_list() -> 'grants') g limit 1)) -> 'requirements') r where r ->> 'name' = 'Annual Title I meeting' and r ->> 'status' = 'Accepted' limit 1))"],
  ['fp_library_overview', 'planning_federal', 'fp_library_overview()'],
  ['fp_audit_package', 'planning_federal', "fp_audit_package((select (g ->> 'id')::uuid from jsonb_array_elements(fp_grant_list() -> 'grants') g limit 1))"],
  ['pf_progress_overview', 'planning_director', 'pf_progress_overview()'],
  ['pf_requirements_overview', 'planning_director', 'pf_requirements_overview()'],
  ['pf_priorities_overview', 'planning_director', 'pf_priorities_overview()'],
  // the paper, the public page, one download, and the two halves of a grant (0357, 0365)
  ['pf_plan_paper', 'planning_director', "pf_plan_paper((select (p ->> 'id')::uuid from jsonb_array_elements(pf_plan_list() -> 'plans') p where p ->> 'kind' = 'District' and p ->> 'status' = 'Approved' limit 1))"],
  ['public_plans', 'planning_director', "public_plans('demo', (select (x ->> 'id')::uuid from jsonb_array_elements(public_plans('demo') -> 'plans') x limit 1))"],
  ['fp_package', 'planning_federal', "fp_package((select (g ->> 'id')::uuid from jsonb_array_elements(fp_grant_list() -> 'grants') g where g ->> 'name' = 'Title I, Part A' limit 1))"],
  ['finance_grant_records', 'bo_ap_manager', 'finance_grant_records()'],
  ['grant_reimbursement', 'bo_ap_manager', "grant_reimbursement((select r ->> 'award' from jsonb_array_elements(finance_grant_records() -> 'records') r where r ->> 'award' is not null limit 1))"],
  ['grant_budget_to_actual', 'bo_ap_manager', "(select jsonb_agg(to_jsonb(b)) from grant_budget_to_actual((select r ->> 'award' from jsonb_array_elements(finance_grant_records() -> 'records') r where r ->> 'award' is not null limit 1)) b)"],
  ['grant_costs', 'bo_ap_manager', "grant_costs((select r ->> 'award' from jsonb_array_elements(finance_grant_records() -> 'records') r where r ->> 'award' is not null limit 1))"],
];
const U = 'ef000000-0000-0000-0000-000000000001';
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
writeFileSync(new URL('../app/tests/planning-fixtures.js', import.meta.url),
  '// Recorded by scripts/planning-fixtures.mjs from the demo district. Do not edit by hand.\nexport const PLANNING = ' + JSON.stringify(out, null, 1) + ';\n');
console.log(`Wrote app/tests/planning-fixtures.js (${Object.keys(out).length} functions)`);
