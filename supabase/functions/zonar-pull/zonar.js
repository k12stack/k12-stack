// Reading bus positions from Zonar (Transportation phase 6, 0237). Plain functions, no Deno, so node can test them.
//
// NOT VERIFIED: Zonar's API documentation was not read beyond its overview (docs/knowledge-base/transportation, the
// GPS row). The request below uses the names that overview gives (showposition, current) and asks for JSON; the
// reader accepts the field names a fleet feed commonly uses. Before a district turns this on, check both against
// Zonar's documentation with the district's account, and adjust FIELDS and positionsUrl here only.
//
// Zonar takes the account's user name and password in the query string, so the address is a secret: it is built
// here, used once, and never logged, returned or put in an error.

const ZONAR_HOST = /^([a-z0-9-]+\.)+zonarsystems\.net$/;

export function positionsUrl(baseUrl, account, username, password) {
  let u;
  try { u = new URL(baseUrl); } catch { throw new Error('The Zonar address is not a web address.'); }
  if (u.protocol !== 'https:' || !ZONAR_HOST.test(u.hostname) || u.search || u.hash || u.username || u.password || u.port)
    throw new Error('The Zonar address must be https on Zonar\'s own domain, with nothing after a question mark.');
  const p = u.searchParams;
  p.set('customer', account); p.set('username', username); p.set('password', password);
  p.set('action', 'showposition'); p.set('operation', 'current'); p.set('format', 'json');
  return u.toString();
}

// Field names, first match wins.
const FIELDS = {
  unit: ['fleet', 'assetno', 'asset_no', 'unit', 'name', 'id'],
  lat: ['lat', 'latitude'],
  lng: ['long', 'lng', 'lon', 'longitude'],
  at: ['time', 'timestamp', 'date', 'datetime', 'fixtime'],
  speed: ['speed', 'speed_mph'],
  heading: ['heading', 'direction'],
};
const pick = (o, keys) => { for (const k of keys) if (o[k] !== undefined && o[k] !== null && o[k] !== '') return o[k]; return undefined; };
const num = v => { const n = typeof v === 'number' ? v : typeof v === 'string' && /^\s*-?\d+(\.\d+)?\s*$/.test(v) ? Number(v) : NaN; return Number.isFinite(n) ? n : null; };
function when(v) {
  const n = num(v);
  const d = n !== null ? new Date(n > 1e12 ? n : n * 1000) : typeof v === 'string' ? new Date(v) : null;
  return d && !isNaN(d) ? d.toISOString() : null;
}

// The answer, as JSON, to rows for tr_record_positions. Rows with no unit, time or point are left out; the
// database refuses anything out of range. An answer with no list in it at all is an error, so a changed format
// shows up on the screen instead of looking like a quiet fleet.
export function readPositions(answer) {
  const list = Array.isArray(answer) ? answer
    : answer && typeof answer === 'object' ? (['assets', 'positions', 'asset', 'data', 'items'].map(k => answer[k]).find(Array.isArray)) : undefined;
  if (!list) throw new Error('The Zonar answer was not in a shape the reader knows. Check the request against Zonar\'s documentation.');
  const rows = [];
  for (const o of list) {
    if (!o || typeof o !== 'object') continue;
    const unit = pick(o, FIELDS.unit), lat = num(pick(o, FIELDS.lat)), lng = num(pick(o, FIELDS.lng)), at = when(pick(o, FIELDS.at));
    if (unit === undefined || lat === null || lng === null || !at) continue;
    const row = { unit: String(unit).trim().slice(0, 60), at, lat, lng };
    const s = num(pick(o, FIELDS.speed)), h = num(pick(o, FIELDS.heading));
    if (s !== null) row.speed_mph = s;
    if (h !== null) row.heading = Math.round(h);
    rows.push(row);
  }
  return rows;
}

// An error's message with anything secret taken out, and never an address.
export function safeError(e, secrets = []) {
  let m = String(e && e.message || e || 'Unknown error');
  for (const s of secrets) if (s) m = m.split(s).join('•••');
  return m.replace(/https?:\/\/\S+/g, '(the Zonar address)').slice(0, 300);
}

export async function pull(fetchFn, conn, username, password) {
  const url = positionsUrl(conn.base_url, conn.account, username, password);
  let r;
  try { r = await fetchFn(url, { headers: { Accept: 'application/json' } }); }
  catch (e) { throw new Error('The Zonar request failed: ' + safeError(e, [username, password])); }
  if (!r.ok) throw new Error(`The Zonar request answered ${r.status}.`);
  let body;
  try { body = await r.json(); } catch { throw new Error('The Zonar answer was not JSON. Check the request against Zonar\'s documentation.'); }
  return readPositions(body);
}

/** The data of a database call. A call that failed, or that answered with its own error, throws a plain message,
 * so the pull is recorded as failed and the database's own wording never reaches the screen. */
export function dbData({ data, error }, what) {
  if (error) throw new Error(`${what} failed in the database.`);
  if (data && typeof data === 'object' && typeof data.error === 'string') throw new Error(data.error);
  return data;
}
