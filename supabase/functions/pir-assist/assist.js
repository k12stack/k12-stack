// One suggestion run: ask the database whether a model may be used and with what, use it if so, and let keyword rules
// cover whatever a model did not or may not. Every path ends with a suggestion a person can see was made by rules or
// by a named model. rpc(name, args) runs as the signed-in person; p is a provider or null.
import { readingPrompt, itemsPrompt, parseJson } from './prompts.js';

export async function suggest(rpc, p, request, kind) {
  const gate = await rpc('pir_assist_input', { p_request: request, p_kind: kind, p_vendor: p?.vendor ?? null, p_model: p?.model ?? null, p_internal: p?.destination === 'internal' });
  if (!gate?.allowed) return gate ?? { allowed: false, reason: 'Not allowed.' };
  const byRules = async note => ({ ...(await rpc('pir_suggest', { p_request: request, p_kind: kind, p_note: note })), note });
  if (gate.use !== 'model') { const r = await byRules(null); return { ...r, made_by: 'rules', why: gate.why }; }
  let kept = 0, why = null;
  try {
    const out = parseJson(await p.complete(kind === 'reading' ? readingPrompt(gate.input) : itemsPrompt(gate.input)));
    const fits = kind === 'reading' ? out && !Array.isArray(out) : Array.isArray(out);
    if (!fits) why = 'The model\'s answer could not be read.';
    else kept = (await rpc('pir_save_suggestions', { p_request: request, p_kind: kind, p_content: out, p_vendor: p.vendor, p_model: p.model }))?.kept ?? 0;
    if (fits && !kept) why = 'Nothing in the model\'s answer passed the checks.';
  } catch (e) { why = `The model did not answer (${String(e?.message || e)}).`; }
  // Items a model was not shown, or did not answer for, still get a first look. A reading falls back only if none was kept.
  const rest = kind === 'item' || !kept ? await byRules(kind === 'item' ? null : why) : { made: 0 };
  return { allowed: true, made_by: kept ? 'model' : 'rules', model: kept ? p.model : null, kept, by_rules: rest.made ?? 0, held_back: gate.held_back ?? 0, why };
}
