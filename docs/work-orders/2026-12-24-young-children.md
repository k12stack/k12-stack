# Work order: young children

Opened 2026-12-24. Gap 3 from the comparison with the leading learning systems. Built whole, and off everywhere until a district's counsel agrees. Held
on its own branch for the owner's merge. Migration 0692.

Done when a class of children too young for an account can come in with a badge or a picture, see today's work in a view made for them, and turn it in, on
the website and on iPhone and iPad, and nothing else of the district opens with that badge.

## What was missing
- A student under 13, or with no birth date on file, has no sign-in of their own (0550). That stays. So the youngest classes could not open their work at all.
- Everything a student sees was written for someone who reads well and types.

## Built (0692)
- **A badge.** The teacher prints a sheet from Picture sign-in, or shows one badge. It holds a square code with a long random secret. There is no name, number
  or birthday in the code, and none on the paper unless the district shows first names.
- **Tap your picture.** The teacher opens the class on a shared device. It signs the teacher out first, then shows one picture for each child. A class can ask
  for two secret pictures after the tap.
- **The picture view.** Today's work and nothing else, one thing at a time, with big pictures and few words, in English and Spanish, read aloud by a voice
  that is already on the device. A child turns in a drawing, a photo of the page, a short recording, or a quiz of taps. No score comes back.
- **The teacher's page.** Who turned in what, one press for a new badge, trade a picture, let a locked child try again, close a device, stop the class, and the
  tries that did not work. A leader sees counts by campus and no child.
- **Website:** `/class` (`app/class/`), `app/pages/picture-sign-in.js`, `app/qr.js`. **iPhone and iPad:** `PictureClass.swift`, `PictureClassViews.swift`.
  **Files:** the Edge Function `picture-files`, which takes no account and asks the database about every file.
- **The demo.** "Story and number time, Kindergarten (demo)", six made-up children and three pieces of work (`supabase/seed/demo_young_children.sql`). It is on
  there, at any hour, and its counsel line says no real counsel agreed. The demo never opens a visitor's camera or microphone and never keeps their drawing.

## How the sign-in works
1. A **badge** holds the district and 32 random characters. The database keeps only a fingerprint of them, and a sealed copy so the teacher can print it again.
2. A **device** gets a word of its own when the teacher opens the class on it. That word shows pictures. It opens no work.
3. Either one, plus a tap where there are pictures, gives a **session**: one child, one class, the shorter of the district's minutes and closing time. Its word
   is kept in memory alone, so closing the page or leaving the app ends it.
4. The session opens ten functions, all named `public_picture_*`. Each finds the child from the word, never from anything else that is sent. Nobody is signed in,
   so every other function still answers as it does to a stranger. The SQL test calls each student function while holding a session and expects a refusal.
5. Every use, refusal and change is in the activity log.

## Ways to abuse it, and what stops them
| Someone could | What happens |
|---|---|
| Guess a code | There are more codes than can be tried. After 5 wrong ones, one try every 30 seconds. After 10, the device closes and the teacher is told. Elsewhere, badges stop for that internet address for an hour |
| Try wrong codes on purpose to shut others out | A whole school can share one internet address, so ten made-up codes would stop badges there for an hour on devices no teacher opened. Devices a teacher opened keep working. **This risk is left** |
| Use a lost badge | One press makes a new one, and the old one stops that second. If the old one is tried, the teacher hears of it |
| Use a stolen badge from home | It opens only on school days, in the district's hours, and only that class's work for that day. Until the teacher stops it, it works in those hours. **This risk is left** |
| Tap a classmate's picture | Two secret pictures, if the teacher turns them on: 66 pairs, so six tries guess right about 1 time in 11. Three wrong tries wait, six lock that picture until the teacher opens it. Without them, a child can open a classmate's work of the day on that device. **This risk is left** |
| Lock a classmate out on purpose | They can, on an open device. The teacher is told, and one press lets the child back in. The badge still works |
| Photograph the badge sheet | Every badge on it works until replaced. The page and the paper say to treat them like keys |
| Read the word out of a shared device | It shows pictures until closing time and opens no work without a tap. Closing the class ends it on the server |
| Find the last child's work open | Bye, five minutes without a touch, or the next child coming in signs the last one out. On iPhone and iPad so does leaving the app |
| Reach grades, messages, family data, another class, settings or another child's file | Those functions ask who is signed in, and nobody is. A file opens only if it is a teacher's picture on this child's work today |
| Send a file made to do harm | The service reads what the bytes are, takes pictures and sound only, removes where, when and on what a photo was taken, and stores it where the database says |
| Fill the store | 20 files for a piece of work, and a size limit |
| Pretend to be staff or an older student | Staff can't have a badge. A student old enough for their own sign-in has none unless the teacher gives one |
| Turn it on without counsel | The switch does nothing while the line that names counsel is blank |

A badge says which picture was used, not who held it. Teachers should not treat it as proof of who did the work.

## Defaults a district or the owner may change
| Question | Default |
|---|---|
| Picture sign-in | Off (`lms_picture_sign_in`), and it also waits for `lms_picture_counsel` |
| Grades | PK, K, 1 and 2 (`lms_picture_grades`) |
| Hours | 7:30 to 16:00, on school days (`lms_picture_from`, `lms_picture_until`, `lms_picture_school_days`) |
| Minutes before a child signs in again | 60 (`lms_picture_minutes`), never past closing |
| First names on badges and devices | No (`lms_picture_names`) |
| A photo of the page | Off (`lms_picture_photo`) |
| A child's voice | Off (`lms_picture_voice`), one minute at most, and the teacher can turn it off for one child |
| Days a recording is kept | 14 (`lms_picture_voice_days`). Then nobody can hear it and it is deleted, unless a legal hold keeps it stored |
| Who hears a recording | The class's teachers and the child's family. Not campus leaders, not the office |
| In a class: tap your picture | On. Two secret pictures: off |
| Tries, sessions and devices | The rows are deleted after 30 days. The activity log keeps its own time |
| Which work shows | Work that opens or is due today, or was sent back today |
| Quizzes that fit | 20 questions or fewer, all choices or true and false, no time limit and no code |

## For counsel, before any district turns it on
Every line here is UNVERIFIED — LEGAL REVIEW REQUIRED. The product cites no law for it.
- What notice or consent is needed before a child under 13 uses this, from whom, and in what form.
- Whether the school may agree in a parent's place, for which uses, and what must be written down.
- Whether a photo taken by a child, a drawing or a recording of a child's voice needs a consent of its own.
- How long a recording, a drawing and the record of tries must be kept, and may be kept. Copies in the district's backups last as long as its backups do.
- Whether a first name beside a picture on a classroom wall or a device needs a parent's agreement.
- What the App Store's rules on apps used by children ask of an app that also serves adults. Nobody checked this with Apple.

## How to switch it on
**The owner, once**
1. Merge, and run migration 0692 on the live database.
2. Deploy the Edge Function `picture-files` with `verify_jwt` off, as `supabase/config.toml` has it. It needs `KICK_SECRET`, the same value the other functions
   use. Without the function, children can sign in and take quizzes, but can't turn in what they make. Recordings are not deleted without it either, though
   nobody can hear them after their last day.
3. For a district on another Supabase project, change the address in `_picture_sweep`, as for the other functions the database starts.
4. Build the iPhone app again.
5. Load `supabase/seed/demo_young_children.sql` if the demo should show it.

**A district**
1. Its counsel reads the list above and decides, and the district does whatever counsel asks about parents.
2. In Settings, Teaching and Learning, the Curriculum and Instruction office writes who at counsel agreed and the day.
3. The office checks the grades, the hours, first names, photos, voice and days kept, then turns on Picture sign-in for young children.
4. The teacher opens Picture sign-in, chooses the class, presses Use it in this class, and decides on the tap and the two secret pictures.
5. The teacher prints the badges, or opens the class on a shared device, and keeps the list of whose picture is whose.
6. For a family that says no to recordings, the teacher presses No voice recordings beside that child.

## What it costs
Nothing is bought and no outside company is used. The function and the files run on the district's own Supabase project and count toward its plan. No price was
looked up for this work order, so none is given.

## Checked, and not
- The square code is checked against a second, independent reader and 300 random codes. The SQL tests cover each door, the try limits, hours, replaced badges and
  the last day of a recording.
- **Not run:** the browser checks (`smoke-classroom.mjs`), because this machine has no browser, and the Swift code, because it has no compiler.
- **Not tried:** a printed badge with a real camera, a child, a screen reader, a switch, or a live district.
- The website reads a badge with the camera only in browsers that can read codes by themselves. Others need a scanner that types, or the app.
- The Spanish has not been read by a person who speaks it natively.
- On the website a child can draw with the keyboard. In the app, drawing needs a finger or a pencil.

## Left out on purpose
Stickers, points, streaks and rankings. Messages. AI. Group work, and quizzes with typing or a time limit. A list of sites a child may open. A badge for staff.
A parent's consent form inside the product, until counsel says what it must hold.
