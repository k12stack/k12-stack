// The parts of everyday grading that need no page (app/work-ink.js, app/voice-note.js): the pen's lines and the sound file.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

// Both files draw with the app's own helpers, which need a browser; the sums in them don't
const read = f => readFileSync(new URL('../' + f, import.meta.url), 'utf8');
// Their parts with no screen are in plain-media.js, which the young children's page shares (0692)
const load = async f => import('data:text/javascript,' + encodeURIComponent(read('plain-media.js').replace(/^export /gm, '') + read(f).replace(/^import .*$/gm, '')));
const ink = await load('work-ink.js'), voice = await load('voice-note.js');

test('a line keeps its shape with fewer points', () => {
  assert.deepEqual(ink.thin([[0, 0.5], [0.0005, 0.5], [0.5, 0.5], [0.501, 0.5], [1, 0.5]]), [[0, 0.5], [0.5, 0.5], [1, 0.5]]);
  assert.deepEqual(ink.pairs([0.1, 0.2, 0.3, 0.4]), [[0.1, 0.2], [0.3, 0.4]]);
});
test('the eraser takes out a line it touches, also between two of its points, and leaves the rest', () => {
  const a = { t: 'pen', c: 'red', w: 0.005, p: [0, 0.5, 1, 0.5] }, b = { t: 'pen', c: 'red', w: 0.005, p: [0, 0.9, 1, 0.9] };
  assert.deepEqual(ink.rubOut([a, b], [0.75, 0.51]), [b]);
  assert.deepEqual(ink.rubOut([a, b], [0.75, 0.7]), [a, b]);
  assert.deepEqual(ink.rubOut([{ ...a, p: [0.3, 0.3] }], [0.3, 0.3]), [], 'a dot can be rubbed out');
});
test('each page finds its own drawing', () => {
  const marks = [{ file: 'f', page: 1, strokes: [1] }, { file: 'f', page: 2, strokes: [2] }];
  assert.deepEqual([ink.inkOf(marks, 'f', 2), ink.inkOf(marks, 'g', 1), ink.inkOf(null, 'f', 1)], [[2], [], []]);
});
test('the phone draws the website\'s six colors', () => {
  const swift = readFileSync(new URL('../../ios/Packages/K12StackCore/Sources/K12StackCore/EverydayGrading.swift', import.meta.url), 'utf8');
  assert.deepEqual([...swift.match(/colors = \[(.*?)\]/)[1].matchAll(/"(\w+)"/g)].map(m => m[1]), Object.keys(ink.COLORS));
});
test('a recording is a plain WAV file at a rate every phone plays', () => {
  const out = voice.resample(new Float32Array(48000).fill(0.5), 48000), file = new DataView(voice.wav(out)), word = o => String.fromCharCode(...[0, 1, 2, 3].map(i => file.getUint8(o + i)));
  assert.equal(out.length, 16000);
  assert.deepEqual([word(0), word(8), word(36)], ['RIFF', 'WAVE', 'data']);
  assert.deepEqual([file.getUint32(24, true), file.getUint16(22, true), file.getUint16(34, true), file.getUint32(40, true)], [16000, 1, 16, 32000]);
  assert.equal(file.getInt16(44, true), Math.trunc(0.5 * 0x7fff));
  assert.ok(44 + voice.MOST * voice.RATE * 2 < 8 * 1048576, 'three minutes fit in what the server takes');
  assert.equal(voice.clock(65.4), '1:05');
});
test('the demo never records a visitor', () => {
  const src = read('voice-note.js');
  assert.ok(src.indexOf('if (visitor)') < src.indexOf('getUserMedia') && src.indexOf('if (visitor)') > 0);
  assert.match(readFileSync(new URL('../../ios/K12Stack/Views/EverydayGradingViews.swift', import.meta.url), 'utf8'), /else if visitor \{\s*Button \{ Task \{ await sample\(\) \} \}/);
});
