// A course from another system: the zip, the outline, pages, links, discussions, assignments, quizzes and banks, and what
// can't come across (app/course-import.js, 0403). Every course here is made up in this file.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { deflateRawSync } from 'node:zlib';
import { register } from 'node:module';

// The screen's helpers aren't needed to read a file
register('data:text/javascript,' + encodeURIComponent(`export async function resolve(s, c, n) { return /\\/(ui|class-files|class-style)\\.js$/.test(s) ? { url: 'data:text/javascript,' + encodeURIComponent('export const esc=String, rpc=null, toast=null, storeFile=null, size=n=>n+" bytes";'), shortCircuit: true } : n(s, c); }`));
const { openCartridge, readCourse, readItem, xml, tally } = await import('../course-import.js');

const enc = s => typeof s === 'string' ? new TextEncoder().encode(s) : s;
function zip(parts, { locked = false, lie = {}, store = [] } = {}) {
  const out = [], dir = []; let at = 0;
  const w = (...v) => { const b = Buffer.alloc(v.reduce((n, [s]) => n + s, 0)); let i = 0; for (const [s, x] of v) { b.writeUIntLE(x, i, s); i += s; } return b; };
  for (const [name, body] of Object.entries(parts)) {
    const raw = Buffer.from(enc(body)), flat = store.includes(name), z = flat ? raw : deflateRawSync(raw), n = Buffer.from(name), size = lie[name] ?? raw.length;
    const head = [[2, 20], [2, locked ? 1 : 0], [2, flat ? 0 : 8], [4, 0], [4, 0], [4, z.length], [4, size], [2, n.length], [2, 0]];
    out.push(w([4, 0x04034b50], ...head), n, z); dir.push(Buffer.concat([w([4, 0x02014b50], [2, 20], ...head, [2, 0], [2, 0], [2, 0], [4, 0], [4, at]), n])); at += 30 + n.length + z.length;
  }
  const d = Buffer.concat(dir); return new Blob([...out, d, w([4, 0x06054b50], [2, 0], [2, 0], [2, dir.length], [2, dir.length], [4, d.length], [4, at], [2, 0])]);
}
// Stands in for the browser's reader: links and pictures asked about, tags dropped
const marks = (html, on) => { let h = html; h = h.replace(/<img[^>]*src="([^"]*)"[^>]*>/g, (m, u) => { on('picture', u, ''); return ''; }).replace(/<a[^>]*href="([^"]*)"[^>]*>(.*?)<\/a>/g, (m, u, t) => { const k = on('link', u, t); return k ? `[${t}](${k})` : t; }); return h.replace(/<[^>]+>/g, ' ').replace(/\s+/g, ' ').trim(); };
const field = (k, v) => `<qtimetadatafield><fieldlabel>${k}</fieldlabel><fieldentry>${v}</fieldentry></qtimetadatafield>`;
const item = (id, kind, inner, res, points = 1) => `<item ident="${id}" title="${id}"><itemmetadata><qtimetadata>${field('cc_profile', kind)}${field('cc_weighting', points)}</qtimetadata></itemmetadata><presentation>${inner}</presentation><resprocessing><outcomes><decvar/></outcomes>${res}</resprocessing></item>`;
const mat = t => `<material><mattext texttype="text/html">${t}</mattext></material>`;
const lid = (card, ...c) => `<response_lid ident="r1" rcardinality="${card}"><render_choice>${c.map(([i, t]) => `<response_label ident="${i}">${mat(t)}</response_label>`).join('')}</render_choice></response_lid>`;
const pay = inner => `<respcondition continue="No"><conditionvar>${inner}</conditionvar><setvar varname="SCORE" action="Set">100</setvar></respcondition>`;
const eq = v => `<varequal respident="r1">${v}</varequal>`;
const quiz = (title, items, box = 'assessment') => `<?xml version="1.0"?><!DOCTYPE questestinterop SYSTEM "ims_qtiasiv1p2.dtd"><questestinterop xmlns="http://www.imsglobal.org/xsd/ims_qtiasiv1p2"><${box} ident="a" title="${title}"><qtimetadata>${field('qmd_timelimit', '30')}${field('cc_maxattempts', '2')}</qtimetadata><section ident="root">${items.join('')}</section></${box}></questestinterop>`;
const QS = [
  item('one', 'cc.multiple_choice.v0p1', mat('&lt;p&gt;Which is &lt;b&gt;half&lt;/b&gt;?&lt;/p&gt;') + lid('Single', ['x', '1/3'], ['y', '1/2']), pay(eq('y')), 2),
  item('many', 'cc.multiple_response.v0p1', mat('Even?') + lid('Multiple', ['a', '2'], ['b', '3'], ['c', '4']), pay(`<and>${eq('a')}${eq('c')}<not>${eq('b')}</not></and>`)),
  item('tf', 'cc.true_false.v0p1', mat('The sky is green.') + lid('Single', ['t', 'True'], ['f', 'False']), pay(eq('f'))),
  item('fib', 'cc.fib.v0p1', mat('Water freezes at ___ F') + '<response_str ident="r1"><render_fib/></response_str>', pay(eq('32') + eq('32 degrees'))),
  item('essay', 'cc.essay.v0p1', mat('Why?') + '<response_str ident="r1"><render_fib/></response_str>', '<respcondition><conditionvar><other/></conditionvar></respcondition>'),
  item('match', 'matching_question', mat('Match') + lid('Single', ['a', '2'], ['b', '3']) + lid('Single', ['a', '2'], ['b', '3']), pay(eq('a')))];
const R = (id, type, href, more = '') => `<resource identifier="${id}" type="${type}"${href ? ` href="${href}"` : ''}><file href="${href}"/>${more}</resource>`;
const it = (t, ref, inner = '') => `<item identifier="i${Math.abs([...t].reduce((n, c) => n * 31 + c.charCodeAt(0) | 0, 7))}"${ref ? ` identifierref="${ref}"` : ''}><title>${t}</title>${inner}</item>`;
const COURSE = {
  'imsmanifest.xml': `<?xml version="1.0" encoding="UTF-8"?><manifest identifier="m" xmlns="http://www.imsglobal.org/xsd/imsccv1p3/imscp_v1p1" xmlns:lomimscc="x"><metadata><schema>IMS Common Cartridge</schema><lomimscc:lom><lomimscc:general><lomimscc:title><lomimscc:string>Grade 3 &amp; math</lomimscc:string></lomimscc:title></lomimscc:general></lomimscc:lom></metadata>
    <organizations><organization identifier="o" structure="rooted-hierarchy"><item identifier="root">${it('Welcome', 'p1')}${it('Unit 1: Fractions', '', it('Read this', 'p2') + it('Worksheet', 'f1') + it('Practice', '', it('A video', 'l1') + it('Talk about it', 'd1')) + it('Show your work', 'a1') + it('Quiz 1', 'q1') + it('A game', 'lti') + it('Old thing', 's1'))}</item></organization></organizations>
    <resources>${R('p1', 'webcontent', 'pages/welcome.html')}${R('p2', 'webcontent', 'pages/read me.html')}${R('f1', 'webcontent', 'files/sheet.pdf')}${R('l1', 'imswl_xmlv1p3', 'l1.xml')}${R('d1', 'imsdt_xmlv1p3', 'd1.xml')}${R('a1', 'assignment_xmlv1p0', 'a1.xml')}${R('q1', 'imsqti_xmlv1p2/imscc_xmlv1p3/assessment', 'q1/a.xml')}${R('b1', 'imsqti_xmlv1p2/imscc_xmlv1p3/question-bank', 'b1.xml')}${R('lti', 'imsbasiclti_xmlv1p3', 'lti.xml')}${R('s1', 'webcontent', 'files/old.swf')}</resources></manifest>`,
  'pages/welcome.html': '<html><body><p>Hello <a href="http://school.example/x">site</a></p><script>alert(1)</script></body></html>',
  'pages/read me.html': '<p>Look <img src="../files/pic.png"> and <a href="$IMS-CC-FILEBASE$/files/sheet.pdf">the sheet</a> and <a href="../../etc/passwd">no</a><a href="javascript:alert(1)">no</a></p>',
  'files/pic.png': 'PNGDATA', 'files/sheet.pdf': '%PDF-1.4 x', 'files/old.swf': 'FWS',
  'l1.xml': '<webLink xmlns="x"><title>Video</title><url href="http://video.example/1"/></webLink>', 'd1.xml': '<topic><title>T</title><text texttype="text/html">&lt;p&gt;What did you notice?&lt;/p&gt;</text></topic>',
  'a1.xml': '<assignment identifier="z"><title>Show</title><text texttype="text/html">&lt;p&gt;Do four&lt;/p&gt;</text><attachments><attachment href="files/sheet.pdf" role="All"/></attachments><gradable points_possible="20.0">true</gradable></assignment>',
  'q1/a.xml': quiz('Fractions', QS), 'b1.xml': quiz('Bank', QS.slice(0, 2), 'objectbank'), 'lti.xml': '<cartridge_basiclti_link/>' };

test('a course comes across as units, pages, work, quizzes and banks', async () => {
  const z = await openCartridge(zip(COURSE, { store: ['files/pic.png'] })), c = await readCourse(z, marks);
  assert.equal(c.title, 'Grade 3 & math');
  assert.deepEqual(c.units.map(u => u.title), [null, 'Unit 1: Fractions']);
  const [top, unit] = c.units;
  assert.equal(top.items[0].title, 'Welcome'); assert.match(top.items[0].body, /\[site\]\(https:\/\/school\.example\/x\)/);
  assert.deepEqual(unit.items.map(i => i.kind), ['page', 'page', 'heading', 'page', 'work', 'work', 'quiz']);
  assert.deepEqual(unit.items[0].files, ['files/pic.png', 'files/sheet.pdf'], 'a page keeps its pictures and files');
  assert.doesNotMatch(unit.items[0].body, /passwd|javascript/, 'an address out of the folder, or a script, is dropped');
  assert.deepEqual(unit.items[1].files, ['files/sheet.pdf']);
  assert.deepEqual(unit.items[3].links, [{ url: 'https://video.example/1', label: 'A video' }]);
  assert.equal(unit.items[4].was, 'discussion'); assert.match(unit.items[4].body, /What did you notice/);
  assert.equal(unit.items[5].points, '20'); assert.deepEqual(unit.items[5].files, ['files/sheet.pdf']);
  assert.equal(unit.items[6].minutes, '30'); assert.equal(unit.items[6].attempts, '2');
  assert.equal(c.banks[0].questions.length, 2, 'a bank the outline doesn\'t name still comes');
  assert.deepEqual(tally(c), { page: 4, work: 2, quiz: 1, heading: 1, questions: 5, units: 1, banks: 1, bankQuestions: 2, files: 2 });
  assert.deepEqual(c.left.map(l => l.what).sort(), ['Files of a kind a class page can\'t hold', 'Outside tools', 'Quiz questions'], 'and what can\'t come is named');
  assert.match(c.left.find(l => l.what === 'Quiz questions').names[0], /match/);
});

test('each kind of question keeps its key', async () => {
  const q = xml(enc(quiz('x', QS))), items = []; (function f(e) { for (const k of e.k) if (typeof k === 'object') { if (k.n === 'item') items.push(k); else f(k); } })(q);
  const say = h => ({ body: h.replace(/<[^>]+>/g, '').trim(), files: [] }), got = items.map(i => readItem(i, say));
  assert.deepEqual([got[0].kind, got[0].prompt, got[0].answer, got[0].points, got[0].choices[1].text], ['choice', 'Which is half?', 'c2', 2, '1/2']);
  assert.deepEqual([got[1].kind, got[1].answer], ['multi', ['c1', 'c3']], 'a choice inside "not" is wrong');
  assert.deepEqual([got[2].kind, got[2].answer], ['true_false', false]);
  assert.deepEqual([got[3].kind, got[3].answer], ['blank', [['32', '32 degrees']]]);
  assert.equal(got[4].kind, 'essay'); assert.match(got[5].skip, /doesn't come across/);
});

test('a file that isn\'t a course, or is out to harm, is turned away', async () => {
  await assert.rejects(openCartridge(new Blob(['hello there, this is not a zip file at all'])), /isn't a course export/);
  await assert.rejects(openCartridge(zip(COURSE, { locked: true })), /password/);
  await assert.rejects(readCourse(await openCartridge(zip({ 'a.txt': 'x' })), marks), /no list of what is in the course/);
  await assert.rejects(readCourse(await openCartridge(zip(COURSE, { lie: { 'imsmanifest.xml': 200 } })), marks), /could not be read/, 'a part never unpacks past what it declared');
  await assert.rejects(readCourse(await openCartridge(zip(COURSE, { lie: { 'imsmanifest.xml': 900 * 1024 * 1024 } })), marks), /too large to read/);
  const bomb = xml(enc('<!DOCTYPE a [<!ENTITY x "ha"><!ENTITY y "&x;&x;">]><a>&y;</a>')); assert.equal(bomb.k[0].t, '&y;', 'entities a file defines are never expanded');
  const z = await openCartridge(zip({ '../up.html': 'x', 'ok.html': 'y' })); assert.deepEqual(z.names, ['ok.html']);
});
