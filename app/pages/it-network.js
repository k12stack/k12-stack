// Network command center: health, a live map that draws itself from uplinks, alerts folded to their root cause,
// UPS runtime, and a searchable list that scales to thousands of devices. Visible with "See network health".
import { main, esc, money, num, day, ago, rpc, act, pill, tableFixed as table, openDialog, closeDialog, toast, rec } from '../ui.js';

const campus = n => String(n || '').replace(' (demo)', '');
const debounce = (fn, ms = 250) => { let t; return (...a) => { clearTimeout(t); t = setTimeout(() => fn(...a), ms); }; };
const reduced = () => typeof matchMedia !== 'undefined' && matchMedia('(prefers-reduced-motion: reduce)').matches;
const STATUS = { U: 'Up', D: 'Down', G: 'Degraded', X: 'Unreachable', M: 'Maintenance' };
const KIND = { C: 'Core', D: 'Distribution', S: 'Access switch', R: 'Router', F: 'Firewall', W: 'Wireless controller', A: 'Access point', U: 'UPS', V: 'Server' };
const stTone = s => s === 'Up' ? 'ok' : s === 'Degraded' || s === 'Maintenance' ? 'warn' : 'bad';
const gbps = m => m >= 1000 ? `${(m / 1000).toFixed(1)} Gbps` : `${Math.round(m)} Mbps`;
const TABS = ['Command', 'Map', 'Devices', 'Power', 'Alerts'];

const S = { tab: 'Command', timer: null, topo: null, ov: null, map: null, mini: null, dev: { q: '', site: '', kind: '', status: '', page: 0 }, pow: { q: '', site: '', verdict: '' }, siteFilter: '', siteSort: 'problems' };

// ---------------------------------------------------------------- styles (scoped to the command center)
const CSS = `
.noc{--surface:rgba(9,20,31,.92);--surface-subtle:rgba(120,200,255,.04);--line:rgba(96,200,255,.16);--line-strong:rgba(96,200,255,.34);--ink:#e2f5ff;--ink-2:#a9c6d6;--muted:#6f8b9c;
 --brand:#47d4ff;--brand-soft:rgba(71,212,255,.13);--ok:#3ee2a8;--ok-bg:rgba(62,226,168,.12);--warn:#ffbf47;--warn-bg:rgba(255,191,71,.13);--bad:#ff5a6e;--bad-bg:rgba(255,90,110,.15);
 --field:rgba(6,14,22,.9);--field-line:rgba(96,200,255,.3);--hover:rgba(71,212,255,.08);--track:rgba(120,200,255,.12);--ups:#b39dff;
 color:var(--ink);background:radial-gradient(1200px 600px at 60% -10%,rgba(40,120,170,.22),transparent 60%),linear-gradient(rgba(96,200,255,.035) 1px,transparent 1px) 0 0/32px 32px,linear-gradient(90deg,rgba(96,200,255,.035) 1px,transparent 1px) 0 0/32px 32px,#04080e;
 margin:0;border-radius:6px;padding:20px 24px 28px;min-height:calc(100vh - 120px);font-variant-numeric:tabular-nums;position:relative}
.noc a{color:var(--brand)}
.noc .pill{background:var(--surface-subtle);color:var(--ink-2);border:1px solid var(--line)}.noc .pill.ok{background:var(--ok-bg);color:var(--ok);border-color:transparent}.noc .pill.warn{background:var(--warn-bg);color:var(--warn);border-color:transparent}.noc .pill.bad{background:var(--bad-bg);color:var(--bad);border-color:transparent}
.noc table{color:var(--ink)}.noc th{color:var(--muted);border-color:var(--line)}.noc td{border-color:var(--line)}.noc tr:hover td{background:var(--hover)}.noc .tablewrap{border-color:var(--line);background:transparent}
.noc input,.noc select{background:var(--field);color:var(--ink);border:1px solid var(--field-line);border-radius:6px}
.noc button.ghost{color:var(--ink);border-color:var(--line-strong);background:transparent}.noc button.primary{background:var(--brand);color:#02121c;border-color:var(--brand)}
.noc-top{display:flex;align-items:center;gap:20px;flex-wrap:wrap;margin-bottom:16px}
.noc-title{display:flex;align-items:center;gap:12px;margin-right:auto}.noc-title h1{font-size:22px;font-weight:600;margin:0;color:var(--ink);letter-spacing:.01em}.noc-title p{margin:2px 0 0;color:var(--muted);font-size:13px}
.livedot{width:10px;height:10px;border-radius:50%;background:var(--ok);box-shadow:0 0 0 0 rgba(62,226,168,.6);animation:noclive 2s infinite}.livedot.stale{background:var(--warn);animation:none}
@keyframes noclive{0%{box-shadow:0 0 0 0 rgba(62,226,168,.55)}70%{box-shadow:0 0 0 10px rgba(62,226,168,0)}100%{box-shadow:0 0 0 0 rgba(62,226,168,0)}}
.noc-tabs{display:flex;gap:2px;border:1px solid var(--line);border-radius:8px;padding:3px;background:rgba(5,12,20,.7)}
.noc-tabs button{background:transparent;border:0;color:var(--ink-2);padding:7px 14px;border-radius:6px;font-size:14px;cursor:pointer}.noc-tabs button.on{background:var(--brand-soft);color:var(--brand);box-shadow:inset 0 0 0 1px rgba(71,212,255,.35)}
.noc-tabs button:focus-visible,.noc button:focus-visible,.noc input:focus-visible,.noc select:focus-visible,.noc [tabindex]:focus-visible{outline:2px solid var(--brand);outline-offset:2px}
.noc-tabs .n{display:inline-block;min-width:18px;margin-left:6px;padding:0 5px;border-radius:9px;background:var(--bad);color:#1a0006;font-size:11px;font-weight:700;line-height:18px;text-align:center}
.noc-search{position:relative}.noc-search input{width:300px;padding:9px 12px 9px 34px}.noc-search svg{position:absolute;left:11px;top:50%;transform:translateY(-50%);color:var(--muted)}
.hud{position:relative;background:linear-gradient(180deg,rgba(14,30,46,.82),rgba(7,15,24,.86));border:1px solid var(--line);border-radius:4px;padding:16px}
.hud::before,.hud::after{content:"";position:absolute;width:14px;height:14px;border:1.5px solid var(--brand);opacity:.7;pointer-events:none}
.hud::before{top:-1px;left:-1px;border-right:0;border-bottom:0}.hud::after{bottom:-1px;right:-1px;border-left:0;border-top:0}
.hud h2{font-size:13px;font-weight:600;color:var(--ink-2);margin:0 0 12px;letter-spacing:.02em;display:flex;align-items:center;gap:8px}.hud h2 .more{margin-left:auto;font-weight:400}
.noc-grid{display:grid;grid-template-columns:minmax(0,1fr) minmax(0,1fr) 360px;gap:14px}
.g-health{grid-column:1/3;display:grid;grid-template-columns:200px minmax(0,1fr);gap:20px;align-items:center}
.g-map{grid-column:1/3;padding:0;overflow:hidden;min-height:470px}.g-alerts{grid-row:1/3;grid-column:3;display:flex;flex-direction:column;max-height:700px}
.ring{width:190px;height:190px;display:block}.ring text{fill:var(--ink)}.ring .rv{font-size:44px;font-weight:300}.ring .rl{font-size:12px;fill:var(--muted)}
.tiles{display:grid;grid-template-columns:repeat(auto-fill,minmax(150px,1fr));gap:10px}
.tile{border-left:2px solid var(--line-strong);padding:4px 0 4px 12px}.tile .v{font-size:28px;font-weight:300;line-height:1.1;color:var(--ink)}.tile .l{font-size:12px;color:var(--muted)}.tile .s{font-size:12px;color:var(--ink-2)}
.tile.ok{border-color:var(--ok)}.tile.warn{border-color:var(--warn)}.tile.bad{border-color:var(--bad)}.tile.bad .v{color:var(--bad)}
.mapbox{position:relative;width:100%;height:100%;min-height:470px}.mapbox canvas{position:absolute;inset:0;width:100%;height:100%;display:block;cursor:grab;touch-action:none}.mapbox canvas.drag{cursor:grabbing}
.maphud{position:absolute;left:12px;top:12px;display:flex;gap:6px;align-items:center;flex-wrap:wrap;pointer-events:none}.maphud>*{pointer-events:auto}
.maphud .lbl{font-size:12px;color:var(--ink-2);background:rgba(4,10,16,.7);border:1px solid var(--line);border-radius:4px;padding:4px 8px}
.mapctl{position:absolute;right:12px;top:12px;display:flex;flex-direction:column;gap:6px}.mapctl button{width:34px;height:34px;border-radius:6px;border:1px solid var(--line-strong);background:rgba(4,10,16,.8);color:var(--ink);font-size:16px;cursor:pointer;padding:0}
.maplegend{position:absolute;left:12px;bottom:12px;display:flex;gap:14px;flex-wrap:wrap;font-size:12px;color:var(--ink-2);background:rgba(4,10,16,.72);border:1px solid var(--line);border-radius:4px;padding:6px 10px}
.maplegend i{display:inline-block;width:9px;height:9px;border-radius:50%;margin-right:6px;vertical-align:-1px}
.maptip{position:absolute;pointer-events:none;background:rgba(3,10,18,.95);border:1px solid var(--line-strong);border-radius:4px;padding:8px 10px;font-size:12px;color:var(--ink);white-space:nowrap;transform:translate(12px,12px);z-index:3}
.maptip b{display:block;font-size:13px}
.alertlist{overflow:auto;display:flex;flex-direction:column;gap:8px;padding-right:4px}
.alert{border:1px solid var(--line);border-left:3px solid var(--warn);border-radius:4px;padding:10px 12px;background:rgba(5,12,20,.6);cursor:pointer}.alert.Critical{border-left-color:var(--bad)}.alert.Info{border-left-color:var(--brand)}
.alert:hover{background:var(--hover)}.alert .t{display:flex;gap:8px;align-items:baseline}.alert .t b{color:var(--ink);font-size:14px}.alert .t span{margin-left:auto;color:var(--muted);font-size:12px;white-space:nowrap}
.alert .m{font-size:13px;color:var(--ink-2);margin-top:3px}.alert .f{font-size:12px;color:var(--muted);margin-top:6px;display:flex;gap:10px;flex-wrap:wrap}.alert .fold{color:var(--brand)}
.spark{width:100%;height:84px;display:block;overflow:visible}.spark path.l{fill:none;stroke-width:2}.spark path.a{opacity:.12}.spark line{stroke:var(--line)}
.sparkwrap{position:relative}.sparkhead{display:flex;align-items:baseline;gap:8px;margin-bottom:4px}.sparkhead b{font-size:22px;font-weight:300}.sparkhead span{color:var(--muted);font-size:12px}
.sparktip{position:absolute;top:0;font-size:12px;background:rgba(3,10,18,.95);border:1px solid var(--line-strong);border-radius:4px;padding:3px 7px;pointer-events:none;white-space:nowrap;transform:translateX(-50%)}
.upsrow,.linkrow{display:grid;grid-template-columns:minmax(0,1fr) 120px 64px;gap:10px;align-items:center;padding:7px 0;border-top:1px solid var(--line);cursor:pointer}.upsrow:first-child,.linkrow:first-child{border-top:0}
.upsrow b,.linkrow b{font-size:13px;color:var(--ink)}.upsrow small,.linkrow small{display:block;color:var(--muted);font-size:12px}
.meter{height:6px;border-radius:3px;background:var(--track);overflow:hidden}.meter span{display:block;height:100%;border-radius:3px;background:var(--brand)}.meter span.warn{background:var(--warn)}.meter span.bad{background:var(--bad)}.meter span.ok{background:var(--ok)}
.mins{text-align:right;font-size:18px;font-weight:300}.mins small{font-size:11px;color:var(--muted)}
.g-trend,.g-ups,.g-links{min-height:220px}.g-sites{grid-column:1/4}
.sitegrid{display:grid;grid-template-columns:repeat(auto-fill,minmax(178px,1fr));gap:8px;margin-top:10px}
.site{border:1px solid var(--line);border-radius:4px;padding:9px 10px;background:rgba(5,12,20,.55);cursor:pointer;text-align:left;color:var(--ink)}.site:hover{background:var(--hover)}
.site b{display:block;font-size:13px;font-weight:600;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}.site small{color:var(--muted);font-size:12px}
.site.bad{border-color:rgba(255,90,110,.5);box-shadow:inset 3px 0 0 var(--bad)}.site.warn{box-shadow:inset 3px 0 0 var(--warn)}
.site .hb{height:3px;border-radius:2px;background:var(--track);margin-top:7px;overflow:hidden}.site .hb span{display:block;height:100%;background:var(--ok)}.site.bad .hb span{background:var(--bad)}.site.warn .hb span{background:var(--warn)}
.noc-filter{display:flex;gap:10px;align-items:flex-end;flex-wrap:wrap;margin-bottom:12px}.noc-filter label{display:flex;flex-direction:column;gap:4px;font-size:12px;color:var(--muted)}.noc-filter .grow{flex:1;min-width:220px}
.noc-filter input,.noc-filter select{padding:8px 10px;font-size:14px}
.nchips{display:flex;gap:6px;flex-wrap:wrap;margin-bottom:12px}.nchip{border:1px solid var(--line-strong);background:transparent;color:var(--ink-2);border-radius:999px;padding:5px 12px;font-size:13px;cursor:pointer}
.nchip.on{background:var(--brand-soft);color:var(--brand);border-color:var(--brand)}.nchip span{color:var(--muted);margin-left:4px}
.maplayout{display:grid;grid-template-columns:240px minmax(0,1fr);gap:14px}.maplayout .g-map{min-height:calc(100vh - 190px)}.maplayout .mapbox{min-height:calc(100vh - 190px)}
.rail label{display:flex;flex-direction:column;gap:4px;font-size:12px;color:var(--muted);margin-bottom:12px}.rail input,.rail select{padding:8px 10px;font-size:14px}
.rail .chk{flex-direction:row;align-items:center;gap:8px;color:var(--ink-2);font-size:13px;margin-bottom:6px}.rail .chk input{width:16px;height:16px}
.rail .hits{font-size:12px;color:var(--ink-2);max-height:260px;overflow:auto}.rail .hits button{display:block;width:100%;text-align:left;background:transparent;border:0;color:var(--ink);padding:5px 4px;border-bottom:1px solid var(--line);cursor:pointer;font-size:13px}
.drawer{position:fixed;top:0;right:0;bottom:0;width:min(520px,100%);background:#06101a;border-left:1px solid var(--line-strong);box-shadow:-20px 0 40px rgba(0,0,0,.5);z-index:40;overflow:auto;padding:20px 22px 40px;transform:translateX(100%);transition:transform .22s ease}
.drawer.open{transform:none}.drawer .x{position:absolute;top:14px;right:14px;background:transparent;border:1px solid var(--line-strong);color:var(--ink);border-radius:6px;width:32px;height:32px;cursor:pointer;font-size:18px}
.nd h2{font-size:20px;margin:0 40px 2px 0;color:var(--ink);font-weight:600;word-break:break-all}.nd .sub{color:var(--muted);font-size:13px;margin-bottom:12px}
.nd h3{font-size:13px;color:var(--ink-2);margin:18px 0 8px;font-weight:600}.nd .path{display:flex;flex-wrap:wrap;gap:4px;align-items:center;font-size:12px}.nd .path button{background:transparent;border:1px solid var(--line);color:var(--ink-2);border-radius:4px;padding:3px 7px;cursor:pointer;font-size:12px}
.nd .path button.D,.nd .path button.X{border-color:var(--bad);color:var(--bad)}.nd .path i{color:var(--muted);font-style:normal}
.nd .stats{display:grid;grid-template-columns:repeat(4,1fr);gap:8px}.nd .stats div{border-left:2px solid var(--line-strong);padding-left:8px}.nd .stats b{display:block;font-size:18px;font-weight:300;color:var(--ink)}.nd .stats span{font-size:11px;color:var(--muted)}
.nd .kv{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:6px 16px;font-size:13px}.nd .kv span{color:var(--muted);display:block;font-size:11px}.nd .kv div{color:var(--ink);word-break:break-all}
.nd .ev{font-size:13px;padding:6px 0;border-top:1px solid var(--line);color:var(--ink-2)}.nd .ev b{color:var(--ink)}.nd .ev small{color:var(--muted)}
.nd .acts{display:flex;gap:8px;flex-wrap:wrap;margin-top:12px}
.locked{max-width:620px;margin:60px auto;text-align:left}
.noc .rec{background:rgba(5,12,20,.6);border-color:var(--line)}
.noc-foot{margin-top:16px;font-size:12px;color:var(--muted)}
.uptbl .mins{font-size:16px}
@media (max-width:1180px){.noc-grid{grid-template-columns:minmax(0,1fr) minmax(0,1fr)}.g-alerts{grid-column:1/3;grid-row:auto;max-height:none}.g-sites{grid-column:1/3}.maplayout{grid-template-columns:1fr}.maplegend{gap:4px 12px;font-size:11px;right:12px}}
@media (max-width:760px){.noc{padding:14px}.noc-grid{grid-template-columns:1fr}.g-health,.g-map,.g-alerts,.g-sites{grid-column:1}.g-health{grid-template-columns:1fr;justify-items:center}
 .noc-search input{width:100%}.noc-search{width:100%}.maplayout{grid-template-columns:1fr}.nd .stats{grid-template-columns:repeat(2,1fr)}.g-map,.mapbox{min-height:380px}}
@media (prefers-reduced-motion:reduce){.livedot{animation:none}.drawer{transition:none}}
/* the same inspector, in the light dialog */
#dlg .nd{--line-strong:var(--line)}#dlg .nd .path button{color:var(--ink-2)}
`;
function injectCss() { if (document.getElementById('noccss')) return; const s = document.createElement('style'); s.id = 'noccss'; s.textContent = CSS; document.head.appendChild(s); }

// ---------------------------------------------------------------- the live map
const COL = { ok: '#47d4ff', ap: 'rgba(71,212,255,.55)', mint: '#3ee2a8', warn: '#ffbf47', bad: '#ff5a6e', unr: '#8a4352', ups: '#b39dff', srv: '#e2f5ff', maint: '#7d8a96' };

class NetMap {
  constructor(box, topo, opt = {}) {
    this.box = box; this.opt = opt; this.topo = topo;
    this.cv = document.createElement('canvas'); box.prepend(this.cv); this.cx = this.cv.getContext('2d');
    this.tip = document.createElement('div'); this.tip.className = 'maptip'; this.tip.hidden = true; box.appendChild(this.tip);
    this.status = new Map(); this.util = new Map(); this.hl = new Set(); this.sel = null; this.hideAP = false; this.problemsOnly = false; this.t0 = performance.now();
    this.layout(); this.fit(); this.bind();
    this.ro = new ResizeObserver(() => this.resize()); this.ro.observe(box); this.resize();
    this.loop = this.loop.bind(this); this.raf = requestAnimationFrame(this.loop);
  }
  layout() {
    const { sites, nodes, links } = this.topo;
    const lat0 = 29.6, k = Math.cos(lat0 * Math.PI / 180);
    const R = 0.0058;
    this.R = R;
    const P = sites.map(s => ({ x: (s.lng + 95.62) * k, y: -(s.lat - lat0), r: s.kind === 'Data center' ? R * 1.25 : s.kind === 'Admin' ? R * 0.55 : s.level === 'High' ? R * 1.1 : s.level === 'Middle' ? R * 0.95 : R * 0.82 }));
    for (let it = 0; it < 120; it++) for (let i = 0; i < P.length; i++) for (let j = i + 1; j < P.length; j++) {
      const a = P[i], b = P[j], dx = b.x - a.x, dy = b.y - a.y, d = Math.hypot(dx, dy) || 1e-6, min = (a.r + b.r) * 1.18;
      if (d < min) { const m = (min - d) / 2, ux = dx / d, uy = dy / d; a.x -= ux * m; a.y -= uy * m; b.x += ux * m; b.y += uy * m; }
    }
    this.sp = P;
    // nodes: [id, siteIdx, kind, status, parentIdx, closet, hostname, upsIdx]
    const N = nodes.length; this.nx = new Float32Array(N); this.ny = new Float32Array(N);
    this.ids = nodes.map(n => n[0]); this.idx = new Map(this.ids.map((id, i) => [id, i]));
    const bySite = sites.map(() => []); nodes.forEach((n, i) => bySite[n[1]].push(i));
    const childAP = new Map();
    nodes.forEach((n, i) => { if (n[2] === 'A' && n[4] != null) { if (!childAP.has(n[4])) childAP.set(n[4], []); childAP.get(n[4]).push(i); } });
    bySite.forEach((list, si) => {
      const c = P[si], r = c.r, dc = sites[si].kind === 'Data center';
      const closets = [...new Set(list.map(i => nodes[i][5]).filter(x => x && x !== 'MDF' && x !== 'Data center'))].sort((a, b) => parseInt(a.slice(4)) - parseInt(b.slice(4)));
      const cc = { MDF: [c.x, c.y], 'Data center': [c.x, c.y] };
      closets.forEach((cl, i) => { const a = -Math.PI / 2 + (i / closets.length) * Math.PI * 2; cc[cl] = [c.x + Math.cos(a) * r * 0.58, c.y + Math.sin(a) * r * 0.58]; });
      const swIn = {};
      if (dc) {
        const spots = { C: [[-0.28, 0], [0.28, 0]], F: [[-0.28, -0.38], [0.28, -0.38]], R: [[-0.28, -0.7], [0.28, -0.7]], W: [[0, 0.3]], U: [[-0.68, 0], [0.68, 0]] }, used = {};
        let sv = 0;
        list.forEach(i => { const kd = nodes[i][2];
          if (kd === 'V') { const a = Math.PI * (0.15 + 0.7 * (sv++ / 5)); this.nx[i] = c.x + Math.cos(a) * r * 0.72; this.ny[i] = c.y + Math.sin(a) * r * 0.72; return; }
          const s = (spots[kd] || [[0, 0]]); const u = used[kd] = (used[kd] || 0); used[kd]++; const p = s[u % s.length];
          this.nx[i] = c.x + p[0] * r; this.ny[i] = c.y + p[1] * r; });
        return;
      }
      list.forEach(i => { const n = nodes[i]; const cl = n[5] || 'MDF'; const [x, y] = cc[cl] || [c.x, c.y];
        if (n[2] === 'D') { this.nx[i] = c.x; this.ny[i] = c.y; }
        else if (n[2] === 'S') { const j = swIn[cl] = (swIn[cl] || 0); swIn[cl]++;
          if (cl === 'MDF') { this.nx[i] = c.x + r * 0.12; this.ny[i] = c.y + r * 0.12; }
          else { const a = Math.atan2(y - c.y, x - c.x) + Math.PI / 2; const off = (j - 1) * r * 0.075; this.nx[i] = x + Math.cos(a) * off; this.ny[i] = y + Math.sin(a) * off; } }
        else if (n[2] === 'U') { const a = Math.atan2(y - c.y, x - c.x); const d = cl === 'MDF' ? r * 0.16 : -r * 0.13; this.nx[i] = (cl === 'MDF' ? c.x - r * 0.14 : x + Math.cos(a) * d); this.ny[i] = (cl === 'MDF' ? c.y + r * 0.1 : y + Math.sin(a) * d); }
      });
      list.forEach(i => { const n = nodes[i]; if (n[2] !== 'A') return; const p = n[4]; const sibs = childAP.get(p) || [i]; const k2 = sibs.indexOf(i);
        const a = k2 * 2.39996 + (p || 0); const rr = r * (0.05 + 0.13 * Math.sqrt((k2 + 1) / sibs.length));
        this.nx[i] = (p != null ? this.nx[p] : c.x) + Math.cos(a) * rr; this.ny[i] = (p != null ? this.ny[p] : c.y) + Math.sin(a) * rr; });
    });
    nodes.forEach((n, i) => this.status.set(i, n[3]));
    // links: [id, aIdx, bIdx, util, media, status, speed]
    this.links = links.map(l => ({ id: l[0], a: l[1], b: l[2], u: +l[3], media: l[4], st: l[5], sp: l[6], wan: nodes[l[1]][2] === 'C' && nodes[l[2]][2] === 'D', ph: Math.random() }));
    this.linkById = new Map(this.links.map(l => [l.id, l]));
    this.siteOf = nodes.map(n => n[1]);
    this.siteBad = new Uint16Array(sites.length); this.siteWarn = new Uint16Array(sites.length); this.recount();
  }
  recount() { this.siteBad.fill(0); this.siteWarn.fill(0); this.status.forEach((s, i) => { if (s === 'D' || s === 'X') this.siteBad[this.siteOf[i]]++; else if (s === 'G') this.siteWarn[this.siteOf[i]]++; }); }
  setLive(live) {
    if (!live) return;
    this.topo.nodes.forEach((n, i) => this.status.set(i, 'U'));
    (live.nodes || []).forEach(([id, c]) => { const i = this.idx.get(id); if (i != null) this.status.set(i, c); });
    (live.links || []).forEach(([id, u, c]) => { const l = this.linkById.get(id); if (l) { l.u = +u; l.st = c; } });
    this.recount();
  }
  fit(si = null) {
    const P = si == null ? this.sp : [this.sp[si]];
    let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
    P.forEach(p => { x0 = Math.min(x0, p.x - p.r); y0 = Math.min(y0, p.y - p.r); x1 = Math.max(x1, p.x + p.r); y1 = Math.max(y1, p.y + p.r); });
    this.goal = { cx: (x0 + x1) / 2, cy: (y0 + y1) / 2, w: (x1 - x0) * 1.08, h: (y1 - y0) * 1.08 };
    if (!this.v) this.v = { ...this.goal, s: 1 };
    this.animTo = performance.now();
  }
  resize() { const r = this.box.getBoundingClientRect(); this.dpr = Math.min(2, devicePixelRatio || 1); this.W = r.width; this.H = r.height;
    this.cv.width = Math.round(r.width * this.dpr); this.cv.height = Math.round(r.height * this.dpr); this.target(); }
  target() { const g = this.goal; if (!this.W || !g) return; const s = Math.min(this.W / g.w, this.H / g.h); this.tv = { cx: g.cx, cy: g.cy, s }; if (!this.v.s || this.v.s === 1) this.v = { ...this.tv }; }
  sx(x) { return (x - this.v.cx) * this.v.s + this.W / 2; } sy(y) { return (y - this.v.cy) * this.v.s + this.H / 2; }
  wx(px) { return (px - this.W / 2) / this.v.s + this.v.cx; } wy(py) { return (py - this.H / 2) / this.v.s + this.v.cy; }
  bind() {
    const cv = this.cv; let drag = null, moved = false;
    cv.addEventListener('wheel', e => { e.preventDefault(); const r = cv.getBoundingClientRect(), mx = e.clientX - r.left, my = e.clientY - r.top;
      const f = Math.exp(-e.deltaY * 0.0015), wx = this.wx(mx), wy = this.wy(my); this.tv = null;
      this.v.s = Math.max(this.minS() * 0.6, Math.min(this.minS() * 90, this.v.s * f)); this.v.cx = wx - (mx - this.W / 2) / this.v.s; this.v.cy = wy - (my - this.H / 2) / this.v.s; }, { passive: false });
    cv.addEventListener('pointerdown', e => { drag = { x: e.clientX, y: e.clientY, cx: this.v.cx, cy: this.v.cy }; moved = false; cv.setPointerCapture(e.pointerId); cv.classList.add('drag'); });
    cv.addEventListener('pointermove', e => { const r = cv.getBoundingClientRect();
      if (drag) { const dx = e.clientX - drag.x, dy = e.clientY - drag.y; if (Math.abs(dx) + Math.abs(dy) > 3) moved = true; this.tv = null; this.v.cx = drag.cx - dx / this.v.s; this.v.cy = drag.cy - dy / this.v.s; this.tip.hidden = true; return; }
      this.hover(e.clientX - r.left, e.clientY - r.top); });
    cv.addEventListener('pointerup', e => { cv.classList.remove('drag'); const r = cv.getBoundingClientRect(); const wasDrag = moved; drag = null; if (!wasDrag) this.click(e.clientX - r.left, e.clientY - r.top); });
    cv.addEventListener('pointerleave', () => { this.tip.hidden = true; });
    cv.addEventListener('dblclick', e => { const r = cv.getBoundingClientRect(); const s = this.siteAt(e.clientX - r.left, e.clientY - r.top); if (s != null) { this.fit(s); this.target(); } });
  }
  minS() { return Math.min(this.W / this.goalAll().w, this.H / this.goalAll().h); }
  goalAll() { if (!this._ga) { let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity; this.sp.forEach(p => { x0 = Math.min(x0, p.x - p.r); y0 = Math.min(y0, p.y - p.r); x1 = Math.max(x1, p.x + p.r); y1 = Math.max(y1, p.y + p.r); }); this._ga = { w: x1 - x0, h: y1 - y0 }; } return this._ga; }
  zoom(f) { this.tv = null; this.v.s = Math.max(this.minS() * 0.6, Math.min(this.minS() * 90, this.v.s * f)); }
  siteAt(px, py) { let best = null, bd = Infinity; this.sp.forEach((p, i) => { const d = Math.hypot(this.sx(p.x) - px, this.sy(p.y) - py); if (d < p.r * this.v.s * 1.1 && d < bd) { bd = d; best = i; } }); return best; }
  nodeAt(px, py) { const rs = this.R * this.v.s; let best = null, bd = rs > 60 ? 10 : 7;
    for (let i = 0; i < this.ids.length; i++) { if (this.hideAP && this.topo.nodes[i][2] === 'A') continue; const d = Math.hypot(this.sx(this.nx[i]) - px, this.sy(this.ny[i]) - py); if (d < bd) { bd = d; best = i; } }
    return best; }
  hover(px, py) {
    const rs = this.R * this.v.s, i = rs > 26 ? this.nodeAt(px, py) : null, si = i == null ? this.siteAt(px, py) : null;
    if (i == null && si == null) { this.tip.hidden = true; this.hov = null; return; }
    this.hov = i;
    if (i != null) { const n = this.topo.nodes[i]; const s = STATUS[this.status.get(i)];
      this.tip.innerHTML = `<b>${esc(n[6])}</b>${esc(KIND[n[2]])} · ${esc(campus(this.topo.sites[n[1]].name))}${n[5] ? ' · ' + esc(n[5]) : ''}<br><span style="color:${s === 'Up' ? COL.mint : s === 'Degraded' ? COL.warn : COL.bad}">${esc(s)}</span>`; }
    else { const s = this.topo.sites[si]; const nd = this.siteBad[si], wn = this.siteWarn[si];
      this.tip.innerHTML = `<b>${esc(campus(s.name))}</b>${nd ? `<span style="color:${COL.bad}">${nd} down or unreachable</span>` : wn ? `<span style="color:${COL.warn}">${wn} degraded</span>` : `<span style="color:${COL.mint}">All devices up</span>`}<br>Double-click to zoom in`; }
    this.tip.style.left = px + 'px'; this.tip.style.top = py + 'px'; this.tip.hidden = false;
  }
  click(px, py) {
    const rs = this.R * this.v.s;
    const i = rs > 26 ? this.nodeAt(px, py) : null;
    if (i != null) { this.sel = i; this.opt.onSelect?.(this.ids[i]); return; }
    const si = this.siteAt(px, py); if (si != null) { this.fit(si); this.target(); this.opt.onSite?.(si); }
  }
  select(id, zoom = true) { const i = this.idx.get(id); if (i == null) return; this.sel = i; if (zoom) { const p = { x: this.nx[i], y: this.ny[i] }; this.goal = { cx: p.x, cy: p.y, w: this.R * 1.4, h: this.R * 1.4 }; this.target(); } }
  highlight(list) { this.hl = new Set(list.map(id => this.idx.get(id)).filter(i => i != null)); }
  fitHighlights() { if (!this.hl.size) return; let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
    this.hl.forEach(i => { x0 = Math.min(x0, this.nx[i]); y0 = Math.min(y0, this.ny[i]); x1 = Math.max(x1, this.nx[i]); y1 = Math.max(y1, this.ny[i]); });
    const pad = this.R * 0.6; this.goal = { cx: (x0 + x1) / 2, cy: (y0 + y1) / 2, w: x1 - x0 + pad * 2, h: y1 - y0 + pad * 2 }; this.target(); }
  destroy() { cancelAnimationFrame(this.raf); this.ro.disconnect(); this.cv.remove(); this.tip.remove(); this.dead = true; }
  loop(now) {
    if (this.dead) return;
    if (!document.body.contains(this.box)) { this.destroy(); return; }
    if (this.tv) { const k = 0.14; this.v.cx += (this.tv.cx - this.v.cx) * k; this.v.cy += (this.tv.cy - this.v.cy) * k; this.v.s += (this.tv.s - this.v.s) * k; if (Math.abs(this.tv.s - this.v.s) / this.tv.s < 0.002) this.v = { ...this.tv }; }
    this.draw((now - this.t0) / 1000);
    this.raf = requestAnimationFrame(this.loop);
  }
  draw(t) {
    const c = this.cx, d = this.dpr, W = this.W, H = this.H, still = reduced();
    c.setTransform(d, 0, 0, d, 0, 0); c.clearRect(0, 0, W, H);
    const rs = this.R * this.v.s, nodes = this.topo.nodes, sites = this.topo.sites;
    // radar rings around the data center
    const dcp = this.sp[0], dx = this.sx(dcp.x), dy = this.sy(dcp.y);
    c.strokeStyle = 'rgba(96,200,255,.07)'; c.lineWidth = 1;
    for (let k = 1; k <= 5; k++) { c.beginPath(); c.arc(dx, dy, k * rs * 4.2, 0, Math.PI * 2); c.stroke(); }
    if (!still) { const a = (t * 0.35) % (Math.PI * 2); const g = c.createConicGradient ? c.createConicGradient(a, dx, dy) : null;
      if (g) { g.addColorStop(0, 'rgba(71,212,255,.10)'); g.addColorStop(0.08, 'rgba(71,212,255,0)'); g.addColorStop(1, 'rgba(71,212,255,0)'); c.fillStyle = g; c.beginPath(); c.arc(dx, dy, rs * 21, 0, Math.PI * 2); c.fill(); } }
    // links
    const ucol = u => u >= 85 ? COL.bad : u >= 60 ? COL.warn : COL.ok;
    const curve = l => { const ax = this.sx(this.nx[l.a]), ay = this.sy(this.ny[l.a]), bx = this.sx(this.nx[l.b]), by = this.sy(this.ny[l.b]);
      const mx = (ax + bx) / 2, my = (ay + by) / 2, nx = -(by - ay) * 0.12, ny = (bx - ax) * 0.12; return [ax, ay, mx + nx, my + ny, bx, by]; };
    for (const l of this.links) {
      const down = l.st === 'D' || this.status.get(l.b) === 'D' || this.status.get(l.b) === 'X';
      if (!l.wan && rs < 34) continue;
      if (this.problemsOnly && !down && l.u < 85 && !l.wan) continue;
      const [ax, ay, qx, qy, bx, by] = l.wan ? curve(l) : [this.sx(this.nx[l.a]), this.sy(this.ny[l.a]), 0, 0, this.sx(this.nx[l.b]), this.sy(this.ny[l.b])];
      c.strokeStyle = down ? COL.bad : ucol(l.u); c.globalAlpha = l.wan ? (down ? 0.75 : 0.32) : 0.22; c.lineWidth = l.wan ? (l.sp >= 10000 ? 1.6 : 1) : 0.8;
      if (down) c.setLineDash([4, 4]); c.beginPath(); c.moveTo(ax, ay); if (l.wan) c.quadraticCurveTo(qx, qy, bx, by); else c.lineTo(bx, by); c.stroke(); c.setLineDash([]);
      if (down || still) continue;
      // traffic: dots travel the link, faster and denser when it is busy
      const n = l.wan ? 1 + Math.round(l.u / 30) : rs > 70 ? 1 : 0, speed = 0.06 + (l.u / 100) * 0.32;
      c.globalAlpha = 0.95; c.fillStyle = ucol(l.u);
      for (let k = 0; k < n; k++) { const p = (t * speed + l.ph + k / n) % 1, q = 1 - p;
        const x = l.wan ? q * q * ax + 2 * q * p * qx + p * p * bx : ax + (bx - ax) * p, y = l.wan ? q * q * ay + 2 * q * p * qy + p * p * by : ay + (by - ay) * p;
        c.beginPath(); c.arc(x, y, l.wan ? 1.7 : 1.2, 0, Math.PI * 2); c.fill(); }
    }
    c.globalAlpha = 1;
    // AP to switch spokes when close
    if (rs > 150 && !this.hideAP) { c.strokeStyle = 'rgba(71,212,255,.10)'; c.lineWidth = 0.6; c.beginPath();
      for (let i = 0; i < nodes.length; i++) { const n = nodes[i]; if (n[2] !== 'A' || n[4] == null) continue; c.moveTo(this.sx(this.nx[i]), this.sy(this.ny[i])); c.lineTo(this.sx(this.nx[n[4]]), this.sy(this.ny[n[4]])); } c.stroke(); }
    // site halos
    sites.forEach((s, si) => { const p = this.sp[si], x = this.sx(p.x), y = this.sy(p.y), r = p.r * this.v.s;
      if (x < -r || y < -r || x > W + r || y > H + r) return;
      const bad = this.siteBad[si], warn = this.siteWarn[si];
      c.strokeStyle = bad ? 'rgba(255,90,110,.55)' : warn ? 'rgba(255,191,71,.45)' : 'rgba(62,226,168,.16)'; c.lineWidth = bad ? 1.4 : 1;
      c.beginPath(); c.arc(x, y, r, 0, Math.PI * 2); c.stroke();
      if (bad && !still) { const ph = (t * 0.8 + si * 0.13) % 1; c.strokeStyle = `rgba(255,90,110,${0.5 * (1 - ph)})`; c.beginPath(); c.arc(x, y, r * (1 + ph * 0.45), 0, Math.PI * 2); c.stroke(); }
    });
    // nodes
    const size = k => k === 'A' ? Math.max(0.8, Math.min(3.2, rs / 55)) : k === 'S' ? Math.max(1.3, Math.min(5, rs / 26)) : k === 'U' ? Math.max(1.3, Math.min(5, rs / 26)) : k === 'D' ? Math.max(2.4, Math.min(8, rs / 15)) : Math.max(2.6, Math.min(8, rs / 14));
    for (let i = 0; i < nodes.length; i++) {
      const n = nodes[i], k = n[2], s = this.status.get(i);
      if (k === 'A' && this.hideAP && s === 'U') continue;
      const x = this.sx(this.nx[i]), y = this.sy(this.ny[i]); if (x < -10 || y < -10 || x > W + 10 || y > H + 10) continue;
      const z = size(k);
      let col = s === 'D' ? COL.bad : s === 'X' ? COL.unr : s === 'G' ? COL.warn : s === 'M' ? COL.maint : k === 'A' ? COL.ap : k === 'U' ? COL.ups : k === 'V' ? COL.srv : COL.ok;
      if (this.problemsOnly && s === 'U') { c.globalAlpha = 0.18; }
      c.fillStyle = col;
      if (k === 'A' && z < 1.6) c.fillRect(x - z / 2, y - z / 2, z, z);
      else if (k === 'U') c.fillRect(x - z * 0.8, y - z * 0.8, z * 1.6, z * 1.6);
      else { c.beginPath(); c.arc(x, y, z, 0, Math.PI * 2); c.fill(); }
      c.globalAlpha = 1;
      if (s === 'D' && !still) { const ph = (t * 1.1 + i * 0.07) % 1; c.strokeStyle = `rgba(255,90,110,${0.8 * (1 - ph)})`; c.lineWidth = 1.2; c.beginPath(); c.arc(x, y, z + 2 + ph * 9, 0, Math.PI * 2); c.stroke(); }
      if ((k === 'C' || k === 'D') && s === 'U') { c.strokeStyle = 'rgba(71,212,255,.35)'; c.lineWidth = 1; c.beginPath(); c.arc(x, y, z + 2.5, 0, Math.PI * 2); c.stroke(); }
    }
    // highlights and selection
    c.lineWidth = 1.5;
    this.hl.forEach(i => { const x = this.sx(this.nx[i]), y = this.sy(this.ny[i]); c.strokeStyle = '#ffffff'; c.beginPath(); c.arc(x, y, 7, 0, Math.PI * 2); c.stroke(); });
    if (this.sel != null) { const x = this.sx(this.nx[this.sel]), y = this.sy(this.ny[this.sel]), r = 11, b = 5; c.strokeStyle = COL.ok; c.lineWidth = 1.6;
      [[-1, -1], [1, -1], [1, 1], [-1, 1]].forEach(([u, v]) => { c.beginPath(); c.moveTo(x + u * r, y + v * (r - b)); c.lineTo(x + u * r, y + v * r); c.lineTo(x + u * (r - b), y + v * r); c.stroke(); });
      c.font = '600 12px "Public Sans",system-ui,sans-serif'; c.fillStyle = '#e2f5ff'; c.fillText(nodes[this.sel][6], x + 15, y - 8); }
    // labels
    c.textAlign = 'center'; c.font = '12px "Public Sans",system-ui,sans-serif';
    // Problem campuses get first claim on label space; a label that would overlap one already drawn moves above its campus or is skipped
    const placed = [], hit = (a) => placed.some(b => a[0] < b[0] + b[2] && b[0] < a[0] + a[2] && a[1] < b[1] + b[3] && b[1] < a[1] + a[3]);
    const rank = si => this.siteBad[si] ? 0 : this.siteWarn[si] ? 1 : si === 0 ? 2 : 3;
    sites.map((s, si) => si).sort((a, b) => rank(a) - rank(b)).forEach(si => { const s = sites[si], p = this.sp[si], x = this.sx(p.x), y = this.sy(p.y), r = p.r * this.v.s; const prob = this.siteBad[si] || this.siteWarn[si];
      if (!(r > 34 || prob || si === 0)) return; if (x < -50 || x > W + 50 || y < -20 || y > H + 40) return;
      const label = si === 0 ? 'Data center' : campus(s.name), w = c.measureText(label).width + 10;
      let box = [x - w / 2, y + r + 4, w, 17]; if (hit(box)) { box = [x - w / 2, y - r - 21, w, 17]; if (hit(box)) return; }
      placed.push(box); c.fillStyle = 'rgba(3,9,15,.8)'; c.fillRect(...box);
      c.fillStyle = this.siteBad[si] ? COL.bad : this.siteWarn[si] ? COL.warn : '#a9c6d6'; c.fillText(label, x, box[1] + 12); });
    if (rs > 120) { c.font = '11px "Public Sans",system-ui,sans-serif'; c.fillStyle = '#a9c6d6';
      for (let i = 0; i < nodes.length; i++) { const k = nodes[i][2]; if (k === 'A' || (k === 'U' && rs < 200)) continue; const x = this.sx(this.nx[i]), y = this.sy(this.ny[i]); if (x < 0 || x > W || y < 0 || y > H) continue;
        const t = nodes[i][6].replace(/^[A-Z0-9]+-/, ''), w = c.measureText(t).width + 4, box = [x - w / 2, y - size(k) - 16, w, 13]; if (hit(box)) continue; placed.push(box); c.fillText(t, x, y - size(k) - 5); } }
    c.textAlign = 'start';
  }
}

// ---------------------------------------------------------------- pieces
function ring(v) {
  const r = 78, C = 2 * Math.PI * r, p = Math.max(0, Math.min(100, +v || 0)), col = p >= 98 ? 'var(--ok)' : p >= 94 ? 'var(--warn)' : 'var(--bad)';
  const ticks = Array.from({ length: 60 }, (_, i) => { const a = (i / 60) * Math.PI * 2 - Math.PI / 2, r1 = 90, r2 = i % 5 ? 93 : 97;
    return `<line x1="${95 + Math.cos(a) * r1}" y1="${95 + Math.sin(a) * r1}" x2="${95 + Math.cos(a) * r2}" y2="${95 + Math.sin(a) * r2}" stroke="rgba(96,200,255,${i / 60 <= p / 100 ? 0.55 : 0.15})" stroke-width="1"/>`; }).join('');
  return `<svg class="ring" viewBox="0 0 190 190" role="img" aria-label="Network health ${p} out of 100">${ticks}
    <circle cx="95" cy="95" r="${r}" fill="none" stroke="var(--track)" stroke-width="8"/>
    <circle cx="95" cy="95" r="${r}" fill="none" stroke="${col}" stroke-width="8" stroke-linecap="round" stroke-dasharray="${(p / 100) * C} ${C}" transform="rotate(-90 95 95)" style="filter:drop-shadow(0 0 6px ${col})"/>
    <text x="95" y="102" text-anchor="middle" class="rv">${p.toFixed(1)}</text><text x="95" y="124" text-anchor="middle" class="rl">Network health</text></svg>`;
}
function spark(id, vals, { color = 'var(--brand)', fmt = v => v, min = null, max = null, times = [] } = {}) {
  if (vals.length < 2) return '<div class="empty">Collecting…</div>';
  const W = 300, H = 84, lo = min ?? Math.min(...vals), hi = max ?? Math.max(...vals), span = hi - lo || 1;
  const pts = vals.map((v, i) => [(i / (vals.length - 1)) * W, H - 6 - ((v - lo) / span) * (H - 14)]);
  const d = pts.map((p, i) => (i ? 'L' : 'M') + p[0].toFixed(1) + ' ' + p[1].toFixed(1)).join(' ');
  return `<div class="sparkwrap" data-spark="${id}"><svg class="spark" viewBox="0 0 ${W} ${H}" preserveAspectRatio="none" role="img" aria-label="Trend over the last ${vals.length} polls">
    <line x1="0" x2="${W}" y1="${H - 6}" y2="${H - 6}"/><path class="a" d="${d} L${W} ${H} L0 ${H} Z" fill="${color}"/><path class="l" d="${d}" stroke="${color}" vector-effect="non-scaling-stroke"/>
    <line class="cross" x1="0" x2="0" y1="0" y2="${H}" stroke="var(--ink-2)" visibility="hidden"/></svg><div class="sparktip" hidden></div></div>`;
}
function bindSpark(root, id, vals, times, fmt) {
  const w = root.querySelector(`[data-spark="${id}"]`); if (!w) return; const svg = w.querySelector('svg'), tip = w.querySelector('.sparktip'), cross = w.querySelector('.cross');
  svg.addEventListener('pointermove', e => { const r = svg.getBoundingClientRect(); const i = Math.max(0, Math.min(vals.length - 1, Math.round(((e.clientX - r.left) / r.width) * (vals.length - 1))));
    const x = (i / (vals.length - 1)) * 300; cross.setAttribute('x1', x); cross.setAttribute('x2', x); cross.setAttribute('visibility', 'visible');
    tip.hidden = false; tip.style.left = ((i / (vals.length - 1)) * r.width) + 'px'; tip.textContent = `${fmt(vals[i])} · ${times[i] ? new Date(times[i]).toLocaleTimeString('en-US', { hour: 'numeric', minute: '2-digit', second: '2-digit' }) : ''}`; });
  svg.addEventListener('pointerleave', () => { tip.hidden = true; cross.setAttribute('visibility', 'hidden'); });
}
const meter = (p, tone = '') => `<div class="meter"><span class="${tone}" style="width:${Math.max(2, Math.min(100, p))}%"></span></div>`;
const utilTone = u => u >= 85 ? 'bad' : u >= 60 ? 'warn' : '';
function alertCard(a) {
  return `<div class="alert ${esc(a.severity)}" tabindex="0" data-alert="${esc(a.id)}" data-node="${esc(a.node)}">
    <div class="t"><b>${esc(a.hostname)}</b>${pill(a.kind, a.severity === 'Critical' ? 'bad' : 'warn')}<span>${ago(a.started_at)}</span></div>
    <div class="m">${esc(campus(a.site))}${a.closet ? ' · ' + esc(a.closet) : ''} · ${esc(a.node_kind)}</div>
    <div class="m">${esc(a.message || '')}</div>
    <div class="f">${a.suppressed ? `<span class="fold">${num(a.suppressed)} dependent alerts folded in</span>` : ''}${a.acknowledged ? '<span>Acknowledged</span>' : ''}${a.ticket ? `<span>${esc(a.ticket)}</span>` : ''}</div></div>`;
}

// ---------------------------------------------------------------- node inspector (drawer in the command center, dialog elsewhere)
function nodeHtml(d) {
  const n = d.node, open = (d.events || []).filter(e => !e.ended_at && !e.upstream && e.kind !== 'Config change');
  const up = d.uptime || {}, u = d.ups_self || d.ups;
  return `<div class="nd"><h2>${esc(n.hostname)}</h2><div class="sub">${pill(n.status, stTone(n.status))} ${esc(n.kind)} · ${esc(campus(d.site.name))}${n.closet ? ' · ' + esc(n.closet) : ''}${n.rack ? ', rack ' + esc(n.rack) : ''} · since ${ago(n.status_since)}</div>
    <div class="path" aria-label="Path to the core">${(d.path || []).map((p, i) => `${i ? '<i>›</i>' : ''}<button data-goto="${esc(p.id)}" class="${esc((p.status || '')[0] === 'D' ? 'D' : p.status === 'Unreachable' ? 'X' : '')}">${esc(p.hostname)}</button>`).join('')}</div>
    <h3>Uptime</h3><div class="stats"><div><b>${up['24 hours'] ?? '—'}%</b><span>24 hours</span></div><div><b>${up['7 days'] ?? '—'}%</b><span>7 days</span></div><div><b>${up['30 days'] ?? '—'}%</b><span>30 days</span></div>
      <div><b>${n.kind === 'Access point' ? num(n.clients ?? 0) : n.cpu_pct != null ? Math.round(n.cpu_pct) + '%' : '—'}</b><span>${n.kind === 'Access point' ? 'Clients' : 'CPU'}</span></div></div>
    <p class="small muted">Uptime counts outages of this device and of anything between it and the core.</p>
    ${open.length && d.can_manage ? `<div class="acts">${open.map(e => `<button class="primary sm" data-ticket="${esc(e.id)}">Open a ticket for this ${esc(e.kind.toLowerCase())}</button><button class="ghost sm" data-ack="${esc(e.id)}">Acknowledge</button>`).join('')}</div>` : ''}
    <h3>Details</h3><div class="kv">
      <div><span>Model</span>${esc([n.vendor, n.model].filter(Boolean).join(' ') || '—')}</div><div><span>Firmware</span>${esc(n.firmware || '—')}</div>
      <div><span>IP address</span>${esc(n.ip || '—')}</div><div><span>MAC</span>${esc(n.mac || '—')}</div>
      <div><span>Serial</span>${esc(n.serial || '—')}</div><div><span>Latency</span>${n.latency_ms != null ? n.latency_ms + ' ms' : '—'}</div>
      ${n.ports_total ? `<div><span>Ports up</span>${num(n.ports_up)} of ${num(n.ports_total)}</div>` : ''}${n.poe_budget_w ? `<div><span>PoE used</span>${Math.round(n.poe_used_w)} of ${Math.round(n.poe_budget_w)} W</div>` : ''}
      ${n.temp_c != null ? `<div><span>Temperature</span>${Math.round(n.temp_c)} °C</div>` : ''}${n.role ? `<div><span>Role</span>${esc(n.role)}</div>` : ''}
      ${Object.keys(d.children || {}).length ? `<div><span>Behind it</span>${Object.entries(d.children).map(([k, v]) => `${num(v)} ${esc(k.toLowerCase())}${v > 1 ? 's' : ''}`).join(', ')}</div>` : ''}</div>
    ${u ? `<h3>${d.ups_self ? 'This UPS' : 'Power'}</h3>${d.ups && !d.ups_self ? `<p class="small">Powered by <button class="linkbtn" data-goto="${esc(d.ups.id)}">${esc(d.ups.hostname)}</button>: about <b>${num(u.projected_min)} minutes</b> of runtime at its present load.</p>` : ''}${rec(u.rec, 'UPS')}` : ''}
    ${d.protects ? `<p class="small muted">Powers ${num(d.protects.length)} devices: ${d.protects.slice(0, 8).map(p => esc(p.hostname)).join(', ')}${d.protects.length > 8 ? '…' : ''}</p>` : ''}
    ${d.lifecycle ? `<h3>Lifecycle</h3>${rec(d.lifecycle, 'Equipment')}<p class="small muted">Purchased ${day(n.purchased)} · warranty ${n.warranty_ends ? 'to ' + day(n.warranty_ends) : 'none'} · replacement ${money(n.replacement_cost)}</p>` : ''}
    ${(d.links || []).length ? `<h3>Links</h3>${table(d.links, [{ h: 'To', html: l => `<button class="linkbtn" data-goto="${esc(l.other_id)}">${esc(l.other)}</button><div class="small muted">${esc(l.port || '')} → ${esc(l.other_port || '')}</div>` },
      { h: 'Media', v: l => `${l.media}${l.carrier ? ' · ' + l.carrier : ''}` }, { h: 'Speed', v: l => gbps(l.speed) }, { h: 'Use', html: l => `${meter(l.util, utilTone(l.util))}<span class="small">${l.util}%</span>` }])}` : ''}
    <h3>Last 30 days</h3>${(d.events || []).length ? d.events.map(e => `<div class="ev"><b>${esc(e.kind)}</b>${e.upstream ? ` <small>upstream: ${esc(e.hostname)}</small>` : ''} · ${esc(e.message || '')}<br><small>${new Date(e.started_at).toLocaleString('en-US', { month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit' })}${e.ended_at ? ` · ${Math.max(1, Math.round((new Date(e.ended_at) - new Date(e.started_at)) / 60000))} min` : ' · ongoing'}</small></div>`).join('') : '<div class="empty">No outages in 30 days.</div>'}
    <div class="acts">${d.can_manage ? `<button class="ghost sm" data-maint="${n.status === 'Maintenance' ? 'off' : 'on'}">${n.status === 'Maintenance' ? 'Take out of maintenance' : 'Put in maintenance'}</button>` : ''}<button class="ghost sm" data-onmap="${esc(n.id)}">Show on the map</button></div></div>`;
}
function bindNode(root, d, reopen) {
  root.querySelectorAll('[data-goto]').forEach(b => b.addEventListener('click', () => reopen(b.dataset.goto)));
  root.querySelectorAll('[data-ack]').forEach(b => b.addEventListener('click', async () => { try { await rpc('net_ack', { p_event: b.dataset.ack }); toast('Acknowledged', 'ok'); reopen(d.node.id); refresh(); } catch (e) { toast(e.message, 'bad'); } }));
  root.querySelectorAll('[data-ticket]').forEach(b => b.addEventListener('click', async () => { try { const r = await rpc('net_open_ticket', { p_event: b.dataset.ticket }); toast(`${r.id || 'Ticket'} opened for the help desk`, 'ok'); reopen(d.node.id); refresh(); } catch (e) { toast(e.message, 'bad'); } }));
  root.querySelector('[data-maint]')?.addEventListener('click', async e => { try { await rpc('net_set_maintenance', { p_node: d.node.id, p_on: e.target.dataset.maint === 'on' }); toast(e.target.dataset.maint === 'on' ? 'In maintenance. Its alerts are paused.' : 'Back in monitoring', 'ok'); reopen(d.node.id); refresh(); } catch (err) { toast(err.message, 'bad'); } });
  root.querySelector('[data-onmap]')?.addEventListener('click', () => { if (document.getElementById('noc')) { closeDrawer(); S.focus = d.node.id; S.tab = 'Map'; render(); } else { closeDialog(); location.hash = '#/technology/network'; S.focus = d.node.id; S.tab = 'Map'; } });
}
async function openNode(id) {
  let dr = document.getElementById('nocdrawer');
  if (!dr) return;
  dr.innerHTML = '<button class="x" aria-label="Close">×</button><p class="muted">Loading…</p>'; dr.classList.add('open'); dr.querySelector('.x').addEventListener('click', closeDrawer);
  try { const d = await rpc('net_node', { p_id: id }); dr.innerHTML = '<button class="x" aria-label="Close">×</button>' + nodeHtml(d); dr.querySelector('.x').addEventListener('click', closeDrawer); dr.querySelector('.x').focus(); bindNode(dr, d, openNode); S.map?.select(id, false); }
  catch (e) { dr.innerHTML = `<button class="x" aria-label="Close">×</button><div class="notice">${esc(e.message)}</div>`; dr.querySelector('.x').addEventListener('click', closeDrawer); }
}
function closeDrawer() { document.getElementById('nocdrawer')?.classList.remove('open'); }
/** Used by the Equipment list: the same inspector in a dialog. */
export async function nodeDialog(id) {
  injectCss();
  try { const d = await rpc('net_node', { p_id: id }); openDialog(d.node.hostname, nodeHtml(d), dlg => bindNode(dlg, d, nodeDialog)); }
  catch (e) { toast(e.message, 'bad'); }
}

// ---------------------------------------------------------------- tabs
async function refresh() {
  if (!document.getElementById('noc')) { clearInterval(S.timer); S.timer = null; return; }
  try {
    if (S.ov?.demo) await rpc('net_tick').catch(() => null);
    S.ov = await rpc('net_overview');
    S.lastAt = Date.now();
    S.map?.setLive(S.ov.live); S.mini?.setLive(S.ov.live);
    updateLive();
  } catch (e) { /* keep the last picture; the dot turns amber */ }
}
function updateLive() {
  const o = S.ov; if (!o) return;
  const cnt = document.getElementById('nocalertn'); if (cnt) { const n = o.incidents.filter(a => a.severity === 'Critical').length; cnt.textContent = n; cnt.hidden = !n; }
  const sub = document.getElementById('nocsub'); if (sub) sub.textContent = `${num(o.counts.sites)} sites · ${num(o.counts.total)} devices · polled ${S.lastAt ? 'just now' : ''}`;
  if (S.tab === 'Command') drawCommandPanels();
  if (S.tab === 'Alerts') drawAlerts();
}

function drawCommandPanels() {
  const o = S.ov, c = o.counts, el = id => document.getElementById(id);
  if (!el('hudhealth')) return;
  const bad = c.down + c.unreachable;
  el('hudhealth').innerHTML = ring(o.health) + `<div class="tiles">
    <div class="tile ok"><div class="v">${num(c.up)}</div><div class="l">Devices up</div><div class="s">of ${num(c.total)}</div></div>
    <div class="tile ${c.down ? 'bad' : 'ok'}"><div class="v">${num(c.down)}</div><div class="l">Down</div><div class="s">${num(c.unreachable)} more unreachable behind them</div></div>
    <div class="tile ${c.degraded ? 'warn' : 'ok'}"><div class="v">${num(c.degraded)}</div><div class="l">Degraded</div><div class="s">${num(c.maintenance)} in maintenance</div></div>
    <div class="tile ${o.availability >= 99.9 ? 'ok' : 'warn'}"><div class="v">${(+o.availability).toFixed(2)}%</div><div class="l">Availability, 30 days</div><div class="s">all devices, outages behind switches counted</div></div>
    <div class="tile"><div class="v">${num(c.clients)}</div><div class="l">Wireless clients</div><div class="s">${num(o.kinds['Access point']?.n || 0)} access points</div></div>
    <div class="tile ${o.ups.on_battery ? 'bad' : o.ups.low ? 'warn' : 'ok'}"><div class="v">${num(o.ups.on_battery)}</div><div class="l">UPS on battery</div><div class="s">${num(o.ups.low)} under 15 min runtime · ${num(o.ups.battery_due)} batteries due</div></div>
    <div class="tile"><div class="v">${gbps(o.wan.mbps)}</div><div class="l">Campus uplinks in use</div><div class="s">of ${gbps(o.wan.capacity)}</div></div></div>`;
  el('hudalerts').innerHTML = o.incidents.length ? o.incidents.slice(0, 14).map(alertCard).join('') : '<div class="empty">No open alerts.</div>';
  el('hudalertsn').textContent = `${num(o.incidents.length)} open${bad ? ` · ${num(c.unreachable)} folded` : ''}`;
  const hv = o.samples.map(s => +s.health), wv = o.samples.map(s => +s.wan_mbps), tm = o.samples.map(s => s.at);
  el('hudtrend').innerHTML = `<div class="sparkhead"><b>${(+o.health).toFixed(1)}</b><span>Health, last ${Math.round(o.samples.length * 10 / 60)} minutes</span></div>${spark('h', hv, { color: 'var(--ok)', min: Math.min(90, ...hv), max: 100 })}
    <div class="sparkhead" style="margin-top:12px"><b>${gbps(o.wan.mbps)}</b><span>Campus uplink traffic</span></div>${spark('w', wv, { color: 'var(--brand)', min: 0 })}`;
  bindSpark(el('hudtrend'), 'h', hv, tm, v => v.toFixed(1)); bindSpark(el('hudtrend'), 'w', wv, tm, v => gbps(v));
  el('hudups').innerHTML = o.ups_watch.length ? o.ups_watch.map(u => { const m = +u.eval.projected_min;
    return `<div class="upsrow" data-node="${esc(u.id)}" tabindex="0"><div><b>${esc(u.hostname)}</b><small>${esc(campus(u.site))} · ${esc(u.eval.rec.verdict)}</small></div>
      <div>${meter(m / 30 * 100, m < 10 ? 'bad' : m < 15 ? 'warn' : 'ok')}<small>${u.eval.age_months} mo battery</small></div><div class="mins">${num(m)}<small> min</small></div></div>`; }).join('') : '<div class="empty">Every UPS is healthy.</div>';
  el('hudlinks').innerHTML = o.top_links.map(l => `<div class="linkrow"><div><b>${esc(l.b)}</b><small>${esc(campus(l.site))} · ${esc(l.media)} ${gbps(l.speed_mbps)}</small></div><div>${meter(l.util, utilTone(l.util))}</div><div class="mins">${l.util}<small>%</small></div></div>`).join('');
  drawSites();
  bindLists(document.getElementById('nocbody'));
}
function drawSites() {
  const box = document.getElementById('hudsites'); if (!box) return;
  const q = S.siteFilter.toLowerCase();
  let list = S.ov.sites.filter(s => !q || s.name.toLowerCase().includes(q) || s.key.toLowerCase().includes(q));
  list = list.sort((a, b) => S.siteSort === 'problems' ? (b.down * 3 + b.degraded + b.on_battery * 3) - (a.down * 3 + a.degraded + a.on_battery * 3) || a.name.localeCompare(b.name) : a.name.localeCompare(b.name));
  box.innerHTML = list.map(s => { const pctUp = s.nodes ? ((s.nodes - s.down - s.degraded) / s.nodes) * 100 : 100; const t = s.down || s.on_battery ? 'bad' : s.degraded ? 'warn' : '';
    return `<button class="site ${t}" data-site="${esc(s.id)}"><b>${esc(campus(s.name))}</b><small>${num(s.nodes)} devices${s.down ? ` · <span style="color:var(--bad)">${num(s.down)} down</span>` : ''}${s.on_battery ? ' · on battery' : ''}${s.degraded ? ` · ${num(s.degraded)} degraded` : ''}</small>
      <div class="hb"><span style="width:${pctUp}%"></span></div></button>`; }).join('');
  box.querySelectorAll('[data-site]').forEach(b => b.addEventListener('click', () => { S.focusSite = b.dataset.site; S.tab = 'Map'; render(); }));
}
function bindLists(root) {
  root.querySelectorAll('[data-node]').forEach(el => { if (el._b) return; el._b = 1; const go = () => openNode(el.dataset.node); el.addEventListener('click', go); el.addEventListener('keydown', e => { if (e.key === 'Enter') go(); }); });
}

async function command(body) {
  body.innerHTML = `<div class="noc-grid">
    <section class="hud g-health" id="hudhealth"></section>
    <aside class="hud g-alerts"><h2>Alerts, by root cause <span class="more small muted" id="hudalertsn"></span></h2><div class="alertlist" id="hudalerts"></div></aside>
    <section class="hud g-map"><div class="mapbox" id="minimap"><div class="maphud"><span class="lbl">Live map · each dot is a device · scroll to zoom, drag to move, click a campus</span></div>
      <div class="mapctl"><button data-z="in" aria-label="Zoom in">+</button><button data-z="out" aria-label="Zoom out">−</button><button data-z="fit" aria-label="Show the whole district">⤢</button></div>
      <div class="maplegend"><span><i style="background:${COL.ok}"></i>Switch</span><span><i style="background:${COL.ap}"></i>Access point</span><span><i style="background:${COL.ups};border-radius:1px"></i>UPS</span><span><i style="background:${COL.warn}"></i>Degraded</span><span><i style="background:${COL.bad}"></i>Down</span><span><i style="background:${COL.unr}"></i>Unreachable</span></div></div></section>
    <section class="hud g-trend"><h2>Trend</h2><div id="hudtrend"></div></section>
    <section class="hud g-ups"><h2>UPS to watch <a class="more small" href="#" data-tab-go="Power">All UPS</a></h2><div id="hudups"></div></section>
    <section class="hud g-links"><h2>Busiest uplinks</h2><div id="hudlinks"></div></section>
    <section class="hud g-sites"><h2>Campuses <span class="more"></span></h2>
      <div class="noc-filter"><label class="grow">Find a campus<input id="sitef" type="search" value="${esc(S.siteFilter)}" placeholder="Name or code"></label>
      <label>Order<select id="sites"><option value="problems" ${S.siteSort === 'problems' ? 'selected' : ''}>Problems first</option><option value="name" ${S.siteSort === 'name' ? 'selected' : ''}>A to Z</option></select></label></div>
      <div class="sitegrid" id="hudsites"></div></section></div>`;
  S.mini = new NetMap(body.querySelector('#minimap'), S.topo, { onSelect: id => openNode(id) });
  S.mini.hideAP = false; S.mini.setLive(S.ov.live);
  body.querySelectorAll('[data-z]').forEach(b => b.addEventListener('click', () => b.dataset.z === 'fit' ? (S.mini.fit(), S.mini.target()) : S.mini.zoom(b.dataset.z === 'in' ? 1.5 : 1 / 1.5)));
  body.querySelector('[data-tab-go]').addEventListener('click', e => { e.preventDefault(); S.tab = e.target.dataset.tabGo; render(); });
  body.querySelector('#sitef').addEventListener('input', e => { S.siteFilter = e.target.value; drawSites(); });
  body.querySelector('#sites').addEventListener('change', e => { S.siteSort = e.target.value; drawSites(); });
  drawCommandPanels();
}

async function mapTab(body) {
  const sites = S.topo.sites;
  body.innerHTML = `<div class="maplayout"><aside class="hud rail">
      <label>Find devices<input id="mq" type="search" placeholder="Hostname, closet, model" value="${esc(S.q)}"></label><div class="hits" id="mhits"></div>
      <label>Go to a campus<select id="msite"><option value="">Whole district</option>${sites.map(s => `<option value="${s.i}">${esc(s.i === 0 ? 'Data center' : campus(s.name))}</option>`).join('')}</select></label>
      <label class="chk"><input type="checkbox" id="mprob"> Problems only</label><label class="chk"><input type="checkbox" id="map"> Hide healthy access points</label>
      <p class="small muted">Lines from the data center are campus uplinks; moving dots are traffic, faster when busier. Amber over 60% use, red over 85%. Zoom into a campus to see its closets, switches and access points.</p>
    </aside><section class="hud g-map"><div class="mapbox" id="bigmap"><div class="mapctl"><button data-z="in" aria-label="Zoom in">+</button><button data-z="out" aria-label="Zoom out">−</button><button data-z="fit" aria-label="Show the whole district">⤢</button></div>
      <div class="maplegend"><span><i style="background:${COL.ok}"></i>Switch</span><span><i style="background:${COL.ap}"></i>Access point</span><span><i style="background:${COL.ups};border-radius:1px"></i>UPS</span><span><i style="background:${COL.srv}"></i>Server</span><span><i style="background:${COL.warn}"></i>Degraded</span><span><i style="background:${COL.bad}"></i>Down</span><span><i style="background:${COL.unr}"></i>Unreachable</span></div></div></section></div>`;
  S.map = new NetMap(body.querySelector('#bigmap'), S.topo, { onSelect: id => openNode(id), onSite: si => { body.querySelector('#msite').value = si; } });
  S.map.setLive(S.ov.live);
  body.querySelectorAll('[data-z]').forEach(b => b.addEventListener('click', () => b.dataset.z === 'fit' ? (S.map.fit(), S.map.target(), body.querySelector('#msite').value = '') : S.map.zoom(b.dataset.z === 'in' ? 1.5 : 1 / 1.5)));
  body.querySelector('#msite').addEventListener('change', e => { const v = e.target.value; S.map.fit(v === '' ? null : +v); S.map.target(); });
  body.querySelector('#mprob').addEventListener('change', e => { S.map.problemsOnly = e.target.checked; });
  body.querySelector('#map').addEventListener('change', e => { S.map.hideAP = e.target.checked; });
  const search = q => { S.q = q; const s = q.trim().toLowerCase(); const hits = s.length < 2 ? [] : S.topo.nodes.filter(n => n[6].toLowerCase().includes(s) || String(n[5] || '').toLowerCase() === s).slice(0, 300);
    S.map.highlight(hits.map(n => n[0])); if (hits.length && hits.length <= 60) S.map.fitHighlights();
    body.querySelector('#mhits').innerHTML = s.length < 2 ? '' : hits.length ? `<p>${num(hits.length)}${hits.length === 300 ? '+' : ''} found</p>${hits.slice(0, 40).map(n => `<button data-hit="${esc(n[0])}">${esc(n[6])} <span class="muted">${esc(STATUS[S.map.status.get(S.map.idx.get(n[0]))])}</span></button>`).join('')}` : '<p>No devices match. The Devices tab also searches IP, MAC and serial.</p>';
    body.querySelectorAll('[data-hit]').forEach(b => b.addEventListener('click', () => { S.map.select(b.dataset.hit); openNode(b.dataset.hit); })); };
  body.querySelector('#mq').addEventListener('input', debounce(e => search(e.target.value), 200));
  if (S.q) search(S.q);
  if (S.focus) { const id = S.focus; S.focus = null; setTimeout(() => { S.map.select(id); openNode(id); }, 50); }
  if (S.focusSite) { const si = sites.find(s => s.id === S.focusSite)?.i; S.focusSite = null; if (si != null) { body.querySelector('#msite').value = si; S.map.fit(si); S.map.target(); } }
}

async function devicesTab(body) {
  const v = S.dev;
  body.innerHTML = `<section class="hud"><div class="noc-filter">
      <label class="grow">Search<input id="dq" type="search" value="${esc(v.q)}" placeholder="Hostname, IP, MAC, model, serial, closet or campus"></label>
      <label>Campus<select id="dsite"><option value="">All</option>${S.ov.sites.map(s => `<option value="${esc(s.id)}" ${s.id === v.site ? 'selected' : ''}>${esc(campus(s.name))}</option>`).join('')}</select></label></div>
    <div id="dres"><p class="muted">Loading…</p></div></section>`;
  const draw = async () => {
    let r; try { r = await rpc('net_search', { p_q: v.q || null, p_site: v.site || null, p_kind: v.kind || null, p_status: v.status || null, p_limit: 50, p_offset: v.page * 50 }); }
    catch (e) { body.querySelector('#dres').innerHTML = `<div class="notice">${esc(e.message)}</div>`; return; }
    const pages = Math.max(1, Math.ceil(r.total / 50));
    body.querySelector('#dres').innerHTML = `<div class="nchips">${[{ v: '', n: null }, ...r.facets.kind].map(f => `<button class="nchip ${f.v === v.kind ? 'on' : ''}" data-kind="${esc(f.v)}">${f.v || 'All kinds'}${f.n != null ? `<span>${num(f.n)}</span>` : ''}</button>`).join('')}</div>
      <div class="nchips">${[{ v: '', n: null }, { v: 'Problems', n: null }, ...r.facets.status].map(f => `<button class="nchip ${f.v === v.status ? 'on' : ''}" data-st="${esc(f.v)}">${f.v || 'Any status'}${f.n != null ? `<span>${num(f.n)}</span>` : ''}</button>`).join('')}</div>` +
      table(r.rows, [{ h: 'Device', html: d => `<b>${esc(d.hostname)}</b><div class="small muted">${esc(d.kind)}${d.model ? ' · ' + esc(d.vendor || '') + ' ' + esc(d.model) : ''}</div>` },
        { h: 'Where', html: d => `${esc(campus(d.site))}<div class="small muted">${esc(d.closet || '')}</div>` }, { h: 'IP', v: d => d.ip }, { h: 'MAC', v: d => d.mac || '' },
        { h: 'Status', html: d => `${pill(d.status, stTone(d.status))}<div class="small muted">${d.status !== 'Up' ? ago(d.status_since) : ''}</div>` },
        { h: 'Load', html: d => d.kind === 'Access point' ? `<span class="small">${num(d.clients ?? 0)} clients</span>` : d.cpu != null ? `${meter(d.cpu, utilTone(d.cpu))}<span class="small">CPU ${d.cpu}%</span>` : '' },
        { h: 'Uplink', html: d => `<span class="small">${esc(d.parent || '—')}</span>` }, { h: 'UPS', html: d => `<span class="small">${esc(d.ups || '—')}</span>` }],
        { empty: 'No devices match.', rowAttr: d => `data-node="${esc(d.id)}" tabindex="0" style="cursor:pointer"` }) +
      `<div class="noc-filter" style="margin-top:10px"><span class="small muted">${num(r.total)} devices · page ${v.page + 1} of ${pages}</span>
        <button class="ghost sm" id="dprev" ${v.page ? '' : 'disabled'}>Previous</button><button class="ghost sm" id="dnext" ${v.page + 1 < pages ? '' : 'disabled'}>Next</button></div>`;
    body.querySelectorAll('[data-kind]').forEach(b => b.addEventListener('click', () => { v.kind = b.dataset.kind; v.page = 0; draw(); }));
    body.querySelectorAll('[data-st]').forEach(b => b.addEventListener('click', () => { v.status = b.dataset.st; v.page = 0; draw(); }));
    body.querySelector('#dprev')?.addEventListener('click', () => { v.page--; draw(); }); body.querySelector('#dnext')?.addEventListener('click', () => { v.page++; draw(); });
    bindLists(body);
  };
  body.querySelector('#dq').addEventListener('input', debounce(e => { v.q = e.target.value.trim(); v.page = 0; draw(); }));
  body.querySelector('#dsite').addEventListener('change', e => { v.site = e.target.value; v.page = 0; draw(); });
  await draw();
}

async function powerTab(body) {
  const v = S.pow;
  body.innerHTML = `<div id="pres"><p class="muted">Loading…</p></div>`;
  const draw = async () => {
    let r; try { r = await rpc('net_ups_list', { p_q: v.q || null, p_site: v.site || null, p_verdict: v.verdict || null }); }
    catch (e) { body.querySelector('#pres').innerHTML = `<div class="notice">${esc(e.message)}</div>`; return; }
    const s = r.summary;
    body.querySelector('#pres').innerHTML = `<section class="hud" style="margin-bottom:14px"><div class="tiles">
        <div class="tile"><div class="v">${num(s.total)}</div><div class="l">UPS units</div><div class="s">powering ${num(s.protected)} devices</div></div>
        <div class="tile ${s.on_battery ? 'bad' : 'ok'}"><div class="v">${num(s.on_battery)}</div><div class="l">On battery now</div></div>
        <div class="tile ${+s.min_runtime < 10 ? 'bad' : 'warn'}"><div class="v">${num(s.min_runtime)} min</div><div class="l">Shortest runtime</div><div class="s">median ${num(Math.round(s.median_runtime || 0))} min</div></div>
        <div class="tile ${s.replace ? 'bad' : 'ok'}"><div class="v">${num(s.replace)}</div><div class="l">Replace battery now</div><div class="s">about ${money(s.replace_cost)}</div></div>
        <div class="tile ${s.plan ? 'warn' : 'ok'}"><div class="v">${num(s.plan)}</div><div class="l">Batteries due in 6 months</div><div class="s">about ${money(s.plan_cost)}</div></div></div>
        <p class="small muted" style="margin:10px 0 0">Runtime is projected from each UPS's present load and its battery's age; a UPS's own estimate often runs high on an old battery. Click a row for the reasons.</p></section>
      <section class="hud"><div class="noc-filter"><label class="grow">Search<input id="pq" type="search" value="${esc(v.q)}" placeholder="UPS, campus, closet or model"></label>
        <label>Campus<select id="psite"><option value="">All</option>${S.ov.sites.map(x => `<option value="${esc(x.id)}" ${x.id === v.site ? 'selected' : ''}>${esc(campus(x.name))}</option>`).join('')}</select></label></div>
      <div class="nchips">${[{ v: '', n: null }, ...r.facets].map(f => `<button class="nchip ${f.v === v.verdict ? 'on' : ''}" data-v="${esc(f.v)}">${f.v || 'All'}${f.n != null ? `<span>${num(f.n)}</span>` : ''}</button>`).join('')}</div>
      ${table(r.rows.slice(0, 300), [{ h: 'UPS', html: u => `<b>${esc(u.hostname)}</b><div class="small muted">${esc(campus(u.site))} · ${esc(u.closet || '')} · ${num(u.capacity_va)} VA</div>` },
        { h: 'Load', html: u => `${meter(u.load_pct, u.load_pct > 80 ? 'warn' : '')}<span class="small">${Math.round(u.load_pct)}% · ${num(u.eval.protects)} devices</span>` },
        { h: 'Battery', html: u => `${meter(u.eval.age_months / u.battery_life_months * 100, u.eval.age_months >= u.battery_life_months ? 'bad' : u.eval.age_months >= u.battery_life_months - 6 ? 'warn' : 'ok')}<span class="small">${u.eval.age_months} of ${u.battery_life_months} months · ${u.eval.health_pct}%</span>` },
        { h: 'Runtime', num: true, html: u => `<div class="mins">${num(u.eval.projected_min)}<small> min</small></div>` },
        { h: 'Self-test', html: u => u.self_test_result ? pill(u.self_test_result, u.self_test_result === 'Passed' ? 'ok' : 'bad') : '' },
        { h: 'Recommendation', html: u => `${pill(u.eval.rec.verdict, u.eval.rec.tone)}<div class="small muted">${esc(u.eval.rec.summary)}</div>` }],
        { empty: 'No UPS units match.', rowAttr: u => `data-node="${esc(u.id)}" tabindex="0" style="cursor:pointer"`, cls: 'uptbl' })}
      ${r.rows.length > 300 ? `<p class="small muted">Showing the first 300 of ${num(r.rows.length)}. Narrow the search to see the rest.</p>` : ''}</section>`;
    body.querySelector('#pq').addEventListener('input', debounce(e => { v.q = e.target.value.trim(); draw(); }));
    body.querySelector('#psite').addEventListener('change', e => { v.site = e.target.value; draw(); });
    body.querySelectorAll('[data-v]').forEach(b => b.addEventListener('click', () => { v.verdict = b.dataset.v; draw(); }));
    bindLists(body);
  };
  await draw();
}

function drawAlerts() {
  const box = document.getElementById('alertsfull'); if (!box) return;
  const o = S.ov;
  box.innerHTML = o.incidents.length ? o.incidents.map(a => `<div class="alertwrap">${alertCard(a)}${o.can_manage ? `<div class="nd"><div class="acts" style="margin:6px 0 4px">
      ${a.acknowledged ? '' : `<button class="ghost sm" data-aack="${esc(a.id)}">Acknowledge</button>`}${a.ticket ? '' : `<button class="ghost sm" data-atk="${esc(a.id)}">Open a ticket</button>`}
      <button class="ghost sm" data-amap="${esc(a.node)}">Show on the map</button></div></div>` : ''}</div>`).join('') : '<div class="empty">No open alerts.</div>';
  box.querySelectorAll('[data-alert]').forEach(el => el.addEventListener('click', () => openNode(el.dataset.node)));
  box.querySelectorAll('[data-aack]').forEach(b => b.addEventListener('click', async () => { try { await rpc('net_ack', { p_event: b.dataset.aack }); toast('Acknowledged', 'ok'); refresh(); } catch (e) { toast(e.message, 'bad'); } }));
  box.querySelectorAll('[data-atk]').forEach(b => b.addEventListener('click', async () => { try { const r = await rpc('net_open_ticket', { p_event: b.dataset.atk }); toast(`${r.id || 'Ticket'} opened for the help desk`, 'ok'); refresh(); } catch (e) { toast(e.message, 'bad'); } }));
  box.querySelectorAll('[data-amap]').forEach(b => b.addEventListener('click', () => { S.focus = b.dataset.amap; S.tab = 'Map'; render(); }));
}
async function alertsTab(body) {
  body.innerHTML = `<section class="hud"><h2>Open alerts, one per root cause</h2>
    <p class="small muted" style="margin-top:-6px">When a switch goes down, everything behind it becomes unreachable. Those devices don't raise their own alerts; they are counted on the switch's alert instead, so the first thing you see is the thing to fix.</p>
    <div class="alertlist" id="alertsfull" style="max-height:none"></div></section>`;
  drawAlerts();
}

// ---------------------------------------------------------------- page
async function render() {
  const noc = document.getElementById('noc'); if (!noc) return;
  S.map?.destroy(); S.map = null; S.mini?.destroy(); S.mini = null; closeDrawer();
  noc.querySelectorAll('.noc-tabs button').forEach(b => { b.classList.toggle('on', b.dataset.t === S.tab); b.setAttribute('aria-selected', b.dataset.t === S.tab); });
  const body = document.getElementById('nocbody');
  await ({ Command: command, Map: mapTab, Devices: devicesTab, Power: powerTab, Alerts: alertsTab })[S.tab](body);
}

async function networkPage() {
  injectCss();
  let C; try { C = new Set(await rpc('my_capabilities', { p_app: 'technology' })); } catch { C = new Set(); }
  if (!C.has('technology.network.view')) {
    main().innerHTML = `<section class="card locked"><h1>Network command center</h1><p>Network health is visible to the Network Administrator and the IT Director. If you need it, ask the IT Director to allow <b>See network health</b> for you in Team › Access.</p></section>`;
    return;
  }
  main().innerHTML = `<div class="noc" id="noc"><header class="noc-top">
      <div class="noc-title"><span class="livedot" id="livedot" title="Live"></span><div><h1>Network command center</h1><p id="nocsub">Loading…</p></div></div>
      <nav class="noc-tabs" role="tablist">${TABS.map(t => `<button role="tab" data-t="${t}">${t}${t === 'Alerts' ? '<span class="n" id="nocalertn" hidden></span>' : ''}</button>`).join('')}</nav>
      <form class="noc-search" id="nocsearch" role="search"><svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><circle cx="11" cy="11" r="7"/><path d="m20 20-3.5-3.5"/></svg>
        <input type="search" placeholder="Find a device: hostname, IP, MAC, model" aria-label="Find a device"></form></header>
    <div id="nocbody"><p class="muted">Loading the district…</p></div>
    <aside class="drawer" id="nocdrawer" aria-label="Device details"></aside>
    <p class="noc-foot" id="nocfoot"></p></div>`;
  try {
    const first = await rpc('net_overview');
    if (first.demo) await rpc('net_tick').catch(() => null);
    [S.ov, S.topo] = await Promise.all([rpc('net_overview'), rpc('net_topology')]);
  } catch (e) { document.getElementById('nocbody').innerHTML = `<div class="notice">${esc(e.message)}</div>`; return; }
  S.lastAt = Date.now();
  document.getElementById('nocfoot').textContent = S.ov.demo
    ? 'Demo: a simulated poller changes the network every few seconds so you can watch it work. In a district, a small poller on the district network (SNMP and ping) writes the same data; nothing leaves the district.'
    : 'Data from the district poller.';
  document.querySelectorAll('.noc-tabs button').forEach(b => b.addEventListener('click', () => { S.tab = b.dataset.t; render(); }));
  document.getElementById('nocsearch').addEventListener('submit', e => { e.preventDefault(); const q = e.target.querySelector('input').value.trim(); if (!q) return; S.dev = { q, site: '', kind: '', status: '', page: 0 }; S.tab = 'Devices'; render(); });
  document.addEventListener('keydown', function esc_(e) { if (!document.getElementById('noc')) return document.removeEventListener('keydown', esc_); if (e.key === 'Escape') closeDrawer(); });
  updateLive();
  await render();
  clearInterval(S.timer);
  S.timer = setInterval(() => { refresh(); const dot = document.getElementById('livedot'); if (dot) dot.classList.toggle('stale', Date.now() - (S.lastAt || 0) > 30000); }, 8000);
}

export default { Network: networkPage };
