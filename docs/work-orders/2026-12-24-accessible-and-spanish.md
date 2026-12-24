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
