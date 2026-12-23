# Scan a document, and Contract review

Owner request, 2026-12-22: "I want to be able to process PDFs and Office Docs. If I get an invoice, packing slip, receipt,
or other doc I should be able to scan it and the app should recognize it and recommend an action ... Contracts should be
processed against all legal and local requirements and procurement laws. And reviewed for completeness and accuracy before
being sent in for signature." Built in migrations 0310 and 0311, on the website and in the iPhone app together.

Not legal advice.

## Scan a document

1. **Pick or photograph it.** The button is at the top of every website screen, on the App's to-do list, and on Home in
   the iPhone app. PDF, photo or scan, Word, Excel and PowerPoint, 10 MB at most.
2. **The words are read on the person's own device.** `app/doc-read.js` on the website (pdf.js, a small Office reader,
   and tesseract.js for photos and scanned pages, all served from this site); Vision, PDFKit and `OfficeText` on the
   phone. Nothing is sent to an AI. Tax ids, card numbers and account numbers are covered first.
3. **`recognize_document` compares the words with signals** in `document_kinds` and says what the document looks like,
   how sure it is, why, the fields it read, and what this person can do with it. The words are not kept. They are
   matched, never followed: text in a document cannot change what the app does.
4. **The person confirms the kind and every field.** Nothing is saved, sent or received on recognition alone.
5. **The stack that owns the work does it**, with every rule it already had.

| The document | What it offers | What happens |
|---|---|---|
| Receipt | Would you like to submit this for reimbursement? | An expense report line with the receipt filed, sent for approval or kept as a draft. A receipt is paid once; scanning it again while the report is a draft corrects its line. A district card receipt goes to its charge |
| Packing slip | Receive the order and add what arrived to inventory | The person counts. All or part of the order is received (`po_deliveries`), and stocked items go up. A slip is counted once |
| Invoice | Add it to the order | Goes to Accounts Payable with the order named. A likely duplicate is said first |
| Quote | Start a requisition | The requisition opens filled in, and the quote stays with it |
| Contract | Have it reviewed before anyone signs | Contract review, below |
| Pay application | Bill it against its construction contract | The guided pay application |
| Insurance certificate, vendor forms | Put it in the vendor's file | Purchasing checks it |
| Utility bill | Send it to Energy Management | Their bill intake |
| W-9, bank details letter | Nothing is kept | Recognized and turned away, with what to do instead. K12 Stack keeps the last four digits of a tax id and no bank account |
| Anything else | Keep it in K12 Stack | Filed by its fingerprint, once |

Files are treated as untrusted: what a file is comes from its first bytes, Office files are unpacked within fixed limits,
and a file with macros or a password is refused, with what to do instead. Older `.doc`, `.xls` and `.ppt` files are not
taken.

## Contract review

Anyone on staff sends a contract in and sees their own. Purchasing (Specialist and above) answers what is open and clears
it. Nobody who put in a copy of it answers or clears it, a reviewer included. An answer holds for the vendor and the
finding it was given for; change either and it is asked again.

- **Is it complete?** Blanks, both parties named, dates, how it ends, a place to sign, attachments it mentions, tracked
  changes and comments left in, pages that could not be read.
- **Is it accurate?** The vendor, the amount, the dates and the totals, against what was entered and what is on file.
- **Purchasing rules.** The district's competitive threshold and board settings, how the vendor was chosen, what else was
  spent with the vendor, the contract's remaining limit, vendor paperwork.
- **Texas law and federal money.** `contract_rules`: each with its citation, source and the day it was read. What was read
  and what was not is in `docs/knowledge-base/contract-review/`.
- **The district's own rules.** `contract_local_rules`: entered or imported, then confirmed by a second person. Changing or
  removing a confirmed rule takes two people as well; the rule stays in force until then.

Each check ends in one of seven states: Found, None found, Missing, Problem, A person decides, Does not apply, Not
confirmed. A rule that could not be confirmed is never shown as passed. A question of law is marked for counsel, and
Purchasing records counsel's answer instead of answering it.

**Clearing** is for one exact file, by its SHA-256. `signature_send` checks it (`_contract_gate`): a contract from
Purchasing or a construction contract goes out for signature only when the file in the envelope is the file that was
cleared. The signing service checks the stored bytes against that fingerprint again before it shows or seals a file. A Word
draft can be reviewed, and the final PDF is needed to clear it. A clearing made by mistake can be sent back until the file
is out for signature. A district can turn the hold off with the
setting `contract_review_required`. Construction change orders are not held.

Two limits to know. The words are read on the sender's own device, so whoever clears a contract reads the file itself, and
the screen says so. And a PDF sent from the general Signatures screen with no record behind it is not held, because K12
Stack cannot tell a contract from a permission slip there; it is held only when that same file is in review.

It looks for words and compares facts. It supports the district's counsel and Purchasing and does not replace them, and
the screen says so.

## On the website and on the phone

Both places have every step above. Paying, and the rest of Accounts Payable's work, stays on the website.
