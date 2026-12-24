// Reads a version 4, medium correction square code back from its squares, for the tests of app/qr.js and ios Badge codes. Written
// on its own from the standard, so a mistake in the maker isn't repeated here.
export function readBack(g) {
  const N = 33; if (g.length !== N) throw new Error('size ' + g.length);
  let f = 0; for (const [r, c] of [[8, 0], [8, 1], [8, 2], [8, 3], [8, 4], [8, 5], [8, 7], [8, 8], [7, 8], [5, 8], [4, 8], [3, 8], [2, 8], [1, 8], [0, 8]]) f = f << 1 | (g[r][c] ? 1 : 0);
  let f2 = 0; for (let i = 0; i < 7; i++) f2 = f2 << 1 | (g[N - 1 - i][8] ? 1 : 0); for (let c = N - 8; c < N; c++) f2 = f2 << 1 | (g[8][c] ? 1 : 0);
  if (f !== f2) throw new Error('the two copies of the format differ');
  const plain = f ^ 0b101010000010010, level = plain >> 13, mask = plain >> 10 & 7; if (level !== 0) throw new Error('not medium correction');
  let rem = plain; for (let b = 14; b >= 10; b--) if (rem >> b & 1) rem ^= 0b10100110111 << (b - 10); if (rem) throw new Error('format check');
  const flip = [(i, j) => (i + j) % 2 === 0, i => i % 2 === 0, (i, j) => j % 3 === 0, (i, j) => (i + j) % 3 === 0, (i, j) => (Math.floor(i / 2) + Math.floor(j / 3)) % 2 === 0, (i, j) => (i * j) % 2 + (i * j) % 3 === 0, (i, j) => ((i * j) % 2 + (i * j) % 3) % 2 === 0, (i, j) => ((i + j) % 2 + (i * j) % 3) % 2 === 0][mask];
  const taken = (r, c) => r < 9 && c < 9 || r < 9 && c >= N - 8 || r >= N - 8 && c < 9 || r === 6 || c === 6 || (r >= 24 && r <= 28 && c >= 24 && c <= 28);
  const bits = []; let up = true;
  for (let right = N - 1; right > 0; right -= 2) { if (right === 6) right = 5; for (let k = 0; k < N; k++) { const r = up ? N - 1 - k : k; for (const c of [right, right - 1]) if (!taken(r, c)) bits.push((g[r][c] ? 1 : 0) ^ (flip(r, c) ? 1 : 0)); } up = !up; }
  const words = []; for (let i = 0; i + 8 <= bits.length; i += 8) words.push(parseInt(bits.slice(i, i + 8).join(''), 2));
  if (words.length !== 100) throw new Error('words ' + words.length);
  const blocks = [0, 1].map(b => [...Array.from({ length: 32 }, (_, i) => words[i * 2 + b]), ...Array.from({ length: 18 }, (_, i) => words[64 + i * 2 + b])]);
  // Every block's checks come out to nothing when it is whole
  const times = (a, b) => { let p = 0; while (b) { if (b & 1) p ^= a; a = a << 1 ^ (a & 128 ? 0x11D : 0); b >>= 1; } return p; };
  for (const b of blocks) { let x = 1; for (let k = 0; k < 18; k++) { let s = 0; for (const w of b) s = times(s, x) ^ w; if (s) throw new Error('correction ' + k); x = times(x, 2); } }
  const data = blocks.flatMap(b => b.slice(0, 32)).map(x => x.toString(2).padStart(8, '0')).join(''); let at = 0; const take = n => parseInt(data.slice(at, at += n), 2), kind = take(4);
  if (kind === 4) { const n = take(8); return String.fromCharCode(...Array.from({ length: n }, () => take(8))); }
  if (kind !== 2) throw new Error('kind ' + kind);
  const A = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ $%*+-./:', n = take(9); let out = '';
  while (out.length + 1 < n) { const v = take(11); out += A[Math.floor(v / 45)] + A[v % 45]; } if (out.length < n) out += A[take(6)];
  return out;
}
