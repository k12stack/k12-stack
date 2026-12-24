// One draft for a teacher: ask the database what the model may see, ask the model, and keep only what the ordinary editor can open.
// Nothing here saves anything. rpc(name, args) runs as the signed-in teacher; p is a provider or null, with why it is null.
import { prompt, parseJson } from './prompts.js';

export const KINDS = ['quiz', 'rubric', 'feedback'];
const UNREADABLE = 'The answer could not be used, so there is no draft. Nothing was saved. Try again, or write it yourself.';

export async function draft(rpc, p, why, kind, ask) {
  if (!p) return { allowed: false, reason: why || 'There is no model to ask.' };
  const gate = await rpc('teacher_draft_input', { p_kind: kind, p_ask: ask, p_vendor: p.vendor, p_model: p.model });
  if (!gate?.allowed) return gate ?? { allowed: false, reason: 'Not allowed.' };
  let answer; try { answer = parseJson(await p.complete(prompt(gate.input))); }
  catch (e) { return { allowed: false, reason: `There is no draft, because the model did not answer (${String(e?.message || e)}). Nothing was saved.` }; }
  const got = CLEAN[kind](answer, gate.input);
  return got ? { allowed: true, by: 'ai', model: p.model, kind, draft: got } : { allowed: false, reason: UNREADABLE };
}

const words = (v, most) => typeof v === 'string' ? v.replace(/\[(name|email|phone|address|number|ID|birth date)\]/g, '').replace(/[ \t]+/g, ' ').trim().slice(0, most) : '';
const idOf = (input, code) => (input.teks || []).find(t => t.code === code)?.id ?? null;

/** Questions in the shape the quiz editor keeps. One that has no right answer is left out, not guessed at. */
export function questions(answer, input) {
  const from = Array.isArray(answer) ? answer : Array.isArray(answer?.questions) ? answer.questions : [], out = [];
  for (const q of from) {
    if (out.length >= (input.count || 5)) break;
    const kind = q?.kind, text = words(q?.prompt, 2000); if (!text || !(input.kinds || ['choice']).includes(kind)) continue;
    const one = { id: `q${out.length + 1}`, kind, prompt: text, points: 1, feedback: words(q.why, 1000), standards: [idOf(input, q.standard)].filter(Boolean), files: [], ai: true };
    if (kind === 'choice' || kind === 'multi') {
      const texts = Array.isArray(q.choices) ? q.choices.map(c => words(typeof c === 'number' ? String(c) : c, 500)) : [];
      if (texts.length < 2 || texts.length > 6 || texts.some(t => !t) || new Set(texts.map(t => t.toLowerCase())).size < texts.length) continue;
      const right = (kind === 'multi' ? (Array.isArray(q.answer) ? q.answer : []) : [q.answer]); if (!right.length || right.some(n => !Number.isInteger(n) || !(n in texts))) continue;
      one.choices = texts.map((t, i) => ({ id: `c${i + 1}`, text: t }));
      one.answer = kind === 'multi' ? [...new Set(right)].map(n => `c${n + 1}`) : `c${right[0] + 1}`;
    } else if (kind === 'true_false') { if (typeof q.answer !== 'boolean') continue; one.answer = q.answer; }
    else if (kind === 'number') { const v = String(q.answer ?? '').trim(); if (!/^-?\d{1,12}(\.\d{1,8})?$|^-?\d{1,9}\/[1-9]\d{0,8}$/.test(v)) continue; one.answer = { value: v, within: 0 }; }
    else one.answer = null;
    out.push(one);
  }
  return out.length ? { questions: out } : null;
}

const LEVELS = [[4, 'Masters'], [3, 'Meets'], [2, 'Approaching'], [1, 'Beginning']];
/** Rows in the shape the rubric editor keeps. The points of each level are the editor's usual four, never the model's. */
export function rubric(answer, input) {
  const rows = (Array.isArray(answer?.rows) ? answer.rows : Array.isArray(answer) ? answer : []).map(r => ({ title: words(r?.title, 160), about: words(r?.about, 600), standard: idOf(input, r?.standard),
    levels: Array.isArray(r?.levels) && r.levels.length === 4 ? LEVELS.map(([points, label], i) => ({ points, label, about: words(typeof r.levels[i] === 'string' ? r.levels[i] : r.levels[i]?.about, 600) })) : null }))
    .filter(r => r.title && r.levels && r.levels.every(l => l.about)).slice(0, input.rows || 4);
  return rows.length ? { title: words(input.title, 200), criteria: rows } : null;
}

const SCORE = /\d+(\.\d+)?\s*(%|percent\b|points?\b|pts\b|\/\s*\d+|out of\s+\d+)|\b(score|grade|mark)\b[^.!?]{0,20}(\b\d+|\b[A-F][+-]?(?=[\s.,!?]|$))|\b(an?|the)\s+[A-F][+-]?(?=[.,!?]|\s+(on|for|in)\b)/i;
/** Two to four sentences. One that gives a score goes, whatever the model was told. */
export function feedback(answer) {
  const text = words(answer?.feedback, 2000); if (!text) return null;
  const tidy = t => { const s = t.replace(/^[\s,;:]+/, ''); return s && s[0].toUpperCase() + s.slice(1); };
  const kept = (text.match(/[^.!?]+[.!?]+(?=\s|$)|[^.!?]+$/g) || []).map(tidy).filter(s => s && !SCORE.test(s)).join(' ').slice(0, 1200);
  return kept.length >= 10 ? { feedback: kept } : null;
}
const CLEAN = { quiz: questions, rubric, feedback };
