// The network command center's live map (class NetMap), split from it-network.js so the page loads without it and
// the map's code arrives when a map is first drawn (work order 2026-12-01, task 16b). It shares the page's state and
// labels, which it-network.js exports; by the time this loads, that module has finished loading.
import { esc } from '../ui.js';
import { S, KIND, STATUS, campus, pathOf, reduced } from './it-network.js';

export class NetMap {
constructor(box, topo, opt = {}) {
this.box = box; this.opt = opt; this.topo = topo; this.mode = opt.mode || 'rings'; this.ws = opt.wall ? 1.7 : 1;
this.cv = document.createElement('canvas'); this.cv.setAttribute('role', 'img'); this.cv.setAttribute('aria-label', 'Map of the network. The same devices are listed under Devices.'); box.prepend(this.cv); this.cx = this.cv.getContext('2d');
this.tip = document.createElement('div'); this.tip.className = 'maptip'; this.tip.hidden = true; box.appendChild(this.tip);
this.status = new Map(); this.hl = new Set(); this.sel = null; this.hideAP = false; this.problemsOnly = false; this.onBattery = new Set(); this.t0 = performance.now(); this.t = 0; this.px = 0; this.pxs = 0; this._cam = { f: 0 }; this.spos = [];
this.palette();
this.mo = new MutationObserver(() => this.palette()); this.mo.observe(document.documentElement, { attributes: true, attributeFilter: ['data-theme'] });
this.layout(); this.fit(); this.bind();
this.ro = new ResizeObserver(() => this.resize()); this.ro.observe(box); this.resize();
this.loop = this.loop.bind(this); this.raf = requestAnimationFrame(this.loop);
}
// colors come from the page's theme, so the map switches with light and dark
palette() {
const cs = getComputedStyle(this.box), v = (k, d) => (cs.getPropertyValue(k) || '').trim() || d;
this.pal = { node: v('--m-node', '#5b6d7e'), soft: v('--m-soft', 'rgba(91,109,126,.5)'), link: v('--m-link', 'rgba(56,78,100,.3)'), guide: v('--m-guide', 'rgba(56,78,100,.1)'),
  label: v('--m-label', '#24323f'), labelBg: v('--m-label-bg', 'rgba(255,255,255,.9)'), site: v('--m-site', 'rgba(56,78,100,.28)'), flow: v('--m-flow', 'rgba(10,99,160,.6)'),
  unr: v('--m-unr', '#8a5662'), maint: v('--m-maint', '#8994a0'), plate: v('--m-plate', '#fff'), ok: v('--ok', '#1b7a50'), warn: v('--warn', '#9c5a00'), bad: v('--bad', '#c0283a'),
  brand: v('--brand', '#0a63a0'), ups: v('--ups', '#6650c4'), sweep: v('--m-sweep', '0') === '1',
  shadow: v('--m-shadow', 'rgba(23,40,58,.2)'), stem: v('--m-stem', 'rgba(56,78,100,.34)') };
}
setMode(m) { if (m === this.mode) return; this.mode = m; this._ga = null; this.layout(); this.fit(); this.target(); }
layout() {
const { sites, nodes, links } = this.topo;
const R = 0.0058; this.R = R;
const rad = s => s.kind === 'Data center' ? R * 1.25 : s.kind === 'Admin' ? R * 0.62 : s.level === 'High' ? R * 1.1 : s.level === 'Middle' ? R * 0.95 : R * 0.82;
const lat0 = 29.6, k = Math.cos(lat0 * Math.PI / 180);
const geo = sites.map(s => ({ x: s.lng == null ? 0 : (s.lng + 95.62) * k, y: s.lat == null ? 0 : -(s.lat - lat0), r: rad(s) }));   // a place with no coordinates sits in the middle
let P;
if (this.mode === 'rings') {
  // Schematic: the data center in the middle, campuses on rings by level, each ring in compass order around the data
  // center so north stays north. Even spacing means no two campuses overlap, however close they are on the ground.
  const dc = geo[0]; P = geo.map(p => ({ ...p }));
  P[0].x = 0; P[0].y = 0;
  const ang = i => Math.atan2(geo[i].y - dc.y, geo[i].x - dc.x);
  const inner = [], outer = [];
  sites.forEach((s, i) => { if (i === 0) return; (s.level === 'Elementary' ? outer : inner).push(i); });
  const place = (list, r0) => {
    list.sort((a, b) => ang(a) - ang(b));
    const need = list.reduce((a, i) => a + P[i].r * 2.9, 0), r = Math.max(r0, need / (2 * Math.PI));
    let a0 = list.length ? ang(list[0]) : 0;
    list.forEach((i, j) => { const a = a0 + (j / list.length) * Math.PI * 2; P[i].x = Math.cos(a) * r; P[i].y = Math.sin(a) * r; });
    return r;
  };
  const r1 = place(inner, R * 7.5), r2 = place(outer, r1 + R * 4.2);
  this.rings = [r1, r2];
} else {
  P = geo; this.rings = null;
  for (let it = 0; it < 120; it++) for (let i = 0; i < P.length; i++) for (let j = i + 1; j < P.length; j++) {
    const a = P[i], b = P[j], dx = b.x - a.x, dy = b.y - a.y, d = Math.hypot(dx, dy) || 1e-6, min = (a.r + b.r) * 1.18;
    if (d < min) { const m = (min - d) / 2, ux = dx / d, uy = dy / d; a.x -= ux * m; a.y -= uy * m; b.x += ux * m; b.y += uy * m; }
  }
}
this.sp = P;
// nodes: [id, siteIdx, kind, status, parentIdx, closet, hostname, upsIdx]
const N = nodes.length; this.nx = new Float32Array(N); this.ny = new Float32Array(N);
this.ids = nodes.map(n => n[0]); this.idx = new Map(this.ids.map((id, i) => [id, i]));
const bySite = sites.map(() => []); nodes.forEach((n, i) => bySite[n[1]].push(i)); this.bySite = bySite;
const childAP = new Map();
nodes.forEach((n, i) => { if (n[2] === 'A' && n[4] != null) { if (!childAP.has(n[4])) childAP.set(n[4], []); childAP.get(n[4]).push(i); } });
this.closetPos = sites.map(() => ({}));
bySite.forEach((list, si) => {
const c = P[si], r = c.r, dc = sites[si].kind === 'Data center';
const closets = [...new Set(list.map(i => nodes[i][5]).filter(x => x && x !== 'MDF' && x !== 'Data center'))].sort((a, b) => parseInt(a.slice(4)) - parseInt(b.slice(4)));
const cc = { MDF: [c.x, c.y], 'Data center': [c.x, c.y] };
closets.forEach((cl, i) => { const a = -Math.PI / 2 + (i / closets.length) * Math.PI * 2; cc[cl] = [c.x + Math.cos(a) * r * 0.6, c.y + Math.sin(a) * r * 0.6]; });
this.closetPos[si] = cc;
const swIn = {};
if (dc) {
  // the data center reads top to bottom: routers, firewalls, core, controller; servers and UPS around them
  const spots = { R: [[-0.3, -0.62], [0.3, -0.62]], F: [[-0.3, -0.3], [0.3, -0.3]], C: [[-0.3, 0.04], [0.3, 0.04]], W: [[0, 0.36]], U: [[-0.74, 0.04], [0.74, 0.04]] }, used = {};
  let sv = 0;
  list.forEach(i => { const kd = nodes[i][2];
    if (kd === 'V') { const a = Math.PI * (0.18 + 0.64 * (sv++ / 5)); this.nx[i] = c.x + Math.cos(a) * r * 0.74; this.ny[i] = c.y + Math.sin(a) * r * 0.74; return; }
    const s = (spots[kd] || [[0, 0]]); const u = used[kd] = (used[kd] || 0); used[kd]++; const p = s[u % s.length];
    this.nx[i] = c.x + p[0] * r; this.ny[i] = c.y + p[1] * r; });
  return;
}
list.forEach(i => { const n = nodes[i]; const cl = n[5] || 'MDF'; const [x, y] = cc[cl] || [c.x, c.y];
  if (n[2] === 'D') { this.nx[i] = c.x; this.ny[i] = c.y; }
  else if (n[2] === 'S') { const j = swIn[cl] = (swIn[cl] || 0); swIn[cl]++;
    if (cl === 'MDF') { this.nx[i] = c.x + r * 0.16 * (j + 1); this.ny[i] = c.y + r * 0.14; }
    else { const a = Math.atan2(y - c.y, x - c.x) + Math.PI / 2; const off = (j - 0.5) * r * 0.1; this.nx[i] = x + Math.cos(a) * off; this.ny[i] = y + Math.sin(a) * off; } }
  else if (n[2] === 'U') { const a = Math.atan2(y - c.y, x - c.x); this.nx[i] = cl === 'MDF' ? c.x - r * 0.18 : x + Math.cos(a) * r * 0.13; this.ny[i] = cl === 'MDF' ? c.y + r * 0.14 : y + Math.sin(a) * r * 0.13; }
});
list.forEach(i => { const n = nodes[i]; if (n[2] !== 'A') return; const p = n[4]; const sibs = childAP.get(p) || [i]; const k2 = sibs.indexOf(i);
  const a = k2 * 2.39996 + (p || 0); const rr = r * (0.06 + 0.16 * Math.sqrt((k2 + 1) / sibs.length));
  this.nx[i] = (p != null ? this.nx[p] : c.x) + Math.cos(a) * rr; this.ny[i] = (p != null ? this.ny[p] : c.y) + Math.sin(a) * rr; });
});
if (!this.status.size) nodes.forEach((n, i) => this.status.set(i, n[3]));
// links: [id, aIdx, bIdx, util, media, status, speed]
const keep = this.links ? new Map(this.links.map(l => [l.id, l])) : null;
this.links = links.map(l => { const o = keep?.get(l[0]); return { id: l[0], a: l[1], b: l[2], u: o ? o.u : +l[3], media: l[4], st: o ? o.st : l[5], sp: l[6], wan: nodes[l[1]][2] === 'C' && nodes[l[2]][2] === 'D', ph: o ? o.ph : Math.random() }; });
this.linkById = new Map(this.links.map(l => [l.id, l]));
this.siteOf = nodes.map(n => n[1]);
this.siteBad = new Uint16Array(sites.length); this.siteWarn = new Uint16Array(sites.length); this.siteBatt = new Uint8Array(sites.length); this.recount();
}
recount() {
this.siteBad.fill(0); this.siteWarn.fill(0);
this.status.forEach((s, i) => { if (s === 'D' || s === 'X') this.siteBad[this.siteOf[i]]++; else if (s === 'G') this.siteWarn[this.siteOf[i]]++; });
this.siteBatt.fill(0); this.onBattery.forEach(i => { if (this.siteOf[i] != null) this.siteBatt[this.siteOf[i]] = 1; });
}
setLive(live, batt = []) {
if (!live) return;
this.topo.nodes.forEach((n, i) => this.status.set(i, 'U'));
(live.nodes || []).forEach(([id, c]) => { const i = this.idx.get(id); if (i != null) this.status.set(i, c); });
(live.links || []).forEach(([id, u, c]) => { const l = this.linkById.get(id); if (l) { l.u = +u; l.st = c; } });
this.onBattery = new Set(batt.map(id => this.idx.get(id)).filter(i => i != null));
this.recount();
}
problemSites() { return this.topo.sites.map((s, i) => i).filter(i => this.siteBad[i] || this.siteWarn[i] || this.siteBatt[i]); }
fit(si = null) {
const P = si == null ? this.sp : [this.sp[si]];
let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
P.forEach(p => { x0 = Math.min(x0, p.x - p.r); y0 = Math.min(y0, p.y - p.r); x1 = Math.max(x1, p.x + p.r); y1 = Math.max(y1, p.y + p.r); });
const pad = si == null ? 1.14 : 1.18, h = (y1 - y0) * (si == null ? 1.3 : pad);
this.goal = { cx: (x0 + x1) / 2, cy: (y0 + y1) / 2 + (si == null ? (y1 - y0) * 0.07 : 0), w: (x1 - x0) * pad, h };
if (!this.v) this.v = { ...this.goal, s: 1 };
this.focusSite = si;
}
resize() { const r = this.box.getBoundingClientRect(); this.dpr = Math.min(2, devicePixelRatio || 1); this.W = r.width; this.H = r.height; if (this.opt.wall) this.ws = Math.max(1, Math.min(1.7, Math.min(this.W, this.H) / 560)); // TV scale: full size on a 1080p wall, smaller on a small screen
this.cv.width = Math.round(r.width * this.dpr); this.cv.height = Math.round(r.height * this.dpr); this.target(); }
target() { const g = this.goal; if (!this.W || !g) return; const s = Math.min(this.W / g.w, this.H / g.h); this.tv = { cx: g.cx, cy: g.cy, s }; if (!this.v.s || this.v.s === 1) this.v = { ...this.tv }; }
sx(x) { return (x - this.v.cx) * this.v.s + this.W / 2; } sy(y) { return (y - this.v.cy) * this.v.s + this.H / 2; }
wx(px) { return (px - this.W / 2) / this.v.s + this.v.cx; } wy(py) { return (py - this.H / 2) / this.v.s + this.v.cy; }
// The 3D overview. Zoomed out, the district tilts back like a table: campuses stand above it and uplinks arc between
// them. Zooming toward a campus lays the table flat again (f reaches 0 before any campus opens), so the device view and
// its hit testing are exactly the flat map. Everything at district level goes through pj() and its inverse unpj().
tf() { if (!S.three || !this.v) return 0; const q = this.R * 1.25 * this.v.s / (70 * this.ws), x = Math.max(0, Math.min(1, (0.8 - q) / 0.45)); return x * x * (3 - 2 * x); }
cam() {
const f0 = this.tf(), still = reduced(), intro = still ? 1 : Math.min(1, this.t / 1.3), f = f0 * (1 - Math.pow(1 - intro, 3));
this.pxs += (this.px - this.pxs) * 0.06;
const th = 0.74 * f, ga = this.goalAll(), ms = this.minS() || 1;
const room = Math.max(1, Math.min(1.6, this.W / (ga.w * ms * 1.3), this.H / (ga.h * ms * 0.98)));   // the tilted table is shorter, so it can be drawn larger where the width allows
const D = Math.max(this.W, this.H, 1) * 1.9, yaw = f * ((still ? 0 : Math.sin(this.t * 0.13) * (this.opt.wall ? 0.10 : 0.035)) + this.pxs * 0.03);
return this._cam = { f, th, ct: Math.cos(th), st: Math.sin(th), cs: Math.cos(yaw), sn: Math.sin(yaw), D, m: 1 + (room - 1) * f, oy: -this.H * 0.035 * f };
}
pj(x, y, z = 0) {
const C = this._cam, a = (x - this.v.cx) * this.v.s, b = (y - this.v.cy) * this.v.s;
if (!C.f) return [a + this.W / 2, b + this.H / 2 - z, 1];
const u = (a * C.cs - b * C.sn) * C.m, v = (a * C.sn + b * C.cs) * C.m, k = C.D / (C.D - v * C.st - z * C.ct);
return [this.W / 2 + u * k, this.H / 2 + C.oy + (v * C.ct - z * C.st) * k, k];
}
unpj(X, Y) {   // the ground point under a screen point
const C = this._cam; if (!C.f) return [this.wx(X), this.wy(Y)];
const yc = Y - this.H / 2 - C.oy, v = yc * C.D / (C.D * C.ct + yc * C.st), k = C.D / (C.D - v * C.st), u = (X - this.W / 2) / k;
return [(u * C.cs + v * C.sn) / (C.m * this.v.s) + this.v.cx, (-u * C.sn + v * C.cs) / (C.m * this.v.s) + this.v.cy];
}
// where a closed campus's badge is drawn this frame: its spot on the ground, and the badge standing above it
sitePos(si) {
const p = this.sp[si], C = this._cam, g = this.pj(p.x, p.y, 0), br0 = this.badgeR(si);
if (!C.f) return { gx: g[0], gy: g[1], x: g[0], y: g[1], br: br0, z: 0 };
const bob = reduced() ? 0 : Math.sin(this.t * 0.9 + si * 1.7) * 2.2;
const z = ((si === 0 ? 52 : 26) * this.ws + br0 * 0.55 + bob) * C.f, a = this.pj(p.x, p.y, z);
return { gx: g[0], gy: g[1], x: a[0], y: a[1], br: br0 * (1 + (Math.max(0.8, Math.min(1.3, a[2])) - 1) * C.f), z };
}
bind() {
const cv = this.cv; let drag = null, moved = false;
cv.addEventListener('wheel', e => { e.preventDefault(); const r = cv.getBoundingClientRect(), mx = e.clientX - r.left, my = e.clientY - r.top;
  const f = Math.exp(-e.deltaY * 0.0015), w0 = this.unpj(mx, my); this.tv = null;
  this.v.s = Math.max(this.minS() * 0.6, Math.min(this.minS() * 90, this.v.s * f)); this.cam();
  const w1 = this.unpj(mx, my); this.v.cx += w0[0] - w1[0]; this.v.cy += w0[1] - w1[1]; }, { passive: false });   // the point under the cursor stays under it
cv.addEventListener('pointerdown', e => { const r0 = cv.getBoundingClientRect(); drag = { x: e.clientX, y: e.clientY, w: this.unpj(e.clientX - r0.left, e.clientY - r0.top) }; moved = false; cv.setPointerCapture(e.pointerId); cv.classList.add('drag'); });
cv.addEventListener('pointermove', e => { const r = cv.getBoundingClientRect();
  this.px = ((e.clientX - r.left) / (r.width || 1) - 0.5) * 2;
  if (drag) { const dx = e.clientX - drag.x, dy = e.clientY - drag.y; if (Math.abs(dx) + Math.abs(dy) > 3) moved = true; this.tv = null;
    const w = this.unpj(e.clientX - r.left, e.clientY - r.top); this.v.cx += drag.w[0] - w[0]; this.v.cy += drag.w[1] - w[1]; this.tip.hidden = true; return; }   // drag the ground itself
  this.hover(e.clientX - r.left, e.clientY - r.top); });
cv.addEventListener('pointerup', e => { cv.classList.remove('drag'); const r = cv.getBoundingClientRect(); const wasDrag = moved; drag = null; if (!wasDrag) this.click(e.clientX - r.left, e.clientY - r.top); });
cv.addEventListener('pointerleave', () => { this.tip.hidden = true; this.px = 0; });
cv.addEventListener('dblclick', e => { const r = cv.getBoundingClientRect(); const s = this.siteAt(e.clientX - r.left, e.clientY - r.top); if (s != null) { this.fit(s); this.target(); } });
}
minS() { return Math.min(this.W / this.goalAll().w, this.H / this.goalAll().h); }
goalAll() { if (!this._ga) { let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity; this.sp.forEach(p => { x0 = Math.min(x0, p.x - p.r); y0 = Math.min(y0, p.y - p.r); x1 = Math.max(x1, p.x + p.r); y1 = Math.max(y1, p.y + p.r); }); this._ga = { w: x1 - x0, h: y1 - y0 }; } return this._ga; }
zoom(f) { this.tv = null; this.v.s = Math.max(this.minS() * 0.6, Math.min(this.minS() * 90, this.v.s * f)); }
// at district zoom a campus is a badge; zoomed in, its devices appear
legendH() { const l = (this.box.closest('section') || this.box.parentElement)?.querySelector('.maplegend'); return l ? l.offsetHeight + 14 : 46; }
open(si) { return this.sp[si].r * this.v.s >= 70 * this.ws; }
badgeR(si) { return Math.max(11 * this.ws, Math.min(30 * this.ws, this.sp[si].r * this.v.s * 0.9)); }
siteAt(px, py) { let best = null, bd = Infinity; this.sp.forEach((p, i) => { const q = this.spos[i] || this.sitePos(i), d = Math.hypot(q.x - px, q.y - py), hit = this.open(i) ? p.r * this.v.s * 1.05 : q.br + 6; if (d < hit && d < bd) { bd = d; best = i; } }); return best; }
nodeAt(px, py) { let best = null, bd = 12 * this.ws;
for (let i = 0; i < this.ids.length; i++) { if (!this.open(this.siteOf[i])) continue; if (this.hideAP && this.topo.nodes[i][2] === 'A') continue; const d = Math.hypot(this.sx(this.nx[i]) - px, this.sy(this.ny[i]) - py); if (d < bd) { bd = d; best = i; } }
return best; }
hover(px, py) {
const i = this.nodeAt(px, py), si = i == null ? this.siteAt(px, py) : null;
if (i == null && si == null) { this.tip.hidden = true; this.hov = null; return; }
this.hov = i;
const col = s => s === 'Up' ? this.pal.ok : s === 'Not checked' ? this.pal.maint : s === 'Degraded' ? this.pal.warn : this.pal.bad;
if (i != null) { const n = this.topo.nodes[i]; const s = STATUS[this.status.get(i)];
  this.tip.innerHTML = `<b>${esc(n[6])}</b>${esc(KIND[n[2]])} · ${esc(campus(this.topo.sites[n[1]].name))}${n[5] ? ' · ' + esc(n[5]) : ''}<br><span style="color:${col(s)}">${esc(s)}</span>${this.onBattery.has(i) ? ` · <span style="color:${this.pal.bad}">on battery</span>` : ''}`; }
else { const s = this.topo.sites[si]; const nd = this.siteBad[si], wn = this.siteWarn[si], nu = this.bySite[si].filter(j => this.status.get(j) === 'N').length;
  this.tip.innerHTML = `<b>${esc(s.kind === 'Data center' ? 'Data center' : campus(s.name))}</b>${nd ? `<span style="color:${this.pal.bad}">${nd} down or unreachable</span>` : wn ? `<span style="color:${this.pal.warn}">${wn} degraded</span>` : nu ? `<span>${nu} device${nu === 1 ? '' : 's'}, not checked</span>` : `<span style="color:${this.pal.ok}">All ${this.bySite[si].length} devices up</span>`}${this.siteBatt[si] ? ` · <span style="color:${this.pal.bad}">UPS on battery</span>` : ''}<br>${this.open(si) ? 'Click a device for details' : 'Click to zoom in'}`; }
this.tip.style.left = px + 'px'; this.tip.style.top = py + 'px'; this.tip.hidden = false;
}
click(px, py) {
const i = this.nodeAt(px, py);
if (i != null) { this.sel = i; this.opt.onSelect?.(this.ids[i]); return; }
const si = this.siteAt(px, py); if (si != null && !this.open(si)) { this.fit(si); this.target(); this.opt.onSite?.(si); }
}
select(id, zoom = true) { const i = this.idx.get(id); if (i == null) return; this.sel = i; if (zoom) { const p = { x: this.nx[i], y: this.ny[i] }; this.goal = { cx: p.x, cy: p.y, w: this.R * 1.4, h: this.R * 1.4 }; this.target(); } }
highlight(list) { this.hl = new Set(list.map(id => this.idx.get(id)).filter(i => i != null)); }
fitHighlights() { if (!this.hl.size) return; let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
this.hl.forEach(i => { x0 = Math.min(x0, this.nx[i]); y0 = Math.min(y0, this.ny[i]); x1 = Math.max(x1, this.nx[i]); y1 = Math.max(y1, this.ny[i]); });
const pad = this.R * 0.6; this.goal = { cx: (x0 + x1) / 2, cy: (y0 + y1) / 2, w: x1 - x0 + pad * 2, h: y1 - y0 + pad * 2 }; this.target(); }
destroy() { cancelAnimationFrame(this.raf); this.ro.disconnect(); this.mo.disconnect(); this.cv.remove(); this.tip.remove(); this.dead = true; }
loop(now) {
if (this.dead) return;
if (!document.body.contains(this.box)) { this.destroy(); return; }
if (this.tv) { const k = 0.14; this.v.cx += (this.tv.cx - this.v.cx) * k; this.v.cy += (this.tv.cy - this.v.cy) * k; this.v.s += (this.tv.s - this.v.s) * k; if (Math.abs(this.tv.s - this.v.s) / this.tv.s < 0.002) this.v = { ...this.tv }; }
this.t = (now - this.t0) / 1000; this.draw(this.t);
this.raf = requestAnimationFrame(this.loop);
}
// one device: a plate, the kind's icon, and a status mark when something is wrong
icon(c, k, x, y, z, s, batt) {
const P = this.pal, bad = s === 'D', unr = s === 'X', deg = s === 'G', mnt = s === 'M' || s === 'N';
const fg = bad ? P.bad : unr ? P.unr : deg ? P.warn : batt ? P.bad : mnt ? P.maint : k === 'A' ? P.soft : P.node;
const p = pathOf(k);
c.fillStyle = P.plate; c.strokeStyle = fg; c.lineWidth = Math.max(1, z / 12);
c.beginPath(); if (k === 'R' || k === 'A') c.arc(x, y, z * 0.62, 0, Math.PI * 2); else c.rect(x - z * 0.6, y - z * 0.6, z * 1.2, z * 1.2); c.fill();
if (bad || deg || unr || batt) c.stroke();
if (p) { c.save(); c.translate(x - z / 2, y - z / 2); c.scale(z / 24, z / 24); c.strokeStyle = fg; c.lineWidth = 1.9; c.lineCap = 'round'; c.lineJoin = 'round'; c.stroke(p); c.restore(); }
else { c.fillStyle = fg; c.fillRect(x - z / 4, y - z / 4, z / 2, z / 2); }
const m = Math.max(5, z * 0.32), mx = x + z * 0.55, my = y - z * 0.55;
if (bad) { c.fillStyle = P.bad; c.beginPath(); c.arc(mx, my, m, 0, Math.PI * 2); c.fill(); c.strokeStyle = '#fff'; c.lineWidth = Math.max(1.2, m / 3.5); c.beginPath(); c.moveTo(mx - m * 0.45, my - m * 0.45); c.lineTo(mx + m * 0.45, my + m * 0.45); c.moveTo(mx + m * 0.45, my - m * 0.45); c.lineTo(mx - m * 0.45, my + m * 0.45); c.stroke(); }
else if (deg) { c.fillStyle = P.warn; c.beginPath(); c.moveTo(mx, my - m); c.lineTo(mx + m, my + m * 0.8); c.lineTo(mx - m, my + m * 0.8); c.closePath(); c.fill(); }
else if (unr) { c.strokeStyle = P.unr; c.lineWidth = Math.max(1.2, m / 3); c.setLineDash([2, 2]); c.beginPath(); c.arc(x, y, z * 0.85, 0, Math.PI * 2); c.stroke(); c.setLineDash([]); }
}
// a small marker for crowded zoom levels: shape tells the kind, color only means trouble
dot(c, k, x, y, z, s, batt) {
const P = this.pal, col = s === 'D' ? P.bad : s === 'X' ? P.unr : s === 'G' ? P.warn : batt ? P.bad : s === 'M' || s === 'N' ? P.maint : k === 'A' ? P.soft : P.node;
c.fillStyle = col;
if (s === 'D') { c.strokeStyle = col; c.lineWidth = 1.6; c.beginPath(); c.moveTo(x - z, y - z); c.lineTo(x + z, y + z); c.moveTo(x + z, y - z); c.lineTo(x - z, y + z); c.stroke(); return; }
if (s === 'G') { c.beginPath(); c.moveTo(x, y - z * 1.2); c.lineTo(x + z * 1.1, y + z * 0.8); c.lineTo(x - z * 1.1, y + z * 0.8); c.closePath(); c.fill(); return; }
if (k === 'U') c.fillRect(x - z * 0.8, y - z * 0.6, z * 1.6, z * 1.2);
else if (k === 'S' || k === 'D' || k === 'C') c.fillRect(x - z, y - z * 0.55, z * 2, z * 1.1);
else { c.beginPath(); c.arc(x, y, z * (k === 'A' ? 0.7 : 1), 0, Math.PI * 2); c.fill(); }
}
draw(t) {
const c = this.cx, d = this.dpr, W = this.W, H = this.H, still = reduced(), P = this.pal, ws = this.ws;
c.setTransform(d, 0, 0, d, 0, 0); c.clearRect(0, 0, W, H);
const nodes = this.topo.nodes, sites = this.topo.sites, s = this.v.s;
const C = this.cam(), f3 = C.f, dcp = this.sp[0], dx = this.sx(dcp.x), dy = this.sy(dcp.y);
const spos = this.spos = sites.map((x, si) => this.sitePos(si));
// a circle lying on the ground, drawn through the camera
const ground = (r, n = 72) => { c.beginPath(); for (let i = 0; i <= n; i++) { const a = (i / n) * Math.PI * 2, q = this.pj(dcp.x + Math.cos(a) * r, dcp.y + Math.sin(a) * r); i ? c.lineTo(q[0], q[1]) : c.moveTo(q[0], q[1]); } };
// guides: the two rings, or range rings on the geographic view
const guides = this.rings ? this.rings : [1, 2, 3, 4, 5].map(k => k * this.R * 4.2), outer = guides[guides.length - 1];
c.strokeStyle = P.guide; c.lineWidth = 1;
guides.forEach(r => { ground(r); c.stroke(); });
if (f3 > 0.01) {
  // the table: spokes and half-rings, and a slow pulse travelling out from the data center
  c.globalAlpha = f3 * 0.5; c.strokeStyle = P.link;
  for (let i = 0; i < 24; i++) { const a = (i / 24) * Math.PI * 2, q0 = this.pj(dcp.x + Math.cos(a) * this.R * 2.2, dcp.y + Math.sin(a) * this.R * 2.2), q1 = this.pj(dcp.x + Math.cos(a) * outer * 1.16, dcp.y + Math.sin(a) * outer * 1.16);
    c.beginPath(); c.moveTo(q0[0], q0[1]); c.lineTo(q1[0], q1[1]); c.stroke(); }
  ground(outer * 1.16); c.stroke(); ground(guides[0] * 0.5); c.stroke();
  if (!still) for (let j = 0; j < 2; j++) { const ph = (t * 0.09 + j * 0.5) % 1; ground(outer * 1.16 * ph); c.strokeStyle = P.flow; c.globalAlpha = f3 * 0.42 * (1 - ph) * Math.min(1, ph * 6); c.lineWidth = 1.5 * ws; c.stroke(); }
  c.globalAlpha = 1; c.strokeStyle = P.guide; c.lineWidth = 1;
}
if (P.sweep && !still && f3 < 0.01) { const a = (t * 0.3) % (Math.PI * 2); const g = c.createConicGradient ? c.createConicGradient(a, dx, dy) : null;
  if (g) { g.addColorStop(0, 'rgba(71,212,255,.08)'); g.addColorStop(0.07, 'rgba(71,212,255,0)'); g.addColorStop(1, 'rgba(71,212,255,0)'); c.fillStyle = g; c.beginPath(); c.arc(dx, dy, (this.rings ? this.rings[1] * 1.08 : this.R * 21) * s, 0, Math.PI * 2); c.fill(); } }
// links: neutral unless busy or down
const ucol = u => u >= 85 ? P.bad : u >= 60 ? P.warn : null;
for (const l of this.links) {
  const down = l.st === 'D' || this.status.get(l.b) === 'D' || this.status.get(l.b) === 'X';
  const sa = this.siteOf[l.a], sb = this.siteOf[l.b];
  if (!l.wan && !(this.open(sb) || this.open(sa))) continue;
  const busy = ucol(l.u);
  if (this.problemsOnly && !down && !busy && !l.wan) continue;
  if (f3 > 0.01 && l.wan && !this.open(sa) && !this.open(sb)) {
    // an uplink arcs from the data center to the campus; light travels along it, faster when it is busier
    const A = this.sp[sa], B = this.sp[sb], za = spos[sa].z, zb = spos[sb].z, lift = Math.hypot(B.x - A.x, B.y - A.y) * s * C.m * 0.2 * f3;
    const at = q => { const u = 1 - q, w0 = u * u, w1 = 2 * u * q, w2 = q * q; return this.pj(w0 * A.x + w1 * (A.x + B.x) / 2 + w2 * B.x, w0 * A.y + w1 * (A.y + B.y) / 2 + w2 * B.y, w0 * za + w1 * ((za + zb) / 2 + lift) + w2 * zb); };
    c.strokeStyle = down ? P.bad : busy || P.link; c.lineWidth = (l.sp >= 10000 ? 2 : 1.3) * (busy || down ? 1.4 : 1) * ws;
    if (down) c.setLineDash([5 * ws, 4 * ws]);
    c.beginPath(); for (let i = 0; i <= 18; i++) { const q = at(i / 18); i ? c.lineTo(q[0], q[1]) : c.moveTo(q[0], q[1]); } c.stroke(); c.setLineDash([]);
    if (down || still) continue;
    const n = 1 + Math.round(l.u / 40), speed = 0.05 + (l.u / 100) * 0.28, col = busy || P.flow;
    for (let k = 0; k < n; k++) { const p = (t * speed + l.ph + k / n) % 1;
      for (let j = 5; j >= 0; j--) { const q = at(Math.max(0, p - j * 0.011)); c.globalAlpha = (1 - j / 6) * 0.9; c.fillStyle = col;
        if (!j && P.sweep) { c.shadowColor = col; c.shadowBlur = 10 * ws; }
        c.beginPath(); c.arc(q[0], q[1], Math.max(0.6, (2.1 - j * 0.28) * ws * q[2]), 0, Math.PI * 2); c.fill(); c.shadowBlur = 0; } }
    c.globalAlpha = 1; continue;
  }
  let ax = this.sx(this.nx[l.a]), ay = this.sy(this.ny[l.a]), bx = this.sx(this.nx[l.b]), by = this.sy(this.ny[l.b]);
  if (l.wan && !this.open(sb)) { // end at the badge's edge, not its center
    const cx = this.sx(this.sp[sb].x), cy = this.sy(this.sp[sb].y), br = this.badgeR(sb), L = Math.hypot(cx - ax, cy - ay) || 1; bx = cx - (cx - ax) / L * br; by = cy - (cy - ay) / L * br; }
  if (l.wan && !this.open(sa)) { const cx = this.sx(this.sp[sa].x), cy = this.sy(this.sp[sa].y), L = Math.hypot(bx - cx, by - cy) || 1, br = this.badgeR(sa) * 0.6; ax = cx + (bx - cx) / L * br; ay = cy + (by - cy) / L * br; }
  c.strokeStyle = down ? P.bad : busy || P.link; c.globalAlpha = down || busy ? 0.9 : 1;
  c.lineWidth = (l.wan ? (l.sp >= 10000 ? 2 : 1.3) : 1) * (busy || down ? 1.4 : 1) * ws;
  if (down) c.setLineDash([5 * ws, 4 * ws]); c.beginPath(); c.moveTo(ax, ay); c.lineTo(bx, by); c.stroke(); c.setLineDash([]); c.globalAlpha = 1;
  if (down || still || (!l.wan && s * this.R < 150)) continue;
  // traffic: a few dots travel the uplink, faster when it's busier
  const n = l.wan ? 1 + Math.round(l.u / 40) : 1, speed = 0.05 + (l.u / 100) * 0.28;
  c.fillStyle = busy || P.flow;
  for (let k = 0; k < n; k++) { const p = (t * speed + l.ph + k / n) % 1; c.beginPath(); c.arc(ax + (bx - ax) * p, ay + (by - ay) * p, 1.6 * ws, 0, Math.PI * 2); c.fill(); }
}
// campuses, far ones first so near badges overlap them
c.textAlign = 'center'; c.textBaseline = 'middle';
sites.map((x, i) => i).sort((a, b) => spos[a].gy - spos[b].gy).forEach(si => {
  const st = sites[si], p = this.sp[si], q = spos[si], x = q.x, y = q.y, r = p.r * s;
  if (x < -r - 60 || y < -r - 60 || x > W + r + 60 || y > H + r + 60) return;
  const bad = this.siteBad[si], warn = this.siteWarn[si], batt = this.siteBatt[si];
  const tone = bad || batt ? P.bad : warn ? P.warn : null;
  if (this.open(si)) {
    c.strokeStyle = tone || P.site; c.lineWidth = tone ? 1.6 : 1; c.setLineDash(tone ? [] : [3, 4]); c.beginPath(); c.arc(x, y, r, 0, Math.PI * 2); c.stroke(); c.setLineDash([]);
    if (r > 150 * ws && si !== 0) { // closet names
      c.font = `${11 * ws}px "Public Sans",system-ui,sans-serif`; c.fillStyle = P.label; c.globalAlpha = 0.7;
      Object.entries(this.closetPos[si]).forEach(([cl, [cx, cy]]) => { if (cl === 'Data center') return; c.fillText(cl, this.sx(cx), this.sy(cy) - r * 0.12); }); c.globalAlpha = 1; }
    return;
  }
  // badge: a ring that is the campus's health, its code in the middle, a mark when something is wrong
  const br = q.br, n = this.bySite[si].length || 1, okFrac = 1 - (bad + warn) / n;
  if (f3 > 0.01) {
    // where it stands on the table: a contact shadow, a stem, and a ripple on the ground when something is down
    const rx = br * 0.8, ry = rx * Math.max(0.25, C.ct);
    c.globalAlpha = f3 * (P.sweep ? 1 : 0.6); c.fillStyle = P.shadow; c.beginPath(); c.ellipse(q.gx, q.gy, rx, ry, 0, 0, Math.PI * 2); c.fill();
    if (bad && !still) { const ph = (t * 0.7 + si * 0.13) % 1; c.strokeStyle = P.bad; c.globalAlpha = f3 * 0.6 * (1 - ph); c.lineWidth = 2 * ws; c.beginPath(); c.ellipse(q.gx, q.gy, rx * (1.2 + ph * 2.2), ry * (1.2 + ph * 2.2), 0, 0, Math.PI * 2); c.stroke(); }
    c.globalAlpha = f3; c.strokeStyle = tone || P.stem; c.lineWidth = 1.2 * ws; c.beginPath(); c.moveTo(q.gx, q.gy); c.lineTo(x, y); c.stroke(); c.globalAlpha = 1;
    if (P.sweep) { const g = c.createRadialGradient(x, y, br * 0.6, x, y, br * 2.1); g.addColorStop(0, tone || P.flow); g.addColorStop(1, 'rgba(0,0,0,0)'); c.globalAlpha = (tone ? 0.38 : 0.16) * f3; c.fillStyle = g; c.beginPath(); c.arc(x, y, br * 2.1, 0, Math.PI * 2); c.fill(); c.globalAlpha = 1; }
    else { c.shadowColor = P.shadow; c.shadowBlur = 9 * f3; c.shadowOffsetY = 3 * f3; }
  }
  c.fillStyle = P.plate; c.beginPath(); c.arc(x, y, br, 0, Math.PI * 2); c.fill(); c.shadowBlur = 0; c.shadowOffsetY = 0; c.shadowColor = 'transparent';
  c.lineWidth = Math.max(2, br * 0.16); c.strokeStyle = P.site; c.beginPath(); c.arc(x, y, br, 0, Math.PI * 2); c.stroke();
  if (tone) { c.strokeStyle = tone; c.beginPath(); c.arc(x, y, br, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * Math.max(0.12, 1 - okFrac), false); c.stroke();
    if (bad && !still && f3 <= 0.01) { const ph = (t * 0.7 + si * 0.13) % 1; c.strokeStyle = P.bad; c.globalAlpha = 0.45 * (1 - ph); c.lineWidth = 2; c.beginPath(); c.arc(x, y, br * (1.15 + ph * 0.5), 0, Math.PI * 2); c.stroke(); c.globalAlpha = 1; } }
  if (si === 0) { const z = br * 1.1; const pth = pathOf('C'); if (pth) { c.save(); c.translate(x - z / 2, y - z / 2); c.scale(z / 24, z / 24); c.strokeStyle = tone || P.node; c.lineWidth = 1.8; c.stroke(pth); c.restore(); }
    if (f3 > 0.01) { // the data center is the instrument at the middle: two rings turning around it
      c.strokeStyle = tone || P.brand; c.lineCap = 'round';
      [[1.42, 1, 1.1, 2.2], [1.72, -1, 2.3, 1.2]].forEach(([rad, dir, gap, lw]) => { const a0 = (still ? 0.6 : t * 0.5 * dir) + rad; c.globalAlpha = 0.8 * f3; c.lineWidth = lw * ws; c.beginPath(); c.arc(x, y, br * rad, a0, a0 + Math.PI * 2 - gap); c.stroke(); });
      c.globalAlpha = 1; c.lineCap = 'butt'; } }
  else if (br >= 12) { c.fillStyle = tone || P.label; c.font = `600 ${Math.round(Math.max(9 * ws, Math.min(15 * ws, br * 0.58)))}px "Public Sans",system-ui,sans-serif`; c.fillText(String(st.key || '').slice(0, 4), x, y + 0.5); }
  if (tone) { const m = Math.max(7 * ws, br * 0.38), mx = x + br * 0.78, my = y - br * 0.78, cnt = bad + warn;
    c.fillStyle = tone; c.beginPath(); c.arc(mx, my, m, 0, Math.PI * 2); c.fill();
    c.fillStyle = '#fff'; c.font = `700 ${Math.round(m * 1.15)}px "Public Sans",system-ui,sans-serif`; c.fillText(cnt ? String(cnt) : '!', mx, my + 0.5); }
});
// devices, inside the campuses that are open
const zsize = (k, r) => { const base = r / (k === 'A' ? 19 : k === 'S' || k === 'U' ? 11 : 7); return Math.max(k === 'A' ? 2.5 : 4, Math.min((k === 'A' ? 18 : 30) * ws, base)); };
for (let i = 0; i < nodes.length; i++) {
  const si = this.siteOf[i]; if (!this.open(si)) continue;
  const n = nodes[i], k = n[2], st = this.status.get(i), batt = this.onBattery.has(i);
  if (k === 'A' && this.hideAP && st === 'U') continue;
  const x = this.sx(this.nx[i]), y = this.sy(this.ny[i]); if (x < -30 || y < -30 || x > W + 30 || y > H + 30) continue;
  const z = zsize(k, this.sp[si].r * s);
  if (this.problemsOnly && (st === 'U' || st === 'N') && !batt) c.globalAlpha = 0.2;
  if (z >= 11) this.icon(c, k, x, y, z, st, batt); else this.dot(c, k, x, y, z / 2.4, st, batt);
  c.globalAlpha = 1;
}
// highlights and selection
c.lineWidth = 2;
this.hl.forEach(i => { const [x, y] = this.pj(this.nx[i], this.ny[i]); c.strokeStyle = P.brand; c.beginPath(); c.arc(x, y, 10 * ws, 0, Math.PI * 2); c.stroke(); });
if (this.sel != null && this.open(this.siteOf[this.sel])) { const x = this.sx(this.nx[this.sel]), y = this.sy(this.ny[this.sel]), r = 15 * ws, b = 6 * ws; c.strokeStyle = P.brand; c.lineWidth = 2;
  [[-1, -1], [1, -1], [1, 1], [-1, 1]].forEach(([u, v]) => { c.beginPath(); c.moveTo(x + u * r, y + v * (r - b)); c.lineTo(x + u * r, y + v * r); c.lineTo(x + u * (r - b), y + v * r); c.stroke(); }); }
// labels: problems claim space first; a label that would overlap one already drawn is skipped
c.textAlign = 'center'; c.textBaseline = 'alphabetic';
const placed = [], labels = [], hit = a => placed.some(b => a[0] < b[0] + b[2] && b[0] < a[0] + a[2] && a[1] < b[1] + b[3] && b[1] < a[1] + a[3]);
const rank = si => (this.siteBad[si] || this.siteBatt[si]) ? 0 : this.siteWarn[si] ? 1 : si === 0 ? 2 : 3;
const fs = Math.round(12.5 * ws);
// badges are obstacles too, so a name never covers another campus
sites.forEach((x, si) => { if (this.open(si)) return; const br = spos[si].br, bx = spos[si].x, by = spos[si].y; placed.push([bx - br, by - br, br * 2, br * 2]); });
c.font = `600 ${fs}px "Public Sans",system-ui,sans-serif`;
sites.map((x, i) => i).sort((a, b) => rank(a) - rank(b)).forEach(si => {
  const st = sites[si], p = this.sp[si], x = spos[si].x, y = spos[si].y, op = this.open(si), r = op ? p.r * s : spos[si].br, prob = rank(si) < 2;
  if (!(prob || si === 0 || (!this.opt.wall && (op || r >= 15)))) return; // on the TV, only campuses that need attention are named
  if (x < -80 || x > W + 80 || y < -40 || y > H + 60) return;
  const label = si === 0 ? 'Data center' : campus(st.name), w = c.measureText(label).width + 12, h = fs + 8;
  const own = op ? null : placed.findIndex(b => Math.abs(b[0] + b[2] / 2 - x) < 0.5 && Math.abs(b[1] + b[3] / 2 - y) < 0.5); const mine = own != null && own >= 0 ? placed.splice(own, 1)[0] : null;
const tries = [[x - w / 2, y + r + 5], [x - w / 2, y - r - 5 - h], [x + r + 6, y - h / 2], [x - r - 6 - w, y - h / 2]].map(([bx, by]) => [bx, by, w, h]).filter(t => t[0] >= 4 && t[0] + w <= W - 4 && t[1] >= 4 && t[1] + h <= H - this.legendH()); // stay on screen and clear of the legend
let box = tries.find(t => !hit(t)); if (!box) { if (mine) placed.push(mine); if (!prob) return; box = tries.find(t => !labels.some(l => t[0] < l[0] + l[2] && l[0] < t[0] + t[2] && t[1] < l[1] + l[3] && l[1] < t[1] + t[3])); if (!box) return; } // a problem name may cover a badge, never another name: the attention list names it either way
if (mine) placed.push(mine);
  placed.push(box); labels.push(box); c.fillStyle = P.labelBg; c.fillRect(...box);
  c.fillStyle = this.siteBad[si] || this.siteBatt[si] ? P.bad : this.siteWarn[si] ? P.warn : P.label; c.fillText(label, box[0] + w / 2, box[1] + h - 6);
});
if (s * this.R > 220) { c.font = `${Math.round(11 * ws)}px "Public Sans",system-ui,sans-serif`;
  for (let i = 0; i < nodes.length; i++) { const k = nodes[i][2]; if (k === 'A' || !this.open(this.siteOf[i])) continue; const x = this.sx(this.nx[i]), y = this.sy(this.ny[i]); if (x < 0 || x > W || y < 0 || y > H) continue;
    const z = zsize(k, this.sp[this.siteOf[i]].r * s), t2 = nodes[i][6].replace(/^[A-Z0-9]+-/, ''), w = c.measureText(t2).width + 6, box = [x - w / 2, y + z * 0.75, w, 14 * ws]; if (hit(box)) continue; placed.push(box);
    c.fillStyle = P.labelBg; c.fillRect(...box); c.fillStyle = P.label; c.fillText(t2, x, box[1] + 11 * ws); } }
c.textAlign = 'start';
}
}
