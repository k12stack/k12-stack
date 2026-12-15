// Supabase Edge Function: drafting help for the Public Information Stack (phase 6, migration 0179).
//   POST /pir-assist/suggest  (signed in, the Public Information Office) {request, kind: 'reading' | 'item'}
//        -> a suggested reading of the request, or a first look at its found items, saved as drafts.
// Everything runs as the signed-in person: the database decides who may ask, whether a model may be used
// (ai_check), what text it may see, and what is kept of its answer. The service key is used for one thing only: reading
// the key of the district ai_route named (ai_key_for_call, 0231), so the browser never sees it.
// The model is the district's own server or its own key (../_shared/ai.js); every call is screened (../_shared/outbound.js).
// With no model, or when policy says no, keyword rules in the database make the suggestion instead.
// Deploy with verify_jwt = false. Secrets: SUPABASE_SERVICE_ROLE_KEY, ALLOWED_ORIGIN; K12_DISTRICT_SERVER on a district's own server.
import { createClient } from 'npm:@supabase/supabase-js@2.45.4';
import { modelFor } from '../_shared/ai.js';
import { suggest } from './assist.js';

const env = (k: string) => Deno.env.get(k) ?? '';
const origin = env('ALLOWED_ORIGIN');
const cors = { 'Access-Control-Allow-Origin': origin, 'Access-Control-Allow-Headers': 'authorization, content-type, apikey, x-client-info',
  'Access-Control-Allow-Methods': 'POST, OPTIONS', Vary: 'Origin' };
const reply = (status: number, body: unknown) => new Response(JSON.stringify(body), { status, headers: { ...cors, 'Content-Type': 'application/json' } });

Deno.serve(async (req) => {
  const path = new URL(req.url).pathname.replace(/^.*?\/pir-assist/, '');
  if (req.method === 'OPTIONS') return new Response(null, { headers: cors });
  if (req.method !== 'POST' || path !== '/suggest') return reply(404, { error: 'Unknown route' });
  if (origin && req.headers.get('origin') && req.headers.get('origin') !== origin) return reply(403, { error: 'Origin not allowed' });
  const auth = req.headers.get('Authorization');
  if (!auth) return reply(401, { error: 'Sign in first' });
  const body = await req.json().catch(() => ({}));
  if (!body.request || !['reading', 'item'].includes(body.kind)) return reply(400, { error: 'Which request, and a reading or a first look?' });
  const sb = createClient(env('SUPABASE_URL'), env('SUPABASE_ANON_KEY'), { global: { headers: { Authorization: auth } }, auth: { persistSession: false } });
  // deno-lint-ignore no-explicit-any
  const rpc = async (name: string, args: any) => { const { data, error } = await sb.rpc(name, args); if (error) throw new Error(error.message); return data; };
  const admin = createClient(env('SUPABASE_URL'), env('SUPABASE_SERVICE_ROLE_KEY'), { auth: { persistSession: false } });
  // deno-lint-ignore no-explicit-any
  const serviceRpc = async (name: string, args: any) => { const { data, error } = await admin.rpc(name, args); if (error) throw new Error(error.message); return data; };
  try {
    const { p } = await modelFor(rpc, serviceRpc, env, 'pir-assist');
    const out = await suggest(rpc, p, body.request, body.kind);
    return reply(out?.allowed === false ? 403 : 200, out);
  } catch (e) {
    return reply(502, { error: String((e as Error).message) });
  }
});
