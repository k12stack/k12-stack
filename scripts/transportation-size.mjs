// How long each Transportation screen's read takes at a given size of district, on made-up data (scripts/transportation-size.sql).
// Usage: node scripts/transportation-size.mjs <database with every migration> [buses] [riders] [--keep]
// The database is copied, never written to. The live service stops any read at 8 seconds; this allows 90 so a slow one still gets a time.
import { execFileSync } from 'node:child_process';
const [from, buses = '400', riders = '30000'] = process.argv.slice(2).filter(a => !a.startsWith('--'));
if (!from) { console.error('Usage: node scripts/transportation-size.mjs <database> [buses] [riders] [--keep]'); process.exit(1); }
const db = `k12_size_${process.pid}`;
const run = (d, args, input) => execFileSync('psql', ['-X', '-q', '-A', '-t', '-v', 'ON_ERROR_STOP=1', '-d', d, ...args], { input, encoding: 'utf8', maxBuffer: 1 << 29, stdio: ['pipe', 'pipe', 'pipe'] });
const DIR = '00000000-0000-0000-0000-0000000000d1';
const sc = "(select id from tr_scenarios limit 1)";
// Work a person starts, a campus or a route at a time. Each is timed on the same throwaway copy, before the reads, and its answer is printed.
const WORK = [
  ['Measure homes, a campus', 'tr_measure_homes((select campus from tr_riders order by id limit 1))'], ['Place homes, a campus', 'tr_place_homes((select campus from tr_riders order by id limit 1))'],
  ['Measure one rider again', 'tr_measure_homes((select campus from tr_riders order by id limit 1), (select id from tr_riders order by id limit 1), true)'], ['Write a turn by turn', "tr_write_directions((select id from tr_routes where name = 'Route 7'))"],
];
export const READS = [
  ['Overview', 'tr_overview()'], ['Riders', 'tr_riders()'], ['Riders, one campus', "tr_riders((select campus from tr_riders order by id limit 1))"], ['Stops and routes', 'tr_routes()'], ['One run', 'tr_run((select id from tr_runs order by id limit 1))'],
  ['Map', 'tr_map()'], ['Hazardous areas', 'tr_hazards()'], ['Live buses', 'tr_live()'], ['Drivers', 'tr_drivers()'], ['Coverage', 'tr_coverage()'], ['Fleet', 'tr_fleet()'],
  ['Scenarios', 'tr_scenarios()'], ['Open a scenario', `tr_scenario(${sc})`], ['Compare a scenario', `tr_scenario_compare(${sc})`], ['Road routing', `tr_routing(${sc})`],
  ['Publish check, a campus', `tr_publish_check(${sc}, (select campus from tr_scenario_runs order by id limit 1), null)`],
  ['Special transportation', 'tr_special()'], ['Incidents', 'tr_incidents()'], ['Route Services worksheet', 'tr_route_services()'], ['Operations worksheet', 'tr_operations()'], ['State reports', 'tr_reports()'], ['Records kept', 'tr_records_kept()'],
  ['Homes and distance', 'tr_homes()'], ['Homes to look at', 'tr_homes_to_look((select campus from tr_riders order by id limit 1))'], ['Turn by turn, all routes', 'tr_directions_list()'],
  ['Turn by turn, one route', "tr_directions((select id from tr_routes where name = 'Route 7'))"],
  ...(process.env.K12_SIZE_READS ? JSON.parse(process.env.K12_SIZE_READS) : []),
];
try {
  execFileSync('createdb', ['-T', from, db]);
  run(db, ['-f', 'core/tests/helpers.sql', '-f', 'core/tests/seed.sql', '-o', '/dev/null']);
  const n = run(db, ['-v', `buses=${buses}`, '-v', `riders=${riders}`, '-f', 'scripts/transportation-size.sql']).trim().split('\n').pop().split('|');
  console.log(`${buses} buses, ${riders} riders, ${n[0]} runs, ${n[1]} stops, ${n[2]} assignments`);
  for (const [name, call] of [...WORK, ...READS]) {
    const q = `select set_config('request.jwt.claims', '{"sub":"${DIR}"}', false) \\g /dev/null
select set_config('k12.sis_key', 'test-key-test-key-test-key-test-key-0001', false) \\g /dev/null
set statement_timeout = '90s';
\\timing on
select 'bytes ' || coalesce(length(x::text), 0) || ' ' || left(x::text, 150) from (select ${call} x) q;`;
    try {
      const out = run(db, [], q);
      const ms = [...out.matchAll(/Time: ([\d.]+) ms/g)].pop()[1], bytes = +out.match(/bytes (\d+)/)[1];
      console.log(`${name.padEnd(26)} ${(ms / 1000).toFixed(2).padStart(7)} s  ${(bytes / 1024).toFixed(0).padStart(7)} KB${bytes < 60 ? '  (no answer)' : ''}${WORK.some(w => w[0] === name) ? '  ' + out.match(/bytes \d+ (.*)/)[1] : ''}`);
    } catch (e) { console.log(`${name.padEnd(26)}  ${String(e.stderr).trim().split('\n').pop().slice(0, 140)}`); }
  }
} finally {
  if (process.argv.includes('--keep')) console.log(`kept as ${db}`); else execFileSync('dropdb', ['--if-exists', db]);
}
