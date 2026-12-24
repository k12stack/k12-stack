// Reads TEA's machine-readable TEKS (1EdTech CASE: the CFPackage JSON from TEA's API, or the CSV download) into rows for
// the standards import (import kind "standards", save_standard in 0077). The official text comes from TEA's file as is;
// nothing is typed in or rewritten here. Used by Teaching and Learning › TEKS and by scripts/teks_to_csv.mjs.
// Source: https://teks.texasgateway.org (TEA, CASE-certified; a district account is required to download).
import { todayIso } from './today.js';

// 19 TAC chapters, used only when a file doesn't name its subject (tea.texas.gov/teks)
const CHAPTERS = { 110: 'English Language Arts and Reading', 111: 'Mathematics', 112: 'Science', 113: 'Social Studies',
  114: 'Languages Other Than English', 115: 'Health Education', 116: 'Physical Education', 117: 'Fine Arts',
  120: 'Other Texas Essential Knowledge and Skills', 126: 'Technology Applications', 127: 'Career Development and Career and Technical Education',
  128: 'Spanish Language Arts and English as a Second Language', 130: 'Career and Technical Education' };
const SECTION = /§?\s*(1[1-3]\d\.\d+[A-Za-z]?)\b/;

const s = v => (v == null ? '' : String(v)).trim();
const first = v => (Array.isArray(v) ? v[0] : v);
function gradeOf(levels) {
  const g = s(first(String(levels || '').includes(',') && !Array.isArray(levels) ? String(levels).split(',') : levels));
  if (!g) return '';
  if (/^(KG|K)$/i.test(g)) return 'K';
  if (/^(PK|PreK)$/i.test(g)) return 'PK';
  if (/^\d{1,2}$/.test(g)) return String(Number(g));
  return g;
}
/** What a CASE item is, from TEA's item type or, failing that, its coding */
export function kindOf(type, code) {
  const t = s(type).toLowerCase();
  if (t.includes('breakout')) return 'breakout';
  if (t.includes('student expectation') || t === 'se') return 'student_expectation';
  if (t.includes('knowledge') && t.includes('skill')) return 'knowledge_skill';
  if (/course|grade|section|chapter|subchapter|subject|level/.test(t)) return 'container';
  if (/introduction|strand|note|heading/.test(t)) return 'skip';
  const c = s(code);
  if (/\([ivx]+\)$|\.[ivx]+$/.test(c)) return 'breakout';
  if (/\([A-Z]\)$|\.[A-Z]$/.test(c)) return 'student_expectation';
  if (/\(\d+\)$|\.\d+$/.test(c) && /\.b\.|\(b\)/.test(c)) return 'knowledge_skill';
  return t ? 'skip' : 'container';
}
// The last enumeration in a code: 111.28.b.3.A -> A, 7.3(A)(i) -> i
function lastToken(code) {
  const c = s(code);
  const m = c.match(/\(([0-9]+|[A-Z]+|[ivx]+)\)$/) || c.match(/\.([0-9]+|[A-Z]+|[ivx]+)$/);
  return m ? m[1] : '';
}
const paren = t => (t ? `(${t})` : '');

/**
 * items: [{identifier, fullStatement, abbreviatedStatement, humanCodingScheme, listEnumeration, CFItemType, educationLevel, uri, statusEndDate}]
 * parentOf: Map(childId -> parentId). doc: {title, subject, adoptionStatus, statusStartDate, statusEndDate, uri}
 */
export function toStandards(items, parentOf, doc = {}, { today = todayIso() } = {}) {
  const byId = new Map(items.map(i => [s(i.identifier), i]));
  const up = id => { const out = []; let p = parentOf.get(id); const seen = new Set(); while (p && byId.has(p) && !seen.has(p)) { seen.add(p); out.push(byId.get(p)); p = parentOf.get(p); } return out; };
  const kind = i => kindOf(i.CFItemType, i.humanCodingScheme);
  const docSubject = s(first(doc.subject));
  const rows = [], counts = { knowledge_skill: 0, student_expectation: 0, breakout: 0 }, skipped = { container: 0, other: 0, ended: 0, no_text: 0 };
  const codes = new Map();
  for (const it of items) {
    const k = kind(it);
    if (k === 'container') { skipped.container++; continue; }
    if (k === 'skip') { skipped.other++; continue; }
    if (s(it.statusEndDate) && s(it.statusEndDate).slice(0, 10) < today) { skipped.ended++; continue; }
    const text = s(it.fullStatement);
    if (!text) { skipped.no_text++; continue; }
    const chain = up(s(it.identifier));
    const ks = k === 'knowledge_skill' ? it : chain.find(a => kind(a) === 'knowledge_skill');
    const se = k === 'student_expectation' ? it : k === 'breakout' ? chain.find(a => kind(a) === 'student_expectation') : null;
    const course = [it, ...chain].find(a => SECTION.test(s(a.humanCodingScheme)) && kind(a) === 'container')
      || [it, ...chain].find(a => SECTION.test(`${s(a.humanCodingScheme)} ${s(a.fullStatement)}`));
    const secm = course && (`${s(course.humanCodingScheme)} ${s(course.fullStatement)}`).match(SECTION);
    const sec = secm ? `§${secm[1]}` : '';
    const courseText = course && course !== it ? s(course.abbreviatedStatement) || s(course.fullStatement) : '';
    const courseTitle = courseText.replace(SECTION, '').replace(/^[.\s]+/, '').split(/,\s*Adopted|\s*\(|\.\s*$/)[0].trim();
    const tok = x => (x ? s(x.listEnumeration) || lastToken(x.humanCodingScheme) : '');
    const ksTok = tok(ks), seTok = tok(se), boTok = k === 'breakout' ? tok(it) : '';
    let code = s(it.humanCodingScheme) || `${sec.replace('§', '')}(b)${paren(ksTok)}${paren(seTok)}${paren(boTok)}`;
    if (codes.has(code) && codes.get(code) !== s(it.identifier)) code = `${sec.replace('§', '')} ${code}`;
    codes.set(code, s(it.identifier));
    const chapter = Number((sec.match(/§(\d{3})/) || [])[1]);
    const grade = gradeOf(it.educationLevel) || gradeOf(course && course.educationLevel) || gradeOf(doc.educationLevel);
    rows.push({ framework: 'TEKS', code, statement: text, subject: docSubject || CHAPTERS[chapter] || '', grade,
      case_id: s(it.identifier), source_url: s(it.uri), tac_section: sec, knowledge_skill: paren(ksTok),
      student_expectation: k === 'knowledge_skill' ? '' : paren(seTok), breakout: paren(boTok), type: k, staar: '', course_title: courseTitle });
    counts[k]++;
  }
  const warnings = [];
  const start = s(doc.statusStartDate).slice(0, 10), end = s(doc.statusEndDate).slice(0, 10);
  if (start && start > today) warnings.push(`These TEKS take effect ${start} (adopted, not yet effective). Load them now only if you are planning ahead.`);
  if (end && end < today) warnings.push(`These TEKS ended ${end}. Check TEA's site for the current version.`);
  if (!rows.length) warnings.push('No knowledge and skills statements or student expectations were found in this file.');
  if (rows.some(r => !r.tac_section)) warnings.push(`${rows.filter(r => !r.tac_section).length} rows have no 19 TAC section in the file.`);
  return { document: { title: s(doc.title), subject: docSubject, adoption_status: s(doc.adoptionStatus), starts: start, ends: end, uri: s(doc.uri) },
    rows, counts, skipped, warnings };
}

/** A CASE CFPackage (JSON from /ims/case/v1p0/CFPackages/{id}) */
export function parseCasePackage(pkg, opts) {
  if (!pkg || typeof pkg !== 'object' || !Array.isArray(pkg.CFItems)) throw new Error('This isn\'t a CASE package (no CFItems). Download the CASE JSON or CSV from TEA.');
  const parentOf = new Map();
  for (const a of pkg.CFAssociations || []) {
    if (s(a.associationType) !== 'isChildOf') continue;
    const child = s(a.originNodeURI && a.originNodeURI.identifier), parent = s(a.destinationNodeURI && a.destinationNodeURI.identifier);
    if (child && parent && !parentOf.has(child)) parentOf.set(child, parent);
  }
  const items = pkg.CFItems.map(i => ({ ...i, CFItemType: i.CFItemType || (i.CFItemTypeURI && i.CFItemTypeURI.title) }));
  return toStandards(items, parentOf, pkg.CFDocument || {}, opts);
}

// CSV column names TEA's and other CASE exports use, mapped to CASE fields
const COLS = { identifier: ['identifier', 'case identifier', 'case id', 'guid', 'id'], fullStatement: ['fullstatement', 'full statement', 'statement', 'text'],
  abbreviatedStatement: ['abbreviatedstatement', 'abbreviated statement'], humanCodingScheme: ['humancodingscheme', 'human coding scheme', 'code', 'coding'],
  listEnumeration: ['listenumeration', 'list enumeration', 'listenuminsource'], CFItemType: ['cfitemtype', 'item type', 'type'],
  educationLevel: ['educationlevel', 'education level', 'grade', 'grade level'], uri: ['uri', 'url'], statusEndDate: ['statusenddate', 'status end date'],
  parent: ['ischildof', 'is child of', 'parent', 'parent identifier', 'parentidentifier', 'parent id'] };
/** Rows from a CASE CSV (objects keyed by header). Returns the same result as parseCasePackage. */
export function parseCaseCsv(rows, doc = {}, opts) {
  if (!Array.isArray(rows) || !rows.length) throw new Error('The file has no rows.');
  const keys = Object.keys(rows[0]);
  const pick = f => keys.find(k => COLS[f].includes(k.trim().toLowerCase()));
  const col = Object.fromEntries(Object.keys(COLS).map(f => [f, pick(f)]));
  if (!col.identifier || !col.fullStatement) throw new Error('This CSV needs identifier and fullStatement columns (TEA\'s CASE CSV).');
  const items = rows.map(r => Object.fromEntries(Object.entries(col).filter(([, k]) => k).map(([f, k]) => [f, r[k]])));
  const parentOf = new Map(items.filter(i => s(i.parent)).map(i => [s(i.identifier), s(i.parent).split(/[,\s]+/)[0]]));
  return toStandards(items, parentOf, doc, opts);
}

export const IMPORT_COLUMNS = ['framework', 'code', 'statement', 'subject', 'grade', 'case_id', 'source_url', 'tac_section', 'knowledge_skill',
  'student_expectation', 'breakout', 'type', 'staar', 'course_title'];
export function toCsv(rows) {
  const q = v => { const t = s(v); return /[",\n]/.test(t) ? `"${t.replace(/"/g, '""')}"` : t; };
  return [IMPORT_COLUMNS.join(','), ...rows.map(r => IMPORT_COLUMNS.map(c => q(r[c])).join(','))].join('\n') + '\n';
}
