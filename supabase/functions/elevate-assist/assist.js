// One suggestion run: ask the database whether a model may be used and with what, use it if so, and let keyword rules
// stand in whenever a model may not or did not answer. Every suggestion says whether rules or a named model made it.
// rpc(name, args) runs as the signed-in person; p is a provider or null.
import { prompt, parseJson } from './prompts.js';

export const KINDS = ['Dimensions', 'Organize notes', 'Feedback draft'];

export async function suggest(rpc, p, observation, kind) {
  const gate = await rpc('elevate_assist_input', { p_observation: observation, p_kind: kind, p_vendor: p?.vendor ?? null, p_model: p?.model ?? null, p_personal: !!p?.own });
  if (!gate?.allowed) return gate ?? { allowed: false, reason: 'Not allowed.' };
  const byRules = async note => ({ ...(await rpc('elevate_suggest', { p_observation: observation, p_kind: kind, p_note: note })), made_by: 'rules', why: note });
  if (gate.use !== 'model') return byRules(gate.why ?? null);
  let why = null;
  try {
    const out = parseJson(await p.complete(prompt(gate.input)));
    const fits = kind === 'Feedback draft' ? out && !Array.isArray(out) && typeof out === 'object' : Array.isArray(out);
    if (!fits) why = 'The model\'s answer could not be read.';
    else {
      const kept = (await rpc('elevate_assist_save', { p_observation: observation, p_kind: kind, p_content: out, p_vendor: p.vendor, p_model: p.model }))?.kept ?? 0;
      if (kept) return { allowed: true, made_by: 'model', model: p.model, kept };
      why = 'Nothing in the model\'s answer passed the checks.';
    }
  } catch (e) { why = `The model did not answer (${String(e?.message || e)}).`; }
  return byRules(why);
}

// Voice notes are not sent to any model (0203): a voice carries names that can't be taken out first, so the outbound
// screen could not filter it (policy R7). The database refuses; this never calls out, whatever it says.
export async function transcribe(rpc, file) {
  const gate = await rpc('elevate_transcribe_input', { p_id: file });
  if (!gate?.allowed) return gate ?? { allowed: false, reason: 'Not allowed.' };
  return { allowed: true, transcribed: false, why: 'Recordings are not sent to an AI model. Type the transcript instead.' };
}
