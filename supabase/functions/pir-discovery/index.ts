// Supabase Edge Function: the Public Information Stack's connector service (phase 5, migration 0178).
//   POST /pir-discovery/run          (signed in, the Public Information Office) {search}
//        -> takes a waiting search (pir_search_claim, as the person), runs it against Microsoft 365 or the simulator,
//           and reports what came back (pir_search_finish, service role). The answer is the search's outcome.
//   POST /pir-discovery/check        (signed in, the office or the System Architect) {connector}
//        -> reads one line about the tenant and records the result (pir_connector_checked).
//   POST /pir-discovery/credentials  (signed in, System Architect) {connector, client_secret}
//        -> stores the application's secret, encrypted, in connection_tokens. It is never returned or logged.
// Deploy with verify_jwt = false; each route checks its caller itself in the database.
//
// It only reads. The requests it can send are in graph.js: GET, and POST to /search/query. What it brings back is where
// a record is (subject or name, date, holder, address), never a body or a file. A simulator connector never leaves
// this function: it answers from simulator.js, which is sample data.
//
// Secrets: TOKEN_ENCRYPTION_KEY (32 random bytes, base64; the one Canva and rostering use), ALLOWED_ORIGIN.
//   SUPABASE_URL, SUPABASE_ANON_KEY and SUPABASE_SERVICE_ROLE_KEY are provided by Supabase.
import { createClient } from 'npm:@supabase/supabase-js@2.45.4';
import { encrypt, decrypt } from '../canva/canva.js';
import { GRAPH, tokenRequest, runPlan, checkTenant } from './graph.js';
import { simulatorFetch } from './simulator.js';
import { outboundFetch, gated } from '../_shared/outbound.js';

// The district's own Microsoft 365 tenant: searches for where a record is, in data the district already keeps there.
const tenant = gated({ purpose: 'district_system' });

const env = (k: string) => Deno.env.get(k) ?? '';
const origin = env('ALLOWED_ORIGIN');
const cors = { 'Access-Control-Allow-Origin': origin, 'Access-Control-Allow-Headers': 'authorization, content-type, apikey, x-client-info',
  'Access-Control-Allow-Methods': 'POST, OPTIONS', Vary: 'Origin' };
const reply = (status: number, body: unknown) => new Response(JSON.stringify(body), { status, headers: { ...cors, 'Content-Type': 'application/json' } });
const service = createClient(env('SUPABASE_URL'), env('SUPABASE_SERVICE_ROLE_KEY'), { auth: { persistSession: false } });
const asPerson = (auth: string) => createClient(env('SUPABASE_URL'), env('SUPABASE_ANON_KEY'), { global: { headers: { Authorization: auth } }, auth: { persistSession: false } });

// Where a connector's requests go, and with what token. A simulator gets the simulator and never the network.
// deno-lint-ignore no-explicit-any
async function reach(c: any) {
  if (c.mode === 'simulator') return { fetchFn: simulatorFetch({ pageSize: 50 }), token: 'simulated', region: c.config?.region };
  if (c.kind !== 'microsoft_365') throw new Error('This connector is not built.');
  const { data: t } = await service.rpc('oauth_tokens_get', { p_org: c.org, p_person: c.owner, p_provider: c.credential });
  if (!t?.allowed) throw new Error('This connector has no credentials yet. The System Architect enters them on the Connectors screen.');
  const secret = await decrypt(t.access_enc, env('TOKEN_ENCRYPTION_KEY'));
  const { url, init } = tokenRequest(c.config.tenant_id, c.config.client_id, secret);
  const r = await outboundFetch(url, init, { purpose: 'credentials' });
  if (!r.ok) throw new Error(`The tenant's sign-in answered ${r.status}.`);
  return { fetchFn: tenant, token: (await r.json()).access_token as string, region: c.config?.region };
}

Deno.serve(async (req) => {
  const path = new URL(req.url).pathname.replace(/^.*?\/pir-discovery/, '');
  if (req.method === 'OPTIONS') return new Response(null, { headers: cors });
  if (req.method !== 'POST') return reply(405, { error: 'POST only' });
  if (origin && req.headers.get('origin') && req.headers.get('origin') !== origin) return reply(403, { error: 'Origin not allowed' });
  const auth = req.headers.get('Authorization');
  if (!auth) return reply(401, { error: 'Sign in first' });
  const sb = asPerson(auth);
  const body = await req.json().catch(() => ({}));
  try {
    if (path === '/run') {
      if (!body.search) return reply(400, { error: 'Which search?' });
      const { data: plan } = await sb.rpc('pir_search_claim', { p_search: body.search });
      if (!plan?.allowed) return reply(403, plan ?? { error: 'Not allowed' });
      // From here the search is running: whatever happens, it is reported, so it never sits unfinished.
      // deno-lint-ignore no-explicit-any
      let out: any;
      try {
        const { fetchFn, token, region } = await reach(plan);
        out = await runPlan(fetchFn, { base: GRAPH, token, region }, plan.plan);
      } catch (e) { out = { ok: false, error: String((e as Error).message), searched: [], items: [] }; }
      const { data, error } = await service.rpc('pir_search_finish', { p_org: plan.org, p_search: plan.search, p_payload: out });
      if (error) return reply(502, { error: error.message });
      return reply(200, data);
    }

    if (path === '/check' || path === '/credentials') {
      if (!body.connector) return reply(400, { error: 'Which connector?' });
      const { data: c } = await sb.rpc('pir_connector_ask', { p_connector: body.connector });
      if (!c?.allowed) return reply(403, c ?? { error: 'Not allowed' });
      if (path === '/credentials') {
        if (!c.architect) return reply(403, { error: 'Only the System Architect enters a connector\'s credentials.' });
        if (c.mode !== 'live') return reply(400, { error: 'A simulator has no credentials.' });
        if (typeof body.client_secret !== 'string' || body.client_secret.length < 8) return reply(400, { error: 'Enter the application\'s client secret.' });
        await service.rpc('oauth_tokens_put', { p_org: c.org, p_person: c.owner, p_provider: c.credential,
          p_access_enc: await encrypt(body.client_secret, env('TOKEN_ENCRYPTION_KEY')), p_refresh_enc: null, p_expires_at: null });
        return reply(200, { allowed: true });
      }
      let result;
      try {
        const { fetchFn, token } = await reach(c);
        result = await checkTenant(fetchFn, GRAPH, token);
      } catch (e) { result = { ok: false, detail: String((e as Error).message), ms: null }; }
      const { data } = await service.rpc('pir_connector_checked', { p_org: c.org, p_connector: c.connector, p_ok: result.ok, p_detail: result.detail, p_ms: result.ms, p_by: c.person });
      return reply(200, { ...data, detail: result.detail });
    }
    return reply(404, { error: 'Unknown route' });
  } catch (e) {
    return reply(502, { error: String((e as Error).message) });
  }
});
