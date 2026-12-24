// Copies the website's Spanish word lists (app/spanish-words.js, app/spanish-staff.js) and the cases both apps are held to into the
// iPhone app, so the two say the same. Run it after changing any of them: node scripts/spanish-words.mjs
// app/tests/spanish.test.mjs fails when a copy is out of date.
import { readFileSync, writeFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';
import families from '../app/spanish-words.js';
import staff from '../app/spanish-staff.js';

const core = new URL('../ios/Packages/K12StackCore/', import.meta.url);
const raw = s => `#"""\n${s.trim()}\n"""#`;
const cases = JSON.parse(readFileSync(new URL('../app/tests/spanish-cases.json', import.meta.url), 'utf8'));
const one = s => '#"' + s + '"#';
export const files = {
  'Sources/K12StackCore/SchoolSpanishWords.swift': `// Made by scripts/spanish-words.mjs from app/spanish-words.js and app/spanish-staff.js. Don't change it here.
// NOT YET READ BY A PERSON WHO SPEAKS SPANISH NATIVELY.
enum SchoolSpanishWords {
    static let families = ${raw(families)}

    static let staff = ${raw(staff)}
}
`,
  'Tests/K12StackCoreTests/SpanishCases.swift': `// Made by scripts/spanish-words.mjs from app/tests/spanish-cases.json. Don't change it here.
enum SpanishCases {
    static let say: [(english: String, spanish: String)] = [
${cases.say.map(([a, b]) => `        (${one(a)}, ${one(b)}),`).join('\n')}
    ]
    static let kept: [String] = [
${cases.kept.map(a => `        ${one(a)},`).join('\n')}
    ]
}
`,
};
export const place = name => new URL(name, core);
if (import.meta.url === pathToFileURL(process.argv[1] || '').href) for (const [name, text] of Object.entries(files)) { writeFileSync(place(name), text); console.log(name); }
