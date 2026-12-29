// A list a person can open in Excel. A cell that starts like a formula is kept as text, and a comma, quote or new line is quoted.
export const cell = v => { const s = String(v ?? '').replace(/^([=+@]|-(?![\d.]))/, "'$1"); return /[",\n]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s; };
export const csv = rows => '\ufeff' + rows.map(r => r.map(cell).join(',')).join('\n') + '\n';
export const saveSheet = (name, rows) => Object.assign(document.createElement('a'), { href: URL.createObjectURL(new Blob([csv(rows)], { type: 'text/csv' })), download: name }).click();
/** A real spreadsheet file (.xlsx) with several sheets: sheets are { name, rows }, and numbers stay numbers. Words that start like a formula stay words. */
export async function bookBytes(sheets) {
  const X = await import('./vendor/xlsx-0.18.5.mjs'), wb = X.utils.book_new();
  for (const { name, rows } of sheets) {
    const ws = X.utils.aoa_to_sheet(rows), wide = Math.max(1, ...rows.map(r => r.length));
    ws['!cols'] = Array.from({ length: wide }, (_, i) => ({ wch: Math.min(48, Math.max(10, ...rows.slice(0, 500).map(r => r.length === 1 ? 0 : String(r[i] ?? '').length + 2))) }));
    for (const k of Object.keys(ws)) if (ws[k]?.t === 'n' && !Number.isInteger(ws[k].v)) ws[k].z = '#,##0.00'; else if (ws[k]?.t === 'n' && Math.abs(ws[k].v) >= 1000) ws[k].z = '#,##0';
    X.utils.book_append_sheet(wb, ws, name.replace(/[\\/?*[\]:]/g, ' ').slice(0, 31));
  }
  return new Uint8Array(X.write(wb, { type: 'array', bookType: 'xlsx' }));
}
export async function saveBook(name, sheets) {
  const url = URL.createObjectURL(new Blob([await bookBytes(sheets)], { type: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet' }));
  Object.assign(document.createElement('a'), { href: url, download: name }).click(); setTimeout(() => URL.revokeObjectURL(url), 60000);
}
