// What a teacher draws on a page of a student's work (0592). The student's file is never changed: strokes are kept beside it,
// every number a part of the page from 0 to 1, so they land in the same place on a phone and on a wall screen. The iPhone app
// draws and saves the same strokes (CLInk in ClassroomViews.swift).
import { rpc, toast } from './ui.js';

export const COLORS = { red: ['Red', '#c81e1e'], blue: ['Blue', '#1d4ed8'], green: ['Green', '#15803d'], black: ['Black', '#111827'], yellow: ['Yellow', '#facc15'], pink: ['Pink', '#f472b6'] };
const SVG = 'http://www.w3.org/2000/svg', WIDTH = { pen: 0.005, light: 0.032 };
const near = (a, b) => Math.hypot(a[0] - b[0], a[1] - b[1]);
export const pairs = p => { const out = []; for (let i = 0; i + 1 < p.length; i += 2) out.push([p[i], p[i + 1]]); return out; };
/** Fewer points, the same line: one closer than two thousandths of the page to the one before it says nothing. */
export const thin = pts => { const out = []; for (const q of pts) if (!out.length || near(q, out.at(-1)) > 0.002) out.push(q); return out; };
/** The strokes left after an eraser has passed over a spot. */
export const rubOut = (strokes, at, reach = 0.018) => strokes.filter(s => { const q = pairs(s.p);
  return !q.some((a, i) => { const b = q[i + 1] || a, dx = b[0] - a[0], dy = b[1] - a[1], len = dx * dx + dy * dy, k = len ? Math.min(1, Math.max(0, ((at[0] - a[0]) * dx + (at[1] - a[1]) * dy) / len)) : 0;
    return near(at, [a[0] + k * dx, a[1] + k * dy]) < reach + s.w / 2; }); });

function shape(s, high) {
  const line = document.createElementNS(SVG, 'polyline'), q = pairs(s.p);
  line.setAttribute('points', (q.length === 1 ? [q[0], q[0]] : q).map(([x, y]) => `${(x * 1000).toFixed(1)},${(y * high).toFixed(1)}`).join(' '));
  line.setAttribute('fill', 'none'); line.setAttribute('stroke', (COLORS[s.c] || COLORS.red)[1]); line.setAttribute('stroke-width', s.w * 1000);
  line.setAttribute('stroke-linecap', 'round'); line.setAttribute('stroke-linejoin', 'round');
  if (s.t === 'light') line.setAttribute('class', 'inklight');
  return line;
}
/** Draw the strokes of one page over it. Drawing again takes the old ones away first. */
export function drawInk(frame, strokes) {
  frame.querySelector('svg.ink')?.remove();
  if (!strokes?.length) return null;
  const page = frame.querySelector('img, canvas'), wide = page?.naturalWidth || page?.width || 1000, tall = page?.naturalHeight || page?.height || 1300, high = 1000 * tall / wide;
  const svg = document.createElementNS(SVG, 'svg');
  svg.setAttribute('class', 'ink'); svg.setAttribute('viewBox', `0 0 1000 ${high}`); svg.setAttribute('role', 'img'); svg.setAttribute('aria-label', 'The teacher drew on this page');
  svg.append(...strokes.map(s => shape(s, high))); frame.append(svg);
  return svg;
}
export const inkOf = (marks, file, page) => (marks || []).find(m => m.file === file && +m.page === +page)?.strokes || [];

/** The pen, the highlighter and the eraser for one student's pages.
 *  where: { assignment, student }, marks: what is saved now. Answers { bar, page(frame, file, n), pen, flush }:
 *  put bar where the tools go, call page() for each page as it is drawn, and ask pen() before a press means a comment. */
export function inkTools(where, marks) {
  const held = new Map((marks || []).map(m => [`${m.file}|${m.page}`, m.strokes])), frames = new Map(), waiting = new Map(); let tool = 'say', color = 'red', last = null;
  const bar = document.createElement('div'); bar.className = 'inkbar'; bar.setAttribute('role', 'toolbar'); bar.setAttribute('aria-label', 'Mark the pages');
  bar.innerHTML = `${[['say', 'Comment'], ['pen', 'Pen'], ['light', 'Highlighter'], ['rub', 'Eraser']].map(([k, t]) => `<button type="button" class="ghost sm" data-tool="${k}" aria-pressed="${k === 'say'}">${t}</button>`).join('')}
    <span class="inkcolors" role="group" aria-label="Color" hidden>${Object.entries(COLORS).map(([k, [t, c]]) => `<button type="button" class="swatch" data-color="${k}" style="--c:${c}" aria-label="${t}" aria-pressed="${k === 'red'}"></button>`).join('')}</span>
    <button type="button" class="ghost sm" data-undo disabled>Undo</button><button type="button" class="ghost sm" data-clear disabled>Clear this page</button><span class="small muted" role="status"></span>`;
  const say = t => { bar.querySelector('[role=status]').textContent = t; };
  const buttons = () => { const some = !!(last && held.get(last)?.length); bar.querySelector('[data-undo]').disabled = bar.querySelector('[data-clear]').disabled = !some; };
  const draw = key => { const f = frames.get(key); if (f) drawInk(f, held.get(key)); };
  const send = async key => { clearTimeout(waiting.get(key)); waiting.delete(key); const [file, page] = key.split('|');
    try { await rpc('save_work_marks', { p_assignment: where.assignment, p_student: where.student, p_file: file, p_page: +page, p_strokes: held.get(key) || [] }); if (!waiting.size) say('Saved'); }
    catch (e) { say(`Not saved: ${e.message}`); toast(e.message, 'bad'); } };
  const soon = key => { last = key; clearTimeout(waiting.get(key)); waiting.set(key, setTimeout(() => send(key), 700)); say('Saving…'); buttons(); };
  const flush = () => { for (const key of [...waiting.keys()]) send(key); };
  const pick = t => { tool = t; bar.querySelectorAll('[data-tool]').forEach(b => b.setAttribute('aria-pressed', b.dataset.tool === t)); bar.querySelector('.inkcolors').hidden = !['pen', 'light'].includes(t);
    if (t === 'light' && !['yellow', 'pink', 'green', 'blue'].includes(color)) tint('yellow'); if (t === 'pen' && ['yellow', 'pink'].includes(color)) tint('red');
    for (const f of frames.values()) { f.classList.toggle('inking', t !== 'say'); f.classList.toggle('placing', t === 'say'); } };
  const tint = c => { color = c; bar.querySelectorAll('[data-color]').forEach(b => b.setAttribute('aria-pressed', b.dataset.color === c)); };
  bar.addEventListener('click', e => { const b = e.target.closest('button'); if (!b) return;
    if (b.dataset.tool) pick(b.dataset.tool); else if (b.dataset.color) tint(b.dataset.color);
    else if (last && held.get(last)?.length) { held.set(last, 'undo' in b.dataset ? held.get(last).slice(0, -1) : []); draw(last); soon(last); } });
  function page(frame, file, n) {
    const key = `${file}|${n}`; frames.set(key, frame); frame.classList.toggle('inking', tool !== 'say'); draw(key);
    const at = e => { const r = frame.getBoundingClientRect(); return [(e.clientX - r.left) / r.width, (e.clientY - r.top) / r.height].map(v => +Math.min(1, Math.max(0, v)).toFixed(4)); };
    let now = null;
    frame.addEventListener('pointerdown', e => { if (tool === 'say' || (e.pointerType === 'mouse' && e.button !== 0) || e.target.closest('.pin')) return; e.preventDefault(); frame.setPointerCapture(e.pointerId); now = { id: e.pointerId, pts: [at(e)], strokes: held.get(key) || [], was: held.get(key) || [] }; go(e); });
    const go = e => { if (!now || e.pointerId !== now.id) return; const q = at(e);
      if (tool === 'rub') { now.strokes = rubOut(now.strokes, q); if (now.strokes.length !== (held.get(key) || []).length) { held.set(key, now.strokes); draw(key); } return; }
      for (const x of e.getCoalescedEvents?.().length ? e.getCoalescedEvents() : [e]) now.pts.push(at(x));
      drawInk(frame, [...now.strokes, { t: tool, c: color, w: WIDTH[tool], p: thin(now.pts).flat() }]); };
    const stop = e => { if (!now || e.pointerId !== now.id) return; const done = now; now = null;
      if (tool !== 'rub') { const p = thin(done.pts).slice(0, 3000).flat();
        if (done.strokes.length >= 500) { toast('That page is full. Clear some of it first.', 'bad'); return draw(key); }
        held.set(key, [...done.strokes, { t: tool, c: color, w: WIDTH[tool], p }]); draw(key); }
      if (held.get(key) !== done.was) soon(key); };
    frame.addEventListener('pointermove', go); frame.addEventListener('pointerup', stop); frame.addEventListener('pointercancel', stop);
  }
  addEventListener('hashchange', flush, { once: true });
  document.addEventListener('visibilitychange', () => { if (document.hidden) flush(); });
  return { bar, page, flush, pen: () => tool !== 'say' };
}
