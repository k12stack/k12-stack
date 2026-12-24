# Work order: district tests and master courses

Opened 2026-12-24. Gaps 7 and 11 of the comparison with the leading learning systems. Held on its own branch for the owner's merge.

Done when the curriculum office can write one test and give it to every class of a course, see how each campus did, and keep one course that classes
follow without ever writing over a teacher's own change or a student's work, on the website and the iPhone.

## What was missing
- A quiz belonged to one class. A common test had to be copied by hand into each class, and nobody could see its results together.
- A course could be copied once. After that a fix to the first copy never reached the others.
- A quiz had no way to put something to read in front of several questions.

## Built (0594 and 0595)
- **One test, many classes (0594).** The office writes it in the same editor as any quiz, with questions, pictures, TEKS and question banks. It picks the
  courses, the campuses, one opening and one closing, and whether it arrives posted or as a draft. Each class gets its own ordinary quiz, so extra time,
  excusing a student, marking and the gradebook work as they do now. Classes that start later can be given it too.
- **A copy stays the same everywhere.** Its teacher can't change its questions, rules or days, and the screen says why. When the office fixes a question or
  its key, every copy is fixed and every try already turned in is marked again.
- **Results.** By campus, class, TEKS and question, with how many turned in and how many wait for a mark. The office sees every campus, a campus leader their
  own, a teacher their own classes. No student is named on it. Every opening by the office or a campus leader is logged.
- **Something to read first (0594).** Words or a picture in front of the questions about it, on any quiz. It has no number and no points, and a quiz that
  mixes its questions keeps them together.
- **A course that classes follow (0595).** The office builds it with Course pages, New assignment, Quizzes, Rubrics and Bring in a course. Send the changes
  says first what will change and in how many classes.
- **What a teacher changed is theirs.** It stops following, and Master courses says so. They can take the district's version back until a student starts it.
- **What a student touched never moves.** Work that is started, turned in or graded, and a page marked done, is never changed or taken away.
- **Big districts.** Giving, sending and marking again work for about four seconds and leave the rest to the ten minute sweep that already closes quizzes.
- Screens: Teaching and Learning, District tests and Master courses, described once by the server for the website and the iPhone
  (`app/pages/district-curriculum.js`, `GovernanceScreens.swift`). Sample rows: `supabase/seed/demo_district_tests.sql`.

## Defaults a district or the owner may change
| Question | Default |
|---|---|
| Does a district test count in class averages | No. The office can say yes and name a category; a teacher whose class has no such category picks one |
| When students and families see results | When the office releases them, once the test has closed. It can't be taken back |
| Tries | One. Late work is not taken. A teacher can still give one student another day, more time or another try |
| Who in a class takes it | Everyone. A teacher excuses a student instead of leaving them out |
| No campus chosen | Every campus |
| Can a teacher read the test early | Yes, once their class has it |
| Taking a test back from a class | It is gone if nobody started. Otherwise it stays as the teacher's own quiz and leaves the district's results |
| Copying a class | Doesn't bring the district's test along |
| The smallest group shown on views wider than a teacher's own | 5 marked papers. When what is hidden could be worked out, the next smallest is hidden too |
| What a master course sends | What is on its page. Work not placed there stays with the office |
| New things in a class | Drafts with no due date, for the teacher to post |
| Due date, posting, category, place on the page | The class's own, never changed by a send |
| Work that is posted but not started | Changes in place |
| Something the office takes off | Leaves a class only while it is an untouched draft there |
| Who says a class follows | The office for a course or a campus, or the class's teacher. A class whose teacher stopped is not added again by the office |
| Half-written changes in a master | Wait for the next Send, for new followers too |

## For counsel
- Whether 5 is a large enough group to show, and what the district must do about results that change as papers come in. UNVERIFIED — LEGAL REVIEW REQUIRED.
- Whether a common test and its results are student records, how long they are kept, and who may ask for the questions. They stay with the class's work and
  under legal holds until counsel says otherwise. UNVERIFIED — LEGAL REVIEW REQUIRED.
- Whether giving every class the same tests has a limit or a notice behind it. UNVERIFIED — LEGAL REVIEW REQUIRED.

## Checked, and not
- Made-up districts only. Marking results for about 7,500 papers took a little over 2 seconds on a test machine, and sending 5 changes to 301 classes about
  the same. Not tried in a live district, with a real number of students at once.
- No browser and no Swift compiler were at hand. The browser checks in `app/tests/smoke-classroom.mjs` and the iPhone code are written and not run.
- Someone at the office who looks before and after one paper comes in could work out that paper's score in a small enough district.
- An iPhone build older than this one leaves out something to read, since it doesn't know the kind. The questions still show.

## Left out on purpose
Questions in two parts, hot spots, graphs and equations, other forms of the same test, comparing tests or years, a printed test with an answer sheet, giving a
test to one named class, the district's version side by side with the teacher's, a master course that follows another one.
