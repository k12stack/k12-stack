# Work order: class work without a signal, class notices, and first drafts with AI

Opened 2026-12-24. Two gaps from the comparison with the leading learning systems. Held on its own branch for the owner's merge.

Done when a student can read what is due and write their work with no signal and it goes in once when there is one, a teacher can grade the same way without
writing over anyone, each person chooses what they are told about their classes, and a teacher can ask AI for a first draft that is never saved for them. On the website
and the iPhone.

## What was missing
- With no signal the iPhone showed nothing of a class, and work typed on it could be lost.
- A student, a family and a teacher had no notice about class work, and no way to choose one.
- A teacher had no help with a first draft of a quiz, a rubric or feedback.

## Built (0686 and 0687)
- **A student's phone (0686).** Keeps what is due with its directions, the class pages they opened and small files. What they write and the photos they add stay on
  the phone and go in when the signal is back. The screen says "Kept on this phone. Not turned in yet." and then "Turned in". Each piece carries its own mark, so sending it
  twice turns it in once.
- **When it can't go in (0686).** If it was turned in, graded, closed or changed somewhere else, the phone says which, shows both, and keeps its copy until the student chooses.
- **Two times (0686).** The teacher sees when the school had it, and when the student pressed it, "as said by the phone". The school's time decides lateness.
- **A teacher's phone (0686).** Keeps the work turned in for up to six assignments. Scores and comments wait. If someone else changed the grade meanwhile, the phone
  shows both and sends nothing until the teacher chooses.
- **Quizzes are never kept.** Their clock and their right answers stay with the school, and the screen says so.
- **Class notices (0686).** One screen, the same on the website and the iPhone, for students, families and teachers: what to be told, how often, by email or not, and
  quiet hours. Everything that waits is one notice. It names no one and gives no grade, title or number outside the app.
- **First drafts with AI (0687).** For teachers only, and off. Quiz questions from a topic, TEKS, one of their own pages or pasted words. A rubric from an assignment's directions.
  Feedback from the rubric marks and the teacher's words. Each opens in the ordinary editor, marked "Draft by AI", and questions and rubrics can't be saved before the
  teacher ticks that they read them. It never gives a score: points are the editor's own, and a sentence with a score in it is taken out.
- **What the model never sees (0687).** A student's work. The screen says so. Names of the class come out of a teacher's words first, then the shared filter looks for the rest.
- Website: `app/work-keep.js`, `app/class-push.js`, `app/pages/class-notices.js`, `app/ai-draft.js`. iPhone: `ClassOffline.swift`, `SchoolStore.swift`, `TeacherDrafts.swift`.
  Service: `supabase/functions/teacher-draft`. Sample rows: `supabase/seed/demo_class_notices.sql`.

## What differs between the website and the iPhone, and why
| | iPhone | Website |
|---|---|---|
| Reading with no signal | What is due, class pages, small files | Only a page already open. A school computer is often shared, so no copy of pages is made |
| Writing | Words and photos | Words, the note, and files already sent. A browser has no safe place for a photo |
| How it is locked | iOS complete file protection, with the phone | Not locked. It belongs to one sign-in, on that computer |
| When it goes away | At sign out, or when another person signs in. Work not sent yet survives a sign-in that ran out, for the same person | At any sign out, a sign-in that ran out too. Both warn before a person signs out |
| Grading with no signal | Yes | No |
| Notices | The app looks for news now and then, so one can come late | A browser the person turned on, through the district's own push keys |

## Defaults a district or the owner may change
| Question | Default |
|---|---|
| Keep class work on the phone | Yes (`lms_keep_on_phone`) |
| Which time decides lateness | The school's (`lms_phone_time_counts` off) |
| Class notices | On (`lms_class_notices`), with quiet choices |
| Students are told | Work sent back, soon after. Due tomorrow, once, in the afternoon. New work and grades off. Email off |
| Families are told | Missing work and new grades, once a week on Friday. Email on, only to people who have signed in |
| Teachers are told | Work waiting too long, once a week. Late work off |
| Quiet hours | 9 PM to 6 AM |
| AI drafts | Off (`lms_teacher_drafts`), and only with the district's own AI key or model server |
| Most drafts for one teacher in a day | 60 |
| Feedback drafts | Count as student information, so the district's AI policy decides. As it starts, only a model on the district's own server may be asked |
| Biggest file kept on the phone | 5 MB, and 80 MB in all |

## For counsel
- Which time decides that work is late, when a phone's clock can be changed by whoever holds it. UNVERIFIED — LEGAL REVIEW REQUIRED.
- What a district must say about student work kept on a phone or a computer. UNVERIFIED — LEGAL REVIEW REQUIRED.
- Whether a weekly email to families needs its own way to stop, beside the choice on the screen. UNVERIFIED — LEGAL REVIEW REQUIRED.
- What a district must say or decide before teachers use AI for drafts, and how long the record of each ask is kept. UNVERIFIED — LEGAL REVIEW REQUIRED.

## The owner's steps
- Deploy the drafting service (`docs/deploy.md`). A district then saves its own AI key and turns the setting on.
- Notices that reach an iPhone at once need Apple push keys. Until then the app looks for news by itself when iOS lets it. The sender and the place to keep each phone's
  token are not built, because the setting in the app they need would stop signed builds before the keys exist.

## Checked, and not
- Made-up districts only. The drafts were tested with a stand-in for the model. No real model has written one, and the service is not deployed.
- The iPhone code was written without a compiler here. GitHub or Codemagic builds it first.
- The browser checks were written and not run here. GitHub runs them.
- Not tried on a phone with its signal off, a phone that is full, or a real push notice.

## Left out on purpose
Quizzes with no signal, AI for students, AI that reads a student's work or suggests a score, a website that opens with no signal, grading on the website with no signal, drafts
made by a model on the phone, and notices to a principal.
