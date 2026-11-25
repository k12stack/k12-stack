# People (Human Resource Stack)

The CHRO's stack: department `human_resources`, database module `people`, app id `hr` (migration `0016_hr.sql`).
Core's `people` table stays the one copy of each person; HR adds detail tables keyed by `people.id`.

## Who decides what
HR sets the work calendar, the pay rate and who holds which position. **HR never pays anyone.** Payroll in the CFO's
Finance and Business Office Stack listens to HR's events and runs checks, taxes and deductions. Finance never changes a rate.

| Action | Minimum role (in Human Resources) | Rule |
|---|---|---|
| `people.credential.save` | Clerk | Clerks change only their own entries; Specialists correct anyone's |
| `people.credential.verify` | Specialist | Not whoever entered it, and not your own |
| `people.clearance.record` | Specialist | Date and result only (TEC 22.083) |
| `people.catalog.save` | Manager | Credential types |
| `people.position.save` | Manager | Position control |
| `people.calendar.save` | Manager | Workdays and pay dates; can't change days under approved pay |
| `people.employee.hire` | Manager | Cleared fingerprint check on file before the start date (TEC 22.0831, 22.0833) |
| `people.employee.terminate` | Manager | Vacates the position |
| `people.pay_rate.enter` | Specialist | Never your own pay |
| `people.pay_rate.approve` | Manager | Not whoever entered it, never your own pay |
| `people.onboarding.start` / `.complete` | Specialist / Clerk | The employee checks off their own items |

The CHRO (chief over Human Resources) passes every role check. The System Architect sets HR up but can't read HR records.

## Who can read what
- Calendars, pay dates, positions, the credential catalog: any staff member.
- Credentials, clearances, employment, assignments, onboarding: HR roles, the CHRO, the Superintendent, the person, and
  their supervisor chain (the holder of the position their position reports to, and up).
- Pay rates: HR and the person only.

## Data
`credential_types`, `employee_credentials`, `credential_alerts`, `background_checks`, `work_calendars`, `calendar_workdays`,
`pay_dates`, `positions`, `position_assignments`, `hr_employees`, `pay_rates`, `onboarding_templates`, `onboarding_items`.
Views: `credential_status`, `position_status`, `hr_roster`, `calendar_summary`.

## Pay and the mid-year hire
Daily rate = full-year amount ÷ contract days on the calendar. Someone who starts after the first day is paid the daily rate
for the workdays left, spread evenly over the checks dated on or after the start date. The last check absorbs rounding.
`pay_explainer()` turns that into plain sentences the employee reads in My HR.

## Events
| Event | Who listens |
|---|---|
| `people.pay_rate.approved` | Finance: pay the check amount from the first check date |
| `people.employee.hired` | Finance: add to payroll; Technology: create accounts |
| `people.employee.terminated` | Finance: final check; Technology: remove access |
| `people.calendar.saved` | Finance: load the pay dates |
| `people.position.vacated` | Finance: release the salary encumbrance |
| `people.credential.expiring` / `.expired` | Raised once per stage by the hourly sweep, with a task for the employee and supervisor |
| `people.onboarding.completed` | (dashboards) |

## Texas rules cited
- TEC 21.003: an educator needs the right certificate for the assignment (positions flag a holder without it).
- 19 TAC ch. 232: standard certificates renew every five years with continuing education.
- TEC 22.0831 and 22.0833: fingerprint-based criminal history review for certified and noncertified employees.
- TEC 22.083: the district stores only the date and result; the record stays with DPS.

## Coming next (see the build plan)
Leave and absence with balances and docking, timekeeping and kiosk, employee relations (discipline, investigations,
grievances, accommodations), goals and evaluation, staff planning, benefits and the TRS calculator.
