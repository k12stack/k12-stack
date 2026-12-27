// Putting one file into S3-compatible storage the district owns (migration 0289, the district's own backup copy).
// AWS Signature Version 4 with WebCrypto, path-style addressing (https://<endpoint>/<bucket>/<key>), so it works with
// Amazon S3, MinIO on a district server or NAS, Backblaze B2, Cloudflare R2 and Wasabi alike. The body's SHA-256 is
// signed (x-amz-content-sha256); an unsigned payload is never sent. Plain JavaScript, so Node tests it as Deno runs it.
// The request goes out through the outbound gate as purpose 'district_system' (docs/security.md, Outbound gate): what
// is sent is already sealed to the district's own backup keys.

import { outboundFetch } from './outbound.js';

const enc = new TextEncoder();
const hex = (bytes) => [...new Uint8Array(bytes)].map((b) => b.toString(16).padStart(2, '0')).join('');
export const sha256hex = async (data) => hex(await crypto.subtle.digest('SHA-256', typeof data === 'string' ? enc.encode(data) : data));
const hmac = async (key, data) => new Uint8Array(await crypto.subtle.sign('HMAC',
  await crypto.subtle.importKey('raw', typeof key === 'string' ? enc.encode(key) : key, { name: 'HMAC', hash: 'SHA-256' }, false, ['sign']),
  enc.encode(data)));

// RFC 3986 encoding as SigV4 wants it: everything but A-Z a-z 0-9 - _ . ~ is %XX.
export const uriEncode = (s) => [...enc.encode(String(s))].map((b) => {
  const c = String.fromCharCode(b);
  return /[A-Za-z0-9\-_.~]/.test(c) ? c : '%' + b.toString(16).toUpperCase().padStart(2, '0');
}).join('');

/** 20261221T190000Z and 20261221 for a date. */
export function amzDate(date) {
  const iso = date.toISOString().replace(/[-:]/g, '').replace(/\.\d{3}/, '');
  return { stamp: iso, day: iso.slice(0, 8) };
}

/**
 * The address and headers of a signed PUT. `key` is the object's name inside the bucket ("folder/file.k12b").
 * Returns {url, headers, canonical, toSign} (the last two for tests).
 */
export async function signPut({ endpoint, bucket, key, region = 'us-east-1', accessKeyId, secretAccessKey, body, contentType = 'application/octet-stream', date = new Date() }) {
  const base = new URL(String(endpoint));
  if (base.protocol !== 'https:' && base.protocol !== 'http:') throw new Error('Storage address must be https.');
  const path = '/' + [bucket, ...String(key).split('/')].filter((p) => p !== '').map(uriEncode).join('/');
  const { stamp, day } = amzDate(date);
  const payload = await sha256hex(body);
  const host = base.host;
  const headers = { 'content-type': contentType, host, 'x-amz-content-sha256': payload, 'x-amz-date': stamp };
  const signed = Object.keys(headers).sort();
  const canonical = ['PUT', path, '', ...signed.map((h) => `${h}:${headers[h]}`), '', signed.join(';'), payload].join('\n');
  const scope = `${day}/${region}/s3/aws4_request`;
  const toSign = ['AWS4-HMAC-SHA256', stamp, scope, await sha256hex(canonical)].join('\n');
  let k = await hmac('AWS4' + secretAccessKey, day);
  k = await hmac(k, region); k = await hmac(k, 's3'); k = await hmac(k, 'aws4_request');
  const signature = hex(await hmac(k, toSign));
  const out = { ...headers, authorization: `AWS4-HMAC-SHA256 Credential=${accessKeyId}/${scope}, SignedHeaders=${signed.join(';')}, Signature=${signature}` };
  delete out.host;                       // fetch sets Host itself; it was signed as above
  return { url: `${base.origin}${path}`, headers: out, canonical, toSign, signature };
}

/** PUT the bytes; throws with the storage's status (never its body, which may echo the request). */
export async function putObject(target, key, body, { fetchFn, allowPrivate = false, date } = {}) {
  const req = await signPut({ endpoint: target.endpoint, bucket: target.bucket, key, region: target.region,
                              accessKeyId: target.access_key_id, secretAccessKey: target.secret_access_key, body, date });
  const res = await outboundFetch(req.url, { method: 'PUT', headers: req.headers, body },
                                  { purpose: 'district_system', allowPrivate, fetchFn });
  if (!res.ok) throw new Error(`The district's storage answered ${res.status}.`);
  return { url: req.url };
}

// ------------------------------------------------------------------ listing and deleting (0725: keep only so many copies)
/** A signed request of any method; `query` is an object of query parameters (signed in canonical order). */
export async function signRequest({ method, endpoint, bucket, key = '', query = {}, region = 'us-east-1', accessKeyId, secretAccessKey, body = new Uint8Array(), date = new Date() }) {
  const base = new URL(String(endpoint));
  if (base.protocol !== 'https:' && base.protocol !== 'http:') throw new Error('Storage address must be https.');
  const path = '/' + [bucket, ...String(key).split('/')].filter((p) => p !== '').map(uriEncode).join('/');
  const qs = Object.keys(query).sort().map((k) => `${uriEncode(k)}=${uriEncode(query[k])}`).join('&');
  const { stamp, day } = amzDate(date);
  const payload = await sha256hex(body);
  const headers = { host: base.host, 'x-amz-content-sha256': payload, 'x-amz-date': stamp };
  const signed = Object.keys(headers).sort();
  const canonical = [method, path, qs, ...signed.map((h) => `${h}:${headers[h]}`), '', signed.join(';'), payload].join('\n');
  const scope = `${day}/${region}/s3/aws4_request`;
  const toSign = ['AWS4-HMAC-SHA256', stamp, scope, await sha256hex(canonical)].join('\n');
  let k = await hmac('AWS4' + secretAccessKey, day);
  k = await hmac(k, region); k = await hmac(k, 's3'); k = await hmac(k, 'aws4_request');
  const out = { ...headers, authorization: `AWS4-HMAC-SHA256 Credential=${accessKeyId}/${scope}, SignedHeaders=${signed.join(';')}, Signature=${hex(await hmac(k, toSign))}` };
  delete out.host;
  return { url: `${base.origin}${path}${qs ? '?' + qs : ''}`, headers: out };
}

/** Object names under a folder (ListObjectsV2, every page). Names only; sizes are not needed to keep the newest. */
export async function listObjects(target, prefix, { fetchFn, allowPrivate = false } = {}) {
  const names = [];
  let token = '';
  for (let page = 0; page < 100; page++) {
    const query = { 'list-type': '2', prefix: prefix ? prefix + '/' : '', ...(token ? { 'continuation-token': token } : {}) };
    const req = await signRequest({ method: 'GET', endpoint: target.endpoint, bucket: target.bucket, query, region: target.region,
                                    accessKeyId: target.access_key_id, secretAccessKey: target.secret_access_key });
    const res = await outboundFetch(req.url, { method: 'GET', headers: req.headers }, { purpose: 'district_system', allowPrivate, fetchFn });
    if (!res.ok) throw new Error(`The district's storage answered ${res.status}.`);
    const xml = await res.text();
    for (const m of xml.matchAll(/<Key>([^<]*)<\/Key>/g)) names.push(m[1].replace(/&amp;/g, '&').replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&quot;/g, '"').replace(/&apos;/g, "'"));
    const next = /<NextContinuationToken>([^<]*)<\/NextContinuationToken>/.exec(xml);
    if (!/<IsTruncated>true<\/IsTruncated>/.test(xml) || !next) break;
    token = next[1];
  }
  return names;
}

export async function deleteObject(target, key, { fetchFn, allowPrivate = false } = {}) {
  const req = await signRequest({ method: 'DELETE', endpoint: target.endpoint, bucket: target.bucket, key, region: target.region,
                                  accessKeyId: target.access_key_id, secretAccessKey: target.secret_access_key });
  const res = await outboundFetch(req.url, { method: 'DELETE', headers: req.headers }, { purpose: 'district_system', allowPrivate, fetchFn });
  if (!res.ok && res.status !== 404) throw new Error(`The district's storage answered ${res.status}.`);
}
