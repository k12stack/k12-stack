# Work order: scan a document, and contract review

Opened 2026-12-22 at the owner's direction: "I want to be able to process PDFs and Office Docs. If I get an invoice,
packing slip, receipt, or other doc I should be able to scan it and the app should recognize it and recommend an action.
Would you like to submit for reimbursement? Would you like to add this to inventory? Would you like to add this to the
PO? Contracts should be processed against all legal and local requirements and procurement laws. And reviewed for
completeness and accuracy before being sent in for signature."

One pull request, held, on top of the due colors and signatures in the work list (0299), so a cleared contract is signed
from the task list with Face ID. Nothing merges, reaches a database or reloads the
demo without the owner's word.

| The owner's ask | Where it is answered |
|---|---|
| Process PDFs and Office documents, and scan | **Scan a document**, at the top of every website screen, on the App's to-do list and at the top of Home in the iPhone app (the second one on Home came off Dec 23) |
| The app recognizes it and recommends an action | `recognize_document` (0310): 14 kinds, with why it thinks so. The person confirms the kind and every field |
| Reimbursement, inventory, the PO | A receipt becomes an expense report line; a packing slip receives the order and adds stock; an invoice goes to its order |
| Contracts against legal, local and procurement rules | **Contract review** (0311): 44 state, federal and good practice checks with their sources, the district's thresholds and board settings, and its own rules |
| Reviewed for completeness and accuracy | Blanks, dates, parties, signatures, attachments, tracked changes, and the amount, vendor and totals against the record |
| Before being sent for signature | Only the exact file Purchasing cleared can go out for signature |

## The four places that move together

| Place | What it needs |
|---|---|
| The app | In this pull request: the website screens and the iPhone screens |
| The demo | In this pull request: two contract reviews, two district rules and six made-up papers. One demo reload after the merge |
| The wiki | In this pull request: the design, the sources and the Procurement page. The public "Find your stack" and "Try the demo" pages need a line each after the release |
| The website (k12stack.org) | A line on the Business and Finance page after the release: scan a document, and contract review |

The `signatures` Edge Function changes too, so it is deployed again with this release.

Database: migrations 0310 and 0311. Numbers 0300 to 0309 are left free for the other open pull requests.

Not tested on a real phone. Design: `docs/design/document-intake.md`.
