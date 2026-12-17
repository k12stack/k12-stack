// Supabase Edge Function: Canva for teachers, through the Canva Connect API.
//   POST /canva/start      (signed in)  -> the Canva sign-in address (OAuth 2.0 + PKCE)
//   GET  /canva/callback   (from Canva) -> stores the teacher's tokens, encrypted, and returns to the app
//   POST /canva/design     (signed in)  {item, title, type} -> a new Canva design linked to the teacher's library item
// The database checks both keys (Architect + ai.connectors) at start and when the link is attached (0080).
// Deploy with verify_jwt = false (Canva's callback has no Supabase session); /start and /design check the person themselves.
//
// Secrets: CANVA_CLIENT_ID, CANVA_CLIENT_SECRET, TOKEN_ENCRYPTION_KEY (32 random bytes, base64), CANVA_REDIRECT_URI
//   (this function's /callback address, registered in Canva's Developer Portal), APP_URL, ALLOWED_ORIGIN.
//   SUPABASE_URL, SUPABASE_ANON_KEY and SUPABASE_SERVICE_ROLE_KEY are provided by Supabase.
import { createClient } from 'npm:@supabase/supabase-js@2.45.4';
import { pkce, randomString, authorizeUrl, encrypt, decrypt, tokenRequest, createDesignRequest, designLink, safeReturn } from './canva.js';
import { outboundFetch, screen } from '../_shared/outbound.js';

const env = (k: string) => Deno.env.get(k) ?? '';
const origin = env('ALLOWED_ORIGIN');
const cors = { 'Access-Control-Allow-Origin': origin, 'Access-Control-Allow-Headers': 'authorization, content-type, apikey, x-client-info',
  'Access-Control-Allow-Methods': 'POST, OPTIONS', Vary: 'Origin' };
const reply = (status: number, body: unknown) => new Response(JSON.stringify(body), { status, headers: { ...cors, 'Content-Type': 'application/json' } });
const service = createClient(env('SUPABASE_URL'), env('SUPABASE_SERVICE_ROLE_KEY'), { auth: { persistSession: false } });
const asPerson = (auth: string) => createClient(env('SUPABASE_URL'), env('SUPABASE_ANON_KEY'), { global: { headers: { Authorization: auth } }, auth: { persistSession: false } });

async function accessToken(org: string, person: string) {
  const { data } = await service.rpc('oauth_tokens_get', { p_org: org, p_person: person, p_provider: 'canva' });
  if (!data?.allowed) return null;
  const key = env('TOKEN_ENCRYPTION_KEY');
  if (data.expires_at && Date.parse(data.expires_at) > Date.now() + 60_000) return decrypt(data.access_enc, key);
  if (!data.refresh_enc) return null;
  const { url, init } = tokenRequest({ clientId: env('CANVA_CLIENT_ID'), clientSecret: env('CANVA_CLIENT_SECRET'), refreshToken: await decrypt(data.refresh_enc, key) });
  const r = await outboundFetch(url, init, { purpose: 'credentials' });
  if (!r.ok) return null;
  const t = await r.json();
  // Canva's refresh tokens are single use: store the new one before using the access token
  await service.rpc('oauth_tokens_put', { p_org: org, p_person: person, p_provider: 'canva', p_access_enc: await encrypt(t.access_token, key),
    p_refresh_enc: t.refresh_token ? await encrypt(t.refresh_token, key) : null, p_expires_at: new Date(Date.now() + (t.expires_in ?? 3600) * 1000).toISOString() });
  return t.access_token as string;
}

Deno.serve(async (req) => {
  const url = new URL(req.url);
  const path = url.pathname.replace(/^.*?\/canva/, '');
  if (req.method === 'OPTIONS') return new Response(null, { headers: cors });
  try {
    if (path === '/callback' && req.method === 'GET') {
      const back = (q: string) => Response.redirect(`${env('APP_URL')}#/learning/library?canva=${q}`, 302);
      const state = url.searchParams.get('state') ?? '';
      const { data: s } = await service.rpc('oauth_state_take', { p_state: state });
      if (!s?.allowed || !url.searchParams.get('code')) return back('failed');
      const key = env('TOKEN_ENCRYPTION_KEY');
      const { url: tu, init } = tokenRequest({ clientId: env('CANVA_CLIENT_ID'), clientSecret: env('CANVA_CLIENT_SECRET'), redirectUri: env('CANVA_REDIRECT_URI'),
        code: url.searchParams.get('code')!, verifier: await decrypt(s.verifier_enc, key) });
      const r = await outboundFetch(tu, init, { purpose: 'credentials' });
      if (!r.ok) return back('failed');
      const t = await r.json();
      await service.rpc('oauth_tokens_put', { p_org: s.org, p_person: s.person, p_provider: 'canva', p_access_enc: await encrypt(t.access_token, key),
        p_refresh_enc: t.refresh_token ? await encrypt(t.refresh_token, key) : null, p_expires_at: new Date(Date.now() + (t.expires_in ?? 3600) * 1000).toISOString() });
      return Response.redirect(safeReturn(env('APP_URL'), s.return_to ?? '') , 302);
    }

    if (req.method !== 'POST') return reply(405, { error: 'POST only' });
    if (origin && req.headers.get('origin') && req.headers.get('origin') !== origin) return reply(403, { error: 'Origin not allowed' });
    const auth = req.headers.get('Authorization');
    if (!auth) return reply(401, { error: 'Sign in first' });
    const sb = asPerson(auth);
    const { data: me } = await sb.rpc('connection_whoami');
    if (!me?.allowed) return reply(401, { error: 'Sign in first' });

    if (path === '/start') {
      const { return_to } = await req.json().catch(() => ({}));
      const { verifier, challenge } = await pkce();
      const state = `${me.org}.${randomString(32)}`;
      const { data, error } = await sb.rpc('oauth_state_put', { p_provider: 'canva', p_state: state,
        p_verifier_enc: await encrypt(verifier, env('TOKEN_ENCRYPTION_KEY')), p_return_to: return_to ?? null });
      if (error || !data?.allowed) return reply(403, { error: data?.reason ?? 'Canva isn\'t available.' });
      return reply(200, { url: authorizeUrl({ clientId: env('CANVA_CLIENT_ID'), redirectUri: env('CANVA_REDIRECT_URI'), challenge, state }) });
    }

    if (path === '/design') {
      const { item, title, type } = await req.json();
      const token = await accessToken(me.org, me.person);
      if (!token) return reply(409, { error: 'Connect Canva first.', connect: true });
      // R7: the design's title is the only district text sent to Canva; personal information is filtered out first
      const s = screen({ destination: 'external', value: String(title ?? '') });
      const { url: du, init } = createDesignRequest({ token, title: s.value, type: type ?? 'presentation' });
      const r = await outboundFetch(du, init, { purpose: 'service', screened: s });
      if (!r.ok) return reply(502, { error: 'Canva didn\'t create the design.' });
      const link = designLink(await r.json());
      const { data, error } = await sb.rpc('attach_cloud_file', { p_target: 'library_item', p_id: item, p_provider: 'canva', p_file: link });
      if (error || !data?.allowed) return reply(403, { error: data?.reason ?? 'Couldn\'t attach the design.' });
      return reply(200, { url: link.url });
    }
    return reply(404, { error: 'not found' });
  } catch (e) {
    return reply(400, { error: (e as Error).message });
  }
});
