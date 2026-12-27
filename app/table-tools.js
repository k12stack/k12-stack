// What a table on the screen can do: search, filter, sort by any heading, show the rest. Loaded the first time one is used.
function runTable(box) {
  const q = (box.querySelector('[data-tq]')?.value || '').trim().toLowerCase().split(/\s+/).filter(Boolean);
  const fs = [...box.querySelectorAll('[data-tcol]')].filter(s => s.value).map(s => [+s.dataset.tcol, s.value]);
  const all = box.dataset.all === '1', limit = +box.dataset.limit || 100;
  let match = 0, shown = 0;
  const rows = box.querySelectorAll(':scope > .tablewrap > table > tbody > tr');
  for (const tr of rows) {
    const ok = q.every(w => (tr.dataset.ts || '').includes(w)) && fs.every(([i, v]) => tr.cells[i]?.dataset.f === v);
    if (ok) match++;
    const vis = ok && (all || match <= limit);
    tr.hidden = !vis; tr.dataset.no = ok ? '' : 1;
    if (vis) shown++;
  }
  const filtered = q.length || fs.length;
  const count = box.querySelector('[data-tcount]');
  if (count) count.textContent = shown < match ? `Showing ${shown} of ${match}${filtered ? ' matching' : ''}` : filtered ? `${match} of ${rows.length} match` : `${rows.length} rows`;
  const none = box.querySelector('[data-tnone]');
  if (none) none.hidden = match > 0;
  const more = box.querySelector('[data-tmore]');
  if (more) { more.hidden = shown >= match; more.textContent = `Show all ${match}`; }
}

// What a cell sorts by: a date, a number or money, or its words.
const MONEY = /^[-(]?\$?-?[\d,]+(\.\d+)?%?\)?$/;
const value = td => { let t = td?.textContent || ''; td?.querySelectorAll('.nodl').forEach(w => (t = t.replace(w.textContent, ''))); t = t.trim(); if (!t) return null;
  if (MONEY.test(t)) return (/^[-(]|\$-/.test(t) ? -1 : 1) * +t.replace(/[^\d.]/g, '');
  const d = /^[A-Z][a-z]{2} \d{1,2}, \d{4}/.test(t) ? Date.parse(t) : NaN; return Number.isNaN(d) ? t.toLowerCase() : d; };
export function sortBy(th) {
  const tb = th.closest('table').tBodies[0], i = th.cellIndex, was = th.getAttribute('aria-sort'), rows = [...tb.rows], key = new Map(rows.map(r => [r, value(r.cells[i])]));
  const nums = rows.some(r => typeof key.get(r) === 'number'), down = was ? was === 'ascending' : nums;
  rows.sort((x, y) => { const a = key.get(x), b = key.get(y); if (a === null || b === null) return (a === null) - (b === null);   // blanks last, whichever way
    const n = typeof a === 'number' && typeof b === 'number' ? a - b : String(a).localeCompare(String(b), undefined, { numeric: true }); return down ? -n : n; });
  tb.append(...rows);
  for (const h of th.parentNode.children) h.removeAttribute('aria-sort'); th.setAttribute('aria-sort', down ? 'descending' : 'ascending');
  const box = th.closest('[data-tbox]'); if (box) runTable(box);
}
export function use(kind, el, key) {
  const th = el.closest('th[tabindex]'), box = el.closest('[data-tbox]');
  if (th && !el.closest('button, a, input') && (kind === 'click' || (kind === 'keydown' && (key === 'Enter' || key === ' ')))) return sortBy(th);
  if (!box) return;
  if ((kind === 'input' || kind === 'change') && el.matches('[data-tq], [data-tcol]')) runTable(box);
  if (kind === 'click' && el.closest('[data-tmore]')) { box.dataset.all = '1'; runTable(box); }
}
