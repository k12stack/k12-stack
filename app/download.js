// Downloading a list (0368). The file is made here from the rows already drawn on the screen, those the search box and
// filters leave in, so it can hold nothing the person can't see. The server is asked first (log_list_download): it says no
// to lists of students and restricted fields, and writes who, which list and how many rows to the audit log. No yes, no file.
import { zone } from './today.js';
import { dl, rpc, toast } from './ui.js';
import { csvText } from './csv.js';

// The screens whose lists may be downloaded; anywhere else no button is drawn. The server's own list decides
// (_list_download_offered), and app/tests/download.test.mjs checks that they match. A new screen is added to all three on
// purpose, once someone has read what it shows.
export const OFFERED = {
  core: ['Org chart', 'Job titles', 'Approval paths', 'Stacks'],
  work_orders: ['Overview', 'Work orders', 'Assets and PM', 'Parts', 'Inspections', 'Cleanliness', 'Campus health'],
  facility_rentals: ['Overview', 'Venues', 'Blackouts', 'Organizations'],
  projects: ['Overview', 'Projects', 'Funding', 'Change orders', 'Pay applications', 'RFIs and submittals', 'Board report'],
  energy: ['Command center', 'Accounts and meters', 'Bills', 'Budget and forecast'],
  business_office: ['Overview', 'Budget', 'Chart of accounts', 'Requisitions', 'Purchase orders', 'Contracts', 'Procurements', 'Vendors', 'Inventory', 'Accounts payable', 'Payment runs', 'Journal', 'General ledger', 'Financial statements', 'Year end', 'Capital assets', 'Old checks', 'Leases', 'Debt', 'Investments', 'Grants', 'Working papers', 'Board report', 'Contract review', 'Reports'],
  technology: ['Equipment', 'Replacement plan', 'Supplies', 'Purchasing'],
  planning_funding: ['Overview', 'Priorities', 'Plans', 'Funding', 'Progress', 'Reviews', 'Grants', 'Compliance', 'Requirement library', 'What the law asks'],
  governance: ['Calendar', 'Meetings', 'Agendas', 'Directives', 'Policies', 'Policy audit', 'Law changes', 'Training'],
  hr: ['Jobs', 'Calendars'],
  transportation: ['Fleet', 'State reports', 'What the rules ask'],
  safety: ['What the rules ask'],
};
/** Any other screen, one added later included, counts as naming or describing people (stacks/private-screens.js has the known ones). */
export const isPrivate = (stack, view) => !(Object.hasOwn(OFFERED, stack) && OFFERED[stack].includes(view));
let here = {};
/** Called as each screen opens: is this one whose lists may be downloaded? */
export function offer(stack, view, staff) {
  here = { stack, view };
  dl.on = !!staff && !isPrivate(stack, view);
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
  const { view } = here, { columns, rows } = readTable(t);
  if (!rows.length) return toast('No rows match, so there is nothing to download.', 'bad');
  btn.disabled = true;
  try {
    await saveCsv(view, columns, rows);
  } catch (e) { toast(e.message, 'bad'); } finally { btn.disabled = false; }
}
/** Asks the server, then hands over the file. `name` names the file; `screen` is the screen the list is on. */
export async function saveCsv(name, columns, rows, screen = here.view) {
  await rpc('log_list_download', { p_stack: here.stack, p_screen: screen, p_columns: columns, p_rows: rows.length });
  const url = URL.createObjectURL(new Blob([csvText(columns, rows)], { type: 'text/csv;charset=utf-8' }));
  const a = Object.assign(document.createElement('a'), { href: url, download: `${name.toLowerCase().replace(/[^a-z0-9]+/g, '-')}-${new Date().toLocaleDateString('en-CA', { timeZone: zone.tz })}.csv` });
  document.body.append(a); a.click(); a.remove(); setTimeout(() => URL.revokeObjectURL(url), 5000);
  toast(`${rows.length} ${rows.length === 1 ? 'row' : 'rows'} downloaded. The download is in the audit log.`, 'ok');
}
if (typeof document !== 'undefined') document.addEventListener('click', e => { const b = e.target.closest?.('[data-tdl]'); if (b) download(b); });
