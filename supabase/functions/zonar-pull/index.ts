// Supabase Edge Function: bus positions from Zonar (Transportation phase 6, 0243).
//   POST /zonar-pull/credentials (signed in, Transportation Manager or above) {account, base_url, username, password}
//        -> saves the account and address in the database (tr_gps_connection_save checks the person and the address),
//           and the user name and password, encrypted, in connection_tokens under that person, provider 'zonar'.
//   POST /zonar-pull/scheduled  (a scheduler, x-k12-kick header) -> for every district that reads Zonar
//        (tr_gps_due), pulls the current positions once and records them (tr_record_positions).
// Deploy with verify_jwt = false; each route checks its caller itself. Nothing here runs until the owner deploys
// it, sets the secrets, schedules /scheduled, and a district sets its provider to Zonar and connects its account.
//
// Use a read-only Zonar account. Zonar takes the password in the query string, so the request address is never
// logged, returned or stored (zonar.js). The request and answer formats are NOT VERIFIED against Zonar's documentation.
//
// Secrets: TOKEN_ENCRYPTION_KEY (the same one Canva and OneRoster use), KICK_SECRET (required: without it
//   /scheduled refuses), ALLOWED_ORIGIN. SUPABASE_URL, SUPABASE_ANON_KEY and SUPABASE_SERVICE_ROLE_KEY come from Supabase.
import { createClient } from 'npm:@supabase/supabase-js@2.45.4';
import { encrypt, decrypt } from '../canva/canva.js';
import { kickAllowed } from '../_shared/kick.js';
import { pull, safeError, dbData } from './zonar.js';
import { gated } from '../_shared/outbound.js';

const env = (k: string) => Deno.env.get(k) ?? '';
// The district's own GPS system: a read of data it already keeps there, through the outbound gate (policy R7). No
// district data is sent; the request carries only the account and its read-only sign-in.
const zonarFetch = gated({ purpose: 'district_system', allowPrivate: env('K12_DISTRICT_SERVER') === 'true' });
const origin = env('ALLOWED_ORIGIN');
const cors = { 'Access-Control-Allow-Origin': origin, 'Access-Control-Allow-Headers': 'authorization, content-type, apikey, x-client-info',
  'Access-Control-Allow-Methods': 'POST, OPTIONS', Vary: 'Origin' };
const reply = (status: number, body: unknown) => new Response(JSON.stringify(body), { status, headers: { ...cors, 'Content-Type': 'application/json' } });
const service = createClient(env('SUPABASE_URL'), env('SUPABASE_SERVICE_ROLE_KEY'), { auth: { persistSession: false } });
const asPerson = (auth: string) => createClient(env('SUPABASE_URL'), env('SUPABASE_ANON_KEY'), { global: { headers: { Authorization: auth } }, auth: { persistSession: false } });

Deno.serve(async (req) => {
  const path = new URL(req.url).pathname.replace(/^.*?\/zonar-pull/, '');
  if (req.method === 'OPTIONS') return new Response(null, { headers: cors });
  if (req.method !== 'POST') return reply(405, { error: 'POST only' });

  if (path === '/scheduled') {
    if (!env('KICK_SECRET') || !kickAllowed(req.headers, env('KICK_SECRET'))) return reply(403, { error: 'Not allowed' });
    let due;
    try { due = dbData(await service.rpc('tr_gps_due'), 'Listing the districts to read'); } catch (e) { return reply(502, { error: safeError(e) }); }
    const out = [];
    for (const d of due ?? []) {
      let user = '', pass = '';
      try {
        const t = dbData(await service.rpc('oauth_tokens_get', { p_org: d.org, p_person: d.owner, p_provider: 'zonar' }), 'Reading the saved sign-in');
        if (!t?.allowed) throw new Error('The Zonar connection has no saved sign-in. A Manager enters it again.');
        [user, pass] = JSON.parse(await decrypt(t.access_enc, env('TOKEN_ENCRYPTION_KEY')));
        const rows = await pull(zonarFetch, d, user, pass);
        const rec = dbData(await service.rpc('tr_record_positions', { p_org: d.org, p_source: 'zonar', p_rows: rows }), 'Saving the readings');
        dbData(await service.rpc('tr_gps_pulled', { p_org: d.org, p_provider: 'zonar', p_error: null, p_positions: rec?.taken ?? 0 }), 'Noting the read');
        out.push({ org: d.org, taken: rec?.taken ?? 0, unknown: rec?.unknown ?? 0, refused: rec?.refused ?? 0 });
      } catch (e) {
        const msg = safeError(e, [user, pass]);
        await service.rpc('tr_gps_pulled', { p_org: d.org, p_provider: 'zonar', p_error: msg, p_positions: null });
        out.push({ org: d.org, error: msg });
      }
    }
    return reply(200, { pulled: out });
  }

  try {
    if (origin && req.headers.get('origin') && req.headers.get('origin') !== origin) return reply(403, { error: 'Origin not allowed' });
    const auth = req.headers.get('Authorization');
    if (!auth) return reply(401, { error: 'Sign in first' });
    const sb = asPerson(auth);
    const { data: me } = await sb.rpc('connection_whoami');
    if (!me?.allowed) return reply(401, { error: 'Sign in first' });
    const body = await req.json().catch(() => ({}));

    if (path === '/credentials') {
      const { account, base_url, username, password } = body;
      if (!account || !base_url || !username || !password) return reply(400, { error: 'The account, the address, the user name and the password are all needed.' });
      if (String(username).length > 200 || String(password).length > 200) return reply(400, { error: 'That user name or password is too long.' });
      // The right to set this up, and the address, are checked in the database; the owner is the person saving it.
      const { data: ok } = await sb.rpc('tr_gps_connection_save', { p_account: account, p_base_url: base_url });
      if (!ok?.allowed) return reply(403, ok ?? { error: 'Not allowed' });
      dbData(await service.rpc('oauth_tokens_put', { p_org: me.org, p_person: me.person, p_provider: 'zonar',
        p_access_enc: await encrypt(JSON.stringify([String(username), String(password)]), env('TOKEN_ENCRYPTION_KEY')), p_refresh_enc: null, p_expires_at: null }), 'Saving the sign-in');
      return reply(200, { allowed: true });
    }
    return reply(404, { error: 'Unknown route' });
  } catch (e) {
    return reply(502, { error: safeError(e) });
  }
});
