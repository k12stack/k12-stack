# K12 Stack: Wave 1, close the money and people loop — Work order

**For the model running this.** Work top to bottom. One task is one branch and one pull request. Read `CLAUDE.md`
first. Stop at every **OWNER GATE**. The owner's answers to G1–G7 are in `docs/decisions/0003-wave-1.md`.

**Goal.** Payroll runs from HR's records and posts to the ledger; every stack feeds one state reporting service; every
stack notifies through one service and the Communications Stack is live; staff sign in with Microsoft, ClassLink or
Clever; a district can keep its current ERP or SIS as the system of record.

**State of the repo when written.** `k12-stack` main, migrations through 0141. Already built, reuse and do not rebuild:
`email_outbox`, `sms_outbox`, Edge Functions `email-send` and `sms-send`; `integration_connectors`, `org_integrations`,
`sync_runs`, `connection_tokens`, `connection_oauth_states`; `oneroster_import(p_files, p_dry_run)`; `pay_stubs` (0062,
owned by the Employee Stack); HR's `pay_rates`, `pay_dates`, `work_calendars`, `timesheets`, `leave_ledger`,
`absences`; finance posting rules, `payment_numbers`, `void_payment`; `decide()` in `app/ui.js`;
`signInWith(provider)` in `app/app.js`.

Progress: 0.1, 0.2, 0.3 done. Phase A: ID-01, ID-02 done (0143; design note `docs/design/sign-in.md`). Phase B: CM-01 to CM-06 done (0146 to 0148, `docs/design/communications.md`); texts wait for C-01; the Communications Stack is live. Phase C: SR-01 done (0144); SR-02, SR-03 done (0145, `docs/design/state-reporting.md`); SR-04, SR-05 wait for R-01 (no collection loaded; the screen says so). Phase D: PY-01 to PY-11 built (0149, `docs/design/payroll.md`); taxes, TRS, orders, direct deposit and period files wait for P-01, P-03 to P-07 and V-19, and every run says Pause and confirm until then. Phase E: ID-03 to ID-06 built (0150, Edge Function `oneroster-pull`, `docs/design/rostering-sync.md`); ClassLink and Clever sign in as Supabase custom OIDC providers (no owner gate needed), vendors are the first synced domain. Z-01 done: `docs/work-orders/2026-12-03-wave-1-summary.md`, build plan updated. Open: SR-04, SR-05 (R-01). (2026-12-03)

## Rules

1. **Inherit.** The sections "Global constraints" and "Definition of done for every task" in
   `docs/work-orders/2026-12-01-business-and-finance.md` apply word for word. Read them once. The rules below only add
   to them or change a name.
2. **Names.** Branch `w1/<task-id>-<slug>`. Settings category is the module's own. Each pull request updates this
   file's progress line, the module README and `docs/design/<phase>.md`.
3. **Law and agency sources.** Only from the files under "Sources" below. Never the open web, never memory. This file
   is not a source.
4. **Vendor technical documents** (Supabase, Microsoft, ClassLink, Clever, Ed-Fi, 1EdTech). Official documentation
   only. Write the URL and the date read in the phase's design note. If the documentation and this file disagree, the
   documentation wins; say so in the pull request.
5. **No file.** When a card's source is missing, do exactly what its **No file** line says, put
   `UNVERIFIED — LEGAL REVIEW REQUIRED` in the code comment, on the screen and in the pull request, and add one
   backlog line.
6. **Sensitive numbers.** Never a full Social Security number, bank account number or routing number in a table,
   seed, test, log, file or screen. Last four only. A file that would carry one prints a masked value and the stamp
   "Demo — not for filing". (G4)
7. **Other stacks' data.** Never read another stack's table. Get it by an event. If the event you need does not
   exist, add it on the publishing stack in the same pull request and list it in `docs/stack-map.md`.
8. **MONEY.** Cards marked MONEY say so on the first line of the pull request. `release_pay_run` refuses outside a
   demo organization until the setting `payroll_release_enabled` is turned on by the CFO office. (G1)
9. **Page files.** No page file over 100 KB. New files: `app/pages/money-payroll.js`, `app/pages/comms.js`,
   `app/pages/core-reporting.js`, `app/pages/core-sync.js`.
10. **Stop and ask** for anything the inherited rules list, and for any change to an action name, event name or
    table name written in this file.

**Card keys.** `Needs` what must be done first or supplied · `Makes` tables, functions, events · `Rules` behaviour
that must hold · `Tests` what the SQL tests prove, besides the standing self-approval and wrong-role tests · `Screen`
what the user sees · `No file` what to do without the source.

**Sources** (in `docs/knowledge-base/business-finance-sources/`, listed in its `SOURCES.md`): P-01 federal
withholding and W-4 · P-02 district compensation and benefit plans · P-03 TRS layouts and rates · P-04 Form 941 and
EFW2 · P-05 TWC wage report · P-06 withholding orders and limits · P-07 sample payroll register and TRS report · R-01
TEA data standards (includes V-01) · C-01 calls and texts law, directory information policy · V-19 bank ACH
specification · `MG/` sample exports from other systems.

## Phase 0 — Prep

### 0.1 Owner decisions (S) — OWNER GATE
- [x] `Makes` `docs/decisions/0003-wave-1.md` recording the owner's answer to each of G1 to G7.
- `Rules` Do not start a phase whose gate is unanswered: A needs G6; C needs G3 and G5; D needs G1 and G4; E needs G6.
  In Phase B, CM-01 needs none; CM-02 onward needs G3.

### 0.2 Plan, backlog and source index (S)
- [x] `Makes` This file saved in `docs/work-orders/`. `docs/build-plan.md` names this order as current. In
  `docs/backlog.md`, the lines this order covers are removed: Payroll, BF-29, BF-30, UX-04, and the `pg_net` shared
  secret. Rows P-01 to P-07, R-01 and C-01 added to the source pack's `SOURCES.md` as "not supplied".

### 0.3 Shells (S)
- [x] `Makes` Module folders `stacks/payroll/` and `stacks/communications/`, each with a README (Rules, Data, Events,
  Settings, Tests) and a `tests/` folder. Manifest: module `payroll` under stack `business_office`; department
  "Payroll" added for that stack by migration. The four page files from rule 9, listed in the manifest.
- `Rules` Follow "Adding a stack" in `stacks/README.md`. Communications stays `coming_soon` until CM-06.
- `Tests` `stacks/tests/contract.test.mjs` and the catalog test pass.

## Phase A — Sign-in

### ID-01 Sign in with Microsoft (S)
- [x] `Needs` G6. The owner registers the Entra application and turns on the provider in the Supabase dashboard; you
  do neither.
- `Makes` A "Sign in with Microsoft" button beside Google on every sign-in screen: `app/app.js`, `app/careers.js`,
  `app/portal.js` (the last two hard-code `google`). Supabase's provider id is `azure`; confirm in Supabase's
  documentation.
- `Rules` A Microsoft account and a Google account with the same verified email are the same person: one staff
  record, never two. Step-up sign-in and the 20-minute session rule for the System Architect still hold.
- `Tests` Smoke test: both buttons render; an unverified email is refused.
- `Screen` If the provider is off in this project, the button says "Not connected in this demo".

### ID-02 District sign-in rules (M)
- [x] `Makes` Table `org_sign_in` (per district): allowed providers, allowed email domains, allowed Microsoft tenant
  ids. `save_org_sign_in(...)`, action `core.sign_in.configure`, System Architect only. A check at session start that
  refuses a sign-in outside the district's rules through `refuse(...)`.
- `Rules` A district cannot lock itself out: refuse a save that would exclude the person saving. Candidates, renters
  and family portal users are not staff and are not bound by the staff rules.
- `Tests` Wrong tenant refused and logged; allowed domain passes; the lock-out save refuses; portal users unaffected.
- `Screen` Core › Settings › Sign-in. Import kind `sign_in_rules`.

## Phase B — Communications

Two layers. CM-01 is a Core service every stack uses. CM-02 to CM-06 are the Communications Stack
(`communications`), which sends to audiences.

### CM-01 Core notification service (M)
- [x] `Makes` Tables `notification_templates` (per district, seeded from defaults), `notification_prefs` (per person:
  channel per topic, quiet hours), `notifications` (the in-app inbox). `notify(p_person, p_topic, p_data, p_trace)`
  picks the template, honours preferences, and queues through `email_outbox` or `sms_outbox`.
  `mark_notification_read(...)`. A shared secret that `pg_net` sends and `email-send` and `sms-send` require.
- `Rules` Existing outbox calls keep working; move none of them in this task. A topic marked `required` (a pay stub, a
  credential expiry) ignores opt-out for the in-app channel only. No message body carries a sensitive number (rule 6).
- `Tests` Preference honoured; quiet hours delay a text but not the in-app row; a send call without the secret is
  refused.
- `Screen` A bell in the app shell with the unread count, which clicks through to the list. "My notifications"
  preferences for every signed-in person.

### CM-02 Messages and audiences (S)
- [x] `Needs` G3 and SR-01 (do SR-01 first; it has no other dependency).
- `Makes` Tables `comm_messages`, `comm_audiences`, `comm_deliveries`. Audience providers registered through SR-01's
  registry, kind `audience`: Core supplies "all staff", "a department", "a campus's staff"; Student Records supplies
  "guardians of a campus", "guardians of a class".
- `Rules` The Student Records provider applies the parent-rights engine (0073): a guardian a court order bars from
  contact, or one with a confidential address, is never returned. The stack never reads a student table itself.
- `Tests` A barred guardian is absent from every audience; with only `communications` turned on, staff audiences
  still work.

### CM-03 Compose, approve, send (L)
- [x] `Needs` C-01 for the texting rules.
- `Makes` `draft_message`, `submit_message`, `approve_message` (`communications.message.approve`), `schedule_message`,
  `cancel_message`. Events `communications.message.sent`, `communications.delivery.failed`. Settings: who may send
  district-wide, campus-wide, class-wide; approval required above N recipients.
- `Rules` The drafter never approves. A text goes only to a number with recorded consent; a reply of STOP removes
  consent and is logged. Each message is classified for retention from the records knowledge base.
- `Tests` Opt-out respected; a scheduled message cancelled before send delivers nothing; a failed delivery is listed
  with its reason.
- `Screen` Compose with a recipient count that clicks through to the list. Approval through `decide()`. A delivery
  report per message.
- `No file` Email and in-app only. The text channel shows "Pause and confirm" and cannot send.

### CM-04 Emergency alerts (M)
- [x] `Needs` C-01.
- `Makes` Pre-approved alert templates; `send_alert(p_template, p_scope)`, action `communications.alert.send`, held
  only by people the district names in a setting.
- `Rules` No approval step and no quiet hours. Every alert is audited with who sent it and the count reached. A
  practice mode sends only to the sender.
- `Tests` A person not named is refused; quiet hours ignored; practice mode reaches one person.
- `No file` Email and in-app alerts only.

### CM-05 Family messages (M)
- [x] `Makes` Language preference per guardian (a field the Student Records Stack owns, delivered by its audience
  provider); a template in more than one language; a family's message history in the district portal.
- `Rules` Machine translation only drafts; a person approves each language before it sends. A message about one
  student goes only to guardians the parent-rights engine allows for that portal area.
- `Tests` An unapproved language version is not sent; rights respected per student.

### CM-06 Go live (S)
- [x] `Makes` Seed `supabase/seed/demo_comms.sql` with demo personas; import kinds for templates and send rights;
  `status: 'live'` in the manifest and a migration together.
- `Tests` Contract and isolation tests pass for `communications`; snapshot rebuilt.

## Phase C — State reporting service

A Core service, not a stack. Each stack supplies its own rows through a function it registers; Core assembles,
checks, collects signatures and seals the file. Core never reads a stack's table.

### SR-01 Provider registry (S)
- [x] `Needs` G3.
- `Makes` Global table `core_providers` (kind `report_feed`, `audience` or `sync_import`, module, function name,
  contract version), written only by migrations. `call_provider(p_kind, p_key, p_args)`, which runs a registered
  function and nothing else. A `core/README.md` section naming the contracts: a feed returns
  `(record_type text, record_key text, source_ref text, data jsonb)`; an audience returns
  `(person uuid, channel_hints jsonb)`.
- `Rules` A provider function is owned by its module, is `SECURITY DEFINER`, and applies the organization wall itself.
  Add `core_providers` to the global-table list in `core/tests/orgs.test.sql`.
- `Tests` An unregistered function name is refused; a registered function with the wrong return shape fails.

### SR-02 Collections, runs and sign-off (M)
- [x] `Needs` G5.
- `Makes` Global: `report_collections` (name, year, layout version, source id, `verified` date),
  `report_record_types`, `report_code_tables`. Per district: `report_runs` (collection, as-of date, status),
  `report_run_rows`, `report_signoffs`, `report_files`. Functions `build_report_run` (`core.report.build`),
  `sign_report_part` (`core.report.sign`), `seal_report_run`, `mark_report_submitted` with the agency's receipt
  attached. Events `core.report.sealed`, `core.report.submitted`.
- `Rules` Status runs Draft, Checked, Signed, Sealed, Submitted. Each feeding department signs its own part: Manager
  or above in that department, never the person who built the run. A run seals only when every part is signed and no
  blocking finding is open. A sealed file is stored once with its hash; a change means a new run. Classified for
  retention from the knowledge base.
- `Tests` The builder cannot sign; a run with an open blocking finding cannot seal; a sealed run cannot be edited; the
  hash matches the stored file.
- `Screen` Core › Reporting: collections, each run's status, who has signed, the file to download. Sign and seal
  through `decide()`.

### SR-03 Checks and "would fail today" (M)
- [x] `Makes` Global `report_rules` (rule id, record type, severity, message, source id). Per district
  `report_findings`, each with a link to the record behind it, and `local_report_rules` for a district's own checks. A
  nightly job on the scheduler the email outbox already uses. Event `core.report.finding_opened`.
- `Rules` A state rule exists only if it was loaded from R-01. A district's own check is labelled "District check" and
  can only warn, never block.
- `Tests` A finding closes on its own when the record is fixed; a district check cannot block a seal.
- `Screen` "N things would fail today" on Core › Reporting. The number clicks through to the list, and each line to
  its record.

### SR-04 First real collections (L)
- [ ] `Needs` R-01. For the staff and payroll feed, PY-08.
- `Makes` Layouts, code tables and rules loaded from R-01 as migrations. Feeds: finance budget and actual (BF-29 and
  BF-30) from module `finance`; staff from module `people`; payroll from module `payroll`. The output in the format
  R-01 specifies.
- `Rules` Load only what R-01 contains. Do not write a layout, code or rule from memory. One pull request per feed.
- `Tests` For each feed, the demo district's file passes every loaded rule, and a seeded bad record produces exactly
  its finding.
- `No file` Build nothing here. Core › Reporting lists no state collection and says "Layout not loaded. Pause and
  confirm." SR-01 to SR-03 are proved by a fixture collection that exists only in tests.

### SR-05 Reporting calendar (M)
- [ ] `Needs` R-01's submission timeline.
- `Makes` Each collection's due dates as tasks assigned to the signing departments, with reminders through `notify()`.
- `No file` The district enters its own dates, labelled "Entered by the district".

## Phase D — Payroll

Module `payroll` inside the Business and Finance Stack. HR sets pay and never pays; payroll pays and never sets.
Payroll learns everything about a person's pay from HR's events (`stacks/people/README.md`, Events) and posts to the
ledger by event. `Needs` for the whole phase: G1, G4, CM-01, SR-01 to SR-03.

### PY-01 Foundation (S)
- [x] `Makes` Tables `pay_groups` and `payroll_people` (pay facts keyed to Core's `people(id)`, each row with the
  `trace` of the HR event that set it). Handlers for HR's hire, pay rate, position, timesheet, absence and separation
  events. Settings `payroll_release_enabled` (default off, CFO office) and `payroll_variance_percent`.
- `Rules` Never copy a name, address or position into payroll. Reuse the existing Social Security participation
  setting. If HR lacks an event payroll needs, add it on the HR side (rule 7).
- `Tests` A hire event creates the payroll row with its trace; with HR turned off, the module opens and says what is
  missing.

### PY-02 Tax and deposit elections (M)
- [x] `Needs` P-01.
- `Makes` `tax_elections` and `deposit_elections`, both effective-dated. The Employee Stack collects them and
  publishes `employee.w4.submitted` and `employee.deposit.submitted`; payroll subscribes. `enter_election_for(...)` for
  a paper form, with the form attached.
- `Rules` Deposit elections hold the bank's name and last four only (rule 6). Payroll staff never enter or change their
  own.
- `Tests` An election dated in the future does not affect an earlier run; own-record entry refused.
- `No file` Build the tables and events. The form screen says "Pause and confirm" and saves nothing.

### PY-03 Earnings, deductions and benefits (M)
- [x] `Needs` P-02; P-01 and P-03 for the flags.
- `Makes` `earning_codes`, `deduction_codes` (employee or employer share, limit, payee vendor, ledger account),
  `person_deductions` (effective-dated). Posting rules for payroll as data. Import kinds for all three.
- `Rules` Whether a code reduces taxable wages or TRS wages is a flag set only from P-01 or P-03. A code with an unset
  flag cannot be in an approved run.
- `Tests` A deduction stops at its limit; an unset flag blocks approval and names the code.

### PY-04 Gross pay and the draft run (L)
- [x] `Makes` `pay_runs`, `pay_run_lines`, `pay_run_exceptions`, `pay_adjustments`. `draft_pay_run(p_group,
  p_pay_date)`: salaried pay per check from HR's approved rate; hourly pay from approved timesheets; docks from approved
  absences; one-time adjustments. `add_pay_adjustment` needs a second person.
- `Rules` A draft can be rebuilt any number of times and gives the same answer from the same inputs. Every line stores
  its inputs and a plain-language explanation. Exceptions listed, never hidden: no rate, new this run, ended, negative
  net, change beyond `payroll_variance_percent`, timesheet reopened.
- `Tests` A mid-year hire matches HR's figure to the cent; a reopened timesheet holds those hours; rebuild is
  identical.
- `Screen` Payroll › Runs. Every amount clicks through to its lines, and each line to its explanation.

### PY-05 Federal taxes (M)
- [x] `Needs` P-01.
- `Makes` Global, year-versioned `tax_tables` loaded from P-01 by migration. `calc_federal_withholding`, `calc_fica`.
- `Tests` The worked examples printed in P-01, to the cent.
- `No file` Tax lines read "Pause and confirm" and the run cannot be approved.

### PY-06 TRS (M)
- [x] `Needs` P-03.
- `Makes` Global, year-versioned `trs_rates` from P-03. Member and each employer contribution as its own line.
- `No file` Same block as PY-05.

### PY-07 Withholding orders (M)
- [x] `Needs` P-06.
- `Makes` `withholding_orders` (kind, amount or percent, priority, payee, start, end), with the order document
  attached.
- `Rules` Only named payroll roles can see an order. Classified for retention.
- `No file` Orders are recorded and not deducted. The run shows the exception "Order on file. Pause and confirm."

### PY-08 Approve, release and post (L, MONEY)
- [x] `Makes` `submit_pay_run`; `approve_pay_run` (`payroll.run.approve`, Manager or above, never the drafter);
  `release_pay_run` (`payroll.run.release`); `void_paycheck` and `reissue_paycheck`; an off-cycle run. Event
  `payroll.run.released`: finance posts one balanced entry per fund and opens a payable for each liability. Checks are
  numbered from `payment_numbers`.
- `Rules` Rule 8. No open blocking exception at approval. A run in a closed month posts to the first open month.
  Whoever created a person's record cannot release the first run that pays them.
- `Tests` The drafter cannot approve; release refused while the setting is off; the entry balances in every fund; a
  void reverses it.
- `Screen` Approval and release through `decide()`, showing totals, the change from the last run and the open
  exceptions.
- `No file` Without V-19: checks only. Direct deposit says "Pause and confirm".

### PY-09 Pay stubs (S)
- [x] `Makes` Event `payroll.stub.issued`. The Employee Stack's handler writes `pay_stubs` with source `K12 Stack`.
  `notify()` on topic `pay_stub`, marked required.
- `Tests` One stub per paycheck; a voided paycheck's stub is marked void, not deleted.

### PY-10 Period reports (L, MONEY)
- [x] `Needs` P-03, P-04, P-05; SR-02.
- `Makes` Each as a collection in the reporting service, with its feed from `payroll`: the TRS monthly report, the
  quarterly federal return worksheet, annual W-2 data and its electronic file, the state wage report.
- `Rules` Sign-off and sealing are SR-02's. Rule 6 for every file.
- `No file` For a missing source, a totals worksheet only, labelled unverified, with no file output.

### PY-11 History and parallel run (L)
- [x] `Needs` P-07.
- `Makes` Import kinds for year-to-date balances. `compare_pay_run(p_run, p_register)`, listing every difference by
  person and line. A cut-over checklist signed by the chief over finance; event `payroll.cutover.signed`.
- `Rules` `payroll_release_enabled` cannot be turned on for a district until its cut-over is signed. Build an import
  layout only from a real sample file.
- `Tests` A one-cent difference is listed; the setting refuses before sign-off.
- `No file` Build the comparison against a register in K12 Stack's own template only.

## Phase E — Rostering and sync

A Core service. It reuses `integration_connectors`, `org_integrations`, `sync_runs`, `connection_tokens` and
`connection_oauth_states`. Each stack receives synced data through its own registered import function.

### ID-03 Sign in with ClassLink and Clever (M)
- [x] `Needs` G6. Read each vendor's sign-in documentation and Supabase's documentation on outside identity providers
  first (rule 4).
- `Makes` Both as sign-in choices a district can allow in `org_sign_in`. If Supabase supports the provider directly,
  use that. If it does not, **OWNER GATE**: propose an Edge Function `sso` in the design note and wait.
- `Rules` Same person-matching rule as ID-01. Students and guardians who arrive this way land in their portal, never
  the staff app.
- `Screen` Without live credentials, the buttons say "Not connected in this demo".

### ID-04 Rosters over the network (M)
- [x] `Makes` A connector method that pulls OneRoster data from ClassLink or Clever and hands it to the existing
  `oneroster_import`, preview first. A `sync_runs` row per pull.
- `Rules` Preview is the default; a person applies it. Tokens live only in `connection_tokens`.

### ID-05 System of record and the sync engine (L)
- [x] `Makes` Per district `record_sources`: for each domain, either `K12 Stack` or a connector. `sync_mappings`.
  `preview_sync`, `apply_sync`, `undo_sync_run`. `sync_conflicts`. Each stack registers one import function per
  domain it owns, kind `sync_import`.
- `Rules` When a connector is the source for a domain, K12 Stack's screens for that domain are read-only and say "Kept
  in <system>. Last synced <time>." A sync never deletes; it marks a record ended. Every applied run is audited and can
  be undone until the next run. A layout for a named vendor's export is built only from a real sample in `MG/`.
- `Tests` Read-only is enforced on the server; undo restores the earlier values; a conflict stops that record and lets
  the rest through.
- `Screen` Core › Connections: each domain's source, last run, differences waiting, conflicts.
- `No file` Ship K12 Stack's own CSV templates and the OneRoster method only.

### ID-06 Scheduled sync and Ed-Fi (L)
- [x] `Makes` A schedule per connection. An Ed-Fi client as a connector method. `notify()` to the connection's owner
  when a run fails or finds conflicts.
- `Rules` A scheduled run may apply on its own only for a domain set to "apply without review", and never when it
  would end more than a set share of records (default 5 percent). SFTP is not built (backlog).
- `Tests` The share limit stops a run and notifies; a failed run leaves no partial change.

## Close-out

### Z-01 Align and report (S)
- [x] `Makes` Every task's progress recorded here. `docs/build-plan.md` updated. A one-page summary for the owner:
  what is live, what is labelled "Pause and confirm" and which file would clear it.
- `Rules` No screen, document or web page says the stack replaces a district's ERP until a district has signed a
  payroll cut-over (PY-11). Run all tests. Apply nothing to production.
