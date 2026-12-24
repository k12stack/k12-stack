// Sending a district's sealed backup to its own Google Drive or OneDrive (migration 0725, docs/design/backups-and-mfa.md
// › Part 3). Plain JavaScript and fetch, so Node tests it as Deno runs it; no SDK, no new package.
//
// Google Drive: scope drive.file only. The job can see and delete only files it made itself; it keeps them in a folder
// it made, "K12 Stack backups", found again by a tag on the folder (so the district may rename it or move it).
// OneDrive: scope Files.ReadWrite.AppFolder only. The job can see only its own app folder (Apps/<K12 Stack's app name>).
// Both sign in once for the district through K12 Stack's own app registration (GOOGLE_BACKUP_CLIENT_ID and _SECRET,
// MS_BACKUP_CLIENT_ID and _SECRET); the district's refresh token is kept encrypted on the server. Microsoft hands back
// a new refresh token on every use, which the caller saves.
//
// Every call goes through the outbound gate (purpose district_system for the district's own drive, credentials for the
// sign-in), and what goes out is already sealed to the district's own backup keys. Errors say which step and the
// service's status, never a token and never what a service wrote back.

import { outboundFetch } from './outbound.js';

export const NAME = /^k12stack-backup-\d{8}-\d{4}-[0-9a-f]{8}\.k12b$/;
export const PROVIDERS = {
  google_drive: {
    authorize: 'https://accounts.google.com/o/oauth2/v2/auth',
    token: 'https://oauth2.googleapis.com/token',
    api: 'https://www.googleapis.com',
    scope: 'https://www.googleapis.com/auth/drive.file',
    name: 'Google Drive',
  },
  onedrive: {
    // "common": a district's Microsoft 365 (work or school) account; a personal Microsoft account works too.
    authorize: 'https://login.microsoftonline.com/common/oauth2/v2.0/authorize',
    token: 'https://login.microsoftonline.com/common/oauth2/v2.0/token',
    api: 'https://graph.microsoft.com',
    scope: 'offline_access Files.ReadWrite.AppFolder',
    name: 'OneDrive',
  },
};

export class SignInError extends Error {}

const b64url = (bytes) => { let s = ''; for (const b of bytes) s += String.fromCharCode(b); return btoa(s).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, ''); };
const hex = (bytes) => [...bytes].map((b) => b.toString(16).padStart(2, '0')).join('');
export const sha256hex = async (text) => hex(new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(text))));

/** A state for one sign-in: "<district>.<random>", and a PKCE verifier and its challenge. */
export async function newSignIn(org) {
  const state = `${org}.${b64url(crypto.getRandomValues(new Uint8Array(24)))}`;
  const verifier = b64url(crypto.getRandomValues(new Uint8Array(48)));
  const challenge = b64url(new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(verifier))));
  return { state, verifier, challenge, stateHash: await sha256hex(state) };
}

/** Where to send the person to sign in for the district. */
export function authorizeUrl(kind, { clientId, redirectUri }, { state, challenge }) {
  const p = PROVIDERS[kind];
  if (!p || !clientId || !redirectUri) throw new Error('This kind of place is not set up on this server.');
  const q = new URLSearchParams({ client_id: clientId, redirect_uri: redirectUri, response_type: 'code', scope: p.scope, state,
    code_challenge: challenge, code_challenge_method: 'S256' });
  if (kind === 'google_drive') { q.set('access_type', 'offline'); q.set('prompt', 'consent'); q.set('include_granted_scopes', 'false'); }
  if (kind === 'onedrive') q.set('prompt', 'select_account');
  return `${p.authorize}?${q}`;
}

async function tokenCall(kind, form, { fetchFn, urls = {} } = {}) {
  const p = PROVIDERS[kind];
  const res = await outboundFetch(urls.token || p.token, { method: 'POST', headers: { 'Content-Type': 'application/x-www-form-urlencoded' }, body: new URLSearchParams(form) },
                                  { purpose: 'credentials', fetchFn, allowPrivate: !!urls.token });
  const j = await res.json().catch(() => ({}));
  if (!res.ok || !j.access_token) {
    throw new SignInError(j.error === 'invalid_grant'
      ? `The district's ${p.name} sign-in has expired or was turned off. Sign in again in Core › Backups.`
      : `${p.name} refused the sign-in (${j.error || res.status}).`);
  }
  return j;
}

/** The browser came back with a code: trade it (and the verifier) for the district's refresh token. */
export async function exchangeCode(kind, cfg, code, verifier, opts = {}) {
  const j = await tokenCall(kind, { client_id: cfg.clientId, client_secret: cfg.clientSecret, code, code_verifier: verifier,
                                    redirect_uri: cfg.redirectUri, grant_type: 'authorization_code', ...(kind === 'onedrive' ? { scope: PROVIDERS.onedrive.scope } : {}) }, opts);
  if (!j.refresh_token) throw new SignInError(`${PROVIDERS[kind].name} gave no lasting sign-in. Sign in again and allow offline access.`);
  return { refresh_token: j.refresh_token };
}

async function access(kind, cfg, refreshToken, opts) {
  return tokenCall(kind, { client_id: cfg.clientId, client_secret: cfg.clientSecret, refresh_token: refreshToken, grant_type: 'refresh_token',
                           ...(kind === 'onedrive' ? { scope: PROVIDERS.onedrive.scope } : {}) }, opts);
}

/** Which of these names to delete so that only the newest `keep` remain. Names that aren't the job's are never listed. */
export function toPrune(names, keep) {
  return [...new Set(names.filter((n) => NAME.test(n)))].sort().reverse().slice(Math.max(1, keep));
}

/**
 * Send one sealed backup to the district's Google Drive or OneDrive, then delete the job's own copies past `keep`.
 * Returns {bytes, deleted, refresh_token (when the service handed back a new one)}.
 */
export async function sendToCloud(kind, cfg, refreshToken, bytes, name, keep, { fetchFn, urls = {} } = {}) {
  const p = PROVIDERS[kind];
  if (!p) throw new Error('Unknown kind of place.');
  if (!NAME.test(name)) throw new Error('Only a sealed backup file is sent.');
  const t = await access(kind, cfg, refreshToken, { fetchFn, urls });
  const api = urls.api || p.api;
  const gate = (u, init) => outboundFetch(u, init, { purpose: 'district_system', fetchFn, allowPrivate: !!urls.api });
  const auth = { Authorization: `Bearer ${t.access_token}` };
  const call = async (u, init = {}, step) => {
    const r = await gate(u, { ...init, headers: { ...auth, ...(init.headers || {}) } });
    if (r.status === 401 || r.status === 403) throw new SignInError(`${p.name} refused the district's sign-in while trying to ${step}. Sign in again in Core › Backups.`);
    if (!r.ok) throw new Error(`${p.name} answered ${r.status} while trying to ${step}.`);
    return r.status === 204 ? null : r.json();
  };
  let deleted = 0;
  if (kind === 'google_drive') {
    const find = async (q) => {
      const out = []; let page = '';
      do {
        const j = await call(`${api}/drive/v3/files?spaces=drive&pageSize=1000&q=${encodeURIComponent(q)}&fields=${encodeURIComponent('nextPageToken,files(id,name)')}${page ? '&pageToken=' + encodeURIComponent(page) : ''}`, {}, 'list the folder');
        out.push(...(j.files || [])); page = j.nextPageToken || '';
      } while (page);
      return out;
    };
    let [folder] = await find("mimeType='application/vnd.google-apps.folder' and appProperties has { key='k12stack' and value='backup_folder' } and trashed=false");
    if (!folder) folder = await call(`${api}/drive/v3/files?fields=id`, { method: 'POST', headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ name: 'K12 Stack backups', mimeType: 'application/vnd.google-apps.folder', appProperties: { k12stack: 'backup_folder' } }) }, 'make the folder');
    const meta = { name, parents: [folder.id], appProperties: { k12stack: 'backup' }, description: 'Sealed K12 Stack district backup. It opens only with the district\'s backup private key.' };
    const boundary = 'k12stack' + hex(crypto.getRandomValues(new Uint8Array(12)));
    const head = new TextEncoder().encode(`--${boundary}\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n${JSON.stringify(meta)}\r\n--${boundary}\r\nContent-Type: application/octet-stream\r\n\r\n`);
    const tail = new TextEncoder().encode(`\r\n--${boundary}--\r\n`);
    const body = new Uint8Array(head.length + bytes.length + tail.length); body.set(head); body.set(bytes, head.length); body.set(tail, head.length + bytes.length);
    // One request (multipart) for files up to Google's simple-upload size; bigger backups go up in resumable parts.
    let made;
    if (bytes.length <= 5 * 1024 * 1024) {
      made = await call(`${api}/upload/drive/v3/files?uploadType=multipart&fields=id,size`, { method: 'POST', headers: { 'Content-Type': `multipart/related; boundary=${boundary}` }, body }, 'upload the copy');
    } else {
      const start = await gate(`${api}/upload/drive/v3/files?uploadType=resumable&fields=id,size`, { method: 'POST',
        headers: { ...auth, 'Content-Type': 'application/json; charset=UTF-8', 'X-Upload-Content-Type': 'application/octet-stream', 'X-Upload-Content-Length': String(bytes.length) },
        body: JSON.stringify(meta) });
      if (start.status === 401 || start.status === 403) throw new SignInError(`${p.name} refused the district's sign-in while trying to start the upload. Sign in again in Core › Backups.`);
      const where = start.headers.get('location');
      if (!start.ok || !where || !where.startsWith(api + '/')) throw new Error(`${p.name} answered ${start.status} while trying to start the upload.`);
      const STEP = 32 * 256 * 1024;
      let at = 0;
      while (!made) {
        const end = Math.min(at + STEP, bytes.length);
        const r = await gate(where, { method: 'PUT', headers: { 'Content-Range': `bytes ${at}-${end - 1}/${bytes.length}` }, body: bytes.subarray(at, end) });
        if (r.status === 308) { const got = /bytes=0-(\d+)/.exec(r.headers.get('range') || ''); at = got ? Number(got[1]) + 1 : end; continue; }
        if (!r.ok) throw new Error(`${p.name} answered ${r.status} while trying to upload a part.`);
        made = await r.json();
      }
    }
    if (Number(made.size) !== bytes.length) throw new Error(`${p.name} holds ${made.size} bytes of a ${bytes.length}-byte copy.`);
    const mine = await find("appProperties has { key='k12stack' and value='backup' } and trashed=false");
    const gone = new Set(toPrune(mine.map((f) => f.name), keep));
    for (const f of mine) if (gone.has(f.name) && NAME.test(f.name)) { await call(`${api}/drive/v3/files/${encodeURIComponent(f.id)}`, { method: 'DELETE' }, 'delete an old copy'); deleted++; }
  } else {
    const root = `${api}/v1.0/me/drive/special/approot`;
    const s = await call(`${root}:/${encodeURIComponent(name)}:/createUploadSession`, { method: 'POST', headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ item: { '@microsoft.graph.conflictBehavior': 'replace', name } }) }, 'start the upload');
    if (typeof s?.uploadUrl !== 'string' || !s.uploadUrl.startsWith('https://') && !urls.api) throw new Error(`${p.name} gave no upload address.`);
    const STEP = 32 * 320 * 1024;
    let at = 0, made = null;
    while (!made) {
      const end = Math.min(at + STEP, bytes.length);
      // The upload address carries its own permission: the sign-in is not sent with it.
      const r = await gate(s.uploadUrl, { method: 'PUT', headers: { 'Content-Range': `bytes ${at}-${end - 1}/${bytes.length}` }, body: bytes.subarray(at, end) });
      if (r.status === 202) { const j = await r.json(); at = Number(String(j.nextExpectedRanges?.[0] ?? end).split('-')[0]); continue; }
      if (!r.ok) throw new Error(`${p.name} answered ${r.status} while trying to upload a part.`);
      made = await r.json();
    }
    if (Number(made.size) !== bytes.length) throw new Error(`${p.name} holds ${made.size} bytes of a ${bytes.length}-byte copy.`);
    const mine = []; let next = `${root}/children?$select=id,name,file&$top=200`;
    for (let i = 0; next && i < 100; i++) {
      if (!next.startsWith(api + '/')) throw new Error(`${p.name} sent a next page somewhere else.`);
      const j = await call(next, {}, 'list the folder');
      mine.push(...(j.value || []).filter((f) => f.file)); next = j['@odata.nextLink'] || '';
    }
    const gone = new Set(toPrune(mine.map((f) => f.name), keep));
    for (const f of mine) if (gone.has(f.name) && NAME.test(f.name)) { await call(`${api}/v1.0/me/drive/items/${encodeURIComponent(f.id)}`, { method: 'DELETE' }, 'delete an old copy'); deleted++; }
  }
  return { bytes: bytes.length, deleted, refresh_token: t.refresh_token && t.refresh_token !== refreshToken ? t.refresh_token : null };
}
