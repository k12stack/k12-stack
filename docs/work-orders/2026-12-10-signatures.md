# Work order: Core › Signatures

Opened 2026-12-10 from the owner's request to embed a DocuSign-like tool "to get signatures and not just approvals
where they are needed", after a review of SignuDoc (github.com/NYLLON-SOFTWARE/SignuDoc, MIT). Design:
`docs/design/signatures.md`. One pull request. Nothing reaches a database without the owner's word.

| # | Task | What ships | State |
|---|---|---|---|
| SG-01 | Envelopes and recipients | `sig_envelopes`, `sig_recipients`, `sig_fields`; drafts, signing steps, four identity checks; settings for consent text, days, reminders and the district's 322.017 decision | Built (0204) |
| SG-02 | Audit trail | `sig_events`, one hash chain per envelope set by an insert trigger, append only, `_sig_chain_ok` | Built (0204) |
| SG-03 | Signing page | `#/sign/<link>`: prove, consent, type or draw, fields, finish or decline; download | Built (app/sign.js, app/sigkit.js) |
| SG-04 | Staff screen | Signatures on every live stack's menu: list, draft editor (upload, recipients, place fields), envelope view, remind, void, sign now | Built (app/pages/signatures.js) |
| SG-05 | Sealing | `signatures` function: the sealed copy with a certificate of completion, filed once in `documents`, emails | Built (supabase/functions/signatures) |
| SG-06 | Verify | `#/verify/<district>`: the file's fingerprint, checked against sealed copies | Built |
| SG-07 | Events | `core.signature.sent`, `.signed`, `.completed`, `.sealed`, `.declined`, `.voided`, `.expired` with the source record | Built; no stack subscribes yet |
| SG-09 | Digital seal | A district seal certificate made on first use, its key encrypted; every sealed copy signed over the whole file; fingerprint on the certificate, envelope and Verify; District seal download | Built (0205, seal.js) |
| SG-10 | Send for signature | `signature_start`, `signatures_for_record`, and the strip and button any screen can show (app/sigsend.js) | Built (0205) |
| SG-11 | Where it is needed | Contracts, construction contracts and change orders, offers, IEP and 504 plans, rental agreements | Built |
| SG-12 | Plans hear their signatures | `core.signature.sealed` carries the signers; Student Records records them on the plan | Built (0205) |
| SG-08 | Demo | Two demo envelopes on papers the app serves (`app/samples`) | Built (supabase/seed/demo_signatures.sql) |

## Done means
`core/tests/signatures.test.sql` (94 checks), `supabase/functions/signatures/finalize.test.mjs`, the smoke test with the
new screens, `npm test`, the callable-API list reviewed (8 anon and 13 staff functions added), the manifest and catalog
in step.

## Owner decisions
Approved 2026-12-10: the 151 KB first-load budget, 15 U.S.C. § 7001 on the known-gaps list, applying 0204 with the
demo and deploying the function. Tex. Bus. & Com. Code 322.017 is part of the workflow, not a district setting.

## Decisions in the first pull request
- `15 U.S.C. § 7001` is added to the known-gaps list (`core/tests/rule_coverage.baseline.json`) until it is in the legal
  baseline.
- The `signatures` function is new and not deployed.
