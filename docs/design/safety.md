# K12stack Safety and Security stack: research and design

Written December 16, 2026 for the owner. Copied into the repository on December 17, 2026 as the design the build follows. The build's own choices are in `docs/work-orders/2026-12-17-safety.md` and `docs/decisions/0010-safety.md`.

## Bottom line

Build a Safety and Security stack that proves, campus by campus, that each Texas safety duty was done on time. Leave the threat assessment case file in TEA’s Sentinel system, where state rule has required it since August 1, 2025.

This document is research and design only. Nothing was built, and no repository, database or deployment was changed.

**The four findings that shape the design**

1. **Sentinel already owns the most sensitive record.** Districts must conduct and report every behavioral threat assessment in Sentinel, and use it to transfer them. A second case file in K12stack would add risk and no value. The stack tracks that each required step happened and holds no case content by default.
2. **Districts fail on follow-through, and the state’s own numbers show it.** TEA’s 2024-2025 report found exterior doors that did not close, latch and lock at 36.57% of campuses assessed. It found 19.20% of districts missed the twice-yearly maintenance checks, and 22.93% had threat teams without the required training. K12stack already has work orders, staff credentials and board packets in one Core, so a finding can be followed to its fix.
3. **The rules moved in 2026, and a new audit cycle has just begun.** The facility standards moved to 19 TAC §103.1215 on September 1, 2026. The drills rule changed on July 26, 2026. A new rule for extracurricular events took effect September 23, 2026. The three-year audit cycle for districts now runs September 1, 2026 to August 31, 2029.
4. **The stack should not try to be the alarm.** Panic alert, visitor kiosks and video are life-safety systems that districts already buy. The stack records that they exist, were tested and work. It does not replace them.

**What is proposed**

- One stack, named Safety and Security, with twelve working areas and tables prefixed `ss_`.
- Rules held as data with the day each was read, as Transportation does. No screen says “compliant”. Screens say what evidence is on file, what is missing and what is due.
- Nine build phases after this one, grouped into four merges.
- Ten decisions that are yours and eight questions for counsel, each with a recommended default. They are in the last section before Sources.

**How far to trust this**

TEA’s letters and adopted rule texts were read on TEA’s own site on December 16 and 17, 2026. The official statutes site would not open, so statute text was read from a copy last verified May 26, 2025. Changes made by the 2025 Legislature come from TEA’s July 17, 2025 letter. Each gap is listed under “What could not be confirmed”.

## What Texas requires

Texas school safety duties come from three layers: statute (Education Code chapter 37), commissioner rule (19 TAC chapter 103), and guidance from TEA and the Texas School Safety Center (TxSSC). The tables keep the three apart. “Law” is statute, “Rule” is an adopted commissioner rule, and “Guidance” is everything else.

All sources were read on December 16 and 17, 2026.

### Plans, committee and audit

| Duty | What the district must do | When | Standing and source |
| --- | --- | --- | --- |
| Emergency operations plan (EOP) | Adopt a multihazard plan. It names a chain of command and covers portable buildings, people with disabilities, parent notification, psychological safety and substitute access. | Kept current. The public may verify it was reviewed in the last 12 months. | Law: [TEC §37.108](https://texas.public.law/statutes/tex._educ._code_section_37.108) |
| EOP changes from 2025 | Use standard response protocol terms. Cover prevention, mitigation, preparedness, response, reunification and recovery. Add provisions for extracurricular activities. | In force for 2025-2026 | Law, as described by [TEA, July 17, 2025](https://tea.texas.gov/about-tea/news-and-multimedia/correspondence/taa-letters/school-safety-89th-legislative-updates) |
| EOP review by TxSSC | Send the plan when TxSSC asks. Fix any deficiency. Unfixed deficiencies lead to a public hearing and can lead to a conservator. | Within 30 days of a request. TxSSC escalates at one month and at three months. | Law: [TEC §37.2071](https://texas.public.law/statutes/tex._educ._code_section_37.2071) |
| Safety and security audit | Audit every facility using TxSSC procedures. Report results to the board and to TxSSC. Certify that safety allotment money was spent as the law allows. | Every three years. The district cycle runs September 1, 2026 to August 31, 2029. | Law: TEC §37.108(b). Cycle dates: [TxSSC audit toolkit](https://txssc.txstate.edu/tools/ss-audit-toolkit/) |
| Safety and security committee | Seat the listed members, including the board president, a second trustee, the superintendent, a classroom teacher, law enforcement, emergency management and two parents. Since 2025, a special education administrator as well. Post notice as for a board meeting. | Once each semester and once in the summer | Law: [TEC §37.109](https://texas.public.law/statutes/tex._educ._code_section_37.109). 2025 change per TEA’s July 17, 2025 letter |
| Train derailment and polling places | Add a derailment policy when a facility is within 1,000 yards of a track. Add a policy for buildings used as polling places. | In the EOP | Law: TEC §37.108(d) and (e) |

### Buildings, doors and equipment

| Duty | What the district must do | When | Standing and source |
| --- | --- | --- | --- |
| Exterior doors | Keep them closed, latched and locked unless actively monitored or inside a secured area. Number every exterior door inside and out. | Always | Rule: [19 TAC §103.1215](https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-08-103-1215.pdf), in force September 1, 2026, replacing §61.1031 |
| Weekly door inspection | Board policy must require an inspection of every exterior door during school hours. Findings go to the principal and the safety committee and are kept for the audit. | At least weekly | Rule: §103.1215(d)(1) |
| Maintenance checks | Confirm doors, window locks, fences and gates, panic alerts, 9-1-1 location data, key boxes and radios all work. Fix deficiencies promptly. | At least twice a year | Rule: §103.1215(d)(3) |
| Site plans | Keep an accurate floor plan with door numbers, oriented to true north, in each main office. Send electronic copies to 9-1-1, DPS, emergency service districts, law enforcement and first responders, and allow a walk-through. | Kept current | Rule: §103.1215(d)(2). Law: [TEC §37.117 as added by HB 3](https://texas.public.law/statutes/tex._educ._code_section_37.117) |
| Security review of new space | Review each new, acquired or substantially renovated facility before students occupy it. Certify the review in Sentinel. | Sentinel certification from August 1, 2026 | Rule: §103.1215. [TEA, September 24, 2026](https://tea.texas.gov/sites/default/files/taa-letters/taa-2026-09-24-school-safety-updates.pdf) |
| Annual certification | Certify compliance with the facility and operating standards as part of the ongoing audit. Keep it locally and give it to TEA on request. | Yearly | Rule: §103.1215 |
| Silent panic alert | Give every classroom silent panic alert technology that reaches emergency services. | From 2025-2026 | Law: TEC §37.117 as added by SB 838 |
| Breaching tool and shield | Keep at least one breaching tool and one ballistic shield at each campus. | From 2025-2026 | Law (HB 33), as described by TEA’s July 17, 2025 letter |

### Drills, exercises and events

| Duty | What the district must do | When | Standing and source |
| --- | --- | --- | --- |
| Secure drill | Practice locking the perimeter against an outside threat. | 1 each school year | Rule: [19 TAC §103.1209](https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf), amended July 26, 2026 |
| Lockdown drill | Practice securing rooms against a threat inside. | 2 each school year, 1 each semester | Rule: §103.1209 |
| Evacuation drill | Practice leaving the building. | 1 each school year | Rule: §103.1209 |
| Shelter drill | Practice shelter for severe weather or hazardous materials. | 1 each school year | Rule: §103.1209 |
| Fire drill | Follow the local fire authority. Where there is none, hold four. | Local rule, or 4 each year, 2 each semester | Rule: §103.1209 |
| Drill accommodations | Name a person to see that each campus reviews every IEP and Section 504 plan for safety needs. Document accommodations locally. Put no personal information in the EOP. Only staff may assist a student. | Each year | Rule: §103.1209(d), from SB 57 |
| Active threat exercise | Optional. If held: two weeks’ notice, opt-in, no surprise, an after-action review, and data sent to TxSSC. | When the district chooses to hold one | Rule: [19 TAC §103.1211](https://www.law.cornell.edu/regulations/texas/19-Tex-Admin-Code-SS-103-1211) |
| Extracurricular events | Write a site security and medical plan for events over 250 people. Staff one uniformed peace officer per 1,000 at events over 1,000. Keep emergency equipment ready and name an incident commander. | From September 23, 2026 | Rule: 19 TAC §103.1217, per TEA’s September 24, 2026 letter |

### Threat assessment

| Duty | What the district must do | When | Standing and source |
| --- | --- | --- | --- |
| A team for each campus | The board sets up a threat assessment and safe and supportive school team. Members complete TxSSC or service center training. | Standing | Law: [TEC §37.115](https://texas.public.law/statutes/tex._educ._code_section_37.115) |
| Special education knowledge | When the student receives special education, add a member who knows the student’s disability. | Each such case | Law (HB 6 and HB 121), per [TxSSC](https://txssc.txstate.edu/tools/tam-toolkit/requirements) |
| Parent notice | Tell the parent before the assessment, invite them to take part, and share findings afterward. | Each case | Law: TEC §37.115(f-1) and (f-2) |
| Serious risk | Report to the superintendent at once. The superintendent tries at once to reach the parent. | Each case | Law: TEC §37.115(h) |
| Staff notice | Tell teaching staff who may be affected about a threat to the campus. | As soon as safe and practicable | Law (HB 2), per TEA’s July 17, 2025 letter |
| Use Sentinel | Conduct and report every assessment in Sentinel with the state instrument, manual and field guide. Transfer assessments through Sentinel when a student moves. Upload older cases. | Since August 1, 2025 | Rule: [19 TAC §103.1213](https://regulations.justia.com/states/texas/title-19/part-2/chapter-103/subchapter-cc/section-103-1213). [TEA, April 17, 2025](https://tea.texas.gov/about-tea/news-and-multimedia/correspondence/taa-letters/behavioral-threat-assessments-in-sentinel) |
| Keep the record | Keep team materials in the student’s school record until the student turns 24. | To age 24 | Law: TEC §37.115(j-1) |

### State monitoring

| Duty | What the district must do | When | Standing and source |
| --- | --- | --- | --- |
| Intruder detection audit | A regional team tests campus access and reviews door logs. The report goes to the superintendent and the safety committee. | Yearly across the region, with seven days’ notice to the superintendent | Law: [TEC §37.1084](https://texas.public.law/statutes/tex._educ._code_section_37.1084) |
| Corrective action after a finding | Put the finding on a board agenda, fix door defects, train staff and substitutes in person, send TEA an improvement plan, and review it at the next committee meeting. | Within 60 calendar days | Guidance: [TEA 2024-2025 report](https://tea.texas.gov/about-tea/government-relations-and-legal/government-relations/report-on-school-safety-and-security-in-texas-2024-2025.pdf) |
| District vulnerability assessment | TEA assesses access control, emergency procedures and the other duties, and reports required corrective actions. | About once every four years, chosen at random | Law: [TEC §37.1083](https://texas.public.law/statutes/tex._educ._code_section_37.1083) |
| Sentinel upkeep | Enter next year’s calendar and verify facility addresses and emergency contacts. Record closures at once. Update the superintendent’s contact after a change. | By June 30 each year. Changes within three business days. | Rule: §103.1213(e)(3) |
| Emergency events | Report events such as a firearm found on campus or a bomb or terroristic threat in Sentinel. This does not replace the report to local law enforcement. | Each event | Rule: §103.1213(e)(3)(D) |
| Enhanced monitoring | Campuses with repeated audit findings are placed in tiers with closer oversight. | When TEA assigns it | Guidance: [TEA, April 16, 2026](https://tea2.tea.texas.gov/system/files/taa-letters/taa-2026-04-16-school-safety-updates.pdf) |
| Conservator | The commissioner may assign a conservator when a district refuses monitoring or leaves a finding open for a year. | From September 1, 2026 | Rule: 19 TAC §103.1219, per TEA’s September 24, 2026 letter |

### People, training and money

| Duty | What the district must do | When | Standing and source |
| --- | --- | --- | --- |
| Armed officer at each campus | Have an armed security officer present in regular school hours, or claim a good cause exception by board action with a written alternative standard. | Review and renew the exception every year, from 2025 | Law: TEC §37.0814 and HB 121. Explained by [TASB](https://tasb.org/resources/faqs-about-armed-security-officers) |
| School marshals | Adopt written regulations for marshals. | From 2025 | Law (SB 870), per TEA’s July 17, 2025 letter |
| Mental health training | Train every employee who regularly works with students. | 50% before 2026-2027, 75% before 2027-2028, all before 2028-2029 | Rule: [19 TAC §153.1015](https://www.law.cornell.edu/regulations/texas/19-Tex-Admin-Code-SS-153-1015) |
| Public information officer | Have one certified by TDEM, with yearly continuing education. | Within a year of appointment | Law (HB 33), per TEA’s July 17, 2025 letter |
| Meetings with the sheriff | Attend the sheriff’s school safety meetings. | Twice a year in counties under 350,000 people, yearly in larger ones | Law (HB 33 and HB 121), per TEA’s July 17, 2025 letter |
| Safety allotment | Spend the allotment only as the law allows. It is $20 per student in attendance and $33,540 per campus. | Certified in the audit | Law: TEC §48.160, per TEA’s July 17, 2025 letter |

### Confidentiality and public access

- Audit and monitoring records are confidential under Government Code §418.177 and §418.181 and are not released under the Public Information Act. Source: TEC §37.1083(j) and 19 TAC §103.1213(d).
- The public may still verify nine things about the plan, such as that it exists, when it was reviewed, what drills are held and when the audit was done. Source: TEC §37.108(c-2).
- The safety committee falls under the Open Meetings Act and may meet in closed session as that act allows. Source: TEC §37.109.
- Student threat assessment records are education records under FERPA. TxSSC’s summary of who may see them is on its [FERPA and HIPAA page](https://txssc.txstate.edu/tools/tam-toolkit/ferpa-hipaa).

### What could not be confirmed

- **Statute text.** The official statutes site did not open. Statutes were read from a copy last verified May 26, 2025, before the 2025 changes took effect. Those changes are taken from TEA’s letter, not from the amended text.
- **Two new rules.** The full texts of §103.1217 and §103.1219 were not read. Their content comes from TEA’s September 24, 2026 letter.
- **Fire drills.** The count depends on each district’s local fire authority.
- **Audit reporting window.** TxSSC has not yet set the reporting dates for the 2026-2029 district cycle.
- **Retention.** The state retention schedule for school districts names fire drill records, evacuation plans and visitor logs only. It names no series for threat assessments, audits, lockdown drills or door inspections.
- **Notes beside Sentinel.** No source read says whether a district may keep its own threat assessment notes outside Sentinel.
- **First aid duties.** TEA’s assessments also check bleeding control stations, defibrillator upkeep and opioid antagonist policy. Those statutes were not read.
- **Next session.** The Legislature convenes January 12, 2027. At least one prefiled bill would change how the safety allotment may be used.

## What a good module does

A good safety module turns each duty into a dated task with an owner, follows every finding to its fix, and can hand an auditor the evidence in minutes. It is judged on follow-through, because that is where Texas districts are measured and where they fall short.

### The problem a district faces

These four problems are drawn from the state findings and the review below. They are not quotes from district staff.

- The weekly door inspection is logged, but nothing ties a broken latch to a repair or shows that it was fixed.
- The state team gives seven days’ notice. Drill logs, committee minutes and inspection records sit in different places.
- The same staff handle inspections, drills, training and threat assessment, each in a separate system.
- A finding starts a 60-day clock, and no shared system tracks it.

### Where districts fall short, by the state’s count

TEA assessed about 376 districts and 2,235 campuses in 2024-2025. Drills were held almost everywhere. The gaps were in maintenance, records and training.

| What TEA found | Share |
| --- | --- |
| Campuses with exterior doors that did not close, latch and lock properly | 36.57% |
| Campuses without required door labels | 45.52% |
| Campuses without an accurate map | 28.60% |
| Campuses without compliant silent panic alert | 13.47% |
| Districts whose threat teams lacked the required training | 22.93% |
| Districts that missed the twice-yearly maintenance checks | 19.20% |
| Districts with no documented radio testing | 12.27% |
| Districts that did not post committee meetings like board meetings | 12.27% |
| Districts relying on a good cause exception for armed officers | 55.47% |
| Campuses that held their weekly door inspections | 99.28% |

In intruder audits, 13.17% of campuses had a finding. Of exterior door findings, 42.02% were unlocked doors, 35.87% were broken doors and 15.02% were propped doors. Campuses with gaps in their door logs were more than twice as likely to have a door finding. Source: [TEA 2024-2025 report](https://tea.texas.gov/about-tea/government-relations-and-legal/government-relations/report-on-school-safety-and-security-in-texas-2024-2025.pdf).

The lesson is plain. Districts hold the inspection and log it. The broken door then stays broken.

### What Uvalde’s review found about the district’s own systems

The Texas House committee’s findings read like a list of software requirements.

- A teacher reported a door that did not always lock, and no work order was ever issued.
- Propped doors were known and were not treated as serious.
- Staff did not always get alerts, because of weak Wi-Fi, phones left off and the need to log in on a computer.
- There were 47 secure or lockdown events in about three months, about 90% tied to one recurring cause, and staff stopped reacting.

Source: [ASIS summary of the House report, August 2022](https://www.asisonline.org/security-management-magazine/monthly-issues/security-technology/archive/2022/august/systemic-failures-investigation-reveals-shortcomings-of-uvalde-school-shooting-response/).

### The products districts use now

Five were reviewed. Public review evidence for this market is thin, and that is stated where it applies.

| Product | What it covers | What users and records say | Source |
| --- | --- | --- | --- |
| Sentinel (TEA) | Threat assessments, audit and assessment documents, calendars, contacts, closures and event reports. Free and required. | It is the state’s record, not a district’s daily tool. It does not run drills, door inspections, work orders or training. | TEA letters, 2025 and 2026 |
| Raptor Technologies | Visitor and volunteer management, emergency management, drill manager, reunification. | Visitor product rated 4.5 of 5 from 29 reviews. Praise for ease and ID scanning. Complaints about kiosk and printer stability, slow support in a 2026 review, a dated interface and weak reporting. The vendor said in 2022 that over 80% of Texas public schools used one of its products. | [Capterra](https://www.capterra.com/p/111900/Raptor-vSoft/reviews/), [Raptor, March 2022](https://raptortech.com/?p=46331) |
| Navigate360 | Emergency management, threat assessment case management, tip line, training. | Rated 4.5 of 5 from 37 reviews. Cost is rated at the top of the scale. Setup usually takes one to three months. Review text was not readable. | [G2](https://www.g2.com/products/navigate360/reviews) |
| CENTEGIX | Wearable panic badge, campus mapping, visitor management, reunification. | The vendor says the badge works without Wi-Fi or cell service. No independent reviews were found. | [CENTEGIX](https://www.centegix.com/state-school-safety-standards/tx-school-safety-standards/) |
| CrisisGo | Panic alert, drills, reunification, messaging. | Listed in TEA’s panic alert vendor directory. Reviews were not read. | [TEA vendor directory, spring 2025](https://tea.texas.gov/texas-schools/health-safety-discipline/spat-vendor-list-flat.pdf) |

TEA’s directory lists more than 30 panic alert vendors. A listing is not an endorsement.

### What to match, what to avoid, what Core makes better

**Match**

- Fast check-in on a phone, with no training needed.
- A drill log that takes under a minute.
- A campus view and a district view of the same data.
- Reunification rosters that work in a parking lot.

**Avoid**

- A second threat assessment case file beside Sentinel.
- Tools that need campus Wi-Fi to work.
- Alerts for routine events, which teach staff to ignore alerts.
- A dashboard that says “compliant”. Only an auditor can say that.
- Hardware and kiosks. Supporting them is the main complaint against the market leader.

**Better because of Core**

- A door finding becomes a work order in the Work Order stack, and the finding closes only when the door is re-checked.
- Training status comes from Human Resource credentials, so a threat team’s roster shows who is untrained.
- Committee meetings and good cause exceptions go to the board through Board and Governance.
- Buildings, rooms and doors come from the same facility records the other stacks use.
- Students for reunification come from Student Records, under its masking and logged reveal.
- Records follow the district’s adopted retention schedule and legal holds.

### What each role needs day to day

| Role | Needs | The screen that answers it |
| --- | --- | --- |
| Campus principal | What is due this week at my campus, and what is still open? | Campus safety week: door inspection, drills due, open findings, staff to train |
| District safety director | Which campuses are behind, and are we ready if the state team arrives next week? | District board by campus, finding clocks, evidence binder |
| COO | Are findings being fixed, what does it cost, and what must go to the board? | Findings to work orders, aging and cost, board items due |
| Superintendent | What must I sign, and is anything overdue with TEA? | Certifications, Sentinel dates, exception renewals |
| Maintenance staff | Which door, what is wrong, and how urgent is it? | Work order with the door number and a photo |
| Teacher | How do I report a door that will not lock? | One-tap deficiency report on the phone |

## The stack design

Safety and Security is one stack with twelve working areas. It holds the district’s own safety work and the evidence for it. It connects to the other stacks through events only, as every K12stack stack does.

The design follows the repository’s stack playbook and mirrors Transportation, the newest stack. The repository was read at commit `c63326a` and was not changed.

### Catalog entry

| Item | Proposed value |
| --- | --- |
| App id | `safety` |
| Name | Safety and Security |
| Table prefix | `ss_` |
| Suggested office | Chief Operating Officer by default. A district may assign it to a safety chief or police chief. |
| Department | Safety and Security |
| Menus | Today, Calendar, Doors, Drills, Plans, Audits and findings, Committee, Threat teams, People and coverage, Equipment, Events, Incidents, Evidence |

### What lives where

Sentinel keeps the state’s record. K12stack keeps the district’s work and proof. The other stacks do the fixing, staffing and reporting.

### The twelve working areas

| # | Area | What it does | Duty it serves |
| --- | --- | --- | --- |
| 1 | Requirements and calendar | Holds each rule as data with its source and the day it was read. Builds a dated safety calendar for every campus. | All |
| 2 | Plans | Registers the EOP, its annexes, review dates and TxSSC review requests with their deadlines. | TEC §37.108, §37.2071 |
| 3 | Drills and exercises | Schedules and logs each drill type, with an after-action note and the accommodation review. | 19 TAC §103.1209, §103.1211 |
| 4 | Doors and inspections | Runs the weekly exterior door inspection and the twice-yearly maintenance checks against a door register. Takes deficiency reports from any staff member. | 19 TAC §103.1215(d) |
| 5 | Site plans and security reviews | Tracks floor plan versions, who received them, walk-throughs, and reviews of new or renovated space. | §103.1215(c) and (d)(2) |
| 6 | Audits and findings | Runs the three-year audit. Records state audits and assessments. Puts every finding on a clock with an owner and a corrective action. | TEC §37.108(b), §37.1083, §37.1084 |
| 7 | Committee | Checks membership against the required seats. Tracks meetings, notice, minutes and recommendations. | TEC §37.109 |
| 8 | Threat teams | Tracks each campus team, its training and a process log with no case content. | TEC §37.115 |
| 9 | People and coverage | Records how each campus meets the armed officer duty, the good cause exception and its yearly renewal, and safety training status. | TEC §37.0814, 19 TAC §153.1015 |
| 10 | Equipment | Registers panic alert, radios, key boxes, breaching tools, shields and first aid equipment, with test dates. | TEC §37.117, §103.1215(c) |
| 11 | Events | Holds the security and medical plan for each large extracurricular event. | 19 TAC §103.1217 |
| 12 | Incidents and reunification | Logs incidents, the reports and notices each one triggers, reunification and the after-action review. | §103.1213(e)(3), TEC §37.108 |

Evidence and reports draw from all twelve.

### Data model in outline

Every district table uses the Core patterns already in the repository: `_org_table()` with the organization wall, the legal hold guard, writes only through server functions that call `authorize()`, and `_hand_functions_to_app()` at the end of each migration.

| Tables | Hold | Class |
| --- | --- | --- |
| `ss_sources`, `ss_requirements` | Each rule, its standing (law, rule or guidance), its cadence and the day it was read. Shared by all districts. | Open |
| `ss_campus_profile` | Facts that change a campus’s duties: rail within 1,000 yards, polling place, portables, local fire drill count, county size. | Internal |
| `ss_calendar_items` | Each dated duty, its owner and its state. | Internal |
| `ss_doors` | The door register: number, location, type, remote lock, secured area. | Security confidential |
| `ss_inspections`, `ss_inspection_results` | Weekly door inspections and twice-yearly maintenance checks, door by door. | Security confidential |
| `ss_deficiencies` | A reported defect, its source, its work order and its re-check. | Security confidential |
| `ss_site_plans`, `ss_plan_shares` | Floor plan versions, each agency that received one, and walk-through dates. | Security confidential |
| `ss_space_reviews` | Security reviews of new, acquired or renovated space and the Sentinel certification date. | Security confidential |
| `ss_drills`, `ss_drill_reviews` | Drill type, date, duration, after-action notes, and whether accommodations were reviewed. Counts only. | Internal |
| `ss_exercises` | Active threat exercises: notice date, opt-in count, data sent to TxSSC. | Internal |
| `ss_plans`, `ss_plan_parts`, `ss_plan_reviews` | The EOP, its annexes, reviews and TxSSC requests. | Security confidential |
| `ss_audits`, `ss_findings`, `ss_actions` | Audits and assessments of every kind, findings with deadlines, corrective actions. | Security confidential |
| `ss_committee_seats`, `ss_meetings` | Required seats and who fills them, meetings, notice and minutes. | Open, except closed session |
| `ss_teams`, `ss_team_members` | Threat teams and each member’s training status. | Internal |
| `ss_bta_log` | Process steps and dates for an assessment. No name, no narrative. | Student restricted |
| `ss_coverage` | How each campus meets the armed officer duty, board action dates and renewal dates. Counts, not names. | Personnel restricted |
| `ss_equipment`, `ss_equipment_tests` | Equipment, location and test results. | Security confidential |
| `ss_event_plans` | Event, expected attendance, plan, officers assigned, incident commander. | Internal |
| `ss_incidents`, `ss_notices` | Incident log and each required report or notice with its time. | Security confidential |
| `ss_reunifications`, `ss_reunification_rows` | A reunification and the release of each student to an authorized adult. | Student restricted |
| `ss_evidence` | The binder index, pointing to paper filed once in Core. | Follows the paper |

### How it connects

Stacks connect through events only. Event names are proposals to confirm against each stack’s event list in the build session.

| Direction | Event | Effect |
| --- | --- | --- |
| Out to Work Order | `safety.deficiency.reported` | A work order opens with the door number, a photo and a priority. |
| In from Work Order | Work order completed | The deficiency moves to “fixed, awaiting re-check”. It closes only after a re-check. |
| In from Human Resource | Credential earned or expiring | Training status updates for threat teams, drills staff and the public information officer. |
| Out to Board and Governance | `safety.exception.renewal_due`, `safety.finding.board_item_due` | A board item is drafted for the good cause exception or a state finding. |
| Out to Public Information | `safety.meeting.scheduled` | Committee notice is posted as board notice is. |
| In from Project Management | Project nearing completion | A security review of the new space is due before students occupy it. |
| In from Facility Rental and event calendars | Event booked with attendance over 250 | An event plan is due. |
| In from Student Records | Enrollment roster | Reunification can list students, under Student Records masking. |
| Out to Communications | `safety.incident.notice_due` | A parent or staff notice is drafted for a person to send. |
| In from Transportation | Buses available | Evacuation transport appears in the incident view. |

### Roles and who sees what

Access follows the authority model already in Core. The stack adds campus scope and three grants that are given by name.

| Role | Sees | Does not see |
| --- | --- | --- |
| Safety department roles, Clerk to Director | All campuses: calendar, doors, drills, plans, audits, equipment, events | Threat process log, unless granted by name |
| Chief of the home office (COO by default) | Everything the Director sees, plus district rollups | Threat process log, unless granted by name |
| Campus principal and assistant principal | Their own campus only | Other campuses. The district plan’s restricted annexes. |
| Campus threat team member | Their campus’s team roster, training and process log | Other campuses’ logs |
| District police or school resource officer | Site plans, door register, drills, events, incidents | Any student data. The threat process log. |
| Maintenance staff | Deficiencies sent to them, through Work Order | The audit or plan the deficiency came from |
| Any staff member | A one-tap deficiency report and their own drill duties | Everything else |
| Superintendent | Everything, with each read logged and noticed, as Core already does | Nothing withheld |
| Trustee | Board packets prepared in Board and Governance | All district records in this stack |
| Outside committee member | Meeting packets sent to them. No login by default. | The system itself |

Three grants are given to a named person and are logged: the threat process log, the restricted plan annexes, and the reunification roster.

### Confidentiality by design

**Threat assessment.** Sentinel holds the case. By default this stack holds only a process log: campus, dates, the steps the law requires, an outcome category and the Sentinel reference. It holds no student name and no narrative.

- The steps tracked are the ones in TEC §37.115: parent notified before the assessment, parent given the chance to take part, findings shared, consent obtained before any mental health referral, and the superintendent told at once when the risk is serious.
- A link to the student is off by default. If a district turns it on, the link runs through Student Records, is masked, and each reveal is logged with a reason.
- Threat content never appears in a notification, an AI prompt, an export, a search result or an offline copy.
- The log follows the student’s record retention. The law keeps assessment materials in the student’s school record until age 24 (TEC §37.115(j-1)).

**FERPA.** Threat team members act as school officials with a legitimate educational interest. The U.S. Department of Education says a team may include outside members only if they meet the school official conditions. The stack records who is on each team and under what designation. It does not hold law enforcement unit records, which FERPA treats differently.

**Security-sensitive records.** Audits, plans, site plans, door registers and findings are confidential under TEC §37.108(c-1), §37.1083(j) and §37.1084, and Government Code §418.177 and §418.181. Each such record carries a “security confidential” flag. A flagged record is kept out of public reports and out of anything sent outside the district. Its exports are watermarked.

**What the public may see.** TEC §37.108(c-2) lists facts a district must confirm on request. The stack prints that verification sheet and nothing more.

**Students with disabilities.** Drill rules require accommodations and forbid personal information in the EOP. The stack records only that accommodations were reviewed and how many apply. The details stay in the special education system.

**Committee.** Meetings follow the Open Meetings Act. Minutes are public unless the matter was heard in closed session. The stack marks each item open or closed.

### Retention

The repository’s rule is never to invent a retention period. The table shows what the state schedule gives and what it does not.

| Record | Period | Source |
| --- | --- | --- |
| Fire drill records | 3 years | TSLAC Local Schedule SD, Part 14 |
| Fire inspection reports | 5 years | TSLAC Local Schedule SD, Part 14 |
| Evacuation plans | Until superseded | TSLAC Local Schedule SD, Part 14 |
| Visitor logs | 3 years | TSLAC Local Schedule SD, SD3625-07 |
| Threat assessment materials | In the student’s school record until age 24 | TEC §37.115(j-1) |
| Weekly door inspection results | “Kept for audit”. No period given. | 19 TAC §103.1215. UNVERIFIED — LEGAL REVIEW REQUIRED |
| Lockdown, secure, shelter and evacuation drill records | No series found | UNVERIFIED — LEGAL REVIEW REQUIRED |
| Safety and security audits, state findings, corrective actions | No series found | UNVERIFIED — LEGAL REVIEW REQUIRED |
| Committee minutes | Board minutes are permanent. Whether that covers this committee is not confirmed. | UNVERIFIED — LEGAL REVIEW REQUIRED |

Default: until counsel answers, nothing in an unverified row is ever deleted. Retention periods are held as data, so counsel’s answers go in without a code change.

### Key workflows

**The campus safety week.** A principal opens Today and sees what is due this week: the door inspection, any drill, any open finding, any re-check. Each item is one tap to start.

**Door inspection to fix.**

1. An assigned person walks the exterior doors on a phone. Each door is closed, latched and locked, or it is not.
2. A failed door opens a deficiency with a photo.
3. The deficiency opens a work order through an event.
4. When the work order closes, the door goes to “fixed, awaiting re-check”.
5. A second person re-checks it. Only then does it close.
6. Results go to the principal and the committee, as the rule requires.

This closes the gap the Uvalde report described, where a faulty lock was known and no work order was issued.

**A drill.** The calendar proposes dates that meet the per-semester rules. The principal confirms. After the drill, the lead logs time, duration and what went wrong. Problems become deficiencies or training items.

**A state finding.** An intruder detection audit or vulnerability assessment is entered with its findings. Each finding gets an owner, a corrective action and the 60-calendar-day clock TEA reported. The superintendent and committee see it, as the law requires. The board item is drafted in Board and Governance.

**The three-year audit.** The stack opens the audit for the cycle that began September 1, 2026. Evidence already logged fills most of it. The audit team walks each site for the rest. Results go to the board and to TxSSC by the district, not by the stack.

**A threat assessment.** The team works the case in Sentinel. Here, the chair ticks each legal step with its date. A missed step shows on the chair’s and principal’s Today view. No case content is entered.

**Good cause exception.** If a campus cannot meet the armed officer duty, the stack records the alternative standard, the board action and the renewal date. It raises a board item before the yearly renewal.

**A large event.** An event over 250 expected attendees needs a written security and medical plan. Over 1,000, it needs one uniformed peace officer per 1,000. The stack computes the count and holds the plan.

### Reports and audit evidence

No screen or report says “compliant”. Each says what evidence is on file, what is missing and what is due.

| Report | For | Contains |
| --- | --- | --- |
| Vulnerability assessment binder | TEA monitors | Evidence by rubric category, per campus |
| Intruder audit response packet | Superintendent, TEA | Each finding, the corrective action, the fix date and the re-check |
| Three-year audit workbook | Audit team, board | Evidence gathered and gaps, per site |
| Annual requirements certification | Superintendent | Each §103.1215 item with its evidence |
| Board safety report | Board, in closed session where allowed | Rollup by campus, open findings, exceptions due |
| Committee packet | Safety and security committee | Door results, drill status, findings, recommendations |
| Public verification sheet | Any requester | Only the facts TEC §37.108(c-2) lists |
| Safety allotment report | CFO, board | Spending by allowed use. Amounts come from Finance. |
| Drill log | Fire marshal, auditors | Every drill by type, campus and date |

### On the phone

Phone actions are native, per the standing rule that no module relies on the web.

- **Door inspection works offline.** The door list is on the phone. Results sync when signal returns. Dead spots inside buildings are normal.
- **One-tap deficiency report** for any staff member, with a photo. Place data is stripped from photos, as the app already does.
- **Drill log** from the phone, with a timer.
- **Siri** for “start door inspection” and “log a drill”.
- **Offline copies** of the campus quick-reference and site plan are passcode protected. They are off until a district turns them on.
- **No student data offline**, with one exception a district must turn on: the reunification roster.
- **This is not an alerting tool.** It does not send panic alerts or lockdown notices. Uvalde showed what happens when alerts depend on Wi-Fi and phones. That job belongs to the district’s panic alert system.

### AI use

AI only drafts. A person reviews every draft.

- Drafts allowed: after-action summaries, committee packets, corrective action wording, board items.
- A local model on the district’s server is the default, as in Core. Where a district uses an outside model, it uses its own key, held on the server.
- Anything sent out passes the shared PII filter through the single send door, per rule R7.
- Threat process logs, site plans and door registers are never sent to an outside model. They are excluded before the filter, not by it.

### Rules as data

Every requirement sits in `ss_requirements` with its source in `ss_sources` and the day it was read. A screen that cites a rule shows that date. When the law changes, the data changes and the calendar rebuilds.

This matters now. The 90th Legislature convenes January 12, 2027. Four commissioner rules were adopted or amended between July and September 2026.

### Not in the stack

| Left out | Why |
| --- | --- |
| Panic alert hardware and emergency alerting | Life-safety systems with their own vendors and standards. The stack registers and tests them. |
| Video, access control and weapons detection | Hardware systems. Registered as equipment only. |
| Threat assessment case management | Sentinel is required and free. |
| Anonymous tip line | A staffed service, not a records tool. |
| Social media monitoring | Outside the district’s record-keeping duty. High privacy risk. |
| Mental health case management | Health records with their own rules. |
| Police records and dispatch | Law enforcement unit records stay with the police department. |
| Visitor management | Left out of version 1. See decision S3. |
| The district’s own cybersecurity | A different subject, handled elsewhere. |

## Phased game plan

The plan has nine build phases after this one, grouped into four merges. It follows the stack playbook and the shape of the Transportation plan.

Nothing here has started. Each merge waits for your typed yes.

### Phases

| Phase | Builds | A district can then | Merge |
| --- | --- | --- | --- |
| 0 | Research and game plan. This document. | Decide | None |
| 1. Foundation | Catalog entry, roles, `ss_sources` and `ss_requirements`, campus profile, the safety calendar, Today view | See every dated duty per campus with its source | 1 |
| 2. Doors and inspections | Door register, weekly inspection, twice-yearly checks, deficiency reports, the Work Order event and re-check | Run door inspections and prove each fix | 1 |
| 3. Drills and exercises | Drill scheduling against the per-semester rules, drill log, after-action notes, exercise notices | Show every required drill by campus and date | 1 |
| 4. Plans and committee | EOP register and review dates, TxSSC request clock, site plan versions and shares, committee seats, meetings and notice | Show plan status and a committee that meets the law | 2 |
| 5. Audits and findings | Three-year audit workbook, state audits and assessments, findings with clocks, corrective actions, board items | Answer a state finding inside 60 days with proof | 2 |
| 6. People, training and equipment | Armed officer coverage, good cause exception and renewal, training status from Human Resource, equipment register and tests | Show coverage, training and equipment tests per campus | 2 |
| 7. Threat teams and notices | Team roster, training, process log with no case content, named grants, missed-step alerts | Prove each legal step happened, without holding the case | 3 |
| 8. Events and incidents | Event plans and officer counts, incident log, required reports and notices, reunification | Plan large events and document an incident | 3 |
| 9. Evidence and phone | Evidence binder, all reports, public verification sheet, native phone screens, offline door inspection, Siri | Hand a monitor a binder and work from a phone | 4 |

### Why this order

- **Doors first.** Door problems were among the most common campus findings in TEA’s assessments, and the weekly inspection is the most frequent duty. It also proves the Work Order link, which the rest relies on.
- **Audits in merge 2.** The three-year audit cycle began September 1, 2026. Districts need the workbook well before the reporting window, which TxSSC has not yet set.
- **Threat teams late.** It is the most sensitive area and depends on counsel’s answers.
- **Phone last, but not an afterthought.** Phases 2 and 3 are designed for the phone from the start. Phase 9 builds the native screens once the server functions are stable.

### Before a pull request

Each merge meets these before it is proposed.

- Every write goes through a server function that calls `authorize()`. No table is written directly.
- Every table uses `_org_table()` and the legal hold guard.
- Tests prove one district cannot read another’s rows.
- Tests prove a principal cannot read another campus.
- Tests prove the threat process log is closed to everyone without the named grant, including safety staff.
- No screen, report or export uses the word “compliant”.
- Every requirement shown cites its source and the day it was read.
- No retention period appears that is not in the state schedule or statute. The rest read UNVERIFIED — LEGAL REVIEW REQUIRED.
- Nothing leaves the server for an outside model except through the PII filter and the single send door.
- The full test run passes once, on the grouped merge.

### Done means

- A principal can run a week of safety duties from the Today view without training.
- A failed door becomes a work order, and closes only after a re-check.
- A safety director can produce the vulnerability assessment binder for one campus in minutes.
- A state finding shows its owner, its deadline and its proof on one screen.
- A person without the grant cannot learn that a threat assessment exists.
- The superintendent can read everything, and each read is logged.
- A trustee sees nothing here outside a board packet.

### Not in this order

- Visitor management. See decision S3.
- Panic alert sending, lockdown notices and any life-safety alerting.
- A student link in the threat process log, unless you decide S2 differently.
- An anonymous tip line.
- Charter school audit cycles. The dates are held as data for later.
- Any change to Work Order, Human Resource, Student Records or Board and Governance beyond the events listed.

### What changes the plan

- **The 2027 session.** New law may add or move duties. Rules as data limits the cost to data changes in most cases.
- **Counsel’s answers.** Questions C1 and C2 could change what phase 7 stores and how long anything is kept.
- **Child Nutrition.** The repository’s build plan lists Child Nutrition before this stack. See decision S8.

## Decisions and questions for counsel

Ten decisions are yours. Eight questions are for counsel. Each has a default, and the design above already uses it. If you change nothing, the plan stands as written.

### Decisions that are yours

| # | Decision | Default used | Why |
| --- | --- | --- | --- |
| S1 | Which office owns the stack | The COO, as a setting each district can change | Doors, drills and audits lean on facilities and work orders. Districts with a safety chief or police chief can reassign it. |
| S2 | How deep threat assessment goes | Track the process only. No student link, no case content. | Sentinel is required for the case. A second copy doubles the privacy risk and adds no legal value. |
| S3 | Visitor management | Not in version 1. A later optional phase. | It needs kiosks, ID scanning and sex offender registry checks. Raptor is strong here and most districts already have it. |
| S4 | Panic alert and emergency alerting | Register and test log only | Alerting is a life-safety system. The duty the stack can serve is proof that the equipment exists and is tested. |
| S5 | Reunification roster | Build it in phase 8. Offline copy off unless a district turns it on. | It is the one place student names help in an emergency. Offline student data is a real risk, so each district chooses. |
| S6 | Anonymous tip line | Not in version 1 | It needs staffed, round-the-clock response. That is a service, not a record. |
| S7 | Name | Safety and Security | It matches the statute, the committee’s name and the repository’s stack map. The backlog calls it Safety and Emergency Management. |
| S8 | Build order against Child Nutrition | Build Safety and Security next | The three-year audit cycle began September 1, 2026, and new rules took effect that month. The build plan currently lists Child Nutrition first. |
| S9 | How merges are grouped | Four merges for nine phases | It follows your rule of fewer, larger merges. Merge 3 holds the sensitive work on its own, so it can wait on counsel without holding the rest. |
| S10 | Charter schools | School districts first | Charter audit cycles and some duties differ. The dates are held as data, so charters can follow without a redesign. |

### Questions for counsel

| # | Question | My recommendation |
| --- | --- | --- |
| C1 | Is a threat process log kept outside Sentinel an education record, and must it follow the keep-until-24 rule in TEC §37.115(j-1)? | Treat it as one. Keep it with the student record’s retention and limit it to the campus team. |
| C2 | What retention applies to records with no series in the state schedule: weekly door inspections, non-fire drills, audits, state findings and corrective actions? | Delete nothing until counsel answers. Ask counsel whether the district should adopt local series for them. |
| C3 | Which records may be withheld under Government Code §418.177 and §418.181, and is the §37.108(c-2) verification sheet the full extent of what must be released? | Flag audits, plans, site plans, door registers and findings as security confidential. Route every public request to the district’s records officer. |
| C4 | Which committee records are public, and what may be heard in closed session? | Post notice as the board does. Mark each agenda item open or closed. Keep closed-session material out of the public packet. |
| C5 | Are records made by a district police department or school resource officer law enforcement unit records, and should any sit in this stack? | Keep them out. Officers use the stack for site plans, drills and events only. |
| C6 | May security-sensitive records such as site plans be held in a hosted system, and does any state standard such as TX-RAMP apply to a district’s choice? | Confirm before phase 4 ships. Site plan storage can be switched off per district until then. |
| C7 | May the safety stack record that a student has a drill accommodation, or only a count? | Counts only. The details stay with special education staff, as the drill rule keeps them out of the EOP. |
| C8 | What must parent and staff notices say after an incident or before an active threat exercise, and who approves them? | Use counsel-approved templates. The stack drafts, a named person sends. |

### What I would do first

Send C1 and C2 to counsel now. They are the only two that can change what gets built. Everything in merges 1 and 2 can proceed on the defaults.

## Sources

All sources were read on December 16 and 17, 2026. Statute text was read from an unofficial copy, because the state’s own statute pages did not load. Those copies showed a verification date of May 26, 2025, so 2025 amendments were confirmed from TEA’s letters.

### Texas Education Agency

- [School Safety: 89th Legislative Updates, July 17, 2025](https://tea.texas.gov/about-tea/news-and-multimedia/correspondence/taa-letters/school-safety-89th-legislative-updates)
- [Required Reporting Through Sentinel, January 23, 2025](https://tea.texas.gov/about-tea/news-and-multimedia/correspondence/taa-letters/required-reporting-through-sentinel)
- [Behavioral Threat Assessments in Sentinel, April 17, 2025](https://tea.texas.gov/about-tea/news-and-multimedia/correspondence/taa-letters/behavioral-threat-assessments-in-sentinel)
- [School Safety Updates, April 16, 2026](https://tea2.tea.texas.gov/system/files/taa-letters/taa-2026-04-16-school-safety-updates.pdf)
- [School Safety Updates, September 24, 2026](https://tea.texas.gov/sites/default/files/taa-letters/taa-2026-09-24-school-safety-updates.pdf)
- [Report on School Safety and Security in Texas, 2024–2025](https://tea.texas.gov/about-tea/government-relations-and-legal/government-relations/report-on-school-safety-and-security-in-texas-2024-2025.pdf)
- [School Safety Resources](https://tea.texas.gov/node/103493)
- [Guidelines for emergency operations plans and students with disabilities](https://tea.texas.gov/texas-educators/superintendents/guidelines-for-eop.pdf)
- [Silent panic alert technology vendor list](https://tea.texas.gov/texas-schools/health-safety-discipline/spat-vendor-list-flat.pdf)
- [School safety vendor technology directory letter](https://tea.texas.gov/about-tea/news-and-multimedia/correspondence/taa-letters/school-safety-vendor-technology-directory.pdf)

### Commissioner rules

- [19 TAC §103.1209, drills, as adopted](https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf)
- [19 TAC §103.1215, school safety requirements, as adopted](https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-08-103-1215.pdf)
- [19 TAC §103.1211, active threat exercises](https://www.law.cornell.edu/regulations/texas/19-Tex-Admin-Code-SS-103-1211)
- [19 TAC §103.1213, Sentinel reporting](https://regulations.justia.com/states/texas/title-19/part-2/chapter-103/subchapter-cc/section-103-1213)
- [19 TAC §153.1015, mental health training](https://www.law.cornell.edu/regulations/texas/19-Tex-Admin-Code-SS-153-1015)

### Texas Education Code, unofficial copies

- [§37.108, emergency operations plan and audit](https://texas.public.law/statutes/tex._educ._code_section_37.108)
- [§37.109, safety and security committee](https://texas.public.law/statutes/tex._educ._code_section_37.109)
- [§37.115, threat assessment teams](https://texas.public.law/statutes/tex._educ._code_section_37.115)
- [§37.1083, agency monitoring](https://texas.public.law/statutes/tex._educ._code_section_37.1083)
- [§37.1084, regional safety review teams](https://texas.public.law/statutes/tex._educ._code_section_37.1084)
- [§37.117, panic alert and campus maps](https://texas.public.law/statutes/tex._educ._code_section_37.117)
- [§37.2071, plan review by the Texas School Safety Center](https://texas.public.law/statutes/tex._educ._code_section_37.2071)

### Texas School Safety Center

- [Safety and security audit toolkit](https://txssc.txstate.edu/tools/ss-audit-toolkit/)
- [Behavioral threat assessment requirements](https://txssc.txstate.edu/tools/tam-toolkit/requirements)
- [FERPA and HIPAA guidance for threat assessment](https://txssc.txstate.edu/tools/tam-toolkit/ferpa-hipaa)
- [Basic plan toolkit](https://txssc.txstate.edu/tools/bp-toolkit/1-plan-documents)

### Records, privacy and legal guidance

- [Texas State Library, Local Schedule SD](https://www.tsl.texas.gov/slrm/localretention/schedule_sd)
- [U.S. Department of Education, what is a threat assessment team](https://studentprivacy.ed.gov/faq/what-threat-assessment-team)
- [Texas Association of School Boards, armed security officer questions](https://tasb.org/resources/faqs-about-armed-security-officers)
- [Texas Association of School Administrators, bill filing for the 90th session](https://tasanet.org/1200-bills-filed-on-first-day-of-bill-filing-for-90th-legislative-session/)

### Lessons and products

- [ASIS summary of the Texas House report on Uvalde](https://www.asisonline.org/security-management-magazine/monthly-issues/security-technology/archive/2022/august/systemic-failures-investigation-reveals-shortcomings-of-uvalde-school-shooting-response/)
- [Capterra, Raptor reviews](https://www.capterra.com/p/111900/Raptor-vSoft/reviews/)
- [G2, Raptor Emergency Management reviews](https://www.g2.com/products/raptor-emergency-management-system/reviews)
- [G2, Navigate360 reviews](https://www.g2.com/products/navigate360/reviews)
- [Raptor announcement, March 2022](https://raptortech.com/?p=46331)
- [CENTEGIX, Texas school safety standards](https://www.centegix.com/state-school-safety-standards/tx-school-safety-standards/)

### The repository

The k12-stack repository was read at commit `c63326a` and not changed. The files that shaped this design were the stack playbook, the Transportation design and work order, the security document, the stack map, the build plan, the backlog and the app design.
