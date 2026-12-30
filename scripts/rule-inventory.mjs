// Which laws the app and the database cite, and whether each is in the legal baseline (work order 2026-12-01, task 9).
//   node scripts/rule-inventory.mjs            writes docs/audits/rule-coverage.md
//   node scripts/rule-inventory.mjs --check    fails if a citation appears that is neither in the baseline nor in
//                                              core/tests/rule_coverage.baseline.json (the known gaps, from before Dec 29, 2026)
//                                              nor in core/tests/law_sources.json
// core/tests/law_sources.json holds each law somebody opened and read: its official page, the day, and what it says in plain words. A law in it needs no
// agreement from the owner ("If it is law, law is auto approved and doesn't need my yes", Dec 29, 2026). It says a source was read, never that a lawyer
// confirmed a reading: that is each district's own counsel (docs/counsel). HELD are laws he took out until the official page has been checked.
// The baseline is docs/knowledge-base/legal-governance/data/texas-baseline-rules.json, loaded by 0068. Citations are
// compared at section level (TEC 44.031(a) and Tex. Educ. Code § 44.031 are the same section). This adds no rule
// to the baseline; that follows the knowledge base's GOVERNANCE.md and is the owner's decision.
import { readFileSync, writeFileSync, readdirSync, statSync } from 'node:fs';
import { join, relative } from 'node:path';

const root = new URL('..', import.meta.url).pathname;
const BASELINE = 'docs/knowledge-base/legal-governance/data/texas-baseline-rules.json';
const KNOWN = 'core/tests/rule_coverage.baseline.json';
const SOURCES = 'core/tests/law_sources.json';
const HELD = ['Educ. Code § 7.057'];
// Pages of a legislature, a court, a code office or an agency. A private copy of a statute isn't one.
const OFFICIAL = /^https:\/\/([a-z0-9-]+\.)*(gov|legis\.texas\.gov|texas\.gov|capitol\.texas\.gov|sos\.state\.tx\.us|state\.tx\.us|mil)\//;
const OUT = 'docs/audits/rule-coverage.md';
const SKIP = /(0068_legal_baseline_data|\d{4}_legal_baseline_tx_[0-9_]+|\d{4}_retention_series_[a-z_]+)\.sql$/;   // each baseline version's own load and the retention schedules' own text, not uses of a rule

const CODES = [
  ['Loc. Gov\'t Code', String.raw`(?:Tex\.?\s*)?(?:Loc(?:al|\.)\s*Gov(?:'t|’t|ernment|\.)\s*Code|LGC)`],
  ['Educ. Code', String.raw`(?:Tex(?:as|\.)?\s*)?(?:Educ(?:ation|\.)\s*Code|TEC)`],
  ['Gov\'t Code', String.raw`(?:Tex(?:as|\.)?\s*)?Gov(?:'t|’t|ernment|\.)\s*Code`],
  ['Fam. Code', String.raw`(?:Tex(?:as|\.)?\s*)?Fam(?:ily|\.)\s*Code`],
  ['Lab. Code', String.raw`(?:Tex(?:as|\.)?\s*)?Lab(?:or|\.)\s*Code`],
  ['Health & Safety Code', String.raw`(?:Tex(?:as|\.)?\s*)?Health\s*(?:&|and)\s*Safety\s*Code`],
  ['Penal Code', String.raw`(?:Tex(?:as|\.)?\s*)?Penal\s*Code`],
];
const SECTION = String.raw`\s*(?:Ann\.\s*)?(?:§{1,2}\s*|sec(?:tion|\.)\s*)?(\d+[A-Z]?\.\d+[A-Za-z]?)((?:\s*,\s*(?:§\s*)?\d+[A-Z]?\.\d+[A-Za-z]?)*)`;

function cites(text) {
  const out = new Set();
  // Local Government Code first, so "Loc. Gov't Code" isn't also read as "Gov't Code"
  let rest = text;
  for (const [name, re] of CODES) {
    rest = rest.replace(new RegExp(re + SECTION, 'gi'), (_, a, more) => {
      out.add(`${name} § ${a}`);
      for (const m of (more || '').matchAll(/(\d+[A-Z]?\.\d+[A-Za-z]?)/g)) out.add(`${name} § ${m[1]}`);
      return ' ';
    });
  }
  for (const m of rest.matchAll(/\b(\d{1,2})\s*TAC\s*(?:§{1,2}\s*|ch(?:apter|\.)\s*)?(\d+(?:\.\d+)?)/gi)) out.add(`${m[1]} TAC § ${m[2]}`);
  for (const m of rest.matchAll(/\b(\d{1,2})\s*(?:C\.F\.R\.|CFR)\s*(?:§{1,2}\s*|Part\s*)?(\d+(?:\.\d+)?)/gi)) out.add(`${m[1]} CFR § ${m[2]}`);
  for (const m of rest.matchAll(/\b(\d{1,2})\s*U\.S\.C\.?\s*§{0,2}\s*(\d+[a-z]?)/gi)) out.add(`${m[1]} U.S.C. § ${m[2]}`);
  for (const m of rest.matchAll(/\b([HS])\.?\s?B\.?\s(\d{2,4})\b/g)) out.add(`${m[1]}.B. ${m[2]}`);
  return out;
}

function files(dir, keep) {
  return readdirSync(join(root, dir)).flatMap(f => {
    const p = join(dir, f);
    if (statSync(join(root, p)).isDirectory()) return /tests?$/.test(f) ? [] : files(p, keep);
    return keep.test(p) && !SKIP.test(p) ? [p] : [];
  });
}

// What the baseline covers
const baseline = new Set();
for (const r of JSON.parse(readFileSync(join(root, BASELINE), 'utf8')).rules ?? JSON.parse(readFileSync(join(root, BASELINE), 'utf8')))
  for (const c of cites(String(r.citation || ''))) baseline.add(c);

// What the code cites, and where
const where = new Map();
for (const p of [...files('app', /\.js$/), ...files('supabase/migrations', /\.sql$/)]) {
  readFileSync(join(root, p), 'utf8').split('\n').forEach((line, i) => {
    for (const c of cites(line)) { if (!where.has(c)) where.set(c, []); where.get(c).push(`${p}:${i + 1}`); }
  });
}
const byKey = (a, b) => a.localeCompare(b, 'en', { numeric: true });
const inBase = [...where.keys()].filter(c => baseline.has(c)).sort(byKey);
const notInBase = [...where.keys()].filter(c => !baseline.has(c)).sort(byKey);
const unused = [...baseline].filter(c => !where.has(c)).sort(byKey);

if (process.argv.includes('--check')) {
  const known = new Set(JSON.parse(readFileSync(join(root, KNOWN), 'utf8')));
  const held = HELD.filter(c => where.has(c));
  if (held.length) { console.error('Taken out until the official page has been checked: ' + held.map(c => `${c}  (${where.get(c)[0]})`).join(', ')); process.exit(1); }
  const read = JSON.parse(readFileSync(join(root, SOURCES), 'utf8')), today = new Date().toISOString().slice(0, 10);
  const bad = read.filter(r => !OFFICIAL.test(r.source || '') || !/^\d{4}-\d\d-\d\d$/.test(r.read_on || '') || r.read_on > today || (r.says || '').trim().length < 20 || /counsel (has )?(confirmed|approved)/i.test(r.says));
  if (bad.length) { console.error(`In ${SOURCES}, each law needs its official page, the day it was read and what it says, and never that counsel confirmed it:\n` + bad.map(r => '  ' + r.citation).join('\n')); process.exit(1); }
  const sourced = new Set(read.map(r => r.citation));
  const fresh = notInBase.filter(c => !known.has(c) && !sourced.has(c));
  if (fresh.length) {
    console.error('New citations that are not in the legal baseline:\n' + fresh.map(c => `  ${c}  (${where.get(c)[0]})`).join('\n') +
      `\nOpen the law on its official page, then add it to ${SOURCES} with the page, the day you read it and what it says. A law you can't open stays out.`);
    process.exit(1);
  }
  console.log(`Citations: ${inBase.length} in the baseline, ${notInBase.filter(c => sourced.has(c)).length} read at their source, ${notInBase.filter(c => !sourced.has(c)).length} older ones, none new.`);
  process.exit(0);
}

const loc = c => { const w = where.get(c); return w.slice(0, 3).map(x => '`' + x + '`').join(', ') + (w.length > 3 ? ` and ${w.length - 3} more` : ''); };
const md = `# Citation coverage

Generated by \`node scripts/rule-inventory.mjs\` (work order 2026-12-01, task 9). Do not edit by hand.

Every law the app (\`app/\`) and the database (\`supabase/migrations/\`) cite, at section level, compared with the
legal baseline (\`${BASELINE}\`, loaded by \`0068\`). A citation that isn't in the baseline is a rule a district can't
see or configure from Legal & Compliance. **Deciding which become baseline rules is the owner's call**, made by the
knowledge base's GOVERNANCE.md procedure; this report adds nothing to the baseline.

| | Count |
|---|---|
| Cited and in the baseline | ${inBase.length} |
| Cited and **not** in the baseline | ${notInBase.length} |
| In the baseline and cited nowhere in the app or migrations | ${unused.length} |

## Cited and not in the baseline
| Citation | Where (first three) |
|---|---|
${notInBase.map(c => `| ${c} | ${loc(c)} |`).join('\n')}

## Cited and in the baseline
| Citation | Where (first three) |
|---|---|
${inBase.map(c => `| ${c} | ${loc(c)} |`).join('\n')}

## In the baseline and cited nowhere in the app or migrations
These may still be enforced through \`legal_rules\` and the settings registry; the scan only reads citations in text.

${unused.map(c => `- ${c}`).join('\n')}
`;
writeFileSync(join(root, OUT), md);
console.log(`wrote ${OUT}: ${inBase.length} in the baseline, ${notInBase.length} not, ${unused.length} baseline-only`);
