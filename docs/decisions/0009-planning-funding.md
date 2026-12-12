# Decision 0009: the Planning and Funding Stack

2026-12-11. Defaults taken so the stack could be registered and built; the open items are the owner's.

## Taken
- **D1. One stack, not two products** (the directive, section 4). Improvement planning and grants compliance share one
  chain: district priority, campus goal, performance objective, strategy, action step, assigned employee, funding
  source, budget, supporting evidence, measured outcome. Every feature has to hold a link in it.
- **D2. Beside Business and Finance** (the owner's instruction). Group "Business and finance", sort 11, directly after
  Business and Finance at 10. The setup wizard suggests the same office; the district decides who runs it.
- **D3. Two modules, two departments.** `planning` (Planning and Accountability) and `federal_programs` (Federal
  Programs). A plan's approval and a compliance sign-off belong to different people, so their roles are separate.
  The directive's third part, Intelligence, is not a module: it is what the two do with Core's assistant and events.
- **D4. The money stays in Business and Finance.** A grant's award, budget and draws are finance records (0137). This
  stack keeps the compliance record and the plan, and names the grant, account and person by their Core record. It
  hears about budgets and spending through events and never reads finance tables.
- **D5. Registered as coming soon.** Listed in the wizard and on k12stack.org; no district can turn it on. It goes
  live with its first built phase, as Governance, Public Information and Elevate did.
- **D6. Read or not counted.** No requirement, deadline or percentage from state or federal law is in the system
  until its source is read and dated. Until then a screen says "Pause and confirm".
- **D7. Other products are not named in the product.** The directive names what this replaces. The catalog, the
  screens and the website describe the work and name no other vendor.

- **D8. The full directive governs** (received 15:12). Sending it is taken as the word to start: this work order is
  now current and the App waits (one work order at a time).
- **D9. The board's action is recorded, not required.** Educ. Code 11.251(a) says the board annually approves
  performance objectives and ensures plans are developed. It does not say the board approves the plan document. The
  plan keeps the date and reference of the board's action; approval inside the system is the office's.
- **D10. A requirement addressed is not a requirement met.** The plan shows which items of 11.252(a) and 11.253(d) a
  person pointed a need, objective or strategy at. No screen says compliant, complete or satisfied.
- **D11. Planned and actual never share a column.** Planned funding is entered here. Actual spending appears only
  when Business and Finance announces it. Until then the screen says it is not connected.
- **D12. A plan names its school year as text.** The stack must run alone, so it does not read Student Records'
  calendar tables. Where a count of working days is needed it will ask Core's `calendar_*` functions.
- **D13. No student is named** in a need, an objective or a measurement.
- **D14. Guidance is stored as guidance.** The TEA Self-Check Guide becomes a template with its own standing; a
  statute and a guide never share a "kind".
- **D15. Roles are the platform's.** The directive lists fourteen roles. They map to what exists: department roles in
  the two departments, campus heads, chiefs, the superintendent, and staff assigned to a strategy or action. No second
  role system is added.

- **D16. The plan in force stays in force.** A new version is a draft copy. The approved version stays sealed and in
  use until the new one is approved by a second person; then it is superseded, and the action steps, measurements,
  reviews and strategy statuses move to the new version. Totals never count a superseded version.
- **D17. A goal keeps its identity across versions** (its line), so a campus goal that supports a district goal still
  does after the district plan is revised. A copy to next year starts new lines.
- **D18. Review dates are the district's.** Educ. Code 11.252(a)(8) and 11.253(d)(7), as read, ask for formative
  criteria and periodic measurement and set no dates. A review's actual value is the latest measurement on file, not
  typed in; "expected by now" is a straight line and is labelled as arithmetic. A filed review is not edited.
- **D19. Overdue work is shown, never reassigned.** After the district's number of days an overdue action step is
  shown to whoever leads the plan.

- **D20. Committee checks are a reading aid and block nothing.** Each check says what the roster or the meetings
  show and names its subsection of Educ. Code 11.251, 11.252(e) or 11.253(g). How members are nominated, elected and
  selected is board policy (11.251(e)), which the system has not read, so nothing is enforced.
- **D21. A parent or community member is a name and a seat.** No address, phone or email is kept. A seat is ended,
  never deleted; a held meeting's record is written once.
- **D22. The requirement is the record, not the folder.** A requirement carries its campus, its responsible person,
  its date, its files and its history. "By area" and "by campus" are two listings of the same rows.
- **D23. The library is universal data and guidance stays guidance.** `fp_library` holds the 36 Title I, Part A
  items of the TEA Program Compliance Self-Check Guide, V 8.2 (March 2026), read from the agency's PDF on
  2026-12-12, each marked "Agency guidance" with the citation as the guide prints it, the statute read beside it,
  and a note wherever the two differ. A district cannot change it and adds requirements of its own on a grant. A
  newer version is new rows.
- **D24. Accepted is not compliant.** A reviewer who did not submit the documentation accepts or returns it; a
  return needs a reason; every step is kept. Screens count accepted requirements and say that is administrative
  completion. No screen, percentage or export says a grant or campus is compliant.
- **D25. A file is stored once.** Evidence is a link from a requirement to a Core document (one per SHA-256). The
  same file answers many requirements. Nothing filed is removed; a correction is a new file beside the old one.
- **D26. The award's money stays in Business and Finance.** The compliance record keeps the award, amendments and
  campus allocations as a person entered them, labelled so, with finance's grant id beside them. Nothing is
  calculated: no ranking, no 125 percent test, no reservation.
- **D27. Due dates are the district's.** The guide sets none, so none is invented. "Due soon" is a district
  setting (`federal_due_soon_days`).

## Open (the owner's)
- **P0. Order of work.** Settled by D8: this is the current work order and the App waits. Say so if the App should
  come first.
- **P1. The full directive.** Received 2026-12-11 15:12.
- **P2. The suggested office.** Default: the same office the wizard suggests for Business and Finance, because the
  owner placed the stack beside it. Many districts put improvement planning and federal programs under the academic
  office; a district moves it in its own org chart either way.
- **P3. The name.** "Planning and Funding Stack" in the catalog, matching "Business and Finance Stack". The
  directive's product name is K12Stack Planning & Funding. Default: keep.
- **P4. Department names.** "Planning and Accountability" and "Federal Programs". A district renames its own.
- **P5. Who reads the law.** As in Elevate (P4 there): sections are read one by one into the legal baseline, and the
  screens say no attorney has reviewed the readings until one has.
- **P6. Who approves a campus plan.** Default: the Planning and Accountability Director or a chief, never the person
  who submitted it. A district may want the principal's supervisor instead.
- **P7. Retention.** No series is verified for improvement plans or compliance evidence. Someone with the TSLAC
  schedules open should name them before any record here can be disposed of.
- **P8. Federal text.** ESEA and 2 CFR part 200 were read in paraphrase from stored copies. They need a verbatim read
  from the official sources before phase 5 counts anything from them.
- **P9. Three citations on the known-gaps list.** Educ. Code 11.251, 11.252 and 11.253 are cited on the screens and
  are not yet rules in the legal baseline, so phase 2 adds them to `core/tests/rule_coverage.baseline.json`, which
  needs the owner's agreement. Merging the phase 2 pull request is taken as that agreement. The proper home is the
  baseline, by the knowledge base's procedure, as Elevate did in its phase 4; that is in phase 3.
- **P10. Federal citations as known gaps.** 20 U.S.C. 6312 to 6315, 6318, 6321 and 7901 are cited on screens and
  were added to `core/tests/rule_coverage.baseline.json` as known gaps, as P9 did for Educ. Code 11.251 to 11.253.
  They are sources read, not rules in the legal baseline. Say so if they should go through the baseline instead.
- **P11. Who reviews.** Default: a Federal Programs Specialist or above, never the person who submitted. A district
  may want review at Manager or above.
- **P12. Retention of compliance evidence.** UNVERIFIED — LEGAL REVIEW REQUIRED. 2 CFR 200.334 was read (three
  years from the final financial report, with exceptions); no TSLAC series was matched, so nothing is ever disposed
  of and no date is computed.
