// Large files (0356): sent in parts, loaded by the database now or tonight, with the rows that had a problem to fix and send
// again. Used by every stack's Import screen (importPage in app/app.js). A file of up to 5,000 rows still loads there at once.
import { $, esc, rpc, act, card, table, pill, when, num, bind, toast } from './ui.js';

const PART = 2000, TONE = { Done: 'ok', Loading: '', Waiting: '', Receiving: 'warn', Stopped: 'bad' };
export const BIG = 5000;

/** The parts a file is sent in: [first row number, rows]. */
export const parts = (rows, size = PART) => Array.from({ length: Math.ceil(rows.length / size) }, (_, i) => [i * size + 1, rows.slice(i * size, (i + 1) * size)]);

/** Sends every part, trying each up to three times, since a part sent twice counts once. */
export async function sendFile(call, kind, rows, filename, tonight, tell = () => {}) {
  const s = await call('start_load', { p_kind: kind, p_total: rows.length, p_filename: filename, p_tonight: tonight });
  if (s.allowed === false) throw new Error(s.reason);
  for (const [from, some] of parts(rows)) {
    for (let go = 1; ; go++) {
      try {
        const r = await call('add_load_rows', { p_id: s.id, p_from: from, p_rows: some });
        if (r.allowed === false) throw Object.assign(new Error(r.reason), { final: true });
        break;
      } catch (e) { if (e.final || go === 3) throw e; }
    }
    tell(Math.min(from + some.length - 1, rows.length), rows.length);
  }
  return s;
}

/** The rows with a problem as a sheet: the same columns, and the reason last. "problem" is dropped again when it is read. */
export function problemSheet(columns, rows) {
  const cell = v => { let s = String(v ?? ''); if (/^[=+\-@\t\r]/.test(s) && !/^-?[\d.,]+$/.test(s)) s = "'" + s; return /[",\n\r]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s; };
  const names = columns.map(c => c.name);
  return [names.concat('problem').join(','), ...rows.map(r => names.map(n => cell(r.data?.[n])).concat(cell(r.message)).join(','))].join('\n') + '\n';
}

export function bigChoice(k, count) {
  return k.in_pieces
    ? `<div class="notice" style="border-color:var(--brand);background:var(--brand-subtle)"><b>${num(count)} rows is a large file.</b> It is sent in parts and loaded for you, so you can close this page. Good rows are kept, and the rows with a problem are listed to fix and send again.</div>
       <p><button class="ghost" id="try">Check the first 500 rows</button> <button class="ghost" id="tonight">Load it tonight</button> <button class="primary" id="now">Load it now</button></p><div id="sent" role="status"></div>`
    : `<div class="notice">${esc(k.title)} has to balance or be checked as a whole, so it loads as one file of up to ${num(BIG)} rows. This one has ${num(count)}.</div>`;
}

let timer;
/** My files, refreshed while one is loading. */
export async function loadsCard(box) {
  clearTimeout(timer);
  if (!box?.isConnected) return;
  const list = await rpc('my_loads', {}).catch(() => []);
  if (!Array.isArray(list) || !list.length) { box.innerHTML = ''; return; }
  const left = l => l.total - l.loaded - l.skipped - l.problems;
  box.innerHTML = card('Large files', table(list, [
    { h: 'File', html: l => `<b>${esc(l.title)}</b><div class="small muted">${esc(l.mine ? l.filename || '' : 'Sent by ' + l.by)} · ${esc(when(l.created_at))}</div>` },
    { h: 'Status', html: l => `${pill(l.status, TONE[l.status])}${l.why ? `<div class="small">${esc(l.why)}</div>` : ''}${l.status === 'Waiting' && new Date(l.starts) > new Date() ? `<div class="small muted">Starts ${esc(when(l.starts))}</div>` : ''}` },
    { h: 'Loaded', num: true, html: l => `${num(l.loaded)} of ${num(l.total)}${l.open && left(l) ? `<div class="small muted">${num(left(l))} to go</div>` : ''}` },
    { h: 'Problems', num: true, html: l => l.problems ? (l.mine ? `<button class="linkbtn" data-bad="${l.id}" aria-label="Download the ${num(l.problems)} rows with a problem in ${esc(l.title)}">${num(l.problems)}, download</button>` : num(l.problems)) : '0' },
    { h: '', html: l => l.open ? `<button class="ghost sm" data-stop="${l.id}">Stop</button>` : '' }], { search: false }));
  bind('[data-stop]', 'click', async (e, b) => { await act('stop_load', { p_id: b.dataset.stop }, r => `Stopped. ${num(r.loaded)} rows had already loaded and stay.`); loadsCard(box); }, box);
  bind('[data-bad]', 'click', async (e, b) => {
    try {
      let from = 0, all = [], r;
      do { r = await rpc('load_problems', { p_id: b.dataset.bad, p_from: from }); if (r.allowed === false) return toast(r.reason, 'bad'); all = all.concat(r.rows); from = r.rows.at(-1)?.row; } while (r.rows.length === 2000);
      if (!all.length) return toast('Those rows have been erased. The district keeps them for a set number of days.', 'bad');
      Object.assign(document.createElement('a'), { href: URL.createObjectURL(new Blob([problemSheet(r.columns, all)], { type: 'text/csv' })), download: `${r.kind}-to-fix.csv` }).click();
    } catch (err) { toast(err.message, 'bad'); }
  }, box);
  if (list.some(l => l.open)) timer = setTimeout(() => loadsCard(box), 15000);
}

/** Wires the choice for a large file. check(rows) is the Import screen's own check. */
export function wireBig(k, rows, filename, check, box) {
  $('#try')?.addEventListener('click', () => check(rows.slice(0, 500)));
  for (const [id, tonight] of [['#now', false], ['#tonight', true]]) $(id)?.addEventListener('click', async () => {
    const say = $('#sent'), all = ['#now', '#tonight', '#try'].map(x => $(x)); all.forEach(b => { b.disabled = true; });
    try {
      await sendFile(rpc, k.kind, rows, filename, tonight, (n, of) => { say.textContent = `Sending: ${num(n)} of ${num(of)} rows. Keep this page open until it says sent.`; });
      say.innerHTML = `<p><b>Sent.</b> ${tonight ? 'It loads tonight.' : 'Loading starts within a minute.'} You can close this page. You are told when it is done.</p>`;
    } catch (e) { say.innerHTML = `<div class="notice">${esc(e.message)} Nothing from this file was loaded.</div>`; all.forEach(b => { b.disabled = false; }); }
    loadsCard(box);
  });
}
