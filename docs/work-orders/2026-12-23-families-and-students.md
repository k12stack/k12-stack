# Work order: students and families in the app

Opened 2026-12-23. Migrations 0550 to 0553. Held for a merge with the owner's yes, after #311 and the setup branch.

The owner's words: "Family and student access should be allowed on the app. Their access will be from their lens." Students need library
books, grades, the school calendar and upcoming assignments. Parents want to pay fines, load lunch money, see grades, write to a teacher, and
see the calendar and events.

## Built

| Part | Now |
|---|---|
| Who is asking | `whoami` says staff, parent or student. The iPhone opens a parent's or a student's own screens and none of the staff ones |
| A parent | One child at a time: Home, Grades, Messages, Calendar, Fees and lunch, Books and devices, Attendance, Report cards, Notices, Forms, Bus, Discipline, Teaching materials, Registration, Family, School news |
| A student | To do, Classes, Calendar, Books and devices, and Fees and lunch from age 18. Work and quizzes are done on the phone too: writing, a photo or a file, turning in, taking back, a timed quiz |
| One description | `family_screen` and `student_screen` describe each screen once. The website and the phone draw the same answer, so neither has something the other lacks |
| Staff side | Family messages (Teaching and Learning), Fees and lunch and School events (Student Records), on both |
| Loading | Three sheets: lunch balances, fees and fines, school events |
| Demo | Under Change user, a parent of two and a tenth grader, with made-up records |

## What the database enforces
Tested by trying to break in: `core/tests/family_app_demo.test.sql`.
- A parent reads only children the campus linked to them. A court order, a confidential address and ended access hold here as they do on the
  older family page, on the phone too, because the phone asks the same functions.
- A student reads only their own record. No screen takes a student's word for who they are.
- Whether a child has free or reduced meals is not stored or shown. No screen lists what a child ate.
- Only a child's own teachers and that parent can write to each other. Each conversation is private to that parent: another parent of the same
  child can't see it. A message that gives away another parent's kept address, phone or email is stopped.
- A message is encrypted, and is never changed or removed. A leader of that campus can open one, and pause it with a reason. Each opening is logged.
- A notice on the lock screen says only that there is something new. It names no child, grade or amount.

## Payments: practice only
Nothing here can take money. `family_payments` accepts a practice payment and nothing else, by a check in the database, and only in the demo or a
practice copy. No payment company is connected, no key exists, and no card is asked for. A real district's families see what is owed and are told
to pay at the campus. Refunds and posting to the ledger are not built, and would stay on the website.

## Defaults built in, and the owner's to change
- A student under 13, or with no birth date on file, has no sign-in of their own. Before this a younger student could sign in on the website. A
  district can change the age.
- Students and staff can't message each other.
- A student under 18 isn't shown fees or lunch money.
- Messages, fees and lunch balances are on for a district that uses Student Records, and it can turn each off.
- A family can add up to $200 of lunch money at a time.
- Someone other than the person who added a fee must waive it.
- An aide or a substitute can't write to families.
- Notices are looked for by the phone when it can, not pushed, until push keys exist.

## The owner's decisions before real payments
- Who holds the payment account: each district its own, or K12 Stack one for all.
- Who pays the card fee: the district or the family.
- Paying outside Apple's in-app purchase: Apple's guideline 3.1.3(e) requires another way to pay for goods and services used outside the app. A
  school fee, a fine or lunch money reads as that. Apple decides when it reviews the app.
- Whether students may ever message staff, and who could read it.

## App Store
Read on 2026-12-22 at developer.apple.com/app-store/review/guidelines. Apple decides in review.
- 5.1.1(v): an app that supports account creation must offer deleting the account in the app. A family's sign-in is made by the first email code. Not built.
- 1.2: people who write to each other need a way to report a message, a way to block, and a way to reach us. A campus leader can pause a conversation; a
  Report button is not built.
- 1.3 and 5.1.4: stay out of the Kids category, whose rules on links and purchases don't fit. No advertising and no analytics, which holds today.
- 4.8: signing in with Google or Microsoft needs an equal choice that lets someone keep their email private, unless an exception for school accounts
  fits. The email code is the other choice today.

## For counsel
UNVERIFIED — LEGAL REVIEW REQUIRED, all of it.
- Accounts for children under 13, and whether a school may agree for the parent. The federal children's privacy rule was amended on April 22, 2025.
- How long messages between a parent and a teacher are kept, and whether they are part of the child's education record or open to a records request.
- What a district may charge for, waive, or hold back over a debt, and what it must tell a family about a lunch balance.
- Card fees added to a payment to a school district.
- When a student turns 18: what their parent still sees. Today the family page's own rule decides.

## In step
- Wiki: pages for families and for students, how to sign in, the two new people under Change user, the three sheets, and that payments are practice.
- k12stack.org: a line that students and families have their own side on the web and iPhone. Say practice payments, not payments.
- Not tried on a real iPhone.
