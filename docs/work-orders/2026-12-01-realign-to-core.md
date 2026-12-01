# K12 Stack: Realign to Core — Work Order

> **For agentic workers:** work this file top to bottom, one task at a time. Each task is one pull request. Steps use checkbox (`- [ ]`) syntax. Read `CLAUDE.md` in `k12stack/k12-stack` and `README.md` in `k12stack/design-system` first; they outrank this file wherever they are stricter. Stop and ask the owner at every line marked **OWNER GATE**. Do not start a task that is not in this file.

**Goal:** One Core, one stack registry, and one contract every stack passes, so the website, the demo, the database and the docs can never disagree again and a district can turn on any set of stacks.

**Architecture:** A single data file, `stacks/manifest.js`, becomes the only place a stack is described. The demo app, the database catalog test, the website and the docs all read it or are checked against it. A contract test fails the build when a stack is missing its folder, tests, demo data, settings or smoke coverage.

**Tech stack:** Postgres 17 with row-level security (Supabase), plain ES modules with no build step (`app/`), Next.js 14 + Tailwind (`k12stack/WEB`), GitHub Actions, Vercel.

**Spec:** `CLAUDE.md` (project brief), `docs/security.md`, `docs/organizations.md`, `k12stack/design-system/README.md`. Reviewed state: 2026-12-01, `k12-stack@8e623d3`, `WEB@d36efd9`, `design-system@2eaca38`, Supabase project `agdgpcvfdscmdfodtlsn`.

Progress (2026-12-01): Tasks 0–16b done, and 18 in review (owner gate on CLAUDE.md). Waiting on the owner: Task 17 (reconnect GoDaddy), Task 4b (screenshots, in the backlog), applying migrations 0107–0109, and the decisions listed in docs/build-plan.md.

---

## What the review found (why this work order exists)

| # | Finding | Evidence |
|---|---|---|
| F1 | **Four copies of the stack list, all different.** | `app/stacks.js` (9 live), database `stack_catalog` (9 live), `WEB/lib/stacks.js` (6 live, old name "Finance and Business Office Stack", "Teaching Stack" and "Student Stack" shown as Planned), `docs/stack-map.md` (IT "Coming soon", three stacks missing). |
| F2 | **The website undersells and misnames the demo.** | Home says six stacks; `/stacks` meta says "Core and four Operations stacks"; Employee, Teaching and Learning and Student Records are live in the demo and absent or "Planned" on the site. `WEB` PR #24 (rename) is still open. This is also why the LMS "is not showing as live". |
| F3 | **Newer stacks skipped the stack structure.** | `stacks/` has folders for finance, procurement, facilities, rentals, capital, people only. Technology, Employee, Teaching and Learning and Student Records live only in `app/pages/` and numbered migrations. |
| F4 | **Test coverage is uneven.** | No SQL tests for Technology, hiring, Employee/substitutes or Student Records. Learning tests sit in `core/tests/`. `app/tests/smoke.mjs` never opens `#/student_records` and opens `#/technology` once. |
| F5 | **Every visitor downloads every stack.** | `app/app.js` statically imports all page files: about 700 KB of page code, including `it-network.js` (118 KB) and `money.js` (82 KB), before the launcher draws. |
| F6 | **The demo app does not use the design system's tokens.** | `app/styles.css` (51 KB) defines its own names (`--brand-soft`, `--ink-2`, `--mono`) with hex values; 24 hex colors inside page files (18 in `it-network.js`). The design system forbids hex in components and monospace. |
| F7 | **The website breaks the design system's motion rule.** | `HeroCanvas.js`, `Reveal.js`, `useScrollMotion.js`, `home/Scenes.js` animate on load and scroll; the design system says "No animation on page load or scroll." |
| F8 | **Security loose ends.** | Supabase advisor: RLS disabled on `ops.cleanup_runs` (critical); leaked-password protection off. All three deployed Edge Functions run with `verify_jwt=false`. `script-src` allows `'unsafe-inline'` and a CDN; `oauth-consent.html` loads an unpinned `@supabase/supabase-js@2`. Production still deploys from `main` with no gate (owner-deferred, decision 0002). |
| F9 | **Four Edge Functions are in the repo and not deployed.** | Repo: `canva`, `email-send`, `lti`, `mcp`, `net-collector`, `sms-send`, `wo-intake`. Deployed: `email-send`, `sms-send`, `net-collector`. Demo screens that call the other four cannot work live. |
| F10 | **Leftovers.** | 74 remote branches in `k12-stack` (2 open PRs), 24 in `WEB`; four retired Vercel projects (`pms`, `rro-web`, `wos`, `credential-compliance`); an inactive Supabase project "RRO Stack". |
| F11 | **Docs describe an older project.** | `README.md` and the "Build order" in `CLAUDE.md` stop at step 3; `stacks/README.md` lists six stacks; `docs/audits/2026-11-schema-drift.md` is resolved (production was rebuilt from `0001`–`0102` on 2026-12-01) but still reads as open. |
| F12 | **GoDaddy was not reviewed.** | The connector refused for missing permissions. Task 17 lists what to check once the owner reconnects it. |

What is in good shape and must not be reworked: the Core services, the organization wall (`org_wall`, every public table has RLS), the hash-chained audit log, the legal baseline and settings registry (`legal_rules`, `legal_setting_defs`, `settings` with owner, type and limits), the event bus, and CI (green on `main`). This work order changes how stacks are *registered and checked*, not how they work.

## Global constraints

- Synthetic data only. Never load real staff or student data into the cloud project.
- Every database change is a new numbered file in `supabase/migrations/`, next free number, ending with `select _hand_functions_to_app();`. Never edit an applied migration. Demo data goes in `supabase/seed/`, never a migration.
- Never apply anything to Supabase project `agdgpcvfdscmdfodtlsn` yourself. The owner runs **Actions › Apply migrations**.
- Do not change the authority model, the cross-district allowlist, or a stack's `app_id` / module id (`campus`, `business_office` and `people` keep their names).
- Never invent a statute, citation, retention period or threshold. Unknown means the literal text `UNVERIFIED — LEGAL REVIEW REQUIRED`.
- Design system: semantic tokens only, Public Sans only, no all caps, no gradients, one primary button per view, Lucide 18px. Name stacks by the work, never by a job title.
- Never assert in code or a test which office owns a stack.
- One task, one branch, one pull request. Branch name `wo/<task-number>-<slug>`. Commit trailer per repo convention. `npm test` and `npm run test:app` pass before every PR in `k12-stack`; `npm run lint && npm run build` in `WEB`.
- No new features, screens, stacks or dependencies. If you find something worth building, add one line to `docs/backlog.md` and keep going.

## Review focus

These are the failures no existing test would catch. Each has a test in the task named.

1. A district turns on one stack only and its Overview errors because it reads another stack's table (Task 6).
2. A stack is marked live in the manifest and the website shows it, but its demo seed was never loaded, so the demo opens empty (Task 5).
3. The demo deploys a renamed stack and the website keeps the old name for weeks (Task 4).
4. A new function ships callable by signed-in browsers that was meant to be server-only (Task 12).
5. A page cites a law that is not in `legal_rules`, so a district cannot see or configure the rule behind it (Task 9).

---

## Phase 0 — Stop the drift

### Task 0: Land what is in flight, then freeze

**OWNER GATE.** Nothing else starts until this is done.

- [ ] Owner reviews and merges or closes `k12-stack` #73 (student records access) and #74 (BF-21 receipts and deposits), and `WEB` #24 (rename).
- [ ] Create `docs/backlog.md` in `k12-stack` with one heading per stack and these two carried items under Business and Finance: "BF-20 closing to fund balance", "remaining BF items from `docs/design/finance-ledger.md`".
- [ ] Add to `CLAUDE.md` under Conventions: "One work order at a time. Work not in the current work order goes in `docs/backlog.md` as one line, and is not built."
- [ ] Commit: `docs: backlog and one-work-order rule`.

---

## Phase 1 — One registry

### Task 1: `stacks/manifest.js`, the only description of a stack

**Files:**
- Create: `stacks/manifest.js`, `stacks/tests/manifest.test.mjs`
- Modify: `app/stacks.js` (becomes a thin re-export), `app/build-config.mjs`

**Interfaces — produces:**

```js
// stacks/manifest.js — data only, no imports, no functions
export default {
  version: 1,
  chiefs: [{ id, short, title }],            // suggested offices only; copy from app/stacks.js CHIEFS
  groups: [{ id, name }],                     // display order on the website
  core:   { id: 'core', name, tag, blurb, modules: [], menus: { default: [] }, demoRoles: [], tryThis },
  stacks: [{
    id,                 // app id, equals stack_catalog.app_id
    name, tag, blurb,
    group,              // one of groups[].id
    status,             // 'live' | 'coming_soon'
    sort,               // equals stack_catalog.sort
    defaultChief,       // equals stack_catalog.default_chief; a suggestion, never asserted
    inCatalog,          // false only for 'assistant'
    modules: [],        // marketing list
    menus: { default: [], /* variants: renter, employee, sub */ },
    menuNeeds: {},      // view -> capability or [capabilities]
    importKinds: [],
    folders: [],        // e.g. ['stacks/procurement', 'stacks/finance']
    dbModules: [],      // stacks.id values, e.g. ['procurement', 'finance']
    pages: [],          // e.g. ['app/pages/money.js']
    seeds: [],          // files in supabase/seed that give this stack demo data
    demoRoles: [],      // persona labels shown on the website
    tryThis,            // one sentence
  }],
};
```

Values: copy `name`, `tag`, `blurb`, `modules`, menus, `menuNeeds`, `importKinds` verbatim from the current `app/stacks.js`; `sort`, `status`, `defaultChief` from migration `stack_catalog` rows (work_orders 1, facility_rentals 2, projects 3, energy 4, transportation 5, business_office 10, hr 20, campus 25, learning 26, student_records 27, technology 30, governance 40, communications 50; assistant sort 60, `inCatalog: false`); `demoRoles` and `tryThis` from `WEB/lib/stacks.js` where present, else from `demo_personas` labels in `supabase/seed/`.

Groups, in order: `operations` "Operations" (work_orders, facility_rentals, projects, energy, transportation); `business` "Business and finance" (business_office); `people` "People" (hr, campus); `academics` "Teaching and students" (learning, student_records); `technology` "Technology" (technology, assistant); `governance` "Governance and communications" (governance, communications).

Folders: work_orders → `stacks/facilities`; facility_rentals → `stacks/rentals`; projects → `stacks/capital`; business_office → `stacks/procurement`, `stacks/finance`; hr → `stacks/people`; technology → `stacks/technology`; campus → `stacks/employee`; learning → `stacks/learning`; student_records → `stacks/student`. (The last four folders are created in Task 5.)

**Drop the stack numbers** (`no: '01'`…). They are out of order on the site and the design system says to number only a real sequence.

- [ ] **Step 1: failing test** `stacks/tests/manifest.test.mjs`: asserts every stack has every key above with the right type; ids are unique; `status` is one of the two values; every `group` exists; every `menuNeeds` key is a view in that stack's menus; no stack `name`, `tag` or `blurb` contains a chief title from `chiefs[].title` or `chiefs[].short`.
- [ ] **Step 2:** `node --test stacks/tests/manifest.test.mjs` → FAIL (module not found).
- [ ] **Step 3:** write `stacks/manifest.js`. Rewrite `app/stacks.js` to import it and export the same names it exports today (`CORE, CHIEFS, OPERATIONS, STACK_NAMES, ALIASES, defaultChiefOf, MENUS, MENU_NEEDS, IMPORT_KINDS`) derived from the manifest, with `live: status === 'live'`. Remove `no` and any place the app prints it.
- [ ] **Step 4:** in `app/build-config.mjs` add `stacks/manifest.js` to the copied files and also write `public/stacks/manifest.json` (the same object as JSON). Add to `vercel.json` headers for `/stacks/manifest.json`: `Access-Control-Allow-Origin: https://www.k12stack.org`, `Cache-Control: public, max-age=300`.
- [ ] **Step 5:** `npm run test:js && npm run test:app` → PASS, and the smoke snapshot is unchanged apart from removed numbers.
- [ ] **Step 6:** commit `core: one stack manifest`.

### Task 2: The database catalog must equal the manifest

**Files:** Create `scripts/manifest-catalog.mjs`, `core/tests/catalog_manifest.test.sql` (generated), modify `core/tests/run.sh` only if needed, `package.json`.

- [ ] **Step 1:** `scripts/manifest-catalog.mjs [--check]` writes `core/tests/catalog_manifest.test.sql`, which raises an exception unless `stack_catalog` (`app_id`, `name`, `status`, `sort`, `default_chief`) equals the manifest rows where `inCatalog` is true, in both directions. `--check` exits 1 if the committed file is stale.
- [ ] **Step 2:** add `node scripts/manifest-catalog.mjs --check` to `test:kb` in `package.json`.
- [ ] **Step 3:** `bash core/tests/run.sh core/tests/catalog_manifest.test.sql` → PASS. If it fails, the manifest is wrong, not the database: fix the manifest. If the database is wrong (a name the owner changed), write a migration and stop for an **OWNER GATE**.
- [ ] **Step 4:** commit `core: catalog equals manifest (test)`.

### Task 3: Generate the docs tables from the manifest

**Files:** Create `scripts/manifest-docs.mjs`; modify `docs/stack-map.md`, `stacks/README.md`, `README.md`.

- [ ] **Step 1:** the script replaces the text between `<!-- manifest:stacks -->` and `<!-- /manifest:stacks -->` with a table: Stack, Status, Folders, Database modules, Suggested office. `--check` exits 1 when stale. Add `--check` to `test:kb`.
- [ ] **Step 2:** put the markers around "Who owns what" in `docs/stack-map.md` and the status table in `stacks/README.md`; delete the hand-written rows. Change the `stack-map.md` heading to "Stacks and their suggested offices".
- [ ] **Step 3:** rewrite `README.md` "Try the demo" and "Status" paragraphs to say: nine live stacks on Core, listed by the generated table in `docs/stack-map.md`; demo at demo.k12stack.org.
- [ ] **Step 4:** commit `docs: stack tables generated from the manifest`.

---

## Phase 2 — The website always matches the demo

All of Phase 2 is in `k12stack/WEB`.

### Task 4: The website reads the manifest

**Files:**
- Create: `lib/manifest.snapshot.json`, `scripts/sync-manifest.mjs`, `.github/workflows/manifest.yml`
- Modify: `lib/stacks.js`, `lib/stackLayers.js`, `lib/site.js`, `app/stacks/page.js`, `app/page.js`, `app/about/page.js`, `app/layout.js`, `.github/workflows/ci.yml`

**Interfaces — consumes:** `https://demo.k12stack.org/stacks/manifest.json` (Task 1). **Produces:** `lib/stacks.js` exports `CORE`, `GROUPS`, `STACKS`, `liveStacks()`, `comingStacks()`, `demoLink(id)`, all derived from `lib/manifest.snapshot.json`. No stack name, blurb, status or count is typed anywhere else in the site.

- [ ] **Step 1:** `scripts/sync-manifest.mjs` fetches the manifest URL and writes `lib/manifest.snapshot.json` (sorted keys, 2-space). `--check` exits 1 with a diff when the committed snapshot differs.
- [ ] **Step 2:** `.github/workflows/manifest.yml`: on `schedule` (daily) and `workflow_dispatch`, run the sync; if the file changed, open a pull request titled "Sync stack list with the demo". In `ci.yml` add `node scripts/sync-manifest.mjs --check` as a step that **warns** on pull requests and **fails** on `main`.
- [ ] **Step 3:** rewrite `lib/stacks.js` to the exports above. Delete the hand-written `OPERATIONS`, the Layer 3 "Teaching Stack" / "Student Stack" entries, and `CHIEFS`/`chiefOf` (the site names no owner). `lib/stackLayers.js` becomes `liveStacks().map(...)`.
- [ ] **Step 4:** `app/stacks/page.js`: render Core, then one section per group in manifest order, live stacks before coming-soon inside a group; pill text "Live demo" or "Coming soon" from `status`; no numbers; remove the "Coming after Operations" layer.
- [ ] **Step 5:** replace every typed count and list. Home: "six stacks run today" → `${liveStacks().length} stacks run today`, and the stack sections map over `liveStacks()`. `/stacks` metadata description: remove "Core and four Operations stacks". `SITE.description` in `lib/site.js`: build the list from `liveStacks()` names. `app/about/page.js` line 152 ("K12 Stack mirrors the cabinet. Six chiefs report…"): replace with "Each stack is named for the work it does. Your district decides which office runs it." and remove chief titles from the paragraph around it.
- [ ] **Step 6:** in `lib/site.js` delete the `socials` object (it links to linkedin.com, facebook.com and instagram.com home pages) and any footer markup that renders it.
- [ ] **Step 7:** verify: `npm run lint && npm run build`; then `grep -rn "Finance and Business Office\|Six chiefs\|four Operations\|Teaching Stack\|Student Stack" app components lib` → no output.
- [ ] **Step 8:** commit `site: stack list comes from the demo's manifest`.

### Task 4b: Screenshots match the demo

- [ ] Recapture `public/screens/*.jpg` from demo.k12stack.org at 1440×900, light theme, one per live stack Overview plus `audit-log` and `requisitions`; add `employee.jpg`, `teaching-and-learning.jpg`, `student-records.jpg`, `information-technology.jpg`. Name files by stack id going forward (`<id>.jpg`) and have the home page look them up by id, skipping a stack with no file.
- [ ] Commit `site: screenshots from the current demo`.

---

## Phase 3 — Every stack passes the same contract

Back in `k12stack/k12-stack`.

### Task 5: The stack contract test

**Files:** Create `stacks/tests/contract.test.mjs`, `stacks/technology/README.md`, `stacks/employee/README.md`, `stacks/learning/README.md`, `stacks/student/README.md`; move `core/tests/learning*.test.sql` → `stacks/learning/tests/`; modify `app/tests/smoke.mjs`, `scripts/load-demo.sh` if needed.

The contract, for every manifest stack with `status: 'live'`:

1. every path in `folders` exists and holds `README.md` and a `tests/` folder (as built: the six older READMEs keep their own headings; the four new ones use Rules, Data, Events, Settings, Tests);
2. every path in `pages` exists, and the union of their default exports (plus Task 7 mounts) has a function for every view in `menus` except `Import` and `Settings`;
3. at least one `folders[i]/tests/*.test.sql` exists;
4. every file in `seeds` exists and is listed in `scripts/load-demo.sh`, and some seed file inserts a `demo_personas` row with `stack = '<id>'`;
5. `app/tests/smoke.mjs` contains `#/<id>`;
6. every `dbModules` id appears in an insert into `stacks` in some migration, and no `dbModules` id is claimed by two manifest stacks.

- [ ] **Step 1:** write the test with one `test()` per rule per stack so failures name the stack and the rule.
- [ ] **Step 2:** `node --test stacks/tests/contract.test.mjs` → FAIL for technology, campus, learning, student_records (rules 1 and 3) and student_records (rule 5).
- [ ] **Step 3:** create the four READMEs. Fill each section from the stack's migrations (technology `0024`–`0042`, `0060`; employee `0061`–`0066`, `0096`; learning `0076`–`0081`, `0097`; student `0073`, `0099`). Rules cite the law the migration cites, nothing more.
- [ ] **Step 4:** `git mv` the learning SQL tests. Run `bash core/tests/run.sh stacks/learning/tests/*.test.sql` → PASS.
- [ ] **Step 5:** add SQL tests, one file each, for the three stacks with none: `stacks/technology/tests/technology.test.sql`, `stacks/employee/tests/employee.test.sql`, `stacks/student/tests/student.test.sql`. Each asserts exactly three things, using the fixtures in `core/tests/seed.sql` and the stack's own server functions (find them with `grep -n "create or replace function" supabase/migrations/<range>`): (a) a clerk-level person calling the stack's main approval or decision function on their own record is refused and a refusal row lands in `audit_log`; (b) a person in a second organization reads zero rows from the stack's main table; (c) the stack's overview function returns without error for a director of that stack.
- [ ] **Step 6:** add a `#/student_records` walk to `smoke.mjs` (open Students, open Families) and one more `#/technology` view (Tickets).
- [ ] **Step 7:** `npm test && npm run test:app` → PASS. Commit `stacks: contract test, and the four stacks that failed it`.

### Task 6: Any set of stacks works alone

**Files:** Create `core/tests/stack_isolation.test.sql`.

- [ ] **Step 1: failing test.** For each live `stack_catalog.app_id`: create an organization through the same server function sign-up uses (`grep -n "org_stacks" supabase/migrations/0014_signup.sql supabase/migrations/0015_chiefs_and_stacks.sql`), enable Core plus that one stack only, act as its director, and call the stack's overview function. Assert no exception. Then enable all stacks and assert the same call still succeeds.
- [ ] **Step 2:** run it. For each failure, the fix is in the failing stack's function: read another stack's data only through an event or a Core `record`, or return an empty section when the other stack is off (`org_stacks` has no row). Never add a cross-stack table read.
- [ ] **Step 3:** list every fix in the PR description as "stack → what it reached into". Commit `stacks: each stack runs with only Core`.

### Task 7: Load a stack's screens only when it is opened

**Files:** Modify `app/app.js`, `stacks/manifest.js`; create `app/tests/isolation.test.mjs`.

Today `app.js` builds `PAGES` from static imports and mixes stacks by hand (`hrSubstitutesPage` and `integrationsPage` come from `campus.js`; `connectionsCore` from `connections.js`).

- [ ] **Step 1:** add to the manifest, per stack, `mounts: [{ view, from, export }]` for every screen a stack shows that lives in another stack's page file. Today's three: `hr` ← `Substitutes` from `app/pages/campus.js` `hrSubstitutesPage`; `core` ← `Integrations` from `app/pages/campus.js` `integrationsPage`; `core` ← `Connections` from `app/pages/connections.js` `connectionsCore`. Add `app/pages/hiring.js` to `hr.pages`, `app/pages/access.js` to `core.pages`, `app/pages/connections.js` to `learning.pages`, and the `it-*.js` files to `technology.pages`.
- [ ] **Step 2: failing test** `app/tests/isolation.test.mjs`: (a) `app/app.js` has no static `import … from './pages/` line; (b) no file in `app/pages/` imports another file in `app/pages/` unless both are in the same stack's `pages`.
- [ ] **Step 3:** replace the static imports with `async function pagesFor(stackId)`: `import()` each file in that stack's `pages`, merge default exports, add `mounts`, cache per stack. Call it where line 310 reads `PAGES[ctx.stack]`. Keep `careers.js` and `portal.js` loading only on their routes.
- [ ] **Step 4:** `npm run test:app` → PASS with the snapshot unchanged. Commit `app: stacks load on demand`.

---

## Phase 4 — Rules and settings as filters

### Task 8: A Settings screen in every stack

The registry already holds every district choice with an owner, type and limits (`settings.category`, `owner`, `value_type`, `min_value`, `max_value`, `options`). Only Core shows it.

**Files:** Modify `app/app.js` (shared page, same pattern as `importPage`), `stacks/manifest.js`, `app/tests/smoke.mjs`; possibly one migration.

- [ ] **Step 1:** add `settingsCategories: []` per stack to the manifest (the `settings.category` values that stack owns; get the list with `select distinct category from settings` on a local demo build) and append `'Settings'` to each live stack's default menu, before `'Import'`.
- [ ] **Step 2:** `settingsPage(ctx)` in `app/app.js` lists that stack's categories: label, description, current value, basis and citation, who may change it, limits. It edits through the existing server function Core › Settings uses; it adds no new write path. A person who may not change a setting sees it read-only with the owner's office named by its district title.
- [ ] **Step 3:** extend the manifest test: every `settings.category` in the seed belongs to exactly one stack's `settingsCategories` or to Core.
- [ ] **Step 4:** smoke: open Settings in `business_office`, assert the purchasing threshold row shows its citation. Commit `stacks: each stack shows its own settings`.

### Task 9: Every citation on screen traces to the legal baseline

**Files:** Create `scripts/rule-inventory.mjs`, `docs/audits/rule-coverage.md` (generated), `core/tests/rule_coverage.baseline.json`.

- [ ] **Step 1:** the script scans `app/` and `supabase/migrations/` for citations matching `TEC §?\s?\d`, `Tex\. Educ\. Code`, `Gov't Code`, `LGC`, `TAC`, `Tex\. Admin\. Code`, `FASRG`, `CFR`, `U\.S\.C`, `FERPA`, `HB \d+`, `SB \d+`; normalizes them; and compares with `legal_rules.citation` and `legal_sources` in `supabase/migrations/0068_legal_baseline_data.sql`. Output: `docs/audits/rule-coverage.md` with three tables: cited and in the baseline; cited and **not** in the baseline (file, line); in the baseline and enforced by no stack (`applicable_modules` names a live module but no migration reads the rule or its `setting_keys`).
- [ ] **Step 2:** write the current "not in the baseline" list to `core/tests/rule_coverage.baseline.json`. `--check` (added to `test:kb`) fails when a citation appears that is in neither the baseline nor that file. This stops new unregistered rules without forcing legal work now.
- [ ] **Step 3:** do **not** add rules to the legal baseline in this task. **OWNER GATE:** the owner reads `rule-coverage.md` and decides which gaps become baseline rules, by the knowledge base's `GOVERNANCE.md` procedure.
- [ ] **Step 4:** commit `legal: citation coverage report and guard`.

### Task 10: Every setting a function reads is in the registry

- [ ] **Step 1: failing test** `core/tests/settings_registry.test.sql`: collect every literal key passed to `setting_num(`, `setting_text(`, `legal_value(` (and any sibling reader; `grep -n "create or replace function setting" supabase/migrations`) from `pg_proc.prosrc`; assert each exists in the demo organization's `settings` or in `legal_setting_defs`, with a non-null `owner` and `value_type`.
- [ ] **Step 2:** for each missing key add the registry row in a new migration, with the value the function already falls back to and `basis` set to the citation in the function's comment, or `UNVERIFIED — LEGAL REVIEW REQUIRED` if it has none. List them in the PR. **OWNER GATE** before merge.
- [ ] **Step 3:** commit `core: every setting read is a registered setting`.

---

## Phase 5 — Security

### Task 11: Close the Supabase advisor findings

- [ ] **Step 1:** migration: `alter table ops.cleanup_runs enable row level security;` with no policy (the table is written by the weekly cleanup job and read by nobody in a browser; confirm with `grep -rn "cleanup_runs" app supabase`). Revoke all on schema `ops` from `anon`, `authenticated`. **OWNER GATE** to apply.
- [ ] **Step 2:** add to `core/tests/orgs.test.sql`: no table in any non-system schema has `relrowsecurity = false`.
- [ ] **Step 3:** **OWNER, in the dashboard:** Authentication › turn on leaked-password protection (it may need a paid plan; if so, record that in `docs/security.md` as an accepted gap until the plan changes).
- [ ] **Step 4:** commit `security: RLS on ops.cleanup_runs; no table without RLS (test)`.

### Task 12: Pin what a browser may call

`0083` closed internal functions. 473 `SECURITY DEFINER` functions are still callable by `authenticated` and 7 by `anon` (`current_org`, `public_districts`, `public_job`, `public_jobs`, `public_reference_form`, `public_submit_reference`, `public_bond_dashboard`). That is the API, but nothing pins it.

- [ ] **Step 1:** `scripts/api-surface.mjs` builds a local database from the migrations and writes `core/tests/api_surface.json`: every public function executable by `anon` and by `authenticated`. `--check` fails on any difference.
- [ ] **Step 2:** a JS test asserts every function the app calls (`rpc('name'` in `app/` and `stacks/*/index.js`) is in the `authenticated` list, and reports functions in the list the app never calls to `docs/audits/api-unused.md`.
- [ ] **Step 3:** **OWNER GATE:** the owner reviews `api-unused.md`; a follow-up migration revokes the ones confirmed unused. Check whether `anon` needs `current_org`; if nothing signed-out calls it, revoke it.
- [ ] **Step 4:** commit `security: the callable API is a reviewed list`.

### Task 13: Edge Functions

- [ ] **Step 1:** for each of the seven functions add a section to `docs/security.md`: who may call it, how it proves that (the header or token it checks), why `verify_jwt` is on or off. For the three deployed with `verify_jwt=false` (`email-send`, `sms-send`, `net-collector`), add a unit test beside each that a request without the expected secret gets 401 and does nothing.
- [ ] **Step 2:** add `supabase/config.toml` declaring `verify_jwt` per function so the setting is in the repo, not only in the dashboard.
- [ ] **Step 3:** **OWNER GATE:** for `canva`, `lti`, `mcp`, `wo-intake` choose per function: deploy with its secrets, or leave undeployed. For each left undeployed, the screen that calls it must say "Not connected in this demo" instead of failing; add that state and a smoke assertion.
- [ ] **Step 4:** commit `security: Edge Function access documented, tested and in config`.

### Task 14: Tighten the browser policy

- [ ] **Step 1:** vendor the three CDN libraries into `app/vendor/` at the versions already pinned (`@supabase/supabase-js@2.45.4`, `xlsx@0.18.5`, `@azure/msal-browser@3.27.0`); point `app/ui.js`, `app/app.js`, `app/cloud.js` and `app/oauth-consent.html` (currently unpinned `@2`) at them. Record version and SHA-256 of each file in `app/vendor/README.md`.
- [ ] **Step 2:** move the inline theme script in `app/index.html` to `app/theme.js` (loaded without `defer`, before the stylesheet).
- [ ] **Step 3:** in `vercel.json` remove `https://cdn.jsdelivr.net` from `script-src` and `connect-src`, and remove `'unsafe-inline'` from `script-src`. Add `Strict-Transport-Security: max-age=63072000; includeSubDomains`.
- [ ] **Step 4:** verify on the Vercel preview: launcher, a stack, Excel import, Microsoft sign-in button and the Google picker all work with no CSP error in the console. Commit `security: self-hosted libraries, no inline script`.

### Task 15: Owner-only infrastructure decisions

**OWNER GATE — the worker prepares, the owner acts.**

- [ ] Worker: write `docs/audits/2026-12-cleanup-list.md` listing (a) every remote branch in both repos whose pull request is merged or closed (`gh api repos/k12stack/<repo>/pulls?state=closed&per_page=100`), (b) branches with no pull request, with last commit date.
- [ ] Owner: delete the merged branches; decide the rest. Turn on "Automatically delete head branches" in both repos.
- [ ] Owner: delete or keep Vercel projects `pms`, `rro-web`, `wos`, `credential-compliance` and Supabase project "RRO Stack" (inactive). Before deleting, confirm no domain points at them.
- [ ] Owner: decision 0002 (production follows `release`, not `main`) is still deferred. Every merge to `main` ships to demo.k12stack.org immediately. Recommended before the demo goes to TASBO.
- [ ] Owner: `/ops` is public by choice (`OPS_PUBLIC`). Confirm that is still wanted.
- [ ] Worker: mark `docs/audits/2026-11-schema-drift.md` "Resolved 2026-12-01: production rebuilt from `0001`–`0102`", keeping the history.

---

## Phase 6 — Light and consistent

### Task 16: The demo uses the design system's tokens

**Files:** Modify `app/styles.css`, `app/pages/*.js`, `app/careers.js`, `app/portal.js`; create `app/tests/design.test.mjs`.

- [ ] **Step 1: failing test:** (a) no `#rrggbb` in `app/pages/`, `app/*.js`; (b) in `app/styles.css` hex values appear only inside the `:root` and `[data-theme="dark"]` blocks; (c) no `text-transform: uppercase`, no `monospace`, no `gradient(` anywhere in `app/`; (d) every custom property in `design-system/tokens/tokens.css` (`--canvas --surface --surface-subtle --line --line-strong --ink --ink-secondary --ink-muted --brand --brand-hover --brand-subtle --on-brand --success --warning --danger`) is defined in `app/styles.css` with the same light and dark values.
- [ ] **Step 2:** rename the app's aliases to the design-system names (`--brand-soft`→`--brand-subtle`, `--brand-ink`→`--on-brand`, `--ink-2`→`--ink-secondary`, `--muted`→`--ink-muted`, `--ok`→`--success`, `--warn`→`--warning`, `--bad`→`--danger`); delete `--mono` and the `code` rule's font. Keep `--viz-1…5` for charts and add them to the design system in a `design-system` pull request with their contrast ratios.
- [ ] **Step 3:** replace the 24 hex values in page files with tokens. The network map's status colors use `--success`, `--warning`, `--danger`, `--ink-muted`, each paired with a word or icon.
- [ ] **Step 4:** check light and dark at 375, 768 and 1280 px on Core, Business and Finance, and the network map. Commit `design: the demo uses the shared tokens`.

### Task 16b: Size budget

- [ ] Add `app/tests/budget.test.mjs`: files loaded before a stack is opened (`index.html`, `styles.css`, `theme.js`, `app.js`, `ui.js`, `stacks.js`, `manifest.js`) total ≤ 150 KB uncompressed, excluding `app/vendor/`; no single file in `app/pages/` exceeds 90 KB.
- [ ] Split `app/pages/it-network.js` (118 KB) into `it-network.js` (list, alerts, UPS) and `it-network-map.js` (the map), loaded when the map view opens. No behavior change.
- [ ] In `WEB`: run `npx depcheck`; remove unused dependencies (check `recharts`). Commit in each repo.

### Task 16c: Motion on the website

**OWNER GATE.** The design system says no animation on load or scroll; the home page animates on both, and the ops dashboard is deliberately 3D. Choose one and record it in `design-system/README.md` › Motion:

- **A (recommended):** the rule stands for every product screen and the public site; `/ops` and the network map are named exceptions ("instrument displays"). Remove `Reveal.js`, `useScrollMotion.js` and the animated parts of `HeroCanvas.js` / `home/Scenes.js`; keep the static screens.
- **B:** amend the rule to allow scroll-linked motion on the marketing home page only, off under `prefers-reduced-motion`.

---

## Phase 7 — Domain and the plan going forward

### Task 17: GoDaddy (after the owner reconnects the connector with domain permissions)

- [ ] `k12stack.org`: auto-renew on, registrar lock on, privacy on, expiry more than 12 months out.
- [ ] DNS holds only: apex and `www` → Vercel `web`; `demo` and `app` → Vercel `k12-stack`; MX for the GoDaddy mailboxes; SPF including GoDaddy mail and Resend; Resend DKIM; a DMARC record at `p=quarantine` or stricter with a report address.
- [ ] No record points at a deleted Vercel project or any host the owner does not control (a dangling record lets someone else serve pages on the domain). Record the result in `docs/deploy.md`.

### Task 18: One build plan

**Files:** Modify `CLAUDE.md` (Structure and Build order sections only), create `docs/build-plan.md`.

- [ ] Replace "Build order" in `CLAUDE.md` with: "The build plan is `docs/build-plan.md`. The stack list is `stacks/manifest.js`. A stack is done when `stacks/tests/contract.test.mjs` passes for it."
- [ ] Update "Structure" to describe `stacks/manifest.js`, on-demand page loading, and that stack tests live in `stacks/<folder>/tests/`.
- [ ] `docs/build-plan.md`, in this order: (1) this work order; (2) finish Business and Finance from `docs/design/finance-ledger.md`, one BF item per pull request; (3) review each live stack as its intended customer; (4) coming-soon stacks, one at a time, each starting from "Adding a stack" below.
- [ ] Add "Adding a stack" to `stacks/README.md`: manifest entry with `status: 'coming_soon'` → catalog migration → folder with README → migrations calling `_org_table`, `_legal_hold_guard_on`, `_hand_functions_to_app` → events in `docs/stack-map.md` → settings in the registry with `settingsCategories` → import kinds → seed file and personas → page file → SQL tests and a smoke walk → flip to `live` in manifest and migration together → the website follows by itself.
- [ ] **OWNER GATE** on the `CLAUDE.md` diff. Commit `docs: one build plan`.

---

## Done means

- `npm test && npm run test:app` green in `k12-stack`, including manifest, catalog, contract, isolation, settings-registry, rule-coverage, API-surface, design and budget tests.
- `npm run lint && npm run build` and `node scripts/sync-manifest.mjs --check` green in `WEB`.
- www.k12stack.org/stacks and demo.k12stack.org show the same stacks, names and statuses, and changing `stacks/manifest.js` changes both within a day with no hand edit.
- Supabase security advisor shows no RLS finding.
- Every OWNER GATE above has a recorded decision in `docs/decisions/`.
