// LTI 1.3 helpers: signing, verifying, the auth request, the launch page, scopes and scores.
// Run: node --test supabase/functions/lti/lti.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { publicJwk, signJwt, verifyJwt, idTokenPayload, parseAuthRequest, platformKeys, ticket, mapScopes, unmapScopes, parseScore,
  newToken, sha256Hex, orgOf, SCOPE } from './lti.js';

async function keypair(kid) {
  const k = await crypto.subtle.generateKey({ name: 'RSASSA-PKCS1-v1_5', modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: 'SHA-256' }, true, ['sign', 'verify']);
  return { ...(await crypto.subtle.exportKey('jwk', k.privateKey)), kid };
}
import { readTicket } from '../../../app/lti-launch.js';
const ORG = 'a0000000-0000-0000-0000-000000000001';

test('the published key has no private parts', async () => {
  const jwk = await keypair('k1');
  const pub = publicJwk(jwk);
  assert.deepEqual(Object.keys(pub).sort(), ['alg', 'e', 'kid', 'kty', 'n', 'use']);
  assert.throws(() => publicJwk({ kty: 'RSA', n: 'x', e: 'AQAB' }), /kid/);
});

test('a signed id_token verifies against the public key, and tampering fails', async () => {
  const jwk = await keypair('k1');
  const now = Math.floor(Date.now() / 1000);
  const tok = await signJwt(idTokenPayload({ aud: 'client', sub: 'abc', nonce: 'n' }, 'https://k12.example/lti', now), jwk);
  const p = await verifyJwt(tok, { keys: [publicJwk(jwk)] }, { iss: 'https://k12.example/lti', aud: 'client', now });
  assert.equal(p.sub, 'abc');
  assert.equal(p.exp - p.iat, 300);
  const [h, b, s] = tok.split('.');
  const forged = btoa(JSON.stringify({ ...p, sub: 'someone-else' })).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
  await assert.rejects(verifyJwt(`${h}.${forged}.${s}`, { keys: [publicJwk(jwk)] }, { now }), /bad signature/);
  await assert.rejects(verifyJwt(tok, { keys: [publicJwk(jwk)] }, { aud: 'other', now }), /audience/);
  await assert.rejects(verifyJwt(tok, { keys: [publicJwk(jwk)] }, { now: now + 1000 }), /expired/);
  const other = await keypair('k1');
  await assert.rejects(verifyJwt(tok, { keys: [publicJwk(other)] }, { now }), /bad signature/);
});

test('only RS256 is accepted', async () => {
  const none = `${btoa('{"alg":"none"}')}.${btoa('{"exp":9999999999}')}.`;
  await assert.rejects(verifyJwt(none, { keys: [] }), /RS256/);
});

test('the tool\'s authentication request must follow the IMS Security Framework', () => {
  const ok = { scope: 'openid', response_type: 'id_token', response_mode: 'form_post', prompt: 'none', client_id: `${ORG}.x`,
    redirect_uri: 'https://tool.example/launch', login_hint: `${ORG}.y`, lti_message_hint: 'h', state: 's', nonce: 'n' };
  assert.equal(parseAuthRequest(new URLSearchParams(ok)).nonce, 'n');
  assert.throws(() => parseAuthRequest({ ...ok, response_type: 'code' }), /unsupported_response_type/);
  assert.throws(() => parseAuthRequest({ ...ok, response_mode: 'query' }), /form_post/);
  assert.throws(() => parseAuthRequest({ ...ok, nonce: '' }), /nonce/);
  assert.throws(() => parseAuthRequest({ ...ok, redirect_uri: 'http://tool.example' }), /https/);
});

test('the launch page posts only what the platform signed, only to https, and only for a minute', async () => {
  const jwk = await keypair('k1'), other = await keypair('k1'), iss = 'https://k12.example/lti', now = Math.floor(Date.now() / 1000);
  const t = await ticket({ action: 'https://tool.example/launch', idToken: 'a"><script>x</script>', state: "s'1" }, iss, jwk, now);
  const { action, fields } = await readTicket(t, [publicJwk(jwk)], now);
  assert.equal(action, 'https://tool.example/launch');
  assert.deepEqual(fields, { id_token: 'a"><script>x</script>', state: "s'1" }, 'as values of a form, never as words of the page');
  await assert.rejects(readTicket(t, [publicJwk(other)], now), /not signed by us/);
  await assert.rejects(readTicket(t, [publicJwk(jwk)], now + 600), /too old/);
  const [h, p, s] = t.split('.'), forged = btoa(JSON.stringify({ aud: 'k12-launch-page', exp: now + 60, action: 'https://evil.example', id_token: 'x' })).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
  await assert.rejects(readTicket(`${h}.${forged}.${s}`, [publicJwk(jwk)], now), /not signed by us/);
  await assert.rejects(readTicket(await signJwt(idTokenPayload({ aud: 'client' }, iss, now), jwk), [publicJwk(jwk)], now), /too old/, 'a launch is not a ticket');
  await assert.rejects(ticket({ action: 'javascript:alert(1)' }, iss, jwk), /https/);
  assert.ok(p);
});

test('a new key is published beside the old one before it signs, and its age is known', async () => {
  const a = { ...await keypair('old'), iat: 1767225600 }, b = await keypair('new'), txt = JSON.stringify;
  const k = platformKeys({ current: txt(a), next: txt(b), last: '' });
  assert.equal(k.signs.kid, 'old'); assert.equal(k.madeOn, '2026-01-01');
  assert.deepEqual(k.published.map(x => x.kid), ['old', 'new']);
  assert.ok(!txt(k.published).includes(a.d), 'no private part is published');
  assert.throws(() => platformKeys({ current: '', next: '', last: '' }), /not set/);
  assert.throws(() => platformKeys({ current: txt(a), next: txt(a) }), /same kid/);
  const small_ = await crypto.subtle.generateKey({ name: 'RSASSA-PKCS1-v1_5', modulusLength: 1024, publicExponent: new Uint8Array([1, 0, 1]), hash: 'SHA-256' }, true, ['sign', 'verify']), small = await crypto.subtle.exportKey('jwk', small_.publicKey);
  assert.throws(() => publicJwk({ ...small, kid: 's' }), /2048/);
});

test('scopes map both ways and unknown ones are dropped', () => {
  assert.deepEqual(mapScopes(`${SCOPE.score} ${SCOPE.lineitem_ro} https://evil.example/all`).sort(), ['ags_lineitem', 'ags_score']);
  assert.equal(unmapScopes(['nrps']), SCOPE.nrps);
});

test('scores are validated the way AGS 2.0 describes them', () => {
  const base = { userId: 'u', timestamp: new Date().toISOString(), activityProgress: 'Completed', gradingProgress: 'FullyGraded' };
  assert.equal(parseScore({ ...base, scoreGiven: 8, scoreMaximum: 10 }).scoreGiven, 8);
  assert.equal(parseScore(base).scoreGiven, null);
  assert.throws(() => parseScore({ ...base, scoreGiven: 8 }), /scoreMaximum/);
  assert.throws(() => parseScore({ ...base, scoreGiven: -1, scoreMaximum: 10 }), /0 or more/);
  assert.throws(() => parseScore({ ...base, gradingProgress: 'Done' }), /gradingProgress/);
  assert.equal(parseScore({ ...base, comment: 'x'.repeat(5000) }).comment.length, 1000);
});

test('tokens carry the district, and only their hash is kept', async () => {
  const t = newToken(ORG);
  assert.match(t, new RegExp(`^${ORG}\\.[0-9a-f]{64}$`));
  assert.equal(orgOf(t), ORG);
  assert.equal(orgOf('nope'), null);
  assert.match(await sha256Hex(t), /^[0-9a-f]{64}$/);
});
