// The LTI 1.3 platform's addresses, apart from the server they run on, so a stand-in tool can try them in a test (platform.test.mjs).
//   GET  /jwks                                  the public keys: the one that signs, the next one, and the last one
//   GET|POST /auth                              the tool's own request (OIDC) -> on to K12 Stack's page with a signed launch
//   POST /pick/<ref>                            what a teacher picked inside the tool (Deep Linking 2.0) -> waits for the teacher
//   POST /token                                 a tool proves who it is with a signed request -> a key for an hour
//   GET  /ags/<ref>/lineitems | /lineitem       the link's one gradebook column
//   POST /ags/<ref>/lineitem/scores             a score, which waits for the teacher
//   GET  /ags/<ref>/lineitem/results            released grades in the tool's own column, by code
//   GET  /nrps/<ref>/memberships                the class list, by code
// The database decides everything (0080, 0694): which launch, tool, return address, scope, class and student, and whether the connection is
// on at all. This code signs, checks signatures and shapes answers.
import { claimed, idTokenPayload, mapScopes, newToken, orgOf, parseAuthRequest, parsePick, parseScore, platformKeys, sha256Hex, signJwt, ticket, unmapScopes, verifyJwt } from './lti.js';

const NS = 'https://purl.imsglobal.org/spec/lti/claim/';
const json = (status, body, type = 'application/json', more = {}) => new Response(JSON.stringify(body), { status, headers: { 'Content-Type': type, 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff', ...more } });
const plain = (status, text) => new Response(text, { status, headers: { 'Content-Type': 'text/plain; charset=utf-8', 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff' } });
const no = (status, error) => json(status, { error });
const bearer = req => (req.headers.get('Authorization') ?? '').replace(/^Bearer\s+/i, '');
const REF = '([0-9a-f-]{36}\\.[0-9a-f-]{36})';

/** rpc(name, args) answers from the database as the server; get(url) fetches a tool's keys through the outbound gate; screen takes personal details out of a title. */
export function platform({ rpc, get, screen, secrets, issuer, app, now = () => Date.now() }) {
  const kept = new Map(), page = new URL('/app/lti-launch.html', app).href;
  const keys = () => platformKeys(secrets());
  const secs = () => Math.floor(now() / 1000);
  const go = hash => new Response(null, { status: 303, headers: { Location: page + hash, 'Cache-Control': 'no-store', 'Referrer-Policy': 'no-referrer' } });

  async function keysOf(url, fresh = false) {
    const hit = kept.get(url), age = hit ? now() - hit.at : Infinity;
    if (hit && age < (fresh ? 30_000 : 10 * 60_000)) return hit.keys;
    const r = await get(url);
    if (!r.ok) throw new Error('could not fetch the tool\'s keys');
    const text = await r.text();
    if (text.length > 100_000) throw new Error('the tool\'s keys are too long');
    const keys = JSON.parse(text);
    kept.set(url, { at: now(), keys });
    return keys;
  }
  // A tool that has changed its key since we last looked is looked up once more
  async function check(token, url, want) {
    try { return await verifyJwt(token, await keysOf(url), { ...want, now: secs() }); }
    catch (e) { if (e.message !== 'no matching key') throw e; return verifyJwt(token, await keysOf(url, true), { ...want, now: secs() }); }
  }
  // The district's own people's names in a title are looked up first. When they can't be, the title goes as "Class work".
  const clean = async (org, t) => {
    if (typeof t !== 'string') return t;
    let names; try { names = await rpc('ai_names_in_text', { p_org: org, p_text: t }); } catch { return 'Class work'; }
    return screen(t, Array.isArray(names) ? names : []);
  };
  const titles = async (org, claims) => {                    // a class or a link named after a person: the name comes out, unless names may go
    const c = structuredClone(claims);
    for (const [k, f] of [['context', 'title'], ['context', 'label'], ['resource_link', 'title']]) if (c[NS + k]?.[f]) c[NS + k][f] = await clean(org, c[NS + k][f]);
    return c;
  };

  return async function handle(req) {
    const url = new URL(req.url), path = url.pathname.replace(/^.*?\/lti(?=\/)/, '');
    try {
      if (path === '/jwks' && req.method === 'GET') return json(200, { keys: keys().published }, 'application/json', { 'Cache-Control': 'public, max-age=3600', 'Access-Control-Allow-Origin': '*' });

      if (path === '/auth' && (req.method === 'GET' || req.method === 'POST')) {
        let a;
        try { a = parseAuthRequest(req.method === 'POST' ? new URLSearchParams(await req.text()) : url.searchParams); } catch (e) { return plain(400, e.message); }
        const k = keys();                                    // before the launch is used up
        const data = await rpc('lti_launch_claims', { p_login_hint: a.login_hint, p_message_hint: a.lti_message_hint, p_client_id: a.client_id, p_redirect_uri: a.redirect_uri, p_nonce: a.nonce, p_base_url: issuer });
        // Nothing goes to an address the database hasn't confirmed as the tool's own, not even an error
        if (!data?.allowed) return go('#expired');
        const idToken = await signJwt(idTokenPayload(data.may_name ? data.claims : await titles(orgOf(a.login_hint), data.claims), issuer, secs()), k.signs);
        await rpc('lti_note_key', { p_login_hint: a.login_hint, p_kid: k.signs.kid, p_made_on: k.madeOn });
        return go('#go=' + await ticket({ action: data.redirect_uri, idToken, state: a.state }, issuer, k.signs, secs()));
      }

      let m = path.match(new RegExp(`^/pick/${REF}$`));
      if (m && req.method === 'POST') {
        const token = new URLSearchParams(await req.text()).get('JWT') ?? '', client = String(claimed(token).iss ?? '');
        if (!orgOf(client) || orgOf(client) !== orgOf(m[1])) return go('#nopick');
        const tool = await rpc('lti_tool_for_client', { p_client_id: client });
        if (!tool?.allowed) return go('#nopick');
        let p;
        try { p = parsePick(await check(token, tool.jwks_url, { iss: client, aud: issuer })); } catch { return go('#nopick'); }
        const took = await rpc('lti_take_pick', { p_ref: m[1], p_client_id: client, p_deployment_id: p.deployment, p_data: p.data, p_items: p.items });
        return go(took?.allowed ? (took.items ? '#picked' : '#empty') : '#nopick');
      }

      if (path === '/token' && req.method === 'POST') {
        const f = new URLSearchParams(await req.text());
        if (f.get('grant_type') !== 'client_credentials') return no(400, 'unsupported_grant_type');
        if (f.get('client_assertion_type') !== 'urn:ietf:params:oauth:client-assertion-type:jwt-bearer') return no(400, 'invalid_request');
        const token = f.get('client_assertion') ?? '', client = String(claimed(token).sub ?? '');
        if (!orgOf(client)) return no(401, 'invalid_client');
        const tool = await rpc('lti_tool_for_client', { p_client_id: client });
        if (!tool?.allowed) return no(401, 'invalid_client');
        let p;
        try {
          p = await check(token, tool.jwks_url, { iss: client, aud: [`${issuer}/token`, issuer] });
          if (p.sub !== client || typeof p.iat !== 'number' || !p.jti) throw new Error('claims');
        } catch { return no(401, 'invalid_client'); }
        const once = await rpc('lti_take_assertion', { p_client_id: client, p_jti: String(p.jti), p_expires: new Date(p.exp * 1000).toISOString() });
        if (!once?.allowed) return no(401, 'invalid_client');
        const key = newToken(orgOf(client));
        const stored = await rpc('lti_store_token', { p_client_id: client, p_token_sha256: await sha256Hex(key), p_scopes: mapScopes(f.get('scope')) });
        if (!stored?.allowed) return no(400, 'invalid_scope');
        return json(200, { access_token: key, token_type: 'Bearer', expires_in: stored.expires_in, scope: unmapScopes(stored.scopes) });
      }

      m = path.match(new RegExp(`^/ags/${REF}/(lineitems|lineitem)$`));
      if (m && req.method === 'GET') {
        const data = await rpc('lti_line_item', { p_token: bearer(req), p_link_ref: m[1], p_base_url: issuer });
        if (!data?.allowed) return no(401, 'invalid_token');
        if (data.item.label) data.item.label = await clean(orgOf(m[1]), data.item.label);
        if (m[2] === 'lineitem') return json(200, data.item, 'application/vnd.ims.lis.v2.lineitem+json');
        const fits = [['resource_link_id', 'resourceLinkId'], ['resource_id', 'resourceId'], ['tag', 'tag']].every(([q, k]) => !url.searchParams.has(q) || url.searchParams.get(q) === String(data.item[k] ?? ''));
        return json(200, fits ? [data.item] : [], 'application/vnd.ims.lis.v2.lineitemcontainer+json');
      }
      m = path.match(new RegExp(`^/ags/${REF}/lineitem/scores$`));
      if (m && req.method === 'POST') {
        let s;
        try { s = parseScore(await req.json()); } catch (e) { return no(400, e.message); }
        const data = await rpc('lti_post_score', { p_token: bearer(req), p_link_ref: m[1], p_user_id: s.userId, p_score_given: s.scoreGiven, p_score_maximum: s.scoreMaximum, p_activity: s.activityProgress, p_grading: s.gradingProgress, p_timestamp: s.timestamp, p_comment: s.comment });
        if (!data?.allowed) return no(data?.reason === 'unauthorized' ? 401 : data?.reason === 'unknown user' ? 404 : 400, data?.reason ?? 'refused');
        return new Response(null, { status: 204 });
      }
      m = path.match(new RegExp(`^/ags/${REF}/lineitem/results$`));
      if (m && req.method === 'GET') {
        const data = await rpc('lti_results', { p_token: bearer(req), p_link_ref: m[1], p_base_url: issuer, p_user_id: url.searchParams.get('user_id') });
        return data?.allowed ? json(200, data.results, 'application/vnd.ims.lis.v2.resultcontainer+json') : no(401, 'invalid_token');
      }
      m = path.match(new RegExp(`^/nrps/${REF}/memberships$`));
      if (m && req.method === 'GET') {
        const n = k => { const v = url.searchParams.get(k); return v && /^\d{1,6}$/.test(v) ? Number(v) : null; }, only = url.searchParams.get('rlid');
        if (only && only !== m[1].split('.')[1]) return no(403, 'not this link');
        const data = await rpc('lti_members', { p_token: bearer(req), p_link_ref: m[1], p_role: url.searchParams.get('role'), p_limit: n('limit'), p_skip: n('from') ?? 0 });
        if (!data?.allowed) return no(401, 'invalid_token');
        if (data.context?.title) data.context.title = await clean(orgOf(m[1]), data.context.title);
        const next = data.next ? new URL(`${issuer}/nrps/${m[1]}/memberships`) : null;
        if (next) { for (const k of ['role', 'limit', 'rlid']) if (url.searchParams.has(k)) next.searchParams.set(k, url.searchParams.get(k)); next.searchParams.set('from', data.next); }
        return json(200, { id: `${issuer}/nrps/${m[1]}/memberships`, context: data.context, members: data.members }, 'application/vnd.ims.lti-nrps.v2.membershipcontainer+json', next ? { Link: `<${next}>; rel="next"` } : {});
      }
      return no(404, 'not found');
    } catch {
      return no(500, 'server error');
    }
  };
}
