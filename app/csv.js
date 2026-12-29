import { toast } from './ui.js';

// Spreadsheet files (.csv). A cell that a spreadsheet would run as a formula gets an apostrophe in front, so a name or a
// note someone typed can't run when the file is opened. A plain number, negative or not, stays a number.
// The phone writes the same file: ListDownload.csv in K12StackCore. ios/.../ListDownloadTests.swift has the same cases.
const NUMBER = /^-?\d+(\.\d+)?$/;
export const safeCell = v => { const s = String(v ?? '').replace(/\0/g, ''); return !NUMBER.test(s) && /^[\s\uFEFF]*[=+\-@\uFF1D\uFF0B\uFF0D\uFF20]|^[\t\r\n]/.test(s) ? `'${s}` : s; };
const cell = v => `"${safeCell(v).replace(/"/g, '""')}"`;
/** The file's text: a mark so spreadsheets read accents right, the headings, then the rows. */
export const csvText = (columns, rows) => '\uFEFF' + [columns, ...rows].map(r => r.map(cell).join(',')).join('\r\n') + '\r\n';
/** Rows on the screen as a file, for a program outside K12 Stack. cols: [[heading, row => value]]. */
export function saveCsv(name, cols, rows) {
  const a = document.createElement('a'); a.href = URL.createObjectURL(new Blob([csvText(cols.map(c => c[0]), rows.map(r => cols.map(c => c[1](r))))], { type: 'text/csv' })); a.download = name; a.click();
  toast(`${rows.length} row${rows.length === 1 ? '' : 's'} saved to ${name}`, 'ok');
}
/** A file the server wrote as words (0690, 0832), saved to this computer. */
export function keepFile(name, text) {
  const l = document.createElement('a'); l.href = URL.createObjectURL(new Blob([text], { type: 'text/csv' })); l.download = String(name || 'file.csv').replace(/[^\w.-]+/g, '-'); l.click(); setTimeout(() => URL.revokeObjectURL(l.href), 1000);
}
