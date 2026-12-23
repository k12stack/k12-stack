// Supabase Edge Function: district backups (migration 0289, docs/design/backups-and-mfa.md).
//   POST ?do=run            (the database's hourly schedule, x-k12-kick) queue what is due in every district, run what
//                           is queued, copy to each district's own storage, delete copies past keep_count
//   POST ?do=request        (signed in)  Run now: request_backup as the person; answers at once, runs in the background
//   POST ?do=download       (signed in)  {backup} -> {allowed, url (valid 60 seconds), name, sha256, bytes}
//   POST ?do=copy-download  (signed in)  {copy} -> the same, for a full copy (0368), to the receiver named on it
//   POST ?do=storage-key    (signed in)  {access_key_id, secret_access_key} -> encrypted, saved as the person
// The database decides every question of who: this function passes the person's token through, and uses the service
// key only for the _backup_* functions (granted to service_role only) and the private district-backups bucket.
// Records are read by _backup_chunk, which runs behind each district's wall. See backup.js.
// Deploy with verify_jwt = false (?do=run has no session; the other routes check the person through the database).
// Secrets: KICK_SECRET (same value as the Vault secret k12_kick_secret), TOKEN_ENCRYPTION_KEY (32 random bytes,
// base64, as for canva and oneroster-pull), ALLOWED_ORIGIN; K12_DISTRICT_SERVER=true on a district's own server lets
// the copy reach storage on the district's private network. SUPABASE_URL, SUPABASE_ANON_KEY and
// SUPABASE_SERVICE_ROLE_KEY are provided by Supabase.
// Limits: an Edge Function holds the sealed file in memory and runs for a few minutes at most (Supabase's limits for
// the plan). A district too large for that runs K12 Stack on its own server, where scripts/district-server-backup.sh
// takes the whole database.
import { createClient } from 'npm:@supabase/supabase-js@2.45.4';
import { runAll, runRoute, request, download, storageKey } from './backup.js';
import { downloadCopy } from './copy.js';

const env = (k: string) => Deno.env.get(k) ?? '';
const origin = env('ALLOWED_ORIGIN');
const cors = { 'Access-Control-Allow-Origin': origin, 'Access-Control-Allow-Headers': 'authorization, content-type, apikey, x-client-info',
  'Access-Control-Allow-Methods': 'POST, OPTIONS', Vary: 'Origin' };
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
const deps = { serviceRpc, storage, tokenKey: env('TOKEN_ENCRYPTION_KEY'), allowPrivate: env('K12_DISTRICT_SERVER') === 'true',
  log: (...a: unknown[]) => console.log('district-backup:', ...a) };
const districts = async () => {
  const { data, error } = await admin.from('organizations').select('id').eq('status', 'Active');
  if (error) throw new Error(error.message);
  return (data ?? []).map((o: { id: string }) => o.id);
};
// deno-lint-ignore no-explicit-any
const later = (p: Promise<unknown>) => { const rt = (globalThis as any).EdgeRuntime; if (rt?.waitUntil) rt.waitUntil(p); else p.catch(() => {}); };

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response(null, { headers: cors });
  if (req.method !== 'POST') return reply(404, { error: 'Unknown route' });
  const route = new URL(req.url).searchParams.get('do');
  try {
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
    if (route === 'storage-key') { const { status, out } = await storageKey(rpc, body, env('TOKEN_ENCRYPTION_KEY')); return reply(status, out); }
    return reply(404, { error: 'Unknown route' });
  } catch (e) {
    deps.log('error in', route, (e as Error)?.name ?? 'Error');   // never the message: it may quote a value
    return reply(502, { error: 'The backup service could not finish. Try again in a few minutes.' });
  }
});
