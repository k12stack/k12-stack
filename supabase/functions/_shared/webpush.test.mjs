// The message a browser gets is one it can open, and the signature is one a push service can check.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { encrypt, vapid, endpointOk, send, b64u, unb64u } from './webpush.js';

const enc = new TextEncoder();
const cat = (...p) => { const o = new Uint8Array(p.reduce((n, x) => n + x.length, 0)); let i = 0; for (const x of p) { o.set(x, i); i += x.length; } return o; };
const hkdf = async (salt, ikm, info, len) => new Uint8Array(await crypto.subtle.deriveBits({ name: 'HKDF', hash: 'SHA-256', salt, info }, await crypto.subtle.importKey('raw', ikm, 'HKDF', false, ['deriveBits']), len * 8));
// What a browser does with the body (RFC 8291, section 4), written from the receiving side
async function open(body, ua, auth) {
  const salt = body.slice(0, 16), idlen = body[20], asPub = body.slice(21, 21 + idlen), data = body.slice(21 + idlen);
  const uaPub = new Uint8Array(await crypto.subtle.exportKey('raw', ua.publicKey));
  const shared = new Uint8Array(await crypto.subtle.deriveBits({ name: 'ECDH', public: await crypto.subtle.importKey('raw', asPub, { name: 'ECDH', namedCurve: 'P-256' }, false, []) }, ua.privateKey, 256));
  const ikm = await hkdf(auth, shared, cat(enc.encode('WebPush: info\0'), uaPub, asPub), 32);
  const key = await crypto.subtle.importKey('raw', await hkdf(salt, ikm, enc.encode('Content-Encoding: aes128gcm\0'), 16), 'AES-GCM', false, ['decrypt']);
  const plain = new Uint8Array(await crypto.subtle.decrypt({ name: 'AES-GCM', iv: await hkdf(salt, ikm, enc.encode('Content-Encoding: nonce\0'), 12) }, key, data));
  assert.equal(plain[plain.length - 1], 2, 'the last record ends with its delimiter');
  return new TextDecoder().decode(plain.slice(0, -1));
}
const browser = async () => { const ua = await crypto.subtle.generateKey({ name: 'ECDH', namedCurve: 'P-256' }, true, ['deriveBits']); const auth = crypto.getRandomValues(new Uint8Array(16));
  return { ua, auth, sub: { endpoint: 'https://fcm.googleapis.com/fcm/send/abc', p256dh: b64u(await crypto.subtle.exportKey('raw', ua.publicKey)), auth: b64u(auth) } }; };
const district = async () => { const k = await crypto.subtle.generateKey({ name: 'ECDSA', namedCurve: 'P-256' }, true, ['sign', 'verify']);
  return { k, keys: { publicKey: b64u(await crypto.subtle.exportKey('raw', k.publicKey)), privateKey: (await crypto.subtle.exportKey('jwk', k.privateKey)).d, subject: 'mailto:it@district.example' } }; };

test('the browser the message is for can open it, and no other', async () => {
  const b = await browser(), other = await browser();
  const body = await encrypt('{"title":"Work Order Stack","body":"A work order is waiting to be assigned"}', b.sub.p256dh, b.sub.auth);
  assert.equal(body[20], 65); assert.deepEqual([...body.slice(16, 20)], [0, 0, 16, 0]);
  assert.match(await open(body, b.ua, b.auth), /waiting to be assigned/);
  await assert.rejects(open(body, other.ua, other.auth));
  await assert.rejects(encrypt('x', 'AAAA', b.sub.auth), /Not a push subscription key/);
});

test('the request is signed for that push service and expires within a day', async () => {
  const d = await district(), h = await vapid('https://fcm.googleapis.com/fcm/send/abc', d.keys, 1_800_000_000_000);
  const [, jwt, k] = h.match(/^vapid t=([^,]+), k=(.+)$/); const [head, claims, sig] = jwt.split('.');
  assert.equal(k, d.keys.publicKey);
  assert.deepEqual(JSON.parse(new TextDecoder().decode(unb64u(claims))), { aud: 'https://fcm.googleapis.com', exp: 1_800_000_000 + 43200, sub: 'mailto:it@district.example' });
  assert.ok(await crypto.subtle.verify({ name: 'ECDSA', hash: 'SHA-256' }, d.k.publicKey, unb64u(sig), enc.encode(`${head}.${claims}`)));
});

test('only a browser maker\'s push service is called', async () => {
  for (const ok of ['https://fcm.googleapis.com/fcm/send/x', 'https://updates.push.services.mozilla.com/wpush/v2/x', 'https://web.push.apple.com/x', 'https://wns2-by3p.notify.windows.com/w/?token=x']) assert.ok(endpointOk(ok), ok);
  for (const bad of ['http://fcm.googleapis.com/x', 'https://10.0.0.5/x', 'https://localhost/x', 'https://evil.example/fcm.googleapis.com', 'https://googleapis.com.evil.example/x', 'https://user@fcm.googleapis.com/x', 'https://fcm.googleapis.com:8443/x', 'nonsense']) assert.ok(!endpointOk(bad), bad);
  const b = await browser(), d = await district(); let called = 0;
  const r = await send({ ...b.sub, endpoint: 'https://169.254.169.254/latest' }, 'x', d.keys, async () => { called++; return { status: 201 }; });
  assert.ok(!r.ok && r.gone && called === 0, 'an address that is not a push service is dropped without a request');
});

test('a sent message carries the headers a push service asks for, and a dropped subscription is reported', async () => {
  const b = await browser(), d = await district(); let seen;
  const r = await send(b.sub, 'hello', d.keys, async (url, o) => { seen = { url, o }; return { status: 201 }; });
  assert.ok(r.ok && !r.gone); assert.equal(seen.o.headers['Content-Encoding'], 'aes128gcm'); assert.match(seen.o.headers.Authorization, /^vapid t=/);
  assert.equal(await open(seen.o.body, b.ua, b.auth), 'hello');
  assert.ok((await send(b.sub, 'hello', d.keys, async () => ({ status: 410 }))).gone);
});
