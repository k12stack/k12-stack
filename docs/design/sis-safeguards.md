# SIS safeguards (0152)

Status: **built**, phase 0 of work order 2026-12-04. The research behind it (what the large SIS products do well,
the complaints, the breach record, the Texas reporting structure and sources) is the owner's document "SIS Wave:
Research, Safeguards and Work Order". This note is what the code does.

Everything here is **recommended practice** unless a line cites a law. FERPA's disclosure and recordkeeping rules
are in `docs/knowledge-base/texas-records-management/` (34 CFR 99.32 is marked LEGAL REVIEW REQUIRED there); this
design does not interpret them.

## Why it comes first

The two largest student-data breaches used a valid login and a bulk export: a compromised support credential with
no second factor and an export tool (PowerSchool, December 2024), and a former employee's credentials against
unencrypted data (Illuminate, 2021). So the rules are: exports are the breach; encrypt what hurts most; mask by
default; keep history out of reach; no support back door.

## Classes

| Class | Examples | On screen | Export | Other stacks | Assistant |
|---|---|---|---|---|---|
| Directory | name, grade, campus | shown | yes | by named share | yes |
| Education record | student number, school email, enrollment status | shown | yes | by named share | yes |
| Restricted | date of birth, phone, home address, adult's email | masked; reveal needs a reason and is logged | waits for a second person; a district can turn it off | only fields a share lists | never |
| Highly restricted | discipline narratives, special programs, health (later phases) | named roles only; encrypted at rest | never in bulk | never | never |
| Never collected | Social Security number | no field exists | | | |

`sis_fields` holds the class of every column. A test fails if a student or guardian column has none.

## What enforces it

- **Masking.** The browser role has no select on `students.birth_date`, `guardians.phone`, `guardians.address` or
  `guardians.email`. `student_roster()` returns the mask (year, last four). `reveal_student_field()` returns one
  value once, to someone with `sis.reveal` in their campuses, with a reason, and writes `sensitive_access_log`.
- **Encryption.** `sis_encrypt` / `sis_decrypt` (pgcrypto), server-only. The key is never in a table: it comes from
  the vault secret `k12_sis_key` or the database setting `k12.sis_key`, and each district's key is derived from it
  with the district's id. No key: the write fails with "Encryption key not set". Every decrypt is logged.
  The demo district and its visitor sandboxes share one derived key, because a sandbox is a copy of synthetic data (0157).
  Fields are sealed with AES-256 and a SHA-256 key step (0212); fields written earlier are AES-128 and still read.
  `sis_open(cipher, student, field, capability)` is the reader later phases use; a whole case or incident is one log line per student.
- **Exports.** `request_student_export` needs a purpose and a destination, covers only the requester's campuses, and
  is ready at once only when it is small and holds nothing restricted. Otherwise it waits for someone else with
  `sis.export.approve` who covers every student in it. Downloaded once, by the requester, with a log line per student.
- **Shares.** Another stack calls `student_share(key)` from a server function. Each share lists its fields, is off
  until the district turns it on, and never carries program or disability detail.
- **Emergency access.** `break_glass(student, reason)`: one student, a set number of minutes, and the head of
  Student Services and the superintendent are told at once.
- **Access reviews.** Every sensitive SIS permission is confirmed by someone else by a due date, or it lapses.

## Settings (Student Records › Settings › Student data protection)

Exports over N students need a second person (50); allow exports with restricted fields; ask for a reason before a
reveal; allow emergency access, and for how many minutes (60); days between access reviews (180).

## The vault grant (0161)

On Supabase the key is a vault secret, and `_sis_key()` runs as `k12_app`, the role that owns every server function.
0161 lets that role read vault secrets (select on `vault.secrets` and the vault's decrypt function). The browser roles
have no rights on the vault. The same grant is what lets `_kick_headers()` (0146) read its secret; before 0161 it
could not, and quietly sent no secret.

## Re-encrypting older fields (0212)

Until 0212, `sis_encrypt` used pgcrypto's defaults: AES-128 with a SHA-1 key step. Post-quantum guidance (CNSA 2.0)
asks for AES-256, so new writes use it. Older fields still read, because each one names its own cipher. To bring them
up to AES-256, the owner runs, from the SQL editor:

1. `select sis_reencrypt_aes256();` counts the older fields in every district and changes nothing.
2. `select sis_reencrypt_aes256(true);` rewrites them. Each field is decrypted with its own district's key, sealed
   again, and read back before it is saved. One failure undoes the whole run. Each district's audit log gets one line.

No browser role can call it. Take a backup first. A new encrypted column is added to `_sis_encrypted_columns()`;
a test fails if a `*_enc` or `key_cipher` column is missing from it. The district's
seal key (`sig_seal_identities.key_cipher`, 0206) is on the list and is sealed with `sis_encrypt` from 0212.

## Owner steps before real data

1. As System Architect run `select sis_key_ready();` once per database. It creates the vault secret if there is none.
2. Back the key up outside the database. Lose it and the encrypted fields cannot be read.
3. Name who in Student Services approves exports and runs the first access review.
