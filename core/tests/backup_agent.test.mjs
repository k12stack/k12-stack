// node --test core/tests/backup_agent.test.mjs
// The backup computer's program (scripts/district-backup-agent.sh, 0725) against a stand-in for K12 Stack: it saves
// each new copy under its own name after checking its fingerprint, tells K12 Stack, keeps only the newest copies and
// never touches other files; a damaged copy is not kept and is reported; a refused key or a missing drive stops it.
// The Windows version (district-backup-agent.ps1) does the same steps; this machine has no PowerShell, so it is checked
// here for the same safeguards in its text, and tried by hand on Windows (docs/runbooks/district-backups.md).
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createServer } from 'node:http';
import { createHash, randomBytes } from 'node:crypto';
import { mkdtempSync, mkdirSync, writeFileSync, readdirSync, readFileSync, statSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { execFile } from 'node:child_process';

const KEY = `k12bf1.a0000000-0000-0000-0000-000000000001.d0000000-0000-0000-0000-0000000000d4.${'ab'.repeat(32)}`;
const script = new URL('../../scripts/district-backup-agent.sh', import.meta.url).pathname;
const run = (args, env) => new Promise((ok) => execFile('sh', [script, ...args], { env: { ...process.env, ...env } }, (e, out, err) => ok({ code: e?.code ?? 0, out: out + err })));

function k12({ copies, damage = false, refuse = false }) {
  const done = [];
  const server = createServer(async (req, res) => {
    const url = new URL(req.url, 'http://x');
    let body = ''; for await (const c of req) body += c;
    const send = (s, o) => { res.writeHead(s, { 'content-type': 'application/json' }); res.end(JSON.stringify(o)); };
    if (url.pathname.startsWith('/file/')) { const c = copies.find((x) => x.id === url.pathname.slice(6)); res.end(damage ? Buffer.from('x') : c.bytes); return; }
    if (req.headers['x-k12-fetch-key'] !== KEY || refuse) return send(403, { allowed: false, reason: 'This fetch key is not in use. Make a new one in Core › Backups.' });
    if (url.searchParams.get('do') === 'fetch') {
      const next = copies.find((c) => !done.some((d) => d.backup === c.id && d.ok));
      if (!next || done.some((d) => d.backup === next.id && !d.ok)) return send(200, { allowed: true, backup: null, keep_count: 2 });
      return send(200, { allowed: true, backup: next.id, name: next.name, sha256: createHash('sha256').update(next.bytes).digest('hex'), bytes: next.bytes.length,
                         keep_count: 2, url: `http://127.0.0.1:${server.address().port}/file/${next.id}?token=abc&download=${next.name}` });
    }
    if (url.searchParams.get('do') === 'fetched') { done.push(JSON.parse(body)); return send(200, { allowed: true }); }
    send(404, {});
  });
  return new Promise((ok) => server.listen(0, '127.0.0.1', () => ok({ server, done, url: `http://127.0.0.1:${server.address().port}/functions/v1/district-backup` })));
}
const copy = (n) => ({ id: `0000000${n}-0000-0000-0000-000000000000`, name: `k12stack-backup-2026122${n}-0817-0000000${n}.k12b`, bytes: randomBytes(5000 + n) });

test('it saves each new copy, checked, keeps the newest two, and leaves other files alone', async () => {
  const copies = [copy(1), copy(2), copy(3)];
  const k = await k12({ copies });
  const dir = mkdtempSync(join(tmpdir(), 'k12-agent-')), dest = join(dir, 'usb'), conf = join(dir, 'conf');
  mkdirSync(dest); writeFileSync(join(dest, 'family-photos.zip'), 'mine'); writeFileSync(join(dest, 'k12stack-backup-20200101-0000-deadbeef.k12b'), 'old');
  const s = await run(['setup', k.url, dest], { K12_BACKUP_CONF: conf, K12_FETCH_KEY: KEY });
  assert.equal(s.code, 0, s.out);
  assert.equal(statSync(conf).mode & 0o077, 0, 'the key file is readable by this account only');
  const r = await run([], { K12_BACKUP_CONF: conf });
  assert.equal(r.code, 0, r.out);
  assert.match(r.out, /Saved k12stack-backup-20261221/); assert.match(r.out, /Nothing new to fetch/);
  assert.deepEqual(k.done.map((d) => d.ok), [true, true, true]);
  const files = readdirSync(dest).sort();
  assert.deepEqual(files, ['family-photos.zip', copies[1].name, copies[2].name].sort(), 'newest two kept, the old copy removed, other files untouched');
  assert.deepEqual(readFileSync(join(dest, copies[2].name)), copies[2].bytes);
  k.server.close();
});

test('a damaged copy is not kept and is reported; a refused key and a missing drive stop it', async () => {
  const k = await k12({ copies: [copy(4)], damage: true });
  const dir = mkdtempSync(join(tmpdir(), 'k12-agent-')), dest = join(dir, 'usb'), conf = join(dir, 'conf');
  mkdirSync(dest);
  await run(['setup', k.url, dest], { K12_BACKUP_CONF: conf, K12_FETCH_KEY: KEY });
  const r = await run([], { K12_BACKUP_CONF: conf });
  assert.equal(r.code, 1); assert.match(r.out, /arrived damaged and was not kept/);
  assert.deepEqual(readdirSync(dest), []);
  assert.equal(k.done[0].ok, false); assert.match(k.done[0].error, /fingerprint/);
  k.server.close();
  const k2 = await k12({ copies: [copy(5)], refuse: true });
  writeFileSync(conf, readFileSync(conf, 'utf8').replace(/URL=.*/, `URL=${k2.url}`));
  const r2 = await run([], { K12_BACKUP_CONF: conf });
  assert.equal(r2.code, 1); assert.match(r2.out, /Nothing fetched: This fetch key is not in use/);
  k2.server.close();
  writeFileSync(conf, readFileSync(conf, 'utf8').replace(/DEST=.*/, `DEST=${join(dir, 'unplugged')}`));
  const r3 = await run([], { K12_BACKUP_CONF: conf });
  assert.equal(r3.code, 1); assert.match(r3.out, /is the drive plugged in/);
  assert.equal((await run(['setup', 'https://evil.example/x', dest], { K12_BACKUP_CONF: conf, K12_FETCH_KEY: KEY })).code, 2, 'only a district-backup address');
  assert.equal((await run(['setup', k.url, dest], { K12_BACKUP_CONF: conf, K12_FETCH_KEY: 'not-a-key' })).code, 2, 'only a fetch key');
});

test('the Windows version has the same safeguards', () => {
  const ps = readFileSync(new URL('../../scripts/district-backup-agent.ps1', import.meta.url), 'utf8');
  assert.match(ps, /ConvertFrom-SecureString \$secure/, 'the key is kept with Windows DPAPI, not in plain text');
  assert.match(ps, /Get-FileHash -Algorithm SHA256/); assert.match(ps, /\$got -ne \$r\.sha256 -or \$size -ne \[int64\]\$r\.bytes/, 'size and fingerprint checked');
  assert.match(ps, /\$NameRe = '\^k12stack-backup-\\d\{8\}-\\d\{4\}-\[0-9a-f\]\{8\}\\\.k12b\$'/, 'only its own copies, by name');
  assert.match(ps, /Where-Object \{ \$_\.Name -match \$NameRe \}/, 'pruning looks only at its own copies');
  assert.match(ps, /'\^https:\/\/\[\^\/\]\+\/functions\/v1\/district-backup\$'/, 'only a district-backup address over https');
  assert.doesNotMatch(ps, /Invoke-Expression|iex |DownloadString/, 'it runs nothing it downloads');
});
