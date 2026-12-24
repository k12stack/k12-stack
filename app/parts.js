// Parts of a screen that are asked for on their own (Dec 24). A part that didn't load says so in one calm line with its own Try
// again, in its own place; it never vanishes and never reads as a refusal. Loaded with the screens that use it.
import { esc, loadWords, madeUpHost } from './ui.js';

/** One part of a screen that didn't load, as a small line with its own Try again. again: draws that part once more. */
export function partFailed(box, e, again, title = '') {
  if (!box) return;
  if (e?.kind === 'denied') { box.innerHTML = ''; return; }
  box.hidden = false;
  box.innerHTML = `<section class="card">${title ? `<div class="cardhead"><h2>${esc(title)}</h2></div>` : ''}${partLine(e)}</section>`;
  const b = box.querySelector('[data-redo]');
  b?.addEventListener('click', () => { b.disabled = true; b.textContent = 'Trying again…'; again(); });
}
export const partLine = e => `<div class="notice problem" role="alert"><p>${esc(loadWords(e))}</p><button type="button" class="ghost sm" data-redo>Try again</button></div>`;
/** Asks for part of a screen without stopping the rest: { v } when it came, { e } when it didn't. A refusal is an answer: v is `none`, and `denied` holds its words. */
export const part = async (ask, none = null) => { try { return { v: (await ask) ?? none }; } catch (e) { return e?.kind === 'denied' ? { v: none, denied: e } : { v: none, e }; } };
/** The same for what a screen can't do without: a refusal gives `none`, a failure stops the screen, which then says so and offers another try. */
export const unlessRefused = async (ask, none = null) => { try { return (await ask) ?? none; } catch (e) { if (e?.kind === 'denied') return none; throw e; } };
/** A link to another site. In the demo the other systems are made up (.example leads nowhere), so theirs reads as a sample and isn't a link. */
export const outLink = (url, words, { cls = '', extra = '' } = {}) => madeUpHost(url) ? `<span class="${/btn/.test(cls) ? '' : cls}">${esc(words)}</span> <span class="small muted">Sample link, for demo only</span>`
  : `<a${cls ? ` class="${cls}"` : ''} href="${esc(url)}" target="_blank" rel="noopener noreferrer">${esc(words)}${extra}</a>`;
