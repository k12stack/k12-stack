// node --test supabase/functions/_shared/cloud.test.mjs
// A district's sealed backup to its own Google Drive or OneDrive (0725), against stand-ins for both services
// (fake-clouds.test.mjs): the narrow scopes, PKCE, uploads in one request or in parts, the folder found again by
// its tag, keeping only the job's own newest copies, Microsoft's renewed sign-in, and an expired sign-in said plainly.
import { test, before, after } from 'node:test';
import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { randomBytes } from 'node:crypto';
import { sendToCloud, exchangeCode, authorizeUrl, newSignIn, toPrune, SignInError, PROVIDERS } from './cloud.js';

let fake, base;
before(async () => {
  fake = spawn(process.execPath, [new URL('./fake-clouds.test.mjs', import.meta.url).pathname, '--serve'], { stdio: ['ignore', 'pipe', 'inherit'] });
  base = await new Promise((ok) => fake.stdout.once('data', (d) => ok(String(d).trim())));
});
after(() => fake?.kill());
const urls = () => ({ google_drive: { token: `${base}/google/token`, api: `${base}/google` }, onedrive: { token: `${base}/ms/token`, api: `${base}/ms` } });
const state = async () => (await fetch(`${base}/__state`)).json();
const g = { clientId: 'g-id', clientSecret: 'g-secret', redirectUri: 'https://x.supabase.co/functions/v1/district-backup?do=oauth' };
const m = { clientId: 'ms-id', clientSecret: 'ms-secret', redirectUri: g.redirectUri };
const name = (d, h = '0800') => `k12stack-backup-${d}-${h}-6f1d7c2e.k12b`;

test('the sign-in asks for the narrowest scope, with PKCE and a state that names the district', async () => {
  const s = await newSignIn('a0000000-0000-0000-0000-000000000001');
  assert.match(s.state, /^a0000000-0000-0000-0000-000000000001\.[A-Za-z0-9_-]{32}$/);
  assert.match(s.stateHash, /^[0-9a-f]{64}$/);
  const gu = new URL(authorizeUrl('google_drive', g, s));
  assert.equal(gu.searchParams.get('scope'), 'https://www.googleapis.com/auth/drive.file');
  assert.equal(gu.searchParams.get('code_challenge_method'), 'S256');
  assert.equal(gu.searchParams.get('access_type'), 'offline');
  assert.equal(gu.searchParams.get('state'), s.state);
  const mu = new URL(authorizeUrl('onedrive', m, s));
  assert.equal(mu.searchParams.get('scope'), 'offline_access Files.ReadWrite.AppFolder');
  assert.equal(mu.origin + mu.pathname, PROVIDERS.onedrive.authorize);
  assert.throws(() => authorizeUrl('google_drive', { redirectUri: 'x' }, s), /not set up on this server/);
});

test('trading the code keeps the lasting sign-in; a wrong code is refused', async () => {
  assert.deepEqual(await exchangeCode('google_drive', g, 'good-code', 'v'.repeat(64), { urls: urls().google_drive }), { refresh_token: 'good-refresh' });
  await assert.rejects(exchangeCode('google_drive', g, 'bad-code', 'v'.repeat(64), { urls: urls().google_drive }), SignInError);
  assert.match((await exchangeCode('onedrive', m, 'good-code', 'v'.repeat(64), { urls: urls().onedrive })).refresh_token, /^ms-refresh-/);
});

test('Google Drive: small and large copies, one folder, and only the job\'s own newest copies stay', async () => {
  const small = randomBytes(300_000), large = randomBytes(6 * 1024 * 1024 + 17);
  for (const d of ['20261101', '20261108', '20261115']) await sendToCloud('google_drive', g, 'good-refresh', small, name(d), 10, { urls: urls().google_drive });
  const r = await sendToCloud('google_drive', g, 'good-refresh', large, name('20261122'), 2, { urls: urls().google_drive });
  assert.equal(r.bytes, large.length); assert.equal(r.deleted, 2); assert.equal(r.refresh_token, null);
  const s = await state();
  assert.equal(s.google.filter((f) => f.mimeType === 'application/vnd.google-apps.folder').length, 1);
  const mine = s.google.filter((f) => f.appProperties?.k12stack === 'backup').map((f) => f.name).sort();
  assert.deepEqual(mine, [name('20261115'), name('20261122')]);
  assert.ok(s.google.some((f) => f.id === 'g-foreign') && s.google.some((f) => f.id === 'g-lookalike'), 'files the job did not make stay');
  assert.ok(s.google.find((f) => f.name === name('20261122')).size === large.length);
});

test('Google Drive: an expired sign-in is said plainly, and no file is sent', async () => {
  const before = (await state()).google.length;
  await assert.rejects(sendToCloud('google_drive', g, 'revoked', randomBytes(10), name('20261129'), 5, { urls: urls().google_drive }),
                       (e) => e instanceof SignInError && /has expired or was turned off\. Sign in again in Core › Backups/.test(e.message) && !/revoked/.test(e.message));
  assert.equal((await state()).google.length, before);
  await assert.rejects(sendToCloud('google_drive', g, 'good-refresh', randomBytes(10), 'notes.txt', 5, { urls: urls().google_drive }), /Only a sealed backup/);
});

test('OneDrive: a copy in parts, the renewed sign-in handed back, and the oldest of the job\'s copies removed', async () => {
  let refresh = (await state()).msRefresh;
  for (const d of ['20261001', '20261008']) {
    const r = await sendToCloud('onedrive', m, refresh, randomBytes(1000), name(d), 5, { urls: urls().onedrive });
    assert.ok(r.refresh_token && r.refresh_token !== refresh); refresh = r.refresh_token;
  }
  const big = randomBytes(11 * 1024 * 1024 + 3);
  const r = await sendToCloud('onedrive', m, refresh, big, name('20261015'), 2, { urls: urls().onedrive });
  assert.equal(r.bytes, big.length); assert.equal(r.deleted, 1);
  const s = await state();
  assert.deepEqual(s.ms.map((f) => f.name).sort(), [name('20261008'), name('20261015')]);
  await assert.rejects(sendToCloud('onedrive', m, refresh, randomBytes(10), name('20261022'), 2, { urls: urls().onedrive }), /expired or was turned off/);
});

test('keeping copies: newest first, never fewer than one, and other names are never listed', () => {
  const names = [name('20260101'), name('20260201'), name('20260301'), 'report.pdf', 'k12stack-backup-oops.k12b'];
  assert.deepEqual(toPrune(names, 2), [name('20260101')]);
  assert.deepEqual(toPrune(names, 0), [name('20260201'), name('20260101')]);
  assert.deepEqual(toPrune(['report.pdf'], 1), []);
});
