// Choosing one from thousands (0604). A drop-down of 6,000 accounts is scrolled; this one is typed into: part of the number or
// the name, then Enter. The drop-down stays underneath and holds the answer, so forms and the server see no difference.
import './lists-style.js';
import { esc } from './ui.js';

export const MANY = 25;
let seq = 0;
/** A box to type in that answers from a list. items: [{ value, label }]. Returns { input, get, set }; `took` hears each choice. */
export function combo(input, items, { value = '', took = () => {}, blank = false } = {}) {
  const all = items.map(o => o.low ? o : { ...o, low: o.label.toLowerCase() }), id = `pk${++seq}`, box = document.createElement('div'), wrap = document.createElement('span');
  let now = value, found = [], at = -1;
  const label = () => all.find(o => o.value === now)?.label || '';
  for (const [k, v] of Object.entries({ type: 'text', role: 'combobox', autocomplete: 'off', 'aria-expanded': 'false', 'aria-controls': id, 'aria-autocomplete': 'list', placeholder: 'Type a number or a name' })) input.setAttribute(k, v);
  box.id = id; box.className = 'picklist'; box.setAttribute('role', 'listbox'); box.hidden = true; wrap.className = 'pickwrap';
  if (input.parentNode) input.before(wrap); wrap.append(input, box);
  const show = () => { input.value = label(); input.title = input.value; };
  const shut = () => { box.hidden = true; input.setAttribute('aria-expanded', 'false'); input.removeAttribute('aria-activedescendant'); at = -1; };
  const mark = n => { at = n; [...box.children].forEach((x, i) => x.setAttribute('aria-selected', String(i === at))); if (box.children[at]) { input.setAttribute('aria-activedescendant', `${id}-${at}`); box.children[at].scrollIntoView?.({ block: 'nearest' }); } };
  const draw = q => {
    const words = q.toLowerCase().split(/\s+/).filter(Boolean);
    found = all.filter(o => o.label && words.every(w => o.low.includes(w))).sort((a, b) => words.length ? b.low.startsWith(words[0]) - a.low.startsWith(words[0]) : 0).slice(0, 12);
    box.innerHTML = found.map((o, i) => `<div role="option" id="${id}-${i}" data-i="${i}" aria-selected="false">${esc(o.label)}</div>`).join('') || '<div class="muted small">No match</div>';
    box.hidden = false; input.setAttribute('aria-expanded', 'true'); if (found.length && words.length) mark(0);
  };
  const take = o => { if (!o) return; const changed = o.value !== now; now = o.value; show(); shut(); if (changed) took(now); };
  input.addEventListener('focus', () => { input.select?.(); draw(''); });
  input.addEventListener('input', () => draw(input.value));
  input.addEventListener('keydown', e => {
    if (e.key === 'ArrowDown' || e.key === 'ArrowUp') { e.preventDefault(); if (box.hidden) draw(input.value); else mark((at + (e.key === 'ArrowDown' ? 1 : -1) + found.length) % (found.length || 1)); }
    else if (e.key === 'Enter' && !box.hidden) { e.preventDefault(); take(found[at]); }
    else if (e.key === 'Tab' && !box.hidden && at >= 0) take(found[at]);
    else if (e.key === 'Escape' && !box.hidden) { e.stopPropagation(); e.preventDefault(); show(); shut(); }
  });
  // left with a whole number or name typed, that is the answer; anything else goes back to what was chosen
  const settle = () => { const t = input.value.trim().toLowerCase(), o = all.find(x => String(x.value).toLowerCase() === t || x.low === t);
    if (o) take(o); else { if (!t && (blank || all.some(x => x.value === ''))) { if (now !== '') { now = ''; took(''); } } show(); shut(); } };
  input.addEventListener('blur', () => setTimeout(settle, 150));
  box.addEventListener('mousedown', e => { const o = e.target.closest?.('[data-i]'); if (o) { e.preventDefault(); take(found[+o.dataset.i]); } });
  show();
  return { input, wrap, get: () => now, set: v => { now = v; show(); }, settle };
}
/** Turns one long drop-down into a box to type in. Safe to call twice. */
export function upgrade(sel) {
  if (!sel || sel.dataset.picked != null || sel.multiple || sel.options.length <= MANY) return null;
  sel.dataset.picked = '';
  const input = document.createElement('input');
  if (sel.getAttribute('aria-label')) input.setAttribute('aria-label', sel.getAttribute('aria-label'));
  if (sel.required) input.required = true;
  sel.before(input); sel.hidden = true; sel.required = false; sel.tabIndex = -1;
  combo(input, [...sel.options].map(o => ({ value: o.value, label: o.textContent.trim() })), { value: sel.value, took: v => { sel.value = v; sel.dispatchEvent(new Event('change', { bubbles: true })); } });
  return input;
}
/** Every long drop-down in a form just drawn */
export const upgradeAll = root => root.querySelectorAll('select').forEach(upgrade);
