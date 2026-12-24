// Class lists and grades, and how a district's students sign in (0690): the parts that need no page.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { providerButtons } from '../signin.js';
import { SCREENS } from './shared-screen-fixtures.js';

test('a student sees only the ways their district lists, with the district\'s own name on its own service', async () => {
  const html = await providerButtons([{ id: 'own', label: 'Our <b>schools', provider: 'custom:our-schools' }, { id: 'clever', label: 'Clever', provider: 'custom:clever' }, { id: 'azure', label: 'Microsoft', provider: 'azure' }, { id: 'email', label: 'Email', provider: 'email' }]);
  assert.match(html, /data-via="custom:our-schools">Continue with Our &lt;b&gt;schools</);
  assert.match(html, /data-via="custom:clever"/);
  assert.match(html, /disabled data-provider="azure"/, 'Microsoft is listed, but this server has not turned it on');
  assert.doesNotMatch(html, /google|Email|classlink/i);
});

test('with nothing listed every button is as it was', async () => {
  const html = await providerButtons();
  assert.match(html, /class="primary big" type="button" data-provider="google" data-via="google"/);
  assert.equal(html.match(/<button/g).length, 4);
});

test('the teacher\'s page shows what changed since the file and offers the file', () => {
  const s = SCREENS['learning/Class lists and grades#'], text = JSON.stringify(s);
  assert.match(text, /"Changed"/); assert.match(text, /"Not sent"/); assert.match(text, /"kind":"savefile"/);
  assert.match(s.note, /Not connected in this demo/);
});
