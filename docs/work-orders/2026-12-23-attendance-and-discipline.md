# Work order: attendance follow-up and discipline limits

Opened 2026-12-23. Gap review rows N30 and N42, Student Records Stack.

## What was wrong
Each was reproduced on a copy of the demo before anything was written.
- The watch list counted unexcused absences, and nothing could be recorded against a student on it: no call, letter, meeting or plan.
- No attendance letter could be written, approved, printed or shown to have been delivered, and there was no file for a referral.
- A 60-day out-of-school suspension of a kindergarten student was accepted with no question.
- Nothing asked whether a conference or its paperwork had happened, and no date was kept for a conference, a notice or a review.

## Built

| Part | What it does | Migration |
|---|---|---|
| Counts and limits | Student Services enters each number with where it is written and the day it was read. Someone else confirms it. One from the law needs the official page and counsel's answer. Until then it counts nothing and says UNVERIFIED. Two people take one out | 0366 |
| Attendance follow-up | A list on Attendance: who reached a count, what was done, by whom, what is next and by when. Counted from the official record, so an excused day comes off by itself | 0366 |
| Letters | Student Services writes the wording in any language. The office drafts from it, someone else approves, and it is printed. The day and the way it was delivered are recorded | 0366 |
| Who a letter may go to | Verified adults who may receive the student's information after every court order is read. Checked when it is drafted, approved, delivered and emailed. A confidential address is never shown or printed | 0366 |
| Referral file | The absences, counts, steps, letters and papers. A second person reviews it and it is sealed. A person files it, or not, outside K12 Stack, and records which | 0366 |
| Limits on a removal | The longest removal, limited grades, and what must exist first. Past one, the action is refused with the reason, or waits for the office the limit names. Whoever asked, or filed the incident, never answers | 0367 |
| Reminders | A conference, a parent's notice or a review, only from a confirmed limit. Telling the parent finishes that reminder | 0367 |

Notes, letters, answers and the file are encrypted, and opening one student's is logged. To-do lines and notices name no student. The parent
reads a delivered letter in the family portal. All of it is on the website and the iPhone.

## Where the numbers come from
The official site (statutes.capitol.texas.gov) could not be opened from the place this was built, on 2026-12-23. So **no number, date or wording
from the law is built in.** The screens name the chapters and say UNVERIFIED, LEGAL REVIEW REQUIRED. In the demo, every number says it is made up.

## Defaults the owner may change

| Question | Built |
|---|---|
| What happens to a long removal while no longest removal is confirmed? | More days than the district's watch number (5) waits for Student Services. This is a district choice and not the law (`sis_discipline_long_removal_check`, on) |
| Are parents emailed that a letter is waiting? | Off (`attendance_letter_email_on`). When on, the email names no student |
| Who approves a letter or a referral file? | An assistant principal, principal or Director of Student Services, never whoever wrote it |
| Who enters limits? | The Director of Student Services. Someone else with that role confirms, or counsel, on Board and Governance › Limits to confirm (0375) |

## For counsel, before a district relies on it
UNVERIFIED, LEGAL REVIEW REQUIRED:
- Tex. Educ. Code ch. 25: how many absences ask for a notice, a conference or a prevention step; by when; what the notice must say; whether email counts.
- Tex. Educ. Code ch. 25 and Tex. Fam. Code ch. 65: who may refer, by when, and what a referral must hold.
- Tex. Educ. Code ch. 37: the longest suspension, the grades where one is limited and the behaviors left out, and the conference, notice and review dates.
- Whether a delivered letter may go home with the student.

## Not tested
On a real phone, and the iPhone code has not been compiled here. The website screens have browser steps that have not been run here. A real email. A real printer.

## Still to do
In `docs/backlog.md`: the numbers themselves once read; the attendance rule for class credit; hearings, appeals, alternative
placement and expulsion; the rules for a student with a disability; marking a suspended student on the attendance record.

## Wiki and website lines
- Attendance follow-up: K12 Stack lists the students who reached the district's own absence counts, what was done for each, and what is next.
- A letter to a parent is drafted from the district's wording and goes out only after a second person approves it. Court orders and confidential addresses are followed.
- K12 Stack puts a truancy referral file together. A person reviews it and files it. K12 Stack never files with a court.
- Discipline limits: the district enters each limit and where it is written, and a second person confirms it. A removal past one is refused, or waits for the office it names.
- No number from the law is built in. Each district confirms its own with counsel.
