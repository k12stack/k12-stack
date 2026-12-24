// Where a sentence like "open work orders" goes: every screen of the stacks this person works in, by the names on the menus.
// It only finds an address. The screen itself asks the server who may see what. Tested in app/tests/places.test.mjs.
import { MENUS, STACK_NAMES } from '../stacks.js';

const slug = v => v.toLowerCase().replace(/[^a-z0-9]+/g, '-'), low = s => String(s || '').toLowerCase();
const GO = /^\s*(?:please\s+|can you\s+|could you\s+|i (?:want|need) to\s+)*(open|go to|take me to|show(?: me)?|bring up|pull up|see|view|look at|find|where (?:is|are)|check)\b\s*/i;
const SMALL = new Set(['the', 'a', 'an', 'my', 'our', 'all', 'to', 'of', 'and', 'in', 'for', 'on', 'screen', 'page', 'stack', 'list', 'please', 'any', 'are', 'is']);
const stem = w => w.replace(/ies$/, 'y').replace(/(ss)$/, '$1').replace(/([^s])s$/, '$1');
const words = s => low(s).split(/[^a-z0-9]+/).filter(w => w && !SMALL.has(w)).map(stem);
/** Whether a sentence starts by asking to be taken somewhere */
export const asksToGo = t => GO.test(String(t || ''));
/** The places a sentence names, best first. ids: the stacks this person works in. [] when nothing fits. */
export function placesFor(ids, text) {
  const said = [...new Set(words(String(text || '').replace(GO, '')))]; if (!said.length) return [];
  const all = ids.flatMap(id => { const stack = STACK_NAMES[id]?.replace(/ Stack$/, ''); return !stack ? [] : [{ label: stack, link: `#/${id}`, own: words(stack), stack: [] },
    ...(MENUS[id] || []).filter(v => !['Settings', 'Import'].includes(v)).map(v => ({ label: `${v}, in ${stack}`, link: `#/${id}/${slug(v)}`, own: words(v), stack: words(stack) }))]; });
  const scored = all.map((p, i) => { const own = said.filter(w => p.own.includes(w)).length, near = said.filter(w => !p.own.includes(w) && p.stack.includes(w)).length;
    return { p, i, own, n: own && own + near === said.length ? 10 + 4 * own / p.own.length + near : own && said.length > 2 ? own + own / p.own.length : 0 }; }).filter(x => x.n > 0).sort((a, b) => b.n - a.n || a.i - b.i);
  const best = scored[0]; if (!best) return [];
  return scored.filter(x => best.n < 10 ? x.own >= Math.max(2, best.own) : x.n >= 10 && best.n - x.n < 2).slice(0, 4).map(x => x.p);
}
