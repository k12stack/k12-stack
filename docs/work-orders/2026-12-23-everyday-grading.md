# Work order: everyday grading

Opened 2026-12-23. The first gap to close after comparing the classroom with the leading learning systems. Held on its own branch for the owner's merge.

Done when a teacher can give work to some students, open the next step by itself, grade late work by the district's rule, leave out a lowest score, say
a comment out loud and draw on a page, on the website and the iPhone, and the student and family see what each did to a grade.

## What was missing
- Work went to the whole class. One student could have a different due date, not different work.
- A unit could open on a date, never when a student finished something or reached a score.
- No lowest score could be left out, no district rule for lateness, and no letter beside an average.
- Comments were typed. Nothing could be drawn on what a student turned in.
- The demo's Settings showed outside tools, Google Drive, Canva and Claude as on, though none is live.

## Built (0590 to 0593)
- **Who gets it (0590).** Everyone, or the students ticked. Nobody else sees the work, has it marked missing or has it counted. A student who turned
  something in can't be taken off it. Nobody is told who else has it.
- **When it opens (0590).** A page, a material, a piece of work or a whole unit can wait for one earlier step: done, turned in, or a score of so many percent.
  Students see its title and what opens it. The teacher sees who still waits and can let one student go on. Steps can't wait in a circle.
- **Lowest scores (0591).** Each category of a class can leave out its lowest scores, 0 to 10. One score always counts. What is left out is said on it.
- **The district's late rule (0591).** Percent of the points for each day or part of a day, up to a most. The score the work earned is always kept and shown
  beside what counts, and a teacher can take nothing off.
- **Letters (0591).** The district writes its scale once. The letter sits beside the number and never replaces it.
- **Voice comments (0592).** Up to three minutes, with a line of words. Kept in the class's private store, heard when the comment can be read. Nothing is sent to
  an outside service and nothing is written down from it.
- **Drawing on a page (0592).** Pen, highlighter, eraser, six colors, on a photo or a PDF. The student's file never changes; the drawing is kept beside it.
- **What students and families see (0593).** What a step waits for, Mark as done, the late points, what is left out, the letter, the recording and the drawing.
- **The demo.** The four connections show as off. New sample rows: `supabase/seed/demo_everyday_grading.sql`. The demo never records a visitor: it offers a
  made-up recording.
- Website: `app/class-steps.js`, `app/work-ink.js`, `app/voice-note.js`. iPhone: `EverydayGrading.swift`, `EverydayGradingViews.swift`, `VoiceRecorder.swift`.

## Defaults a district or the owner may change
| Question | Default |
|---|---|
| Who gets work | Everyone, unless students are chosen |
| What a score to reach looks at | The score the work earned, before lateness, once the student can see it |
| Work already started | Never closes again, whatever is changed before it |
| Work that is not open yet | Is never missing and never counts |
| The late rule | Off (`lms_late_percent_per_day` 0); at most 50% when on (`lms_late_percent_most`) |
| Grades given before the rule was turned on | Unchanged |
| Letters | Off (`lms_letter_scale`) |
| Lowest scores left out | None, set by the class's teacher for each category |
| A new district | Starts with letters and the late rule off, whatever the demo shows |

## For counsel
- Whether points may be taken off for lateness, and what board policy must say first. UNVERIFIED — LEGAL REVIEW REQUIRED.
- Whether one line of words beside a recording is enough for someone who can't hear it. UNVERIFIED — LEGAL REVIEW REQUIRED.
- How long recordings and drawings are kept. They follow the work they are on until counsel says otherwise. UNVERIFIED — LEGAL REVIEW REQUIRED.

## Checked, and not
- Made-up districts only. Not tried on a phone in a hand, with a real pencil, or in a live district.
- The App Store's privacy answers need a line for audio before the app is offered outside TestFlight (`PrivacyInfo.xcprivacy` has it).

## Left out on purpose
Replies between a student and one adult, turning speech into text, choosing work by a rule instead of by name, more than one step before another, a late rule
for one class, drawing by a student on the teacher's file.
