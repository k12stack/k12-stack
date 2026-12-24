import test from 'node:test';
import assert from 'node:assert/strict';
import { parts, sendFile, problemSheet, bigChoice } from '../loads.js';
import { cleanRows } from '../import-page.js';
import { parseCSV } from '../../stacks/rentals/index.js';

const rows = n => Array.from({ length: n }, (_, i) => ({ asset_tag: 'T' + (i + 1) }));

test('a large file goes in parts of 2,000, numbered from 1, with none left out', () => {
  assert.deepEqual(parts(rows(4500)).map(([from, some]) => [from, some.length]), [[1, 2000], [2001, 2000], [4001, 500]]);
});

test('a part that fails is sent again, and a refusal is not', async () => {
  const sent = []; let drops = 2;
  const call = async (fn, p) => {
    if (fn === 'start_load') return { allowed: true, id: 'x' };
    if (p.p_from === 2001 && drops-- > 0) throw new Error('offline');
    sent.push([p.p_from, p.p_rows.length]); return { allowed: true };
  };
  await sendFile(call, 'devices', rows(2500), 'a.csv', false);
  assert.deepEqual(sent, [[1, 2000], [2001, 500]]);
  let tries = 0;
  await assert.rejects(sendFile(async fn => fn === 'start_load' ? { allowed: true, id: 'x' } : (tries++, { allowed: false, reason: 'No' }), 'devices', rows(1), 'a.csv', false), /No/);
  assert.equal(tries, 1);
  await assert.rejects(sendFile(async () => ({ allowed: false, reason: 'Ten files waiting' }), 'devices', rows(1), 'a.csv', true), /Ten files/);
});

test('the rows with a problem come back as a sheet that loads once fixed', () => {
  const csv = problemSheet([{ name: 'asset_tag' }, { name: 'name' }], [{ row: 2, message: 'No location "X", yet', data: { asset_tag: 'T2', name: '=HYPERLINK("x")' } }]);
  assert.equal(csv.split('\n')[0], 'asset_tag,name,problem');
  assert.match(csv, /'=HYPERLINK/, 'a spreadsheet must not run what someone typed');
  assert.deepEqual(cleanRows(parseCSV(csv)), [{ asset_tag: 'T2', name: '=HYPERLINK("x")' }]);
});

test('a sheet that must balance is not offered as a large file', () => {
  assert.match(bigChoice({ title: 'Opening balances', in_pieces: false }, 9000), /has to balance/);
  assert.match(bigChoice({ title: 'Devices', in_pieces: true }, 9000), /Load it tonight/);
});
