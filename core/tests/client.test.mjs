// Client wrapper tests (no database). Run: node --test core/tests/*.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { core, sha256 } from '../client.js';

function fakeSupabase(result = { allowed: true }) {
  const calls = [];
  return {
    calls,
    rpc: async (fn, params) => { calls.push({ fn, params }); return { data: result, error: null }; },
  };
}

test('sha256 matches the known digest', async () => {
  assert.equal(await sha256('abc'), 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');
});

test('authorize sends the server parameter names', async () => {
  const sb = fakeSupabase();
  await core(sb).authorize('procurement.po.approve', { department: 'maintenance', amount: 18250 });
  assert.deepEqual(sb.calls[0], {
    fn: 'authorize',
    params: { p_action: 'procurement.po.approve', p_department: 'maintenance', p_amount: 18250, p_creators: [] },
  });
});

test('publish rejects badly named events before calling the server', () => {
  const sb = fakeSupabase();
  assert.throws(() => core(sb).publish('Facilities.PartIssued'), /stack\.thing\.happened/);
  assert.equal(sb.calls.length, 0);
});

test('fileDocument hashes the file and sends the hash', async () => {
  const sb = fakeSupabase({ allowed: true, id: 'x', reused: false });
  await core(sb).fileDocument(new Blob(['abc']), { title: 'Minutes', kind: 'board_minutes' });
  assert.equal(sb.calls[0].params.p_sha256, 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');
});

test('task helpers check kinds and statuses', () => {
  const k12 = core(fakeSupabase());
  assert.throws(() => k12.createTask({ kind: 'memo', title: 'x', assignees: ['a'] }), /Task kind/);
  assert.throws(() => k12.createTask({ kind: 'other', title: 'x', assignees: [] }), /at least one/);
  assert.throws(() => k12.completeAssignment('a', 'Finished'), /Status must be/);
});

test('server errors surface with the function name', async () => {
  const sb = { rpc: async () => ({ data: null, error: { message: 'permission denied' } }) };
  await assert.rejects(core(sb).authorize('x.y.z'), /authorize: permission denied/);
});
