// A paper made by the server as a list of blocks (0365): headings, words, facts and lists. The same blocks draw a plan to
// print, a plan on the district's public page, and the requirement list in an audit package, here and on the phone.
import './planning-style.js';
import { main, esc, rpc, sb, day, toast, problem } from './ui.js';
import { qrSvg } from './qr.js';

const FACTS = x => `<table class="pp-facts"><tbody>${x.map(([k, v]) => `<tr><th scope="row">${esc(k)}</th><td>${esc(v)}</td></tr>`).join('')}</tbody></table>`;
// Class badges to cut out (0692): a picture, its word, the square code, and a first name only when the server sent one
const BADGES = x => `<ul class="pp-badges">${x.map(b => `<li><span class="pp-icon" aria-hidden="true">${esc(b.icon)}</span><b>${esc(b.name || b.en)}</b><small>${esc(b.name ? b.en : '')}</small>${qrSvg(b.code, `Badge, ${b.en}`)}</li>`).join('')}</ul>`;
export const paper = blocks => (blocks || []).map(b => b.k === 'badges' ? BADGES(b.x) : b.k === 'facts' ? FACTS(b.x) : b.k === 'list' ? `<ul>${b.x.map(i => `<li>${esc(i)}</li>`).join('')}</ul>`
  : b.k === 'note' ? `<p class="pp-note">${esc(b.x)}</p>` : /^h[1-4]$/.test(b.k) ? `<${b.k}>${esc(b.x)}</${b.k}>` : `<p>${esc(b.x)}</p>`).join('');

const save = (blob, name) => { const a = document.createElement('a'); a.href = URL.createObjectURL(blob); a.download = name; a.click(); setTimeout(() => URL.revokeObjectURL(a.href), 60000); };

/** One paper on the whole screen, with nothing on the printed page but the paper. Print to PDF is the browser's own. */
export async function paperScreen(fn, params, back) {
  let r; try { r = await rpc(fn, params); } catch (e) { r = { allowed: false, failed: e }; }
  if (!r?.allowed) { main().innerHTML = `<div class="pp-bar">${back}</div>${r?.failed ? problem(r.failed) : `<p>${esc(r?.reason || 'This could not be opened.')}</p>`}`; return; }
  main().innerHTML = `<div class="pp-bar">${back} <button class="primary" id="ppprint">Print or save as a PDF</button></div><article class="paper">${paper(r.blocks)}<p class="pp-foot">${esc(r.foot || '')}</p></article>`;
  document.querySelector('#ppprint').addEventListener('click', () => { const was = document.title; document.title = r.title; window.print(); document.title = was; });
}

// ---------------------------------------------------------------- a zip, stored as is (no compression, no library)
const TABLE = new Uint32Array(256).map((_, n) => { for (let k = 0; k < 8; k++) n = n & 1 ? 0xEDB88320 ^ (n >>> 1) : n >>> 1; return n; });
export const crc32 = b => { let c = 0xFFFFFFFF; for (let i = 0; i < b.length; i++) c = TABLE[(c ^ b[i]) & 255] ^ (c >>> 8); return (c ^ 0xFFFFFFFF) >>> 0; };
/** files: [{ name, bytes }]. Names use / for folders. Under 4 GB and 65,535 files, which the caller's limits keep. */
export function zip(files, when = new Date()) {
  const te = new TextEncoder(), parts = [], dir = []; let at = 0;
  const time = (when.getHours() << 11) | (when.getMinutes() << 5) | (when.getSeconds() >> 1), date = ((when.getFullYear() - 1980) << 9) | ((when.getMonth() + 1) << 5) | when.getDate();
  const rec = (sig, f, extra) => { const v = new DataView(new ArrayBuffer(sig === 0x04034b50 ? 30 : 46)); let o = 0; const u16 = n => { v.setUint16(o, n, true); o += 2; }, u32 = n => { v.setUint32(o, n >>> 0, true); o += 4; };
    u32(sig); if (extra) u16(20); u16(20); u16(0x0800); u16(0); u16(time); u16(date); u32(f.crc); u32(f.bytes.length); u32(f.bytes.length); u16(f.n.length); u16(0);
    if (extra) { u16(0); u16(0); u16(0); u32(0); u32(f.at); } return new Uint8Array(v.buffer); };
  for (const x of files) { const f = { bytes: x.bytes, n: te.encode(x.name), crc: crc32(x.bytes), at }; parts.push(rec(0x04034b50, f), f.n, f.bytes); at += 30 + f.n.length + f.bytes.length; dir.push(f); }
  let size = 0; for (const f of dir) { parts.push(rec(0x02014b50, f, true), f.n); size += 46 + f.n.length; }
  const e = new DataView(new ArrayBuffer(22)); e.setUint32(0, 0x06054b50, true); e.setUint16(8, dir.length, true); e.setUint16(10, dir.length, true); e.setUint32(12, size, true); e.setUint32(16, at, true);
  parts.push(new Uint8Array(e.buffer)); return new Blob(parts, { type: 'application/zip' });
}

const page = (title, body) => `<!doctype html><html lang="en"><head><meta charset="utf-8"><title>${esc(title)}</title><style>body{font:15px/1.5 system-ui,sans-serif;max-width:52em;margin:2em auto;padding:0 1em;color:black}h1{font-size:1.6em}h3{margin:1.6em 0 .3em}th{text-align:left;vertical-align:top;padding:.15em 1em .15em 0;font-weight:600;width:14em}td{padding:.15em 0}.pp-note{border-left:3px solid gray;padding-left:.8em}</style></head><body>${body}</body></html>`;
const LIMIT = 700 * 1048576;
const hex = async b => [...new Uint8Array(await crypto.subtle.digest('SHA-256', b))].map(x => x.toString(16).padStart(2, '0')).join('');

/** The requirement list and every file on it, in one zip. A file that is missing or changed is named in the list, never skipped quietly. */
export async function downloadPackage(grant, unit, say = () => {}) {
  const r = await rpc('fp_package', { p_grant: grant, p_unit: unit || null });
  const got = new Map(), out = [], wrong = []; let size = 0, i = 0;
  for (const f of r.files) {
    say(`Getting file ${++i} of ${r.files.length}`);
    if (!f.path) { wrong.push(`${f.name}: no file is stored for it.`); continue; }
    if (!got.has(f.document)) {
      let bytes = null; try { const { data, error } = await sb.storage.from('district-documents').download(f.path); if (!error && data) bytes = new Uint8Array(await data.arrayBuffer()); } catch { /* said below */ }
      if (bytes && await hex(bytes) !== f.sha256) { wrong.push(`${f.name}: what is stored does not match its fingerprint. It is in this download; have someone look at it.`); }
      got.set(f.document, bytes);
    }
    const bytes = got.get(f.document);
    if (!bytes) { wrong.push(`${f.name}: it could not be opened.`); continue; }
    if ((size += bytes.length) > LIMIT) throw new Error('These files are too large for one download. Choose one campus at a time.');
    out.push({ name: `${r.name}/${f.name}`, bytes });
  }
  const list = page(`${r.title}: ${r.name}`, paper(r.blocks) + (wrong.length ? `<h2>Files to look at</h2><ul>${wrong.map(w => `<li>${esc(w)}</li>`).join('')}</ul>` : ''));
  save(zip([{ name: `${r.name}/00 Requirement list.html`, bytes: new TextEncoder().encode(list) }, ...out]), r.name + '.zip');
  toast(wrong.length ? `Downloaded with ${out.length} file${out.length === 1 ? '' : 's'}. ${wrong.length} need${wrong.length === 1 ? 's' : ''} a look; the list says which.` : `Downloaded: the list and ${out.length} file${out.length === 1 ? '' : 's'}.`, wrong.length ? 'warn' : 'ok');
  return { files: out.length, wrong };
}

/** The district's public page of improvement plans (#/d/<district>/plans), drawn into the portal's own frame. */
export async function plansPortal(d, one, shell) {
  let r; try { r = await rpc('public_plans', { p_district: d.slug, p_plan: one || null }); } catch (e) { if (['busy', 'broken'].includes(e.kind)) throw e; r = null; }
  const all = `<a href="#/d/${esc(d.slug)}/plans">All improvement plans</a>`, list = r?.plans || [];
  if (one && r?.plan) {
    shell(d, `<section class="card"><div class="pp-bar">${all} <button id="ppprint">Print or save as a PDF</button></div><article class="paper">${paper(r.plan.blocks)}
      <p class="pp-foot">Put on this page ${esc(day(r.plan.published_at))}. The plan's fingerprint is ${esc(r.plan.sha256)}.</p></article></section>`);
    return document.querySelector('#ppprint')?.addEventListener('click', () => window.print());
  }
  if (one) return shell(d, `<section class="hero"><h1>This plan isn't on the page</h1><p>It may have been replaced by a newer one. ${all}</p></section>`);
  shell(d, `<section class="hero"><div class="eyebrow">${esc(d.district)}</div><h1>Improvement plans</h1><p>What the district and each campus set out to improve, and how. These are the plans the district approved and chose to put here.</p></section>` +
    (list.length ? `<section class="card"><table class="tbl"><thead><tr><th>Plan</th><th>For</th><th>School year</th><th>Approved</th></tr></thead><tbody>${list.map(p => `<tr><td><a href="#/d/${esc(d.slug)}/plans/plan/${esc(p.id)}">${esc(p.title)}</a></td>
      <td>${esc(p.kind === 'District' ? 'The district' : p.unit_name)}</td><td>${esc(p.school_year)}</td><td>${esc(day(p.approved_at))}</td></tr>`).join('')}</tbody></table></section>` : '<section class="card"><p>No plan is on this page now.</p></section>'));
}
