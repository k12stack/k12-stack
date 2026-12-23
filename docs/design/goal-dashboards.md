# Goal dashboards: every employee's own numbers, tied to a goal

The Dashboard tab of the App (`/me`, and My Dashboard on the iPhone). Owner direction, 2026-12-22: measures for every
employee, no blank dashboards, tied to goals, chiefs across their departments with no more than nine or ten, employees
see their own numbers, and the data encourages people. Built in 0380 to 0384. Held until the owner merges it.

## The line from the district to the person
District priority, then a department's goal, then a measure, then the person's own work that adds up to it.

- **Goal library** (`goal_library`): 24 goals, one to three for each stack, written as a person would say them. A
  district adopts one in its own words, names who leads it and the district priority it carries out
  (`district_goals`). Until then the Dashboard shows the library's goal marked Suggested.
- **Measure library** (`measure_library`): 154 measures, 51 of them about the person's own work. Each says what is
  counted, which way is better, the period, whether the person can move it, and any number a rule already sets.
- **Targets** (`measure_targets`): the Director of the department, its chief or the superintendent sets one. A target
  may ask for better than a rule, never worse. A plan's objective keeps the target in the plan.

## What a person sees
1. One line on what went well, and one good next step that opens the record.
2. Their goals, with the measures under each: the number, how it compares with the four weeks before, and the target.
3. A measure opens to its last eight weeks, what is counted, who can see it, and the records behind it.
4. Any signed thank-you from the last 90 days.
5. Choose what shows: up to ten for a chief or the superintendent. Clearing the choice brings the starting set back.

| Who | Starts with |
|---|---|
| Staff | Four: the work of their job, then the department number it adds up to, then what every employee has |
| Department and campus leaders | Six: the department's or campus's numbers, and one of their own |
| Chiefs and the superintendent | Nine, a turn for each department they lead; ten at most |

## Never blank
A measure with nothing to count yet is not shown as a zero. The next one in the person's list takes its place. Every
employee has the measures in `core.everyone` (training, papers to sign, credentials, timesheets, requests), which
can't be left out by a district. `core/tests/goal_dashboards_demo.test.sql` opens the Dashboard of every active person
in the demo and fails if one has fewer than three.

## Who sees whose numbers
- A person's own numbers are shown to that person. No function returns them to anyone else, and nothing ranks people.
- A leader sees totals for the department or campus, and the records they could already open.
- Personal numbers are worked out from the records when the page opens and kept in no table.
- All staff can read the goals and the targets.

## How it encourages
The choices rest on research read for this work (feedback and goals, monitoring, ranking, awards).

| Choice | Why |
|---|---|
| Compared with the person's own last four weeks, not with coworkers | Feedback that shows change since last time works better; ranking helped in some places and hurt in others |
| Leads with what improved, and one next step | Feedback aimed at the task helps; feedback aimed at the person can hurt |
| A person's own number is never red | A discouraging message lowered performance in the largest review |
| Plain words on what is counted and who sees it | Open monitoring is accepted better; monitoring alone did not raise performance |
| No points, badges, streaks or leaderboards | Attendance awards and streaks can backfire |
| Quality beside speed: repairs and tickets that stayed fixed for two weeks | People hurry when only speed is counted |
| A signed thank-you from a leader to one person on their team, about one thing, once a day at most (0384) | Thanks from a named person helps people feel valued; automatic or constant praise fades. Nobody else reads it, and nothing counts who gets them |
| Fewer than ten behind a share shows "6 of 7", and fewer than five claims no direction | A percent of a few swings on one record |

## Left out on purpose

| Not measured | Why |
|---|---|
| A person's absences or leave | Federal rule on family and medical leave, 29 CFR part 825 (counsel to confirm); a coverage total is used instead |
| A teacher's discipline referrals | Educ. Code 21.352(a-1) |
| Appraisal ratings, or anything written to one | Elevate scores no one; Educ. Code 21.355 |
| Counts of students in special education | The State may not use them as a measure, and a goal either way could harm a child |
| Injuries or claims by person | Discourages reporting |
| Test scores beside a teacher's name | Small groups swing, and the person controls part of it |
| Phone, location, idle time or sign-in counts | Watching people, not results |

## Limits
- On-time work is counted from the deadline each stack already sets. A wait for a part or a requester still counts, and
  the measure says so.
- Classroom totals (graded on time, turned in) show once a principal has acknowledged the student records notice
  (0224). The rule is not bypassed.
- "Stayed fixed" counts only repairs and tickets that name a piece of equipment or a room.
- Class rolls count a school day with students enrolled in the class. A day the teacher was out is left out.
- A leader with one person in the department sees a total that is that person's number.

## For counsel, before a district uses it
Nothing below is switched on by this work.

1. Whether a teacher's automatic number is a document evaluating a teacher (Educ. Code 21.355), and whether a target or a
   color beside it changes that.
2. Which chiefs and directors are administrators under that section, and what protects other employees' numbers.
3. Whether a number worked out on demand and not stored is maintained for a records request.
4. Whether a target used in an appraisal must first be adopted as an appraisal criterion.
5. When the ten working days in 19 TAC chapter 150 start, if a supervisor may open the number any day.
6. Whether a written thank-you to a teacher is a document evaluating that teacher, and how long to keep one.
7. The rule text shown beside six measures: change orders, late payment, records requests, door inspections, drills.

## Adding measures from a new stack
1. In the stack's migration, insert the goal into `goal_library` if it is new, and each measure into `measure_library`
   with the id `<module>.<name>:<key>`.
2. Write one function for the provider: `f(p_args jsonb)` returning the `measure` shape in `_provider_shape`
   (`key, who, num, base, was, target, label, next, link`). It answers for the signed-in person only, by the stack's
   own rules, writes nothing, and takes its period from `_measure_window(p_args)`.
3. Register it: `_register_provider('measure', '<module>.<name>', '<module>', 'f(jsonb)', 'Label')`.
4. Revoke it from public, anon and authenticated, and end with `select _hand_functions_to_app();`.
5. `who` is null for the person's own number, and the department's or campus's name for a total. `next` names one record
   to start with and never another employee.

Core does the rest: the goal, the comparison, the target, the starting set and both screens.

## Starting measures by job
From the demo district, with its sample records. A star marks the person's own work. A district's own starting sets
follow the same order, and skip a measure with nothing to count.

#### Chiefs and the superintendent (up to nine to start, ten at most)

| Job | Starting measures |
|---|---|
| Chief Academic Officer | State reading assessment, percent at Meets or above (%); Attendance rate; Student work graded on time; Feedback shared on time; Attendance rate, year to date (%); Students missing a tenth of the year; Assignments turned in; Educators with a goal agreed; Sign-in sheets against grade 8 enrollment (%) |
| Chief Financial Officer | State reading assessment, percent at Meets or above (%); Invoices paid on time; Problems stopping a pay run; Timesheets approved for last week; Days from request to order; Grant requirements with accepted proof; Attendance rate, year to date (%); Unpaid past the prompt-payment day; Vendors with their paperwork on file |
| Chief Human Resources Officer | Positions filled; Absences covered by a substitute; Credentials expired or about to expire; New-hire steps done on time; Days a job has been open; Staff with a clear background check; Leave requests waiting for a decision; Timesheets approved for last week; Attendance rate |
| Chief Operations Officer | Weekly door inspections done; Repairs finished on time; Routes with a driver and a bus today; Projects within budget; Electricity against the same months last year; Days to answer a request; Drills done this semester; Equipment with its upkeep on schedule; Pre-trip inspections done |
| Chief Technology Officer | Tickets resolved on time; Network equipment working; Security requirements with current proof; Days to resolve a ticket; Tickets past their time; Attendance rate; Tickets that stayed fixed; Tickets waiting for someone; Network alerts nobody has picked up |
| Superintendent | State reading assessment, percent at Meets or above (%); Attendance rate; Positions filled; Absences covered by a substitute; Feedback shared on time; Weekly door inspections done; Repairs finished on time; Routes with a driver and a bus today; Invoices paid on time |

#### Department and campus leaders (six to start)

| Job | Starting measures |
|---|---|
| Accounts Payable Manager | Invoices paid on time; Unpaid past the prompt-payment day; Days to pay an invoice; Invoices held by a problem; Bank statements reconciled; Money decisions waiting on me* |
| Assistant Principal | Weekly door inspections done; How clean my campus is; Registrations waiting; Attendance rate; Drills done this semester; Visits I shared* |
| Board Secretary | Board office deadlines past due; Agenda items ready for the next meeting; Board directions past their date; Policies reviewed on schedule; Attendance rate; Money decisions waiting on me* |
| Custodial Supervisor, Director of Maintenance | Repairs finished on time; Repairs that stayed fixed; Past deadline; Areas at their cleanliness target; Days to finish a work order; Money decisions waiting on me* |
| Director of Communications | Messages that reached people; Messages sent in every district language; Messages waiting for approval; Attendance rate; Money decisions waiting on me*; Messages I wrote that were sent* |
| Director of Construction, Project Manager | Projects within budget; Change orders, as a share of the contracts; Questions answered by their due date; Questions and submittals past due; Days to approve a pay application; Money decisions waiting on me* |
| Director of Educator Effectiveness | Feedback shared on time; Educators with a goal agreed; Attendance rate; Money decisions waiting on me*; My required training done*; Papers waiting for my signature* |
| Director of Facility Rentals | Days to answer a request; Requests waiting for an answer; Coming events paid in full; Rental income; Attendance rate; Money decisions waiting on me* |
| Director of Federal Programs | Plan steps done; Grant requirements with accepted proof; State reading assessment, percent at Meets or above (%); Attendance rate, year to date (%); Files waiting for review; Money decisions waiting on me* |
| Director of Human Resources | Positions filled; Timesheets approved for last week; Credentials expired or about to expire; Leave requests waiting for a decision; Absences covered by a substitute; Money decisions waiting on me* |
| Director of Payroll, Payroll Manager | Timesheets approved for last week; Problems stopping a pay run; Pay adjustments waiting for a decision; Attendance rate; Paychecks voided; Money decisions waiting on me* |
| Director of Planning and Accountability | Plan steps done; State reading assessment, percent at Meets or above (%); Attendance rate, year to date (%); Progress reviews filed; Attendance rate; Money decisions waiting on me* |
| Director of Safety and Security | Weekly door inspections done; Drills done this semester; Door problems still open; Audit findings past their date; Attendance rate; Money decisions waiting on me* |
| Director of Student Services | Registrations waiting; Attendance rate; Absence notes waiting; Class rolls taken the same day; Student work graded on time; Money decisions waiting on me* |
| Director of Technology | Tickets resolved on time; Tickets that stayed fixed; Tickets past their time; Network equipment working; Days to resolve a ticket; Money decisions waiting on me* |
| Director of Transportation | Routes with a driver and a bus today; Pre-trip inspections done; Drivers with current credentials; Riders waiting to be confirmed; Attendance rate; Money decisions waiting on me* |
| Energy Manager | Electricity against the same months last year; Energy cost against budget; Energy problems still open; What the open problems cost each month; Flagged bills waiting for a look; Money decisions waiting on me* |
| General Counsel | Court orders waiting to be read; Legal holds reviewed on schedule; Contracts waiting for review; Attendance rate; My required training done*; Papers waiting for my signature* |
| Principal | Weekly door inspections done; How clean my campus is; Registrations waiting; Attendance rate; Drills done this semester; Applicants waiting for my review* |
| Public Information Officer | Records requests answered in time; Department searches past their date; Open records requests; Attendance rate; Money decisions waiting on me*; My required training done* |
| Purchasing Manager | Days from request to order; Orders out more than 30 days; Vendors with their paperwork on file; Contracts ending in 90 days; Stock items at or below their reorder point; Money decisions waiting on me* |

#### Staff (four to start)

| Job | Starting measures |
|---|---|
| AP Clerk | Days for me to enter an invoice*; Invoices I entered*; Invoices paid on time; My required training done* |
| Administrative Assistant, Student Services Coordinator | Registrations waiting; Attendance rate; My required training done*; Papers waiting for my signature* |
| Appraisal Specialist | Feedback shared on time; Educators with a goal agreed; My required training done*; Papers waiting for my signature* |
| Attendance Clerk | Family notes I answered*; Registrations waiting; Attendance rate; My required training done* |
| Board Services Specialist | Board items I owe*; Board office deadlines past due; Agenda items ready for the next meeting; My required training done* |
| Bus Aide, Routing Specialist | Routes with a driver and a bus today; Pre-trip inspections done; My required training done*; Papers waiting for my signature* |
| Bus Driver | Bus problems I reported*; My pre-trip inspections*; My post-trip checks*; Routes with a driver and a bus today |
| Buyer | Days from request to order; Orders out more than 30 days; My required training done*; Papers waiting for my signature* |
| Cafeteria Worker | Attendance rate; My required training done*; Papers waiting for my signature*; My timesheets sent on time* |
| Communications Specialist | Messages I wrote that were sent*; Messages that reached people; Messages sent in every district language; My required training done* |
| Construction Inspector | Projects within budget; Change orders, as a share of the contracts; My required training done*; Papers waiting for my signature* |
| Counselor | Attendance rate; Students missing a tenth of the year; My required training done*; Papers waiting for my signature* |
| Custodian | How clean my campus is; Attendance rate; My required training done*; My timesheets sent on time* |
| Energy Specialist | Energy problems I closed*; Electricity against the same months last year; Energy cost against budget; My required training done* |
| Federal Programs Coordinator | Plan steps done; Grant requirements with accepted proof; My required training done*; Papers waiting for my signature* |
| Field Technician, Network Administrator | My tickets resolved on time*; My tickets that stayed fixed*; My tickets past their time*; Tickets resolved on time |
| HR Clerk, HR Specialist | New-hire steps I finished*; Positions filled; Timesheets approved for last week; My required training done* |
| HVAC Technician | My repairs finished on time*; My repairs that stayed fixed*; My repairs past their deadline*; Repairs finished on time |
| Help Desk Clerk | Tickets I logged*; Tickets resolved on time; Tickets that stayed fixed; My required training done* |
| Instructional Aide | Attendance rate; My required training done*; My timesheets sent on time*; Papers waiting for my signature* |
| Instructional Coach | People I coach who had a visit*; Visits I shared*; My feedback shared on time*; Attendance rate |
| Lead Custodian | How clean my campus is; Attendance rate; My required training done*; My credentials that are current* |
| Paralegal | Attendance rate; My required training done*; Papers waiting for my signature* |
| Payroll Specialist | Pay runs I moved forward*; Timesheets approved for last week; Problems stopping a pay run; My required training done* |
| Planning Specialist | My plan steps done*; My grant files sent in*; Plan steps done; My required training done* |
| Records Specialist | Requests I am coordinating*; Records requests answered in time; Department searches past their date; My required training done* |
| Rentals Coordinator | Days to answer a request; Requests waiting for an answer; My required training done*; Papers waiting for my signature* |
| Safety Specialist | Door inspections I did*; Weekly door inspections done; Drills done this semester; My required training done* |
| Substitute | Days I covered a class*; Jobs I took and kept*; Jobs open to me now*; Absences covered by a substitute |
| System Architect | Staff with a role in the system; System Architects named; Departures with access still to close; Days since the last good backup |
| Teacher and Coach, PE, Teacher, Special Education | Attendance rate; My required training done*; My credentials that are current*; Requests on my plate past their date* |
| Teacher, Biology, Teacher, English 6, Teacher, Grade 3, Teacher, Kindergarten, Teacher, Math 7, Teacher, U.S. History | My grading done on time*; Class rolls taken the same day*; Work waiting past the grading window*; Attendance rate |
| Teacher, Chemistry, Teacher, Grade 4, Teacher, Math 8, Teacher, Science 8 | Attendance rate; My required training done*; My credentials that are current*; Papers waiting for my signature* |
| Technology Purchasing Specialist | Tickets resolved on time; Tickets that stayed fixed; My required training done*; Papers waiting for my signature* |

## Every measure
A star marks the person's own work.

#### We do what our improvement plans promise

| Measure | How it is counted | Target | Can the person move it |
|---|---|---|---|
| Plan steps done | Action steps in the approved plans that are due by today, and how many are done. | Leader sets it | Yes |
| Improvement plan objective | The latest measurement recorded for this objective, against where it started and the plan's target. The plan says how it is measured. | The plan's own target | Partly |
| Progress reviews filed | Objective reviews in the windows that have opened, and how many are filed. | Leader sets it | Yes |
| My plan steps done* | Action steps you own in an approved improvement plan, and how many are done. | Leader sets it | Yes |

#### Students are here every day

| Measure | How it is counted | Target | Can the person move it |
|---|---|---|---|
| Attendance rate | School days in the last four weeks times the students enrolled on them, and how many of those days a student was here. An excused absence is still a day missed. | Leader sets it | Partly |
| Absence notes waiting | Notes families sent about an absence that nobody has decided. | Leader sets it | Yes |
| Class rolls taken the same day | School days in the last four weeks times the classes with students in them, and how many had the roll taken that day. A total, with no teacher named. | Leader sets it | Partly |
| Students missing a tenth of the year | Students enrolled at least ten days this year, and how many have been absent for a tenth of their days or more. | Leader sets it | Partly |
| Attendance rate | School days in the last four weeks times the students enrolled on them, and how many of those days a student was here. Every job in the district helps this one. | Leader sets it | Partly |
| Family notes I answered* | Notes from families you accepted or turned down in the last four weeks. A count, not a score. | None: a count for information, with no better or worse | Yes |
| Class rolls taken the same day* | School days in the last four weeks times your classes, and how many had the roll taken that day, by you or by whoever covered. A day you were out is left out. | Leader sets it | Yes |

#### Every position has a qualified person in it

| Measure | How it is counted | Target | Can the person move it |
|---|---|---|---|
| Positions filled | Positions the district means to fill, and how many have someone in them. Frozen and closed positions are left out. | Leader sets it | Partly |
| Credentials expired or about to expire | Staff credentials that have expired or end inside the district's critical window. | Leader sets it | Partly |
| Leave requests waiting for a decision | Leave requests nobody has approved or denied. How much leave anyone takes is never a measure. | Leader sets it | Yes |
| New-hire steps done on time | Onboarding steps that were due this school year, and how many were done by their date. | Leader sets it | Partly |
| Positions filled at my campus | Your campus's positions, and how many have someone in them. Frozen and closed positions are left out. | Leader sets it | Partly |
| Days a job has been open | For jobs open now: from the day the job opened to today, on average. | Leader sets it | Partly |
| Staff with a clear background check | Active employees, and how many have a cleared background check on record. | Leader sets it | Yes |
| Applicants waiting for my review* | Applicants for the jobs you are hiring for that are at the manager's step. | Leader sets it | Yes |
| New-hire steps I finished* | Onboarding steps you completed in the last four weeks. A count, not a score. | None: a count for information, with no better or worse | Yes |

#### Students know how they are doing and what to do next

| Measure | How it is counted | Target | Can the person move it |
|---|---|---|---|
| Student work graded on time | Work graded in the last four weeks, and how much of it was graded inside the district's grading window. A total, with no teacher named. | Leader sets it | Partly |
| Assignments turned in | Online assignments due in the last four weeks, and how many of them students turned in. | Leader sets it | Partly |
| Progress notices a parent has answered | Progress notices sent home this school year, and how many a parent has signed or answered. | Leader sets it | Partly |
| My grading done on time* | Work you graded in the last four weeks, and how much of it was graded inside the district's grading window. | Leader sets it | Yes |
| Work waiting past the grading window* | Pieces of student work in your classes that have waited longer than the district's grading window. | Leader sets it | Yes |
| Work turned in, in my classes* | Online assignments due in the last four weeks, and how many of them students turned in. | Leader sets it | Partly |
| Grades I gave with a comment* | Grades you gave in the last four weeks, and how many had a written comment for the student. | Leader sets it | Yes |

#### Every class has an adult in the room

| Measure | How it is counted | Target | Can the person move it |
|---|---|---|---|
| Absences covered by a substitute | Substitute jobs that have started in the last four weeks, and how many were filled. Jobs marked as needing no substitute are left out. | Leader sets it; published middle figure 77 | Partly |
| Sub jobs still open this week | Substitute jobs starting in the next seven days with nobody in them. | Leader sets it | Partly |
| Days I covered a class* | Substitute jobs you took this school year that have started. | None: a count for information, with no better or worse | Yes |
| Jobs I took and kept* | Substitute jobs you accepted this school year, and how many you kept. The day of an emergency is yours to explain, and nobody else sees this number. | Leader sets it | Partly |
| Jobs open to me now* | Substitute jobs you have been offered that are still open. | None: a count for information, with no better or worse | Yes |

#### Every educator gets useful feedback and a plan to grow

| Measure | How it is counted | Target | Can the person move it |
|---|---|---|---|
| Feedback shared on time | Classroom visits in the last four weeks, and how many were shared with the educator within the district's number of days. No educator or observer is named. | Leader sets it | Partly |
| Educators with a goal agreed | Appraisals open this year, and how many have a goal the educator and appraiser agreed. No one is named and no rating is read. | Leader sets it | Partly |
| People I coach who had a visit* | Educators you are coaching now, and how many had a visit or a conversation with you in the last four weeks. | Leader sets it | Yes |
| Visits I shared* | Classroom visits and coaching conversations you shared with the educator in the last four weeks. A count, not a score. | None: a count for information, with no better or worse | Yes |
| My feedback shared on time* | Your visits in the last four weeks, and how many you shared within the district's number of days. A visit still inside that time is left out. | Leader sets it | Yes |
| Educators I appraise with a goal agreed* | Educators whose appraisal you are doing this year, and how many have agreed a goal with you. | Leader sets it | Yes |
| Steps done in my growth plan* | Steps in your own open growth plan, and how many you have marked done. It is yours, and it is not a rating. | Leader sets it | Yes |

#### Every campus is ready for an emergency

| Measure | How it is counted | Target | Can the person move it |
|---|---|---|---|
| Weekly door inspections done | Full school weeks in the last four and the campuses in use, and how many have an exterior door inspection done during school hours. | Set by rule. the exterior doors are inspected at least once every school week (19 TAC 103.1215). | Yes |
| Drills done this semester | The drills each campus owes this semester, and how many are done. | Set by rule. the State sets the drills each campus holds every semester (19 TAC 103.1209). | Yes |
| Door problems still open | Door problems reported or in repair, or fixed and not checked again. A problem found is good news; one left open is not. | Leader sets it | Partly |
| Audit findings past their date | Open safety audit findings past the date to correct them. | Leader sets it | Partly |
| Door inspections I did* | Door inspections you recorded in the last four weeks. A count, not a score. | None: a count for information, with no better or worse | Yes |
| Repairs I checked again* | Fixed doors you checked again in the last four weeks. | None: a count for information, with no better or worse | Yes |

#### Buildings are safe, clean and ready for class

| Measure | How it is counted | Target | Can the person move it |
|---|---|---|---|
| How clean my campus is | At your campus's latest cleanliness inspection, the areas at the level the district expects or better. It is the campus's number, not one person's. | Leader sets it | Yes |
| Repairs finished on time | Corrective work orders finished in the last four weeks, and how many were finished by the deadline for their priority. | Leader sets it | Yes |
| Past deadline | Repairs still open after the deadline for their priority. | Leader sets it | Yes |
| Repairs that stayed fixed | Repairs on named equipment or in a named room, finished between two and six weeks ago, and how many had no new request for the same thing within two weeks. | Leader sets it | Partly |
| Areas at their cleanliness target | At each campus's latest cleanliness inspection, the areas at the level the district expects or better. | Leader sets it | Yes |
| Days to finish a work order | From the day a work order is sent in to the day it is completed, on average, for those completed in the last four weeks. | Leader sets it; published middle figure 26.2 | Partly |
| Campuses inspected on schedule | Campuses with a cleanliness inspection inside the district's number of days. | Leader sets it | Yes |
| Equipment with its upkeep on schedule | Equipment with a preventive maintenance schedule, and how much of it is not past its date. | Leader sets it | Yes |
| Waiting to be assigned | Open work orders nobody has yet. | Leader sets it | Yes |
| Open work orders | Every work order that is not completed. | None: a count for information, with no better or worse | Partly |
| Cleanliness level, campus average | The average of each campus's latest inspection, on the five-level scale: 1 is the cleanest and 5 the least clean. | Leader sets it | Yes |
| Emergency and high priority | Open work orders marked Emergency or High. | None: a count for information, with no better or worse | Partly |
| My repairs finished on time* | Repairs assigned to you that you finished in the last four weeks, and how many made the deadline for their priority. | Leader sets it | Partly |
| My repairs that stayed fixed* | Repairs you finished on named equipment or in a named room, between two and six weeks ago, and how many had no new request for the same thing within two weeks. Old equipment can fail again after a good repair. | Leader sets it | Partly |
| My repairs past their deadline* | Repairs assigned to you that are still open after their deadline. | Leader sets it | Partly |
| Jobs I finished* | Every work order assigned to you that was completed in the last four weeks. A count, not a score: one hard job can take the place of ten easy ones. | None: a count for information, with no better or worse | Yes |

#### Every rider gets to school safely and on time

| Measure | How it is counted | Target | Can the person move it |
|---|---|---|---|
| Routes with a driver and a bus today | Active routes with an active driver, or a substitute for today, and a bus in service. | Leader sets it | Yes |
| Pre-trip inspections done | School days in the last four weeks times the active routes, and how many have a pre-trip inspection on record. | Leader sets it | Yes |
| Drivers with current credentials | Active drivers who hold every credential the district requires, none of it expired. | Leader sets it | Partly |
| Runs on time | Runs followed by bus location in the last four weeks, and how many were not marked late. Only runs with location turned on are counted. | Leader sets it | Partly |
| Riders waiting to be confirmed | Riders whose right to ride a person still has to confirm. | Leader sets it | Yes |
| My pre-trip inspections* | School days in the last four weeks since your first inspection, and how many have your pre-trip on record. A day off is not held against you: tell Transportation if one shows as missing. | Leader sets it | Partly |
| My post-trip checks* | Days you did a pre-trip in the last four weeks, and how many also have your post-trip check, the walk to the back of the bus. | Leader sets it | Yes |
| Bus problems I reported* | Inspection items you marked as not right in the last four weeks. Finding a problem before the run is the job, so more is never worse. | None: a count for information, with no better or worse | Yes |

#### Every bill is paid right and on time

| Measure | How it is counted | Target | Can the person move it |
|---|---|---|---|
| Invoices paid on time | Invoices paid in the last four weeks, and how many were paid by the district's prompt-payment day, counted from the later of the invoice date and the day it was received. | Leader sets it | Partly |
| Unpaid past the prompt-payment day | Invoices not paid yet that are past the district's prompt-payment day. | Set by rule. interest starts once a payment is overdue (Gov't Code ch. 2251), so none should be. | Yes |
| Days to pay an invoice | From the day an invoice is received to the day it is paid, on average, for those paid in the last four weeks. | Leader sets it; published middle figure 8.6 | Partly |
| Invoices held by a problem | Invoices with a match exception, a possible duplicate, or waiting on a receipt. | Leader sets it | Yes |
| Bank statements reconciled | Bank statements from the last 90 days, and how many have a signed reconciliation. | Leader sets it | Yes |
| Days for me to enter an invoice* | From the day an invoice was received to the day you entered it, on average. | Leader sets it | Yes |
| Money decisions waiting on me* | Requisitions, invoices, payment runs, transfers and entries only you or someone in your place can move. | Leader sets it | Yes |
| Invoices I entered* | Invoices you entered in the last four weeks. A count, not a score. | None: a count for information, with no better or worse | Yes |

#### Everyone is paid the right amount, on the right day

| Measure | How it is counted | Target | Can the person move it |
|---|---|---|---|
| Timesheets approved for last week | Timesheets for the last full work week, and how many a supervisor has approved. | Leader sets it | Partly |
| Problems stopping a pay run | Problems on a pay run that is not released yet and that must be cleared first. | Leader sets it | Yes |
| Paychecks voided | Paychecks issued this school year, and how many were voided. Reporting an error is right, so this is never shown for one person. | Leader sets it | Partly |
| Pay adjustments waiting for a decision | One-time pay adjustments nobody has approved yet. | Leader sets it | Yes |
| Pay runs I moved forward* | Pay runs you drafted, approved or released in the last four weeks. A count, not a score. | None: a count for information, with no better or worse | Yes |

#### Technology works when teachers and students need it

| Measure | How it is counted | Target | Can the person move it |
|---|---|---|---|
| Tickets resolved on time | Technology tickets resolved in the last four weeks, and how many were resolved by the time set for their priority. | Leader sets it | Yes |
| Tickets past their time | Open tickets past the time set for their priority. | Leader sets it | Yes |
| Tickets that stayed fixed | Tickets on a named device or in a named room, resolved between two and six weeks ago, and how many had no new ticket for the same thing within two weeks. | Leader sets it | Partly |
| Network equipment working | Monitored switches, access points and other network equipment that answer right now. | Leader sets it | Partly |
| Days to resolve a ticket | From the day a ticket is opened to the day it is resolved, on average. | Leader sets it | Partly |
| Tickets waiting for someone | Open tickets nobody has yet. | Leader sets it | Yes |
| Network alerts nobody has picked up | Critical or major network problems that are still going on and that no one has acknowledged. | Leader sets it | Yes |
| Security requirements with current proof | Cybersecurity requirements on the district's list with proof on file that has not expired. | Leader sets it | Yes |
| Technology orders waiting more than two weeks | Approved technology purchases with an order out for more than two weeks and nothing received. | Leader sets it | Partly |
| Open tickets | Every ticket not resolved or closed. | None: a count for information, with no better or worse | Partly |
| My tickets resolved on time* | Tickets assigned to you that were resolved in the last four weeks, and how many made the time set for their priority. | Leader sets it | Partly |
| My tickets that stayed fixed* | Tickets you resolved on a named device or in a named room, between two and six weeks ago, and how many had no new ticket for the same thing within two weeks. | Leader sets it | Partly |
| My tickets past their time* | Open tickets assigned to you that are past the time set for their priority. One waiting on a part or on the requester still counts, so check those first. | Leader sets it | Partly |
| Tickets I resolved* | Tickets assigned to you that were resolved in the last four weeks. A count, not a score. | None: a count for information, with no better or worse | Yes |
| Tickets I logged* | Tickets you entered for the people who called or came by in the last four weeks. A count, not a score. | None: a count for information, with no better or worse | Yes |

#### Building projects finish on time and within budget

| Measure | How it is counted | Target | Can the person move it |
|---|---|---|---|
| Projects within budget | Projects whose commitments and spending so far fit the approved budget. | Leader sets it | Partly |
| Change orders, as a share of the contracts | Approved change orders against the original amount of the active construction contracts. | Set by rule. a contract of $1 million or more may not grow by more than 25% through change orders (Educ. Code 44.0411). Normal practice is far below that. | Partly |
| Questions answered by their due date | Contractor questions (RFIs) answered this school year, and how many were answered by the date they were due. | Leader sets it | Partly |
| Questions and submittals past due | Open RFIs and submittals past their due date, whoever has them. | Leader sets it | Partly |
| Days to approve a pay application | From the day a contractor submits it to the day the district approves it, on average, this school year. | Leader sets it | Yes |
| Past due on my projects* | Open RFIs and submittals past their due date on the projects you manage. | Leader sets it | Partly |
| My projects within budget* | The projects you manage whose commitments and spending so far fit the approved budget. | Leader sets it | Partly |

#### Buildings use less energy, and every bill is right

| Measure | How it is counted | Target | Can the person move it |
|---|---|---|---|
| Electricity against the same months last year | Electricity on the last three months of bills, as a share of the same months a year before. Under 100% means less was used. It is not adjusted for weather. | Leader sets it | Partly |
| Energy cost against budget | Utility bills this fiscal year as a share of the budget for the same months. Under 100% is under budget. | Leader sets it | Partly |
| Energy problems still open | Energy problems the system found that nobody has resolved or dismissed. | Leader sets it | Yes |
| What the open problems cost each month | The estimated monthly cost of the energy problems still open. An estimate, not a bill. | Leader sets it | Yes |
| Flagged bills waiting for a look | Utility bills the checks flagged that nobody has reviewed. | Leader sets it | Yes |
| Energy problems I closed* | Energy problems you resolved or dismissed in the last four weeks. A count, not a score. | None: a count for information, with no better or worse | Yes |

#### The community can use our buildings, and gets a quick answer

| Measure | How it is counted | Target | Can the person move it |
|---|---|---|---|
| Days to answer a request | From the day a request comes in to the day it is approved or denied, on average, for those decided in the last four weeks. | Leader sets it | Yes |
| Requests waiting for an answer | Rental requests nobody has approved or denied. | Leader sets it | Yes |
| Coming events paid in full | Approved events in the next 30 days with a price, and how many are paid. | Leader sets it | Partly |
| Rental income | Payments received for facility rentals in the last four weeks. | Leader sets it | Partly |
| Requests I answered* | Rental requests you approved or denied in the last four weeks. A count, not a score. | None: a count for information, with no better or worse | Yes |

#### Families hear from us first, in a language they read

| Measure | How it is counted | Target | Can the person move it |
|---|---|---|---|
| Messages that reached people | Copies sent in the last four weeks, and how many went out. A failed or skipped copy is a family with no working address. | Leader sets it | Partly |
| Messages sent in every district language | Messages and alerts sent in the last four weeks, and how many went out in every language the district uses. Practice alerts are left out. | Leader sets it | Yes |
| Messages waiting for approval | Messages written and waiting for someone to approve them. | Leader sets it | Yes |
| Messages I wrote that were sent* | Messages you wrote that went out in the last four weeks. A count, not a score. | None: a count for information, with no better or worse | Yes |

#### Families are helped the first time they ask

| Measure | How it is counted | Target | Can the person move it |
|---|---|---|---|
| Registrations waiting | Registrations families have sent in that nobody has decided. | Leader sets it | Yes |
| Records requests past their date | Requests to send or get a student's records that are open past their date. | Leader sets it | Yes |

#### Schools get what they order quickly, at a fair price

| Measure | How it is counted | Target | Can the person move it |
|---|---|---|---|
| Days from request to order | From the day a requisition is made to the day its purchase order goes out, on average, for orders sent in the last four weeks. | Leader sets it | Partly |
| Orders out more than 30 days | Purchase orders sent more than 30 days ago with nothing received. Blanket orders are left out. | Leader sets it | Partly |
| Vendors with their paperwork on file | Vendors we ordered from in the last year, and how many have every form the district requires, none expired. | Leader sets it | Yes |
| Contracts ending in 90 days | Contracts that end in the next 90 days and need a decision. | None: a count for information, with no better or worse | Yes |
| Stock items at or below their reorder point | Inventory items at a location with no more on hand than their reorder point. | Leader sets it | Yes |
| Orders I sent* | Purchase orders you issued in the last four weeks. A count, not a score. | None: a count for information, with no better or worse | Yes |

#### Grant money does what it was given for, and we can show it

| Measure | How it is counted | Target | Can the person move it |
|---|---|---|---|
| Grant requirements with accepted proof | Requirements that apply to the district's active grants, and how many have proof a second person accepted. | Leader sets it | Yes |
| Files waiting for review | Requirements a campus or office has sent in that nobody has reviewed. | Leader sets it | Yes |
| Requirements past their date | Requirements past their due date with no accepted proof. | Leader sets it | Partly |
| My grant files sent in* | Grant requirements you are responsible for, and how many you have sent in. | Leader sets it | Yes |

#### The Board has what it needs to decide

| Measure | How it is counted | Target | Can the person move it |
|---|---|---|---|
| Board office deadlines past due | Items on the Board's yearly calendar past their date and not done. | Leader sets it | Yes |
| Agenda items ready for the next meeting | Items on the next scheduled Board meeting, and how many are marked ready. | Leader sets it | Partly |
| Board directions past their date | Directions the Board gave that are past their date and not reported back or done. | Leader sets it | Partly |
| Policies reviewed on schedule | Local policies and regulations in force with a review date, and how many are not past it. | Leader sets it | Yes |
| Board items I owe* | Board directions and calendar items you are responsible for that are due in the next 30 days or are late. | Leader sets it | Yes |

#### The public gets its records on time

| Measure | How it is counted | Target | Can the person move it |
|---|---|---|---|
| Records requests answered in time | Requests received this school year whose 10th business day has been met or has passed, and how many were met. | Set by rule. records are given, or the requestor told in writing, within 10 business days (Gov't Code 552.221, 552.301). | Yes |
| Department searches past their date | Departments asked to search for records that are past the date they were given. | Leader sets it | Partly |
| Open records requests | Requests that are not closed or withdrawn. | None: a count for information, with no better or worse | Partly |
| Requests I am coordinating* | Open records requests you coordinate. | None: a count for information, with no better or worse | Partly |
| Records searches I owe* | Searches for public records assigned to you and not certified yet. | Leader sets it | Yes |

#### The district keeps its legal promises

| Measure | How it is counted | Target | Can the person move it |
|---|---|---|---|
| Court orders waiting to be read | Court orders on file for a student that nobody has reviewed. | Leader sets it | Yes |
| Legal holds reviewed on schedule | Active legal holds, and how many are not past their review date. | Leader sets it | Yes |
| Contracts waiting for review | Contracts sent for review before signature that nobody has decided. | Leader sets it | Yes |

#### Everyone is trained, qualified and ready for the job

| Measure | How it is counted | Target | Can the person move it |
|---|---|---|---|
| My required training done* | The training your job requires this school year, and how much of it is on record as done. | Leader sets it | Yes |
| My credentials that are current* | The certificates and licenses on your file, and how many have not expired. | Leader sets it | Yes |
| My timesheets sent on time* | Work weeks that ended in the last four weeks, and how many of your timesheets were sent within two days. | Leader sets it | Yes |
| Requests on my plate past their date* | Records requests, Board questions and other tasks assigned to you that are not finished and are past their date. | Leader sets it | Yes |
| Problems I reported that got fixed* | Work orders and technology tickets you sent in this school year, and how many are finished. Reporting early is what gets things fixed. | Leader sets it | Partly |
| Papers waiting for my signature* | Forms and agreements sent to you to sign that you have not signed yet. | Leader sets it | Yes |

#### The system is safe and set up for the people who use it

| Measure | How it is counted | Target | Can the person move it |
|---|---|---|---|
| Staff with a role in the system | Active staff, and how many have a role in a department or a campus, or run one. Someone with no role sees only their own file. | Leader sets it | Yes |
| System Architects named | People named as System Architect, so the district is never locked out. The superintendent's backup sign-in is not counted. | Set by rule. at least two people, so one absence never locks the district out. | Yes |
| Departures with access still to close | People whose last day has passed and whose departure is not finished. | Leader sets it | Yes |
| Days since the last good backup | Days since a backup finished and could be downloaded. | Leader sets it | Yes |
