// A redacted copy holds pictures of pages and nothing else (0371): what is built passes, and a file with anything added, anywhere,
// does not. The browser's copies of the shared files are the same as the originals. And what the server checks before a file leaves.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { buildPicturePdf, checkPicturePdf, cleanJpeg, pictureSize } from '../picture-pdf.js';
import { findPersonal, findWords, personalBoxes, REMOVE, GIVEN_NAMES, PLACE_WORDS } from '../pii-find.js';
import * as outbound from '../../supabase/functions/_shared/outbound.js';
import { fileFor, staffFile } from '../../supabase/functions/pir-release/release.js';

const root = new URL('../../', import.meta.url), bytes = p => new Uint8Array(readFileSync(new URL(p, root))), latin = b => Buffer.from(b).toString('latin1');
const released = bytes('app/samples/pir-bus-stop-notes-released.pdf'), original = bytes('app/samples/pir-bus-stop-notes.pdf');
const put = (b, at, s) => { const t = Uint8Array.from(Buffer.from(s, 'latin1')), o = new Uint8Array(b.length + t.length); o.set(b.subarray(0, at)); o.set(t, at); o.set(b.subarray(at), at + t.length); return o; };
const jpegOf = b => { const s = latin(b), from = s.indexOf('/DCTDecode'), at = s.indexOf('stream\n', from) + 7, n = Number(s.slice(from).match(/\/Length (\d+)/)[1]); return b.slice(at, at + n); };

test('the browser uses the same code the server checks with', () => {
  assert.equal(readFileSync(new URL('app/picture-pdf.js', root), 'utf8'), readFileSync(new URL('supabase/functions/_shared/picture-pdf.js', root), 'utf8'));
  assert.deepEqual(REMOVE.map(r => [r[0], String(r[2])]), outbound.REMOVE.map(r => [r[0], String(r[2])]));
  assert.deepEqual([...GIVEN_NAMES], [...outbound.GIVEN_NAMES]); assert.deepEqual([...PLACE_WORDS], [...outbound.PLACE_WORDS]);
});
test('a released copy is only pictures; an ordinary PDF is not', () => {
  assert.deepEqual(checkPicturePdf(released), { ok: true, pages: 1, why: null });
  assert.equal(checkPicturePdf(original).ok, false);
  assert.doesNotMatch(latin(released), /Font|Annot|Metadata|Info|Moreno|5520817/);
  assert.equal(checkPicturePdf(new Uint8Array(0)).ok, false);
});
test('anything added to a copy is found', () => {
  const s = latin(released), end = released.length;
  for (const [at, what] of [[end, 'student Priscilla Moreno'], [end, '\n'], [s.indexOf('2 0 obj'), '% a note\n'], [s.indexOf('/Contents'), '/Annots [9 0 R] '], [s.indexOf('/Pages 2'), '/Metadata 9 0 R '],
    [s.indexOf(' Do Q'), ' Do BT (words) Tj ET /P'], [s.indexOf('\nendstream', s.indexOf('/DCTDecode')), 'words after the picture']]) {
    assert.ok(at >= 0); assert.equal(checkPicturePdf(put(released, at, what)).ok, false, what);
  }
});
test('a picture loses its comments and camera details, and one that has them is refused', () => {
  const j = jpegOf(released), size = pictureSize(j), extra = put(put(j, 2, '\xff\xfe\x00\x0bcomment!!'), 2, '\xff\xe1\x00\x0aExif\0\0ab');
  assert.throws(() => pictureSize(extra), /besides the picture/); assert.throws(() => pictureSize(put(j, j.length, 'tail')), /besides the picture|damaged/);
  assert.deepEqual(cleanJpeg(extra), j); assert.deepEqual(pictureSize(cleanJpeg(extra)), size);
  const pages = [{ jpeg: j, w: 612, h: 792 }, { jpeg: j, w: 792, h: 612.5 }, { jpeg: j, w: 612, h: 792 }], pdf = buildPicturePdf(pages);
  assert.deepEqual(checkPicturePdf(pdf), { ok: true, pages: 3, why: null }); assert.deepEqual(pdf, buildPicturePdf(pages));
  assert.throws(() => buildPicturePdf([{ jpeg: extra, w: 612, h: 792 }])); assert.throws(() => buildPicturePdf([]));
});
test('the phone makes the same bytes from the same pictures, with the same patterns', () => {
  const swift = f => readFileSync(new URL(`ios/Packages/K12StackCore/${f}`, root), 'utf8'), t = swift('Tests/K12StackCoreTests/ReleaseMarkingTests.swift');
  const j = cleanJpeg(new Uint8Array(Buffer.from(t.match(/base64Encoded: "([^"]+)"/)[1], 'base64'))), pdf = buildPicturePdf([{ jpeg: j, w: 612, h: 792 }, { jpeg: j, w: 792, h: 612.5 }]);
  assert.equal(createHash('sha256').update(pdf).digest('hex'), t.match(/"([0-9a-f]{64})"/)[1]);
  const p = swift('Sources/K12StackCore/PersonalDetails.swift'), words = k => p.split(`static let ${k}: Set<String> = words("""`)[1].split('"""')[0].trim().split(/\s+/);
  assert.deepEqual([...p.matchAll(/Rule\(kind: "(\w+)", pattern: (?:##"(.*)"##|nil), anyCase: (true|false)\)/g)].map(m => [m[1], m[2] ?? null, m[3] === 'true']), REMOVE.map(r => [r[0], r[2]?.source ?? null, !!r[2]?.flags.includes('i')]));
  assert.deepEqual(words('given'), [...GIVEN_NAMES]); assert.deepEqual(words('places'), [...PLACE_WORDS]);
});
test('likely personal details are found where they are, and everyday words are not', () => {
  const at = t => findPersonal(t).map(h => [h.kind, t.slice(h.from, h.to)]);
  assert.deepEqual(at('student Jamal Whitaker, student ID 4471902. The parent, Denise Whitaker, called from'), [['name', 'student Jamal Whitaker'], ['id_number', 'student ID 4471902'], ['name', 'Denise Whitaker']]);
  assert.deepEqual(at('(555) 010-0142 and wrote from denise.whitaker@example.com.').map(x => x[0]), ['phone', 'email']);
  assert.deepEqual(at('The price holds for three years at Travis High School.'), []);
  assert.deepEqual(findWords('the STOP')('Move the stop. The stop moved.').map(h => h.from), [5, 15]); assert.deepEqual(findWords(' ')('a b'), []);
});
test('the box around a match covers its words on the page', () => {
  // one line in two pieces, 11-point letters 5.5 wide, on an upright 612 x 792 page
  const item = (str, x, y) => ({ str, transform: [11, 0, 0, 11, x, y], width: str.length * 5.5, height: 11 }), vp = { width: 612, height: 792, transform: [1, 0, 0, -1, 0, 792] };
  const [b, ...rest] = personalBoxes([item('Call Denise', 60, 700), item('Whitaker today', 60 + 11 * 5.5 + 3, 700), item('Nothing here', 60, 680)], vp);
  assert.equal(rest.length, 0); assert.equal(b.words, 'Denise Whitaker');
  const l = b.x * 612, r = l + b.w * 612, t = b.y * 792, m = t + b.h * 792;
  assert.ok(l <= 60 + 5 * 5.5 && l > 60 && r >= 60 + 11 * 5.5 + 3 + 8 * 5.5 && t <= 92 - 9 && m >= 92 + 2, JSON.stringify([l, r, t, m]));
});
test('a file leaves only when the database allows it, it is the approved one, and a redacted one passes again', async () => {
  const sha = b => createHash('sha256').update(b).digest('hex'), id = 'a'.repeat(8) + '-aaaa-4aaa-8aaa-' + 'a'.repeat(12), path = b => `${id}/${id}/${sha(b)}.pdf`;
  const go = (data, load, body = { token: 't', pass: 'p', file: 'f' }) => fileFor({ ask: async () => ({ data }), load: async () => load }, body);
  const ok = { allowed: true, path: path(released), sha256: sha(released), pictures: true, name: 'Notes "x".pdf' };
  assert.deepEqual(await go(ok, released), { status: 200, bytes: released, name: 'Notes _x_.pdf' });
  assert.equal((await go({ allowed: false, reason: 'No.' }, released)).status, 403);
  assert.equal((await go(ok, original)).status, 502, 'other bytes than the approved ones');
  assert.equal((await go({ ...ok, path: path(original), sha256: sha(original) }, original)).status, 502, 'a redacted file that still holds words');
  assert.equal((await go({ ...ok, path: path(original), sha256: sha(original), pictures: false }, original)).status, 200, 'a file released as it is');
  const staff = (data, load, body) => staffFile({ ask: async () => ({ data }), load: async () => load }, body);
  assert.equal((await staff({ ...ok, path: 'sample:pir-bus-stop-notes-released.pdf' }, released, { file: id, which: 'released' })).status, 200);
  assert.equal((await staff(ok, original, { file: id, which: 'released' })).status, 502); assert.equal((await staff(ok, released, { file: id, which: 'everything' })).status, 400);
  assert.equal((await go({ ...ok, path: '../signature-files/x.pdf' }, released)).status, 502); assert.equal((await go(ok, released, { token: 't' })).status, 400);
});
