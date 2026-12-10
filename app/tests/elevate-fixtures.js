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
  "today": "2026-12-09",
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
  "note": "The steps are the ones this system records. How many visits and which conferences your district requires, and by when, come from the adopted rule and district policy: pause and confirm.",
  "role": "employee",
  "cycle": "2026-27",
  "goals": [
   {
    "by": "Demo Teacher",
    "id": "005911bf-5f1d-4a09-a0fb-0e36c25ab5fa",
    "kind": "Professional growth",
    "status": "Agreed",
    "measure": "Lesson plans; evidence from visits",
    "agreed_at": "2026-09-05T09:40:00-05:00",
    "statement": "Plan a check for understanding into every math lesson and act on what it shows the same day. (demo)",
    "reflection": null
   },
   {
    "by": "Demo Teacher",
    "id": "064c5d00-9b40-4416-9c23-c092471fd09a",
    "kind": "Student growth",
    "status": "Draft",
    "measure": "The district's growth measure for grade 3 math; not yet connected",
    "agreed_at": null,
    "statement": "Students in my two math sections grow from their fall baseline on the district's chosen measure. (demo)",
    "reflection": null
   }
  ],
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
  "campus": "Riverbend Elementary",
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
    "shared_at": "2026-12-01T09:40:00-06:00",
    "started_at": "2026-11-30T09:40:00-06:00",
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
    "shared_at": "2026-11-22T09:40:00-06:00",
    "started_at": "2026-11-19T09:40:00-06:00",
    "in_appraisal": true,
    "in_appraisal_reason": null
   }
  ],
  "allowed": true,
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
        "id": "60ff7d92-a901-4f36-abbe-9e6a6f5b9147",
        "also": [],
        "body": "Six practice sheets collected at the door: four correct throughout, two with the same error in the tens place. (demo)",
        "mine": false,
        "draft": false,
        "visit": "e1e00000-0000-0000-0000-0000000000a1",
        "counts": true,
        "source": "Student work",
        "noted_at": "2026-11-19T21:01:50.416613-06:00",
        "visit_kind": "Formal observation"
       },
       {
        "id": "f12ebfd3-6937-4285-b460-742d2d74a258",
        "also": [
         "2.5"
        ],
        "body": "Exit tickets from the week after the formal visit, sorted by error, with the small groups I formed from them. (demo)",
        "mine": true,
        "draft": null,
        "visit": null,
        "counts": true,
        "source": "Teacher-provided evidence",
        "noted_at": "2026-11-26T09:40:00-06:00",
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
        "id": "30d2d232-b279-4466-b607-082e70e0ed85",
        "also": [
         "3.1"
        ],
        "body": "Four tables finished the practice set by minute 30 and had no next task until minute 41. (demo)",
        "mine": false,
        "draft": false,
        "visit": "e1e00000-0000-0000-0000-0000000000a1",
        "counts": true,
        "source": "Direct observation",
        "noted_at": "2026-11-19T21:01:50.416613-06:00",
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
        "id": "420dc7b4-f207-4285-87ba-1691f5c2fa1d",
        "also": [
         "2.5"
        ],
        "body": "Teacher: \"Tell me how you knew to regroup.\" Student: \"There were not enough ones, so I traded a ten.\" Two of three students asked used the place value chart. (demo)",
        "mine": false,
        "draft": false,
        "visit": "e1e00000-0000-0000-0000-0000000000a1",
        "counts": true,
        "source": "Direct observation",
        "noted_at": "2026-11-19T21:01:50.416613-06:00",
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
        "id": "420dc7b4-f207-4285-87ba-1691f5c2fa1d",
        "also": [
         "2.2"
        ],
        "body": "Teacher: \"Tell me how you knew to regroup.\" Student: \"There were not enough ones, so I traded a ten.\" Two of three students asked used the place value chart. (demo)",
        "mine": false,
        "draft": false,
        "visit": "e1e00000-0000-0000-0000-0000000000a1",
        "counts": true,
        "source": "Direct observation",
        "noted_at": "2026-11-19T21:01:50.416613-06:00",
        "visit_kind": "Formal observation"
       },
       {
        "id": "f12ebfd3-6937-4285-b460-742d2d74a258",
        "also": [
         "1.2"
        ],
        "body": "Exit tickets from the week after the formal visit, sorted by error, with the small groups I formed from them. (demo)",
        "mine": true,
        "draft": null,
        "visit": null,
        "counts": true,
        "source": "Teacher-provided evidence",
        "noted_at": "2026-11-26T09:40:00-06:00",
        "visit_kind": null
       },
       {
        "id": "a9dd34e6-1c57-43d1-8bbf-96482c5f71bd",
        "also": [],
        "body": "At the midpoint every pair held up one equivalent set; the teacher noted three pairs on a clipboard. (demo)",
        "mine": false,
        "draft": false,
        "visit": "e1e00000-0000-0000-0000-0000000000a2",
        "counts": false,
        "source": "Direct observation",
        "noted_at": "2026-11-30T21:01:50.416613-06:00",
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
        "id": "30d2d232-b279-4466-b607-082e70e0ed85",
        "also": [
         "2.1"
        ],
        "body": "Four tables finished the practice set by minute 30 and had no next task until minute 41. (demo)",
        "mine": false,
        "draft": false,
        "visit": "e1e00000-0000-0000-0000-0000000000a1",
        "counts": true,
        "source": "Direct observation",
        "noted_at": "2026-11-19T21:01:50.416613-06:00",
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
        "id": "751c83c7-f583-42c3-b7fc-6fc82b6adcd4",
        "also": [],
        "body": "Two students settled a disagreement about one-half and two-fourths with fraction strips, without asking the teacher. (demo)",
        "mine": false,
        "draft": false,
        "visit": "e1e00000-0000-0000-0000-0000000000a2",
        "counts": false,
        "source": "Direct observation",
        "noted_at": "2026-11-30T21:01:50.416613-06:00",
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
    "at": "2026-12-01T09:40:00-06:00",
    "by": "Maya Ellison (synthetic)",
    "kind": "Visit shared",
    "detail": "Walkthrough (formative coaching) shared with the employee."
   },
   {
    "at": "2026-11-26T09:40:00-06:00",
    "by": "Demo Teacher",
    "kind": "Evidence added",
    "detail": "Teacher-provided evidence added by the employee."
   },
   {
    "at": "2026-11-23T09:40:00-06:00",
    "by": "Demo Teacher",
    "kind": "Employee answered",
    "detail": "The employee answered a visit."
   },
   {
    "at": "2026-11-22T09:40:00-06:00",
    "by": "Maya Ellison (synthetic)",
    "kind": "Visit shared",
    "detail": "Formal observation (formal appraisal) shared with the employee."
   },
   {
    "at": "2026-09-05T09:40:00-05:00",
    "by": "Maya Ellison (synthetic)",
    "kind": "Conference held",
    "detail": "Goal setting"
   },
   {
    "at": "2026-09-05T09:40:00-05:00",
    "by": "Maya Ellison (synthetic)",
    "kind": "Goal agreed",
    "detail": "Plan a check for understanding into every math lesson. (demo)"
   },
   {
    "at": "2026-08-21T09:40:00-05:00",
    "by": "Caleb Nguyen",
    "kind": "Assigned",
    "detail": "Assigned under T-TESS, version 2016 (demo)."
   }
  ],
  "unfiled": [],
  "employee": "Demo Teacher",
  "may_mark": false,
  "appraiser": "Maya Ellison (synthetic)",
  "closed_at": null,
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
    "at": "2026-11-23T09:40:00-06:00",
    "body": "Thank you. The chart was new that week. I have started the whiteboard check at the midpoint and would like to see Ms. Alvarez's class. (demo)",
    "visit": "e1e00000-0000-0000-0000-0000000000a1"
   }
  ],
  "cycle_ends": "2027-06-15",
  "role_label": "Teacher",
  "conferences": [
   {
    "id": "490facc4-fbf5-4a2c-ba4c-c66abd2f3234",
    "kind": "Goal setting",
    "notes": "Agreed the professional growth goal. The student growth goal waits for the district's measure. (demo)",
    "held_at": "2026-09-05T09:40:00-05:00",
    "scheduled_at": null
   },
   {
    "id": "3506c718-6076-4555-8285-b571b3824191",
    "kind": "Post-conference",
    "notes": null,
    "held_at": null,
    "scheduled_at": "2026-12-14T15:40:00-06:00"
   }
  ],
  "employee_id": "d0000000-0000-0000-0000-000000000012",
  "acknowledged_at": null,
  "summative_shared_at": null
 },
 "elevate_command_center": {
  "today": "2026-12-09",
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
    "last_visit": "2026-12-02T09:40:00-06:00",
    "role_label": "Teacher",
    "late_drafts": 1,
    "goals_to_agree": 1,
    "coaching_visits": 1,
    "next_conference": "2026-12-14T15:40:00-06:00",
    "appraisal_visits": 1
   },
   {
    "id": "80ea5cc5-3592-44e7-9062-1df62517ec27",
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
    "at": "2026-12-14T15:40:00-06:00",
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
  "today": "2026-12-09",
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
    "started_at": "2026-12-02T09:40:00-06:00",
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
    "shared_at": "2026-12-01T09:40:00-06:00",
    "started_at": "2026-11-30T09:40:00-06:00",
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
    "shared_at": "2026-11-22T09:40:00-06:00",
    "started_at": "2026-11-19T09:40:00-06:00",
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
    "id": "2321548d-a257-4a33-a55b-0c163d0d49cc",
    "body": "Students copied labels from the textbook diagram onto a worksheet. (demo)",
    "codes": [],
    "source": "Direct observation",
    "context": null,
    "noted_at": "2026-12-02T21:01:50.416613-06:00",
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
   "updated_at": "2026-12-09T21:01:50.416613-06:00",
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
  "started_at": "2026-12-02T09:40:00-06:00",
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
    "id": "5c70d4ef-afd5-4161-a448-bdfdb669834b",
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
    "id": "b5b424bc-3bbf-4f5d-bd89-3452a9ffbf14",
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
    "id": "24438548-a8be-495b-86ad-566ae5a25cd6",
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
  "today": "2026-12-09",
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
    "note": "The five standards and their indicators are loaded. The performance levels were not read from the published rubric, so nothing can be rated with it yet: pause and confirm. A district that needs it now builds a local copy and enters the levels from the rubric itself.",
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
    "approved_at": "2026-02-12T09:40:00-06:00",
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
  "today": "2026-12-09",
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
    "id": "a0c3cef8-4569-4dd4-9958-5937dfac766b",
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
    "id": "914e05bf-1f02-425f-a4a6-34f4c791691c",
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
    "id": "07c8a251-5a2d-4b4d-a589-d69c774fc0c1",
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
    "id": "5b4f2d45-0986-42fc-b263-7d85ac0cd69c",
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
    "id": "0ccbe2ef-f3b8-489c-945e-00f11f0751b3",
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
    "id": "74b459cb-f4f8-44de-a40b-e249ee17954c",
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
    "id": "74988bad-0f6e-4643-a5b0-731be78d6e08",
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
    "id": "80ea5cc5-3592-44e7-9062-1df62517ec27",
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
    "id": "2ebbf181-2527-4289-b3d7-977a807479e6",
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
    "id": "40fd99e2-ef37-4271-af25-5e7700289dde",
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
    "id": "93d8d91a-e08d-4976-85ab-e037ac611d65",
    "person": "Carmen Ruiz (synthetic)",
    "current": true,
    "assigned": 2,
    "framework": "T-TESS",
    "credential": "T-TESS appraiser certificate (demo)",
    "expires_on": null,
    "certified_on": "2025-10-15"
   },
   {
    "id": "522a18f3-4fe9-4764-884c-18250433fbee",
    "person": "Marcus Webb (synthetic)",
    "current": true,
    "assigned": 4,
    "framework": "T-TESS",
    "credential": "T-TESS appraiser certificate (demo)",
    "expires_on": null,
    "certified_on": "2025-01-08"
   },
   {
    "id": "fdff2e47-68b8-4866-b634-92faeee79c2a",
    "person": "Maya Ellison (synthetic)",
    "current": true,
    "assigned": 2,
    "framework": "T-TESS",
    "credential": "T-TESS appraiser certificate (demo)",
    "expires_on": null,
    "certified_on": "2025-01-08"
   },
   {
    "id": "95fe6aa3-e780-4744-a4ba-2ab9945faebc",
    "person": "Renee Castillo (synthetic)",
    "current": true,
    "assigned": 3,
    "framework": "T-TESS",
    "credential": "T-TESS appraiser certificate (demo)",
    "expires_on": null,
    "certified_on": "2025-01-08"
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
  "allowed": true,
  "sources": [
   {
    "id": "tec-21.351",
    "url": "https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm",
    "kind": "Statute",
    "read": null,
    "says": "TEA names it as the basis of the commissioner's recommended teacher appraisal system. The section itself was not read in this build. Pause and confirm.",
    "sort": 10,
    "title": "Recommended appraisal process and performance criteria",
    "status": "In effect",
    "read_on": null,
    "citation": "Educ. Code § 21.351",
    "applies_to": "Teachers"
   },
   {
    "id": "tec-21.352",
    "url": "https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm",
    "kind": "Statute",
    "read": null,
    "says": "19 TAC 150.1001 says a district that uses a local system follows this section. The section itself was not read in this build. Pause and confirm.",
    "sort": 11,
    "title": "Local role in the appraisal process",
    "status": "In effect",
    "read_on": null,
    "citation": "Educ. Code § 21.352",
    "applies_to": "Teachers"
   },
   {
    "id": "tec-21.354",
    "url": "https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm",
    "kind": "Statute",
    "read": null,
    "says": "TEA names it as the basis of administrator appraisal. The section itself was not read in this build. Pause and confirm.",
    "sort": 12,
    "title": "Appraisal of certain administrators",
    "status": "In effect",
    "read_on": null,
    "citation": "Educ. Code § 21.354",
    "applies_to": "Principals and other administrators"
   },
   {
    "id": "tec-21.3541",
    "url": "https://statutes.capitol.texas.gov/Docs/ED/htm/ED.21.htm",
    "kind": "Statute",
    "read": null,
    "says": "Not read in this build. Pause and confirm.",
    "sort": 13,
    "title": "Appraisal and professional development system for principals",
    "status": "In effect",
    "read_on": null,
    "citation": "Educ. Code § 21.3541",
    "applies_to": "Principals"
   },
   {
    "id": "tac-150-aa",
    "url": "https://tea.texas.gov/laws-and-rules/texas-administrative-code/19-tac-chapter-150",
    "kind": "Adopted rule",
    "read": "The list of sections and their titles on TEA's chapter page. The text of each section was not read.",
    "says": "Eight sections: general provisions, assessment of performance, appraisals and conferences, response and appeals, appraiser qualifications, orientation, alternatives, submissions. No date or count from them is in the system.",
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
    "url": "https://tea.texas.gov/laws-and-rules/texas-administrative-code/19-tac-chapter-150",
    "kind": "Adopted rule",
    "read": "The list of sections and their titles on TEA's chapter page. The text of each section was not read.",
    "says": "Section 150.1028 treats campus administrators other than principals separately, so a principal framework is never applied to an assistant principal on its own.",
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
    "url": "https://tea.texas.gov/laws-and-rules/texas-administrative-code/19-tac-chapter-150",
    "kind": "Adopted rule",
    "read": "The list of sections and their titles on TEA's chapter page. The text of each section was not read.",
    "says": "Not built. A designation system is separate from the appraisal framework; no designation is predicted or awarded here.",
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
   "opened_at": "2026-11-23T09:40:00-06:00"
  },
  "role": "self",
  "says": "A record of learning says the learning took place. It is not evidence that practice changed: that shows up in visits and evidence, and only the appraiser judges it.",
  "goals": [],
  "items": [
   {
    "id": "18beeccd-9ed6-4ee5-8740-bad8b3648282",
    "code": "2.4",
    "goal": null,
    "need": "A second first explanation, with blocks, for the students the first one did not reach. (demo)",
    "action": "Co-teach the first ten minutes on Thursday with the coach.",
    "due_on": "2026-12-12",
    "sample": true,
    "status": "Planned",
    "added_by": "Hollis Grant",
    "learning": [],
    "resource": null,
    "came_from": "Feedback on a visit",
    "dimension": "Differentiation",
    "suggested": [
     {
      "id": "4fff24c6-903f-4aa3-83ef-e2994e4b7277",
      "url": null,
      "why": "Filed under 2.4",
      "kind": "PLC protocol",
      "title": "Looking at student work: a PLC protocol",
      "source": "District curriculum office (demo)"
     },
     {
      "id": "e0f8308c-9285-4d94-bbb1-05d764fc7e55",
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
    "id": "8d883b45-5f5f-43a7-a01f-4f6737375b29",
    "code": "2.5",
    "goal": null,
    "need": "Check every table at the midpoint before moving on. (demo)",
    "action": "Whiteboards at the midpoint every math lesson for three weeks.",
    "due_on": "2026-12-19",
    "sample": true,
    "status": "In progress",
    "added_by": "Demo Teacher",
    "learning": [
     {
      "kind": "Attended",
      "title": "Checks for understanding that reach every student",
      "on_date": "2026-11-27"
     },
     {
      "kind": "Attended",
      "title": "Whiteboards at the midpoint: twenty minutes in a grade 5 math class",
      "on_date": "2026-11-30"
     }
    ],
    "resource": {
     "id": "ce1d3ff9-181a-4ac5-bf7c-236ca8d69287",
     "url": null,
     "kind": "Observation of a colleague",
     "title": "Whiteboards at the midpoint: twenty minutes in a grade 5 math class"
    },
    "came_from": "Feedback on a visit",
    "dimension": "Monitor and Adjust",
    "suggested": [
     {
      "id": "4260958e-364b-46fe-aed6-89cd0889b640",
      "url": null,
      "why": "Filed under 2.5",
      "kind": "Workshop",
      "title": "Checks for understanding that reach every student",
      "source": "District curriculum office (demo)"
     },
     {
      "id": "ce1d3ff9-181a-4ac5-bf7c-236ca8d69287",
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
    "id": "2eaa6a4d-1735-4f21-9a05-81b80eacb8c3",
    "code": "1.2",
    "goal": "005911bf-5f1d-4a09-a0fb-0e36c25ab5fa",
    "need": "Plan the check for understanding before the lesson, not during it. (demo)",
    "action": "Write the midpoint question into each lesson plan on Sunday.",
    "due_on": "2026-12-30",
    "sample": true,
    "status": "Planned",
    "added_by": "Maya Ellison (synthetic)",
    "learning": [],
    "resource": {
     "id": "4fff24c6-903f-4aa3-83ef-e2994e4b7277",
     "url": null,
     "kind": "PLC protocol",
     "title": "Looking at student work: a PLC protocol"
    },
    "came_from": "A goal",
    "dimension": "Data and Assessment",
    "suggested": [
     {
      "id": "4260958e-364b-46fe-aed6-89cd0889b640",
      "url": null,
      "why": "Filed under 1.2",
      "kind": "Workshop",
      "title": "Checks for understanding that reach every student",
      "source": "District curriculum office (demo)"
     },
     {
      "id": "4fff24c6-903f-4aa3-83ef-e2994e4b7277",
      "url": null,
      "why": "Filed under 1.2",
      "kind": "PLC protocol",
      "title": "Looking at student work: a PLC protocol",
      "source": "District curriculum office (demo)"
     },
     {
      "id": "ce1d3ff9-181a-4ac5-bf7c-236ca8d69287",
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
  "today": "2026-12-09",
  "closed": [],
  "people": [],
  "allowed": true,
  "coaches": [
   {
    "ends": null,
    "name": "Hollis Grant",
    "focus": "Midpoint checks in math (demo)",
    "starts": "2026-10-30"
   }
  ],
  "employee": {
   "id": "d0000000-0000-0000-0000-000000000012",
   "name": "Demo Teacher",
   "title": "Teacher, Grade 3"
  },
  "learning": [
   {
    "id": "26e8465a-ad67-4fda-b7ca-ac43cb5015a9",
    "kind": "Attended",
    "note": null,
    "hours": 0.5,
    "title": "Whiteboards at the midpoint: twenty minutes in a grade 5 math class",
    "sample": true,
    "on_date": "2026-11-30",
    "resource": "ce1d3ff9-181a-4ac5-bf7c-236ca8d69287",
    "plan_item": "8d883b45-5f5f-43a7-a01f-4f6737375b29"
   },
   {
    "id": "2760541b-2c40-4aa3-92c6-a7252afb5e08",
    "kind": "Attended",
    "note": "Campus professional learning day. (demo)",
    "hours": 3,
    "title": "Checks for understanding that reach every student",
    "sample": true,
    "on_date": "2026-11-27",
    "resource": "4260958e-364b-46fe-aed6-89cd0889b640",
    "plan_item": "8d883b45-5f5f-43a7-a01f-4f6737375b29"
   },
   {
    "id": "dfb19a04-e6a9-45bf-9dfc-a0240715bfca",
    "kind": "Completed",
    "note": "Recorded from the academy's sign-in sheet. (demo)",
    "hours": 6,
    "title": "Regional math academy, session 2",
    "sample": true,
    "on_date": "2026-10-10",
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
    "id": "4260958e-364b-46fe-aed6-89cd0889b640",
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
    "review_on": "2027-05-23",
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
    "published_on": "2026-05-23",
    "accessibility": "Recorded with captions"
   },
   {
    "id": "30a30937-5eae-4464-937c-3923abf0ba5a",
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
    "review_on": null,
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
    "id": "eb1d7aaf-3c3e-42fb-a553-c0593064f68b",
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
    "review_on": "2026-11-29",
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
      "id": "b5b424bc-3bbf-4f5d-bd89-3452a9ffbf14",
      "name": "Adopted materials taught as designed"
     }
    ],
    "review_due": true,
    "description": "How to prepare a lesson from the district's adopted math materials so it is taught at its intended rigor. (demo)",
    "published_on": null,
    "accessibility": null
   },
   {
    "id": "4fff24c6-903f-4aa3-83ef-e2994e4b7277",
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
    "review_on": null,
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
    "id": "e0f8308c-9285-4d94-bbb1-05d764fc7e55",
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
    "review_on": null,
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
    "published_on": "2025-11-04",
    "accessibility": "Captions and transcripts"
   },
   {
    "id": "ce1d3ff9-181a-4ac5-bf7c-236ca8d69287",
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
    "review_on": null,
    "dimensions": [],
    "priorities": [
     {
      "id": "5c70d4ef-afd5-4161-a448-bdfdb669834b",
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
    "id": "5c70d4ef-afd5-4161-a448-bdfdb669834b",
    "name": "Every student shows their thinking, every lesson"
   },
   {
    "id": "b5b424bc-3bbf-4f5d-bd89-3452a9ffbf14",
    "name": "Adopted materials taught as designed"
   },
   {
    "id": "24438548-a8be-495b-86ad-566ae5a25cd6",
    "name": "Small-group reading in every K-2 room"
   }
  ]
 },
 "elevate_coaches": {
  "today": "2026-12-09",
  "allowed": true,
  "coaching": [
   {
    "id": "16521fc7-78d0-47c1-8c68-406ad6c38b0c",
    "ends": null,
    "coach": "Hollis Grant",
    "focus": "Midpoint checks in math (demo)",
    "starts": "2026-10-30",
    "visits": 1,
    "current": true,
    "employee": "Demo Teacher"
   },
   {
    "id": "a6a4ef70-7c92-4689-909f-5f93ed3eb074",
    "ends": null,
    "coach": "Hollis Grant",
    "focus": "Small-group reading routines (demo)",
    "starts": "2026-10-30",
    "visits": 0,
    "current": true,
    "employee": "Lena Ortiz (synthetic)"
   }
  ],
  "can_assign": true,
  "visits_to_appraiser": "no"
 }
};
