// A long list read a page at a time (0600). The server searches, sorts and counts; the screen holds one page, so a district
// with 8,000 people or 40,000 journal entries waits for 50 rows, not all of them.
import { esc, num, table, toast } from './ui.js';
import { partFailed } from './parts.js';

/** load({ q, offset, show }) answers { rows, total }. `show` is a list of { value, label } drawn as buttons above the list. */
export function paged(host, { load, cols, placeholder = 'Search', show = [], first = show[0]?.value, size = 50, empty = 'Nothing here.', rowAttr = null, ready = null, bar = '', q = '' }) {
  if (!host) return { reload() {} };
  const at = { q, offset: 0, show: first };
  let turn = 0;
  host.innerHTML = `${show.length ? `<div class="chips pgshow" role="group" aria-label="Show">${show.map(s => `<button type="button" class="chip${s.value === at.show ? ' on' : ''}" data-show="${esc(s.value)}" aria-pressed="${s.value === at.show}">${esc(s.label)}</button>`).join('')}</div>` : ''}
    <div class="tbar" role="search"><label class="tq"><span class="tsr">${esc(placeholder)}</span><input type="search" data-pgq value="${esc(q)}" placeholder="${esc(placeholder)}"></label>
      <span class="tcount small muted" data-pgn aria-live="polite"></span>${bar}</div><div data-pgrows aria-busy="true"></div>
    <p class="formactions pgnav" hidden><button type="button" class="ghost sm" data-pg="-1">Earlier rows</button> <button type="button" class="ghost sm" data-pg="1">More rows</button></p>`;
  const el = s => host.querySelector(s);
  const draw = async () => {
    const mine = ++turn, box = el('[data-pgrows]');
    box.setAttribute('aria-busy', 'true');
    let r;
    try { r = await load({ ...at }); } catch (e) { if (mine === turn) { partFailed(box, e, draw); if (e.kind === 'denied') box.innerHTML = `<div class="empty">${esc(e.message)}</div>`; box.removeAttribute('aria-busy'); } return; }
    if (mine !== turn || !host.isConnected) return;   // a later search answered first, or the person moved on
    const rows = r.rows || [], total = +r.total || 0;
    box.innerHTML = table(rows, cols, { search: false, download: false, empty: at.q ? 'No match. Try fewer letters.' : empty, rowAttr });
    box.removeAttribute('aria-busy');
    el('[data-pgn]').textContent = total ? `${num(at.offset + 1)} to ${num(at.offset + rows.length)} of ${num(total)}` : '';
    el('.pgnav').hidden = total <= size;
    el('[data-pg="-1"]').disabled = at.offset === 0; el('[data-pg="1"]').disabled = at.offset + rows.length >= total;
    ready?.(box, r);
  };
  let wait;
  el('[data-pgq]').addEventListener('input', e => { clearTimeout(wait); wait = setTimeout(() => { at.q = e.target.value.trim(); at.offset = 0; draw(); }, 250); });
  host.querySelectorAll('[data-pg]').forEach(b => b.addEventListener('click', () => { at.offset = Math.max(0, at.offset + size * +b.dataset.pg); draw(); host.scrollIntoView?.({ block: 'nearest' }); }));
  host.querySelectorAll('[data-show]').forEach(b => b.addEventListener('click', () => { at.show = b.dataset.show; at.offset = 0;
    host.querySelectorAll('[data-show]').forEach(x => { x.classList.toggle('on', x === b); x.setAttribute('aria-pressed', x === b); }); draw(); }));
  draw().catch(e => toast(e.message, 'bad'));
  return { reload: draw, at };
}
