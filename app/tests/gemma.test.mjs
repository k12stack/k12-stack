// Gemma on the phone (app/me/gemma.js; docs/design/app.md, Assistant; work order 2026-12-10, phase 6, decision D2).
// The model itself is not run here: it is 426 MB and needs a phone's graphics chip. These tests are about everything
// around it: what it is shown, how its answer is read, what is kept of that answer, and what may leave the phone.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { GEMMA, toolsFor, procOf, parseCall } from '../me/gemma.js';
import { settle, understand } from '../me/assistant.js';
import { RPC } from './rpc-fixtures.js';

const root = new URL('../../', import.meta.url);
const read = f => readFileSync(new URL(f, root), 'utf8');
const procs = RPC.my_processes.items, [wo, req] = procs;
const choices = { location_key: [{ value: 'RBE', label: 'Riverbend Elementary' }, { value: 'LKM', label: 'Lakeview Middle' }], category: [{ value: 'HVAC', label: 'HVAC' }, { value: 'Plumbing', label: 'Plumbing' }] };

test('the model is shown the registered processes as functions, and nothing about a person', () => {
  const tools = toolsFor(procs, choices);
  assert.deepEqual(tools.map(t => t.function.name), ['facilities_request', 'procurement_requisition'], 'a name the model can say back');
  assert.equal(procOf(procs, 'facilities_request'), wo); assert.equal(procOf(procs, 'procurement_requisition'), req); assert.equal(procOf(procs, 'delete_everything'), null);
  const p = tools[0].function.parameters;
  assert.deepEqual(p.properties.location_key.enum, ['Riverbend Elementary', 'Lakeview Middle'], 'a choice lists the stack\'s own options');
  assert.equal(p.properties.priority.enum, undefined, 'and none when the options are not loaded');
  assert.equal(tools[1].function.parameters.properties.amount.type, 'number');
  assert.deepEqual(p.required, [], 'the model is never pushed to invent a fact');
  const many = toolsFor([wo], { location_key: Array.from({ length: 13 }, (_, i) => ({ value: 'c' + i, label: 'Campus ' + i })) });
  assert.equal(many[0].function.parameters.properties.location_key.enum, undefined, 'a long list is not sent; pick() matches the answer afterwards');
  const leave = toolsFor([{ key: 'people.leave', title: 'Request time off', say: ['time off'], facts: [{ key: 'starts', label: 'First day', ask: 'When?', kind: 'date' }, { key: 'leave_type', label: 'Kind', ask: 'What kind?', kind: 'choice' }] }]);
  assert.deepEqual(Object.keys(leave[0].function.parameters.properties), ['leave_type'], 'dates are worked out from the calendar, never asked of the model');
});

test('the model\'s answer is read from its own format, and anything else is no answer', () => {
  assert.deepEqual(parseCall('<start_function_call>call:get_current_temperature{location:<escape>London<escape>}<end_function_call><start_function_response>'),
    { name: 'get_current_temperature', args: { location: 'London' } }, 'the example on the model\'s own page');
  assert.deepEqual(parseCall('<start_function_call>call:procurement_requisition{title:<escape>Markers, red {12}<escape>,amount:120,vendor_key:<escape>Office Depot<escape>}<end_function_call>'),
    { name: 'procurement_requisition', args: { title: 'Markers, red {12}', amount: '120', vendor_key: 'Office Depot' } });
  assert.deepEqual(parseCall('<start_function_call>call:facilities_request{}<end_function_call>'), { name: 'facilities_request', args: {} });
  for (const t of ['', 'I am sorry, I cannot help with that.', '<start_function_call>call:facilities_request{room:<escape>20', 'call:facilities_request{}', null]) assert.equal(parseCall(t), null, String(t));
});

test('what the model says is kept only where it can be checked', () => {
  const said = 'It is freezing in room 204 at Riverbend';
  assert.deepEqual(settle(wo, { location_key: 'Riverbend Elementary', category: 'HVAC', room: 'room 204' }, said, choices), { location_key: 'RBE', category: 'HVAC', room: 'room 204' });
  assert.deepEqual(settle(wo, { location_key: 'Northside High', room: 'room 310', title: 'Replace the boiler', priority: 'Emergency' }, said, choices), {},
    'a campus the stack does not offer, a room the person did not say, a title and an option that was never loaded are all dropped');
  assert.deepEqual(settle(req, { amount: '120' }, 'I need to order $120 of markers'), { amount: '120' });
  assert.deepEqual(settle(req, { amount: '1200' }, 'I need to order $120 of markers'), {}, 'a number the person did not say is dropped');
  assert.deepEqual(settle(req, { amount: '1,250.50' }, 'about 1,250.50 dollars of paper'), { amount: '1250.5' });
  const leave = { facts: [{ key: 'starts', kind: 'date' }, { key: 'ends', kind: 'date' }] };
  assert.deepEqual(settle(leave, { starts: '2026-12-18', ends: '2026-12-19' }, 'off Friday'), {}, 'a date never comes from a model');
  assert.deepEqual(settle(wo, null, said, choices), {}); assert.deepEqual(settle(wo, { room: '' }, said, choices), {});
});

test('words go first, the model reads only what they could not place, and it only ever suggests', () => {
  const a = read('app/me/assistant.js');
  const tail = a.slice(a.indexOf('if (!flow && asksCount(t)'));
  assert.ok(tail.indexOf('understand(procs, t)') < tail.indexOf('model(procs, t)') && tail.indexOf('place.run(t)') < tail.indexOf('model(procs, t)'), 'the model is asked after the words and the places');
  assert.equal(understand(procs, 'the sink has a leak'), wo, 'and a sentence the words place never needs it');
  assert.match(a, /facts: \{ \.\.\.more, \.\.\.facts \}/, 'a fact the words found is never replaced by the model\'s');
  assert.match(a, /The model on this device filled in/, 'what the model filled in is named on the check card');
  assert.equal([...a.matchAll(/p_op: 'submit'/g)].length, 1, 'and it still takes the person pressing Send it');
  assert.match(a, /async function model\(list, t, choices\) \{\s*if \(gave \|\| !\(ready\(\) \|\| \(await canRun\(\) && await onPhone\(\)\)\) \|\| !\(await allowed\(\)\)\) return null;/,
    'it is asked only when it is already on the phone and the district\'s check allows it, every time');
});

test('the model is downloaded only on the person\'s own press, after they are told the size and the terms', () => {
  const a = read('app/me/assistant.js');
  assert.match(a, /out\.querySelector\('#asst-gemma-get'\)\?\.addEventListener\('click', get\)/);
  assert.equal([...a.matchAll(/loadModel\(/g)].length, 2, 'one place downloads (the press) and one starts a model already on the phone');
  const offer = a.slice(a.indexOf('async function offer()'), a.indexOf('async function get()'));
  assert.match(offer, /\$\{GEMMA\.megabytes\} MB/); assert.match(offer, /Wi-Fi/); assert.match(offer, /stays on this device/); assert.match(offer, /GEMMA\.terms/);
  assert.match(offer, /!\(await canRun\(\)\) \|\| await onPhone\(\) \|\| !\(await allowed\('download'\)\)/, 'offered only where it can run, is not there yet, and the district allows it');
  assert.equal(GEMMA.megabytes, 475); assert.equal(GEMMA.terms, 'https://ai.google.dev/gemma/terms');
  assert.equal(GEMMA.repo, 'onnx-community/functiongemma-270m-it-ONNX'); assert.equal(GEMMA.build, 'q4f16');
});

test('what a person says never leaves the phone', () => {
  const g = read('app/me/gemma.js');
  assert.deepEqual([...g.matchAll(/\brpc\(\s*'([a-z_0-9]+)'/g)].map(m => m[1]), ['ai_check'], 'the only thing it asks the server is whether AI may be used');
  assert.match(g, /rpc\('ai_check', \{ p_vendor: GEMMA\.vendor, p_model: GEMMA\.model, p_use_case: GEMMA\.use, p_action: action, p_data_categories: \[\] \}\)/, 'and that question carries the model and the kind of use, not the sentence');
  assert.doesNotMatch(g, /fetch\(|XMLHttpRequest|sendBeacon|WebSocket|localStorage|indexedDB/, 'it sends nothing itself and keeps nothing but the model\'s files');
  assert.doesNotMatch(g, /https?:\/\/(?!ai\.google\.dev\/gemma\/terms)/, 'the only address written here is the link to the model\'s terms');
  assert.match(g, /env\.allowLocalModels = false; env\.useWasmCache = false;/);
  assert.match(g, /env\.backends\.onnx\.wasm\.wasmPaths = \{ mjs: ORT \+ 'ort-wasm-simd-threaded\.asyncify\.mjs', wasm: ORT \+ 'ort-wasm-simd-threaded\.asyncify\.wasm' \}/, 'the runtime is this site\'s own copy, not the library\'s default CDN');
});

test('the browser policy opens only what the model needs', () => {
  const csp = JSON.parse(read('vercel.json')).headers.flatMap(h => h.headers).find(h => h.key === 'Content-Security-Policy').value;
  const part = k => csp.split(';').map(s => s.trim()).find(s => s.startsWith(k + ' ')).split(/\s+/).slice(1);
  assert.deepEqual(part('script-src'), ["'self'", "'wasm-unsafe-eval'", 'https://apis.google.com', 'https://accounts.google.com'], 'the runtime may be compiled; no script comes from a CDN and plain eval stays off');
  assert.ok(part('connect-src').includes('https://huggingface.co') && part('connect-src').includes('https://*.hf.co'), 'the model\'s files come from its published copy');
  assert.ok(!/unsafe-eval'(?<!wasm-unsafe-eval')|jsdelivr|unpkg|cdnjs/.test(csp));
});

test('the runtime in app/vendor is the published one, unchanged', () => {
  const table = read('app/vendor/README.md');
  for (const f of ['transformers-4.3.2.min.js', 'onnxruntime-web-1.31.0-dev.20260914/ort-wasm-simd-threaded.asyncify.mjs', 'onnxruntime-web-1.31.0-dev.20260914/ort-wasm-simd-threaded.asyncify.wasm']) {
    const sum = createHash('sha256').update(readFileSync(new URL('app/vendor/' + f, root))).digest('hex');
    assert.ok(table.includes('`' + f + '`') && table.includes('`' + sum + '`'), `${f} matches its row in app/vendor/README.md`);
  }
  const g = read('app/me/gemma.js');
  assert.match(g, /'\.\.\/vendor\/transformers-4\.3\.2\.min\.js'/); assert.match(g, /'\.\.\/vendor\/onnxruntime-web-1\.31\.0-dev\.20260914\/'/);
});
