// What a machine can check of WCAG 2.1 AA, on a page already open in Chromium (docs/work-orders/2026-12-23-accessibility.md).
// It reads the page as drawn: names, labels, headings, table headers, colors and focus. It can't tell whether a name
// makes sense, or whether the order of a page does; a person checks those with a keyboard and a screen reader.
// Each problem is { rule, sc, what }: the rule, the success criterion and the element. No package is needed.
export const audit = page => page.evaluate(() => {
  const out = [], seen = new Set();
  const add = (rule, sc, el, more = '') => {
    const tag = el.tagName.toLowerCase(), what = `${tag}${el.id ? '#' + el.id : ''}${typeof el.className === 'string' && el.className ? '.' + el.className.trim().split(/\s+/).slice(0, 2).join('.') : ''} "${(el.innerText || el.value || el.getAttribute('placeholder') || '').trim().replace(/\s+/g, ' ').slice(0, 40)}"${more ? ' ' + more : ''}`;
    if (!seen.has(rule + what)) { seen.add(rule + what); out.push({ rule, sc, what }); }
  };
  const shown = el => { const r = el.getBoundingClientRect(), s = getComputedStyle(el); return r.width > 0 && r.height > 0 && s.visibility !== 'hidden' && s.display !== 'none' && !el.closest('[aria-hidden="true"],[inert]'); };
  const text = el => (el?.textContent || '').trim();
  const byId = ids => (ids || '').split(/\s+/).map(i => text(document.getElementById(i))).join(' ').trim();
  const named = el => (el.getAttribute('aria-label') || '').trim() || byId(el.getAttribute('aria-labelledby')) || text(el) || [...el.querySelectorAll('[aria-label],img[alt],svg title')].map(x => x.getAttribute('aria-label') || x.getAttribute('alt') || text(x)).join('').trim() || (el.getAttribute('title') || '').trim();
  const top = document.querySelector('dialog[open]') || document.body, all = q => [...top.querySelectorAll(q)].filter(shown);

  if (!document.documentElement.lang) add('language', '3.1.1', document.documentElement);
  if (!document.title.trim()) add('title', '2.4.2', document.documentElement);
  for (const el of all('button, a[href], [role="button"], summary')) if (!named(el)) add('name', '4.1.2', el);
  for (const el of all('input:not([type=hidden]):not([type=submit]):not([type=button]), select, textarea')) {
    const label = [...(el.labels || [])].map(l => [...l.childNodes].filter(n => n !== el && !(n.contains && n.contains(el) && n.tagName === 'SELECT')).map(n => n.textContent).join(' ')).join(' ').trim();
    if (!label && !(el.getAttribute('aria-label') || '').trim() && !byId(el.getAttribute('aria-labelledby')) && !(el.getAttribute('title') || '').trim()) add('label', '3.3.2', el);
  }
  for (const el of all('img')) if (!el.hasAttribute('alt')) add('picture', '1.1.1', el);
  for (const el of all('svg[role="img"], canvas')) if (!named(el)) add('picture', '1.1.1', el);
  const ids = {}; for (const el of document.querySelectorAll('[id]')) (ids[el.id] ||= []).push(el);
  for (const k in ids) if (ids[k].length > 1 && document.querySelector(`[for="${CSS.escape(k)}"],[aria-labelledby~="${CSS.escape(k)}"],[aria-describedby~="${CSS.escape(k)}"],[aria-controls~="${CSS.escape(k)}"]`)) add('id', '1.3.1', ids[k][1]);
  let last = 0; for (const h of all('h1,h2,h3,h4,h5,h6')) { const n = +h.tagName[1]; if (last && n > last + 1) add('heading', '1.3.1', h, `after h${last}`); last = n; }
  for (const t of all('table')) if (t.rows.length > 1 && !t.querySelector('th')) add('table', '1.3.1', t);
  for (const el of all('[tabindex]')) if (+el.getAttribute('tabindex') > 0) add('order', '2.4.3', el);
  // Something that works by a click only, with no way to reach it by keyboard
  for (const el of all('[onclick], [data-href], tr[data-id], tr[data-open]')) if (!/^(A|BUTTON|INPUT|SELECT|TEXTAREA|SUMMARY|LABEL)$/.test(el.tagName) && el.tabIndex < 0 && !el.querySelector('a[href],button')) add('keyboard', '2.1.1', el);
  // Anything that scrolls sideways needs to take focus, or hold something that does
  for (const el of all('div,section,pre')) { const s = getComputedStyle(el); if (/(auto|scroll)/.test(s.overflowX) && el.scrollWidth > el.clientWidth + 2 && el.tabIndex < 0 && !el.querySelector('a[href],button,input,select,textarea,[tabindex="0"]')) add('scroll', '2.1.1', el); }

  // Color: text against what is painted behind it
  const rgb = c => { const m = c.match(/[\d.]+/g)?.map(Number); return m ? { r: m[0], g: m[1], b: m[2], a: m[3] ?? 1 } : { r: 0, g: 0, b: 0, a: 0 }; };
  const over = (f, b) => ({ r: f.r * f.a + b.r * (1 - f.a), g: f.g * f.a + b.g * (1 - f.a), b: f.b * f.a + b.b * (1 - f.a), a: 1 });
  const lum = c => { const f = v => { v /= 255; return v <= .03928 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4; }; return .2126 * f(c.r) + .7152 * f(c.g) + .0722 * f(c.b); };
  const behind = el => { const stack = []; for (let e = el; e; e = e.parentElement) { const s = getComputedStyle(e); if (s.backgroundImage !== 'none') return null; const c = rgb(s.backgroundColor); if (c.a > 0) { stack.push(c); if (c.a === 1) break; } }
    let b = stack.length && stack.at(-1).a === 1 ? stack.pop() : { r: 255, g: 255, b: 255, a: 1 }; while (stack.length) b = over(stack.pop(), b); return b; };
  const walk = document.createTreeWalker(top, NodeFilter.SHOW_TEXT);
  while (walk.nextNode()) {
    const n = walk.currentNode, el = n.parentElement; if (!n.data.trim() || !el || !shown(el) || el.closest('svg,option,script,style,:disabled,[aria-disabled="true"]')) continue;
    const s = getComputedStyle(el); let o = 1; for (let e = el; e; e = e.parentElement) o *= +getComputedStyle(e).opacity;
    if (o === 0) continue;
    const b = behind(el); if (!b) continue;
    const c = rgb(s.color); c.a *= o; const f = over(c, b), x = lum(f), y = lum(b), ratio = (Math.max(x, y) + .05) / (Math.min(x, y) + .05), size = parseFloat(s.fontSize), big = size >= 24 || (size >= 18.66 && +s.fontWeight >= 700);
    if (ratio < (big ? 3 : 4.5) - .02) add('contrast', '1.4.3', el, `${ratio.toFixed(2)}:1`);
  }
  return out;
});

/** Adds a screen's problems to the tally, in light and in dark. */
export async function check(page, where, tally) {
  // Colors change over a moment when the theme does; this reads where they end
  const still = await page.addStyleTag({ content: '*,*::before,*::after{transition:none!important}' });
  await page.emulateMedia({ reducedMotion: 'reduce' });
  const was = await page.evaluate(() => document.documentElement.dataset.theme || '');
  for (const theme of ['light', 'dark']) {
    await page.evaluate(t => { document.documentElement.dataset.theme = t; }, theme);
    for (const p of await audit(page)) { const k = `${p.rule} ${p.sc} ${p.what}`; (tally[k] ||= []).push(`${where} (${theme})`); }
  }
  await page.evaluate(t => { if (t) document.documentElement.dataset.theme = t; else delete document.documentElement.dataset.theme; }, was);
  await still.evaluate(el => el.remove());
  await page.emulateMedia({ reducedMotion: null });
}
