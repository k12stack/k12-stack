// Any file to our sheets, on the person's own device (docs/design/start-your-district.md). A CSV, an Excel or Word file or a PDF
// becomes a plain table here. The server is asked which sheet it is with the column names we know and the SHAPE of the values,
// never a value and never a column name in the file's own words (match_file, 0542; sendable, 0562). Only the matched columns are ever sent. The phone does the same (ios K12StackCore SetupFiles).
export const TAKES = '.csv,.tsv,.txt,.xlsx,.xls,.docx,.pdf';
const MOST = 200000;

/** Comma, tab, semicolon or bar separated text to rows of cells. */
export function cells(text) {
  const t = text.replace(/^\uFEFF/, ''), first = t.slice(0, 5000), sep = ['\t', ';', '|', ','].map(s => [s, first.split(s).length]).sort((a, b) => b[1] - a[1])[0][0];
  const out = []; let row = [], cell = '', q = false;
  for (let i = 0; i < t.length; i++) { const c = t[i];
    if (q) { if (c === '"') { if (t[i + 1] === '"') { cell += '"'; i++; } else q = false; } else cell += c; }
    else if (c === '"' && !cell.trim()) { q = true; cell = ''; }
    else if (c === sep) { row.push(cell); cell = ''; }
    else if (c === '\n' || c === '\r') { if (c === '\r' && t[i + 1] === '\n') i++; row.push(cell); out.push(row); row = []; cell = ''; }
    else cell += c; }
  if (cell || row.length) { row.push(cell); out.push(row); }
  return out;
}
/** Lines of a PDF or a Word table: columns stand apart by a tab or a wide gap. */
export const gaps = text => String(text || '').split('\n').map(l => l.split(/\t|\s{3,}/).map(x => x.trim())).filter(r => r.some(Boolean));

const clean = v => String(v ?? '').replace(/\s+/g, ' ').trim().replace(/^'(?=[=+\-@])/, '');
const wordy = r => r.filter(c => /[a-z]/i.test(c) && !/@/.test(c) && c.length < 60).length;
/** Rows of cells to { headers, rows, skipped }: the line of column names is found under any title lines; blank lines, column
 *  names printed again on each page, and total lines are left out. exact: every row must have as many cells as the header. */
export function tableOf(raw, exact = false) {
  const all = raw.map(r => r.map(clean)); const width = Math.max(0, ...all.slice(0, 200).map(r => r.filter(Boolean).length));
  let at = -1, best = 0;
  all.slice(0, 40).forEach((r, i) => { const full = r.filter(Boolean), w = wordy(r), uniq = new Set(full.map(x => x.toLowerCase())).size;
    if (full.length < Math.min(2, width) || uniq < full.length * 0.6) return;
    const next = all[i + 1] || [], differs = next.some(c => /\d/.test(c)) ? 0.5 : 0, score = w / Math.max(1, width) + differs - i * 0.01 - r.filter(c => /^\d+([.,/-]\d+)*$/.test(c)).length / Math.max(1, width);
    if (score > best + 1e-9) { best = score; at = i; } });
  if (at < 0) return { headers: [], rows: [], skipped: [] };
  const seen = {}, headers = all[at].map((h, i) => { if (!h) return ''; const n = seen[h] = (seen[h] || 0) + 1; return n > 1 ? `${h} (${n})` : h; });
  const names = all[at].join('|').toLowerCase(), rows = [], skipped = [], want = all[at].filter(Boolean).length;
  all.slice(at + 1).forEach((r, i) => { const full = r.filter(Boolean), line = at + i + 2;
    if (!full.length) return;
    if (r.join('|').toLowerCase() === names) return;
    if (/^(grand |sub ?|report )?totals?\b/i.test(full[0]) || (full.length <= 2 && want > 3 && /^(page \d|printed|report (date|run)|total|count|end of)/i.test(full[0]))) { skipped.push({ line, why: 'a total or a page line' }); return; }
    if (exact && full.length !== want && r.length !== headers.length) { skipped.push({ line, why: 'its columns did not line up' }); return; }
    rows.push(Object.fromEntries(headers.map((h, n) => [h, r[n] ?? '']).filter(([h]) => h))); });
  if (rows.length > MOST) throw new Error('A file can hold up to 200,000 rows. Split this one.');
  return { headers: headers.filter(Boolean), rows, skipped };
}

/** The commonest shape under each column: letters as one a, digits as 9. This and sendable's names are all the server hears. */
export const shape = v => clean(v).slice(0, 40).replace(/[^\x00-\x7F]/g, 'a').replace(/[a-z]+/gi, 'a').replace(/\d/g, '9').replace(/[^a9@/.,:$()#+ -]/g, '.');
export function shapes(t) {
  const out = {};
  for (const h of t.headers) { const n = {}; let seen = 0;
    for (const r of t.rows) { if (!r[h]) continue; const s = shape(r[h]); n[s] = (n[s] || 0) + 1; if (++seen >= 200) break; }
    const top = Object.entries(n).sort((a, b) => b[1] - a[1])[0]; if (top) out[h] = top[0]; }
  return out;
}
const SSN = /(^|[\s,;:(])\d{3}-\d{2}-\d{4}([\s,;:).]|$)/;
/** Columns that hold what looks like Social Security numbers. An account code can start the same way, so account columns pass. */
export const secretColumns = t => t.headers.filter(h => !/account|budget|\bgl\b|code/i.test(h) && t.rows.some(r => SSN.test(r[h] || '')));

// ---------- what the server is told a column is called (0562) ----------
const plainName = h => String(h ?? '').toLowerCase().replace(/\[[^\]]*\]/g, '').replace(/[^a-z0-9]+/g, ' ').trim();   // as _norm_header
// Names that say identity, bank, card or sign-in numbers (as _header_refused): those columns stay here
const REFUSED = [[/(^| )(ssn|ssn[0-9]*|soc sec.*|social security.*|social|itin|taxpayer id.*|tax id( number| no)?$|ein|fein|tin|passport.*|visa number|alien.*number)( |$)/, 'identity numbers'],
  [/(^| )(routing.*|aba.*|iban|swift.*|bank account.*|direct deposit account.*|dd account.*|account no dd|card number|credit card.*|cvv|cvc|pin|password|passcode)( |$)/, 'bank, card or sign-in numbers']];
/** What each column is called when the server is asked: a name K12 Stack already knows (known_headers), part of one with the
 *  column's number, or "column 7". A file with no line of column names has a person's row there, and none of it is sent.
 *  Gives { sent: { their header: the name sent }, held: { their header: why it stays here } }. */
export function sendable(headers, known) {
  const names = new Set(known.names), sent = {}, held = {}, used = new Set();
  headers.forEach((h, i) => { const n = plainName(h); let s;
    if (names.has(n) && !used.has(n)) s = n;
    else { const no = REFUSED.find(([re]) => re.test(n)); if (no) { held[h] = no[1]; return; }
      const part = known.parts.find(p => ` ${n} `.includes(` ${p} `)); s = `${part || 'column'} ${i + 1}`; }
    used.add(s); sent[h] = s; });
  return { sent, held };
}

const name = (v, part) => { const s = clean(v), c = s.indexOf(','); if (c > 0) return part === 'last' ? s.slice(0, c).trim() : s.slice(c + 1).trim().split(' ')[0];
  const w = s.split(' '); return part === 'last' ? w.slice(1).join(' ') || w[0] : w[0]; };
/** Our rows from their rows. map: { ourColumn: { from: [their columns], how, value } }. A column nobody matched is never in them. */
export function applyMap(t, map, fixes = {}) {
  const cols = Object.entries(map).filter(([, m]) => m && (m.how === 'same' ? clean(m.value) : m.from?.length));
  return t.rows.map(r => { const o = {};
    for (const [c, m] of cols) { let v = m.how === 'same' ? clean(m.value) : m.how === 'join' ? m.from.map(h => clean(r[h])).filter(Boolean).join(' ') : ['first', 'last'].includes(m.how) ? name(r[m.from[0]], m.how) : clean(r[m.from[0]]);
      const f = fixes[c]?.[v.toLowerCase()]; if (f != null) v = f; if (v) o[c] = v; }
    return o; }).filter(o => Object.keys(o).some(k => map[k].how !== 'same'));
}
/** The rows with a required cell empty, found before anything is sent. */
export const holes = (rows, columns) => { const need = columns.filter(c => c.required).map(c => c.name);
  return rows.map((r, i) => ({ row: i + 1, missing: need.filter(c => !r[c]) })).filter(x => x.missing.length); };

/** A picked file to its tables: [{ name, headers, rows, skipped, unsure }]. Nothing leaves the device. */
export async function readTables(file, say = () => {}) {
  if (!file?.size) throw new Error('That file is empty.');
  const ext = file.name.toLowerCase().match(/\.([a-z]+)$/)?.[1];
  if (['csv', 'tsv', 'txt'].includes(ext)) return [{ name: file.name, ...tableOf(cells(await file.text())) }];
  if (['xlsx', 'xls'].includes(ext)) {
    const X = await import('./vendor/xlsx-0.18.5.mjs'), wb = X.read(await file.arrayBuffer(), { type: 'array', cellDates: true });
    return wb.SheetNames.map(n => { const s = wb.Sheets[n];
      for (const k in s) if (k[0] !== '!' && s[k].t === 'd') { s[k].w = new Date(s[k].v.getTime() + 43200000).toISOString().slice(0, 10); }   // a date is written the same way whatever the sheet shows
      return { name: n, ...tableOf(X.utils.sheet_to_json(s, { header: 1, raw: false, defval: '' })) }; }).filter(t => t.rows.length && t.name !== 'How to use');
  }
  if (['pdf', 'docx'].includes(ext)) {
    const { readDocument } = await import('./doc-read.js'), d = await readDocument(file, say);
    const lines = gaps(d.text), n = {}; lines.forEach(r => { if (r.length > 1) n[r.length] = (n[r.length] || 0) + 1; });
    const t = tableOf(lines.filter(r => r.length > 1), true);
    return t.rows.length ? [{ name: file.name, ...t, unsure: ext === 'pdf' }] : [];
  }
  throw new Error('K12 Stack takes a CSV, an Excel or Word file, or a PDF. Save this one as one of those.');
}
/** CSV text, with a leading = + - @ made harmless. */
export function csv(columns, rows) {
  const cell = v => { let s = v == null ? '' : typeof v === 'object' ? JSON.stringify(v) : String(v); if (/^[=+\-@\t\r]/.test(s) && !/^-?[\d.,]+$/.test(s)) s = "'" + s; return /[",\n\r]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s; };
  return [columns.map(cell).join(','), ...rows.map(r => columns.map(c => cell(r[c])).join(','))].join('\r\n') + '\r\n';
}
