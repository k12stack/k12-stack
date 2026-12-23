# Work order: help desk, how-to guides, staff directory, links to other systems

Opened 2026-12-23. Held for the next merge.

Done when any employee can follow a ticket they sent, find a guide, look a coworker up, and reach the district's other systems from the
App's home, on the website and the iPhone.

## What was wrong
Each was reproduced on a copy of the demo first.
- A teacher who sent IT a ticket couldn't see it again. The phone's list answered "for the Technology department".
- Nobody was told when IT fixed a ticket, or needed an answer. There was no notice about a ticket.
- The two had nowhere to talk. A ticket had one note, and each note replaced the last.
- **Two holes, now closed.** Any employee could open a ticket that had no technician yet by its number, because `_it_ticket_visible` answered
  "unknown" where it meant "no". And `update_it_ticket` never checked who wrote a note, so any signed-in account could write one on any
  open ticket.
- A ticket the help desk opened for someone by name was never that person's.
- There were no how-to guides, no directory past a principal's own campus, no field for a work phone, and nowhere to put a link to a system
  the district keeps.

## Built
**My tickets (0358).** Employee › My tickets lists what a person sent IT, where each stands and the replies. They reply, close it, or say it
isn't fixed, which opens it again with a new response time. Their answer puts a waiting ticket back to work. IT replies from the ticket, and
can wait for the answer. A ticket waiting on someone is on their to-do list. Notices go out when IT answers, needs something, fixes it or
closes it, with the ticket's number and none of its words. `my_it_tickets` carries it, beside the technician's list.

**How-to guides (0358).** Anyone in a department or at a campus writes one. A manager there, never the writer, approves it before staff see
it. The approved words stay up while a new version waits, and an approved version can't be edited. Staff search by title, other names, or the
words inside. While someone writes a tech ticket or a work order, up to three guides on the same subject are offered. "This helped" counts a
person once, and remembers when it saved a ticket.

**Directory (0359).** Any employee finds a coworker by name, job, department or campus, and sees work email, work phone, extension and room.
Human Resources can leave a person out, and is the only office that sees who is. No reason is asked for or kept.

**Links (0359).** Technology › Links keeps the list: name, address, a few words, and who sees it by department, campus or job. https only.
They show on the App's home, on the web and the phone.

**Sheets.** How-to guides, Work phones and rooms, Links to other systems.

**iPhone.** All of it: My tickets, How-to guides, Directory and Links are in Stacks, the links are on the home screen, replies are on the
technician's ticket, and guides are offered in the ticket and work order forms.

## Defaults, for the owner to change
- Guides: anyone in the department writes, Manager and above approves (Approval paths: `employee.guide.write`, `employee.guide.approve`). Every
  employee reads every approved guide.
- Work phones and rooms are kept by Specialists and above in Human Resources and Technology (`employee.directory.edit`). An employee can't
  change their own.
- Only Human Resources, Specialist and above, leaves someone out (`employee.directory.leave_out`).
- A person working out their notice, or whose access is paused, still shows, so the directory doesn't give it away. They go when access ends.
- Substitutes neither see the directory nor show in it, and get none of the new screens.
- Links are kept by a manager in Technology (`technology.link.manage`). One person's change shows at once; there is no second approval.
- A link with a campus and a job asks for both.

## Know before you rely on it
Leaving someone out covers the directory. Their name, job title and work email are still in the name lists other screens use (`people`, readable
to staff since 0217), so an employee with technical skill could read them there. Their campus, phone and room are not. Closing that means
changing how every name picker reads people, which is its own piece of work.

## Not built
- A ticket by email. It needs a mail service that receives, which the owner hasn't chosen.
- Reading extensions from the phone system. It needs a read-only account inside the district's network. Until then, load the sheet.
- Tickets and guides for students and families, guides in Spanish, pictures inside a guide (a guide can link to a video or a page), review dates
  on guides, main numbers for offices, staff news, a forms library.

## Not tested
- The website screens in a real browser. They were driven in a page simulator against the demo database, and `app/tests/smoke.mjs` has their steps.
- The iPhone code has not been compiled. No Swift compiler was at hand.
- Emails were queued, not sent.

## For counsel
Whether the directory may show anything an employee has asked the district to keep from the public. It is for signed-in staff only, and holds no
home details. UNVERIFIED — LEGAL REVIEW REQUIRED.

## The four places that move together
| Place | What it needs |
|---|---|
| The app | In this change, website and iPhone. A new signed build |
| The demo | `demo_help_desk.sql`: only adds rows. It shows after one demo reload |
| The wiki and the website | The lines below, after the release |

## Wiki and website lines
- My tickets: see every tech ticket you sent, where it stands and what IT said. Reply, close it, or say it isn't fixed.
- How-to guides: short answers from each department, approved by a second person there. The right one is offered before you send a ticket.
- Directory: find a coworker by name, job, department or campus. Work email, work phone and place only.
- Links: your other systems on the App's home, for the people who use them. Technology keeps the list.
