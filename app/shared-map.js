// The map on a screen the server describes (0480, attendance areas): areas by campus, the campuses, and drawing a new area
// by pressing its corners. The phone draws the same map (ScreenMapView.swift). The map itself is app/maps.js, which loads
// the map library only now. Everything on the map is also in the sections under it, so the screen works without one.
import { draw } from './maps.js';
import { esc } from './ui.js';

export async function drawMap(root, m, { step }) {
  root.innerHTML = `<div class="ssbar"><span class="smhint" aria-live="polite">${esc(m.draw ? '' : 'Areas and campuses.')}</span>${m.draw ? `<button type="button" class="ghost sm" data-go>${esc(m.draw.label)}</button><button type="button" class="ghost sm" data-back hidden>Take back a corner</button><button type="button" class="ghost sm" data-stop hidden>Stop</button><button type="button" class="primary sm" data-done hidden disabled>Finish the area</button>` : ''}</div><div class="smmap" role="application" aria-label="Map of attendance areas"></div><p class="ssfoot" data-credit></p>`;
  const hint = root.querySelector('.smhint'), $ = s => root.querySelector(s), api = await draw($('.smmap'), { zones: m.areas, campuses: m.campuses, tiles: m.tiles?.file ? { file: m.tiles.file } : null }, { key: m.key, onNote: t => { hint.textContent = t; }, onCredit: t => { $('[data-credit]').textContent = t; } });
  if (!api.ok) { $('.smmap').remove(); hint.textContent = api.note || ''; root.querySelectorAll('button').forEach(b => { b.hidden = true; }); return; }
  if (!m.draw) return;
  const on = yes => { $('[data-go]').hidden = yes; $('[data-back]').hidden = $('[data-stop]').hidden = $('[data-done]').hidden = !yes; }, told = n => { hint.textContent = n < 3 ? `Press each corner, going around the edge. ${n} so far; an area needs three.` : `${n} corners. Press Finish the area when you are back at the start.`; $('[data-done]').disabled = n < 3; };
  $('[data-go]').addEventListener('click', () => { api.trace(told); on(true); told(0); });
  $('[data-back]').addEventListener('click', () => api.back());
  $('[data-stop]').addEventListener('click', () => { api.untrace(); on(false); hint.textContent = ''; });
  $('[data-done]').addEventListener('click', () => step({ ...m.draw, args: { ...m.draw.args, p_shape: api.corners() } }));
}
