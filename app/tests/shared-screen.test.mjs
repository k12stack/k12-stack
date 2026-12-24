// Screens the server describes once for the website and the phone (0450): the steps are built the same way in both, and
// the three lists of them (the migrations, the website's menu, the phone) are the same list.
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { buildArgs, missing, fill, asked, once } from '../screen-forms.js';
import { chart } from '../screen-chart.js';
import manifest from '../../stacks/manifest.js';
import { SCREENS } from './shared-screen-fixtures.js';

const root = new URL('../../', import.meta.url), read = p => readFileSync(new URL(p, root), 'utf8');
const sql = readdirSync(new URL('supabase/migrations/', root)).filter(f => f.endsWith('.sql')).sort().map(f => read('supabase/migrations/' + f)).join('\n');
const described = [...new Set([...sql.matchAll(/_register_provider\('screen', '[^']+', '[^']+', '[^']+', '((?:[^']|'')+)'\)/g)].map(m => m[1].replace(/''/g, "'")))].sort();

test('an answer goes where its field says, as the kind it says', () => {
  const a = { args: { p_plan: 'FP-1', p_fields: { keep: 1 } }, fields: [
    { name: 'n', label: 'Amount', as: 'number', arg: 'p_fields.amount' }, { name: 'i', label: 'Years', as: 'int' }, { name: 'l', as: 'list', arg: 'p_list' }, { name: 'b', as: 'bool' },
    { name: 'f', as: 'flag', arg: 'p_flags', item: 'late' }, { name: 'p', as: 'push', arg: 'p_votes', item: { who: 'A' }, key: 'vote' }, { name: 'pair', as: 'pair', arg: 'p_a, p_b' }, { name: 'gone', blank: 'omit' }, { name: 'none' }, { name: 'empty', blank: 'empty' }] };
  assert.deepEqual(buildArgs(a, { n: '$1,250.50', i: '5', l: 'a, b\nc', b: 'Yes', f: 'yes', p: 'For', pair: 'x|y' }),
    { p_plan: 'FP-1', p_fields: { keep: 1, amount: 1250.5 }, i: 5, p_list: ['a', 'b', 'c'], b: true, p_flags: ['late'], p_votes: [{ who: 'A', vote: 'For' }], p_a: 'x', p_b: 'y', none: null, empty: '' });
  assert.deepEqual(a.args, { p_plan: 'FP-1', p_fields: { keep: 1 } }, 'the step itself is not changed');
  assert.throws(() => buildArgs({ fields: [{ name: 'i', label: 'Years', as: 'int' }] }, { i: '2.5' }), /Years: write a whole number/);
});

test('a field that is not asked is not needed and is not sent', () => {
  const fields = [{ name: 'kind', label: 'Kind', required: true }, { name: 'why', label: 'Why', required: true, when: { field: 'kind', is: 'Other' } }];
  assert.deepEqual(missing(fields, { kind: 'A' }), []);
  assert.deepEqual(missing(fields, { kind: 'Other' }), ['Why']);
  assert.equal(asked(fields[1], { kind: 'A' }), false);
  assert.equal(buildArgs({ fields }, { kind: 'A', why: 'left over' }).why, null);
});

test('what is said after a step comes from the server and the answers', () => {
  assert.equal(fill('{say}', { say: 'Raise: 3%.' }), 'Raise: 3%.');
  assert.equal(fill('Sent to {=who}.', {}, { who: '7' }, [{ name: 'who', options: [{ value: '7', label: 'Alvarez Builders' }] }]), 'Sent to Alvarez Builders.');
});

test('every described screen is on the website\'s menu and drawn by its page', async () => {
  assert.ok(described.length >= 4);
  const pages = readdirSync(new URL('app/pages/', root)).map(f => read('app/pages/' + f)).join('\n');
  for (const k of described) {
    const [stack, screen] = k.split('/'), s = manifest.stacks.find(x => x.id === stack);
    assert.ok(Object.values(s.menus).flat().includes(screen), `${k} is on the menu`);
    assert.ok(pages.includes(`sharedPage('${stack}', '${screen}'`), `${k} has its page`);
  }
});

test('the phone draws the same screens, and may take every step they describe but the money ones', () => {
  const swift = read('ios/Packages/K12StackCore/Sources/K12StackCore/GovernanceScreens.swift'), block = swift.match(/static let shared: \[String: \[String\]\] = \[([\s\S]*?)\n    \]/)[1];
  const phone = [...block.matchAll(/"([a-z_]+)": \[([^\]]+)\]/g)].flatMap(m => [...m[2].matchAll(/"([^"]+)"/g)].map(x => `${m[1]}/${x[1]}`)).sort();
  assert.deepEqual(phone, described);
  const calls = swift.match(/static let calls: Set<ServerCall> = \[([\s\S]*?)\n    \]/)[1], steps = (j, out = new Set()) => { if (Array.isArray(j)) j.forEach(x => steps(x, out)); else if (j && typeof j === 'object') { if (j.call && j.fields) out.add(j.call); Object.values(j).forEach(x => steps(x, out)); } return out; };
  for (const [k, j] of Object.entries(SCREENS)) for (const c of steps(j)) {
    if (k.startsWith('business_office/') || c === 'apply_pay_plan') assert.ok(!calls.includes(`.${c},`), `${c} stays on the website`);
    else assert.ok(calls.includes(`.${c},`), `${k}: the phone may call ${c}`);
  }
});

test('the recorded answers cover every screen', () => assert.deepEqual(Object.keys(SCREENS).filter(k => !k.endsWith('#')).sort(), described));

test('work over time is drawn between its first and last day, with the day it was first set for', () => {
  const c = { kind: 'timeline', title: 'Key dates', from: '2027-01-01', to: '2027-04-11', today: '2027-02-20', bars: [
    { label: 'Framing <wing A>', from: '2027-01-01', to: '2027-04-11', was: '2027-03-02', done: 50, tone: 'warn' }, { label: 'Students move in', from: '2027-04-11', to: '2027-04-11', point: true, tone: 'ok' }] };
  const svg = chart(c), charts = Object.values(SCREENS).map(s => s.chart || s.answer?.chart).filter(Boolean);
  assert.ok(charts.length >= 4);
  assert.ok(svg.includes('Framing &lt;wing A&gt;: Jan 1, 2027 to Apr 11, 2027, 50% done, first set for Mar 2, 2027'), 'every bar is said in words');
  assert.equal((svg.match(/class="was"/g) || []).length, 1);
  const [w] = [...svg.matchAll(/class="twarn rest" x="250" y="29" width="([\d.]+)"/g)].map(m => +m[1]), [d] = [...svg.matchAll(/class="twarn" x="250" y="29" width="([\d.]+)"/g)].map(m => +m[1]);
  assert.equal(w, 596); assert.equal(d, 298, 'half of it is done');
  assert.ok(svg.includes('class="today"') && svg.includes('class="tok" d="M'));
  assert.ok(!/NaN|undefined/.test(svg + charts.map(chart).join('')), 'and every demo screen\'s chart draws');
});

test('one opening of a form keeps one reference, and the next has its own', () => {
  const a = { call: 'save_field_item', args: { p_project: 'CP-1', p_client: '{new}' }, fields: [] }, one = once(a);
  assert.equal(buildArgs(one, {}).p_client, buildArgs(one, {}).p_client);
  assert.notEqual(one.args.p_client, once(a).args.p_client);
  assert.equal(a.args.p_client, '{new}');
});

test('a chart tells close figures apart, and says when its scale does not start at zero', () => {
  const svg = chart({ kind: 'line', title: 'Fund balance', unit: 'money', x: ['A', 'B'], series: [{ name: 'S', values: [33230000, 33370000] }] });
  assert.ok(svg.includes('A: S $33.2M') && svg.includes('$33.4M'));
  assert.match(svg, /The scale starts at \$3\d(\.\d)?M, not at zero/);
  const small = chart({ kind: 'bar', title: 'Days', x: ['A', 'B'], series: [{ name: 'S', values: [3, 9] }] });
  assert.ok(small.includes('>2.5<') && small.includes('>7.5<') && !/not at zero/.test(small));
});
