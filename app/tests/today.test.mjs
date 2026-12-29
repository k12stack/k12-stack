// Today is the district's day (0611). In the evening in Texas it is already tomorrow in London, which is what toISOString gives.
import test from 'node:test';
import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const app = fileURLToPath(new URL('..', import.meta.url));
const at = (zone, iso, district = 'America/Chicago') => execFileSync(process.execPath, ['--input-type=module', '-e',
  `const R = Date; globalThis.Date = class extends R { constructor(...a) { super(...(a.length ? a : ['${iso}'])); } };
   const { todayIso, zone: z } = await import('file://${app}today.js'); z.tz = '${district}'; console.log(todayIso(), todayIso(1), todayIso(-31));`], { env: { ...process.env, TZ: zone }, encoding: 'utf8' }).trim();

test('7:30 PM on December 31 in Texas is still December 31', () => {
  assert.equal(at('America/Chicago', '2027-01-01T01:30:00Z'), '2026-12-31 2027-01-01 2026-11-30');
  assert.equal(at('America/Denver', '2027-01-01T06:30:00Z', 'America/Denver'), '2026-12-31 2027-01-01 2026-11-30', 'a district on Mountain time');
  assert.equal(at('Asia/Tokyo', '2027-01-01T01:30:00Z'), '2026-12-31 2027-01-01 2026-11-30', 'wherever the reader is, the district\'s day');
});
test('no screen asks London for today', () => {
  const files = readdirSync(app, { recursive: true }).filter(f => f.endsWith('.js') && !/^(vendor|tests|node_modules)/.test(f));
  assert.deepEqual(files.filter(f => /new Date\(\)\.toISOString\(\)\.slice\(0, ?10\)|new Date\(Date\.now\(\)[^)]*\)\.toISOString\(\)\.slice\(0, ?10\)/.test(readFileSync(app + f, 'utf8'))), []);
});

test('every time is the district\'s, wherever the reader is (live audit, Dec 24: a 6 PM booking read 12:00 AM)', async () => {
  const { districtTime, districtIso, nowBox, zone } = await import('../today.js');
  assert.equal(districtTime('2027-01-11', '18:00'), '2027-01-12T00:00:00.000Z'); assert.equal(districtTime('2027-07-04', '09:30'), '2027-07-04T14:30:00.000Z', 'summer time');
  assert.equal(districtTime('2027-03-14', '12:00'), '2027-03-14T17:00:00.000Z', 'the day the clocks change'); assert.equal(districtIso('2027-01-11T18:00'), '2027-01-12T00:00:00.000Z'); assert.equal(districtIso('2027-01-12T00:00:00Z'), '2027-01-12T00:00:00.000Z');
  assert.match(nowBox(), /^\d{4}-\d\d-\d\dT\d\d:\d\d$/);
  zone.tz = 'America/Denver'; assert.equal(districtTime('2027-01-11', '18:00'), '2027-01-12T01:00:00.000Z'); zone.tz = 'America/Chicago';
});

test('a range covers every district day it touches, from the day asked for on', async () => {
  const { daysOf } = await import('../today.js');
  // Dec 24 through Jan 4 in Central time, already running on Dec 30 (0783: a running blackout left the calendar)
  assert.deepEqual(daysOf('2026-12-24T06:00:00Z', '2027-01-05T06:00:00Z', '2027-01-02'), ['2027-01-02', '2027-01-03', '2027-01-04']);
  assert.equal(daysOf('2026-12-24T06:00:00Z', '2027-01-05T06:00:00Z').length, 12);
  assert.deepEqual(daysOf('2026-03-07T06:00:00Z', '2026-03-10T05:00:00Z'), ['2026-03-07', '2026-03-08', '2026-03-09'], 'the clock change does not drop a day');
  assert.deepEqual(daysOf('2026-12-01T06:00:00Z', '2026-12-02T06:00:00Z', '2026-12-05'), []);
});
