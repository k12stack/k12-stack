// A file saved for another program (app/csv.js): headings, quotes, and nothing a spreadsheet would run.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { csvText } from '../csv.js';
import { district, stackOn } from '../ui.js';

test('a saved file keeps commas and quotes, and a formula stays text', () => {
  const t = csvText([['name', r => r.n], ['amount', r => r.a]], [{ n: 'Bayou, "Best" Builders', a: -5.25 }, { n: '=HYPERLINK("x")', a: null }, { n: '-cmd', a: 0 }]);
  assert.equal(t, 'name,amount\n"Bayou, ""Best"" Builders",-5.25\n"\'=HYPERLINK(""x"")",\n\'-cmd,0\n');
});

test('every stack counts as on until the district is known', () => {
  assert.equal(stackOn('work_orders'), true);
  district.apps = ['safety'];
  assert.equal(stackOn('work_orders'), false); assert.equal(stackOn('safety'), true);
  district.apps = null;
});
