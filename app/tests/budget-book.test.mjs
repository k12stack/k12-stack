// The budget as a book, a spreadsheet and the Board's one page (0841).
import test from 'node:test';
import assert from 'node:assert/strict';
import { bookPage, bookBody, parts, sheets, picturePage, fileName, standing } from '../budget-book.js';
import { bookBytes } from '../sheet.js';

const b = { district: 'Sample <ISD>', kind: 'Proposed', fiscal_year: 2028, starts: '2027-07-01', ends: '2028-06-30', opening: 'Class sizes stay.\n\nThank you.', changes: null, money_in: 1000, money_out: 1200, last_in: 900, last_out: 1200, past_year: 2026,
  revenue: [{ name: 'State money', next: 1000, last: 900 }], functions: [{ code: '11', name: 'Instruction', next: 900, last: 1200, past: 1100 }, { code: '51', name: 'Maintenance', next: 300, last: 0, past: null }],
  objects: [{ name: 'Supplies', next: 1200, last: 1200 }], funds: [{ code: '199', name: 'General Fund', in: 1000, out: 1200, last_out: 1200 }], places: [{ code: '101', name: '=Riverbend', next: 1200, last: 1200 }], staff: [{ code: '11', name: 'Instruction', filled: 12, vacant: 2, new: 1, fte: 14.5 }] };

test('the book has a contents list, says it is not adopted, and compares every part with the year before', () => {
  const h = bookPage(b);
  assert.match(h, /class="draft">This is the proposed budget\. The Board has not adopted it\./);
  assert.match(h, /Sample &lt;ISD&gt;/);
  for (const [id, title] of parts(b)) { assert.ok(h.includes(`href="#${id}"`) && h.includes(`<h2>${title}</h2>`), title); }
  assert.match(h, /Spent, FY 2026[\s\S]*Budget, FY 2027[\s\S]*Budget, FY 2028/);
  assert.match(h, /Down 25%/); assert.match(h, /\$200<\/b><span>more going out than coming in/); assert.match(h, /<td class="n">New<\/td>/);
  assert.match(standing({ kind: 'Adopted', adopted_on: '2027-06-18', board_action: 'item 9' }), /adopted this budget on Jun 18, 2027 \(item 9\)/);
});
test('a part with nothing in it is left out, and missing revenue is said', () => {
  const h = bookBody({ ...b, opening: null, money_in: 0, revenue: [], staff: [] });
  assert.doesNotMatch(h, /From the district|Where the money comes from|Positions/);
  assert.match(h, /Revenue has not been entered/);
});
test('the spreadsheet is a real workbook: numbers are numbers, and words that look like a formula stay words', async () => {
  const X = await import('../vendor/xlsx-0.18.5.mjs');
  const wb = X.read(await bookBytes(sheets(b, [['INST', 'Supplies', '199', '11', '6399', '101', 100, 100, 150, null, null, 100.5]])), { type: 'array' });
  assert.deepEqual(wb.SheetNames, ['Summary', 'Where it comes from', 'By function', 'By kind of cost', 'Campuses and departments', 'Funds', 'Positions', 'Every line']);
  assert.equal(wb.Sheets['By function'].C2.v, 900); assert.equal(wb.Sheets['By function'].C2.t, 'n');
  assert.equal(wb.Sheets['Every line'].L2.v, 100.5); assert.equal(wb.Sheets['Every line'].J2, undefined);
  const cell = wb.Sheets['Campuses and departments'].B2; assert.equal(cell.v, '=Riverbend'); assert.equal(cell.t, 's'); assert.equal(cell.f, undefined);
  assert.equal(fileName(b), 'sample-isd-budget-2028-proposed.xlsx');
});
test('the Board page fits what was spent, what is used and the cash on one page', () => {
  const h = picturePage({ district: 'Sample ISD', month: '2026-11-01', through: '2026-11-30', fiscal_year: 2027, year_share: 42, spent: 400, budget: 1000, held: 50, left: 550, came_in: 10, spent_last_year: null,
    months: [{ month: '2026-07-01', spent: 0 }, { month: '2026-08-01', spent: 400 }], functions: [{ code: '11', name: 'Instruction', budget: 1000, used: 45 }, { code: '51', name: 'Maintenance', budget: 0, used: null }], cash: [{ name: 'Operating', balance: 99 }] });
  assert.match(h, /November 2026/); assert.match(h, /spent, 40% of the budget/); assert.match(h, /42 percent of the year is over/); assert.match(h, /45% of \$1,000/); assert.match(h, /No budget of/); assert.doesNotMatch(h, /last year/);
});
