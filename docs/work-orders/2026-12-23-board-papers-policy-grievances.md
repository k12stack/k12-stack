# Work order: board papers, the policy page and grievances

Opened 2026-12-23. Files 0362 and 0363, and the public pages' reader in 0364. Held for the owner's merge.

Done when a trustee opens the papers in their packet, staff and the public can read adopted policy, and a parent can file a
grievance that is heard by someone it doesn't name, on the website and the iPhone.

## What was wrong (each reproduced on the demo)
- The trustee portal listed a paper's title and had no way to open it. Storage let only staff read it.
- There was nowhere to keep a closed-session paper, so a district would mail it.
- A teacher asking for a policy was refused. The public had no page.
- Only employees could file a grievance, in Human Resource. A parent had no path here, so nothing could be counted for the State.
- An employee's grievance could go to the very person it named, and be decided by them.

## Built
**Papers (0362).** Each paper in a published packet opens in the trustee portal and in the Packets screen. The file is read with the
person's own sign-in, checked against its fingerprint and opened. No link is made that someone else could use. Staff see how many times each
paper was opened, never by whom. A withdrawn packet closes its papers.

**Closed-session papers (0362).** Kept in a private place (`board-files`), apart from the district's documents. One person files a paper on an
item in a closed section, a different person releases it to the trustees they name, and it closes when the meeting day is over. Staff who open
one give a reason, which is logged with their name. This is off until a Manager turns on `governance_closed_papers`.

**Policy (0362).** Every employee has District policies: search, the text in force and the date adopted. A person in Board Services picks which
ones the public reads. The public page is `#/d/<district>/policies`. No policy is public until someone says so.

**Grievances (0363).** `#/d/<district>/grievance` says who hears one and the days that count, with no sign-in. Signed in with an emailed code, a
person files, adds to it, adds a paper, appeals and withdraws. Board Services enters the ones that come on paper.
- Levels: the principal, or central office when it isn't about a campus; then the superintendent or someone they name; then the Board. A
  central office step in between is a setting.
- No one a grievance names can hear it, see it here or decide it. When a name turns up later, the step moves to someone else.
- The hearing, its record and the decision are entries that can't be edited. The Board's step proposes an agenda item with no name on it.
- Private: only the person who filed, the person hearing it, the head of Board Services and counsel. Notices, emails and the log carry a
  number, never what it is about.
- Employees still file in Human Resource, which now follows the same rule on who hears it. Theirs show in the list by number only.
- The state report is a draft on screen, marked for review. It is not the State's file and nothing is sent.

**iPhone.** The same screens, from the same server answer, so the two can't differ. The sign-in screen opens the district's Board pages with no
staff account: policies, grievances and the trustee portal. Settings opens them too.

## Read at the source, December 23, 2026
The full table, with what each reading does and doesn't settle, is in `docs/knowledge-base/grievances/README.md`. Its five citations were added
to `core/tests/rule_coverage.baseline.json`, the list of laws the code names that are not in the legal baseline; that needs the owner's agreement.
- **June 17, 2027 is confirmed.** The Texas Education Agency's letter "New Grievance Data Reporting Requirement"
  (https://tea.texas.gov/taa-letters/new-grievance-data-reporting-requirement): grievances filed June 1, 2026 to May 31, 2027, reported with
  the 2026-27 PEIMS Summer Submission, due June 17, 2027, resubmission July 15, 2027. It lists the data fields. A charter school, and a
  district with a valid exemption in its Innovation Plan, does not have to report.
- **The days** come from the enrolled S.B. 12, 89th Legislature (Education Code chapter 26A,
  https://capitol.texas.gov/tlodocs/89R/billtext/pdf/SB00012F.pdf): 60 days to file (90, or 30 after being told how, if first tried
  informally), 20 to appeal, a hearing by the 10th day, a decision by the 20th day after it, the Board by the 60th day, its decision by the
  30th.
- **UNVERIFIED — LEGAL REVIEW REQUIRED:** the chapter as codified (the statutes site would not show its text), and whether "days" means calendar
  or business days. K12 Stack counts calendar days. A late one is marked late and still heard. A district may set a shorter number for itself and a longer one for
  the person filing, never the other way.

## Defaults a district may change, for the owner to confirm
- Taking grievances on the page (`grievance_intake`) is off. So are closed-session papers (`governance_closed_papers`).
- A grievance is kept private from the Board Services Specialist.
- A person may file five grievances a day and add twenty notes a day.

## For counsel first
- Who may see a closed-session paper, and when.
- Chapter 26A as codified, and how days are counted.
- Whether the district may publish its policy text: it is often licensed.
- The appeal to the Commissioner after the Board's decision (taken out: the section was never read). The page says to ask counsel or the agency, and cites no section; no deadline is counted.
- Whether the district's Innovation Plan exempts it from the report.
- The five business days' notice of added information the Board will rely on. It is not automated.

## Not tested
- No browser ran here. The new smoke steps run in GitHub's screens check. The answers they use were recorded from the demo district.
- The iPhone code has not been compiled or run: there is no Swift compiler here.
- Emailing a code from the iPhone, and opening a stored file from a hosted district.

## Still to do
- Adopting a brand-new policy through the Board, and retiring one.
- A download of a policy as a file; today the text is on the page.
- The State's file format for grievances, once the agency publishes it.
- A one-person Board office can't release a closed paper it filed itself: the superintendent releases it.

## Wiki and website lines
- Trustees open the packet and every paper in it, on the web or the iPhone. Staff see how many times, never who.
- Every employee can read and search the policies the Board adopted. The district picks which ones the public reads too.
- Parents, students and the public can file a grievance, follow it, and appeal it up to the Board. No one it names hears it.
- Try it in the demo: Board policies, File a grievance and the Trustee portal, from the district's page.
