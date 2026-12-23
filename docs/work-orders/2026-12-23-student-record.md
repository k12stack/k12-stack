# Work order: the student record, year to year

Opened 2026-12-23. The parts of replacing an outside student system that need no state filing and no answer from counsel. Held on its own
branch, after `2026-12-23-classroom.md`.

Done when a district can close a school year, open the next with every student in the right place, and run beside its old system until the two agree.

## What was wrong
- "Make current" changed the school year and left every student in last year's grade and campus.
- Approving a registration always made a new student, even for one who had left and come back. Grades and history stayed on the old record.
- Every class ran all year. Two half-year classes could not share a period, and nobody was told when a room was booked twice.
- Earlier years could not be brought in, and there was no way to see whether the old system and this one agreed.

## Built (0404 to 0408)
- **Next year (0404).** A plan holds one line for each student: next grade, same grade again, finished, or leaving. Student Services says once
  where each grade goes when a campus doesn't teach it; a campus corrects its own students. A rehearsal does the whole start, reads the numbers
  and puts everything back. Someone who neither made nor changed the plan approves it. The start is all or nothing, after the last day of the
  year. It can be undone for 14 days, until attendance or grades are entered in the new year. Last year's classes are put away and come back
  with an undo.
- **Is this student already here (0405).** A registration that looks like a student on file (accents, two last names, a swapped name, a slip in the
  birth date) has to be answered before it is approved: the same student, who keeps their number and history, or someone new. Pairs already on
  file are listed. Records are never joined automatically. A student at another campus shows only as being there: no name, number or grade.
- **Semesters and rooms (0406).** A year can have terms. A section runs all year or for one term, and two that don't meet can share a teacher, a room
  and a seat. Rooms, teachers and students booked twice are listed.
- **Earlier years, and a check beside the old system (0407).** Three sheets on Import: earlier enrollments, final grades with credit, absences.
  Compare reads the old system's student list on the person's own computer or phone, sends only the eight columns compared, and lists what differs. Only counts are kept.
- **One student's schedule (0408).** For a student who walks in: pick the courses, see the classes with a seat that fit together, and place the student in
  all of them or none. Teachers who already have their class see the student the same day; nothing else in the schedule goes out with it.
- **Two more sheets on Import (0408):** the master schedule, and what students asked to take.
- Website and iPhone: Next year, Compare, and the additions to Enrollment, Scheduling and the transcript. On the iPhone, a CSV file; on the website, CSV or Excel.

## Defaults a district or the owner may change
| Question | Default |
|---|---|
| Highest grade | 12 (`sis_last_grade`) |
| How long a start can be undone | 14 days (`sis_undo_year_days`), and never once the new year is in use |
| Who approves the plan | Someone who neither made nor changed it, with the right to manage the school calendar |
| Rooms that hold several classes at once | Gym, Cafeteria, Library, Auditorium, Field (`sis_shared_rooms`) |
| Same grade again, or leaving | Needs a written reason, kept with the record and never listed |
| A student already registered for the new year | Stays in the grade they registered for |
| Someone who leaves after the plan is approved | Is not moved, and the plan doesn't need approving again |
| A change by hand after approval | Sends the plan back for approval |
| Look-alike students | Always a person's decision |

## For counsel or the state's own rules
- When a student may be kept in a grade, who decides, and what a parent is told. UNVERIFIED — LEGAL REVIEW REQUIRED.
- Credit by semester and how a failed half is made up: board policy. Pause and confirm.

## Checked, and not
- Made-up districts only: 20,000 made-up students plan in about a second and rehearse in about three.
- Not tried on a real export from any system, a phone in a hand, or a live district.

## Left out on purpose
State submissions and state codes, Social Security numbers, earlier discipline, registration papers from outside, fees by card, joining two records into one.
