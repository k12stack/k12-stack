// Website and phone in step (Thomas, Dec 19: "I never want anything to be available on the web and not the app. I
// need them both to be in sync always." Then: "Native only", and "Anything extremely sensitive like sending money out
// stays on the site", and "Once it hits business and finance it's got to be on the site").
//
// Every screen on a stack's website menu (stacks/manifest.js) must be one of:
//   1. on the phone, registered with _register_app_screen in a migration, with its view in AreaScreenView;
//   2. on the phone already, through one of the app's own screens (NATIVE below, with the route that opens it);
//   3. kept on the website on purpose (WEB_ONLY below, each with its reason, as Thomas confirmed it); or
//   4. not on the phone yet (NOT_YET below), the backlog being rebuilt stack by stack.
// A new website screen that is none of these fails the build. NOT_YET only shrinks: when a screen comes to the phone,
// take it off NOT_YET and lower BACKLOG_MOST to the new count. Never raise it.
import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
import manifest from '../../stacks/manifest.js';

const root = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const read = (p) => readFileSync(join(root, p), 'utf8');

// The app's own screens that do a website screen's work (route in ios/K12Stack/App/AppModel.swift).
const NATIVE = {
  'work_orders/Work orders': 'workOrders',
  'technology/Tickets': 'tickets',
  'technology/My work': 'tickets',
  'transportation/My bus': 'inspection',
  'elevate/My appraisal': 'myAppraisal',
  // Signatures are in the work list, not a screen of their own on every stack (0299), on the phone and on the website
  // alike. Thomas, Dec 22: "I want signatures to be imbedded in the workflow not separate and not repeated multiple
  // times on a page. If a signature is needed it shows up in the task list and you can sign with face ID." No stack's
  // website menu has Signatures now (the test below holds it there); the page a sender uses opens from the to-do list.
};

// Kept on the website on purpose. The phone shows where each one stands and who has it next.
const WEB_ONLY = {
  'business_office/Accounts payable': 'Business and Finance: invoice entry, coding, exceptions and approvals stay on the website, where the district keeps its tighter security for money.',
  'business_office/Payment runs': 'Sending money out: building, releasing and voiding a payment run stay on the website.',
  'business_office/Journal': 'Business and Finance: journal entries stay on the website.',
  'transportation/State reports': 'A state report is filed in the State\'s own system, so it stays on the website (Dec 16).',
};

// Not on the phone yet. Some already have their steps on the phone as to-dos (requisition approval, pay applications,
// plan reviews, federal evidence, trips, bus incidents, appraisal steps); the screen itself is still to come.
const NOT_YET = {
};
const BACKLOG_MOST = 0;

const menuScreens = () => manifest.stacks.flatMap((s) =>
  [...new Set(Object.values(s.menus || {}).flat())].map((screen) => `${s.id}/${screen}`));

// Registered, less any a later migration took off the phone (_unregister_app_screen, 0299), in migration order.
const registered = () => {
  const out = new Set();
  const dir = join(root, 'supabase', 'migrations');
  for (const f of readdirSync(dir).filter((n) => n.endsWith('.sql')).sort()) {
    for (const m of readFileSync(join(dir, f), 'utf8').matchAll(/_(un)?register_app_screen\('([^']+)',\s*'((?:[^']|'')+)'/g)) {
      const k = `${m[2]}/${m[3].replace(/''/g, "'")}`;
      if (m[1]) out.delete(k); else out.add(k);
    }
  }
  return out;
};

const notYet = () => Object.entries(NOT_YET).flatMap(([stack, screens]) => screens.map((s) => `${stack}/${s}`));

test('every website screen is on the phone, kept on the website on purpose, or on the backlog', () => {
  const reg = registered();
  const backlog = new Set(notYet());
  const missing = menuScreens().filter((k) => !reg.has(k) && !(k in NATIVE) && !(k in WEB_ONLY) && !backlog.has(k));
  assert.deepEqual(missing, [], 'A website screen has no phone screen and no reason it stays on the website');
});

test('a screen is in one place only, and every name is a real website screen', () => {
  // Core is not a stack, so it is not held to the rule above; four of its lists are on the phone (0375)
  const all = new Set([...menuScreens(), ...manifest.core.menus.default.map((v) => `core/${v}`)]);
  const reg = registered();
  const places = [...reg, ...Object.keys(NATIVE), ...Object.keys(WEB_ONLY), ...notYet()];
  const seen = new Map();
  for (const k of places) seen.set(k, (seen.get(k) || 0) + 1);
  assert.deepEqual([...seen].filter(([, n]) => n > 1).map(([k]) => k), [], 'A screen is listed twice: take it off NOT_YET when it comes to the phone');
  assert.deepEqual(places.filter((k) => !all.has(k)), [], 'A listed screen is not on any website menu');
});

test('the backlog only shrinks', () => {
  assert.ok(notYet().length <= BACKLOG_MOST, `NOT_YET has ${notYet().length} screens; it may have at most ${BACKLOG_MOST}`);
});

test('every screen registered for the phone has its view', () => {
  const views = read('ios/K12Stack/Views/PayrollViews.swift');
  for (const k of registered()) {
    const [stack, screen] = [k.slice(0, k.indexOf('/')), k.slice(k.indexOf('/') + 1)];
    // The screens every stack shares (Settings, Import, Signatures) have one view for all stacks: case (_, "Settings").
    assert.ok(views.includes(`case (${JSON.stringify(stack)}, ${JSON.stringify(screen)}):`) || views.includes(`case (_, ${JSON.stringify(screen)}):`),
      `${k} is registered but AreaScreenView has no view for it`);
  }
});

test('every route the NATIVE list names is a route of the app', () => {
  const model = read('ios/K12Stack/App/AppModel.swift');
  for (const [k, route] of Object.entries(NATIVE)) {
    assert.match(model, new RegExp(`^\\s*case ${route}\\b`, 'm'), `${k}: the app has no route ${route}`);
  }
});

// Every migration from a number on, in order: a list one migration makes, later ones add to
const laterMigrations = (from) => readdirSync(new URL('../../supabase/migrations/', import.meta.url)).filter((f) => f.endsWith('.sql') && f >= from).sort()
  .map((f) => [f, read(`supabase/migrations/${f}`)]);

test('signatures wait in the work list: no stack\'s menu has a Signatures screen, on the website or the phone', () => {
  assert.deepEqual(menuScreens().filter((k) => k.endsWith('/Signatures')), [], 'Signatures is back on a stack\'s website menu');
  assert.deepEqual([...registered()].filter((k) => k.endsWith('/Signatures')), [], 'Signatures is back in a stack\'s phone Stacks list');
  const me = read('app/me/me.js');
  assert.match(me, /href="\/#\/signatures">Documents you sent or signed<\/a>/, 'the to-do list links to the documents a person sent or signed');
  assert.match(read('app/app.js'), /want\.view === 'signatures' \? 'Signatures'/, 'and the signatures page still opens by its link');
});

test('every screen kept on the website says why', () => {
  for (const [k, why] of Object.entries(WEB_ONLY)) assert.ok(why.length > 20, `${k} needs its reason`);
});

test('the shared screens follow each stack\'s own settings, imports and menu rules', async () => {
  // 0278, and what later migrations add to its lists
  const sql = laterMigrations('0278').filter(([f, t]) => f.startsWith('0278') || /insert into app_stack_(settings|imports)/.test(t)).map(([, t]) => t).join('\n');
  const rules = (await import('../menu-rules.js')).default;
  const shared = ['Settings', 'Import', 'Signatures', 'Setup'];
  const q = (x) => `'${String(x).replace(/'/g, "''")}'`;
  for (const s of manifest.stacks) {
    for (const c of s.settingsCategories || []) assert.ok(sql.includes(`(${q(s.id)}, ${q(c)})`), `${s.id}: settings category ${c} is missing`);
    for (const k of s.importKinds || []) assert.ok(sql.includes(`(${q(s.id)}, ${q(k)})`), `${s.id}: import kind ${k} is missing`);
    for (const screen of (s.menus.default || []).filter((x) => shared.includes(x))) {
      const needs = [(rules[s.id]?.needs || {})[screen], (s.menuNeeds || {})[screen]].filter(Boolean).flat();
      assert.match(sql, new RegExp(`\\(${q(s.id)}, ${q(screen)}, '[^']+', array\\[${needs.map(q).join(', ').replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}\\]::text\\[\\]`),
        `${s.id}/${screen}: who sees it differs from the website's menu rule`);
    }
  }
  const cats = [...sql.matchAll(/^  \('([a-z_]+)', '([^']+)'\)[,;]$/gm)].map((m) => `${m[1]}/${m[2]}`);
  const known = new Set(manifest.stacks.flatMap((s) => [...(s.settingsCategories || []), ...(s.importKinds || [])].map((x) => `${s.id}/${x}`)));
  assert.deepEqual(cats.filter((k) => !known.has(k)), [], 'A category or import kind is listed that the stack no longer has');
});

test('who each phone screen is for follows the website menu (0281 and scripts/app-menu-screens.mjs)', async () => {
  const { menuScreens: rows } = await import('../../scripts/app-menu-screens.mjs');
  const got = {};
  for (const [, t] of laterMigrations('0281')) {
    for (const block of t.matchAll(/insert into app_menu_screens \(stack, screen, needs\) values\n([\s\S]*?);/g)) {
      for (const m of block[1].matchAll(/\('((?:[^']|'')+)', '((?:[^']|'')+)', array\[(.*?)\]::text\[\]\)/g)) {
        got[`${m[1]}/${m[2]}`.replace(/''/g, "'")] = [...m[3].matchAll(/'((?:[^']|'')+)'/g)].map((x) => x[1].replace(/''/g, "'"));
      }
    }
  }
  assert.deepEqual(got, Object.fromEntries(rows().map((r) => [`${r.stack}/${r.screen}`, r.needs])),
    'app_menu_screens no longer matches the website menus: run node scripts/app-menu-screens.mjs and add the changed rows in a new migration');
});

// Dec 23, 2026, the owner: "Why do I have two options to do the same thing on the same screen?"
test('Home offers scanning a document once', () => {
  const home = readFileSync(new URL('../../ios/K12Stack/Views/HomeView.swift', import.meta.url), 'utf8');
  assert.equal((home.match(/Scan a document/g) || []).length, 1);
});
