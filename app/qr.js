// The square code on a class badge (0692), made here so nothing about a badge is sent anywhere. One size only: 33 squares a side
// (version 4), medium correction, up to 90 letters and digits, which is what a badge holds. Written from ISO/IEC 18004.
// app/tests/young-children.test.mjs reads one back.
const CHARS = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ $%*+-./:', SIZE = 33, DATA = 64, EC = 18;
const EXP = new Uint8Array(512), LOG = new Uint8Array(256);
for (let i = 0, x = 1; i < 255; i++) { EXP[i] = EXP[i + 255] = x; LOG[x] = i; x <<= 1; if (x & 256) x ^= 0x11D; }
const mul = (a, b) => a && b ? EXP[LOG[a] + LOG[b]] : 0;
let GEN = [1]; for (let i = 0; i < EC; i++) { const next = new Array(GEN.length + 1).fill(0); GEN.forEach((c, k) => { next[k] ^= c; next[k + 1] ^= mul(c, EXP[i]); }); GEN = next; }
export function correction(block) { const out = new Uint8Array(EC); for (const b of block) { const f = b ^ out[0]; out.copyWithin(0, 1); out[EC - 1] = 0; if (f) for (let i = 0; i < EC; i++) out[i] ^= mul(GEN[i + 1], f); } return out; }

function codewords(text) {
  const bits = [], put = (v, n) => { for (let i = n - 1; i >= 0; i--) bits.push(v >> i & 1); };
  if (!text.length || text.length > 90 || [...text].some(c => !CHARS.includes(c))) throw new Error('A badge code is up to 90 capital letters and digits.');
  put(2, 4); put(text.length, 9);
  for (let i = 0; i < text.length; i += 2) i + 1 < text.length ? put(CHARS.indexOf(text[i]) * 45 + CHARS.indexOf(text[i + 1]), 11) : put(CHARS.indexOf(text[i]), 6);
  put(0, Math.min(4, DATA * 8 - bits.length)); while (bits.length % 8) bits.push(0);
  const d = []; for (let i = 0; i < bits.length; i += 8) d.push(bits.slice(i, i + 8).reduce((a, b) => a << 1 | b, 0));
  for (let k = 0; d.length < DATA; k++) d.push(k % 2 ? 0x11 : 0xEC);
  const blocks = [d.slice(0, 32), d.slice(32)], ec = blocks.map(correction), out = [];
  for (let i = 0; i < 32; i++) for (const b of blocks) out.push(b[i]);
  for (let i = 0; i < EC; i++) for (const e of ec) out.push(e[i]);
  return out;
}
const MASKS = [(r, c) => (r + c) % 2, r => r % 2, (r, c) => c % 3, (r, c) => (r + c) % 3, (r, c) => ((r >> 1) + Math.floor(c / 3)) % 2, (r, c) => r * c % 2 + r * c % 3, (r, c) => (r * c % 2 + r * c % 3) % 2, (r, c) => ((r + c) % 2 + r * c % 3) % 2];
/** The squares, true for dark, with no edge. */
export function squares(text) {
  const words = codewords(text), m = Array.from({ length: SIZE }, () => new Array(SIZE).fill(null));
  const finder = (r, c) => { for (let y = -1; y < 8; y++) for (let x = -1; x < 8; x++) if (m[r + y]?.[c + x] !== undefined) m[r + y][c + x] = y >= 0 && y < 7 && x >= 0 && x < 7 && (y % 6 === 0 || x % 6 === 0 || (y > 1 && y < 5 && x > 1 && x < 5)); };
  finder(0, 0); finder(0, SIZE - 7); finder(SIZE - 7, 0);
  for (let y = -2; y < 3; y++) for (let x = -2; x < 3; x++) m[26 + y][26 + x] = Math.max(Math.abs(y), Math.abs(x)) !== 1;
  for (let i = 8; i < SIZE - 8; i++) m[6][i] = m[i][6] = i % 2 === 0;
  // Held for the format, filled in below for each mask
  const format = v => { const at = [[8, 0], [8, 1], [8, 2], [8, 3], [8, 4], [8, 5], [8, 7], [8, 8], [7, 8], [5, 8], [4, 8], [3, 8], [2, 8], [1, 8], [0, 8]];
    return at.map(([r, c], i) => [r, c, v >> (14 - i) & 1]).concat(at.map((_, i) => i < 7 ? [SIZE - 1 - i, 8, v >> (14 - i) & 1] : [8, SIZE - 15 + i, v >> (14 - i) & 1])); };
  for (const [r, c] of format(0)) m[r][c] = false; m[SIZE - 8][8] = true;
  const free = []; for (let c = SIZE - 1, up = true; c > 0; c -= 2, up = !up) { if (c === 6) c--; for (let i = 0; i < SIZE; i++) { const r = up ? SIZE - 1 - i : i; for (const x of [c, c - 1]) if (m[r][x] === null) free.push([r, x]); } }
  let best = null;
  MASKS.forEach((mask, k) => {
    const g = m.map(r => [...r]); free.forEach(([r, c], i) => { g[r][c] = !!((words[i >> 3] ?? 0) >> (7 - i % 8) & 1) !== (mask(r, c) === 0); });
    let f = k, d = k << 10; for (let i = 14; i > 9; i--) if (d >> i & 1) d ^= 0x537 << (i - 10); f = (k << 10 | d) ^ 0x5412;   // medium correction is 00
    for (const [r, c, v] of format(f)) g[r][c] = !!v; const n = trouble(g); if (!best || n < best.n) best = { n, g };
  });
  return best.g;
}
/** How hard a mask is to read: long runs, blocks, marks like a corner, and too much of one shade. */
function trouble(g) {
  let n = 0, dark = 0; const lines = [...g, ...g.map((_, c) => g.map(r => r[c]))];
  for (const l of lines) { let run = 1; for (let i = 1; i <= SIZE; i++) { if (l[i] === l[i - 1]) run++; else { if (run >= 5) n += run - 2; run = 1; } } const s = l.map(x => x ? 1 : 0).join(''); for (const p of ['10111010000', '00001011101']) for (let i = s.indexOf(p); i >= 0; i = s.indexOf(p, i + 1)) n += 40; }
  for (let r = 0; r < SIZE; r++) for (let c = 0; c < SIZE; c++) { if (g[r][c]) dark++; if (r && c && g[r][c] === g[r - 1][c] && g[r][c] === g[r][c - 1] && g[r][c] === g[r - 1][c - 1]) n += 3; }
  return n + 10 * Math.floor(Math.abs(dark * 20 - SIZE * SIZE * 10) / (SIZE * SIZE));
}
/** As a picture with its quiet edge. Its label says what it is for, never what it holds. */
export function qrSvg(text, label) {
  const g = squares(text), d = g.flatMap((r, y) => r.map((v, x) => v ? `M${x + 4} ${y + 4}h1v1h-1z` : '')).join('');
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${SIZE + 8} ${SIZE + 8}" role="img" aria-label="${String(label).replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]))}" shape-rendering="crispEdges"><rect width="100%" height="100%" fill="white"/><path fill="black" d="${d}"/></svg>`;
}
