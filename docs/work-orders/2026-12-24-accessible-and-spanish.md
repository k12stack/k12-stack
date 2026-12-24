# Work order: easy for everyone, and Spanish

Opened 2026-12-24. Two of the gaps left after comparing the classroom with the leading learning systems: accessibility of what teachers make, and Spanish
on the website. Held on its own branch for the owner's merge.

Done when a teacher is told what would help before saving, students and families can have a page read to them, a district has an honest draft report, and
a family can use the website and the iPhone in Spanish and write with a teacher across the two languages.

## What was missing
- The accessibility check read our own screens, never what a teacher adds: a photo with no words, a scan nobody can listen to, a link called "here".
- Reading aloud was on the iPhone for work orders and Home, and nowhere for students and families.
- No report in the shape a district asks for.
- The iPhone had Spanish for its own words. The website had none, and words from the server were in English on both.
- A family and a teacher who don't share a language had no help in Family messages.

## Built: easy for everyone (0596)
- **Words kept with a file.** What a picture shows, what a recording says, what a scanned page says. Students and families get them beside the file on both
  apps, and a screen reader says them. A picture can be marked as decoration. A copied course brings them along.
- **Advice beside Save.** On pages, updates, welcome words, files for an assignment and quizzes. It finds a picture, recording, video or scanned PDF with no words, a link
  called "here" or a bare address, a heading that skips a level, and long runs of capitals. Headings and capitals have one press that puts them right in the box. It
  never stops a save and never says a page passes. Our class pages have no tables, so nothing looks for one.
- **PDFs.** The website or the phone opens the PDF and looks for words. Only yes or no is sent.
- **Easy for everyone**, a new screen in Teaching and Learning, drawn by both apps. A teacher sees what is left in a class. A campus leader and the curriculum
  office see counts by campus, in the order of the alphabet, with no teacher, class or page named. A leader's reading is logged.
- **Read aloud** for class pages, updates, directions, quiz questions, feedback and messages. It goes line by line, shows the line, and follows the language the words
  are written in unless the person picks one. A teacher can turn it off for a quiz that tests reading; a student the teacher gave it to always has it.
- **Only a voice on the device.** Some browsers list voices that send the words to their maker. The website uses a voice only when the browser marks it as local, and
  says so when there is none. Nothing is spoken without a voice picked that way (`app/read-aloud.js`, checked by a test).
- **A draft conformance report**, `docs/accessibility-report-draft.md`, with a test script. It claims only what a machine checked, and it is not to be sent.
- The family and student pages have a link to skip past the row of pages at the top.

## Built: Spanish (0597)
- **One list for both apps.** `app/spanish-words.js` holds what students, families and visitors read; `app/spanish-staff.js` holds what a teacher reads in Teaching and
  Learning. `scripts/spanish-words.mjs` copies both into the phone (`SchoolSpanishWords.swift`). The website reads them in `app/spanish.js`, the phone in
  `SchoolSpanish.swift`, and both are held to the same cases (`app/tests/spanish-cases.json`). The server still writes English and no English answer changed.
- **On the website.** A button, Español or English, at the top of every page of a district's portal and on the staff sign-in page, and in Settings for staff. The choice stays in the
  browser. The list loads only for someone who picked it (about 35 KB sent, 57 KB on a teacher's pages), so the first screen is no heavier for anyone else. The page says which language it is in.
- **On the phone.** The screens the server describes, the lines the app builds and the server's reasons are now in Spanish too, for students, families, a
  district's public pages and a teacher's classes, with most of a teacher's forms. Before, only the words written into the app were.
- **How it is said.** Usted to families, tú to students and staff, as the iPhone already did. Where both apps have the same line they say it the same way. A campus is
  "escuela" to a family and "plantel" to staff.
- **What is never changed:** a message, a teacher's directions, a quiz question, an answer, a name, the words with a file, a form's own questions. A word
  that isn't on the list stays in English, so it is seen and fixed, never guessed.
- **A family's language is on their record** (`guardians.language`). A parent who picks a language on either app changes their own record and no one else's, and the other
  app follows it when nothing was picked there.
- **Messages between a family and a teacher.** A parent who picked Spanish can read a teacher's message in Spanish, and the teacher can read the parent's in
  English. On the iPhone, Apple's translation does it on the phone. On the website it is offered only after the district turns it on, and only in a browser with a translator of
  its own (Chrome or Edge on a computer today). The words are never sent out and never stored. What was sent stays above, and the other words say a computer made them. The teacher
  sees that the parent reads Spanish, and is told to ask for a person when it matters.
- **Emails this app writes to a family** go out in Spanish when that parent picked it: a new message, a form waiting or answered, a progress notice, the 12-week report,
  the welcome, a late bus. Absence notices and attendance letters already did (0513). What a person at the district wrote is left as it is.

## Not in Spanish yet
- The working screens of every stack but Teaching and Learning, and the vendors' pages (bids and contractors). Those pages stay in English from top to bottom inside the app;
  on the portal their frame is in Spanish.
- Connections in Teaching and Learning, the improvement plans, the jobs pages, signing pages and the demo's front page.
- On the iPhone, some lines of a teacher's own screens that the app builds as it goes, such as a count in a row. Their forms and most labels are in Spanish.
- The email a parent's invited relative gets, because we don't know their language, and the frame the mail service puts around an email.
- Words the district keeps: courses, events, forms, notices to every family, the names of fees.

## Defaults a district or the owner may change
| Question | Default |
|---|---|
| The website offers to translate family messages | Off (`family_translate_in_browser`). The district turns it on after looking at it |
| The iPhone offers it | Always, to a parent who picked Spanish and their teacher, because the words stay on the phone |
| Translation through an outside service with the district's key | Not built. A private message goes nowhere |
| Which language a family starts in | The one on their record; English until they pick |
| A translation is kept | Never |
| Advice beside Save | On for every teacher. It never stops a save |
| Reading aloud | On, except a quiz where the teacher turned it off; a student given it always has it |
| Who sees counts by campus | Campus leaders their own, the curriculum office all of them. No names |

## For counsel
- When a message, a notice or a form has to be translated by a person instead of a computer. UNVERIFIED — LEGAL REVIEW REQUIRED.
- Which notices the district must give in the family's language, and which languages beyond Spanish. UNVERIFIED — LEGAL REVIEW REQUIRED.
- Whether signing a notice shown in our Spanish counts the same as signing the English one. UNVERIFIED — LEGAL REVIEW REQUIRED.
- Which accessibility standard and dates bind a district, and who may sign the conformance report. UNVERIFIED — LEGAL REVIEW REQUIRED.

## Checked, and not
- **No one who speaks Spanish natively has read any of this Spanish.** One should read both lists and the emails before a family relies on them.
- Checked by tests: every line a student or family can read in the listed website files, and every line the server writes on their screens, has Spanish; the phone's copy is
  fresh; dates and numbers; nobody's own words change; who may set a language; who is offered a translation; the Spanish emails.
- Not checked here: a real browser (GitHub runs `app/tests/smoke.mjs`), a Swift build, a phone in a hand, the voices, Apple's translation, and Chrome's translator, which downloads its
  language file from the browser's maker the first time.
- The words on a page change right after it is drawn, so a slow computer may show English for a moment.

## Left out on purpose
Translating what a teacher makes, translating while someone types, keeping a translation, other languages, and captions made by a computer.
