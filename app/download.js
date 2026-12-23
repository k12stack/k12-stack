// Downloading a list (0368). The file is made here from the rows already drawn on the screen, those the search box and
// filters leave in, so it can hold nothing the person can't see. The server is asked first (log_list_download): it says no
// to lists of students and restricted fields, and writes who, which list and how many rows to the audit log. No yes, no file.
import { dl, rpc, toast } from './ui.js';
import { csvText } from './csv.js';

// The screens whose lists are never downloaded, so no button is drawn there. The server's own list decides
// (_list_download_why_not); app/tests/download.test.mjs checks that the two match.
export const NEVER = {
  student_records: '*', learning: '*', elevate: '*',
  transportation: ['Riders', 'Special transportation', 'Incidents', 'Trips'],
  safety: ['Incidents', 'Events', 'Threat teams', 'Today'],
  hr: ['Clearances', 'Relations', 'Leave', 'Onboarding', 'Hiring', 'Pay rates'],
  business_office: ['Payroll', 'Pay runs', 'Payroll setup'],
  campus: ['Absences', 'My team', 'My HR', 'My profile'],
  governance: ['Closed sessions', 'Trustee questions'],
  public_information: ['Review', 'Discovery', 'Legal'],
  core: ['Security', 'Backups', 'Sign-in', 'Access', 'Connections', 'Integrations'],
};
let here = {};
/** Called as each screen opens: is this one whose lists may be downloaded? */
export function offer(stack, view, staff) {
  here = { stack, view };
  const no = NEVER[stack];
  dl.on = !!staff && no !== '*' && !(no || []).includes(view);
}

// .nodl marks words a file leaves out, such as who a device is assigned to: it can be a student
const SKIP = 'button, input, select, textarea, svg, script, style, .tsr, .ck-sr, .nodl, [hidden]';
const BLOCK = /^(DIV|P|LI|BR|SMALL|DT|DD|TR)$/;
// A cell's words as they read on the screen: its buttons left out, and a line under another line set off by a semicolon
export function cellText(cell) {
  let out = '';
  const walk = n => { for (const c of n.childNodes) {
    if (c.nodeType === 3) { out += c.data; continue; }
    if (c.nodeType !== 1 || c.matches(SKIP)) continue;
    if (BLOCK.test(c.nodeName)) out += '\n';
    walk(c);
    if (BLOCK.test(c.nodeName)) out += '\n';
  } };
  walk(cell);
  return out.split('\n').map(x => x.replace(/\s+/g, ' ').trim()).filter(Boolean).join('; ');
}
const plain = s => /^-?\$?-?[\d,]+(\.\d+)?$/.test(s) ? s.replace(/[$,]/g, '') : s;   // an amount as a number a spreadsheet can add

/** The columns and rows of a table on the screen: {columns, rows}. Columns that hold only buttons are left out. */
export function readTable(t) {
  const heads = [...t.tHead.rows[0].cells], trs = [...t.tBodies[0].rows].filter(tr => !tr.dataset.no);
  const all = trs.map(tr => heads.map((h, i) => { const s = tr.cells[i] ? cellText(tr.cells[i]) : ''; return h.classList.contains('num') ? plain(s) : s; }));
  let extra = 0;
  const cols = heads.map((h, i) => ({ i, name: cellText(h) })).filter(c => c.name || all.some(r => r[c.i]))
    .map(c => ({ ...c, name: c.name || (++extra === 1 ? 'More' : `More ${extra}`) }));
  return { columns: cols.map(c => c.name), rows: all.map(r => cols.map(c => r[c.i])) };
}

export async function download(btn) {
  const t = (btn.closest('[data-tbox]') || btn.closest('p')?.previousElementSibling)?.querySelector('table');
  if (!t) return;
  const { stack, view } = here, { columns, rows } = readTable(t);
  if (!rows.length) return toast('No rows match, so there is nothing to download.', 'bad');
  btn.disabled = true;
  try {
    await rpc('log_list_download', { p_stack: stack, p_screen: view, p_columns: columns, p_rows: rows.length });
    const url = URL.createObjectURL(new Blob([csvText(columns, rows)], { type: 'text/csv;charset=utf-8' }));
    const a = Object.assign(document.createElement('a'), { href: url, download: `${view.toLowerCase().replace(/[^a-z0-9]+/g, '-')}-${new Date().toLocaleDateString('en-CA')}.csv` });
    document.body.append(a); a.click(); a.remove(); setTimeout(() => URL.revokeObjectURL(url), 5000);
    toast(`${rows.length} ${rows.length === 1 ? 'row' : 'rows'} downloaded. The download is in the audit log.`, 'ok');
  } catch (e) { toast(e.message, 'bad'); } finally { btn.disabled = false; }
}
if (typeof document !== 'undefined') document.addEventListener('click', e => { const b = e.target.closest?.('[data-tdl]'); if (b) download(b); });
