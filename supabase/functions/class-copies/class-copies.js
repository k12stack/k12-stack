// A copy of a Google or Microsoft file for each student (0688, docs/work-orders/2026-12-24-google-and-microsoft-copies.md).
// Everything the server function does, with what it touches handed in (the database, the outside call, the clock), so the tests
// play Google and Microsoft themselves. index.ts only connects it. Nothing here runs until a district's own registration, the
// System Architect and district policy allow it: the database is asked first, every time (_copies_closed).
//
//   start      (signed in)  {assignment, provider, from: 'web' | 'phone'} -> the sign-in address (OAuth 2.0 with PKCE)
//   callback   (from Google or Microsoft) -> keeps the sign-in, encrypted, for the person who began it, and goes back to K12 Stack
//   finish     (signed in)  {handle} -> the same person is back: the sign-in is theirs, and the Google file they picked is the one
//   files      (signed in)  {assignment, q} -> the teacher's own Word, Excel and PowerPoint files, by name (Microsoft)
//   choose     (signed in)  {assignment, provider, file} -> that file is the one
//   go         (signed in)  {assignment} -> does the next few things on the list and says how it stands
//   scheduled  (the database, x-k12-kick) -> what is left over, students who turned in, and sign-ins to end
//
// What leaves: the id of the teacher's file, a name for each copy (the file's own name through the outbound screen, and a number),
// and a student's school email address with the one call that shares their copy. The student's name only when district policy lists
// student_names. What is written in a file is never read, and nothing in it comes to K12 Stack.
import { pkce, randomString, encrypt, decrypt, safeReturn } from '../canva/canva.js';
import { kickAllowed } from '../_shared/kick.js';
import { outboundFetch, screen, OutboundRefused } from '../_shared/outbound.js';

export const GOOGLE = 'google_files', MICROSOFT = 'microsoft_files';
const DRIVE = 'https://www.googleapis.com/drive/v3', GRAPH = 'https://graph.microsoft.com/v1.0';
export const SCOPE = { [GOOGLE]: 'https://www.googleapis.com/auth/drive.file', [MICROSOFT]: 'offline_access https://graph.microsoft.com/Files.ReadWrite' };
const MIME = {
  'application/vnd.google-apps.document': 'doc', 'application/vnd.google-apps.spreadsheet': 'sheet', 'application/vnd.google-apps.presentation': 'slides',
  'application/vnd.openxmlformats-officedocument.wordprocessingml.document': 'word', 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet': 'excel',
  'application/vnd.openxmlformats-officedocument.presentationml.presentation': 'powerpoint',
};
const EXT = { docx: 'word', xlsx: 'excel', pptx: 'powerpoint' };
export const kindOf = (name, mime) => MIME[mime] || EXT[(String(name || '').match(/\.([a-z]+)$/i) || [])[1]?.toLowerCase()] || null;
const NAMES = { [GOOGLE]: 'Google', [MICROSOFT]: 'Microsoft' };
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const ID = /^[A-Za-z0-9!_.~-]{1,200}$/;
const TENANT = /^(?:[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}|[a-z0-9-]+(?:\.[a-z0-9-]+)+)$/i;       // one district's own, never "common"

/** What went wrong, as a short code the database puts into words (_copy_why). again: trying by itself may help. */
export class Trouble extends Error { constructor(why, again = true) { super(why); this.why = why; this.again = again; } }

/** What an answer that isn't a yes means */
export function troubleOf(provider, status, body) {
  const e = body?.error || {}, reason = String(e.errors?.[0]?.reason || e.code || ''), said = `${reason} ${e.message || ''}`;
  if (status === 401) return new Trouble('sign_in');
  if (status === 404 || status === 410) return new Trouble('gone', false);
  if (status === 429 || /rateLimitExceeded|sharingRateLimit|activityLimitReached|tooManyRequests/i.test(said)) return new Trouble('busy');
  if (status === 507 || /storageQuotaExceeded|quotaLimitReached|insufficientStorage/i.test(said)) return new Trouble('full', false);
  if (/invalidSharingRequest|exchangeInvalidUser|noResolvedUsers|sharingFailed|no google account|could not be resolved/i.test(said)) return new Trouble('no_account', false);
  if (status === 423 || status >= 500) return new Trouble('no_answer');
  if (status === 403) return new Trouble('not_allowed', false);
  return new Trouble('other', status === 409);
}

/** pick: Google shows its file picker in the same step. Without it, a teacher whose copies are already there only signs in again. */
export function signInAddress({ provider, client, redirect, challenge, state, pick = true }) {
  const q = { client_id: client.client_id, redirect_uri: redirect, response_type: 'code', scope: SCOPE[provider], state, code_challenge: challenge, code_challenge_method: 'S256' };
  if (provider === GOOGLE) return 'https://accounts.google.com/o/oauth2/v2/auth?' + new URLSearchParams({ ...q, access_type: 'offline', prompt: 'consent', ...(pick ? { trigger_onepick: 'true', mimetypes: Object.keys(MIME).join(',') } : {}) });
  if (!TENANT.test(client.tenant_id || '')) throw new Trouble('setup', false);
  return `https://login.microsoftonline.com/${client.tenant_id}/oauth2/v2.0/authorize?` + new URLSearchParams({ ...q, response_mode: 'query', prompt: 'select_account' });
}

export function tokenRequest({ provider, client, secret, redirect, code, verifier, refresh }) {
  const body = new URLSearchParams({ client_id: client.client_id, client_secret: secret, ...(refresh ? { grant_type: 'refresh_token', refresh_token: refresh } : { grant_type: 'authorization_code', code, code_verifier: verifier, redirect_uri: redirect }) });
  if (provider === MICROSOFT) { if (!TENANT.test(client.tenant_id || '')) throw new Trouble('setup', false); body.set('scope', SCOPE[MICROSOFT]); }
  return { url: provider === GOOGLE ? 'https://oauth2.googleapis.com/token' : `https://login.microsoftonline.com/${client.tenant_id}/oauth2/v2.0/token`, init: { method: 'POST', headers: { 'Content-Type': 'application/x-www-form-urlencoded' }, body } };
}

/** A copy's name: the file's own name, a number, and the ending Office needs. Characters a drive refuses are left out. */
export function copyName(title, number, ending = '', student = null) {
  return [clean(title) || 'Class work', String(number).padStart(2, '0'), student && clean(student)].filter(Boolean).join(' ').slice(0, 180) + ending;
}
const clean = s => String(s || '').replace(/["*:<>?/\\|#%~\u0000-\u001f]/g, ' ').replace(/\s+/g, ' ').trim().replace(/^\.+|\.+$/g, '').slice(0, 120);
export const endingOf = name => (String(name || '').match(/\.(?:docx|xlsx|pptx)$/i) || [''])[0];
/** The handed over address of a Microsoft copy in the making is asked with no sign-in, and only at Microsoft */
export const monitorOk = url => { try { const u = new URL(url); return u.protocol === 'https:' && !u.port && !u.username && /(^|\.)(sharepoint\.com|onedrive\.com|graph\.microsoft\.com)$/i.test(u.hostname); } catch { return false; } };
const redirectOk = url => { try { const u = new URL(url); return u.protocol === 'https:' && /\/class-copies\/callback$/.test(u.pathname) && !u.search && !u.hash; } catch { return false; } };

// deps: env(name), service.rpc(name, args) and service.districts(), asPerson(authorization).rpc(name, args), fetchFn, now(), wait(ms)
export function classCopies(deps) {
  const { env, service, asPerson } = deps, now = deps.now || (() => Date.now()), wait = deps.wait || (ms => new Promise(r => setTimeout(r, ms)));
  const ask = async (db, fn, args = {}) => { const { data, error } = await db.rpc(fn, args); if (error) throw new Error('The database didn\'t answer.'); return data; };
  const key = () => env('TOKEN_ENCRYPTION_KEY');
  const origin = env('ALLOWED_ORIGIN');
  const cors = { 'Access-Control-Allow-Origin': origin, 'Access-Control-Allow-Headers': 'authorization, content-type, apikey, x-client-info', 'Access-Control-Allow-Methods': 'POST, OPTIONS', Vary: 'Origin' };
  const reply = (status, body) => new Response(JSON.stringify(body), { status, headers: { ...cors, 'Content-Type': 'application/json', 'Cache-Control': 'no-store' } });
  const no = (words, status = 403, why = null) => reply(status, { allowed: false, error: words, reason: words, ...(why ? { why } : {}) });

  // ------------------------------------------------------------------ the outside call: the only way out of this file
  async function out(url, init, opts) {
    try { return await outboundFetch(url, { ...init, redirect: 'manual', signal: AbortSignal.timeout(45_000) }, { ...opts, fetchFn: deps.fetchFn }); }
    catch (e) { if (e instanceof OutboundRefused) throw e; throw new Trouble('no_answer'); }
  }
  const json = r => r.json().catch(() => ({}));

  // The district's registration and its secret. A server that holds several districts keeps one secret for each: the name with the
  // first eight characters of the district's id after it. The plain name is for a server that holds one.
  async function registration(org, provider) {
    const client = await ask(service, 'class_copies_client', { p_org: org, p_provider: provider });
    if (!client?.allowed) throw new Trouble('off');
    const base = provider === GOOGLE ? 'GOOGLE_FILES_CLIENT_SECRET' : 'MICROSOFT_FILES_CLIENT_SECRET', secret = env(`${base}_${String(org).slice(0, 8).toUpperCase()}`) || env(base);
    if (!secret || !key() || !redirectOk(env('CLASS_COPIES_REDIRECT_URI'))) throw new Trouble('setup', false);
    return { client, secret, redirect: env('CLASS_COPIES_REDIRECT_URI') };
  }
  const sealed = async t => ({ access: await encrypt(t.access_token, key()), refresh: t.refresh_token ? await encrypt(t.refresh_token, key()) : null, expires: new Date(now() + (Number(t.expires_in) || 3600) * 1000).toISOString() });

  // A teacher's sign-in, made new when it has run out. fresh: the service just refused the one we had.
  async function token(org, person, provider, fresh = false) {
    const t = await ask(service, 'oauth_tokens_get', { p_org: org, p_person: person, p_provider: provider });
    if (!t?.allowed) throw new Trouble('sign_in');
    try {
      if (!fresh && t.expires_at && Date.parse(t.expires_at) > now() + 60_000) return await decrypt(t.access_enc, key());
      if (!t.refresh_enc) throw new Trouble('sign_in');
      const reg = await registration(org, provider), q = tokenRequest({ provider, ...reg, refresh: await decrypt(t.refresh_enc, key()) });
      const r = await out(q.url, q.init, { purpose: 'credentials' }), body = await json(r);
      if (!r.ok || !body.access_token) throw /invalid_client|unauthorized_client/.test(body.error || '') ? new Trouble('setup', false) : r.status >= 500 || r.status === 429 ? new Trouble('no_answer') : new Trouble('sign_in');
      const s = await sealed(body);
      await ask(service, 'oauth_tokens_put', { p_org: org, p_person: person, p_provider: provider, p_access_enc: s.access, p_refresh_enc: s.refresh, p_expires_at: s.expires });
      return body.access_token;
    } catch (e) { if (e instanceof Trouble) throw e; throw new Trouble('sign_in'); }                    // it can't be read any more (the key changed)
  }

  // One signed-in teacher's calls to one service. body goes with what the screen said of its words.
  function caller(org, person, provider, first = null) {
    let t = first ? Promise.resolve(first) : null;                   // one sign-in for everything that runs side by side
    const base = provider === GOOGLE ? DRIVE : GRAPH;
    return async (method, path, { body, screened, ok = [] } = {}) => {
      for (let go = 0; ; go++) {
        t ||= token(org, person, provider);
        const bearer = await t;
        const r = await out(base + path, { method, headers: { Authorization: `Bearer ${bearer}`, ...(body ? { 'Content-Type': 'application/json' } : {}) }, ...(body ? { body: JSON.stringify(body) } : {}) }, body ? { purpose: 'service', screened } : { purpose: 'district_system' });
        if (r.status === 401 && go === 0 && !first) { if (await t === bearer) t = token(org, person, provider, true); continue; }
        const got = r.status === 204 ? {} : await json(r);
        if (r.ok || ok.includes(r.status)) return { status: r.status, body: got, location: r.headers.get('location') };
        throw troubleOf(provider, r.status, got);
      }
    };
  }

  // The words that leave: the teacher's own name for the file, through the shared screen with the district's own people's names. When
  // anything had to come out, the copies are called "Class work" instead of a name with holes in it.
  async function words(org, name) {
    const title = String(name || '').replace(/\.(docx|xlsx|pptx)$/i, '');
    let names = null;
    try { names = await ask(service, 'ai_names_in_text', { p_org: org, p_text: title }); } catch { /* the list couldn't be read: the plain name below */ }
    const s = screen({ destination: 'external', value: title, names: Array.isArray(names) ? names : null });
    return s.allowed && !Object.keys(s.removed).length ? s : screen({ destination: 'external', value: 'Class work' });
  }
  // Ids and switches only: nothing a person wrote
  const plain = screen({ destination: 'external', value: '' });

  // ------------------------------------------------------------------ what each service is asked to do
  const steps = {
    [GOOGLE]: {
      async file(call, id) { const { body: f } = await call('GET', `/files/${encodeURIComponent(id)}?${new URLSearchParams({ fields: 'id,name,mimeType,capabilities(canCopy)', supportsAllDrives: 'true' })}`);
        if (f.capabilities && f.capabilities.canCopy === false) throw new Trouble('not_allowed', false); return { id: f.id, name: f.name, kind: kindOf(f.name, f.mimeType) }; },
      async find(call, tag, value) { const { body } = await call('GET', `/files?${new URLSearchParams({ q: `appProperties has { key='${tag}' and value='${value}' } and trashed = false`, fields: 'files(id,webViewLink)', pageSize: '1' })}`); return body.files?.[0] || null; },
      async folder(call, c, j, title) {
        const f = await this.find(call, 'k12_copies', c.copy) || (await call('POST', '/files?fields=id,webViewLink', { screened: title, body: { name: `${clean(title.value)} (student copies)`, mimeType: 'application/vnd.google-apps.folder', appProperties: { k12_copies: c.copy } } })).body;
        return { folder: f.id, url: f.webViewLink };
      },
      async copy(call, c, j, title) {
        const f = (j.again && await this.find(call, 'k12_copy', j.id)) || (await call('POST', `/files/${encodeURIComponent(c.source)}/copy?fields=id,webViewLink&supportsAllDrives=true`, { screened: title,
          body: { name: copyName(title.value, j.number, endingOf(c.source_name), j.name), parents: [c.folder], writersCanShare: false, appProperties: { k12_copy: j.id } } })).body;
        return { file: f.id, url: f.webViewLink };
      },
      async share(call, c, j) {
        const role = j.want === 'edit' ? 'writer' : 'reader', at = `/files/${encodeURIComponent(j.file)}/permissions`;
        if (j.access === 'none') return { access: j.want, permission: (await call('POST', `${at}?fields=id&sendNotificationEmail=false`, { screened: plain, body: { type: 'user', role, emailAddress: j.email } })).body.id };
        const one = `${at}/${encodeURIComponent(j.permission)}`;
        const r = j.want === 'none' ? await call('DELETE', one, { ok: [404] }) : await call('PATCH', `${one}?fields=id`, { screened: plain, body: { role }, ok: [404] });
        return { access: r.status === 404 ? 'none' : j.want };                                            // somebody took the share away by hand: it is given again next
      },
    },
    [MICROSOFT]: {
      async file(call, id) { const { body: f } = await call('GET', `/me/drive/items/${encodeURIComponent(id)}?$select=id,name,file`); return { id: f.id, name: f.name, kind: f.file ? kindOf(f.name, f.file.mimeType) : null }; },
      async folder(call, c, j, title) {
        const name = `${clean(title.value)} (student copies ${c.copy.slice(0, 8)})`;                       // the same name each time, so a second try finds the first
        let r = await call('POST', '/me/drive/root/children', { screened: title, body: { name, folder: {}, '@microsoft.graph.conflictBehavior': 'fail' }, ok: [409] });
        if (r.status === 409) r = await call('GET', `/me/drive/root:/${encodeURIComponent(name)}?$select=id,webUrl,parentReference`);
        return { folder: r.body.id, drive: r.body.parentReference?.driveId, url: r.body.webUrl };
      },
      async named(call, c, name) { const r = await call('GET', `/me/drive/items/${encodeURIComponent(c.folder)}:/${encodeURIComponent(name)}?$select=id,webUrl`, { ok: [404] }); return r.status === 404 ? null : { file: r.body.id, url: r.body.webUrl }; },
      async copy(call, c, j, title) {
        const name = copyName(title.value, j.number, endingOf(c.source_name), j.name);
        let monitor = j.monitor_enc ? await decrypt(j.monitor_enc, key()).catch(() => null) : null;
        if (!monitor) {
          const there = j.again && await this.named(call, c, name); if (there) return there;
          monitor = (await call('POST', `/me/drive/items/${encodeURIComponent(c.source)}/copy?@microsoft.graph.conflictBehavior=fail`, { screened: title, body: { name, parentReference: { driveId: c.drive, id: c.folder } } })).location;
          if (!monitorOk(monitor)) throw new Trouble('other');
        } else if (!monitorOk(monitor)) throw new Trouble('other');
        // It is made in the background. A small file is there in a moment; a large one is asked about at the next round.
        for (let n = 0; n < 4; n++) {
          await wait(n ? 1500 : 700);
          const r = await out(monitor, { method: 'GET' }, { purpose: 'district_system' }), s = await json(r);
          if (r.status === 404) throw new Trouble('other');
          if (s.status === 'completed' && s.resourceId) { const { body: f } = await call('GET', `/me/drive/items/${encodeURIComponent(s.resourceId)}?$select=id,webUrl`); return { file: f.id, url: f.webUrl }; }
          if (s.status === 'failed' || s.status === 'deleteFailed') {
            if (s.error?.code === 'nameAlreadyExists') { const f = await this.named(call, c, name); if (f) return f; }
            throw troubleOf(MICROSOFT, 400, s);
          }
        }
        return { monitor_enc: await encrypt(monitor, key()) };
      },
      async share(call, c, j) {
        const role = j.want === 'edit' ? 'write' : 'read', at = `/me/drive/items/${encodeURIComponent(j.file)}`;
        if (j.access === 'none') {
          const { body } = await call('POST', `${at}/invite`, { screened: plain, body: { recipients: [{ email: j.email }], requireSignIn: true, sendInvitation: false, roles: [role] } }), p = body.value?.[0];
          if (!p || p.error) throw troubleOf(MICROSOFT, 403, { error: p?.error?.innererror?.code ? { code: p.error.innererror.code, message: p.error.message } : p?.error });
          return { access: j.want, permission: p.id };
        }
        const one = `${at}/permissions/${encodeURIComponent(j.permission)}`;
        const r = j.want === 'none' ? await call('DELETE', one, { ok: [404] }) : await call('PATCH', one, { screened: plain, body: { roles: [role] }, ok: [404] });
        return { access: r.status === 404 ? 'none' : j.want };
      },
    },
  };

  // ------------------------------------------------------------------ the list
  // Works through one set until nothing is left, the time is up, or the teacher has to sign in. Each thing is on its own: one that
  // fails is written down with why, and the next goes on. Returns how many were done.
  async function work(org, copy, until) {
    let done = 0;
    for (;;) {
      const c = await ask(service, 'class_copies_claim', { p_org: org, p_copy: copy, p_most: 4 });
      if (!c?.allowed || !c.jobs.length) return done;
      const call = caller(org, c.person, c.provider), does = steps[c.provider], title = c.jobs.some(j => j.do !== 'share') ? await words(org, c.source_name) : null;
      let stop = false;
      await Promise.all(c.jobs.map(async j => {
        let result = {}, why = null, again = true;
        try { result = await does[j.do](call, c, j, title); }
        catch (e) { why = e instanceof Trouble ? e.why : 'other'; again = e instanceof Trouble ? e.again : true; if (['sign_in', 'setup', 'busy', 'off'].includes(why)) stop = true; }
        const kept = await ask(service, 'class_copies_done', { p_org: org, p_do: j.do, p_id: j.id, p_result: result, p_why: why, p_again: again });
        if (kept?.allowed === false && !why) await ask(service, 'class_copies_done', { p_org: org, p_do: j.do, p_id: j.id, p_result: {}, p_why: 'other', p_again: true });
        if (!why) done++;
      }));
      if (stop || now() > until) return done;
    }
  }

  const revoke = async plainToken => { const r = await out('https://oauth2.googleapis.com/revoke', { method: 'POST', headers: { 'Content-Type': 'application/x-www-form-urlencoded' }, body: new URLSearchParams({ token: plainToken }) }, { purpose: 'credentials' }); return r.ok || r.status === 400; };   // 400: it had ended already

  // ------------------------------------------------------------------ the sign-in comes back. No session here: the state is the proof.
  async function callback(url) {
    const st = await ask(service, 'oauth_state_take', { p_state: url.searchParams.get('state') ?? '' }).catch(() => null);
    let to = {}; try { to = JSON.parse(st?.return_to || '{}'); } catch { /* not ours */ }
    const back = q => new Response(null, { status: 302, headers: { 'Cache-Control': 'no-store', 'Referrer-Policy': 'no-referrer',
      Location: st?.allowed && to.from === 'phone' ? `k12stack://copies?${new URLSearchParams(q)}` : safeReturn(env('APP_URL'), `#/learning/grade-work${UUID.test(to.assignment || '') ? `/${to.assignment}` : ''}?${new URLSearchParams(q)}`) } });
    if (!st?.allowed || ![GOOGLE, MICROSOFT].includes(st.provider) || !UUID.test(to.assignment || '')) return back({ result: 'failed' });
    if (url.searchParams.get('error') || !url.searchParams.get('code')) return back({ result: 'closed' });
    try {
      const reg = await registration(st.org, st.provider);
      const picked = st.provider === GOOGLE ? (url.searchParams.get('picked_file_ids') || '').split(',')[0].trim() : '';
      const q = tokenRequest({ provider: st.provider, ...reg, code: url.searchParams.get('code'), verifier: await decrypt(st.verifier_enc, key()) });
      const r = await out(q.url, q.init, { purpose: 'credentials' }), t = await json(r);
      if (!r.ok || !t.access_token || !t.refresh_token) return back({ result: 'failed' });
      if (st.provider === GOOGLE && (!(to.again && !picked) && !ID.test(picked) || t.scope && !String(t.scope).split(' ').includes(SCOPE[GOOGLE]))) { await revoke(t.refresh_token).catch(() => {}); return back({ result: 'nofile' }); }
      const s = await sealed(t), handle = randomString(32);
      const kept = await ask(service, 'copy_pick_put', { p_org: st.org, p_person: st.person, p_provider: st.provider, p_assignment: to.assignment, p_handle: handle, p_picked: picked || null, p_access_enc: s.access, p_refresh_enc: s.refresh, p_expires_at: s.expires });
      return back(kept?.allowed ? { handle } : { result: 'failed' });
    } catch { return back({ result: 'failed' }); }
  }

  async function scheduled(req) {
    if (!env('KICK_SECRET') || !kickAllowed(req.headers, env('KICK_SECRET'))) return no('Not allowed');
    const until = now() + 90_000; let done = 0, ended = 0;
    for (const org of await service.districts()) {
      if (now() > until) break;
      try {
        const due = await ask(service, 'class_copies_due', { p_org: org });
        for (const v of due?.revoke ?? []) {
          const ok = await decrypt(v.token_enc, key()).then(revoke).catch(() => false); if (ok) ended++;
          await ask(service, 'connection_revoked', { p_org: org, p_id: v.id, p_ok: ok });
        }
        for (const copy of due?.copies ?? []) { if (now() > until) break; done += await work(org, copy, until); }
      } catch { /* the next district goes on; this one is tried again in five minutes */ }
    }
    return reply(200, { done, ended });
  }

  const WORDS = { sign_in: n => `Sign in to ${n} again.`, setup: n => `${n} is turned on, but its settings are not finished. Ask the System Architect.`, off: n => `${n} is turned off for the district.`, gone: n => `${n} can't find that file.`, not_allowed: n => `${n} doesn't let you copy that file.` };
  const sorry = (e, provider) => no((WORDS[e.why] || (n => `${n} didn't answer. Try again in a minute.`))(NAMES[provider]), e.why === 'sign_in' ? 409 : 502, e.why);

  return async function handle(req) {
    const url = new URL(req.url), route = (url.pathname.match(/\/class-copies\/([a-z]+)$/) || [])[1] || url.searchParams.get('do') || '';
    if (req.method === 'OPTIONS') return new Response(null, { headers: cors });
    if (route === 'callback') return req.method === 'GET' ? callback(url) : no('GET only', 405);
    if (req.method !== 'POST') return no('POST only', 405);
    let provider = GOOGLE;
    try {
      if (route === 'scheduled') return await scheduled(req);
      if (origin && req.headers.get('origin') && req.headers.get('origin') !== origin) return no('Origin not allowed');
      const auth = req.headers.get('Authorization'); if (!auth) return no('Sign in first', 401);
      const db = asPerson(auth), me = await ask(db, 'connection_whoami'); if (!me?.allowed) return no('Sign in first', 401);
      const b = await req.json().catch(() => ({})) || {}, assignment = String(b.assignment ?? '');
      provider = b.provider === MICROSOFT || route === 'files' ? MICROSOFT : GOOGLE;

      // The same person, back from the sign-in
      if (route === 'finish') {
        const k = await ask(service, 'copy_pick_take', { p_org: me.org, p_person: me.person, p_handle: String(b.handle ?? '') });
        if (!k?.allowed) return no('That sign-in has run out. Start again.', 409);
        provider = k.provider;
        const fresh = await decrypt(k.access_enc, key()), call = caller(me.org, me.person, provider, fresh);
        const drop = async why => { if (provider === GOOGLE) await revoke(await decrypt(k.refresh_enc || k.access_enc, key())).catch(() => {}); return no(why); };
        const may = await ask(db, 'class_copies_may', { p_assignment: k.assignment, p_provider: provider });
        if (!may?.allowed) return await drop(may?.reason || 'Not allowed');
        let file = null;
        if (provider === GOOGLE) {
          try {
            // Student work goes in a school drive, never a personal one. Microsoft's own sign-in lets only the district's accounts in.
            const at = String((await call('GET', '/about?fields=user(emailAddress)')).body.user?.emailAddress || '').split('@')[1]?.toLowerCase();
            if (!k.domain || at !== k.domain) return await drop(k.domain ? `Use your school Google account, the one that ends in @${k.domain}.` : 'Your K12 Stack record has no school email address, so your Google account can\'t be checked. Ask the campus office.');
            if (k.picked) file = await steps[GOOGLE].file(call, k.picked);
          } catch (e) { await drop(''); throw e; }
        }
        await ask(service, 'oauth_tokens_put', { p_org: me.org, p_person: me.person, p_provider: provider, p_access_enc: k.access_enc, p_refresh_enc: k.refresh_enc, p_expires_at: k.expires_at });
        if (!file) {
          const { copies } = await ask(db, 'class_copies_state', { p_assignment: k.assignment }) || {};
          return reply(200, { allowed: true, assignment: k.assignment, provider, ...(copies ? { already: true } : { choose: true }) });
        }
        const r = await ask(db, 'class_copies_start', { p_assignment: k.assignment, p_provider: provider, p_picked: file });
        return r?.allowed ? reply(200, { allowed: true, assignment: k.assignment, provider, already: r.already }) : no(r?.reason || 'Not allowed');
      }

      if (!UUID.test(assignment)) return no('Choose the work first.', 400);
      if (route === 'go') {
        const s = await ask(db, 'class_copies_state', { p_assignment: assignment }); if (!s?.allowed) return no(s?.reason || 'Not allowed');
        if (!s.copies) return reply(200, { ...s, done: 0 });
        const done = await work(me.org, s.copies.id, now() + 15_000);
        return reply(200, { ...await ask(db, 'class_copies_state', { p_assignment: assignment }), done });
      }
      const may = await ask(db, 'class_copies_may', { p_assignment: assignment, p_provider: provider });
      if (!may?.allowed) return no(may?.reason || 'Not allowed');
      if (route === 'start') {
        const { copies } = await ask(db, 'class_copies_state', { p_assignment: assignment }) || {}, again = !!(copies && copies.mine && copies.provider === provider);
        const reg = await registration(me.org, provider), { verifier, challenge } = await pkce(), state = `${me.org}.${randomString(32)}`;
        const address = signInAddress({ provider, ...reg, challenge, state, pick: !again });
        const r = await ask(db, 'oauth_state_put', { p_provider: provider, p_state: state, p_verifier_enc: await encrypt(verifier, key()), p_return_to: JSON.stringify({ assignment, again, from: b.from === 'phone' ? 'phone' : 'web' }) });
        return r?.allowed ? reply(200, { allowed: true, url: address }) : no(r?.reason || 'Not allowed');
      }
      const call = caller(me.org, me.person, provider);
      if (route === 'files') {
        const q = String(b.q ?? '').trim().slice(0, 100), pick = '$select=id,name,file,lastModifiedDateTime&$top=100';
        const { body } = await call('GET', q ? `/me/drive/root/search(q='${encodeURIComponent(q.replace(/'/g, "''"))}')?${pick}` : `/me/drive/root/children?${pick}&$orderby=lastModifiedDateTime%20desc`);
        return reply(200, { allowed: true, files: (body.value || []).filter(f => f.file && kindOf(f.name) && ID.test(f.id)).slice(0, 50).map(f => ({ id: f.id, name: f.name, kind: kindOf(f.name), at: f.lastModifiedDateTime })) });
      }
      if (route === 'choose') {
        if (!ID.test(String(b.file ?? ''))) return no('Choose a file.', 400);
        const r = await ask(db, 'class_copies_start', { p_assignment: assignment, p_provider: provider, p_picked: await steps[provider].file(call, String(b.file)) });
        return r?.allowed ? reply(200, { allowed: true, assignment, provider, already: r.already }) : no(r?.reason || 'Not allowed');
      }
      return no('Not found', 404);
    } catch (e) { return e instanceof Trouble ? sorry(e, provider) : no('That didn\'t work. Try again.', 500); }
  };
}
