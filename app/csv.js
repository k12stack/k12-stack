import { toast } from './ui.js';

/** Rows on the screen as a spreadsheet file, for a program outside K12 Stack. cols: [[heading, row => value]].
 *  A value that a spreadsheet would run as a formula is kept as text. */
export const csvText = (cols, rows) => [cols.map(c => c[0]), ...rows.map(r => cols.map(c => c[1](r)))].map(line => line.map(v => {
  const s = String(v ?? ''), t = /^[=+@\t\r]|^-(?![\d.]+$)/.test(s) ? "'" + s : s;
  return /[",\n\r]/.test(t) ? `"${t.replace(/"/g, '""')}"` : t; }).join(',')).join('\n') + '\n';
export function saveCsv(name, cols, rows) {
  const a = document.createElement('a'); a.href = URL.createObjectURL(new Blob([csvText(cols, rows)], { type: 'text/csv' })); a.download = name; a.click();
  toast(`${rows.length} row${rows.length === 1 ? '' : 's'} saved to ${name}`, 'ok');
}
