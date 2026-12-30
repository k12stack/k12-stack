# People (Human Resource Stack)

The CHRO's stack: department `human_resources`, database module `people`, app id `hr` (migrations `0016_hr.sql` to `0022_hr_relations.sql`).
Core's `people` table stays the one copy of each person; HR adds detail tables keyed by `people.id`.

## Who decides what
HR sets the work calendar, the pay rate and who holds which position. **HR never pays anyone.** Payroll in the CFO's
Business and Finance Stack listens to HR's events and runs checks, taxes and deductions. Finance never changes a rate.

| Action | Minimum role (in Human Resources) | Rule |
|---|---|---|
| `people.credential.save` | Clerk | Clerks change only their own entries; Specialists correct anyone's |
| `people.credential.verify` | Specialist | Not whoever entered it, and not your own |
| `people.clearance.record` | Specialist | Date and result only (TEC 22.083). Also records a Do Not Hire Registry check: Not listed or Listed |
| `people.catalog.save` | Manager | Credential types |
| `people.position.save` | Manager | Position control, the subject and grades a position teaches, and a permit or waiver for the person in it |
| `people.calendar.save` | Manager | Workdays and pay dates; can't change days under approved pay |
| `people.employee.hire` | Manager | Cleared fingerprint check on file before the start date (TEC 22.0831, 22.0833) and a Do Not Hire Registry check that found the person not listed (TEC 22A.151) |
| `people.contract.save` | Manager | The employment contract (probationary, term, continuing, non-Chapter 21, at-will). Never your own |
| `people.misconduct.report` | Specialist | Start the 48-hour misconduct report, record that it was filed. The assigned investigator may start it; the Superintendent may record the filing |
| `people.employee.terminate` | Manager | Notice, the last day, End access now, and a pause. Never your own. See People leaving |
| `people.pay_rate.enter` | Specialist | Never your own pay |
| `people.pay_rate.approve` | Manager | Not whoever entered it, never your own pay |
| `people.onboarding.start` / `.complete` | Specialist / Clerk | The employee checks off their own items. A federal paper or a document to sign closes itself |
| `people.i9.name` | Director | Name the few people who see I-9 forms. Only they open, sign or send one back, and never their own |
| `people.newhire.report` | Specialist | Write down that a new hire was reported to the State |
| `people.file.add` | Clerk | Put a document in a personnel file, never your own. Managers only for a kind only managers see |
| `people.file.take_out` / `people.file.kinds` | Manager | Take one out, with a reason; the kinds, who sees each and how long it is kept |
| `people.absence.enter` | Clerk | Record an absence for someone; anyone may request their own |
| `people.absence.approve` | Manager | Or the employee's supervisor (through positions). Never your own |
| `people.leave.grant` | Specialist | The year's grants and balances carried in; the two family and medical leave notices |
| `people.leave.adjust` | Manager | Corrections with a reason; cancelling an approved absence |
| `people.time.clocks` | Manager | Register and retire kiosks |
| `people.time.correct` | Specialist | Or the employee's supervisor. Add or remove a punch with a reason; never your own; never an approved week |
| `people.time.pin` | Specialist | Reset someone's kiosk PIN (everyone sets their own) |
| `people.timesheet.approve` | Manager | Or the employee's supervisor. Never your own; only after the week ends; no missing punches |
| `people.timesheet.reopen` | Manager | Reopen an approved week; payroll is told to hold the hours |
| `people.time.jobs` | Specialist | Second jobs, pay splits, shifts, places and badges |
| `people.extra_duty.approve` | Manager | Or the employee's supervisor. Never your own, and never what you asked for |
| `people.comp.manage` / `people.comp.payout` | Specialist / Manager | Agreements and corrections; paying hours out, by someone other than whoever entered it |
| `people.grant_time.build` / `people.grant_time.confirm` | Specialist / Manager | Draft grant time records; confirm one (or the employee's supervisor), never your own |
| `people.discipline.issue` | Manager | Final warnings, suspensions, termination recommendations, rescinding, the Board's decision. A supervisor issues steps 1-2 for their own team |
| `people.er.open` | Specialist | Open an investigation; file a grievance or accommodation request for someone |
| `people.er.assign` / `people.er.close` | Manager | Assign an investigator (never the subject, the complainant or someone who reports to the subject); close with what follows |
| `people.grievance.decide` | Manager | Level One when there's no supervisor (otherwise the supervisor decides) |
| `people.grievance.board` | Director | Record the Board's decision at Level Three |
| `people.accommodation.decide` | Manager | The interactive process and the decision |

The CHRO (chief over Human Resources) passes every role check. The System Architect sets HR up but can't read HR records.

## Who can read what
- Calendars, pay dates, positions, the credential catalog: any staff member.
- Credentials, clearances, employment, assignments, onboarding: HR roles, the CHRO, the Superintendent, the person, and
  their supervisor chain (the holder of the position their position reports to, and up).
- I-9 forms: only the people named, not the CHRO or the Superintendent unless named. The new hire reads their own part. Every opening is logged (`hr_file_opens`).
- Personnel files: by kind. The person, their supervisors, Human Resources, or its managers alone. Every opening is logged, the person's own too.
- Contracts: the same readers as employment. Do Not Hire Registry checks: HR only.
- Pay rates: HR and the person only.
- Leave balances and absences, punches and timesheets: HR, the person and their supervisor chain. Kiosk PINs and keys: no one (salted hashes, read only by the server).
- Employee relations: HR (Specialist and up), the CHRO and the Superintendent see every case; an investigator sees what
  they're assigned; supervisors see their own team's discipline and the grievances they decide; employees see their own
  discipline, grievances and accommodations, never an investigation.

## Data
`credential_types`, `employee_credentials`, `credential_alerts`, `background_checks`, `work_calendars`, `calendar_workdays`,
`pay_dates`, `positions`, `position_assignments`, `hr_employees`, `pay_rates`, `onboarding_templates`, `onboarding_items`.
`employment_contracts`, `registry_checks`.
`hire_notices`, `i9_people`, `i9_forms`, `i9_parts` (sealed, never edited), `hr_file_opens`, `hire_reports`, `personnel_kinds`, `personnel_documents` (the files are in the
private store `personnel-files`, 10 MB each).
`leave_types`, `leave_ledger` (every grant, carryover, use, adjustment and reversal), `absences`.
`time_clocks`, `time_pins`, `time_badges`, `time_punches`, `timesheets`, `time_alerts`, `time_jobs`, `time_job_oks`, `pay_splits`, `work_shifts`, `time_places`,
`comp_agreements`, `comp_ledger`, `comp_payouts`, `grant_time_records`, `er_cases`, `er_notes`, `er_alerts`.
Views: `credential_status`, `position_status`, `hr_roster`, `calendar_summary`, `absence_status`, `leave_balances`, `timesheet_status`, `punch_log`, `er_case_status`.

## New hire papers (0870 to 0875)
Hiring someone starts their list on **My papers** (website and phone): the W-4, section 1 of the I-9, the numbers Payroll needs, where their pay goes, and the
district's own documents to sign. A step is an `onboarding_items` row with its kind in `paper`, so My HR and Onboarding show the same one, and it closes itself when
the thing is done. Someone put in with a first day more than 90 days ago gets no list by itself; `start_hire_papers` starts one. **New hires** shows Human Resources
what is done, late, and by whom. Documents to sign are signature templates picked for everyone, teachers, hourly or salaried staff, substitutes or one job title.

**I-9 forms** is kept apart. K12 Stack never says which papers to bring, never says whether anyone may work, and doesn't use E-Verify. The Social Security number box is left
for the paper form. **To report to the State** lists who and by when. It makes no file, because the State's layout couldn't be opened, and it never sends anything.

The I-9 and the State's list are off in a real district until counsel agrees: `_real_newhire_open()`, then the district's own switch (`hr_i9_here`, `hr_newhire_report_here`).
Notices to sign and personnel files work everywhere. The rules, their sources and the questions for counsel: `docs/counsel/payroll-and-new-hires.md`. Reminders:
`_daily_newhire_notices()`, switched by `newhire_notices_on`. The phone opens one applicant from My hiring or Hiring (0875, `hr_app_application`).

## Pay and the mid-year hire
Daily rate = full-year amount ÷ contract days on the calendar. Someone who starts after the first day is paid the daily rate
for the workdays left, spread evenly over the checks dated on or after the start date. The last check absorbs rounding.
`pay_explainer()` turns that into plain sentences the employee reads in My HR.

## Leave: what counts, what's used first, and what happens when it runs out
| Leave | Counts | Paid | Limit | Basis |
|---|---|---|---|---|
| Local sick (LSL) | workdays | from a balance, 5 a year | | DEC(LOCAL) |
| State personal (STPB) | workdays | from a balance, 5 a year, transfers between Texas districts | | TEC 22.003(a) |
| Vacation (VAC), 12-month staff | workdays | from a balance, 10 a year | | DEC(LOCAL) |
| Family and medical (FML) | workweeks | balances run alongside, the rest unpaid | 12 in a rolling 12 months | 29 U.S.C. 2612 |
| Temporary disability (TDL) | calendar days | balances run alongside, the rest unpaid | 180 per event | TEC 21.409 |
| Assault (ASLT) | calendar days | paid, no balance | until recovered, within 2 years | TEC 22.003(b) |
| Military (MIL) | workdays | paid, no balance | 15 a fiscal year | Gov't Code 437.202 |
| Jury duty (JURY) | workdays | paid, no balance | | DEC(LOCAL) |
| Unpaid (UNPD) | workdays | unpaid | | DEC(LOCAL) |

- **Workdays** are the days on the employee's own work calendar, so weekends, holidays and breaks don't use leave.
- **Order of use:** the type asked for first, then the employee's chosen order (TEC 22.003(a) lets them choose), then the
  district default (`hr_leave_default_order`, LSL, STPB, VAC).
- **When it runs out:** the rest is unpaid at the daily rate from the approved pay rate (full-year amount ÷ contract days).
  `people.absence.approved` tells payroll how many days to dock and at what rate. `leave_explainer()` says it in plain words.
- **Grants:** each school year, prorated for a mid-year hire by days paid ÷ contract days, rounded to `hr_leave_round_to`.
- Counsel flags are kept in each type's note (TDL day count, assault leave charging, military leave coverage).

## Time: kiosks, timesheets and overtime
- Nonexempt staff clock in at a **kiosk** (a shared device HR registers; it holds a secret key) with their employee ID and a
  PIN they set themselves, or from **My HR** when `hr_time_web_punch` is on. The kiosk works out In or Out. Five wrong PINs
  lock the PIN for 15 minutes, and the answer never says whether the ID or the PIN was wrong. Exempt staff don't clock in.
- Each **workweek** (fixed, starting on `hr_time_week_start`, 29 CFR 778.105) is a timesheet. Hours over 40 are
  **overtime** at 1.5 times the regular rate (29 U.S.C. 207(a)), or comp time at 1.5 hours per hour when
  `hr_time_overtime_as` is Comp time (29 U.S.C. 207(o)). Leave isn't hours worked. Punches can be rounded to the nearest
  `hr_time_round_minutes` (29 CFR 785.48(b)); the default is none.
- A clock-in with no clock-out, a clock-out with no clock-in, or a shift over 16 hours must be fixed before the week can be
  approved. The supervisor or HR adds or removes a punch with a reason; corrections are marked and the original stays.
- The employee signs the week; the **supervisor approves** it (HR when there's no supervisor). `people.timesheet.approved`
  gives payroll the regular hours, overtime hours (or comp hours) and the regular and overtime rates.
- **Reminders:** each hour the sweep sends every supervisor one notice per week that timesheets wait (each week is its own item
  in their work list), and one when someone passes `hr_time_warn_hours` (36) before the week is over; after
  `hr_time_approval_days` HR gets a task; an employee with hours in a week they have not sent hears once, on the first weekday
  morning after it ends (0815, `hr_time_notices_on`); a clock-in with no clock-out after 16 hours gives the employee and supervisor a task.
- `timesheet_explainer()` says how the week adds up; the supervisor sees hours, only HR and the employee see the rates.

### Jobs, shifts, places and badges (0320 to 0323)
- **One week, several rates.** Every shift is paid at the rate in effect that day. A week with two rates pays overtime on the
  weighted average of what was earned (29 CFR 778.115). A shift that crosses the week's edge is split at midnight.
- **Extra duty and second jobs** are asked for by the person, their supervisor or HR, and approved before the work by someone
  who didn't ask. Approving checks the budget has room; it doesn't hold the money. Staff who clock in choose the job when they
  punch. Exempt staff are paid an amount or hours once the work is confirmed. A job with its own supervisor has its hours
  confirmed by them before the week can be approved.
- **Pay splits** charge a person's regular pay to more than one account from a day on. Payroll carries each part to its own line.
- **Comp time** is kept only for someone with an agreement recorded before the work, and only up to their limit (240 hours, or
  480 with a reason, 29 U.S.C. 207(o)); the rest is paid. It is used as leave and paid out when someone leaves.
- **Shifts** flag late, early and missed work to the supervisor. Pay always follows the punches.
- **Places** (off by default): a phone clock-in is compared with listed places, and flagged or refused. Only the place's name and
  the result are kept, never the phone's location. **Face ID** (off by default) is checked by the phone, which says only yes.
  The stack keeps no fingerprint, face or measurement of one.
- **Badges** hold a random code, kept as a hash, printed as a barcode. `hr_time_badge_pin` also asks for the PIN.
- **No connection:** a kiosk keeps punches (encrypted on the website, in the Keychain on a phone or iPad) and `kiosk_sync` takes
  each one once, corrected for a clock that is wrong.
- **Bulk import** takes punches from the clocks a district already has (`time_punches`). A row loaded twice counts once.

### Grant time records
Pay charged to a federal grant rests on records of the work done, not only a planned split (2 CFR 200.430(g)). HR drafts records for a
period; the person corrects the percents and signs; their supervisor confirms. When the work differs from the charge, HR sees it
until the correcting entry is recorded. The rule names no interval, so the district chooses. UNVERIFIED for any added Texas or
grantor rule: ask counsel and the grant's own terms.

- Sandboxes now move the demo's dates by whole weeks, so workdays and workweeks keep their weekdays.

## Hiring at volume, contracts, pay plans and service records (0570 to 0575)
- **Hiring desk:** every open job by age. A person screens, moves or closes everyone a filter shows (`change_applicants`); the count they saw has to be the count that is there, and each
  application still passes its own checks. `request_position`, then `fund_position` when `hr_budget_check` is on, then `decide_position`. An offer outside the posted pay waits in
  `applications.offer_waiting` for a second person (`answer_offer_request`); the candidate sees nothing until then. An offer is for a year, an hour or
  a day (`offer.per`, 0782), and `offer.pay` is how the letter and the candidate's page read it.
- **Substitutes from a pool posting (0782):** `hire_applicant` with Substitute and no position code asks for the same two checks as any hire, then makes the
  record that Add a substitute makes (`sub_profiles`). It gives no position, no onboarding list and no pay rate: substitutes are paid by the day they are confirmed.
- **Contracts:** `open_contract_season` lists everyone whose probationary, term or non-Chapter 21 contract ends. The supervisor recommends, a Manager who didn't recommend it reviews, the Board's day
  and item are recorded, `send_contracts` fills the district's own words, and the employee signs under My job (`hr_contracts_signed_here`, off until counsel agrees) or on paper. The
  reason for not renewing is read only by Human Resources managers and by the supervisor who wrote it; until the contracts go out, a specialist reads "With a manager" for everyone, and so does each person about
  their own (`_contract_shown`). A notice that changes keeps the first one (`notice_was`). The notice and resignation days are the district's to enter: UNVERIFIED, LEGAL REVIEW REQUIRED.
- **Pay plans:** `pay_plan_lines` are steps or ranges. `place_people` uses the years a second person checked. `apply_pay_plan` writes one batch of pending pay rates, which `approve_pay_rate_file` approves
  as it does a loaded file. Nobody's pay goes down, and nobody makes their own. `pay_plans.editors` holds everyone who wrote on a plan, and none of them approves it; `job_descriptions.editors` does the same for a draft.
- **Service records:** `_service_credit` counts years a second person checked, by the days in `hr_service_full_days` and `hr_service_half_days`. `close_service_year` adds our own year from the
  calendars, positions and leave ledger (`_year_worked`, which `place_people` also uses to see whether this year will count). `service_records_issued` keeps each copy given out, with its hash.
- **Job descriptions:** `job_description_versions` keeps each approved version; a signature belongs to one version.
- The eight screens are described once by the server (0450) and drawn by the website and the phone.

## Employee relations
- **Contracts:** each employee's contract in force is recorded (People › the employee). Probationary, term and
  continuing contracts are Chapter 21 contracts. With none recorded, the system assumes one when the position requires an
  SBEC certificate, and the roster says "Not recorded".
- **Progressive discipline:** 1 documented verbal warning, 2 written warning, 3 final written warning, 4 suspension without
  pay (whole days, 29 CFR 541.602(b)(5)), 5 recommendation to terminate. Each step stays active `hr_discipline_active_months`;
  the next step is suggested per category, and going higher needs a reason. The employee acknowledges receipt (not
  agreement) and may respond in writing. A Chapter 21 contract employee's (from the contract on file) suspension or termination waits for the Board
  (TEC 21.104, 21.156, 21.211); otherwise a suspension is docked by payroll at the daily rate.
- **Investigations** work like work orders: opened, assigned with a due date and a task, interviews and evidence logged,
  a finding by the investigator, closed by a Manager. A student may be marked as involved, never named.
- **Misconduct reports** (TEC chapter 22A, which replaced TEC 21.006 in 2025). Evidence of abuse or another unlawful act
  with a student or minor, a romantic or sexual relationship, inappropriate communication, or a failure to keep
  boundaries is reported within 48 hours of the district learning of it: to SBEC for someone who holds an SBEC
  certificate (22A.051(d)(2)), to the commissioner at TEA for anyone else (22A.052(e)). The clock starts when the case is
  opened with that evidence, or when it is flagged later, and never waits for a finding. A principal tells the
  superintendent within 48 hours; a campus that knew earlier is noted in the case. When an educator under investigation
  is terminated or resigns, the hourly sweep starts the seven-business-day report (22A.051(d)(1)). A substantiated
  finding with no report running gives HR a task to decide. The filing is recorded in the case with its confirmation.
  **LEGAL REVIEW REQUIRED:** these deadlines were read from the enrolled bill (SB 571) and TEA's letter of 2025-06-26.
  The district's attorney confirms them before a district relies on this.
- **Grievances** (DGBA(LOCAL)): file within 15 business days (later is flagged), a written decision at each level within
  10, appeal within 10. Level One the supervisor, Level Two the Superintendent's designee, Level Three the Board
  (closed session unless the employee asks, Gov't Code 551.074).
- **Accommodations:** disability (42 U.S.C. 12112), pregnancy (42 U.S.C. 2000gg-1), religion (42 U.S.C. 2000e(j)). The
  request, the interactive process, the decision and a review date. No diagnosis or medical details: medical records stay
  in HR's separate confidential file (42 U.S.C. 12112(d), 29 CFR 1630.14). The supervisor is told only what to provide.
- The sweep reminds employees to acknowledge, HR about late investigations and accommodation decisions, deciders about
  late grievance levels, and HR about accommodation reviews.

## Certification for foundation subjects (TEC 21.0032)
A position carries its subject and grades. When the holder lacks the required certificate, `position_status.cert_status`
says what that means: **Allowed** (a school district teaching permit under TEC 21.055 or a commissioner waiver under
TEC 7.056 is recorded for that person, or the setting `hr_cert_delay_plan` says the commissioner approved the district's
plan), **Not allowed** (K-5 reading and mathematics, from 2026-2027), or **Check** (another foundation subject, whose
phase-in year the system does not compute, or a position with no subject set). The hire is still not blocked.

## Family and medical leave: eligibility and notices
A request is stamped with eligibility: 12 months of service and 1,250 hours in the 12 months before (29 U.S.C.
2611(2)(A)). Hours come from timesheets; for staff who don't clock in, a full-time employee is treated as meeting the
hours (29 CFR 825.110(c)(3)) and anyone else is left for HR to confirm. HR gets a task to send the eligibility notice
within five business days, then records it and the designation notice (29 CFR 825.300(b), (d)). Not built: the count
of workweeks still divides workdays by five, which is wrong for someone who works fewer days a week (see the backlog).

## Required training (0782)
`_training_rows` is the one answer to who owes what: My day, the screen Required training (website and phone), the sheet Training still due and each staff
course's list all read it. A due date is the same day each year for everyone. Someone new has `hr_training_new_hire_days` (30) from the first day, or
until everyone's date if that is later. A clerk records a finish; a Specialist adds or changes what is asked for.

Who takes a training (0834) is a group, or only who is picked, and `training_picks` beside it: a job title, a position (whoever holds it) or one person. Someone
picked has the days a new hire has. The screen stands by campus, finds anybody by name, and gives the list as a spreadsheet file (`training_status_file`), when the
district allows downloading lists. **The trainings Texas requires are not loaded**: that waits on counsel, and a district writes its own.

## Training sessions (0835)
Employee Stack, **Training** (`people_training_screen`), on the website and the phone. Human Resources, and anyone who supervises people, offers a session. A full one has a
wait list, and a seat that opens goes to whoever waited longest (`_fill_session`). On the day people sign in with a 6-digit code read out in the room, or whoever leads it marks
them here. Finishing the session gives the hours, and records the finish of a required training when Human Resources said it counts for one (`_credit_session`, which also
takes it back when a mistake is put right). The transcript is for the person, their supervisor and Human Resources. **Hours are the district's own count**: no screen says
they renew a certificate.

## People leaving (0350)
- **Two dates.** Notice and the last day are kept apart. Recording notice changes nothing about sign-in, the clock, pay or
  the position. After the last day the position opens, and roles, classes and delegations end.
- **Access ends on time by itself.** Every request asks whether the person's access is still on, so it stops at the hour
  even if the hourly job is late or off, in a session that is already open too. The hour is the end of the last day in
  the district's time zone; the setting `access_ends_hour` can make it earlier (noon to midnight, Human Resources).
- **End access now** makes today the last day and signs the person out everywhere. It asks once more first.
- **Pause access** stops sign-in and nothing else, for leave during an investigation. The person stays employed, keeps
  the position and is paid. They are told that access is paused, not why.
- **It ends the person's staff work, not their family's.** Every staff record on the same sign-in ends; a parent, student,
  applicant, renter or trustee account on it stays.
- **What stops:** sign-in, approvals, delegations to and from them, notices and emails, the kiosk PIN and badge, their own
  AI key and connected accounts. Nothing they did is deleted, and their name stays on it.
- **Only a rehire turns them on again,** on the record they already have, with none of their old roles.
- **Not built:** the hand-over of open work (approvals, tasks and papers waiting for them), a Technology ticket for the
  Microsoft or Google account and equipment, and the checklist. A person who is also a System Architect keeps that
  account until another System Architect turns it off; the screen says so.

## Events
| Event | Who listens |
|---|---|
| `people.pay_rate.approved` | Payroll: pay the check amount from the first check date, on the schedule the calendar pays |
| `people.employee.hired` | Finance: add to payroll; Technology: create accounts |
| `people.employee.notice_given` / `.notice_cancelled` | Payroll: the last day is known, or taken back. Nothing about access or pay changes until then |
| `people.employee.terminated` | Payroll: regular checks stop after the last day. Raised when the last day is over, not when notice is typed |
| `people.employee.access_ended`, `.access_paused`, `.access_resumed` | A record of when access stopped and who said so. K12 Stack ends its own access; no stack has to act on these |
| `people.final_pay.figured` | Payroll: the last check, from the workdays through the last day at the rate in effect each day (0324) |
| `people.calendar.saved` | Finance: load the pay dates |
| `people.position.vacated` | Finance: release the salary encumbrance |
| `people.credential.expiring` / `.expired` | Raised once per stage by the hourly sweep, with a task for the employee and supervisor |
| `people.onboarding.completed` | (dashboards) |
| `people.absence.approved` | Finance: dock unpaid days at the daily rate from the next check |
| `people.absence.cancelled` | Finance: give back any docked amount |
| `people.timesheet.approved` | Payroll: pay each job's regular and overtime hours on its own accounts |
| `people.extra_duty.approved` | (nothing yet; a budget could hold the money) |
| `people.extra_pay.approved` / `.reversed` | Payroll: extra duty, comp time payouts and hourly paid leave as one-time pay, or take it back |
| `people.pay_split.saved` | Payroll: charge regular pay to these accounts from this day |
| `people.grant_time.confirmed` | (nothing yet; Finance could draft the correcting entry) |
| `people.time.near_overtime` | A notice to the supervisor |
| `people.timesheet.reopened` | Finance: hold or reverse the week's hours |
| `people.timesheet.approval_due` / `.approval_late`, `people.time.missing_punch` | Raised once by the sweep, with a task |
| `people.discipline.suspension` / `.rescinded` | Finance: dock the suspension days at the daily rate, or give them back |
| `people.investigation.report_due` / `.report_overdue` / `.report_check` / `.reported` | Tasks for the Superintendent and HR; the filing |
| `people.absence.fmla_notice_due` | A task for HR to send the eligibility notice |
| `people.discipline.issued`, `people.investigation.*`, `people.grievance.*`, `people.accommodation.*` | Tasks for the people who act next |

Technology opens a ticket for a new hire's accounts and equipment, and one to close them when someone leaves (0355). It doesn't create or close the accounts itself.

## Texas rules cited
- TEC 21.003: an educator needs the right certificate for the assignment (positions flag a holder without it).
- 19 TAC ch. 232: standard certificates renew every five years with continuing education.
- TEC 22.0831 and 22.0833: fingerprint-based criminal history review for certified and noncertified employees.
- TEC 22.083: the district stores only the date and result; the record stays with DPS.
- TEC 22.003, TEC 21.409, Gov't Code 437.202, 29 U.S.C. 2612: leave, as in the table above.
- 29 U.S.C. 207(a) and (o), 29 CFR 778.105, 778.115, 778.310, 785.11, 785.48(b): overtime, comp time, the workweek, two rates in
  one week, flat amounts, work that was allowed, and rounding.
- 2 CFR 200.430(g): records behind pay charged to a federal grant.
- TEC 21.104, 21.156, 21.211; TEC 22A.051, 22A.052 (misconduct reports), 22A.055 (affidavit), 22A.151 (registry); TEC 21.0032, 21.055, 7.056; DGBA(LOCAL); 42 U.S.C. 12112, 2000gg-1, 2000e(j): discipline, SBEC reporting,
  grievances and accommodations.
- 29 U.S.C. 2611(2), 29 CFR 825.110, 29 CFR 825.300: family and medical leave eligibility and notices.

## Coming next (see the build plan)
Goals and evaluation, staff planning, benefits and the TRS calculator.

## Used by itself (0520, 0521)
Sheets: Work calendars, New hire checklist, Do Not Hire Registry checks, Absences already booked. The checklist is also changed on Onboarding
(`save_onboarding_step`). Substitutes load without the Employee Stack; they get their sign-in role when it is turned on. When Business and Finance
is off, screens say "Tell your payroll office" in place of "Payroll was told". `tests/hr_alone_demo.test.sql`.
