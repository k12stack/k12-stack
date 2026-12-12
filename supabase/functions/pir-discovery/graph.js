// Microsoft 365 for the Public Information Stack: the read-only requests the connector makes to Microsoft Graph, and
// how an answer becomes a found item. Pure functions over a fetch, so the same code runs against the simulator.
//
// What this is built from (Microsoft Graph pages read 2026-12-07 and 2026-12-08). Nothing here has been run against a
// live tenant: a district's first connection proves it, and until then the connector is shown as unverified.
//   * Mail, one mailbox at a time: GET /users/{id}/messages?$search="words". A default search covers the sender, the
//     subject and the body; attachments are searched only by name ("attachment:"). A search returns up to 1,000
//     results. The next page is the whole @odata.nextLink address.
//     The page gives a single-day form for dates (received:07/23/2018) and no range, so dates are not put in the
//     search: every match comes back and the dates are applied here, on receivedDateTime.
//   * Files: POST /search/query with entityTypes ["driveItem"] and a region, paged by from and size until
//     moreResultsAvailable is false. Dates are applied here too, on lastModifiedDateTime.
//   * Only GET, and POST to /search/query, are ever sent. Nothing is written to the tenant.
// What comes back is where a record is: its subject or name, date, holder and address. No body, no file.

export const GRAPH = 'https://graph.microsoft.com/v1.0';
export const MAIL_CAP = 1000;     // Microsoft's stated limit for one $search
export const FILE_CAP = 500;      // this connector's own limit for one search; more than this is reported as cut short
const MAIL_FIELDS = 'id,subject,from,receivedDateTime,internetMessageId,hasAttachments';

export function tokenRequest(tenantId, clientId, clientSecret) {
  return { url: `https://login.microsoftonline.com/${encodeURIComponent(tenantId)}/oauth2/v2.0/token`,
    init: { method: 'POST', headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({ grant_type: 'client_credentials', client_id: clientId, client_secret: clientSecret, scope: 'https://graph.microsoft.com/.default' }).toString() } };
}

// The words as a search string: quotes inside the words would end the string early, so they are dropped.
export const searchString = terms => String(terms || '').replace(/["\\]/g, ' ').replace(/\s+/g, ' ').trim();

// A day given as YYYY-MM-DD counts whole, in UTC: from the first moment of "from" to the last of "to".
export function inDates(iso, from, to) {
  if (!from && !to) return true;
  if (!iso) return false;            // an item with no date cannot be shown to fall inside a range
  const day = String(iso).slice(0, 10);
  return (!from || day >= from) && (!to || day <= to);
}

const get = (fetchFn, url, token) => fetchFn(url, { method: 'GET', headers: { Authorization: `Bearer ${token}`, Accept: 'application/json' } });
const said = async r => { const b = await r.json().catch(() => null); return `${r.status}${b?.error?.code ? ' ' + b.error.code : ''}`; };

export function mailItem(m, mailbox) {
  return { ref: `${mailbox}:${m.id}`, title: m.subject || '(no subject)', kind: 'Email', at: m.receivedDateTime || null, held_by: mailbox, location: `Mailbox ${mailbox}`,
    dup_key: m.internetMessageId ? `mid:${m.internetMessageId}` : null,
    meta: { from: m.from?.emailAddress?.address || null, has_attachments: !!m.hasAttachments } };
}
export function fileItem(hit) {
  const f = hit.resource || {};
  const hash = f.file?.hashes?.sha256Hash ? `sha256:${String(f.file.hashes.sha256Hash).toLowerCase()}` : f.file?.hashes?.quickXorHash ? `qxh:${f.file.hashes.quickXorHash}` : null;
  return { ref: `${f.parentReference?.driveId || 'drive'}:${f.id || hit.hitId}`, title: f.name || '(no name)', kind: 'File', at: f.lastModifiedDateTime || null,
    held_by: f.lastModifiedBy?.user?.displayName || f.createdBy?.user?.displayName || null, location: f.webUrl || null, size: typeof f.size === 'number' ? f.size : null,
    dup_key: hash, meta: { created: f.createdDateTime || null, created_by: f.createdBy?.user?.displayName || null } };
}

// One mailbox. Answers {where, found, more, error?} and the items. A mailbox that cannot be read is an error, not "none".
export async function searchMailbox(fetchFn, base, token, mailbox, plan) {
  const items = []; let seen = 0; let more = false;
  let url = `${base}/users/${encodeURIComponent(mailbox)}/messages?$search=${encodeURIComponent('"' + searchString(plan.terms) + '"')}&$select=${MAIL_FIELDS}&$top=100`;
  while (url) {
    const r = await get(fetchFn, url, token);
    if (!r.ok) return { where: mailbox, found: 0, more: false, error: await said(r), items: [] };
    const page = await r.json();
    for (const m of page.value || []) { seen++; if (inDates(m.receivedDateTime, plan.from, plan.to)) items.push(mailItem(m, mailbox)); }
    url = page['@odata.nextLink'] || null;
    if (seen >= MAIL_CAP) { more = true; break; }      // at the limit there may be more that Microsoft will not return
  }
  return { where: mailbox, found: items.length, more, items };
}

export async function searchFiles(fetchFn, base, token, plan, region) {
  const items = []; let from = 0; let more = false; const size = 25;
  for (;;) {
    const body = { requests: [{ entityTypes: ['driveItem'], query: { queryString: searchString(plan.terms) }, from, size, ...(region ? { region } : {}) }] };
    const r = await fetchFn(`${base}/search/query`, { method: 'POST', headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json', Accept: 'application/json' }, body: JSON.stringify(body) });
    if (!r.ok) return { where: 'OneDrive and SharePoint', found: 0, more: false, error: await said(r), items: [] };
    const box = (await r.json()).value?.[0]?.hitsContainers?.[0] || {};
    const hits = box.hits || [];
    for (const h of hits) if (inDates(h.resource?.lastModifiedDateTime, plan.from, plan.to)) items.push(fileItem(h));
    from += hits.length;
    if (!box.moreResultsAvailable || hits.length === 0) break;
    if (from >= FILE_CAP) { more = true; break; }
  }
  return { where: 'OneDrive and SharePoint', found: items.length, more, items };
}

// The whole plan: {part: 'mail'|'files', terms, from, to, custodians}. The answer is what pir_search_finish reads.
// One place that cannot be read makes the whole answer not ok: a partial search is not reported as a search.
export async function runPlan(fetchFn, { base = GRAPH, token, region }, plan) {
  const places = [];
  if (plan.part === 'mail') {
    for (const mailbox of plan.custodians || []) places.push(await searchMailbox(fetchFn, base, token, mailbox, plan));
    if (!places.length) return { ok: false, error: 'No mailbox was named.', searched: [], items: [] };
  } else if (plan.part === 'files') {
    places.push(await searchFiles(fetchFn, base, token, plan, region));
  } else return { ok: false, error: `This connector does not search ${plan.part}.`, searched: [], items: [] };
  const failed = places.some(p => p.error);
  return { ok: !failed, truncated: places.some(p => p.more), searched: places.map(({ items, ...p }) => p), items: failed ? [] : places.flatMap(p => p.items) };
}

// Is the tenant there and does it let this application in? Reads one line about the organization, nothing else.
export async function checkTenant(fetchFn, base, token) {
  const t0 = Date.now();
  try {
    const r = await get(fetchFn, `${base}/organization?$select=id,displayName`, token);
    if (!r.ok) return { ok: false, detail: `The tenant answered ${await said(r)}.`, ms: Date.now() - t0 };
    const org = (await r.json()).value?.[0];
    return { ok: true, detail: `The tenant answered${org?.displayName ? ' as ' + org.displayName : ''}.`, ms: Date.now() - t0 };
  } catch (e) { return { ok: false, detail: `The tenant could not be reached: ${String(e?.message || e)}`, ms: Date.now() - t0 }; }
}
