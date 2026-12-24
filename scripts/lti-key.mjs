#!/usr/bin/env node
// Makes a key that signs launches of outside tools (supabase/functions/lti). It is printed once and kept nowhere:
//   node scripts/lti-key.mjs            prints LTI_PRIVATE_JWK=... to put in the server's secrets
// How to change keys without breaking anything is in docs/work-orders/2026-12-24-outside-tools.md.
const pair = await crypto.subtle.generateKey({ name: 'RSASSA-PKCS1-v1_5', modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: 'SHA-256' }, true, ['sign', 'verify']);
const { kty, n, e, d, p, q, dp, dq, qi } = await crypto.subtle.exportKey('jwk', pair.privateKey), made = new Date();
const kid = `k12-${made.toISOString().slice(0, 10)}-${[...crypto.getRandomValues(new Uint8Array(4))].map(b => b.toString(16).padStart(2, '0')).join('')}`;
console.log(`LTI_PRIVATE_JWK='${JSON.stringify({ kty, n, e, d, p, q, dp, dq, qi, kid, iat: Math.floor(made / 1000) })}'`);
console.error(`Key ${kid}. Put the line above in the server's secrets and nowhere else: not in a file here, an email or a chat.`);
