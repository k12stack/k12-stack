// Spreadsheet files (.csv). A cell that a spreadsheet would run as a formula gets an apostrophe in front, so a name or a
// note someone typed can't run when the file is opened. A plain number, negative or not, stays a number.
// The phone writes the same file: ListDownload.csv in K12StackCore. ios/.../ListDownloadTests.swift has the same cases.
const NUMBER = /^-?\d+(\.\d+)?$/;
export const safeCell = v => { const s = String(v ?? '').replace(/\0/g, ''); return !NUMBER.test(s) && /^[\s\uFEFF]*[=+\-@\uFF1D\uFF0B\uFF0D\uFF20]|^[\t\r\n]/.test(s) ? `'${s}` : s; };
const cell = v => `"${safeCell(v).replace(/"/g, '""')}"`;
/** The file's text: a mark so spreadsheets read accents right, the headings, then the rows. */
export const csvText = (columns, rows) => '\uFEFF' + [columns, ...rows].map(r => r.map(cell).join(',')).join('\r\n') + '\r\n';
