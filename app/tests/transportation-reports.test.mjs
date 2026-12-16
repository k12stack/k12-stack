// State reports and cost (app/transportation-reports.js), Transportation phase 10 (0247). What is tested is what each says and
// gathers from an answer of the server; the screen and its dialogs run only in a browser.
// The answers are made up here in the shape the server sends (stacks/transportation/tests/reports.test.sql checks the server).
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { statePill, perText, dueText, routeFields, routeFrom, countFields, waiverFields, passFields, passFrom, milesFields, vehicleFields,
  dateFields, filedFields, eligText, countsHtml, rpcsFor, SERVICES, CATEGORIES, REPORTS, TABS } from '../transportation-reports.js';
import MANIFEST from '../../stacks/manifest.js';

const src = readFileSync(new URL('../transportation-reports.js', import.meta.url), 'utf8');
const page = readFileSync(new URL('../pages/transportation.js', import.meta.url), 'utf8');

test('how sure a figure is reads as the server says it, and a suggestion asks to be checked', () => {
  assert.match(statePill('Confirmed'), /pill ok.*Confirmed/);
  assert.match(statePill('Filed'), /pill ok.*Filed/);
  assert.match(statePill('Suggested'), /pill warn.*Suggested, check/);
  assert.match(statePill('Pause and confirm'), /pill warn.*Pause and confirm/);
  assert.match(statePill(undefined), /Pause and confirm/);
  assert.doesNotMatch(statePill('Worked out'), /ok/);
});

test('a cost per mile or rider is a figure, or says there is none yet', () => {
  assert.equal(perText(0.25, 'mile'), '$0.25 per mile');
  assert.equal(perText(null, 'rider'), 'No cost per rider yet');
});

test('a due date says what the handbook says until a person confirms it, then the date, then that it was filed', () => {
  assert.equal(dueText({ state: 'Pause and confirm', due: 'August 1' }), "The handbook says August 1. Confirm this year's date.");
  assert.match(dueText({ state: 'Confirmed', due_on: '2027-07-30', remind_days: 30 }), /^Due Jul 30, 2027\. On the to-do list from 30 days before\.$/);
  assert.equal(dueText({ state: 'Filed', filed_on: '2027-07-20', filed_by: 'Rui Ortega' }), 'Filed Jul 20, 2027 by Rui Ortega');
});

test('a route asks its service and daily miles, and sends an empty answer as not said', () => {
  const f = routeFields({ service: 'Special', daily_miles: 42.5 });
  assert.deepEqual(f.map(x => x.name), ['service', 'daily_miles']);
  assert.deepEqual(f[0].options, SERVICES); assert.equal(f[0].value, 'Special'); assert.equal(f[1].value, 42.5);
  assert.deepEqual(routeFrom('r1', { service: '', daily_miles: '' }), { p_route: 'r1', p_service: null, p_daily_miles: null });
  assert.deepEqual(routeFrom('r1', { service: 'Regular', daily_miles: '31.2' }), { p_route: 'r1', p_service: 'Regular', p_daily_miles: 31.2 });
});

test('the entry forms ask what the server needs', () => {
  assert.deepEqual(countFields().map(x => x.name), ['counted_on', 'riders']);
  assert.deepEqual(waiverFields().map(x => x.name), ['day', 'kind', 'approval']);
  assert.deepEqual(passFields().map(x => x.name), ['month', 'passes', 'cost_each']);
  assert.deepEqual(passFrom({ month: '2026-10', passes: '20', cost_each: '21' }), { p_month: '2026-10-01', p_passes: 20, p_cost_each: 21 });
  assert.deepEqual(milesFields().map(x => x.name), ['group', 'miles', 'method']);
  const v = vehicleFields({ category: 'Type C', category_state: 'Suggested', program: null });
  assert.deepEqual(v[0].options, CATEGORIES); assert.equal(v[0].value, 'Type C'); assert.equal(v[1].value, '');
  const d = dateFields('Operations Report');
  assert.deepEqual(d.map(x => x.name), ['report', 'due_on', 'basis', 'remind_days']);
  assert.deepEqual(d[0].options, REPORTS); assert.equal(d[0].value, 'Operations Report'); assert.equal(d[3].value, 30);
  assert.equal(filedFields('2027-07-20')[0].value, '2027-07-20');
});

test('the screen never files, and never says a district or a rider meets a rule', () => {
  assert.doesNotMatch(src, /tr_submit|upload|fetch\(/);
  const words = src.replace(/^\s*\/\/.*$/gm, '').replace(/eligibility|Eligibility/g, '');
  assert.doesNotMatch(words, /\b(compliant|eligible|approved for funding|safe)\b/i);
  assert.match(src, /The system does not file/);
  assert.match(src, /Check before using/);
});

test('State reports is on the Transportation menu and the page opens it', () => {
  const t = MANIFEST.stacks.find(s => s.id === 'transportation');
  assert.ok(t.modules.includes('State reports'));
  assert.ok(t.menus.default.indexOf('State reports') === t.menus.default.indexOf('Incidents') + 1);
  assert.match(page, /'State reports'\(\) \{ return R\.screen\(soft, NOT_YOURS\); \}/);
  assert.deepEqual(TABS, ['Route services', 'Operations', 'Due dates']);
});

test('the riders on a route are counted by what a person confirmed, and none is called not eligible', () => {
  const t = eligText({ confirmed: 4, other: 2, waiting: 3 });
  assert.equal(t, 'Eligibility: 4 confirmed for two or more miles or a hazardous area, 2 confirmed in another category, 3 not confirmed yet.');
  assert.doesNotMatch(t, /not eligible|not assessed/);
});

test('official counts show on the worksheet without names, and only someone who keeps the reports can remove one', () => {
  const counts = [{ id: 'c1', counted_on: '2026-10-01', riders: 41 }];
  assert.match(countsHtml(counts, true), /data-rcdel="c1"/);
  assert.doesNotMatch(countsHtml(counts, false), /data-rcdel|Remove/);
  assert.match(countsHtml(counts, false), /41/);
  assert.match(src, /data-rcounts=/);
});

test('a confirmed date can be corrected, and the form starts from what was confirmed', () => {
  const d = dateFields('Operations Report', { due_on: '2027-07-30', basis: 'Handbook section 4.3', remind_days: 21 });
  assert.equal(d[1].value, '2027-07-30'); assert.equal(d[2].value, 'Handbook section 4.3'); assert.equal(d[3].value, 21);
  assert.match(src, /data-rchg=/);
  assert.match(src, /p_id: /);
});

test('the screen asks only for the open tab, and the due dates every time', () => {
  assert.deepEqual(rpcsFor('Route services'), ['tr_route_services', 'tr_reports']);
  assert.deepEqual(rpcsFor('Operations'), ['tr_operations', 'tr_reports']);
  assert.deepEqual(rpcsFor('Due dates'), ['tr_reports']);
});
