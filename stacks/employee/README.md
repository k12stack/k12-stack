# Employee Stack

Every campus employee's day: pay, TRS service, paydays and pay stubs, leave, absences with a substitute, the time clock, required training and certificates, plus the substitute side (calendar, availability, one-tap accept). App id `campus` and database module `employee` keep their older names. Built in `0061`–`0066`; renamed and moved under the CHRO's suggested office in `0096`. Screens in `app/pages/campus.js`.

## Rules
- A principal or assistant principal approves absences for their campus; nobody approves their own (`approve_absence`, `authorize('people.absence.approve', ...)`).
- Substitute jobs go first come, first served by text or email (`sub_offers`, `sub_accept`); the sweep (`sub_sweep`, every 5 minutes) moves unfilled jobs along.
- The Employee Stack can't read a student record. Student capabilities belong to the Student Records Stack (`0103`).
- Rules cited in the migrations: TEC 22.003(b) (leave), TEC 22.0834 (substitute background checks), TEC 38.0041 (required training), Gov't Code 2054.5191 (cybersecurity training).

## Data
`sub_profiles`, `sub_unavailable`, `sub_favorites`, `sub_jobs`, `sub_offers`, `sms_outbox`; `pay_stubs`; `training_requirements`, `training_records`; integrations (`integration_connectors`, `org_integrations`, `sync_runs`). People, positions, leave and absences are the Human Resource Stack's tables; this stack works on them through server functions.

## Events
Publishes the substitute events (`student.sub.assigned`, `student.sub_job.filled` and others — the `student.` prefix is older than the split and is kept for now; see `docs/backlog.md`). Uses the Human Resource Stack's absence and leave functions.

A substitute's day confirmed by the campus office or HR (`confirm_sub_day`, 0322) goes to payroll as `people.extra_pay.approved`; undoing it
sends `people.extra_pay.reversed`.

## Screens for supervisors
My team (0323) is shown to anyone who supervises people through HR's positions, or runs someone's second job: weeks to approve, second job
hours, extra duty, grant time records and who is on the clock. Subs lists each substitute's days to confirm for pay.

## Settings
`subs_pay_account`: the account that pays substitutes. Blank uses the absent person's own account.

## Tests
`tests/employee_demo.test.sql`, on the demo district: a teacher can't approve an absence and the refusal is logged; the wall holds; the principal's campus overview answers.

## Used by itself (0520)
While the Human Resource Stack is off, one permission, `campus.desk.manage` ("Set up leave, substitutes and calendars"), stands in for the few HR
decisions this stack can't work without: work calendars, positions, who holds each one, leave balances, substitutes, required training, and the
settings group Leave and substitutes. Its Director has it, and the System Architect may give it to anyone in Core › Access. It opens no pay, pay
stub, contract, certificate or discipline record, nobody uses it on their own leave, and it stops the moment Human Resource is turned on
(`_desk_on()`). Settings and Import show in this stack's menu only to someone who has it. `tests/employee_alone_demo.test.sql`.
