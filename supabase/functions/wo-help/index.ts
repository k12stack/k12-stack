// Supabase Edge Function: help on a work order (migration 0229).
//   POST /wo-help  (signed in) {work_order, messages: [{role: 'user' | 'assistant', text}], image?: 'data:image/jpeg;base64,…',
//        language?: 'en' | 'es'}  ->  {allowed, answer, model, vendor, own_key} or {allowed: false, reason, set_up?}
// Runs as the signed-in person: the database decides whether they may ask about this work order, whether a model may
// be used (their own key if the district allows personal keys, otherwise the district's key under its AI policy), and
// what the model is told. The district's key is read with the service key only after that, for the person's own
// district, and is never sent anywhere but OpenAI or Anthropic (help.js, ALLOWED). Nothing is kept: not the chat, not
// the photo. The district's AI log records each use (ai_check).
// Personal details are taken out of every word that leaves by the shared filter (../_shared/outbound.js), in help.js's
// outbound(), and help.js's send() is the one place a request goes out, through the outbound gate.
// A person's own key is read the same way as the district's: ai_route says whether the district allows personal keys
// and whether this person saved one, and only then is it read with the service key (ai_key_for_call, 0271). The browser
// can no longer read saved keys (ai_my_key is revoked from signed-in people, K12-SEC-032).
// Deploy with verify_jwt = false (it checks the session itself, like elevate-assist). Secrets: SUPABASE_URL,
// SUPABASE_ANON_KEY and SUPABASE_SERVICE_ROLE_KEY (set by Supabase); ALLOWED_ORIGIN.
import { createClient } from 'npm:@supabase/supabase-js@2.45.4';
import { help } from './help.js';

const env = (k: string) => Deno.env.get(k) ?? '';
const origin = env('ALLOWED_ORIGIN');
const cors = { 'Access-Control-Allow-Origin': origin, 'Access-Control-Allow-Headers': 'authorization, content-type, apikey, x-client-info',
  'Access-Control-Allow-Methods': 'POST, OPTIONS', Vary: 'Origin' };
const reply = (status: number, body: unknown) => new Response(JSON.stringify(body), { status, headers: { ...cors, 'Content-Type': 'application/json' } });
const admin = createClient(env('SUPABASE_URL'), env('SUPABASE_SERVICE_ROLE_KEY'), { auth: { persistSession: false } });

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response(null, { headers: cors });
  if (req.method !== 'POST') return reply(404, { error: 'Unknown route' });
  if (origin && req.headers.get('origin') && req.headers.get('origin') !== origin) return reply(403, { error: 'Origin not allowed' });
  const auth = req.headers.get('Authorization');
  if (!auth) return reply(401, { error: 'Sign in first' });
  if (Number(req.headers.get('content-length') ?? 0) > 4_500_000) return reply(413, { error: 'The photo is too large.' });
  const body = await req.json().catch(() => ({}));
  const sb = createClient(env('SUPABASE_URL'), env('SUPABASE_ANON_KEY'), { global: { headers: { Authorization: auth } }, auth: { persistSession: false } });
  // deno-lint-ignore no-explicit-any
  const rpc = async (name: string, args: any) => { const { data, error } = await sb.rpc(name, args); if (error) throw new Error(error.message); return data; };
  // deno-lint-ignore no-explicit-any
  const serviceRpc = async (name: string, args: any) => { const { data, error } = await admin.rpc(name, args); if (error) throw new Error(error.message); return data; };
  try {
    // A demo visitor's own photo goes nowhere (0548)
    if (body?.image && await rpc('demo_files_closed', {}).catch(() => true)) return reply(403, { error: 'The demo doesn\'t take a photo of your own. Ask in words, and the answer comes from the made-up work order.' });
    const r = await rpc('ai_route', {}).catch(() => null);
    const mine = r?.allowed && r.personal?.allowed && r.personal?.has_key
      ? await serviceRpc('ai_key_for_call', { p_org: r.org, p_person: r.person, p_source: 'personal' }).catch(() => null) : null;
    const { status, out } = await help(rpc, serviceRpc, mine, body);
    return reply(status, out);
  } catch (e) {
    return reply(502, { error: String((e as Error).message) });
  }
});
