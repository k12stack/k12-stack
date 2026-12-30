// Records what each shared screen (0450) says to a demo login (app/tests/shared-screen-fixtures.js), for the website's tests, from a
// database that has every migration and the demo district. Lists are cut to a few rows. A new shared screen goes in WHO.
// Usage: node scripts/shared-screen-fixtures.mjs <database>     When a screen changes, run it again.
import { execFileSync } from 'node:child_process';
import { writeFileSync } from 'node:fs';
const db = process.argv[2]; if (!db) { console.error('database name'); process.exit(1); }
export const WHO = {
  'work_orders/Procedures': 'wo_director', 'work_orders/Calendar': 'wo_director', 'work_orders/Give out work': 'wo_director', 'work_orders/Checklists': 'wo_director', 'work_orders/Assets and PM': 'wo_director', 'technology/Procedures': 'it_director', 'technology/Loaners': 'it_tech', 'technology/Ticket rules': 'it_director',
  'business_office/Budget book': 'bo_finance_chief', 'business_office/Monthly picture': 'bo_finance_chief', 'business_office/Forecast': 'bo_ap_manager', 'business_office/Cash flow': 'bo_ap_manager', 'business_office/Similar districts': 'bo_ap_manager', 'business_office/Sealed bids': 'pur_manager',
  'student_records/Enrollment outlook': 'student_records_director', 'student_records/Attendance areas': 'student_records_director', 'projects/Daily reports': 'pm_director', 'projects/Site items': 'pm_director', 'projects/Site meetings': 'pm_director',
  'projects/Materials': 'pm_director', 'projects/Drawings': 'pm_director', 'projects/Contractors': 'pm_director', 'projects/Schedule': 'pm_director', 'projects/Closeout': 'pm_director', 'projects/Project cash': 'pm_director', 'projects/Capital plan': 'pm_director', 'projects/Facility plan': 'pm_director',
  'learning/Family messages': 'learning_teacher', 'learning/Class notices': 'learning_teacher', 'learning/Outside tools': 'learning_cao', 'learning/Live class': 'learning_teacher', 'learning/Falling behind': 'learning_teacher', 'learning/Class lists and grades': 'learning_teacher', 'learning/Easy for everyone': 'learning_teacher', 'learning/Picture sign-in': 'learning_teacher', 'learning/District tests': 'learning_cao', 'learning/Master courses': 'learning_cao', 'student_records/Fees and lunch': 'student_records_office', 'student_records/School events': 'student_records_principal',
  'elevate/Walkthrough forms': 'elevate_director',
  'hr/Hiring desk': 'hr_director', 'hr/Job descriptions': 'hr_director', 'hr/New hires': 'hr_specialist', 'hr/I-9 forms': 'hr_specialist', 'hr/Personnel files': 'hr_specialist', 'campus/My papers': 'campus_teacher', 'hr/Contracts': 'hr_director', 'hr/Pay plans': 'hr_director', 'hr/Raise options': 'hr_director', 'hr/Benefits': 'hr_director', 'hr/Health coverage forms': 'hr_director', 'campus/My benefits': 'campus_teacher', 'campus/Shop': 'pur_requester', 'business_office/Price lists': 'pur_manager', 'business_office/Vendor sign-ins': 'bo_ap_manager', 'business_office/Benefit deductions': 'pay_manager', 'hr/Service records': 'hr_director', 'hr/Required training': 'hr_director', 'campus/My job': 'campus_teacher', 'campus/Staffing': 'campus_principal', 'campus/Training': 'campus_principal', 'business_office/Positions to fund': 'bo_ap_manager',
};
const U = 'ef000000-0000-0000-0000-000000000002', q = s => `'${s.replace(/'/g, "''")}'`;
const psql = input => execFileSync('psql', ['-X', '-At', '-q', '-v', 'ON_ERROR_STOP=1', '-d', db], { input, encoding: 'utf8', maxBuffer: 1 << 28 }).trim();
const ask = (persona, call) => JSON.parse(psql(`
insert into auth.users (id) values ('${U}') on conflict do nothing;
delete from demo_sessions where auth_user_id = '${U}';
insert into demo_sessions (auth_user_id, persona, org_id) values ('${U}', '${persona}', 'a0000000-0000-0000-0000-000000000001');
select set_config('request.jwt.claims', '{"sub":"${U}"}', false) \\g /dev/null
select set_config('request.jwt.claim.sub', '${U}', false) \\g /dev/null
set role authenticated;
select ${call};`));
const have = psql("select label from core_providers where kind = 'screen' order by 1").split('\n').filter(Boolean);
const left = have.filter(k => !WHO[k]); if (left.length) { console.error('Add to WHO in scripts/shared-screen-fixtures.mjs: ' + left.join(', ')); process.exit(1); }
// A field's choices are cut too, but never the one that is chosen: a form has to open with what is set
const chosen = f => { const is = o => String(o?.value ?? o) === String(f.value), first = f.options.slice(0, 14); return first.some(is) ? first : [...first, ...f.options.filter(is)]; };
const cut = v => Array.isArray(v) ? v.slice(0, 14).map(cut) : v && typeof v === 'object' ? Object.fromEntries(Object.entries(v).map(([k, x]) => [k, k === 'options' && Array.isArray(x) && v.value != null ? chosen(v) : cut(x)])) : v;
const out = {};
for (const k of have) { const [stack, screen] = k.split('/'); out[k] = cut(ask(WHO[k], `shared_screen(${q(stack)}, ${q(screen)}, null, null, true)`)); if (!out[k].allowed) throw new Error(`${k}: ${out[k].reason}`); }
// Two screens opened on one record ("#" stands for any record), for the browser check
const one = (k, ref) => { const [stack, screen] = k.split('/'), r = psql(`select ${ref}`); out[k + '#'] = cut(ask(WHO[k], `shared_screen(${q(stack)}, ${q(screen)}, ${q(r)}, null, true)`)); if (!out[k + '#'].allowed) throw new Error(`${k} ${r}: ${out[k + '#'].reason}`); };
one('work_orders/Assets and PM', "'RTU-3'");
one('projects/Drawings', "'sheet:' || id from drawing_sheets where current and number = 'A-101' limit 1");
one('business_office/Sealed bids', "'SOL-DEMO-4'");
one('learning/Master courses', "class from master_courses where put_away_at is null order by created_at limit 1");
one('learning/District tests', "id from district_tests where given_at is not null order by created_at limit 1");
one('student_records/Attendance areas', "id from attendance_maps where status = 'What if' limit 1");
one('learning/Class lists and grades', "class || ':' || period from grade_sends order by asked_at limit 1");
one('learning/Easy for everyone', "id from classes where name like 'Reading, Grade 3%' limit 1");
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
// The vendor's page (0619), as the first person the demo district invited
const VTABS = ['Orders', 'Invoices and payments', 'Your details'];
const [vHome, ...vTabs] = psql(`begin;
delete from demo_sessions where auth_user_id = '${U}';
update auth.users set email = 'renata.solis@coastalhvac.example', email_confirmed_at = now(), is_anonymous = false where id = '${U}';
select set_config('request.jwt.claims', '{"sub":"${U}","email":"renata.solis@coastalhvac.example","role":"authenticated"}', false) \\g /dev/null
select set_config('request.jwt.claim.sub', '${U}', false) \\g /dev/null
set role authenticated;
select link_vendor_account('demo') \\g /dev/null
select vendor_home('demo') as home, vendor_home('demo') #>> '{vendors,0,id}' as v \\gset
select :'home';
${VTABS.map(t => `select vendor_screen('demo', :'v', ${q(t)});`).join('\n')}
rollback;`).split('\n').map(l => JSON.parse(l));
const vendor = { home: vHome, tabs: Object.fromEntries(VTABS.map((t, i) => [t, cut(vTabs[i])])) };
if (vTabs.some(x => !x.allowed)) throw new Error('The vendor page: a tab was refused');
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
// The family and student pages (0553), as the demo's parent of two and its tenth grader
const row = (j, screen) => { let r; const look = x => { if (r || !x || typeof x !== 'object') return; if (!Array.isArray(x) && x.open?.screen === screen) r = x.open.ref; Object.values(x).forEach(look); }; look(j); return r; };
const fam = await (async () => { const app = ask('family_parent', 'family_app()'), kid = app.students[0].id, screens = {};
  const at = (s, k, ref) => ask('family_parent', `family_screen(${k ? q(k) : 'null'}, ${q(s)}, ${ref ? q(ref) : 'null'}, null)`);
  for (const k of app.students) for (const x of k.screens) screens[`${k.id}/${x.screen}`] = cut(at(x.screen, k.id));
  for (const x of app.general) screens[x.screen] = cut(at(x.screen));
  const grades = at('Grades', kid), cls = row(grades, 'Class'), one = at('Class', kid, cls), work = row(one, 'Work');
  screens[`${kid}/Class`] = cut(one); if (work) screens[`${kid}/Work`] = cut(at('Work', kid, work));
  return { app, screens }; })();
const stu = (() => { const app = ask('student_high', 'student_app()'), screens = {}, at = (s, ref) => ask('student_high', `student_screen(${q(s)}, ${ref ? q(ref) : 'null'}, null)`);
  for (const x of app.screens) screens[x.screen] = cut(at(x.screen));
  const c = row(at('Classes'), 'Class'), w = row(at('To do'), 'Work'); if (c) screens.Class = cut(at('Class', c)); if (w) screens.Work = cut(at('Work', w));
  return { app, screens }; })();
for (const [k, x] of [...Object.entries(fam.screens), ...Object.entries(stu.screens)]) if (!x.allowed) throw new Error(`The family and student pages: ${k}: ${x.reason}`);
psql(`delete from demo_sessions where auth_user_id = '${U}'; delete from auth.users where id = '${U}';`);
writeFileSync(new URL('../app/tests/shared-screen-fixtures.js', import.meta.url),
  '// Recorded by scripts/shared-screen-fixtures.mjs from the demo district. Do not edit by hand.\nexport const SCREENS = ' + JSON.stringify(out, null, 1) + ';\nexport const CONTRACTOR = ' + JSON.stringify(contractor, null, 1) + ';\nexport const VENDOR = ' + JSON.stringify(vendor, null, 1) + ';\nexport const BIDDER = ' + JSON.stringify(bidder, null, 1) + ';\nexport const FAMILY = ' + JSON.stringify(fam, null, 1) + ';\nexport const STUDENT = ' + JSON.stringify(stu, null, 1) + ';\n');
console.log(`Wrote app/tests/shared-screen-fixtures.js (${have.length} screens)`);
