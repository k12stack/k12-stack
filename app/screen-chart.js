// The pictures on a described screen (shared-screen.js): bars or lines side by side, and work over time. The phone draws
// the same figures (ScreenChartView.swift). Tested in app/tests/shared-screen.test.mjs.
const esc = s => String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);

// ---------- a chart: lines over time, or bars side by side. The table under it carries every figure ----------
const short = (n, unit) => { const a = Math.abs(n), s = n < 0 ? '-' : '', m = unit === 'money' ? '$' : ''; const t = (x, u) => `${s}${m}${+x.toFixed(x < 100 ? 1 : 0)}${u}`;
  return a >= 1e9 ? t(a / 1e9, 'B') : a >= 1e6 ? t(a / 1e6, 'M') : a >= 1e4 ? t(a / 1e3, 'K') : `${s}${m}${(+a.toFixed(a < 100 ? 1 : 0)).toLocaleString('en-US')}`; };
export function chart(c) {
  if (c.kind === 'timeline') return timeline(c);
  const W = 860, H = 260, L = 58, R = 12, T = 10, B = 28, all = c.series.flatMap(s => s.values).filter(v => v != null).map(Number);
  if (!all.length) return '';
  let lo = Math.min(...all), hi = Math.max(...all); const bars = c.kind === 'bar';
  if (bars || lo > 0 && lo < hi * .4) lo = Math.min(0, lo); else if (lo > 0) lo -= (hi - lo || hi) * .25;
  const raw = (hi - lo || 1) / 4, mag = 10 ** Math.floor(Math.log10(raw)), tick = [1, 2, 2.5, 5, 10].map(x => x * mag).find(x => x >= raw);
  lo = Math.floor(lo / tick) * tick; hi = Math.ceil(hi / tick) * tick; if (hi === lo) hi = lo + tick;
  const n = c.x.length, w = (W - L - R) / n, x = i => L + w * (i + .5), y = v => T + (H - T - B) * (1 - (v - lo) / (hi - lo));
  const ticks = []; for (let v = lo; v <= hi + tick / 2; v += tick) ticks.push(v);
  const k = (s, i) => s.quiet ? 'q' : c.series.filter(z => !z.quiet).indexOf(s) % 4, solid = c.series.filter(s => !s.quiet);
  const marks = bars ? c.series.map((s, i) => { const bw = Math.min(26, (w - 10) / c.series.length - 2); return s.values.map((v, j) => v == null ? '' : `<rect class="f${k(s)}" x="${x(j) - (bw + 2) * c.series.length / 2 + i * (bw + 2)}" y="${Math.min(y(v), y(0))}" width="${bw}" height="${Math.max(1, Math.abs(y(v) - y(0)))}" rx="2"/>`).join(''); }).join('')
    : c.series.map(s => { let d = '', up = true; s.values.forEach((v, i) => { if (v == null) { up = true; return; } d += `${up ? 'M' : 'L'}${x(i).toFixed(1)} ${y(v).toFixed(1)}`; up = false; }); const last = s.values.map((v, i) => [v, i]).filter(z => z[0] != null).pop();
        return `<path class="s s${k(s)} ${s.quiet ? 'quiet' : ''}" d="${d}"/>${last && !s.quiet ? `<circle class="f${k(s)}" cx="${x(last[1])}" cy="${y(last[0])}" r="4"/>` : ''}`; }).join('');
  const every = Math.ceil(n / 12), say = i => `${c.x[i]}: ` + c.series.filter(s => s.values[i] != null).map(s => `${s.name} ${short(+s.values[i], c.unit)}`).join(', ');
  return `<figure class="sschart" data-chart><figcaption>${esc(c.title)}</figcaption>${c.series.length > 1 ? `<ul class="sskey">${c.series.map(s => `<li><i class="k${k(s)}"></i>${esc(s.name)}</li>`).join('')}</ul>` : ''}
    <svg viewBox="0 0 ${W} ${H}" role="img" aria-label="${esc(`${c.title}. ${say(0)}. ${say(n - 1)}.`)}">${ticks.map(v => `<line class="${Math.abs(v) < tick / 1e6 && lo < 0 ? 'zero' : 'grid'}" x1="${L}" x2="${W - R}" y1="${y(v)}" y2="${y(v)}"/><text x="${L - 8}" y="${y(v) + 4}" text-anchor="end">${esc(short(v, c.unit))}</text>`).join('')}
      ${c.x.map((t, i) => `<rect class="hit" x="${L + w * i}" y="${T}" width="${w}" height="${H - T - B}" data-tip="${esc(say(i))}"/>${i % every ? '' : `<text x="${x(i)}" y="${H - 8}" text-anchor="middle">${esc(bars && t.length > 14 ? t.slice(0, 13) + '…' : t)}</text>`}`).join('')}
      <g pointer-events="none">${marks}</g></svg><p class="sstip" aria-live="polite">${esc(say(n - 1))}</p>${lo > 0 ? `<p class="small muted">The scale starts at ${esc(short(lo, c.unit))}, not at zero.</p>` : ''}</figure>`;
}
/** Work over time: a bar from start to finish, how much is done, a mark for one day, and a line where it first was. */
export function timeline(c) {
  const day = d => Date.parse(d + 'T00:00:00Z') / 864e5, a = day(c.from), b = Math.max(day(c.to), a + 7), W = 860, L = 250, R = 14, row = 26, T = 24, H = T + c.bars.length * row + 8, x = d => L + (W - L - R) * (day(d) - a) / (b - a);
  const nice = d => new Date(day(d) * 864e5).toLocaleDateString('en-US', { timeZone: 'UTC', month: 'short', day: 'numeric', year: 'numeric' }), months = [];
  for (let d = new Date(a * 864e5); d.getTime() / 864e5 <= b; d = new Date(Date.UTC(d.getUTCFullYear(), d.getUTCMonth() + 1, 1))) if (d.getUTCDate() === 1) months.push(d);
  const every = Math.max(1, Math.ceil(months.length / 8)), iso = d => d.toISOString().slice(0, 10), say = s => `${s.label}: ${s.point || s.from === s.to ? nice(s.to) : `${nice(s.from)} to ${nice(s.to)}`}${s.done != null ? `, ${Math.round(s.done)}% done` : ''}${s.was && s.was !== s.to ? `, first set for ${nice(s.was)}` : ''}${s.tone === 'bad' ? ', late' : ''}`;
  return `<figure class="sschart sstime" data-chart><figcaption>${esc(c.title)}</figcaption><svg viewBox="0 0 ${W} ${H}" role="img" aria-label="${esc(c.bars.map(say).join('. '))}">${months.filter((_, i) => i % every === 0).map(d => `<line class="grid" x1="${x(iso(d))}" x2="${x(iso(d))}" y1="${T - 6}" y2="${H}"/>${x(iso(d)) > W - 48 ? '' : `<text x="${x(iso(d)) + 3}" y="12">${d.toLocaleDateString('en-US', { timeZone: 'UTC', month: 'short', year: 'numeric' })}</text>`}`).join('')}
    ${c.bars.map((s, i) => { const y = T + i * row, x0 = x(s.from), x1 = Math.max(x(s.to), x0 + 3), t = s.tone || 'ok';
      return `<rect class="hit" x="0" y="${y - 2}" width="${W}" height="${row}" data-tip="${esc(say(s))}"/><g pointer-events="none"><text x="0" y="${y + 14}">${esc((k => k.length > 38 ? k.slice(0, 37) + '…' : k)(s.tone === 'bad' ? 'Late: ' + s.label : s.label))}</text>${s.point ? `<path class="t${t}" d="M${x1} ${y + 3}l7 7-7 7-7-7z"/>` : `<rect class="t${t} rest" x="${x0}" y="${y + 5}" width="${x1 - x0}" height="10" rx="3"/><rect class="t${t}" x="${x0}" y="${y + 5}" width="${(x1 - x0) * (s.done || 0) / 100}" height="10" rx="3"/>`}${s.was && s.was !== s.to ? `<line class="was" x1="${x(s.was)}" x2="${x(s.was)}" y1="${y + 1}" y2="${y + 19}"/>` : ''}</g>`; }).join('')}
    ${c.today >= c.from && c.today <= c.to ? `<line class="today" x1="${x(c.today)}" x2="${x(c.today)}" y1="${T - 6}" y2="${H}"/><text class="todayw" x="${x(c.today) + 3}" y="${T - 2}">Today</text>` : ''}</svg><p class="sstip" aria-live="polite">${esc(say(c.bars[0]))}</p></figure>`;
}
