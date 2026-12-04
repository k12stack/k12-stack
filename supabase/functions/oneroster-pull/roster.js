// Pure helpers for pulling rosters and records over the network (Wave 1, ID-04 and ID-06). No secrets, no I/O of
// their own: every network call goes through the fetch function passed in, so the tests run them offline.
//
// OneRoster 1.2 Rostering REST binding: GET {base}/ims/oneroster/rostering/v1p2/<collection>?limit=&offset=, OAuth 2.0
//   client-credentials bearer token
//   (https://standards.1edtech.org/oneroster/specifications/standards/v1p2/services/rostering/rest, read 2026-12-03).
// Ed-Fi API: POST {base}/oauth/token with HTTP Basic client key and secret and grant_type=client_credentials; GET
//   {base}/data/v3/ed-fi/<resource>?limit=&offset=
//   (https://docs.ed-fi.org/reference/ods-api/7.1/client-developers-guide/authentication and
//    https://docs.ed-fi.org/reference/data-exchange/tutorial, read 2026-12-03).

export const ONEROSTER_PATH = '/ims/oneroster/rostering/v1p2';
// The collections, and the CSV file name the existing importer (oneroster_import, 0080) expects for each.
export const COLLECTIONS = [['orgs', 'orgs.csv'], ['academicSessions', 'academicSessions.csv'], ['courses', 'courses.csv'],
  ['classes', 'classes.csv'], ['users', 'users.csv'], ['enrollments', 'enrollments.csv']];

/** The client-credentials token request: HTTP Basic with the client id and secret, form body. */
export function tokenRequest(tokenUrl, clientId, clientSecret, scope) {
  const body = new URLSearchParams({ grant_type: 'client_credentials' });
  if (scope) body.set('scope', scope);
  return { url: tokenUrl, init: { method: 'POST', body: body.toString(),
    headers: { Authorization: 'Basic ' + btoa(`${clientId}:${clientSecret}`), 'Content-Type': 'application/x-www-form-urlencoded' } } };
}

const singular = k => k.endsWith('ies') ? k.slice(0, -3) + 'y' : k.endsWith('s') ? k.slice(0, -1) : k;

/** One REST object as the CSV row the importer reads: a reference becomes xSourcedId, a list of references
 *  xSourcedIds (comma-joined), a list of strings is comma-joined. OneRoster 1.2's roles list gives role (the primary one). */
export function flatten(o) {
  const row = {};
  for (const [k, v] of Object.entries(o || {})) {
    if (v == null) continue;
    if (k === 'roles' && Array.isArray(v)) {
      const p = v.find(r => r.roleType === 'primary') || v[0];
      if (p) { row.role = p.role; if (p.org?.sourcedId) row.primaryOrgSourcedId = p.org.sourcedId; }
      continue;
    }
    if (Array.isArray(v)) {
      if (v.every(x => x && typeof x === 'object' && 'sourcedId' in x)) row[singular(k) + 'SourcedIds'] = v.map(x => x.sourcedId).join(',');
      else if (v.every(x => typeof x !== 'object')) row[k] = v.join(',');
      continue;
    }
    if (typeof v === 'object') { if ('sourcedId' in v) row[k + 'SourcedId'] = v.sourcedId; continue; }
    row[k] = String(v);
  }
  return row;
}

/** Every page of one collection. Stops on a short page; refuses to run away past maxPages. */
export async function pages(fetchFn, url, token, key, limit = 1000, maxPages = 500) {
  const out = [];
  for (let p = 0; p < maxPages; p++) {
    const sep = url.includes('?') ? '&' : '?';
    const r = await fetchFn(`${url}${sep}limit=${limit}&offset=${p * limit}`, { headers: { Authorization: `Bearer ${token}`, Accept: 'application/json' } });
    if (!r.ok) throw new Error(`${url} answered ${r.status}`);
    const body = await r.json();
    const items = key ? body[key] : body;
    if (!Array.isArray(items)) throw new Error(`${url} did not return a list`);
    out.push(...items);
    if (items.length < limit) return out;
  }
  throw new Error(`${url}: more than ${maxPages} pages`);
}

/** The whole roster, shaped like a OneRoster CSV bundle: { 'orgs.csv': [rows], ... }. */
export async function pullOneRoster(fetchFn, base, token, limit = 1000) {
  const root = base.replace(/\/+$/, '') + ONEROSTER_PATH;
  const files = {};
  for (const [key, file] of COLLECTIONS) files[file] = (await pages(fetchFn, `${root}/${key}`, token, key, limit)).map(flatten);
  return files;
}

/** One Ed-Fi resource, e.g. 'students' or 'staffs'. Ed-Fi answers a bare list. */
export async function pullEdFi(fetchFn, base, token, resource, limit = 500) {
  if (!/^[a-zA-Z]+$/.test(resource)) throw new Error('Not an Ed-Fi resource name');
  return pages(fetchFn, `${base.replace(/\/+$/, '')}/data/v3/ed-fi/${resource}`, token, null, limit);
}

/** Rows for the sync engine, through the district's mappings: [{local_field, remote_field}] → {local: value}. */
export function mapRows(rows, mappings) {
  if (!mappings?.length) return rows;
  return rows.map(r => Object.fromEntries(mappings.map(m => [m.local_field, m.remote_field.split('.').reduce((v, k) => v?.[k], r) ?? null])));
}
