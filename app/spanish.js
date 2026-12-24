// The website in Spanish (0683). app/theme.js loads this only when someone has picked Español, so nobody else pays for it.
// Every page is still written in English. This file watches what is drawn and puts the Spanish in its place, from the word
// list the iPhone app uses too (app/spanish-words.js and app/spanish-staff.js). What it can't find stays in English, so a
// missing word is plain to see and never a guess. What a person wrote is never touched: a teacher's directions, a message, a
// name, a file's words. The phone does the same in SchoolSpanish.swift; app/tests/spanish-cases.json holds both to it.
const DAYS = { mon: 'lunes', tue: 'martes', wed: 'miércoles', thu: 'jueves', fri: 'viernes', sat: 'sábado', sun: 'domingo' };
const MONTHS = { jan: 'enero', feb: 'febrero', mar: 'marzo', apr: 'abril', may: 'mayo', jun: 'junio', jul: 'julio', aug: 'agosto', sep: 'septiembre', oct: 'octubre', nov: 'noviembre', dec: 'diciembre' };
const DAY = '(?:Mon|Tues?|Wed(?:nes)?|Thu(?:rs)?|Fri|Sat(?:ur)?|Sun)(?:day)?';
const MONTH = '(?:Jan(?:uary)?|Feb(?:ruary)?|Mar(?:ch)?|Apr(?:il)?|May|June?|July?|Aug(?:ust)?|Sep(?:t|tember)?|Oct(?:ober)?|Nov(?:ember)?|Dec(?:ember)?)';
const TIME = '\\d{1,2}(?::\\d\\d)? ?[AP]M';
const DATE = `(?:(?:${DAY},? )?${MONTH} \\d{1,2}(?:, \\d{4})?(?:,? (?:at )?${TIME})?|${MONTH} \\d{4}|${TIME})`;
const HOLES = { g: '(PK|EE|KG?|\\d{1,2})', c: '(\\d+:\\d\\d(?::\\d\\d)?)', n: '(-?\\$?\\d[\\d,]*(?:\\.\\d+)?%?)', d: `(${DATE}|${MONTH}|${DAY})`, other: '(.+?)' };
const WHOLE_DATE = new RegExp(`^${DATE}$`);

/** "Mon, Dec 3, 3:00 PM" becomes "lun 3 de dic, 3:00 p. m." A long name stays long and a short one short. */
export function spanishDate(s) {
  return s.replace(new RegExp(`(?:(${DAY}),? )?\\b(${MONTH}) (\\d{1,2})(?!\\d)(?:, (\\d{4}))?`, 'g'), (_, w, m, d, y) => `${w ? name(DAYS, w) + ' ' : ''}${d} de ${name(MONTHS, m)}${y ? ' de ' + y : ''}`)
    .replace(new RegExp(`\\b(${MONTH}) (\\d{4})\\b`, 'g'), (_, m, y) => `${name(MONTHS, m)} de ${y}`)
    .replace(new RegExp(`^(${MONTH})$`), (_, m) => name(MONTHS, m)).replace(new RegExp(`^(${DAY})$`), (_, w) => name(DAYS, w))
    .replace(/ at (?=\d)/, ', ').replace(/(\d) ?([AP])M\b/g, (_, n, h) => `${n} ${h.toLowerCase()}. m.`);
}
const name = (list, w) => { const full = list[w.slice(0, 3).toLowerCase()]; return w.length > 4 || w === 'June' || w === 'July' || w === 'May' ? full : full.slice(0, 3); };

// "Taught by Ann Lee. Due Fri" is two sentences, "Dr. Lee" is not
const sentences = s => { const out = []; let from = 0; for (const m of s.matchAll(/[.?!] (?=[A-Z0-9¿¡"])/g)) { if (m[0][0] === '.' && /(?:^|[\s(])(?:Dr|Mrs?|Ms|St|Sr|Jr|No|Núm|Mt|Ft|[A-Z])$/.test(s.slice(from, m.index))) continue; out.push(s.slice(from, m.index + 1)); from = m.index + 2; } out.push(s.slice(from)); return out; };

/** A speaker over a word list: each line is English, a tab and Spanish. A later list wins over an earlier one. */
export function speaker(...lists) {
  const exact = new Map(), patterns = [], kept = new Map();
  for (const line of lists.join('\n').split('\n')) {
    const at = line.indexOf('\t'); if (at < 1 || line[0] === '#') continue;
    const en = line.slice(0, at), es = line.slice(at + 1);
    exact.set(en, es);
    if (!/[{[]/.test(en)) continue;
    const holes = [], re = en.split(/(\{\w+\}|\[\w+\])/).map(p => p[0] === '{' ? (holes.push(p.slice(1, -1)), HOLES[/^[ndgc]\d?$/.test(p.slice(1, -1)) ? p[1] : 'other']) : p[0] === '[' ? `(?:${p.slice(1, -1)})?` : p.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')).join('');
    patterns.push({ re: new RegExp(`^${re}$`, 's'), holes, es, size: en.replace(/\{\w+\}|\[\w+\]/g, '').length });
  }
  patterns.sort((a, b) => b.size - a.size);   // the line with the most words of its own is the best fit

  const fill = (p, m) => {
    const got = Object.fromEntries(p.holes.map((h, i) => [h, m[i + 1]])), first = p.holes.find(h => h[0] === 'n' && h.length < 3), one = first && got[first] === '1';
    return p.es.replace(/\[([^\]|]*)(?:\|([^\]]*))?\]/g, (_, a, b) => b === undefined ? (one ? '' : a) : one ? a : b)
      .replace(/\{(\w+)\}/g, (whole, h) => {
        const v = got[h] ?? got['x' + h.slice(1)] ?? got['d' + h.slice(1)]; if (v === undefined) return whole;
        return /^d\d?$/.test(h) ? spanishDate(v) : /^t\d?$/.test(h) ? say(v) : /^l\d?$/.test(h) ? v.replace(/ and /g, ' y ').replace(/ in /g, ' en ') : v;
      });
  };
  // One whole thing the list knows, or null. A line whose hole swallowed the start of another sentence is kept as a last resort.
  let last = null;
  const known = s => {
    last = null;
    const t = s.replace(/’/g, "'"); if (exact.has(t)) return exact.get(t);
    if (WHOLE_DATE.test(t)) return spanishDate(t);
    for (const p of patterns) {
      const m = p.re.exec(t); if (!m) continue;
      if (p.holes.every((h, i) => /^[ndgc]\d?$/.test(h) || (sentences(m[i + 1]).length < 2 && !m[i + 1].includes(' · ')))) return fill(p, m);
      last ??= [p, m];
    }
    return null;
  };
  const each = (p, join) => { if (p.length < 2) return null; const said = p.map(x => say(x)); return said.some((x, i) => x !== p[i]) ? said.join(join) : null; };
  // "Grades, Attendance": only when every one is known
  const listed = s => { const said = s.split(', ').map(known); return said.length > 1 && said.every(x => x !== null) ? said.join(', ') : null; };
  // Sentences the list knows together stay together
  const runs = p => { for (let n = p.length - 1; n > 1; n--) for (let i = 0; i + n <= p.length; i++) { const one = p.slice(i, i + n).join(' '); if (exact.has(one)) return [...runs(p.slice(0, i)), one, ...runs(p.slice(i + n))]; } return p; };
  const work = s => {
    const whole = known(s), loose = last; if (whole !== null) return whole;
    const all = listed(s); if (all !== null) return all;
    for (const [p, join] of [[s.split(/\n+/), '\n'], [s.split(' · '), ' · '], [runs(sentences(s)), ' ']]) { const said = each(p, join); if (said !== null) return said; }
    // The marks around the words: "(Late)", "Due:", "· Paid"
    const m = /^([\s·×(“"←:,.—-]*)([\s\S]*?)([\s·×(“)"”:,.…—-]*)$/.exec(s);
    if (m[2] && m[2] !== s) for (const [b, c] of [[m[2] + m[3].slice(0, 1), m[3].slice(1)], [m[2], m[3]]]) { const w = b === s ? null : known(b) ?? listed(b); if (w !== null) return m[1] + w + c; }
    return loose ? fill(...loose) : s;
  };
  function say(s) {
    if (!s || s.length > 1500 || !/[A-Za-z]/.test(s)) return s;
    if (kept.has(s)) return kept.get(s);
    kept.set(s, s);   // a phrase inside itself ends here
    const m = /^(\s*)([\s\S]*?)(\s*)$/.exec(s); const line = m[2].replace(/\s*\n\s*/g, ' ').replace(/[\u00a0\u202f]/g, ' '), said = work(line);   // a page's own line breaks mean nothing
    let out = said === line ? s : m[1] + said + m[3];
    out = out.replace(/([ap]\. m\.)\.(?!\.)/g, '$1');   // "3:00 p. m." already ends the sentence
    kept.set(s, out); return out;
  }
  return { say, known };
}

// ---------- the page ----------
// data-line marks a short line whose own words are too few to look for everywhere, such as "for Mia"
// Someone's own words, and what they are typing, stay as they are
const THEIRS = 'script, style, textarea, code, pre, svg, .rich, .ssbody, [data-own], [contenteditable], [translate="no"]';
const NAMES = ['aria-label', 'placeholder', 'title', 'alt'];

// Where the lists cover a whole page: a district's portal, the staff door, and Teaching and Learning. Anywhere else stays in English
// from top to bottom, because half a page in each language helps nobody.
export const spanishPage = (hash, staff) => (staff ? /^#\/learning\b/ : /^#\/(?:d|start)\b/).test(hash);

export async function start() {
  const root = document.documentElement, ready = () => spanishPage(location.hash, !!document.querySelector('#main')), lists = [(await import('./spanish-words.js')).default];
  let voice = speaker(...lists), staffOn = false;
  const done = new WeakMap();
  const text = n => { if (!ready() || done.get(n) === n.data || n.parentElement?.closest(THEIRS)) return; const o = n.parentElement;
    let s = voice.say(n.data); if (s === n.data && o?.hasAttribute('data-line')) s = voice.known('@' + s.trim()) ?? s; if (s !== n.data) { if (o?.tagName === 'OPTION' && !o.hasAttribute('value')) o.setAttribute('value', o.value); n.data = s; } done.set(n, n.data); };
  const names = e => { if (ready()) for (const a of NAMES) { const v = e.getAttribute(a); if (v && !e.closest('[data-own]')) { let s = voice.say(v); if (s === v) s = voice.known('@' + v) ?? v; if (s !== v) e.setAttribute(a, s); } } };
  const walk = from => {
    if (from.nodeType === 3) return text(from); if (from.nodeType !== 1 && from.nodeType !== 9) return;
    if (from.nodeType === 1) names(from);
    const w = document.createTreeWalker(from, 5); while (w.nextNode()) w.currentNode.nodeType === 3 ? text(w.currentNode) : names(w.currentNode);
  };
  const title = () => { root.lang = ready() ? 'es' : 'en'; if (!ready()) return; const s = voice.say(document.title); if (s !== document.title) document.title = s; };
  // The working screens of staff have a list of their own, read only there
  const screens = async () => { if (staffOn || !document.querySelector('#main') || !ready()) return; staffOn = true; try { lists.push((await import('./spanish-staff.js')).default); voice = speaker(...lists); walk(document); } catch { staffOn = false; } };
  new MutationObserver(list => { for (const m of list) { if (m.type === 'characterData') text(m.target); else if (m.type === 'attributes') names(m.target); else m.addedNodes.forEach(walk); } title(); screens(); })
    .observe(root, { subtree: true, childList: true, characterData: true, attributes: true, attributeFilter: NAMES });
  const ask = window.confirm.bind(window); window.confirm = q => ask(ready() ? voice.say(q) : q);
  window.addEventListener('hashchange', () => { walk(document); title(); screens(); });
  walk(document); title(); screens();
}
if (typeof document !== 'undefined') await start();
