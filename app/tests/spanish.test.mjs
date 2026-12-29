// The website in Spanish (0683): every word a student or a family reads has Spanish, the phone's list is made from the same
// one, and nobody's own words are changed. What the words mean still has to be read by a person who speaks Spanish natively.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { speaker } from '../spanish.js';
import WORDS from '../spanish-words.js';
import STAFF from '../spanish-staff.js';
import { files, place } from '../../scripts/spanish-words.mjs';
import { able, inWords, offerTranslation } from '../message-translate.js';
import { shown, screenSaid, swiftShown } from './spanish-strings.mjs';
import { FAMILY as HOME, STUDENT } from './shared-screen-fixtures.js';
const CASES = JSON.parse(readFileSync(new URL('./spanish-cases.json', import.meta.url), 'utf8'));
const src = p => readFileSync(new URL('../../' + p, import.meta.url), 'utf8');
const voice = speaker(WORDS), say = s => { const o = voice.say(s); return o === s ? voice.known('@' + s) ?? s : o; };   // "@": a name only a screen reader says

// What a hole in a sentence may be filled with. One of these has to give Spanish all the way through.
const FAMILY_FILL = ['', ' 3', 's', 'es', 'Dec 3, 2026', '3:05 PM', 'Rosa', ' Rosa', 'Grades', '1', '. ', ' is', 's are', 'best', 'questions', 'whole ', 'Google'];
const left = (en, es) => es === en || /\b(?:the|your|you|and|is|are|was|of|not|for|with|to|this|it|in|on)\b/i.test(es.replace(/\b(?:Rosa|Oak)\b/g, ''));
export function covered(s, say, FILL = FAMILY_FILL, same = SAME) {
  const holes = s.split('{}').length - 1; if (!holes) return say(s) !== s || same.has(s);
  if (same.has(s.replaceAll('{}', '{x}'))) return true;
  const fill = holes > 3 ? ['', '3', 'Rosa', ' Rosa'] : FILL, tries = fill.length ** holes;
  for (let i = 0; i < tries; i++) { let n = i; const f = s.replace(/\{\}/g, () => { const x = fill[n % fill.length]; n = Math.floor(n / fill.length); return x; }).replace(/\s+/g, ' ').trim(); if (!left(f, say(f))) return true; }
  return false;
}
const alike = list => new Set(list.split('\n').map(l => l.split('\t')).filter(([a, b]) => a === b).map(([a]) => a));
const SAME = alike(WORDS);
// Pieces of code the finder takes for words
const SKIP = /^(?:sm|danger|WAVEfmt.*|Enter|https:\/\/|you@example\.com|PIR-.*|Español|Cedar Springs Youth Soccer|Smalltown ISD|\{\} in \{\})$/;

// Vendors' pages (portal-bids.js, portal-contractor.js) are in English, and docs/work-orders/2026-12-24-accessible-and-spanish.md says so
const FAMILY = ['app/portal.js', 'app/portal-family.js', 'app/student-class.js', 'app/quiz-view.js', 'app/class-files.js', 'app/family-bus.js', 'app/family-forms.js', 'app/family-items.js',
  'app/family-transfers.js', 'app/form-fill.js', 'app/shared-screen.js', 'app/screen-forms.js', 'app/read-aloud.js', 'app/signin.js', 'app/portal-records.js', 'app/start.js', 'app/settings.js', 'app/gov-screens.js'];
test('every word students and families read on the website has Spanish', () => {
  const miss = FAMILY.flatMap(f => shown(f, { skip: s => SKIP.test(s) }).filter(s => !covered(s, say)).map(s => `${f}: ${s}`));
  assert.deepEqual(miss, []);
});

// A teacher's classes, with the staff list on top. The other stacks' working screens are still in English.
const CLASSROOM = ['app/pages/classroom.js', 'app/pages/quizzes.js', 'app/pages/learning.js', 'app/class-steps.js', 'app/easy-check.js', 'app/pages/easy-for-everyone.js', 'app/voice-note.js', 'app/work-ink.js', 'app/class-copies.js', 'app/class-change.js', 'app/class-weights.js'];
test('every word a teacher reads in their classes on the website has Spanish', () => {
  const staff = speaker(WORDS, STAFF), toStaff = s => { const o = staff.say(s); return o === s ? staff.known('@' + s) ?? s : o; };
  const fill = [...FAMILY_FILL, 'Reading', '2 students', '1 assignment', '3'], same = alike(WORDS + STAFF), piece = /^(?:ai|draft\)|right\)|% off, late|gbout|Listen, \{\}|TEC §28\.022\(c\))$/;
  const miss = CLASSROOM.flatMap(f => shown(f, { skip: s => SKIP.test(s) || piece.test(s) }).filter(s => !covered(s, toStaff, fill, same)).map(s => `${f}: ${s}`));
  assert.deepEqual(miss, []);
  assert.equal(staff.say('Campus'), 'Plantel'); assert.equal(voice.say('Campus'), 'Escuela');
});

// The words the server writes for a described screen: every string in the newest copy of the functions that make them
const SCREEN_FN = /create (?:or replace )?function (?:public\.)?(_fs_\w+|_step_waits|family_screen|student_screen|family_app|student_app|_gov_portal_grievances|_gov_portal_policies)\b[\s\S]*?\bas (\$\w*\$)([\s\S]*?)\2/gi;
test('every word the server writes on a family or student screen has Spanish', () => {
  const dir = new URL('../../supabase/migrations/', import.meta.url), body = {};
  for (const f of readdirSync(dir).sort()) { const sql = readFileSync(new URL(f, dir), 'utf8'); if (/_fs_|family_screen|_gov_portal_/.test(sql)) for (const m of sql.matchAll(SCREEN_FN)) body[m[1]] = m[3]; }
  assert.ok(Object.keys(body).length >= 20, Object.keys(body).join(" "));
  const words = s => /^[\[{]/.test(s) ? (() => { try { const out = []; JSON.parse(s, (k, v) => { if (typeof v === 'string' && !/^(arg|as|style|screen|kind|name|call|id|value|p_\w+)$/.test(k)) out.push(v); return v; }); return out; } catch { return []; } })() : [s];
  const miss = [];
  for (const [fn, sql] of Object.entries(body)) for (const m of sql.replace(/--[^\n]*/g, '').matchAll(/'((?:[^']|'')*)'/g)) for (const w of words(m[1].replaceAll("''", "'"))) {
    if (!/^[A-Z"%][^{}]*[a-z]|[a-z]{2,} [a-z]{2,}/.test(w) || /^FM|^[a-z_., ()>:*]+$/.test(w) && !/ (?:minutes|waiting|of|is) /.test(` ${w} `) || /[_\\^]|\bselect\b/.test(w)) continue;
    const said = w.trim().replace(/%%/g, '%').replace(/%s/g, '{}'), tail = /[ :"]$/.test(w) ? [said + ' {}', said + '{}', said + '{}"'] : /^ /.test(w) ? ['{} ' + said] : [];
    if (![said, ...tail].some(x => covered(x, say))) miss.push(`${fn}: ${w}`);
  }
  assert.deepEqual(miss, []);
});

test('the demo\'s own family and student screens leave no word of the app in English', () => {
  const miss = new Set(), keys = new Set(['label', 'empty', 'footer', 'prompt', 'submit', 'done', 'link_label', 'intro', 'status']);
  const walk = (j, k) => { if (typeof j === 'string') { if (keys.has(k) && /[A-Za-z]{3}/.test(j) && say(j) === j && !SAME.has(j)) miss.add(j); return; } if (Array.isArray(j)) { if (k !== 'options') j.forEach(x => walk(x, k)); } else if (j && typeof j === 'object') for (const [a, b] of Object.entries(j)) if (a !== 'args') walk(b, a); };
  for (const [name, screen] of [...Object.entries(HOME.screens), ...Object.entries(STUDENT.screens)]) if (!/\/Forms$/.test(name)) walk(screen, '');   // a form's questions are the school's own words
  assert.deepEqual([...miss].filter(w => !/^Demo rules/.test(w)), []);
  const s = screenSaid(Object.values(HOME.screens)[0], say); assert.equal(s.sections[0].rows?.[0]?.open?.screen, Object.values(HOME.screens)[0].sections[0].rows?.[0]?.open?.screen, 'where a row leads stays as the server named it');
});

test('dates, numbers and what a person wrote', () => {
  for (const [en, es] of CASES.say) assert.equal(voice.say(en), es, en);
  for (const s of CASES.kept) assert.equal(voice.say(s), s, s);
});

// ---------- the phone ----------
const PHONE = JSON.parse(src('ios/K12Stack/Resources/Localizable.xcstrings')).strings;
const phoneSays = k => PHONE[k]?.localizations?.es?.stringUnit?.value;
test('the phone has the same words: its copy is fresh, and the lines both have are said the same way', () => {
  for (const [name, text] of Object.entries(files)) assert.equal(readFileSync(place(name), 'utf8'), text, 'run: node scripts/spanish-words.mjs');
  // The same English for two different things: a check that pays and "Check this", a day that is closed and a request
  const apart = new Set(['Check', 'Closed', 'Cancelled', 'Campus', 'Taken back', 'About', 'Why, if you want to say']);
  for (const [en, es] of WORDS.split('\n').map(l => l.split('\t'))) if (es && !apart.has(en) && phoneSays(en)) assert.equal(phoneSays(en), es, en);
});
test('every word written into a student\'s or a family\'s screen on the phone has Spanish', () => {
  const have = new Set(Object.keys(PHONE).filter(phoneSays).map(k => k.replace(/%(?:\d\$)?(?:@|lld)/g, '{}').replace(/%%/g, '%'))), miss = [];
  const view = f => src(`ios/K12Stack/Views/${f}.swift`), part = (f, ...names) => names.map(n => { const s = view(f), i = s.search(new RegExp(`struct ${n}\\b`)); assert.ok(i > 0, n); return s.slice(i, s.indexOf('\n}\n', i)); }).join('\n');
  const screens = { FamilyViews: view('FamilyViews'), StudentWorkViews: view('StudentWorkViews'), AloudViews: view('AloudViews'), MessageTranslateViews: view('MessageTranslateViews'), PortalViews: view('PortalViews'),
    QuizzesViews: part('QuizzesViews', 'QZAnswer', 'QZMarked'), ClassroomViews: part('ClassroomViews', 'CLFiles', 'CLGather'), UploadViews: part('UploadViews', 'DocumentPickerSection'),
    EverydayGradingViews: part('EverydayGradingViews', 'CLListen', 'FamilyMarkedWorkView'), ClassCopiesViews: part('ClassCopiesViews', 'StudentCopySection'), PlanningFederalViews: part('PlanningFederalViews', 'RecordFilesSection'), GovernanceScreensViews: part('GovernanceScreensViews', 'GovernanceScreenView', 'GovernanceRecordView') };
  for (const [f, code] of Object.entries(screens)) for (const w of swiftShown(code)) if (/[A-Za-z]{2} |[A-Za-z]{2}$/.test(w) && !/^[a-z0-9.]+$|^https|[\n;]/.test(w) && !have.has(w)) miss.push(`${f}: ${w}`);
  assert.deepEqual(miss, []);
});

// ---------- a message in the other language, on the website ----------
test('a message is translated only inside a browser that can, and what was sent stays above', async () => {
  const T = { availability: async () => 'available', create: async o => ({ translate: async s => `[${o.targetLanguage}] ${s}`, destroy() {} }) };
  assert.equal(await able('en', 'es', T), true); assert.equal(await able('en', 'es', undefined), false); assert.equal(await able('en', 'en', T), false); assert.equal(await able('fr', 'en', T), false);
  assert.equal(await able('en', 'es', { availability: async () => 'unavailable' }), false);
  assert.equal(await inWords('One\n\nTwo', 'en', 'es', T), '[es] One\n\n[es] Two');
  await assert.rejects(inWords('One', 'en', 'es', { create: async () => ({ translate: async () => '' }) }));
  const code = src('app/message-translate.js'); assert.ok(!/fetch\(|rpc|supabase|https?:/.test(code), 'nothing is sent anywhere');
  assert.equal(typeof offerTranslation, 'function'); assert.match(src('app/shared-screen.js'), /r\.translate\?\.web \?/, 'only when the server says the district turned it on');
});
test('Spanish is loaded only for someone who picked it, and a list never holds a line twice', () => {
  const brand = src('app/brand.js'); assert.match(brand, /if \(spanishOn\(\)\) import\('\.\/spanish\.js'\)/); assert.ok(!/^import/m.test(brand), 'brand.js brings nothing with it');
  for (const [name, list] of [['families', WORDS], ['staff', STAFF]]) { const seen = new Set(); for (const l of list.split('\n')) { if (!l || l[0] === '#') continue; const [en, es, more] = l.split('\t'); assert.ok(en && es && more === undefined, `${name}: ${l}`); assert.ok(!seen.has(en), `${name} twice: ${en}`); seen.add(en); assert.ok(!/[\u2013\u2014]/.test(es), `no dash: ${es}`); assert.ok([...es.matchAll(/\{(\w+)\}/g)].every(m => en.includes(m[0]) || en.includes(`{x${m[1].slice(1)}}`)), `a hole of its own: ${es}`); } }
});
