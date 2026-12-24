// Copies what the picture view says (app/class/words.js, 0692) into the iPhone app's core, so a child reads and hears the same words on
// both. Run it after changing them: node scripts/class-words.mjs. app/tests/young-children.test.mjs fails when the copy is old.
import { writeFileSync } from 'node:fs';
import { SAY, REASONS } from '../app/class/words.js';

const q = s => JSON.stringify(s);
export const place = new URL('../ios/Packages/K12StackCore/Sources/K12StackCore/PictureClassWords.swift', import.meta.url);
export const text = `// Made by scripts/class-words.mjs from app/class/words.js. Don't change it here.

enum PictureClassWords {
    /// Each thing the picture view says, in English and then Spanish.
    static let said: [String: [String]] = [
${Object.entries(SAY).map(([k, [en, es]]) => `        ${q(k)}: [${q(en)}, ${q(es)}],`).join('\n')}
    ]

    /// What the server may answer a child, in Spanish.
    static let reasons: [String: String] = [
${Object.entries(REASONS).map(([en, es]) => `        ${q(en)}: ${q(es)},`).join('\n')}
    ]
}
`;
if (process.argv[1] && import.meta.url.endsWith(process.argv[1].split('/').pop())) { writeFileSync(place, text); console.log('Wrote PictureClassWords.swift'); }
