// Recorded by scripts/elevate-fixtures.mjs from the demo district. Do not edit by hand.
export const ELEVATE = {
 "elevate_overview": {
  "mine": 0,
  "name": "Maya Ellison (synthetic)",
  "cycle": {
   "ends": "2027-06-15",
   "name": "2026-27",
   "starts": "2026-08-01"
  },
  "leads": true,
  "today": "2026-12-11",
  "office": false,
  "allowed": true,
  "mine_open": null,
  "my_drafts": 1,
  "appraising": 2,
  "frameworks": [
   {
    "kind": "Teacher",
    "label": "T-TESS, version 2016",
    "effective_from": "2016-08-01"
   }
  ],
  "shared_with_me": 0
 },
 "ai_my_key_status": {
  "says": "Your own key is stored encrypted and is never shown again. It is used only when you ask for drafting help; names, IDs, campuses, emails and phone numbers are removed before anything is sent, and each suggestion names the model that made it.",
  "last4": null,
  "model": null,
  "set_at": null,
  "allowed": true,
  "has_key": false,
  "used_at": null,
  "base_url": null,
  "provider": null,
  "transcribes": false,
  "district_allows": true
 },
 "elevate_my": {
  "name": "Demo Teacher",
  "allowed": true,
  "appraisals": [
   {
    "id": "e1e00000-0000-0000-0000-0000000000e1",
    "cycle": "2026-27",
    "sample": true,
    "status": "In progress",
    "current": true,
    "version": "2016",
    "appraiser": "Maya Ellison (synthetic)",
    "framework": "T-TESS",
    "waiting_on_me": 1
   },
   {
    "id": "e1e00000-0000-0000-0000-0000000000e0",
    "cycle": "2025-26",
    "sample": true,
    "status": "Closed",
    "current": false,
    "version": "2016",
    "appraiser": "Maya Ellison (synthetic)",
    "framework": "T-TESS",
    "waiting_on_me": 1
   }
  ]
 },
 "elevate_evaluation": {
  "id": "e1e00000-0000-0000-0000-0000000000e1",
  "kind": "Teacher",
  "note": "The steps are the ones this system records. How many visits and which conferences your district requires, and by when, come from the adopted rule and district policy: pause and confirm.",
  "role": "employee",
  "cycle": "2026-27",
  "goals": [
   {
    "by": "Demo Teacher",
    "id": "c9a63e50-f769-4dcb-8a5d-89a7e71ebb56",
    "kind": "Professional growth",
    "status": "Agreed",
    "measure": "Lesson plans; evidence from visits",
    "agreed_at": "2026-09-07T09:40:00-05:00",
    "statement": "Plan a check for understanding into every math lesson and act on what it shows the same day. (demo)",
    "reflection": null
   },
   {
    "by": "Demo Teacher",
    "id": "c4005bdd-cae9-4829-bd6d-b038872a3416",
    "kind": "Student growth",
    "status": "Draft",
    "measure": "The district's growth measure for grade 3 math; not yet connected",
    "agreed_at": null,
    "statement": "Students in my two math sections grow from their fall baseline on the district's chosen measure. (demo)",
    "reflection": null
   }
  ],
  "scope": "Full",
  "steps": [
   {
    "who": "Employee and appraiser",
    "done": true,
    "step": "Goals written and agreed",
    "detail": "1 agreed, 1 in draft"
   },
   {
    "who": "Appraiser",
    "done": true,
    "step": "Appraisal visits shared",
    "detail": "1 shared"
   },
   {
    "who": "Appraiser and employee",
    "done": true,
    "step": "Conferences held",
    "detail": "1 held, 1 scheduled"
   },
   {
    "who": "Appraiser",
    "done": false,
    "step": "Every dimension rated, with its reason",
    "detail": "Shown when the summative is shared"
   },
   {
    "who": "Appraiser",
    "done": false,
    "step": "Student performance rated beside its results",
    "detail": "1 result(s) entered"
   },
   {
    "who": "Appraiser",
    "done": false,
    "step": "Summative shared with the employee",
    "detail": ""
   },
   {
    "who": "Employee",
    "done": false,
    "step": "Acknowledged by the employee",
    "detail": "Acknowledging is not agreeing"
   }
  ],
  "advice": [
   {
    "key": "tx.apr.extracurricular",
    "url": "https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm#21.353",
    "note": "Shown when a visit is recorded.",
    "says": "A teacher who also directs extracurricular activities is appraised only on classroom teaching, not on the extracurricular activities.",
    "title": "Classroom teaching only",
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-135",
    "citation": "Educ. Code §21.353"
   },
   {
    "key": "tx.apr.no_deficiency_from_referrals",
    "url": "https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm#21.352",
    "note": "Shown beside the classroom management and student behavior dimensions when the appraiser rates them.",
    "says": "A teacher may not be assigned an area of deficiency solely because of disciplinary referrals the teacher made or student-conduct documentation the teacher submitted. A deficiency in classroom management may still rest on documented evidence from observation or a substantiated report.",
    "title": "No deficiency only for making disciplinary referrals",
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-130",
    "citation": "Educ. Code §21.351(a-1); §21.352(a-1)"
   }
  ],
  "campus": "Riverbend Elementary",
  "growth": {
   "code": "SP",
   "rule": {
    "key": "tx.apr.student_performance_rating",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
    "note": "The appraiser rates student performance with a written reason. The growth results are shown beside it; nothing calculates the rating.",
    "says": "From 2017-18 each appraisal includes the performance of the teacher's students, rated in five paired categories from distinguished (well above expectations) to improvement needed (well below expectations).",
    "title": "Student performance is rated",
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-107",
    "citation": "19 TAC §150.1002(d), (g)"
   },
   "label": "Student performance",
   "terms": [
    {
     "rank": 5,
     "level": "Distinguished",
     "expectation": "Well above expectations"
    },
    {
     "rank": 4,
     "level": "Accomplished",
     "expectation": "Above expectations"
    },
    {
     "rank": 3,
     "level": "Proficient",
     "expectation": "At expectations"
    },
    {
     "rank": 2,
     "level": "Developing",
     "expectation": "Below expectations"
    },
    {
     "rank": 1,
     "level": "Improvement needed",
     "expectation": "Well below expectations"
    }
   ],
   "rating": null,
   "results": [
    {
     "id": "f5fbaee1-b6b8-4a3e-b23a-301ebaf5c35a",
     "met": 14,
     "kind": "District assessment",
     "note": "Entered from the platform export after unit 3. (demo)",
     "small": false,
     "method": "A pre-test and a post-test on each unit; growth is the change in band between them.",
     "period": "Fall units 1 to 3",
     "sample": true,
     "source": "District assessment platform export (demo)",
     "measure": "Grade-level unit assessments (demo)",
     "expected": "A gain of at least one band from pre-test to post-test.",
     "students": 24,
     "entered_at": "2026-12-05T09:40:00-06:00",
     "entered_by": "Maya Ellison (synthetic)"
    }
   ],
   "small_n": 10,
   "measures": [
    {
     "id": "e1e00000-0000-0000-0000-0000000000d1",
     "kind": "District assessment",
     "name": "Grade-level unit assessments (demo)"
    }
   ],
   "term_kind": "levels"
  },
  "sample": true,
  "status": "In progress",
  "visits": [
   {
    "id": "e1e00000-0000-0000-0000-0000000000a2",
    "kind": "Walkthrough",
    "mine": false,
    "status": "Shared",
    "purpose": "Formative coaching",
    "observer": "Maya Ellison (synthetic)",
    "shared_at": "2026-12-03T09:40:00-06:00",
    "started_at": "2026-12-02T09:40:00-06:00",
    "in_appraisal": false,
    "in_appraisal_reason": null
   },
   {
    "id": "e1e00000-0000-0000-0000-0000000000a1",
    "kind": "Formal observation",
    "mine": false,
    "status": "Shared",
    "purpose": "Formal appraisal",
    "observer": "Maya Ellison (synthetic)",
    "shared_at": "2026-11-24T09:40:00-06:00",
    "started_at": "2026-11-21T09:40:00-06:00",
    "in_appraisal": true,
    "in_appraisal_reason": null
   }
  ],
  "allowed": true,
  "changed": [],
  "domains": [
   {
    "code": "1",
    "name": "Planning",
    "dimensions": [
     {
      "code": "1.1",
      "name": "Standards and Alignment",
      "rating": null,
      "guiding": null,
      "evidence": [],
      "priorities": [
       "Adopted materials taught as designed"
      ],
      "descriptors": {},
      "applies_note": null
     },
     {
      "code": "1.2",
      "name": "Data and Assessment",
      "rating": null,
      "guiding": null,
      "evidence": [
       {
        "id": "72b3e874-165d-4b06-8c10-091e8050e7d0",
        "also": [],
        "body": "Six practice sheets collected at the door: four correct throughout, two with the same error in the tens place. (demo)",
        "mine": false,
        "draft": false,
        "visit": "e1e00000-0000-0000-0000-0000000000a1",
        "counts": true,
        "source": "Student work",
        "noted_at": "2026-11-21T06:49:28.095449-06:00",
        "visit_kind": "Formal observation"
       },
       {
        "id": "afb24451-4c2e-435d-ae0a-568f85cd4ef8",
        "also": [
         "2.5"
        ],
        "body": "Exit tickets from the week after the formal visit, sorted by error, with the small groups I formed from them. (demo)",
        "mine": true,
        "draft": null,
        "visit": null,
        "counts": true,
        "source": "Teacher-provided evidence",
        "noted_at": "2026-11-28T09:40:00-06:00",
        "visit_kind": null
       }
      ],
      "priorities": [
       "Every student shows their thinking, every lesson"
      ],
      "descriptors": {},
      "applies_note": null
     },
     {
      "code": "1.3",
      "name": "Knowledge of Students",
      "rating": null,
      "guiding": null,
      "evidence": [],
      "priorities": [],
      "descriptors": {},
      "applies_note": null
     },
     {
      "code": "1.4",
      "name": "Activities",
      "rating": null,
      "guiding": null,
      "evidence": [],
      "priorities": [],
      "descriptors": {},
      "applies_note": null
     }
    ]
   },
   {
    "code": "2",
    "name": "Instruction",
    "dimensions": [
     {
      "code": "2.1",
      "name": "Achieving Expectations",
      "rating": null,
      "guiding": null,
      "evidence": [
       {
        "id": "c0c25f86-a37d-49eb-abaa-bb953b4e5798",
        "also": [
         "3.1"
        ],
        "body": "Four tables finished the practice set by minute 30 and had no next task until minute 41. (demo)",
        "mine": false,
        "draft": false,
        "visit": "e1e00000-0000-0000-0000-0000000000a1",
        "counts": true,
        "source": "Direct observation",
        "noted_at": "2026-11-21T06:49:28.095449-06:00",
        "visit_kind": "Formal observation"
       }
      ],
      "priorities": [
       "Adopted materials taught as designed"
      ],
      "descriptors": {},
      "applies_note": null
     },
     {
      "code": "2.2",
      "name": "Content Knowledge and Expertise",
      "rating": null,
      "guiding": null,
      "evidence": [
       {
        "id": "85c0307a-db58-41f0-b47d-46367c97eb84",
        "also": [
         "2.5"
        ],
        "body": "Teacher: \"Tell me how you knew to regroup.\" Student: \"There were not enough ones, so I traded a ten.\" Two of three students asked used the place value chart. (demo)",
        "mine": false,
        "draft": false,
        "visit": "e1e00000-0000-0000-0000-0000000000a1",
        "counts": true,
        "source": "Direct observation",
        "noted_at": "2026-11-21T06:49:28.095449-06:00",
        "visit_kind": "Formal observation"
       }
      ],
      "priorities": [],
      "descriptors": {},
      "applies_note": null
     },
     {
      "code": "2.3",
      "name": "Communication",
      "rating": null,
      "guiding": null,
      "evidence": [],
      "priorities": [],
      "descriptors": {},
      "applies_note": null
     },
     {
      "code": "2.4",
      "name": "Differentiation",
      "rating": null,
      "guiding": null,
      "evidence": [],
      "priorities": [
       "Small-group reading in every K-2 room"
      ],
      "descriptors": {},
      "applies_note": null
     },
     {
      "code": "2.5",
      "name": "Monitor and Adjust",
      "rating": null,
      "guiding": null,
      "evidence": [
       {
        "id": "85c0307a-db58-41f0-b47d-46367c97eb84",
        "also": [
         "2.2"
        ],
        "body": "Teacher: \"Tell me how you knew to regroup.\" Student: \"There were not enough ones, so I traded a ten.\" Two of three students asked used the place value chart. (demo)",
        "mine": false,
        "draft": false,
        "visit": "e1e00000-0000-0000-0000-0000000000a1",
        "counts": true,
        "source": "Direct observation",
        "noted_at": "2026-11-21T06:49:28.095449-06:00",
        "visit_kind": "Formal observation"
       },
       {
        "id": "afb24451-4c2e-435d-ae0a-568f85cd4ef8",
        "also": [
         "1.2"
        ],
        "body": "Exit tickets from the week after the formal visit, sorted by error, with the small groups I formed from them. (demo)",
        "mine": true,
        "draft": null,
        "visit": null,
        "counts": true,
        "source": "Teacher-provided evidence",
        "noted_at": "2026-11-28T09:40:00-06:00",
        "visit_kind": null
       },
       {
        "id": "0bb98b3d-de9f-4a95-85c5-5e737ad87397",
        "also": [],
        "body": "At the midpoint every pair held up one equivalent set; the teacher noted three pairs on a clipboard. (demo)",
        "mine": false,
        "draft": false,
        "visit": "e1e00000-0000-0000-0000-0000000000a2",
        "counts": false,
        "source": "Direct observation",
        "noted_at": "2026-12-02T06:49:28.095449-06:00",
        "visit_kind": "Walkthrough"
       }
      ],
      "priorities": [
       "Every student shows their thinking, every lesson"
      ],
      "descriptors": {},
      "applies_note": null
     }
    ]
   },
   {
    "code": "3",
    "name": "Learning Environment",
    "dimensions": [
     {
      "code": "3.1",
      "name": "Classroom Environment, Routines and Procedures",
      "rating": null,
      "guiding": null,
      "evidence": [
       {
        "id": "c0c25f86-a37d-49eb-abaa-bb953b4e5798",
        "also": [
         "2.1"
        ],
        "body": "Four tables finished the practice set by minute 30 and had no next task until minute 41. (demo)",
        "mine": false,
        "draft": false,
        "visit": "e1e00000-0000-0000-0000-0000000000a1",
        "counts": true,
        "source": "Direct observation",
        "noted_at": "2026-11-21T06:49:28.095449-06:00",
        "visit_kind": "Formal observation"
       }
      ],
      "priorities": [],
      "descriptors": {},
      "applies_note": null
     },
     {
      "code": "3.2",
      "name": "Managing Student Behavior",
      "rating": null,
      "guiding": null,
      "evidence": [],
      "priorities": [],
      "descriptors": {},
      "applies_note": null
     },
     {
      "code": "3.3",
      "name": "Classroom Culture",
      "rating": null,
      "guiding": null,
      "evidence": [
       {
        "id": "8dbfb707-d10f-43db-bbfb-8696ec7967d4",
        "also": [],
        "body": "Two students settled a disagreement about one-half and two-fourths with fraction strips, without asking the teacher. (demo)",
        "mine": false,
        "draft": false,
        "visit": "e1e00000-0000-0000-0000-0000000000a2",
        "counts": false,
        "source": "Direct observation",
        "noted_at": "2026-12-02T06:49:28.095449-06:00",
        "visit_kind": "Walkthrough"
       }
      ],
      "priorities": [],
      "descriptors": {},
      "applies_note": null
     }
    ]
   },
   {
    "code": "4",
    "name": "Professional Practices and Responsibilities",
    "dimensions": [
     {
      "code": "4.1",
      "name": "Professional Demeanor and Ethics",
      "rating": null,
      "guiding": null,
      "evidence": [],
      "priorities": [],
      "descriptors": {},
      "applies_note": null
     },
     {
      "code": "4.2",
      "name": "Goal Setting",
      "rating": null,
      "guiding": null,
      "evidence": [],
      "priorities": [],
      "descriptors": {},
      "applies_note": null
     },
     {
      "code": "4.3",
      "name": "Professional Development",
      "rating": null,
      "guiding": null,
      "evidence": [],
      "priorities": [],
      "descriptors": {},
      "applies_note": null
     },
     {
      "code": "4.4",
      "name": "School Community Involvement",
      "rating": null,
      "guiding": null,
      "evidence": [],
      "priorities": [],
      "descriptors": {},
      "applies_note": null
     }
    ]
   }
  ],
  "history": [
   {
    "at": "2026-12-03T09:40:00-06:00",
    "by": "Maya Ellison (synthetic)",
    "kind": "Visit shared",
    "detail": "Walkthrough (formative coaching) shared with the employee."
   },
   {
    "at": "2026-11-28T09:40:00-06:00",
    "by": "Demo Teacher",
    "kind": "Evidence added",
    "detail": "Teacher-provided evidence added by the employee."
   },
   {
    "at": "2026-11-25T09:40:00-06:00",
    "by": "Demo Teacher",
    "kind": "Employee answered",
    "detail": "The employee answered a visit."
   },
   {
    "at": "2026-11-24T09:40:00-06:00",
    "by": "Maya Ellison (synthetic)",
    "kind": "Visit shared",
    "detail": "Formal observation (formal appraisal) shared with the employee."
   },
   {
    "at": "2026-09-07T09:40:00-05:00",
    "by": "Maya Ellison (synthetic)",
    "kind": "Conference held",
    "detail": "Goal setting"
   },
   {
    "at": "2026-09-07T09:40:00-05:00",
    "by": "Maya Ellison (synthetic)",
    "kind": "Goal agreed",
    "detail": "Plan a check for understanding into every math lesson. (demo)"
   },
   {
    "at": "2026-08-23T09:40:00-05:00",
    "by": "Caleb Nguyen",
    "kind": "Assigned",
    "detail": "Assigned under T-TESS, version 2016 (demo)."
   }
  ],
  "unfiled": [],
  "consents": [],
  "employee": "Demo Teacher",
  "may_mark": false,
  "releases": [],
  "rulebook": "T-TESS",
  "appraiser": "Maya Ellison (synthetic)",
  "closed_at": null,
  "deadlines": {
   "items": [
    {
     "due": "2026-09-24",
     "key": "tx.apr.gspd",
     "who": "Employee and appraiser",
     "done": "2026-09-07",
     "note": null,
     "rule": {
      "key": "tx.apr.gspd",
      "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
      "note": "Counted six weeks from the first day of instruction in the cycle's calendar. In Elevate the plan is the appraisal's goals and the educator's growth plan.",
      "says": "For other teachers the plan is first drafted at the prior year's end-of-year conference, revised as needed and submitted within the first six weeks of instruction. The teacher keeps it during the year, shares it with the appraiser before the end-of-year conference, and it is used to rate the goal-setting and professional development dimensions.",
      "title": "Goal-setting plan: everyone else",
      "read_on": "2026-12-09",
      "rule_id": "R-TX-APR-111",
      "citation": "19 TAC §150.1003(b)(1)(B)-(E)"
     },
     "what": "Goal-setting and professional development plan approved",
     "status": "Met"
    },
    {
     "due": "2026-12-11",
     "key": "tx.apr.post_conference",
     "who": "Appraiser",
     "done": null,
     "rule": {
      "key": "tx.apr.post_conference",
      "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
      "note": "Counted from each formal observation. The rules count working days and do not define the term. Elevate counts the weekdays of the district's own appraisal calendar, less the non-working days the district enters for the cycle. Pause and confirm the district's reading with its counsel.",
      "says": "An observation post-conference is held within 10 working days after the observation. It is diagnostic and prescriptive, and a written rating for each observed dimension is given only after areas for reinforcement and refinement are discussed.",
      "title": "Post-conference within 10 working days",
      "read_on": "2026-12-09",
      "rule_id": "R-TX-APR-115",
      "citation": "19 TAC §150.1003(b)(5)"
     },
     "what": "Post-conference for the formal observation of 2026-11-21",
     "status": "Due soon",
     "observation": "e1e00000-0000-0000-0000-0000000000a1"
    },
    {
     "due": "2026-12-11",
     "key": "tx.apr.response",
     "who": "Employee",
     "done": "2026-11-25",
     "rule": {
      "key": "tx.apr.response",
      "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
      "note": "The window is shown to the teacher. A response written after it is kept and marked as late; the district decides what follows. The rules count working days and do not define the term. Elevate counts the weekdays of the district's own appraisal calendar, less the non-working days the district enters for the cycle. Pause and confirm the district's reading with its counsel.",
      "says": "A teacher may submit a written response or rebuttal within 10 working days after receiving an observation summary, the summative report or other written documentation: for Domains I, II and III after the observation summary, for Domain IV and student performance after the summative. There is none on summative ratings for Domains I to III that rest entirely on earlier documentation the teacher already could answer.",
      "title": "Written response within 10 working days",
      "read_on": "2026-12-09",
      "rule_id": "R-TX-APR-123",
      "citation": "19 TAC §150.1004(a), (b)"
     },
     "what": "Window to answer, or ask for a second appraisal of, the formal observation of 2026-11-21",
     "status": "Open",
     "window": true,
     "observation": "e1e00000-0000-0000-0000-0000000000a1"
    },
    {
     "due": "2027-05-06",
     "key": "tx.apr.eoy_conference",
     "who": "Appraiser and employee",
     "done": null,
     "rule": {
      "key": "tx.apr.eoy_conference",
      "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
      "note": "Counted back from the last day of instruction in the cycle's calendar. The rules count working days and do not define the term. Elevate counts the weekdays of the district's own appraisal calendar, less the non-working days the district enters for the cycle. Pause and confirm the district's reading with its counsel.",
      "says": "The end-of-year conference reviews the year's appraisal data, the evidence for Domain IV, student performance when available, and next year's goals and professional development. It is held no later than 15 working days before the last day of instruction. If the appraiser is not a campus administrator, a principal, assistant principal or designated campus administrator attends.",
      "title": "End-of-year conference",
      "read_on": "2026-12-09",
      "rule_id": "R-TX-APR-117",
      "citation": "19 TAC §150.1003(b)(7), (i), (j)"
     },
     "what": "End-of-year conference",
     "status": "Open"
    },
    {
     "due": "2027-05-06",
     "key": "tx.apr.summative",
     "who": "Appraiser",
     "done": null,
     "note": "Until the end-of-year conference is held, the latest date is shown.",
     "rule": {
      "key": "tx.apr.summative",
      "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
      "note": "Counted from the end-of-year conference and back from the last day of instruction; the earlier date governs. The rules count working days and do not define the term. Elevate counts the weekdays of the district's own appraisal calendar, less the non-working days the district enters for the cycle. Pause and confirm the district's reading with its counsel.",
      "says": "The written summative report is given within 10 working days after the end-of-year conference, and no later than 15 working days before the last day of instruction, and placed in the personnel file by the end of the appraisal period.",
      "title": "Written summative within 10 working days",
      "read_on": "2026-12-09",
      "rule_id": "R-TX-APR-118",
      "citation": "19 TAC §150.1003(b)(8), (h), (i)"
     },
     "what": "Written summative report given to the teacher",
     "status": "Open"
    }
   ],
   "calendar": true,
   "school_year": "2026-27",
   "working_day": "The rules count working days and do not define one. These dates count the instruction and staff days of the district's instructional calendar, the one calendar every module uses (Student Records, School year); holidays, closures and weekends are not counted. Not legal advice; no attorney has reviewed this reading."
  },
  "framework": {
   "id": "e1e00000-0000-0000-0000-0000000000f1",
   "name": "Texas Teacher Evaluation and Support System",
   "short": "T-TESS",
   "levels": [
    {
     "name": "Distinguished",
     "rank": 5
    },
    {
     "name": "Accomplished",
     "rank": 4
    },
    {
     "name": "Proficient",
     "rank": 3
    },
    {
     "name": "Developing",
     "rank": 2
    },
    {
     "name": "Improvement Needed",
     "rank": 1
    }
   ],
   "version": "2016",
   "rubric_url": "https://www.teachfortexas.org/",
   "fingerprint": "3e75b5fd62a26c6d0696ce3c87aedae39b85370efde4110fc15b4098042defbb"
  },
  "responses": [
   {
    "at": "2026-11-25T09:40:00-06:00",
    "body": "Thank you. The chart was new that week. I have started the whiteboard check at the midpoint and would like to see Ms. Alvarez's class. (demo)",
    "visit": "e1e00000-0000-0000-0000-0000000000a1"
   }
  ],
  "cycle_ends": "2027-06-15",
  "role_label": "Teacher",
  "can_release": false,
  "conferences": [
   {
    "id": "74edcd1c-0894-4915-a644-e5833a2d8411",
    "kind": "Goal setting",
    "notes": "Agreed the professional growth goal. The student growth goal waits for the district's measure. (demo)",
    "held_at": "2026-09-07T09:40:00-05:00",
    "scheduled_at": null
   },
   {
    "id": "12a2e00e-b06d-48b7-9bfb-11714697d069",
    "kind": "Post-conference",
    "notes": null,
    "held_at": null,
    "scheduled_at": "2026-12-16T15:40:00-06:00"
   }
  ],
  "employee_id": "d0000000-0000-0000-0000-000000000012",
  "orientation": {
   "needed": false,
   "held_on": null
  },
  "goal_ratings": [],
  "less_frequent": null,
  "acknowledged_at": null,
  "principal_steps": null,
  "self_assessments": [],
  "second_appraisals": [],
  "summative_shared_at": null
 },
 "elevate_command_center": {
  "today": "2026-12-11",
  "counts": {
   "people": 2,
   "no_goals": 1,
   "no_visit": 1,
   "feedback_late": 1,
   "goals_to_agree": 1,
   "ready_to_close": 0,
   "feedback_waiting": 1,
   "awaiting_acknowledgment": 0
  },
  "people": [
   {
    "id": "e1e00000-0000-0000-0000-0000000000e1",
    "ends": "2027-06-15",
    "next": "Share feedback: a visit is past the district's target",
    "goals": 2,
    "rated": 0,
    "campus": "Riverbend Elementary",
    "drafts": 1,
    "sample": true,
    "status": "In progress",
    "employee": "Demo Teacher",
    "cycle_name": "2026-27",
    "dimensions": 16,
    "last_visit": "2026-12-04T09:40:00-06:00",
    "role_label": "Teacher",
    "late_drafts": 1,
    "goals_to_agree": 1,
    "coaching_visits": 1,
    "next_conference": "2026-12-16T15:40:00-06:00",
    "appraisal_visits": 1
   },
   {
    "id": "f072f102-3d04-42d3-84db-73c7a94a90d2",
    "ends": "2027-06-15",
    "next": "No goals yet: hold the goal-setting conference",
    "goals": 0,
    "rated": 0,
    "campus": "Riverbend Elementary",
    "drafts": 0,
    "sample": true,
    "status": "Assigned",
    "employee": "Jordan Patel (synthetic)",
    "cycle_name": "2026-27",
    "dimensions": 16,
    "last_visit": null,
    "role_label": "Teacher",
    "late_drafts": 0,
    "goals_to_agree": 0,
    "coaching_visits": 0,
    "next_conference": null,
    "appraisal_visits": 0
   }
  ],
  "allowed": true,
  "upcoming": [
   {
    "at": "2026-12-16T15:40:00-06:00",
    "kind": "Post-conference",
    "employee": "Demo Teacher",
    "evaluation": "e1e00000-0000-0000-0000-0000000000e1"
   }
  ],
  "workload": [
   {
    "people": 2,
    "appraiser": "Carmen Ruiz (synthetic)",
    "summative_shared": 0
   },
   {
    "people": 2,
    "appraiser": "Maya Ellison (synthetic)",
    "summative_shared": 0
   }
  ],
  "target_days": 5
 },
 "elevate_observations": {
  "today": "2026-12-11",
  "allowed": true,
  "recorded": [
   {
    "id": "e1e00000-0000-0000-0000-0000000000a3",
    "days": 7,
    "kind": "Walkthrough",
    "sample": true,
    "status": "Draft",
    "purpose": "Formative coaching",
    "employee": "Demo Teacher",
    "evidence": 1,
    "shared_at": null,
    "started_at": "2026-12-04T09:40:00-06:00",
    "in_appraisal": false
   },
   {
    "id": "e1e00000-0000-0000-0000-0000000000a2",
    "days": 9,
    "kind": "Walkthrough",
    "sample": true,
    "status": "Shared",
    "purpose": "Formative coaching",
    "employee": "Demo Teacher",
    "evidence": 2,
    "shared_at": "2026-12-03T09:40:00-06:00",
    "started_at": "2026-12-02T09:40:00-06:00",
    "in_appraisal": false
   },
   {
    "id": "e1e00000-0000-0000-0000-0000000000a1",
    "days": 20,
    "kind": "Formal observation",
    "sample": true,
    "status": "Shared",
    "purpose": "Formal appraisal",
    "employee": "Demo Teacher",
    "evidence": 3,
    "shared_at": "2026-11-24T09:40:00-06:00",
    "started_at": "2026-11-21T09:40:00-06:00",
    "in_appraisal": true
   }
  ],
  "may_visit": [
   {
    "id": "d2000000-0000-0000-0000-000000000001",
    "name": "Carmen Ruiz (synthetic)",
    "title": "Assistant Principal, Riverbend Elementary",
    "appraise": false
   },
   {
    "id": "d2000000-0000-0000-0000-000000000002",
    "name": "Dana Whitfield (synthetic)",
    "title": "Counselor, Riverbend Elementary",
    "appraise": false
   },
   {
    "id": "d0000000-0000-0000-0000-000000000013",
    "name": "Demo Instructional Aide",
    "title": "Instructional Aide",
    "appraise": false
   },
   {
    "id": "d0000000-0000-0000-0000-000000000012",
    "name": "Demo Teacher",
    "title": "Teacher, Grade 3",
    "appraise": true
   },
   {
    "id": "d2000000-0000-0000-0000-000000000003",
    "name": "Gloria Pham (synthetic)",
    "title": "Administrative Assistant, Riverbend Elementary",
    "appraise": false
   },
   {
    "id": "d1000000-0000-0000-0000-000000000004",
    "name": "Jordan Patel (synthetic)",
    "title": "Teacher, Grade 4",
    "appraise": true
   },
   {
    "id": "d1000000-0000-0000-0000-000000000005",
    "name": "Lena Ortiz (synthetic)",
    "title": "Teacher, Kindergarten",
    "appraise": false
   },
   {
    "id": "d2000000-0000-0000-0000-000000000004",
    "name": "Ray Thompson (synthetic)",
    "title": "Attendance Clerk, Riverbend Elementary",
    "appraise": false
   },
   {
    "id": "d1000000-0000-0000-0000-000000000006",
    "name": "Sam Rivera (synthetic)",
    "title": "Teacher, Special Education",
    "appraise": false
   }
  ],
  "target_days": 5,
  "shared_with_me": []
 },
 "elevate_observation": {
  "id": "e1e00000-0000-0000-0000-0000000000a3",
  "kind": "Walkthrough",
  "mine": true,
  "role": "observer",
  "files": [
   {
    "id": "0de09dad-175f-4699-9301-7c4aae651394",
    "kind": "Voice note",
    "mime": "audio/webm",
    "name": "Walkthrough, grade 3 science (sample)",
    "path": "a0000000-0000-0000-0000-000000000001/e1e00000-0000-0000-0000-0000000000a3/3333333333333333333333333333333333333333333333333333333333333333.webm",
    "bytes": 160000,
    "sample": true,
    "seconds": 31,
    "added_at": "2026-12-04T09:40:00-06:00",
    "transcript": null,
    "transcript_by": null,
    "transcript_model": null
   }
  ],
  "notes": [
   "Some evidence is not filed under any dimension.",
   "Nothing is named as working well.",
   "Why it matters for students is not said."
  ],
  "sample": true,
  "status": "Draft",
  "allowed": true,
  "minutes": 6,
  "purpose": "Formative coaching",
  "setting": "Grade 3 science",
  "can_plan": false,
  "employee": "Demo Teacher",
  "evidence": [
   {
    "id": "f7e458f7-fbca-4f0c-9f2f-31a3a6ed30cb",
    "body": "Students copied labels from the textbook diagram onto a worksheet. (demo)",
    "codes": [],
    "source": "Direct observation",
    "context": null,
    "noted_at": "2026-12-04T06:49:28.095449-06:00",
    "replaces": false
   }
  ],
  "feedback": {
   "shows": null,
   "improve": null,
   "matters": null,
   "support": null,
   "working": null,
   "observed": "Students were labelling parts of a plant from the textbook diagram. (demo)",
   "review_on": null,
   "updated_at": "2026-12-11T06:49:28.095449-06:00",
   "review_plan": null
  },
  "may_mark": false,
  "observer": "Maya Ellison (synthetic)",
  "framework": "T-TESS, version 2016",
  "responses": [],
  "shared_at": null,
  "dimensions": [
   {
    "code": "1.1",
    "name": "Standards and Alignment",
    "domain": "Planning"
   },
   {
    "code": "1.2",
    "name": "Data and Assessment",
    "domain": "Planning"
   },
   {
    "code": "1.3",
    "name": "Knowledge of Students",
    "domain": "Planning"
   },
   {
    "code": "1.4",
    "name": "Activities",
    "domain": "Planning"
   },
   {
    "code": "2.1",
    "name": "Achieving Expectations",
    "domain": "Instruction"
   },
   {
    "code": "2.2",
    "name": "Content Knowledge and Expertise",
    "domain": "Instruction"
   },
   {
    "code": "2.3",
    "name": "Communication",
    "domain": "Instruction"
   },
   {
    "code": "2.4",
    "name": "Differentiation",
    "domain": "Instruction"
   },
   {
    "code": "2.5",
    "name": "Monitor and Adjust",
    "domain": "Instruction"
   },
   {
    "code": "3.1",
    "name": "Classroom Environment, Routines and Procedures",
    "domain": "Learning Environment"
   },
   {
    "code": "3.2",
    "name": "Managing Student Behavior",
    "domain": "Learning Environment"
   },
   {
    "code": "3.3",
    "name": "Classroom Culture",
    "domain": "Learning Environment"
   },
   {
    "code": "4.1",
    "name": "Professional Demeanor and Ethics",
    "domain": "Professional Practices and Responsibilities"
   },
   {
    "code": "4.2",
    "name": "Goal Setting",
    "domain": "Professional Practices and Responsibilities"
   },
   {
    "code": "4.3",
    "name": "Professional Development",
    "domain": "Professional Practices and Responsibilities"
   },
   {
    "code": "4.4",
    "name": "School Community Involvement",
    "domain": "Professional Practices and Responsibilities"
   }
  ],
  "evaluation": "e1e00000-0000-0000-0000-0000000000e1",
  "started_at": "2026-12-04T09:40:00-06:00",
  "coach_visit": false,
  "employee_id": "d0000000-0000-0000-0000-000000000012",
  "target_days": 5,
  "in_appraisal": false,
  "in_appraisal_reason": null
 },
 "elevate_instruction": {
  "says": "These are trends for groups, for deciding where to put coaching and professional learning. They are not a measure of any one person, and a campus is more than its numbers. Evidence counts show where appraisers have been looking, which is not the same as where teaching is strong or weak.",
  "counts": {
   "visits": 3,
   "appraisals": 11,
   "not_started": 9,
   "coaching_visits": 2,
   "shared_in_target": 3,
   "summative_shared": 0
  },
  "office": true,
  "allowed": true,
  "campuses": [
   {
    "campus": "Founders High",
    "visits": 0,
    "appraisals": 3,
    "in_progress": 0,
    "not_started": 3,
    "coaching_visits": 0,
    "appraisal_visits": 0,
    "shared_in_target": 0,
    "summative_shared": 0
   },
   {
    "campus": "Lakeview Middle",
    "visits": 0,
    "appraisals": 4,
    "in_progress": 0,
    "not_started": 4,
    "coaching_visits": 0,
    "appraisal_visits": 0,
    "shared_in_target": 0,
    "summative_shared": 0
   },
   {
    "campus": "Riverbend Elementary",
    "visits": 3,
    "appraisals": 4,
    "in_progress": 2,
    "not_started": 2,
    "coaching_visits": 2,
    "appraisal_visits": 1,
    "shared_in_target": 3,
    "summative_shared": 0
   }
  ],
  "min_group": 5,
  "can_manage": true,
  "dimensions": [
   {
    "of": 11,
    "code": "1.1",
    "name": "Standards and Alignment",
    "domain": "Planning",
    "people": 0,
    "ratings": {
     "n": null,
     "hidden": true
    },
    "evidence": 0,
    "framework": "T-TESS, version 2016",
    "priorities": [
     "Adopted materials taught as designed"
    ]
   },
   {
    "of": 11,
    "code": "1.2",
    "name": "Data and Assessment",
    "domain": "Planning",
    "people": 1,
    "ratings": {
     "n": null,
     "hidden": true
    },
    "evidence": 2,
    "framework": "T-TESS, version 2016",
    "priorities": [
     "Every student shows their thinking, every lesson"
    ]
   },
   {
    "of": 11,
    "code": "1.3",
    "name": "Knowledge of Students",
    "domain": "Planning",
    "people": 0,
    "ratings": {
     "n": null,
     "hidden": true
    },
    "evidence": 0,
    "framework": "T-TESS, version 2016",
    "priorities": []
   },
   {
    "of": 11,
    "code": "1.4",
    "name": "Activities",
    "domain": "Planning",
    "people": 0,
    "ratings": {
     "n": null,
     "hidden": true
    },
    "evidence": 0,
    "framework": "T-TESS, version 2016",
    "priorities": []
   },
   {
    "of": 11,
    "code": "2.1",
    "name": "Achieving Expectations",
    "domain": "Instruction",
    "people": 1,
    "ratings": {
     "n": null,
     "hidden": true
    },
    "evidence": 1,
    "framework": "T-TESS, version 2016",
    "priorities": [
     "Adopted materials taught as designed"
    ]
   },
   {
    "of": 11,
    "code": "2.2",
    "name": "Content Knowledge and Expertise",
    "domain": "Instruction",
    "people": 1,
    "ratings": {
     "n": null,
     "hidden": true
    },
    "evidence": 1,
    "framework": "T-TESS, version 2016",
    "priorities": []
   },
   {
    "of": 11,
    "code": "2.3",
    "name": "Communication",
    "domain": "Instruction",
    "people": 0,
    "ratings": {
     "n": null,
     "hidden": true
    },
    "evidence": 0,
    "framework": "T-TESS, version 2016",
    "priorities": []
   },
   {
    "of": 11,
    "code": "2.4",
    "name": "Differentiation",
    "domain": "Instruction",
    "people": 1,
    "ratings": {
     "n": null,
     "hidden": true
    },
    "evidence": 1,
    "framework": "T-TESS, version 2016",
    "priorities": [
     "Small-group reading in every K-2 room"
    ]
   },
   {
    "of": 11,
    "code": "2.5",
    "name": "Monitor and Adjust",
    "domain": "Instruction",
    "people": 1,
    "ratings": {
     "n": null,
     "hidden": true
    },
    "evidence": 3,
    "framework": "T-TESS, version 2016",
    "priorities": [
     "Every student shows their thinking, every lesson"
    ]
   },
   {
    "of": 11,
    "code": "3.1",
    "name": "Classroom Environment, Routines and Procedures",
    "domain": "Learning Environment",
    "people": 1,
    "ratings": {
     "n": null,
     "hidden": true
    },
    "evidence": 1,
    "framework": "T-TESS, version 2016",
    "priorities": []
   },
   {
    "of": 11,
    "code": "3.2",
    "name": "Managing Student Behavior",
    "domain": "Learning Environment",
    "people": 0,
    "ratings": {
     "n": null,
     "hidden": true
    },
    "evidence": 0,
    "framework": "T-TESS, version 2016",
    "priorities": []
   },
   {
    "of": 11,
    "code": "3.3",
    "name": "Classroom Culture",
    "domain": "Learning Environment",
    "people": 1,
    "ratings": {
     "n": null,
     "hidden": true
    },
    "evidence": 1,
    "framework": "T-TESS, version 2016",
    "priorities": []
   },
   {
    "of": 11,
    "code": "4.1",
    "name": "Professional Demeanor and Ethics",
    "domain": "Professional Practices and Responsibilities",
    "people": 0,
    "ratings": {
     "n": null,
     "hidden": true
    },
    "evidence": 0,
    "framework": "T-TESS, version 2016",
    "priorities": []
   },
   {
    "of": 11,
    "code": "4.2",
    "name": "Goal Setting",
    "domain": "Professional Practices and Responsibilities",
    "people": 0,
    "ratings": {
     "n": null,
     "hidden": true
    },
    "evidence": 0,
    "framework": "T-TESS, version 2016",
    "priorities": []
   },
   {
    "of": 11,
    "code": "4.3",
    "name": "Professional Development",
    "domain": "Professional Practices and Responsibilities",
    "people": 0,
    "ratings": {
     "n": null,
     "hidden": true
    },
    "evidence": 0,
    "framework": "T-TESS, version 2016",
    "priorities": []
   },
   {
    "of": 11,
    "code": "4.4",
    "name": "School Community Involvement",
    "domain": "Professional Practices and Responsibilities",
    "people": 0,
    "ratings": {
     "n": null,
     "hidden": true
    },
    "evidence": 0,
    "framework": "T-TESS, version 2016",
    "priorities": []
   }
  ],
  "frameworks": [
   {
    "id": "e1e00000-0000-0000-0000-0000000000f1",
    "label": "T-TESS, version 2016",
    "dimensions": [
     {
      "code": "1.1",
      "name": "Standards and Alignment"
     },
     {
      "code": "1.2",
      "name": "Data and Assessment"
     },
     {
      "code": "1.3",
      "name": "Knowledge of Students"
     },
     {
      "code": "1.4",
      "name": "Activities"
     },
     {
      "code": "2.1",
      "name": "Achieving Expectations"
     },
     {
      "code": "2.2",
      "name": "Content Knowledge and Expertise"
     },
     {
      "code": "2.3",
      "name": "Communication"
     },
     {
      "code": "2.4",
      "name": "Differentiation"
     },
     {
      "code": "2.5",
      "name": "Monitor and Adjust"
     },
     {
      "code": "3.1",
      "name": "Classroom Environment, Routines and Procedures"
     },
     {
      "code": "3.2",
      "name": "Managing Student Behavior"
     },
     {
      "code": "3.3",
      "name": "Classroom Culture"
     },
     {
      "code": "4.1",
      "name": "Professional Demeanor and Ethics"
     },
     {
      "code": "4.2",
      "name": "Goal Setting"
     },
     {
      "code": "4.3",
      "name": "Professional Development"
     },
     {
      "code": "4.4",
      "name": "School Community Involvement"
     }
    ]
   }
  ],
  "priorities": [
   {
    "id": "07600b1c-0f4d-416e-bb55-0a057ff9fe93",
    "kind": "Instructional priority",
    "name": "Every student shows their thinking, every lesson",
    "links": [
     {
      "code": "1.2",
      "label": "T-TESS 1.2",
      "framework": "e1e00000-0000-0000-0000-0000000000f1"
     },
     {
      "code": "2.5",
      "label": "T-TESS 2.5",
      "framework": "e1e00000-0000-0000-0000-0000000000f1"
     }
    ],
    "active": true,
    "campus": null,
    "sample": true,
    "evidence": 5,
    "description": "From the district instructional model: a check for understanding that reaches every student, and a response the same day. (demo)"
   },
   {
    "id": "4f3ea4b7-1ba1-41a6-b8dd-7f1d0075c219",
    "kind": "Curriculum expectation",
    "name": "Adopted materials taught as designed",
    "links": [
     {
      "code": "1.1",
      "label": "T-TESS 1.1",
      "framework": "e1e00000-0000-0000-0000-0000000000f1"
     },
     {
      "code": "2.1",
      "label": "T-TESS 2.1",
      "framework": "e1e00000-0000-0000-0000-0000000000f1"
     }
    ],
    "active": true,
    "campus": null,
    "sample": true,
    "evidence": 1,
    "description": "Lessons from the district-adopted materials are internalized and taught at their intended rigor. (demo)"
   },
   {
    "id": "c05c1358-69f7-4c78-a402-28fce341a60e",
    "kind": "Campus improvement priority",
    "name": "Small-group reading in every K-2 room",
    "links": [
     {
      "code": "2.4",
      "label": "T-TESS 2.4",
      "framework": "e1e00000-0000-0000-0000-0000000000f1"
     }
    ],
    "active": true,
    "campus": "Riverbend Elementary",
    "sample": true,
    "evidence": 1,
    "description": "Riverbend's campus improvement plan, goal 1. (demo)"
   }
  ],
  "campus_list": [
   {
    "id": "campus_fhs",
    "name": "Founders High"
   },
   {
    "id": "campus_lms",
    "name": "Lakeview Middle"
   },
   {
    "id": "campus_rbe",
    "name": "Riverbend Elementary"
   }
  ],
  "target_days": 5
 },
 "elevate_frameworks": {
  "says": "A framework decides ratings only after it is approved by someone other than the person who drafted it, with the district's governance record. Approving it here is the district's own record; it is not a legal certification.",
  "today": "2026-12-11",
  "allowed": true,
  "library": [
   {
    "key": "ttess",
    "url": "https://www.teachfortexas.org/",
    "gate": null,
    "kind": "teacher",
    "name": "Texas Teacher Evaluation and Support System",
    "note": "The version label is Elevate's own, for the rubric in use since the 2016-17 school year. Dimension numbers follow the usual numbering; the source page lists the names in this order without numbers.",
    "short": "T-TESS",
    "levels": [
     {
      "name": "Distinguished",
      "rank": 5
     },
     {
      "name": "Accomplished",
      "rank": 4
     },
     {
      "name": "Proficient",
      "rank": 3
     },
     {
      "name": "Developing",
      "rank": 2
     },
     {
      "name": "Improvement Needed",
      "rank": 1
     }
    ],
    "source": "T-TESS rubric: domains, dimensions and performance levels",
    "status": "In effect",
    "adopted": true,
    "read_on": "2026-12-09",
    "version": "2016",
    "adoptable": true,
    "structure": [
     {
      "code": "1",
      "name": "Planning",
      "dimensions": [
       {
        "code": "1.1",
        "name": "Standards and Alignment"
       },
       {
        "code": "1.2",
        "name": "Data and Assessment"
       },
       {
        "code": "1.3",
        "name": "Knowledge of Students"
       },
       {
        "code": "1.4",
        "name": "Activities"
       }
      ]
     },
     {
      "code": "2",
      "name": "Instruction",
      "dimensions": [
       {
        "code": "2.1",
        "name": "Achieving Expectations"
       },
       {
        "code": "2.2",
        "name": "Content Knowledge and Expertise"
       },
       {
        "code": "2.3",
        "name": "Communication"
       },
       {
        "code": "2.4",
        "name": "Differentiation"
       },
       {
        "code": "2.5",
        "name": "Monitor and Adjust"
       }
      ]
     },
     {
      "code": "3",
      "name": "Learning Environment",
      "dimensions": [
       {
        "code": "3.1",
        "name": "Classroom Environment, Routines and Procedures"
       },
       {
        "code": "3.2",
        "name": "Managing Student Behavior"
       },
       {
        "code": "3.3",
        "name": "Classroom Culture"
       }
      ]
     },
     {
      "code": "4",
      "name": "Professional Practices and Responsibilities",
      "dimensions": [
       {
        "code": "4.1",
        "name": "Professional Demeanor and Ethics"
       },
       {
        "code": "4.2",
        "name": "Goal Setting"
       },
       {
        "code": "4.3",
        "name": "Professional Development"
       },
       {
        "code": "4.4",
        "name": "School Community Involvement"
       }
      ]
     }
    ]
   },
   {
    "key": "ttess2-pilot",
    "url": "https://teachfortexas.org/Resource_Files/Evaluation_Process/T-TESS_2_Pilot_Rubric.pdf",
    "gate": "pilot",
    "kind": "teacher",
    "name": "Texas Teacher Evaluation and Support System 2 (pilot rubric)",
    "note": "A pilot. Eleven dimensions were found in the pilot rubric as read on December 9, 2026; other descriptions of T-TESS 2 count twelve, so pause and confirm against the rubric itself before approving. TEA says the rubric is still being refined. Only a district TEA named as a pilot system approves it (19 TAC 150.1001(g)); the rules that would open it to every district were proposed on December 4, 2026 and are not adopted.",
    "short": "T-TESS 2 pilot",
    "levels": [
     {
      "name": "Distinguished",
      "rank": 5
     },
     {
      "name": "Accomplished",
      "rank": 4
     },
     {
      "name": "Proficient",
      "rank": 3
     },
     {
      "name": "Developing",
      "rank": 2
     },
     {
      "name": "Improvement Needed",
      "rank": 1
     }
    ],
    "source": "T-TESS 2 Pilot Rubric",
    "status": "Pilot",
    "adopted": true,
    "read_on": "2026-12-09",
    "version": "2026-27 pilot",
    "adoptable": true,
    "structure": [
     {
      "code": "D1",
      "name": "Instructional Preparation",
      "dimensions": [
       {
        "code": "D1.A",
        "name": "Lesson Design",
        "indicators": [
         "TEKS and ELPS Aligned Lessons",
         "Research Based Activities",
         "Connection to Prior Knowledge (Schema)",
         "Student Practice and Metacognition",
         "Curriculum Evaluation and Selection"
        ],
        "applies_note": "The pilot rubric applies this dimension only to teachers not using State Board-approved high-quality instructional materials."
       },
       {
        "code": "D1.B",
        "name": "Instructional Internalization",
        "indicators": [
         "Lesson Internalization",
         "Scope and Sequence Pacing",
         "Adjustments while Maintaining Rigor"
        ]
       },
       {
        "code": "D1.C",
        "name": "Supporting All Learners",
        "indicators": [
         "Planned Differentiation",
         "Evidence Based Support",
         "Adjusting Instruction with Colleagues"
        ]
       }
      ]
     },
     {
      "code": "D2",
      "name": "Instructional Delivery",
      "dimensions": [
       {
        "code": "D2.A",
        "name": "Instructional Alignment",
        "indicators": [
         "Alignment to Objective",
         "Pacing and Structure",
         "Questions and Tasks",
         "Instructional and Individualized Supports"
        ]
       },
       {
        "code": "D2.B",
        "name": "Instructional Content",
        "indicators": [
         "Content Knowledge and Academic Language",
         "Prior Knowledge",
         "Clarity of Instruction",
         "Student Practice and Cognitive Work"
        ]
       },
       {
        "code": "D2.C",
        "name": "Monitoring and Responding to Student Learning",
        "indicators": [
         "Student Progress",
         "Checks for Understanding",
         "Monitoring and Responding"
        ]
       }
      ]
     },
     {
      "code": "D3",
      "name": "Learning Environment",
      "dimensions": [
       {
        "code": "D3.A",
        "name": "Efficient Routines",
        "indicators": [
         "Classroom Management",
         "Classroom Environment",
         "Routines and Maximizing Instructional Time"
        ]
       },
       {
        "code": "D3.B",
        "name": "Student Persistence",
        "indicators": [
         "Expectations for Behavior and Learning",
         "Student Engagement"
        ]
       }
      ]
     },
     {
      "code": "D4",
      "name": "Professional Practices and Responsibilities",
      "dimensions": [
       {
        "code": "D4.A",
        "name": "Professional Behavior",
        "indicators": [
         "Laws and Policies",
         "Safe, Ethical, and Legal Practices with Technology",
         "Accurate Records",
         "Campus and District Systems",
         "Instructional Collaboration"
        ]
       },
       {
        "code": "D4.B",
        "name": "Goal Setting, Self-Reflection, and Professional Development",
        "indicators": [
         "Professional Goal Setting",
         "Professional Development",
         "Professional Learning Collaboration"
        ]
       },
       {
        "code": "D4.C",
        "name": "Communication and Partnership",
        "indicators": [
         "Instructional Engagement",
         "Campus Engagement"
        ]
       }
      ]
     }
    ]
   },
   {
    "key": "tpess",
    "url": "https://tpess.org/principal/standards",
    "gate": null,
    "kind": "principal",
    "name": "Texas Principal Evaluation and Support System",
    "note": "Kept as first loaded. T-PESS is adopted from the entry \"tpess-150\", whose levels were read in 19 TAC 150.1022(e).",
    "short": "T-PESS",
    "levels": [],
    "source": "Texas Principal Standards and indicators",
    "status": "In effect",
    "adopted": false,
    "read_on": "2026-12-09",
    "version": "As published",
    "adoptable": false,
    "structure": [
     {
      "code": "1",
      "name": "Instructional Leadership",
      "dimensions": [
       {
        "code": "1a",
        "name": "Rigorous and aligned curriculum and assessment"
       },
       {
        "code": "1b",
        "name": "Effective instructional practices"
       },
       {
        "code": "1c",
        "name": "Data-driven instruction and interventions"
       },
       {
        "code": "1d",
        "name": "Maximize learning for all students"
       }
      ]
     },
     {
      "code": "2",
      "name": "Human Capital",
      "dimensions": [
       {
        "code": "2a",
        "name": "Targeted selection, placement, and retention"
       },
       {
        "code": "2b",
        "name": "Tailored development, feedback, and coaching"
       },
       {
        "code": "2c",
        "name": "Staff collaboration and leadership"
       },
       {
        "code": "2d",
        "name": "Systematic evaluation and supervision"
       }
      ]
     },
     {
      "code": "3",
      "name": "Executive Leadership",
      "dimensions": [
       {
        "code": "3a",
        "name": "Resiliency and change management"
       },
       {
        "code": "3b",
        "name": "Commitment to ongoing learning"
       },
       {
        "code": "3c",
        "name": "Communication and interpersonal skills"
       },
       {
        "code": "3d",
        "name": "Ethical behavior"
       }
      ]
     },
     {
      "code": "4",
      "name": "School Culture",
      "dimensions": [
       {
        "code": "4a",
        "name": "Shared vision of high achievement"
       },
       {
        "code": "4b",
        "name": "Culture of high expectations"
       },
       {
        "code": "4c",
        "name": "Intentional family and community engagement"
       },
       {
        "code": "4d",
        "name": "Safe school environment"
       },
       {
        "code": "4e",
        "name": "Discipline"
       }
      ]
     },
     {
      "code": "5",
      "name": "Strategic Operations",
      "dimensions": [
       {
        "code": "5a",
        "name": "Strategic planning"
       },
       {
        "code": "5b",
        "name": "Maximized learning time"
       },
       {
        "code": "5c",
        "name": "Tactical resource management"
       },
       {
        "code": "5d",
        "name": "Policy implementation and advocacy"
       }
      ]
     }
    ]
   },
   {
    "key": "tpess-150",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150bb.pdf",
    "gate": null,
    "kind": "principal",
    "name": "Texas Principal Evaluation and Support System",
    "note": "The five standards and 21 indicators as named on tpess.org, rated on the five levels 19 TAC 150.1022(e) names. Descriptor text is not copied; load it from the published rubric before approving. Counted by the rules of 150.1022 to 150.1025.",
    "short": "T-PESS",
    "levels": [
     {
      "name": "Distinguished",
      "rank": 5
     },
     {
      "name": "Accomplished",
      "rank": 4
     },
     {
      "name": "Proficient",
      "rank": 3
     },
     {
      "name": "Developing",
      "rank": 2
     },
     {
      "name": "Improvement Needed",
      "rank": 1
     }
    ],
    "source": "Administrator Appraisal, sections 150.1021 to 150.1028",
    "status": "In effect",
    "adopted": false,
    "read_on": "2026-12-09",
    "version": "2016 (19 TAC 150.1022)",
    "adoptable": true,
    "structure": [
     {
      "code": "1",
      "name": "Instructional Leadership",
      "dimensions": [
       {
        "code": "1a",
        "name": "Rigorous and aligned curriculum and assessment"
       },
       {
        "code": "1b",
        "name": "Effective instructional practices"
       },
       {
        "code": "1c",
        "name": "Data-driven instruction and interventions"
       },
       {
        "code": "1d",
        "name": "Maximize learning for all students"
       }
      ]
     },
     {
      "code": "2",
      "name": "Human Capital",
      "dimensions": [
       {
        "code": "2a",
        "name": "Targeted selection, placement, and retention"
       },
       {
        "code": "2b",
        "name": "Tailored development, feedback, and coaching"
       },
       {
        "code": "2c",
        "name": "Staff collaboration and leadership"
       },
       {
        "code": "2d",
        "name": "Systematic evaluation and supervision"
       }
      ]
     },
     {
      "code": "3",
      "name": "Executive Leadership",
      "dimensions": [
       {
        "code": "3a",
        "name": "Resiliency and change management"
       },
       {
        "code": "3b",
        "name": "Commitment to ongoing learning"
       },
       {
        "code": "3c",
        "name": "Communication and interpersonal skills"
       },
       {
        "code": "3d",
        "name": "Ethical behavior"
       }
      ]
     },
     {
      "code": "4",
      "name": "School Culture",
      "dimensions": [
       {
        "code": "4a",
        "name": "Shared vision of high achievement"
       },
       {
        "code": "4b",
        "name": "Culture of high expectations"
       },
       {
        "code": "4c",
        "name": "Intentional family and community engagement"
       },
       {
        "code": "4d",
        "name": "Safe school environment"
       },
       {
        "code": "4e",
        "name": "Discipline"
       }
      ]
     },
     {
      "code": "5",
      "name": "Strategic Operations",
      "dimensions": [
       {
        "code": "5a",
        "name": "Strategic planning"
       },
       {
        "code": "5b",
        "name": "Maximized learning time"
       },
       {
        "code": "5c",
        "name": "Tactical resource management"
       },
       {
        "code": "5d",
        "name": "Policy implementation and advocacy"
       }
      ]
     }
    ]
   }
  ],
  "can_draft": true,
  "frameworks": [
   {
    "id": "e1e00000-0000-0000-0000-0000000000f1",
    "gaps": [],
    "kind": "Teacher",
    "name": "Texas Teacher Evaluation and Support System",
    "short": "T-TESS",
    "origin": "State library",
    "sample": true,
    "status": "Active",
    "domains": 4,
    "version": "2016",
    "appraisals": 12,
    "dimensions": 16,
    "drafted_by": "Caleb Nguyen",
    "indicators": 0,
    "approved_at": "2026-02-14T09:40:00-06:00",
    "approved_by": "Imani Okoro",
    "fingerprint": "3e75b5fd62a26c6d0696ce3c87aedae39b85370efde4110fc15b4098042defbb",
    "effective_to": null,
    "effective_from": "2016-08-01"
   },
   {
    "id": "e1e00000-0000-0000-0000-0000000000f2",
    "gaps": [
     "This is a pilot framework. Record how TEA named the district a pilot system (19 TAC 150.1001(g)). The rules that would open it to every district are proposed, not adopted."
    ],
    "kind": "Teacher",
    "name": "Texas Teacher Evaluation and Support System 2 (pilot rubric)",
    "short": "T-TESS 2 pilot",
    "origin": "State library",
    "sample": true,
    "status": "Draft",
    "domains": 4,
    "version": "2026-27 pilot",
    "appraisals": 0,
    "dimensions": 11,
    "drafted_by": "Caleb Nguyen",
    "indicators": 37,
    "approved_at": null,
    "approved_by": null,
    "fingerprint": null,
    "effective_to": null,
    "effective_from": "2026-08-01"
   }
  ],
  "can_approve": true
 },
 "elevate_framework": {
  "id": "e1e00000-0000-0000-0000-0000000000f2",
  "gaps": [
   "This is a pilot framework. Record how TEA named the district a pilot system (19 TAC 150.1001(g)). The rules that would open it to every district are proposed, not adopted."
  ],
  "kind": "Teacher",
  "name": "Texas Teacher Evaluation and Support System 2 (pilot rubric)",
  "short": "T-TESS 2 pilot",
  "levels": [
   {
    "name": "Distinguished",
    "rank": 5
   },
   {
    "name": "Accomplished",
    "rank": 4
   },
   {
    "name": "Proficient",
    "rank": 3
   },
   {
    "name": "Developing",
    "rank": 2
   },
   {
    "name": "Improvement Needed",
    "rank": 1
   }
  ],
  "origin": "State library",
  "sample": true,
  "status": "Draft",
  "allowed": true,
  "library": {
   "url": "https://teachfortexas.org/Resource_Files/Evaluation_Process/T-TESS_2_Pilot_Rubric.pdf",
   "note": "A pilot. Eleven dimensions were found in the pilot rubric as read on December 9, 2026; other descriptions of T-TESS 2 count twelve, so pause and confirm against the rubric itself before approving. TEA says the rubric is still being refined. Only a district TEA named as a pilot system approves it (19 TAC 150.1001(g)); the rules that would open it to every district were proposed on December 4, 2026 and are not adopted.",
   "source": "T-TESS 2 Pilot Rubric",
   "status": "Pilot"
  },
  "version": "2026-27 pilot",
  "can_draft": true,
  "structure": [
   {
    "code": "D1",
    "name": "Instructional Preparation",
    "dimensions": [
     {
      "code": "D1.A",
      "name": "Lesson Design",
      "guiding": null,
      "indicators": [
       {
        "code": "D1.A.1",
        "name": "TEKS and ELPS Aligned Lessons"
       },
       {
        "code": "D1.A.2",
        "name": "Research Based Activities"
       },
       {
        "code": "D1.A.3",
        "name": "Connection to Prior Knowledge (Schema)"
       },
       {
        "code": "D1.A.4",
        "name": "Student Practice and Metacognition"
       },
       {
        "code": "D1.A.5",
        "name": "Curriculum Evaluation and Selection"
       }
      ],
      "descriptors": {},
      "applies_note": "The pilot rubric applies this dimension only to teachers not using State Board-approved high-quality instructional materials."
     },
     {
      "code": "D1.B",
      "name": "Instructional Internalization",
      "guiding": null,
      "indicators": [
       {
        "code": "D1.B.1",
        "name": "Lesson Internalization"
       },
       {
        "code": "D1.B.2",
        "name": "Scope and Sequence Pacing"
       },
       {
        "code": "D1.B.3",
        "name": "Adjustments while Maintaining Rigor"
       }
      ],
      "descriptors": {},
      "applies_note": null
     },
     {
      "code": "D1.C",
      "name": "Supporting All Learners",
      "guiding": null,
      "indicators": [
       {
        "code": "D1.C.1",
        "name": "Planned Differentiation"
       },
       {
        "code": "D1.C.2",
        "name": "Evidence Based Support"
       },
       {
        "code": "D1.C.3",
        "name": "Adjusting Instruction with Colleagues"
       }
      ],
      "descriptors": {},
      "applies_note": null
     }
    ]
   },
   {
    "code": "D2",
    "name": "Instructional Delivery",
    "dimensions": [
     {
      "code": "D2.A",
      "name": "Instructional Alignment",
      "guiding": null,
      "indicators": [
       {
        "code": "D2.A.1",
        "name": "Alignment to Objective"
       },
       {
        "code": "D2.A.2",
        "name": "Pacing and Structure"
       },
       {
        "code": "D2.A.3",
        "name": "Questions and Tasks"
       },
       {
        "code": "D2.A.4",
        "name": "Instructional and Individualized Supports"
       }
      ],
      "descriptors": {},
      "applies_note": null
     },
     {
      "code": "D2.B",
      "name": "Instructional Content",
      "guiding": null,
      "indicators": [
       {
        "code": "D2.B.1",
        "name": "Content Knowledge and Academic Language"
       },
       {
        "code": "D2.B.2",
        "name": "Prior Knowledge"
       },
       {
        "code": "D2.B.3",
        "name": "Clarity of Instruction"
       },
       {
        "code": "D2.B.4",
        "name": "Student Practice and Cognitive Work"
       }
      ],
      "descriptors": {},
      "applies_note": null
     },
     {
      "code": "D2.C",
      "name": "Monitoring and Responding to Student Learning",
      "guiding": null,
      "indicators": [
       {
        "code": "D2.C.1",
        "name": "Student Progress"
       },
       {
        "code": "D2.C.2",
        "name": "Checks for Understanding"
       },
       {
        "code": "D2.C.3",
        "name": "Monitoring and Responding"
       }
      ],
      "descriptors": {},
      "applies_note": null
     }
    ]
   },
   {
    "code": "D3",
    "name": "Learning Environment",
    "dimensions": [
     {
      "code": "D3.A",
      "name": "Efficient Routines",
      "guiding": null,
      "indicators": [
       {
        "code": "D3.A.1",
        "name": "Classroom Management"
       },
       {
        "code": "D3.A.2",
        "name": "Classroom Environment"
       },
       {
        "code": "D3.A.3",
        "name": "Routines and Maximizing Instructional Time"
       }
      ],
      "descriptors": {},
      "applies_note": null
     },
     {
      "code": "D3.B",
      "name": "Student Persistence",
      "guiding": null,
      "indicators": [
       {
        "code": "D3.B.1",
        "name": "Expectations for Behavior and Learning"
       },
       {
        "code": "D3.B.2",
        "name": "Student Engagement"
       }
      ],
      "descriptors": {},
      "applies_note": null
     }
    ]
   },
   {
    "code": "D4",
    "name": "Professional Practices and Responsibilities",
    "dimensions": [
     {
      "code": "D4.A",
      "name": "Professional Behavior",
      "guiding": null,
      "indicators": [
       {
        "code": "D4.A.1",
        "name": "Laws and Policies"
       },
       {
        "code": "D4.A.2",
        "name": "Safe, Ethical, and Legal Practices with Technology"
       },
       {
        "code": "D4.A.3",
        "name": "Accurate Records"
       },
       {
        "code": "D4.A.4",
        "name": "Campus and District Systems"
       },
       {
        "code": "D4.A.5",
        "name": "Instructional Collaboration"
       }
      ],
      "descriptors": {},
      "applies_note": null
     },
     {
      "code": "D4.B",
      "name": "Goal Setting, Self-Reflection, and Professional Development",
      "guiding": null,
      "indicators": [
       {
        "code": "D4.B.1",
        "name": "Professional Goal Setting"
       },
       {
        "code": "D4.B.2",
        "name": "Professional Development"
       },
       {
        "code": "D4.B.3",
        "name": "Professional Learning Collaboration"
       }
      ],
      "descriptors": {},
      "applies_note": null
     },
     {
      "code": "D4.C",
      "name": "Communication and Partnership",
      "guiding": null,
      "indicators": [
       {
        "code": "D4.C.1",
        "name": "Instructional Engagement"
       },
       {
        "code": "D4.C.2",
        "name": "Campus Engagement"
       }
      ],
      "descriptors": {},
      "applies_note": null
     }
    ]
   }
  ],
  "appraisals": 0,
  "drafted_by": "Caleb Nguyen",
  "governance": {
   "board_action": "Not yet taken to the board (demo)",
   "policy_reference": "DNA(LOCAL) (demo)"
  },
  "approved_at": null,
  "approved_by": null,
  "can_approve": true,
  "fingerprint": null,
  "effective_to": null,
  "board_document": null,
  "effective_from": "2026-08-01"
 },
 "elevate_office": {
  "today": "2026-12-11",
  "cycles": [
   {
    "id": "e1e00000-0000-0000-0000-0000000000c2",
    "ends": "2027-06-15",
    "name": "2026-27",
    "closed": 0,
    "starts": "2026-08-01",
    "status": "Open",
    "appraisals": 11
   },
   {
    "id": "e1e00000-0000-0000-0000-0000000000c1",
    "ends": "2026-06-15",
    "name": "2025-26",
    "closed": 1,
    "starts": "2025-08-01",
    "status": "Closed",
    "appraisals": 1
   }
  ],
  "people": [
   {
    "id": "d1000000-0000-0000-0000-000000000014",
    "name": "Aaron Fisher (synthetic)",
    "title": "Teacher, Chemistry",
    "campus": "Founders High"
   },
   {
    "id": "d2000000-0000-0000-0000-000000000018",
    "name": "Ana Delgado (synthetic)",
    "title": "Substitute",
    "campus": null
   },
   {
    "id": "db000000-0000-0000-0000-000000000001",
    "name": "Avery Brooks",
    "title": "Director of Payroll",
    "campus": null
   },
   {
    "id": "de000000-0000-0000-0000-000000000001",
    "name": "Avery Nolan",
    "title": "Energy Manager",
    "campus": null
   },
   {
    "id": "d2000000-0000-0000-0000-000000000015",
    "name": "Ben Alvarez (synthetic)",
    "title": "Substitute",
    "campus": null
   },
   {
    "id": "d2000000-0000-0000-0000-000000000005",
    "name": "Bettye Morales (synthetic)",
    "title": "Cafeteria Worker, Riverbend Elementary",
    "campus": null
   },
   {
    "id": "e1e00000-0000-0000-0000-000000000002",
    "name": "Caleb Nguyen",
    "title": "Appraisal Specialist",
    "campus": null
   },
   {
    "id": "d2000000-0000-0000-0000-000000000016",
    "name": "Carla Reyes (synthetic)",
    "title": "Substitute",
    "campus": null
   },
   {
    "id": "d2000000-0000-0000-0000-000000000001",
    "name": "Carmen Ruiz (synthetic)",
    "title": "Assistant Principal, Riverbend Elementary",
    "campus": "Riverbend Elementary"
   },
   {
    "id": "d2000000-0000-0000-0000-000000000002",
    "name": "Dana Whitfield (synthetic)",
    "title": "Counselor, Riverbend Elementary",
    "campus": "Riverbend Elementary"
   },
   {
    "id": "d1000000-0000-0000-0000-000000000013",
    "name": "David Chen (synthetic)",
    "title": "Teacher, U.S. History",
    "campus": "Founders High"
   },
   {
    "id": "d0000000-0000-0000-0000-00000000000a",
    "name": "Demo AP Clerk",
    "title": "AP Clerk",
    "campus": null
   },
   {
    "id": "d0000000-0000-0000-0000-000000000004",
    "name": "Demo AP Manager",
    "title": "Accounts Payable Manager",
    "campus": null
   },
   {
    "id": "d0000000-0000-0000-0000-00000000000b",
    "name": "Demo Buyer",
    "title": "Buyer",
    "campus": null
   },
   {
    "id": "d0000000-0000-0000-0000-000000000008",
    "name": "Demo Construction Director",
    "title": "Director of Construction",
    "campus": null
   },
   {
    "id": "d0000000-0000-0000-0000-000000000041",
    "name": "Demo Director of Student Services",
    "title": "Director of Student Services",
    "campus": null
   },
   {
    "id": "d0000000-0000-0000-0000-000000000040",
    "name": "Demo District Counsel",
    "title": "General Counsel",
    "campus": null
   },
   {
    "id": "d0000000-0000-0000-0000-000000000016",
    "name": "Demo Field Technician",
    "title": "Field Technician",
    "campus": null
   },
   {
    "id": "d0000000-0000-0000-0000-000000000002",
    "name": "Demo Finance Chief",
    "title": "Chief Financial Officer",
    "campus": null
   },
   {
    "id": "d0000000-0000-0000-0000-00000000000e",
    "name": "Demo HR Chief",
    "title": "Chief Human Resources Officer",
    "campus": null
   },
   {
    "id": "d0000000-0000-0000-0000-000000000011",
    "name": "Demo HR Clerk",
    "title": "HR Clerk",
    "campus": null
   },
   {
    "id": "d0000000-0000-0000-0000-00000000000f",
    "name": "Demo HR Director",
    "title": "Director of Human Resources",
    "campus": null
   },
   {
    "id": "d0000000-0000-0000-0000-000000000010",
    "name": "Demo HR Specialist",
    "title": "HR Specialist",
    "campus": null
   },
   {
    "id": "d0000000-0000-0000-0000-000000000009",
    "name": "Demo HVAC Technician",
    "title": "HVAC Technician",
    "campus": null
   },
   {
    "id": "d0000000-0000-0000-0000-000000000018",
    "name": "Demo Help Desk Clerk",
    "title": "Help Desk Clerk",
    "campus": null
   },
   {
    "id": "d0000000-0000-0000-0000-000000000014",
    "name": "Demo IT Director",
    "title": "Director of Technology",
    "campus": null
   },
   {
    "id": "d0000000-0000-0000-0000-000000000017",
    "name": "Demo IT Purchaser",
    "title": "Technology Purchasing Specialist",
    "campus": null
   },
   {
    "id": "d0000000-0000-0000-0000-000000000013",
    "name": "Demo Instructional Aide",
    "title": "Instructional Aide",
    "campus": "Riverbend Elementary"
   },
   {
    "id": "d0000000-0000-0000-0000-000000000006",
    "name": "Demo Maintenance Director",
    "title": "Director of Maintenance",
    "campus": null
   },
   {
    "id": "d0000000-0000-0000-0000-000000000015",
    "name": "Demo Network Administrator",
    "title": "Network Administrator",
    "campus": null
   },
   {
    "id": "d0000000-0000-0000-0000-000000000003",
    "name": "Demo Operations Chief",
    "title": "Chief Operations Officer",
    "campus": null
   },
   {
    "id": "d0000000-0000-0000-0000-00000000000d",
    "name": "Demo Project Manager",
    "title": "Project Manager",
    "campus": null
   },
   {
    "id": "d0000000-0000-0000-0000-000000000005",
    "name": "Demo Purchasing Manager",
    "title": "Purchasing Manager",
    "campus": null
   },
   {
    "id": "d0000000-0000-0000-0000-00000000000c",
    "name": "Demo Rentals Coordinator",
    "title": "Rentals Coordinator",
    "campus": null
   },
   {
    "id": "d0000000-0000-0000-0000-000000000007",
    "name": "Demo Rentals Director",
    "title": "Director of Facility Rentals",
    "campus": null
   },
   {
    "id": "d0000000-0000-0000-0000-000000000012",
    "name": "Demo Teacher",
    "title": "Teacher, Grade 3",
    "campus": "Riverbend Elementary"
   },
   {
    "id": "d0000000-0000-0000-0000-000000000019",
    "name": "Demo Technology Chief",
    "title": "Chief Technology Officer",
    "campus": null
   },
   {
    "id": "d9000000-0000-0000-0000-000000000002",
    "name": "Devon Abara",
    "title": "Board Services Specialist",
    "campus": null
   },
   {
    "id": "d2000000-0000-0000-0000-000000000030",
    "name": "Dr. Alicia Grant (synthetic)",
    "title": "Chief Academic Officer",
    "campus": null
   },
   {
    "id": "d1000000-0000-0000-0000-000000000011",
    "name": "Elena Vasquez (synthetic)",
    "title": "Teacher, Math 8",
    "campus": "Lakeview Middle"
   },
   {
    "id": "d2000000-0000-0000-0000-000000000019",
    "name": "Gary Stone (synthetic)",
    "title": "Substitute",
    "campus": null
   },
   {
    "id": "d2000000-0000-0000-0000-000000000003",
    "name": "Gloria Pham (synthetic)",
    "title": "Administrative Assistant, Riverbend Elementary",
    "campus": "Riverbend Elementary"
   },
   {
    "id": "d1000000-0000-0000-0000-000000000007",
    "name": "Grace Kim (synthetic)",
    "title": "Teacher, Math 7",
    "campus": "Lakeview Middle"
   },
   {
    "id": "d1000000-0000-0000-0000-000000000012",
    "name": "Hannah Lee (synthetic)",
    "title": "Teacher, Biology",
    "campus": "Founders High"
   },
   {
    "id": "e1e00000-0000-0000-0000-000000000003",
    "name": "Hollis Grant",
    "title": "Instructional Coach",
    "campus": null
   },
   {
    "id": "e1e00000-0000-0000-0000-000000000001",
    "name": "Imani Okoro",
    "title": "Director of Educator Effectiveness",
    "campus": null
   },
   {
    "id": "d7000000-0000-0000-0000-000000000002",
    "name": "Isaac Mbeki",
    "title": "Records Specialist",
    "campus": null
   },
   {
    "id": "da000000-0000-0000-0000-000000000002",
    "name": "Jamie Park",
    "title": "Communications Specialist",
    "campus": null
   }
  ],
  "allowed": true,
  "appraisals": [
   {
    "id": "59f084a6-b1b3-4487-9d51-6565ae8194f6",
    "role": "Teacher",
    "cycle": "2026-27",
    "campus": "Founders High",
    "sample": true,
    "status": "Assigned",
    "employee": "Aaron Fisher (synthetic)",
    "appraiser": "Renee Castillo (synthetic)",
    "framework": "T-TESS, version 2016"
   },
   {
    "id": "3e60da59-5498-4507-a55f-bd1b66fc88e2",
    "role": "Teacher",
    "cycle": "2026-27",
    "campus": "Founders High",
    "sample": true,
    "status": "Assigned",
    "employee": "David Chen (synthetic)",
    "appraiser": "Renee Castillo (synthetic)",
    "framework": "T-TESS, version 2016"
   },
   {
    "id": "16c3ff45-f89b-4b5f-84d1-f1b805bc7300",
    "role": "Teacher",
    "cycle": "2026-27",
    "campus": "Founders High",
    "sample": true,
    "status": "Assigned",
    "employee": "Hannah Lee (synthetic)",
    "appraiser": "Renee Castillo (synthetic)",
    "framework": "T-TESS, version 2016"
   },
   {
    "id": "cf9241a1-e24f-4aeb-9c3a-0e170e398af4",
    "role": "Teacher",
    "cycle": "2026-27",
    "campus": "Lakeview Middle",
    "sample": true,
    "status": "Assigned",
    "employee": "Grace Kim (synthetic)",
    "appraiser": "Marcus Webb (synthetic)",
    "framework": "T-TESS, version 2016"
   },
   {
    "id": "0eef529f-3837-4f90-8121-9bb560e92919",
    "role": "Teacher",
    "cycle": "2026-27",
    "campus": "Lakeview Middle",
    "sample": true,
    "status": "Assigned",
    "employee": "Omar Haddad (synthetic)",
    "appraiser": "Marcus Webb (synthetic)",
    "framework": "T-TESS, version 2016"
   },
   {
    "id": "d3152bc4-341c-4434-af70-1367eba08705",
    "role": "Teacher",
    "cycle": "2026-27",
    "campus": "Lakeview Middle",
    "sample": true,
    "status": "Assigned",
    "employee": "Priya Nair (synthetic)",
    "appraiser": "Marcus Webb (synthetic)",
    "framework": "T-TESS, version 2016"
   },
   {
    "id": "68d867cd-425d-469b-bdd9-594c3cd1f292",
    "role": "Teacher",
    "cycle": "2026-27",
    "campus": "Lakeview Middle",
    "sample": true,
    "status": "Assigned",
    "employee": "Tyrell Brooks (synthetic)",
    "appraiser": "Marcus Webb (synthetic)",
    "framework": "T-TESS, version 2016"
   },
   {
    "id": "e1e00000-0000-0000-0000-0000000000e1",
    "role": "Teacher",
    "cycle": "2026-27",
    "campus": "Riverbend Elementary",
    "sample": true,
    "status": "In progress",
    "employee": "Demo Teacher",
    "appraiser": "Maya Ellison (synthetic)",
    "framework": "T-TESS, version 2016"
   },
   {
    "id": "f072f102-3d04-42d3-84db-73c7a94a90d2",
    "role": "Teacher",
    "cycle": "2026-27",
    "campus": "Riverbend Elementary",
    "sample": true,
    "status": "Assigned",
    "employee": "Jordan Patel (synthetic)",
    "appraiser": "Maya Ellison (synthetic)",
    "framework": "T-TESS, version 2016"
   },
   {
    "id": "7bc2dd7f-4ab1-4c3c-918e-ad5d92584fe1",
    "role": "Teacher",
    "cycle": "2026-27",
    "campus": "Riverbend Elementary",
    "sample": true,
    "status": "In progress",
    "employee": "Lena Ortiz (synthetic)",
    "appraiser": "Carmen Ruiz (synthetic)",
    "framework": "T-TESS, version 2016"
   },
   {
    "id": "e9c127b5-eaac-4d12-8650-57d5234b79e8",
    "role": "Teacher",
    "cycle": "2026-27",
    "campus": "Riverbend Elementary",
    "sample": true,
    "status": "Assigned",
    "employee": "Sam Rivera (synthetic)",
    "appraiser": "Carmen Ruiz (synthetic)",
    "framework": "T-TESS, version 2016"
   },
   {
    "id": "e1e00000-0000-0000-0000-0000000000e0",
    "role": "Teacher",
    "cycle": "2025-26",
    "campus": "Riverbend Elementary",
    "sample": true,
    "status": "Closed",
    "employee": "Demo Teacher",
    "appraiser": "Maya Ellison (synthetic)",
    "framework": "T-TESS, version 2016"
   }
  ],
  "appraisers": [
   {
    "id": "1fc6c877-f3c8-42f6-9ec8-277236bea529",
    "person": "Carmen Ruiz (synthetic)",
    "current": true,
    "assigned": 2,
    "framework": "T-TESS",
    "credential": "T-TESS appraiser certificate (demo)",
    "expires_on": null,
    "certified_on": "2025-10-17"
   },
   {
    "id": "367046f6-8b05-4c19-8bd3-f4fefaa3ccbd",
    "person": "Marcus Webb (synthetic)",
    "current": true,
    "assigned": 4,
    "framework": "T-TESS",
    "credential": "T-TESS appraiser certificate (demo)",
    "expires_on": null,
    "certified_on": "2025-01-10"
   },
   {
    "id": "7db0b1cb-aaed-4e1f-b1c6-1491e0979513",
    "person": "Maya Ellison (synthetic)",
    "current": true,
    "assigned": 2,
    "framework": "T-TESS",
    "credential": "T-TESS appraiser certificate (demo)",
    "expires_on": null,
    "certified_on": "2025-01-10"
   },
   {
    "id": "70b9785f-41fd-4029-983e-f42f753210db",
    "person": "Renee Castillo (synthetic)",
    "current": true,
    "assigned": 3,
    "framework": "T-TESS",
    "credential": "T-TESS appraiser certificate (demo)",
    "expires_on": null,
    "certified_on": "2025-01-10"
   }
  ],
  "can_manage": true,
  "frameworks": [
   {
    "id": "e1e00000-0000-0000-0000-0000000000f1",
    "label": "T-TESS, version 2016",
    "short": "T-TESS",
    "status": "Active"
   },
   {
    "id": "e1e00000-0000-0000-0000-0000000000f2",
    "label": "T-TESS 2 pilot, version 2026-27 pilot",
    "short": "T-TESS 2 pilot",
    "status": "Draft"
   }
  ],
  "require_authorization": true
 },
 "elevate_rules": {
  "says": "This list says where each rule comes from and whether it is in effect. A proposed rule requires nothing. Where a source was not read, the system counts nothing from it and says \"Pause and confirm\". It is not legal advice.",
  "rules": [
   {
    "key": "tx.apr.choice",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
    "kind": "duty",
    "note": "A framework is approved in Elevate only with the district's governance record. The counts below are applied only to appraisals under T-TESS.",
    "says": "A district appraises teachers with the commissioner's recommended system, T-TESS, or with a local system. The superintendent may select T-TESS with the board's approval. A local system follows Education Code 21.352 and 19 TAC 150.1007. Sections 150.1002 to 150.1006 apply only to T-TESS.",
    "title": "A district chooses T-TESS or a local system",
    "params": {},
    "applies": "teachers",
    "counted": false,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-101",
    "citation": "19 TAC §150.1001(a)-(c), (e)",
    "in_force_since": "2026-10-04"
   },
   {
    "key": "tx.apr.discipline",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
    "kind": "duty",
    "note": "",
    "says": "Implementing discipline management procedures means the teacher's practices that produce student engagement and set the learning environment.",
    "title": "What discipline management means",
    "params": {},
    "applies": "teachers",
    "counted": false,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-102",
    "citation": "19 TAC §150.1001(f)(1)",
    "in_force_since": "2026-10-04"
   },
   {
    "key": "tx.apr.student_performance",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
    "kind": "duty",
    "note": "Student growth measures are district-chosen, each with its method and source written down (Elevate, phase 6).",
    "says": "The performance of a teacher's students is how each of the teacher's students progresses academically in response to the teacher's practice, measured at the teacher level by one or more student growth measures.",
    "title": "What the performance of a teacher's students means",
    "params": {},
    "applies": "teachers",
    "counted": false,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-103",
    "citation": "19 TAC §150.1001(f)(2)",
    "in_force_since": "2026-10-04"
   },
   {
    "key": "tx.apr.pilot",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
    "kind": "duty",
    "note": "A pilot framework is approved only with the district's record of being named a pilot system. Elevate counts none of T-TESS's dates for a pilot appraisal: the pilot's own requirements are TEA's.",
    "says": "The commissioner may invite districts and charter schools to pilot the development or revision of T-TESS and may set other requirements or timelines for 150.1002, 150.1003 and 150.1005. A pilot participant that follows the approved requirements is in compliance.",
    "title": "Pilot systems",
    "params": {},
    "applies": "T-TESS",
    "counted": false,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-104",
    "citation": "19 TAC §150.1001(g)",
    "in_force_since": "2026-10-04"
   },
   {
    "key": "tx.apr.dimensions",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
    "kind": "duty",
    "note": "The T-TESS library entry holds the sixteen dimensions of Domain I. Alternate Domain I is not in the library yet.",
    "says": "Teachers are rated on sixteen dimensions in four domains, using five levels: distinguished, accomplished, proficient, developing and improvement needed. From 2024-25 a teacher may be appraised under Domain I or Alternate Domain I (lesson internalization), depending on whether their work is lesson planning or lesson internalization.",
    "title": "Sixteen dimensions, five levels",
    "params": {},
    "applies": "T-TESS",
    "counted": false,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-105",
    "citation": "19 TAC §150.1002(a), (c), (e)",
    "in_force_since": "2024-02-06"
   },
   {
    "key": "tx.apr.all_data",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
    "kind": "duty",
    "note": "A rating rests on evidence filed under that dimension that the employee can see.",
    "says": "Each dimension's rating considers all appraisal data: conferences, observations, the goal-setting and professional development plan, and other documented sources.",
    "title": "A rating considers all the year's data",
    "params": {},
    "applies": "T-TESS",
    "counted": false,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-106",
    "citation": "19 TAC §150.1002(b)",
    "in_force_since": "2024-02-06"
   },
   {
    "key": "tx.apr.student_performance_rating",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
    "kind": "duty",
    "note": "The appraiser rates student performance with a written reason. The growth results are shown beside it; nothing calculates the rating.",
    "says": "From 2017-18 each appraisal includes the performance of the teacher's students, rated in five paired categories from distinguished (well above expectations) to improvement needed (well below expectations).",
    "title": "Student performance is rated",
    "params": {},
    "applies": "T-TESS",
    "counted": false,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-107",
    "citation": "19 TAC §150.1002(d), (g)",
    "in_force_since": "2024-02-06"
   },
   {
    "key": "tx.apr.overall_score",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
    "kind": "duty",
    "note": "Elevate calculates no overall score, so nothing is weighted. A district that calculates one does so outside Elevate and owns the weighting.",
    "says": "If a district calculates a single overall summative score, student performance must count for at least 20 percent of it.",
    "title": "If an overall score is calculated",
    "params": {
     "percent": 20
    },
    "applies": "T-TESS",
    "counted": false,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-108",
    "citation": "19 TAC §150.1002(f)",
    "in_force_since": "2024-02-06"
   },
   {
    "key": "tx.apr.annual",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
    "kind": "duty",
    "note": "",
    "says": "Each teacher is appraised every school year, except under the less-frequent option. Where possible an appraisal reflects the teacher's certified fields and assignments.",
    "title": "Appraised every year",
    "params": {},
    "applies": "teachers",
    "counted": false,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-109",
    "citation": "19 TAC §150.1003(a); Educ. Code §21.352(c)",
    "in_force_since": "2016-07-01"
   },
   {
    "key": "tx.apr.gspd_new",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
    "kind": "date",
    "note": "Counted six weeks from the orientation date recorded in Elevate.",
    "says": "A teacher in their first year of T-TESS or new to the district submits an appraiser-approved goal-setting and professional development plan within the first six weeks after completing T-TESS orientation, after a plan conference.",
    "title": "Goal-setting plan: new to T-TESS or to the district",
    "params": {
     "from": "orientation",
     "unit": "week",
     "count": 6
    },
    "applies": "T-TESS",
    "counted": true,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-110",
    "citation": "19 TAC §150.1003(b)(1)(A), (b)(2)",
    "in_force_since": "2016-07-01"
   },
   {
    "key": "tx.apr.gspd",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
    "kind": "date",
    "note": "Counted six weeks from the first day of instruction in the cycle's calendar. In Elevate the plan is the appraisal's goals and the educator's growth plan.",
    "says": "For other teachers the plan is first drafted at the prior year's end-of-year conference, revised as needed and submitted within the first six weeks of instruction. The teacher keeps it during the year, shares it with the appraiser before the end-of-year conference, and it is used to rate the goal-setting and professional development dimensions.",
    "title": "Goal-setting plan: everyone else",
    "params": {
     "from": "first day of instruction",
     "unit": "week",
     "count": 6
    },
    "applies": "T-TESS",
    "counted": true,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-111",
    "citation": "19 TAC §150.1003(b)(1)(B)-(E)",
    "in_force_since": "2016-07-01"
   },
   {
    "key": "tx.apr.preconference",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
    "kind": "duty",
    "note": "",
    "says": "After a teacher's first T-TESS year in the district, an observation preconference is held before announced observations.",
    "title": "Preconference before an announced observation",
    "params": {},
    "applies": "T-TESS",
    "counted": false,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-112",
    "citation": "19 TAC §150.1003(b)(3)",
    "in_force_since": "2016-07-01"
   },
   {
    "key": "tx.apr.observation",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
    "kind": "check",
    "note": "The summative of a full T-TESS appraisal is not shared until a formal observation of 45 minutes, or segments totaling 45 minutes with the recorded consent, is shared.",
    "says": "A full appraisal includes at least one observation of at least 45 minutes. With the written mutual consent of teacher and appraiser it may be made of shorter segments that total at least 45 minutes.",
    "title": "At least one observation of 45 minutes",
    "params": {
     "minutes": 45
    },
    "applies": "T-TESS",
    "counted": true,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-113",
    "citation": "19 TAC §150.1003(b)(4), (g)",
    "in_force_since": "2016-07-01"
   },
   {
    "key": "tx.apr.walkthrough",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
    "kind": "date",
    "note": "Counted from the visit when an appraisal visit or a marked coaching visit is shared late. The rules count working days and do not define the term. Elevate counts the weekdays of the district's own appraisal calendar, less the non-working days the district enters for the cycle. Pause and confirm the district's reading with its counsel.",
    "says": "Further walk-throughs and observations are at the certified appraiser's discretion and need no post-conference. If one will affect the summative ratings, a written summary is shared with the teacher within 10 working days.",
    "title": "Walk-throughs that will affect the summative",
    "params": {
     "from": "the visit",
     "unit": "working_day",
     "count": 10
    },
    "applies": "T-TESS",
    "counted": true,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-114",
    "citation": "19 TAC §150.1003(b)(4); Educ. Code §21.352(c-1)",
    "in_force_since": "2016-07-01"
   },
   {
    "key": "tx.apr.post_conference",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
    "kind": "date",
    "note": "Counted from each formal observation. The rules count working days and do not define the term. Elevate counts the weekdays of the district's own appraisal calendar, less the non-working days the district enters for the cycle. Pause and confirm the district's reading with its counsel.",
    "says": "An observation post-conference is held within 10 working days after the observation. It is diagnostic and prescriptive, and a written rating for each observed dimension is given only after areas for reinforcement and refinement are discussed.",
    "title": "Post-conference within 10 working days",
    "params": {
     "from": "the observation",
     "unit": "working_day",
     "count": 10
    },
    "applies": "T-TESS",
    "counted": true,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-115",
    "citation": "19 TAC §150.1003(b)(5)",
    "in_force_since": "2016-07-01"
   },
   {
    "key": "tx.apr.cumulative",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
    "kind": "date",
    "note": "Counted from when the appraiser recorded the evidence. The rules count working days and do not define the term. Elevate counts the weekdays of the district's own appraisal calendar, less the non-working days the district enters for the cycle. Pause and confirm the district's reading with its counsel.",
    "says": "The appraiser may document job-related performance beyond formal observations. Information from a third party is verified and documented by the appraiser. Documentation that will influence the summative is shared in writing within 10 working days of the appraiser learning of it; if the appraiser is not the principal, the principal is told in writing.",
    "title": "Other documentation shared within 10 working days",
    "params": {
     "from": "the documentation",
     "unit": "working_day",
     "count": 10
    },
    "applies": "T-TESS",
    "counted": true,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-116",
    "citation": "19 TAC §150.1003(b)(6), (f)",
    "in_force_since": "2016-07-01"
   },
   {
    "key": "tx.apr.eoy_conference",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
    "kind": "date",
    "note": "Counted back from the last day of instruction in the cycle's calendar. The rules count working days and do not define the term. Elevate counts the weekdays of the district's own appraisal calendar, less the non-working days the district enters for the cycle. Pause and confirm the district's reading with its counsel.",
    "says": "The end-of-year conference reviews the year's appraisal data, the evidence for Domain IV, student performance when available, and next year's goals and professional development. It is held no later than 15 working days before the last day of instruction. If the appraiser is not a campus administrator, a principal, assistant principal or designated campus administrator attends.",
    "title": "End-of-year conference",
    "params": {
     "from": "before the last day of instruction",
     "unit": "working_day",
     "count": 15
    },
    "applies": "T-TESS",
    "counted": true,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-117",
    "citation": "19 TAC §150.1003(b)(7), (i), (j)",
    "in_force_since": "2016-07-01"
   },
   {
    "key": "tx.apr.summative",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
    "kind": "date",
    "note": "Counted from the end-of-year conference and back from the last day of instruction; the earlier date governs. The rules count working days and do not define the term. Elevate counts the weekdays of the district's own appraisal calendar, less the non-working days the district enters for the cycle. Pause and confirm the district's reading with its counsel.",
    "says": "The written summative report is given within 10 working days after the end-of-year conference, and no later than 15 working days before the last day of instruction, and placed in the personnel file by the end of the appraisal period.",
    "title": "Written summative within 10 working days",
    "params": {
     "from": "the end-of-year conference",
     "unit": "working_day",
     "count": 10,
     "latest": 15
    },
    "applies": "T-TESS",
    "counted": true,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-118",
    "citation": "19 TAC §150.1003(b)(8), (h), (i)",
    "in_force_since": "2016-07-01"
   },
   {
    "key": "tx.apr.calendar",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
    "kind": "date",
    "note": "The office records each cycle's calendar and the day it was given to teachers. Counted three weeks from the first day of instruction.",
    "says": "The district sets an appraisal calendar and gives it to teachers within three weeks of the first day of instruction. The appraisal period covers all contract days, and observations happen on required instructional days. The calendar excludes observations for two weeks after T-TESS orientation in years orientation is required, and ends the end-of-year conference period no later than 15 working days before the last day of instruction.",
    "title": "The appraisal calendar",
    "params": {
     "from": "first day of instruction",
     "unit": "week",
     "count": 3
    },
    "applies": "T-TESS",
    "counted": true,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-119",
    "citation": "19 TAC §150.1003(d)",
    "in_force_since": "2016-07-01"
   },
   {
    "key": "tx.apr.no_observation_after_orientation",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
    "kind": "gate",
    "note": "Elevate refuses a formal observation of a teacher who needs orientation this year until it is recorded and two weeks have passed.",
    "says": "In a year orientation is required, no observation takes place for two weeks after the teacher's T-TESS orientation, and the orientation is at least two weeks before the first observation.",
    "title": "No observation for two weeks after orientation",
    "params": {
     "from": "orientation",
     "unit": "calendar_day",
     "count": 14
    },
    "applies": "T-TESS",
    "counted": true,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-120",
    "citation": "19 TAC §150.1003(d)(1); §150.1006(a)",
    "in_force_since": "2016-07-01"
   },
   {
    "key": "tx.apr.after_eoy",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
    "kind": "duty",
    "note": "A rating changed after the summative is shared is kept beside the old one, and the summative is shared again.",
    "says": "Documentation gathered after the end-of-year conference but before the contract term ends may be considered. If it changes any dimension, another summative report tells the teacher of the change.",
    "title": "Documentation after the end-of-year conference",
    "params": {},
    "applies": "T-TESS",
    "counted": false,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-121",
    "citation": "19 TAC §150.1003(k)",
    "in_force_since": "2016-07-01"
   },
   {
    "key": "tx.apr.less_frequent",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
    "kind": "check",
    "note": "Elevate checks the prior appraisal against these conditions before a less-frequent year is recorded. Whether to offer the option is the district's setting.",
    "says": "A teacher may be appraised less often than every year if the teacher agrees in writing and the most recent full appraisal rated at least nine of the sixteen dimensions proficient or higher with no dimension or student performance rated improvement needed. Such a teacher has a full appraisal at least once every five school years, and in other years takes part in the goal-setting plan, student performance measurement and a modified end-of-year conference. District policy decides whether the option is offered and how.",
    "title": "Appraised less often than every year",
    "params": {
     "of": 16,
     "years": 5,
     "dimensions_proficient": 9
    },
    "applies": "T-TESS",
    "counted": true,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-122",
    "citation": "19 TAC §150.1003(l); Educ. Code §21.352(c)",
    "in_force_since": "2016-07-01"
   },
   {
    "key": "tx.apr.response",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
    "kind": "date",
    "note": "The window is shown to the teacher. A response written after it is kept and marked as late; the district decides what follows. The rules count working days and do not define the term. Elevate counts the weekdays of the district's own appraisal calendar, less the non-working days the district enters for the cycle. Pause and confirm the district's reading with its counsel.",
    "says": "A teacher may submit a written response or rebuttal within 10 working days after receiving an observation summary, the summative report or other written documentation: for Domains I, II and III after the observation summary, for Domain IV and student performance after the summative. There is none on summative ratings for Domains I to III that rest entirely on earlier documentation the teacher already could answer.",
    "title": "Written response within 10 working days",
    "params": {
     "from": "receipt of the written document",
     "unit": "working_day",
     "count": 10
    },
    "applies": "T-TESS",
    "counted": true,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-123",
    "citation": "19 TAC §150.1004(a), (b)",
    "in_force_since": "2024-02-06"
   },
   {
    "key": "tx.apr.second_appraisal",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
    "kind": "date",
    "note": "Elevate records the request and its date, the second appraiser the office assigns (never the first), and the result. The rules count working days and do not define the term. Elevate counts the weekdays of the district's own appraisal calendar, less the non-working days the district enters for the cycle. Pause and confirm the district's reading with its counsel.",
    "says": "A teacher may ask, within 10 working days, for a second appraisal by another certified appraiser after a disputed observation summary (Domains I to III) or summative (Domain IV and student performance). The second appraiser observes as needed or reviews the goal-setting plan, and may use cumulative data for other dimensions. Each district adopts written procedures for choosing second appraisers and gives them to each teacher when hired.",
    "title": "Second appraisal within 10 working days",
    "params": {
     "from": "receipt of the summary or summative",
     "unit": "working_day",
     "count": 10
    },
    "applies": "T-TESS",
    "counted": true,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-124",
    "citation": "19 TAC §150.1004(c)-(g); Educ. Code §21.352(c)",
    "in_force_since": "2024-02-06"
   },
   {
    "key": "tx.apr.appraiser",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
    "kind": "gate",
    "note": "An appraiser is assigned only with a current authorization on file, where the district's setting asks for one.",
    "says": "There is at least one certified appraiser. An appraiser completes state-approved T-TESS appraiser training, passes the certification exam and holds ILT, ILD or AEL certification, with periodic recertification. A campus administrator, or a non-administrator who has completed the training, may appraise; a classroom teacher appraises only at their own campus and only as a department or grade-level chair whose job includes observation.",
    "title": "Who may appraise under T-TESS",
    "params": {},
    "applies": "T-TESS",
    "counted": false,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-125",
    "citation": "19 TAC §150.1005; Educ. Code §21.351(c)",
    "in_force_since": "2016-07-01"
   },
   {
    "key": "tx.apr.orientation",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
    "kind": "date",
    "note": "Elevate flags a teacher with no earlier T-TESS appraisal in the district as needing orientation; the office records it. Counted three weeks from the first day of school.",
    "says": "A teacher who is new to the district, has never been appraised under T-TESS or is subject to a change in district appraisal policy receives a T-TESS orientation no later than the last day of the first three weeks of school and at least two weeks before the first observation. In a district's first T-TESS year it is face to face.",
    "title": "Orientation within three weeks",
    "params": {
     "from": "first day of school",
     "unit": "week",
     "count": 3
    },
    "applies": "T-TESS",
    "counted": true,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-126",
    "citation": "19 TAC §150.1006",
    "in_force_since": "2016-07-01"
   },
   {
    "key": "tx.apr.local_teacher",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
    "kind": "duty",
    "note": "A local framework is approved in Elevate only with the committees, the criteria statement and the board's document recorded.",
    "says": "A district not using T-TESS develops its own system through the district-level planning and decision-making committee, which consults each campus committee. The process includes at least one appraisal a year (or as 21.352(c) allows), a diagnostic and prescriptive conference, and criteria based on observable, job-related behavior including discipline management and student performance. The superintendent recommends and the board accepts or rejects it, with comments, but may not modify it. A campus may develop its own through its committee.",
    "title": "A local teacher appraisal system",
    "params": {},
    "applies": "teachers",
    "counted": false,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-127",
    "citation": "19 TAC §150.1007; Educ. Code §21.352(a), (b)",
    "in_force_since": "2016-07-01"
   },
   {
    "key": "tx.apr.esc_notice",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
    "kind": "duty",
    "note": "Recorded in a local framework's governance record.",
    "says": "A district using an alternative to T-TESS notifies its regional education service center's executive director in writing, describing the system, by the first day of instruction of the year it is used.",
    "title": "Notice to the service center of a local system",
    "params": {},
    "applies": "teachers",
    "counted": false,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-128",
    "citation": "19 TAC §150.1008(a)",
    "in_force_since": "2016-07-01"
   },
   {
    "key": "tx.apr.esc_summary",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
    "kind": "duty",
    "note": "The manner the commissioner prescribes was not read. Elevate prepares a count of ratings by level for each campus for a person to check; pause and confirm the format before submitting.",
    "says": "Each district submits a summary of campus-level evaluation scores each year to its service center, in the manner the commissioner prescribes.",
    "title": "Summary of campus-level scores to the service center",
    "params": {},
    "applies": "teachers and principals",
    "counted": false,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-129",
    "citation": "19 TAC §150.1008(b); §150.1027(b)",
    "in_force_since": "2016-07-01"
   },
   {
    "key": "tx.apr.no_deficiency_from_referrals",
    "url": "https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm#21.352",
    "kind": "advice",
    "note": "Shown beside the classroom management and student behavior dimensions when the appraiser rates them.",
    "says": "A teacher may not be assigned an area of deficiency solely because of disciplinary referrals the teacher made or student-conduct documentation the teacher submitted. A deficiency in classroom management may still rest on documented evidence from observation or a substantiated report.",
    "title": "No deficiency only for making disciplinary referrals",
    "params": {},
    "applies": "teachers",
    "counted": false,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-130",
    "citation": "Educ. Code §21.351(a-1); §21.352(a-1)",
    "in_force_since": "2019-06-12"
   },
   {
    "key": "tx.apr.conference",
    "url": "https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm#21.351",
    "kind": "duty",
    "note": "One rating per dimension, each with its reason; no overall score.",
    "says": "Appraisal is detailed by category with a separate rating for each, and guarantees a conference between teacher and appraiser that is diagnostic and prescriptive about remediation, overall and by category.",
    "title": "A diagnostic and prescriptive conference",
    "params": {},
    "applies": "teachers",
    "counted": false,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-131",
    "citation": "Educ. Code §21.351(d)",
    "in_force_since": "2019-06-10"
   },
   {
    "key": "tx.apr.written_copy",
    "url": "https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm#21.352",
    "kind": "duty",
    "note": "The summative is shared in Elevate as soon as it is complete; the teacher's answer is kept with it.",
    "says": "The district keeps a written copy of each teacher's evaluation in the personnel file. The teacher is entitled to a written copy promptly when it is complete, and then to a second appraisal by a different appraiser or to a written rebuttal attached to the evaluation. The evaluation and rebuttal may be given to another district where the teacher has applied, at that district's request.",
    "title": "A written copy, a second appraisal or a rebuttal",
    "params": {},
    "applies": "teachers",
    "counted": false,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-132",
    "citation": "Educ. Code §21.352(c)",
    "in_force_since": "2019-06-12"
   },
   {
    "key": "tx.apr.more_often",
    "url": "https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm#21.352",
    "kind": "advice",
    "note": "The command center marks a teacher with no earlier appraisal in the district, or a prior rating of improvement needed, as a priority for visits.",
    "says": "Beyond the full appraisal, observations and walk-throughs happen as often as needed for adequate evaluation and guidance, with priority for inexperienced teachers and those with an identified area of deficiency.",
    "title": "More observation for new teachers and those with a deficiency",
    "params": {},
    "applies": "teachers",
    "counted": false,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-133",
    "citation": "Educ. Code §21.352(c-1)",
    "in_force_since": "2019-06-12"
   },
   {
    "key": "tx.apr.consecutive",
    "url": "https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm#21.352",
    "kind": "duty",
    "note": "Elevate keeps every closed appraisal with its framework version. It makes no employment decision.",
    "says": "A district uses a teacher's consecutive appraisals from more than one year, if available, in employment decisions and career recommendations, and tells the teacher the results of any appraisal in time to use it as a developmental tool.",
    "title": "Consecutive appraisals inform employment decisions",
    "params": {},
    "applies": "teachers",
    "counted": false,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-134",
    "citation": "Educ. Code §21.352(e), (f)",
    "in_force_since": "2019-06-12"
   },
   {
    "key": "tx.apr.extracurricular",
    "url": "https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm#21.353",
    "kind": "advice",
    "note": "Shown when a visit is recorded.",
    "says": "A teacher who also directs extracurricular activities is appraised only on classroom teaching, not on the extracurricular activities.",
    "title": "Classroom teaching only",
    "params": {},
    "applies": "teachers",
    "counted": false,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-135",
    "citation": "Educ. Code §21.353",
    "in_force_since": "1995-05-30"
   },
   {
    "key": "tx.apr.admin_annual",
    "url": "https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm#21.354",
    "kind": "duty",
    "note": "",
    "says": "Each district appraises each administrator other than a principal every year, with the commissioner's recommended process or one developed with the district and campus committees and adopted by the board.",
    "title": "Administrators appraised every year",
    "params": {},
    "applies": "administrators",
    "counted": false,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-136",
    "citation": "Educ. Code §21.354(a)-(c)",
    "in_force_since": "2011-06-17"
   },
   {
    "key": "tx.apr.admin_pay",
    "url": "https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm#21.354",
    "kind": "date",
    "note": "Elevate lists every administrator whose last closed appraisal is more than 15 months old, or who has none, for the office and the chief over them.",
    "says": "District funds may not be used to pay an administrator who has not been appraised under the section in the preceding 15 months.",
    "title": "No pay for an administrator not appraised in 15 months",
    "params": {
     "from": "the last closed appraisal",
     "unit": "month",
     "count": 15
    },
    "applies": "administrators",
    "counted": true,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-137",
    "citation": "Educ. Code §21.354(d)",
    "in_force_since": "2011-06-17"
   },
   {
    "key": "tx.apr.principal_annual",
    "url": "https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm#21.3541",
    "kind": "duty",
    "note": "",
    "says": "Each district appraises each principal every year, with the commissioner's system and leadership standards or with a process developed with the district and campus committees and adopted by the board.",
    "title": "Principals appraised every year",
    "params": {},
    "applies": "principals",
    "counted": false,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-138",
    "citation": "Educ. Code §21.3541(f), (g)",
    "in_force_since": "2011-06-17"
   },
   {
    "key": "tx.apr.confidential",
    "url": "https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm#21.355",
    "kind": "gate",
    "note": "Elevate shows an appraisal only to the employee, the appraiser, the campus leader and the Educator Effectiveness office, and releases nothing except as the next two rules allow.",
    "says": "A document evaluating the performance of a teacher or administrator is confidential and not subject to disclosure under the Public Information Act, including for an open-enrollment charter school whether or not the person is certified.",
    "title": "An evaluation is confidential",
    "params": {},
    "applies": "teachers and administrators",
    "counted": false,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-139",
    "citation": "Educ. Code §21.355(a), (b)",
    "in_force_since": "2019-09-01"
   },
   {
    "key": "tx.apr.release_hiring",
    "url": "https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm#21.355",
    "kind": "gate",
    "note": "The office records the request and releases the summative report; each release is logged.",
    "says": "At the request of a district, open-enrollment charter school or private school where a teacher or administrator has applied for employment, the district gives that school a document evaluating the person's performance.",
    "title": "Release to a district where the person applied",
    "params": {},
    "applies": "teachers and administrators",
    "counted": false,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-140",
    "citation": "Educ. Code §21.355(c)",
    "in_force_since": "2019-09-01"
   },
   {
    "key": "tx.apr.release_agency",
    "url": "https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm#21.355",
    "kind": "gate",
    "note": "The office records the agency's request and releases the report; each release is logged.",
    "says": "A district gives TEA a document evaluating a teacher's or administrator's performance for an agency investigation. It remains confidential unless it becomes part of the record in a contested case.",
    "title": "Release to the Texas Education Agency for an investigation",
    "params": {},
    "applies": "teachers and administrators",
    "counted": false,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-141",
    "citation": "Educ. Code §21.355(d)-(f)",
    "in_force_since": "2019-09-01"
   },
   {
    "key": "tx.apr.counselor",
    "url": "https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm#21.356",
    "kind": "duty",
    "note": "The form itself was not read. A district enters its counselor framework as a local framework.",
    "says": "The commissioner develops and updates a job description and an evaluation form for districts to use in evaluating school counselors.",
    "title": "The commissioner's counselor evaluation form",
    "params": {},
    "applies": "counselors",
    "counted": false,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-142",
    "citation": "Educ. Code §21.356",
    "in_force_since": "1995-05-30"
   },
   {
    "key": "tx.apr.tpess_choice",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150bb.pdf",
    "kind": "duty",
    "note": "",
    "says": "A district appraises principals with the commissioner's recommended system, T-PESS, or a local system. The superintendent may select T-PESS with the board's approval; a local system follows Education Code 21.3541 and 150.1026. Sections 150.1022 to 150.1025 apply only to T-PESS.",
    "title": "A district chooses T-PESS or a local system",
    "params": {},
    "applies": "principals",
    "counted": false,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-143",
    "citation": "19 TAC §150.1021",
    "in_force_since": "2016-07-01"
   },
   {
    "key": "tx.apr.tpess_standards",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150bb.pdf",
    "kind": "duty",
    "note": "The T-PESS framework in the library carries these five levels from the rule.",
    "says": "Principals are appraised on five standards with 21 indicators (4, 4, 4, 5 and 4), considering all the year's data, and rated on each indicator and each goal using five levels: distinguished, accomplished, proficient, developing and improvement needed.",
    "title": "Twenty-one indicators, five levels, each goal rated",
    "params": {},
    "applies": "T-PESS",
    "counted": false,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-144",
    "citation": "19 TAC §150.1022(a), (b), (e)",
    "in_force_since": "2016-07-01"
   },
   {
    "key": "tx.apr.tpess_goals",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150bb.pdf",
    "kind": "check",
    "note": "The summative of a T-PESS appraisal is not shared until each goal is rated.",
    "says": "A principal is evaluated on attaining, and progress toward, at least one appraiser-approved goal, at least one of which is about improving the principal's practice as the T-PESS indicators describe. The goal is drafted at the prior year's end-of-year conference, revised at the start of the year, kept during the year, shared before the end-of-year conference and used to rate goal attainment.",
    "title": "At least one goal about the principal's practice",
    "params": {},
    "applies": "T-PESS",
    "counted": false,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-145",
    "citation": "19 TAC §150.1022(c); §150.1023(b)(1)",
    "in_force_since": "2016-07-01"
   },
   {
    "key": "tx.apr.tpess_growth",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150bb.pdf",
    "kind": "check",
    "note": "The appraiser rates campus growth with a written reason.",
    "says": "From 2017-18 each principal appraisal includes the academic growth or progress of students on the campus, rated in the same five levels.",
    "title": "Campus growth or progress",
    "params": {},
    "applies": "T-PESS",
    "counted": false,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-146",
    "citation": "19 TAC §150.1022(f), (h)",
    "in_force_since": "2016-07-01"
   },
   {
    "key": "tx.apr.tpess_weights",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150bb.pdf",
    "kind": "duty",
    "note": "Elevate calculates no overall score, so nothing is weighted.",
    "says": "If a district calculates a single overall score, goal attainment counts at least 20 percent (30 in a principal's first year on the campus) and campus growth at least 20 percent after two years, at least 10 after one, and not at all in the first year.",
    "title": "If an overall score is calculated",
    "params": {
     "goal_percent": 20,
     "growth_percent": 20,
     "goal_percent_first_year": 30,
     "growth_percent_one_year": 10
    },
    "applies": "T-PESS",
    "counted": false,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-147",
    "citation": "19 TAC §150.1022(d), (g)",
    "in_force_since": "2016-07-01"
   },
   {
    "key": "tx.apr.tpess_year",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150bb.pdf",
    "kind": "check",
    "note": "Elevate lists these conferences as the steps of a T-PESS appraisal; the summative is not shared until the pre-evaluation, mid-year and end-of-year conferences are recorded as held.",
    "says": "Each principal is appraised every year, with a pre-evaluation conference before goals are submitted, a mid-year conference on progress toward goals, an end-of-year conference on the 21 indicators, goal attainment and student growth, and a written summative report placed in the personnel file by the end of the appraisal period. The district gives principals the appraisal calendar before the pre-evaluation conference. Documentation after the end-of-year conference that changes a rating brings a new summative before the contract term ends.",
    "title": "The principal's year",
    "params": {},
    "applies": "T-PESS",
    "counted": false,
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-148",
    "citation": "19 TAC §150.1023",
    "in_force_since": "2016-07-01"
   }
  ],
  "allowed": true,
  "sources": [
   {
    "id": "tec-21.351",
    "url": "https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm",
    "kind": "Statute",
    "read": "The section in full, with its history lines, at the Legislature's site.",
    "says": "The commissioner's recommended appraisal process. A teacher is not given an area of deficiency solely for making disciplinary referrals (a-1); the conference is diagnostic and prescriptive (d). Rules R-TX-APR in the baseline.",
    "sort": 10,
    "title": "Recommended appraisal process and performance criteria",
    "status": "In effect",
    "read_on": "2026-12-09",
    "citation": "Educ. Code § 21.351",
    "applies_to": "Teachers"
   },
   {
    "id": "tec-21.352",
    "url": "https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm",
    "kind": "Statute",
    "read": "The section in full, with its history lines, at the Legislature's site.",
    "says": "A local system; appraisal every year or less often by written agreement; a written copy promptly; a second appraisal or a rebuttal; more observation for new teachers and those with a deficiency. Rules R-TX-APR in the baseline.",
    "sort": 11,
    "title": "Local role in the appraisal process",
    "status": "In effect",
    "read_on": "2026-12-09",
    "citation": "Educ. Code § 21.352",
    "applies_to": "Teachers"
   },
   {
    "id": "tec-21.354",
    "url": "https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm",
    "kind": "Statute",
    "read": "The section in full, with its history lines, at the Legislature's site.",
    "says": "Administrators other than principals are appraised every year; no district funds pay an administrator not appraised in the preceding 15 months (d). Rules R-TX-APR in the baseline.",
    "sort": 12,
    "title": "Appraisal of certain administrators",
    "status": "In effect",
    "read_on": "2026-12-09",
    "citation": "Educ. Code § 21.354",
    "applies_to": "Principals and other administrators"
   },
   {
    "id": "tec-21.3541",
    "url": "https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm",
    "kind": "Statute",
    "read": "The section in full, with its history lines, at the Legislature's site.",
    "says": "Principals are appraised every year under the commissioner's system or a board-adopted local one (f), (g). Rules R-TX-APR in the baseline.",
    "sort": 13,
    "title": "Appraisal and professional development system for principals",
    "status": "In effect",
    "read_on": "2026-12-09",
    "citation": "Educ. Code § 21.3541",
    "applies_to": "Principals"
   },
   {
    "id": "tec-21.353",
    "url": "https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm",
    "kind": "Statute",
    "read": "The section in full, with its history lines.",
    "says": "A teacher is appraised only on classroom teaching, not on extracurricular activities.",
    "sort": 14,
    "title": "Appraisal of teachers with extracurricular duties",
    "status": "In effect",
    "read_on": "2026-12-09",
    "citation": "Educ. Code § 21.353",
    "applies_to": "Teachers"
   },
   {
    "id": "tec-21.355",
    "url": "https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm",
    "kind": "Statute",
    "read": "The section in full, with its history lines.",
    "says": "An evaluation is confidential and not subject to the Public Information Act. It is given to a school where the person applied, at that school's request, and to TEA for an investigation.",
    "sort": 15,
    "title": "Confidentiality",
    "status": "In effect",
    "read_on": "2026-12-09",
    "citation": "Educ. Code § 21.355",
    "applies_to": "Teachers and administrators"
   },
   {
    "id": "tec-21.356",
    "url": "https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm",
    "kind": "Statute",
    "read": "The section in full, with its history lines.",
    "says": "The commissioner develops a counselor job description and evaluation form. The form was not read; a district enters a counselor framework as a local framework.",
    "sort": 16,
    "title": "Appraisal of counselors",
    "status": "In effect",
    "read_on": "2026-12-09",
    "citation": "Educ. Code § 21.356",
    "applies_to": "Counselors"
   },
   {
    "id": "tac-150-aa",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
    "kind": "Adopted rule",
    "read": "Each section in full, with its source note, from TEA's copy of the rules currently in effect.",
    "says": "The T-TESS year: orientation, the calendar, the goal-setting plan, a 45-minute observation, conferences and their working-day dates, responses and second appraisals, the less-frequent option. Counted in Elevate for T-TESS appraisals (0191). Rules R-TX-APR in the baseline.",
    "sort": 20,
    "title": "Teacher Appraisal, sections 150.1001 to 150.1008",
    "status": "In effect",
    "read_on": "2026-12-09",
    "citation": "19 TAC ch. 150, subch. AA",
    "applies_to": "Teachers appraised under T-TESS; 150.1007 for local systems"
   },
   {
    "id": "tac-150-1001-g",
    "url": "https://www.sos.state.tx.us/texreg/archive/September252026/Adopted%20Rules/19.EDUCATION.html",
    "kind": "Adopted rule",
    "read": "The adoption notice in the September 25, 2026 Texas Register (proposed at 51 TexReg 4327).",
    "says": "The commissioner may identify districts and charters to take part in pilot activities. Elevate lets only a district that attests it is one approve a pilot framework.",
    "sort": 21,
    "title": "Pilot activities for developing or revising T-TESS",
    "status": "In effect",
    "read_on": "2026-12-09",
    "citation": "19 TAC § 150.1001(g)",
    "applies_to": "Districts and charters TEA identifies as pilot systems"
   },
   {
    "id": "tac-150-bb",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150bb.pdf",
    "kind": "Adopted rule",
    "read": "Each section in full, with its source note, from TEA's copy of the rules currently in effect.",
    "says": "The T-PESS year: 21 indicators, five levels, at least one practice goal, campus growth, pre-evaluation, mid-year and end-of-year conferences; 150.1028 for other campus administrators. Rules R-TX-APR in the baseline.",
    "sort": 22,
    "title": "Administrator Appraisal, sections 150.1021 to 150.1028",
    "status": "In effect",
    "read_on": "2026-12-09",
    "citation": "19 TAC ch. 150, subch. BB",
    "applies_to": "Principals; 150.1028 for campus administrators other than principals"
   },
   {
    "id": "tac-150-cc",
    "url": "https://tea.texas.gov/laws-and-rules/texas-administrative-code/19-tac-chapter-150",
    "kind": "Adopted rule",
    "read": "The section title on TEA's chapter page.",
    "says": "Not built. Listed so the matrix is whole.",
    "sort": 23,
    "title": "Superintendent Appraisal, section 150.1031",
    "status": "In effect",
    "read_on": "2026-12-09",
    "citation": "19 TAC ch. 150, subch. CC",
    "applies_to": "Superintendents"
   },
   {
    "id": "tac-150-dd",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150dd.pdf",
    "kind": "Adopted rule",
    "read": "Each section in full, with its source note, from TEA's copy of the rules currently in effect.",
    "says": "Designation standards: a minimum average of T-TESS Domains II and III and a minimum share of students meeting expected growth, by designation. Kept apart from appraisal. Rules R-TX-APR in the baseline.",
    "sort": 24,
    "title": "Teacher Incentive Allotment, sections 150.1041 to 150.1043",
    "status": "In effect",
    "read_on": "2026-12-09",
    "citation": "19 TAC ch. 150, subch. DD",
    "applies_to": "Districts with a local teacher designation system"
   },
   {
    "id": "texreg-2026-12-04",
    "url": "https://www.sos.texas.gov/texas-register/html/current-issues",
    "kind": "Proposed rule",
    "read": "The contents of the December 4, 2026 issue, which lists the proposal. The proposed text was not read; what it would change is known here only from news reports.",
    "says": "Proposed, not adopted. Comments were reported open to January 4, 2027. Nothing in Elevate is counted, required or changed because of it.",
    "sort": 30,
    "title": "Proposed amendments for T-TESS 2",
    "status": "Proposed",
    "read_on": "2026-12-09",
    "citation": "51 TexReg (Dec. 4, 2026), 19 TAC §§ 150.1001-150.1005, 150.1007",
    "applies_to": "Teachers appraised under T-TESS"
   },
   {
    "id": "taa-2026-11-12",
    "url": "https://tea.texas.gov/taa-letters/t-tess-2-update-and-implementation-survey",
    "kind": "Agency letter",
    "read": "The whole letter page.",
    "says": "2026-27 is the pilot and preparation year (15 school systems). 2027-28 is the recommended implementation year. 2028-29 is the full statewide transition. The training model in the letter is labelled proposed and may change. The pilot rubric is still being refined.",
    "sort": 31,
    "title": "T-TESS 2 Update and Implementation Survey",
    "status": "Guidance",
    "read_on": "2026-12-09",
    "citation": "TEA, To the Administrator Addressed, Nov. 12, 2026",
    "applies_to": "Districts using T-TESS"
   },
   {
    "id": "ttess-rubric",
    "url": "https://www.teachfortexas.org/",
    "kind": "Agency resource",
    "read": "The names of the four domains, sixteen dimensions and five levels.",
    "says": "Loaded into the library as T-TESS. Descriptor text is not copied; read it in the published rubric.",
    "sort": 40,
    "title": "T-TESS rubric: domains, dimensions and performance levels",
    "status": "In effect",
    "read_on": "2026-12-09",
    "citation": "Teach for Texas",
    "applies_to": "Teachers appraised under T-TESS"
   },
   {
    "id": "ttess2-pilot-rubric",
    "url": "https://teachfortexas.org/Resource_Files/Evaluation_Process/T-TESS_2_Pilot_Rubric.pdf",
    "kind": "Agency resource",
    "read": "The names of the four domains, their dimensions and indicators, and five levels. Eleven dimensions were found in the document as read.",
    "says": "Loaded into the library as a pilot, as read. Other descriptions of T-TESS 2 count twelve dimensions; eleven were found in the pilot rubric. Pause and confirm against the rubric itself. TEA says it is still being refined, so the final rubric may differ.",
    "sort": 41,
    "title": "T-TESS 2 Pilot Rubric",
    "status": "Pilot",
    "read_on": "2026-12-09",
    "citation": "Teach for Texas",
    "applies_to": "Pilot systems in 2026-27"
   },
   {
    "id": "tpess-standards",
    "url": "https://tpess.org/principal/standards",
    "kind": "Agency resource",
    "read": "The names of the five standards and their indicators. The performance levels and the yearly process were not read.",
    "says": "Loaded into the library for reading. It cannot be adopted until its performance levels are read from the published rubric.",
    "sort": 42,
    "title": "Texas Principal Standards and indicators",
    "status": "In effect",
    "read_on": "2026-12-09",
    "citation": "T-PESS",
    "applies_to": "Principals appraised under T-PESS"
   }
  ],
  "baseline": "TX-2026.12.1",
  "timeline": [
   {
    "what": "Pilot implementation, planning and statewide preparation",
    "year": "2026-27",
    "status": "Under way"
   },
   {
    "what": "Recommended implementation year for systems adopting T-TESS 2",
    "year": "2027-28",
    "status": "TEA's recommendation. The rule that would allow it is proposed."
   },
   {
    "what": "Full statewide transition to T-TESS 2",
    "year": "2028-29",
    "status": "TEA's plan. The rule that would require it is proposed."
   }
  ],
  "timeline_source": "TEA, To the Administrator Addressed, November 12, 2026"
 },
 "elevate_plan": {
  "plan": {
   "id": "e1e00000-0000-0000-0000-0000000000b1",
   "opened_at": "2026-11-25T09:40:00-06:00"
  },
  "role": "self",
  "says": "A record of learning says the learning took place. It is not evidence that practice changed: that shows up in visits and evidence, and only the appraiser judges it.",
  "goals": [],
  "items": [
   {
    "id": "e9cd21dc-8cda-4139-abce-39ef90d54ce8",
    "code": "2.4",
    "goal": null,
    "need": "A second first explanation, with blocks, for the students the first one did not reach. (demo)",
    "action": "Co-teach the first ten minutes on Thursday with the coach.",
    "due_on": "2026-12-14",
    "sample": true,
    "status": "Planned",
    "added_by": "Hollis Grant",
    "learning": [],
    "material": null,
    "resource": null,
    "standard": null,
    "came_from": "Feedback on a visit",
    "dimension": "Differentiation",
    "suggested": [
     {
      "id": "fc4f70f4-0cdf-485b-8053-053ba5b3275d",
      "url": null,
      "why": "Filed under 2.4",
      "kind": "PLC protocol",
      "title": "Looking at student work: a PLC protocol",
      "source": "District curriculum office (demo)"
     },
     {
      "id": "22ceeda9-6442-405d-9a6f-3a026f2797f6",
      "url": "https://example.org/demo/small-group-routines",
      "why": "Filed under 2.4",
      "kind": "Video",
      "title": "Small-group reading routines that run without you",
      "source": "Regional education service center (demo)"
     }
    ],
    "reflection": null,
    "observation": "e1e00000-0000-0000-0000-0000000000a5",
    "status_note": null
   },
   {
    "id": "7f3988f9-c2b7-4399-a9cb-5a558102ac2e",
    "code": "2.5",
    "goal": null,
    "need": "Check every table at the midpoint before moving on. (demo)",
    "action": "Whiteboards at the midpoint every math lesson for three weeks.",
    "due_on": "2026-12-21",
    "sample": true,
    "status": "In progress",
    "added_by": "Demo Teacher",
    "learning": [
     {
      "kind": "Attended",
      "title": "Checks for understanding that reach every student",
      "on_date": "2026-11-29"
     },
     {
      "kind": "Attended",
      "title": "Whiteboards at the midpoint: twenty minutes in a grade 5 math class",
      "on_date": "2026-12-02"
     }
    ],
    "material": null,
    "resource": {
     "id": "aca7a36a-744e-4222-bfb8-56454291d7f0",
     "url": null,
     "kind": "Observation of a colleague",
     "title": "Whiteboards at the midpoint: twenty minutes in a grade 5 math class"
    },
    "standard": null,
    "came_from": "Feedback on a visit",
    "dimension": "Monitor and Adjust",
    "suggested": [
     {
      "id": "5509846c-c889-4fc8-b0d3-0f5d62801419",
      "url": null,
      "why": "Filed under 2.5",
      "kind": "Workshop",
      "title": "Checks for understanding that reach every student",
      "source": "District curriculum office (demo)"
     },
     {
      "id": "aca7a36a-744e-4222-bfb8-56454291d7f0",
      "url": null,
      "why": "Filed under a district priority beside 2.5",
      "kind": "Observation of a colleague",
      "title": "Whiteboards at the midpoint: twenty minutes in a grade 5 math class",
      "source": "Riverbend Elementary (demo)"
     }
    ],
    "reflection": "The whiteboards showed me the same two tables every day. That is where the small group starts now.",
    "observation": "e1e00000-0000-0000-0000-0000000000a1",
    "status_note": null
   },
   {
    "id": "dd903041-b1f3-4e23-8be6-dcafa7c8bb44",
    "code": "1.2",
    "goal": "c9a63e50-f769-4dcb-8a5d-89a7e71ebb56",
    "need": "Plan the check for understanding before the lesson, not during it. (demo)",
    "action": "Write the midpoint question into each lesson plan on Sunday.",
    "due_on": "2027-01-01",
    "sample": true,
    "status": "Planned",
    "added_by": "Maya Ellison (synthetic)",
    "learning": [],
    "material": null,
    "resource": {
     "id": "fc4f70f4-0cdf-485b-8053-053ba5b3275d",
     "url": null,
     "kind": "PLC protocol",
     "title": "Looking at student work: a PLC protocol"
    },
    "standard": null,
    "came_from": "A goal",
    "dimension": "Data and Assessment",
    "suggested": [
     {
      "id": "5509846c-c889-4fc8-b0d3-0f5d62801419",
      "url": null,
      "why": "Filed under 1.2",
      "kind": "Workshop",
      "title": "Checks for understanding that reach every student",
      "source": "District curriculum office (demo)"
     },
     {
      "id": "fc4f70f4-0cdf-485b-8053-053ba5b3275d",
      "url": null,
      "why": "Filed under 1.2",
      "kind": "PLC protocol",
      "title": "Looking at student work: a PLC protocol",
      "source": "District curriculum office (demo)"
     },
     {
      "id": "aca7a36a-744e-4222-bfb8-56454291d7f0",
      "url": null,
      "why": "Filed under a district priority beside 1.2",
      "kind": "Observation of a colleague",
      "title": "Whiteboards at the midpoint: twenty minutes in a grade 5 math class",
      "source": "Riverbend Elementary (demo)"
     }
    ],
    "reflection": null,
    "observation": null,
    "status_note": null
   }
  ],
  "today": "2026-12-11",
  "closed": [],
  "people": [],
  "allowed": true,
  "coaches": [
   {
    "ends": null,
    "name": "Hollis Grant",
    "focus": "Midpoint checks in math (demo)",
    "starts": "2026-11-01"
   }
  ],
  "employee": {
   "id": "d0000000-0000-0000-0000-000000000012",
   "name": "Demo Teacher",
   "title": "Teacher, Grade 3"
  },
  "learning": [
   {
    "id": "597d240f-a4f6-4cec-9f9d-8a2060336ec2",
    "kind": "Attended",
    "note": null,
    "hours": 0.5,
    "title": "Whiteboards at the midpoint: twenty minutes in a grade 5 math class",
    "sample": true,
    "on_date": "2026-12-02",
    "resource": "aca7a36a-744e-4222-bfb8-56454291d7f0",
    "plan_item": "7f3988f9-c2b7-4399-a9cb-5a558102ac2e"
   },
   {
    "id": "1beeb469-616a-49b6-9378-224030c9da6c",
    "kind": "Attended",
    "note": "Campus professional learning day. (demo)",
    "hours": 3,
    "title": "Checks for understanding that reach every student",
    "sample": true,
    "on_date": "2026-11-29",
    "resource": "5509846c-c889-4fc8-b0d3-0f5d62801419",
    "plan_item": "7f3988f9-c2b7-4399-a9cb-5a558102ac2e"
   },
   {
    "id": "200a16d1-c3c5-4659-a102-b993400f2e9f",
    "kind": "Completed",
    "note": "Recorded from the academy's sign-in sheet. (demo)",
    "hours": 6,
    "title": "Regional math academy, session 2",
    "sample": true,
    "on_date": "2026-10-12",
    "resource": null,
    "plan_item": null
   }
  ],
  "appraisal": {
   "id": "e1e00000-0000-0000-0000-0000000000e1",
   "appraiser": "Maya Ellison (synthetic)",
   "framework": "T-TESS, version 2016",
   "framework_id": "e1e00000-0000-0000-0000-0000000000f1"
  },
  "dimensions": [
   {
    "code": "1.1",
    "name": "Standards and Alignment"
   },
   {
    "code": "1.2",
    "name": "Data and Assessment"
   },
   {
    "code": "1.3",
    "name": "Knowledge of Students"
   },
   {
    "code": "1.4",
    "name": "Activities"
   },
   {
    "code": "2.1",
    "name": "Achieving Expectations"
   },
   {
    "code": "2.2",
    "name": "Content Knowledge and Expertise"
   },
   {
    "code": "2.3",
    "name": "Communication"
   },
   {
    "code": "2.4",
    "name": "Differentiation"
   },
   {
    "code": "2.5",
    "name": "Monitor and Adjust"
   },
   {
    "code": "3.1",
    "name": "Classroom Environment, Routines and Procedures"
   },
   {
    "code": "3.2",
    "name": "Managing Student Behavior"
   },
   {
    "code": "3.3",
    "name": "Classroom Culture"
   },
   {
    "code": "4.1",
    "name": "Professional Demeanor and Ethics"
   },
   {
    "code": "4.2",
    "name": "Goal Setting"
   },
   {
    "code": "4.3",
    "name": "Professional Development"
   },
   {
    "code": "4.4",
    "name": "School Community Involvement"
   }
  ],
  "hours_this_year": 9.5
 },
 "elevate_resources": {
  "says": "Each resource names where it comes from and any limit on its use. The library links to the work; it holds no copy of anyone's material.",
  "office": true,
  "allowed": true,
  "alignment": [
   {
    "code": "1.1",
    "name": "Standards and Alignment",
    "needs": null,
    "hidden": true,
    "people": null,
    "framework": "T-TESS",
    "resources": 1
   },
   {
    "code": "1.2",
    "name": "Data and Assessment",
    "needs": null,
    "hidden": true,
    "people": null,
    "framework": "T-TESS",
    "resources": 2
   },
   {
    "code": "1.3",
    "name": "Knowledge of Students",
    "needs": null,
    "hidden": true,
    "people": null,
    "framework": "T-TESS",
    "resources": 0
   },
   {
    "code": "1.4",
    "name": "Activities",
    "needs": null,
    "hidden": true,
    "people": null,
    "framework": "T-TESS",
    "resources": 0
   },
   {
    "code": "2.1",
    "name": "Achieving Expectations",
    "needs": null,
    "hidden": true,
    "people": null,
    "framework": "T-TESS",
    "resources": 1
   },
   {
    "code": "2.2",
    "name": "Content Knowledge and Expertise",
    "needs": null,
    "hidden": true,
    "people": null,
    "framework": "T-TESS",
    "resources": 0
   },
   {
    "code": "2.3",
    "name": "Communication",
    "needs": null,
    "hidden": true,
    "people": null,
    "framework": "T-TESS",
    "resources": 0
   },
   {
    "code": "2.4",
    "name": "Differentiation",
    "needs": null,
    "hidden": true,
    "people": null,
    "framework": "T-TESS",
    "resources": 2
   },
   {
    "code": "2.5",
    "name": "Monitor and Adjust",
    "needs": null,
    "hidden": true,
    "people": null,
    "framework": "T-TESS",
    "resources": 1
   },
   {
    "code": "3.1",
    "name": "Classroom Environment, Routines and Procedures",
    "needs": null,
    "hidden": true,
    "people": null,
    "framework": "T-TESS",
    "resources": 1
   },
   {
    "code": "3.2",
    "name": "Managing Student Behavior",
    "needs": null,
    "hidden": true,
    "people": null,
    "framework": "T-TESS",
    "resources": 0
   },
   {
    "code": "3.3",
    "name": "Classroom Culture",
    "needs": null,
    "hidden": true,
    "people": null,
    "framework": "T-TESS",
    "resources": 0
   },
   {
    "code": "4.1",
    "name": "Professional Demeanor and Ethics",
    "needs": null,
    "hidden": true,
    "people": null,
    "framework": "T-TESS",
    "resources": 0
   },
   {
    "code": "4.2",
    "name": "Goal Setting",
    "needs": null,
    "hidden": true,
    "people": null,
    "framework": "T-TESS",
    "resources": 0
   },
   {
    "code": "4.3",
    "name": "Professional Development",
    "needs": null,
    "hidden": true,
    "people": null,
    "framework": "T-TESS",
    "resources": 1
   },
   {
    "code": "4.4",
    "name": "School Community Involvement",
    "needs": null,
    "hidden": true,
    "people": null,
    "framework": "T-TESS",
    "resources": 0
   }
  ],
  "min_group": 5,
  "resources": [
   {
    "id": "5509846c-c889-4fc8-b0d3-0f5d62801419",
    "url": null,
    "kind": "Workshop",
    "owner": "Caleb Nguyen",
    "roles": [
     "Teacher"
    ],
    "title": "Checks for understanding that reach every student",
    "sample": true,
    "source": "District curriculum office (demo)",
    "status": "Active",
    "licence": "District staff only",
    "in_plans": 0,
    "materials": [],
    "review_on": "2027-05-25",
    "standards": [],
    "dimensions": [
     {
      "code": "1.2",
      "name": "Data and Assessment",
      "framework": "T-TESS"
     },
     {
      "code": "2.5",
      "name": "Monitor and Adjust",
      "framework": "T-TESS"
     }
    ],
    "priorities": [],
    "review_due": false,
    "description": "Three ways to see every student's thinking in under two minutes, with practice. (demo)",
    "published_on": "2026-05-25",
    "accessibility": "Recorded with captions"
   },
   {
    "id": "44d37f8d-47ba-47f5-9ea6-acbc512f7bda",
    "url": null,
    "kind": "Coaching cycle",
    "owner": "Hollis Grant",
    "roles": [
     "Teacher"
    ],
    "title": "Coaching cycle: one practice, six weeks",
    "sample": true,
    "source": "Educator Effectiveness (demo)",
    "status": "Active",
    "licence": null,
    "in_plans": 0,
    "materials": [],
    "review_on": null,
    "standards": [],
    "dimensions": [
     {
      "code": "4.3",
      "name": "Professional Development",
      "framework": "T-TESS"
     }
    ],
    "priorities": [],
    "review_due": false,
    "description": "A coach and teacher pick one practice, watch it, adjust, and watch again. (demo)",
    "published_on": null,
    "accessibility": null
   },
   {
    "id": "4b4ef003-e705-45cf-9c14-51cd7e65d8bb",
    "url": null,
    "kind": "Course",
    "owner": "Caleb Nguyen",
    "roles": [
     "Teacher"
    ],
    "title": "Internalizing a lesson from the adopted materials",
    "sample": true,
    "source": "District curriculum office (demo)",
    "status": "Active",
    "licence": null,
    "in_plans": 0,
    "materials": [],
    "review_on": "2026-12-01",
    "standards": [],
    "dimensions": [
     {
      "code": "1.1",
      "name": "Standards and Alignment",
      "framework": "T-TESS"
     },
     {
      "code": "2.1",
      "name": "Achieving Expectations",
      "framework": "T-TESS"
     }
    ],
    "priorities": [
     {
      "id": "4f3ea4b7-1ba1-41a6-b8dd-7f1d0075c219",
      "name": "Adopted materials taught as designed"
     }
    ],
    "review_due": true,
    "description": "How to prepare a lesson from the district's adopted math materials so it is taught at its intended rigor. (demo)",
    "published_on": null,
    "accessibility": null
   },
   {
    "id": "fc4f70f4-0cdf-485b-8053-053ba5b3275d",
    "url": null,
    "kind": "PLC protocol",
    "owner": "Caleb Nguyen",
    "roles": [
     "Teacher",
     "Instructional Coach"
    ],
    "title": "Looking at student work: a PLC protocol",
    "sample": true,
    "source": "District curriculum office (demo)",
    "status": "Active",
    "licence": null,
    "in_plans": 1,
    "materials": [],
    "review_on": null,
    "standards": [],
    "dimensions": [
     {
      "code": "1.2",
      "name": "Data and Assessment",
      "framework": "T-TESS"
     },
     {
      "code": "2.4",
      "name": "Differentiation",
      "framework": "T-TESS"
     }
    ],
    "priorities": [],
    "review_due": false,
    "description": "A forty-minute protocol for sorting exit tickets by error and planning tomorrow's groups. (demo)",
    "published_on": null,
    "accessibility": null
   },
   {
    "id": "22ceeda9-6442-405d-9a6f-3a026f2797f6",
    "url": "https://example.org/demo/small-group-routines",
    "kind": "Video",
    "owner": "Caleb Nguyen",
    "roles": [
     "Teacher"
    ],
    "title": "Small-group reading routines that run without you",
    "sample": true,
    "source": "Regional education service center (demo)",
    "status": "Active",
    "licence": "Free to district staff (demo)",
    "in_plans": 0,
    "materials": [],
    "review_on": null,
    "standards": [],
    "dimensions": [
     {
      "code": "2.4",
      "name": "Differentiation",
      "framework": "T-TESS"
     },
     {
      "code": "3.1",
      "name": "Classroom Environment, Routines and Procedures",
      "framework": "T-TESS"
     }
    ],
    "priorities": [],
    "review_due": false,
    "description": "Short video series on rotations, task cards and timers for K-2. (demo)",
    "published_on": "2025-11-06",
    "accessibility": "Captions and transcripts"
   },
   {
    "id": "aca7a36a-744e-4222-bfb8-56454291d7f0",
    "url": null,
    "kind": "Observation of a colleague",
    "owner": "Maya Ellison (synthetic)",
    "roles": [
     "Teacher"
    ],
    "title": "Whiteboards at the midpoint: twenty minutes in a grade 5 math class",
    "sample": true,
    "source": "Riverbend Elementary (demo)",
    "status": "Active",
    "licence": null,
    "in_plans": 1,
    "materials": [],
    "review_on": null,
    "standards": [],
    "dimensions": [],
    "priorities": [
     {
      "id": "07600b1c-0f4d-416e-bb55-0a057ff9fe93",
      "name": "Every student shows their thinking, every lesson"
     }
    ],
    "review_due": false,
    "description": "Watch a colleague run a whole-class show of work at the midpoint, then talk for ten minutes. (demo)",
    "published_on": null,
    "accessibility": null
   }
  ],
  "can_manage": true,
  "frameworks": [
   {
    "label": "T-TESS, version 2016",
    "short": "T-TESS",
    "dimensions": [
     {
      "code": "1.1",
      "name": "Standards and Alignment"
     },
     {
      "code": "1.2",
      "name": "Data and Assessment"
     },
     {
      "code": "1.3",
      "name": "Knowledge of Students"
     },
     {
      "code": "1.4",
      "name": "Activities"
     },
     {
      "code": "2.1",
      "name": "Achieving Expectations"
     },
     {
      "code": "2.2",
      "name": "Content Knowledge and Expertise"
     },
     {
      "code": "2.3",
      "name": "Communication"
     },
     {
      "code": "2.4",
      "name": "Differentiation"
     },
     {
      "code": "2.5",
      "name": "Monitor and Adjust"
     },
     {
      "code": "3.1",
      "name": "Classroom Environment, Routines and Procedures"
     },
     {
      "code": "3.2",
      "name": "Managing Student Behavior"
     },
     {
      "code": "3.3",
      "name": "Classroom Culture"
     },
     {
      "code": "4.1",
      "name": "Professional Demeanor and Ethics"
     },
     {
      "code": "4.2",
      "name": "Goal Setting"
     },
     {
      "code": "4.3",
      "name": "Professional Development"
     },
     {
      "code": "4.4",
      "name": "School Community Involvement"
     }
    ]
   }
  ],
  "priority_list": [
   {
    "id": "07600b1c-0f4d-416e-bb55-0a057ff9fe93",
    "name": "Every student shows their thinking, every lesson"
   },
   {
    "id": "4f3ea4b7-1ba1-41a6-b8dd-7f1d0075c219",
    "name": "Adopted materials taught as designed"
   },
   {
    "id": "c05c1358-69f7-4c78-a402-28fce341a60e",
    "name": "Small-group reading in every K-2 room"
   }
  ]
 },
 "elevate_coaches": {
  "today": "2026-12-11",
  "allowed": true,
  "coaching": [
   {
    "id": "9bca636f-9c02-473b-a888-fdfc7065ae78",
    "ends": null,
    "coach": "Hollis Grant",
    "focus": "Midpoint checks in math (demo)",
    "starts": "2026-11-01",
    "visits": 1,
    "current": true,
    "employee": "Demo Teacher"
   },
   {
    "id": "8c9fbffc-9c23-4a78-9ec4-e58292ef6cec",
    "ends": null,
    "coach": "Hollis Grant",
    "focus": "Small-group reading routines (demo)",
    "starts": "2026-11-01",
    "visits": 0,
    "current": true,
    "employee": "Lena Ortiz (synthetic)"
   }
  ],
  "can_assign": true,
  "visits_to_appraiser": "no"
 },
 "elevate_calendar": {
  "due": [
   {
    "due": "2026-10-01",
    "key": "tx.apr.gspd",
    "who": "Employee and appraiser",
    "done": null,
    "mine": false,
    "note": null,
    "rule": {
     "key": "tx.apr.gspd_new",
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
     "note": "Counted six weeks from the orientation date recorded in Elevate.",
     "says": "A teacher in their first year of T-TESS or new to the district submits an appraiser-approved goal-setting and professional development plan within the first six weeks after completing T-TESS orientation, after a plan conference.",
     "title": "Goal-setting plan: new to T-TESS or to the district",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-110",
     "citation": "19 TAC §150.1003(b)(1)(A), (b)(2)"
    },
    "what": "Goal-setting and professional development plan approved",
    "status": "Overdue",
    "employee": "Aaron Fisher (synthetic)",
    "appraiser": "Renee Castillo (synthetic)",
    "evaluation": "59f084a6-b1b3-4487-9d51-6565ae8194f6"
   },
   {
    "due": "2026-10-01",
    "key": "tx.apr.gspd",
    "who": "Employee and appraiser",
    "done": null,
    "mine": false,
    "note": null,
    "rule": {
     "key": "tx.apr.gspd_new",
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
     "note": "Counted six weeks from the orientation date recorded in Elevate.",
     "says": "A teacher in their first year of T-TESS or new to the district submits an appraiser-approved goal-setting and professional development plan within the first six weeks after completing T-TESS orientation, after a plan conference.",
     "title": "Goal-setting plan: new to T-TESS or to the district",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-110",
     "citation": "19 TAC §150.1003(b)(1)(A), (b)(2)"
    },
    "what": "Goal-setting and professional development plan approved",
    "status": "Overdue",
    "employee": "David Chen (synthetic)",
    "appraiser": "Renee Castillo (synthetic)",
    "evaluation": "3e60da59-5498-4507-a55f-bd1b66fc88e2"
   },
   {
    "due": "2026-10-01",
    "key": "tx.apr.gspd",
    "who": "Employee and appraiser",
    "done": null,
    "mine": false,
    "note": null,
    "rule": {
     "key": "tx.apr.gspd_new",
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
     "note": "Counted six weeks from the orientation date recorded in Elevate.",
     "says": "A teacher in their first year of T-TESS or new to the district submits an appraiser-approved goal-setting and professional development plan within the first six weeks after completing T-TESS orientation, after a plan conference.",
     "title": "Goal-setting plan: new to T-TESS or to the district",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-110",
     "citation": "19 TAC §150.1003(b)(1)(A), (b)(2)"
    },
    "what": "Goal-setting and professional development plan approved",
    "status": "Overdue",
    "employee": "Grace Kim (synthetic)",
    "appraiser": "Marcus Webb (synthetic)",
    "evaluation": "cf9241a1-e24f-4aeb-9c3a-0e170e398af4"
   },
   {
    "due": "2026-10-01",
    "key": "tx.apr.gspd",
    "who": "Employee and appraiser",
    "done": null,
    "mine": false,
    "note": null,
    "rule": {
     "key": "tx.apr.gspd_new",
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
     "note": "Counted six weeks from the orientation date recorded in Elevate.",
     "says": "A teacher in their first year of T-TESS or new to the district submits an appraiser-approved goal-setting and professional development plan within the first six weeks after completing T-TESS orientation, after a plan conference.",
     "title": "Goal-setting plan: new to T-TESS or to the district",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-110",
     "citation": "19 TAC §150.1003(b)(1)(A), (b)(2)"
    },
    "what": "Goal-setting and professional development plan approved",
    "status": "Overdue",
    "employee": "Hannah Lee (synthetic)",
    "appraiser": "Renee Castillo (synthetic)",
    "evaluation": "16c3ff45-f89b-4b5f-84d1-f1b805bc7300"
   },
   {
    "due": "2026-10-01",
    "key": "tx.apr.gspd",
    "who": "Employee and appraiser",
    "done": null,
    "mine": false,
    "note": null,
    "rule": {
     "key": "tx.apr.gspd_new",
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
     "note": "Counted six weeks from the orientation date recorded in Elevate.",
     "says": "A teacher in their first year of T-TESS or new to the district submits an appraiser-approved goal-setting and professional development plan within the first six weeks after completing T-TESS orientation, after a plan conference.",
     "title": "Goal-setting plan: new to T-TESS or to the district",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-110",
     "citation": "19 TAC §150.1003(b)(1)(A), (b)(2)"
    },
    "what": "Goal-setting and professional development plan approved",
    "status": "Overdue",
    "employee": "Jordan Patel (synthetic)",
    "appraiser": "Maya Ellison (synthetic)",
    "evaluation": "f072f102-3d04-42d3-84db-73c7a94a90d2"
   },
   {
    "due": "2026-10-01",
    "key": "tx.apr.gspd",
    "who": "Employee and appraiser",
    "done": null,
    "mine": false,
    "note": null,
    "rule": {
     "key": "tx.apr.gspd_new",
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
     "note": "Counted six weeks from the orientation date recorded in Elevate.",
     "says": "A teacher in their first year of T-TESS or new to the district submits an appraiser-approved goal-setting and professional development plan within the first six weeks after completing T-TESS orientation, after a plan conference.",
     "title": "Goal-setting plan: new to T-TESS or to the district",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-110",
     "citation": "19 TAC §150.1003(b)(1)(A), (b)(2)"
    },
    "what": "Goal-setting and professional development plan approved",
    "status": "Overdue",
    "employee": "Lena Ortiz (synthetic)",
    "appraiser": "Carmen Ruiz (synthetic)",
    "evaluation": "7bc2dd7f-4ab1-4c3c-918e-ad5d92584fe1"
   },
   {
    "due": "2026-10-01",
    "key": "tx.apr.gspd",
    "who": "Employee and appraiser",
    "done": null,
    "mine": false,
    "note": null,
    "rule": {
     "key": "tx.apr.gspd_new",
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
     "note": "Counted six weeks from the orientation date recorded in Elevate.",
     "says": "A teacher in their first year of T-TESS or new to the district submits an appraiser-approved goal-setting and professional development plan within the first six weeks after completing T-TESS orientation, after a plan conference.",
     "title": "Goal-setting plan: new to T-TESS or to the district",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-110",
     "citation": "19 TAC §150.1003(b)(1)(A), (b)(2)"
    },
    "what": "Goal-setting and professional development plan approved",
    "status": "Overdue",
    "employee": "Omar Haddad (synthetic)",
    "appraiser": "Marcus Webb (synthetic)",
    "evaluation": "0eef529f-3837-4f90-8121-9bb560e92919"
   },
   {
    "due": "2026-10-01",
    "key": "tx.apr.gspd",
    "who": "Employee and appraiser",
    "done": null,
    "mine": false,
    "note": null,
    "rule": {
     "key": "tx.apr.gspd_new",
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
     "note": "Counted six weeks from the orientation date recorded in Elevate.",
     "says": "A teacher in their first year of T-TESS or new to the district submits an appraiser-approved goal-setting and professional development plan within the first six weeks after completing T-TESS orientation, after a plan conference.",
     "title": "Goal-setting plan: new to T-TESS or to the district",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-110",
     "citation": "19 TAC §150.1003(b)(1)(A), (b)(2)"
    },
    "what": "Goal-setting and professional development plan approved",
    "status": "Overdue",
    "employee": "Priya Nair (synthetic)",
    "appraiser": "Marcus Webb (synthetic)",
    "evaluation": "d3152bc4-341c-4434-af70-1367eba08705"
   },
   {
    "due": "2026-10-01",
    "key": "tx.apr.gspd",
    "who": "Employee and appraiser",
    "done": null,
    "mine": false,
    "note": null,
    "rule": {
     "key": "tx.apr.gspd_new",
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
     "note": "Counted six weeks from the orientation date recorded in Elevate.",
     "says": "A teacher in their first year of T-TESS or new to the district submits an appraiser-approved goal-setting and professional development plan within the first six weeks after completing T-TESS orientation, after a plan conference.",
     "title": "Goal-setting plan: new to T-TESS or to the district",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-110",
     "citation": "19 TAC §150.1003(b)(1)(A), (b)(2)"
    },
    "what": "Goal-setting and professional development plan approved",
    "status": "Overdue",
    "employee": "Sam Rivera (synthetic)",
    "appraiser": "Carmen Ruiz (synthetic)",
    "evaluation": "e9c127b5-eaac-4d12-8650-57d5234b79e8"
   },
   {
    "due": "2026-10-01",
    "key": "tx.apr.gspd",
    "who": "Employee and appraiser",
    "done": null,
    "mine": false,
    "note": null,
    "rule": {
     "key": "tx.apr.gspd_new",
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
     "note": "Counted six weeks from the orientation date recorded in Elevate.",
     "says": "A teacher in their first year of T-TESS or new to the district submits an appraiser-approved goal-setting and professional development plan within the first six weeks after completing T-TESS orientation, after a plan conference.",
     "title": "Goal-setting plan: new to T-TESS or to the district",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-110",
     "citation": "19 TAC §150.1003(b)(1)(A), (b)(2)"
    },
    "what": "Goal-setting and professional development plan approved",
    "status": "Overdue",
    "employee": "Tyrell Brooks (synthetic)",
    "appraiser": "Marcus Webb (synthetic)",
    "evaluation": "68d867cd-425d-469b-bdd9-594c3cd1f292"
   },
   {
    "due": "2026-12-11",
    "key": "tx.apr.post_conference",
    "who": "Appraiser",
    "done": null,
    "mine": false,
    "rule": {
     "key": "tx.apr.post_conference",
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
     "note": "Counted from each formal observation. The rules count working days and do not define the term. Elevate counts the weekdays of the district's own appraisal calendar, less the non-working days the district enters for the cycle. Pause and confirm the district's reading with its counsel.",
     "says": "An observation post-conference is held within 10 working days after the observation. It is diagnostic and prescriptive, and a written rating for each observed dimension is given only after areas for reinforcement and refinement are discussed.",
     "title": "Post-conference within 10 working days",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-115",
     "citation": "19 TAC §150.1003(b)(5)"
    },
    "what": "Post-conference for the formal observation of 2026-11-21",
    "status": "Due soon",
    "employee": "Demo Teacher",
    "appraiser": "Maya Ellison (synthetic)",
    "evaluation": "e1e00000-0000-0000-0000-0000000000e1",
    "observation": "e1e00000-0000-0000-0000-0000000000a1"
   },
   {
    "due": "2026-12-11",
    "key": "tx.apr.response",
    "who": "Employee",
    "done": "2026-11-25",
    "mine": false,
    "rule": {
     "key": "tx.apr.response",
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
     "note": "The window is shown to the teacher. A response written after it is kept and marked as late; the district decides what follows. The rules count working days and do not define the term. Elevate counts the weekdays of the district's own appraisal calendar, less the non-working days the district enters for the cycle. Pause and confirm the district's reading with its counsel.",
     "says": "A teacher may submit a written response or rebuttal within 10 working days after receiving an observation summary, the summative report or other written documentation: for Domains I, II and III after the observation summary, for Domain IV and student performance after the summative. There is none on summative ratings for Domains I to III that rest entirely on earlier documentation the teacher already could answer.",
     "title": "Written response within 10 working days",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-123",
     "citation": "19 TAC §150.1004(a), (b)"
    },
    "what": "Window to answer, or ask for a second appraisal of, the formal observation of 2026-11-21",
    "status": "Open",
    "window": true,
    "employee": "Demo Teacher",
    "appraiser": "Maya Ellison (synthetic)",
    "evaluation": "e1e00000-0000-0000-0000-0000000000e1",
    "observation": "e1e00000-0000-0000-0000-0000000000a1"
   },
   {
    "due": "2027-05-06",
    "key": "tx.apr.eoy_conference",
    "who": "Appraiser and employee",
    "done": null,
    "mine": false,
    "rule": {
     "key": "tx.apr.eoy_conference",
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
     "note": "Counted back from the last day of instruction in the cycle's calendar. The rules count working days and do not define the term. Elevate counts the weekdays of the district's own appraisal calendar, less the non-working days the district enters for the cycle. Pause and confirm the district's reading with its counsel.",
     "says": "The end-of-year conference reviews the year's appraisal data, the evidence for Domain IV, student performance when available, and next year's goals and professional development. It is held no later than 15 working days before the last day of instruction. If the appraiser is not a campus administrator, a principal, assistant principal or designated campus administrator attends.",
     "title": "End-of-year conference",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-117",
     "citation": "19 TAC §150.1003(b)(7), (i), (j)"
    },
    "what": "End-of-year conference",
    "status": "Open",
    "employee": "Aaron Fisher (synthetic)",
    "appraiser": "Renee Castillo (synthetic)",
    "evaluation": "59f084a6-b1b3-4487-9d51-6565ae8194f6"
   },
   {
    "due": "2027-05-06",
    "key": "tx.apr.summative",
    "who": "Appraiser",
    "done": null,
    "mine": false,
    "note": "Until the end-of-year conference is held, the latest date is shown.",
    "rule": {
     "key": "tx.apr.summative",
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
     "note": "Counted from the end-of-year conference and back from the last day of instruction; the earlier date governs. The rules count working days and do not define the term. Elevate counts the weekdays of the district's own appraisal calendar, less the non-working days the district enters for the cycle. Pause and confirm the district's reading with its counsel.",
     "says": "The written summative report is given within 10 working days after the end-of-year conference, and no later than 15 working days before the last day of instruction, and placed in the personnel file by the end of the appraisal period.",
     "title": "Written summative within 10 working days",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-118",
     "citation": "19 TAC §150.1003(b)(8), (h), (i)"
    },
    "what": "Written summative report given to the teacher",
    "status": "Open",
    "employee": "Aaron Fisher (synthetic)",
    "appraiser": "Renee Castillo (synthetic)",
    "evaluation": "59f084a6-b1b3-4487-9d51-6565ae8194f6"
   },
   {
    "due": "2027-05-06",
    "key": "tx.apr.summative",
    "who": "Appraiser",
    "done": null,
    "mine": false,
    "note": "Until the end-of-year conference is held, the latest date is shown.",
    "rule": {
     "key": "tx.apr.summative",
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
     "note": "Counted from the end-of-year conference and back from the last day of instruction; the earlier date governs. The rules count working days and do not define the term. Elevate counts the weekdays of the district's own appraisal calendar, less the non-working days the district enters for the cycle. Pause and confirm the district's reading with its counsel.",
     "says": "The written summative report is given within 10 working days after the end-of-year conference, and no later than 15 working days before the last day of instruction, and placed in the personnel file by the end of the appraisal period.",
     "title": "Written summative within 10 working days",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-118",
     "citation": "19 TAC §150.1003(b)(8), (h), (i)"
    },
    "what": "Written summative report given to the teacher",
    "status": "Open",
    "employee": "David Chen (synthetic)",
    "appraiser": "Renee Castillo (synthetic)",
    "evaluation": "3e60da59-5498-4507-a55f-bd1b66fc88e2"
   },
   {
    "due": "2027-05-06",
    "key": "tx.apr.eoy_conference",
    "who": "Appraiser and employee",
    "done": null,
    "mine": false,
    "rule": {
     "key": "tx.apr.eoy_conference",
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
     "note": "Counted back from the last day of instruction in the cycle's calendar. The rules count working days and do not define the term. Elevate counts the weekdays of the district's own appraisal calendar, less the non-working days the district enters for the cycle. Pause and confirm the district's reading with its counsel.",
     "says": "The end-of-year conference reviews the year's appraisal data, the evidence for Domain IV, student performance when available, and next year's goals and professional development. It is held no later than 15 working days before the last day of instruction. If the appraiser is not a campus administrator, a principal, assistant principal or designated campus administrator attends.",
     "title": "End-of-year conference",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-117",
     "citation": "19 TAC §150.1003(b)(7), (i), (j)"
    },
    "what": "End-of-year conference",
    "status": "Open",
    "employee": "David Chen (synthetic)",
    "appraiser": "Renee Castillo (synthetic)",
    "evaluation": "3e60da59-5498-4507-a55f-bd1b66fc88e2"
   },
   {
    "due": "2027-05-06",
    "key": "tx.apr.summative",
    "who": "Appraiser",
    "done": null,
    "mine": false,
    "note": "Until the end-of-year conference is held, the latest date is shown.",
    "rule": {
     "key": "tx.apr.summative",
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
     "note": "Counted from the end-of-year conference and back from the last day of instruction; the earlier date governs. The rules count working days and do not define the term. Elevate counts the weekdays of the district's own appraisal calendar, less the non-working days the district enters for the cycle. Pause and confirm the district's reading with its counsel.",
     "says": "The written summative report is given within 10 working days after the end-of-year conference, and no later than 15 working days before the last day of instruction, and placed in the personnel file by the end of the appraisal period.",
     "title": "Written summative within 10 working days",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-118",
     "citation": "19 TAC §150.1003(b)(8), (h), (i)"
    },
    "what": "Written summative report given to the teacher",
    "status": "Open",
    "employee": "Demo Teacher",
    "appraiser": "Maya Ellison (synthetic)",
    "evaluation": "e1e00000-0000-0000-0000-0000000000e1"
   },
   {
    "due": "2027-05-06",
    "key": "tx.apr.eoy_conference",
    "who": "Appraiser and employee",
    "done": null,
    "mine": false,
    "rule": {
     "key": "tx.apr.eoy_conference",
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
     "note": "Counted back from the last day of instruction in the cycle's calendar. The rules count working days and do not define the term. Elevate counts the weekdays of the district's own appraisal calendar, less the non-working days the district enters for the cycle. Pause and confirm the district's reading with its counsel.",
     "says": "The end-of-year conference reviews the year's appraisal data, the evidence for Domain IV, student performance when available, and next year's goals and professional development. It is held no later than 15 working days before the last day of instruction. If the appraiser is not a campus administrator, a principal, assistant principal or designated campus administrator attends.",
     "title": "End-of-year conference",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-117",
     "citation": "19 TAC §150.1003(b)(7), (i), (j)"
    },
    "what": "End-of-year conference",
    "status": "Open",
    "employee": "Demo Teacher",
    "appraiser": "Maya Ellison (synthetic)",
    "evaluation": "e1e00000-0000-0000-0000-0000000000e1"
   },
   {
    "due": "2027-05-06",
    "key": "tx.apr.summative",
    "who": "Appraiser",
    "done": null,
    "mine": false,
    "note": "Until the end-of-year conference is held, the latest date is shown.",
    "rule": {
     "key": "tx.apr.summative",
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
     "note": "Counted from the end-of-year conference and back from the last day of instruction; the earlier date governs. The rules count working days and do not define the term. Elevate counts the weekdays of the district's own appraisal calendar, less the non-working days the district enters for the cycle. Pause and confirm the district's reading with its counsel.",
     "says": "The written summative report is given within 10 working days after the end-of-year conference, and no later than 15 working days before the last day of instruction, and placed in the personnel file by the end of the appraisal period.",
     "title": "Written summative within 10 working days",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-118",
     "citation": "19 TAC §150.1003(b)(8), (h), (i)"
    },
    "what": "Written summative report given to the teacher",
    "status": "Open",
    "employee": "Grace Kim (synthetic)",
    "appraiser": "Marcus Webb (synthetic)",
    "evaluation": "cf9241a1-e24f-4aeb-9c3a-0e170e398af4"
   },
   {
    "due": "2027-05-06",
    "key": "tx.apr.eoy_conference",
    "who": "Appraiser and employee",
    "done": null,
    "mine": false,
    "rule": {
     "key": "tx.apr.eoy_conference",
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
     "note": "Counted back from the last day of instruction in the cycle's calendar. The rules count working days and do not define the term. Elevate counts the weekdays of the district's own appraisal calendar, less the non-working days the district enters for the cycle. Pause and confirm the district's reading with its counsel.",
     "says": "The end-of-year conference reviews the year's appraisal data, the evidence for Domain IV, student performance when available, and next year's goals and professional development. It is held no later than 15 working days before the last day of instruction. If the appraiser is not a campus administrator, a principal, assistant principal or designated campus administrator attends.",
     "title": "End-of-year conference",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-117",
     "citation": "19 TAC §150.1003(b)(7), (i), (j)"
    },
    "what": "End-of-year conference",
    "status": "Open",
    "employee": "Grace Kim (synthetic)",
    "appraiser": "Marcus Webb (synthetic)",
    "evaluation": "cf9241a1-e24f-4aeb-9c3a-0e170e398af4"
   },
   {
    "due": "2027-05-06",
    "key": "tx.apr.summative",
    "who": "Appraiser",
    "done": null,
    "mine": false,
    "note": "Until the end-of-year conference is held, the latest date is shown.",
    "rule": {
     "key": "tx.apr.summative",
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
     "note": "Counted from the end-of-year conference and back from the last day of instruction; the earlier date governs. The rules count working days and do not define the term. Elevate counts the weekdays of the district's own appraisal calendar, less the non-working days the district enters for the cycle. Pause and confirm the district's reading with its counsel.",
     "says": "The written summative report is given within 10 working days after the end-of-year conference, and no later than 15 working days before the last day of instruction, and placed in the personnel file by the end of the appraisal period.",
     "title": "Written summative within 10 working days",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-118",
     "citation": "19 TAC §150.1003(b)(8), (h), (i)"
    },
    "what": "Written summative report given to the teacher",
    "status": "Open",
    "employee": "Hannah Lee (synthetic)",
    "appraiser": "Renee Castillo (synthetic)",
    "evaluation": "16c3ff45-f89b-4b5f-84d1-f1b805bc7300"
   },
   {
    "due": "2027-05-06",
    "key": "tx.apr.eoy_conference",
    "who": "Appraiser and employee",
    "done": null,
    "mine": false,
    "rule": {
     "key": "tx.apr.eoy_conference",
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
     "note": "Counted back from the last day of instruction in the cycle's calendar. The rules count working days and do not define the term. Elevate counts the weekdays of the district's own appraisal calendar, less the non-working days the district enters for the cycle. Pause and confirm the district's reading with its counsel.",
     "says": "The end-of-year conference reviews the year's appraisal data, the evidence for Domain IV, student performance when available, and next year's goals and professional development. It is held no later than 15 working days before the last day of instruction. If the appraiser is not a campus administrator, a principal, assistant principal or designated campus administrator attends.",
     "title": "End-of-year conference",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-117",
     "citation": "19 TAC §150.1003(b)(7), (i), (j)"
    },
    "what": "End-of-year conference",
    "status": "Open",
    "employee": "Hannah Lee (synthetic)",
    "appraiser": "Renee Castillo (synthetic)",
    "evaluation": "16c3ff45-f89b-4b5f-84d1-f1b805bc7300"
   },
   {
    "due": "2027-05-06",
    "key": "tx.apr.eoy_conference",
    "who": "Appraiser and employee",
    "done": null,
    "mine": false,
    "rule": {
     "key": "tx.apr.eoy_conference",
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
     "note": "Counted back from the last day of instruction in the cycle's calendar. The rules count working days and do not define the term. Elevate counts the weekdays of the district's own appraisal calendar, less the non-working days the district enters for the cycle. Pause and confirm the district's reading with its counsel.",
     "says": "The end-of-year conference reviews the year's appraisal data, the evidence for Domain IV, student performance when available, and next year's goals and professional development. It is held no later than 15 working days before the last day of instruction. If the appraiser is not a campus administrator, a principal, assistant principal or designated campus administrator attends.",
     "title": "End-of-year conference",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-117",
     "citation": "19 TAC §150.1003(b)(7), (i), (j)"
    },
    "what": "End-of-year conference",
    "status": "Open",
    "employee": "Jordan Patel (synthetic)",
    "appraiser": "Maya Ellison (synthetic)",
    "evaluation": "f072f102-3d04-42d3-84db-73c7a94a90d2"
   },
   {
    "due": "2027-05-06",
    "key": "tx.apr.summative",
    "who": "Appraiser",
    "done": null,
    "mine": false,
    "note": "Until the end-of-year conference is held, the latest date is shown.",
    "rule": {
     "key": "tx.apr.summative",
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
     "note": "Counted from the end-of-year conference and back from the last day of instruction; the earlier date governs. The rules count working days and do not define the term. Elevate counts the weekdays of the district's own appraisal calendar, less the non-working days the district enters for the cycle. Pause and confirm the district's reading with its counsel.",
     "says": "The written summative report is given within 10 working days after the end-of-year conference, and no later than 15 working days before the last day of instruction, and placed in the personnel file by the end of the appraisal period.",
     "title": "Written summative within 10 working days",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-118",
     "citation": "19 TAC §150.1003(b)(8), (h), (i)"
    },
    "what": "Written summative report given to the teacher",
    "status": "Open",
    "employee": "Jordan Patel (synthetic)",
    "appraiser": "Maya Ellison (synthetic)",
    "evaluation": "f072f102-3d04-42d3-84db-73c7a94a90d2"
   },
   {
    "due": "2027-05-06",
    "key": "tx.apr.summative",
    "who": "Appraiser",
    "done": null,
    "mine": false,
    "note": "Until the end-of-year conference is held, the latest date is shown.",
    "rule": {
     "key": "tx.apr.summative",
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
     "note": "Counted from the end-of-year conference and back from the last day of instruction; the earlier date governs. The rules count working days and do not define the term. Elevate counts the weekdays of the district's own appraisal calendar, less the non-working days the district enters for the cycle. Pause and confirm the district's reading with its counsel.",
     "says": "The written summative report is given within 10 working days after the end-of-year conference, and no later than 15 working days before the last day of instruction, and placed in the personnel file by the end of the appraisal period.",
     "title": "Written summative within 10 working days",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-118",
     "citation": "19 TAC §150.1003(b)(8), (h), (i)"
    },
    "what": "Written summative report given to the teacher",
    "status": "Open",
    "employee": "Lena Ortiz (synthetic)",
    "appraiser": "Carmen Ruiz (synthetic)",
    "evaluation": "7bc2dd7f-4ab1-4c3c-918e-ad5d92584fe1"
   },
   {
    "due": "2027-05-06",
    "key": "tx.apr.eoy_conference",
    "who": "Appraiser and employee",
    "done": null,
    "mine": false,
    "rule": {
     "key": "tx.apr.eoy_conference",
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
     "note": "Counted back from the last day of instruction in the cycle's calendar. The rules count working days and do not define the term. Elevate counts the weekdays of the district's own appraisal calendar, less the non-working days the district enters for the cycle. Pause and confirm the district's reading with its counsel.",
     "says": "The end-of-year conference reviews the year's appraisal data, the evidence for Domain IV, student performance when available, and next year's goals and professional development. It is held no later than 15 working days before the last day of instruction. If the appraiser is not a campus administrator, a principal, assistant principal or designated campus administrator attends.",
     "title": "End-of-year conference",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-117",
     "citation": "19 TAC §150.1003(b)(7), (i), (j)"
    },
    "what": "End-of-year conference",
    "status": "Open",
    "employee": "Lena Ortiz (synthetic)",
    "appraiser": "Carmen Ruiz (synthetic)",
    "evaluation": "7bc2dd7f-4ab1-4c3c-918e-ad5d92584fe1"
   },
   {
    "due": "2027-05-06",
    "key": "tx.apr.summative",
    "who": "Appraiser",
    "done": null,
    "mine": false,
    "note": "Until the end-of-year conference is held, the latest date is shown.",
    "rule": {
     "key": "tx.apr.summative",
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
     "note": "Counted from the end-of-year conference and back from the last day of instruction; the earlier date governs. The rules count working days and do not define the term. Elevate counts the weekdays of the district's own appraisal calendar, less the non-working days the district enters for the cycle. Pause and confirm the district's reading with its counsel.",
     "says": "The written summative report is given within 10 working days after the end-of-year conference, and no later than 15 working days before the last day of instruction, and placed in the personnel file by the end of the appraisal period.",
     "title": "Written summative within 10 working days",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-118",
     "citation": "19 TAC §150.1003(b)(8), (h), (i)"
    },
    "what": "Written summative report given to the teacher",
    "status": "Open",
    "employee": "Omar Haddad (synthetic)",
    "appraiser": "Marcus Webb (synthetic)",
    "evaluation": "0eef529f-3837-4f90-8121-9bb560e92919"
   },
   {
    "due": "2027-05-06",
    "key": "tx.apr.eoy_conference",
    "who": "Appraiser and employee",
    "done": null,
    "mine": false,
    "rule": {
     "key": "tx.apr.eoy_conference",
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
     "note": "Counted back from the last day of instruction in the cycle's calendar. The rules count working days and do not define the term. Elevate counts the weekdays of the district's own appraisal calendar, less the non-working days the district enters for the cycle. Pause and confirm the district's reading with its counsel.",
     "says": "The end-of-year conference reviews the year's appraisal data, the evidence for Domain IV, student performance when available, and next year's goals and professional development. It is held no later than 15 working days before the last day of instruction. If the appraiser is not a campus administrator, a principal, assistant principal or designated campus administrator attends.",
     "title": "End-of-year conference",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-117",
     "citation": "19 TAC §150.1003(b)(7), (i), (j)"
    },
    "what": "End-of-year conference",
    "status": "Open",
    "employee": "Omar Haddad (synthetic)",
    "appraiser": "Marcus Webb (synthetic)",
    "evaluation": "0eef529f-3837-4f90-8121-9bb560e92919"
   },
   {
    "due": "2027-05-06",
    "key": "tx.apr.eoy_conference",
    "who": "Appraiser and employee",
    "done": null,
    "mine": false,
    "rule": {
     "key": "tx.apr.eoy_conference",
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
     "note": "Counted back from the last day of instruction in the cycle's calendar. The rules count working days and do not define the term. Elevate counts the weekdays of the district's own appraisal calendar, less the non-working days the district enters for the cycle. Pause and confirm the district's reading with its counsel.",
     "says": "The end-of-year conference reviews the year's appraisal data, the evidence for Domain IV, student performance when available, and next year's goals and professional development. It is held no later than 15 working days before the last day of instruction. If the appraiser is not a campus administrator, a principal, assistant principal or designated campus administrator attends.",
     "title": "End-of-year conference",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-117",
     "citation": "19 TAC §150.1003(b)(7), (i), (j)"
    },
    "what": "End-of-year conference",
    "status": "Open",
    "employee": "Priya Nair (synthetic)",
    "appraiser": "Marcus Webb (synthetic)",
    "evaluation": "d3152bc4-341c-4434-af70-1367eba08705"
   },
   {
    "due": "2027-05-06",
    "key": "tx.apr.summative",
    "who": "Appraiser",
    "done": null,
    "mine": false,
    "note": "Until the end-of-year conference is held, the latest date is shown.",
    "rule": {
     "key": "tx.apr.summative",
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
     "note": "Counted from the end-of-year conference and back from the last day of instruction; the earlier date governs. The rules count working days and do not define the term. Elevate counts the weekdays of the district's own appraisal calendar, less the non-working days the district enters for the cycle. Pause and confirm the district's reading with its counsel.",
     "says": "The written summative report is given within 10 working days after the end-of-year conference, and no later than 15 working days before the last day of instruction, and placed in the personnel file by the end of the appraisal period.",
     "title": "Written summative within 10 working days",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-118",
     "citation": "19 TAC §150.1003(b)(8), (h), (i)"
    },
    "what": "Written summative report given to the teacher",
    "status": "Open",
    "employee": "Priya Nair (synthetic)",
    "appraiser": "Marcus Webb (synthetic)",
    "evaluation": "d3152bc4-341c-4434-af70-1367eba08705"
   },
   {
    "due": "2027-05-06",
    "key": "tx.apr.summative",
    "who": "Appraiser",
    "done": null,
    "mine": false,
    "note": "Until the end-of-year conference is held, the latest date is shown.",
    "rule": {
     "key": "tx.apr.summative",
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
     "note": "Counted from the end-of-year conference and back from the last day of instruction; the earlier date governs. The rules count working days and do not define the term. Elevate counts the weekdays of the district's own appraisal calendar, less the non-working days the district enters for the cycle. Pause and confirm the district's reading with its counsel.",
     "says": "The written summative report is given within 10 working days after the end-of-year conference, and no later than 15 working days before the last day of instruction, and placed in the personnel file by the end of the appraisal period.",
     "title": "Written summative within 10 working days",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-118",
     "citation": "19 TAC §150.1003(b)(8), (h), (i)"
    },
    "what": "Written summative report given to the teacher",
    "status": "Open",
    "employee": "Sam Rivera (synthetic)",
    "appraiser": "Carmen Ruiz (synthetic)",
    "evaluation": "e9c127b5-eaac-4d12-8650-57d5234b79e8"
   },
   {
    "due": "2027-05-06",
    "key": "tx.apr.eoy_conference",
    "who": "Appraiser and employee",
    "done": null,
    "mine": false,
    "rule": {
     "key": "tx.apr.eoy_conference",
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
     "note": "Counted back from the last day of instruction in the cycle's calendar. The rules count working days and do not define the term. Elevate counts the weekdays of the district's own appraisal calendar, less the non-working days the district enters for the cycle. Pause and confirm the district's reading with its counsel.",
     "says": "The end-of-year conference reviews the year's appraisal data, the evidence for Domain IV, student performance when available, and next year's goals and professional development. It is held no later than 15 working days before the last day of instruction. If the appraiser is not a campus administrator, a principal, assistant principal or designated campus administrator attends.",
     "title": "End-of-year conference",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-117",
     "citation": "19 TAC §150.1003(b)(7), (i), (j)"
    },
    "what": "End-of-year conference",
    "status": "Open",
    "employee": "Sam Rivera (synthetic)",
    "appraiser": "Carmen Ruiz (synthetic)",
    "evaluation": "e9c127b5-eaac-4d12-8650-57d5234b79e8"
   },
   {
    "due": "2027-05-06",
    "key": "tx.apr.summative",
    "who": "Appraiser",
    "done": null,
    "mine": false,
    "note": "Until the end-of-year conference is held, the latest date is shown.",
    "rule": {
     "key": "tx.apr.summative",
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
     "note": "Counted from the end-of-year conference and back from the last day of instruction; the earlier date governs. The rules count working days and do not define the term. Elevate counts the weekdays of the district's own appraisal calendar, less the non-working days the district enters for the cycle. Pause and confirm the district's reading with its counsel.",
     "says": "The written summative report is given within 10 working days after the end-of-year conference, and no later than 15 working days before the last day of instruction, and placed in the personnel file by the end of the appraisal period.",
     "title": "Written summative within 10 working days",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-118",
     "citation": "19 TAC §150.1003(b)(8), (h), (i)"
    },
    "what": "Written summative report given to the teacher",
    "status": "Open",
    "employee": "Tyrell Brooks (synthetic)",
    "appraiser": "Marcus Webb (synthetic)",
    "evaluation": "68d867cd-425d-469b-bdd9-594c3cd1f292"
   },
   {
    "due": "2027-05-06",
    "key": "tx.apr.eoy_conference",
    "who": "Appraiser and employee",
    "done": null,
    "mine": false,
    "rule": {
     "key": "tx.apr.eoy_conference",
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
     "note": "Counted back from the last day of instruction in the cycle's calendar. The rules count working days and do not define the term. Elevate counts the weekdays of the district's own appraisal calendar, less the non-working days the district enters for the cycle. Pause and confirm the district's reading with its counsel.",
     "says": "The end-of-year conference reviews the year's appraisal data, the evidence for Domain IV, student performance when available, and next year's goals and professional development. It is held no later than 15 working days before the last day of instruction. If the appraiser is not a campus administrator, a principal, assistant principal or designated campus administrator attends.",
     "title": "End-of-year conference",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-117",
     "citation": "19 TAC §150.1003(b)(7), (i), (j)"
    },
    "what": "End-of-year conference",
    "status": "Open",
    "employee": "Tyrell Brooks (synthetic)",
    "appraiser": "Marcus Webb (synthetic)",
    "evaluation": "68d867cd-425d-469b-bdd9-594c3cd1f292"
   }
  ],
  "says": "Dates the rules set, for T-TESS appraisals in open cycles. A late step is marked, never refused. Working days are the instruction and staff days of the district's instructional calendar. Not legal advice; no attorney has reviewed these readings.",
  "today": "2026-12-11",
  "cycles": [
   {
    "id": "e1e00000-0000-0000-0000-0000000000c2",
    "ends": "2027-06-15",
    "name": "2026-27",
    "starts": "2026-08-01",
    "status": "Open",
    "school_year": {
     "name": "2026-27",
     "year": "da000000-0000-0000-0000-000000000001",
     "status": "Current",
     "ends_on": "2027-05-27",
     "starts_on": "2026-08-13",
     "staff_days": 0,
     "instruction_days": 186,
     "last_instruction": "2027-05-27",
     "first_instruction": "2026-08-13"
    },
    "calendar_due": "2026-09-03",
    "calendar_late": false,
    "calendar_given_on": "2026-08-25"
   }
  ],
  "office": true,
  "allowed": true,
  "orientation": [
   {
    "held_on": "2026-08-20",
    "employee": "Aaron Fisher (synthetic)",
    "framework": "T-TESS",
    "evaluation": "59f084a6-b1b3-4487-9d51-6565ae8194f6"
   },
   {
    "held_on": "2026-08-20",
    "employee": "David Chen (synthetic)",
    "framework": "T-TESS",
    "evaluation": "3e60da59-5498-4507-a55f-bd1b66fc88e2"
   },
   {
    "held_on": "2026-08-20",
    "employee": "Grace Kim (synthetic)",
    "framework": "T-TESS",
    "evaluation": "cf9241a1-e24f-4aeb-9c3a-0e170e398af4"
   },
   {
    "held_on": "2026-08-20",
    "employee": "Hannah Lee (synthetic)",
    "framework": "T-TESS",
    "evaluation": "16c3ff45-f89b-4b5f-84d1-f1b805bc7300"
   },
   {
    "held_on": "2026-08-20",
    "employee": "Jordan Patel (synthetic)",
    "framework": "T-TESS",
    "evaluation": "f072f102-3d04-42d3-84db-73c7a94a90d2"
   },
   {
    "held_on": "2026-08-20",
    "employee": "Lena Ortiz (synthetic)",
    "framework": "T-TESS",
    "evaluation": "7bc2dd7f-4ab1-4c3c-918e-ad5d92584fe1"
   },
   {
    "held_on": "2026-08-20",
    "employee": "Omar Haddad (synthetic)",
    "framework": "T-TESS",
    "evaluation": "0eef529f-3837-4f90-8121-9bb560e92919"
   },
   {
    "held_on": "2026-08-20",
    "employee": "Priya Nair (synthetic)",
    "framework": "T-TESS",
    "evaluation": "d3152bc4-341c-4434-af70-1367eba08705"
   },
   {
    "held_on": "2026-08-20",
    "employee": "Sam Rivera (synthetic)",
    "framework": "T-TESS",
    "evaluation": "e9c127b5-eaac-4d12-8650-57d5234b79e8"
   },
   {
    "held_on": "2026-08-20",
    "employee": "Tyrell Brooks (synthetic)",
    "framework": "T-TESS",
    "evaluation": "68d867cd-425d-469b-bdd9-594c3cd1f292"
   }
  ],
  "office_reads": "track_only",
  "administrators": [
   {
    "id": "d1000000-0000-0000-0000-000000000002",
    "name": "Marcus Webb (synthetic)",
    "rule": {
     "key": "tx.apr.admin_pay",
     "url": "https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm#21.354",
     "note": "Elevate lists every administrator whose last closed appraisal is more than 15 months old, or who has none, for the office and the chief over them.",
     "says": "District funds may not be used to pay an administrator who has not been appraised under the section in the preceding 15 months.",
     "title": "No pay for an administrator not appraised in 15 months",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-137",
     "citation": "Educ. Code §21.354(d)"
    },
    "title": "Principal, Lakeview Middle",
    "months": 15,
    "last_closed": null
   },
   {
    "id": "d1000000-0000-0000-0000-000000000001",
    "name": "Maya Ellison (synthetic)",
    "rule": {
     "key": "tx.apr.admin_pay",
     "url": "https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm#21.354",
     "note": "Elevate lists every administrator whose last closed appraisal is more than 15 months old, or who has none, for the office and the chief over them.",
     "says": "District funds may not be used to pay an administrator who has not been appraised under the section in the preceding 15 months.",
     "title": "No pay for an administrator not appraised in 15 months",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-137",
     "citation": "Educ. Code §21.354(d)"
    },
    "title": "Principal, Riverbend Elementary",
    "months": 15,
    "last_closed": null
   },
   {
    "id": "d1000000-0000-0000-0000-000000000003",
    "name": "Renee Castillo (synthetic)",
    "rule": {
     "key": "tx.apr.admin_pay",
     "url": "https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm#21.354",
     "note": "Elevate lists every administrator whose last closed appraisal is more than 15 months old, or who has none, for the office and the chief over them.",
     "says": "District funds may not be used to pay an administrator who has not been appraised under the section in the preceding 15 months.",
     "title": "No pay for an administrator not appraised in 15 months",
     "read_on": "2026-12-09",
     "rule_id": "R-TX-APR-137",
     "citation": "Educ. Code §21.354(d)"
    },
    "title": "Principal, Founders High",
    "months": 15,
    "last_closed": null
   }
  ],
  "second_appraisals": []
 },
 "elevate_growth": {
  "me": "e1e00000-0000-0000-0000-000000000001",
  "says": "A measure says how growth is determined, what \"met expected growth\" means, and where the data come from. Results are counts on an appraisal; no student is named in Elevate. The appraiser rates student performance beside them; nothing calculates the rating.",
  "rules": [
   {
    "key": "tx.apr.overall_score",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
    "note": "Elevate calculates no overall score, so nothing is weighted. A district that calculates one does so outside Elevate and owns the weighting.",
    "says": "If a district calculates a single overall summative score, student performance must count for at least 20 percent of it.",
    "title": "If an overall score is calculated",
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-108",
    "citation": "19 TAC §150.1002(f)"
   },
   {
    "key": "tx.apr.student_performance",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
    "note": "Student growth measures are district-chosen, each with its method and source written down (Elevate, phase 6).",
    "says": "The performance of a teacher's students is how each of the teacher's students progresses academically in response to the teacher's practice, measured at the teacher level by one or more student growth measures.",
    "title": "What the performance of a teacher's students means",
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-103",
    "citation": "19 TAC §150.1001(f)(2)"
   },
   {
    "key": "tx.apr.student_performance_rating",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
    "note": "The appraiser rates student performance with a written reason. The growth results are shown beside it; nothing calculates the rating.",
    "says": "From 2017-18 each appraisal includes the performance of the teacher's students, rated in five paired categories from distinguished (well above expectations) to improvement needed (well below expectations).",
    "title": "Student performance is rated",
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-107",
    "citation": "19 TAC §150.1002(d), (g)"
   },
   {
    "key": "tx.apr.tpess_growth",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150bb.pdf",
    "note": "The appraiser rates campus growth with a written reason.",
    "says": "From 2017-18 each principal appraisal includes the academic growth or progress of students on the campus, rated in the same five levels.",
    "title": "Campus growth or progress",
    "read_on": "2026-12-09",
    "rule_id": "R-TX-APR-146",
    "citation": "19 TAC §150.1022(f), (h)"
   }
  ],
  "terms": [
   {
    "rank": 5,
    "level": "Distinguished",
    "read_on": "2026-12-09",
    "citation": "19 TAC §150.1002(g)(1)",
    "expectation": "Well above expectations"
   },
   {
    "rank": 4,
    "level": "Accomplished",
    "read_on": "2026-12-09",
    "citation": "19 TAC §150.1002(g)(2)",
    "expectation": "Above expectations"
   },
   {
    "rank": 3,
    "level": "Proficient",
    "read_on": "2026-12-09",
    "citation": "19 TAC §150.1002(g)(3)",
    "expectation": "At expectations"
   },
   {
    "rank": 2,
    "level": "Developing",
    "read_on": "2026-12-09",
    "citation": "19 TAC §150.1002(g)(4)",
    "expectation": "Below expectations"
   },
   {
    "rank": 1,
    "level": "Improvement needed",
    "read_on": "2026-12-09",
    "citation": "19 TAC §150.1002(g)(5)",
    "expectation": "Well below expectations"
   }
  ],
  "allowed": true,
  "measures": [
   {
    "id": "e1e00000-0000-0000-0000-0000000000d1",
    "kind": "District assessment",
    "mine": false,
    "name": "Grade-level unit assessments (demo)",
    "method": "A pre-test and a post-test on each unit; growth is the change in band between them.",
    "sample": true,
    "source": "District assessment platform export (demo)",
    "status": "Active",
    "results": 2,
    "expected": "A gain of at least one band from pre-test to post-test.",
    "for_kind": "Teacher",
    "applies_to": "Grades 3 to 5, mathematics and reading",
    "drafted_by": "Caleb Nguyen",
    "approved_at": "2026-02-14T09:40:00-06:00",
    "approved_by": "Imani Okoro"
   }
  ],
  "can_manage": true,
  "can_approve": true
 },
 "elevate_calibration": {
  "says": "A set is a lesson everyone can look at, rated by an expert who gives a reason for each rating. Your attempt is set beside the expert's, dimension by dimension, as a place to start a conversation. It is not a score of you, and no one is ranked.",
  "sets": [
   {
    "id": "05a58723-b190-491a-ba2f-23c730a35cbc",
    "url": null,
    "name": "Grade 4 fractions lesson (demo recording)",
    "group": null,
    "rated": true,
    "expert": "Maya Ellison (synthetic)",
    "levels": [
     {
      "name": "Distinguished",
      "rank": 5
     },
     {
      "name": "Accomplished",
      "rank": 4
     },
     {
      "name": "Proficient",
      "rank": 3
     },
     {
      "name": "Developing",
      "rank": 2
     },
     {
      "name": "Improvement Needed",
      "rank": 1
     }
    ],
    "sample": true,
    "status": "Open",
    "my_last": null,
    "framework": "T-TESS, version 2016",
    "is_expert": false,
    "dimensions": [
     {
      "code": "2.4",
      "name": "Differentiation"
     },
     {
      "code": "2.5",
      "name": "Monitor and Adjust"
     }
    ],
    "built_by_me": false,
    "description": "A twenty-minute recorded lesson on equivalent fractions, with the lesson plan. Rate what you see on questioning and checks for understanding.",
    "expert_view": {
     "2.4": {
      "why": "Most questions asked for recall; two asked students to justify an answer, and the teacher followed one up. (demo)",
      "level": "Proficient"
     },
     "2.5": {
      "why": "A whiteboard check at the midpoint reached every student, and the teacher regrouped two pairs from it. (demo)",
      "level": "Proficient"
     }
    },
    "my_attempts": 0,
    "framework_id": "e1e00000-0000-0000-0000-0000000000f1",
    "people_tried": 1
   }
  ],
  "allowed": true,
  "can_open": true,
  "min_group": 5,
  "can_manage": true,
  "frameworks": [
   {
    "id": "e1e00000-0000-0000-0000-0000000000f1",
    "label": "T-TESS, version 2016",
    "dimensions": [
     {
      "code": "1.1",
      "name": "Standards and Alignment"
     },
     {
      "code": "2.1",
      "name": "Achieving Expectations"
     },
     {
      "code": "3.1",
      "name": "Classroom Environment, Routines and Procedures"
     },
     {
      "code": "4.1",
      "name": "Professional Demeanor and Ethics"
     },
     {
      "code": "1.2",
      "name": "Data and Assessment"
     },
     {
      "code": "2.2",
      "name": "Content Knowledge and Expertise"
     },
     {
      "code": "3.2",
      "name": "Managing Student Behavior"
     },
     {
      "code": "4.2",
      "name": "Goal Setting"
     },
     {
      "code": "1.3",
      "name": "Knowledge of Students"
     },
     {
      "code": "2.3",
      "name": "Communication"
     },
     {
      "code": "3.3",
      "name": "Classroom Culture"
     },
     {
      "code": "4.3",
      "name": "Professional Development"
     },
     {
      "code": "1.4",
      "name": "Activities"
     },
     {
      "code": "2.4",
      "name": "Differentiation"
     },
     {
      "code": "4.4",
      "name": "School Community Involvement"
     },
     {
      "code": "2.5",
      "name": "Monitor and Adjust"
     }
    ]
   }
  ]
 },
 "elevate_tia": {
  "reason": "The district's setting says it has no local designation system for the Teacher Incentive Allotment.",
  "allowed": false
 },
 "elevate_trends": {
  "says": "Counts of ratings by level, for each dimension, cycle by cycle. A group smaller than the district's setting is not shown, so no one's rating can be read from it. No total, average or ranking is computed.",
  "series": [
   {
    "cycle": "2025-26",
    "hidden": true,
    "starts": "2025-08-01",
    "framework": "T-TESS",
    "appraisals": null,
    "dimensions": null
   }
  ],
  "allowed": true,
  "min_group": 5
 },
 "elevate_retention": {
  "says": "How Elevate's records are kept, from TSLAC Schedule SD, item SD3575-05. No destruction date is computed here: most of these periods are permanent, compound or set by administrative value, and any destruction needs a person's approval in Core. A district may keep records longer, never shorter (Loc. Gov't Code §203.042). Not legal advice; no attorney has reviewed these readings.",
  "allowed": true,
  "records": [
   {
    "note": "Includes documentation the teacher submitted.",
    "what": "The appraisal record: ratings, reasons, student performance or campus growth, the summative, the employee's acknowledgment",
    "title": "PERFORMANCE APPRAISAL RECORDS",
    "period": "PERMANENT.",
    "record": "appraisal",
    "series": "SD3575-05a",
    "trigger": "none (permanent)",
    "classified": 1,
    "description": "Appraisal record (including documentation submitted by the teacher).",
    "verification": "VERIFIED"
   },
   {
    "note": "Part of the appraisal record (\"including documentation submitted by the teacher\").",
    "what": "Evidence the employee provided to their appraisal",
    "title": "PERFORMANCE APPRAISAL RECORDS",
    "period": "PERMANENT.",
    "record": "evidence_teacher",
    "series": "SD3575-05a",
    "trigger": "none (permanent)",
    "classified": 0,
    "description": "Appraisal record (including documentation submitted by the teacher).",
    "verification": "VERIFIED"
   },
   {
    "note": "Counts only; part of the appraisal record.",
    "what": "Student growth results on an appraisal",
    "title": "PERFORMANCE APPRAISAL RECORDS",
    "period": "PERMANENT.",
    "record": "growth_result",
    "series": "SD3575-05a",
    "trigger": "none (permanent)",
    "classified": 1,
    "description": "Appraisal record (including documentation submitted by the teacher).",
    "verification": "VERIFIED"
   },
   {
    "note": "Compound period: no date is computed.",
    "what": "A formal appraisal visit and its feedback (the observation or evaluation form)",
    "title": "PERFORMANCE APPRAISAL RECORDS",
    "period": "US + 2 years or date of separation + 2 years, whichever sooner.",
    "record": "visit_formal",
    "series": "SD3575-05b",
    "trigger": "compound (read retention period text)",
    "classified": 0,
    "description": "Observation/evaluation forms (including documentation submitted by the teacher).",
    "verification": "VERIFIED"
   },
   {
    "note": "Runs from the date the teacher signs for receipt of the form: no date is computed.",
    "what": "What an appraiser recorded during visits and other documentation used for the ratings",
    "title": "PERFORMANCE APPRAISAL RECORDS",
    "period": "Date teacher signs for receipt of observation/evaluation form + 2 years.",
    "record": "evidence_appraiser",
    "series": "SD3575-05c",
    "trigger": "see retention period text",
    "classified": 1,
    "description": "Notes taken by appraisers during observations or similar written documentation created by the teacher's supervisor that, in combination with the formal observation, is used to determine credit for the criteria and indicators on the observation/evaluation forms.",
    "verification": "VERIFIED"
   },
   {
    "note": "AV: the district sets how long; no date is computed.",
    "what": "The employee's assessment of their goals and outcomes",
    "title": "PERFORMANCE APPRAISAL RECORDS",
    "period": "AV.",
    "record": "self_assessment",
    "series": "SD3575-05d",
    "trigger": "administrative value ends (district determines)",
    "classified": 0,
    "description": "Teacher assessments of instructional goals and outcomes.",
    "verification": "VERIFIED"
   },
   {
    "note": "4 years.",
    "what": "Goal-setting and professional development goals",
    "title": "PERFORMANCE APPRAISAL RECORDS",
    "period": "4 years.",
    "record": "goal",
    "series": "SD3575-05e",
    "trigger": "creation of record (calendar years unless stated; see schedule introduction)",
    "classified": 0,
    "description": "Professional growth plans.",
    "verification": "VERIFIED"
   },
   {
    "note": "4 years.",
    "what": "A professional growth plan",
    "title": "PERFORMANCE APPRAISAL RECORDS",
    "period": "4 years.",
    "record": "plan",
    "series": "SD3575-05e",
    "trigger": "creation of record (calendar years unless stated; see schedule introduction)",
    "classified": 0,
    "description": "Professional growth plans.",
    "verification": "VERIFIED"
   },
   {
    "note": "4 years.",
    "what": "A line in a professional growth plan",
    "title": "PERFORMANCE APPRAISAL RECORDS",
    "period": "4 years.",
    "record": "plan_item",
    "series": "SD3575-05e",
    "trigger": "creation of record (calendar years unless stated; see schedule introduction)",
    "classified": 0,
    "description": "Professional growth plans.",
    "verification": "VERIFIED"
   },
   {
    "note": "For the same period as the appraisal record.",
    "what": "The employee's written response or rebuttal",
    "title": "PERFORMANCE APPRAISAL RECORDS",
    "period": "For the same period as the appraisal record to which they relate.",
    "record": "response",
    "series": "SD3575-05f",
    "trigger": "see retention period text",
    "classified": 0,
    "description": "Grievance and response documents.",
    "verification": "VERIFIED"
   },
   {
    "note": "For the same period as the appraisal record.",
    "what": "A request for a second appraisal and its result",
    "title": "PERFORMANCE APPRAISAL RECORDS",
    "period": "For the same period as the appraisal record to which they relate.",
    "record": "second_appraisal",
    "series": "SD3575-05f",
    "trigger": "see retention period text",
    "classified": 0,
    "description": "Grievance and response documents.",
    "verification": "VERIFIED"
   },
   {
    "note": "No TSLAC series describes it, so the default rules for an unscheduled record apply: kept; destroyed only after 10 days' notice to TSLAC and an authorized person's approval (Loc. Gov't Code §202.001(a)(3); Gov't Code §441.169(3)).",
    "what": "A coaching visit that was never part of an appraisal",
    "title": "Unscheduled record",
    "period": "Default rules for an unscheduled record: kept until 10 days' notice to TSLAC and an authorized person's approval.",
    "record": "visit_coaching",
    "series": "Unscheduled",
    "trigger": null,
    "classified": null,
    "description": "No series on a TSLAC schedule describes it.",
    "verification": "VERIFIED"
   },
   {
    "note": "Runs from the date the teacher signs for receipt of the form: no date is computed.",
    "what": "A file or voice note attached to a visit that is part of an appraisal",
    "title": "PERFORMANCE APPRAISAL RECORDS",
    "period": "Date teacher signs for receipt of observation/evaluation form + 2 years.",
    "record": "visit_file",
    "series": "SD3575-05c",
    "trigger": "see retention period text",
    "classified": 0,
    "description": "Notes taken by appraisers during observations or similar written documentation created by the teacher's supervisor that, in combination with the formal observation, is used to determine credit for the criteria and indicators on the observation/evaluation forms.",
    "verification": "VERIFIED"
   },
   {
    "note": "As its visit: no TSLAC series describes it, so the default rules for an unscheduled record apply (Loc. Gov't Code §202.001(a)(3); Gov't Code §441.169(3)).",
    "what": "A file or voice note attached to a coaching visit",
    "title": "Unscheduled record",
    "period": "Default rules for an unscheduled record: kept until 10 days' notice to TSLAC and an authorized person's approval.",
    "record": "visit_file_coaching",
    "series": "Unscheduled",
    "trigger": null,
    "classified": null,
    "description": "No series on a TSLAC schedule describes it.",
    "verification": "VERIFIED"
   }
  ],
  "unscheduled": "A record no TSLAC series describes follows the default rules for an unscheduled record: it is kept, and it may be destroyed only after the district notifies TSLAC at least 10 days before (Loc. Gov't Code §202.001(a)(3); Gov't Code §441.169(3)) and an authorized person approves. Core's disposition check refuses any record not classified to a series."
 },
 "elevate_esc_summary": {
  "rule": {
   "key": "tx.apr.esc_summary",
   "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch150aa.pdf",
   "note": "The manner the commissioner prescribes was not read. Elevate prepares a count of ratings by level for each campus for a person to check; pause and confirm the format before submitting.",
   "says": "Each district submits a summary of campus-level evaluation scores each year to its service center, in the manner the commissioner prescribes.",
   "title": "Summary of campus-level scores to the service center",
   "read_on": "2026-12-09",
   "rule_id": "R-TX-APR-129",
   "citation": "19 TAC §150.1008(b); §150.1027(b)"
  },
  "says": "A draft for a person to check: for each campus, how many dimension ratings were given at each level in summatives shared this cycle. The manner the commissioner prescribes was not read. Pause and confirm the format before it is submitted.",
  "cycle": "2025-26",
  "allowed": true,
  "campuses": [
   {
    "kind": "Teacher",
    "campus": "Riverbend Elementary",
    "levels": [
     {
      "level": "Accomplished",
      "ratings": 3
     },
     {
      "level": "Proficient",
      "ratings": 12
     },
     {
      "level": "Developing",
      "ratings": 1
     }
    ],
    "appraisals": 1
   }
  ]
 },
 "elevate_curriculum": {
  "says": "Standards and adopted materials come from Teaching and Learning, as the district loaded and adopted them. They are context for learning, never a rating criterion.",
  "allowed": true,
  "materials": [
   {
    "id": "2c04b0ec-207e-4f9e-a02f-2979d52e5663",
    "kind": "assessment",
    "title": "Unit 2 check",
    "subject": "Mathematics",
    "grade_levels": [
     "7"
    ],
    "sboe_approved": true
   },
   {
    "id": "fc581837-f69b-4b05-bb01-85050573f34e",
    "kind": "unit",
    "title": "Unit 2: Proportional relationships",
    "subject": "Mathematics",
    "grade_levels": [
     "7"
    ],
    "sboe_approved": true
   }
  ],
  "standards": [
   {
    "id": "f8669606-e32e-4a7f-a447-ca00c54aba12",
    "code": "DB.1",
    "grade": "HS",
    "subject": "Science",
    "framework": "Demo standards",
    "statement": "Demo: explains how cells carry out life processes (synthetic)"
   },
   {
    "id": "2503711c-dd85-43db-9916-fb48f5c05983",
    "code": "DE6.1",
    "grade": "6",
    "subject": "English",
    "framework": "Demo standards",
    "statement": "Demo: supports a claim with text evidence (synthetic)"
   },
   {
    "id": "9ae962ad-f4a0-4116-899d-fb690e1309e5",
    "code": "DH.1",
    "grade": "HS",
    "subject": "Social Studies",
    "framework": "Demo standards",
    "statement": "Demo: explains causes of a historical event (synthetic)"
   },
   {
    "id": "86c55e4f-727c-4a52-88b9-b55f5f44d117",
    "code": "DM3.1",
    "grade": "3",
    "subject": "Mathematics",
    "framework": "Demo standards",
    "statement": "Demo: adds and subtracts within 1,000 (synthetic)"
   },
   {
    "id": "d69b7a80-d5a4-4f46-a7e6-c68016f60831",
    "code": "DM3.2",
    "grade": "3",
    "subject": "Mathematics",
    "framework": "Demo standards",
    "statement": "Demo: represents fractions on a number line (synthetic)"
   },
   {
    "id": "6c5ac9a9-32b8-4865-b28f-e8e7fa8a9841",
    "code": "DM7.1",
    "grade": "7",
    "subject": "Mathematics",
    "framework": "Demo standards",
    "statement": "Demo: solves proportional relationships (synthetic)"
   },
   {
    "id": "d6cad91b-224b-465b-864b-246e561e8e78",
    "code": "DM7.2",
    "grade": "7",
    "subject": "Mathematics",
    "framework": "Demo standards",
    "statement": "Demo: writes and solves one-variable equations (synthetic)"
   },
   {
    "id": "7092fedf-4b13-4066-a26c-1ac981e81412",
    "code": "DR3.1",
    "grade": "3",
    "subject": "Reading",
    "framework": "Demo standards",
    "statement": "Demo: retells a story's key events in order (synthetic)"
   }
  ]
 },
 "elevate_suggestions": {
  "ai": "never",
  "says": "Suggestions only. Nothing is filed, rated or shared until you accept it, and accepting never overwrites what you wrote. Each says whether rules or a named model made it.",
  "allowed": true,
  "decided": 0,
  "pending": []
 },
 "elevate_report": {
  "role": "Teacher",
  "cycle": "2025-26",
  "goals": [],
  "scope": "Full",
  "campus": "Riverbend Elementary",
  "growth": {
   "code": "SP",
   "level": "Proficient",
   "rationale": "Fifteen of twenty-two students met the unit growth target across the year. (demo)",
   "expectation": "At expectations"
  },
  "allowed": true,
  "changed": [],
  "ratings": [
   {
    "code": "1.1",
    "name": "Standards and Alignment",
    "level": "Proficient",
    "domain": "Planning",
    "rationale": "From the evidence reviewed at the end of year conference. (demo)",
    "not_applicable": false
   },
   {
    "code": "1.2",
    "name": "Data and Assessment",
    "level": "Proficient",
    "domain": "Planning",
    "rationale": "From the evidence reviewed at the end of year conference. (demo)",
    "not_applicable": false
   },
   {
    "code": "1.3",
    "name": "Knowledge of Students",
    "level": "Proficient",
    "domain": "Planning",
    "rationale": "From the evidence reviewed at the end of year conference. (demo)",
    "not_applicable": false
   },
   {
    "code": "1.4",
    "name": "Activities",
    "level": "Proficient",
    "domain": "Planning",
    "rationale": "From the evidence reviewed at the end of year conference. (demo)",
    "not_applicable": false
   },
   {
    "code": "2.1",
    "name": "Achieving Expectations",
    "level": "Proficient",
    "domain": "Instruction",
    "rationale": "From the evidence reviewed at the end of year conference. (demo)",
    "not_applicable": false
   },
   {
    "code": "2.2",
    "name": "Content Knowledge and Expertise",
    "level": "Accomplished",
    "domain": "Instruction",
    "rationale": "From the evidence reviewed at the end of year conference. (demo)",
    "not_applicable": false
   },
   {
    "code": "2.3",
    "name": "Communication",
    "level": "Proficient",
    "domain": "Instruction",
    "rationale": "From the evidence reviewed at the end of year conference. (demo)",
    "not_applicable": false
   },
   {
    "code": "2.4",
    "name": "Differentiation",
    "level": "Proficient",
    "domain": "Instruction",
    "rationale": "From the evidence reviewed at the end of year conference. (demo)",
    "not_applicable": false
   },
   {
    "code": "2.5",
    "name": "Monitor and Adjust",
    "level": "Developing",
    "domain": "Instruction",
    "rationale": "From the evidence reviewed at the end of year conference. (demo)",
    "not_applicable": false
   },
   {
    "code": "3.1",
    "name": "Classroom Environment, Routines and Procedures",
    "level": "Proficient",
    "domain": "Learning Environment",
    "rationale": "From the evidence reviewed at the end of year conference. (demo)",
    "not_applicable": false
   },
   {
    "code": "3.2",
    "name": "Managing Student Behavior",
    "level": "Proficient",
    "domain": "Learning Environment",
    "rationale": "From the evidence reviewed at the end of year conference. (demo)",
    "not_applicable": false
   },
   {
    "code": "3.3",
    "name": "Classroom Culture",
    "level": "Accomplished",
    "domain": "Learning Environment",
    "rationale": "From the evidence reviewed at the end of year conference. (demo)",
    "not_applicable": false
   },
   {
    "code": "4.1",
    "name": "Professional Demeanor and Ethics",
    "level": "Accomplished",
    "domain": "Professional Practices and Responsibilities",
    "rationale": "From the evidence reviewed at the end of year conference. (demo)",
    "not_applicable": false
   },
   {
    "code": "4.2",
    "name": "Goal Setting",
    "level": "Proficient",
    "domain": "Professional Practices and Responsibilities",
    "rationale": "From the evidence reviewed at the end of year conference. (demo)",
    "not_applicable": false
   },
   {
    "code": "4.3",
    "name": "Professional Development",
    "level": "Proficient",
    "domain": "Professional Practices and Responsibilities",
    "rationale": "From the evidence reviewed at the end of year conference. (demo)",
    "not_applicable": false
   },
   {
    "code": "4.4",
    "name": "School Community Involvement",
    "level": "Proficient",
    "domain": "Professional Practices and Responsibilities",
    "rationale": "From the evidence reviewed at the end of year conference. (demo)",
    "not_applicable": false
   }
  ],
  "results": [
   {
    "met": 15,
    "period": "Last school year, units 1 to 8",
    "measure": "Grade-level unit assessments (demo)",
    "students": 22
   }
  ],
  "employee": "Demo Teacher",
  "appraiser": "Maya Ellison (synthetic)",
  "closed_at": "2026-05-20T00:00:00-05:00",
  "framework": {
   "name": "Texas Teacher Evaluation and Support System",
   "short": "T-TESS",
   "version": "2016",
   "fingerprint": "3e75b5fd62a26c6d0696ce3c87aedae39b85370efde4110fc15b4098042defbb"
  },
  "responses": [],
  "fingerprint": "3ca68799c666124e28f3ba8b1425520be727a3d2396f9d751748ffbc85c6026a",
  "confidential": "Confidential. A document evaluating the performance of a teacher or administrator is not subject to disclosure under the Public Information Act (Educ. Code 21.355(a)).",
  "acknowledged_at": "2026-05-14T00:00:00-05:00",
  "summative_shared_at": "2026-05-12T00:00:00-05:00"
 },
 "elevate_roles": [
  "employee",
  "appraiser",
  "coach",
  "lead",
  "instruction",
  "office"
 ],
 "elevate_home": {
  "name": "Dr. Alicia Grant (synthetic)",
  "cycle": {
   "ends": "2027-06-15",
   "name": "2026-27",
   "starts": "2026-08-01"
  },
  "roles": [
   "employee",
   "appraiser",
   "coach",
   "lead",
   "instruction",
   "office"
  ],
  "today": "2026-12-11",
  "allowed": true,
  "employee": {
   "steps": [
    {
     "due": "2026-12-11",
     "who": "Employee",
     "what": "Window to answer, or ask for a second appraisal of, the formal observation of 2026-11-21",
     "status": "Open"
    },
    {
     "due": "2027-05-06",
     "who": "Appraiser and employee",
     "what": "End-of-year conference",
     "status": "Open"
    }
   ],
   "coaches": [
    "Hollis Grant"
   ],
   "plan_due": 2,
   "plan_open": 3,
   "to_answer": [
    {
     "id": "e1e00000-0000-0000-0000-0000000000a5",
     "kind": "Coaching conversation",
     "observer": "Hollis Grant",
     "shared_at": "2026-12-06T09:40:00-06:00"
    },
    {
     "id": "e1e00000-0000-0000-0000-0000000000a2",
     "kind": "Walkthrough",
     "observer": "Maya Ellison (synthetic)",
     "shared_at": "2026-12-03T09:40:00-06:00"
    }
   ],
   "evaluation": {
    "id": "e1e00000-0000-0000-0000-0000000000e1",
    "status": "In progress",
    "appraiser": "Maya Ellison (synthetic)",
    "framework": "T-TESS, version 2016"
   },
   "goals_to_agree": 1,
   "to_acknowledge": null
  },
  "target_days": 5,
  "lead": {
   "total": 4,
   "overdue": 3,
   "campuses": [
    "Riverbend Elementary"
   ],
   "by_status": {
    "Assigned": 2,
    "In progress": 2
   },
   "by_appraiser": [
    {
     "mine": false,
     "overdue": 2,
     "appraiser": "Carmen Ruiz (synthetic)",
     "appraisals": 2
    },
    {
     "mine": true,
     "overdue": 1,
     "appraiser": "Maya Ellison (synthetic)",
     "appraisals": 2
    }
   ],
   "visits_shared_30": 3
  },
  "appraiser": {
   "queue": [
    {
     "due": "2026-10-01",
     "what": "Goal-setting and professional development plan approved",
     "status": "Overdue",
     "employee": "Jordan Patel (synthetic)",
     "evaluation": "f072f102-3d04-42d3-84db-73c7a94a90d2",
     "observation": null
    },
    {
     "due": "2026-12-09",
     "what": "Share feedback: walkthrough",
     "status": "Past the district target",
     "employee": "Demo Teacher",
     "evaluation": null,
     "observation": "e1e00000-0000-0000-0000-0000000000a3"
    },
    {
     "due": "2026-12-11",
     "what": "Post-conference for the formal observation of 2026-11-21",
     "status": "Due soon",
     "employee": "Demo Teacher",
     "evaluation": "e1e00000-0000-0000-0000-0000000000e1",
     "observation": null
    },
    {
     "due": "2026-12-16",
     "what": "Conference: post-conference",
     "status": "Scheduled",
     "employee": "Demo Teacher",
     "evaluation": "e1e00000-0000-0000-0000-0000000000e1",
     "observation": null
    }
   ],
   "drafts": 1,
   "people": 2,
   "overdue": 1,
   "due_soon": 1,
   "conferences": 1,
   "drafts_late": 1,
   "awaiting_ack": 0
  },
  "coach": {
   "teachers": [
    {
     "days": null,
     "focus": "Small-group reading routines (demo)",
     "since": "2026-11-01",
     "drafts": 0,
     "employee": "Lena Ortiz (synthetic)",
     "plan_open": 0,
     "last_visit": null,
     "employee_id": "d1000000-0000-0000-0000-000000000005"
    },
    {
     "days": 5,
     "focus": "Midpoint checks in math (demo)",
     "since": "2026-11-01",
     "drafts": 0,
     "employee": "Demo Teacher",
     "plan_open": 3,
     "last_visit": "2026-12-06T09:40:00-06:00",
     "employee_id": "d0000000-0000-0000-0000-000000000012"
    }
   ]
  },
  "office": {
   "total": 11,
   "coaching": 2,
   "by_status": {
    "Assigned": 9,
    "In progress": 2
   },
   "can_manage": true,
   "overdue_steps": 10,
   "measures_waiting": 0,
   "second_appraisals": 0,
   "appraisals_overdue": 10,
   "calendar_not_given": 0,
   "frameworks_waiting": 1,
   "orientation_needed": 0
  },
  "instruction": {
   "campuses": [
    {
     "campus": "Founders High",
     "appraisals": 3,
     "visits_shared_30": 0
    },
    {
     "campus": "Lakeview Middle",
     "appraisals": 4,
     "visits_shared_30": 0
    },
    {
     "campus": "Riverbend Elementary",
     "appraisals": 4,
     "visits_shared_30": 3
    }
   ]
  }
 }
};
