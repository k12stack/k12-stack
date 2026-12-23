// Records the answers the SIS screens read (app/tests/sis-fixtures.js) from a database that has every migration and
// the demo district, through the real server functions as a demo login. Lists are cut to a few rows.
// Usage: node scripts/sis-fixtures.mjs <database>     When a function's answer changes shape, run it again.
import { execFileSync } from 'node:child_process';
import { writeFileSync } from 'node:fs';
const db = process.argv[2]; if (!db) { console.error('database name'); process.exit(1); }
// [function, demo login, call]
const CALLS = [
  ['student_roster', 'student_records_office', 'student_roster()'],
  ['enrollment_overview', 'student_records_director', 'enrollment_overview()'],
  ['attendance_overview', 'student_records_principal', 'attendance_overview()'],
  ['schedule_overview', 'student_records_director', "schedule_overview('da000000-0000-0000-0000-000000000002')"],
  ['next_year_overview', 'student_records_director', "next_year_overview(null, null, 'changed', null)"],
  ['same_students', 'student_records_director', 'same_students()'],
  ['registration_matches', 'student_records_director', "registration_matches('d5100000-0000-0000-0000-0000000000f1')"],
  ['comparison_history', 'student_records_director', 'comparison_history()'],
  ['grades_overview', 'student_records_director', 'grades_overview()'],
  ['discipline_overview', 'student_records_principal', 'discipline_overview()'],
  ['programs_overview', 'student_records_director', 'programs_overview()'],
  ['my_accommodations', 'student_records_director', 'my_accommodations()'],
  ['sis_protection_overview', 'student_records_director', 'sis_protection_overview()'],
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
const cut = v => Array.isArray(v) ? v.slice(0, 8).map(cut) : v && typeof v === 'object' ? Object.fromEntries(Object.entries(v).map(([k, x]) => [k, cut(x)])) : v;
const out = {};
// Attendance follow-up and discipline limits (0366, 0367) have a file of their own: node scripts/sis-fixtures.mjs <database> follow-up
if (process.argv[3] === 'follow-up') {
  const F = 'attendance_follow_up()', L = 'discipline_limits()';
  const MORE = [
    ['attendance_follow_up', 'student_records_principal', F], ['attendance_follow_up@student_records_director', 'student_records_director', F],
    ['attendance_follow_up_student', 'student_records_principal', `attendance_follow_up_student((select (x ->> 'student')::uuid from jsonb_array_elements(${F} -> 'list') x where x ->> 'name' = 'Meyer, Abel'))`],
    ['attendance_letter', 'student_records_principal', `attendance_letter((${F} #>> '{letters,0,id}')::uuid)`], ['attendance_packet', 'student_records_principal', `attendance_packet((${F} #>> '{packets,0,id}')::uuid)`],
    ['discipline_limits', 'student_records_principal', L], ['discipline_limits@student_records_director', 'student_records_director', L],
    ['incident_detail', 'student_records_principal', `incident_detail((${L} #>> '{waiting,0,incident}')::uuid)`],
  ];
  for (const [key, persona, call] of MORE) out[key] = cut(ask(persona, call));
  writeFileSync(new URL('../app/tests/follow-up-fixtures.js', import.meta.url), '// Recorded by scripts/sis-fixtures.mjs from the demo district. Do not edit by hand.\nexport const FOLLOW_UP = ' + JSON.stringify(out, null, 1) + ';\n');
  console.log(`Wrote app/tests/follow-up-fixtures.js (${Object.keys(out).length} answers)`); process.exit(0);
}
for (const [fn, persona, call] of CALLS) out[fn] = cut(ask(persona, call));
writeFileSync(new URL('../app/tests/sis-fixtures.js', import.meta.url),
  '// Recorded by scripts/sis-fixtures.mjs from the demo district. Do not edit by hand.\nexport const SIS = ' + JSON.stringify(out, null, 1) + ';\n');
console.log(`Wrote app/tests/sis-fixtures.js (${Object.keys(out).length} functions)`);
