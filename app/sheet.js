// A list a person can open in Excel. A cell that starts like a formula is kept as text, and a comma, quote or new line is quoted.
export const cell = v => { const s = String(v ?? '').replace(/^([=+@]|-(?![\d.]))/, "'$1"); return /[",\n]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s; };
export const csv = rows => '\ufeff' + rows.map(r => r.map(cell).join(',')).join('\n') + '\n';
export const saveSheet = (name, rows) => Object.assign(document.createElement('a'), { href: URL.createObjectURL(new Blob([csv(rows)], { type: 'text/csv' })), download: name }).click();
