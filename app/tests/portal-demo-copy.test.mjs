// The demo's own pages for a visitor who has already opened the demo. "demo" then finds their private copy, and
// district_portals answers with the copy's name (sandbox-...). The public lookups (_hire_orgs) find a copy only through
// "demo", so looking up jobs or linking by the copy's name showed "No open jobs right now" and "We couldn't find that
// district". This runs app/portal.js against stand-ins that answer the way the database does.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const COPY = 'sandbox-0123456789ab';
const src = readFileSync(new URL('../portal.js', import.meta.url), 'utf8').replace(/^import .*$/gm, '');
let n = 0;   // a new copy of the file each time, so each visit gets its own stand-ins
const load = () => import('data:text/javascript,' + encodeURIComponent(`/* ${++n} */\n` +
  'const { sb, $, esc, rpc, toast, day, when, pill, openTool, linkList, providerButtons, wireProviders, familyBus, langBtn = () => "" } = globalThis.__portal;\n' + src));

async function open(hash, { hasCopy }) {
  const app = { innerHTML: '' }, calls = [];
  const find = p => (p === 'demo' ? (hasCopy ? COPY : 'demo') : null);   // as _hire_orgs: a copy's own name finds nothing
  globalThis.location = { hash };
  globalThis.document = { body: {} };
  globalThis.__portal = {
    sb: { auth: { getSession: async () => ({ data: { session: { user: { is_anonymous: true } } } }) } },
    $: s => (s === '#app' ? app : null), esc: s => String(s ?? ''), day: String, when: String, pill: t => `<span class="pill">${t}</span>`,
    rpc: async (fn, p) => {
      calls.push([fn, p.p_district]);
      const slug = find(p.p_district);
      if (fn === 'district_portals') return slug ? { found: true, slug, district: 'Demo ISD', sample: true, portals: [{ key: 'jobs', name: 'Jobs', open: true, count: 1 }] } : { found: false };
      if (fn === 'public_jobs') return { jobs: slug ? [{ job_no: 'J-1', title: 'Teacher, Grade 5', sample: true }] : [] };
      throw new Error(fn);
    },
  };
  await (await load()).portalRoute({});
  return { html: app.innerHTML, calls };
}

for (const hasCopy of [false, true]) {
  test(`the demo's jobs page lists the sample jobs ${hasCopy ? 'after a visitor has opened the demo' : 'for a first-time visitor'}`, async () => {
    const { html, calls } = await open('#/d/demo/jobs', { hasCopy });
    assert.match(html, /Teacher, Grade 5/);
    assert.match(html, /Sample posting/);
    assert.match(html, /These are sample postings/);
    assert.match(html, /href="#\/careers\/demo\/J-1"/);
    assert.doesNotMatch(html, /sandbox-/);
    assert.deepEqual(calls.at(-1), ['public_jobs', 'demo']);
  });
}
test('the list of portals links by "demo", not by the name of the copy', async () => {
  const { html } = await open('#/d/demo', { hasCopy: true });
  assert.match(html, /href="#\/d\/demo\/jobs"/);
  assert.doesNotMatch(html, /sandbox-/);
});
test('a link that carries a copy\'s name opens the demo', async () => {
  const { html } = await open(`#/d/${COPY}/jobs`, { hasCopy: true });
  assert.match(html, /Teacher, Grade 5/);
});
