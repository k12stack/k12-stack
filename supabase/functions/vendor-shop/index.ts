// Supabase Edge Function: shopping on a vendor's own website (0620, cXML "punchout"). Ready, and not published: a district turns it on with
// the setting vendor_sites after a vendor gives it an address and a shared word.
//   POST /vendor-shop/secret  (signed in, Purchasing) {site, secret} -> keeps the vendor's shared word, encrypted. It is never read back.
//   POST /vendor-shop/start   (signed in) {site} -> asks the vendor for a shopping page and answers {url}
//   POST /vendor-shop/return?d=...&visit=... (the vendor's page, from the person's browser) -> puts the cart in that person's cart, once, and sends
//        the browser back to Shop. Whoever holds a visit's id can only add lines to that one person's unsent cart.
// The vendor learns which district is shopping. It is never told who.
// Deploy with verify_jwt = false; each route checks its caller itself.
//
// Secrets: TOKEN_ENCRYPTION_KEY (the same one Canva uses), APP_URL, ALLOWED_ORIGIN. SUPABASE_URL, SUPABASE_ANON_KEY and
//   SUPABASE_SERVICE_ROLE_KEY are provided by Supabase. The shared word is never logged or returned.
import { createClient } from 'npm:@supabase/supabase-js@2.45.4';
import { encrypt, decrypt } from '../canva/canva.js';
import { outboundFetch, screen } from '../_shared/outbound.js';
import { setupRequest, setupResponse, orderMessage, fromForm } from './cxml.js';

const env = (k: string) => Deno.env.get(k) ?? '';
const origin = env('ALLOWED_ORIGIN');
const cors = { 'Access-Control-Allow-Origin': origin, 'Access-Control-Allow-Headers': 'authorization, content-type, apikey, x-client-info', 'Access-Control-Allow-Methods': 'POST, OPTIONS', Vary: 'Origin' };
const reply = (status: number, body: unknown) => new Response(JSON.stringify(body), { status, headers: { ...cors, 'Content-Type': 'application/json' } });
const service = createClient(env('SUPABASE_URL'), env('SUPABASE_SERVICE_ROLE_KEY'), { auth: { persistSession: false } });
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;

Deno.serve(async (req) => {
  const at = new URL(req.url), path = at.pathname.replace(/^.*?\/vendor-shop/, '');
  if (req.method === 'OPTIONS') return new Response(null, { headers: cors });
  if (req.method !== 'POST') return reply(405, { error: 'POST only' });
  try {
    if (path === '/return') {
      const shop = (said: string) => Response.redirect(`${env('APP_URL')}#/campus/shop?back=${said}`, 303), visit = at.searchParams.get('visit') ?? '', org = at.searchParams.get('d') ?? '';
      if (!UUID.test(visit) || !UUID.test(org) || Number(req.headers.get('content-length') ?? 0) > 3_000_000) return shop('no');
      const m = orderMessage(fromForm(await req.formData()));
      if (!m || m.visit !== visit || !m.dollars) return shop('no');
      const { data } = await service.rpc('vendor_visit_back', { p_org: org, p_visit: visit, p_items: m.items });
      return shop(data?.allowed ? (data.left_out ? 'some' : 'yes') : 'no');
    }

    if (origin && req.headers.get('origin') && req.headers.get('origin') !== origin) return reply(403, { error: 'Origin not allowed' });
    const auth = req.headers.get('Authorization');
    if (!auth) return reply(401, { error: 'Sign in first' });
    const sb = createClient(env('SUPABASE_URL'), env('SUPABASE_ANON_KEY'), { global: { headers: { Authorization: auth } }, auth: { persistSession: false } });
    const { site, secret } = await req.json().catch(() => ({}));
    if (!UUID.test(site ?? '')) return reply(400, { error: 'Choose a vendor.' });

    if (path === '/secret') {
      if (typeof secret !== 'string' || secret.trim().length < 4 || secret.length > 200) return reply(400, { error: 'Enter the shared word the vendor gave you.' });
      const { data: ok } = await sb.rpc('may_set_vendor_site', { p_id: site });
      if (!ok?.allowed) return reply(403, { error: ok?.reason ?? 'Not allowed' });
      await service.rpc('vendor_site_secret_put', { p_org: ok.org, p_site: site, p_secret_enc: await encrypt(secret.trim(), env('TOKEN_ENCRYPTION_KEY')) });
      return reply(200, { allowed: true });
    }
    if (path === '/start') {
      const { data: v } = await sb.rpc('start_vendor_visit', { p_site: site });
      if (!v?.allowed) return reply(403, { error: v?.reason ?? 'Not allowed' });
      const { data: d } = await service.rpc('vendor_visit_details', { p_org: v.org, p_visit: v.visit });
      if (!d) return reply(409, { error: 'Shopping on that vendor\'s site is not open.' });
      // Six things go out, none about a person: the two numbers, their kind, the shared word, the trip's id and the way back. They are not run
      // through the text screen, which reads long digits as a card and would change them. Purchasing's own typing is screened: a number that
      // reads as a Social Security number or an email stops the call.
      const typed = `${d.from_id} ${d.to_id}`, screened = screen({ destination: 'external', value: typed, only: ['ssn', 'email', 'birth_date'] });
      if (screened.value !== typed) return reply(409, { error: 'One of the numbers for this vendor looks like a person\'s own. Ask Purchasing to check it.' });
      const body = setupRequest({ ...d, secret: await decrypt(d.secret_enc, env('TOKEN_ENCRYPTION_KEY')), visit: v.visit, returnUrl: `${env('SUPABASE_URL')}/functions/v1/vendor-shop/return?d=${v.org}&visit=${v.visit}` });
      const r = await outboundFetch(d.address, { method: 'POST', headers: { 'Content-Type': 'text/xml; charset=utf-8' }, body, redirect: 'error', signal: AbortSignal.timeout(20_000) }, { purpose: 'service', screened });
      if (!r.ok) return reply(502, { error: `The vendor's site answered ${r.status}. Try again, or tell Purchasing.` });
      const said = setupResponse(await r.text());
      return said.ok ? reply(200, { url: said.url }) : reply(502, { error: said.reason });
    }
    return reply(404, { error: 'Not found' });
  } catch (e) {
    console.error('vendor-shop', path, (e as Error).name);
    return reply(500, { error: 'Something went wrong. Try again.' });
  }
});
