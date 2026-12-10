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

// The person's own key, if they saved one and the district allows it (ai_my_key, 0201), as the settings providers.js
// reads. Otherwise the deployment's own settings. A provider made from a person's key says so (own: true).
export function personalEnv(mine, env) {
  if (!mine?.key || !mine?.provider || !mine?.model) return null;
  const vendor = (mine.provider === 'anthropic' ? 'Anthropic' : 'OpenAI') + ' (own key)';
  const vals = { LLM_PROVIDER: mine.provider, LLM_MODEL: mine.model, LLM_VENDOR: vendor, ANTHROPIC_API_KEY: mine.key, OPENAI_API_KEY: mine.key, OPENAI_BASE_URL: mine.base_url || '' };
  return k => vals[k] ?? (k === 'OLLAMA_URL' ? '' : env(k));
}

// A voice note's transcript, drafted by the observer's own OpenAI-shaped key. download(path) gives the recording.
// The transcript is saved as the observer's working text, marked with the model that drafted it.
export const TRANSCRIBE_MODEL = 'whisper-1';
export async function transcribe(rpc, download, mine, file, fetchFn = fetch) {
  const gate = await rpc('elevate_transcribe_input', { p_id: file });
  if (!gate?.allowed) return gate ?? { allowed: false, reason: 'Not allowed.' };
  if (!mine?.key || mine.provider !== 'openai') return { allowed: true, transcribed: false, why: 'Transcripts are drafted with your own OpenAI key. You can type the transcript instead.' };
  const blob = await download(gate.path);
  const form = new FormData();
  form.append('file', blob, gate.name && /\.[a-z0-9]{2,5}$/i.test(gate.name) ? gate.name : `voice-note.${(gate.mime || 'audio/webm').split('/')[1].split(';')[0]}`);
  form.append('model', TRANSCRIBE_MODEL);
  const base = (mine.base_url || 'https://api.openai.com/v1').replace(/\/$/, '');
  const r = await fetchFn(`${base}/audio/transcriptions`, { method: 'POST', headers: { Authorization: `Bearer ${mine.key}` }, body: form, signal: AbortSignal.timeout(120000) });
  if (!r.ok) return { allowed: true, transcribed: false, why: `The model answered ${r.status}. You can type the transcript instead.` };
  const text = String((await r.json())?.text ?? '').trim();
  if (!text) return { allowed: true, transcribed: false, why: 'The model heard nothing it could write down.' };
  const saved = await rpc('elevate_visit_file_transcript', { p_id: file, p_text: text, p_by: 'model', p_model: TRANSCRIBE_MODEL });
  return saved?.allowed === false ? saved : { allowed: true, transcribed: true, model: TRANSCRIBE_MODEL };
}
