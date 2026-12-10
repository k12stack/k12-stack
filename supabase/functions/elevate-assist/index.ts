// Supabase Edge Function: drafting help for the person making a visit in the Elevate Stack (phase 11, migration 0197).
//   POST /elevate-assist/suggest  (signed in, the visit's observer) {observation, kind: 'Dimensions' | 'Organize notes' | 'Feedback draft'}
//        -> suggestions saved as drafts for the observer to accept or decline.
// Everything runs as the signed-in person: the database decides who may ask, whether a model may be used (the district's
// setting, then Core's ai_check), what text it may see, and what is kept of its answer. This function holds no service key.
// With no model configured, or when policy says no, keyword rules in the database make the suggestion instead.
// Deploy with verify_jwt = false. Secrets: see ../pir-assist/providers.js; ALLOWED_ORIGIN.
import { createClient } from 'npm:@supabase/supabase-js@2.45.4';
import { provider } from '../pir-assist/providers.js';
import { suggest, KINDS } from './assist.js';

const env = (k: string) => Deno.env.get(k) ?? '';
const origin = env('ALLOWED_ORIGIN');
const cors = { 'Access-Control-Allow-Origin': origin, 'Access-Control-Allow-Headers': 'authorization, content-type, apikey, x-client-info',
  'Access-Control-Allow-Methods': 'POST, OPTIONS', Vary: 'Origin' };
const reply = (status: number, body: unknown) => new Response(JSON.stringify(body), { status, headers: { ...cors, 'Content-Type': 'application/json' } });

Deno.serve(async (req) => {
  const path = new URL(req.url).pathname.replace(/^.*?\/elevate-assist/, '');
  if (req.method === 'OPTIONS') return new Response(null, { headers: cors });
  if (req.method !== 'POST' || path !== '/suggest') return reply(404, { error: 'Unknown route' });
  if (origin && req.headers.get('origin') && req.headers.get('origin') !== origin) return reply(403, { error: 'Origin not allowed' });
  const auth = req.headers.get('Authorization');
  if (!auth) return reply(401, { error: 'Sign in first' });
  const body = await req.json().catch(() => ({}));
  if (!body.observation || !KINDS.includes(body.kind)) return reply(400, { error: 'Which visit, and what kind of help?' });
  const sb = createClient(env('SUPABASE_URL'), env('SUPABASE_ANON_KEY'), { global: { headers: { Authorization: auth } }, auth: { persistSession: false } });
  // deno-lint-ignore no-explicit-any
  const rpc = async (name: string, args: any) => { const { data, error } = await sb.rpc(name, args); if (error) throw new Error(error.message); return data; };
  try {
    const out = await suggest(rpc, provider(env), body.observation, body.kind);
    return reply(out?.allowed === false ? 403 : 200, out);
  } catch (e) {
    return reply(502, { error: String((e as Error).message) });
  }
});
