// One interface to a language model, whoever makes it. A service never names a vendor: it gets
// { vendor, model, destination, host, complete({ system, user, classes }) -> text } or nothing.
// Which model is chosen by ai.js route() (the district's internal server, the district's key, a person's key where the
// district allows it, or, only on a district's own server, the deployment's settings). Whether it may be used is the
// district's: the database asks ai_check with this vendor and model before any text is handed over (0072, 0179).
//   LLM_PROVIDER  ollama (a model on the district's own server) | anthropic | openai (chat-completions shape)
//   LLM_MODEL     the model's name there
//   LLM_VENDOR    the vendor's name exactly as the district recorded it under AI vendors; defaults below
//   OLLAMA_URL | ANTHROPIC_API_KEY | OPENAI_API_KEY, OPENAI_BASE_URL
// Every call goes through the outbound gate (outbound.js, policy R3 and R7): the address must be an allow-listed
// provider or the district's declared internal server, and complete() screens what it sends first. To an outside
// provider, personal information is removed, and data the database marks as a confidential class is not sent at all
// (complete throws, so the service's keyword rules stand in). onScreen(result) is told what the screen did, never the text.
// findNames(text) asks the database which phrases in the text are the names of this district's people (ai_names_in_text);
// to an outside provider it is asked first, and if it fails the call is refused rather than sent unchecked.
// Nothing here trains on, stores or logs what it sends. A vendor's own terms are the district's to check; ai_check
// refuses a vendor recorded as training on district data or keeping prompts when policy forbids it.
import { destination, screen, textOf, outboundFetch, OutboundRefused } from './outbound.js';
const VENDOR = { ollama: 'District', anthropic: 'Anthropic', openai: 'OpenAI' };
const MAX_TOKENS = 1500;

// internal: the district's declared internal model server (route() passes it); OLLAMA_URL counts as internal because
// route() only ever sets it from that declaration or on a district's own server.
export function provider(env, fetchFn, internal = null, { onScreen = null, maxTokens = MAX_TOKENS, findNames = null } = {}) {
  const kind = env('LLM_PROVIDER') || (env('OLLAMA_URL') ? 'ollama' : '');
  const model = env('LLM_MODEL');
  if (!kind || !model || !(kind in VENDOR)) return null;
  const vendor = env('LLM_VENDOR') || VENDOR[kind];
  const declared = internal || env('OLLAMA_URL') || null;
  const where = url => { const d = destination(url, declared); return d.ok ? { destination: d.destination, host: d.host } : null; };
  const send = async (w, url, headers, { system, user, classes = [] }, shape) => {
    const names = w.destination === 'internal' || !findNames ? [] : await Promise.resolve(findNames(textOf({ system, user }))).catch(() => null);
    const s = screen({ destination: w.destination, classes, value: { system, user }, names });
    try { onScreen?.(s); } catch { /* logging never stops a call */ }
    if (!s.allowed) throw new OutboundRefused(s.reason);
    const r = await outboundFetch(url, { method: 'POST', headers: { 'Content-Type': 'application/json', ...headers },
      body: JSON.stringify(shape(s.value.system, s.value.user)), signal: AbortSignal.timeout(45000) },
      { purpose: 'ai', internal: declared, screened: s, fetchFn });
    if (!r.ok) throw new Error(`The model answered ${r.status}.`);
    return r.json();
  };
  if (kind === 'ollama') {
    const base = (env('OLLAMA_URL') || '').replace(/\/$/, '');
    const w = base && where(`${base}/api/chat`);
    if (!w || w.destination !== 'internal') return null;
    return { vendor, model, ...w, complete: async m => (await send(w, `${base}/api/chat`, {}, m,
      (system, user) => ({ model, stream: false, format: 'json', messages: [{ role: 'system', content: system }, { role: 'user', content: user }] }))).message?.content ?? '' };
  }
  if (kind === 'anthropic') {
    const key = env('ANTHROPIC_API_KEY');
    const url = 'https://api.anthropic.com/v1/messages';
    if (!key) return null;
    const w = where(url);
    return { vendor, model, ...w, complete: async m => ((await send(w, url, { 'x-api-key': key, 'anthropic-version': '2023-06-01' }, m,
      (system, user) => ({ model, max_tokens: maxTokens, system, messages: [{ role: 'user', content: user }] }))).content ?? []).map(c => c.text ?? '').join('') };
  }
  const key = env('OPENAI_API_KEY');
  if (!key) return null;
  const base = (env('OPENAI_BASE_URL') || 'https://api.openai.com/v1').replace(/\/$/, '');
  const url = `${base}/chat/completions`;
  const w = where(url);
  if (!w) return null;
  return { vendor, model, ...w, complete: async m => (await send(w, url, { Authorization: `Bearer ${key}` }, m,
    (system, user) => ({ model, max_tokens: maxTokens, messages: [{ role: 'system', content: system }, { role: 'user', content: user }] }))).choices?.[0]?.message?.content ?? '' };
}
