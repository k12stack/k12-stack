// Canva helpers: PKCE, token encryption, requests. Run: node --test supabase/functions/canva/canva.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { pkce, authorizeUrl, encrypt, decrypt, tokenRequest, createDesignRequest, designLink, safeReturn } from './canva.js';

const key = Buffer.alloc(32, 7).toString('base64');

test('PKCE uses S256 and the authorize address carries it', async () => {
  const { verifier, challenge } = await pkce();
  assert.ok(verifier.length >= 43 && verifier.length <= 128);
  const expect = Buffer.from(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(verifier))).toString('base64url');
  assert.equal(challenge, expect);
  const u = new URL(authorizeUrl({ clientId: 'OC-1', redirectUri: 'https://p.supabase.co/functions/v1/canva/callback', challenge, state: 's' }));
  assert.equal(u.origin + u.pathname, 'https://www.canva.com/api/oauth/authorize');
  assert.equal(u.searchParams.get('code_challenge_method'), 's256');
  assert.ok(!u.toString().includes('secret'));
});

test('tokens are encrypted before they are stored, and a wrong key can\'t read them', async () => {
  const box = await encrypt('canva-access-token', key);
  assert.ok(!box.includes('canva-access-token'));
  assert.equal(await decrypt(box, key), 'canva-access-token');
  await assert.rejects(decrypt(box, Buffer.alloc(32, 8).toString('base64')));
  await assert.rejects(encrypt('x', Buffer.alloc(16).toString('base64')), /32 random bytes/);
});

test('the token request authenticates the client with Basic and never puts the secret in the body', () => {
  const { init } = tokenRequest({ clientId: 'OC-1', clientSecret: 'shh', redirectUri: 'https://x/cb', code: 'c', verifier: 'v' });
  assert.equal(init.headers.Authorization, `Basic ${btoa('OC-1:shh')}`);
  assert.ok(!init.body.toString().includes('shh'));
  assert.equal(init.body.get('code_verifier'), 'v');
  assert.equal(tokenRequest({ clientId: 'a', clientSecret: 'b', refreshToken: 'r' }).init.body.get('grant_type'), 'refresh_token');
});

test('designs are presets with a title, and only Canva design addresses come back', () => {
  const { init } = createDesignRequest({ token: 't', title: '  Unit 2 slides  ', type: 'presentation' });
  assert.deepEqual(JSON.parse(init.body), { design_type: { type: 'preset', name: 'presentation' }, title: 'Unit 2 slides' });
  assert.throws(() => createDesignRequest({ token: 't', title: 'x', type: 'video' }), /presentation, doc or whiteboard/);
  assert.equal(designLink({ design: { id: 'D1', title: 'Unit 2', urls: { edit_url: 'https://www.canva.com/design/D1/edit' } } }).url, 'https://www.canva.com/design/D1/edit');
  assert.throws(() => designLink({ design: { urls: { edit_url: 'https://evil.example/design/' } } }), /design address/);
});

test('after sign-in, only return to the app itself', () => {
  assert.equal(safeReturn('https://app.example/', 'https://app.example/#/learning/library'), 'https://app.example/#/learning/library');
  assert.equal(safeReturn('https://app.example/', 'https://evil.example/'), 'https://app.example/');
});
