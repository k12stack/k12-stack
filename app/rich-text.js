// The words on a class page: plain text with a few marks, so a page reads the same on the website and the phone and holds
// nothing that can run. # and ## headings, **bold**, *italic*, - and 1. lists, [words](https://a.link), and lines.
// richText turns the marks into HTML (everything else is escaped first); toMarks turns a pasted or brought-in page into
// the marks, dropping whatever isn't words. The phone's reader is ios K12StackCore RichText.
const safe = v => String(v ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const inline = s => safe(s)
  .replace(/\[([^\]\n]{1,300})\]\((https:\/\/[^\s)]{1,2000})\)/g, '<a href="$2" target="_blank" rel="noopener noreferrer">$1</a>')
  .replace(/\*\*([^*\n]+)\*\*/g, '<b>$1</b>').replace(/(^|[^*\w])\*([^*\n]+)\*(?!\w)/g, '$1<i>$2</i>');

/** The marks as HTML. first: the heading level of the page's biggest heading, so a page inside a card keeps its outline
 *  and never skips a level, whichever marks the writer used. */
export function richText(text, first = 3) {
  const out = []; let par = [], items = [], kind = null;
  const endPar = () => { if (par.length) { out.push(`<p>${par.map(inline).join('<br>')}</p>`); par = []; } };
  const endList = () => { if (items.length) { out.push(`<${kind}>${items.map(i => `<li>${inline(i)}</li>`).join('')}</${kind}>`); items = []; kind = null; } };
  const lines = String(text ?? '').replace(/\r/g, '').split('\n'), used = [1, 2, 3].filter(n => lines.some(l => new RegExp(`^#{${n}}\\s+\\S`).test(l)));
  for (const line of lines) {
    let m;
    if ((m = line.match(/^(#{1,3})\s+(.+)/))) { endPar(); endList(); const n = Math.min(6, first + used.indexOf(m[1].length)); out.push(`<h${n}>${inline(m[2])}</h${n}>`); }
    else if ((m = line.match(/^\s*([-*•])\s+(.+)/)) || (m = line.match(/^\s*(\d{1,3})[.)]\s+(.+)/))) {
      const k = /\d/.test(m[1]) ? 'ol' : 'ul'; endPar(); if (kind && kind !== k) endList(); kind = k; items.push(m[2]);
    }
    else if (!line.trim()) { endPar(); endList(); }
    else { endList(); par.push(line); }
  }
  endPar(); endList();
  return `<div class="rich">${out.join('')}</div>`;
}

/** The first words, for a line in a list. */
export const plainWords = (text, most = 140) => { const t = String(text ?? '').replace(/^#{1,3}\s+/gm, '').replace(/\*\*?|\[([^\]]*)\]\([^)]*\)/g, '$1').replace(/\s+/g, ' ').trim(); return t.length > most ? t.slice(0, most).replace(/\s\S*$/, '') + '…' : t; };

const SKIP = new Set(['script', 'style', 'head', 'title', 'meta', 'link', 'noscript', 'template', 'object', 'embed', 'svg', 'math', 'form', 'input', 'button', 'select', 'textarea']);
const BLOCK = new Set(['p', 'div', 'section', 'article', 'header', 'footer', 'main', 'aside', 'blockquote', 'pre', 'figure', 'figcaption', 'table', 'tbody', 'thead', 'tr', 'dl', 'dt', 'dd', 'center', 'address']);
/** HTML as the marks. The page is read as data by the browser's parser, never put on the screen, so nothing in it runs or
 *  loads. onLink(kind, address, words) answers the address to keep, or null to keep only the words. */
export function toMarks(html, onLink = (kind, u) => (/^https:\/\//i.test(u) ? u : null)) {
  const quiet = String(html ?? '').replace(/<[a-z][^>]*>/gi, t => t.replace(/\son\w+\s*=/gi, ' data-off='));   // a handler never runs here; this keeps the browser from reporting it
  const doc = new DOMParser().parseFromString(quiet, 'text/html');
  let out = '';
  const nl = n => { out = out.replace(/[ \t]+$/, ''); const have = out.match(/\n*$/)[0].length; if (out) out += '\n'.repeat(Math.max(0, n - have)); };
  const say = t => { out += (/\s$/.test(out) || !out) ? t.replace(/^\s+/, '') : t; };
  const words = el => (el.textContent || '').replace(/\s+/g, ' ').trim();
  const walk = (el, list) => {
    for (const n of el.childNodes) {
      if (n.nodeType === 3) { say(n.data.replace(/\s+/g, ' ')); continue; }
      if (n.nodeType !== 1) continue;
      const tag = n.localName;
      if (SKIP.has(tag)) continue;
      if (/^h[1-6]$/.test(tag)) { const t = words(n); if (t) { nl(2); out += '#'.repeat(Math.min(3, Math.max(1, +tag[1] - 1))) + ' ' + t; nl(2); } n.querySelectorAll('img,a[href]').forEach(x => x.localName === 'img' && onLink('picture', x.getAttribute('src') || '', x.getAttribute('alt') || '')); continue; }
      if (tag === 'br') { nl(1); continue; }
      if (tag === 'hr') { nl(2); continue; }
      if (tag === 'ul' || tag === 'ol') { nl(1); walk(n, { ol: tag === 'ol', n: 0 }); nl(2); continue; }
      if (tag === 'li') { nl(1); if (list) list.n++; out += list?.ol ? `${list.n}. ` : '- '; const at = out.length; walk(n, null); out = out.slice(0, at) + out.slice(at).replace(/\n+(?!\s*(-|\d+\.)\s)/g, ' '); nl(1); continue; }
      if (tag === 'img' || tag === 'iframe' || tag === 'video' || tag === 'audio' || tag === 'source') {
        const src = n.getAttribute('src') || '', label = n.getAttribute('alt') || n.getAttribute('title') || '';
        const u = src && onLink(tag === 'img' ? 'picture' : 'media', src, label);
        if (u) say(` [${(label || (tag === 'img' ? 'Picture' : 'Watch or listen')).replace(/[\[\]\n]/g, ' ')}](${u}) `); if (tag !== 'img') walk(n, null); continue;
      }
      if (tag === 'a') { const u = n.getAttribute('href') ? onLink('link', n.getAttribute('href'), words(n)) : null, t = words(n); if (u && t) say(`[${t.replace(/[\[\]]/g, ' ')}](${u.replace(/\)/g, '%29').replace(/\s/g, '%20')})`); else walk(n, null); continue; }
      if ((tag === 'b' || tag === 'strong') && words(n) && !n.querySelector('p,div,li,br,b,strong,a,img')) { say(`**${words(n).replace(/\*/g, '')}**`); if (/\s$/.test(n.textContent)) out += ' '; continue; }
      if ((tag === 'i' || tag === 'em') && words(n) && !n.querySelector('p,div,li,br,b,strong,i,em,a,img')) { say(`*${words(n).replace(/\*/g, '')}*`); if (/\s$/.test(n.textContent)) out += ' '; continue; }
      if (tag === 'td' || tag === 'th') { walk(n, null); out += '  '; continue; }
      const block = BLOCK.has(tag);
      if (block) nl(tag === 'tr' ? 1 : 2);
      walk(n, list && !block ? list : null);
      if (block) nl(tag === 'tr' ? 1 : 2);
    }
  };
  walk(doc.body, null);
  return out.replace(/[ \t]+\n/g, '\n').replace(/\n{3,}/g, '\n\n').trim();
}
