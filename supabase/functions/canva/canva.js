// Canva Connect API helpers for K12 Stack: PKCE, token encryption, and the requests the Edge Function makes.
// Canva uses OAuth 2.0 authorization code with PKCE (SHA-256); the client secret stays on the server.
// Tokens are encrypted here (AES-GCM, TOKEN_ENCRYPTION_KEY) before they reach the database.

const enc = new TextEncoder();
const dec = new TextDecoder();
export const AUTHORIZE_URL = 'https://www.canva.com/api/oauth/authorize';
export const TOKEN_URL = 'https://api.canva.com/rest/v1/oauth/token';
export const API = 'https://api.canva.com/rest/v1';
export const SCOPES = ['design:meta:read', 'design:content:write', 'profile:read'];
export const DESIGN_TYPES = ['presentation', 'doc', 'whiteboard'];

const b64url = b => btoa(String.fromCharCode(...new Uint8Array(b))).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
const fromB64 = s => Uint8Array.from(atob(s.replace(/-/g, '+').replace(/_/g, '/') + '==='.slice((s.length + 3) % 4)), c => c.charCodeAt(0));

export function randomString(bytes = 32) { const b = new Uint8Array(bytes); crypto.getRandomValues(b); return b64url(b); }
export async function pkce() {
  const verifier = randomString(48);
  const challenge = b64url(await crypto.subtle.digest('SHA-256', enc.encode(verifier)));
  return { verifier, challenge };
}
export function authorizeUrl({ clientId, redirectUri, challenge, state }) {
  const q = new URLSearchParams({ code_challenge: challenge, code_challenge_method: 's256', scope: SCOPES.join(' '), response_type: 'code',
    client_id: clientId, state, redirect_uri: redirectUri });
  return `${AUTHORIZE_URL}?${q}`;
}

async function aesKey(secret) {
  const raw = fromB64(secret);
  if (raw.length !== 32) throw new Error('TOKEN_ENCRYPTION_KEY must be 32 random bytes, base64');
  return crypto.subtle.importKey('raw', raw, 'AES-GCM', false, ['encrypt', 'decrypt']);
}
export async function encrypt(plain, secret) {
  const iv = crypto.getRandomValues(new Uint8Array(12));
  const ct = await crypto.subtle.encrypt({ name: 'AES-GCM', iv }, await aesKey(secret), enc.encode(plain));
  return `v1.${b64url(iv)}.${b64url(ct)}`;
}
export async function decrypt(box, secret) {
  const [v, iv, ct] = String(box || '').split('.');
  if (v !== 'v1' || !iv || !ct) throw new Error('not an encrypted value');
  return dec.decode(await crypto.subtle.decrypt({ name: 'AES-GCM', iv: fromB64(iv) }, await aesKey(secret), fromB64(ct)));
}

/** The body of the token request (code or refresh). Canva authenticates the client with HTTP Basic. */
export function tokenRequest({ clientId, clientSecret, redirectUri, code, verifier, refreshToken }) {
  const body = refreshToken ? new URLSearchParams({ grant_type: 'refresh_token', refresh_token: refreshToken })
    : new URLSearchParams({ grant_type: 'authorization_code', code, code_verifier: verifier, redirect_uri: redirectUri });
  return { url: TOKEN_URL, init: { method: 'POST', body, headers: { 'Content-Type': 'application/x-www-form-urlencoded',
    Authorization: `Basic ${btoa(`${clientId}:${clientSecret}`)}` } } };
}

/** A new design for a library item. Returns the request; the reply's design.urls.edit_url is what the teacher opens. */
export function createDesignRequest({ token, title, type }) {
  if (!DESIGN_TYPES.includes(type)) throw new Error('design type must be presentation, doc or whiteboard');
  const t = String(title || '').trim().slice(0, 255);
  if (!t) throw new Error('give the design a title');
  return { url: `${API}/designs`, init: { method: 'POST', headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({ design_type: { type: 'preset', name: type }, title: t }) } };
}
export function designLink(reply) {
  const d = reply && reply.design;
  const url = d && d.urls && d.urls.edit_url;
  if (!url || !/^https:\/\/(www\.)?canva\.com\/design\//.test(url)) throw new Error('Canva didn\'t return a design address');
  return { name: d.title || 'Canva design', url, id: d.id };
}
/** Only return to the app itself after sign-in */
export function safeReturn(appUrl, to) {
  try { const u = new URL(to, appUrl); return u.origin === new URL(appUrl).origin ? u.toString() : appUrl; } catch { return appUrl; }
}
