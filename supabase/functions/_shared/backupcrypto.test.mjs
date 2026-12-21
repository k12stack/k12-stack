// node --test supabase/functions/_shared/backupcrypto.test.mjs
// Sealing and opening district backups (0282) with real keys: round trip, two recipients, the wrong key, a changed byte,
// a cut-off file, and the fingerprint the database computes.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { makeKeyPair, parsePublicKey, sealer, openSegments, readHeader, fingerprint, SEGMENT } from './backupcrypto.js';

const seal = async (keys, pieces, meta = { org: 'a0000000-0000-0000-0000-000000000001', backup: 'b1' }) => {
  const s = await sealer(keys, meta);
  const out = [s.head];
  for (let i = 0; i < pieces.length; i++) out.push(await s.seal(pieces[i], i === pieces.length - 1));
  return Buffer.concat(out.map((x) => Buffer.from(x)));
};
const open = async (file, priv) => { const out = []; for await (const p of openSegments(new Uint8Array(file), priv)) out.push(Buffer.from(p)); return Buffer.concat(out); };
const text = (s) => new TextEncoder().encode(s);

test('a key pair has the documented shape, and its fingerprint is the one the database computes', async () => {
  const k = await makeKeyPair('test');
  const p = parsePublicKey(k.publicKey);
  assert.ok(p && p.x.length === 32 && p.k.length === 1184);
  const db = createHash('sha256').update(p.raw).digest('hex').slice(0, 16).toUpperCase();
  assert.equal(k.fingerprint, `${db.slice(0, 4)}-${db.slice(4, 8)}-${db.slice(8, 12)}-${db.slice(12, 16)}`);
  assert.equal(await fingerprint(p.raw), k.fingerprint);
  const priv = JSON.parse(k.privateKey);
  assert.equal(priv.public_key, k.publicKey);
  assert.ok(!k.publicKey.includes(priv.mlkem768_secret.slice(0, 40)), 'the public key holds no private part');
});

test('a sealed backup opens with the right key and gives back the exact bytes', async () => {
  const k = await makeKeyPair();
  const big = new Uint8Array(SEGMENT); crypto.getRandomValues(big.subarray(0, 65536));
  const pieces = [big, text('{"t":"work_orders","r":{"id":"WO-1"}}\n'), text('{"end":true}\n')];
  const file = await seal([k.publicKey], pieces);
  assert.deepEqual(await open(file, k.privateKey), Buffer.concat(pieces.map((p) => Buffer.from(p))));
  const { header } = readHeader(new Uint8Array(file));
  assert.equal(header.org, 'a0000000-0000-0000-0000-000000000001');
  assert.ok(!JSON.stringify(header).includes('WO-1'), 'the header holds ids only, never record text');
  assert.ok(!file.includes(Buffer.from('work_orders')), 'nothing readable inside');
});

test('two keys: either one opens it; a third does not', async () => {
  const [a, b, c] = [await makeKeyPair('a'), await makeKeyPair('b'), await makeKeyPair('c')];
  const file = await seal([a.publicKey, b.publicKey], [text('hello')]);
  assert.equal((await open(file, a.privateKey)).toString(), 'hello');
  assert.equal((await open(file, b.privateKey)).toString(), 'hello');
  await assert.rejects(open(file, c.privateKey), /not sealed for key/);
});

test('a changed byte, a cut-off file and extra data are all refused', async () => {
  const k = await makeKeyPair();
  const file = await seal([k.publicKey], [text('first piece'), text('second piece'), text('last piece')]);
  const changed = Buffer.from(file); changed[changed.length - 5] ^= 1;
  await assert.rejects(open(changed, k.privateKey), /cut off|changed/);
  const header = Buffer.from(file); const at = header.indexOf(Buffer.from('"org"')); header[at + 10] ^= 1;
  await assert.rejects(open(header, k.privateKey), /changed|cut off|does not open|JSON|Unexpected/);
  // drop the last segment: the one before it was not marked last
  const lastLen = 4 + 16 + 'last piece'.length;
  await assert.rejects(open(file.subarray(0, file.length - lastLen), k.privateKey), /cut off|changed/);
  await assert.rejects(open(Buffer.concat([file, file.subarray(file.length - lastLen)]), k.privateKey), /changed|after its end|cut off/);
});

test('a public key that is not one is refused before anything is sealed', async () => {
  assert.equal(parsePublicKey('k12bk1:bm90IGEga2V5'), null);
  assert.equal(parsePublicKey('ssh-ed25519 AAAA'), null);
  await assert.rejects(sealer(['k12bk1:bm90IGEga2V5'], {}), /valid backup public key/);
  await assert.rejects(sealer([], {}), /at least one/);
});

test('the browser and the Edge Functions load the same code', () => {
  const here = new URL('.', import.meta.url);
  const same = (a, b) => assert.equal(readFileSync(new URL(a, here), 'utf8'), readFileSync(new URL(b, here), 'utf8'), `${a} and ${b} differ`);
  same('backupcrypto.js', '../../../app/backupcrypto.js');
  same('vendor/noble-ml-kem768-0.8.0.mjs', '../../../app/vendor/noble-ml-kem768-0.8.0.mjs');
});
