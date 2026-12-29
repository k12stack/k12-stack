# Core › Signatures

Owner request, 2026-12-10: "embed a signature tool like DocuSign in K12stack.org ... a tool to get signatures and not
just approvals where they are needed." Built in Core (migration 0204), modeled on SignuDoc
(github.com/NYLLON-SOFTWARE/SignuDoc, MIT License, © 2026 Nyllon Software). No SignuDoc code is copied; its design is
followed: envelopes, signing order, placed fields, consent to electronic records, a hash-chained audit trail, a sealed
copy with a certificate of completion, and a public Verify page.

Not legal advice.

## Approval or signature
An **approval** is an official action inside the district: one authority check on the server (`authorize`), logged.
It stays as it is. A **signature** is a person putting their name to a document: a contract with a vendor, an offer
letter, a guardian's permission, an IEP or 504 plan, an investment report, a restraint report. The signer may not have
an account at all. Signatures is for the second; it never replaces an approval, and an approval never needs it.

## Why Core
Every stack has papers that need signing. One engine means one audit trail, one sealed copy filed once in `documents`
(principle 4), and one place a district sets its consent text and deadlines. A stack names its record as the
envelope's source (`source_stack`, `source_kind`, `source_id`, `source_ref`) and listens for `core.signature.*`; it never
keeps signature rows of its own. Signatures is on every live stack's menu (a shared screen, like Import and Settings),
and stays in the stack the person is working in.

## The flow
1. **Draft.** Any staff member (`core.signatures.send`, level 1 and up) creates an envelope, uploads a PDF to the
   private `signature-files` bucket at a path the server names (`<org>/<envelope>/<sha256>.pdf`), and the server records
   its SHA-256 and page sizes.
2. **Recipients.** Up to 25 signers in steps (the same step signs at the same time) and copy recipients. Each signer
   proves who they are by one of:
   - **Sign-in**: district staff; the link opens only for that person signed in (the default for staff).
     The page and the phone send that person's sign-in with the request for the PDF, and the `signatures` function asks
     `public_signature_file` with it (`link.js`); without it, or with anyone else's, the PDF stays closed.
   - **Email code**: a 6-digit code emailed to the same address, 10 minutes, five wrong tries lock the link.
   - **Access code**: the sender gives it out of band; stored only as a hash.
   - **Link**: the emailed link alone.
3. **Fields.** Signature, Initials, Date signed, Name, Text, Checkbox, placed on the pages as fractions of the page from
   its top-left corner, each tied to one signer. Every signer must have a signature field before sending.
4. **Send.** The envelope opens for 3 to 90 days (setting `signature_link_days`). Step 1 is emailed. A link is
   `<district id>.<random>`; only its SHA-256 is stored. Reminders go every N days (`signature_reminder_days`), each
   with a fresh link. The sender is told in the app when everyone has signed, when someone declines and, by email too, when
   the days run out (0815, `signature_notices_on`).
5. **Sign** (`#/sign/<link>`, no account). Prove identity if asked; agree to use electronic records and signatures (the
   district's words, `signature_consent_text`, fingerprinted with the consent); see earlier signers' fields, locked; type
   or draw a signature; fill fields; Finish. Or decline with a reason, which stops the envelope and tells the sender.
6. **Complete and seal.** When the last step signs, the envelope is Completed and the `signatures` function builds the
   sealed copy: every field drawn in, then a certificate of completion (each signer, how they proved who they were,
   when they agreed, opened and signed, from where, with their signature) and the whole audit trail. It is stored as
   `<org>/<envelope>/sealed-<sha256>.pdf`, filed once in `documents` (kind `signed_document`) linked to the envelope and
   the source record, and everyone is emailed. Sealing retries every 5 minutes, up to 5 times.
7. **Verify** (`#/verify/<district>`, no account). The browser computes a file's SHA-256 and asks whether the district
   sealed that file. The file never leaves the device.

## The digital seal (0206)
Every sealed copy carries a PDF signature by the district's own seal certificate over the whole file
(adbe.pkcs7.detached, SHA-256), so any PDF reader checks it and flags a change made after sealing. The certificate
("<district> document seal", RSA 2048, ten years) is made by the `signatures` function the first time the district
seals; its private key is kept encrypted with the district's encryption key (`_sis_key`) in `sig_seal_identities` and
only the service role reads it. Its SHA-256 fingerprint is printed on the certificate of completion, kept on the
envelope, and shown on the envelope screen and the Verify page. Checked with poppler's `pdfsig`: "Signature is Valid",
"Total document signed"; one changed byte gives "Digest Mismatch".

The certificate is self-issued, so a reader shows the signature intact and the signer "not yet trusted". A district
trusts it by adding the certificate (Signatures › District seal › Download) to Adobe's trusted certificates or pushing
it to its devices. A district without an encryption key still gets the fingerprint and the hash chain, and the
envelope says "Digital seal: not applied".

## Send for signature where it is needed (0206)
A record's screen shows its envelopes and starts one with `signature_start` (a draft already open for the record is
reused). Where the screen knows the signer, it fills them in.

| Stack | Record | Who signs | Where |
|---|---|---|---|
| Business and Finance | Contract | Vendor and the district's authorized signer | Contracts, each row |
| Project Management | Construction contract; change order | Contractor, architect, district | The contract's view; each change order |
| Human Resource | Offer | The candidate (filled in), after the district | A candidate's application, once an offer is made |
| Student Records | IEP or 504 plan | Parents and the team | The plan, in Special programs. When sealed, Student Records adds the signers to the plan's signatures (`student_on_signature_sealed`) |
| Facility Rental | Approved booking | The renter (rental agreement) | Booking requests, each approved row |

Investment reports keep their in-app signing by the investment officers (Gov't Code 2256.023); a PDF version is in the
backlog.

## In the work list, signed on the phone with Face ID (0299)
Thomas, Dec 22: "I want signatures to be imbedded in the workflow not separate and not repeated multiple times on a
page. If a signature is needed it shows up in the task list and you can sign with face ID."

- A document waiting on a staff member is a to-do in their own work list (`core.signatures`, a Core `todo` provider):
  one per envelope where it is that person's turn, titled "Sign: <document>", due the day signing closes. The next
  signer gets it only once everyone before them has signed. Its card (`signature_todo_review`) says who signs next.
- On the phone the to-do opens the signing steps with the person's own link (read, agree, fill in), and the signature
  itself takes Face ID: `signature_challenge` checks the entries and makes the one-time challenge (0273's
  `approval_challenge`), the phone's Secure Enclave key signs it after Face ID, the payment-release service checks that
  signature, and only then `_sig_submit` records it, the same step the signing page takes. The audit trail says
  "on the K12 Stack app, confirmed with Face ID".
- A paper that moves money (Payroll's, or one about an invoice, a payment or payment run, a journal entry, a budget
  transfer or a vendor's bank details: `_sig_website_only`) shows in the list but is signed on the website.
- Neither the phone's Areas nor any stack's website menu has a Signatures screen now. A sender reaches the envelopes
  they sent from "Documents you sent or signed" under Waiting on you (the phone) and under the to-dos (the website's
  App, /me), and from each record's own Signatures button. The page itself is unchanged and still opens by its link
  (`#/signatures?e=<envelope>` from the emails, `#/<stack>/signatures`). Core's own menu keeps it for the System
  Architect (the district seal).
- Outside signers are unchanged: they sign by the emailed link.

### Every kind of signature, who signs it, and where
| Paper | Who signs | In whose list | Signed on |
|---|---|---|---|
| A document sent for signature (envelope, `core.signatures`) | Each named staff signer, in order | The signer whose turn it is | Phone with Face ID, or the website (`#/signatures?e=`) |
| An envelope from Payroll, Accounts Payable, a payment, journal entry, budget transfer or bank details | The named signer | The signer whose turn it is | Website only |
| Your weekly timesheet (`people.timesheet_sign`, HR 0020) | The employee | The employee, for each ended week still open or sent back in the last seven weeks; due when the supervisor's approval is due | Phone with Face ID (`submit_timesheet`), or My HR on the website |
| A supplemental agreement (`learning.agreements`, TEC 21.4045) | The teacher it is offered to | That teacher; due the day it starts | Phone with Face ID (`respond_supplemental_agreement`, Face ID stands in for the typed name), or Library on the website; declining takes no Face ID |
| The investment report (`core.signoffs`, `investment:`) | Each investment officer on the report date | Each officer who hasn't signed | Website only (Investments) |
| A bank reconciliation (`reconciliation:`) | Someone with `finance.bank.reconcile` who didn't release, bank or write receipts for the money on it, once every line is matched and the bank and books agree | Each such person | Website only (Bank reconciliation) |
| The finance cut-over checklist (`switch_over:`) | The chief over finance, once freeze, final import and tie-out are done | The chief over finance; due the day its sign-off step is due | Website only (Switching over) |
| The payroll cut-over (`payroll_cutover:`) | The chief over Payroll, on a parallel run that matches the old system's register | The chief over Payroll | Website only (Payroll, "Sign the cut-over") |
| A part of a state report (`state_report:`) | A Manager or above in the department that feeds the part, never whoever built the run | Each such person | Website only (Core, Reporting) |

The phone refuses Face ID for every website-only paper (`_face_id_step` has no step for it), and its card says who
signs it and why it is on the website. The My time (HR, Employee) and Library (Learning) screens' Sign buttons open the
same to-do, so the phone signs those only with Face ID.

### Due colors (Thomas, Dec 22)
"If a task is past due it should have a red hue to the edge of the glass cards. Yellow if they are due within 24 hours
and green if they have time to do." Every to-do, work order and IT ticket with a due date carries a colored edge and a
word: red "Past due", yellow "Due soon" (due within the next 24 hours, 24 hours exactly included), green "On track".
A due that is only a day lasts to the end of that day in the district's time zone (`my_work` returns `time_zone`). No
due date, no color. Finished work orders and resolved tickets are plain. On the phone: Waiting on you, the home cards,
Work orders and IT tickets (`DueStatus`, `DueEdge`, `DueBadge`); with Increase Contrast the edge is solid and wider.
On the website: the App's to-dos (/me), Work orders, and IT Tickets and My work (`app/due.js`); with
`prefers-contrast: more` the edge is wider and solid. The Apple Watch shows no due dates, and widgets show counts only.

### Wiki paragraph (draft, not published)
Signatures live in your task list, on the phone and on the website. When a paper needs your signature (a document
sent to you, your weekly timesheet, a supplemental agreement, or a sign-off), it shows up in Waiting on you as
"Sign: ..." with its due date. On the phone you read it and sign with Face ID, which the district checks before the
signature is recorded. Papers that move money or belong to Business and Finance, Payroll or a state report (the
investment report, bank reconciliations, the cut-overs and state report parts) also show in your list, but are
signed on the K12 Stack website, where the district keeps its tighter security for money. If you sent a document for
signature, find it under "Documents you sent or signed" below your task list. Every task with a due date has a colored
edge and a word: red "Past due", yellow "Due soon" (within 24 hours), green "On track"; a task with no due date has
neither.

## Templates, one to many, and a signer put right (0843)
- **Templates.** "Save as a template" on your own envelope keeps its PDF, boxes, words and days, and turns each person into
  a role (Employee, Principal). No name or email is kept, except a role marked as always the same employee. A template is its
  maker's own until they share it with all staff; whoever may use it can open its PDF, so use a blank form. Using one fills in
  the roles and sends, or keeps a draft. The PDF is not copied: envelopes point at the one stored file, named by its
  fingerprint. Contract review (0311) goes by that fingerprint and by the kind of record, so a contract stays a contract.
- **One to many.** `core.signatures.send_many` (level 2 and up). One role goes to everyone, a campus, a department, a job
  title, or a sheet of names read in the browser; each person gets one envelope. "Check the list" counts who gets it, who has
  no email, who is on it twice and who has it already. At most `signature_batch_limit` (200) in one send and
  `signature_batch_daily` (75) in a day, and never past half of `email_daily_limit`: an email past that limit is dropped, not
  kept. The first 25 go at once, the open page asks for more, and the hourly signature timer sends the rest. There is no new
  timer. A send is known by a key its screen makes once, so a second press sends nothing. The sender hears once, at the end.
  A template with an access code goes to one person at a time: one code for everyone would not be private.
- **Put right.** While an envelope is out, its sender may change the name, email or employee of anyone who has not signed or
  declined. The old link stops, a new one goes out if it is their turn, and any code, viewing or consent before is cleared.
  `corrected` is written in the signing history with who it was and who it is, and prints on the certificate.
- **On the phone.** "Documents you sent or signed" lists templates and sends to many: fill in the roles and send, send to a
  group of staff, watch or stop a send, and change who signs. On the website only: making a template (boxes are placed on the
  PDF), a sheet of names, and templates for papers that move money.
- **Space.** One stored PDF for a template however many times it is used. In the database, about 3 KB for each envelope (its people, boxes and history) and
  200 bytes for each person on a send to many. Each signed envelope still stores its own sealed copy in file storage.

## Evidence
- `sig_events` is one hash chain per envelope: each row's hash covers its number, time, event, actor, recipient,
  detail and the hash before it. A trigger sets these on insert, whoever inserts. Rows can't be updated or deleted (a
  draft's trail goes with the draft; a sandbox's when it is thrown away). `_sig_chain_ok` recomputes a chain; the
  envelope screen, the certificate and Verify show the result.
- IP address and browser come from the request headers PostgREST passes (`request.headers`).
- Tokens, access codes and email codes are stored only as SHA-256 hashes.

## Law (each checked 2026-12-10 against statutes.capitol.texas.gov)
- Tex. Bus. & Com. Code 322.007(d): if a law requires a signature, an electronic signature satisfies it.
- Tex. Bus. & Com. Code 322.005: the parties agree to transact electronically; each signer agrees on the signing page.
- Tex. Bus. & Com. Code 322.017: each governmental agency decides whether and to what extent it sends and accepts
  electronic records and signatures. Owner decision, 2026-12-10: in K12 Stack this is part of the workflow, not a
  district setting. Signatures is part of Core, and each signer agrees on the signing page before signing.
- 15 U.S.C. 7001(c) (E-SIGN consumer disclosure) shapes the consent text. Not in the legal baseline yet (backlog).
- Retention: a signed copy follows the series of the record it is. No default series is assigned
  (UNVERIFIED — LEGAL REVIEW REQUIRED). Legal holds block deleting an envelope.

## Who sees what
| Who | Sees | Does |
|---|---|---|
| The sender | Their own envelopes, drafts included | Edit a draft, send, remind, void, delete a draft, change who signs (0843) |
| A staff signer | Envelopes they are named on (not drafts) | Sign now from the screen when it is their turn |
| Chiefs and the superintendent (`core.signatures.oversee`) | Every sent envelope in the district | Void any |
| A link holder | That envelope's document, their own fields and earlier signers' filled fields | Prove, consent, sign or decline; download the document, then the sealed copy for 60 days |
| Anyone | Verify: whether a file matches a sealed copy, its title, who signed and when | Nothing else |

Screens read only server functions; the four tables are closed to the browser.

## Server functions
Records (0206): `signature_start`, `signatures_for_record`, `signature_seal_certificate`. Staff: `signature_envelopes`, `signature_envelope`, `signature_envelope_save`, `signature_file_path`,
`signature_document_set`, `signature_recipients_save`, `signature_fields_save`, `signature_send`, `signature_remind`,
`signature_void`, `signature_delete_draft`, `signature_sign_link`. Staff (0843): `signature_templates`, `signature_template_save`,
`signature_template_take_out`, `signature_from_template`, `signature_groups`, `signature_batch_start`, `signature_batch_more`,
`signature_batch`, `signature_batch_stop`, `signature_fix_recipient`. Signer (anon): `public_signature_open`,
`public_signature_send_code`, `public_signature_prove`, `public_signature_consent`, `public_signature_submit`,
`public_signature_decline`, `public_signature_file`, `public_signature_verify`. Service role only:
`signature_seal_queue`, `signature_seal_input`, `signature_seal_done`, `signature_seal_failed`, `signature_seal_identity`, `signature_seal_identity_save`. Hourly: `_sig_sweep`
(expiry and reminders, one district at a time; sample papers are left alone, 0331).

## Owner steps before it works on the dev project
1. Apply 0204.
2. Deploy the `signatures` function (`supabase functions deploy signatures`); it uses the `KICK_SECRET` already set for
   email, and `APP_URL` if the app is not at https://app.k12stack.org.
3. Load `supabase/seed/demo_signatures.sql` on the demo project for the two demo envelopes.

Approved by the owner 2026-12-10 (with the 151 KB first-load budget and 15 U.S.C. § 7001 on the known-gaps list).

## Not built (docs/backlog.md)
A certificate from a public authority or the district's own, a strict PAdES profile with timestamps, templates and
send-to-many, correcting a signer's email, rotated pages, non-Latin fonts on the certificate, attaching a document
already filed with the record, and a PDF investment report.
