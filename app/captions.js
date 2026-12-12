// Reads a caption file into timed captions for the Board and Governance Stack (0170). WebVTT and SubRip are the formats a
// meeting host or a video service exports. A plain list of timestamps and lines is read too. This only parses: the server
// decides what is kept, and leaves out whatever falls inside a closed session.
//
// parseCaptions(text) -> { format, cues: [{ start, end, speaker, text }], skipped }
//   start and end are seconds. speaker comes from a WebVTT voice tag (<v Name>) or a "[00:12:05] Name: text" line.
//   skipped counts blocks that were not captions (notes, styles, a header) so a person can see nothing was lost silently.

const TIME = String.raw`(?:(\d{1,3}):)?(\d{1,2}):(\d{2})(?:[.,](\d{1,3}))?`;
const ARROW = new RegExp(String.raw`^\s*${TIME}\s*-->\s*${TIME}(?:\s+.*)?$`);
const STAMP = new RegExp(String.raw`^\s*\[?${TIME}\]?\s+(.+)$`);

const secs = (h, m, s, ms) => (+h || 0) * 3600 + +m * 60 + +s + (ms ? +(ms.padEnd(3, '0')) / 1000 : 0);
const decode = t => t.replace(/&amp;/g, '&').replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&nbsp;/g, ' ').replace(/&quot;/g, '"').replace(/&#39;/g, "'");
const clean = t => decode(t.replace(/<[^>]*>/g, '')).replace(/\s+/g, ' ').trim();

export function parseCaptions(raw) {
  const text = String(raw ?? '').replace(/^﻿/, '').replace(/\r\n?/g, '\n').trim();
  if (!text) return { format: null, cues: [], skipped: 0 };
  const vtt = /^WEBVTT/.test(text);
  const blocks = text.split(/\n{2,}/);
  const cues = []; let skipped = 0, comma = false;
  for (const block of blocks) {
    const lines = block.split('\n');
    const at = lines.findIndex(l => ARROW.test(l));
    if (at < 0) { skipped++; continue; }
    const m = lines[at].match(ARROW);
    if (lines[at].includes(',')) comma = true;
    const body = lines.slice(at + 1).join('\n');
    const voice = body.match(/<v(?:\.[^\s>]*)?\s+([^>]+)>/);
    cues.push({ start: secs(m[1], m[2], m[3], m[4]), end: secs(m[5], m[6], m[7], m[8]), speaker: voice ? clean(voice[1]) || null : null, text: clean(body) });
  }
  if (cues.length) return { format: vtt ? 'WebVTT' : comma ? 'SubRip' : 'Timed text', cues, skipped };

  // a plain list: "[00:12:05] Name: text" or "00:12:05 text". A caption ends where the next one starts.
  const lines = text.split('\n').filter(l => l.trim());
  const found = [];
  for (const l of lines) {
    const m = l.match(STAMP);
    if (m) found.push({ start: secs(m[1], m[2], m[3], m[4]), line: m[5] });
    else if (found.length) found[found.length - 1].line += ' ' + l.trim();
  }
  if (!found.length) return { format: null, cues: [], skipped: blocks.length };
  const out = found.map((f, i) => {
    const sp = f.line.match(/^([A-Z][\w .'-]{0,40}):\s+(.+)$/);
    return { start: f.start, end: i + 1 < found.length ? Math.max(f.start, found[i + 1].start) : f.start + 5, speaker: sp ? sp[1].trim() : null, text: clean(sp ? sp[2] : f.line) };
  });
  return { format: 'Timed text', cues: out, skipped: 0 };
}

// 3725 -> "1:02:05", 65 -> "1:05"
export function clock(s) {
  const t = Math.max(0, Math.floor(+s || 0)), h = Math.floor(t / 3600), m = Math.floor(t % 3600 / 60), x = t % 60;
  return h ? `${h}:${String(m).padStart(2, '0')}:${String(x).padStart(2, '0')}` : `${m}:${String(x).padStart(2, '0')}`;
}

// "1:02:05" or "62:05" or "3725" -> seconds, or null when it is not a time
export function seconds(v) {
  const s = String(v ?? '').trim();
  if (/^\d+$/.test(s)) return +s;
  const m = s.match(/^(?:(\d{1,3}):)?(\d{1,3}):(\d{2})$/);
  return m ? (+m[1] || 0) * 3600 + +m[2] * 60 + +m[3] : null;
}

// A link that opens the recording at a time, for the services that take one. Anything else opens the page as it is.
export function linkAt(url, s) {
  try {
    const u = new URL(url), t = Math.floor(s);
    if (/(^|\.)youtube\.com$/.test(u.hostname)) { u.searchParams.set('t', t + 's'); return u.toString(); }
    if (u.hostname === 'youtu.be') { u.searchParams.set('t', t + 's'); return u.toString(); }
    if (/(^|\.)vimeo\.com$/.test(u.hostname)) { u.hash = 't=' + t + 's'; return u.toString(); }
    return url;
  } catch { return url; }
}
