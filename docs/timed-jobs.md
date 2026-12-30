# Timed jobs

Every job the database runs by the clock: when, what it does, what it sends, to whom, and how to turn it off. Times are Central in winter (UTC less six hours); in summer each runs an hour later by the clock on the wall.

How a job that goes through every district works (0680, 0816): the function on the timer lists the districts as the timer itself, picks one, and calls that district's own work, which can see only that district. `_timer_orgs()` gives the list: Active, not run out, with the stack turned on, no practice or visitor's copy, and not the hidden original demo once there is a shared one. A district that fails is a warning in the database log and the next one still runs. `core/tests/timed_jobs.test.sql` checks all of it with two districts. A new daily reminder needs no timer: write `_daily_<area>_notices()` and the weekday morning job calls it.

"In the app" is My notices. A person's own choices apply to every staff notice, and email counts toward the district's emails a day (`email_daily_limit`, 300).

## Jobs that did nothing until 0816 (and 0808), and start working once it is released

| Job | When | What it does | What it starts to send, to whom, by which way | Turn it off | In the shared demo |
|---|---|---|---|---|---|
| `comm-send-due` | Every 5 minutes | Sends messages set to go later. One more than a day late goes back to Draft with the reason | The message, to its audience: staff in the app, by email and on a phone that turned notices on; families by email and phone. A held one: one notice in the app to its writer | Cancel the message on Messages | A message a visitor schedules leaves on time. Its emails are logged, not sent |
| `elevate-digest` | Mondays, 7:27 am | Counts each person's appraisal steps due within a week or past due | One notice a week to each employee and appraiser with any: in the app and by email | No district switch. Each person: Choose what you hear about | Four people get a notice on Monday |
| `governance-morning` | Weekdays, 6:36 am | Counts what needs attention in Board Services | One notice in the app to the Board Services director and the chief over it, on days with something to look at | No district switch. Each person's own choice | One notice each weekday |
| `energy-detect` | Hourly, at :38 | Runs the energy checks: silent meters, overnight use, bills | One notice in the app to the head of Energy when something new and serious is found, however many things it is | No district switch. The person's own choice | Not run: its sample readings stand still, so every meter would look silent |
| `public-information-sweep` | Weekdays, 7:22 am | Looks at searches asked of departments | The day before one is due: the person asked. Past due: that person and the head of the unit. A day later: the coordinator and the director. One notice for each person and kind, in the app and by email | `pir_remind_days_before` and `pir_escalate_after_days` set the days. No off switch; each person's own choice | Three notices about one late search |
| `federal-reminders` | Weekdays, 7:12 am | Lists federal requirements due soon or late | One list to each person who answers for any: in the app and by email. Late ones again every 7 days | `federal_reminders_on` | Four people get a list |
| `tracked-mileage-submit` | Daily, 6:12 am | From the 3rd, sends last month's phone-tracked mileage report for approval. An older month waits for the person | No notice. The report shows in the supervisor's approvals | No district switch. The person can send it themselves sooner | Not run |
| `staff-locations-purge` | Hourly, at :28 | Deletes staff positions after work hours or after 12 hours. Also in suspended districts and practice copies | Nothing | `staff_location_sharing` off keeps no positions at all | Not run: its made-up map stays |
| `sync-auto-apply` | Every 15 minutes | Applies a scheduled feed that is within its limits. Feeds staged before 0816 wait for a person | One notice to the feed's owner when a run needs review or failed: in the app and by email | Integrations: "apply on its own" off for that feed | Not run |
| `sis-access-reviews` | Daily, 5:23 am | Three days before a review's date, warns. After the date, ends sensitive access nobody confirmed. A review nobody was warned about gets 14 more days first | One notice to whoever opened the review: in the app and by email | Do not open a review; it starts only when a person opens one | Not run |
| `report-check` | Daily, 4:42 am | Checks state report data and lists findings | Nothing. It does nothing at all until a real collection's rules are loaded | None needed | Not run |
| `sub-sweep` | Every 5 minutes | Offers open substitute jobs, closes ones that have begun and nobody took | A job offer to each substitute who can take it, in groups: by email, and in the app and phone for those who sign in | `subs_notices_on` for the app and phone. Not posting a job stops the email | Two offers; emails logged, not sent |

## New: the weekday morning reminders

`daily-notices`, weekdays, 6:52 am. It calls each area's reminders in turn, one district after another. Each thing is said once.

| Area | To whom, by which way | Turn it off | In the shared demo (one run) |
|---|---|---|---|
| Facility rentals: a balance is due soon | The renter, by email | `rental_notices_on` | Nothing due |
| Training asked, due soon, past due | The employee; on the first weekday, the supervisor: in the app and by email | `training_notices_on` | Five notices to teams |
| Plans: a step or review is due or went by | The step's owner, the plan's lead: in the app and by email | `planning_notices_on` | Nothing due |
| Public information: a date is close or went by | The coordinator: in the app and by email | `pir_notices_on` | Nothing due |
| Athletics: a form a team needs | The family, by email. It names no student and no form | `athletics_notices_on` | Nothing due |
| Timesheet not sent | The employee: in the app and by email | `hr_time_notices_on` | Three notices |
| New hire papers: ready, due in two days, late; an I-9 that needs a look (0872); a new hire to report to the State within five days, or late (0874) | The new hire; Human Resources (Specialist and above); the people named for the I-9, with no name and no reason: in the app and by email | `newhire_notices_on` | One notice to the new teacher, and one each to Human Resources |

## Jobs that already worked

| Job | When | What it does and sends |
|---|---|---|
| `facilities-sweep` | Hourly, at :05 | Each stack's hourly work: overdue work orders, access that ends, absences (family email), transfers, bus changes (family email), hiring, picture recordings, tickets past due |
| `learning-sweep` | Weekdays, 7:05 am | Reminds teachers of work left ungraded, by email |
| `class-notices` | Every 15 minutes | Class news to students, families and teachers, never in their quiet hours |
| `quiz-time-sweep` | Every 10 minutes | Hands in quizzes whose time ran out |
| `signature-sweep`, `signature-seal` | Hourly, at :17; every 5 minutes | Reminds signers, ends envelopes past their date; files the sealed copy |
| `student-system-links`, `class-copies` | Every 15 minutes; every 5 minutes | Class lists from the student system; class copies kept elsewhere |
| `email-send`, `sms-send`, `push-send` | Every minute, only when something waits | Send what is queued. Emergency alerts go first |
| `district-backups` | Hourly, at :17 | Starts a backup that is due |
| `mfa-reset` | Every 10 minutes, only when one waits | Finishes an approved sign-in reset |
| `demo-tend`, `demo-keep-warm`, `demo-weekly-cleanup` | Every minute; every minute; Sundays, 3:17 am | The shared demo: its nightly reset, its speed, old visitors' copies |
| `job-log-trim` | Daily, 3:25 am | Keeps three days of the timers' own log |
