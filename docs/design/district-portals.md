# District portals and family welcome emails

Status: **built** in `0075_district_portals.sql`, `app/portal.js`, Campus › Families and Core › Portals (Nov. 29, 2026). The student portal came with `0077`; the teacher portal with `0097`.

## Links for the district website

Every district gets stable links under its slug. They stay the same as long as the slug does.

| Link | Opens | Open when |
|---|---|---|
| `/#/d/<slug>` | One page listing every open portal, in the district's name and colors (brand kit) | Always |
| `/#/d/<slug>/family` | The family portal. Not parents-only: a primary caregiver invites a grandparent, sitter or tutor and chooses what each may see | Teaching and Learning **or** student records is on (0097). Either, because the portal shows grades from the classroom and attendance, fees, discipline and transportation from the parent-rights engine — gating it on the LMS alone would close it for a district that keeps records without the LMS |
| `/#/d/<slug>/student` | The student portal: to-do list, turning in work, grades. Students sign in with the school email the district loaded (0077) | Teaching and Learning is on |
| `/#/d/<slug>/teacher` | The teacher portal: a teacher's classes and how much work is waiting to be graded, then straight into the gradebook in the app (0097). Teachers link by district email through the `link_staff_account` trigger, so there is no claim step | Teaching and Learning is on |
| `/#/d/<slug>/staff` | Staff sign-in | Always |
| `/#/d/<slug>/jobs` | The district's open jobs; applications use the K12 Stack careers pages | At least one job is posted externally |
| `/#/d/<slug>/rentals` | Facility rentals: a community group signs in, registers once, then books | Facility Rentals is on |
| `/#/d/<slug>/bond` | The public bond dashboard | The district has published it |
| `/#/d/<slug>/board` | Board agendas, approved minutes and recordings, or a signpost to the district's own page | Board and Governance is on and the district has chosen where the page lives (`governance_public_mode`); closed until then |
| `/#/d/<slug>/trustee` | The trustee portal: packets, questions for staff, the trustee's own training | Board and Governance is on and a trustee has an email on file; a trustee is not a staff account |

The student, teacher and family portals are the LMS's three, and the directory lists them first as one set.

The address starts with the `portal_base_url` setting (default `https://app.k12stack.org`; a district on its own server sets its own). Core › Portals lists every link with a copy button and an HTML snippet to paste into the website.

**How the directory stays inside the wall.** A visitor gets an anonymous session, as everywhere else in the app. `district_portals(slug)` finds the district through `_hire_orgs`, the job board's reviewed lookup, then switches into it the way `careers_job` does. It returns only public facts: name, colors, logo, website, city, and which portals are open. It is owned by `k12_app` like every other function, so nothing was added to the cross-district allowlist.

## Family welcome emails

A district chooses one of three modes in Settings › Parent portal › Family welcome emails (`family_welcome_mode`, owned by Campus Services):

- **off**: never sent.
- **manual** (default): the campus office sends them from Campus › Families, to every verified parent at its campuses who hasn't registered, or one parent at a time.
- **on_verification**: one goes out as soon as the campus verifies a parent.

Each email names the student and carries a one-time link to `/#/d/<slug>/family/welcome/<token>`.
- The link expires after `family_welcome_days` (default 14), and only its SHA-256 hash is stored.
- The parent must sign in (Google, or a code emailed to them) with the same address the email went to. The account then links to their guardian record (`claim_family_account`).
- An optional note from the district (`family_welcome_message`) is added to every email, and replies go to `family_email_reply_to`.
- Demo districts log the emails but never send them (`_queue_email`).

**A parent without the email** can still register. They sign in at the family portal with the address the campus has on file, and `link_family_account` links them if the sign-in provider verified that address. It never says whether an address is on file.

**Invitations** from the primary caregiver now send their own email, with a link to `/#/d/<slug>/family/invite/<token>`. The caregiver can cancel a pending one.

**Campus › Families** shows each verified family as Registered, Welcome sent, Link expired or Not invited yet. Each count opens the families behind it.

## Not yet

- Grades, attendance, fees and messages show which areas a person may see (from the permission engine). Their contents arrive with the LMS.
- Demo logins for parents. The demo district has families, but its guardians have no sign-in.
