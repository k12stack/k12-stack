// The Board screens of 0362 to 0364 as the website draws them (app/gov-screens.js), from answers recorded off the demo
// district (gov-desk-fixtures.js): every field and button has a name a screen reader can say, every record opens
// somewhere, nothing is drawn unescaped, and each step builds a call to a function the database has.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { GOV_DESK } from './gov-desk-fixtures.js';
import { draw, withParams } from '../gov-screens.js';
import { stepArgs } from '../gov-steps.js';

const sql = readdirSync(new URL('../../supabase/migrations/', import.meta.url)).map(f => readFileSync(new URL('../../supabase/migrations/' + f, import.meta.url), 'utf8')).join('\n');
const href = (s, r) => withParams('#/x/' + s, { r });
const steps = o => [...(o.actions || []), ...(o.sections || []).flatMap(s => [...(s.actions || []), ...(s.rows || []).flatMap(r => r.actions || [])])];

for (const [name, o] of Object.entries(GOV_DESK)) {
  test(`${name.replace(/[0-9a-f-]{36}/, 'one')} is drawn whole`, () => {
    const { html } = draw(o, { href, again: () => {} });
    assert.match(html, /<h1>[^<]+<\/h1>/);
    for (const s of o.sections || []) for (const r of s.rows || []) assert.ok(html.includes(r.title.replace(/ \((demo|synthetic)\)/g, '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]))), r.title);
    for (const b of html.match(/<button[^>]*>[^]*?<\/button>/g) || []) assert.ok(b.replace(/<[^>]*>/g, '').trim(), b);
    for (const i of html.match(/<(input|select|textarea)\b[^>]*>/g) || []) assert.match(i, /aria-label=|data-tq|data-tcol/, i);
    assert.equal((html.match(/data-step=/g) || []).length, steps(o).length, 'every step has its button');
    assert.doesNotMatch(html, /undefined|\[object Object\]|\bnull\b/);
  });
  test(`${name.replace(/[0-9a-f-]{36}/, 'one')}: its steps can be built`, () => {
    for (const a of steps(o)) {
      assert.match(sql, new RegExp(`function (public\\.)?${a.call}\\(`), a.call);
      assert.ok(['form', 'paper', 'upload', 'erase'].includes(a.kind || 'form'), a.kind);
      for (const f of a.fields) { assert.ok(f.label, f.name); if (f.list) assert.ok((o.lists || {})[f.list], `${a.label}: ${f.list}`); }
      const answers = Object.fromEntries(a.fields.map(f => [f.name, f.value || (f.kind === 'date' ? '2027-01-05' : f.kind === 'datetime' ? '2027-01-05T10:00' : f.kind === 'yesno' ? 'Yes' : ['int', 'number'].includes(f.as) ? '3' : 'words')]));
      assert.ok(stepArgs(a, answers), a.label);
    }
  });
}
test('words from a record are never markup', () => {
  const { html } = draw({ title: '<img src=x>', sections: [{ title: 'A', rows: [{ id: '1', title: '<b>x</b>', facts: [['<i>', '<i>']], actions: [{ id: 'a', label: '<u>', call: 'x', fields: [] }] }] }] }, { href, again: () => {} });
  assert.doesNotMatch(html, /<img|<i>|<u>|<b>x/);
});
