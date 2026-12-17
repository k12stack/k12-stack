# Safety and Security: sources

What the Safety and Security Stack rests on, as read for the design on December 16 and 17, 2026. The rows the
database holds are in `supabase/migrations/0260_safety_rules.sql` (`ss_sources`, `ss_requirements`,
`ss_retention`), each with the day and the way it was read.

How to read this list:

- The State's own statute pages did not open. Statutes were read from an unofficial copy that showed a verification
  date of May 26, 2025, before the 2025 changes took effect. Each statute item says what to confirm, and the 2025
  changes are recorded from the Texas Education Agency's letters, as guidance.
- A source that was not read is marked NOT READ. No duty rests on it.
- Law, rule and guidance are kept apart. A letter that describes a law is guidance.
- Nothing here is a retention period. What the State's schedule does not name reads
  UNVERIFIED — LEGAL REVIEW REQUIRED.
- The 18 citations the stack makes that are not yet in the legal baseline are listed in
  `core/tests/rule_coverage.baseline.json` for the owner to decide (knowledge base GOVERNANCE.md).

## The sources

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
