// The link to a student system the district keeps elsewhere (0690): class lists read each night, averages put back.
// Pure helpers: every call goes through the fetch function passed in, so the tests run against a stand-in server.
//
// OneRoster 1.1 is one service, {host}/ims/oneroster/v1p1, with OAuth 2.0 client credentials and scopes
//   (https://www.imsglobal.org/node/151081). OneRoster 1.2 has a rostering and a gradebook service,
//   {host}/ims/oneroster/rostering/v1p2 and {host}/ims/oneroster/gradebook/v1p2
//   (https://standards.1edtech.org/oneroster/specifications/standards/v1p2/services/gradebook/rest). Both read 2026-12-24.
// What goes back is ids, a period, a date and a number. There is no place here for a name or an email, and the tests hold it to that.
import { flatten, tokenRequest } from './roster.js';

const PURL = 'https://purl.imsglobal.org/spec/or';
export const SCOPES = { '1.1': { read: `${PURL}/v1p1/scope/roster.readonly`, write: `${PURL}/v1p1/scope/gradebook.createput` },
  '1.2': { read: `${PURL}/v1p2/scope/roster.readonly`, write: `${PURL}/v1p2/scope/gradebook.createput` } };
export const PARTS = [['orgs', 'org'], ['academicSessions', 'session'], ['courses', 'course'], ['classes', 'class'], ['users', 'user'], ['enrollments', 'enrollment']];

/** The service's own address, whether the district typed the host or the whole path its student system shows. */
export function service(base, version, what) {
  const host = String(base).replace(/\/+$/, '').replace(/\/ims\/oneroster(\/.*)?$/, '');
  return version === '1.2' ? `${host}/ims/oneroster/${what}/v1p2` : `${host}/ims/oneroster/v1p1`;
}

/** A session with one token, asked for again once when the student system says it has run out. Never follows a redirect: the
 *  secret and the grades go to the address the district wrote down and nowhere else. */
export function session(fetchFn, { token_url, version, id, secret, need }) {
  let token = null;
  const ask = async () => {
    const { url, init } = tokenRequest(token_url, id, secret, SCOPES[version][need]);
    const r = await fetchFn(url, { ...init, redirect: 'error' }, 'credentials');
    if (!r.ok) throw new Error(r.status === 400 || r.status === 401 || r.status === 403 ? 'The student system did not accept the id and secret.' : `The student system's token address answered ${r.status}.`);
    token = (await r.json()).access_token;
    if (!token || typeof token !== 'string') throw new Error('The student system gave no token.');
  };
  const send = (url, init) => fetchFn(url, { ...init, redirect: 'error', headers: { ...(init.headers || {}), Authorization: `Bearer ${token}`, Accept: 'application/json' } }, 'district_system');
  return async (url, init = {}) => {
    if (!token) await ask();
    let r = await send(url, init);
    if (r.status === 401) { await ask(); r = await send(url, init); }
    return r;
  };
}

const wait = ms => new Promise(done => setTimeout(done, ms));
/** One call, tried again after a pause when the student system is busy. */
async function patient(call, url, init, pause) {
  for (let n = 0; ; n++) {
    const r = await call(url, init);
    if ((r.status !== 429 && r.status < 500) || n >= 2) return r;
    await pause(Math.min(Number(r.headers?.get?.('retry-after')) || 2 * (n + 1), 20) * 1000);
  }
}

/** One part of the list, page by page. Some student systems give fewer in a page than asked, so it goes on until a page is empty,
 *  the total it names is reached, or a page brings nothing new. */
export async function* pagesOf(call, url, key, { limit = 1000, maxPages = 2000, pause = wait } = {}) {
  const seen = new Set();
  for (let p = 0, offset = 0; p < maxPages; p++) {
    const r = await patient(call, `${url}?limit=${limit}&offset=${offset}`, {}, pause);
    if (!r.ok) throw new Error(`The student system answered ${r.status} for ${key}. Nothing changed.`);
    const items = (await r.json())?.[key];
    if (!Array.isArray(items)) throw new Error(`The student system's answer for ${key} was not a list. Nothing changed.`);
    const fresh = items.filter(x => x?.sourcedId && !seen.has(x.sourcedId));
    fresh.forEach(x => seen.add(x.sourcedId));
    if (fresh.length) yield fresh;
    offset += items.length;
    const total = Number(r.headers?.get?.('x-total-count'));
    if (items.length >= limit && !fresh.length) throw new Error(`The student system gave the same page of ${key} twice. Nothing changed.`);
    if (!items.length || !fresh.length || (total > 0 && offset >= total)) {
      if (total > 0 && seen.size < total) throw new Error(`The student system said it has ${total} ${key} and gave ${seen.size}. Nothing changed.`);
      return;
    }
  }
  throw new Error(`Too many pages of ${key}.`);
}

/** The whole list, handed on page by page: take(kind, rows). */
export async function readLists(fetchFn, start, id, secret, take, opts) {
  const version = start.version === '1.2' ? '1.2' : '1.1', call = session(fetchFn, { token_url: start.token_url, version, id, secret, need: 'read' }), root = service(start.base_url, version, 'rostering');
  for (const [key, kind] of PARTS) for await (const rows of pagesOf(call, `${root}/${key}`, key, opts)) await take(kind, rows.map(flatten));
}

const ref = (id, type) => ({ sourcedId: id, type });
/** The body for one line item: which class, which period, out of how much. */
export function lineItem(p, i, now) {
  const both = { sourcedId: i.id, status: 'active', dateLastModified: now, title: i.title, assignDate: `${i.assigned}T00:00:00.000Z`, dueDate: `${i.due}T00:00:00.000Z`,
    class: ref(p.class, 'class'), category: ref(p.category, 'category'), gradingPeriod: ref(p.period, 'academicSession'), resultValueMin: 0, resultValueMax: Number(i.max) };
  return { lineItem: p.version === '1.2' ? { ...both, academicSession: ref(p.period, 'academicSession'), ...(p.school ? { school: ref(p.school, 'org') } : {}) } : both };
}
/** The body for one student's result: ids and a number. */
export function result(p, x, now) {
  const both = { sourcedId: x.id, status: 'active', dateLastModified: now, lineItem: ref(x.item, 'lineItem'), student: ref(x.student, 'user'), scoreStatus: 'fully graded', score: Number(x.score), scoreDate: p.day };
  return { result: p.version === '1.2' ? { ...both, class: ref(p.class, 'class'), ...(x.letter ? { textScore: x.letter } : {}) } : both };
}

const WHY = { 400: 'The student system did not understand it.', 401: 'The student system did not accept the id and secret.', 403: 'The student system does not let this link write grades. Someone there turns that on.', 404: 'The student system does not know this student, class or period.',
  409: 'The student system says the grade is locked.', 422: 'The student system refused it. The period may be closed, or the grade locked.', 429: 'The student system was too busy.' };
/** Why it said no, in our words: its own words can hold a student's name, so they are not kept. */
export const why = status => WHY[status] || `The student system answered ${status}.`;

/** Puts one class's grades for one period. Answers one line for each result: { row, ok, reason }. Throws when nothing could be sent. */
export async function putGrades(fetchFn, p, id, secret, { now = new Date().toISOString(), pause = wait } = {}) {
  const version = p.version === '1.2' ? '1.2' : '1.1', at = { ...p, version }, root = service(p.base_url, version, 'gradebook');
  const call = session(fetchFn, { token_url: p.token_url, version, id, secret, need: 'write' });
  const put = (path, body) => patient(call, `${root}/${path}`, { method: 'PUT', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body) }, pause);
  if (p.make_category) {
    const r = await put(`categories/${encodeURIComponent(p.category)}`, { category: { sourcedId: p.category, status: 'active', dateLastModified: now, title: 'K12 Stack averages' } });
    if (!r.ok) throw new Error(`${why(r.status)} It would not make a category for the averages. Ask its office for a category's id and add it to the link.`);
  }
  const bad = new Map();
  for (const i of p.items || []) { const r = await put(`lineItems/${encodeURIComponent(i.id)}`, lineItem(at, i, now)); if (!r.ok) bad.set(i.id, why(r.status)); }
  const out = [];
  for (const x of p.results || []) {
    if (bad.has(x.item)) { out.push({ row: x.row, ok: false, reason: bad.get(x.item) }); continue; }
    try { const r = await put(`results/${encodeURIComponent(x.id)}`, result(at, x, now)); out.push(r.ok ? { row: x.row, ok: true } : { row: x.row, ok: false, reason: why(r.status) }); }
    catch { out.push({ row: x.row, ok: false, reason: 'The student system stopped answering, so it isn\'t known if this one got there. Send it again.' }); }
  }
  return out;
}

/** One turn: every district with something waiting. rpc(name, args) is the database with the service key; open(sealed) gives [id, secret]. */
export async function runLinks({ rpc, open, fetchFn, log = () => {}, opts = {} }) {
  const done = [];
  for (const d of (await rpc('student_links_due', {})) || []) {
    if (d.pull) {
      const s = await rpc('class_lists_start', { p_org: d.org });
      if (s?.allowed) {
        let error = null;
        try {
          const [id, secret] = await open(s.keys);
          await readLists(fetchFn, s, id, secret, async (kind, rows) => { const r = await rpc('class_lists_rows', { p_org: d.org, p_pull: s.pull, p_kind: kind, p_rows: rows }); if (!r?.allowed) throw new Error(r?.reason || 'The list could not be kept.'); }, opts);
        } catch (e) { error = plain(e); }
        const r = await rpc('class_lists_done', { p_org: d.org, p_pull: s.pull, p_error: error });
        done.push({ org: d.org, lists: r?.status });
      }
    }
    for (const send of d.sends || []) {
      const p = await rpc('grades_start', { p_org: d.org, p_send: send });
      if (!p?.allowed) continue;
      let results = [], error = null;
      try { const [id, secret] = await open(p.keys); results = await putGrades(fetchFn, p, id, secret, opts); } catch (e) { error = plain(e); }
      const r = await rpc('grades_done', { p_org: d.org, p_send: send, p_results: results, p_error: error });
      done.push({ org: d.org, grades: r?.status });
    }
  }
  log(done.length);
  return done;
}
// What went wrong, without an address, a token or anything a server put in its own error
const plain = e => /^(The student system|Too many pages|The list could)/.test(String(e?.message)) || / student system /.test(String(e?.message)) ? String(e.message).slice(0, 300) : 'The student system did not answer. Nothing changed.';
