// Likely personal details in a record's words, for a person to look at before it is released (0371). The patterns are the
// shared outbound filter's own (supabase/functions/_shared/outbound.js), copied here because the browser cannot reach
// that file; app/tests/picture-pdf.test.mjs fails when the two differ. They run in this browser: no word of the record is sent
// anywhere. A match is a suggestion. It decides nothing, and it misses things: a name with an uncommon first name and no title,
// a name on its own, anything in a picture.
export const REMOVE = [
  ['email', '[email]', /\b[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}\b/gi],
  ['card_number', '[number]', /\b(?:\d[ -]?){13,19}\b/g],
  ['ssn', '[ID]', /\b(?:ssn|social security(?: number| no\.?)?)\s*[:#]?\s*\d{3}[- ]?\d{2}[- ]?\d{4}\b|\b\d{3}-\d{2}-\d{4}\b/gi],
  ['phone', '[phone]', /(?:\+?1[\s.-]?)?(?:\(\d{3}\)\s?|\b\d{3}[\s.-])\d{3}[\s.-]\d{4}\b/g],
  ['birth_date', '[birth date]', /\b(?:dob|d\.o\.b\.|date of birth|birth ?date|born(?: on)?)\s*[:#-]?\s*(?:\d{1,2}[/.-]\d{1,2}[/.-]\d{2,4}|\d{4}-\d{2}-\d{2}|[A-Z][a-z]+\.? \d{1,2},? \d{4})/gi],
  ['id_number', '[ID]', /\b(?:(?:student|employee|staff|peims|tsds|unique|medicaid|patient|badge)\s*(?:id|#|no\.?|number)|id)\s*[:#]?\s*[A-Z]?-?\d[A-Z0-9-]{3,}\b/gi],
  ['long_number', '[number]', /\b\d{6,}\b/g],
  ['street_address', '[address]', /\b\d{1,6}\s+(?:[NSEW]\.?\s+)?(?:[A-Z][A-Za-z']+\s+){1,3}(?:St|Street|Ave|Avenue|Rd|Road|Dr|Drive|Ln|Lane|Blvd|Boulevard|Ct|Court|Way|Pkwy|Parkway|Cir|Circle|Trl|Trail|Hwy|Highway)\b\.?(?:,?\s*(?:Apt|Unit|#)\s*\w+)?/g],
  ['name', '[name]', /\b(?:Mr|Mrs|Ms|Mx|Miss|Dr|Coach|Principal|Officer)\.?\s+[A-Z][A-Za-z'\-]+(?:\s+[A-Z][A-Za-z'\-]+)?/g],
  ['name', 'student [name]', /\b(?:[Ss]tudents?|[Cc]hild|[Kk]id|[Pp]upil)\s+(?:named\s+)?[A-Z][a-z'\-]+(?:\s+[A-Z][a-z'\-]+)?/g],
  ['name', null, null],                                                       // a common first name + surname (givenName below)
];
export const GIVEN_NAMES = new Set(`
aaliyah aaron abby abdul abel abigail abraham adam adan addison adela adrian adriana agustin ahmed aidan aiden aisha
alan albert alberto alejandra alejandro alex alexa alexander alexandra alexis alfonso alfredo ali alice alicia alisha
allison alma alondra alvaro alyssa amanda amber amelia amir amy ana andre andrea andres andrew angel angela angelica
angelina anh ann anna anne annie anthony antonio ariana arianna armando arturo ashley aubrey audrey ava avery ayesha
barbara beatriz benjamin bernardo beth betty bianca blake bobby brandon brayden brenda brendan brian briana brianna
brittany brooke bryan caleb cameron camila carla carlos carmen carol carolina caroline cassandra catherine cecilia cesar
charles charlotte chelsea cheryl chloe chris christian christina christine christopher cindy claire claudia cody colton
connor courtney cristian cristina crystal cynthia daisy dakota damian daniel daniela danielle darius darnell david deborah
debra denise dennis derek destiny devin diana diego dolores dominic donald donna dorothy duc dylan edgar eduardo edward
efrain elena eli elias elijah elizabeth ella elsa emily emma emmanuel enrique eric erica erick erik erika ernesto esmeralda
esteban estefania esther ethan eugene eva evan evelyn fatima federico felipe felix fernanda fernando francisco frank
gabriel gabriela gabrielle gary genesis george gerardo gloria gonzalo gregory guadalupe guillermo gustavo hailey hannah
harold hector heather helen hiba hector hugo huy ibrahim ignacio imani isaac isabel isabella isaiah ismael israel ivan
jack jacob jacqueline jade jaime jake jamal james jamie jared jasmine jason javier jayden jeffrey jennifer jeremy jerry
jesse jessica jesus jimena joanna joaquin joel johanna john jonathan jordan jorge jose joseph joshua josue juan juana
judith julia julian juliana julie julio justin kaitlyn karen karina katherine kathleen kathryn kayla keisha keith kelly
kenneth kevin khalid khanh kimberly kristen kyle laura lauren layla leah leonardo leslie liam lily linda lindsey linh lisa
logan lorena lorenzo louis lucas lucia luis luz madeline madison maria mariana maribel marisol marissa marco marcos
margaret maria mariah mario marisa martha martin mary mateo matthew maya megan melanie melissa mia michael michelle miguel
minh mohamed mohammad mohammed monica morgan muhammad nadia nancy naomi natalia natalie nathan nathaniel nayeli
nguyen nicholas nicole noah noemi nora norma nuno obinna ofelia olivia omar oscar pablo pamela patricia patrick paul paula
pedro peter phuong priya rachel rafael ramiro ramon randy raquel raul raymond rebecca reggie ricardo richard roberto
robert rocio rodrigo rogelio roger ronald rosa rosario ruben ryan sabrina samantha samuel sandra santiago sara sarah
sean sebastian sergio shannon sharon shirley silvia sofia sophia stephanie stephen steven susan sydney tamara tanya
taylor teresa thanh thomas timothy tina tomas tony trinh tuan tyler uriel valentina valeria vanessa veronica vicente
victor victoria vincent vivian vu walter wendy william xavier ximena yadira yasmin yesenia yolanda yusuf zachary zainab
zoe`.split(/\s+/).filter(Boolean));
// A capitalized word after a first name that makes it a place, a school or a thing, not a surname.
export const PLACE_WORDS = new Set(`
academy annex apartments arena auditorium avenue blvd boulevard building bus cafeteria campus center centre chapel church
city clinic college complex county court creek district dr drive early elementary elem field fieldhouse fund gym gymnasium
hall high highway hospital house isd cisd jr junior lab lake lane library lodge middle mid natatorium office park parkway
plaza pool primary rd road room school senior square st stadium station street tower trail unit university village way wing
`.split(/\s+/).filter(Boolean));
const GIVEN_RE = /\b([A-Z][a-z]+)\s+((?:[A-Z][a-z]*['\-]?)?[A-Z][a-z'\-]+|[A-Z]\.)(?![\w'])/g;
const MORE_RE = /^\s+(?:(?:[Dd]e|[Dd]el|[Ll]a|[Ll]as|[Ll]os|[Vv]an|[Vv]on|[Dd]er|[Dd]a|[Dd]i|[Dd]u|[Ll]e|bin|al|el)\s+)*([A-Z][a-z'\-]+)(?![\w'])/;

export const KINDS = { email: 'Email address', card_number: 'Card or account number', ssn: 'Social Security number', phone: 'Phone number', birth_date: 'Birth date',
  id_number: 'ID number', long_number: 'Long number', street_address: 'Street address', name: 'Name' };

/** Where personal details may be in a line of text: [{ kind, from, to }], in order, with no two on the same letters. */
export function findPersonal(t) {
  const hits = [], free = (a, b) => !hits.some(h => a < h.to && b > h.from);
  for (const [kind, , re] of REMOVE) {
    if (re) { for (const m of t.matchAll(re)) if (m[0].trim() && free(m.index, m.index + m[0].length)) hits.push({ kind, from: m.index, to: m.index + m[0].length }); continue; }
    let m; GIVEN_RE.lastIndex = 0;
    while ((m = GIVEN_RE.exec(t))) {
      const [all, first, last] = m;
      if (!GIVEN_NAMES.has(first.toLowerCase()) || PLACE_WORDS.has(last.replace(/\.$/, '').toLowerCase())) { GIVEN_RE.lastIndex = m.index + first.length; continue; }
      let end = m.index + all.length, more;
      for (let k = 0; k < 2 && (more = MORE_RE.exec(t.slice(end))) && !PLACE_WORDS.has(more[1].toLowerCase()); k++) end += more[0].length;
      if (free(m.index, end)) hits.push({ kind, from: m.index, to: end });
      GIVEN_RE.lastIndex = end;
    }
  }
  return hits.sort((a, b) => a.from - b.from);
}

/** Every place some words appear in a line, in any case. */
export const findWords = words => { const w = String(words).trim().toLowerCase().replace(/\s+/g, ' ');
  return t => { const out = [], low = t.toLowerCase(); if (w.length < 2) return out; for (let i = low.indexOf(w); i >= 0; i = low.indexOf(w, i + w.length)) out.push({ kind: 'words', from: i, to: i + w.length }); return out; }; };

/** The lines of a page and the box around each match, in fractions of the page.
 *  find: what to look for in a line (findPersonal, or findWords for words a person typed).
 *  items: pdf.js text items ({ str, transform, width, height }); vp: { width, height, transform } of the page as shown. */
export function personalBoxes(items, vp, find = findPersonal) {
  const mul = (a, b) => [a[0] * b[0] + a[2] * b[1], a[1] * b[0] + a[3] * b[1], a[0] * b[2] + a[2] * b[3], a[1] * b[2] + a[3] * b[3], a[0] * b[4] + a[2] * b[5] + a[4], a[1] * b[4] + a[3] * b[5] + a[5]];
  const at = items.filter(i => i.str).map(i => { const m = mul(vp.transform, i.transform), tall = Math.hypot(m[2], m[3]) || i.height || 10, flat = Math.abs(m[1]) < Math.abs(m[0]) * 0.1;
    const wide = i.width * (Math.hypot(m[0], m[1]) / (Math.hypot(i.transform[0], i.transform[1]) || 1)); return { s: i.str, x: m[4], y: m[5], wide, tall, flat }; });
  const lines = [];
  for (const i of at) { const l = lines[lines.length - 1]; if (l && Math.abs(l.y - i.y) < Math.max(l.tall, i.tall) * 0.5 && i.x >= l.right - l.tall) { const gap = i.x - l.right; if (gap > i.tall * 0.2 && !/\s$/.test(l.t)) l.t += ' '; l.parts.push({ ...i, at: l.t.length }); l.t += i.s; l.right = i.x + i.wide; }
    else lines.push({ y: i.y, tall: i.tall, right: i.x + i.wide, t: i.s, parts: [{ ...i, at: 0 }] }); }
  const out = [];
  for (const l of lines) for (const h of find(l.t)) {
    const box = l.parts.filter(p => h.from < p.at + p.s.length && h.to > p.at).map(p => {
      const each = p.wide / p.s.length, a = Math.max(h.from - p.at, 0), b = Math.min(h.to - p.at, p.s.length);   // letters differ in width, so the box is a little wider than the words
      return { l: p.x + (a === 0 ? 0 : a - 1.5) * each, r: p.x + (b === p.s.length ? p.s.length : b + 1.5) * each, t: p.y - p.tall * 1.05, b: p.y + p.tall * 0.35 };
    });
    if (!box.length) continue;
    const x0 = Math.max(Math.min(...box.map(b => b.l)) - 1.5, 0), x1 = Math.min(Math.max(...box.map(b => b.r)) + 1.5, vp.width), y0 = Math.max(Math.min(...box.map(b => b.t)), 0), y1 = Math.min(Math.max(...box.map(b => b.b)), vp.height);
    if (x1 > x0 && y1 > y0) out.push({ kind: h.kind, words: l.t.slice(h.from, h.to), x: x0 / vp.width, y: y0 / vp.height, w: (x1 - x0) / vp.width, h: (y1 - y0) / vp.height });
  }
  return out;
}
