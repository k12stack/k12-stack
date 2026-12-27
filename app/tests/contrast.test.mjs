// Words and controls stand out enough to read, in light and dark (WCAG 2.1 AA, 1.4.3 and 1.4.11). The colors are read from
// app/styles.css, so a token changed there is measured here. app/tests/a11y.mjs measures the screens as drawn, in CI.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';

const app = new URL('../', import.meta.url);
const read = p => readFileSync(new URL(p, app), 'utf8');
const css = read('styles.css');

/** Every token of a theme, from each block its selector opens; var() is followed. */
export function tokens(theme, source = css) {
  const own = theme === 'light' ? /(?:^|\n):root(?:,\s*\[data-theme="light"\])?\s*\{([^}]*)\}/g : /(?:^|\n)\[data-theme="dark"\]\s*\{([^}]*)\}/g;
  const out = theme === 'dark' ? tokens('light', source) : {};
  for (const [, body] of source.matchAll(own)) for (const [, k, v] of body.matchAll(/(--[\w-]+):\s*([^;]+);/g)) out[k] = v.trim();
  return out;
}
const hex = (t, k) => { let v = t[k]; for (let i = 0; i < 5 && /^var\(/.test(v || ''); i++) v = t[v.match(/--[\w-]+/)[0]]; assert.match(v || '', /^#[0-9a-f]{6}$/i, `${k} is a color`); return v; };
const lum = h => { const c = [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16) / 255).map(x => x <= 0.03928 ? x / 12.92 : ((x + 0.055) / 1.055) ** 2.4); return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]; };
export const ratio = (a, b) => { const [x, y] = [lum(a), lum(b)].sort((m, n) => n - m); return (x + 0.05) / (y + 0.05); };

const PAPER = ['--canvas', '--surface', '--surface-subtle'], TINTS = ['--brand-subtle', '--success-subtle', '--warning-subtle', '--danger-subtle'];
const WORDS = [   // [the words, what they are written on]
  ...['--ink', '--ink-secondary', '--ink-muted'].flatMap(k => [...PAPER, '--hover', '--field', ...TINTS].map(b => [k, b])),   // text, hints, placeholders, a button that is off
  ...['--brand', '--success', '--warning', '--danger'].flatMap(k => PAPER.map(b => [k, b])),
  ['--brand', '--brand-subtle'], ['--success', '--success-subtle'], ['--warning', '--warning-subtle'], ['--danger', '--danger-subtle'],   // badges and chips
  ['--on-brand', '--brand'], ['--on-brand', '--brand-hover'], ['--on-brand', '--success'], ['--on-brand', '--danger'],   // buttons and the message at the bottom
  ['--canvas', '--ink'], ['--surface', '--success'], ['--surface', '--danger'],   // a tab that is on, a step's check, the bell's count
  ['--paper-ink', '--paper'], ['--paper-muted', '--paper'],
];
const EDGES = [   // a field's or a button's edge, the ring where the keyboard is, a bar's fill, a step's ring
  ...['--field-line', '--line-strong'].flatMap(k => PAPER.map(b => [k, b])), ['--field-line', '--field'], ...PAPER.map(b => ['--brand', b]), ['--brand', '--track'], ['--warning', '--track'],
];

for (const theme of ['light', 'dark']) {
  const t = tokens(theme), low = (pairs, least) => pairs.map(([a, b]) => [a, b, ratio(hex(t, a), hex(t, b))]).filter(([, , r]) => r < least).map(([a, b, r]) => `${a} on ${b}: ${r.toFixed(2)}`);
  test(`${theme}: every pair of words and what is behind them is at least 4.5 to 1`, () => assert.deepEqual(low(WORDS, 4.5), []));
  test(`${theme}: every control's edge and every mark is at least 3 to 1`, () => assert.deepEqual(low(EDGES, 3), []));
}

test('words are dimmed with a color of their own, never by making them see-through', () => {
  // Shown while something moves or is dragged, a chart's shape, or an input that lies unseen over its button
  const FINE = /^(?:@keyframes|from|to)|\.skel|\.vizfig|\.govitem\.dragging|\.checks|\.rec\.haschecks|input$/;
  const bad = [...readdirSync(app).filter(f => f.endsWith('.css')), 'me/me.css', 'class/class.css'].flatMap(f =>
    [...read(f).replace(/\/\*[\s\S]*?\*\//g, '').matchAll(/([^{}]+)\{([^{}]*)\}/g)].map(([, sel, body]) => [sel.trim(), body.match(/(?:^|[;\s])opacity:\s*([\d.]+)/)?.[1]])
      .filter(([sel, o]) => o != null && +o < 1 && !FINE.test(sel) && !/input$/.test(sel)).map(([sel, o]) => `${f}: ${sel} { opacity: ${o} }`));
  assert.deepEqual(bad, []);
});
if (process.env.SHOW) for (const theme of ['light', 'dark']) { const t = tokens(theme); for (const [a, b] of [...WORDS, ...EDGES]) console.log(theme, a, 'on', b, ratio(hex(t, a), hex(t, b)).toFixed(2)); }
