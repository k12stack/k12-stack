// scripts/contract.mjs finds a screen that asks the database for what it doesn't have. The database half runs in the CI job "contract".
import test from 'node:test';
import assert from 'node:assert/strict';
import { callsIn, clientCalls, columns, keysOf, problems } from '../../scripts/contract.mjs';

const db = { edge: ['canva'], tables: { records: { cols: ['id', 'kind', 'name'], may: true, walled: true }, bare: { cols: ['id'], may: true, walled: false }, shut: { cols: ['id'], may: false, walled: true } },
  functions: { save_it: [{ args: ['p_id', 'p_name', 'p_note'], needs: ['p_id', 'p_name'], may: true }], hidden: [{ args: [], needs: [], may: false }] } };
const wrong = src => problems(callsIn(`import { sel, rpc } from './ui.js';\n${src}`).calls.map(c => ({ ...c, file: 'x.js' })), db).map(x => x.replace(/^x\.js:\d+ /, ''));

test('a call that matches passes, however it is written', () => {
  assert.deepEqual(wrong("await rpc('save_it', { p_id: x ? a(1, 2) : `${b}, p_no: 1`, p_name });"), []);
  assert.deepEqual(wrong("act('save_it', { p_id: 1, p_name: 'a, b: {', ...more }, r => `${r.id}: done`);"), []);
  assert.deepEqual(wrong("const r = await sb.rpc('save_it', { p_id, p_name, p_note: null });"), []);
  assert.deepEqual(wrong("sel('records', 'id,label:name,vendor(name,key)', q => q.eq('kind', 'x').order('name'))"), []);
});
test('a name, a parameter, a grant, a column or a wall that is missing is found', () => {
  assert.match(wrong("rpc('save_that')")[0], /no migration makes this function/);
  assert.match(wrong("rpc('save_it', { p_id: 1, p_title: 2, p_name: 3 })")[0], /takes no p_title/);
  assert.match(wrong("rpc('save_it', { p_id: 1 })")[0], /needs p_name/);
  assert.match(wrong("rpc('hidden')")[0], /may not run it/);
  assert.match(wrong("rpc(isNew ? 'save_it' : 'gone_now', { p_id: 1, p_name: 2 })")[0], /^gone_now/);
  assert.match(wrong("send('save_that', { p_id: 1 }, 'Saved')")[0], /^save_that/);
  assert.match(wrong("sel('records', 'id,colour')")[0], /no column colour/);
  assert.match(wrong("sel('records', 'id', q => q.order('made_on'))")[0], /no column made_on/);
  assert.match(wrong("sel('gone', 'id')")[0], /no migration makes this table/); assert.match(wrong("sel('bare', 'id')")[0], /row level security/); assert.match(wrong("sel('shut', 'id')")[0], /may not read/);
  assert.match(wrong("callFunction('nope', '/x')")[0], /no such edge function/);
});
test('what is read from the code is what is written there', () => {
  assert.deepEqual(keysOf("{ p_a: 1, p_b, 'p_c': [1, { p_d: 2 }], ...x }"), { keys: ['p_a', 'p_b', 'p_c'], open: true });
  assert.deepEqual(columns("'id,when:made_at,data->x,people!inner(name)'"), ['id', 'made_at', 'data']);
  const { calls, unknown } = clientCalls();
  assert.ok(calls.length > 2000, 'the whole app is read'); assert.ok(unknown.length < 40, `${unknown.length} calls name their function in a variable: write the name out where you can`);
});
