#!/usr/bin/env node
// Turns TEA's machine-readable TEKS (CASE JSON package or CASE CSV, downloaded from https://teks.texasgateway.org with the
// district's account) into a CSV for the standards import (Core › Import › Standards, or Teaching and Learning › TEKS).
// Usage: node scripts/teks_to_csv.mjs <tea-file.json|csv> [subject] > standards.csv
import { readFileSync } from 'node:fs';
import { parseCasePackage, parseCaseCsv, toCsv } from '../app/teks.js';
import { parseCSV } from '../stacks/rentals/index.js';

const [file, subject] = process.argv.slice(2);
if (!file) { console.error('Usage: node scripts/teks_to_csv.mjs <tea-file.json|csv> [subject] > standards.csv'); process.exit(2); }
const text = readFileSync(file, 'utf8');
const r = /\.json$/i.test(file) ? parseCasePackage(JSON.parse(text)) : parseCaseCsv(parseCSV(text), { subject });
process.stdout.write(toCsv(r.rows));
console.error(`${r.document.title || file}: ${r.counts.knowledge_skill} knowledge and skills, ${r.counts.student_expectation} student expectations, ${r.counts.breakout} breakouts`);
for (const w of r.warnings) console.error('Note: ' + w);
