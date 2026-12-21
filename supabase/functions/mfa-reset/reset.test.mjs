// node --test supabase/functions/mfa-reset/reset.test.mjs
// Finishing approved second-step resets (0281): only the database starts it, every factor goes, and a reset is
// marked done only when none is left.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { resetRoute, removeFactors } from './reset.js';

const fake = ({ due, factors, failDelete = false }) => {
  const calls = [];
  const left = new Map(Object.entries(factors).map(([u, f]) => [u, [...f]]));
  return {
    calls,
    serviceRpc: async (name, args) => { calls.push([name, args]); return name === '_mfa_resets_due' ? due : true; },
    listFactors: async (u) => (left.get(u) || []).map((id) => ({ id })),
    deleteFactor: async (u, id) => { if (failDelete) throw new Error('delete'); left.set(u, left.get(u).filter((x) => x !== id)); },
  };
};

test('only the database starts it', async () => {
  const f = fake({ due: [], factors: {} });
  assert.equal((await resetRoute(new Headers(), 'kick-secret', f)).status, 401);
  assert.equal(f.calls.length, 0);
  assert.equal((await resetRoute(new Headers({ 'x-k12-kick': 'kick-secret' }), 'kick-secret', f)).status, 200);
});

test('every factor of each approved reset goes, then the reset is done', async () => {
  const f = fake({ due: [{ id: 'r1', auth_user_id: 'u1' }, { id: 'r2', auth_user_id: 'u2' }], factors: { u1: ['f1', 'f2'], u2: [] } });
  const out = await removeFactors(f);
  assert.deepEqual(out, { resets: 2, done: 2, factors_removed: 2, failed: 0 });
  assert.deepEqual(f.calls.filter(([n]) => n === '_mfa_reset_done').map(([, a]) => a.p_reset), ['r1', 'r2']);
});

test('a reset whose factors could not be removed stays approved for the next run', async () => {
  const f = fake({ due: [{ id: 'r1', auth_user_id: 'u1' }], factors: { u1: ['f1'] }, failDelete: true });
  const out = await removeFactors(f);
  assert.deepEqual(out, { resets: 1, done: 0, factors_removed: 0, failed: 1 });
  assert.ok(!f.calls.some(([n]) => n === '_mfa_reset_done'));
});
