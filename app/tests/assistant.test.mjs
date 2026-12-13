// The assistant bar's "how many" answers (app/me/assistant.js; work order 2026-12-10, phase 6). The answer is a number
// a stack already publishes for the person (my_measures, Core 0209). These tests are about finding the right one.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { asksCount, measuresFor } from '../me/assistant.js';

const items = [
  { id: 'facilities.work:open', label: 'Open work orders', value: '37', group: 'Work orders', link: '#/work_orders/work-orders' },
  { id: 'facilities.work:past', label: 'Past deadline', value: '4', group: 'Work orders', link: '#/work_orders/work-orders' },
  { id: 'facilities.work:urgent', label: 'Emergency and high priority', value: '6', group: 'Work orders', link: '#/work_orders/work-orders' },
  { id: 'people.hr:open', label: 'Open positions', value: '12', group: 'Human Resource', link: '#/hiring/positions' }];
const found = q => measuresFor(items, q).map(x => x.id);

test('a count question is told apart from a request', () => {
  for (const q of ['How many work orders are open?', 'how much is left', 'What is my number of open positions', "what's the count of late ones"]) assert.ok(asksCount(q), q);
  for (const q of ["it's cold in here", 'I need to order markers', 'show my dashboard', 'request time off Friday']) assert.ok(!asksCount(q), q);
});

test('the measure is the one whose own words the question uses', () => {
  assert.deepEqual(found('how many open work orders do I have'), ['facilities.work:open']);
  assert.deepEqual(found('How many are past deadline?'), ['facilities.work:past']);
  assert.deepEqual(found('how many emergency work orders'), ['facilities.work:urgent'], 'the group\'s name does not outvote the measure\'s own word');
  assert.deepEqual(found('how many positions are open'), ['people.hr:open']);
});

test('a question that fits several measures gets them all, at most three, and one that fits none gets none', () => {
  assert.deepEqual(found('how many work orders'), ['facilities.work:open', 'facilities.work:past', 'facilities.work:urgent']);
  assert.deepEqual(found('how many buses are late'), []);
  assert.deepEqual(found('how many'), []);
  assert.deepEqual(measuresFor(items, 'open work orders'), [], 'not a count question');
  assert.deepEqual(measuresFor(null, 'how many open work orders'), []);
});

test('the bar repeats the published number and computes none', () => {
  const a = readFileSync(new URL('../me/assistant.js', import.meta.url), 'utf8');
  const body = a.slice(a.indexOf('async function count(t)'), a.indexOf('async function handle(text)'));
  assert.match(body, /rpc\('my_measures'\)/, 'the number comes from my_measures()');
  assert.match(body, /esc\(x\.value\)/, 'and is shown as published');
  assert.doesNotMatch(body, /Number\(|parseInt|parseFloat|\+ ?x\.value|reduce\(/, 'nothing is added up in the App');
  assert.match(a, /if \(!flow && asksCount\(t\) && await count\(t\)\) return;/, 'a count question never starts or sends a request');
});
