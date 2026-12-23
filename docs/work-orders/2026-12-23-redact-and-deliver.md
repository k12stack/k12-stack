# Work order: redact, approve and deliver public records, and a page where the public asks

Opened 2026-12-23. Review row N126 (public information requests). Migrations 0371 and 0372. Held for the owner's yes.

## What was wrong
Checked on a database built from the migrations before this one:
- A request could be reviewed item by item and then stopped. No table held a file to go out, so private parts were blacked out in another program, and
  nothing here showed who did it or why.
- "Released in part" was a word typed at closing. No record said what was given, what was withheld or under what.
- Records were emailed by hand. No one could say whether they were opened.
- No second person looked at what went out.
- The design named a public page for requests. None existed.

## Built

| Part | What it does |
|---|---|
| The set | The PDF of each responsive record joins a set. The original is sealed and never changed. Each file goes out as it is, as pictures of its pages with marked parts blacked out, or not at all |
| Marks | A person drags over a part, marks a whole page, or finds words. Each mark needs a reason. Likely personal details are suggested; a person marks each one or leaves it in |
| Reasons | One comes from the legal baseline (education records, §552.026 and §552.114). The district's counsel adds any other, with its law and what lets the district rely on it. The software offers no other |
| The copy | A new file of page pictures. See below |
| Approval | A second person opens every file as it will go out, then approves or sends back. Not the person who prepared, marked or copied any of it. A Manager and above, or the district's counsel. What was approved is sealed and never changed |
| Delivery | A private link goes to the requestor's email and asks for a code sent to the same address. It ends after the days the district set. Each opening and download is logged. A new link ends the last one. Pulling a set back stops every link at once |
| The ledger | What was given, when, to whom, what was withheld under what, and each opening |
| The public page | `#/d/<district>/records`. No account, name and email optional, nobody is asked why. It gives a number and a follow code. The two together show where that one request stands |
| Closing | "Released in full" is refused when something was withheld, and a request is not closed while a set is still under way |

### How the words are really gone
No paid service and no server that reads records. In the browser, or on the phone:
1. Each page of the original is drawn as a picture at up to 200 dots an inch.
2. The marked boxes are painted black in the picture. The dots that were there no longer exist.
3. A new PDF is written that holds only those pictures. Nothing is copied from the original file, so its words, layers, comments, attachments and file
   details have no way in. A picture's own comments and camera details are taken off too.
4. The new file is read back. It must be only pictures, byte for byte; the website also checks that no words can be read from it; and every marked box must be black. Otherwise no copy is made.
5. Before each download the district's service (`pir-release`) checks that the bytes are the ones that were approved, takes the pictures out, builds the file again
   and compares every byte.

A file that goes out "as it is" is the original, with any hidden words and file details it carries. The screen says so.

## Defaults the owner may change
| Setting or rule | Default |
|---|---|
| Days a link stays open (`pir_delivery_days`) | 14 (1 to 90) |
| The public page (`pir_public_page`) | Off. §552.234 lets a district take requests on its website only once it has approved that and posted it |
| Online requests a day (`pir_public_daily_limit`) | 100. Also 5 an hour from one internet address, and 3 emails a day to one mailbox |
| A code | Six digits, 10 minutes, five wrong tries lock the link. The page asks for a new code after 30 minutes |
| Who approves | A Manager and above in the office, or the district's counsel |
| Who prepares and sends | A Specialist and above |

## For counsel
UNVERIFIED — LEGAL REVIEW REQUIRED:
- which exceptions of chapter 552 the district may use, and which need an Attorney General decision first. Subchapter C was not read;
- whether education records may be withheld without asking the Attorney General;
- when a request filed online outside office hours is received. The moment it was filed is kept and dates count from that day;
- whether an emailed link meets the duty to produce or make records available. Sending one records the step "Made available", which a person can correct;
- what a letter that goes with a partial release must say. No letter is written.

## Demo
`demo_records_release.sql` adds three sample sets (one to mark, one to approve, one sent and opened), one request filed online, and four made-up PDFs in `app/samples`. It turns the
demo's own public page on. A demo sends no email, so it shows the link and the code on the screen. That happens only in a demo district.

## Deploying
The database update makes a private storage bucket, `public-records`. The service `pir-release` has to be deployed for the public to download and for the phone to
open files (`docs/deploy.md`). Nothing is on for a real district until it turns the public page on.

## Not tested
- The iPhone code was not compiled here, and was not run on a phone.
- The website's screens were not opened in a browser here. `app/tests/smoke.mjs` has the steps, including making a redacted copy and reading it back.
- A real email, a real storage bucket, the deployed service, and a scanned or very long record.

## Still to do
- A file that is not a PDF: save it as one first. Video and sound are not handled.
- A mark is a box. A turned page, or one cut from a larger sheet, is marked and copied on the website, not the phone.
- A redacted copy is pictures, so a screen reader can't read it. The public page and the marker both say to ask for another form.
- Words in a scanned page are not read, so nothing is suggested there.
- A letter to the requestor, paper copies, paying online, and a public library of released records.

## Wiki and website lines
- Take private parts out of a record in K12 Stack. Mark them, say why, and a second person checks before anything goes out.
- The copy that goes out is a new file. The words you took out are not in it.
- The requestor gets a private link and a code by email. You can see when it was opened, and stop it.
- Your district can take requests on its own page. People get a number and can see where their request stands. No account needed.
- Which law lets a district withhold something is for its lawyer. K12 Stack does not decide it.
