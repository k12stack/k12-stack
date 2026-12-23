// Guides, tickets, the directory and links (app/staff-help.js, 0358 and 0359): what can be checked without a browser.
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { steps, thread } from '../staff-help.js';

test('a guide\'s plain text becomes lists and lines, and nothing in it is read as a page', () => {
  assert.equal(steps('1. Open it.\n2) Press Go.\n\nStill stuck?\n- Ask'), '<ol><li>Open it.</li><li>Press Go.</li></ol><p>Still stuck?</p><ul><li>Ask</li></ul>');
  assert.equal(steps('1. <img src=x onerror=alert(1)>'), '<ol><li>&lt;img src=x onerror=alert(1)&gt;</li></ol>');
  assert.equal(steps(null), '');
});

test('a reply is shown as it was written', () => {
  const html = thread([{ who: 'Dana Reyes (synthetic)', body: '<b>Yes</b>\nfrom room 4', at: '2026-12-22T15:00:00Z' }]);
  assert.match(html, /<b>Dana Reyes<\/b>/); assert.match(html, /&lt;b&gt;Yes&lt;\/b&gt;\nfrom room 4/);
  assert.match(thread([]), /No replies yet/);
});

test('a link to another system is https, opens on its own, and is sent nothing', () => {
  for (const f of ['app/staff-help.js', 'app/me/me.js']) {
    const text = readFileSync(new URL('../../' + f, import.meta.url), 'utf8');
    for (const m of text.matchAll(/target="_blank" rel="([^"]+)"/g)) if (!/github\.com/.test(text.slice(m.index - 120, m.index))) assert.equal(m[1], 'noopener noreferrer', f);
    assert.match(text, /\^https:\\\/\\\//, `${f} checks the address again before it is shown`);
  }
});
