# Work order: group work, and who is falling behind

Opened 2026-12-24. Two gaps from comparing the classroom with the leading learning systems. Held for the owner's merge.

Done when a teacher can put students in groups that share one piece of work and one grade, and can see, in plain words, which students may need a
hand and why, on the website and the iPhone, with every student and family still seeing only their own.

## What was missing
- Every piece of work was one student's. Two students could not hand in the same poster, and a teacher graded it three times.
- What says a student needs help was on five screens: missing work, the average, the roll, messages and progress notices.
- Nobody could see that a student had stopped opening a class.

## Built: Falling behind (0684)
- **For a teacher:** one screen for their classes. Each student with a reason: work missing or late lately, an average below the district's passing line, recent
  scores lower than before, days absent this month (only where roll is taken), and no class work opened lately (only where the district keeps the day). Beside it, when
  anyone last reached the family and how. The most reasons come first, then the name. A whole class can be opened too, on the list or not.
- **From a row:** open a missing or late piece on the grading desk, write to the family (0551), a progress notice (0078).
- **For a campus leader:** the campus by class, counts first, and names after a class is opened. Each opening is logged (`learning.behind.view`).
- **For a counselor:** what their role already lets them see, and nothing about attendance unless they could see it before.
- **For students and families:** "3 pieces of work are missing" on the class and grades screens they already have. Nothing about this list.
- There is no score, no color, no rank and no prediction. The list is worked out each time it is opened and is not kept. The screen says how it is made, with the
  district's numbers in it.
- A contact with a family about discipline is never told here.
- **The last day class work was opened** is one date for a student in a class (`class_last_opened`). It is written when the student opens the class page, a piece of
  work or a quiz. It is off until a district turns it on. Students and families are told on their class and grades screens while it is on. The daily learning
  sweep deletes it when the term ends, when the class is archived, or when the setting is turned off. A legal hold stops the deletion.
- **Why time spent and clicks were left out.** Leading systems show minutes in the course and pages viewed. Those numbers say who has a slow computer, who shares a
  phone, who prints the page and who leaves a tab open. They do not say who is learning, and they start a file on a child that a district then has to keep, protect
  and explain. One date answers the teacher's real question, which is whether the student has been here at all.

## Built: group work (0685)
- **Making groups:** by hand, shuffled into groups of 2 to 10, or the groups of an earlier assignment in the class. Groups can be named. A quiz and work that
  opens in an outside tool stay each student's own.
- **One turn-in.** Anyone in the group can add to the work and turn it in. All of them see it, who added each file, who changed it last and who turned it in, by first
  name and last initial. If a groupmate saved first, nothing is written over: their work comes in, and the words typed here stay on the screen to copy.
- **One grade.** The teacher grades the group once, or gives one student a different score, which the group's grade then leaves alone unless the teacher says
  otherwise. A grade, a comment, a drawing and a voice comment reach every member. Sending it back sends it to all of them.
- **How it is kept.** Every member has a whole copy of the group's work on their own rows (`submissions`, `submission_versions`, `grades`, `work_comments`), and the
  copies change together (`_group_share`). So the gradebook, the average, late work, families, custody and records keep reading one student's own rows, and nothing
  had to learn what a group is. A file belongs to the student who added it and opens for whoever holds the group's work it is on (`_work_has`).
- **Moved, absent, late to join:** a student who joins gets the group's work and its comments, and waits for a grade of their own. Their own draft is set aside for
  them and their teacher and is never given to the group. A student who already has a grade can't be moved. A student who leaves the class keeps their copy as
  it was. One who comes back catches up when the groups are saved again.
- **For families:** their own student's grade, and "Done in a group with 2 other students". No names.
- There is no chat and no comment between students.

Website: `app/pages/falling-behind.js`, `app/class-groups.js`. iPhone: `GroupWork.swift`, `GroupWorkViews.swift`; Falling behind is a described screen on both.
Sample rows: `supabase/seed/demo_groups_and_behind.sql`.

## Defaults a district or the owner may change
| Question | Default |
|---|---|
| Pieces missing or late that put a student on the list | 2 (`lms_behind_missing`; 0 turns it off, as for each one below) |
| How long "lately" is | Work due in the last 21 days (`lms_behind_days`) |
| A low average | Below the district's passing line, 70 (`lms_passing_average`) |
| A falling average | Recent scores 10 points or more below the ones before (`lms_behind_drop`) |
| Days absent this month | 3 (`lms_behind_absent`) |
| School days without opening class work | 10 (`lms_behind_quiet`), used only when the day is kept |
| Keep the last day class work was opened | Off (`lms_last_opened`). A new district starts with it off, whatever the demo shows |
| A student in no group | Works alone |
| Lateness in a group | Each member by their own due date. One with more time can still turn it in for everyone |
| A score typed in a gradebook cell or a column of scores | That student's own |
| A feedback line | Goes with the grade: everyone's when the group is graded, one student's when one is graded |

## For counsel
- What notice a district owes students and families before it keeps the last day class work was opened. UNVERIFIED — LEGAL REVIEW REQUIRED.
- Group work puts other children's words and files in each member's record, and each family can open them. Names are not shown to families, but a poster can have
  names on it. Whether that needs a notice, and how a records request treats it. UNVERIFIED — LEGAL REVIEW REQUIRED.
- Whether a list like this, though it is not kept, is something a family may ask to see. UNVERIFIED — LEGAL REVIEW REQUIRED.

## Checked, and not
- Made-up districts only. The iPhone code was written without a Swift compiler on this machine, and the browser checks were written without a browser: both wait for
  the build and the browser tests that GitHub and Codemagic run.
- Not tried with a real class writing at the same minute. The database lets one member of a group save at a time.
- A leader's screen for 1,000 students in 250 classes took about 5 seconds here, so it shows 120 classes at a time, with a search.

## Left out on purpose
Time spent, clicks and page views; a risk score, color or prediction; an alert that sends itself; discussions, chat and comments between students; students grading each
other; students choosing their own groups; groups that carry over by themselves; typing in the same box at the same time.
