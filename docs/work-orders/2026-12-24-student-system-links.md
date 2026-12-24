# Work order: links to the district's student system

Opened 2026-12-24. Gap 2 of the comparison with the leading learning systems. Built whole and switched off. Held on its own branch for the owner's merge.

Done when a district that keeps its student records in another system can have its class lists load by themselves, send averages back once instead of typing them
twice, and let students sign in the district's way, on the website and the iPhone, with nothing on until the district turns every key.

## What was missing
- Class lists came from files someone chose (0080), or from a pull a person had to press and apply by hand (0150).
- No grade went back. Teachers would type each average twice.
- Google, Microsoft and an emailed code worked for students. The Clever and ClassLink buttons were on the website and not the iPhone, no district could use its own
  sign-in service, and no rule said which ways students may use.

## Built (0690)
- **Class lists each night.** The server function reads OneRoster 1.1 or 1.2 between 1 and 6 in the morning, page by page. The database compares and decides.
  The first list always waits for a person. So does any list that would take more than the district's share of students out of their classes. An empty or
  short answer changes nothing. A student who moves to another section is a move, not a loss.
- **Nothing is deleted.** A place gets a last day. A class the student system stops listing stays, with its work and grades. Names here are never changed.
- **People it can't match.** Students match by student number, staff by work email, never by name alone. The rest are listed: say who it is, leave them out,
  or add them on Import and the next list matches them. A number that belongs to someone with another name waits too.
- **Grades going back.** A teacher opens a class and a period, sees each average, how many pieces it comes from and what is left out, then sends it or makes
  the file. Later it shows what was taken, what was refused and why, and what changed since. All of a teacher's classes can go at once.
- **The campus office first**, when the district wants that. Nobody approves their own.
- **The file** always works: a plain one (student number, class, period, average), and OneRoster 1.1's own four. The website downloads it. The iPhone opens it in its
  preview, where the share button saves or sends it, and deletes its own copy when the preview closes.
- **How students sign in.** The district can list the ways, with its own service under its own name. The website and the iPhone show only those. The youngest age for a
  student's own sign-in still applies, whichever way.
- **Where it is.** Class lists and grades, one screen for teachers, the campus office and Curriculum. The settings are under Core, Connections. Both are described
  screens, the same on the iPhone. The id and secret are typed on the website only.

## What leaves, and what never does
The student system's own id for the student, class and period, a date, and the average (and its letter over OneRoster 1.2). In a file, the student number, class name,
period and average. With "send each score" on, the title and points of work too. Never a student's name, email, birth date or comment.
Never a grade not released to the student, work not graded, practice, or a student who is no longer in the class. Every student whose average leaves gets a line in Student
Records' access log: who, when, where to. Coming in, a student's email, phone and birth date are dropped before anything is kept.

## Four keys, all needed
1. The System Architect turns the link on (Core, Connections). Off in every district.
2. District policy lists `student_system` in Legal settings, `ai.connectors`. Grades also need the kinds `grades` and `student_ids`.
3. The person has the right: the class's teacher to send, the campus office to approve, Curriculum and Instruction to accept lists.
4. Student Records can shut the way out under Data protection ("Averages to the district's own student system").

A district that keeps students in K12 Stack is refused with the reason: Student Records is the source.

## Defaults a district or the owner may change
| Question | Default |
|---|---|
| Share of places a list may end by itself | 10% (`lms_roster_end_limit`). The same share is used for teachers |
| The first list | Always waits for a person |
| What goes back | One average for each student (`lms_send_each_score` off) |
| The campus office looks first | No (`lms_grades_approval`) |
| Which work is in a period's average | Work due in the period, by the gradebook's own rules. The lowest scores left out are the lowest of that period |
| Missing work | Counts as 0 only where the district already says so. Work turned in and not graded never does |
| Sending again | Only new and changed averages, unless the teacher presses Send all again |
| How students sign in | As before, until the Architect lists the ways |

## To switch it on
**The owner, once for the server**
1. Deploy `oneroster-pull`. Set `TOKEN_ENCRYPTION_KEY`, `KICK_SECRET` (the same value as the vault's `k12_kick_secret`) and `ALLOWED_ORIGIN`.
2. The database's own timer (`student-system-links`, every 15 minutes) then calls `/links`. A district's own server without that timer calls it from its own.
3. For a district's own sign-in service, ClassLink or Clever: Supabase, Auth, Providers, add a custom provider with the short name the district is given
   (`custom:our-schools`), its issuer address, client id and secret. The form shows the return address to give the other side.

**The district**
1. System Architect, Core, Integrations: students are kept in the other system.
2. Ask the student system's office for a OneRoster address, a token address, an id and a secret for K12 Stack, with reading, and writing for grades.
3. Chief of Staff: list `student_system` in policy with `grades` and `student_ids`, after counsel has looked.
4. System Architect, Core, Connections: enter the addresses, then the id and secret, and turn on lists, grades, or both. Start with a file if the link can't write.
5. Curriculum: open Class lists and grades, press Read the lists now, look, accept.
6. One teacher sends one class and checks it in the student system before everyone does.
7. For sign-in: choose the ways under Core, Connections. Each student's school email must be on their record.

## What others ask, and what it costs
All read 2026-12-24.
| Who | What they ask | Cost on an official page |
|---|---|---|
| 1EdTech OneRoster | 1.1 and 1.2 are published. OAuth 2.0 client credentials. Certification is a program of its own (https://www.imsglobal.org/node/151081, https://standards.1edtech.org/oneroster/specifications/standards/v1p2/cert) | Not found |
| Skyward SMS 2.0 and Qmlativ | The district adds the vendor under API access and gets the id and secret. Qmlativ has a switch, Allow Grade Pass Back (https://support.google.com/edu/classroom/answer/9356588) | Reading free; writing grades a "minimal annual" licensing fee to the district (https://www.skyward.com/blogs/skyward-insider/2019/january/interoperability-update-oneroster-certification, written 2019, so ask) |
| PowerSchool SIS | A plugin on the district's server gives the id and secret. Writing needs a Universal Rostering Connector with write turned on and a self-registration (the same Google page) | Not found |
| Infinite Campus | A OneRoster connection in the district's portal, and a Campus Learning license for grades (the same Google page) | Not found |
| Clever | A vendor registers an app and is certified for each kind of integration (https://dev.clever.com/docs/certification-types) | Free for schools and for the Clever Library. Sign-in and rosters for vendors: a custom quote or no price shown (https://clever.com/pricing) |
| Supabase custom sign-in providers | Up to 3 on the free plan, no limit on Pro and above (https://supabase.com/docs/guides/auth/custom-oauth-providers) | With the owner's choice of no paid plan yet, three for the whole shared server |

## Could not be confirmed
- **Clever and student email.** Clever's sign-in may leave the email out and says it is unverified until Clever Support changes that
  (https://dev.clever.com/docs/oauth-implementation.md). K12 Stack finds a student by school email, so a Clever sign-in without a verified one finds no one.
  Matching by the student system's id at sign-in is not built.
- **How the session says which way was used.** The rule reads Supabase's `amr` and `providers`. Check both with a real test account before a district relies on it.
- **Each student system's own limits**: which score states it takes, whether it needs its own category id (there is a field for it), whether it takes a letter, and what it
  answers when a period is closed.
- Whether a student system takes OneRoster 1.1 results as an imported file. The plain file is for those that don't.

## For counsel
- Sending averages and student numbers to a student system another company runs for the district: which agreement and notice cover it. UNVERIFIED — LEGAL REVIEW REQUIRED.
- How long the history of lists, matches and sends is kept. Nothing deletes it now. UNVERIFIED — LEGAL REVIEW REQUIRED.
- Which copy of a grade is the official one while two systems hold it. UNVERIFIED — LEGAL REVIEW REQUIRED.
- What the law asks before a younger child signs in (`student_account_min_age`, 0550) is still open.

## Checked, and not
- Made-up districts and a stand-in server only. No real student system, Clever, ClassLink or district sign-in service was called.
- The stand-in covers paging, short pages, a token that runs out, a list shorter than it says, a page that repeats, a busy server, a refused result and no answer.
- 20,000 made-up students in 140,000 places: comparing took about 6 seconds, the first load about 13, an unchanged night about 5. Carrying the pages over the network was not
  timed. A hosted function has a time limit, so a very large district may need to run it on its own server.
- The iPhone code was written without a Swift compiler, and the browser checks without a browser. Both wait for GitHub and Codemagic.
- The Spanish has not been read by a person who speaks it natively.

## Left out on purpose
Adding students from a list (Import does that), comments, attendance and behavior going back, taking a grade back out of the student system, reading its grades, Clever's own
roster service (its OneRoster address works where a district has one), and undo for a list already loaded.
