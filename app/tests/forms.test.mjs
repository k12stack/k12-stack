// Forms (0376): the questions as they are drawn for staff and families, and each staff screen drawn from a recorded answer.
import test, { after } from 'node:test';
import assert from 'node:assert/strict';
import { FORMS } from './forms-fixtures.js';
import { questions, showing, missing } from '../form-fill.js';

const esc = v => String(v ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

test('a question shows only after the answer it depends on, and one under a hidden question stays hidden', () => {
  const s = [{ questions: [{ id: 'a', kind: 'yesno', label: 'A', required: true }, { id: 'b', kind: 'choice', label: 'B', required: true, choices: ['x', 'y'], show_if: { q: 'a', is: 'Yes' } }, { id: 'c', kind: 'short', label: 'C', show_if: { q: 'b', is: 'x' } }] }];
  assert.deepEqual([...showing(s, {})], ['a']);
  assert.deepEqual([...showing(s, { a: 'Yes', b: 'x' })], ['a', 'b', 'c']);
  assert.deepEqual([...showing(s, { a: 'No', b: 'x' })], ['a'], 'an answer left behind in a hidden question opens nothing');
  assert.equal(missing(s, { a: 'Yes' }), 'Answer "B".'); assert.equal(missing(s, { a: 'No' }), null);
});

test('what a department types is shown as words, never read as a page', () => {
  const html = questions([{ title: '<b>T</b>', questions: [{ id: 'a', kind: 'choice', label: '<img src=x>', choices: ['<i>1</i>', '2'], help: '<u>h</u>' }] }], esc);
  assert.doesNotMatch(html, /<img|<i>|<u>|<b>T/); assert.match(html, /<legend>&lt;img/);
});

// Each screen, drawn into a stand-in page
const page = { innerHTML: '', querySelector: () => null, querySelectorAll: () => [], contains: () => false }, clicks = {};
globalThis.document = { querySelector: s => s === '#main' ? page : null, addEventListener() {}, getElementById: () => null, createElement: () => ({}), head: { append() {}, appendChild() {} },
  querySelectorAll: s => ['#new', '#edit'].includes(s) ? [{ addEventListener: (ev, fn) => { clicks[s] = fn; } }] : [] };
globalThis.location = { hash: '#/campus/forms' };
globalThis.fetch = async url => { const fn = String(url).split('/').pop().split('?')[0]; return new Response(JSON.stringify(FORMS[fn] ?? {}), { status: 200, headers: { 'content-type': 'application/json' } }); };
delete globalThis.BroadcastChannel;   // the client would keep one open
globalThis.window = { K12_CONFIG: { supabaseUrl: 'http://forms.test', supabaseKey: 'k' }, fetch: globalThis.fetch, addEventListener() {}, removeEventListener() {}, location: { href: 'http://forms.test/' } };
const { formsPage } = await import('../forms.js'), { sb } = await import('../ui.js');
after(() => sb.auth.stopAutoRefresh());   // or the client's timer keeps the test running
const at = async q => { location.hash = '#/campus/forms' + q; page.innerHTML = ''; await formsPage(); return page.innerHTML; };

test('the first screen puts what waits first', async () => {
  const h = await at('');
  assert.match(h, /Approve an answer: Classroom equipment request/); assert.match(h, /Asks for private facts/); assert.match(h, /id="new"/);
  assert.ok(h.indexOf('Waiting for you') < h.indexOf('For you to fill in'));
  assert.doesNotMatch(h, /undefined|NaN|\[object/);
});
test('who answered: counts open their students, no answer is written out, and nothing downloads', async () => {
  const h = await at('?r=f7600000-0000-0000-0000-000000000001');
  assert.match(h, /s=No%20answer/); assert.match(h, /changed since/); assert.doesNotMatch(h, /inhaler|data-tdl|undefined|NaN/i);
  assert.match(h, /aria-label="Enter a paper answer for /);
});
test('one answer, a form to fill in, and a version to approve', async () => {
  const a = await at('?a=x'); assert.match(a, /Document camera/); assert.match(a, /id="dec"/); assert.doesNotMatch(a, /undefined|NaN/);
  const f = await at('?f=x'); assert.match(f, /After you send it: your supervisor, then the head of the department that sent the form\./); assert.match(f, /data-ask="other"/); assert.doesNotMatch(f, /undefined|NaN/);
  const v = await at('?v=x'); assert.match(v, /Private: health/); assert.match(v, /Shows only when/); assert.match(v, /I read the 2 questions about private facts/); assert.doesNotMatch(v, /undefined|NaN/);
});
test('making a form starts with one question, and every field has its words', async () => {
  await at(''); await clicks['#new']({ preventDefault() {} }); await new Promise(r => setTimeout(r, 50));
  const h = page.innerHTML;
  assert.match(h, /name="s0q0l"/); assert.match(h, /Which staff/); assert.match(h, /never collects a Social Security number/); assert.doesNotMatch(h, /undefined|NaN|\[object/);
});
test('the family portal asks for one child at a time, and shows a parent only their own answer', async () => {
  const { formsCard } = await import('../family-forms.js'), box = { innerHTML: '', querySelectorAll: () => [], querySelector: () => null };
  const mine = structuredClone(FORMS.my_family_forms); mine.forms.push({ ...mine.forms[0], open: false, last: { id: 'a', at: '2026-12-20T15:00:00Z', says: true, status: 'Received' } });
  await formsCard(box, { rpc: async () => mine, esc, day: d => String(d).slice(0, 10), pill: t => t, toast() {} });
  assert.match(box.innerHTML, /for Mia/); assert.match(box.innerHTML, /My student may go on this trip/); assert.match(box.innerHTML, /Take back your yes/); assert.match(box.innerHTML, /not a signature/); assert.doesNotMatch(box.innerHTML, /undefined|NaN/);
  box.innerHTML = 'same'; await formsCard(box, { rpc: async () => ({ allowed: true, forms: [] }), esc }); assert.equal(box.innerHTML, 'same', 'nothing is drawn when no form was sent');
});
