# Backups and a second sign-in step (MFA)

Founder, 2026-12-21: "We need to work on backups and MFA. Allow for local backup setting and incorporate MFA."
Migrations 0288 (MFA) and 0289 (district backups). Security rules: docs/security.md › Second sign-in step, › Backups.

## What was there before (checked 2026-12-21)

- The hosted project's Supabase organization is on the Free plan. Supabase backs up only Pro, Team and Enterprise
  projects (daily; point-in-time recovery is a paid add-on on Pro and above), and asks Free projects to export their own
  data (https://supabase.com/docs/guides/platform/backups, read 2026-12-21). So the live database had no backup at all.
- No export or backup code in the repository.
- Sign-in: Supabase Auth with Google (Microsoft, an emailed code, ClassLink and Clever are allowed by district rule,
  0143). No second factor anywhere; Supabase Auth had 0 MFA factors (security baseline, 2026-12-14). The L6 "step-up
  sign-in" in CLAUDE.md's authority table was never built.

## Part 1. A second sign-in step (0288)

**Factor.** An authenticator app (TOTP), through Supabase Auth's own MFA API: enroll, challenge, verify, list, unenroll
(https://supabase.com/docs/guides/auth/auth-mfa, read 2026-12-21). TOTP is free on every Supabase plan. Supabase Auth
offers TOTP and phone codes only; phone codes are a paid add-on and texts can be stolen by SIM swap, so they are not
used. Passkeys are not offered by Supabase Auth as a second factor today, so they are not built (backlog). Any
authenticator works: Apple Passwords (iOS 17+, an `otpauth://` link adds it), Google Authenticator, Microsoft
Authenticator, 1Password.

**Enforced on the server.** The session's token carries `aal` (`aal1` before the code, `aal2` after), signed by
Supabase Auth. `current_person_id()` refuses a staff branch when `_mfa_need(person)` says the session still owes the
step, next to the district's sign-in rules. A session that owes it is nobody on the server: every policy and function
sees no staff member. Screens follow `check_sign_in()`:

| `check_sign_in()` answer | The screen |
|---|---|
| `{allowed: true}` | Carry on. |
| `{allowed: true, mfa: 'soon', enroll_by}` | Carry on, and show "Set up a second sign-in step before <date>" with a Set up now button. |
| `{allowed: false, mfa: 'verify', reason}` | Ask for the code (do not sign out). |
| `{allowed: false, mfa: 'enroll', reason}` | Set up an authenticator app (do not sign out). |
| `{allowed: false, reason}` without `mfa` | The district's sign-in rules refuse it: sign out with the reason (as before). |

**Who must use it (defaults).** Groups the district requires (`org_mfa.require_groups`): `admin` (System Architect,
Superintendent, every chief; can't be turned off) and `finance` (Purchasing, Payroll, Accounts Payable and the chief
over them). Optional: `hr`, `student_records`, `technology`, `all`. Anyone who turned it on for themselves must use it
from then on, so a stolen Google sign-in can't skip it. Every district gets 14 days (`enroll_by`) to set it up: counted
from 0288 for districts that exist, from the day a district is made for new ones. During the window people are asked at
every sign-in and may wait. The System Architect can change groups, window and freshness (`save_mfa_rules`).

**Fresh code for sensitive actions.** `_mfa_fresh()`: a code entered in the last `fresh_minutes` (default 15; `amr`
claim, method `totp`). Asked for by: changing the MFA rules, asking for or approving a reset, every backup setting, key
and approval, and a backup download (10 minutes for turning MFA off). A refusal that says "Enter a code from your
authenticator app again" means: challenge and verify an existing factor, then retry once.

**Recovery that doesn't weaken it.** No recovery codes (Supabase gives none). Everyone is asked to add a spare factor (a
second authenticator on another device; Supabase allows 10). A lost phone with no spare: a reset that two different
administrators approve (`mfa_reset_request`, `mfa_reset_decide`; System Architect, Superintendent, a chief or the
Director of IT; neither may be the person, and the request says how identity was checked: in person, video call, or a
call back to the number on file). Approval clears the person from `mfa_people`, tells them, and the `mfa-reset` Edge
Function removes their factors from Supabase Auth with the service key. At their next sign-in they must set up a new one.
A district with one administrator can't reset itself: the owner of the Supabase project removes the factor in the
dashboard (Authentication › Users), which Supabase logs.

### Server functions (all `authenticated`)

| Function | What it does |
|---|---|
| `check_sign_in()` | Session start (table above). At aal2 it records that the account uses MFA. |
| `mfa_status()` | `{staff, aal, turned_on, required, groups, district_requires, enroll_by, fresh, fresh_minutes, can_turn_off, last_verified_at}`. Works before the code. |
| `mfa_verified()` | Call right after a code checks out (token now aal2). |
| `mfa_turn_off()` | Before removing the last factor. Refused when the role needs it, or the code is older than 10 minutes. |
| `mfa_rules()` / `save_mfa_rules(p_groups text[], p_enroll_by timestamptz, p_fresh_minutes int)` | The district's rule. System Architect, fresh code. |
| `mfa_resets_list()` | Resets of the last 90 days, for those who may act (`can_decide`, `mine`). |
| `mfa_reset_request(p_person uuid, p_reason text, p_checked_how text)` | `checked_how`: `in_person`, `video_call`, `call_back`. |
| `mfa_reset_decide(p_reset uuid, p_approve boolean)` | A second administrator. |

Supabase Auth's own API does the factor work (browser: `sb.auth.mfa.enroll/challenge/verify/listFactors/unenroll`;
iPhone: `POST /auth/v1/factors`, `POST /auth/v1/factors/{id}/challenge`, `POST /auth/v1/factors/{id}/verify` (returns a
new session), `DELETE /auth/v1/factors/{id}`, factors listed in `GET /auth/v1/user`).

## Part 2. District backups with a local copy (0289)

**Two kinds of backup, both needed.**

1. *The whole database* is the platform's job. On Supabase: daily backups come with the Pro plan, point-in-time recovery
   is an add-on (owner's decision; docs/security.md › Backups lists the steps and prices). On a district's own server:
   `scripts/district-server-backup.sh` dumps the whole database with `pg_dump`, seals it to the district's backup keys and
   keeps the newest copies in a local folder (a NAS or a second disk), from cron. While the hosted project stays on the
   Free plan (founder, 2026-12-21), the nightly full copy stands in for Supabase's own backups: a GitHub Actions job
   dumps the whole project with the Supabase CLI, seals it to the founder's keys and keeps it in a private repository
   (docs/runbooks/restore-full-backup.md).
2. *One district's own records*, exported by K12 Stack (this part). It is what a district on the shared hosted server
   can keep itself, and what lets a district leave with its data.

**The local backup setting.** `backup_settings.local_copy`:
- `download` (default): a backup keeper downloads each copy (Core › Backups) and keeps it where the district keeps
  backups.
- `storage`: each copy is sent automatically to storage the district owns: any S3-compatible bucket (the district's own
  server or NAS running MinIO or similar, or a cloud account in the district's name). The address and bucket are saved
  on screen; the access key is encrypted in the Edge Function (TOKEN_ENCRYPTION_KEY) before the database sees it.

Either way the server also keeps the newest `keep_count` copies (default 8) in the private `district-backups` bucket.
Schedule: `off`, `daily` or `weekly` (default; early Sunday morning), at `run_hour_utc` (default 8, 2 or 3 am Central),
plus Run now (at most 4 a day).

**Sealed for the district only.** Each district adds one or more backup public keys. A key pair is made in the browser
(Core › Backups › Make a backup key: the private key downloads as a file and is never sent) or offline with
`node scripts/backup-keys.mjs`. Exports are sealed in the Edge Function to every approved key: hybrid X25519 +
ML-KEM-768 (FIPS 203), HKDF-SHA256, AES-256-GCM in 1 MiB segments (`supabase/functions/_shared/backupcrypto.js`, which
documents the file format). K12 Stack holds only public keys and cannot open a backup. Open one with
`node scripts/backup-open.mjs <file> <private key file>`; `--sql` writes a script that loads it into a K12 Stack database
built from the same migrations.

**Two people.** A backup key and a storage destination (and a new access key for it) take effect only when a second
backup administrator approves them. A download needs a fresh code (Part 1).

**Who.** See and run now: System Architect, Superintendent, CTO (chief over IT), Director of IT. Set up: System
Architect, CTO, Director of IT. Approve: any of the four, not the proposer. Download: Superintendent, CTO, Director of IT
(the System Architect reads no records).

**Isolation (release blocker).** Every row is read by `_backup_chunk`, owned by k12_app (no RLS bypass), which sets the
district from the backup's own row; `org_wall` limits the read and the query also says `org_id =` that district.
`core/tests/district_backups.test.sql` puts a second district's rows in the database, sets that district as the
session's, and checks that none appears.

**What a district export leaves out.** Sign-in secrets and device enrolments (AI keys, connection tokens, PIN, code and
token hashes, push subscriptions, the seal key, release keys), which a restore re-creates by enrolling again, and the
backup and MFA tables themselves (`_backup_excluded()`, `_backup_redacted()`). Fields sealed with the district's
encryption key (`sis_encrypt`) stay sealed: keep the district's encryption key (Vault `k12_sis_key`) with the backup
private key, or a restore can't open them. Files in Storage (documents, photos) are not in the export yet (backlog).

**Consistency.** The export reads table by table, so a row changed during the run may be from slightly different
moments across tables. A district server's `pg_dump` is one consistent snapshot.

### Server functions (all `authenticated`)

| Function | What it does |
|---|---|
| `backup_overview()` | `{allowed, role, can:{set_up, approve, download, run}, fresh, settings:{schedule, run_hour_utc, keep_count, local_copy, storage:{endpoint, bucket, region, prefix, has_secret, proposed_by, approved_by, approved_at, can_approve}}, keys:[{id, label, fingerprint, added_by, added_at, approved_by, approved_at, can_approve}], ready_to_run, backups:[{id, kind, status, requested_at, requested_by, finished_at, tables, rows, bytes, sha256, copied_at, copy_error, error, downloads}], events:[{at, action, who, detail}]}` |
| `save_backup_settings(p_schedule, p_keep_count, p_local_copy, p_run_hour_utc, p_endpoint, p_bucket, p_region, p_prefix)` | Fresh code. A changed destination waits for a second person. |
| `add_backup_key(p_label, p_public_key)` / `approve_backup_key(p_key)` / `retire_backup_key(p_key)` | Fresh code. |
| `approve_backup_storage()` | A second person approves the destination. |
| `request_backup()` | Queue one now (the web and the app call the Edge Function's `?do=request`, which calls this and starts the run). |
| `backup_download(p_backup)` | Fresh code; returns the stored path. The Edge Function's `?do=download` calls it and returns a one-minute link. |

### Edge Function `district-backup`

| Route | Caller | Does |
|---|---|---|
| `POST ?do=run` | the database's hourly schedule (`x-k12-kick`) | Queues what is due in every district (service key lists districts), runs what is queued, copies to the district's storage, deletes copies past `keep_count`. |
| `POST ?do=request` | a signed-in person | `request_backup()` as the person, then runs it. Answers `{allowed, id}` at once. |
| `POST ?do=download` `{backup}` | a signed-in person | `backup_download()` as the person, then a signed link valid 60 seconds: `{allowed, url, name, sha256, bytes}`. |
| `POST ?do=storage-key` `{access_key_id, secret_access_key}` | a signed-in person | Encrypts the access key and saves it through `backup_storage_secret_save()` as the person. |

### Where each part lives

| | Web | iPhone app |
|---|---|---|
| Set up, enter a code, spare factor, remove a factor | yes | yes |
| Enter a code again for a sensitive action | yes | yes |
| MFA resets: ask, approve, decline | yes | yes |
| MFA rules for the district | yes | read only |
| Backups: status, history, run now | yes | yes |
| Backups: keys, destination, approvals, download | yes | no: bulk district data and security settings stay on the website (founder's rule for extremely sensitive actions); the app says so |
