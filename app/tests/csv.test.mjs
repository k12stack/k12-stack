// A file saved for another program (app/csv.js): headings, quotes, and nothing a spreadsheet would run.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { csvText } from '../csv.js';
import { district, stackOn } from '../ui.js';

test('a saved file keeps commas and quotes, and a formula stays text', () => {
  const t = csvText(['name', 'amount'], [['Bayou, "Best" Builders', -5.25], ['=HYPERLINK("x")', null], ['-cmd', 0]]);
  assert.equal(t, '\uFEFF"name","amount"\r\n"Bayou, ""Best"" Builders","-5.25"\r\n"\'=HYPERLINK(""x"")",""\r\n"\'-cmd","0"\r\n');
});

test('every stack counts as on until the district is known', () => {
  assert.equal(stackOn('work_orders'), true);
  district.apps = ['safety'];
  assert.equal(stackOn('work_orders'), false); assert.equal(stackOn('safety'), true);
  district.apps = null;
});
