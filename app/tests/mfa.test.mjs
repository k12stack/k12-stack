// The second sign-in step and backups in the web app (0288, 0289; docs/design/backups-and-mfa.md).
// The screens themselves are walked in app/tests/smoke.mjs; this checks the parts that decide what happens.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { register } from 'node:module';
import M from '../../stacks/manifest.js';

register('../../stacks/tests/browser-imports.mjs', import.meta.url);
const root = new URL('../../', import.meta.url);
const read = p => readFileSync(new URL(p, root), 'utf8');
const { withCode, needsCode } = await import(new URL('app/mfa.js', root));
const OLD = 'Enter a code from your authenticator app again first.';

test('a refusal for an old code asks for a new one and runs the call once more', async () => {
  let n = 0, asked = 0;
  const r = await withCode(async () => (++n === 1 ? { allowed: false, reason: OLD } : { allowed: true, id: 'x' }), async () => { asked++; return true; });
  assert.deepEqual([r.id, n, asked], ['x', 2, 1]);
  // rpc() throws the reason; an Edge Function error carries it in detail
  n = 0;
  await withCode(async () => { if (++n === 1) throw new Error(OLD); return { allowed: true }; }, async () => true);
  assert.equal(n, 2);
  assert.ok(needsCode(Object.assign(new Error('Request failed (403)'), { detail: { reason: 'Enter a code from your authenticator app again, then download.' } })));
});

test('only once: a second refusal, a cancelled code or any other refusal is shown, not retried', async () => {
  let n = 0;
  await assert.rejects(withCode(async () => { n++; return { allowed: false, reason: OLD }; }, async () => true), /again/);
  assert.equal(n, 2);
  n = 0;
  await assert.rejects(withCode(async () => { n++; return { allowed: false, reason: OLD }; }, async () => false), /nothing changed/);
  assert.equal(n, 1);
  let asked = 0;
  await assert.rejects(withCode(async () => ({ allowed: false, reason: 'A second person approves a backup key, not the one who added it.' }), async () => { asked++; return true; }), /second person/);
  assert.equal(asked, 0);
});

test('check_sign_in: an mfa answer is a code or set-up screen, and only a refusal without mfa signs out', () => {
  const src = read('app/app.js');
  const i = src.indexOf("sb.rpc('check_sign_in')"), mfa = src.indexOf('c?.mfa', i), out = src.indexOf('sb.auth.signOut()', i);
  assert.ok(i > 0 && mfa > i && out > mfa, 'the mfa answer is handled before the sign-out');
  assert.match(src.slice(mfa, out), /else if \(c\?\.allowed === false\)/, 'the sign-out is for a refusal without mfa');
  assert.doesNotMatch(read('app/mfa.js'), /auth\.signOut\(/, 'the second step never signs anyone out by itself');
});

test('the links in the notices open real screens', () => {
  const sql = read('supabase/migrations/0288_mfa.sql') + read('supabase/migrations/0289_district_backups.sql');
  const slug = s => s.toLowerCase().replace(/[^a-z0-9]+/g, '-');
  const core = new Set(M.core.menus.default.map(slug));
  for (const [, link] of sql.matchAll(/'(#\/[a-z_/-]+)'\)/g)) {
    if (link === '#/me/security') assert.match(read('app/app.js'), /#\\\/me\\\/security/, 'app.js serves #/me/security');
    else { const [, stack, view] = link.split('/'); assert.ok(stack === 'core' && core.has(view), `${link} is a Core screen`); }
  }
});

test('the private backup key is never sent: only the public key goes to add_backup_key', () => {
  const src = read('app/pages/core-security.js');
  for (const m of src.matchAll(/rpc\('add_backup_key', \{([^}]*)\}/g)) assert.doesNotMatch(m[1], /privateKey/);
  assert.doesNotMatch(src, /(rpc|edge|fetch)\([^)]*privateKey/);
});
