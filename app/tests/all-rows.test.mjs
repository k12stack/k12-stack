// A list longer than the database's page comes back whole, and a short one costs one request.
import test from 'node:test';
import assert from 'node:assert/strict';
import { allRows, PAGE } from '../all-rows.js';

// A stand-in for one request: it answers at most PAGE rows, the way the hosted API does.
function table(count, { id = true, limit = 0, failAt = -1 } = {}) {
  const log = [];
  const all = Array.from({ length: count }, (_, i) => id ? { id: i, name: `n${i}` } : { name: `n${i}` });
  const build = () => {
    const q = { from: 0, to: PAGE - 1, ordered: null, url: new URL('https://db.example/rest/v1/people'),
      order(c) { q.ordered = c; return q; }, range(a, b) { q.from = a; q.to = b; return q; },
      then(ok, no) { log.push([q.from, q.ordered]);
        return Promise.resolve(log.length - 1 === failAt ? { data: null, error: { message: 'no' } }
          : { data: all.slice(q.from, Math.min(q.to + 1, q.from + (limit || PAGE))), error: null }).then(ok, no); } };
    if (limit) q.url.searchParams.set('limit', String(limit));
    return q;
  };
  return { build, log };
}

test('a short list is one request', async () => {
  const t = table(PAGE - 1);
  assert.equal((await allRows(t.build)).data.length, PAGE - 1);
  assert.equal(t.log.length, 1);
});
test('5,000 staff come back whole, in step by id', async () => {
  const t = table(5004), { data } = await allRows(t.build);
  assert.equal(data.length, 5004);
  assert.equal(new Set(data.map(r => r.id)).size, 5004);
  assert.ok(t.log.slice(1).every(([, order]) => order === 'id'));
});
test('exactly one full page ends', async () => {
  const t = table(PAGE);
  assert.equal((await allRows(t.build)).data.length, PAGE);
});
test('rows with no id are paged without an order they lack', async () => {
  const t = table(1500, { id: false });
  assert.equal((await allRows(t.build)).data.length, 1500);
  assert.ok(t.log.every(([, order]) => order === null));
});
test('a request that set its own limit is left alone', async () => {
  const t = table(5000, { limit: PAGE });
  assert.equal((await allRows(t.build)).data.length, PAGE);
  assert.equal(t.log.length, 1);
});
test('an error on a later page is an error, not a short list', async () => {
  const r = await allRows(table(3000, { failAt: 2 }).build);
  assert.equal(r.data, null);
  assert.equal(r.error.message, 'no');
});
