// node --test supabase/functions/_shared/s3.test.mjs
// The SigV4 signature for a PUT to the district's own storage (0289), checked against a separate computation with
// node:crypto for a fixed date, and the request going out only through the outbound gate.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createHash, createHmac } from 'node:crypto';
import { signPut, putObject, uriEncode, amzDate } from './s3.js';

const DATE = new Date('2026-12-21T19:00:00Z');
const BODY = new TextEncoder().encode('sealed bytes');
const args = { endpoint: 'https://nas.district.example:9000', bucket: 'k12-backups', key: 'k12stack/k12stack backup+1.k12b',
  region: 'us-south-1', accessKeyId: 'TESTKEYID', secretAccessKey: 'test-secret-value-123', body: BODY, date: DATE };

test('the signature matches an independent SigV4 computation', async () => {
  const r = await signPut(args);
  const payload = createHash('sha256').update(BODY).digest('hex');
  const canonical = ['PUT', '/k12-backups/k12stack/k12stack%20backup%2B1.k12b', '',
    'content-type:application/octet-stream', 'host:nas.district.example:9000', `x-amz-content-sha256:${payload}`,
    'x-amz-date:20261221T190000Z', '', 'content-type;host;x-amz-content-sha256;x-amz-date', payload].join('\n');
  assert.equal(r.canonical, canonical);
  const scope = '20261221/us-south-1/s3/aws4_request';
  const toSign = ['AWS4-HMAC-SHA256', '20261221T190000Z', scope, createHash('sha256').update(canonical).digest('hex')].join('\n');
  const h = (k, d) => createHmac('sha256', k).update(d).digest();
  const key = h(h(h(h('AWS4' + args.secretAccessKey, '20261221'), 'us-south-1'), 's3'), 'aws4_request');
  const sig = createHmac('sha256', key).update(toSign).digest('hex');
  assert.equal(r.signature, sig);
  assert.equal(r.headers.authorization, `AWS4-HMAC-SHA256 Credential=TESTKEYID/${scope}, SignedHeaders=content-type;host;x-amz-content-sha256;x-amz-date, Signature=${sig}`);
  assert.equal(r.headers['x-amz-content-sha256'], payload, 'the body is signed, never UNSIGNED-PAYLOAD');
  assert.equal(r.url, 'https://nas.district.example:9000/k12-backups/k12stack/k12stack%20backup%2B1.k12b');
  assert.equal(r.headers.host, undefined, 'fetch sets Host');
});

test('encoding and dates follow SigV4', () => {
  assert.equal(uriEncode('a b+c/~_-.é'), 'a%20b%2Bc%2F~_-.%C3%A9');
  assert.deepEqual(amzDate(DATE), { stamp: '20261221T190000Z', day: '20261221' });
});

test('the PUT goes through the gate: https on the hosted server, private addresses only on a district server', async () => {
  const sent = [];
  const fetchFn = async (url, init) => { sent.push([url, init.method]); return { ok: true, status: 200 }; };
  const t = { endpoint: 'https://nas.district.example', bucket: 'b-1', region: 'us-east-1', access_key_id: 'TESTKEYID', secret_access_key: 'test-secret-value-123' };
  await putObject(t, 'x.k12b', BODY, { fetchFn });
  assert.deepEqual(sent, [['https://nas.district.example/b-1/x.k12b', 'PUT']]);
  await assert.rejects(putObject({ ...t, endpoint: 'https://192.168.1.20' }, 'x.k12b', BODY, { fetchFn }), /private network/);
  await putObject({ ...t, endpoint: 'https://192.168.1.20' }, 'x.k12b', BODY, { fetchFn, allowPrivate: true });
  await assert.rejects(putObject(t, 'x.k12b', BODY, { fetchFn: async () => ({ ok: false, status: 500, text: async () => 'echo of request' }) }),
                       /^Error: The district's storage answered 500\.$/);
});
