// The demo follows the design system (k12stack/design-system, README and tokens/tokens.css). Work order task 16.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';

const root = new URL('../../', import.meta.url);
const read = p => readFileSync(new URL(p, root), 'utf8');
const js = ['app/', 'app/pages/'].flatMap(d => readdirSync(new URL(d, root)).filter(f => f.endsWith('.js')).map(f => d + f));

// The design system's colors, copied from k12stack/design-system tokens/tokens.css (RGB channels there, hex here).
// Change a token there first, then here and in app/styles.css, in the same pull request.
const TOKENS = {"light":{"--canvas":"#ffffff","--surface":"#ffffff","--surface-subtle":"#f5f5f7","--line":"#e5e5ea","--line-strong":"#86868b","--ink":"#1d1d1f","--ink-secondary":"#424245","--ink-muted":"#6e6e73","--brand":"#0066cc","--brand-hover":"#004f9e","--brand-subtle":"#e8f2fc","--on-brand":"#ffffff","--success":"#007a70","--warning":"#8a5a00","--danger":"#c42b1c"},"dark":{"--canvas":"#000000","--surface":"#1c1c1e","--surface-subtle":"#161617","--line":"#2c2c2e","--line-strong":"#6e6e73","--ink":"#f5f5f7","--ink-secondary":"#d1d1d6","--ink-muted":"#a1a1a6","--brand":"#38b6ff","--brand-hover":"#7ccdff","--brand-subtle":"#0b2a3d","--on-brand":"#000000","--success":"#5ad4c8","--warning":"#e3b341","--danger":"#ff7b72"}};

// Named exceptions, each with its reason. Nothing else may carry its own colors or type.
const OWN_COLORS = {
  'app/pages/it-network.js': 'the network map is an instrument display with its own palette (owner, 2026-12-01)',
  'app/pages/hiring.js': 'offer letters print in the district\'s own brand colors',
  'app/careers.js': 'the job board shows the district\'s own brand color',
  'app/portal.js': 'district portals show the district\'s own brand color',
  'app/pages/it-cyber.js': 'the printable compliance report has a print stylesheet',
};

test('no hex colors in screens, except the named exceptions', () => {
  for (const f of js) {
    if (OWN_COLORS[f]) continue;
    // a color is a hex after a colon, space, comma, paren or equals sign; '#add' in a selector is not
    const hits = [...read(f).matchAll(/(?<=[:\s,(=])#(?:[0-9a-fA-F]{6}|[0-9a-fA-F]{3})\b(?![\w-])/g)].map(m => m[0]);
    assert.deepEqual(hits, [], f);
  }
});

test('app/styles.css uses hex only as a token value', () => {
  const bad = read('app/styles.css').split('\n').map((l, i) => [i + 1, l])
    .filter(([, l]) => /#[0-9a-fA-F]{3,6}\b/.test(l.replace(/--[\w-]+:\s*#[0-9a-fA-F]{3,6}\b/g, '')));
  assert.deepEqual(bad.map(([n, l]) => n + ': ' + l.trim().slice(0, 80)), []);
});

test('no monospace, all caps or gradients, except the network map', () => {
  for (const f of ['app/styles.css', ...js]) {
    if (f === 'app/pages/it-network.js') continue;
    const s = read(f);
    for (const re of [/monospace/, /text-transform:\s*uppercase/, /gradient\(/]) assert.doesNotMatch(s, re, f);
  }
});

test('the demo\'s colors are the design system\'s, in both themes', () => {
  const css = read('app/styles.css');
  const block = sel => { const i = css.indexOf(sel); return css.slice(i, css.indexOf('}', i)); };
  const themes = { light: block(':root,\n[data-theme="light"]'), dark: block('[data-theme="dark"] {') };
  for (const [theme, want] of Object.entries(TOKENS)) for (const [k, v] of Object.entries(want)) {
    const m = themes[theme].match(new RegExp(k + ':\\s*(#[0-9a-fA-F]{6})'));
    assert.ok(m, `${theme}: ${k} is defined`);
    assert.equal(m[1].toLowerCase(), v, `${theme}: ${k}`);
  }
});
