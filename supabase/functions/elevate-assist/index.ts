// Supabase Edge Function: drafting help for the person making a visit in the Elevate Stack (phase 11, migration 0197).
//   POST /elevate-assist/suggest  (signed in, the visit's observer) {observation, kind: 'Dimensions' | 'Organize notes' | 'Feedback draft'}
//        -> suggestions saved as drafts for the observer to accept or decline.
//   POST /elevate-assist/transcribe  (signed in, the visit's observer) {file}
//        -> a voice note's transcript, drafted with the observer's own OpenAI key and saved as their working text (0201).
// A person's own AI key (ai_my_key, 0201) is used when they saved one and the district allows it; otherwise the
// deployment's model settings below, under the district's AI policy.
// Everything runs as the signed-in person: the database decides who may ask, whether a model may be used (the district's
// setting, then Core's ai_check), what text it may see, and what is kept of its answer. This function holds no service key.
// With no model configured, or when policy says no, keyword rules in the database make the suggestion instead.
// Deploy with verify_jwt = false. Secrets: see ../pir-assist/providers.js; ALLOWED_ORIGIN.
import { createClient } from 'npm:@supabase/supabase-js@2.45.4';
import { provider } from '../pir-assist/providers.js';
import { suggest, transcribe, personalEnv, KINDS } from './assist.js';

const env = (k: string) => Deno.env.get(k) ?? '';
const origin = env('ALLOWED_ORIGIN');
const cors = { 'Access-Control-Allow-Origin': origin, 'Access-Control-Allow-Headers': 'authorization, content-type, apikey, x-client-info',
  'Access-Control-Allow-Methods': 'POST, OPTIONS', Vary: 'Origin' };
const reply = (status: number, body: unknown) => new Response(JSON.stringify(body), { status, headers: { ...cors, 'Content-Type': 'application/json' } });

Deno.serve(async (req) => {
  const path = new URL(req.url).pathname.replace(/^.*?\/elevate-assist/, '');
  if (req.method === 'OPTIONS') return new Response(null, { headers: cors });
  if (req.method !== 'POST' || !['/suggest', '/transcribe'].includes(path)) return reply(404, { error: 'Unknown route' });
  if (origin && req.headers.get('origin') && req.headers.get('origin') !== origin) return reply(403, { error: 'Origin not allowed' });
  const auth = req.headers.get('Authorization');
  if (!auth) return reply(401, { error: 'Sign in first' });
  const body = await req.json().catch(() => ({}));
  if (path === '/suggest' && (!body.observation || !KINDS.includes(body.kind))) return reply(400, { error: 'Which visit, and what kind of help?' });
  if (path === '/transcribe' && !body.file) return reply(400, { error: 'Which voice note?' });
  const sb = createClient(env('SUPABASE_URL'), env('SUPABASE_ANON_KEY'), { global: { headers: { Authorization: auth } }, auth: { persistSession: false } });
  // deno-lint-ignore no-explicit-any
  const rpc = async (name: string, args: any) => { const { data, error } = await sb.rpc(name, args); if (error) throw new Error(error.message); return data; };
  try {
    const mine = await rpc('ai_my_key', {}).catch(() => null);
    if (path === '/transcribe') {
      const download = async (p: string) => { const { data, error } = await sb.storage.from('elevate-visit-files').download(p); if (error || !data) throw new Error(error?.message || 'The recording could not be read.'); return data; };
      const out = await transcribe(rpc, download, mine, body.file);
      return reply(out?.allowed === false ? 403 : 200, out);
    }
    const ownEnv = personalEnv(mine, env);
    const p = ownEnv ? provider(ownEnv) : provider(env);
    const out = await suggest(rpc, p && ownEnv ? { ...p, own: true } : p, body.observation, body.kind);
    return reply(out?.allowed === false ? 403 : 200, out);
  } catch (e) {
    return reply(502, { error: String((e as Error).message) });
  }
});
