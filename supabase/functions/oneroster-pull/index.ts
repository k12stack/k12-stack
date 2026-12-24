// Supabase Edge Function: rosters and records over the network (Wave 1, ID-04 to ID-06).
//   POST /oneroster-pull/credentials (signed in, System Architect) {domain, client_id, client_secret, token_url?}
//        -> stores the connection's credentials, encrypted, in connection_tokens under the connection's owner
//   POST /oneroster-pull/rosters    (signed in) {connector}
//        -> pulls OneRoster 1.2 over REST and stages it; the answer is oneroster_import's own preview. A person
//           applies it from the screen (apply_roster_pull). Nothing is written to rosters here.
//   POST /oneroster-pull/scheduled  (the database or a scheduler, x-k12-kick header) -> for every connection whose
//        schedule is due, pulls it and stages a scheduled run; sync_auto_apply() decides whether it applies itself.
//   POST /oneroster-pull/links      (the database or a scheduler, x-k12-kick header) -> the link to a student system the
//        district keeps elsewhere (0690): reads the class lists that are due and puts back the averages that wait. The
//        database decides what is due, what a list may change and what may leave; this only carries it.
//   POST /oneroster-pull/student-system-keys (signed in, System Architect) {client_id, client_secret} -> kept encrypted
// Deploy with verify_jwt = false; each route checks its caller itself.
//
// Secrets: TOKEN_ENCRYPTION_KEY (32 random bytes, base64; the same one Canva uses), KICK_SECRET (required for
//   /scheduled: without it the route refuses), ALLOWED_ORIGIN. SUPABASE_URL, SUPABASE_ANON_KEY and
//   SUPABASE_SERVICE_ROLE_KEY are provided by Supabase. No client id or secret is ever logged or returned.
import { createClient } from 'npm:@supabase/supabase-js@2.45.4';
import { encrypt, decrypt } from '../canva/canva.js';
import { kickAllowed } from '../_shared/kick.js';
import { tokenRequest, pullOneRoster, pullEdFi, mapRows } from './roster.js';
import { runLinks } from './links.js';
import { outboundFetch, gated } from '../_shared/outbound.js';

const env = (k: string) => Deno.env.get(k) ?? '';

// The district's own SIS or Ed-Fi server. The pulls only read. /links also puts back averages, as ids and numbers with no
// name (links.js), when the Architect, district policy and Student Records all allow it (0690, grades_start).
const district = gated({ purpose: 'district_system', allowPrivate: env('K12_DISTRICT_SERVER') === 'true' });
const origin = env('ALLOWED_ORIGIN');
const cors = { 'Access-Control-Allow-Origin': origin, 'Access-Control-Allow-Headers': 'authorization, content-type, apikey, x-client-info',
  'Access-Control-Allow-Methods': 'POST, OPTIONS', Vary: 'Origin' };
const reply = (status: number, body: unknown) => new Response(JSON.stringify(body), { status, headers: { ...cors, 'Content-Type': 'application/json' } });
const service = createClient(env('SUPABASE_URL'), env('SUPABASE_SERVICE_ROLE_KEY'), { auth: { persistSession: false } });
const asPerson = (auth: string) => createClient(env('SUPABASE_URL'), env('SUPABASE_ANON_KEY'), { global: { headers: { Authorization: auth } }, auth: { persistSession: false } });

// A bearer token for a connection, from its encrypted credentials. The token itself is never stored.
async function connectionToken(org: string, domain: string) {
  const { data: c } = await service.rpc('sync_connection_get', { p_org: org, p_domain: domain });
  if (!c?.allowed || !c.base_url || !c.owner) throw new Error('This connection has no address or owner yet.');
  const { data: t } = await service.rpc('oauth_tokens_get', { p_org: org, p_person: c.owner, p_provider: c.credential });
  if (!t?.allowed) throw new Error('This connection has no credentials yet.');
  const [id, secret] = JSON.parse(await decrypt(t.access_enc, env('TOKEN_ENCRYPTION_KEY')));
  const tokenUrl = c.token_url || (c.connector === 'ed_fi' ? `${c.base_url.replace(/\/+$/, '')}/oauth/token` : '');
  if (!tokenUrl) throw new Error('This connection has no token address.');
  const { url, init } = tokenRequest(tokenUrl, id, secret);
  const r = await outboundFetch(url, init, { purpose: 'credentials', allowPrivate: env('K12_DISTRICT_SERVER') === 'true' });
  if (!r.ok) throw new Error(`The token request answered ${r.status}.`);
  return { conn: c, token: (await r.json()).access_token as string };
}

async function pullFor(org: string, domain: string) {
  const { conn, token } = await connectionToken(org, domain);
  if (domain === 'rosters') return { conn, files: await pullOneRoster(district, conn.base_url, token) };
  const rows = await pullEdFi(district, conn.base_url, token, conn.resource || domain);
  const { data: maps } = await service.from('sync_mappings').select('local_field,remote_field').eq('org_id', org).eq('domain', domain).eq('connector', conn.connector);
  return { conn, rows: mapRows(rows, maps ?? []) };
}

const call = async (name: string, args: Record<string, unknown>) => {
  const { data, error } = await service.rpc(name, args);
  if (error) throw new Error(`The database refused ${name}.`);
  return data;
};
const linked = (url: string, init: RequestInit, purpose: string) => outboundFetch(url, init, { purpose, allowPrivate: env('K12_DISTRICT_SERVER') === 'true' });

Deno.serve(async (req) => {
  const path = new URL(req.url).pathname.replace(/^.*?\/oneroster-pull/, '');
  if (req.method === 'OPTIONS') return new Response(null, { headers: cors });
  if (req.method !== 'POST') return reply(405, { error: 'POST only' });
  try {
    if (path === '/links') {
      if (!env('KICK_SECRET') || !kickAllowed(req.headers, env('KICK_SECRET'))) return reply(403, { error: 'Not allowed' });
      const done = await runLinks({ rpc: call, fetchFn: linked, open: async (sealed: string) => JSON.parse(await decrypt(sealed, env('TOKEN_ENCRYPTION_KEY'))) });
      return reply(200, { done });
    }
    if (path === '/scheduled') {
      if (!env('KICK_SECRET') || !kickAllowed(req.headers, env('KICK_SECRET'))) return reply(403, { error: 'Not allowed' });
      // The service role reads past the district wall here only to find what is due; each run is staged inside its own district.
      const { data: due } = await service.from('org_integrations').select('org_id,domain,schedule,last_run,connector').eq('mode', 'read').neq('schedule', 'manual');
      const gap: Record<string, number> = { hourly: 55 * 60e3, nightly: 23 * 3600e3, weekly: (7 * 24 - 1) * 3600e3 };
      const out = [];
      for (const d of due ?? []) {
        if (d.domain === 'rosters' || !d.connector) continue;          // rosters are always applied by a person
        if (d.last_run && Date.now() - Date.parse(d.last_run) < gap[d.schedule]) continue;
        try {
          const { rows } = await pullFor(d.org_id, d.domain);
          const { data } = await service.rpc('sync_stage_scheduled', { p_org: d.org_id, p_domain: d.domain, p_rows: rows, p_full: true });
          out.push({ org: d.org_id, domain: d.domain, run: data?.run, over_limit: data?.over_limit });
        } catch (e) { out.push({ org: d.org_id, domain: d.domain, error: String((e as Error).message) }); }
      }
      return reply(200, { staged: out });
    }

    if (origin && req.headers.get('origin') && req.headers.get('origin') !== origin) return reply(403, { error: 'Origin not allowed' });
    const auth = req.headers.get('Authorization');
    if (!auth) return reply(401, { error: 'Sign in first' });
    const sb = asPerson(auth);
    const { data: me } = await sb.rpc('connection_whoami');
    if (!me?.allowed) return reply(401, { error: 'Sign in first' });
    const body = await req.json().catch(() => ({}));

    if (path === '/credentials') {
      const { domain, client_id, client_secret, token_url } = body;
      if (!domain || !client_id || !client_secret) return reply(400, { error: 'The connection, its client id and its secret are all needed.' });
      // The Architect's right to configure is checked in the database; the address and owner are set there.
      const { data: ok } = await sb.rpc('save_connection_address', { p_domain: domain, p_connector: body.connector, p_base_url: body.base_url,
        p_token_url: token_url ?? null });
      if (!ok?.allowed) return reply(403, ok ?? { error: 'Not allowed' });
      const { data: c } = await service.rpc('sync_connection_get', { p_org: me.org, p_domain: domain });
      await service.rpc('oauth_tokens_put', { p_org: me.org, p_person: c.owner, p_provider: c.credential,
        p_access_enc: await encrypt(JSON.stringify([client_id, client_secret]), env('TOKEN_ENCRYPTION_KEY')), p_refresh_enc: null, p_expires_at: null });
      return reply(200, { allowed: true });
    }

    if (path === '/student-system-keys') {
      const id = String(body.client_id ?? '').trim(), secret = String(body.client_secret ?? '').trim();
      if (!id || !secret || id.length > 500 || secret.length > 2000) return reply(400, { error: 'The id and the secret are both needed.' });
      if (!env('TOKEN_ENCRYPTION_KEY')) return reply(503, { error: 'This server has no encryption key yet, so nothing was saved.' });
      const { data: may } = await sb.rpc('student_system_may_key');
      if (!may?.allowed) return reply(403, { error: may?.reason ?? 'Not allowed' });
      const kept = await call('student_system_keys_put', { p_org: may.org, p_person: may.person, p_enc: await encrypt(JSON.stringify([id, secret]), env('TOKEN_ENCRYPTION_KEY')) });
      return kept?.allowed ? reply(200, { allowed: true }) : reply(403, { error: 'Not saved.' });
    }

    if (path === '/rosters') {
      const { files } = await pullFor(me.org, 'rosters');
      const { data, error } = await sb.rpc('stage_roster_pull', { p_connector: body.connector, p_files: files });
      if (error) return reply(400, { error: error.message });
      return reply(200, data);
    }
    return reply(404, { error: 'Unknown route' });
  } catch (e) {
    return reply(502, { error: String((e as Error).message) });
  }
});
