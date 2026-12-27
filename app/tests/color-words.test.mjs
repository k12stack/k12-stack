// Color is never the only sign (WCAG 1.4.1): the shared number tiles, bars and scores say in a word what their color means.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { kpis, bar, share, say } from '../ui.js';

const words = html => html.replace(/<svg[\s\S]*?<\/svg>/g, '').replace(/<[^>]*>/g, ' ').replace(/\s+/g, ' ').trim();

test('a colored tile says what its color means, and none of something is no warning', () => {
  assert.equal(words(kpis([{ label: 'Past deadline', value: '<a href="#">4</a>', tone: 'bad', sub: '2 at risk' }])), 'Past deadline 4 2 at risk Needs attention');
  assert.equal(words(kpis([{ label: 'Unassigned', value: 3, tone: 'warn' }])), 'Unassigned 3 Worth a look');
  assert.equal(words(kpis([{ label: 'Unassigned', value: 0, tone: 'warn' }])), 'Unassigned 0');
  assert.doesNotMatch(kpis([{ label: 'Unassigned', value: 0, tone: 'warn' }]), /kpi warn/);
  assert.equal(words(kpis([{ label: 'Open', value: 7 }])), 'Open 7');
});

test('a bar says how full it is to a screen reader, and why it changed color to everybody', () => {
  assert.match(bar(40, 100), /role="img" aria-label="40%"/); assert.equal(words(bar(40, 100)), '');
  assert.equal(words(bar(95, 100)), 'Close to the limit'); assert.equal(words(bar(100, 100)), 'At the limit'); assert.equal(words(bar(130, 100)), 'Over the limit');
  assert.equal(words(bar(6, 5, 100, 'Past its expected life')), 'Past its expected life'); assert.equal(words(bar(100, 100, 101)), '');
  assert.match(share(40, 100), /40%<\/span><div class="bar" aria-hidden="true"/);   // said once, not twice
  assert.match(say('bad'), /<svg[^>]*aria-hidden="true"/); assert.equal(say(''), '');
});

test('a late bus on the map is named late, not only red', () => assert.match(readFileSync(new URL('../maps.js', import.meta.url), 'utf8'), /id: 'bus-names'[^\n]*' late'/));
