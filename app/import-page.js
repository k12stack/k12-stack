// Bulk import, on every stack's menu: load a whole sheet through the same rules as the screens. Loaded when it is opened.
import { sb, $, main, esc, rpc, sel, toast, bind, table, pill, head, card, visitor, problem, plainError } from './ui.js';
import { IMPORT_KINDS } from './stacks.js';

export async function importPage({ stack }, state, render) {
  let kinds = await sel('import_kinds', 'kind,title,description,who,columns,sort,in_pieces', q => q.order('sort'));
  if (IMPORT_KINDS[stack]) kinds = kinds.filter(k => IMPORT_KINDS[stack].includes(k.kind));
  const k = kinds.find(x => x.kind === state.importKind) || kinds[0];
  if (!k) { main().innerHTML = head('Bulk import', 'Nothing to load here.'); return; }
  state.importKind = k.kind;
  const ours = visitor && await rpc('made_up_rows', { p_kind: k.kind }).catch(() => null);
  main().innerHTML = head('Bulk import', 'Load a whole sheet at once. <b>Check</b> runs every row through the same rules as the screens and saves nothing. <b>Load</b> saves only if every row passes. You can load only what you could enter by hand.',
      `<a class="btn ghost" href="/templates/k12-stack-import-templates.xlsx" download>All templates (Excel)</a>`) +
    card('', `<form class="row"><label>What to load<select id="kind">${kinds.map(x => `<option value="${x.kind}" ${x.kind === k.kind ? 'selected' : ''}>${esc(x.title)}</option>`).join('')}</select></label>
        <button class="ghost" id="tpl" type="button">Download CSV template</button></form>
        <p>${esc(k.description)} <span class="muted">Who can load it: ${esc(k.who)}.</span></p>
        ${table(k.columns, [{ h: 'Column', html: c => `<code>${esc(c.name)}</code>` }, { h: 'Required', html: c => c.required ? pill('Required', 'warn') : '' }, { h: 'Type', k: 'type' }, { h: 'Help', k: 'help' }, { h: 'Example', k: 'example' }])}`) +
    (visitor ? card('Upload', `<p>${ours ? 'Load our made-up rows to see how it works.' : 'There are no made-up rows for this sheet. Try <b>Schools and buildings</b> or <b>Vendors</b>.'} The demo doesn't take a file of your own, so nobody's real records end up here.</p>
        <p class="row"><button class="ghost" id="check" ${ours ? '' : 'disabled'}>Check our ${ours?.length || ''} rows</button><button class="primary" id="load" disabled>Load</button></p>
        <p class="small">To check a list of your own, <a href="#/setup">set up a practice district</a>. It reads the file on your device and never sends what is in its rows.</p><div id="result" role="status"></div>`) :
    card('Upload', `<p>Your export has other column names, or is a Word file or a PDF? <a href="#/setup/${stack}/${k.kind}">Match its columns</a>.</p><form class="row"><label>Sheet (CSV or Excel)<input type="file" id="file" accept=".csv,.xlsx,.xls"></label>
          <button class="ghost" id="check" disabled>Check</button><button class="primary" id="load" disabled>Load</button></form><div id="result" role="status"></div>`)) + '<div id="loads"></div>';
  const big = await import('./loads.js'); big.loadsCard($('#loads'));
  bind('#kind', 'change', async (e, s) => { state.importKind = s.value; await render(); });
  bind('#tpl', 'click', () => {
    const line = vals => vals.map(v => /[",\n]/.test(v) ? `"${v.replace(/"/g, '""')}"` : v).join(',');
    const blob = new Blob([line(k.columns.map(c => c.name)) + '\n' + line(k.columns.map(c => c.example)) + '\n'], { type: 'text/csv' });
    Object.assign(document.createElement('a'), { href: URL.createObjectURL(blob), download: `${k.kind}.csv` }).click();
  });
  let rows = ours || null, fname = ours ? 'made-up rows' : null;
  $('#file')?.addEventListener('change', async e => {
    const f = e.target.files[0]; if (!f) return;
    fname = f.name;
    try {
      rows = await readSheet(f, k.title); const large = rows.length > big.BIG;
      $('#result').innerHTML = `<p>${rows.length} rows read from ${esc(f.name)}.</p>` + (large ? big.bigChoice(k, rows.length) + '<div id="tried"></div>' : '');
      $('#check').disabled = large; $('#load').disabled = true;
      if (large) big.wireBig(k, rows, fname, some => run(false, some, $('#tried')), $('#loads'));
    }
    catch (err) { $('#result').innerHTML = problem(err); }
  });
  const run = async (commit, some = rows, out = $('#result')) => {
    const { data, error } = await sb.rpc('import_rows', { p_kind: k.kind, p_rows: some, p_commit: commit, p_filename: fname });
    if (error || data?.reason) { out.innerHTML = `<div class="notice">${esc(error ? plainError(error) : data.reason)}</div>`; return; }
    out.innerHTML = `<p><b>${esc(data.status)}</b>: ${data.rows} rows, ${data.errors} problems.</p>` +
      table(data.results, [{ h: 'Row', k: 'row', num: true }, { h: '', html: r => r.ok ? pill(r.skipped ? 'Skipped' : 'OK', 'ok') : pill('Problem', 'bad') }, { h: 'Message', k: 'message' }]);
    $('#load').disabled = commit || data.errors > 0 || some !== rows;
    if (commit && data.status === 'Committed') toast(`Loaded ${data.rows} rows`, 'ok');
  };
  bind('#check', 'click', () => run(false));
  bind('#load', 'click', () => run(true));
}

// CSV or Excel to an array of row objects keyed by header, every value as text
export async function readSheet(file, title = null) {
  if (/\.xlsx?$/i.test(file.name)) {
    const XLSX = await import('./vendor/xlsx-0.18.5.mjs');
    const wb = XLSX.read(await file.arrayBuffer(), { type: 'array' });
    const name = wb.SheetNames.find(n => title && n === title.slice(0, 31)) || wb.SheetNames.find(n => n !== 'How to use') || wb.SheetNames[0];
    return cleanRows(XLSX.utils.sheet_to_json(wb.Sheets[name], { raw: false, defval: '' }));
  }
  const { parseCSV } = await import('/stacks/rentals/index.js');
  return cleanRows(parseCSV(await file.text()));
}
export function cleanRows(rows) {
  return rows
    .map(r => Object.fromEntries(Object.entries(r).filter(([k]) => k && !k.startsWith('__EMPTY')).map(([k, v]) => [k.trim(), String(v ?? '').trim().replace(/^'(?=[=+\-@])/, '')]).filter(([k]) => k !== 'problem')))   // the reason column of a file sent back to fix
    .filter(r => Object.values(r).some(v => v !== ''));
}

