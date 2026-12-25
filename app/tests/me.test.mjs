// The App (app/me/) is only an interface (docs/design/app.md; work order 2026-12-10, phase 2).
// It may call only the server functions the demo already answers, read no table of record, and write nothing itself.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';

const root = new URL('../../', import.meta.url);
const files = readdirSync(new URL('app/me/', root)).filter(f => f.endsWith('.js'));
const src = files.map(f => readFileSync(new URL('app/me/' + f, root), 'utf8')).join('\n');

// Add a function here only when the demo answers it, in the same pull request that makes the App call it.
const MAY_CALL = new Set(['whoami', 'switch_hat', 'start_demo', 'end_demo', 'my_work', 'my_work_review', 'my_day', 'my_measures', 'my_measure', 'save_my_measures', 'goals_board', 'save_goal', 'save_measure_target', 'my_thanks', 'send_thanks', 'my_links', 'my_processes', 'process_step', 'my_app_areas', 'my_request_tracker',
  'save_push_subscription', 'remove_push_subscription', 'ai_check', 'check_sign_in']);

test('the App calls only the demo\'s own server functions', () => {
  const called = new Set([...src.matchAll(/\brpc\(\s*'([a-z_0-9]+)'/g)].map(m => m[1]));
  for (const fn of called) assert.ok(MAY_CALL.has(fn), `app/me calls ${fn}(), which is not on the list in app/tests/me.test.mjs`);
  assert.doesNotMatch(src, /\bsb\.rpc\(|\bact\(/, 'every call goes through rpc(), so this test sees it');
});

test('the App reads no table of record and writes nothing', () => {
  const keepSrc = readFileSync(new URL('app/demo-keep.js', root), 'utf8');
  const tables = new Set([...(src + keepSrc).matchAll(/\bsel\(\s*'([a-z_]+)'/g)].map(m => m[1]));
  assert.deepEqual([...tables], ['demo_personas'], 'the only table it reads is the demo district\'s list of people to try');
  // caches.delete is the browser's own storage on the phone: taking the downloaded model off the device (gemma.js)
  assert.doesNotMatch(src, /\.from\(|\.insert\(|\.update\(|(?<!\bcaches)\.delete\(|\.upsert\(/, 'no direct table access');
  assert.doesNotMatch(src, /localStorage/, 'a person\'s choices are kept in Core, not only in the browser');
  // The demo's last list is the one thing the browser keeps, and only for the made-up district (app/tests/demo-keep.test.mjs)
});

test('the App saves a person\'s own display choice, and a leader\'s goals and targets, and nothing else', () => {
  const writes = [...src.matchAll(/\brpc\(\s*'([a-z_0-9]+)'/g)].map(m => m[1]).filter(f => !/^(whoami|my_|start_demo|end_demo|switch_hat)/.test(f));
  // save_goal and save_measure_target keep the district's goals and targets (Core 0380): the server lets only the
  // department's Director, its chief or the superintendent save one. goals_board reads them. None holds a person's number.
  // send_thanks sends a leader's own written thank-you to someone who reports to them (Core 0384).
  // save_my_measures keeps the person's display choice. process_step is the assistant's walk-through: it reads, and on
  // the person's own yes it runs the stack's existing function with that function's own checks (Core 0211).
  // save_push_subscription and remove_push_subscription turn this device's notifications on and off (Core 0222): the
  // person's own delivery choice, like the channels they pick on the bell.
  // ai_check (Core 0072) asks whether the district allows the model on this device. It saves nothing the person chose:
  // the district's server logs that the question was asked and what it answered (app/tests/gemma.test.mjs).
  // check_sign_in reads the district's sign-in rules, and why a staff access that ended or is paused opens nothing (0350).
  assert.deepEqual([...new Set(writes)].sort(), ['ai_check', 'check_sign_in', 'goals_board', 'process_step', 'remove_push_subscription', 'save_goal', 'save_measure_target', 'save_my_measures', 'save_push_subscription', 'send_thanks']);
});

test('the assistant sends nothing without the person pressing send', () => {
  const a = readFileSync(new URL('app/me/assistant.js', root), 'utf8');
  const submits = [...a.matchAll(/p_op: 'submit'/g)].length;
  assert.equal(submits, 1, 'one place submits');
  assert.match(a, /async function send\(\) \{\s*if \(!flow\?\.ready\) return;/, 'and only for a draft whose checks did not stop');
});

test('the microphone is for the demo district only, and nothing heard is kept', () => {
  const v = JSON.parse(readFileSync(new URL('vercel.json', root), 'utf8'));
  const pp = v.headers.flatMap(h => h.headers).find(h => h.key === 'Permissions-Policy').value;
  assert.match(pp, /microphone=\(self\)/, 'the App itself may use the microphone');
  assert.match(pp, /camera=\(\)/, 'and nothing else was opened with it');
  const me = readFileSync(new URL('app/me/me.js', root), 'utf8'), a = readFileSync(new URL('app/me/assistant.js', root), 'utf8'), voice = readFileSync(new URL('app/me/voice.js', root), 'utf8');
  assert.match(me, /voice: !state\.me\.signed_in/, 'a signed-in district gets no microphone until transcription runs on its own server (decision D3)');
  assert.match(a, /const mic = !!ctx\.voice && canListen\(\)/);
  assert.doesNotMatch(a, /I do not send on a spoken yes/, 'a spoken yes sends, as Siri does (owner decision, 2026-12-13)');
  assert.match(a, /!flow\.ready \? show\(t, 'It cannot be sent as it is/, 'and a request a check has stopped is not sent on any yes');
  assert.match(a, /\\b\(no\|not\|don'\?t\|change[^\n]*Nothing was sent[^\n]*: send\(\);/, 'nor is a yes with a second thought in it');
  assert.doesNotMatch(voice, /MediaRecorder|getUserMedia|fetch\(|rpc\(/, 'no recording, and what is heard goes nowhere but the text field');
  assert.match(voice, /localService/, 'replies are spoken only with a voice on the device');
});

test('the phone is told the stack and the ask, and the device keeps nothing', () => {
  const sw = readFileSync(new URL('app/me/sw.js', root), 'utf8'), push = readFileSync(new URL('app/me/push.js', root), 'utf8');
  assert.doesNotMatch(sw, /caches\.|addEventListener\('fetch'|indexedDB|importScripts/, 'the service worker stores no page and no answer, and loads no other code');
  assert.match(sw, /openWindow\('\/me'\)/); assert.doesNotMatch(sw, /openWindow\((?!'\/me'\))/, 'a tap opens the App itself, never an address carried in the message');
  assert.deepEqual([...push.matchAll(/fetch\(`([^`]+)`/g)].map(m => m[1]), ['${cfg().supabaseUrl}/functions/v1/push-send'], 'the only address it asks is the district\'s own sender, for the public key');
  const m = JSON.parse(readFileSync(new URL('app/me/manifest.webmanifest', root), 'utf8'));
  assert.equal(m.start_url, '/me'); assert.equal(m.display, 'standalone'); assert.ok(m.icons.some(i => i.sizes === '512x512'));
  const v = JSON.parse(readFileSync(new URL('vercel.json', root), 'utf8'));
  assert.ok(v.rewrites.some(r => r.source === '/me-sw.js' && r.destination === '/app/me/sw.js'), 'the worker is served from the root so it can cover /me');
  const mig = readFileSync(new URL('supabase/migrations/0222_push_notifications.sql', root), 'utf8');
  assert.match(mig, /insert into push_outbox \(subscription, topic, title, body, next_try_at\)\s+select s\.id, p_topic, w ->> 'title', w ->> 'body'/, 'what is queued for a phone is the stack and the topic\'s label, not the filled-in words');
});

test('a to-do cannot be closed from the App', () => {
  assert.doesNotMatch(src, /type="checkbox"|complete_assignment|approve_|deny_/, 'no tick box and no decision: the stack\'s own screen does the work');
});

test('the App is served at /me and is published with the demo', () => {
  const v = JSON.parse(readFileSync(new URL('vercel.json', root), 'utf8'));
  assert.ok(v.rewrites.some(r => r.source === '/me' && r.destination === '/app/me/index.html'));
  const html = readFileSync(new URL('app/me/index.html', root), 'utf8');
  assert.doesNotMatch(html, /<script(?![^>]*\bsrc=)/, 'no inline script (the content policy forbids it)');
});

test('choosing a role lands on the App, and choosing another stays one tap away', () => {
  const front = readFileSync(new URL('app/front.js', root), 'utf8');
  const app = readFileSync(new URL('app/app.js', root), 'utf8'), me = readFileSync(new URL('app/me/me.js', root), 'utf8');
  // Role home work order, Part B item 4. Someone who arrives at the bare address already signed in as a person (their
  // own staff account, or a demo person they chose earlier) gets their to-dos and their employee file, not the list of
  // stacks. Only on the first boot after the page loads and only with nothing after the #: the list of roles (#/), a stack's
  // own address and every move inside the demo still open what they name. The System Architect (level 6) sets up Core
  // and has no to-dos, so stays on the launcher. (The words are here and not in app.js: the first load has a size limit.)
  assert.match(app, /const first = door; door = false;/, 'arrival is the first boot after the page loads, and only that one');
  assert.match(app, /if \(first && !location\.hash && state\.me\.person\?\.level < 6\) \{ location\.replace\('\/me'\); return; \}/);
  assert.equal([...app.matchAll(/location\.(?:replace\(|href = )'\/me'/g)].length, 2, 'the two ways to the App: back from a provider sign-in, and arriving signed in');
  // The App's wordmark opens the launcher by its own address (#/), which never sends anyone back to the App.
  assert.doesNotMatch(me, /href="\/"/, 'no link from the App to the bare address: that would bounce straight back');
  assert.equal([...me.matchAll(/class="logo" href="\/#\/"/g)].length, 3, 'signed in, choosing a person, and the page that says it could not open');
  // The demo opens on its people (owner, 2026-12-22): app/front.js signs in as the role chosen and opens the App.
  assert.match(front, /if \(p\.person && p\.stack !== 'core'\) location\.href = '\/me'; else go\(p\.stack\);/, 'a role opens on its own to-dos');
  assert.match(readFileSync(new URL('app/district.js', root), 'utf8'), /href="\/me">Your to-dos</, 'and a district\'s own launcher links to the App');
});

test('the sign-in screen carries the Orbit, on black, and it stops for people who ask for less motion', () => {
  const me = readFileSync(new URL('app/me/me.js', root), 'utf8'), css = readFileSync(new URL('app/me/me.css', root), 'utf8');
  assert.match(me, /<main class="me-signin" data-theme="dark">/, 'the dark tokens, whichever theme the person uses (true black, docs/design/app.md)');
  assert.match(me, /<div class="me-orbit" aria-hidden="true"><i><\/i><i><\/i><i><\/i><i><\/i><b><\/b><\/div>/, 'a core with four rings, and a screen reader skips it');
  assert.match(css, /@media \(prefers-reduced-motion: reduce\) \{ \.me-orbit i, \.me-orbit b \{ animation: none; \} \}/);
  assert.equal([...css.matchAll(/animation:(?! none)/g)].length, 2, 'the rings and the core are the only things in the App that move');
  assert.doesNotMatch(css, /#[0-9a-fA-F]{3,6}\b/, 'the App\'s stylesheet sets no color of its own, the Orbit included');
});

// Thomas, Dec 22: "If you have visited before and it retains your login, you need a way to change user in the settings
// so you can check them all out." Settings is on the App and on every stack's screens, and only the demo has Change user.
test('Settings has Change user in the demo, and never for a district\'s own account', async () => {
  const { isDemo, demoLine } = await import('../settings.js');
  assert.equal(isDemo({ persona: 'campus_teacher', signed_in: false }), true);
  for (const me of [null, {}, { signed_in: true, email: 'a@example.org' }, { signed_in: true, persona: 'campus_teacher' }]) {
    assert.equal(isDemo(me), false); assert.equal(demoLine(me, 'Teacher'), '');
  }
  assert.match(demoLine({ persona: 'campus_teacher' }, 'Teacher <b>'), /Teacher &lt;b&gt;<\/b>\. <a href="\/#\/">Change user<\/a>/);
  const settings = readFileSync(new URL('app/settings.js', root), 'utf8');
  assert.match(settings, /demo \? `<p><button type="button" class="primary" id="changeuser">/);
  assert.match(settings, /location\.href = '\/#\/'/, 'the list of people by its own address, which never sends a returning visitor to the App');
  for (const f of ['app/app.js', 'app/me/me.js']) { const src = readFileSync(new URL(f, root), 'utf8'); assert.ok(src.includes('${settingsBtn}') && src.includes('.openSettings({'), f); }
  // Leaving the demo from a stack ends the demo login only: signing out would end the visitor's session for no reason
  assert.match(readFileSync(new URL('app/app.js', root), 'utf8'), /signOut: demo \? leaveDemo : signOut/);
});
