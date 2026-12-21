// Sealing and opening district backups (migration 0282, docs/design/backups.md).
// Plain JavaScript and WebCrypto, so the browser, the Edge Function (Deno) and Node (scripts, tests) run the same code.
// app/backupcrypto.js is a copy of this file; backupcrypto.test.mjs checks they match.
//
// A district keeps one or more backup key pairs. The server holds only the public keys, so K12 Stack can seal a backup
// for the district but can never open one.
//
//   public key   "k12bk1:" + base64( X25519 public key (32 bytes) || ML-KEM-768 public key (1184 bytes) )
//   fingerprint  first 16 hex digits of SHA-256 of those 1216 bytes, as ABCD-EF01-2345-6789 (the database computes the same)
//   private key  a small JSON file the district keeps offline (password manager, safe, a USB key in an envelope)
//
// A sealed file (.k12b):
//   "K12B1\n" | header length (4 bytes, big-endian) | header (JSON) | segments
//   header     {v, suite, created, org, backup, schema, segment, nonce_prefix, recipients:[{fp, epk, ct, iv, wrapped}]}
//   segment    length (4 bytes) | AES-256-GCM(data key, nonce = nonce_prefix(8) || counter(4),
//              aad = SHA-256(header) || counter(4) || last(1)) — the last segment is marked, so a cut-off file fails
//   recipient  data key wrapped with AES-256-GCM under HKDF-SHA256( X25519 shared secret || ML-KEM-768 shared secret,
//              salt = ephemeral public key || SHA-256(ML-KEM ciphertext), info = "k12b1 kek " + fingerprint )
// Hybrid: a future quantum computer must break ML-KEM-768 and today's attacker must break X25519; either alone is not
// enough. AES-256 and SHA-256 follow docs/security.md › Post-quantum readiness. The suite name is in every header, so a
// later suite can be added while older files stay readable.
//
// Inside, once opened: gzip of one JSON object per line. The first line describes the backup, then
// {"t": table, "r": row} for every row, then {"end": true, "rows": n, "tables": n}.

import { ml_kem768 } from './vendor/noble-ml-kem768-0.8.0.mjs';

export const SUITE = 'X25519+ML-KEM-768/HKDF-SHA256/AES-256-GCM';
export const MAGIC = new TextEncoder().encode('K12B1\n');
export const SEGMENT = 1024 * 1024;
const PUB_X = 32, PUB_K = 1184;

const enc = new TextEncoder();
export const b64 = (bytes) => { let s = ''; const b = new Uint8Array(bytes); for (let i = 0; i < b.length; i += 0x8000) s += String.fromCharCode(...b.subarray(i, i + 0x8000)); return btoa(s); };
export const unb64 = (text) => Uint8Array.from(atob(text), (c) => c.charCodeAt(0));
const b64url = (bytes) => b64(bytes).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
const unb64url = (text) => unb64(text.replace(/-/g, '+').replace(/_/g, '/') + '==='.slice((text.length + 3) % 4));
const concat = (...parts) => { const out = new Uint8Array(parts.reduce((n, p) => n + p.length, 0)); let o = 0; for (const p of parts) { out.set(p, o); o += p.length; } return out; };
const u32 = (n) => { const b = new Uint8Array(4); new DataView(b.buffer).setUint32(0, n); return b; };
const sha256 = async (bytes) => new Uint8Array(await crypto.subtle.digest('SHA-256', bytes));
const hex = (bytes) => [...bytes].map((x) => x.toString(16).padStart(2, '0')).join('');

/** ABCD-EF01-2345-6789 from the 1216 public-key bytes (the database computes the same in add_backup_key). */
export async function fingerprint(pubBytes) {
  const h = hex(await sha256(pubBytes)).slice(0, 16).toUpperCase();
  return `${h.slice(0, 4)}-${h.slice(4, 8)}-${h.slice(8, 12)}-${h.slice(12, 16)}`;
}

/** The two public keys inside a "k12bk1:" string, or null. */
export function parsePublicKey(text) {
  if (typeof text !== 'string' || !/^k12bk1:[A-Za-z0-9+/]+={0,2}$/.test(text.trim())) return null;
  let raw; try { raw = unb64(text.trim().slice(7)); } catch { return null; }
  if (raw.length !== PUB_X + PUB_K) return null;
  return { raw, x: raw.slice(0, PUB_X), k: raw.slice(PUB_X) };
}

/** A new key pair: {publicKey, fingerprint, privateKey (the JSON text to keep offline)}. */
export async function makeKeyPair(label = 'K12 Stack backup key') {
  const x = await crypto.subtle.generateKey({ name: 'X25519' }, true, ['deriveBits']);
  const xPub = new Uint8Array(await crypto.subtle.exportKey('raw', x.publicKey));
  const xJwk = await crypto.subtle.exportKey('jwk', x.privateKey);
  const k = ml_kem768.keygen();
  const raw = concat(xPub, k.publicKey);
  const publicKey = 'k12bk1:' + b64(raw);
  const fp = await fingerprint(raw);
  const privateKey = JSON.stringify({
    k12stack_backup_private_key: 1, suite: SUITE, label, fingerprint: fp, created: new Date().toISOString(),
    public_key: publicKey, x25519_d: xJwk.d, mlkem768_secret: b64(k.secretKey),
    note: 'Anyone with this file can open the district\'s backups. Keep it offline, and keep a second copy somewhere else.',
  }, null, 1);
  return { publicKey, fingerprint: fp, privateKey };
}

async function kek(ss1, ss2, epk, ct, fp) {
  const ikm = await crypto.subtle.importKey('raw', concat(ss1, ss2), 'HKDF', false, ['deriveKey']);
  return crypto.subtle.deriveKey(
    { name: 'HKDF', hash: 'SHA-256', salt: concat(epk, await sha256(ct)), info: enc.encode('k12b1 kek ' + fp) },
    ikm, { name: 'AES-GCM', length: 256 }, false, ['encrypt', 'decrypt']);
}

/**
 * A sealer for one backup. `keys` are the district's public key strings; `meta` goes in the header in clear
 * ({org, backup, schema}: ids only, never record text). Use: const s = await sealer(keys, meta); out.push(s.head);
 * then out.push(await s.seal(bytes, last)) for each piece of at most SEGMENT bytes, the last one with last = true.
 */
export async function sealer(keys, meta = {}) {
  const parsed = keys.map(parsePublicKey);
  if (!parsed.length || parsed.some((p) => !p)) throw new Error('A backup needs at least one valid backup public key.');
  const dataKeyBytes = crypto.getRandomValues(new Uint8Array(32));
  const dataKey = await crypto.subtle.importKey('raw', dataKeyBytes, 'AES-GCM', false, ['encrypt']);
  const recipients = [];
  for (const p of parsed) {
    const eph = await crypto.subtle.generateKey({ name: 'X25519' }, true, ['deriveBits']);
    const epk = new Uint8Array(await crypto.subtle.exportKey('raw', eph.publicKey));
    const theirs = await crypto.subtle.importKey('raw', p.x, { name: 'X25519' }, false, []);
    const ss1 = new Uint8Array(await crypto.subtle.deriveBits({ name: 'X25519', public: theirs }, eph.privateKey, 256));
    const { cipherText: ct, sharedSecret: ss2 } = ml_kem768.encapsulate(p.k);
    const fp = await fingerprint(p.raw);
    const iv = crypto.getRandomValues(new Uint8Array(12));
    const wrapped = new Uint8Array(await crypto.subtle.encrypt({ name: 'AES-GCM', iv }, await kek(ss1, ss2, epk, ct, fp), dataKeyBytes));
    recipients.push({ fp, epk: b64(epk), ct: b64(ct), iv: b64(iv), wrapped: b64(wrapped) });
  }
  dataKeyBytes.fill(0);
  const noncePrefix = crypto.getRandomValues(new Uint8Array(8));
  const header = enc.encode(JSON.stringify({ v: 1, suite: SUITE, created: new Date().toISOString(), ...meta,
                                             segment: SEGMENT, nonce_prefix: b64(noncePrefix), recipients }));
  const headerHash = await sha256(header);
  let counter = 0, done = false;
  return {
    head: concat(MAGIC, u32(header.length), header),
    fingerprints: recipients.map((r) => r.fp),
    async seal(plain, last = false) {
      if (done) throw new Error('This backup is already sealed.');
      if (plain.length > SEGMENT) throw new Error('A piece is larger than one segment.');
      const iv = concat(noncePrefix, u32(counter));
      const aad = concat(headerHash, u32(counter), new Uint8Array([last ? 1 : 0]));
      const ct = new Uint8Array(await crypto.subtle.encrypt({ name: 'AES-GCM', iv, additionalData: aad }, dataKey, plain));
      counter += 1; if (last) done = true;
      return concat(u32(ct.length), ct);
    },
  };
}

/** Read the header of a sealed file: {header, body} where body is the byte offset of the first segment. */
export function readHeader(bytes) {
  if (bytes.length < MAGIC.length + 4 || MAGIC.some((m, i) => bytes[i] !== m)) throw new Error('This is not a K12 Stack backup file.');
  const n = new DataView(bytes.buffer, bytes.byteOffset + MAGIC.length, 4).getUint32(0);
  const start = MAGIC.length + 4;
  if (n > 1_000_000 || start + n > bytes.length) throw new Error('The backup file is damaged (header).');
  const raw = bytes.subarray(start, start + n);
  const header = JSON.parse(new TextDecoder().decode(raw));
  if (header.v !== 1 || header.suite !== SUITE) throw new Error('This backup uses a format this tool does not know: ' + header.suite);
  return { header, raw, body: start + n };
}

/** Open a sealed file with the district's private key file (its JSON text). Yields the plain bytes, segment by segment. */
export async function* openSegments(bytes, privateKeyText) {
  const key = typeof privateKeyText === 'string' ? JSON.parse(privateKeyText) : privateKeyText;
  if (key?.k12stack_backup_private_key !== 1) throw new Error('That is not a K12 Stack backup private key file.');
  const pub = parsePublicKey(key.public_key);
  const { header, raw, body } = readHeader(bytes);
  const r = header.recipients.find((x) => x.fp === key.fingerprint);
  if (!r) throw new Error(`This backup was not sealed for key ${key.fingerprint}. It was sealed for: ${header.recipients.map((x) => x.fp).join(', ')}.`);
  const mine = await crypto.subtle.importKey('jwk', { kty: 'OKP', crv: 'X25519', d: key.x25519_d, x: b64url(pub.x), ext: true },
                                             { name: 'X25519' }, false, ['deriveBits']);
  const epk = unb64(r.epk), ct = unb64(r.ct);
  const theirs = await crypto.subtle.importKey('raw', epk, { name: 'X25519' }, false, []);
  const ss1 = new Uint8Array(await crypto.subtle.deriveBits({ name: 'X25519', public: theirs }, mine, 256));
  const ss2 = ml_kem768.decapsulate(ct, unb64(key.mlkem768_secret));
  let dataKeyBytes;
  try {
    dataKeyBytes = new Uint8Array(await crypto.subtle.decrypt({ name: 'AES-GCM', iv: unb64(r.iv) }, await kek(ss1, ss2, epk, ct, r.fp), unb64(r.wrapped)));
  } catch { throw new Error('This private key does not open this backup.'); }
  const dataKey = await crypto.subtle.importKey('raw', dataKeyBytes, 'AES-GCM', false, ['decrypt']);
  dataKeyBytes.fill(0);
  const headerHash = await sha256(raw), noncePrefix = unb64(header.nonce_prefix);
  let at = body, counter = 0, sawLast = false;
  while (at < bytes.length) {
    if (sawLast) throw new Error('The backup file has data after its end.');
    if (at + 4 > bytes.length) throw new Error('The backup file is cut off.');
    const n = new DataView(bytes.buffer, bytes.byteOffset + at, 4).getUint32(0);
    if (at + 4 + n > bytes.length) throw new Error('The backup file is cut off.');
    const seg = bytes.subarray(at + 4, at + 4 + n);
    at += 4 + n;
    const isLast = at === bytes.length;
    const iv = concat(noncePrefix, u32(counter));
    let plain;
    try {
      plain = new Uint8Array(await crypto.subtle.decrypt(
        { name: 'AES-GCM', iv, additionalData: concat(headerHash, u32(counter), new Uint8Array([isLast ? 1 : 0])) }, dataKey, seg));
    } catch { throw new Error(isLast ? 'The backup file is cut off or was changed.' : 'The backup file was changed.'); }
    counter += 1; if (isLast) sawLast = true;
    yield plain;
  }
  if (!sawLast) throw new Error('The backup file is cut off.');
}

/** SHA-256 of bytes, as hex (what the database keeps for each backup). */
export const sha256hex = async (bytes) => hex(await sha256(bytes));
