// Young children (0692): the badge's square code, the page's words and small decisions, what it may load, and the service that keeps
// what a child makes.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { squares, qrSvg } from '../qr.js';
import { readBack } from './qr-read.mjs';
import { speaker } from '../spanish.js';
import WORDS from '../spanish-words.js';
import STAFF from '../spanish-staff.js';
import { place as wordsPlace, text as wordsText } from '../../scripts/class-words.mjs';
import { SAY, REASONS, reasonIn, first, nextUp, ways, badgeIn, typed, pickTwo, answered, word } from '../class/words.js';
import { add, see, sweep, what, cleanJpeg, cleanPng, sha256Hex } from '../../supabase/functions/picture-files/picture.js';

const src = p => readFileSync(new URL('../../' + p, import.meta.url), 'utf8'), bytes = p => new Uint8Array(readFileSync(new URL('../../' + p, import.meta.url)));
const SQL = src('supabase/migrations/0692_learning_picture_sign_in.sql'), PAGE = src('app/class/class.js');
const CODE = 'K12P' + 'A0000000000000000000000000000001' + 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

test('a badge\'s square code reads back, and its picture says nothing of what it holds', () => {
  for (let i = 0; i < 40; i++) { const c = 'K12P' + Array.from({ length: 32 }, (_, k) => '0123456789ABCDEF'[(i * 7 + k * 11) % 16]).join('') + Array.from({ length: 32 }, (_, k) => 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'[(i * 13 + k * k) % 32]).join(''); assert.equal(readBack(squares(c)), c); }
  assert.throws(() => squares('a name')); assert.throws(() => squares('')); assert.throws(() => squares('A'.repeat(91)));
  const svg = qrSvg(CODE, 'Badge, "Dog"'); assert.ok(!svg.includes(CODE)); assert.match(svg, /aria-label="Badge, &quot;Dog&quot;"/); assert.match(svg, /viewBox="0 0 41 41"/, 'four quiet squares on every side');
  assert.match(src('app/paper.js'), /qrSvg\(b\.code, `Badge, \$\{b\.en\}`\)/);
});
test('only a badge is a badge, whatever a camera or a scanner reads', () => {
  assert.equal(badgeIn(CODE.toLowerCase() + '\r\n'), CODE); assert.equal(badgeIn('012345678905'), null); assert.equal(badgeIn('https://demo.example/' + CODE), null); assert.equal(badgeIn(null), null);
  const line = typed(); let out = null, at = 1000; for (const k of ['Shift', ...CODE]) out = line(k, at += 5) || out; assert.equal(out, null); assert.equal(line('Enter', at + 5), CODE); assert.equal(line('Enter', at + 9), null, 'one time');
  const slow = typed(); slow('K', 0); slow('1', 2000); assert.equal(slow('Enter', 2100), '1', 'letters pressed slowly are not a scanner');
});
test('one thing at a time: what was sent back first, then what is left', () => {
  assert.equal(first([{ done: true }, {}, { again: true }]), 2); assert.equal(first([{ done: true }, {}]), 1); assert.equal(first([{ done: true }]), 0); assert.equal(first([]), 0);
  assert.equal(nextUp([{}, { done: true }, {}], 0), 2); assert.equal(nextUp([{ done: true }, { done: true }], 1), -1);
  assert.deepEqual(ways({}), ['draw']); assert.deepEqual(ways({ photo: true, voice: true }), ['draw', 'photo', 'voice']);
  assert.deepEqual(pickTwo(['a', 'b'], 'c'), ['b', 'c']); assert.deepEqual(pickTwo(['a'], 'a'), []);
  assert.equal(answered([{ id: 'a' }, { id: 'b' }], { a: false }), false); assert.equal(answered([{ id: 'a' }], { a: false }), true);
  assert.equal(word('a'.repeat(96)), 'a'.repeat(96)); assert.equal(word('x'), null); assert.equal(word(null), null);
});
test('every word a child sees or hears is there in English and Spanish', () => {
  for (const [k, v] of Object.entries(SAY)) { assert.equal(v.length, 2, k); assert.ok(v[0] && v[1], k); assert.ok(!/[\u2013\u2014]/.test(v.join('')), k); }
  for (const [, k] of PAGE.matchAll(/\bt\('(\w+)'\)/g)) assert.ok(SAY[k], k);
  // What the ten doors may answer
  const doors = SQL.slice(SQL.indexOf('-- 3. The parts every door uses'), SQL.indexOf('-- 7. What the teacher does')) + SQL.slice(SQL.indexOf('create function _picture_shut'), SQL.indexOf('-- 2. What is kept'));
  const said = new Set([...doors.matchAll(/'((?:[^'\n]|'')*)'/g)].map(m => m[1].replaceAll("''", "'")).filter(s => /^[A-Z][^{}%$]* [^{}%$]*\.$/.test(s) && !/^(Too many wrong|Someone tried|Ten wrong|My voice|UNVERIFIED)/.test(s)));
  assert.ok(said.size >= 20, [...said].join('|')); for (const s of said) assert.ok(REASONS[s], s);
  assert.equal(reasonIn('Time to sign in again.', 'es'), 'Es hora de entrar otra vez.'); assert.equal(reasonIn('Time to sign in again.', 'en'), 'Time to sign in again.');
});
test('the children\'s page loads nothing that holds a sign-in, and calls only its own doors', () => {
  const html = src('app/class/index.html');
  for (const f of ['app/class/class.js', 'app/class/words.js', 'app/plain-media.js']) for (const [, from] of src(f).matchAll(/^(?:import|export)[^;]*from '([^']+)'/gm)) assert.ok(['./words.js', '../plain-media.js'].includes(from), `${f}: ${from}`);
  assert.ok(!/ui\.js|supabase-js|import\(/.test(PAGE + html)); assert.ok(!/authorization|access_token|sb-/i.test(PAGE), 'no call carries a person');
  const asked = new Set([...PAGE.matchAll(/ask\('(\w+)'/g)].map(m => m[1])), made = new Set([...SQL.matchAll(/create function public_picture_(\w+)\(/g)].map(m => m[1])); assert.deepEqual([...asked, 'file'].sort(), [...made].sort(), 'each door is used, and there is no other');
  assert.equal([...PAGE.matchAll(/fetch\(/g)].length, 3, 'the server, and our own made-up files'); assert.ok(!/localStorage\.setItem\([^)]*session/.test(PAGE) && !/sessionStorage/.test(PAGE), 'the child\'s word is never kept');
  assert.equal([...PAGE.matchAll(/getUserMedia\(/g)].length, 2); assert.match(PAGE, /if \(today\.made_up\) return sample\(w, 'photo'/); assert.match(PAGE, /if \(today\.made_up\) return sample\(w, 'voice'/);
  assert.match(PAGE, /localService|pickVoice\(/); assert.ok(!/score|points|streak|rank/i.test(PAGE.replace(/No score comes back/, '')), 'no scores, points or streaks');
  const v = JSON.parse(src('vercel.json')); assert.ok(v.rewrites.some(r => r.source === '/class' && r.destination === '/app/class/index.html'));
  // The camera is for this page alone. Its rule comes after the site's own, and for one name said twice a browser takes the last
  const pp = v.headers.map(h => [h.source, h.headers.find(x => x.key === 'Permissions-Policy')?.value]).filter(x => x[1]); assert.deepEqual(pp.map(x => x[0]), ['/((?!app/lti-launch\\.html).*)', '/class']); assert.match(pp[0][1], /camera=\(\)/); assert.match(pp[1][1], /^camera=\(self\), microphone=\(self\), geolocation=\(\)/);
});
test('the children\'s page asks nobody but the district\'s own server for anything', () => {
  for (const f of ['index.html', 'class.css', 'class.js', 'words.js']) assert.ok(!/(?:https?:)?\/\/(?!www\.w3\.org)[a-z0-9-]+\.[a-z]/i.test(readFileSync(new URL('../class/' + f, import.meta.url), 'utf8').replace(/^\s*\/\/.*$/gm, '')), f);
});

test('the teacher is signed out before a shared device opens the class', () => {
  const o = src('app/class/open.js'); assert.ok(o.indexOf('signOut(') < o.indexOf('k12.class.device')); assert.match(o, /scope: 'local'/); assert.match(o, /getSession\(\)\)\.data\.session\) \{[^}]*bye/);
  assert.match(src('app/shared-screen.js'), /a\.kind === 'picture_open'/);
  // A practice district is made up too, but its teacher has a sign-in of their own: only a visitor to the demo keeps theirs
  assert.ok(!/made_up/.test(o)); assert.match(o, /is_anonymous/);
  const phone = src('ios/K12Stack/App/AppModel.swift'), open = phone.slice(phone.indexOf('func openClassHere('), phone.indexOf('func closeClassHere('));
  assert.ok(open.indexOf('leavePerson()') < open.indexOf('keepClassDevice(word)') && open.indexOf('signOut()') < open.indexOf('keepClassDevice(word)')); assert.match(open, /if await !backend\.isVisitor\(\)/);
});

// ---------- the service that keeps what a child makes ----------
const S = 'a'.repeat(96), W = '11111111-1111-4111-8111-111111111111', O = '22222222-2222-4222-8222-222222222222', b64 = b => Buffer.from(b).toString('base64');
const path = (sha, ext) => `${O}/${W}/work/${W}/${W}/${sha}.${ext}`;
const world = () => { const log = [], kept = {}; return { log, kept, remove: async p => { log.push(['remove', p]); delete kept[p]; return {}; }, ask: async (fn, a) => { log.push([fn, a]); return { data: { allowed: true, stored: false, path: path(a.p_sha256, a.p_ext) } }; }, asOurs: async (fn, a) => { log.push([fn, a]); return { data: { allowed: true, id: 'f1' } }; }, put: async (p, b, type) => { kept[p] = [b, type]; return {}; } }; };
test('a photo keeps the picture and loses where, when and on what it was taken', async () => {
  const real = bytes('app/samples/class-work-number-lines.jpg'), gps = Buffer.from('Exif\0\0GPS 29.6 -95.6'), app1 = Buffer.concat([Buffer.from([0xFF, 0xE1, 0, gps.length + 2]), gps]), com = Buffer.concat([Buffer.from([0xFF, 0xFE, 0, 7]), Buffer.from('Maria')]);
  const tagged = new Uint8Array(Buffer.concat([real.subarray(0, 2), app1, com, real.subarray(2), Buffer.from('more after the end')]));
  const clean = cleanJpeg(tagged); assert.ok(!/GPS|Maria|more after/.test(Buffer.from(clean).toString('latin1'))); assert.deepEqual([...clean.subarray(0, 2)], [0xFF, 0xD8]); assert.deepEqual([...clean.subarray(-2)], [0xFF, 0xD9]);
  assert.equal(cleanJpeg(tagged.subarray(0, 60)), null);
  const w = world(), r = await add(w, { session: S, item: W, kind: 'photo', data: b64(tagged) }); assert.deepEqual(r, { status: 200, body: { allowed: true, id: 'f1' } });
  const [at, [stored, type]] = Object.entries(w.kept)[0]; assert.equal(at, path(await sha256Hex(clean), 'jpg')); assert.equal(type, 'image/jpeg'); assert.deepEqual(stored, clean); assert.deepEqual(w.log.map(l => l[0]), ['public_picture_add', '_picture_file_in']); assert.equal(w.log[0][1].p_seconds, null);
});
test('a drawing keeps only the drawing', () => {
  const real = bytes('app/samples/class-child-drawing.png'), text = Buffer.from('Author\0Maria'), n = Buffer.alloc(4); n.writeUInt32BE(text.length); const chunk = Buffer.concat([n, Buffer.from('tEXt'), text, Buffer.alloc(4)]);
  const clean = cleanPng(new Uint8Array(Buffer.concat([real.subarray(0, 33), chunk, real.subarray(33)]))); assert.deepEqual(clean, real); assert.equal(cleanPng(real.subarray(0, 100)), null);
});
test('the bytes say what a file is, not the page', async () => {
  assert.equal(what(bytes('app/samples/class-child-tune.wav')), 'wav'); assert.equal(what(new TextEncoder().encode('<html><script>alert(1)</script>')), null); assert.equal(what(new Uint8Array(4)), null);
  for (const b of [{ kind: 'photo', data: b64(bytes('app/samples/class-child-drawing.png')) }, { kind: 'drawing', data: b64(new TextEncoder().encode('<svg onload=alert(1)>      ')) }, { kind: 'voice', data: b64(bytes('app/samples/class-child-drawing.png')) }, { kind: 'file', data: '' }, { kind: 'photo', data: '%%%' }, { kind: 'photo' }]) { const w = world(), r = await add(w, { session: S, item: W, ...b }); assert.equal(r.body.allowed, false); assert.equal(w.log.length, 0); assert.deepEqual(w.kept, {}); }
  const w = world(); assert.equal((await add(w, { session: 'x', item: W, kind: 'photo', data: '' })).status, 400); assert.equal((await add(w, { session: S, item: W, kind: 'voice', data: 'A'.repeat(5e6) })).status, 413); assert.equal(w.log.length, 0);
});
test('nothing is stored unless the database gives it a place, and only there', async () => {
  const data = b64(bytes('app/samples/class-child-tune.wav')), voice = { session: S, item: W, kind: 'voice', seconds: 4.4, data };
  const no = { ...world(), ask: async () => ({ data: { allowed: false, over: true, reason: 'Time to sign in again.' } }) }; assert.equal((await add(no, voice)).body.over, true); assert.deepEqual(no.kept, {});
  const odd = { ...world(), ask: async () => ({ data: { allowed: true, stored: false, path: '../../other/file.wav' } }) }; assert.equal((await add(odd, voice)).status, 502); assert.deepEqual(odd.kept, {});
  const w = world(); await add(w, voice); assert.equal(w.log[0][1].p_seconds, 4); assert.equal(w.log[0][1].p_ext, 'wav');
  const again = { ...world(), put: async () => ({ error: { message: 'The resource already exists' } }) }; assert.equal((await add(again, voice)).body.allowed, true, 'the same file twice is one file');
  const late = { ...world(), asOurs: async () => ({ data: { allowed: false, reason: 'Turned in.' } }) }; assert.equal((await add(late, voice)).body.allowed, false); assert.equal(late.log.filter(x => x[0] === 'remove').length, 1, 'refused after it was stored: it goes again');
  const theirs = { ...late, log: [], put: async () => ({ error: { message: 'The resource already exists' } }), remove: () => assert.fail('it was there before') }; theirs.asOurs = async () => ({ data: { allowed: false } }); await add(theirs, voice);
  const broken = { ...world(), put: async () => ({ error: { message: 'disk' } }) }; assert.equal((await add(broken, voice)).status, 502);
});
test('a picture is shown only when the database says so and it is the one it kept', async () => {
  const pic = bytes('app/samples/class-five-apples.png'), sha = await sha256Hex(pic), shared = `${O}/${W}/shared/${sha}.png`;
  const ask = async () => ({ data: { allowed: true, path: shared, sha256: sha, ext: 'png' } }), load = async () => pic;
  assert.deepEqual((await see({ ask, load }, { session: S, file: W })).bytes, pic); assert.equal((await see({ ask, load: async () => pic.slice(1) }, { session: S, file: W })).status, 502);
  assert.equal((await see({ ask: async () => ({ data: { allowed: false, reason: 'no' } }), load }, { session: S, file: W })).body.allowed, false); assert.equal((await see({ ask, load }, { session: S, file: '../x' })).status, 400);
});
test('a recording past its last day is taken from the store, then from the list', async () => {
  const log = [], due = [{ id: 'a', path: path('c'.repeat(64), 'wav') }, { id: 'b', path: `${W}/${W}/work/${W}/${W}/${'d'.repeat(64)}.wav` }], asOurs = async (fn, a) => { log.push(fn + ':' + (a.p_file || a.p_org)); return { data: fn === '_picture_recordings_due' ? due : true }; };
  const r = await sweep({ asOurs, remove: async p => { log.push('remove'); return p ? {} : { error: 1 }; } }, { org: O }); assert.equal(r.body.gone, 1, 'another district\'s file is not touched');
  assert.deepEqual(log, ['_picture_recordings_due:' + O, 'remove', '_picture_recording_gone:a']); assert.equal((await sweep({ asOurs, remove: null }, {})).status, 400);
  const kept = []; await sweep({ asOurs: async (fn) => { kept.push(fn); return { data: due }; }, remove: async () => ({ error: { message: 'x' } }) }, { org: O }); assert.deepEqual(kept, ['_picture_recordings_due'], 'the list keeps what is still stored');
  const index = src('supabase/functions/picture-files/index.ts'); assert.ok(!/fetch\(/.test(index)); assert.match(index, /if \(!kickAllowed\(/); assert.match(src('supabase/config.toml'), /\[functions\.picture-files\]\nverify_jwt = false/);
});
test('counsel is named wherever the law is not known, and no citation is made up', () => {
  assert.ok((SQL.match(/UNVERIFIED — LEGAL REVIEW REQUIRED/g) || []).length >= 6); assert.ok(!/U\.S\.C|C\.F\.R|CFR|COPPA|Educ(?:ation)?\. Code|TEC /.test(SQL));
  assert.match(SQL, /\('lms_picture_sign_in', 'false'\)/); for (const k of [...SQL.matchAll(/^ {2}\('(lms_picture_\w+)'/gm)].map(m => m[1])) if (k !== 'lms_picture_grades') assert.ok(SQL.split(`('${k}', '`).length >= 3, k + ' starts fresh in a new district');
});

test('the iPhone says the same words as the website, from one list', () => {
  assert.equal(readFileSync(wordsPlace, 'utf8'), wordsText, 'run: node scripts/class-words.mjs');
});

test('the teacher\'s page has Spanish for every line the server writes', () => {
  const staff = speaker(WORDS, STAFF), sql = readFileSync(new URL('../../supabase/migrations/0692_learning_picture_sign_in.sql', import.meta.url), 'utf8'), miss = [];
  const say = s => { const o = staff.say(s); return o !== s || s === staff.known(s); };
  // Pieces of a longer line, which are tried whole below
  const pieces = new Set(['Open until %s today.', 'Badge used', '%s of %s in', ', so it isn\'t in the picture view', 'Opened', 'Closes', 'at midnight', '7 days', 'class uses it', 'classes use it', 'try that did not work this week', 'tries that did not work this week', 'counts by campus', 'Allowed', 'No']);
  const from = sql.indexOf('create function learning_picture_sign_in_screen'), body = sql.slice(from, sql.indexOf('\nend $$;', from)).replace(/--[^\n]*/g, '');
  const lines = s => { if (!/^[\[{]/.test(s)) return [s]; const out = []; try { JSON.parse(s, (k, v) => { if (typeof v === 'string' && !/^(kind|style|value)$/.test(k)) out.push(v); return v; }); } catch { /* not a list */ } return out; };
  for (const m of body.matchAll(/'((?:[^']|'')*)'/g)) for (const w of lines(m[1].replaceAll("''", "'"))) { const t = w.trim(); if (/ /.test(t) && /[A-Za-z]{2}/.test(t) && !/^FM/.test(t) && !pieces.has(t) && !say(t)) miss.push(t); }
  for (const t of ['Badge used Dec 24, 9:05 AM', '3 of 6 in', 'Opened 8:05 AM', 'Closes 4:00 PM', 'Closes at midnight', '1 class uses it', '2 classes use it', '6 children', '1 try that did not work this week', 'Open until 4:00 PM today.', '🐶 Dog', 'Dog', '🍎 Apple',
    'Group work, so it isn\'t in the picture view', 'Ava\'s badge', 'A voice recording turned in here was deleted on January 7, 2027, as the district set.']) if (!say(t) || /\b(?:the|in|to|this)\b/.test(staff.say(t))) miss.push(t);
  assert.deepEqual(miss, []);
});
