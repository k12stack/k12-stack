// A stand-in for a Microsoft 365 tenant: a fetch that answers the few Graph addresses the connector calls, from a small
// set of made-up mail and files. Everything in it is sample data: no real person, mailbox or record.
// It answers in the shapes Microsoft's pages show (read 2026-12-07 and 2026-12-08). It is not Microsoft: passing against
// it proves the connector's own logic, not that a tenant will answer the same way.

const who = (name, address) => ({ emailAddress: { name, address } });
const PIO = 'pio@sample-isd.example', TRN = 'transportation@sample-isd.example', FAC = 'facilities@sample-isd.example';
const msg = (id, mid, subject, from, receivedDateTime, body, hasAttachments = false) => ({ id, internetMessageId: mid, subject, from, receivedDateTime, hasAttachments, body });

// The same message sits in more than one mailbox, as it does in a real tenant.
const routeChange = ['<route14-change@sample-isd.example>', 'Route 14 change starting Monday (sample)', who('Sample Transportation Office', TRN), '2026-11-03T14:05:00Z',
  'Route 14 will no longer stop at Elm and 3rd. Families were told by letter.'];
const roofClaim = ['<roof-warranty@sample-isd.example>', 'Gym roof warranty claim (sample)', who('Sample Facilities Office', FAC), '2026-10-20T16:40:00Z',
  'The contractor has accepted the warranty claim for the gym roof leak.', true];
export const MAILBOXES = {
  [PIO]: [msg('p1', ...routeChange), msg('p2', ...roofClaim),
    msg('p3', '<board-q@sample-isd.example>', 'Board question on Route 14 ridership (sample)', who('Sample Trustee', 'trustee@sample-isd.example'), '2026-11-06T09:12:00Z', 'How many students ride route 14 this year?')],
  [TRN]: [msg('t1', ...routeChange),
    msg('t2', '<route14-elm@sample-isd.example>', 'RE: Route 14 stop at Elm (sample)', who('Sample Parent', 'parent@sample.example'), '2026-11-05T09:30:00Z', 'Please keep the Elm stop for route 14.'),
    msg('t3', '<fuel@sample-isd.example>', 'Fuel card statement, October (sample)', who('Sample Fuel Vendor', 'billing@sample-vendor.example'), '2026-11-01T08:00:00Z', 'Statement attached.', true),
    msg('t4', '<route14-old@sample-isd.example>', 'Route 14 timing study (sample)', who('Sample Transportation Office', TRN), '2025-03-11T13:00:00Z', 'Route 14 runs eleven minutes late on average.')],
  [FAC]: [msg('f1', ...roofClaim),
    msg('f2', '<roof-inspect@sample-isd.example>', 'Roof inspection schedule (sample)', who('Sample Facilities Office', FAC), '2026-09-02T15:00:00Z', 'Gym roof inspection is set for the 14th.')],
  ['locked@sample-isd.example']: null,        // a mailbox the application is not allowed to read
};
const file = (id, name, lastModifiedDateTime, by, size, path, hashes) => ({ hitId: id, rank: 1, summary: '', resource: { '@odata.type': '#microsoft.graph.driveItem', id, name, size,
  createdDateTime: lastModifiedDateTime, lastModifiedDateTime, webUrl: `https://sample-isd.sharepoint.example/${path}/${encodeURIComponent(name)}`,
  createdBy: { user: { displayName: by } }, lastModifiedBy: { user: { displayName: by } }, parentReference: { driveId: 'sample-drive', siteId: 'sample-site' }, ...(hashes ? { file: { hashes } } : {}) } });
export const FILES = [
  file('d1', 'Route 14 stops (sample).xlsx', '2026-11-02T18:00:00Z', 'Sample Transportation Office', 48211, 'sites/Transportation/Routes', { quickXorHash: 'c2FtcGxlLXJvdXRlLTE0' }),
  file('d2', 'Route 14 stops (sample) - copy.xlsx', '2026-11-04T12:00:00Z', 'Sample Dispatcher', 48211, 'personal/dispatcher/Documents', { quickXorHash: 'c2FtcGxlLXJvdXRlLTE0' }),
  file('d3', 'Gym roof warranty (sample).pdf', '2026-10-21T10:00:00Z', 'Sample Facilities Office', 220118, 'sites/Facilities/Warranties', { quickXorHash: 'c2FtcGxlLXJvb2Y=' }),
  file('d4', 'Roof inspection photos (sample).zip', '2026-09-15T10:00:00Z', 'Sample Facilities Office', 9120044, 'sites/Facilities/Inspections'),
];

const json = (status, body) => ({ ok: status >= 200 && status < 300, status, json: async () => body });
const words = s => String(s || '').toLowerCase().replace(/^"|"$/g, '').split(/\s+/).filter(Boolean);
const has = (text, ws) => ws.every(w => String(text).toLowerCase().includes(w));

// options: pageSize (how many messages a page holds), requireToken (the bearer the tenant accepts)
export function simulatorFetch({ pageSize = 2, requireToken = 'simulated' } = {}) {
  const calls = [];
  const f = async (url, init = {}) => {
    const u = new URL(url); const method = init.method || 'GET';
    calls.push({ method, url: String(url), body: init.body || null });
    if (u.hostname === 'login.microsoftonline.com') return method === 'POST' ? json(200, { token_type: 'Bearer', expires_in: 3599, access_token: requireToken }) : json(405, {});
    if ((init.headers?.Authorization || '') !== `Bearer ${requireToken}`) return json(401, { error: { code: 'InvalidAuthenticationToken' } });
    // nothing but reading: any other verb is refused, as a read-only application's would be
    const path = u.pathname.replace(/^\/v1\.0/, '');
    if (method === 'GET' && path === '/organization') return json(200, { value: [{ id: 'sample-tenant', displayName: 'Sample ISD (simulator)' }] });
    const m = path.match(/^\/users\/([^/]+)\/messages$/);
    if (method === 'GET' && m) {
      const box = decodeURIComponent(m[1]).toLowerCase();
      if (!(box in MAILBOXES)) return json(404, { error: { code: 'ResourceNotFound' } });
      if (MAILBOXES[box] === null) return json(403, { error: { code: 'ErrorAccessDenied' } });
      const ws = words(u.searchParams.get('$search'));
      const all = MAILBOXES[box].filter(x => has(`${x.subject} ${x.from.emailAddress.address} ${x.from.emailAddress.name} ${x.body}`, ws))
        .sort((a, b) => b.receivedDateTime.localeCompare(a.receivedDateTime));
      const skip = +(u.searchParams.get('$skip') || 0);
      const page = all.slice(skip, skip + pageSize).map(({ body, ...rest }) => rest);     // the connector asks for no body and gets none
      const next = skip + pageSize < all.length ? (() => { const n = new URL(url); n.searchParams.set('$skip', String(skip + pageSize)); return n.toString(); })() : undefined;
      return json(200, { value: page, ...(next ? { '@odata.nextLink': next } : {}) });
    }
    if (method === 'POST' && path === '/search/query') {
      const req = JSON.parse(init.body || '{}').requests?.[0] || {};
      if (!(req.entityTypes || []).includes('driveItem')) return json(400, { error: { code: 'BadRequest' } });
      const all = FILES.filter(x => has(x.resource.name, words(req.query?.queryString)));
      const from = req.from || 0, size = Math.min(req.size || 25, pageSize);
      const hits = all.slice(from, from + size);
      return json(200, { value: [{ searchTerms: words(req.query?.queryString), hitsContainers: [{ hits, total: all.length, moreResultsAvailable: from + size < all.length }] }] });
    }
    return json(method === 'GET' || path === '/search/query' ? 404 : 405, { error: { code: 'Refused' } });
  };
  f.calls = calls;
  return f;
}
