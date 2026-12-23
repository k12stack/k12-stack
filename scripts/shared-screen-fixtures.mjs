// Records what each shared screen (0450) says to a demo login (app/tests/shared-screen-fixtures.js), for the website's tests, from a
// database that has every migration and the demo district. Lists are cut to a few rows. A new shared screen goes in WHO.
// Usage: node scripts/shared-screen-fixtures.mjs <database>     When a screen changes, run it again.
import { execFileSync } from 'node:child_process';
import { writeFileSync } from 'node:fs';
const db = process.argv[2]; if (!db) { console.error('database name'); process.exit(1); }
export const WHO = {
  'business_office/Forecast': 'bo_ap_manager', 'business_office/Cash flow': 'bo_ap_manager', 'business_office/Similar districts': 'bo_ap_manager', 'business_office/Sealed bids': 'pur_manager',
  'student_records/Enrollment outlook': 'student_records_director', 'student_records/Attendance areas': 'student_records_director', 'projects/Daily reports': 'pm_director', 'projects/Site items': 'pm_director', 'projects/Site meetings': 'pm_director',
  'projects/Materials': 'pm_director', 'projects/Drawings': 'pm_director', 'projects/Contractors': 'pm_director', 'projects/Schedule': 'pm_director', 'projects/Closeout': 'pm_director', 'projects/Project cash': 'pm_director', 'projects/Capital plan': 'pm_director', 'projects/Facility plan': 'pm_director',
};
const U = 'ef000000-0000-0000-0000-000000000002', q = s => `'${s.replace(/'/g, "''")}'`;
const psql = input => execFileSync('psql', ['-X', '-At', '-q', '-v', 'ON_ERROR_STOP=1', '-d', db], { input, encoding: 'utf8', maxBuffer: 1 << 28 }).trim();
const ask = (persona, call) => JSON.parse(psql(`
insert into auth.users (id) values ('${U}') on conflict do nothing;
delete from demo_sessions where auth_user_id = '${U}';
insert into demo_sessions (auth_user_id, persona) values ('${U}', '${persona}');
select set_config('request.jwt.claims', '{"sub":"${U}"}', false) \\g /dev/null
select set_config('request.jwt.claim.sub', '${U}', false) \\g /dev/null
set role authenticated;
select ${call};`));
const have = psql("select label from core_providers where kind = 'screen' order by 1").split('\n').filter(Boolean);
const left = have.filter(k => !WHO[k]); if (left.length) { console.error('Add to WHO in scripts/shared-screen-fixtures.mjs: ' + left.join(', ')); process.exit(1); }
const cut = v => Array.isArray(v) ? v.slice(0, 14).map(cut) : v && typeof v === 'object' ? Object.fromEntries(Object.entries(v).map(([k, x]) => [k, cut(x)])) : v;
const out = {};
for (const k of have) { const [stack, screen] = k.split('/'); out[k] = cut(ask(WHO[k], `shared_screen(${q(stack)}, ${q(screen)}, null, null, true)`)); if (!out[k].allowed) throw new Error(`${k}: ${out[k].reason}`); }
// Two screens opened on one record ("#" stands for any record), for the browser check
const one = (k, ref) => { const [stack, screen] = k.split('/'), r = psql(`select ${ref}`); out[k + '#'] = cut(ask(WHO[k], `shared_screen(${q(stack)}, ${q(screen)}, ${q(r)}, null, true)`)); if (!out[k + '#'].allowed) throw new Error(`${k} ${r}: ${out[k + '#'].reason}`); };
one('projects/Drawings', "'sheet:' || id from drawing_sheets where current and number = 'A-101' limit 1");
one('business_office/Sealed bids', "'SOL-DEMO-4'");
one('student_records/Attendance areas', "id from attendance_maps where status = 'What if' limit 1");
// The contractor's page, as the first person the demo district invited; nothing of the visit is kept
const TABS = ['Contract', 'Pay applications', 'Questions', 'Submittals', 'Daily reports', 'Site items', 'Drawings', 'Subcontractors', 'Closeout'];
const [home, ...tabs] = psql(`begin;
delete from demo_sessions where auth_user_id = '${U}';
update auth.users set email = 'marisol.trent@gulfcoastbuilders.example', email_confirmed_at = now(), is_anonymous = false where id = '${U}';
select set_config('request.jwt.claims', '{"sub":"${U}","email":"marisol.trent@gulfcoastbuilders.example","role":"authenticated"}', false) \\g /dev/null
select set_config('request.jwt.claim.sub', '${U}', false) \\g /dev/null
set role authenticated;
select link_contractor_account('demo') \\g /dev/null
select accept_contractor_terms('demo') \\g /dev/null
select contractor_home('demo') as home, contractor_home('demo') #>> '{contracts,0,cc}' as cc \\gset
select :'home';
${TABS.map(t => `select contractor_screen('demo', :'cc', ${q(t)});`).join('\n')}
rollback;`).split('\n').map(l => JSON.parse(l));
const contractor = { home, tabs: Object.fromEntries(TABS.map((t, i) => [t, cut(tabs[i])])) };
if (TABS.some(t => !contractor.tabs[t].allowed)) throw new Error('The contractor page: a tab was refused');
// The bid page (0481), as the first firm in the demo
const BIDS = [['Out for bid', null], ['My bids', null], ['Out for bid', 'SOL-DEMO-2']];
const [bHome, bBoard, ...bScreens] = psql(`begin;
delete from demo_sessions where auth_user_id = '${U}';
update auth.users set email = 'bids@brightline.example', email_confirmed_at = now(), is_anonymous = false where id = '${U}';
update bid_firms set auth_user_id = '${U}' where email = 'bids@brightline.example';
select set_config('request.jwt.claims', '{"sub":"${U}","email":"bids@brightline.example","role":"authenticated"}', false) \\g /dev/null
select set_config('request.jwt.claim.sub', '${U}', false) \\g /dev/null
set role authenticated;
select bidder_home('demo');
select public_bids('demo');
${BIDS.map(([t, r]) => `select bidder_screen('demo', ${q(t)}, ${r ? q(r) : 'null'});`).join('\n')}
rollback;`).split('\n').map(l => JSON.parse(l));
const bidder = { home: bHome, board: bBoard, screens: Object.fromEntries(BIDS.map(([t, r], i) => [t + (r ? '#' : ''), cut(bScreens[i])])) };
if (!bHome.bidder || bScreens.some(x => !x.allowed)) throw new Error('The bid page: a screen was refused');
psql(`delete from demo_sessions where auth_user_id = '${U}'; delete from auth.users where id = '${U}';`);
writeFileSync(new URL('../app/tests/shared-screen-fixtures.js', import.meta.url),
  '// Recorded by scripts/shared-screen-fixtures.mjs from the demo district. Do not edit by hand.\nexport const SCREENS = ' + JSON.stringify(out, null, 1) + ';\nexport const CONTRACTOR = ' + JSON.stringify(contractor, null, 1) + ';\nexport const BIDDER = ' + JSON.stringify(bidder, null, 1) + ';\n');
console.log(`Wrote app/tests/shared-screen-fixtures.js (${have.length} screens)`);
