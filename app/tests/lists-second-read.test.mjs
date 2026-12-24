// What a second reader found in the lists and the journal's paste box (0614). The browser's part; the server's is in
// stacks/finance/tests/lists_second_read.test.sql.
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fiscal, fiscalYear, fiscalStart, fiscalEnd } from '../today.js';

const src = f => readFileSync(new URL(`../${f}`, import.meta.url), 'utf8');
// journal-editor.js reaches for the page when it loads, so its one pure function is read out of it
const body = src('journal-editor.js'), from = body.indexOf('const num ='), to = body.indexOf('/** start: { id, date');
const parsePaste = new Function(body.slice(from, to).replace('export function', 'function') + '; return parsePaste;')();
const line = (account, debit, credit, memo = '') => ({ account, debit, credit, memo });

test('pasted lines: account, amount, memo, whatever the memo holds', () => {
  assert.deepEqual(parsePaste('CUST, -500.00,'), [line('CUST', '', 500)]);
  assert.deepEqual(parsePaste('SUP, 500.00, 10425'), [line('SUP', 500, '', '10425')]);
  assert.deepEqual(parsePaste('SUP\t500.00\t10425\nCUST\t-500.00\t'), [line('SUP', 500, '', '10425'), line('CUST', '', 500)]);
});
test('pasted lines: account, debit, credit, memo', () => {
  assert.deepEqual(parsePaste('SUP,"1,250.00",,supplies\nCUST,,"1,250.00",supplies'), [line('SUP', 1250, '', 'supplies'), line('CUST', '', 1250, 'supplies')]);
  assert.deepEqual(parsePaste('Account\tDebit\tCredit\tMemo\nSUP\t$75.00\t\tPaper, white\nCUST\t0.00\t75.00\t'), [line('SUP', 75, '', 'Paper, white'), line('CUST', '', 75)]);
  assert.deepEqual(parsePaste('Account,Amount,Memo\nSUP,75,12\nCUST,(75),'), [line('SUP', 75, '', '12'), line('CUST', '', 75)]);
});
test('a saved list keeps the filters that were on when it was saved', () => {
  assert.match(src('report-list.js'), /p_spec: \{ \.\.\.spec, filters: whole\(\) \}/);
  assert.match(src('report-list.js'), /const whole = \(\) => \[\.\.\.\(o\.base \|\| \[\]\), \.\.\.\(o\.show\?/);
});
test('what one person read is not kept for the next', () => {
  assert.match(src('report-list.js'), /if \(knownBy !== district\.who\)/); assert.match(src('pages/money-reports.js'), /if \(whose !== district\.who\)/);
});
test('ready reports: released pay only, and a year said in words', () => {
  const p = src('pages/money-reports.js'); assert.match(p, /f\('status', 'is', 'Released'\), f\('pay_date'/); assert.doesNotMatch(p, /'now'/);
  assert.match(src('account-card.js'), /k: 'status', op: 'one_of', v: \['Posted', 'Reversed'\]/);
});
test('the fiscal year is the district\'s own', () => {
  assert.deepEqual([fiscalYear('2026-06-30'), fiscalYear('2026-07-01'), fiscalStart(2027), fiscalEnd(2027)], [2026, 2027, '2026-07-01', '2027-06-30']);
  fiscal.month = 9;
  assert.deepEqual([fiscalYear('2026-08-31'), fiscalYear('2026-09-01'), fiscalStart(2027), fiscalEnd(2027)], [2026, 2027, '2026-09-01', '2027-08-31']);
  fiscal.month = 7;
});
