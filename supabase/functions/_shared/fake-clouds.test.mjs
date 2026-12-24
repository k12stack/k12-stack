#!/usr/bin/env node
// Stand-ins for Google Drive and Microsoft OneDrive (Graph), for supabase/functions/_shared/cloud.test.mjs and the district
// backup tests (0725). Enough of each API for _shared/cloud.js: sign-in, a folder found by its tag, resumable or session uploads in parts, list, delete.
// Started with --serve (as cloud.test.mjs does), prints its address, then serves until killed; run by node --test
// on its own, it does nothing (it holds no tests). GET /__state shows what it holds. Made-up data only.
import { createServer } from 'node:http';
import { createHash, randomUUID } from 'node:crypto';

const state = { google: { files: [], uploads: {}, tokens: 0 }, ms: { files: [], uploads: {}, tokens: 0, refresh: 'ms-refresh-1' } };
// A file someone else put in the Drive, and one with a copy's name but not the job's tag: the job must leave both alone.
state.google.files.push({ id: 'g-foreign', name: 'tax-return.pdf', size: 3, appProperties: {}, mimeType: 'application/pdf', bytes: Buffer.from('abc') });
state.google.files.push({ id: 'g-lookalike', name: 'k12stack-full-2020-01-01.k12b', size: 3, appProperties: {}, mimeType: 'application/octet-stream', bytes: Buffer.from('abc') });
const body = async (req) => { const c = []; for await (const x of req) c.push(x); return Buffer.concat(c); };
const send = (res, code, obj, headers = {}) => { res.writeHead(code, { 'content-type': 'application/json', ...headers }); res.end(obj === undefined ? '' : JSON.stringify(obj)); };

const server = createServer(async (req, res) => {
  const url = new URL(req.url, 'http://x'), p = url.pathname;
  const base = `http://127.0.0.1:${server.address().port}`;
  if (p === '/__state') {
    const show = ({ bytes, ...f }) => (url.searchParams.get('bytes') ? { ...f, b64: Buffer.from(bytes ?? []).toString('base64') } : f);
    return send(res, 200, { google: state.google.files.map(show), ms: state.ms.files.map(show), msRefresh: state.ms.refresh });
  }
  if (p === '/__seed' && req.method === 'POST') {   // add finished copies directly (for the retention test)
    const { where, names } = JSON.parse(await body(req));
    for (const n of names) {
      if (where === 'google') state.google.files.push({ id: randomUUID(), name: n, size: 1, appProperties: { k12stack: 'full_copy' }, mimeType: 'application/octet-stream', parents: ['?'], bytes: Buffer.from('x') });
      else state.ms.files.push({ id: randomUUID(), name: n, size: 1, bytes: Buffer.from('x') });
    }
    return send(res, 200, {});
  }
  // ---- Google
  if (p === '/google/token') {
    const f = new URLSearchParams(String(await body(req)));
    if (f.get('grant_type') === 'authorization_code') {
      if (f.get('code') !== 'good-code' || !f.get('code_verifier') || f.get('client_secret') !== 'g-secret') return send(res, 400, { error: 'invalid_grant' });
      return send(res, 200, { access_token: 'g-access', refresh_token: 'good-refresh', expires_in: 3599 });
    }
    if (f.get('refresh_token') !== 'good-refresh' || f.get('client_secret') !== 'g-secret') return send(res, 400, { error: 'invalid_grant', error_description: 'Token has been expired or revoked.' });
    state.google.tokens++; return send(res, 200, { access_token: 'g-access', expires_in: 3599 });
  }
  if (p.startsWith('/google/')) {
    if (req.headers.authorization !== 'Bearer g-access' && !p.startsWith('/google/session/')) return send(res, 401, { error: 'unauthorized' });
    const g = state.google;
    if (p === '/google/drive/v3/files' && req.method === 'GET') {
      const q = url.searchParams.get('q') || '';
      const tag = /value='([^']+)'/.exec(q)?.[1];
      const folder = q.includes("mimeType='application/vnd.google-apps.folder'");
      const files = g.files.filter((f) => !f.trashed && (!tag || f.appProperties?.k12stack === tag) && (!folder || f.mimeType === 'application/vnd.google-apps.folder'));
      const size = Number(url.searchParams.get('pageSize')) > 0 ? 2 : files.length;   // small pages, to test paging
      const from = Number(url.searchParams.get('pageToken') || 0);
      return send(res, 200, { files: files.slice(from, from + size).map(({ bytes, ...f }) => ({ ...f, size: String(f.size) })), ...(from + size < files.length ? { nextPageToken: String(from + size) } : {}) });
    }
    if (p === '/google/drive/v3/files' && req.method === 'POST') {
      const m = JSON.parse(await body(req)); const f = { id: randomUUID(), ...m, size: 0 }; g.files.push(f); return send(res, 200, { id: f.id });
    }
    let m;
    if ((m = /^\/google\/drive\/v3\/files\/([^/]+)$/.exec(p)) && req.method === 'DELETE') {
      const i = g.files.findIndex((f) => f.id === decodeURIComponent(m[1])); if (i < 0) return send(res, 404, {});
      g.files.splice(i, 1); res.writeHead(204).end(); return;
    }
    if (p === '/google/upload/drive/v3/files' && req.method === 'POST' && url.searchParams.get('uploadType') === 'multipart') {
      const b = await body(req), boundary = /boundary=([^;]+)/.exec(req.headers['content-type'])[1];
      const parts = b.toString('latin1').split(`--${boundary}`);
      const meta = JSON.parse(parts[1].split('\r\n\r\n')[1]);
      const raw = parts[2].slice(parts[2].indexOf('\r\n\r\n') + 4, -2);
      const bytes = Buffer.from(raw, 'latin1');
      const f = { id: randomUUID(), ...meta, mimeType: 'application/octet-stream', size: bytes.length, bytes };
      g.files.push(f);
      return send(res, 200, { id: f.id, size: String(bytes.length) });
    }
    if (p === '/google/upload/drive/v3/files' && req.method === 'POST' && url.searchParams.get('uploadType') === 'resumable') {
      const meta = JSON.parse(await body(req)); const id = randomUUID();
      g.uploads[id] = { meta, total: Number(req.headers['x-upload-content-length']), parts: [] };
      res.writeHead(200, { location: `${base}/google/session/${id}` }).end(); return;
    }
    if ((m = /^\/google\/session\/(.+)$/.exec(p)) && req.method === 'PUT') {
      const u = g.uploads[m[1]]; if (!u) return send(res, 404, {});
      const b = await body(req); u.parts.push(b);
      const r = /bytes (\d+)-(\d+)\/(\d+)/.exec(req.headers['content-range']);
      if (Number(r[1]) !== Buffer.concat(u.parts.slice(0, -1)).length || b.length % (256 * 1024) && Number(r[2]) + 1 !== u.total) return send(res, 400, { error: 'bad range' });
      const got = Buffer.concat(u.parts).length;
      if (got < u.total) { res.writeHead(308, { range: `bytes=0-${got - 1}` }).end(); return; }
      const bytes = Buffer.concat(u.parts);
      const f = { id: randomUUID(), ...u.meta, mimeType: 'application/octet-stream', size: bytes.length, bytes };
      g.files.push(f); delete g.uploads[m[1]];
      return send(res, 200, { id: f.id, size: String(bytes.length), md5Checksum: createHash('md5').update(bytes).digest('hex') });
    }
  }
  // ---- Microsoft
  if (p === '/ms/token') {
    const f = new URLSearchParams(String(await body(req)));
    if (f.get('grant_type') === 'authorization_code') {
      if (f.get('code') !== 'good-code' || !f.get('code_verifier')) return send(res, 400, { error: 'invalid_grant' });
      return send(res, 200, { access_token: 'ms-access', refresh_token: state.ms.refresh, expires_in: 3600 });
    }
    if (f.get('refresh_token') !== state.ms.refresh || !['Files.ReadWrite.AppFolder offline_access', 'offline_access Files.ReadWrite.AppFolder'].includes(f.get('scope'))) return send(res, 400, { error: 'invalid_grant' });
    state.ms.tokens++; state.ms.refresh = `ms-refresh-${state.ms.tokens + 1}`;
    return send(res, 200, { access_token: 'ms-access', refresh_token: state.ms.refresh, expires_in: 3600 });
  }
  if (p.startsWith('/ms/')) {
    let m;
    if ((m = /^\/ms\/session\/(.+)$/.exec(p)) && req.method === 'PUT') {
      if (req.headers.authorization) return send(res, 400, { error: 'no auth header on upload URLs' });
      const u = state.ms.uploads[m[1]]; if (!u) return send(res, 404, {});
      const b = await body(req);
      const r = /bytes (\d+)-(\d+)\/(\d+)/.exec(req.headers['content-range']);
      u.total = Number(r[3]);
      if (Number(r[1]) !== u.got || (b.length % (320 * 1024) && Number(r[2]) + 1 !== u.total)) return send(res, 400, { error: 'bad range' });
      u.parts.push(b); u.got += b.length;
      if (u.got < u.total) return send(res, 202, { nextExpectedRanges: [`${u.got}-`] });
      const bytes = Buffer.concat(u.parts);
      if (state.ms.files.some((f) => f.name === u.name)) return send(res, 409, { error: 'nameAlreadyExists' });
      const f = { id: randomUUID(), name: u.name, size: bytes.length, bytes }; state.ms.files.push(f); delete state.ms.uploads[m[1]];
      return send(res, 201, { id: f.id, name: f.name, size: f.size, file: {} });
    }
    if (req.headers.authorization !== 'Bearer ms-access') return send(res, 401, {});
    if ((m = /^\/ms\/v1\.0\/me\/drive\/special\/approot:\/(.+):\/createUploadSession$/.exec(p)) && req.method === 'POST') {
      const id = randomUUID(); state.ms.uploads[id] = { name: decodeURIComponent(m[1]), total: Number.MAX_SAFE_INTEGER, parts: [], got: 0 };
      return send(res, 200, { uploadUrl: `${base}/ms/session/${id}` });
    }
    if (p === '/ms/v1.0/me/drive/special/approot/children') {
      const from = Number(url.searchParams.get('skip') || 0), page = state.ms.files.slice(from, from + 3);
      return send(res, 200, { value: page.map(({ bytes, ...f }) => ({ ...f, file: {} })),
                              ...(from + 3 < state.ms.files.length ? { '@odata.nextLink': `${base}/ms/v1.0/me/drive/special/approot/children?skip=${from + 3}` } : {}) });
    }
    if ((m = /^\/ms\/v1\.0\/me\/drive\/items\/(.+)$/.exec(p)) && req.method === 'DELETE') {
      const i = state.ms.files.findIndex((f) => f.id === decodeURIComponent(m[1])); if (i < 0) return send(res, 404, {});
      state.ms.files.splice(i, 1); res.writeHead(204).end(); return;
    }
  }
  send(res, 404, { error: 'not here' });
});
if (process.argv.includes('--serve')) server.listen(0, '127.0.0.1', () => console.log(`http://127.0.0.1:${server.address().port}`));
