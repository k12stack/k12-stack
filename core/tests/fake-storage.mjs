#!/usr/bin/env node
// A stand-in for Supabase Storage's REST API, for the full-copy restore test (core/tests/full-backup-restore.sh).
// Serves a few made-up files in nested folders, plus a district-backups bucket the copy must leave out. Prints its
// address on the first line, then serves until killed. It also takes uploads (the restore of stored files) and lists
// what it was sent at /__uploaded. Every request must carry the test service key.
import { createServer } from 'node:http';

const KEY = process.argv[2] || 'test-service-key';
const FILES = {
  documents: { 'readme.txt': Buffer.from('Board packet, made-up test file\n'),
               'campus/12/plan ü.pdf': Buffer.from([0x25, 0x50, 0x44, 0x46, 0, 1, 2, 255, 254]),
               'campus/12/deep/one.bin': Buffer.alloc(70_000, 7) },
  photos: { 'p1.jpg': Buffer.from([0xff, 0xd8, 0xff, 0xe0, 9, 9, 9]) },
  'district-backups': { 'org/x.k12b': Buffer.from('already sealed, must be left out') },
};
const listing = (bucket, prefix) => {
  const seen = new Map();
  for (const [path, body] of Object.entries(FILES[bucket] || {})) {
    if (prefix && !path.startsWith(prefix + '/')) continue;
    const rest = prefix ? path.slice(prefix.length + 1) : path;
    const [head, ...more] = rest.split('/');
    if (more.length) seen.set(head, { name: head, id: null, metadata: null });
    else seen.set(head, { name: head, id: 'id-' + path, metadata: { size: body.length, mimetype: path.endsWith('.txt') ? 'text/plain' : 'application/octet-stream' } });
  }
  return [...seen.values()].sort((a, b) => a.name.localeCompare(b.name));
};
const UPLOADED = {};   // what a restore sent back: "bucket/path" -> {type, sha256}
const server = createServer(async (req, res) => {
  if (req.headers.apikey !== KEY || req.headers.authorization !== `Bearer ${KEY}`) { res.writeHead(401).end(); return; }
  const url = new URL(req.url, 'http://x');
  let m;
  if (req.method === 'GET' && url.pathname === '/storage/v1/bucket') {
    res.writeHead(200, { 'content-type': 'application/json' }).end(JSON.stringify(Object.keys(FILES).map((id) => ({ id, name: id }))));
  } else if (req.method === 'POST' && (m = /^\/storage\/v1\/object\/list\/([^/]+)$/.exec(url.pathname))) {
    let body = ''; for await (const c of req) body += c;
    const { prefix = '', limit = 100, offset = 0 } = JSON.parse(body || '{}');
    const all = listing(decodeURIComponent(m[1]), prefix);
    res.writeHead(200, { 'content-type': 'application/json' }).end(JSON.stringify(all.slice(offset, offset + limit)));
  } else if (req.method === 'GET' && (m = /^\/storage\/v1\/object\/([^/]+)\/(.+)$/.exec(url.pathname))) {
    const bucket = decodeURIComponent(m[1]), path = m[2].split('/').map(decodeURIComponent).join('/');
    const body = FILES[bucket]?.[path];
    if (!body) { res.writeHead(404).end(); return; }
    res.writeHead(200, { 'content-type': 'application/octet-stream' }).end(body);
  } else if (req.method === 'POST' && (m = /^\/storage\/v1\/object\/([^/]+)\/(.+)$/.exec(url.pathname))) {
    const chunks = []; for await (const c of req) chunks.push(c);
    const { createHash } = await import('node:crypto');
    const key = decodeURIComponent(m[1]) + '/' + m[2].split('/').map(decodeURIComponent).join('/');
    UPLOADED[key] = { type: req.headers['content-type'], upsert: req.headers['x-upsert'], sha256: createHash('sha256').update(Buffer.concat(chunks)).digest('hex') };
    res.writeHead(200, { 'content-type': 'application/json' }).end(JSON.stringify({ Key: key }));
  } else if (req.method === 'GET' && url.pathname === '/__uploaded') {
    res.writeHead(200, { 'content-type': 'application/json' }).end(JSON.stringify(UPLOADED));
  } else res.writeHead(404).end();
});
server.listen(0, '127.0.0.1', () => console.log(`http://127.0.0.1:${server.address().port}`));
