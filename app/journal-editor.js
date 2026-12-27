// Journal entries of any size (0605): typed, copied from another entry, or pasted from a spreadsheet. The server decides what
// balances and who may post; what is added up here only helps while typing.
import { zone } from './today.js';
import './lists-style.js';
import { esc, money, day, when, rpc, sel, openDialog, closeDialog, table, toast, status, records, peopleNames, formDialog, redraw } from './ui.js';
import { combo } from './pick.js';

const today = () => new Date().toLocaleDateString('en-CA', { timeZone: zone.tz });
const num = x => { const t = String(x ?? '').replace(/[$,\s]/g, ''), neg = /^\(.*\)$/.test(t), n = +t.replace(/[()]/g, ''); return Number.isFinite(n) ? (neg ? -n : n) : NaN; };
const cents = n => Math.round((+n || 0) * 100) / 100;

// One line of a pasted CSV: a comma inside quotes is part of the cell, as in "1,250.00"
const csvCells = l => { const out = ['']; let q = false; for (let i = 0; i < l.length; i++) { const c = l[i]; if (q && c === '"' && l[i + 1] === '"') { out[out.length - 1] += c; i++; } else if (c === '"') q = !q; else if (c === ',' && !q) out.push(''); else out[out.length - 1] += c; } return out; };
/** Rows copied from a spreadsheet: account, debit, credit, memo; or account, amount, memo, where a minus is a credit.
 * Which of the two is decided once for the whole paste, from its heading or its numbers, never line by line. */
export function parsePaste(t) {
  const rows = String(t).replace(/\r/g, '').split('\n').filter(l => l.trim()).map(l => (l.includes('\t') ? l.split('\t').map(c => c.replace(/^"([\s\S]*)"$/, '$1').replace(/""/g, '"')) : csvCells(l)).map(c => c.trim()));
  const top = rows.length && !rows[0].slice(1).some(c => /\d/.test(c)) ? rows.shift() : [];   // a heading row
  const val = c => c == null || c === '' ? 0 : num(c), third = rows.filter(c => (c[2] || '') !== '');
  const two = top.some(h => /credit/i.test(h)) || !(top.some(h => /amount/i.test(h)) || rows.some(c => val(c[1]) < 0) || third.some(c => Number.isNaN(val(c[2])) || (val(c[1]) && val(c[2]))));
  return rows.map(c => { const a = val(c[1]), b = val(c[2]);
    return two ? { account: c[0], debit: a || '', credit: b || '', memo: c[3] || '' } : { account: c[0], debit: a > 0 ? a : '', credit: a < 0 ? -a : '', memo: c[2] || '' }; });
}

/** start: { id, date, description, lines }. With id it changes that draft. template: { day } makes it an entry for every month. */
export async function entryEditor({ start = {}, template = null, after = redraw, title } = {}) {
  const R = await records(['account_code']), list = R.$list('account_code').map(a => ({ value: a.key, label: `${a.key} · ${a.name}`, low: `${a.key} ${a.name}`.toLowerCase() })).sort((a, b) => a.value < b.value ? -1 : 1), fund = Object.fromEntries(R.$list('account_code').map(a => [a.key, a.data.fasrg.fund])), key = Object.fromEntries(list.map(a => [a.value.toLowerCase(), a.value]));
  let rows = (start.lines?.length ? start.lines : [{}, {}]).map(l => ({ ...l }));
  openDialog(title || (template ? (start.id ? `Change ${start.description}` : 'New recurring entry') : start.id ? `Change ${start.id}` : 'New journal entry'), `<form id="jeform">
    <div class="grid2">${template ? `<label>Name<input name="w" required ${start.id ? "readonly" : ""} value="${esc(start.description || '')}" placeholder="Monthly copier lease"></label><label>Day of the month<input name="day" type="number" min="1" max="31" required value="${esc(start.day || 1)}"></label><label class="full">What it is for<input name="note" value="${esc(start.note || '')}"></label>`
      : `<label>Date<input name="d" type="date" required value="${esc(start.date || today())}"></label><label>What it is for<input name="w" required value="${esc(start.description || '')}" placeholder="Reclassify legal fees coded to supplies"></label>`}</div>
    <table class="jelines"><thead><tr><th scope="col">Account</th><th scope="col">Debit</th><th scope="col">Credit</th><th scope="col">Memo</th><td></td></tr></thead><tbody></tbody></table>
    <p class="formactions"><button type="button" class="ghost sm" data-add>Add a line</button> <button type="button" class="ghost sm" data-even>Balance the last line</button> <button type="button" class="ghost sm" data-flip>Swap debits and credits</button> <button type="button" class="ghost sm" data-pastebox>Paste from a spreadsheet</button></p>
    <div data-paste hidden><label class="full">Columns: account, debit, credit, memo. Or account, amount, memo, with a minus for a credit.<textarea rows="5" data-ptext></textarea></label><button type="button" class="ghost sm" data-puse>Add these lines</button></div>
    <div class="jesum" aria-live="polite"></div>
    <p class="muted small">${template ? 'It is drafted each month. Someone other than the drafter posts it.' : 'It saves as a draft. Someone other than you posts it, and every fund in it has to balance on its own.'}</p>
    <div class="formactions"><button type="button" class="ghost" id="dlgcancel">Cancel</button><button class="primary">${template ? 'Save' : 'Save draft'}</button></div></form>`, d => {
    const body = d.querySelector('tbody'), sumBox = d.querySelector('.jesum');
    const totals = () => { const f = {}; let dr = 0, cr = 0; for (const l of rows) { const x = cents(num(l.debit) || 0), y = cents(num(l.credit) || 0); dr += x; cr += y; if (l.account && (x || y)) { const k = fund[l.account] || '?'; f[k] = cents((f[k] || 0) + x - y); } } return { dr: cents(dr), cr: cents(cr), off: Object.entries(f).filter(([, v]) => v !== 0) }; };
    const say = () => { const t = totals(); sumBox.innerHTML = `<span>Debits <b>${money(t.dr, true)}</b></span><span>Credits <b>${money(t.cr, true)}</b></span><span>${t.off.length ? t.off.map(([k, v]) => `Fund ${esc(k)} is off by ${money(Math.abs(v), true)}`).join('. ') : t.dr ? 'Every fund balances' : ''}</span>`; };
    const draw = focus => {
      body.innerHTML = rows.map((l, i) => `<tr data-i="${i}"><td><input data-k="account" aria-label="Line ${i + 1}: account"></td><td class="num"><input data-k="debit" inputmode="decimal" aria-label="Line ${i + 1}: debit" value="${esc(l.debit || '')}"></td>
        <td class="num"><input data-k="credit" inputmode="decimal" aria-label="Line ${i + 1}: credit" value="${esc(l.credit || '')}"></td><td class="memo"><input data-k="memo" maxlength="200" aria-label="Line ${i + 1}: memo" value="${esc(l.memo || '')}"></td>
        <td><button type="button" class="ghost sm" data-x aria-label="Remove line ${i + 1}">Remove</button></td></tr>`).join('');
      [...body.children].forEach((tr, i) => {
        const c = combo(tr.querySelector('[data-k="account"]'), list, { value: rows[i].account || '', blank: true, took: v => { rows[i].account = v; say(); } });
        c.input.addEventListener('paste', e => { const t = e.clipboardData?.getData('text') || ''; if (/[\t\n]/.test(t.trim())) { e.preventDefault(); addRows(parsePaste(t), i); } });
        for (const k of ['debit', 'credit', 'memo']) { const box = tr.querySelector(`[data-k="${k}"]`);
          box.addEventListener('input', () => { rows[i][k] = box.value; if (k !== 'memo' && box.value) { const o = k === 'debit' ? 'credit' : 'debit'; rows[i][o] = ''; tr.querySelector(`[data-k="${o}"]`).value = ''; } say(); });
          box.addEventListener('keydown', e => { if (e.key === 'Enter' && !e.ctrlKey && !e.metaKey) { e.preventDefault(); if (i === rows.length - 1) { rows.push({ memo: rows[i].memo }); draw(i + 1); } else body.children[i + 1].querySelector('input').focus(); } }); }
        tr.querySelector('[data-x]').addEventListener('click', () => { rows.splice(i, 1); if (!rows.length) rows = [{}]; draw(Math.min(i, rows.length - 1)); });
      });
      say(); if (focus != null) body.children[focus]?.querySelector('input').focus();
    };
    const addRows = (more, at = rows.length) => { const bad = [];
      more = more.map(l => { const k = key[l.account.toLowerCase()] || key[l.account.split(/\s/)[0].toLowerCase()]; if (!k) bad.push(l.account); return { ...l, account: k || '' }; });
      const keep = rows.filter(l => l.account || l.debit || l.credit); rows = [...keep.slice(0, at), ...more, ...keep.slice(at)]; draw();
      toast(bad.length ? `${more.length} lines added. No account matches ${[...new Set(bad)].slice(0, 5).join(', ')}, so choose ${bad.length === 1 ? 'it' : 'them'}.` : `${more.length} lines added.`, bad.length ? 'bad' : 'ok'); };
    d.querySelector('[data-add]').addEventListener('click', () => { rows.push({}); draw(rows.length - 1); });
    d.querySelector('[data-flip]').addEventListener('click', () => { rows = rows.map(l => ({ ...l, debit: l.credit, credit: l.debit })); draw(); });
    d.querySelector('[data-even]').addEventListener('click', () => { const l = rows.at(-1), f = fund[l.account]; if (!l.account) return toast('Choose the last line\'s account first.', 'bad');
      l.debit = ''; l.credit = ''; const v = cents(totals().off.find(([k]) => k === f)?.[1] || 0); if (v > 0) l.credit = v; else if (v < 0) l.debit = -v; draw(); });
    d.querySelector('[data-pastebox]').addEventListener('click', () => { const p = d.querySelector('[data-paste]'); p.hidden = !p.hidden; if (!p.hidden) d.querySelector('[data-ptext]').focus(); });
    d.querySelector('[data-puse]').addEventListener('click', () => { const t = d.querySelector('[data-ptext]'), r = parsePaste(t.value); if (!r.length) return toast('Nothing to add. Copy the cells from the spreadsheet and paste them here.', 'bad'); t.value = ''; d.querySelector('[data-paste]').hidden = true; addRows(r); });
    d.querySelector('#dlgcancel').addEventListener('click', closeDialog);
    d.querySelector('#jeform').addEventListener('keydown', e => { if (e.key === 'Enter' && (e.ctrlKey || e.metaKey)) { e.preventDefault(); d.querySelector('#jeform').requestSubmit(); } });
    d.querySelector('#jeform').addEventListener('submit', async e => { e.preventDefault(); const f = e.target, lines = rows.filter(l => l.account || num(l.debit) || num(l.credit));
      if (lines.some(l => !l.account)) return toast('A line has an amount and no account.', 'bad');
      if (lines.some(l => [l.debit, l.credit].some(x => x && !(num(x) >= 0)))) return toast('An amount is not a number above zero. Put a credit in the credit column.', 'bad');
      const p = lines.map(l => ({ account: l.account, debit: cents(num(l.debit)) || 0, credit: cents(num(l.credit)) || 0, memo: l.memo || null })), btn = d.querySelector('.primary'); btn.disabled = true;
      try { const r = template ? await rpc('save_journal_template', { p_name: f.w.value, p_description: f.note.value, p_day_of_month: +f.day.value, p_lines: p })
          : start.id ? await rpc('change_journal_draft', { p_entry: start.id, p_date: f.d.value, p_description: f.w.value, p_lines: p }) : await rpc('create_journal_entry', { p_date: f.d.value, p_description: f.w.value, p_lines: p });
        closeDialog(); toast(r.balanced ? (template ? `${f.w.value} saved.` : `${r.id} saved. Someone else posts it.`) : `Saved, but it does not balance yet: ${r.reason_unbalanced}`, r.balanced ? 'ok' : 'bad'); await after();
      } catch (err) { toast(err.message, 'bad'); btn.disabled = false; } });
    draw();
  });
}

const load = async id => { const [e, ls, R, P] = await Promise.all([sel('journal_entries', '*', q => q.eq('id', id)), sel('journal_lines', 'id,account,fund,debit,credit,memo', q => q.eq('entry', id).order('id')), records(['account_code']), peopleNames()]);
  return e[0] && { e: e[0], ls: ls.map(l => ({ ...l, key: R.$key(l.account), name: R.$name(l.account) })), P }; };
/** An entry with every line, and what can be done with it. acts: { post, reverse } from the Journal screen. */
export async function openEntry(id, { after = redraw, post, reverse } = {}) {
  let x; try { x = await load(id); } catch (e) { return toast(e.message, 'bad'); }
  if (!x) return toast(`There is no entry ${id} here. Check the number, or ask the Business and Finance office.`, 'bad');
  const { e, ls, P } = x, t = k => cents(ls.reduce((a, l) => a + +l[k], 0));
  openDialog(`${e.id}: ${e.description}`, `<p class="pad">${status(e.status)} ${day(e.entry_date)}${e.source ? ` · from ${esc(e.source)}` : ''} · written by ${esc(P[e.created_by] || 'the system')}${e.posted_at ? ` · posted ${when(e.posted_at)}${e.posted_by ? ` by ${esc(P[e.posted_by] || '')}` : ''}` : ''}${e.reverses ? ` · reverses ${esc(e.reverses)}` : ''}${e.reversed_by ? ` · reversed by ${esc(e.reversed_by)}` : ''}</p>
    ${table(ls, [{ h: 'Account', html: l => `<button type="button" class="linkbtn" data-acct="${esc(l.key)}">${esc(l.key)}</button> <span class="muted">${esc(l.name)}</span>` }, { h: 'Fund', k: 'fund' }, { h: 'Debit', num: true, v: l => +l.debit ? money(l.debit, true) : '' }, { h: 'Credit', num: true, v: l => +l.credit ? money(l.credit, true) : '' }, { h: 'Memo', k: 'memo' }], { limit: 500 })}
    <p class="jesum"><span>Debits <b>${money(t('debit'), true)}</b></span><span>Credits <b>${money(t('credit'), true)}</b></span></p>
    <div class="formactions">${e.source ? '<button type="button" class="ghost" data-a="papers">Papers</button>' : ''}<button type="button" class="ghost" data-a="copy">Copy</button>${e.status === 'Draft' ? '<button type="button" class="ghost" data-a="change">Change</button><button type="button" class="ghost" data-a="drop">Drop</button>' : ''}${e.status === 'Draft' && post ? '<button type="button" class="primary" data-a="post">Post</button>' : ''}${e.status === 'Posted' && reverse ? '<button type="button" class="ghost" data-a="reverse">Reverse</button>' : ''}</div>`, d => {
    const lines = ls.map(l => ({ account: l.key, debit: +l.debit || '', credit: +l.credit || '', memo: l.memo || '' }));
    const go = { copy: () => entryEditor({ title: `Copy of ${e.id}`, start: { description: e.description, lines }, after }), change: () => entryEditor({ start: { id: e.id, date: e.entry_date, description: e.description, lines }, after }),
      drop: () => formDialog(`Drop ${e.id}`, [{ name: 'r', label: 'Why it is not needed', required: true, full: true }], 'Drop', async f => { try { await rpc('drop_journal_draft', { p_entry: e.id, p_reason: f.r }); closeDialog(); toast(`${e.id} dropped`, 'ok'); await after(); } catch (err) { toast(err.message, 'bad'); } }, 'It never reached the books. What it said stays on record.'),
      papers: () => import('./papers.js').then(m => m.entryPapers(e.id)), post: () => post(e, ls, P), reverse: () => reverse(e) };
    d.querySelectorAll('[data-a]').forEach(b => b.addEventListener('click', () => go[b.dataset.a]()));
    d.querySelectorAll('[data-acct]').forEach(b => b.addEventListener('click', () => import('./account-card.js').then(m => m.openAccount(b.dataset.acct))));
  });
}
