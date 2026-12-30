// Supabase Edge Function: district backups (migration 0289, docs/design/backups-and-mfa.md).
//   POST ?do=run            (the database's hourly schedule, x-k12-kick) queue what is due in every district, run what
//                           is queued, copy to each district's own storage, delete copies past keep_count
//   POST ?do=request        (signed in)  Run now: request_backup as the person; answers at once, runs in the background
//   POST ?do=download       (signed in)  {backup} -> {allowed, url (valid 60 seconds), name, sha256, bytes}
//   POST ?do=copy-download  (signed in)  {copy} -> the same, for a full copy (0368), to the receiver named on it
//   POST ?do=place-key      (signed in)  {place, access_key_id, secret_access_key} -> an S3 place's key, encrypted (0725)
//   POST ?do=connect        (signed in)  {place} -> {url}: start the district's Google Drive or OneDrive sign-in (0725)
//   GET  ?do=oauth          (Google or Microsoft sends the browser back here) -> the app's Backups page
//   POST ?do=fetch          (a district's backup computer, x-k12-fetch-key) -> the newest copy it lacks, a 5-minute link
//   POST ?do=fetched        (the same) {backup, ok, error} -> recorded
// The database decides every question of who: this function passes the person's token through, and uses the service
// key only for the _backup_* functions (granted to service_role only) and the private district-backups bucket.
// Records are read by _backup_chunk, which runs behind each district's wall. See backup.js.
// Deploy with verify_jwt = false (?do=run has no session; the other routes check the person through the database).
// Each copy leaves this server only as the sealed .k12b file, sealed to the district's own keys before it is sent: the
// one path out allowed for whole district records under rule R7 (docs/security.md, Backups).
// Secrets: KICK_SECRET (same value as the Vault secret k12_kick_secret), TOKEN_ENCRYPTION_KEY (32 random bytes,
// base64, as for canva and oneroster-pull), ALLOWED_ORIGIN; K12_DISTRICT_SERVER=true on a district's own server lets
// the copy reach storage on the district's private network. SUPABASE_URL, SUPABASE_ANON_KEY and
// SUPABASE_SERVICE_ROLE_KEY are provided by Supabase. Optional (0725): GOOGLE_BACKUP_CLIENT_ID and _SECRET,
// MS_BACKUP_CLIENT_ID and _SECRET (the app registrations in docs/runbooks/district-backups.md); BACKUP_REDIRECT_URI
// (this function's address with ?do=oauth). Without them the Google Drive and OneDrive choices say they are not on.
// Limits: an Edge Function holds the sealed file in memory and runs for a few minutes at most (Supabase's limits for
// the plan). A district too large for that runs K12 Stack on its own server, where scripts/district-server-backup.sh
// takes the whole database.
import { createClient } from 'npm:@supabase/supabase-js@2.45.4';
import { runAll, runRoute, request, download, placeKey, signInStart, signInFinish, fetchNext, fetchDone } from './backup.js';
import { downloadCopy } from './copy.js';

const env = (k: string) => Deno.env.get(k) ?? '';
const origin = env('ALLOWED_ORIGIN');
const cors = { 'Access-Control-Allow-Origin': origin, 'Access-Control-Allow-Headers': 'authorization, content-type, apikey, x-client-info',
  'Access-Control-Allow-Methods': 'POST, OPTIONS', Vary: 'Origin' };
const plain = (status: number, body: unknown) => new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' } });
const reply = (status: number, body: unknown) => new Response(JSON.stringify(body), { status, headers: { ...cors, 'Content-Type': 'application/json' } });
const admin = createClient(env('SUPABASE_URL'), env('SUPABASE_SERVICE_ROLE_KEY'), { auth: { persistSession: false } });
const BUCKET = 'district-backups';

// deno-lint-ignore no-explicit-any
const serviceRpc = async (name: string, args: any) => { const { data, error } = await admin.rpc(name, args); if (error) throw new Error(error.message); return data; };
const storage = {
  upload: async (path: string, bytes: Uint8Array) => {
    const { error } = await admin.storage.from(BUCKET).upload(path, new Blob([bytes], { type: 'application/octet-stream' }),
      { contentType: 'application/octet-stream', upsert: false });
    if (error) throw new Error('upload');
  },
  remove: async (paths: string[]) => { const { error } = await admin.storage.from(BUCKET).remove(paths); if (error) throw new Error('remove'); },
  signedUrl: async (path: string, seconds: number, name: string) => {
    const { data, error } = await admin.storage.from(BUCKET).createSignedUrl(path, seconds, { download: name });
    if (error || !data?.signedUrl) throw new Error('link');
    return data.signedUrl;
  },
};
const FILE_BUCKETS = ['board-files', 'district-documents', 'elevate-visit-files', 'learning-files', 'personnel-files', 'public-records', 'signature-files', 'work-order-photos'];
const oauth = {
  google_drive: { clientId: env('GOOGLE_BACKUP_CLIENT_ID'), clientSecret: env('GOOGLE_BACKUP_CLIENT_SECRET'), redirectUri: env('BACKUP_REDIRECT_URI') },
  onedrive: { clientId: env('MS_BACKUP_CLIENT_ID'), clientSecret: env('MS_BACKUP_CLIENT_SECRET'), redirectUri: env('BACKUP_REDIRECT_URI') },
};
// The district's sign-in accounts: only those its own people and hats point to (backup.js keeps no other), and only the
// fields listed there. No password, no authenticator secret.
const accounts = async (ids: Set<string>) => {
  const out = [];
  for (let page = 1; page < 200 && ids.size; page += 1) {
    const { data, error } = await admin.auth.admin.listUsers({ page, perPage: 1000 });
    if (error) throw new Error('accounts');
    for (const u of data.users) if (ids.has(u.id)) out.push(u);
    if (data.users.length < 1000) break;
  }
  return out;
};
// The district's stored files: its own folder (<district id>/...) in each bucket that keeps files that way.
const files = {
  list: async (org: string) => {
    const out: { bucket: string; path: string; size: number; type: string }[] = [];
    const walk = async (bucket: string, dir: string, depth: number): Promise<void> => {
      for (let offset = 0; ; offset += 1000) {
        const { data, error } = await admin.storage.from(bucket).list(dir, { limit: 1000, offset });
        if (error) throw new Error('files');
        for (const o of data ?? []) {
          if (o.id === null) { if (depth < 6) await walk(bucket, `${dir}/${o.name}`, depth + 1); }
          else out.push({ bucket, path: `${dir}/${o.name}`, size: Number(o.metadata?.size ?? 0), type: String(o.metadata?.mimetype ?? '') });
        }
        if ((data ?? []).length < 1000) break;
      }
    };
    for (const b of FILE_BUCKETS) await walk(b, org, 0);
    return out;
  },
  read: async (bucket: string, path: string) => {
    const { data, error } = await admin.storage.from(bucket).download(path);
    if (error || !data) throw new Error('file');
    return new Uint8Array(await data.arrayBuffer());
  },
};
const deps = { serviceRpc, storage, tokenKey: env('TOKEN_ENCRYPTION_KEY'), allowPrivate: env('K12_DISTRICT_SERVER') === 'true', oauth,
  accounts, files, log: (...a: unknown[]) => console.log('district-backup:', ...a) };
const districts = async () => {
  const { data, error } = await admin.from('organizations').select('id').eq('status', 'Active');
  if (error) throw new Error(error.message);
  return (data ?? []).map((o: { id: string }) => o.id);
};
// deno-lint-ignore no-explicit-any
const later = (p: Promise<unknown>) => { const rt = (globalThis as any).EdgeRuntime; if (rt?.waitUntil) rt.waitUntil(p); else p.catch(() => {}); };

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response(null, { headers: cors });
  const url = new URL(req.url);
  const route = url.searchParams.get('do');
  try {
    if (req.method === 'GET' && route === 'oauth') {
      const to = await signInFinish(url.searchParams, { ...deps, appUrl: origin });
      return new Response(null, { status: 303, headers: { Location: to, 'Cache-Control': 'no-store', 'Referrer-Policy': 'no-referrer' } });
    }
    if (req.method !== 'POST') return reply(404, { error: 'Unknown route' });
    // A backup computer: no browser, no session. Its fetch key decides which district and place, and nothing else.
    if (route === 'fetch' || route === 'fetched') {
      if (Number(req.headers.get('content-length') ?? 0) > 1_000) return plain(413, { error: 'Too large.' });
      const key = req.headers.get('x-k12-fetch-key') ?? '';
      const { status, out } = route === 'fetch' ? await fetchNext(key, deps)
        : await fetchDone(key, await req.json().catch(() => ({})), deps);
      return plain(status, out);
    }
    if (route === 'run') {
      const { status, out } = await runRoute(req.headers, env('KICK_SECRET'), districts, deps);
      return reply(status, out);
    }
    if (origin && req.headers.get('origin') && req.headers.get('origin') !== origin) return reply(403, { error: 'Origin not allowed' });
    const auth = req.headers.get('Authorization');
    if (!auth) return reply(401, { error: 'Sign in first' });
    if (Number(req.headers.get('content-length') ?? 0) > 4_000) return reply(413, { error: 'Too large.' });
    const body = await req.json().catch(() => ({}));
    const sb = createClient(env('SUPABASE_URL'), env('SUPABASE_ANON_KEY'), { global: { headers: { Authorization: auth } }, auth: { persistSession: false } });
    // deno-lint-ignore no-explicit-any
    const rpc = async (name: string, args: any) => { const { data, error } = await sb.rpc(name, args); if (error) throw new Error(error.message); return data; };
    if (route === 'request') {
      const r = await request(rpc);
      if (r?.allowed) {
        const org = await rpc('current_org', {});
        if (typeof org === 'string') later(runAll([], deps, { onlyOrg: org, most: 1 }));
      }
      return reply(r?.allowed ? 200 : 403, r);
    }
    if (route === 'download') { const { status, out } = await download(rpc, storage, body); return reply(status, out); }
    if (route === 'copy-download') { const { status, out } = await downloadCopy(rpc, storage, body); return reply(status, out); }
    if (route === 'place-key') { const { status, out } = await placeKey(rpc, body, env('TOKEN_ENCRYPTION_KEY')); return reply(status, out); }
    if (route === 'connect') { const { status, out } = await signInStart(rpc, body, deps); return reply(status, out); }
    return reply(404, { error: 'Unknown route' });
  } catch (e) {
    deps.log('error in', route, (e as Error)?.name ?? 'Error');   // never the message: it may quote a value
    return reply(502, { error: 'The backup service could not finish. Try again in a few minutes.' });
  }
});
