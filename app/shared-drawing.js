// A drawing sheet with its marks in a layer of their own (0461). A shared screen that carries a `drawing` is drawn by this,
// for staff and on the contractor's page. The file is never changed: a mark's place is kept as a share of the page (0 to 1
// from the top left), so the phone puts it in the same spot. pdf.js loads only when a sheet is opened.
import { esc, toast } from './ui.js';

const TONE = { warn: 'warn', bad: 'bad', ok: 'ok' };
/** A new place on the page, kept inside it and short enough to store. */
export const place = (x, y, w, h) => [x / w, y / h].map(v => Math.round(Math.min(1, Math.max(0, v)) * 10000) / 10000);
/** A drawn line with no more points than it needs. */
export const thin = (pts, most = 200) => pts.length <= most ? pts : pts.filter((_, i) => i % Math.ceil(pts.length / most) === 0 || i === pts.length - 1);

export async function drawDrawing(host, d, { getFile, step }) {
  host.innerHTML = `<div class="dwbar"><button type="button" class="ghost sm" data-z="-1" aria-label="Smaller">−</button><button type="button" class="ghost sm" data-z="1" aria-label="Larger">+</button>
    ${d.pin ? '<button type="button" class="ghost sm" data-tool="pin" aria-pressed="false">Pin a place</button>' : ''}${d.draw ? '<button type="button" class="ghost sm" data-tool="draw" aria-pressed="false">Draw a shape</button>' : ''}
    <span class="dwpages"></span><span class="dwhint small muted" aria-live="polite"></span></div><div class="dwwrap"><div class="dwpage"><canvas aria-hidden="true"></canvas><svg role="img" aria-label="${esc(d.title)}, with ${d.marks.length} marks"></svg></div></div>`;
  const $ = q => host.querySelector(q), page = $('.dwpage'), cv = $('canvas'), svg = $('svg'), hint = $('.dwhint');
  let doc, n = 1, zoom = 1, tool = null, w = 1, h = 1;
  try { const { openPdf } = await import('./sigkit.js'); doc = await openPdf(await (await getFile(d.path)).arrayBuffer()); }
  catch (e) { host.innerHTML = `<div class="empty">This drawing could not be opened. ${esc(e.message || '')}</div>`; return; }
  const marks = () => { svg.setAttribute('viewBox', `0 0 ${w} ${h}`); svg.innerHTML = d.marks.filter(m => m.page === n).map(m => { const c = TONE[m.tone] || 'none', p = m.points.map(([x, y]) => [x * w, y * h]), name = [m.note, m.about, m.status].filter(Boolean).join(', ');
      return m.kind === 'pin' ? `<g class="dwpin ${c}" tabindex="0" data-tip="${esc(name)}"><circle cx="${p[0][0]}" cy="${p[0][1]}" r="11"/><circle class="in" cx="${p[0][0]}" cy="${p[0][1]}" r="4"/><title>${esc(name)}</title></g>`
        : `<g class="dwline" tabindex="0" data-tip="${esc(name || 'A drawn mark')}"><polyline points="${p.map(q => q.map(v => v.toFixed(1)).join(',')).join(' ')}"/><title>${esc(name || 'A drawn mark')}</title></g>`; }).join('');
    svg.querySelectorAll('[data-tip]').forEach(g => ['pointerenter', 'focus'].forEach(e => g.addEventListener(e, () => { hint.textContent = g.dataset.tip; }))); };
  const paint = async () => {
    const pg = await doc.getPage(n), base = pg.getViewport({ scale: 1 }), wide = Math.max(320, ($('.dwwrap').clientWidth || 900) - 2) * zoom, dpr = Math.min(window.devicePixelRatio || 1, 2), vp = pg.getViewport({ scale: wide / base.width });
    w = vp.width; h = vp.height; cv.width = Math.floor(w * dpr); cv.height = Math.floor(h * dpr); page.style.width = w + 'px'; page.style.height = h + 'px';
    await pg.render({ canvasContext: cv.getContext('2d'), viewport: pg.getViewport({ scale: wide / base.width * dpr }) }).promise; marks();
    $('.dwpages').innerHTML = doc.numPages > 1 ? `<button type="button" class="ghost sm" data-p="-1" ${n === 1 ? 'disabled' : ''}>Back</button> Page ${n} of ${doc.numPages} <button type="button" class="ghost sm" data-p="1" ${n === doc.numPages ? 'disabled' : ''}>Next</button>` : '';
  };
  const pick = t => { tool = tool === t ? null : t; host.querySelectorAll('[data-tool]').forEach(b => b.setAttribute('aria-pressed', b.dataset.tool === tool)); page.classList.toggle('marking', !!tool); hint.textContent = tool === 'pin' ? 'Press the place on the sheet.' : tool === 'draw' ? 'Draw around it with the pointer.' : ''; };
  const at = e => { const r = svg.getBoundingClientRect(); return place(e.clientX - r.left, e.clientY - r.top, r.width, r.height); };
  const add = (a, kind, points) => { pick(tool); step({ ...a, args: { ...a.args, p_points: points, p_page: n, ...(a.call === 'add_drawing_mark' ? { p_kind: kind } : {}) } }); };
  $('.dwbar').addEventListener('click', e => { const b = e.target.closest('button'); if (!b) return;
    if (b.dataset.tool) pick(b.dataset.tool); else if (b.dataset.z) { zoom = Math.min(4, Math.max(1, zoom + .5 * +b.dataset.z)); paint(); } else if (b.dataset.p) { n += +b.dataset.p; paint(); } });
  let line = null, live = null;
  svg.addEventListener('pointerdown', e => { if (tool !== 'draw') return; e.preventDefault(); svg.setPointerCapture(e.pointerId); line = [at(e)]; live = document.createElementNS('http://www.w3.org/2000/svg', 'polyline'); live.setAttribute('class', 'dwlive'); svg.appendChild(live); });
  svg.addEventListener('pointermove', e => { if (!line) return; line.push(at(e)); live.setAttribute('points', line.map(([x, y]) => `${x * w},${y * h}`).join(' ')); });
  svg.addEventListener('pointerup', e => { if (tool === 'pin') return add(d.pin, 'pin', [at(e)]); if (!line) return; const pts = thin(line); line = null; live.remove(); pts.length > 2 ? add(d.draw, 'cloud', pts) : toast('Draw a little more than that.', 'bad'); });
  await paint();
}
