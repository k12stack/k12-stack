// Records the answers the Governance screens read (app/tests/governance-fixtures.js) from a database that has every migration and
// the demo district, through the real server functions as a demo login. Lists are cut to a few rows.
// Usage: node scripts/governance-fixtures.mjs <database>     When a function's answer changes shape, run it again.
import { execFileSync } from 'node:child_process';
import { writeFileSync } from 'node:fs';
const db = process.argv[2]; if (!db) { console.error('database name'); process.exit(1); }
// [function, demo login, call]
const CALLS = [
  ['governance_command_center', 'board_secretary', 'governance_command_center()'],
  ['governance_agendas', 'board_secretary', 'governance_agendas(null)'],
  ['governance_calendar', 'board_secretary', 'governance_calendar()'],
  ['governance_meeting_record', 'board_secretary', 'governance_meeting_record(null)'],
  ['governance_directives', 'board_secretary', 'governance_directives()'],
  ['governance_policies', 'board_secretary', 'governance_policies(null)'],
  ['governance_policy', 'board_secretary', "governance_policy('d9100000-0000-0000-0000-000000000001')"],
  ['governance_recordings', 'board_secretary', 'governance_recordings()'],
  ['governance_recording', 'board_secretary', "governance_recording('@REC@')"],
  ['search_transcripts', 'board_secretary', "search_transcripts('bond')"],
  ['governance_closed_records', 'board_secretary', 'governance_closed_records()'],
];
// The recording's id is random and the tables are closed to a login, so it is looked up here, before the calls.
const REC = execFileSync('psql', ['-X', '-At', '-q', '-d', db, '-c', 'select id from meeting_recordings order by filed_at limit 1'], { encoding: 'utf8' }).trim();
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
for (const [fn, persona, call] of CALLS) out[fn] = cut(ask(persona, call.replace('@REC@', REC)));
writeFileSync(new URL('../app/tests/governance-fixtures.js', import.meta.url),
  '// Recorded by scripts/governance-fixtures.mjs from the demo district. Do not edit by hand.\nexport const GOVERNANCE = ' + JSON.stringify(out, null, 1) + ';\n');
console.log(`Wrote app/tests/governance-fixtures.js (${Object.keys(out).length} functions)`);
