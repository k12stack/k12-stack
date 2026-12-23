import test from 'node:test';
import assert from 'node:assert/strict';
import { readKey, route, screened, sha256 } from './api.js';
const O = 'a0000000000000000000000000000001', K = `k12_${O}_${'ab'.repeat(32)}`;

test('a key names its district, and anything else is no key', () => {
  assert.equal(readKey(`Bearer ${K}`).org, 'a0000000-0000-0000-0000-000000000001');
  for (const x of [null, '', K, 'Bearer k12_x', `Bearer ${K}'; drop table`, `Basic ${K}`]) assert.equal(readKey(x), null);
});
test('the hash matches the one the database keeps', async () => assert.equal(await sha256('k12'), (await import('node:crypto')).createHash('sha256').update('k12').digest('hex')));
test('only the addresses the API has', () => {
  assert.deepEqual(route('GET', 'https://x.co/functions/v1/api/v1/lists/work_orders?from=200'), { do: 'read', list: 'work_orders', from: 200, limit: 200 });
  assert.deepEqual(route('POST', 'https://x.co/functions/v1/api/v1/sheets/work_orders?check=1'), { do: 'write', sheet: 'work_orders', commit: false });
  assert.equal(route('POST', 'https://x.co/api/v1/lists/work_orders').status, 405);
  assert.equal(route('GET', 'https://x.co/api/v1/lists/work_orders?from=1;x').status, 400);
  assert.equal(route('GET', 'https://x.co/api/v1/people').status, 404);
});
test('a name, email, phone or identity number typed where it does not belong is covered; building addresses and order numbers stay', () => {
  const s = screened([{ number: 'WO-1041', place: 'Oak Hill', tag: 'ask Maria Quintero 281-555-0142', address: '18 Cedar Ln', po: '4500012345', who: 'x@y.org' }], [], ['Oda Vint']), t = JSON.stringify(s.rows);
  assert.ok(!/Quintero|555-0142|x@y\.org/.test(t), t); assert.ok(/18 Cedar Ln/.test(t) && /4500012345/.test(t) && /WO-1041/.test(t), t);
  assert.ok(!/Oda Vint/.test(JSON.stringify(screened([{ note: 'for oda vint' }], [], ['Oda Vint']).rows).replace(/oda vint/, 'Oda Vint')), 'a name from the district\'s own list, in any case');
});
test('a column an architect allowed goes out, but never an identity number in it', () => {
  const s = screened([{ assigned_to: 'Maria Quintero 512-44-9876' }], ['assigned_to'], []);
  assert.ok(/Quintero/.test(s.rows[0].assigned_to) && !/9876/.test(s.rows[0].assigned_to));
});
test('when names can\'t be looked up, nothing goes out', () => assert.equal(screened([{ a: 'b' }], [], null), null));
