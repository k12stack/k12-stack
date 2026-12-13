// Gemma on the phone (docs/design/app.md, Assistant; work order 2026-12-10, phase 6; decision D2).
// A small model that runs in this browser reads a sentence the bar's word matching could not place, and says which
// registered process it means and which facts are in it. What the person says never leaves the phone: the model's
// files are downloaded once, on the person's own press, and after that nothing here talks to anyone but the district's
// own server, which is asked only whether AI may be used (ai_check) and is never sent the sentence.
// The model is FunctionGemma (Gemma 3 270M tuned for function calling), from the open copy named below, under Google's
// Gemma Terms of Use (docs/design/app.md says which copy and why). The bar works without it (assistant.js).
import { rpc } from '../ui.js';

export const GEMMA = Object.freeze({
  repo: 'onnx-community/functiongemma-270m-it-ONNX',   // the copy a phone can download without an account
  build: 'q4f16',                                        // the smallest build that copy carries (426 MB); it needs WebGPU
  megabytes: 475,                                        // model 426 + its word list 20 + the runtime from this site 27
  vendor: 'Gemma on this device', model: 'functiongemma-270m-it', use: 'classification_suggestions',   // what ai_check is asked
  terms: 'https://ai.google.dev/gemma/terms' });
const LIB = new URL('../vendor/transformers-4.3.2.min.js', import.meta.url).href;
const ORT = new URL('../vendor/onnxruntime-web-1.31.0-dev.20260914/', import.meta.url).href;
const KEPT = 'transformers-cache';   // the browser's own storage on this phone, where the library keeps the files
const SYSTEM = 'You are a model that can do function calling with the following functions';   // the model's own instruction

const word = s => String(s || '').replace(/\s+/g, ' ').trim();
const nameOf = key => String(key).replace(/\W/g, '_');
/** The registered processes as the function list the model chooses from. A choice lists its options when they are
 *  known and few; nothing here is about a person. */
export const toolsFor = (procs, choices = {}) => (procs || []).map(p => ({ type: 'function', function: {
  name: nameOf(p.key), description: word(`${p.title}. People say: ${(p.say || []).slice(0, 12).join(', ')}`),
  parameters: { type: 'object', required: [], properties: Object.fromEntries((p.facts || []).filter(x => x.kind !== 'date').map(x => [x.key, {
    type: x.kind === 'number' ? 'number' : 'string', description: word(`${x.label}. ${x.ask || ''}`),
    ...(x.kind === 'choice' && choices[x.key]?.length && choices[x.key].length <= 12 ? { enum: choices[x.key].map(c => c.label) } : {}) }])) } } }));
/** The process a function name stands for. */
export const procOf = (procs, name) => (procs || []).find(p => nameOf(p.key) === name) || null;

/** What the model answered, read from its own format:
 *  <start_function_call>call:name{key:<escape>words<escape>,amount:120}<end_function_call>. Anything else is no answer. */
export function parseCall(text) {
  const m = String(text || '').match(/<start_function_call>\s*call:([A-Za-z0-9_.-]+)\s*\{([\s\S]*?)\}\s*(?=<end_function_call>|$)/);
  if (!m) return null;
  const args = {};
  for (const a of m[2].matchAll(/([A-Za-z0-9_]+)\s*:\s*(?:<escape>([\s\S]*?)<escape>|([^,{}<]*))\s*(?:,|$)/g)) {
    const v = word(a[2] ?? a[3]); if (v) args[a[1]] = v; }
  return { name: m[1], args };
}

let lib = null, loaded = null, loading = null;
/** The model is in memory and can read a sentence now. */
export const ready = () => !!loaded;
/** The model is being downloaded or started. */
export const starting = () => !!loading && !loaded;
/** Whether this browser can run it: it needs WebGPU with half-precision numbers, and storage to keep the files. */
export async function canRun() {
  try { if (typeof navigator === 'undefined' || !navigator.gpu || typeof caches === 'undefined') return false;
    const a = await navigator.gpu.requestAdapter(); return !!a && a.features.has('shader-f16'); } catch { return false; }
}
/** Whether the model's files are already on this phone. */
export async function onPhone() {
  try { if (typeof caches === 'undefined' || !(await caches.has(KEPT))) return false;
    return (await (await caches.open(KEPT)).keys()).some(r => r.url.includes(GEMMA.repo) && r.url.endsWith(`model_${GEMMA.build}.onnx_data`)); } catch { return false; }
}
/** Whether the district lets this person use it. Every use asks; the district's server logs the answer, and is told
 *  the model and the kind of use, never the sentence. */
export async function allowed(action = 'suggest') {
  try { return (await rpc('ai_check', { p_vendor: GEMMA.vendor, p_model: GEMMA.model, p_use_case: GEMMA.use, p_action: action, p_data_categories: [] }))?.allowed === true; } catch { return false; }
}
/** Download the model if it is not on the phone yet, and start it. progress(percent) is called as the large file arrives. */
export function load(progress) {
  if (loaded) return Promise.resolve(true);
  loading ||= (async () => {
    lib ||= await import(LIB);
    const { env, AutoTokenizer, AutoModelForCausalLM } = lib;
    // The runtime comes from this site (app/vendor), never a CDN; only the model's own files come from its published copy
    env.allowLocalModels = false; env.useWasmCache = false;
    env.backends.onnx.wasm.wasmPaths = { mjs: ORT + 'ort-wasm-simd-threaded.asyncify.mjs', wasm: ORT + 'ort-wasm-simd-threaded.asyncify.wasm' };
    env.backends.onnx.wasm.numThreads = 1;
    const progress_callback = p => { if (p?.status === 'progress' && /onnx_data$/.test(p.file || '')) progress?.(Math.round(p.progress)); };
    const tokenizer = await AutoTokenizer.from_pretrained(GEMMA.repo, { progress_callback });
    const model = await AutoModelForCausalLM.from_pretrained(GEMMA.repo, { dtype: GEMMA.build, device: 'webgpu', progress_callback });
    loaded = { tokenizer, model }; return true;
  })().finally(() => { loading = null; });
  return loading;
}
/** The model's reading of one sentence: { name, args } for the function it chose, or null. Runs on this phone. */
export async function ask(procs, text, choices) {
  if (!loaded) return null;
  const { tokenizer, model } = loaded;
  const inputs = tokenizer.apply_chat_template([{ role: 'developer', content: SYSTEM }, { role: 'user', content: String(text).slice(0, 400) }],
    { tools: toolsFor(procs, choices), tokenize: true, add_generation_prompt: true, return_dict: true });
  const out = await model.generate({ ...inputs, max_new_tokens: 96, do_sample: false });
  return parseCall(tokenizer.decode(out.slice(0, [inputs.input_ids.dims[1], null]), { skip_special_tokens: false }));
}
/** Take the model off this phone. */
export async function remove() {
  try { await loaded?.model?.dispose?.(); } catch { /* it was not running */ }
  loaded = null;
  try { return await caches.delete(KEPT); } catch { return false; }
}

/** The row under the to-dos that says the model is on this phone and lets the person take it off. Nothing is drawn
 *  when it is not on the phone: the bar offers the download when it would have helped (assistant.js). */
export async function modelRow(el) {
  if (!el) return;
  if (!(await onPhone())) { el.innerHTML = ''; return; }
  el.innerHTML = `<div class="me-phone"><span>A small model on this device helps the bar understand what you say. What you say stays on this device.</span><button type="button" class="ghost sm" id="gemma-off">Remove the model</button></div>`;
  el.querySelector('#gemma-off').addEventListener('click', async () => { await remove(); modelRow(el); });
}
