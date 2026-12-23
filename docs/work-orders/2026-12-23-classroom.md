# Work order: the classroom

Opened 2026-12-23. The first part of replacing an outside learning system (Schoology and others). Held on its own branch, after the repairs that
start at `2026-12-22-end-access.md`.

Done when a teacher can run a class here for a year without the outside system: hand out work, take it in, mark it, quiz, post to the class, and
bring last year's course along.

## What was wrong
- A student could turn in words and nothing else: no photo, file or link, and a teacher could not send work back.
- A grade was a number. No rubric, no comment on the work itself, no score column for work on paper.
- A class had no page. Nowhere for units, readings, or a word to the whole class.
- No quizzes and no question banks.
- No way to bring a course in from another system, or carry one to next year.

## Built (0400 to 0403)
- **Turning in work (0400).** Words, up to 20 files and links, with a note. It saves as the student types, gives a receipt, keeps every try, and
  can be taken back until it is graded. Files go to a private store. The server names the place, and opens a file only to the student, that
  student's family, the class's teachers and the campus leaders who may walk through it (logged).
- **Grading on the work (0400).** The pages of what came in, with comments where the teacher presses. A rubric adds up by itself and gives a level
  on each TEKS its rows are tied to. A score or level the teacher sets by hand wins. Work can be sent back with what to fix and a new date.
- **Course pages (0401).** Units, pages, work, library materials, updates to a class. Each is hidden, open, or opens on a date. A student or
  family opens a class's file only once it is on something they can see.
- **Quizzes (0402).** Eight kinds of question. The key marks seven; a written answer waits for the teacher. Time limits and extra time, tries, a
  word to start, mixed order, a draw from a bank, results by question and by TEKS. A corrected key marks every try again. Choices go to a
  student under codes, because a choice's own name can give its place in the key away.
- **Bringing a course (0403).** Copy one's own class, or a class whose teacher offers it. Read a Common Cartridge file in the browser (Schoology,
  Canvas, Moodle and Blackboard export one). All of it lands as drafts, with a list of what did not come, and can be undone. Undo leaves work a
  student has started and anything the teacher has posted or changed.
- iPhone: Course pages, Grade work, Rubrics and Quizzes for staff.

## Not on the iPhone
- Everything a student or a family does. The student portal and the family portal are website pages today, on a phone as well.
- Reading a course file. The phone can copy a class and undo an import.

## Defaults a district or the owner may change
| Question | Default |
|---|---|
| Largest file | 25 MB (`lms_file_mb`, at most 50) |
| Who sees the course page | Students always. Families see updates and their child's work, and the page only when the teacher shares it |
| Who may copy a class | Its teachers. Others who teach the course only when it is offered |
| Students writing back | A note goes with turned-in work. No threads and no messages between one student and one adult (`docs/design/lms.md`) |
| Outside quiz player | None. The questions are our own, and simple ones come in from a course file. An outside player's licence is a question for counsel |
| The key | Shown to a student only when the teacher chose that, the grade is out, and no try is left |
| What a quiz records | Answers, times and tries. Nothing about what else the computer was doing |
| Discussions in a course file | Come in as assignments, with a line saying so |
| A new class page | Empty, and hidden until posted |

## For counsel
- How long turned-in files and quiz tries are kept: no series was found for student work (`docs/design/lms.md`, Records). UNVERIFIED — LEGAL REVIEW REQUIRED.

## Still to do
- No real course export has been tried, only files made for the tests. No real student's work may be put in this repository.
- Not tried on a phone in a hand, or against the hosted file store.
- Courses for staff are their own screens: `2026-12-23-staff-courses.md`.

## Speed at the size of a large district (0410)
Tried on made-up data: 20,000 students, 4,700 classes, 560,000 pieces of work, 476,000 grades, on one 4-processor test machine.

| Screen | Before | After |
|---|---|---|
| A student's first page | 3.0 s | 0.03 s |
| A teacher's class list | 0.9 s | 0.02 s |
| A gradebook (30 students, 11 pieces of work) | 0.8 s | 0.06 s |
| Course page, one piece of work, turning in, a whole quiz, the grading desk, quiz results | 0.02 to 0.05 s | the same |

With 16 people pressing at once the test machine answered about 130 requests a second, up from 70. That is the database alone, with no
network, files or sign-in, and not the hosted plan. The answers are the same as before, and `core/tests/classroom_speed_demo.test.sql` holds them to it.
