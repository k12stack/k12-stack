"""Educator appraisal, as rules: 19 TAC chapter 150, subchapters AA (teacher appraisal), BB (administrator appraisal)
and DD (Teacher Incentive Allotment), and Education Code sections 21.351 to 21.356. build_registries.py turns each entry
into a baseline rule (TX-2026.12.1); the Elevate Stack reads them through the view `elv_rules` (0191).

Read on 2026-12-09:
  * 19 TAC 150 AA, BB and DD: TEA's "currently in effect" PDFs (tea.texas.gov/laws-and-rules/commissioner-rules-tac/
    coe-tac-currently-effect/ch150aa.pdf, ch150bb.pdf, ch150dd.pdf), each section with its source note.
  * Education Code 21.351, 21.352, 21.3521, 21.353, 21.354, 21.3541, 21.355, 21.356: statutes.capitol.texas.gov, chapter
    21, read through a browser (the site does not serve the text to a plain request), each with its history lines.

Each entry states only what its subsection says.
  says            the requirement, in plain words
  note            what K12 Stack does about it: a product practice, not law
  applies         who it governs: 'T-TESS' (subchapter AA applies only to T-TESS, 150.1001(e)), 'T-PESS', 'teachers',
                  'administrators', 'principals', 'TIA'
  in_force_since  the effective date of the section's last amendment, from its source note or history line
  params          the number the rule sets, its unit and what it is counted from. The only place a number is written down.
                  Units: working_day (the rules do not define a working day: the district's appraisal calendar decides,
                  see note), week, calendar_day, month, minute.
  counted         whether Elevate computes a date or a check from it
The proposed amendments to 150.1001-150.1005 and 150.1007 (Texas Register, December 4, 2026) are not here: proposed rules
require nothing. When they are adopted, read the adopted text and publish a new baseline version.

Not legal advice. No attorney has reviewed these readings.
"""

READ_ON = "2026-12-09"
AA = "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf"
BB = "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150bb.pdf"
DD = "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150dd.pdf"
ED = "https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm#"

WORKING_DAY = ("The rules count working days and do not define the term. Elevate counts the weekdays of the district's own "
               "appraisal calendar, less the non-working days the district enters for the cycle. Pause and confirm the "
               "district's reading with its counsel.")


def p(key, title, citation, url, in_force, amended_by, applies, says, note="", params=None, counted=False, kind="duty", sort=0):
    return {"key": key, "title": title, "citation": citation, "source_url": url, "in_force_since": in_force, "amended_by": amended_by,
            "applies": applies, "says": says, "note": note, "params": params or {}, "counted": counted, "kind": kind,
            "status": "VERIFIED", "read_on": READ_ON, "sort": sort}


PROCEDURES = [
    # ------------------------------------------------------------------ teacher appraisal: the system
    p("tx.apr.choice", "A district chooses T-TESS or a local system", "19 TAC §150.1001(a)-(c), (e)", AA, "2026-10-04", "51 TexReg 6739", "teachers",
      "A district appraises teachers with the commissioner's recommended system, T-TESS, or with a local system. The superintendent may select T-TESS with the board's approval. A local system follows Education Code 21.352 and 19 TAC 150.1007. Sections 150.1002 to 150.1006 apply only to T-TESS.",
      "A framework is approved in Elevate only with the district's governance record. The counts below are applied only to appraisals under T-TESS.", sort=1),
    p("tx.apr.discipline", "What discipline management means", "19 TAC §150.1001(f)(1)", AA, "2026-10-04", "51 TexReg 6739", "teachers",
      "Implementing discipline management procedures means the teacher's practices that produce student engagement and set the learning environment.", sort=2),
    p("tx.apr.student_performance", "What the performance of a teacher's students means", "19 TAC §150.1001(f)(2)", AA, "2026-10-04", "51 TexReg 6739", "teachers",
      "The performance of a teacher's students is how each of the teacher's students progresses academically in response to the teacher's practice, measured at the teacher level by one or more student growth measures.",
      "Student growth measures are district-chosen, each with its method and source written down (Elevate, phase 6).", sort=3),
    p("tx.apr.pilot", "Pilot systems", "19 TAC §150.1001(g)", AA, "2026-10-04", "51 TexReg 6739", "T-TESS",
      "The commissioner may invite districts and charter schools to pilot the development or revision of T-TESS and may set other requirements or timelines for 150.1002, 150.1003 and 150.1005. A pilot participant that follows the approved requirements is in compliance.",
      "A pilot framework is approved only with the district's record of being named a pilot system. Elevate counts none of T-TESS's dates for a pilot appraisal: the pilot's own requirements are TEA's.", sort=4),
    p("tx.apr.dimensions", "Sixteen dimensions, five levels", "19 TAC §150.1002(a), (c), (e)", AA, "2024-02-06", "49 TexReg 543", "T-TESS",
      "Teachers are rated on sixteen dimensions in four domains, using five levels: distinguished, accomplished, proficient, developing and improvement needed. From 2024-25 a teacher may be appraised under Domain I or Alternate Domain I (lesson internalization), depending on whether their work is lesson planning or lesson internalization.",
      "The T-TESS library entry holds the sixteen dimensions of Domain I. Alternate Domain I is not in the library yet.", sort=5),
    p("tx.apr.all_data", "A rating considers all the year's data", "19 TAC §150.1002(b)", AA, "2024-02-06", "49 TexReg 543", "T-TESS",
      "Each dimension's rating considers all appraisal data: conferences, observations, the goal-setting and professional development plan, and other documented sources.",
      "A rating rests on evidence filed under that dimension that the employee can see.", sort=6),
    p("tx.apr.student_performance_rating", "Student performance is rated", "19 TAC §150.1002(d), (g)", AA, "2024-02-06", "49 TexReg 543", "T-TESS",
      "From 2017-18 each appraisal includes the performance of the teacher's students, rated in five paired categories from distinguished (well above expectations) to improvement needed (well below expectations).",
      "The appraiser rates student performance with a written reason. The growth results are shown beside it; nothing calculates the rating.", sort=7),
    p("tx.apr.overall_score", "If an overall score is calculated", "19 TAC §150.1002(f)", AA, "2024-02-06", "49 TexReg 543", "T-TESS",
      "If a district calculates a single overall summative score, student performance must count for at least 20 percent of it.",
      "Elevate calculates no overall score, so nothing is weighted. A district that calculates one does so outside Elevate and owns the weighting.",
      params={"percent": 20}, sort=8),
    # ------------------------------------------------------------------ teacher appraisal: the year
    p("tx.apr.annual", "Appraised every year", "19 TAC §150.1003(a); Educ. Code §21.352(c)", AA, "2016-07-01", "41 TexReg 2957", "teachers",
      "Each teacher is appraised every school year, except under the less-frequent option. Where possible an appraisal reflects the teacher's certified fields and assignments.", sort=10),
    p("tx.apr.gspd_new", "Goal-setting plan: new to T-TESS or to the district", "19 TAC §150.1003(b)(1)(A), (b)(2)", AA, "2016-07-01", "41 TexReg 2957", "T-TESS",
      "A teacher in their first year of T-TESS or new to the district submits an appraiser-approved goal-setting and professional development plan within the first six weeks after completing T-TESS orientation, after a plan conference.",
      "Counted six weeks from the orientation date recorded in Elevate.", {"count": 6, "unit": "week", "from": "orientation"}, True, "date", 11),
    p("tx.apr.gspd", "Goal-setting plan: everyone else", "19 TAC §150.1003(b)(1)(B)-(E)", AA, "2016-07-01", "41 TexReg 2957", "T-TESS",
      "For other teachers the plan is first drafted at the prior year's end-of-year conference, revised as needed and submitted within the first six weeks of instruction. The teacher keeps it during the year, shares it with the appraiser before the end-of-year conference, and it is used to rate the goal-setting and professional development dimensions.",
      "Counted six weeks from the first day of instruction in the cycle's calendar. In Elevate the plan is the appraisal's goals and the educator's growth plan.",
      {"count": 6, "unit": "week", "from": "first day of instruction"}, True, "date", 12),
    p("tx.apr.preconference", "Preconference before an announced observation", "19 TAC §150.1003(b)(3)", AA, "2016-07-01", "41 TexReg 2957", "T-TESS",
      "After a teacher's first T-TESS year in the district, an observation preconference is held before announced observations.", sort=13),
    p("tx.apr.observation", "At least one observation of 45 minutes", "19 TAC §150.1003(b)(4), (g)", AA, "2016-07-01", "41 TexReg 2957", "T-TESS",
      "A full appraisal includes at least one observation of at least 45 minutes. With the written mutual consent of teacher and appraiser it may be made of shorter segments that total at least 45 minutes.",
      "The summative of a full T-TESS appraisal is not shared until a formal observation of 45 minutes, or segments totaling 45 minutes with the recorded consent, is shared.",
      {"minutes": 45}, True, "check", 14),
    p("tx.apr.walkthrough", "Walk-throughs that will affect the summative", "19 TAC §150.1003(b)(4); Educ. Code §21.352(c-1)", AA, "2016-07-01", "41 TexReg 2957", "T-TESS",
      "Further walk-throughs and observations are at the certified appraiser's discretion and need no post-conference. If one will affect the summative ratings, a written summary is shared with the teacher within 10 working days.",
      "Counted from the visit when an appraisal visit or a marked coaching visit is shared late. " + WORKING_DAY, {"count": 10, "unit": "working_day", "from": "the visit"}, True, "date", 15),
    p("tx.apr.post_conference", "Post-conference within 10 working days", "19 TAC §150.1003(b)(5)", AA, "2016-07-01", "41 TexReg 2957", "T-TESS",
      "An observation post-conference is held within 10 working days after the observation. It is diagnostic and prescriptive, and a written rating for each observed dimension is given only after areas for reinforcement and refinement are discussed.",
      "Counted from each formal observation. " + WORKING_DAY, {"count": 10, "unit": "working_day", "from": "the observation"}, True, "date", 16),
    p("tx.apr.cumulative", "Other documentation shared within 10 working days", "19 TAC §150.1003(b)(6), (f)", AA, "2016-07-01", "41 TexReg 2957", "T-TESS",
      "The appraiser may document job-related performance beyond formal observations. Information from a third party is verified and documented by the appraiser. Documentation that will influence the summative is shared in writing within 10 working days of the appraiser learning of it; if the appraiser is not the principal, the principal is told in writing.",
      "Counted from when the appraiser recorded the evidence. " + WORKING_DAY, {"count": 10, "unit": "working_day", "from": "the documentation"}, True, "date", 17),
    p("tx.apr.eoy_conference", "End-of-year conference", "19 TAC §150.1003(b)(7), (i), (j)", AA, "2016-07-01", "41 TexReg 2957", "T-TESS",
      "The end-of-year conference reviews the year's appraisal data, the evidence for Domain IV, student performance when available, and next year's goals and professional development. It is held no later than 15 working days before the last day of instruction. If the appraiser is not a campus administrator, a principal, assistant principal or designated campus administrator attends.",
      "Counted back from the last day of instruction in the cycle's calendar. " + WORKING_DAY, {"count": 15, "unit": "working_day", "from": "before the last day of instruction"}, True, "date", 18),
    p("tx.apr.summative", "Written summative within 10 working days", "19 TAC §150.1003(b)(8), (h), (i)", AA, "2016-07-01", "41 TexReg 2957", "T-TESS",
      "The written summative report is given within 10 working days after the end-of-year conference, and no later than 15 working days before the last day of instruction, and placed in the personnel file by the end of the appraisal period.",
      "Counted from the end-of-year conference and back from the last day of instruction; the earlier date governs. " + WORKING_DAY, {"count": 10, "unit": "working_day", "from": "the end-of-year conference", "latest": 15}, True, "date", 19),
    p("tx.apr.calendar", "The appraisal calendar", "19 TAC §150.1003(d)", AA, "2016-07-01", "41 TexReg 2957", "T-TESS",
      "The district sets an appraisal calendar and gives it to teachers within three weeks of the first day of instruction. The appraisal period covers all contract days, and observations happen on required instructional days. The calendar excludes observations for two weeks after T-TESS orientation in years orientation is required, and ends the end-of-year conference period no later than 15 working days before the last day of instruction.",
      "The office records each cycle's calendar and the day it was given to teachers. Counted three weeks from the first day of instruction.",
      {"count": 3, "unit": "week", "from": "first day of instruction"}, True, "date", 20),
    p("tx.apr.no_observation_after_orientation", "No observation for two weeks after orientation", "19 TAC §150.1003(d)(1); §150.1006(a)", AA, "2016-07-01", "41 TexReg 2957", "T-TESS",
      "In a year orientation is required, no observation takes place for two weeks after the teacher's T-TESS orientation, and the orientation is at least two weeks before the first observation.",
      "Elevate refuses a formal observation of a teacher who needs orientation this year until it is recorded and two weeks have passed.",
      {"count": 14, "unit": "calendar_day", "from": "orientation"}, True, "gate", 21),
    p("tx.apr.after_eoy", "Documentation after the end-of-year conference", "19 TAC §150.1003(k)", AA, "2016-07-01", "41 TexReg 2957", "T-TESS",
      "Documentation gathered after the end-of-year conference but before the contract term ends may be considered. If it changes any dimension, another summative report tells the teacher of the change.",
      "A rating changed after the summative is shared is kept beside the old one, and the summative is shared again.", sort=22),
    p("tx.apr.less_frequent", "Appraised less often than every year", "19 TAC §150.1003(l); Educ. Code §21.352(c)", AA, "2016-07-01", "41 TexReg 2957", "T-TESS",
      "A teacher may be appraised less often than every year if the teacher agrees in writing and the most recent full appraisal rated at least nine of the sixteen dimensions proficient or higher with no dimension or student performance rated improvement needed. Such a teacher has a full appraisal at least once every five school years, and in other years takes part in the goal-setting plan, student performance measurement and a modified end-of-year conference. District policy decides whether the option is offered and how.",
      "Elevate checks the prior appraisal against these conditions before a less-frequent year is recorded. Whether to offer the option is the district's setting.",
      {"dimensions_proficient": 9, "of": 16, "years": 5}, True, "check", 23),
    p("tx.apr.response", "Written response within 10 working days", "19 TAC §150.1004(a), (b)", AA, "2024-02-06", "49 TexReg 543", "T-TESS",
      "A teacher may submit a written response or rebuttal within 10 working days after receiving an observation summary, the summative report or other written documentation: for Domains I, II and III after the observation summary, for Domain IV and student performance after the summative. There is none on summative ratings for Domains I to III that rest entirely on earlier documentation the teacher already could answer.",
      "The window is shown to the teacher. A response written after it is kept and marked as late; the district decides what follows. " + WORKING_DAY,
      {"count": 10, "unit": "working_day", "from": "receipt of the written document"}, True, "date", 24),
    p("tx.apr.second_appraisal", "Second appraisal within 10 working days", "19 TAC §150.1004(c)-(g); Educ. Code §21.352(c)", AA, "2024-02-06", "49 TexReg 543", "T-TESS",
      "A teacher may ask, within 10 working days, for a second appraisal by another certified appraiser after a disputed observation summary (Domains I to III) or summative (Domain IV and student performance). The second appraiser observes as needed or reviews the goal-setting plan, and may use cumulative data for other dimensions. Each district adopts written procedures for choosing second appraisers and gives them to each teacher when hired.",
      "Elevate records the request and its date, the second appraiser the office assigns (never the first), and the result. " + WORKING_DAY,
      {"count": 10, "unit": "working_day", "from": "receipt of the summary or summative"}, True, "date", 25),
    p("tx.apr.appraiser", "Who may appraise under T-TESS", "19 TAC §150.1005; Educ. Code §21.351(c)", AA, "2016-07-01", "41 TexReg 2957", "T-TESS",
      "There is at least one certified appraiser. An appraiser completes state-approved T-TESS appraiser training, passes the certification exam and holds ILT, ILD or AEL certification, with periodic recertification. A campus administrator, or a non-administrator who has completed the training, may appraise; a classroom teacher appraises only at their own campus and only as a department or grade-level chair whose job includes observation.",
      "An appraiser is assigned only with a current authorization on file, where the district's setting asks for one.", kind="gate", sort=26),
    p("tx.apr.orientation", "Orientation within three weeks", "19 TAC §150.1006", AA, "2016-07-01", "41 TexReg 2957", "T-TESS",
      "A teacher who is new to the district, has never been appraised under T-TESS or is subject to a change in district appraisal policy receives a T-TESS orientation no later than the last day of the first three weeks of school and at least two weeks before the first observation. In a district's first T-TESS year it is face to face.",
      "Elevate flags a teacher with no earlier T-TESS appraisal in the district as needing orientation; the office records it. Counted three weeks from the first day of school.",
      {"count": 3, "unit": "week", "from": "first day of school"}, True, "date", 27),
    p("tx.apr.local_teacher", "A local teacher appraisal system", "19 TAC §150.1007; Educ. Code §21.352(a), (b)", AA, "2016-07-01", "41 TexReg 2957", "teachers",
      "A district not using T-TESS develops its own system through the district-level planning and decision-making committee, which consults each campus committee. The process includes at least one appraisal a year (or as 21.352(c) allows), a diagnostic and prescriptive conference, and criteria based on observable, job-related behavior including discipline management and student performance. The superintendent recommends and the board accepts or rejects it, with comments, but may not modify it. A campus may develop its own through its committee.",
      "A local framework is approved in Elevate only with the committees, the criteria statement and the board's document recorded.", sort=28),
    p("tx.apr.esc_notice", "Notice to the service center of a local system", "19 TAC §150.1008(a)", AA, "2016-07-01", "41 TexReg 2957", "teachers",
      "A district using an alternative to T-TESS notifies its regional education service center's executive director in writing, describing the system, by the first day of instruction of the year it is used.",
      "Recorded in a local framework's governance record.", sort=29),
    p("tx.apr.esc_summary", "Summary of campus-level scores to the service center", "19 TAC §150.1008(b); §150.1027(b)", AA, "2016-07-01", "41 TexReg 2957", "teachers and principals",
      "Each district submits a summary of campus-level evaluation scores each year to its service center, in the manner the commissioner prescribes.",
      "The manner the commissioner prescribes was not read. Elevate prepares a count of ratings by level for each campus for a person to check; pause and confirm the format before submitting.", sort=30),
    # ------------------------------------------------------------------ the statute, for every district
    p("tx.apr.no_deficiency_from_referrals", "No deficiency only for making disciplinary referrals", "Educ. Code §21.351(a-1); §21.352(a-1)", ED + "21.352", "2019-06-12", "Acts 2019, 86th Leg., ch. 630 (S.B. 1451); ch. 943 (H.B. 3)", "teachers",
      "A teacher may not be assigned an area of deficiency solely because of disciplinary referrals the teacher made or student-conduct documentation the teacher submitted. A deficiency in classroom management may still rest on documented evidence from observation or a substantiated report.",
      "Shown beside the classroom management and student behavior dimensions when the appraiser rates them.", kind="advice", sort=40),
    p("tx.apr.conference", "A diagnostic and prescriptive conference", "Educ. Code §21.351(d)", ED + "21.351", "2019-06-10", "Acts 2019, 86th Leg., ch. 630 (S.B. 1451)", "teachers",
      "Appraisal is detailed by category with a separate rating for each, and guarantees a conference between teacher and appraiser that is diagnostic and prescriptive about remediation, overall and by category.",
      "One rating per dimension, each with its reason; no overall score.", sort=41),
    p("tx.apr.written_copy", "A written copy, a second appraisal or a rebuttal", "Educ. Code §21.352(c)", ED + "21.352", "2019-06-12", "Acts 2019, 86th Leg., ch. 943 (H.B. 3)", "teachers",
      "The district keeps a written copy of each teacher's evaluation in the personnel file. The teacher is entitled to a written copy promptly when it is complete, and then to a second appraisal by a different appraiser or to a written rebuttal attached to the evaluation. The evaluation and rebuttal may be given to another district where the teacher has applied, at that district's request.",
      "The summative is shared in Elevate as soon as it is complete; the teacher's answer is kept with it.", sort=42),
    p("tx.apr.more_often", "More observation for new teachers and those with a deficiency", "Educ. Code §21.352(c-1)", ED + "21.352", "2019-06-12", "Acts 2019, 86th Leg., ch. 943 (H.B. 3)", "teachers",
      "Beyond the full appraisal, observations and walk-throughs happen as often as needed for adequate evaluation and guidance, with priority for inexperienced teachers and those with an identified area of deficiency.",
      "The command center marks a teacher with no earlier appraisal in the district, or a prior rating of improvement needed, as a priority for visits.", kind="advice", sort=43),
    p("tx.apr.consecutive", "Consecutive appraisals inform employment decisions", "Educ. Code §21.352(e), (f)", ED + "21.352", "2019-06-12", "Acts 2019, 86th Leg., ch. 943 (H.B. 3)", "teachers",
      "A district uses a teacher's consecutive appraisals from more than one year, if available, in employment decisions and career recommendations, and tells the teacher the results of any appraisal in time to use it as a developmental tool.",
      "Elevate keeps every closed appraisal with its framework version. It makes no employment decision.", sort=44),
    p("tx.apr.extracurricular", "Classroom teaching only", "Educ. Code §21.353", ED + "21.353", "1995-05-30", "Acts 1995, 74th Leg., ch. 260", "teachers",
      "A teacher who also directs extracurricular activities is appraised only on classroom teaching, not on the extracurricular activities.",
      "Shown when a visit is recorded.", kind="advice", sort=45),
    p("tx.apr.admin_annual", "Administrators appraised every year", "Educ. Code §21.354(a)-(c)", ED + "21.354", "2011-06-17", "Acts 2011, 82nd Leg., ch. 1093 (S.B. 1383)", "administrators",
      "Each district appraises each administrator other than a principal every year, with the commissioner's recommended process or one developed with the district and campus committees and adopted by the board.", sort=46),
    p("tx.apr.admin_pay", "No pay for an administrator not appraised in 15 months", "Educ. Code §21.354(d)", ED + "21.354", "2011-06-17", "Acts 2011, 82nd Leg., ch. 1093 (S.B. 1383)", "administrators",
      "District funds may not be used to pay an administrator who has not been appraised under the section in the preceding 15 months.",
      "Elevate lists every administrator whose last closed appraisal is more than 15 months old, or who has none, for the office and the chief over them.",
      {"count": 15, "unit": "month", "from": "the last closed appraisal"}, True, "date", 47),
    p("tx.apr.principal_annual", "Principals appraised every year", "Educ. Code §21.3541(f), (g)", ED + "21.3541", "2011-06-17", "Acts 2011, 82nd Leg., ch. 1093 (S.B. 1383)", "principals",
      "Each district appraises each principal every year, with the commissioner's system and leadership standards or with a process developed with the district and campus committees and adopted by the board.", sort=48),
    p("tx.apr.confidential", "An evaluation is confidential", "Educ. Code §21.355(a), (b)", ED + "21.355", "2019-09-01", "Acts 2019, 86th Leg., ch. 986 (S.B. 1230)", "teachers and administrators",
      "A document evaluating the performance of a teacher or administrator is confidential and not subject to disclosure under the Public Information Act, including for an open-enrollment charter school whether or not the person is certified.",
      "Elevate shows an appraisal only to the employee, the appraiser, the campus leader and the Educator Effectiveness office, and releases nothing except as the next two rules allow.", kind="gate", sort=49),
    p("tx.apr.release_hiring", "Release to a district where the person applied", "Educ. Code §21.355(c)", ED + "21.355", "2019-09-01", "Acts 2019, 86th Leg., ch. 986 (S.B. 1230)", "teachers and administrators",
      "At the request of a district, open-enrollment charter school or private school where a teacher or administrator has applied for employment, the district gives that school a document evaluating the person's performance.",
      "The office records the request and releases the summative report; each release is logged.", kind="gate", sort=50),
    p("tx.apr.release_agency", "Release to the Texas Education Agency for an investigation", "Educ. Code §21.355(d)-(f)", ED + "21.355", "2019-09-01", "Acts 2019, 86th Leg., ch. 986 (S.B. 1230)", "teachers and administrators",
      "A district gives TEA a document evaluating a teacher's or administrator's performance for an agency investigation. It remains confidential unless it becomes part of the record in a contested case.",
      "The office records the agency's request and releases the report; each release is logged.", kind="gate", sort=51),
    p("tx.apr.counselor", "The commissioner's counselor evaluation form", "Educ. Code §21.356", ED + "21.356", "1995-05-30", "Acts 1995, 74th Leg., ch. 260", "counselors",
      "The commissioner develops and updates a job description and an evaluation form for districts to use in evaluating school counselors.",
      "The form itself was not read. A district enters its counselor framework as a local framework.", sort=52),
    # ------------------------------------------------------------------ principals and other campus administrators
    p("tx.apr.tpess_choice", "A district chooses T-PESS or a local system", "19 TAC §150.1021", BB, "2016-07-01", "41 TexReg 4009", "principals",
      "A district appraises principals with the commissioner's recommended system, T-PESS, or a local system. The superintendent may select T-PESS with the board's approval; a local system follows Education Code 21.3541 and 150.1026. Sections 150.1022 to 150.1025 apply only to T-PESS.", sort=60),
    p("tx.apr.tpess_standards", "Twenty-one indicators, five levels, each goal rated", "19 TAC §150.1022(a), (b), (e)", BB, "2016-07-01", "41 TexReg 4009", "T-PESS",
      "Principals are appraised on five standards with 21 indicators (4, 4, 4, 5 and 4), considering all the year's data, and rated on each indicator and each goal using five levels: distinguished, accomplished, proficient, developing and improvement needed.",
      "The T-PESS framework in the library carries these five levels from the rule.", sort=61),
    p("tx.apr.tpess_goals", "At least one goal about the principal's practice", "19 TAC §150.1022(c); §150.1023(b)(1)", BB, "2016-07-01", "41 TexReg 4009", "T-PESS",
      "A principal is evaluated on attaining, and progress toward, at least one appraiser-approved goal, at least one of which is about improving the principal's practice as the T-PESS indicators describe. The goal is drafted at the prior year's end-of-year conference, revised at the start of the year, kept during the year, shared before the end-of-year conference and used to rate goal attainment.",
      "The summative of a T-PESS appraisal is not shared until each goal is rated.", kind="check", sort=62),
    p("tx.apr.tpess_growth", "Campus growth or progress", "19 TAC §150.1022(f), (h)", BB, "2016-07-01", "41 TexReg 4009", "T-PESS",
      "From 2017-18 each principal appraisal includes the academic growth or progress of students on the campus, rated in the same five levels.",
      "The appraiser rates campus growth with a written reason.", kind="check", sort=63),
    p("tx.apr.tpess_weights", "If an overall score is calculated", "19 TAC §150.1022(d), (g)", BB, "2016-07-01", "41 TexReg 4009", "T-PESS",
      "If a district calculates a single overall score, goal attainment counts at least 20 percent (30 in a principal's first year on the campus) and campus growth at least 20 percent after two years, at least 10 after one, and not at all in the first year.",
      "Elevate calculates no overall score, so nothing is weighted.", params={"goal_percent": 20, "goal_percent_first_year": 30, "growth_percent": 20, "growth_percent_one_year": 10}, sort=64),
    p("tx.apr.tpess_year", "The principal's year", "19 TAC §150.1023", BB, "2016-07-01", "41 TexReg 4009", "T-PESS",
      "Each principal is appraised every year, with a pre-evaluation conference before goals are submitted, a mid-year conference on progress toward goals, an end-of-year conference on the 21 indicators, goal attainment and student growth, and a written summative report placed in the personnel file by the end of the appraisal period. The district gives principals the appraisal calendar before the pre-evaluation conference. Documentation after the end-of-year conference that changes a rating brings a new summative before the contract term ends.",
      "Elevate lists these conferences as the steps of a T-PESS appraisal; the summative is not shared until the pre-evaluation, mid-year and end-of-year conferences are recorded as held.", kind="check", sort=65),
    p("tx.apr.tpess_appraiser", "Who may appraise under T-PESS", "19 TAC §150.1024", BB, "2016-07-01", "41 TexReg 4009", "T-PESS",
      "There is at least one certified appraiser, certified by completing the state-approved T-PESS. Periodic recertification may be required.", kind="gate", sort=66),
    p("tx.apr.tpess_orientation", "T-PESS orientation", "19 TAC §150.1025", BB, "2016-07-01", "41 TexReg 4009", "T-PESS",
      "A principal who is new to the district, has never been appraised under T-PESS or has had a change in district appraisal policy receives an orientation covering state and local policy and the calendar, before or during the pre-evaluation conference.", sort=67),
    p("tx.apr.other_admins", "Assistant principals and other campus administrators", "19 TAC §150.1028; Educ. Code §21.354(c)(2)", BB, "2016-07-01", "41 TexReg 4009", "administrators",
      "Campus administrators other than principals are evaluated every year. A district may use T-PESS for them only if it changes the rubric and its parts to fit their job descriptions; a local system follows Education Code 21.354(c)(2).",
      "A framework for principals is never assigned to an assistant principal. A district adapts it as a campus administrator framework, with the job description in its governance record.", kind="gate", sort=68),
    # ------------------------------------------------------------------ Teacher Incentive Allotment
    p("tx.apr.tia_designation", "Local optional teacher designations", "Educ. Code §21.3521(a), (b), (f)", ED + "21.3521", "2025-06-20", "Acts 2025, 89th Leg., ch. 1065 (H.B. 2)", "TIA",
      "A district may designate a classroom teacher as master, exemplary, recognized or acknowledged for five years from appraisals that comply with 21.351 or 21.352, under the commissioner's performance and validity standards. A teacher has no vested property right in a designation, and one issued improperly is void.",
      "Elevate keeps designation records apart from appraisals and awards nothing.", params={"years": 5}, sort=80),
    p("tx.apr.tia_standards", "The designation performance standards", "19 TAC §150.1043", DD, "2026-04-19", "51 TexReg 2390", "TIA",
      "A designation generally requires both a minimum average appraisal score on a 1 to 5 scale from T-TESS Domains II and III (or a TEA-equivalent local rubric) and a minimum share of the teacher's students meeting or exceeding expected growth: acknowledged 3.5 and 50 percent, recognized 3.7 and 55, exemplary 3.9 and 60, master 4.5 and 70.",
      "Shown in the designation workspace beside a teacher's measures, which are calculated there and nowhere else. The district's committee makes the recommendation; TEA validates it.",
      {"standards": [{"designation": "Acknowledged", "average": 3.5, "percent": 50}, {"designation": "Recognized", "average": 3.7, "percent": 55},
                     {"designation": "Exemplary", "average": 3.9, "percent": 60}, {"designation": "Master", "average": 4.5, "percent": 70}]}, False, "standard", 81),
    p("tx.apr.tia_observation", "What a teacher observation is for designations", "19 TAC §150.1041(a)(1)", DD, "2026-04-19", "51 TexReg 2390", "TIA",
      "For designations, a teacher observation is one or more observations totaling at least 45 minutes of instruction.", params={"minutes": 45}, sort=82),
    p("tx.apr.tia_eligibility", "Who may be put forward", "19 TAC §150.1041(b)(1)", DD, "2026-04-19", "51 TexReg 2390", "TIA",
      "A teacher put forward is employed as a teacher (staff classification 087) for the required days in TSDS, was employed in the year the data were collected, is not already designated unless for a higher designation or one expiring within a year, and holds a certificate in good standing and is not on the do-not-hire registry.",
      "The district attests each condition on the record; TSDS and SBEC data are not read by Elevate.", sort=83),
    p("tx.apr.tia_components", "What an approved designation system includes", "19 TAC §150.1041(c)(2)", DD, "2026-04-19", "51 TexReg 2390", "TIA",
      "For each eligible assignment: a calibration plan, an approved observation rubric, a student growth measure of one of the listed kinds (student learning objectives, portfolios, district or teacher assessments, third-party assessments with third-party or district targets), test administration protocols, and growth and observation data for all teachers in the assignment.",
      "Calibration (phase 9) and student growth measures (phase 6) are recorded in Elevate; the application itself is the district's.", sort=84),
    p("tx.apr.nbct", "National Board certification", "19 TAC §150.1042(b)(2)", DD, "2026-04-19", "51 TexReg 2390", "TIA",
      "From August 1, 2026 the recognized designation on the basis of National Board certification is no longer available; teachers who held it are redesignated as nationally board certified.", sort=85),
]
