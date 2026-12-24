// Easy for everyone (0682): reading aloud with a voice on the device only, the advice beside Save, and the words kept with a file.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { wordsLanguage, pickVoice, pieces } from '../read-aloud.js';
import { line, lookAtPdf } from '../easy-check.js';
import { fileList } from '../class-files.js';

const read = p => readFileSync(new URL('../' + p, import.meta.url), 'utf8');
const v = (name, lang, localService, dflt = false) => ({ name, lang, localService, default: dflt });

test('a voice that may send the words away is never used, even when it is the only one', () => {
  assert.equal(pickVoice('es', [v('Google español', 'es-ES', false), v('Samantha', 'en-US', true)]), null);
  assert.equal(pickVoice('en', [{ name: 'Says nothing about itself', lang: 'en-US' }]), null, 'a browser that does not say counts as no');
  assert.equal(pickVoice('en', [v('Google US English', 'en-US', false, true), v('Daniel', 'en-GB', true), v('Samantha', 'en-US', true)]).name, 'Samantha');
  assert.equal(pickVoice('es', [v('Mónica', 'es-ES', true, true), v('Paulina', 'es_MX', true)]).name, 'Paulina', 'the Spanish heard in Texas comes first');
  assert.equal(pickVoice('es', []), null);
});
test('nothing is spoken without a voice that was picked here', () => {
  const s = read('read-aloud.js');
  assert.equal((s.match(/new SpeechSynthesisUtterance\(/g) || []).length, 1);
  assert.match(s, /if \(!v\) \{ missing\.add\([^)]*\)\); continue; \}/);
  assert.match(s, /u\.voice = v;/);
});
test('the language of the words is read from the words', () => {
  assert.equal(wordsLanguage('Lee la página y escribe una oración sobre el cuento.'), 'es');
  assert.equal(wordsLanguage('Read the page and write a sentence about the story.'), 'en');
  assert.equal(wordsLanguage('3/4'), null);
  assert.equal(wordsLanguage(''), null);
});
test('long words are cut where a sentence ends, and none are lost', () => {
  const t = 'One two three. '.repeat(40).trim(), p = pieces(t);
  assert.ok(p.length > 1 && p.every(x => x.length <= 221));
  assert.equal(p.join(' '), t);
  assert.deepEqual(pieces('No end here'), ['No end here']); assert.deepEqual(pieces('  '), []);
});
test('advice escapes the words it is about, and has a press only where one helps', () => {
  const x = { rule: 'picture', file: 'f1', name: '<img>', say: '"<img onerror=x>" has no words', how: 'Say it' };
  assert.ok(!/<img onerror/.test(line(x, 0, false)) && /data-plain/.test(line(x, 0, false)));
  assert.ok(!/data-plain/.test(line({ ...x, rule: 'video' }, 0, false)) && /data-words/.test(line({ ...x, rule: 'video' }, 0, false)));
  assert.ok(/data-fix/.test(line({ rule: 'heading', say: 's', how: 'h' }, 0, true)) && !/data-fix/.test(line({ rule: 'heading', say: 's', how: 'h' }, 0, false)));
  assert.ok(!/<button/.test(line({ rule: 'link_here', say: 's', how: 'h' }, 0, true)), 'only the teacher can name a link');
});
test('the words beside a file are for everyone, and escaped', () => {
  const html = fileList([{ id: 'a', name: 'Map.jpg', ext: 'jpg', bytes: 10, words: 'A <b>map</b> of Texas' }, { id: 'b', name: 'x.pdf', ext: 'pdf', bytes: 10 }]);
  assert.ok(/A &lt;b&gt;map&lt;\/b&gt; of Texas/.test(html)); assert.equal((html.match(/fwords/g) || []).length, 1);
  assert.ok(/<details class="fwords">/.test(fileList([{ id: 'a', name: 'v.mp4', ext: 'mp4', bytes: 1, words: 'w '.repeat(200) }])), 'a whole transcript is folded away');
});
test('advice never stops a save', () => {
  const s = read('easy-check.js');
  assert.ok(!/preventDefault|setCustomValidity|\.primary/.test(s), 'it touches neither the form\'s send nor its button');
  assert.match(s, /You can save without this/);
});
test('looking at a PDF opens it here and says only yes or no', () => {
  const s = read('easy-check.js');
  assert.match(s, /rpc\('note_file_text', \{ p_id: f\.id, p_has_text: has \}\)/);
  assert.equal(typeof lookAtPdf, 'function');
});
