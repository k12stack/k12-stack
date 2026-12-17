// node --test supabase/functions/payment-release/release.test.mjs
// The Face ID release check with a pretend database and a real P-256 key, made the way the phone's Secure Enclave
// signs (raw r then s over SHA-256 of the challenge's text).
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { fromBase64, release, verify } from './release.js';

const b64 = (bytes) => Buffer.from(new Uint8Array(bytes)).toString('base64');
const phone = async () => {
  const pair = await crypto.subtle.generateKey({ name: 'ECDSA', namedCurve: 'P-256' }, true, ['sign', 'verify']);
  const publicKey = b64(await crypto.subtle.exportKey('raw', pair.publicKey));
  const sign = async (text) => b64(await crypto.subtle.sign({ name: 'ECDSA', hash: 'SHA-256' }, pair.privateKey, new TextEncoder().encode(text)));
  return { publicKey, sign };
};
const CH = '6f1d7c2e-9a1b-4c3d-8e4f-0a1b2c3d4e5f';
const PAYLOAD = 'k12stack-release-v1|a0000000-0000-0000-0000-000000000001|RUN-1124|175980.00|AP-7105,AP-7106|abc|1797000000';
const fakeDb = ({ input, marked = true, released = { allowed: true, say: 'Released RUN-1124.' } }) => {
  const calls = [];
  const rpc = async (name, args) => { calls.push([name, args]); return name === 'release_proof_input' ? input : name === 'release_payment_run_verified' ? released : null; };
  const serviceRpc = async (name, args) => { calls.push(['service:' + name, args]); return marked; };
  return { rpc, serviceRpc, calls };
};

test('a signature from the phone\'s key checks out, and nothing else does', async () => {
  const p = await phone();
  const other = await phone();
  const sig = await p.sign(PAYLOAD);
  assert.equal(fromBase64(p.publicKey).length, 65);
  assert.equal(fromBase64(sig).length, 64, 'raw r and s, as CryptoKit gives it');
  assert.equal(await verify(p.publicKey, PAYLOAD, sig), true);
  assert.equal(await verify(other.publicKey, PAYLOAD, sig), false, 'another phone\'s key');
  assert.equal(await verify(p.publicKey, PAYLOAD.replace('175980.00', '175981.00'), sig), false, 'another total');
  assert.equal(await verify(p.publicKey, PAYLOAD, 'not base64!'), false);
  assert.equal(await verify('AAAA', PAYLOAD, sig), false);
});

test('the release runs only after the signature checks out, as the person', async () => {
  const p = await phone();
  const db = fakeDb({ input: { allowed: true, payload: PAYLOAD, public_key: p.publicKey } });
  const r = await release(db.rpc, db.serviceRpc, { challenge: CH, signature: await p.sign(PAYLOAD) });
  assert.deepEqual(r, { status: 200, out: { allowed: true, say: 'Released RUN-1124.' } });
  assert.deepEqual(db.calls.map((c) => c[0]), ['release_proof_input', 'service:_release_mark_verified', 'release_payment_run_verified']);
  assert.ok(db.calls.every((c) => c[1].p_challenge === CH));
});

test('a wrong signature releases nothing and marks nothing', async () => {
  const p = await phone();
  const thief = await phone();
  const db = fakeDb({ input: { allowed: true, payload: PAYLOAD, public_key: p.publicKey } });
  const r = await release(db.rpc, db.serviceRpc, { challenge: CH, signature: await thief.sign(PAYLOAD) });
  assert.equal(r.out.allowed, false);
  assert.match(r.out.reason, /Nothing was released/);
  assert.deepEqual(db.calls.map((c) => c[0]), ['release_proof_input']);
});

test('the database\'s no stops it before any check', async () => {
  const p = await phone();
  const db = fakeDb({ input: { allowed: false, reason: 'That release check was already used. Look again.' } });
  const r = await release(db.rpc, db.serviceRpc, { challenge: CH, signature: await p.sign(PAYLOAD) });
  assert.deepEqual(r.out, { allowed: false, reason: 'That release check was already used. Look again.' });
  assert.equal(db.calls.length, 1);
});

test('a challenge that ran out between the check and the mark releases nothing', async () => {
  const p = await phone();
  const db = fakeDb({ input: { allowed: true, payload: PAYLOAD, public_key: p.publicKey }, marked: false });
  const r = await release(db.rpc, db.serviceRpc, { challenge: CH, signature: await p.sign(PAYLOAD) });
  assert.equal(r.out.allowed, false);
  assert.ok(!db.calls.some((c) => c[0] === 'release_payment_run_verified'));
});

test('a request without a challenge or signature is turned away', async () => {
  const db = fakeDb({ input: null });
  assert.equal((await release(db.rpc, db.serviceRpc, {})).status, 400);
  assert.equal((await release(db.rpc, db.serviceRpc, { challenge: 'RUN-1124', signature: 'x' })).status, 400);
  assert.equal(db.calls.length, 0);
});
