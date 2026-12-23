// An improvement plan on paper and as a sheet (0523): what a person takes to the Board, the website or another program.
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { planPage, planRows, moneyRows, resultRows } from '../plan-print.js';
import { cell, csv } from '../sheet.js';
const spec = JSON.parse(readFileSync(new URL('../../templates/import-spec.json', import.meta.url), 'utf8'));
const cols = k => spec.find(x => x.kind === k).columns.map(c => c.name);

const plan = { title: 'Riverbend campus improvement plan, 2026-27', kind: 'Campus', unit_name: 'Riverbend Elementary', school_year: '2026-27', status: 'Draft', version: 1,
  needs: [{ category: 'Student achievement', kind: 'Need', statement: 'Two in five read at Meets', data_source: 'STAAR <Reading>' }],
  goals: [{ title: 'Every student reads', objectives: [{ statement: 'Raise reading from 41 to 50', baseline: 41, target: 50, unit: '%', due_on: '2027-05-28', strategies: [
    { description: 'A small group block', owner_name: 'Pat Moss', planned: 18500, funding: [{ source: 'Title I, Part A', planned: 18500, fiscal_year: 2027 }] }, { description: 'Train every teacher' }] }] },
    { title: 'A goal with nothing under it yet' }] };

test('a printed draft says it is not approved, and an approved plan says when and carries its fingerprint', () => {
  assert.match(planPage(plan), /class="draft">Draft\. This plan is not approved\./);
  const done = planPage({ ...plan, status: 'Approved', approved_at: '2026-10-01T15:00:00Z', sha256: 'abc123' });
  assert.match(done, /Approved on Oct 1, 2026\. Version 1\./);
  assert.match(done, /Fingerprint of the approved plan: abc123/);
  assert.doesNotMatch(done, /not approved/);
  assert.match(done, /STAAR &lt;Reading&gt;/, 'and nothing typed into a plan runs as code');
});
test('the sheet has a row for each strategy, and a goal with none is still on it', () => {
  const rows = planRows(plan);
  assert.equal(rows.length, 4);
  assert.deepEqual(rows[1].slice(0, 4), ['2026-27', 'Riverbend Elementary', 'Every student reads', 'Raise reading from 41 to 50']);
  assert.equal(rows[3][2], 'A goal with nothing under it yet');
});
test('Results we need is the Results for the plan sheet, ready to fill in', () => {
  const rows = resultRows([{ school_year: '2026-27', unit_name: 'Riverbend Elementary', statement: 'Raise reading from 41 to 50' }]);
  assert.deepEqual(rows[0], cols('planning_results'));
  assert.equal(rows[1].length, rows[0].length);
});
test('planned money leaves with its account as it was kept', () => {
  assert.equal(moneyRows([{ plan_title: 'P', source: 'General Fund', planned: 5, note: 'Account 199-11, as typed, not checked' }])[1].at(-1), 'Account 199-11, as typed, not checked');
});
test('a cell can not start a formula, and a negative number stays a number', () => {
  assert.equal(cell('=SUM(A1)'), "'=SUM(A1)"); assert.equal(cell('@x'), "'@x"); assert.equal(cell(-5), '-5'); assert.equal(cell('-x'), "'-x");
  assert.equal(csv([['a', 'b, "c"']]), '\ufeffa,"b, ""c"""\n');
});
