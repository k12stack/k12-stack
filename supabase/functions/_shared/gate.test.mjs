// node --test supabase/functions/_shared/gate.test.mjs
// The build check for founder rule R7 ("That rule should stay in place across the build. All PII that gets sent out
// should be filtered."): every server function reaches other hosts only through the outbound gate (outbound.js). This
// fails when new code calls fetch, opens a socket or loads an HTTP library anywhere else. To reach a new host, add a
// purpose to checkOutbound in outbound.js and call outboundFetch (or gated) with it; don't add a file to ALLOWED.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readdirSync, readFileSync, statSync } from 'node:fs';
import { dirname, join, relative } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const root = join(here, '..');
const ALLOWED = ['_shared/outbound.js'];

// Code with comments and the inside of strings blanked, so words in prose don't count and code does.
export function codeOnly(src) {
  let out = '', i = 0;
  const stack = [];
  while (i < src.length) {
    const c = src[i], n = src[i + 1];
    if (stack.at(-1) === '`') {
      if (c === '\\') { out += '  '; i += 2; continue; }
      if (c === '`') { stack.pop(); out += c; i++; continue; }
      if (c === '$' && n === '{') { stack.push('${'); out += '${'; i += 2; continue; }
      out += c === '\n' ? '\n' : ' '; i++; continue;
    }
    if (c === '/' && n === '/') { while (i < src.length && src[i] !== '\n') { out += ' '; i++; } continue; }
    if (c === '/' && n === '*') { const e = src.indexOf('*/', i + 2); const end = e < 0 ? src.length : e + 2; out += src.slice(i, end).replace(/[^\n]/g, ' '); i = end; continue; }
    if (c === '"' || c === "'") {
      out += c; i++;
      while (i < src.length && src[i] !== c && src[i] !== '\n') { out += ' '; i += src[i] === '\\' ? 2 : 1; if (src[i - 1] === '\\') out += ' '; }
      out += src[i] ?? ''; i++; continue;
    }
    if (c === '`') { stack.push('`'); out += c; i++; continue; }
    if (c === '{' && stack.length) { stack.push('{'); out += c; i++; continue; }
    if (c === '}' && stack.length) { const t = stack.pop(); out += c; i++; if (t === '${') { /* back in the template */ } continue; }
    out += c; i++;
  }
  return out;
}

// Ways a function could reach another host on its own.
const RULES = [
  ['a bare fetch', /(?<![\w$.])fetch(?![\w$])(?!\s*:)/],
  ['globalThis.fetch or self.fetch', /\b(?:globalThis|self|window)\s*\.\s*fetch\b/],
  ['a raw socket', /\bDeno\s*\.\s*(?:connect|connectTls|startTls|listenDatagram)\b/],
  ['a WebSocket or XMLHttpRequest', /\bnew\s+(?:WebSocket|XMLHttpRequest|EventSource)\b/],
  ['sendBeacon', /\bsendBeacon\b/],
];
const IMPORTS = /^(?:node:)?(?:http|https|http2|net|tls|dgram)$|^(?:npm:)?(?:axios|got|ky|undici|node-fetch|superagent|request|cross-fetch|isomorphic-fetch)(?:@|\/|$)/;

const files = dir => readdirSync(dir).flatMap(f => {
  const p = join(dir, f);
  if (statSync(p).isDirectory()) return files(p);
  return /\.(?:m?js|ts)$/.test(f) && !/\.test\.m?js$/.test(f) ? [p] : [];
});

export function findings(src) {
  const code = codeOnly(src);
  const out = [];
  code.split('\n').forEach((line, n) => { for (const [what, re] of RULES) if (re.test(line)) out.push(`line ${n + 1}: ${what}`); });
  for (const m of src.matchAll(/(?:\bfrom\s*|\bimport\s*\(\s*|\brequire\s*\(\s*)['"]([^'"]+)['"]/g)) if (IMPORTS.test(m[1])) out.push(`imports ${m[1]}`);
  return out;
}

test('every server function reaches other hosts only through the outbound gate', () => {
  const bad = [];
  for (const f of files(root)) {
    const rel = relative(root, f).split('\\').join('/');
    if (ALLOWED.includes(rel)) continue;
    for (const x of findings(readFileSync(f, 'utf8'))) bad.push(`${rel} ${x}`);
  }
  assert.deepEqual(bad, [], 'Call outboundFetch or gated() from _shared/outbound.js instead (policy R7).');
});

test('the check itself catches the ways around it, and not words in comments or strings', () => {
  for (const src of ['await fetch(url)', 'const f = fetch;', 'x(fetchFn = fetch)', 'globalThis.fetch(u)', 'const s = await Deno.connect({ hostname })',
    'new WebSocket(u)', "import axios from 'npm:axios@1'", "import http from 'node:https'", 'await fetch (`${base}/x`)'])
    assert.notDeepEqual(findings(src), [], src);
  for (const src of ['// fetch the keys', "throw new Error('could not fetch the tool keys')", 'const r = await fetchFn(url)', 'opts.fetch(url)',
    'const t = `we fetch ${x} here`', 'outboundFetch(url, init, opts)', '{ fetch: f }', '/* fetch( */'])
    assert.deepEqual(findings(src), [], src);
});
