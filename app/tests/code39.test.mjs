// The barcode a time badge prints (app/code39.js): a wrong pattern would make a badge no scanner reads.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { CODE39, code39Svg } from '../code39.js';

test('every Code 39 character is nine elements, three of them wide, and no two are alike', () => {
  const p = Object.values(CODE39);
  assert.equal(p.length, 37);   // 0 to 9, A to Z and *
  for (const [c, w] of Object.entries(CODE39)) assert.match(w, /^(?=(?:n*w){3}n*$)[nw]{9}$/, c);
  assert.equal(new Set(p).size, p.length);
});

// Read the drawing back the way a scanner does: bar and space widths, in order
test('a badge reads back as the code that was printed', () => {
  const code = '23456789ABCDEF', svg = code39Svg(code);
  const bars = [...svg.matchAll(/<rect x="(\d+)" y="0" width="(\d)"/g)].map(m => [+m[1], +m[2]]);
  const widths = []; bars.forEach(([x, w], i) => { widths.push(w); if (bars[i + 1]) widths.push(bars[i + 1][0] - x - w); });
  let out = '';
  for (let i = 0; i < widths.length; i += 10) { const w = widths.slice(i, i + 9).map(n => n === 3 ? 'w' : 'n').join(''); out += Object.keys(CODE39).find(c => CODE39[c] === w) || '?'; }
  assert.equal(out, `*${code}*`);
  assert.throws(() => code39Svg('no spaces'));
});
