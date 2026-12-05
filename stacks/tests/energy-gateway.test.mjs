// The energy gateway (gateway/) is Python and runs inside a district. Its own tests check what each adapter sends on
// the wire, so "read only" is tested, not asserted. This runs them with the rest of the JavaScript tests.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

test('energy gateway: adapters read, and nothing writes', () => {
  const r = spawnSync('python3', [fileURLToPath(new URL('../../gateway/test_gateway.py', import.meta.url))], { encoding: 'utf8', timeout: 60000 });
  assert.equal(r.status, 0, r.stderr);
});
