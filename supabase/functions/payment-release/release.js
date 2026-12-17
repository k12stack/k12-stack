// The Face ID check behind releasing a payment run from the iPhone app (migration 0251).
// The phone signed the district's challenge with a key in its Secure Enclave that signs only after Face ID. This checks
// that signature against the public key the district has on file for that person and phone, and only then lets the
// release run as the signed-in person. Plain JavaScript and WebCrypto, so Node tests it as Deno runs it.
//
//   rpc(name, args):        as the signed-in person (their token): release_proof_input, release_payment_run_verified
//   serviceRpc(name, args): with the service key, only _release_mark_verified
//
// Nothing goes anywhere but the district's own database.

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;

/** Bytes from base64, or null when it isn't base64. */
export const fromBase64 = (text) => {
  if (typeof text !== 'string' || !/^[A-Za-z0-9+/]+={0,2}$/.test(text) || text.length % 4 !== 0) return null;
  try { return Uint8Array.from(atob(text), (c) => c.charCodeAt(0)); } catch { return null; }
};

/**
 * Whether `signature` (64 bytes, r then s, as the phone's CryptoKit gives it) is the phone's signature of `payload`
 * (its UTF-8 bytes, hashed with SHA-256) under `publicKey` (the 65-byte uncompressed P-256 point the phone gave).
 */
export async function verify(publicKey, payload, signature) {
  const key = fromBase64(publicKey);
  const sig = fromBase64(signature);
  if (!key || key.length !== 65 || key[0] !== 4 || !sig || sig.length !== 64 || typeof payload !== 'string' || !payload) return false;
  try {
    const k = await crypto.subtle.importKey('raw', key, { name: 'ECDSA', namedCurve: 'P-256' }, false, ['verify']);
    return await crypto.subtle.verify({ name: 'ECDSA', hash: 'SHA-256' }, k, sig, new TextEncoder().encode(payload));
  } catch {
    return false;
  }
}

const no = (reason) => ({ status: 200, out: { allowed: false, reason } });

/** body: {challenge, signature}. Returns {status, out}; out is what the phone shows. */
export async function release(rpc, serviceRpc, body) {
  const challenge = String(body?.challenge ?? '').toLowerCase();
  const signature = body?.signature;
  if (!UUID.test(challenge) || typeof signature !== 'string') return { status: 400, out: { allowed: false, reason: 'The release check was not sent. Try again.' } };
  const input = await rpc('release_proof_input', { p_challenge: challenge });
  if (!input?.allowed) return no(input?.reason ?? 'That release check is not yours. Look again.');
  if (!(await verify(input.public_key, input.payload, signature))) {
    return no('Face ID did not confirm it was you on this phone. Nothing was released.');
  }
  const marked = await serviceRpc('_release_mark_verified', { p_challenge: challenge });
  if (marked !== true) return no('The release check ran out of time. Nothing was released. Look again.');
  const out = await rpc('release_payment_run_verified', { p_challenge: challenge });
  return { status: 200, out: out ?? { allowed: false, reason: 'Nothing was released.' } };
}
