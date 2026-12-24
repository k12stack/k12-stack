// Finds the words a person reads in a website file: the text between tags, the names a screen reader says, and sentences in
// plain strings. {} stands for something filled in. Used by app/tests/spanish.test.mjs.
import { readFileSync } from 'node:fs';

/** Every string and template in JavaScript, with "\u0001" where a template fills something in. */
export function literals(src) {
  const out = []; let i = 0;
  const string = q => { let s = ''; i++; while (i < src.length && src[i] !== q) { if (src[i] === '\\') { const c = src[i + 1]; if (c === 'u') { s += String.fromCharCode(parseInt(src.slice(i + 2, i + 6), 16)); i += 6; continue; } s += c === 'n' ? '\n' : c === 't' ? '\t' : c; i += 2; } else s += src[i++]; } i++; return s; };
  const template = () => { let s = ''; i++; while (i < src.length && src[i] !== '`') { if (src[i] === '\\') { if (src[i + 1] === 'u') { s += String.fromCharCode(parseInt(src.slice(i + 2, i + 6), 16)); i += 6; continue; } s += src[i + 1] === 'n' ? '\n' : src[i + 1]; i += 2; } else if (src[i] === '$' && src[i + 1] === '{') { i += 2; code('}'); i++; s += '\u0001'; } else s += src[i++]; } i++; return s; };
  let last = '';                                            // the last thing that wasn't space, to tell a pattern from a division
  function code(end) {
    let depth = 0;
    while (i < src.length) {
      const c = src[i];
      if (c === '/' && src[i + 1] === '/') { while (i < src.length && src[i] !== '\n') i++; continue; }
      if (c === '/' && src[i + 1] === '*') { i = src.indexOf('*/', i) + 2; continue; }
      if (c === "'" || c === '"') { const at = i, s = string(c); out.push({ s, at }); last = 'x'; continue; }
      if (c === '`') { const at = i, s = template(); out.push({ s, at }); last = 'x'; continue; }
      if (c === '/' && /[(,=:[!&|?{};+\n>]|^$|n$/.test(last)) { i++; let set = false; while (src[i] !== '/' || set) { if (src[i] === '\\') i++; else if (src[i] === '[') set = true; else if (src[i] === ']') set = false; i++; } i++; while (/[a-z]/.test(src[i])) i++; last = 'x'; continue; }
      if (c === '{') depth++; if (c === '}') { if (!depth && end === '}') return; depth--; }
      if (!/\s/.test(c)) last = src.slice(Math.max(0, i - 5), i + 1) === 'return' ? 'n' : c;
      i++;
    }
  }
  code(null); return out;
}
const NAMES = /\b(?:aria-label|placeholder|title|alt)="([^"]*)"/g;
const tidy = s => s.replace(/\s+/g, ' ').trim();
const words = s => /[A-Za-z]{2}/.test(s.replace(/\u0001/g, ''));
const decode = s => s.replace(/&amp;/g, '&').replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&nbsp;/g, ' ');

/** The words of one file. skip(s) leaves out what is never shown. */
export function shown(path, { skip = () => false, only = s => s } = {}) {
  const src = only(readFileSync(new URL('../../' + path, import.meta.url), 'utf8')), found = new Set();
  const add = s => { const t = tidy(decode(s)).replace(/^[\u0001\s·,.:;()×←"“”✓—-]+|[\u0001\s·×("“—-]+$/g, m => m.includes('\u0001') && !m.includes('·') ? m : '').replace(/^\u0001?\s*$/, ''); if (t && words(t) && !skip(t.replace(/\u0001/g, '{}'))) found.add(t.replace(/\u0001/g, '{}')); };
  for (const { s } of literals(src)) {
    if (/<\/?[a-z][^>]*>|<[a-z]+ /i.test(s) || /^[^<]*>[^<]*</.test(s)) {
      for (const m of s.matchAll(NAMES)) add(m[1]);
      for (const t of ('>' + s + '<').replace(/<(style|script)[\s\S]*?<\/\1>/g, '').matchAll(/>([^<>]*)</g)) add(t[1]);
    } else if (/^[A-ZÁÉ¿"][^\n]*$/.test(s.trim()) && !/^[A-Z][a-zA-Z]*$/.test(s) ? / /.test(s) : /^[A-Z][a-z]+$/.test(s)) add(s);
    else if (/ [a-z]{2,} [a-z]{2,}/.test(s) && !/[{}=;]|=>|\bselect\b/.test(s)) add(s);
    else if (/\u0001/.test(s) && /(^|[ \u0001(])[a-z]{2,}[ ,.)]/i.test(s) && !/[=;#/_|]|^\./.test(s)) add(s);
    else if (/^ \(?[a-z ]+\)?$/.test(s)) add(s);
  }
  return [...found];
}

// ---------- a described screen, as the phone puts it in Spanish (SchoolSpanish.screen) ----------
const SAID = new Set('title intro note label detail value status empty footer text prompt none help submit confirm done done_else link_label disabled reason signin file_label'.split(' '));
/** The same screen with the app's own words said by `say`. What a person wrote (body), what is sent back (args, a choice's value) and names stay. */
export function screenSaid(j, say, under = '') {
  if (Array.isArray(j)) return under === 'options' ? j.map(o => typeof o === 'string' ? { value: o, label: say(o) } : screenSaid(o, say, 'option')) : under === 'facts' ? j.map(p => p.map(x => typeof x === 'string' ? say(x) : x)) : j.map(x => screenSaid(x, say, under));
  if (!j || typeof j !== 'object') return j;
  return Object.fromEntries(Object.entries(j).map(([k, v]) => [k, k === 'args' || k === 'open' || k === 'when' || k === 'item' ? v : typeof v === 'string' ? SAID.has(k) && !(k === 'value' && ['option', 'fields', 'pick', 'search'].includes(under)) ? say(v) : v : screenSaid(v, say, k)]));
}

// ---------- the phone ----------
const DRAWN = 'Text|Label|Button|Section|TextField|SecureField|Picker|LabeledContent|ProgressView|DisclosureGroup|Toggle|Link|NavigationLink|LocalizedStringKey|String\\(localized: |\\.navigationTitle|\\.accessibilityLabel|\\.accessibilityHint|\\.accessibilityValue|\\.confirmationDialog|\\.alert|DocumentPickerSection\\(title: |says: |label: |saved = ';
/** The words written straight into a SwiftUI file, which Localizable.xcstrings puts in Spanish. {} stands for what is filled in. */
export function swiftShown(src) {
  const out = new Set(), code = src.replace(/^\s*\/\/.*$/gm, '');
  const read = i => { let s = ''; for (i++; code[i] !== '"'; i++) { if (code[i] !== '\\') { s += code[i]; continue; } i++; if (code[i] !== '(') { s += code[i] === 'n' ? '\n' : code[i]; continue; } let deep = 1; for (i++; deep; i++) { if (code[i] === '"') { i = read(i)[1]; continue; } if (code[i] === '(') deep++; if (code[i] === ')') deep--; } i--; s += '{}'; } return [s, i]; };
  for (const m of code.matchAll(new RegExp(`(?:${DRAWN})\\(?(?=")`, 'g'))) { const [s] = read(m.index + m[0].length); if (/[A-Za-z]{2}/.test(s.replaceAll('{}', ''))) out.add(s); }
  // The second half of a choice between two: Text(a ? "One" : "Another")
  for (const m of code.matchAll(new RegExp(`(?:${DRAWN})\\((?!verbatim|schoolWords)[^"\\n]*\\? (?=")`, 'g'))) { const [s, end] = read(m.index + m[0].length); out.add(s); const next = /^"\s*:\s*(?=")/.exec(code.slice(end)); if (next) out.add(read(end + next[0].length)[0]); }
  return [...out];
}
