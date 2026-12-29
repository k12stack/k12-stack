// The district's walkthrough form on a visit (0833, app/elevate-walk.js).
import test from 'node:test';
import assert from 'node:assert/strict';
const { visitFormCard, answersOf } = await import('../elevate-walk.js');

const scale = { id: 'q1', ask: 'Students say "why"', kind: 'scale', answers: ['Not yet', 'Most'], codes: ['2.1'], required: true, answer: 'Most', words: 'A student asked <why>.' };
const words = { id: 'q2', ask: 'One thing', kind: 'words', answers: [], codes: [], required: false };
const visit = { id: 'v1', role: 'observer', status: 'Draft', dimensions: [{ code: '2.1', name: 'Dialogue' }], form: { id: 'w1', name: 'Ten minutes', questions: [scale, words] } };

test('what is sent: an answer that is one of the choices, and words that are not blank', () => {
  const page = { a_q1: 'Most', w_q1: '  Saw it.  ', a_q2: 'never sent', w_q2: '   ' };
  assert.deepEqual(answersOf([scale, words], k => page[k]), [{ question: 'q1', answer: 'Most', words: 'Saw it.' }, { question: 'q2', answer: null, words: null }]);
});
test('the observer fills in the form on a draft, with what was already answered', () => {
  const h = visitFormCard(visit);
  assert.match(h, /id="wans"/); assert.match(h, /<option selected>Most<\/option>/); assert.match(h, /2\.1 Dialogue/); assert.match(h, /&lt;why&gt;/);
  assert.match(h, /not a rating/);
});
test('a draft with no form offers the ones in use, and nothing when there are none', () => {
  assert.match(visitFormCard({ ...visit, form: null, forms: [{ id: 'w1', name: 'Ten minutes' }] }), /id="wform"/);
  assert.equal(visitFormCard({ ...visit, form: null, forms: [] }), '');
});
test('once shared it is only read, by the employee too', () => {
  for (const o of [{ ...visit, status: 'Shared' }, { ...visit, status: 'Shared', role: 'employee' }]) {
    const h = visitFormCard(o); assert.doesNotMatch(h, /<form/); assert.match(h, /A student asked &lt;why&gt;/);
  }
});
