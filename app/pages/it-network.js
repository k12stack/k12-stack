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
const TABS = ['Command', 'Map', 'Devices', 'Power', 'Alerts', 'Discover'];

const S = { tab: 'Command', timer: null, topo: null, ov: null, map: null, mini: null, dev: { q: '', site: '', kind: '', status: '', page: 0 }, pow: { q: '', site: '', verdict: '' }, siteFilter: '', siteSort: 'problems', mode: (() => { try { return localStorage.getItem('k12.netmap') || 'rings'; } catch { return 'rings'; } })(), wall: false, tour: true, three: (() => { try { return localStorage.getItem('k12.net3d') !== '0'; } catch { return true; } })() };

// ---------------------------------------------------------------- styles (scoped to the command center)
const CSS = `
/* Light follows high-performance HMI practice (ISA-101): a calm gray field where only problems carry color.
   Dark is the command-center look. Both follow the site's light/dark switch. */
.noc{--surface:#ffffff;--surface-subtle:#f3f5f8;--line:rgba(23,40,58,.12);--line-strong:rgba(23,40,58,.24);--ink:#15202b;--ink-2:#3b4a58;--muted:#5d6b79;
--brand:#0a63a0;--brand-soft:rgba(10,99,160,.10);--ok:#1b7a50;--ok-bg:rgba(27,122,80,.10);--warn:#9c5a00;--warn-bg:rgba(214,140,0,.15);--bad:#c0283a;--bad-bg:rgba(192,40,58,.10);
--field:#ffffff;--field-line:rgba(23,40,58,.26);--hover:rgba(10,99,160,.06);--track:rgba(23,40,58,.10);--ups:#6650c4;--hud:#ffffff;--hud-2:#ffffff;--glow:transparent;--overlay:rgba(255,255,255,.88);
--m-node:#5b6d7e;--m-soft:rgba(91,109,126,.5);--m-link:rgba(56,78,100,.30);--m-guide:rgba(56,78,100,.10);--m-label:#24323f;--m-label-bg:rgba(255,255,255,.9);--m-site:rgba(56,78,100,.28);
--m-flow:rgba(10,99,160,.75);--m-unr:#8a5662;--m-maint:#8994a0;--m-plate:#ffffff;--m-sweep:0;--m-shadow:rgba(23,40,58,.20);--m-stem:rgba(56,78,100,.34);
color:var(--ink);background:#e8ecf0;margin:0;border-radius:6px;padding:20px 24px 28px;min-height:calc(100vh - 120px);font-variant-numeric:tabular-nums;position:relative}
html[data-theme=dark] .noc{--surface:rgba(9,20,31,.92);--surface-subtle:rgba(120,200,255,.04);--line:rgba(96,200,255,.16);--line-strong:rgba(96,200,255,.34);--ink:#e2f5ff;--ink-2:#a9c6d6;--muted:#7b97a8;
--brand:#47d4ff;--brand-soft:rgba(71,212,255,.13);--ok:#3ee2a8;--ok-bg:rgba(62,226,168,.12);--warn:#ffbf47;--warn-bg:rgba(255,191,71,.13);--bad:#ff5a6e;--bad-bg:rgba(255,90,110,.15);
--field:rgba(6,14,22,.9);--field-line:rgba(96,200,255,.3);--hover:rgba(71,212,255,.08);--track:rgba(120,200,255,.12);--ups:#b39dff;--hud:rgba(14,30,46,.82);--hud-2:rgba(7,15,24,.86);--glow:rgba(71,212,255,.7);--overlay:rgba(4,10,16,.82);
--m-node:#8fbfd8;--m-soft:rgba(120,180,215,.45);--m-link:rgba(96,200,255,.30);--m-guide:rgba(96,200,255,.07);--m-label:#bcd6e5;--m-label-bg:rgba(3,9,15,.82);--m-site:rgba(96,200,255,.22);
--m-flow:rgba(71,212,255,.95);--m-unr:#a65a6b;--m-maint:#7d8a96;--m-plate:#08131d;--m-sweep:1;--m-shadow:rgba(0,0,0,.55);--m-stem:rgba(96,200,255,.38);
background:radial-gradient(1200px 600px at 60% -10%,rgba(40,120,170,.22),transparent 60%),linear-gradient(rgba(96,200,255,.035) 1px,transparent 1px) 0 0/32px 32px,linear-gradient(90deg,rgba(96,200,255,.035) 1px,transparent 1px) 0 0/32px 32px,#04080e}
.noc a{color:var(--brand)}
.noc .pill{background:var(--surface-subtle);color:var(--ink-2);border:1px solid var(--line)}.noc .pill.ok{background:var(--ok-bg);color:var(--ok);border-color:transparent}.noc .pill.warn{background:var(--warn-bg);color:var(--warn);border-color:transparent}.noc .pill.bad{background:var(--bad-bg);color:var(--bad);border-color:transparent}
.noc table{color:var(--ink)}.noc th{color:var(--muted);border-color:var(--line)}.noc td{border-color:var(--line)}.noc tr:hover td{background:var(--hover)}.noc .tablewrap{border-color:var(--line);background:transparent}
.noc input,.noc select,.noc textarea{background:var(--field);color:var(--ink);border:1px solid var(--field-line);border-radius:6px}
.noc button.ghost{color:var(--ink);border-color:var(--line-strong);background:transparent}.noc button.primary{background:var(--brand);color:#fff;border-color:var(--brand)}html[data-theme=dark] .noc button.primary{color:#02121c}
.noc-top{display:flex;align-items:center;gap:16px;flex-wrap:wrap;margin-bottom:16px}
.noc-title{display:flex;align-items:center;gap:12px;margin-right:auto}.noc-title h1{font-size:22px;font-weight:600;margin:0;color:var(--ink);letter-spacing:.01em}.noc-title p{margin:2px 0 0;color:var(--muted);font-size:13px}
.noc-tools{display:flex;gap:6px;align-items:center}
.noc-tool{display:inline-flex;align-items:center;gap:6px;height:36px;padding:0 12px;border-radius:8px;border:1px solid var(--line-strong);background:var(--surface);color:var(--ink);font-size:14px;cursor:pointer}
.noc-tool svg{width:18px;height:18px}.noc-tool:hover{background:var(--hover)}
.noc .themebtn{border:1px solid var(--line-strong);background:var(--surface);color:var(--ink);border-radius:8px;width:36px;height:36px}
.livedot{width:10px;height:10px;border-radius:50%;background:var(--ok);box-shadow:0 0 0 0 rgba(62,226,168,.6);animation:noclive 2s infinite}.livedot.stale{background:var(--warn);animation:none}
@keyframes noclive{0%{box-shadow:0 0 0 0 rgba(27,122,80,.45)}70%{box-shadow:0 0 0 10px rgba(27,122,80,0)}100%{box-shadow:0 0 0 0 rgba(27,122,80,0)}}
.noc-tabs{display:flex;gap:2px;border:1px solid var(--line);border-radius:8px;padding:3px;background:var(--surface)}
.noc-tabs button{background:transparent;border:0;color:var(--ink-2);padding:7px 14px;border-radius:6px;font-size:14px;cursor:pointer}.noc-tabs button.on{background:var(--brand-soft);color:var(--brand);box-shadow:inset 0 0 0 1px var(--line-strong)}
.noc-tabs button:focus-visible,.noc button:focus-visible,.noc input:focus-visible,.noc select:focus-visible,.noc textarea:focus-visible,.noc [tabindex]:focus-visible{outline:2px solid var(--brand);outline-offset:2px}
.noc-tabs .n{display:inline-block;min-width:18px;margin-left:6px;padding:0 5px;border-radius:9px;background:var(--bad);color:#fff;font-size:11px;font-weight:700;line-height:18px;text-align:center}
.noc-search{position:relative}.noc-search input{width:280px;padding:9px 12px 9px 34px}.noc-search svg{position:absolute;left:11px;top:50%;transform:translateY(-50%);color:var(--muted)}
.hud{position:relative;background:linear-gradient(180deg,var(--hud),var(--hud-2));border:1px solid var(--line);border-radius:6px;padding:16px}
html[data-theme=dark] .hud{border-radius:4px}
html[data-theme=dark] .hud::before,html[data-theme=dark] .hud::after{content:"";position:absolute;width:14px;height:14px;border:1.5px solid var(--brand);opacity:.7;pointer-events:none}
html[data-theme=dark] .hud::before{top:-1px;left:-1px;border-right:0;border-bottom:0}html[data-theme=dark] .hud::after{bottom:-1px;right:-1px;border-left:0;border-top:0}
.hud h2{font-size:13px;font-weight:600;color:var(--ink-2);margin:0 0 12px;letter-spacing:.02em;display:flex;align-items:center;gap:8px}.hud h2 .more{margin-left:auto;font-weight:400}
.noc-grid{display:grid;grid-template-columns:minmax(0,1fr) minmax(0,1fr) 360px;gap:14px}
.g-health{grid-column:1/3;display:grid;grid-template-columns:200px minmax(0,1fr);gap:20px;align-items:center}
.g-map{grid-column:1/3;padding:0;overflow:hidden;min-height:520px}.g-alerts{grid-row:1/3;grid-column:3;display:flex;flex-direction:column;max-height:760px}
.ring{width:190px;height:190px;display:block}.ring text{fill:var(--ink)}.ring .rv{font-size:44px;font-weight:300}.ring .rl{font-size:12px;fill:var(--muted)}
.tiles{display:grid;grid-template-columns:repeat(auto-fill,minmax(150px,1fr));gap:10px}
.tile{border-left:2px solid var(--line-strong);padding:4px 0 4px 12px}.tile .v{font-size:28px;font-weight:300;line-height:1.1;color:var(--ink)}.tile .l{font-size:12px;color:var(--muted)}.tile .s{font-size:12px;color:var(--ink-2)}
.tile.warn{border-color:var(--warn)}.tile.bad{border-color:var(--bad)}.tile.bad .v{color:var(--bad)}
.mapbox{position:relative;width:100%;height:100%;min-height:520px;background:var(--m-bg,transparent)}.mapbox canvas{position:absolute;inset:0;width:100%;height:100%;display:block;cursor:grab;touch-action:none}.mapbox canvas.drag{cursor:grabbing}
.maphud{position:absolute;left:12px;top:12px;display:flex;gap:6px;align-items:center;flex-wrap:wrap;pointer-events:none}.maphud>*{pointer-events:auto}
.maphud .lbl{font-size:12px;color:var(--ink-2);background:var(--overlay);border:1px solid var(--line);border-radius:4px;padding:4px 8px}
.mapctl{position:absolute;right:12px;top:12px;display:flex;flex-direction:column;gap:6px}.mapctl button{width:36px;height:36px;border-radius:6px;border:1px solid var(--line-strong);background:var(--overlay);color:var(--ink);font-size:16px;cursor:pointer;padding:0;display:grid;place-items:center}
.mapctl button svg{width:18px;height:18px}
.maplegend{position:absolute;left:12px;bottom:12px;right:60px;display:flex;gap:6px 14px;flex-wrap:wrap;font-size:12px;color:var(--ink-2);background:var(--overlay);border:1px solid var(--line);border-radius:6px;padding:7px 10px;pointer-events:none;width:max-content;max-width:calc(100% - 84px)}
.maplegend span{display:inline-flex;align-items:center;gap:5px}.maplegend svg{width:16px;height:16px;color:var(--m-node)}
.maplegend .sep{width:1px;align-self:stretch;background:var(--line)}
.lg-st{display:inline-block;width:12px;height:12px}
.maptip{position:absolute;pointer-events:none;background:var(--overlay);border:1px solid var(--line-strong);border-radius:6px;padding:8px 10px;font-size:12px;color:var(--ink);white-space:nowrap;transform:translate(12px,12px);z-index:3;box-shadow:0 6px 20px rgba(0,0,0,.12)}
.maptip b{display:block;font-size:13px}
.alertlist{overflow:auto;display:flex;flex-direction:column;gap:8px;padding-right:4px}
.alert{border:1px solid var(--line);border-left:3px solid var(--warn);border-radius:4px;padding:10px 12px;background:var(--surface);cursor:pointer}.alert.Critical{border-left-color:var(--bad)}.alert.Info{border-left-color:var(--brand)}
.alert:hover{background:var(--hover)}.alert .t{display:flex;gap:8px;align-items:baseline}.alert .t b{color:var(--ink);font-size:14px}.alert .t span{margin-left:auto;color:var(--muted);font-size:12px;white-space:nowrap}
.alert .m{font-size:13px;color:var(--ink-2);margin-top:3px}.alert .f{font-size:12px;color:var(--muted);margin-top:6px;display:flex;gap:10px;flex-wrap:wrap}.alert .fold{color:var(--brand)}
.spark{width:100%;height:84px;display:block;overflow:visible}.spark path.l{fill:none;stroke-width:2}.spark path.a{opacity:.12}.spark line{stroke:var(--line)}
.sparkwrap{position:relative}.sparkhead{display:flex;align-items:baseline;gap:8px;margin-bottom:4px}.sparkhead b{font-size:22px;font-weight:300}.sparkhead span{color:var(--muted);font-size:12px}
.sparktip{position:absolute;top:0;font-size:12px;background:var(--overlay);border:1px solid var(--line-strong);border-radius:4px;padding:3px 7px;pointer-events:none;white-space:nowrap;transform:translateX(-50%)}
.upsrow,.linkrow{display:grid;grid-template-columns:minmax(0,1fr) 120px 64px;gap:10px;align-items:center;padding:7px 0;border-top:1px solid var(--line);cursor:pointer}.upsrow:first-child,.linkrow:first-child{border-top:0}
.upsrow b,.linkrow b{font-size:13px;color:var(--ink)}.upsrow small,.linkrow small{display:block;color:var(--muted);font-size:12px}
.meter{height:6px;border-radius:3px;background:var(--track);overflow:hidden}.meter span{display:block;height:100%;border-radius:3px;background:var(--m-node)}.meter span.warn{background:var(--warn)}.meter span.bad{background:var(--bad)}.meter span.ok{background:var(--ok)}
.mins{text-align:right;font-size:18px;font-weight:300}.mins small{font-size:11px;color:var(--muted)}
.g-trend,.g-ups,.g-links{min-height:220px}.g-sites{grid-column:1/4}
.sitegrid{display:grid;grid-template-columns:repeat(auto-fill,minmax(178px,1fr));gap:8px;margin-top:10px}
.site{border:1px solid var(--line);border-radius:4px;padding:9px 10px;background:var(--surface);cursor:pointer;text-align:left;color:var(--ink)}.site:hover{background:var(--hover)}
.site b{display:block;font-size:13px;font-weight:600;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}.site small{color:var(--muted);font-size:12px}
.site.bad{border-color:var(--bad);box-shadow:inset 3px 0 0 var(--bad)}.site.warn{box-shadow:inset 3px 0 0 var(--warn)}
.site .hb{height:3px;border-radius:2px;background:var(--track);margin-top:7px;overflow:hidden}.site .hb span{display:block;height:100%;background:var(--m-node)}.site.bad .hb span{background:var(--bad)}.site.warn .hb span{background:var(--warn)}
.noc-filter{display:flex;gap:10px;align-items:flex-end;flex-wrap:wrap;margin-bottom:12px}.noc-filter label{display:flex;flex-direction:column;gap:4px;font-size:12px;color:var(--muted)}.noc-filter .grow{flex:1;min-width:220px}
.noc-filter input,.noc-filter select{padding:8px 10px;font-size:14px}
.nchips{display:flex;gap:6px;flex-wrap:wrap;margin-bottom:12px}.nchip{border:1px solid var(--line-strong);background:transparent;color:var(--ink-2);border-radius:999px;padding:5px 12px;font-size:13px;cursor:pointer}
.nchip.on{background:var(--brand-soft);color:var(--brand);border-color:var(--brand)}.nchip span{color:var(--muted);margin-left:4px}
.maplayout{display:grid;grid-template-columns:250px minmax(0,1fr);gap:14px}.maplayout .g-map{grid-column:auto}.maplayout .g-map{min-height:calc(100vh - 190px)}.maplayout .mapbox{min-height:calc(100vh - 190px)}
.rail label{display:flex;flex-direction:column;gap:4px;font-size:12px;color:var(--muted);margin-bottom:12px}.rail input,.rail select{padding:8px 10px;font-size:14px}
.rail .chk{flex-direction:row;align-items:center;gap:8px;color:var(--ink-2);font-size:13px;margin-bottom:6px}.rail .chk input{width:16px;height:16px}
.rail .seg{display:grid;grid-template-columns:1fr 1fr;border:1px solid var(--line-strong);border-radius:8px;overflow:hidden;margin-bottom:12px}
.rail .seg button{border:0;background:transparent;color:var(--ink-2);padding:8px 6px;font-size:13px;cursor:pointer}.rail .seg button.on{background:var(--brand-soft);color:var(--brand);font-weight:600}
.rail .hits{font-size:12px;color:var(--ink-2);max-height:260px;overflow:auto}.rail .hits button{display:block;width:100%;text-align:left;background:transparent;border:0;color:var(--ink);padding:5px 4px;border-bottom:1px solid var(--line);cursor:pointer;font-size:13px}
.drawer{position:fixed;top:0;right:0;bottom:0;width:min(520px,100%);background:var(--surface);border-left:1px solid var(--line-strong);box-shadow:-20px 0 40px rgba(0,0,0,.18);z-index:120;overflow:auto;padding:20px 22px 40px;transform:translateX(100%);transition:transform .22s ease}
html[data-theme=dark] .drawer{background:#06101a}
.drawer.open{transform:none}.drawer .x{position:absolute;top:14px;right:14px;background:transparent;border:1px solid var(--line-strong);color:var(--ink);border-radius:6px;width:32px;height:32px;cursor:pointer;font-size:18px}
.nd h2{font-size:20px;margin:0 40px 2px 0;color:var(--ink);font-weight:600;word-break:break-all;display:flex;gap:10px;align-items:center}.nd h2 svg{width:26px;height:26px;flex:none;color:var(--m-node)}.nd .sub{color:var(--muted);font-size:13px;margin-bottom:12px}
.nd h3{font-size:13px;color:var(--ink-2);margin:18px 0 8px;font-weight:600}.nd .path{display:flex;flex-wrap:wrap;gap:4px;align-items:center;font-size:12px}.nd .path button{background:transparent;border:1px solid var(--line);color:var(--ink-2);border-radius:4px;padding:3px 7px;cursor:pointer;font-size:12px}
.nd .path button.D,.nd .path button.X{border-color:var(--bad);color:var(--bad)}.nd .path i{color:var(--muted);font-style:normal}
.nd .stats{display:grid;grid-template-columns:repeat(4,1fr);gap:8px}.nd .stats div{border-left:2px solid var(--line-strong);padding-left:8px}.nd .stats b{display:block;font-size:18px;font-weight:300;color:var(--ink)}.nd .stats span{font-size:11px;color:var(--muted)}
.nd .kv{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:6px 16px;font-size:13px}.nd .kv span{color:var(--muted);display:block;font-size:11px}.nd .kv div{color:var(--ink);word-break:break-all}
.nd .ev{font-size:13px;padding:6px 0;border-top:1px solid var(--line);color:var(--ink-2)}.nd .ev b{color:var(--ink)}.nd .ev small{color:var(--muted)}
.nd .acts{display:flex;gap:8px;flex-wrap:wrap;margin-top:12px}
.locked{max-width:620px;margin:60px auto;text-align:left}
.noc .rec{background:var(--surface);border-color:var(--line)}
.noc-foot{margin-top:16px;font-size:12px;color:var(--muted)}
.uptbl .mins{font-size:16px}
.devicon{display:inline-flex;vertical-align:-4px;margin-right:6px;color:var(--m-node)}.devicon svg{width:18px;height:18px}
/* discovery */
.disc{display:grid;grid-template-columns:minmax(0,1fr) minmax(0,1fr);gap:14px}.disc .wide{grid-column:1/-1}
.disc ol.how{margin:0;padding-left:20px;color:var(--ink-2);font-size:14px;line-height:1.5}.disc ol.how li{margin-bottom:6px}
.disc label{display:flex;flex-direction:column;gap:4px;font-size:13px;color:var(--muted);margin-bottom:10px}.disc textarea{font:inherit;font-size:14px;padding:8px 10px;min-height:96px}.disc select{padding:8px 10px;font-size:14px}
.disc .row2{display:grid;grid-template-columns:minmax(0,1fr) minmax(0,1fr);gap:10px}
.coll{display:flex;align-items:center;gap:10px;padding:10px 0;border-top:1px solid var(--line)}.coll:first-child{border-top:0}.coll b{color:var(--ink)}.coll small{display:block;color:var(--muted)}.coll .grow{flex:1}
.codebox{font:600 34px/1.2 ui-monospace,SFMono-Regular,Menlo,monospace;letter-spacing:.08em;padding:14px 16px;border:1px dashed var(--line-strong);border-radius:8px;text-align:center;margin:10px 0;color:var(--ink);background:var(--surface-subtle)}
.cmd{font:13px/1.5 ui-monospace,SFMono-Regular,Menlo,monospace;background:var(--surface-subtle);border:1px solid var(--line);border-radius:6px;padding:10px 12px;white-space:pre-wrap;word-break:break-all;color:var(--ink)}
.runbar{display:flex;gap:18px;flex-wrap:wrap;align-items:baseline;margin-bottom:10px}.runbar b{font-size:24px;font-weight:300;color:var(--ink)}.runbar span{color:var(--muted);font-size:12px;display:block}
.ch{font-size:12px;color:var(--muted)}.ch b{color:var(--ink);font-weight:600}
/* TV wall: full screen, read from across the room (about 1 inch of text per 10 feet) */
.noc.wall{position:fixed;inset:0;z-index:100;border-radius:0;margin:0;padding:clamp(14px,1.4vw,36px);min-height:100vh;font-size:clamp(15px,1.05vw,30px);display:grid;grid-template-rows:auto minmax(0,1fr);gap:clamp(10px,1vw,24px);cursor:default}
.noc.wall.idle{cursor:none}
.noc.wall .noc-top,.noc.wall #nocbody>*:not(.wallgrid),.noc.wall .noc-foot{display:none}
.wallhead{display:flex;align-items:center;gap:1.2em;flex-wrap:wrap}
.wallhead h1{font-size:1.5em;font-weight:600;margin:0;color:var(--ink)}.wallhead .sub{color:var(--muted);font-size:.8em}
.wallhead .big{display:flex;align-items:baseline;gap:.35em;padding-left:1em;border-left:2px solid var(--line-strong)}.wallhead .big b{font-size:2.1em;font-weight:300;line-height:1;color:var(--ink)}.wallhead .big span{color:var(--muted);font-size:.8em}
.wallhead .big.bad b{color:var(--bad)}.wallhead .big.warn b{color:var(--warn)}
.wallhead .clock{margin-left:auto;font-size:1.6em;font-weight:300;color:var(--ink)}
.wallhead .wbtn{font-size:.75em;padding:.45em .9em;border-radius:8px;border:1px solid var(--line-strong);background:var(--surface);color:var(--ink);cursor:pointer}
.noc.wall #nocbody{min-height:0;display:flex;flex-direction:column}
.wallgrid{display:grid;grid-template-columns:minmax(0,1fr) minmax(18em,27%);gap:clamp(10px,1vw,24px);min-height:0;flex:1}.wallgrid .g-map{grid-column:auto}
.wallgrid .g-map{min-height:0;height:100%}.wallgrid .mapbox{min-height:0;height:100%}
.wallside{display:flex;flex-direction:column;gap:clamp(10px,1vw,24px);min-height:0}
.wallside .hud{flex:none}.wallside .attn{flex:1;min-height:0;overflow:hidden;display:flex;flex-direction:column}
.wallside h2{font-size:.85em}
.wattn{display:flex;flex-direction:column;gap:.5em;overflow:hidden}
.wattn .wa{border-left:.25em solid var(--warn);padding:.45em .7em;background:var(--surface-subtle);border-radius:4px}.wattn .wa.Critical{border-color:var(--bad)}
.wattn .wa b{display:block;font-size:1em;color:var(--ink)}.wattn .wa span{display:block;font-size:.78em;color:var(--ink-2)}
.wattn .clear{font-size:1.2em;color:var(--ok);padding:.6em 0}
.wallnums{display:grid;grid-template-columns:1fr 1fr;gap:.6em}.wallnums div{border-left:2px solid var(--line-strong);padding-left:.6em}.wallnums b{display:block;font-size:1.6em;font-weight:300;color:var(--ink);line-height:1.1}.wallnums span{font-size:.72em;color:var(--muted)}
.wallnums .bad b{color:var(--bad)}.wallnums .warn b{color:var(--warn)}
.wall .maplegend{font-size:.72em}.wall .maplegend svg{width:1.3em;height:1.3em}.wall .mapctl{display:none}
.wall .tourlbl{position:absolute;left:1em;top:1em;font-size:.8em;color:var(--ink-2);background:var(--overlay);border:1px solid var(--line);border-radius:6px;padding:.35em .7em}
@media (max-width:1180px){.noc-grid{grid-template-columns:minmax(0,1fr) minmax(0,1fr)}.g-alerts{grid-column:1/3;grid-row:auto;max-height:none}.g-sites{grid-column:1/3}.maplayout{grid-template-columns:1fr}.disc{grid-template-columns:minmax(0,1fr)}}
@media (max-width:760px){.noc{padding:14px}.noc-grid{grid-template-columns:1fr}.g-health,.g-map,.g-alerts,.g-sites{grid-column:1}.g-health{grid-template-columns:1fr;justify-items:center}
.noc-search input{width:100%}.noc-search{width:100%}.maplayout{grid-template-columns:1fr}.nd .stats{grid-template-columns:repeat(2,1fr)}.g-map,.mapbox{min-height:380px}.wallgrid{grid-template-columns:1fr}}
@media (prefers-reduced-motion:reduce){.livedot{animation:none}.drawer{transition:none}}
/* the same inspector, in the light dialog */
#dlg .nd{--line-strong:var(--line)}#dlg .nd .path button{color:var(--ink-2)}
`;
function injectCss() { if (document.getElementById('noccss')) return; const s = document.createElement('style'); s.id = 'noccss'; s.textContent = CSS; document.head.appendChild(s); }

// ---------------------------------------------------------------- device icons
// One drawing per kind, in the conventions network diagrams use (round router, flat switch with arrows, brick firewall,
// access point with radio waves). The same path data draws the map (canvas Path2D) and the legend and lists (SVG).
const ICON = {
  C: 'M4 4h16v16H4z M7 7h10v10H7z M9 12h6 M13.2 10.2 15 12l-1.8 1.8 M10.8 10.2 9 12l1.8 1.8',
  D: 'M4.5 4.5h15v15h-15z M8 12h8 M12 8v8 M14.4 10.2 16 12l-1.6 1.8 M9.6 10.2 8 12l1.6 1.8 M10.2 9.6 12 8l1.8 1.6 M10.2 14.4 12 16l1.8-1.6',
  S: 'M3 8h18v8H3z M7 10.6h9 M14.4 9.2l1.6 1.4-1.6 1.4 M17 13.4H8 M9.6 12 8 13.4l1.6 1.4',
  R: 'M12 3.5a8.5 8.5 0 1 0 0 17a8.5 8.5 0 1 0 0-17z M8.2 8.2l2.6 2.6 M8.2 10.4V8.2h2.2 M15.8 15.8l-2.6-2.6 M15.8 13.6v2.2h-2.2 M15.8 8.2l-2.6 2.6 M13.6 8.2h2.2v2.2 M8.2 15.8l2.6-2.6 M8.2 13.6v2.2h2.2',
  F: 'M3 6h18v12H3z M3 10h18 M3 14h18 M9 6v4 M15 6v4 M6 10v4 M12 10v4 M18 10v4 M9 14v4 M15 14v4',
  W: 'M4 13h16v6H4z M8 16h.01 M12 16h.01 M16 16h.01 M7.6 9.6a6.2 6.2 0 0 1 8.8 0 M9.8 11.6a3 3 0 0 1 4.4 0',
  A: 'M12 14.5a1.6 1.6 0 1 0 0 3.2a1.6 1.6 0 1 0 0-3.2z M8.6 12a4.8 4.8 0 0 1 6.8 0 M6 9.3a8.5 8.5 0 0 1 12 0 M12 17.7V20',
  U: 'M3.5 8h14a1 1 0 0 1 1 1v6a1 1 0 0 1-1 1h-14a1 1 0 0 1-1-1V9a1 1 0 0 1 1-1z M20.5 10.5v3 M11.4 9.4 8.8 12.4h3.2l-2.6 3.2',
  V: 'M5 3.5h14v5.5H5z M5 9h14v5.5H5z M5 14.5h14V20H5z M8 6.3h.01 M8 11.8h.01 M8 17.3h.01',
};
const KIND_CODE = { Core: 'C', Distribution: 'D', 'Access switch': 'S', Router: 'R', Firewall: 'F', 'Wireless controller': 'W', 'Access point': 'A', UPS: 'U', Server: 'V' };
const iconSvg = k => `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="${ICON[k] || ICON.S}"/></svg>`;
const kindIcon = name => `<span class="devicon">${iconSvg(KIND_CODE[name] || 'S')}</span>`;
const PATHS = {};
const pathOf = k => PATHS[k] || (PATHS[k] = typeof Path2D !== 'undefined' ? new Path2D(ICON[k] || ICON.S) : null);
// status marks repeat the color with a shape, so nothing depends on color alone
const ST_SVG = {
  D: '<svg class="lg-st" viewBox="0 0 12 12"><circle cx="6" cy="6" r="5.5" fill="var(--bad)"/><path d="M4 4l4 4M8 4l-4 4" stroke="#fff" stroke-width="1.5" stroke-linecap="round"/></svg>',
  G: '<svg class="lg-st" viewBox="0 0 12 12"><path d="M6 1 11.5 11H.5z" fill="var(--warn)"/><path d="M6 5v2.6M6 9.2h.01" stroke="#fff" stroke-width="1.4" stroke-linecap="round"/></svg>',
  X: '<svg class="lg-st" viewBox="0 0 12 12"><circle cx="6" cy="6" r="4.8" fill="none" stroke="var(--m-unr)" stroke-width="1.6" stroke-dasharray="2 1.6"/></svg>',
  B: '<svg class="lg-st" viewBox="0 0 12 12"><rect x="1" y="3" width="9" height="6" rx="1" fill="none" stroke="var(--bad)" stroke-width="1.4"/><path d="M11 5v2" stroke="var(--bad)" stroke-width="1.4"/><path d="M3 5h3v2H3z" fill="var(--bad)"/></svg>',
};
const legendHtml = () => `<div class="maplegend" aria-label="Map key">
<span>${iconSvg('R')}Router</span><span>${iconSvg('F')}Firewall</span><span>${iconSvg('C')}Core</span><span>${iconSvg('D')}Distribution</span><span>${iconSvg('S')}Switch</span>
<span>${iconSvg('A')}Access point</span><span>${iconSvg('U')}UPS</span><span>${iconSvg('V')}Server</span><i class="sep"></i>
<span>${ST_SVG.D}Down</span><span>${ST_SVG.G}Degraded</span><span>${ST_SVG.X}Unreachable</span><span>${ST_SVG.B}On battery</span></div>`;

// ---------------------------------------------------------------- the live map
class NetMap {
constructor(box, topo, opt = {}) {
this.box = box; this.opt = opt; this.topo = topo; this.mode = opt.mode || 'rings'; this.ws = opt.wall ? 1.7 : 1;
this.cv = document.createElement('canvas'); box.prepend(this.cv); this.cx = this.cv.getContext('2d');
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
const geo = sites.map(s => ({ x: (s.lng + 95.62) * k, y: -(s.lat - lat0), r: rad(s) }));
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
const col = s => s === 'Up' ? this.pal.ok : s === 'Degraded' ? this.pal.warn : this.pal.bad;
if (i != null) { const n = this.topo.nodes[i]; const s = STATUS[this.status.get(i)];
  this.tip.innerHTML = `<b>${esc(n[6])}</b>${esc(KIND[n[2]])} · ${esc(campus(this.topo.sites[n[1]].name))}${n[5] ? ' · ' + esc(n[5]) : ''}<br><span style="color:${col(s)}">${esc(s)}</span>${this.onBattery.has(i) ? ` · <span style="color:${this.pal.bad}">on battery</span>` : ''}`; }
else { const s = this.topo.sites[si]; const nd = this.siteBad[si], wn = this.siteWarn[si];
  this.tip.innerHTML = `<b>${esc(si === 0 ? 'Data center' : campus(s.name))}</b>${nd ? `<span style="color:${this.pal.bad}">${nd} down or unreachable</span>` : wn ? `<span style="color:${this.pal.warn}">${wn} degraded</span>` : `<span style="color:${this.pal.ok}">All ${this.bySite[si].length} devices up</span>`}${this.siteBatt[si] ? ` · <span style="color:${this.pal.bad}">UPS on battery</span>` : ''}<br>${this.open(si) ? 'Click a device for details' : 'Click to zoom in'}`; }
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
const P = this.pal, bad = s === 'D', unr = s === 'X', deg = s === 'G', mnt = s === 'M';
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
const P = this.pal, col = s === 'D' ? P.bad : s === 'X' ? P.unr : s === 'G' ? P.warn : batt ? P.bad : s === 'M' ? P.maint : k === 'A' ? P.soft : P.node;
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
  if (this.problemsOnly && st === 'U' && !batt) c.globalAlpha = 0.2;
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
return `<div class="nd"><h2>${iconSvg(KIND_CODE[n.kind] || 'S')}${esc(n.hostname)}</h2><div class="sub">${pill(n.status, stTone(n.status))} ${esc(n.kind)} · ${esc(campus(d.site.name))}${n.closet ? ' · ' + esc(n.closet) : ''}${n.rack ? ', rack ' + esc(n.rack) : ''} · since ${ago(n.status_since)}</div>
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
const bn = batteryNodes(); S.map?.setLive(S.ov.live, bn); S.mini?.setLive(S.ov.live, bn); S.wallMap?.setLive(S.ov.live, bn);
updateLive();
} catch (e) { /* keep the last picture; the dot turns amber */ }
}
function updateLive() {
const o = S.ov; if (!o) return;
const cnt = document.getElementById('nocalertn'); if (cnt) { const n = o.incidents.filter(a => a.severity === 'Critical').length; cnt.textContent = n; cnt.hidden = !n; }
const sub = document.getElementById('nocsub'); if (sub) sub.textContent = `${num(o.counts.sites)} sites · ${num(o.counts.total)} devices · polled ${S.lastAt ? 'just now' : ''}`;
if (S.tab === 'Command') drawCommandPanels();
if (S.tab === 'Alerts') drawAlerts();
if (S.wall) drawWall();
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
<section class="hud g-map"><div class="mapbox" id="minimap"><div class="maphud"><span class="lbl">Live map · scroll to zoom, drag to move, click a campus</span></div>
<div class="mapctl"><button data-z="in" aria-label="Zoom in">+</button><button data-z="out" aria-label="Zoom out">−</button><button data-z="fit" aria-label="Show the whole district">⤢</button><button data-z="tv" aria-label="TV mode" title="TV mode">${TV_SVG}</button></div>
${legendHtml()}</div></section>
<section class="hud g-trend"><h2>Trend</h2><div id="hudtrend"></div></section>
<section class="hud g-ups"><h2>UPS to watch <a class="more small" href="#" data-tab-go="Power">All UPS</a></h2><div id="hudups"></div></section>
<section class="hud g-links"><h2>Busiest uplinks</h2><div id="hudlinks"></div></section>
<section class="hud g-sites"><h2>Campuses <span class="more"></span></h2>
<div class="noc-filter"><label class="grow">Find a campus<input id="sitef" type="search" value="${esc(S.siteFilter)}" placeholder="Name or code"></label>
<label>Order<select id="sites"><option value="problems" ${S.siteSort === 'problems' ? 'selected' : ''}>Problems first</option><option value="name" ${S.siteSort === 'name' ? 'selected' : ''}>A to Z</option></select></label></div>
<div class="sitegrid" id="hudsites"></div></section></div>`;
S.mini = new NetMap(body.querySelector('#minimap'), S.topo, { mode: S.mode, onSelect: id => openNode(id) });
S.mini.setLive(S.ov.live, batteryNodes());
body.querySelectorAll('[data-z]').forEach(b => b.addEventListener('click', () => b.dataset.z === 'tv' ? enterWall() : b.dataset.z === 'fit' ? (S.mini.fit(), S.mini.target()) : S.mini.zoom(b.dataset.z === 'in' ? 1.5 : 1 / 1.5)));
body.querySelector('[data-tab-go]').addEventListener('click', e => { e.preventDefault(); S.tab = e.target.dataset.tabGo; render(); });
body.querySelector('#sitef').addEventListener('input', e => { S.siteFilter = e.target.value; drawSites(); });
body.querySelector('#sites').addEventListener('change', e => { S.siteSort = e.target.value; drawSites(); });
drawCommandPanels();
}

async function mapTab(body) {
const sites = S.topo.sites;
body.innerHTML = `<div class="maplayout"><aside class="hud rail">
<div class="seg" role="group" aria-label="Map layout"><button type="button" data-mode="rings" class="${S.mode === 'rings' ? 'on' : ''}">Rings</button><button type="button" data-mode="geo" class="${S.mode === 'geo' ? 'on' : ''}">Geographic</button></div>
<label>Find devices<input id="mq" type="search" placeholder="Hostname, closet, model" value="${esc(S.q)}"></label><div class="hits" id="mhits"></div>
<label>Go to a campus<select id="msite"><option value="">Whole district</option>${sites.map(s => `<option value="${s.i}">${esc(s.i === 0 ? 'Data center' : campus(s.name))}</option>`).join('')}</select></label>
<label class="chk"><input type="checkbox" id="m3d" ${S.three ? 'checked' : ''}> 3D view</label><label class="chk"><input type="checkbox" id="mprob"> Problems only</label><label class="chk"><input type="checkbox" id="map"> Hide healthy access points</label>
<p class="small muted">Each campus is a badge with its code; the ring around it turns red or amber when something there is wrong, and the number is how many devices. Lines are campus uplinks; the light on them is traffic, faster when busier. A line turns amber over 60% use and red over 85%. Click a campus to see its closets, switches and access points. The 3D view lies flat as you zoom in; turn it off here if you prefer the flat map.</p>
<button class="noc-tool" id="maptv" type="button">${TV_SVG}TV mode</button>
</aside><section class="hud g-map"><div class="mapbox" id="bigmap"><div class="mapctl"><button data-z="in" aria-label="Zoom in">+</button><button data-z="out" aria-label="Zoom out">−</button><button data-z="fit" aria-label="Show the whole district">⤢</button></div>
${legendHtml()}</div></section></div>`;
S.map = new NetMap(body.querySelector('#bigmap'), S.topo, { mode: S.mode, onSelect: id => openNode(id), onSite: si => { body.querySelector('#msite').value = si; } });
S.map.setLive(S.ov.live, batteryNodes());
body.querySelectorAll('[data-mode]').forEach(b => b.addEventListener('click', () => { S.mode = b.dataset.mode; try { localStorage.setItem('k12.netmap', S.mode); } catch { /* ignore */ } body.querySelectorAll('[data-mode]').forEach(x => x.classList.toggle('on', x === b)); S.map.setMode(S.mode); }));
body.querySelector('#maptv').addEventListener('click', () => enterWall());
body.querySelectorAll('[data-z]').forEach(b => b.addEventListener('click', () => b.dataset.z === 'fit' ? (S.map.fit(), S.map.target(), body.querySelector('#msite').value = '') : S.map.zoom(b.dataset.z === 'in' ? 1.5 : 1 / 1.5)));
body.querySelector('#msite').addEventListener('change', e => { const v = e.target.value; S.map.fit(v === '' ? null : +v); S.map.target(); });
body.querySelector('#mprob').addEventListener('change', e => { S.map.problemsOnly = e.target.checked; });
body.querySelector('#m3d').addEventListener('change', e => { S.three = e.target.checked; try { localStorage.setItem('k12.net3d', S.three ? '1' : '0'); } catch { /* ignore */ } });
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
table(r.rows, [{ h: 'Device', html: d => `${kindIcon(d.kind)}<b>${esc(d.hostname)}</b><div class="small muted">${esc(d.kind)}${d.model ? ' · ' + esc(d.vendor || '') + ' ' + esc(d.model) : ''}</div>` },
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

// ---------------------------------------------------------------- TV wall: full screen, readable across the room
const TV_SVG = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="2.5" y="4" width="19" height="13" rx="1.5"/><path d="M8 20.5h8M12 17v3.5"/></svg>';
const THEME_BTN = '<button class="themebtn" type="button" data-theme-toggle aria-label="Switch between light and dark mode" title="Light or dark"><svg class="moon" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 3a6 6 0 0 0 9 9 9 9 0 1 1-9-9Z"/></svg><svg class="sun" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M4.93 4.93l1.41 1.41M17.66 17.66l1.41 1.41M2 12h2M20 12h2M6.34 17.66l-1.41 1.41M19.07 4.93l-1.41 1.41"/></svg></button>';
const batteryNodes = () => (S.ov?.incidents || []).filter(a => /battery/i.test(a.kind || '')).map(a => a.node);
const clock = () => new Date().toLocaleTimeString([], { hour: 'numeric', minute: '2-digit' });

async function enterWall(fromKiosk = false) {
const noc = document.getElementById('noc'); if (!noc || S.wall) return;
S.wall = true; noc.classList.add('wall'); closeDrawer();
S.map?.destroy(); S.map = null; S.mini?.destroy(); S.mini = null;
const body = document.getElementById('nocbody');
body.insertAdjacentHTML('beforeend', `<div class="wallgrid" id="wallgrid">
<section class="hud g-map"><div class="mapbox" id="wallmap"><span class="tourlbl" id="tourlbl" hidden></span>${legendHtml()}</div></section>
<aside class="wallside"><section class="hud"><div class="wallnums" id="wallnums"></div></section>
<section class="hud attn"><h2>Needs attention</h2><div class="wattn" id="wattn"></div></section></aside></div>`);
noc.insertAdjacentHTML('afterbegin', `<header class="wallhead" id="wallhead"><span class="livedot" id="wlivedot"></span><div><h1>Network</h1><div class="sub" id="wallsub"></div></div>
<div class="big" id="wallhealth"></div><div class="big" id="walldown"></div><span class="clock" id="wallclock">${clock()}</span>
<button class="wbtn" id="walltour" type="button" aria-pressed="true">Tour problems: on</button>${THEME_BTN}<button class="wbtn" id="wallexit" type="button">Exit TV mode</button></header>`);
S.wallMap = new NetMap(document.getElementById('wallmap'), S.topo, { wall: true, mode: S.mode, onSelect: id => openNode(id) });
S.wallMap.setLive(S.ov.live, batteryNodes());
drawWall();
document.getElementById('wallexit').addEventListener('click', exitWall);
document.getElementById('walltour').addEventListener('click', e => { S.tour = !S.tour; e.target.textContent = `Tour problems: ${S.tour ? 'on' : 'off'}`; e.target.setAttribute('aria-pressed', S.tour); if (!S.tour) { S.wallMap.fit(); S.wallMap.target(); document.getElementById('tourlbl').hidden = true; } });
S.tour = true; S.tourI = -1;
clearInterval(S.tourTimer); S.tourTimer = setInterval(tourStep, 14000);
clearInterval(S.clockTimer); S.clockTimer = setInterval(() => { const el = document.getElementById('wallclock'); if (el) el.textContent = clock(); }, 15000);
// hide the cursor when nobody is using the mouse; keep the screen awake
let idle; const wake = () => { noc.classList.remove('idle'); clearTimeout(idle); idle = setTimeout(() => noc.classList.add('idle'), 3000); };
noc.addEventListener('pointermove', wake); wake();
try { S.wake = await navigator.wakeLock?.request('screen'); } catch { /* not allowed or not supported */ }
if (!fromKiosk && noc.requestFullscreen && !document.fullscreenElement) { try { await noc.requestFullscreen({ navigationUI: 'hide' }); } catch { /* the browser said no; the wall layout still fills the window */ } }
}
function exitWall() {
const noc = document.getElementById('noc'); if (!S.wall) return;
S.wall = false; clearInterval(S.tourTimer); clearInterval(S.clockTimer);
try { S.wake?.release(); } catch { /* ignore */ } S.wake = null;
S.wallMap?.destroy(); S.wallMap = null;
document.getElementById('wallgrid')?.remove(); document.getElementById('wallhead')?.remove();
noc?.classList.remove('wall', 'idle');
if (document.fullscreenElement) document.exitFullscreen?.().catch(() => {});
if (/[?&]wall=1/.test(location.search)) history.replaceState(null, '', location.pathname + location.hash);
render();
}
// Every 14 seconds: zoom into the next campus with a problem, then back out to the whole district
function tourStep() {
const m = S.wallMap; if (!m || !S.tour) return;
const list = m.problemSites(), lbl = document.getElementById('tourlbl');
if (!list.length) { m.fit(); m.target(); if (lbl) lbl.hidden = true; return; }
S.tourI = (S.tourI + 1) % (list.length * 2);
if (S.tourI % 2 === 1) { m.fit(); m.target(); if (lbl) lbl.hidden = true; return; }
const si = list[Math.floor(S.tourI / 2) % list.length]; m.fit(si); m.target();
if (lbl) { lbl.hidden = false; lbl.textContent = `${si === 0 ? 'Data center' : campus(S.topo.sites[si].name)} · ${Math.floor(S.tourI / 2) + 1} of ${list.length} with problems`; }
}
function drawWall() {
const o = S.ov; if (!o || !S.wall) return;
const c = o.counts, bad = c.down + c.unreachable, el = id => document.getElementById(id);
el('wallsub').textContent = `${num(c.sites)} sites · ${num(c.total)} devices · updated ${new Date(S.lastAt || Date.now()).toLocaleTimeString([], { hour: 'numeric', minute: '2-digit' })}`;
el('wallhealth').className = `big ${o.health < 94 ? 'bad' : o.health < 98 ? 'warn' : ''}`; el('wallhealth').innerHTML = `<b>${(+o.health).toFixed(1)}</b><span>health</span>`;
el('walldown').className = `big ${bad ? 'bad' : ''}`; el('walldown').innerHTML = `<b>${num(c.down)}</b><span>down${c.unreachable ? `, ${num(c.unreachable)} behind them` : ''}</span>`;
el('wallnums').innerHTML = `<div><b>${num(c.up)}</b><span>devices up</span></div><div class="${c.degraded ? 'warn' : ''}"><b>${num(c.degraded)}</b><span>degraded</span></div>
<div class="${o.ups.on_battery ? 'bad' : ''}"><b>${num(o.ups.on_battery)}</b><span>UPS on battery</span></div><div><b>${num(c.clients)}</b><span>Wi-Fi clients</span></div>
<div><b>${(+o.availability).toFixed(2)}%</b><span>available, 30 days</span></div><div><b>${gbps(o.wan.mbps)}</b><span>campus uplinks in use</span></div>`;
const items = o.incidents.slice(0, 7);
el('wattn').innerHTML = items.length ? items.map(a => `<div class="wa ${esc(a.severity)}"><b>${esc(a.hostname)} · ${esc(a.kind)}</b><span>${esc(campus(a.site))}${a.closet ? ' · ' + esc(a.closet) : ''} · ${ago(a.started_at)}${a.suppressed ? ` · ${num(a.suppressed)} behind it` : ''}</span></div>`).join('')
  + (o.incidents.length > items.length ? `<div class="small muted">and ${num(o.incidents.length - items.length)} more</div>` : '') : '<div class="clear">All clear. Nothing needs attention.</div>';
}

// ---------------------------------------------------------------- discovery
async function discoverTab(body) {
body.innerHTML = '<p class="muted">Loading…</p>';
let st; try { st = await rpc('net_discovery_state'); } catch (e) { body.innerHTML = `<div class="notice">${esc(e.message)}</div>`; return; }
const cfg = st.config || {}, can = st.can_manage, lr = st.last_run;
const age = t => t ? ago(t) : 'never';
body.innerHTML = `<div class="disc">
<section class="hud"><h2>How discovery works</h2><ol class="how">
<li>Set the address ranges to scan, below.</li>
<li>Add a collector: a small program on a server inside the district. You give it a <b>one-time setup code</b>; it works once and expires in an hour.</li>
<li>The collector pings each range, then asks the devices that answer for their name, model, serial and firmware (SNMP), and which switch port they're on (LLDP).</li>
<li>You review what it found. New devices go on the map only when you add them.</li></ol>
<p class="small muted" style="margin:8px 0 0">Your SNMP passwords stay on the collector and never come to K12 Stack. The collector only makes outbound HTTPS connections. <a href="https://github.com/k12stack/k12-stack/tree/main/collector" target="_blank" rel="noopener">Collector setup guide</a></p></section>
<section class="hud"><h2>What to scan</h2><form id="dcfg">
<label>Address ranges, one per line<textarea name="ranges" placeholder="10.20.0.0/16&#10;10.30.12.0/24" ${can ? '' : 'disabled'}>${esc((cfg.ranges || []).join('\n'))}</textarea></label>
<label>Skip these<textarea name="exclude" style="min-height:56px" placeholder="10.20.99.0/24" ${can ? '' : 'disabled'}>${esc((cfg.exclude || []).join('\n'))}</textarea></label>
<div class="row2"><label>SNMP version<select name="snmp" ${can ? '' : 'disabled'}><option value="v3" ${cfg.snmp_version !== 'v2c' ? 'selected' : ''}>SNMPv3 (recommended)</option><option value="v2c" ${cfg.snmp_version === 'v2c' ? 'selected' : ''}>SNMPv2c</option></select></label>
<label>How often<select name="schedule" ${can ? '' : 'disabled'}>${['Hourly', 'Daily', 'Weekly', 'Manual'].map(x => `<option ${cfg.schedule === x || (!cfg.schedule && x === 'Daily') ? 'selected' : ''}>${x}</option>`).join('')}</select></label></div>
${can ? '<button class="primary" type="submit">Save ranges</button>' : '<p class="small muted">Changing discovery needs “Manage network devices”.</p>'}</form></section>
<section class="hud"><h2>Collectors ${can ? '<button class="ghost sm more" id="addcoll" type="button">Add a collector</button>' : ''}</h2>
${st.collectors.length || st.pending_codes.length ? `<div>${st.collectors.map(c => `<div class="coll"><span class="devicon">${iconSvg('V')}</span><div class="grow"><b>${esc(c.name)}</b>
<small>${pill(c.state, c.state === 'Online' ? 'ok' : c.state === 'Revoked' ? '' : 'warn')} ${c.host ? esc(c.host) + ' · ' : ''}${c.version ? 'v' + esc(c.version) + ' · ' : ''}last heard ${esc(age(c.last_seen))}</small></div>
${can && !c.revoked ? `<button class="ghost sm" data-revoke="${esc(c.id)}">Remove</button>` : ''}</div>`).join('')}
${st.pending_codes.map(p => `<div class="coll"><span class="devicon">${iconSvg('V')}</span><div class="grow"><b>${esc(p.name)}</b><small>${pill('Waiting for setup', 'warn')} setup code expires ${new Date(p.expires_at).toLocaleTimeString([], { hour: 'numeric', minute: '2-digit' })}</small></div></div>`).join('')}</div>`
  : '<p class="muted">No collectors yet.</p>'}
${st.demo ? `<div class="notice" style="margin-top:10px">This is a demo district, so no collector can reach it. Run a sample discovery to see the review.${can ? ' <button class="primary sm" id="sample" type="button">Run a sample discovery</button>' : ''}</div>` : ''}</section>
<section class="hud"><h2>Latest discovery</h2>${lr ? `<div class="runbar"><div><b>${num(lr.found)}</b><span>devices found</span></div><div><b>${num(lr.new_count)}</b><span>new</span></div>
<div><b>${num(lr.changed_count)}</b><span>changed</span></div><div><b>${num(lr.missing_count)}</b><span>didn't answer</span></div><div><b>${esc(age(lr.finished_at || lr.started_at))}</b><span>${esc(lr.source === 'Sample' ? 'sample run' : lr.status === 'Running' ? 'running' : 'finished')}</span></div></div>
<p class="small muted">${num(st.pending)} waiting for your review.</p>` : '<p class="muted">Nothing yet. Once a collector reports, its findings show here.</p>'}</section>
<section class="hud wide" id="review"></section></div>`;
const f = body.querySelector('#dcfg');
f?.addEventListener('submit', async e => { e.preventDefault(); const v = new FormData(f), lines = k => String(v.get(k) || '').split(/[\s,]+/).map(x => x.trim()).filter(Boolean);
  try { const r = await rpc('net_save_discovery_config', { p_ranges: lines('ranges'), p_exclude: lines('exclude'), p_snmp: v.get('snmp'), p_schedule: v.get('schedule') }); if (r.allowed === false) return toast(r.reason, 'bad'); toast('Saved. Collectors pick it up on their next check.', 'ok'); }
  catch (err) { toast(err.message, 'bad'); } });
body.querySelector('#addcoll')?.addEventListener('click', addCollector);
body.querySelectorAll('[data-revoke]').forEach(b => b.addEventListener('click', async () => { if (!confirm('Remove this collector? It stops reporting at once. You can enroll it again with a new setup code.')) return;
  try { const r = await rpc('net_revoke_collector', { p_id: b.dataset.revoke }); if (r.allowed === false) return toast(r.reason, 'bad'); toast('Removed.', 'ok'); discoverTab(body); } catch (e) { toast(e.message, 'bad'); } }));
body.querySelector('#sample')?.addEventListener('click', async e => { e.target.disabled = true; e.target.textContent = 'Scanning…';
  try { const r = await rpc('net_demo_discover'); if (r.allowed === false) return toast(r.reason, 'bad'); toast(`Found ${r.new} new, ${r.changed} changed, ${r.missing} not answering.`, 'ok'); discoverTab(body); } catch (err) { toast(err.message, 'bad'); e.target.disabled = false; } });
if (lr) reviewList(body.querySelector('#review'), lr.id, can);
else body.querySelector('#review').remove();
}
async function addCollector() {
const name = prompt('Name this collector (where it runs):', 'Data center collector'); if (!name) return;
let r; try { r = await rpc('net_create_enrollment', { p_name: name }); } catch (e) { return toast(e.message, 'bad'); }
if (r.allowed === false) return toast(r.reason, 'bad');
const until = new Date(r.expires_at).toLocaleTimeString([], { hour: 'numeric', minute: '2-digit' });
openDialog('One-time setup code', `<p>Give this code to the collector when you set it up. It works <b>once</b> and expires at <b>${esc(until)}</b>. It isn't shown again; if it expires, make a new one.</p>
<div class="codebox">${esc(r.code)}</div>
<p class="small">On a server inside the district that can reach your switches (Docker shown; the guide has the other way):</p>
<div class="cmd">docker run --rm -v k12-collector:/data ghcr.io/k12stack/netscan --enroll ${esc(r.code)}
docker run -d --name k12-collector --restart unless-stopped -v k12-collector:/data \\
  -e K12_SNMP_USER=… -e K12_SNMP_AUTH_PASS=… -e K12_SNMP_PRIV_PASS=… ghcr.io/k12stack/netscan</div>
<p class="small muted">The SNMP user and passwords go on the collector, not here. <a href="https://github.com/k12stack/k12-stack/tree/main/collector" target="_blank" rel="noopener">Setup guide</a></p>
<div class="row"><button class="primary" id="copycode" type="button">Copy the code</button><button class="ghost" id="donecode" type="button">Done</button></div>`, d => {
  d.querySelector('#copycode').addEventListener('click', async () => { try { await navigator.clipboard.writeText(r.code); toast('Copied.', 'ok'); } catch { toast(r.code, ''); } });
  d.querySelector('#donecode').addEventListener('click', () => { closeDialog(); render(); });
});
}
async function reviewList(box, run, can) {
const v = S.rev || (S.rev = { change: null });
const draw = async () => {
  let r; try { r = await rpc('net_discovered_list', { p_run: run, p_change: v.change, p_decision: 'Pending', p_limit: 300, p_offset: 0 }); } catch (e) { box.innerHTML = `<div class="notice">${esc(e.message)}</div>`; return; }
  const cnt = r.counts || {};
  const desc = x => x.change === 'Changed' ? Object.entries(x.changes || {}).map(([k, [a, b]]) => `<span class="ch">${esc(k)}: ${esc(a)} → <b>${esc(b)}</b></span>`).join(' ')
    : x.change === 'Missing' ? '<span class="ch">Known device that didn’t answer</span>' : `<span class="ch">${x.parent ? `on ${esc(x.parent)}${x.parent_port ? ' port ' + esc(x.parent_port) : ''}` : 'uplink not found'}</span>`;
  box.innerHTML = `<h2>Review what was found</h2>
  <div class="nchips">${[[null, 'All'], ['New', 'New'], ['Changed', 'Changed'], ['Missing', 'Didn’t answer']].map(([k, l]) => `<button class="nchip ${v.change === k ? 'on' : ''}" data-ch="${k || ''}">${l}<span>${num(k ? cnt[k] || 0 : (cnt.New || 0) + (cnt.Changed || 0) + (cnt.Missing || 0))}</span></button>`).join('')}</div>
  ${r.rows.length ? table(r.rows, [
    { h: '', html: x => can ? `<input type="checkbox" data-pick="${esc(x.id)}" aria-label="Select ${esc(x.hostname || x.ip)}" ${x.change === 'New' && (!x.kind || !x.site_id) ? 'disabled title="Kind or campus unknown. Add it by hand in Equipment."' : ''}>` : '' },
    { h: 'Device', html: x => `${kindIcon(x.kind)}<b>${esc(x.hostname || x.ip || '')}</b><div class="small muted">${esc(x.kind || 'Unknown kind')}${x.model ? ' · ' + esc([x.vendor, x.model].filter(Boolean).join(' ')) : ''}</div>` },
    { h: 'Found', html: x => pill(x.change === 'Missing' ? 'Didn’t answer' : x.change, x.change === 'New' ? 'ok' : x.change === 'Missing' ? 'bad' : 'warn') },
    { h: 'Where', html: x => `${esc(campus(x.site || '—'))}<div class="small muted">${esc(x.closet || '')}</div>` },
    { h: 'Address', html: x => `${esc(x.ip || '')}<div class="small muted">${esc(x.mac || '')}</div>` },
    { h: 'What it means', html: desc }], { empty: 'Nothing to review.' })
  + (can ? `<div class="noc-filter" style="margin-top:12px"><button class="ghost sm" id="pickall" type="button">Select all</button>
    <button class="primary" id="applyp" type="button">Apply selected</button><button class="ghost" id="ignorep" type="button">Ignore selected</button>
    <span class="small muted">Apply adds new devices to the map with their uplink, updates changed ones, and turns off monitoring for devices that didn’t answer.</span></div>` : '')
  : '<p class="muted">Everything found matches the map. Nothing to review.</p>'}`;
  box.querySelectorAll('[data-ch]').forEach(b => b.addEventListener('click', () => { v.change = b.dataset.ch || null; draw(); }));
  box.querySelector('#pickall')?.addEventListener('click', () => box.querySelectorAll('[data-pick]:not(:disabled)').forEach(c => { c.checked = true; }));
  const act2 = async action => { const ids = [...box.querySelectorAll('[data-pick]:checked')].map(c => c.dataset.pick); if (!ids.length) return toast('Select devices first.', 'bad');
    try { const res = await rpc('net_apply_discovered', { p_ids: ids, p_action: action }); if (res.allowed === false) return toast(res.reason, 'bad');
      toast(action === 'ignore' ? `Ignored ${res.ignored}.` : `Added ${res.added}, updated ${res.updated}.${res.skipped ? ` ${res.skipped} skipped.` : ''}`, 'ok');
      if (action !== 'ignore' && res.added) { try { S.topo = await rpc('net_topology'); } catch { /* keep the old map */ } }
      draw(); } catch (e) { toast(e.message, 'bad'); } };
  box.querySelector('#applyp')?.addEventListener('click', () => act2('apply'));
  box.querySelector('#ignorep')?.addEventListener('click', () => act2('ignore'));
};
await draw();
}

// ---------------------------------------------------------------- page
async function render() {
const noc = document.getElementById('noc'); if (!noc) return;
S.map?.destroy(); S.map = null; S.mini?.destroy(); S.mini = null; closeDrawer();
noc.querySelectorAll('.noc-tabs button').forEach(b => { b.classList.toggle('on', b.dataset.t === S.tab); b.setAttribute('aria-selected', b.dataset.t === S.tab); });
const body = document.getElementById('nocbody');
await ({ Command: command, Map: mapTab, Devices: devicesTab, Power: powerTab, Alerts: alertsTab, Discover: discoverTab })[S.tab](body);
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
<input type="search" placeholder="Find a device: hostname, IP, MAC, model" aria-label="Find a device"></form>
<div class="noc-tools"><button class="noc-tool" id="nocTv" type="button" title="Full screen for a TV or wall display">${TV_SVG}TV mode</button>${THEME_BTN}</div></header>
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
document.getElementById('nocTv').addEventListener('click', () => enterWall());
document.addEventListener('fullscreenchange', function fs_() { if (!document.getElementById('noc')) return document.removeEventListener('fullscreenchange', fs_); if (!document.fullscreenElement && S.wall && !/[?&]wall=1/.test(location.search)) exitWall(); });
document.addEventListener('keydown', function esc_(e) { if (!document.getElementById('noc')) return document.removeEventListener('keydown', esc_); if (e.key === 'Escape') closeDrawer(); });
updateLive();
await render();
if (/[?&]wall=1/.test(location.search)) enterWall(true); // a TV in kiosk mode: open straight into the wall
clearInterval(S.timer);
S.timer = setInterval(() => { refresh(); const dot = document.getElementById('livedot'); if (dot) dot.classList.toggle('stale', Date.now() - (S.lastAt || 0) > 30000); }, 8000);
}

export default { Network: networkPage };
