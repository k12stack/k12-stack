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
  ['governance_packets', 'board_secretary', 'governance_packets()'],
  ['governance_packet', 'board_secretary', "governance_packet('@PKT@')"],
  ['governance_trustee_questions', 'board_secretary', 'governance_trustee_questions()'],
  ['governance_training', 'board_secretary', 'governance_training()'],
  ['governance_public_preview', 'board_secretary', 'governance_public_preview()'],
  ['governance_law_changes', 'board_secretary', 'governance_law_changes()'],
  ['governance_law_change', 'board_secretary', "governance_law_change('@CHG@')"],
  ['governance_policy_audit', 'board_secretary', 'governance_policy_audit()'],
  ['governance_workspace', 'board_secretary', 'governance_workspace()'],
  ['governance_meeting_briefing', 'board_secretary', 'governance_meeting_briefing()'],
  ['governance_packet_checks', 'board_secretary', "governance_packet_checks('@PKT@')"],
];
// The recording's id is random and the tables are closed to a login, so it is looked up here, before the calls.
const REC = execFileSync('psql', ['-X', '-At', '-q', '-d', db, '-c', 'select id from meeting_recordings order by filed_at limit 1'], { encoding: 'utf8' }).trim();
const PKT = execFileSync('psql', ['-X', '-At', '-q', '-d', db, '-c', 'select id from board_packets order by built_at limit 1'], { encoding: 'utf8' }).trim();
const CHG = execFileSync('psql', ['-X', '-At', '-q', '-d', db, '-c', "select id from governance_changes where status = 'Verified' order by created_at limit 1"], { encoding: 'utf8' }).trim();
const U = 'ee000000-0000-0000-0000-000000000001';
const ask = (persona, call) => JSON.parse(execFileSync('psql', ['-X', '-At', '-q', '-d', db], { input: `
insert into auth.users (id) values ('${U}') on conflict do nothing;
delete from demo_sessions where auth_user_id = '${U}';
insert into demo_sessions (auth_user_id, persona) values ('${U}', '${persona}');
select set_config('request.jwt.claims', '{"sub":"${U}"}', false) \\g /dev/null
select set_config('request.jwt.claim.sub', '${U}', false) \\g /dev/null
set role authenticated;
select ${call};`, encoding: 'utf8', maxBuffer: 1 << 28 }).trim());
// The portal functions are answered to a visitor (public_board) and to a signed-in trustee (trustee_home, trustee_packet). A
// trustee is a board member whose account was linked by link_trustee_account; here one demo trustee is linked for the call and
// unlinked after, so the demo district is left as it was.
const DISTRICT = 'a0000000-0000-0000-0000-000000000001', TU = 'ee000000-0000-0000-0000-000000000002', TEMAIL = 'thomas.bergstrom@trustees.example';
const psql = input => execFileSync('psql', ['-X', '-At', '-q', '-d', db], { input, encoding: 'utf8', maxBuffer: 1 << 28 }).trim();
// Like the SQL tests, the session names its district (the local build's district lookup reads it; see core/tests/district_portals.test.sql).
const named = `select set_config('k12.org', '${DISTRICT}', false) \\g /dev/null\n`;
const visitor = call => JSON.parse(psql(`${named}set role anon;\nselect ${call};`));
const trustee = call => {
  try {
    psql(`insert into auth.users (id) values ('${TU}') on conflict do nothing;\nupdate board_members set auth_user_id = '${TU}' where org_id = '${DISTRICT}' and email = '${TEMAIL}';`);
    return JSON.parse(psql(`${named}select set_config('request.jwt.claims', '{"sub":"${TU}","email":"${TEMAIL}"}', false) \\g /dev/null
select set_config('request.jwt.claim.sub', '${TU}', false) \\g /dev/null
set role authenticated;
select ${call};`));
  } finally { psql(`update board_members set auth_user_id = null where org_id = '${DISTRICT}' and auth_user_id = '${TU}';`); }
};
const cut = v => Array.isArray(v) ? v.slice(0, 48).map(cut) : v && typeof v === 'object' ? Object.fromEntries(Object.entries(v).map(([k, x]) => [k, cut(x)])) : v;
const out = {};
for (const [fn, persona, call] of CALLS) out[fn] = cut(ask(persona, call.replace('@REC@', REC).replace('@PKT@', PKT).replace('@CHG@', CHG)));
out.public_board = cut(visitor("public_board('demo')"));
out.trustee_home = cut(trustee("trustee_home('demo')"));
out.trustee_packet = cut(trustee(`trustee_packet('demo', '${PKT}')`));
writeFileSync(new URL('../app/tests/governance-fixtures.js', import.meta.url),
  '// Recorded by scripts/governance-fixtures.mjs from the demo district. Do not edit by hand.\nexport const GOVERNANCE = ' + JSON.stringify(out, null, 1) + ';\n');
console.log(`Wrote app/tests/governance-fixtures.js (${Object.keys(out).length} functions)`);
