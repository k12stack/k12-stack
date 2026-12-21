// node --test supabase/functions/wo-help/help.test.mjs
// The work order help chat with a pretend database and a pretend model. No model is called.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { ALLOWED, choose, conversation, request, help, system } from './help.js';

const DISTRICT = { allowed: true, has_key: true, provider: 'anthropic', model: 'claude-test', last4: 'D1s7' };
const INPUT = { id: 'WO-1', title: 'Chiller alarm', equipment: { name: 'RTU-3' } };
const fakeDb = ({ status = DISTRICT, gate = { allowed: true, org: 'org-1', input: INPUT }, key = { provider: 'anthropic', model: 'claude-test', key: 'district-secret' }, names = [] } = {}) => {
  const calls = [];
  const rpc = async (name, args) => { calls.push([name, args]); return name === 'ai_district_key_status' ? status : name === 'wo_help_input' ? gate : null; };
  const serviceRpc = async (name, args) => {
    calls.push(['service:' + name, args]);
    if (name === 'ai_names_in_text') { if (names === null) throw new Error('down'); return names.filter(n => args.p_text.toLowerCase().includes(n)); }
    return key;
  };
  return { rpc, serviceRpc, calls };
};
const model = (json, status = 200) => { const sent = []; const f = async (url, init) => { sent.push({ url, init, body: JSON.parse(init.body) }); return { ok: status < 300, status, json: async () => json }; }; f.sent = sent; return f; };
const ASK = { work_order: 'WO-1', messages: [{ role: 'user', text: 'The compressor hums but will not start.' }] };

test('only OpenAI and Anthropic, at their own addresses', () => {
  assert.deepEqual(Object.values(ALLOWED), ['https://api.anthropic.com/v1/messages', 'https://api.openai.com/v1/chat/completions']);
});

test('the person\'s own key comes first, unless it points at another server', () => {
  assert.equal(choose({ key: 'k', provider: 'openai', model: 'gpt-x' }, DISTRICT).source, 'own');
  assert.equal(choose({ key: 'k', provider: 'openai', model: 'gpt-x', base_url: 'https://other.example/v1' }, DISTRICT).source, 'district');
  assert.equal(choose(null, DISTRICT).vendor, 'Anthropic');
  assert.equal(choose(null, { has_key: false }), null);
});

test('the chat is checked: plain text, a dozen turns at most, ending with the technician, one photo', () => {
  assert.equal(conversation([], null), null);
  assert.equal(conversation([{ role: 'assistant', text: 'hi' }], null), null);
  const long = Array.from({ length: 30 }, (_, i) => ({ role: i % 2 ? 'assistant' : 'user', text: 'x'.repeat(5000) }));
  long.push({ role: 'user', text: 'last' });
  const c = conversation(long, null);
  assert.ok(c.turns.length <= 12 && c.turns[0].role === 'user' && c.turns.every(t => t.text.length <= 2000));
  assert.equal(conversation(ASK.messages, 'data:text/html;base64,AAAA'), null, 'only a JPEG or PNG photo');
  assert.equal(conversation(ASK.messages, 'data:image/jpeg;base64,/9j/AAAA').photo.mime, 'image/jpeg');
});

test('the request has the photo with the last turn, in each provider\'s own shape', () => {
  const chat = conversation(ASK.messages, 'data:image/png;base64,iVBORw0K');
  const a = request('anthropic', 'claude-test', 'k', 'sys', chat);
  assert.equal(a.url, ALLOWED.anthropic);
  assert.equal(a.body.messages[0].content[0].source.media_type, 'image/png');
  const o = request('openai', 'gpt-x', 'k', 'sys', chat);
  assert.equal(o.url, ALLOWED.openai);
  assert.equal(o.body.messages[0].role, 'system');
  assert.match(o.body.messages[1].content[1].image_url.url, /^data:image\/png;base64,/);
});

test('with no key anywhere, it says how to set it up and asks nothing else', async () => {
  const db = fakeDb({ status: { allowed: true, has_key: false } });
  const { out } = await help(db.rpc, db.serviceRpc, null, ASK, model({}));
  assert.equal(out.set_up, true);
  assert.deepEqual(db.calls.map(c => c[0]), ['ai_district_key_status']);
});

test('a refusal from the database stops it before any key is read or model called', async () => {
  const db = fakeDb({ gate: { allowed: false, reason: 'District AI policy does not allow it.' } });
  const f = model({});
  const { status, out } = await help(db.rpc, db.serviceRpc, null, ASK, f);
  assert.equal(status, 403);
  assert.match(out.reason, /policy/);
  assert.ok(!db.calls.some(c => c[0].startsWith('service:')));
  assert.equal(f.sent.length, 0);
});

test('with the district\'s key: read for the person\'s district, sent only to the model, never back', async () => {
  const db = fakeDb();
  const f = model({ content: [{ type: 'text', text: '1. Check the contactor.' }] });
  const { status, out } = await help(db.rpc, db.serviceRpc, null, { ...ASK, language: 'es' }, f);
  assert.equal(status, 200);
  assert.equal(out.answer, '1. Check the contactor.');
  assert.deepEqual(db.calls.find(c => c[0] === 'service:wo_help_key')[1], { p_org: 'org-1' });
  assert.equal(f.sent[0].url, ALLOWED.anthropic);
  assert.equal(f.sent[0].init.headers['x-api-key'], 'district-secret');
  assert.match(f.sent[0].body.system, /Answer in Spanish/);
  assert.ok(!JSON.stringify(out).includes('district-secret'));
});

test('with the person\'s own key, the district\'s key is never read', async () => {
  const db = fakeDb();
  const f = model({ choices: [{ message: { content: 'Is the breaker on?' } }] });
  const { out } = await help(db.rpc, db.serviceRpc, { key: 'mine', provider: 'openai', model: 'gpt-own' }, ASK, f);
  assert.equal(out.own_key, true);
  assert.equal(db.calls.find(c => c[0] === 'wo_help_input')[1].p_personal, true);
  assert.ok(!db.calls.some(c => c[0] === 'service:wo_help_key'));
  assert.equal(f.sent[0].init.headers.Authorization, 'Bearer mine');
});

test('a key the model refuses says so plainly', async () => {
  const db = fakeDb();
  const { status, out } = await help(db.rpc, db.serviceRpc, null, ASK, model({}, 401));
  assert.equal(status, 502);
  assert.match(out.error, /key was not accepted/);
});

test('the model is told about safety and the work order', () => {
  const s = system(INPUT, 'en');
  assert.match(s, /lockout and tagout/);
  assert.match(s, /Chiller alarm/);
  assert.match(s, /Answer in English/);
});

test('personal details are taken out, and the work stays in', async () => {
  const { scrub } = await import('./pii.js');
  const cases = [
    ['Call Ms. Garcia at 281-555-0142 or jgarcia@district.example', ['Garcia', '555', 'jgarcia']],
    ['Student Juan Perez, ID 1234567, DOB 04/12/2014, lives at 1200 Oak Hollow Dr', ['Juan', 'Perez', '1234567', '2014', 'Oak Hollow']],
    ['SSN 123-45-6789 and card 4111 1111 1111 1111', ['6789', '4111']],
  ];
  for (const [text, gone] of cases) {
    const r = scrub(text);
    for (const g of gone) assert.ok(!r.text.includes(g), `${g} still in: ${r.text}`);
    assert.ok(r.count > 0);
  }
  const work = 'RTU-3 on the gym roof trips its breaker; Carrier 48TC model, room B-112, 208 volts, error E4 on WO-2274.';
  const w = scrub(work);
  assert.deepEqual([w.text, w.count], [work, 0]);
});

test('everything sent to the model has been through the filter, and there is one place that sends', async () => {
  const { rpc, serviceRpc } = fakeDb({ gate: { allowed: true, org: 'org-1', input: { id: 'WO-9', title: 'Leak in Mr. Lopez\'s room', detail: 'Reported by jane@school.example', equipment: { name: 'Sink' } } } });
  const send = model({ content: [{ type: 'text', text: 'Check the trap.' }] });
  const ask = { work_order: 'WO-9', messages: [{ role: 'user', text: 'Mrs. Chen at 832-555-0100 says it drips. Student Maria Lopez saw it.' }] };
  const r = await help(rpc, serviceRpc, null, ask, send);
  assert.equal(r.status, 200);
  const wire = JSON.stringify(send.sent[0].body);
  for (const g of ['Lopez', 'jane@', 'Chen', '555-0100', 'Maria']) assert.ok(!wire.includes(g), `${g} went out`);
  assert.ok(wire.includes('Sink') && wire.includes('drips'));
  assert.equal(r.out.filtered, 5);
  const { readFileSync } = await import('node:fs');
  const src = readFileSync(new URL('./help.js', import.meta.url), 'utf8');
  assert.equal(src.split('outboundFetch(').length - 1, 1, 'help.js sends from one place only, through the outbound gate');
});

test('another filter can be passed in, as the shared one will be', async () => {
  const { rpc, serviceRpc } = fakeDb();
  const send = model({ content: [{ type: 'text', text: 'ok' }] });
  const seen = [];
  const filter = (t) => { seen.push(t); return { text: t.replace(/compressor/g, '[x]'), count: 1 }; };
  await help(rpc, serviceRpc, null, ASK, send, filter);
  assert.ok(seen.includes('The compressor hums but will not start.') && seen.includes('Chiller alarm'));
  assert.ok(!JSON.stringify(send.sent[0].body).includes('compressor'));
});

test('the district\'s AI log gets how many of each kind were taken out, never the text', async () => {
  const calls = [];
  const { serviceRpc } = fakeDb();
  const rpc = async (name, args) => { calls.push([name, args]); return name === 'ai_district_key_status' ? DISTRICT : name === 'wo_help_input' ? { allowed: true, org: 'org-1', input: INPUT } : null; };
  const send = model({ content: [{ type: 'text', text: 'ok' }] });
  await help(rpc, serviceRpc, null, { work_order: 'WO-1', messages: [{ role: 'user', text: 'Ms. Garcia, 281-555-0142, badge ID 99881' }] }, send);
  const note = calls.find(c => c[0] === 'ai_outbound_note')[1];
  assert.deepEqual([note.p_feature, note.p_outcome, note.p_host, note.p_removed], ['wo-help', 'Removed', 'api.anthropic.com', { phone: 1, id_number: 1, name: 1 }]);
  assert.ok(!JSON.stringify(note).includes('Garcia'));
});

test('names of the district\'s own people are taken out, looked up for the district the database named', async () => {
  const db = fakeDb({ names: ['obiageli nwosu'] });
  const send = model({ content: [{ type: 'text', text: 'ok' }] });
  const r = await help(db.rpc, db.serviceRpc, null, { work_order: 'WO-1', messages: [{ role: 'user', text: 'obiageli nwosu reported the hum.' }] }, send);
  assert.equal(r.status, 200);
  assert.equal(send.sent[0].body.messages[0].content, '[name] reported the hum.');
  assert.equal(db.calls.find(c => c[0] === 'service:ai_names_in_text')[1].p_org, 'org-1');
});

test('if the name check can\'t run, nothing is sent', async () => {
  const db = fakeDb({ names: null });
  const send = model({ content: [{ type: 'text', text: 'ok' }] });
  const r = await help(db.rpc, db.serviceRpc, null, ASK, send);
  assert.equal(r.status, 503);
  assert.equal(send.sent.length, 0);
});
