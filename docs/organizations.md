# Organizations: many districts, one database, no shared data

K12 Stack can host many districts (and one shared demo) in one database. Each one is an **organization**. A district can never see or change another district's data, and the database enforces that, not just the app.

## How isolation works
1. **Every district table has `org_id`.** It's filled in automatically from `current_org()` when a row is added, so code never sets it by hand.
2. **Every district table has a restrictive policy, `org_wall`:** `org_id = current_org()`. Restrictive policies are combined with AND, so no other policy, however broad, can reach another organization's rows.
3. **Server functions run as `k12_app`,** a role that can't bypass row-level security. The wall applies inside every function, so a bug in a function still can't leak or change another district's rows.
4. **Views run as the person reading them** (`security_invoker`), so the wall applies to every screen.
5. **Ids a district chooses** (department ids, settings keys, job titles, cost codes, program ids) are unique per organization. Two districts can both have a `maintenance` department.
6. **Audit logs are chained per organization.** Each district's chain verifies on its own.

## Which organization am I in?
`current_org()` checks, in order:

1. The organization trusted server code set for the transaction: the hourly sweep, the public dashboard, the demo seed.
2. The organization the user chose, if they belong to it.
3. The organization where they have a staff record, or are a member.
4. A renter's district.
5. A demo login's district.
6. A parent or guardian's district, from their guardian account (0073). A family invitation or welcome link names its district, and accepting it sets the district for that one transaction, the way public job pages do. The portal directory (`district_portals`, 0075) finds a district by slug through `_hire_orgs` and switches into it like `careers_job`, returning only public facts.

No match means no organization, and no rows.

## The reviewed cross-district functions
Only these work across organizations. Each is short and covered by tests:
- `current_org`
- `choose_organization`
- `create_organization`
- `start_demo`
- `register_renter`: the renter picks the district
- `public_bond_dashboard`: one organization that has published its dashboard
- `sweep_all_organizations`: hourly, once per district
- `auth_user_for_email` and `link_staff_account`: link a sign-in to staff records
- `_clone_org`: copies the demo district into the shared demo or a practice district (server only)
- `reset_sandbox`: takes a visitor back to the demo's list of people; older iPhone apps call it Start over (0730)
- `demo_state`: which shared demo is open and when it starts over, and `start_demo_over`: its owner starts it over. Both only call `ops`, which decides who the owner is (0730)
- `my_organizations`: lists the organizations you belong to
- `_enable_stacks`: turns stacks on in your organization, copying the demo district's approval rules as a starting point
- Starting a district (0500; approved by the owner, Dec 23, 2026). Each runs before the new district exists, or looks only at the caller's own practice district. `core/tests/before_a_district_demo.test.sql` checks what a stranger gets from each:
  - `_build_organization`, `_starting_district` and `_stack_needs`: make the new district and copy its starting settings from the demo district, as `create_organization` did in one piece before. Never from a district that people use: a server with no demo copies the untouched one its migrations made, or refuses
  - `start_practice` and `use_practice`: a visitor's own practice district, made, opened and left
  - `_signup_state`: whether a new district may start here. An invitation shows only to an address that Google or Microsoft vouches for
  - The API's functions (0545) are not on this list. They run behind the wall, in the district the key itself names, and a wrong key gets one sentence whatever is or isn't there
- The public job board (HR hiring; approved by the owner, Nov 2026):
  - `public_jobs`, `public_job` and `public_districts`: published postings from every district, for k12stack.org/jobs
  - `_hire_orgs` and `my_applications`: a signed-in candidate's own applications across districts
  - `public_reference_form` and `public_submit_reference`: a reference answers through a one-time link
  - These seven are owned by `postgres`, and `_hand_functions_to_app` names each one so it leaves them alone. 0083 dropped them from that list, which put them behind the wall and emptied the board; 0330 put them back. `stacks/people/tests/public_job_board_demo.test.sql` runs signed out with no district set, so it fails if that happens again. A test that sets `k12.org` first can't see this fault.
  - The demo district's postings are samples (`sample: true`). The original takes no applications, and in the shared demo the server fills in the application with a made-up person (`_hire_sample_application`), whatever the browser sends.

## Tables outside the wall

**The rule (owner decision, 2026-11-30).** What decides whether a table is global or per-district is whose data
it holds, and nothing else:

- **Universal data is global.** One table, outside the wall, read-only to staff and server functions, written
  only by migrations. State and federal law, an agency's published code lists, a standards catalogue, the
  permission list — anything that is the same for every district and that no district may change.
- **District-specific data is per-district.** A table behind the wall, with `org_id` and the restrictive
  `org_wall` policy (`select _org_table('t');`). Every district gets its own rows, and no district can see or
  change another's.

The test is not "is it reference data" or "is it read-only", it is "would two districts ever hold different
values here?" If they would, it is per-district, however static it looks. A district's own *choices about*
universal data are district data: the state's account code lists are global, the accounts a district opens from
them are `records` behind the wall, and which edition it validates against is a `settings` row.

Adding a global table means adding it to the list in `core/tests/orgs.test.sql`, which is what keeps a district
table from quietly escaping the wall. Do that in the same pull request, say which of the two cases above it falls
under, and nothing more is needed.

These hold no one district's records (the first entries approved by the owner, Nov 2026):
- `capabilities` and `integration_connectors`: global catalogs (the permission list and the systems a district can connect)
- The state's account code lists (BF-01, `0090`): `fasrg_editions`, `fasrg_funds`, `fasrg_functions`, `fasrg_object_classes` and `fasrg_program_intents`. TEA's own fund, function, object class and program intent codes, keyed to the FASRG edition that adopts them, the same for every district and not a district's to change. Read-only to staff and server functions; only migrations write them. A district's own accounts are `records` of kind `account_code` behind the wall, and the edition it validates against is `settings.fasrg_edition`.
- The central legal baseline (approved by the owner, Nov 29, 2026): `legal_baselines`, `legal_sources`, `legal_modules`, `legal_rules`, `legal_conflicts`, `legal_setting_defs`, `legal_setting_deps`, `parent_permission_categories`, `platform_safeguards`, `retention_schedules` and `retention_series`. State and federal law, TSLAC schedules and setting definitions, the same for every district. Read-only to staff and server functions; only migrations write them (`0067`, `0068`). A district's own legal choices go in district tables behind the wall.
- `candidates`, `candidate_files` and `application_index`: a job applicant's own profile, files and applications. One applicant can apply to several districts; only that applicant reads their rows, and district staff see applications only through the hiring screens inside the wall.

### Tables with `org_id` that use their own policies instead of the wall
These five carry `org_id` but have no `org_wall` policy. Each is about a person's own sign-in rather than a district's records, so the wall would hide what a person needs to find their district. Each has a narrower read policy instead, and no browser can write to it. Each is tested in `core/tests/orgs.test.sql` (audit 2026-11-29, F-08):
- `org_members`: which districts a sign-in belongs to. A person reads only their own memberships (`auth_user_id = auth.uid()`); server code reads its own district's members.
- `user_org`: the district a sign-in last chose. A person reads only their own row.
- `org_stacks`: which stacks a district turned on. Readable only for the current district (`org_id = current_org()`), the same rule the wall uses; needed before the wall's district is settled at sign-in.
- `demo_sessions`: which demo persona an anonymous visitor is using. A visitor reads only their own row.
- `application_index`: a job applicant's list of applications across districts. An applicant reads only their own rows (`candidate = auth.uid()`); district staff see applications only inside the wall.

## The shared demo
Owner, 2026-12-24: "All changes should just stay and the database should just reset nightly." (0730, 0731, docs/work-orders/2026-12-24-one-shared-demo.md)

- **Two districts.** The original (`kind = 'demo'`) holds the samples. Nobody signs in to it and no job runs in it. Today's demo (`organizations.shared`, one at a time) is a copy of it that every visitor works in together: they see each other's changes. Its id begins `dede0000`, which no district's can, so a rule about it costs a district two comparisons.
- **It starts over at 3 AM** where the demo district is. `ops.tend_demo` runs every minute: it makes the first demo, starts over at night or when asked, and otherwise deletes ended copies table by table (`ops.clear_demo_copy`). A new copy is made whole and checked for every demo login before it takes the old one's place. If it fails or runs out of time, yesterday's stays open, the reason is kept in `ops.demo_resets`, and it tries again after 20 minutes, five times at most.
- **It gives way to people.** The live server stopped answering on Dec 24 while it deleted private copies one after another. So a night's start and the deleting wait while any request has run four seconds, while the processor is short, and for 15 minutes after a restart (`ops.server_needs_rest`). Between 5 and 6 AM a slow server no longer holds them back. Making a copy leaves out every table's own rules but the few marked `enable always`, which give a copy fresh values: a new rule that must also run on the nightly copy needs that mark (`sandbox_full_demo.test.sql` compares the copy with the original). The owner's button works once in 15 minutes, six times a day. Deleting takes five seconds of a minute at most, a table at a time, and looks up no references, which was nearly all of the work.
- **If the database stops partway through,** everything that start did is undone and yesterday's demo is what comes back. The next minute sees that it was cut off (`ops.demo_began` keeps its number when all else is undone), writes it down, and does not try again until the next night. The owner's button still does.
- **Visitors in it then** stay signed in as the same person, in the new one. An open page notices within five minutes, or when they come back to it, and opens again with a message (`app/shared-demo.js`; `checkDemo` on the phone).
- **Dates** move by whole weeks from the day the original was loaded, counted on the calendar in Central time. That is right only when every sample was loaded on one day, so a server people use loads them with `scripts/load-demo.sh --from-empty`.
- **Who may start it over.** `ops.may_reset_demo` looks at the sign-in, never at the made-up person: it must be a real account that is listed in `ops.demo_keepers`, or, on a district's own server where nobody is listed, its System Architect. A visitor's sign-in is a temporary one, so playing the demo's own System Architect gives nothing. The owner is added by hand on the server, after signing in once: `insert into ops.demo_keepers select id from auth.users where ...`. Never put who it is in this repository.
- **What it keeps out.** Files (0548). A person's name, phone, email, home address, birth date, ID, card or account number, a web link or a picture in any text (`ops.found_in`), with the rules that filter what goes to outside services; what the samples already say is let through. A drawn signature, a shared location and a signer's internet address are replaced. `_org_table` puts the same stop on every new table.
- **What the stop can't catch:** a rude word, an uncommon name in ordinary text ("ask Zorah Quill"), a first or last name alone, a number under nine digits with nothing to say what it is, and a fact about somebody without their name. Starting over is for those.
- **What never leaves it.** No email, text or phone notification is queued. It takes no phone's push address, AI key, connection or device code, and nobody can turn off its demo logins or ask the others for a second sign-in step.
- **Practice districts** (0500) are still each visitor's own, and end the same night.
- **Staying awake.** On the small free database, what a to-do list needs leaves memory after a few quiet minutes, and the next list takes seconds instead of a third of one. On a server with a demo district, `ops.keep_demo_warm` reads one list a minute in today's demo (0563). It only reads.
- **New tables.** A new district table is copied each night automatically once it has `org_id` (`_org_table`). Its keys are translated through its foreign keys, so give every id column a foreign key.

## Signing up
The sign-up screen shows only where `DISTRICT_SIGNUP=open` is set (docs/deploy.md). It is off on the public demo until K12 Stack is ready for real data; people whose organization already exists still sign in. The setting hides the screen. It doesn't change `create_organization`, which a signed-in account can still call directly.

1. **Sign in.** Someone signs in with Google (Microsoft is next), opens **Start your district**, names the organization, picks stacks and accepts the Terms. `create_organization` then sets it up.
2. **Starting setup.** The new organization gets settings, job titles, approval rules, inspection checklists and cost codes copied from the demo district. Its name is set and demo logins are off. The org chart starts with a board, a superintendent and two chiefs, plus one department for each stack.
3. **Two hats.** The creator gets two staff records: a System Architect for Core, and a Director of each stack's department. "Acting as" switches between them.
4. **Limits.** Each person can own up to 3 organizations in the pilot. Stacks can be added later from the organization's launcher (`add_stacks`).

## Rules for new code
- For a new district table: `select _org_table('table_name');`
- At the end of a migration: `select _hand_functions_to_app();`
- `core/tests/orgs.test.sql` checks the structure: every table has the wall, every function is behind it except the list above, and every view runs as the reader.
