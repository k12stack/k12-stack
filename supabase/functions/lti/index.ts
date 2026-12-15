// Supabase Edge Function: LTI 1.3 platform endpoints for K12 Stack.
//   GET  /lti/jwks                              the platform's public key
//   GET|POST /lti/auth                          the tool's OIDC authentication request -> a signed id_token, posted to the tool
//   POST /lti/token                             client_credentials with a signed client assertion -> an access token (one hour)
//   GET  /lti/ags/<ref>/lineitems | /lineitem   the link's one line item
//   POST /lti/ags/<ref>/lineitem/scores         a score, held for the teacher to accept
//   GET  /lti/nrps/<ref>/memberships            the class roster, by pseudonym
// The database decides everything (0080): which launch, which tool, which redirect, which scopes, which student.
// This function only signs and verifies. Deploy with verify_jwt = false: tools call it without a Supabase session.
//
// Secrets (supabase secrets set ...):
//   LTI_PRIVATE_JWK   the platform's RSA private key as a JWK with a kid (generate once; rotate by adding a new kid)
//   LTI_ISSUER        this function's address, e.g. https://<project>.supabase.co/functions/v1/lti (same as the Architect's issuer setting)
//   SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY   provided by Supabase
import { createClient } from 'npm:@supabase/supabase-js@2.45.4';
import { publicJwk, signJwt, verifyJwt, idTokenPayload, parseAuthRequest, formPostHtml, mapScopes, unmapScopes, parseScore,
  newToken, sha256Hex, orgOf } from './lti.js';
import { outboundFetch } from '../_shared/outbound.js';

const issuer = (Deno.env.get('LTI_ISSUER') ?? '').replace(/\/$/, '');
const db = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, { auth: { persistSession: false } });
const json = (status: number, body: unknown, type = 'application/json') =>
  new Response(JSON.stringify(body), { status, headers: { 'Content-Type': type, 'Cache-Control': 'no-store' } });
const oauthError = (status: number, error: string) => json(status, { error });
const privateKey = () => JSON.parse(Deno.env.get('LTI_PRIVATE_JWK') ?? 'null');
const jwksCache = new Map<string, { at: number; keys: unknown }>();

async function toolJwks(url: string) {
  const hit = jwksCache.get(url);
  if (hit && Date.now() - hit.at < 10 * 60 * 1000) return hit.keys;
  const r = await outboundFetch(url, { headers: { Accept: 'application/json' } }, { purpose: 'credentials' });
  if (!r.ok) throw new Error('could not fetch the tool keys');
  const keys = await r.json();
  jwksCache.set(url, { at: Date.now(), keys });
  return keys;
}
const bearer = (req: Request) => (req.headers.get('Authorization') ?? '').replace(/^Bearer\s+/i, '');

Deno.serve(async (req) => {
  const url = new URL(req.url);
  const path = url.pathname.replace(/^.*?\/lti/, '');
  try {
    if (path === '/jwks' && req.method === 'GET') {
      return json(200, { keys: [publicJwk(privateKey())] });
    }

    if (path === '/auth' && (req.method === 'GET' || req.method === 'POST')) {
      const params = req.method === 'POST' ? new URLSearchParams(await req.text()) : url.searchParams;
      let a;
      try { a = parseAuthRequest(params); } catch (e) { return new Response(String((e as Error).message), { status: 400 }); }
      const { data, error } = await db.rpc('lti_launch_claims', { p_login_hint: a.login_hint, p_message_hint: a.lti_message_hint,
        p_client_id: a.client_id, p_redirect_uri: a.redirect_uri, p_nonce: a.nonce, p_base_url: issuer });
      if (error || !data?.allowed) {
        // Errors go back to the tool's redirect only when it is one the database confirmed; otherwise a plain page
        return new Response('This launch has expired or isn\'t valid. Go back to K12 Stack and open the tool again.', { status: 400 });
      }
      const idToken = await signJwt(idTokenPayload(data.claims, issuer), privateKey());
      return new Response(formPostHtml(data.redirect_uri, { id_token: idToken, state: a.state }), {
        status: 200, headers: { 'Content-Type': 'text/html; charset=utf-8', 'Cache-Control': 'no-store',
          'Content-Security-Policy': `default-src 'none'; script-src 'unsafe-inline'; form-action ${new URL(data.redirect_uri).origin}` } });
    }

    if (path === '/token' && req.method === 'POST') {
      const f = new URLSearchParams(await req.text());
      if (f.get('grant_type') !== 'client_credentials') return oauthError(400, 'unsupported_grant_type');
      if (f.get('client_assertion_type') !== 'urn:ietf:params:oauth:client-assertion-type:jwt-bearer') return oauthError(400, 'invalid_request');
      const assertion = f.get('client_assertion') ?? '';
      let claimed;
      try { claimed = JSON.parse(new TextDecoder().decode(Uint8Array.from(atob(assertion.split('.')[1].replace(/-/g, '+').replace(/_/g, '/')), c => c.charCodeAt(0)))); }
      catch { return oauthError(400, 'invalid_request'); }
      const clientId = String(claimed?.sub ?? '');
      const { data: tool } = await db.rpc('lti_tool_for_client', { p_client_id: clientId });
      if (!tool?.allowed) return oauthError(401, 'invalid_client');
      try { await verifyJwt(assertion, await toolJwks(tool.jwks_url), { iss: clientId, aud: `${issuer}/token` }); }
      catch { return oauthError(401, 'invalid_client'); }
      const token = newToken(orgOf(clientId)!);
      const { data: stored } = await db.rpc('lti_store_token', { p_client_id: clientId, p_token_sha256: await sha256Hex(token), p_scopes: mapScopes(f.get('scope')) });
      if (!stored?.allowed) return oauthError(400, 'invalid_scope');
      return json(200, { access_token: token, token_type: 'Bearer', expires_in: stored.expires_in, scope: unmapScopes(stored.scopes) });
    }

    let m = path.match(/^\/ags\/([0-9a-f-]{36}\.[0-9a-f-]{36})\/(lineitems|lineitem)$/);
    if (m && req.method === 'GET') {
      const { data } = await db.rpc('lti_line_item', { p_token: bearer(req), p_link_ref: m[1], p_base_url: issuer });
      if (!data?.allowed) return oauthError(401, 'invalid_token');
      return m[2] === 'lineitems' ? json(200, [data.item], 'application/vnd.ims.lis.v2.lineitemcontainer+json')
        : json(200, data.item, 'application/vnd.ims.lis.v2.lineitem+json');
    }
    m = path.match(/^\/ags\/([0-9a-f-]{36}\.[0-9a-f-]{36})\/lineitem\/scores$/);
    if (m && req.method === 'POST') {
      let s;
      try { s = parseScore(await req.json()); } catch (e) { return json(400, { error: (e as Error).message }); }
      const { data } = await db.rpc('lti_post_score', { p_token: bearer(req), p_link_ref: m[1], p_user_id: s.userId, p_score_given: s.scoreGiven,
        p_score_maximum: s.scoreMaximum, p_activity: s.activityProgress, p_grading: s.gradingProgress, p_timestamp: s.timestamp, p_comment: s.comment });
      if (!data?.allowed) return json(data?.reason === 'unauthorized' ? 401 : 400, { error: data?.reason ?? 'refused' });
      return new Response(null, { status: 204 });
    }
    m = path.match(/^\/nrps\/([0-9a-f-]{36}\.[0-9a-f-]{36})\/memberships$/);
    if (m && req.method === 'GET') {
      const { data } = await db.rpc('lti_members', { p_token: bearer(req), p_link_ref: m[1] });
      if (!data?.allowed) return oauthError(401, 'invalid_token');
      return json(200, { id: url.toString(), context: data.context, members: data.members }, 'application/vnd.ims.lti-nrps.v2.membershipcontainer+json');
    }
    return json(404, { error: 'not found' });
  } catch (_e) {
    return json(500, { error: 'server error' });
  }
});
