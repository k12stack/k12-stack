// Public Information Stack: one interface to a language model, whoever makes it. The rest of the service never names
// a vendor: it gets { vendor, model, complete({ system, user }) -> text } or nothing.
// Which model is a deployment choice (secrets below). Whether it may be used is the district's: the database asks
// ai_check with this vendor and model before any text is handed over (0072, 0179).
//   LLM_PROVIDER  ollama (a model on the district's own server; the default) | anthropic | openai (any server that
//                 speaks the chat-completions shape, set OPENAI_BASE_URL)
//   LLM_MODEL     the model's name there
//   LLM_VENDOR    the vendor's name exactly as the district recorded it under AI vendors; defaults below
//   OLLAMA_URL | ANTHROPIC_API_KEY | OPENAI_API_KEY, OPENAI_BASE_URL
// Nothing here trains on, stores or logs what it sends. A vendor's own terms are the district's to check; ai_check
// refuses a vendor recorded as training on district data or keeping prompts when policy forbids it.
const VENDOR = { ollama: 'District', anthropic: 'Anthropic', openai: 'OpenAI' };
const MAX_TOKENS = 1500;

export function provider(env, fetchFn = fetch) {
  const kind = env('LLM_PROVIDER') || (env('OLLAMA_URL') ? 'ollama' : '');
  const model = env('LLM_MODEL');
  if (!kind || !model || !(kind in VENDOR)) return null;
  const vendor = env('LLM_VENDOR') || VENDOR[kind];
  const post = async (url, headers, body) => {
    const r = await fetchFn(url, { method: 'POST', headers: { 'Content-Type': 'application/json', ...headers }, body: JSON.stringify(body), signal: AbortSignal.timeout(45000) });
    if (!r.ok) throw new Error(`The model answered ${r.status}.`);
    return r.json();
  };
  if (kind === 'ollama') {
    const base = env('OLLAMA_URL');
    if (!base) return null;
    return { vendor, model, complete: async ({ system, user }) => (await post(`${base.replace(/\/$/, '')}/api/chat`, {},
      { model, stream: false, format: 'json', messages: [{ role: 'system', content: system }, { role: 'user', content: user }] })).message?.content ?? '' };
  }
  if (kind === 'anthropic') {
    const key = env('ANTHROPIC_API_KEY');
    if (!key) return null;
    return { vendor, model, complete: async ({ system, user }) => ((await post('https://api.anthropic.com/v1/messages', { 'x-api-key': key, 'anthropic-version': '2023-06-01' },
      { model, max_tokens: MAX_TOKENS, system, messages: [{ role: 'user', content: user }] })).content ?? []).map(c => c.text ?? '').join('') };
  }
  const key = env('OPENAI_API_KEY');
  if (!key) return null;
  const base = (env('OPENAI_BASE_URL') || 'https://api.openai.com/v1').replace(/\/$/, '');
  return { vendor, model, complete: async ({ system, user }) => (await post(`${base}/chat/completions`, { Authorization: `Bearer ${key}` },
    { model, max_tokens: MAX_TOKENS, messages: [{ role: 'system', content: system }, { role: 'user', content: user }] })).choices?.[0]?.message?.content ?? '' };
}
