// Brings in a course from a Common Cartridge file (the export Schoology, Canvas, Moodle and Blackboard have in common;
// versions 1.0 to 1.3, with QTI 1.2 quizzes). The file is read on this computer. The person sees what came out and what
// can't, and only then is anything saved, all of it as drafts, and all of it can be undone (0403).
//
// The file came from somewhere else, so nothing in it is trusted: it is unpacked within fixed limits, its XML and HTML are
// read as data, a page becomes plain marked text (rich-text.js), and no address in it is opened.
import { esc, rpc, toast } from './ui.js';
import { toMarks } from './rich-text.js';
import { storeFile, size } from './class-files.js';

const MOST_ENTRIES = 40000, MOST_XML = 30 * 1048576, MOST_FILE = 50 * 1048576;
const KINDS = ['pdf', 'png', 'jpg', 'jpeg', 'heic', 'webp', 'gif', 'docx', 'xlsx', 'pptx', 'doc', 'xls', 'ppt', 'odt', 'ods', 'odp', 'rtf', 'txt', 'csv', 'm4a', 'mp3', 'wav', 'mp4', 'mov', 'webm'];
const DAMAGED = 'That file could not be read. Export the course again and choose the new file.';
const stop = m => { throw new Error(m); };
const list = v => Array.isArray(v) ? v : [];
const n1 = (n, one, many = one + 's') => `${n} ${n === 1 ? one : many}`;

// ---------------------------------------------------------------- the zip, read a piece at a time (an export can be gigabytes)
/** file: a File or Blob. Answers { names, size(name), bytes(name, most) }. */
export async function openCartridge(file) {
  const get = async (from, to) => { const b = await file.slice(from, to).arrayBuffer(); return new DataView(b); };
  const tail = await get(Math.max(0, file.size - 65557), file.size); let e = tail.byteLength - 22;
  while (e >= 0 && tail.getUint32(e, true) !== 0x06054b50) e--;
  if (e < 0) stop('That isn\'t a course export. Choose the .imscc or .zip file your old system made.');
  let count = tail.getUint16(e + 10, true), bytes = tail.getUint32(e + 12, true), at = tail.getUint32(e + 16, true);
  if (count === 0xFFFF || at === 0xFFFFFFFF) {                       // a very large zip keeps its real numbers in a second record
    if (e < 20 || tail.getUint32(e - 20, true) !== 0x07064b50) stop(DAMAGED);
    const z = await get(Number(tail.getBigUint64(e - 12, true)), Number(tail.getBigUint64(e - 12, true)) + 56);
    if (z.byteLength < 56 || z.getUint32(0, true) !== 0x06064b50) stop(DAMAGED);
    count = Number(z.getBigUint64(32, true)); bytes = Number(z.getBigUint64(40, true)); at = Number(z.getBigUint64(48, true));
  }
  if (!count) stop(DAMAGED); if (count > MOST_ENTRIES || bytes > 64 * 1048576) stop('That course has more files than K12 Stack brings in at once. Export it in parts.');
  const dir = await get(at, at + bytes), parts = new Map(); let i = 0;
  for (let n = 0; n < count; n++) {
    if (i + 46 > dir.byteLength || dir.getUint32(i, true) !== 0x02014b50) stop(DAMAGED);
    if (dir.getUint16(i + 8, true) & 1) stop('That file has a password. Export the course again without one.');
    const nl = dir.getUint16(i + 28, true), xl = dir.getUint16(i + 30, true), cl = dir.getUint16(i + 32, true); if (i + 46 + nl + xl + cl > dir.byteLength) stop(DAMAGED);
    const p = { how: dir.getUint16(i + 10, true), packed: dir.getUint32(i + 20, true), size: dir.getUint32(i + 24, true), at: dir.getUint32(i + 42, true) };
    for (let x = i + 46 + nl, end = x + xl; x + 4 <= end;) { const id = dir.getUint16(x, true), len = dir.getUint16(x + 2, true); let y = x + 4;
      if (id === 1) for (const k of ['size', 'packed', 'at']) if (p[k] === 0xFFFFFFFF && y + 8 <= end) { p[k] = Number(dir.getBigUint64(y, true)); y += 8; } x += 4 + len; }
    const name = new TextDecoder().decode(new Uint8Array(dir.buffer, i + 46, nl)).replace(/\\/g, '/').replace(/^\.?\//, '');
    if (name && !name.endsWith('/') && !name.split('/').includes('..')) parts.set(name, p);
    i += 46 + nl + xl + cl;
  }
  return { names: [...parts.keys()], size: n => parts.get(n)?.size ?? 0, has: n => parts.has(n), async bytes(name, most = MOST_XML) {
    const p = parts.get(name); if (!p) return null; if (p.size > most) stop(`${name.split('/').pop()} is ${size(p.size)}, which is too large to read.`);
    const h = await get(p.at, p.at + 30); if (h.byteLength < 30 || h.getUint32(0, true) !== 0x04034b50) stop(DAMAGED);
    const from = p.at + 30 + h.getUint16(26, true) + h.getUint16(28, true), raw = file.slice(from, from + p.packed);
    if (p.how === 0) return new Uint8Array(await raw.arrayBuffer()); if (p.how !== 8) stop(DAMAGED);
    const out = new Uint8Array(p.size), r = raw.stream().pipeThrough(new DecompressionStream('deflate-raw')).getReader(); let got = 0;
    try { for (;;) { const { done, value } = await r.read(); if (done) break; if (got + value.length > p.size) stop(DAMAGED); out.set(value, got); got += value.length; } } catch { r.cancel().catch(() => {}); stop(DAMAGED); }
    return got === p.size ? out : stop(DAMAGED); } };
}

// ---------------------------------------------------------------- XML as a small tree. Nothing in it is fetched or expanded.
const ENT = { amp: '&', lt: '<', gt: '>', quot: '"', apos: "'" };
const plain = s => s.replace(/&(#x?[0-9a-f]+|[a-z]+);/gi, (m, e) => e[0] !== '#' ? ENT[e] ?? m : String.fromCodePoint(Math.min(0x10FFFF, parseInt(e[1] === 'x' || e[1] === 'X' ? e.slice(2) : e.slice(1), /^#x/i.test(e) ? 16 : 10) || 32)));
export function xml(bytes) {
  const s = (bytes[0] === 0xFF && bytes[1] === 0xFE ? new TextDecoder('utf-16le') : new TextDecoder()).decode(bytes), root = { n: '', a: {}, k: [], t: '' }, stack = [root];
  for (const m of s.matchAll(/<!--[\s\S]*?-->|<!\[CDATA\[([\s\S]*?)\]\]>|<\?[\s\S]*?\?>|<!DOCTYPE[^>[]*(?:\[[\s\S]*?\])?\s*>|<\/(?:[\w.-]+:)?([\w.-]+)\s*>|<(?:[\w.-]+:)?([\w.-]+)((?:\s+[\w.:-]+\s*=\s*(?:"[^"]*"|'[^']*'))*)\s*(\/?)>|([^<]+)/g)) {
    const top = stack.at(-1);
    if (m[1] != null) { top.t += m[1]; top.k.push(m[1]); } else if (m[6] != null) { const t = plain(m[6]); top.t += t; top.k.push(t); }
    else if (m[2]) { const i = stack.findLastIndex(x => x.n === m[2]); if (i > 0) stack.length = i; }
    else if (m[3]) { const e = { n: m[3], a: {}, k: [], t: '' }; for (const x of m[4].matchAll(/([\w.:-]+)\s*=\s*(?:"([^"]*)"|'([^']*)')/g)) e.a[x[1].replace(/^.*:/, '')] = plain(x[2] ?? x[3]); top.k.push(e); if (!m[5]) { if (stack.length > 200) stop(DAMAGED); stack.push(e); } }
  }
  return root;
}
const els = e => e ? e.k.filter(x => typeof x === 'object') : [];
const kid = (e, n) => els(e).find(x => x.n === n), kids = (e, n) => els(e).filter(x => x.n === n);
const all = (e, n, out = []) => { for (const x of els(e)) { if (x.n === n) out.push(x); all(x, n, out); } return out; };
const text = e => e ? e.k.map(x => typeof x === 'string' ? x : text(x)).join('').trim() : '';
const flat = s => String(s || '').replace(/<[^>]*>/g, ' ').replace(/&nbsp;/gi, ' ').replace(/\s+/g, ' ').trim();

// ---------------------------------------------------------------- a quiz (QTI 1.2)
/** One item as a question of ours, or { skip: why }. say(html) turns a page into marks. */
export function readItem(item, say) {
  const meta = Object.fromEntries(all(item, 'qtimetadatafield').map(f => [text(kid(f, 'fieldlabel')).toLowerCase(), text(kid(f, 'fieldentry'))]));
  const kind = (meta.cc_profile || meta.question_type || '').toLowerCase(), pres = kid(item, 'presentation');
  const mat = m => all(m, 'mattext').map(t => /html/i.test(t.a.texttype || '') || /<[a-z][\s\S]*>/i.test(text(t)) ? say(text(t)) : { body: text(t), files: [] });
  const join = ms => ({ body: ms.map(m => m.body).filter(Boolean).join('\n\n'), files: ms.flatMap(m => m.files) });
  if (!pres) return { skip: 'It has no question in it.' };
  const holds = n => ['response_lid', 'response_str', 'response_num', 'response_grp', 'response_xy'].includes(n), findMat = e => els(e).flatMap(x => holds(x.n) ? [] : x.n === 'material' ? mat(x) : findMat(x));
  const p = join(findMat(pres)), lids = all(pres, 'response_lid'), strs = all(pres, 'response_str');
  const q = { prompt: p.body, files: p.files, points: +(meta.cc_weighting || meta.points_possible) > 0 ? Math.min(9999, Math.round(+(meta.cc_weighting || meta.points_possible) * 100) / 100) : 1 };
  const fb = all(item, 'itemfeedback').find(f => /general|correct/i.test(f.a.ident || '') && !/incorrect/i.test(f.a.ident || '')); if (fb) q.feedback = flat(join(mat(fb)).body).slice(0, 4000);
  const pays = all(item, 'respcondition').filter(c => kids(c, 'setvar').some(v => +text(v) > 0 && !/subtract/i.test(v.a.action || '')));
  const yes = (e, tag, out = []) => { for (const x of els(e)) { if (x.n === 'not') continue; if (x.n === tag) out.push(x); yes(x, tag, out); } return out; };
  if (/match|order|hotspot|drag|categor|formula|calculated|numerical/.test(kind) && !/pattern_match/.test(kind)) return { skip: 'This kind of question doesn\'t come across. Write it again in Quizzes.' };
  if (lids.length > 1 || strs.length > 1) return { skip: 'It has more than one part.' };
  if (lids.length) {
    const labels = all(lids[0], 'response_label').map(l => ({ id: l.a.ident, m: join(mat(l)) })), choices = labels.map((l, i) => ({ id: 'c' + (i + 1), was: l.id, text: flat(l.m.body) || (l.m.files.length ? `Picture ${i + 1}` : '') }));
    q.files.push(...labels.flatMap(l => l.m.files));
    const many = /multiple/i.test(lids[0].a.rcardinality || '') || /multiple_response|multiple_answers/.test(kind), right = [...new Set(pays.flatMap(c => yes(kid(c, 'conditionvar') || c, 'varequal')).map(text))], keys = choices.filter(c => right.includes(c.was)).map(c => c.id);
    if (!keys.length) return { skip: 'It doesn\'t say which answer is right.' };
    if (/true_false/.test(kind) || (choices.length === 2 && !many && choices.every(c => /^(true|false)$/i.test(c.text)))) { const t = choices.find(c => c.id === keys[0])?.text || ''; if (/^(true|false)$/i.test(t)) return { ...q, kind: 'true_false', answer: /^true$/i.test(t) }; }
    const clean = choices.map(({ id, text: t }) => ({ id, text: t.slice(0, 2000) }));
    return many ? { ...q, kind: 'multi', choices: clean, answer: keys } : { ...q, kind: 'choice', choices: clean, answer: keys[0] };
  }
  if (strs.length) {
    const said = [...new Set(pays.flatMap(c => [...yes(kid(c, 'conditionvar') || c, 'varequal'), ...yes(kid(c, 'conditionvar') || c, 'varsubstring')]).map(text).filter(Boolean))];
    if (/essay/.test(kind) || !said.length) return { ...q, kind: 'essay', feedback: q.feedback || '' };
    return { ...q, kind: 'blank', answer: [said.slice(0, 50)] };
  }
  return { skip: 'It has nothing to answer.' };
}
function readQuiz(tree, say) {
  const box = all(tree, 'assessment')[0] || all(tree, 'objectbank')[0]; if (!box) return null;
  const meta = Object.fromEntries(all(box, 'qtimetadatafield').slice(0, 40).map(f => [text(kid(f, 'fieldlabel')).toLowerCase(), text(kid(f, 'fieldentry'))])), out = { title: box.a.title || '', bank: box.n === 'objectbank', questions: [], skipped: [] };
  const mins = +meta.qmd_timelimit; if (mins > 0 && mins <= 600) out.minutes = String(Math.round(mins)); if (/^[1-9]$/.test(meta.cc_maxattempts || '')) out.attempts = meta.cc_maxattempts;
  for (const item of all(box, 'item')) { const q = readItem(item, say); if (q.skip) out.skipped.push({ title: item.a.title || 'A question', why: q.skip }); else out.questions.push(q); }
  return out;
}

// ---------------------------------------------------------------- the whole course
/** Reads the cartridge into { title, units, banks, left, files }. marks(html, onLink) is rich-text's toMarks. */
export async function readCourse(zip, marks = toMarks, tell = () => {}) {
  const at = zip.names.find(n => n === 'imsmanifest.xml') || zip.names.find(n => /(^|\/)imsmanifest\.xml$/.test(n));
  if (!at) stop('That isn\'t a course export: it has no list of what is in the course. In the old system, choose Common Cartridge.');
  const base = at.slice(0, -'imsmanifest.xml'.length), tree = xml(await zip.bytes(at)), man = all(tree, 'manifest')[0]; if (!man) stop(DAMAGED);
  const res = new Map(all(kid(man, 'resources'), 'resource').map(r => [r.a.identifier, { type: (r.a.type || '').toLowerCase(), href: r.a.href || kid(r, 'file')?.a.href || '', files: kids(r, 'file').map(f => f.a.href), uses: kids(r, 'dependency').map(d => d.a.identifierref) }]));
  const where = (href, from = '') => { let p = String(href || '').split(/[?#]/)[0]; try { p = decodeURIComponent(p); } catch { /* as written */ } if (/^[a-z][a-z0-9+.-]*:|^\/\//i.test(p)) return null;
    const web = p.match(/^\$?(?:IMS-CC-FILEBASE|IMS_CC_FILEBASE|CANVAS_COURSE_REFERENCE|WIKI_REFERENCE)\$?\/*(.*)$/i), tries = web ? [web[1], 'web_resources/' + web[1], 'resources/' + web[1]] : [from.replace(/[^/]*$/, '') + p, p, 'web_resources/' + p];
    for (const t of tries) { const out = []; for (const s of (base + t).split('/')) { if (s === '..') out.pop(); else if (s && s !== '.') out.push(s); } if (zip.has(out.join('/'))) return out.join('/'); } return null; };
  const left = new Map(), miss = (what, why, name) => { const k = what + '|' + why; if (!left.has(k)) left.set(k, { what, why, names: [] }); if (name) left.get(k).names.push(String(name).slice(0, 200)); };
  const canTake = f => { const x = f.split('.').pop().toLowerCase(), name = f.split('/').pop();
    if (!KINDS.includes(x)) { miss('Files of a kind a class page can\'t hold', 'Open these in the old system and save them as a PDF or an Office file.', name); return false; }
    if (zip.size(f) > MOST_FILE) { miss('Files that are too large', 'Put these in the district\'s drive and add a link.', name); return false; } if (!zip.size(f)) return false; return true; };
  // A page's words, with the files it shows or points to attached to it
  const page = (html, from) => { const files = [], put = f => { if (canTake(f) && !files.includes(f)) files.push(f); };
    const body = marks(html, (kind, u, words) => { const f = where(u, from); if (f && !/\.x?html?$/i.test(f)) { put(f); return null; } if (f) return null; if (/^\/\//.test(u)) u = 'https:' + u; if (/^http:\/\//i.test(u)) u = u.replace(/^http:/i, 'https:'); return /^https:\/\/[^\s/]+\.[^\s]+/.test(u) && u.length < 2000 ? u : null; });
    return { body: body.slice(0, 200000), files }; };
  const seen = new Set(), banks = [];
  const quizOf = async (r, title) => { const tree2 = xml(await zip.bytes(r.file)), q = readQuiz(tree2, h => page(h, r.file)); if (!q) { miss('Quizzes that couldn\'t be read', 'The file inside the export is damaged or isn\'t a quiz.', title); return null; }
    q.skipped.forEach(s => miss('Quiz questions', s.why, `${title || q.title}: ${s.title}`)); return q; };
  const load = async (id, title) => { const r = res.get(id); if (!r) return []; seen.add(id); r.file = where(r.href) || where(r.files[0]); const t = title || r.file?.split('/').pop() || 'Untitled'; if (!r.file) { miss('Things the export names but doesn\'t hold', 'Look for them in the old system.', t); return []; }
    if (/^imswl_/.test(r.type)) { const w = all(xml(await zip.bytes(r.file)), 'weblink')[0] || all(xml(await zip.bytes(r.file)), 'webLink')[0], u = (kid(w, 'url')?.a.href || '').replace(/^http:/i, 'https:'); if (!/^https:\/\/\S+$/.test(u)) { miss('Links', 'The address can\'t be used.', t); return []; } return [{ kind: 'page', title: title || text(kid(w, 'title')) || 'Link', body: '', links: [{ url: u, label: (title || text(kid(w, 'title')) || u).slice(0, 200) }], files: [] }]; }
    if (/^imsdt_/.test(r.type)) { const d = all(xml(await zip.bytes(r.file)), 'topic')[0], b = page(text(kid(d, 'text')), r.file); return [{ kind: 'work', title: title || text(kid(d, 'title')) || 'Discussion', body: b.body, files: b.files, was: 'discussion' }]; }
    if (/^imsqti_.*question-bank/.test(r.type)) { const q = await quizOf(r, title); if (q?.questions.length) banks.push({ title: title || q.title || 'Imported questions', questions: q.questions }); return []; }
    if (/^imsqti_/.test(r.type)) { const q = await quizOf(r, title); return q?.questions.length ? [{ kind: 'quiz', title: title || q.title || 'Quiz', body: '', files: [], questions: q.questions, minutes: q.minutes, attempts: q.attempts }] : []; }
    if (/^imsbasiclti/.test(r.type)) { miss('Outside tools', 'Set each one up again under Class tools. The district approves outside tools first.', t); return []; }
    if (/assignment_xmlv/.test(r.type)) { const a = all(xml(await zip.bytes(r.file)), 'assignment')[0], b = page(text(kid(a, 'text')), r.file), g = kid(a, 'gradable'); for (const x of all(a, 'attachment')) { const f = where(x.a.href, r.file); if (f && canTake(f) && !b.files.includes(f)) b.files.push(f); }
      return [{ kind: 'work', title: title || text(kid(a, 'title')) || 'Assignment', body: b.body, files: b.files, points: +g?.a.points_possible > 0 ? String(+(+g.a.points_possible).toFixed(2)) : undefined }]; }
    if (/learning-application-resource/.test(r.type)) { const set = r.files.map(f => where(f)).find(f => f && /assignment_settings\.xml$/.test(f)), html = r.files.map(f => where(f)).find(f => f && /\.x?html?$/i.test(f)); if (!set && !html) { miss('Things from the old system only', 'They work only inside it.', t); return []; }
      const s = set ? all(xml(await zip.bytes(set)), 'assignment')[0] : null, b = html ? page(new TextDecoder().decode(await zip.bytes(html)), html) : { body: '', files: [] }; return [{ kind: 'work', title: title || text(kid(s, 'title')) || 'Assignment', ...b, points: +text(kid(s, 'points_possible')) > 0 ? String(+(+text(kid(s, 'points_possible'))).toFixed(2)) : undefined }]; }
    if (/\.x?html?$/i.test(r.file)) { const b = page(new TextDecoder().decode(await zip.bytes(r.file)), r.file); if (!b.body && !b.files.length) { miss('Empty pages', 'They had nothing on them.', t); return []; } return [{ kind: 'page', title: t.replace(/\.x?html?$/i, ''), ...b }]; }
    if (/\.xml$/i.test(r.file)) { miss('Things from the old system only', 'They work only inside it.', t); return []; }
    return canTake(r.file) ? [{ kind: 'page', title: t.replace(/\.[a-z0-9]{2,5}$/i, ''), body: '', files: [r.file] }] : [];
  };
  let done = 0; const step = () => tell(`Reading the course… ${++done}`);
  const units = [], top = { title: null, items: [] };
  const title = i => flat(text(kid(i, 'title')));
  const walk = async (i, into, depth) => { for (const c of kids(i, 'item')) { const t = title(c), more = kids(c, 'item'); step();
    if (more.length || !c.a.identifierref) { if (depth === 0 && more.length) { const u = { title: t || 'Untitled', items: [] }; units.push(u); if (c.a.identifierref) u.items.push(...await load(c.a.identifierref, t)); await walk(c, u, 1); }
      else { if (t && more.length) into.items.push({ kind: 'heading', title: t }); if (c.a.identifierref) into.items.push(...await load(c.a.identifierref, t)); await walk(c, into, depth + 1); } }
    else into.items.push(...await load(c.a.identifierref, t)); } };
  let org = all(kid(man, 'organizations'), 'organization')[0]; const only = kids(org, 'item'); if (only.length === 1 && kids(only[0], 'item').length && !only[0].a.identifierref) org = only[0];
  if (org) await walk(org, top, 0);
  // Quizzes and question banks the outline doesn't name
  for (const [id, r] of res) if (!seen.has(id) && /^imsqti_|^imsdt_|assignment_xmlv/.test(r.type)) { const x = await load(id, ''); if (x.length) top.items.push(...x); }
  const course = { title: text(all(kid(man, 'metadata'), 'title')[0]) || 'Course', units: [...(top.items.length ? [top] : []), ...units].filter(u => u.title || u.items.length), banks, left: [...left.values()] };
  course.files = [...new Set([...course.units.flatMap(u => u.items), ...banks.flatMap(b => b.questions)].flatMap(i => [...list(i.files), ...list(i.questions).flatMap(q => list(q.files))]))];
  if (!course.units.some(u => u.items.length) && !banks.length) stop('Nothing in that export can come across. Check that you exported the course and not only its settings.');
  return course;
}

export const tally = c => { const n = { page: 0, work: 0, quiz: 0, heading: 0, questions: 0 }; for (const i of c.units.flatMap(u => u.items)) { n[i.kind]++; n.questions += list(i.questions).length; } return { ...n, units: c.units.filter(u => u.title).length, banks: c.banks.length, bankQuestions: c.banks.reduce((s, b) => s + b.questions.length, 0), files: c.files.length }; };

/** Reads the file, shows what came out, and saves it when asked. cls: the class page's class; done: after it is all in. */
export async function importScreen(file, cls, box, say, done) {
  const zip = await openCartridge(file), course = await readCourse(zip, toMarks, say), n = tally(course), bytes = course.files.reduce((s, f) => s + zip.size(f), 0);
  const discussions = course.units.flatMap(u => u.items).filter(i => i.was === 'discussion').length, mine = [[n.units, 'unit'], [n.page, 'page'], [n.work, 'assignment'], [n.quiz, 'quiz', 'quizzes'], [n.banks, 'question bank'], [n.files, 'file']].filter(([k]) => k).map(([k, a, b]) => n1(k, a, b));
  say('');
  box.innerHTML = `<section class="card"><h3>${esc(course.title)}</h3><p><b>Ready to come in:</b> ${esc(mine.join(', '))}${bytes ? ` (${size(bytes)})` : ''}.</p>${discussions ? `<p class="small">${n1(discussions, 'discussion')} will come in as ${discussions === 1 ? 'an assignment' : 'assignments'}.</p>` : ''}
    <details><summary>See the list</summary>${course.units.map(u => `<p><b>${esc(u.title || 'At the top')}</b></p><ul>${u.items.map(i => `<li>${esc(i.title)} <span class="small muted">${{ page: 'page', work: 'assignment', quiz: `quiz, ${n1(list(i.questions).length, 'question')}`, heading: 'heading' }[i.kind]}</span></li>`).join('')}</ul>`).join('')}</details>
    ${course.left.length ? `<div class="notice"><b>What won't come in</b><ul>${course.left.map(l => `<li>${esc(l.what)}${l.names.length ? ` (${l.names.length})` : ''}: ${esc(l.why)}${l.names.length ? ` <details><summary class="small">Which ones</summary><span class="small">${esc(l.names.slice(0, 60).join('; '))}</span></details>` : ''}</li>`).join('')}</ul></div>` : ''}
    <p class="small muted">Rubrics, due dates, grades and student work aren't in a Schoology export. Everything comes in as a draft, so students see nothing until you post it, and you can undo it from this window.</p>
    <p class="gatherbar"><button type="button" class="primary" id="ccgo">Bring it in</button><progress id="ccbar" hidden max="100" value="0" aria-label="Bringing the course in"></progress></p></section>`;
  box.querySelector('#ccgo').addEventListener('click', async e => {
    e.target.disabled = true; const bar = box.querySelector('#ccbar'); bar.hidden = false; const steps = course.files.length + course.units.length + course.banks.length + 1; let k = 0; const step = t => { bar.value = Math.round(++k / steps * 100); say(t); };
    const kept = new Map(), lost = [], put = async f => { if (kept.has(f)) return kept.get(f); let got = null; const name = f.split('/').pop();
      try { const b = await zip.bytes(f, MOST_FILE), type = { png: 'image/png', jpg: 'image/jpeg', jpeg: 'image/jpeg', gif: 'image/gif', webp: 'image/webp', pdf: 'application/pdf' }[f.split('.').pop().toLowerCase()] || ''; got = { id: (await storeFile(new File([b], name, { type }), { class: cls.id })).id }; } catch (x) { lost.push(`${name}: ${x.message}`); }
      kept.set(f, got); step(`Bringing in files… ${kept.size} of ${course.files.length}`); return got; };
    const files = async i => { const out = [], gone = []; for (const f of list(i.files)) { const g = await put(f); if (g) out.push(g); else gone.push(f.split('/').pop()); } return { files: out, gone }; };
    const questions = async qs => { const out = []; for (const q of list(qs)) out.push({ ...q, files: (await files(q)).files }); return out; };
    try {
      const sha = [...new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(JSON.stringify([course.title, course.units, course.banks]))))].map(b => b.toString(16).padStart(2, '0')).join('');
      const imp = (await rpc('start_course_import', { p_class: cls.id, p_file: file.name, p_sha256: sha, p_left_out: course.left })).import;
      for (const u of course.units) {
        const items = []; for (const i of u.items) { const f = await files(i); items.push({ kind: i.kind, title: i.title, points: i.points, minutes: i.minutes, attempts: i.attempts, links: list(i.links), files: f.files, body: [i.body, ...f.gone.map(g => `(The file ${g} didn't come across.)`)].filter(Boolean).join('\n\n'), ...(i.questions ? { questions: await questions(i.questions) } : {}) }); }
        for (let a = 0; a < Math.max(1, items.length); a += 60) await rpc('add_import_unit', { p_import: imp, p_unit: { title: a ? `${u.title || 'More'} (more)` : u.title, items: items.slice(a, a + 60) } });
        step(`Brought in ${u.title || 'the top of the page'}`);
      }
      for (const b of course.banks) { await rpc('add_import_bank', { p_import: imp, p_title: b.title, p_questions: await questions(b.questions) }); step(`Brought in ${b.title}`); }
      const r = await rpc('finish_course_import', { p_import: imp }), c = r.counts || {};
      box.innerHTML = `<div class="notice ok"><b>It's in, all as drafts.</b> ${esc([[c.units, 'unit'], [c.pages, 'page'], [c.work, 'assignment'], [c.quizzes, 'quiz', 'quizzes'], [c.banks, 'question bank']].filter(([v]) => +v).map(([v, a, z]) => n1(+v, a, z)).join(', '))}.</div>
        ${lost.length ? `<div class="notice"><b>${n1(lost.length, 'file')} didn't come across:</b> ${esc(lost.join('; '))}</div>` : ''}${list(r.left_out).length ? `<p class="small">What was left out is kept in the list below, under Brought in before.</p>` : ''}<p><button type="button" class="primary" id="ccsee">See the page</button></p>`;
      say(''); box.querySelector('#ccsee').addEventListener('click', done); box.querySelector('#ccsee').focus();
    } catch (x) { say(''); toast(x.message, 'bad'); box.insertAdjacentHTML('beforeend', `<div class="notice">${esc(x.message)} What came in so far is listed under Brought in before, where you can undo it.</div>`); }
  });
}
