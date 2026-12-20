// Supabase Edge Function: a game ticket's Apple Wallet pass (migration 0280).
//   POST /wallet-pass  (signed in) {ticket}  ->  {allowed: true, pass: <base64 .pkpass>} or {allowed: false, reason}
// Asks the database for the ticket's pass words as the signed-in person (ticket_pass_data, which checks that they hand
// out tickets), builds the pass (pass.js) and signs its manifest with the district's pass certificate. The certificate
// and its key stay in this service's secrets and never reach a phone or a browser.
// Deploy with verify_jwt = false (it checks the session itself, like wo-help). Secrets: SUPABASE_URL and
// SUPABASE_ANON_KEY (set by Supabase); ALLOWED_ORIGIN; and the district's own WALLET_PASS_TYPE_ID, WALLET_TEAM_ID,
// WALLET_CERT_PEM (the Pass Type ID certificate), WALLET_KEY_PEM (its private key) and WALLET_WWDR_PEM (Apple's
// Worldwide Developer Relations intermediate certificate). Until those are set, it says so and builds nothing.
import { createClient } from 'npm:@supabase/supabase-js@2.45.4';
import forge from 'npm:node-forge@1.3.1';
import { base64, manifest, passFiles, passJson, setupProblem, zip } from './pass.js';

const env = (k: string) => Deno.env.get(k) ?? '';
const origin = env('ALLOWED_ORIGIN');
const cors = { 'Access-Control-Allow-Origin': origin, 'Access-Control-Allow-Headers': 'authorization, content-type, apikey, x-client-info',
  'Access-Control-Allow-Methods': 'POST, OPTIONS', Vary: 'Origin' };
const reply = (status: number, body: unknown) => new Response(JSON.stringify(body), { status, headers: { ...cors, 'Content-Type': 'application/json' } });
const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

// A detached PKCS #7 signature of the manifest, with the pass certificate and Apple's intermediate.
function sign(manifestText: string): Uint8Array {
  const cert = forge.pki.certificateFromPem(env('WALLET_CERT_PEM'));
  const wwdr = forge.pki.certificateFromPem(env('WALLET_WWDR_PEM'));
  const key = forge.pki.privateKeyFromPem(env('WALLET_KEY_PEM'));
  const p7 = forge.pkcs7.createSignedData();
  p7.content = forge.util.createBuffer(manifestText, 'utf8');
  p7.addCertificate(cert);
  p7.addCertificate(wwdr);
  p7.addSigner({ key, certificate: cert, digestAlgorithm: forge.pki.oids.sha256,
    authenticatedAttributes: [{ type: forge.pki.oids.contentType, value: forge.pki.oids.data },
      { type: forge.pki.oids.messageDigest }, { type: forge.pki.oids.signingTime, value: new Date() }] });
  p7.sign({ detached: true });
  const der = forge.asn1.toDer(p7.toAsn1()).getBytes();
  return Uint8Array.from(der, (c: string) => c.charCodeAt(0));
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response(null, { headers: cors });
  if (req.method !== 'POST') return reply(404, { error: 'Unknown route' });
  if (origin && req.headers.get('origin') && req.headers.get('origin') !== origin) return reply(403, { error: 'Origin not allowed' });
  const auth = req.headers.get('Authorization');
  if (!auth) return reply(401, { error: 'Sign in first' });
  if (Number(req.headers.get('content-length') ?? 0) > 2_000) return reply(413, { error: 'Too large.' });
  const body = await req.json().catch(() => ({}));
  if (!uuid.test(String(body?.ticket ?? ''))) return reply(400, { allowed: false, reason: 'Choose a ticket first. The pass is made for one ticket.' });
  const sb = createClient(env('SUPABASE_URL'), env('SUPABASE_ANON_KEY'), { global: { headers: { Authorization: auth } }, auth: { persistSession: false } });
  const { data, error } = await sb.rpc('ticket_pass_data', { p_ticket: body.ticket });
  if (error) return reply(400, { allowed: false, reason: error.message });
  if (!data?.allowed) return reply(200, { allowed: false, reason: data?.reason || 'That ticket can\'t have a pass. Ask Facility Rentals.' });
  const problem = setupProblem(env);
  if (problem) return reply(200, { allowed: false, reason: problem });
  try {
    const files: Record<string, Uint8Array> = passFiles(passJson(data, { passTypeId: env('WALLET_PASS_TYPE_ID'), teamId: env('WALLET_TEAM_ID') }));
    const list = JSON.stringify(await manifest(files));
    files['manifest.json'] = new TextEncoder().encode(list);
    files['signature'] = sign(list);
    return reply(200, { allowed: true, pass: base64(zip(files)) });
  } catch (e) {
    console.error('wallet-pass', e instanceof Error ? e.message : e);
    return reply(500, { allowed: false, reason: 'The pass could not be signed. The district\'s pass certificate may have expired; Facility Rentals can show the code on screen meanwhile.' });
  }
});
