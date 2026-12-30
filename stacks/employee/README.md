# Employee Stack

Every campus employee's day: pay, TRS service, paydays and pay stubs, leave, absences with a substitute, the time clock, required training and certificates, plus the substitute side (calendar, availability, one-tap accept). App id `campus` and database module `employee` keep their older names. Built in `0061`–`0066`; renamed and moved under the CHRO's suggested office in `0096`. Screens in `app/pages/campus.js`.

## Rules
- A principal or assistant principal approves absences for their campus; nobody approves their own (`approve_absence`, `authorize('people.absence.approve', ...)`).
- No substitute is offered or can accept a job without a cleared fingerprint check (`_sub_hold`, 0782): dated on or before the job's first day, and no older than
  `hr_clearance_valid_days` when a district sets it. A campus stops offers to one substitute with a reason, and undoes it (`sub_keep_away`). Days to confirm,
  and what a substitute has earned, leave out the school calendar's holidays and closures and any day marked as not worked.
- Substitute jobs go first come, first served by email (`sub_offers`, `sub_accept`), with a notice in the app and on the phone for a sub who signs in
  (`subs_notices_on`). The favorites have first look; then `_sub_dispatch` tells everyone else who can take the job, `subs_group_size` at a time and
  `subs_group_minutes` apart, sooner when a whole group passes, until someone takes it (0808). The sweep (`sub_sweep_all`, every 5 minutes) sends the next
  group and marks a job nobody took as Unfilled. A job that starts today goes to everyone at once. The text message path is there; no provider is set.
- Required training is told, not only shown (0809, `_daily_training_notices`): when it is asked of someone, `training_remind_days` before it is due, once
  when it is past due, and each week to a supervisor whose own staff are past due. A past due notice only follows one sent before the date. `training_notices` keeps
  what each person was told; `training_notices_on` turns it off.
- **Training** (0835) has the sessions to sign up for, sign-in on the day, credit hours, a transcript to print, and, for a supervisor, which of their staff still owe a
  required training. The rules are in `../people/README.md`; the checks in `../people/tests/training_sessions.test.sql` and `training_who.test.sql`.
- The Employee Stack can't read a student record. Student capabilities belong to the Student Records Stack (`0103`).
- Rules cited in the migrations: TEC 22.003(b) (leave), TEC 22.0834 (substitute background checks), TEC 38.0041 (required training), Gov't Code 2054.5191 (cybersecurity training).

## Data
`sub_profiles`, `sub_unavailable`, `sub_favorites`, `sub_jobs`, `sub_offers`, `sms_outbox`; `pay_stubs`; `training_requirements`, `training_records`; integrations (`integration_connectors`, `org_integrations`, `sync_runs`). People, positions, leave and absences are the Human Resource Stack's tables; this stack works on them through server functions.

## Events
Publishes the substitute events (`student.sub.assigned`, `student.sub_job.filled` and others — the `student.` prefix is older than the split and is kept for now; see `docs/backlog.md`). Uses the Human Resource Stack's absence and leave functions.

A substitute's day confirmed by the campus office or HR (`confirm_sub_day`, 0322) goes to payroll as `people.extra_pay.approved`; undoing it
sends `people.extra_pay.reversed`.

## My requests
What the person asked Maintenance for (0360): where each request stands, messages both ways, and Reopen within the district's days. The Work
Order Stack answers it (`my_requests`, `work_order_job`); nothing about it is kept here.

## Screens for supervisors
My team (0323) is shown to anyone who supervises people through HR's positions, or runs someone's second job: weeks to approve, second job
hours, extra duty, grant time records and who is on the clock. Subs lists each substitute's days to confirm for pay.

## My papers
What a new hire fills in and signs (0870), then their own personnel file, and a supervisor's view of the kinds of document their team lets them see. Substitutes have it too.
The rules are in the People stack's README, under New hire papers.

## Help for every employee
My tickets, How-to guides and Directory (0358, 0359; `app/staff-help.js`) are for everyone on staff but substitutes. Guides are versions
(`staff_guides`, `staff_guide_versions`, `staff_guide_marks`): a second person in the department approves one, and an approved version is never
edited. The directory (`staff_contacts`, `staff_directory_left_out`) shows work email, work phone and place; Human Resources can leave a person
out. Publishes `employee.guide.published` and `employee.guide.retired`. The tickets themselves are the Technology Stack's.

## Forms
Forms (0376; `app/forms.js`, `app/form-fill.js`) is Core's service, shown here because every employee has this stack, substitutes included.
Core keeps `forms`, `form_versions`, `form_answers` and `form_steps`; a version is approved by a second person and sealed, and an answer is never
edited. Families answer in the family portal (`app/family-forms.js`). To-dos come from `core.forms`: a form to fill in, an answer to approve, a form
to approve. Publishes `core.form.approved`, `core.form.answered` and `core.form.decided`, with ids and no names. Rules: docs/work-orders/2026-12-23-forms.md.

## Settings
`subs_pay_account`: the account that pays substitutes. Blank uses the absent person's own account.

## Tests
`../people/tests/sub_offers_everyone.test.sql`: favorites, then everyone in groups, until it is taken. `../people/tests/training_notices.test.sql`: who is told about training, and when.

`tests/directory_demo.test.sql`: who may look, what they see, who is left out, and the links to other systems.

`tests/employee_demo.test.sql`, on the demo district: a teacher can't approve an absence and the refusal is logged; the wall holds; the principal's campus overview answers.

## Used by itself (0520)
While the Human Resource Stack is off, one permission, `campus.desk.manage` ("Set up leave, substitutes and calendars"), stands in for the few HR
decisions this stack can't work without: work calendars, positions, who holds each one, leave balances, substitutes, required training, and the
settings group Leave and substitutes. Its Director has it, and the System Architect may give it to anyone in Core › Access. It opens no pay, pay
stub, contract, certificate or discipline record, nobody uses it on their own leave, and it stops the moment Human Resource is turned on
(`_desk_on()`). Settings and Import show in this stack's menu only to someone who has it. `tests/employee_alone_demo.test.sql`.
