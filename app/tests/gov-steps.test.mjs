// The rules by which the Board screens build a call (app/gov-steps.js), the same ones the iPhone app keeps
// (GovernanceScreens.arguments, GovernanceScreensTests.swift).
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { stepArgs, missing, doneWords, asked, slug } from '../gov-steps.js';

test('each answer goes where its field says, and the step keeps its own arguments', () => {
  const a = { args: { p_district: 'demo' }, fields: [{ name: 'title', arg: 'p_fields.title' }, { name: 'head', kind: 'yesno', arg: 'p_fields.about_head', as: 'bool' },
    { name: 'campus', kind: 'choice', arg: 'p_fields.campus' }, { name: 'when', kind: 'datetime', arg: 'p_at', as: 'iso' }, { name: 'n', arg: 'p_n', as: 'int' }] };
  const got = stepArgs(a, { title: ' Seat plan ', head: 'No', campus: '', when: '2027-01-05T17:00', n: '1,200' });
  assert.deepEqual(got.p_fields, { title: 'Seat plan', about_head: false, campus: null });
  assert.equal(got.p_district, 'demo'); assert.equal(got.p_n, 1200); assert.match(got.p_at, /^2027-01-0\dT\d\d:00:00\.000Z$/);
  assert.deepEqual(a.args, { p_district: 'demo' }, 'the step itself is not changed');
});
test('people and records marked Yes are listed, words or objects; a choice can be added too', () => {
  const a = { args: { p_items: [] }, fields: [{ name: 'a', as: 'flag', arg: 'p_items', item: { table: 'documents', id: '1' } }, { name: 'b', as: 'flag', arg: 'p_items', item: { table: 'documents', id: '2' } },
    { name: 'who', as: 'add', arg: 'p_people' }] };
  assert.deepEqual(stepArgs(a, { a: 'Yes', b: 'No', who: 'x1' }), { p_items: [{ table: 'documents', id: '1' }], p_people: ['x1'] });
  assert.deepEqual(stepArgs(a, { a: 'No', b: 'No', who: '' }), { p_items: [] });
});
test('a question that depends on another is asked, needed and sent only then', () => {
  const told = { name: 'told', label: 'The day', kind: 'date', required: true, arg: 'p_fields.told_on', blank: 'omit', when: { field: 'inf', is: 'Yes' } }, a = { fields: [told] };
  assert.equal(asked(told, { inf: 'No' }), false);
  assert.deepEqual(missing(a, { inf: 'Yes' }), ['The day']); assert.deepEqual(missing(a, { inf: 'No' }), []);
  assert.deepEqual(stepArgs(a, { inf: 'No', told: '2027-01-05' }), {});
});
test('a number that is not one is refused in words', () => {
  assert.throws(() => stepArgs({ fields: [{ name: 'n', label: 'Amount', as: 'number' }] }, { n: 'ten' }), /Amount: write a number\./);
  assert.throws(() => stepArgs({ fields: [{ name: 'n', label: 'Days', as: 'int' }] }, { n: '1.5' }), /whole number/);
});
test('what is said afterwards comes from the reply', () => {
  assert.equal(doneWords({ done: 'Filed as {case_no}. Follow it on this page.' }, { case_no: 'G-4' }), 'Filed as G-4. Follow it on this page.');
  assert.equal(doneWords({ done: 'Due {on}.' }, { on: '2027-01-05' }), 'Due Jan 5, 2027.');
  assert.equal(doneWords({}, {}), 'Done.');
  assert.equal(slug('Legal holds'), 'legal-holds');
});
