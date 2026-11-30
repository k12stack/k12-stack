// LTI 1.3 for K12 Stack as the platform: signing launches, verifying tools, and the small parsers the Edge Function needs.
// Plain JavaScript on Web Crypto, so it runs the same in Deno (the Edge Function) and Node (the tests).
// Specs: 1EdTech LTI Core 1.3, LTI Advantage (AGS 2.0, NRPS 2.0), IMS Security Framework 1.0.

const enc = new TextEncoder();
const ALG = { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' };

export function b64url(bytes) {
  const b = bytes instanceof Uint8Array ? bytes : new Uint8Array(bytes);
  let s = '';
  for (const x of b) s += String.fromCharCode(x);
  return btoa(s).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}
export function b64urlDecode(s) {
  const pad = s.replace(/-/g, '+').replace(/_/g, '/') + '==='.slice((s.length + 3) % 4);
  const bin = atob(pad);
  return Uint8Array.from(bin, c => c.charCodeAt(0));
}
const jsonPart = o => b64url(enc.encode(JSON.stringify(o)));

/** The public half of the platform key, as published at /jwks. Never includes the private parts. */
export function publicJwk(jwk) {
  if (!jwk || jwk.kty !== 'RSA' || !jwk.n || !jwk.e || !jwk.kid) throw new Error('LTI_PRIVATE_JWK must be an RSA JWK with a kid');
  return { kty: 'RSA', n: jwk.n, e: jwk.e, kid: jwk.kid, alg: 'RS256', use: 'sig' };
}

export async function signJwt(payload, privateJwk) {
  const key = await crypto.subtle.importKey('jwk', { ...privateJwk, alg: 'RS256', ext: true }, ALG, false, ['sign']);
  const head = jsonPart({ alg: 'RS256', typ: 'JWT', kid: privateJwk.kid });
  const body = jsonPart(payload);
  const sig = await crypto.subtle.sign(ALG, key, enc.encode(`${head}.${body}`));
  return `${head}.${body}.${b64url(sig)}`;
}

/** Verifies an RS256 JWT against a JWKS. Checks signature, kid, exp, nbf, and the issuer and audience when given. */
export async function verifyJwt(token, jwks, { iss, aud, now = Math.floor(Date.now() / 1000), leeway = 60 } = {}) {
  const parts = String(token || '').split('.');
  if (parts.length !== 3) throw new Error('malformed token');
  const header = JSON.parse(new TextDecoder().decode(b64urlDecode(parts[0])));
  const payload = JSON.parse(new TextDecoder().decode(b64urlDecode(parts[1])));
  if (header.alg !== 'RS256') throw new Error('only RS256 is accepted');
  const keys = (jwks && jwks.keys) || [];
  const jwk = keys.find(k => k.kid === header.kid) || (keys.length === 1 && !header.kid ? keys[0] : null);
  if (!jwk) throw new Error('no matching key');
  const key = await crypto.subtle.importKey('jwk', { kty: jwk.kty, n: jwk.n, e: jwk.e, alg: 'RS256', ext: true }, ALG, false, ['verify']);
  const ok = await crypto.subtle.verify(ALG, key, b64urlDecode(parts[2]), enc.encode(`${parts[0]}.${parts[1]}`));
  if (!ok) throw new Error('bad signature');
  if (typeof payload.exp !== 'number' || payload.exp + leeway < now) throw new Error('expired');
  if (typeof payload.nbf === 'number' && payload.nbf - leeway > now) throw new Error('not yet valid');
  if (iss !== undefined && payload.iss !== iss) throw new Error('wrong issuer');
  if (aud !== undefined) {
    const auds = Array.isArray(payload.aud) ? payload.aud : [payload.aud];
    if (!auds.includes(aud)) throw new Error('wrong audience');
  }
  return payload;
}

/** The id_token for a launch: the database's claims plus issuer and times (five minutes). */
export function idTokenPayload(claims, iss, now = Math.floor(Date.now() / 1000)) {
  return { ...claims, iss, iat: now, exp: now + 300 };
}

/** The tool's OIDC authentication request (IMS Security Framework 5.1.1.2). Returns the fields or throws. */
export function parseAuthRequest(params) {
  const p = k => (params.get ? params.get(k) : params[k]) ?? '';
  const out = { scope: p('scope'), response_type: p('response_type'), client_id: p('client_id'), redirect_uri: p('redirect_uri'),
    login_hint: p('login_hint'), lti_message_hint: p('lti_message_hint'), state: p('state'), response_mode: p('response_mode'),
    nonce: p('nonce'), prompt: p('prompt') };
  if (!out.scope.split(' ').includes('openid')) throw new Error('invalid_scope');
  if (out.response_type !== 'id_token') throw new Error('unsupported_response_type');
  if (out.response_mode !== 'form_post') throw new Error('invalid_request: response_mode must be form_post');
  if (out.prompt && out.prompt !== 'none') throw new Error('invalid_request: prompt must be none');
  for (const k of ['client_id', 'redirect_uri', 'login_hint', 'nonce']) if (!out[k]) throw new Error(`invalid_request: ${k} is required`);
  if (!/^https:\/\//i.test(out.redirect_uri)) throw new Error('invalid_request: redirect_uri must be https');
  return out;
}

const esc = s => String(s).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
/** A page that posts the launch to the tool. Nothing on it runs except the submit. */
export function formPostHtml(action, fields) {
  if (!/^https:\/\//i.test(action)) throw new Error('form action must be https');
  const inputs = Object.entries(fields).filter(([, v]) => v !== undefined && v !== null && v !== '')
    .map(([k, v]) => `<input type="hidden" name="${esc(k)}" value="${esc(v)}">`).join('');
  return `<!doctype html><meta charset="utf-8"><title>Opening…</title><body>` +
    `<form id="f" method="post" action="${esc(action)}">${inputs}<noscript><button>Continue</button></noscript></form>` +
    `<script>document.getElementById('f').submit()</script></body>`;
}

export const SCOPE = {
  lineitem_ro: 'https://purl.imsglobal.org/spec/lti-ags/scope/lineitem.readonly',
  lineitem: 'https://purl.imsglobal.org/spec/lti-ags/scope/lineitem',
  score: 'https://purl.imsglobal.org/spec/lti-ags/scope/score',
  nrps: 'https://purl.imsglobal.org/spec/lti-nrps/scope/contextmembership.readonly',
};
/** Requested OAuth scopes (space-separated URLs) to the platform's short names */
export function mapScopes(scope) {
  const map = { [SCOPE.lineitem_ro]: 'ags_lineitem', [SCOPE.lineitem]: 'ags_lineitem', [SCOPE.score]: 'ags_score', [SCOPE.nrps]: 'nrps' };
  return [...new Set(String(scope || '').split(/\s+/).map(s => map[s]).filter(Boolean))];
}
export function unmapScopes(names) {
  const back = { ags_lineitem: SCOPE.lineitem_ro, ags_score: SCOPE.score, nrps: SCOPE.nrps };
  return (names || []).map(n => back[n]).filter(Boolean).join(' ');
}

/** An AGS 2.0 score (application/vnd.ims.lis.v1.score+json). Returns normalized fields or throws. */
export function parseScore(body) {
  if (!body || typeof body !== 'object') throw new Error('score must be JSON');
  const { userId, scoreGiven, scoreMaximum, activityProgress, gradingProgress, timestamp, comment } = body;
  if (!userId || typeof userId !== 'string') throw new Error('userId is required');
  if (!timestamp || Number.isNaN(Date.parse(timestamp))) throw new Error('timestamp is required');
  const acts = ['Initialized', 'Started', 'InProgress', 'Submitted', 'Completed'];
  const grades = ['FullyGraded', 'Pending', 'PendingManual', 'Failed', 'NotReady'];
  if (!acts.includes(activityProgress)) throw new Error('activityProgress is not valid');
  if (!grades.includes(gradingProgress)) throw new Error('gradingProgress is not valid');
  if (scoreGiven !== undefined && scoreGiven !== null) {
    if (typeof scoreGiven !== 'number' || scoreGiven < 0) throw new Error('scoreGiven must be a number of 0 or more');
    if (typeof scoreMaximum !== 'number' || scoreMaximum <= 0) throw new Error('scoreMaximum must be positive when scoreGiven is sent');
  }
  return { userId, scoreGiven: scoreGiven ?? null, scoreMaximum: scoreMaximum ?? null, activityProgress, gradingProgress,
    timestamp, comment: typeof comment === 'string' ? comment.slice(0, 1000) : null };
}

/** Random opaque token for a district: <org>.<64 hex>. Only its SHA-256 is stored. */
export function newToken(org) {
  const b = new Uint8Array(32); crypto.getRandomValues(b);
  return `${org}.${[...b].map(x => x.toString(16).padStart(2, '0')).join('')}`;
}
export async function sha256Hex(s) {
  const d = await crypto.subtle.digest('SHA-256', enc.encode(s));
  return [...new Uint8Array(d)].map(x => x.toString(16).padStart(2, '0')).join('');
}
export const orgOf = s => (/^[0-9a-f-]{36}\./.test(String(s || '')) ? String(s).split('.')[0] : null);
