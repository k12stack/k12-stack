// node --test supabase/functions/_shared/outbound.test.mjs
// The outbound gate (policy R3 and R7): where a call may go, and what is taken out before it does. Nothing is sent.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { PROVIDER_HOSTS, PROVIDER_HOST_SUFFIXES, destination, screen, scrub, screenDelivery, checkOutbound, outboundFetch, gated, OutboundRefused, isPrivateHost } from './outbound.js';

const here = dirname(fileURLToPath(import.meta.url));

test('the provider list in code is the same list the database checks saved addresses against (0231)', () => {
  const sql = readFileSync(join(here, '..', '..', 'migrations', '0231_ai_outbound_screen.sql'), 'utf8');
  const list = name => [...new RegExp(`function ${name}\\(\\)[\\s\\S]*?array\\[([^\\]]*)\\]`).exec(sql)[1].matchAll(/'([^']+)'/g)].map(m => m[1]);
  assert.deepEqual(list('_ai_provider_hosts'), PROVIDER_HOSTS);
  assert.deepEqual(list('_ai_provider_host_suffixes'), PROVIDER_HOST_SUFFIXES);
});

test('a model is reached only at a listed provider over https, or at the district\'s own declared server', () => {
  assert.equal(destination('https://api.anthropic.com/v1/messages').destination, 'external');
  assert.equal(destination('https://my-district.openai.azure.com/openai/v1/chat/completions').destination, 'external');
  for (const bad of ['http://api.openai.com/v1', 'https://api.openai.com:8443/v1', 'https://k:s@api.openai.com/v1', 'https://api.openai.com.evil.example/v1',
    'https://openai.azure.com/', 'https://models.example.test/v1', 'https://10.0.0.5/v1', 'not a url']) assert.equal(destination(bad).ok, false, bad);
  assert.equal(destination('http://10.0.0.5:11434/api/chat', 'http://10.0.0.5:11434').destination, 'internal');
  assert.equal(destination('http://10.0.0.6:11434/api/chat', 'http://10.0.0.5:11434').ok, false, 'only the declared server, not its neighbours');
  assert.equal(destination('https://api.openai.com/v1/chat', 'https://api.openai.com').destination, 'external', 'an AI company is never the district\'s own server');
  assert.ok(['localhost', '127.0.0.1', '169.254.169.254', '192.168.1.4', '172.20.0.1', '::1', 'ollama', 'nas.local'].every(isPrivateHost));
  assert.ok(!isPrivateHost('api.openai.com'));
});

test('to an outside server, personal contact and identity details are taken out, and the count is kept', () => {
  const s = screen({ destination: 'external', value: { system: 'Work order', user: ['Call 512-555-0142 or jo@example.org.',
    'SSN 123-45-6789, DOB: 04/12/2011, student ID S-448812, lives at 1402 Live Oak Ln.', 'Chiller on the roof of Building C is tripping.'] } });
  assert.equal(s.allowed, true);
  assert.deepEqual(s.value.user, ['Call [phone] or [email].', '[ID], [birth date], [ID], lives at [address]', 'Chiller on the roof of Building C is tripping.']);
  assert.deepEqual(s.removed, { email: 1, phone: 1, ssn: 1, birth_date: 1, id_number: 1, street_address: 1 });
});

test('only personal information is stopped: a work order with none goes as it is', () => {
  const v = 'RTU-3 compressor hums but will not start; breaker 14 trips after 10 seconds. Room 214, Lakeview MS.';
  const s = screen({ destination: 'external', value: v });
  assert.deepEqual([s.allowed, s.value, s.removed], [true, v, {}]);
});

test('a record the database says identifies a person is refused outright, but may go to the district\'s own server', () => {
  const s = screen({ destination: 'external', classes: ['student_record'], value: 'x' });
  assert.equal(s.allowed, false);
  assert.match(s.reason, /student records/);
  assert.equal(screen({ destination: 'internal', classes: ['student_record'], value: 'jo@example.org' }).value, 'jo@example.org');
});

test('a notification keeps addresses and phone numbers, but never an SSN, birth date or ID number', () => {
  const s = screenDelivery({ subject: 'Bus 14', body: 'Call the office at 512-555-0100. Student ID 448812. DOB 1/2/2012.' });
  assert.equal(s.value.body, 'Call the office at 512-555-0100. [ID]. [birth date].');
});

test('every outbound call names its purpose, and each purpose has its own limits', () => {
  const ok = screen({ destination: 'external', value: 'x' });
  const bad = screen({ destination: 'external', classes: ['medical'], value: 'x' });
  const refuses = (url, init, opts) => assert.throws(() => checkOutbound(url, init, opts), OutboundRefused, `${url} ${opts?.purpose}`);
  refuses('https://api.anthropic.com/v1/messages', {}, {});
  refuses('https://api.anthropic.com/v1/messages', {}, { purpose: 'nope' });
  refuses('https://api.anthropic.com/v1/messages', { method: 'POST' }, { purpose: 'ai' });
  refuses('https://api.anthropic.com/v1/messages', { method: 'POST' }, { purpose: 'ai', screened: bad });
  assert.equal(checkOutbound('https://api.anthropic.com/v1/messages', { method: 'POST' }, { purpose: 'ai', screened: ok }).destination, 'external');
  refuses('https://example.org/hook', { method: 'POST' }, { purpose: 'delivery', screened: ok });
  refuses('https://api.resend.com/emails', { method: 'POST' }, { purpose: 'delivery' });
  assert.ok(checkOutbound('https://api.resend.com/emails', { method: 'POST' }, { purpose: 'delivery', screened: ok }));
  assert.ok(checkOutbound('https://web.push.apple.com/abc', { method: 'POST' }, { purpose: 'delivery', screened: ok }));
  refuses('https://api.canva.com/rest/v1/designs', { method: 'POST', body: '{}' }, { purpose: 'service' });
  assert.ok(checkOutbound('https://api.canva.com/rest/v1/designs', { method: 'POST', body: '{}' }, { purpose: 'service', screened: ok }));
  refuses('http://sis.district.example/ims/oneroster', {}, { purpose: 'district_system' });
  refuses('https://169.254.169.254/latest/meta-data', {}, { purpose: 'credentials' });
  assert.ok(checkOutbound('http://10.2.0.9/ims/oneroster', {}, { purpose: 'district_system', allowPrivate: true }));
  assert.ok(checkOutbound('https://app.k12.example/app/samples/a.png', {}, { purpose: 'own_app', app: 'https://app.k12.example' }));
  refuses('https://evil.example/app/samples/a.png', {}, { purpose: 'own_app', app: 'https://app.k12.example' });
  refuses('https://app.k12.example/x', { method: 'POST' }, { purpose: 'own_app', app: 'https://app.k12.example' });
});

test('a refused call is never handed to fetch', async () => {
  let called = 0;
  const fetchFn = async () => { called++; return { ok: true }; };
  await assert.rejects(() => outboundFetch('https://models.example.test/v1', { method: 'POST' }, { purpose: 'ai', screened: screen({ destination: 'external', value: '' }), fetchFn }), OutboundRefused);
  await assert.rejects(() => gated({ purpose: 'district_system', fetchFn })('http://192.168.0.2/data'), OutboundRefused);
  assert.equal(called, 0);
  await gated({ purpose: 'district_system', fetchFn })('https://graph.microsoft.com/v1.0/organization');
  assert.equal(called, 1);
});

test('a plain name with a common first name is caught, with a second surname or particle', () => {
  const cases = [
    ['Maria Lopez called about Room 204', '[name] called about Room 204'],
    ['Ask Jamal W. about the hum', 'Ask [name] about the hum'],
    ['Juan De La Cruz and Ana Garcia Ruiz checked it', '[name] and [name] checked it'],
    ['Nguyen Van Thanh, Priya Patel-Shah', '[name], [name]'],
  ];
  for (const [t, want] of cases) assert.equal(scrub(t).text, want, t);
});

test('places, schools, brands and everyday capitalized words are not mistaken for names', () => {
  const kept = ['Travis High needs a new Carrier chiller', 'Lincoln Elementary gym and Austin Hall', 'Victoria Station boiler',
    'Jackson Middle School, Room 12', 'The Grant Report from Will Smith', 'Trane Voyager RTU-3 on the Dallas Avenue side',
    'Sofia Annex roof drain', 'Logan Field lights'];
  for (const t of kept) assert.equal(scrub(t).text, t, t);
});

test('names the database found for this district are taken out in any case or spacing, and the lookup failing stops the call', () => {
  const s = screen({ destination: 'external', value: 'OSEI-BONSU, KWAME and kwame   osei-bonsu, not Kwamena', names: ['kwame osei-bonsu', 'osei-bonsu kwame'] });
  assert.deepEqual([s.value, s.removed], ['[name] and [name], not Kwamena', { name: 2 }]);
  const off = screen({ destination: 'external', value: 'anything', names: null });
  assert.equal(off.allowed, false);
  assert.equal(screen({ destination: 'internal', value: 'Kwame Osei-Bonsu', names: null }).value, 'Kwame Osei-Bonsu');
  assert.equal(screenDelivery('Maria Lopez, your bus is late').value, 'Maria Lopez, your bus is late', 'a message to a family keeps the name');
});
