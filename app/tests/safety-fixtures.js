// Recorded by scripts/safety-fixtures.mjs from the demo district. Do not edit by hand.
export const SAFETY = {
 "ss_today": {
  "can": {
   "setup": true,
   "grants": true,
   "calendar": true
  },
  "term": "Fall",
  "year": "2026-27",
  "today": "2026-12-17",
  "campuses": [
   {
    "name": "Founders High (demo)",
    "team": {
     "members": 0,
     "has_team": false,
     "untrained": 0
    },
    "doors": {
     "week": {
      "by": "Eli Navarro",
      "day": "2026-12-15",
      "week": "2026-12-14",
      "state": "Inspected",
      "failed": 1,
      "reason": null,
      "checked": 9,
      "entered": "2026-12-15",
      "noted_by": null,
      "noted_on": null,
      "inspection": "42ef13a7-455d-49cf-bb0a-8b4a97bf8738"
     },
     "doors": 9,
     "to_recheck": 0,
     "not_numbered": 0,
     "open_reports": 1,
     "recheck_late": 0,
     "weeks_without": 1
    },
    "plans": {
     "site_plan": null,
     "campus_plan": null,
     "spaces_open": 1
    },
    "campus": "5c5e8bca-0e0c-4cb6-810d-34fda64a9bca",
    "drills": {
     "next": null,
     "to_log": 0,
     "overdue": 0,
     "due_soon": 1,
     "followups": 0
    },
    "events": {
     "next": {
      "id": "4444f0f9-4a30-4c33-8239-45f3edb0763f",
      "note": "Sample data",
      "state": "Needs work",
      "title": "Homecoming football game (sample)",
      "venue": "District stadium (sample)",
      "campus": "5c5e8bca-0e0c-4cb6-810d-34fda64a9bca",
      "status": "Planned",
      "attended": null,
      "event_on": "2026-12-27",
      "expected": 3200,
      "officers": 2,
      "problems": [
       "2 of 4 uniformed officers assigned"
      ],
      "commander": "e3000000-0000-0000-0000-000000000001",
      "campus_name": "Founders High (demo)",
      "plan_needed": true,
      "plan_kept_at": "Safety office, event binder (sample)",
      "commander_name": "Nadia Brooks",
      "equipment_ready": true,
      "officers_needed": 4
     },
     "coming": 1,
     "need_work": 1
    },
    "calendar": {
     "done": 2,
     "next": [
      {
       "id": "b09907d0-29ba-4876-9719-ea8c89336d23",
       "seq": 2,
       "note": null,
       "rule": {
        "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
        "asks": "Fire drills follow the local fire authority. Where there is none, four each school year, two in each semester.",
        "cite": "103.1209",
        "code": "drill.fire",
        "label": "Fire drill",
        "confirm": "The count depends on the district's local fire authority. Enter what it asks on the campus's profile; until then the rule's own count is used.",
        "read_on": "2026-12-17",
        "citation": "19 TAC 103.1209",
        "standing": "Rule"
       },
       "year": "2026-27",
       "owner": "d1000000-0000-0000-0000-000000000003",
       "state": "Due soon",
       "title": "Fire drill (2 of 2)",
       "campus": "5c5e8bca-0e0c-4cb6-810d-34fda64a9bca",
       "due_on": "2026-12-31",
       "period": "Fall",
       "status": "Open",
       "done_by": null,
       "done_on": null,
       "evidence": null,
       "starts_on": "2026-08-01",
       "owner_name": "Renee Castillo (synthetic)",
       "campus_name": "Founders High (demo)",
       "from_record": null,
       "requirement": "drill.fire"
      },
      {
       "id": "21880ad6-f84b-4b40-8943-bab97f0562f1",
       "seq": 1,
       "note": null,
       "rule": {
        "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-08-103-1215.pdf",
        "asks": "At least twice a year the district confirms that doors, window locks, fences and gates, panic alerts, 9-1-1 location data, key boxes and radios all work, and fixes what does not promptly.",
        "cite": "103.1215(d)(3)",
        "code": "door.maintenance",
        "label": "Maintenance checks",
        "confirm": null,
        "read_on": "2026-12-17",
        "citation": "19 TAC 103.1215",
        "standing": "Rule"
       },
       "year": "2026-27",
       "owner": "d1000000-0000-0000-0000-000000000003",
       "state": "Open",
       "title": "Maintenance checks",
       "campus": "5c5e8bca-0e0c-4cb6-810d-34fda64a9bca",
       "due_on": "2027-01-31",
       "period": "First half",
       "status": "Open",
       "done_by": null,
       "done_on": null,
       "evidence": null,
       "starts_on": "2026-08-01",
       "owner_name": "Renee Castillo (synthetic)",
       "campus_name": "Founders High (demo)",
       "from_record": null,
       "requirement": "door.maintenance"
      },
      {
       "id": "3a7d3d05-2fe4-4807-a008-415b99ab2900",
       "seq": 1,
       "note": null,
       "rule": {
        "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
        "asks": "The district names a person to see that each campus reviews every individualized education program and Section 504 plan for safety needs. Accommodations are documented locally, no personal information goes in the plan, and only staff may assist a student.",
        "cite": "103.1209(d)",
        "code": "drill.accommodations",
        "label": "Drill accommodations",
        "confirm": null,
        "read_on": "2026-12-17",
        "citation": "19 TAC 103.1209",
        "standing": "Rule"
       },
       "year": "2026-27",
       "owner": "d1000000-0000-0000-0000-000000000003",
       "state": "Open",
       "title": "Drill accommodations",
       "campus": "5c5e8bca-0e0c-4cb6-810d-34fda64a9bca",
       "due_on": "2027-07-31",
       "period": "Year",
       "status": "Open",
       "done_by": null,
       "done_on": null,
       "evidence": null,
       "starts_on": "2026-08-01",
       "owner_name": "Renee Castillo (synthetic)",
       "campus_name": "Founders High (demo)",
       "from_record": null,
       "requirement": "drill.accommodations"
      },
      {
       "id": "7d21cfc3-f41c-402c-9c82-905ace983b71",
       "seq": 1,
       "note": null,
       "rule": {
        "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
        "asks": "One evacuation drill each school year: practice leaving the building.",
        "cite": "103.1209",
        "code": "drill.evacuation",
        "label": "Evacuation drill",
        "confirm": null,
        "read_on": "2026-12-17",
        "citation": "19 TAC 103.1209",
        "standing": "Rule"
       },
       "year": "2026-27",
       "owner": "d1000000-0000-0000-0000-000000000003",
       "state": "Open",
       "title": "Evacuation drill",
       "campus": "5c5e8bca-0e0c-4cb6-810d-34fda64a9bca",
       "due_on": "2027-07-31",
       "period": "Year",
       "status": "Open",
       "done_by": null,
       "done_on": null,
       "evidence": null,
       "starts_on": "2026-08-01",
       "owner_name": "Renee Castillo (synthetic)",
       "campus_name": "Founders High (demo)",
       "from_record": null,
       "requirement": "drill.evacuation"
      },
      {
       "id": "c0f1e7b8-4e75-4647-9e8a-41b2d74a3d09",
       "seq": 1,
       "note": null,
       "rule": {
        "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
        "asks": "One secure drill each school year: practice locking the perimeter against a threat outside.",
        "cite": "103.1209",
        "code": "drill.secure",
        "label": "Secure drill",
        "confirm": null,
        "read_on": "2026-12-17",
        "citation": "19 TAC 103.1209",
        "standing": "Rule"
       },
       "year": "2026-27",
       "owner": "d1000000-0000-0000-0000-000000000003",
       "state": "Open",
       "title": "Secure drill",
       "campus": "5c5e8bca-0e0c-4cb6-810d-34fda64a9bca",
       "due_on": "2027-07-31",
       "period": "Year",
       "status": "Open",
       "done_by": null,
       "done_on": null,
       "evidence": null,
       "starts_on": "2026-08-01",
       "owner_name": "Renee Castillo (synthetic)",
       "campus_name": "Founders High (demo)",
       "from_record": null,
       "requirement": "drill.secure"
      },
      {
       "id": "0996307e-b052-4042-8fab-c2993226b579",
       "seq": 1,
       "note": null,
       "rule": {
        "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
        "asks": "One shelter drill each school year, for severe weather or hazardous materials.",
        "cite": "103.1209",
        "code": "drill.shelter",
        "label": "Shelter drill",
        "confirm": null,
        "read_on": "2026-12-17",
        "citation": "19 TAC 103.1209",
        "standing": "Rule"
       },
       "year": "2026-27",
       "owner": "d1000000-0000-0000-0000-000000000003",
       "state": "Open",
       "title": "Shelter drill",
       "campus": "5c5e8bca-0e0c-4cb6-810d-34fda64a9bca",
       "due_on": "2027-07-31",
       "period": "Year",
       "status": "Open",
       "done_by": null,
       "done_on": null,
       "evidence": null,
       "starts_on": "2026-08-01",
       "owner_name": "Renee Castillo (synthetic)",
       "campus_name": "Founders High (demo)",
       "from_record": null,
       "requirement": "drill.shelter"
      }
     ],
     "open": 10,
     "overdue": 0,
     "due_soon": 1
    },
    "findings": {
     "late": 0,
     "open": 0,
     "next_due": null
    },
    "equipment": {
     "expiring": 0,
     "tests_due": 2,
     "needs_attention": 0
    },
    "incidents": {
     "open": 0,
     "reunifying": false,
     "reports_due": 0
    },
    "principal": "Renee Castillo (synthetic)"
   },
   {
    "name": "Lakeview Middle (demo)",
    "team": {
     "members": 1,
     "has_team": true,
     "untrained": 0
    },
    "doors": {
     "week": {
      "by": null,
      "day": null,
      "week": "2026-12-14",
      "state": "Due this week",
      "failed": null,
      "reason": null,
      "checked": null,
      "entered": null,
      "noted_by": null,
      "noted_on": null,
      "inspection": null
     },
     "doors": 6,
     "to_recheck": 0,
     "not_numbered": 2,
     "open_reports": 1,
     "recheck_late": 0,
     "weeks_without": 2
    },
    "plans": {
     "site_plan": {
      "drawn_on": "2026-10-18",
      "not_sent": 4,
      "doors_changed_since": 6
     },
     "campus_plan": {
      "title": "Lakeview Middle campus plan",
      "adopted_on": "2026-09-23",
      "reviewed_this_year": false
     },
     "spaces_open": 0
    },
    "campus": "cd8b5c79-c491-4fed-bf0a-36279027e237",
    "drills": {
     "next": {
      "id": "9524cbfd-74d0-4655-9386-0ead46aead96",
      "day": "2026-12-23",
      "kind": "Lockdown",
      "led_by": "Marcus Webb (synthetic)"
     },
     "to_log": 0,
     "overdue": 0,
     "due_soon": 2,
     "followups": 0
    },
    "events": {
     "next": null,
     "coming": 0,
     "need_work": 0
    },
    "calendar": {
     "done": 3,
     "next": [
      {
       "id": "80e951ee-19d7-409f-a0e3-b1ed9f89a4d2",
       "seq": 3,
       "note": null,
       "rule": {
        "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
        "asks": "Fire drills follow the local fire authority. Where there is none, four each school year, two in each semester.",
        "cite": "103.1209",
        "code": "drill.fire",
        "label": "Fire drill",
        "confirm": "The count depends on the district's local fire authority. Enter what it asks on the campus's profile; until then the rule's own count is used.",
        "read_on": "2026-12-17",
        "citation": "19 TAC 103.1209",
        "standing": "Rule"
       },
       "year": "2026-27",
       "owner": "d1000000-0000-0000-0000-000000000002",
       "state": "Due soon",
       "title": "Fire drill (3 of 3)",
       "campus": "cd8b5c79-c491-4fed-bf0a-36279027e237",
       "due_on": "2026-12-31",
       "period": "Fall",
       "status": "Open",
       "done_by": null,
       "done_on": null,
       "evidence": null,
       "starts_on": "2026-08-01",
       "owner_name": "Marcus Webb (synthetic)",
       "campus_name": "Lakeview Middle (demo)",
       "from_record": null,
       "requirement": "drill.fire"
      },
      {
       "id": "f6c73cd4-08a9-4385-b726-23172fb3a4ae",
       "seq": 1,
       "note": null,
       "rule": {
        "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
        "asks": "Two lockdown drills each school year, one in each semester: practice securing rooms against a threat inside.",
        "cite": "103.1209",
        "code": "drill.lockdown",
        "label": "Lockdown drill",
        "confirm": null,
        "read_on": "2026-12-17",
        "citation": "19 TAC 103.1209",
        "standing": "Rule"
       },
       "year": "2026-27",
       "owner": "d1000000-0000-0000-0000-000000000002",
       "state": "Due soon",
       "title": "Lockdown drill",
       "campus": "cd8b5c79-c491-4fed-bf0a-36279027e237",
       "due_on": "2026-12-31",
       "period": "Fall",
       "status": "Open",
       "done_by": null,
       "done_on": null,
       "evidence": null,
       "starts_on": "2026-08-01",
       "owner_name": "Marcus Webb (synthetic)",
       "campus_name": "Lakeview Middle (demo)",
       "from_record": null,
       "requirement": "drill.lockdown"
      },
      {
       "id": "38b95595-a99f-4584-ada6-fb6450c10f98",
       "seq": 1,
       "note": null,
       "rule": {
        "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-08-103-1215.pdf",
        "asks": "At least twice a year the district confirms that doors, window locks, fences and gates, panic alerts, 9-1-1 location data, key boxes and radios all work, and fixes what does not promptly.",
        "cite": "103.1215(d)(3)",
        "code": "door.maintenance",
        "label": "Maintenance checks",
        "confirm": null,
        "read_on": "2026-12-17",
        "citation": "19 TAC 103.1215",
        "standing": "Rule"
       },
       "year": "2026-27",
       "owner": "d1000000-0000-0000-0000-000000000002",
       "state": "Open",
       "title": "Maintenance checks",
       "campus": "cd8b5c79-c491-4fed-bf0a-36279027e237",
       "due_on": "2027-01-31",
       "period": "First half",
       "status": "Open",
       "done_by": null,
       "done_on": null,
       "evidence": null,
       "starts_on": "2026-08-01",
       "owner_name": "Marcus Webb (synthetic)",
       "campus_name": "Lakeview Middle (demo)",
       "from_record": null,
       "requirement": "door.maintenance"
      },
      {
       "id": "f62e6c43-7dfe-4f61-b94b-42bbe072d933",
       "seq": 1,
       "note": null,
       "rule": {
        "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
        "asks": "The district names a person to see that each campus reviews every individualized education program and Section 504 plan for safety needs. Accommodations are documented locally, no personal information goes in the plan, and only staff may assist a student.",
        "cite": "103.1209(d)",
        "code": "drill.accommodations",
        "label": "Drill accommodations",
        "confirm": null,
        "read_on": "2026-12-17",
        "citation": "19 TAC 103.1209",
        "standing": "Rule"
       },
       "year": "2026-27",
       "owner": "d1000000-0000-0000-0000-000000000002",
       "state": "Open",
       "title": "Drill accommodations",
       "campus": "cd8b5c79-c491-4fed-bf0a-36279027e237",
       "due_on": "2027-07-31",
       "period": "Year",
       "status": "Open",
       "done_by": null,
       "done_on": null,
       "evidence": null,
       "starts_on": "2026-08-01",
       "owner_name": "Marcus Webb (synthetic)",
       "campus_name": "Lakeview Middle (demo)",
       "from_record": null,
       "requirement": "drill.accommodations"
      },
      {
       "id": "f18b5936-299b-4153-bb13-c2fcaf55e8aa",
       "seq": 1,
       "note": null,
       "rule": {
        "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
        "asks": "One evacuation drill each school year: practice leaving the building.",
        "cite": "103.1209",
        "code": "drill.evacuation",
        "label": "Evacuation drill",
        "confirm": null,
        "read_on": "2026-12-17",
        "citation": "19 TAC 103.1209",
        "standing": "Rule"
       },
       "year": "2026-27",
       "owner": "d1000000-0000-0000-0000-000000000002",
       "state": "Open",
       "title": "Evacuation drill",
       "campus": "cd8b5c79-c491-4fed-bf0a-36279027e237",
       "due_on": "2027-07-31",
       "period": "Year",
       "status": "Open",
       "done_by": null,
       "done_on": null,
       "evidence": null,
       "starts_on": "2026-08-01",
       "owner_name": "Marcus Webb (synthetic)",
       "campus_name": "Lakeview Middle (demo)",
       "from_record": null,
       "requirement": "drill.evacuation"
      },
      {
       "id": "4b5f7b9b-97e9-4ffc-be8d-6b7d0cde8eb2",
       "seq": 1,
       "note": null,
       "rule": {
        "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
        "asks": "One shelter drill each school year, for severe weather or hazardous materials.",
        "cite": "103.1209",
        "code": "drill.shelter",
        "label": "Shelter drill",
        "confirm": null,
        "read_on": "2026-12-17",
        "citation": "19 TAC 103.1209",
        "standing": "Rule"
       },
       "year": "2026-27",
       "owner": "d1000000-0000-0000-0000-000000000002",
       "state": "Open",
       "title": "Shelter drill",
       "campus": "cd8b5c79-c491-4fed-bf0a-36279027e237",
       "due_on": "2027-07-31",
       "period": "Year",
       "status": "Open",
       "done_by": null,
       "done_on": null,
       "evidence": null,
       "starts_on": "2026-08-01",
       "owner_name": "Marcus Webb (synthetic)",
       "campus_name": "Lakeview Middle (demo)",
       "from_record": null,
       "requirement": "drill.shelter"
      }
     ],
     "open": 11,
     "overdue": 0,
     "due_soon": 2
    },
    "findings": {
     "late": 0,
     "open": 1,
     "next_due": "2027-01-26"
    },
    "equipment": {
     "expiring": 0,
     "tests_due": 2,
     "needs_attention": 0
    },
    "incidents": {
     "open": 1,
     "reunifying": false,
     "reports_due": 2
    },
    "principal": "Marcus Webb (synthetic)"
   },
   {
    "name": "Riverbend Elementary (demo)",
    "team": {
     "members": 3,
     "has_team": true,
     "untrained": 1
    },
    "doors": {
     "week": {
      "by": null,
      "day": null,
      "week": "2026-12-14",
      "state": "Due this week",
      "failed": null,
      "reason": null,
      "checked": null,
      "entered": null,
      "noted_by": null,
      "noted_on": null,
      "inspection": null
     },
     "doors": 7,
     "to_recheck": 1,
     "not_numbered": 1,
     "open_reports": 2,
     "recheck_late": 0,
     "weeks_without": 0
    },
    "plans": {
     "site_plan": {
      "drawn_on": "2026-09-08",
      "not_sent": 2,
      "doors_changed_since": 8
     },
     "campus_plan": {
      "title": "Riverbend Elementary campus plan",
      "adopted_on": "2026-09-18",
      "reviewed_this_year": false
     },
     "spaces_open": 0
    },
    "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a",
    "drills": {
     "next": {
      "id": "7c2fa34e-0f25-400f-b405-4fd4c05de74e",
      "day": "2026-12-22",
      "kind": "Secure",
      "led_by": "Carmen Ruiz (synthetic)"
     },
     "to_log": 0,
     "overdue": 0,
     "due_soon": 0,
     "followups": 1
    },
    "events": {
     "next": {
      "id": "fda3a0d3-68a9-4cd0-91a1-c67d4d4c71b0",
      "note": "Sample data",
      "state": "Needs work",
      "title": "Fall festival (sample)",
      "venue": "Riverbend field",
      "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a",
      "status": "Planned",
      "attended": null,
      "event_on": "2026-12-22",
      "expected": 400,
      "officers": 0,
      "problems": [
       "No written security and medical plan",
       "Emergency equipment not confirmed"
      ],
      "commander": "d1000000-0000-0000-0000-000000000001",
      "campus_name": "Riverbend Elementary (demo)",
      "plan_needed": true,
      "plan_kept_at": null,
      "commander_name": "Maya Ellison (synthetic)",
      "equipment_ready": false,
      "officers_needed": 0
     },
     "coming": 1,
     "need_work": 1
    },
    "calendar": {
     "done": 4,
     "next": [
      {
       "id": "5eba9a67-ff9d-4f93-bdb0-e8e59e997800",
       "seq": 1,
       "note": null,
       "rule": {
        "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-08-103-1215.pdf",
        "asks": "At least twice a year the district confirms that doors, window locks, fences and gates, panic alerts, 9-1-1 location data, key boxes and radios all work, and fixes what does not promptly.",
        "cite": "103.1215(d)(3)",
        "code": "door.maintenance",
        "label": "Maintenance checks",
        "confirm": null,
        "read_on": "2026-12-17",
        "citation": "19 TAC 103.1215",
        "standing": "Rule"
       },
       "year": "2026-27",
       "owner": "d1000000-0000-0000-0000-000000000001",
       "state": "Open",
       "title": "Maintenance checks",
       "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a",
       "due_on": "2027-01-31",
       "period": "First half",
       "status": "Open",
       "done_by": null,
       "done_on": null,
       "evidence": null,
       "starts_on": "2026-08-01",
       "owner_name": "Maya Ellison (synthetic)",
       "campus_name": "Riverbend Elementary (demo)",
       "from_record": null,
       "requirement": "door.maintenance"
      },
      {
       "id": "d701beac-cdfe-4b3d-9e7a-ef0d0a61d8e3",
       "seq": 1,
       "note": null,
       "rule": {
        "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
        "asks": "The district names a person to see that each campus reviews every individualized education program and Section 504 plan for safety needs. Accommodations are documented locally, no personal information goes in the plan, and only staff may assist a student.",
        "cite": "103.1209(d)",
        "code": "drill.accommodations",
        "label": "Drill accommodations",
        "confirm": null,
        "read_on": "2026-12-17",
        "citation": "19 TAC 103.1209",
        "standing": "Rule"
       },
       "year": "2026-27",
       "owner": "d1000000-0000-0000-0000-000000000001",
       "state": "Open",
       "title": "Drill accommodations",
       "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a",
       "due_on": "2027-07-31",
       "period": "Year",
       "status": "Open",
       "done_by": null,
       "done_on": null,
       "evidence": null,
       "starts_on": "2026-08-01",
       "owner_name": "Maya Ellison (synthetic)",
       "campus_name": "Riverbend Elementary (demo)",
       "from_record": null,
       "requirement": "drill.accommodations"
      },
      {
       "id": "11c6a278-632c-4288-81ef-33386b5d41cc",
       "seq": 1,
       "note": null,
       "rule": {
        "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
        "asks": "One secure drill each school year: practice locking the perimeter against a threat outside.",
        "cite": "103.1209",
        "code": "drill.secure",
        "label": "Secure drill",
        "confirm": null,
        "read_on": "2026-12-17",
        "citation": "19 TAC 103.1209",
        "standing": "Rule"
       },
       "year": "2026-27",
       "owner": "d1000000-0000-0000-0000-000000000001",
       "state": "Open",
       "title": "Secure drill",
       "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a",
       "due_on": "2027-07-31",
       "period": "Year",
       "status": "Open",
       "done_by": null,
       "done_on": null,
       "evidence": null,
       "starts_on": "2026-08-01",
       "owner_name": "Maya Ellison (synthetic)",
       "campus_name": "Riverbend Elementary (demo)",
       "from_record": null,
       "requirement": "drill.secure"
      },
      {
       "id": "123aacdb-fc40-4837-9c06-aad975d94d93",
       "seq": 1,
       "note": null,
       "rule": {
        "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
        "asks": "One shelter drill each school year, for severe weather or hazardous materials.",
        "cite": "103.1209",
        "code": "drill.shelter",
        "label": "Shelter drill",
        "confirm": null,
        "read_on": "2026-12-17",
        "citation": "19 TAC 103.1209",
        "standing": "Rule"
       },
       "year": "2026-27",
       "owner": "d1000000-0000-0000-0000-000000000001",
       "state": "Open",
       "title": "Shelter drill",
       "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a",
       "due_on": "2027-07-31",
       "period": "Year",
       "status": "Open",
       "done_by": null,
       "done_on": null,
       "evidence": null,
       "starts_on": "2026-08-01",
       "owner_name": "Maya Ellison (synthetic)",
       "campus_name": "Riverbend Elementary (demo)",
       "from_record": null,
       "requirement": "drill.shelter"
      }
     ],
     "open": 8,
     "overdue": 0,
     "due_soon": 0
    },
    "findings": {
     "late": 0,
     "open": 0,
     "next_due": null
    },
    "equipment": {
     "expiring": 0,
     "tests_due": 2,
     "needs_attention": 1
    },
    "incidents": {
     "open": 0,
     "reunifying": false,
     "reports_due": 0
    },
    "principal": "Maya Ellison (synthetic)"
   }
  ],
  "district": {
   "done": 1,
   "next": [
    {
     "id": "1b9da68a-8c22-4e72-9662-250da11f78ea",
     "seq": 1,
     "note": null,
     "rule": {
      "url": "https://tea.texas.gov/about-tea/news-and-multimedia/correspondence/taa-letters/school-safety-89th-legislative-updates",
      "asks": "From 2025 a board reviews and renews a good cause exception every year.",
      "cite": "TEA, July 17, 2025",
      "code": "people.exception",
      "label": "Renewing a good cause exception",
      "confirm": "This is the agency's description of the 2025 law. It applies only to a district that claims an exception.",
      "read_on": "2026-12-16",
      "citation": "TEA letter, July 17, 2025",
      "standing": "Guidance"
     },
     "year": "2026-27",
     "owner": "e3000000-0000-0000-0000-000000000001",
     "state": "Open",
     "title": "Renewing a good cause exception",
     "campus": null,
     "due_on": "2027-07-31",
     "period": "Year",
     "status": "Open",
     "done_by": null,
     "done_on": null,
     "evidence": null,
     "starts_on": "2026-08-01",
     "owner_name": "Nadia Brooks",
     "campus_name": "District",
     "from_record": null,
     "requirement": "people.exception"
    },
    {
     "id": "a9862d94-4b5d-4eb3-bc05-2ebf61b6fedc",
     "seq": 1,
     "note": null,
     "rule": {
      "url": "https://regulations.justia.com/states/texas/title-19/part-2/chapter-103/subchapter-cc/section-103-1213",
      "asks": "By June 30 each year the district enters next year's calendar and verifies facility addresses and emergency contacts. Changes are entered within three business days and closures at once.",
      "cite": "103.1213(e)(3)",
      "code": "sentinel.upkeep",
      "label": "Sentinel upkeep",
      "confirm": "Read from an unofficial copy. Confirm the date for the year in hand.",
      "read_on": "2026-12-17",
      "citation": "19 TAC 103.1213",
      "standing": "Rule"
     },
     "year": "2026-27",
     "owner": "e3000000-0000-0000-0000-000000000001",
     "state": "Open",
     "title": "Sentinel upkeep",
     "campus": null,
     "due_on": "2027-07-31",
     "period": "Year",
     "status": "Open",
     "done_by": null,
     "done_on": null,
     "evidence": null,
     "starts_on": "2026-08-01",
     "owner_name": "Nadia Brooks",
     "campus_name": "District",
     "from_record": null,
     "requirement": "sentinel.upkeep"
    },
    {
     "id": "a737a9af-4ef1-4d92-8e43-dad92f149bfd",
     "seq": 1,
     "note": null,
     "rule": {
      "url": "https://texas.public.law/statutes/tex._educ._code_section_37.108",
      "asks": "The public may verify that the plan was reviewed within the last 12 months. The stack keeps the day of each review so the district can answer.",
      "cite": "37.108(c-2)",
      "code": "plan.review",
      "label": "The plan is reviewed each year",
      "confirm": "The stack treats this as a review to hold each school year. Confirm that reading. Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
      "read_on": "2026-12-16",
      "citation": "Educ. Code 37.108",
      "standing": "Law"
     },
     "year": "2026-27",
     "owner": "e3000000-0000-0000-0000-000000000001",
     "state": "Open",
     "title": "The plan is reviewed each year",
     "campus": null,
     "due_on": "2027-07-31",
     "period": "Year",
     "status": "Open",
     "done_by": null,
     "done_on": null,
     "evidence": null,
     "starts_on": "2026-08-01",
     "owner_name": "Nadia Brooks",
     "campus_name": "District",
     "from_record": null,
     "requirement": "plan.review"
    },
    {
     "id": "e4aea5dc-207e-4c6b-a2f4-7366f436f5f9",
     "seq": 1,
     "note": null,
     "rule": {
      "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-08-103-1215.pdf",
      "asks": "Each year the district certifies that it meets the facility and operating standards, as part of the ongoing audit, keeps the certification and gives it to the agency on request.",
      "cite": "103.1215",
      "code": "cert.annual",
      "label": "Yearly certification",
      "confirm": null,
      "read_on": "2026-12-17",
      "citation": "19 TAC 103.1215",
      "standing": "Rule"
     },
     "year": "2026-27",
     "owner": "e3000000-0000-0000-0000-000000000001",
     "state": "Open",
     "title": "Yearly certification",
     "campus": null,
     "due_on": "2027-07-31",
     "period": "Year",
     "status": "Open",
     "done_by": null,
     "done_on": null,
     "evidence": null,
     "starts_on": "2026-08-01",
     "owner_name": "Nadia Brooks",
     "campus_name": "District",
     "from_record": null,
     "requirement": "cert.annual"
    },
    {
     "id": "b0e18414-6c45-4a5d-8559-d8211aa78cbf",
     "seq": 1,
     "note": null,
     "rule": {
      "url": "https://texas.public.law/statutes/tex._educ._code_section_37.108",
      "asks": "At least once every three years the district audits each facility by the Texas School Safety Center's procedures and reports the results to the board and to the Center.",
      "cite": "37.108(b)",
      "code": "audit.cycle",
      "label": "Safety and security audit",
      "confirm": "Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
      "read_on": "2026-12-16",
      "citation": "Educ. Code 37.108",
      "standing": "Law"
     },
     "year": "2026-2029",
     "owner": "e3000000-0000-0000-0000-000000000001",
     "state": "Open",
     "title": "Safety and security audit",
     "campus": null,
     "due_on": "2029-08-31",
     "period": "Cycle",
     "status": "Open",
     "done_by": null,
     "done_on": null,
     "evidence": null,
     "starts_on": "2026-09-01",
     "owner_name": "Nadia Brooks",
     "campus_name": "District",
     "from_record": null,
     "requirement": "audit.cycle"
    }
   ],
   "open": 7,
   "overdue": 0,
   "due_soon": 0
  },
  "counsel_open": 8,
  "district_more": {
   "plans": {
    "request_due": null,
    "next_meeting": {
     "meets_on": "2027-02-05",
     "notice_posted_on": null
    },
    "vacant_seats": 2,
    "district_plan": {
     "title": "District multihazard emergency operations plan",
     "adopted_on": "2026-08-19",
     "reviewed_this_year": false
    },
    "requests_open": 0
   },
   "teams": {
    "untrained": 1,
    "without_team": 1
   },
   "people": {
    "renewals_due": 1,
    "training_share": 48,
    "training_target": 50,
    "coverage_missing": 0
   },
   "findings": {
    "late": 0,
    "open": 0,
    "next_due": null
   },
   "certified_this_year": false
  },
  "calendar_built": true,
  "whole_district": true
 },
 "ss_today@safety_principal": {
  "can": {
   "setup": false,
   "grants": false,
   "calendar": false
  },
  "term": "Fall",
  "year": "2026-27",
  "today": "2026-12-17",
  "campuses": [
   {
    "name": "Riverbend Elementary (demo)",
    "team": {
     "members": 3,
     "has_team": true,
     "untrained": 1
    },
    "doors": {
     "week": {
      "by": null,
      "day": null,
      "week": "2026-12-14",
      "state": "Due this week",
      "failed": null,
      "reason": null,
      "checked": null,
      "entered": null,
      "noted_by": null,
      "noted_on": null,
      "inspection": null
     },
     "doors": 7,
     "to_recheck": 1,
     "not_numbered": 1,
     "open_reports": 2,
     "recheck_late": 0,
     "weeks_without": 0
    },
    "plans": {
     "site_plan": {
      "drawn_on": "2026-09-08",
      "not_sent": 2,
      "doors_changed_since": 8
     },
     "campus_plan": {
      "title": "Riverbend Elementary campus plan",
      "adopted_on": "2026-09-18",
      "reviewed_this_year": false
     },
     "spaces_open": 0
    },
    "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a",
    "drills": {
     "next": {
      "id": "7c2fa34e-0f25-400f-b405-4fd4c05de74e",
      "day": "2026-12-22",
      "kind": "Secure",
      "led_by": "Carmen Ruiz (synthetic)"
     },
     "to_log": 0,
     "overdue": 0,
     "due_soon": 0,
     "followups": 1
    },
    "events": {
     "next": {
      "id": "fda3a0d3-68a9-4cd0-91a1-c67d4d4c71b0",
      "note": "Sample data",
      "state": "Needs work",
      "title": "Fall festival (sample)",
      "venue": "Riverbend field",
      "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a",
      "status": "Planned",
      "attended": null,
      "event_on": "2026-12-22",
      "expected": 400,
      "officers": 0,
      "problems": [
       "No written security and medical plan",
       "Emergency equipment not confirmed"
      ],
      "commander": "d1000000-0000-0000-0000-000000000001",
      "campus_name": "Riverbend Elementary (demo)",
      "plan_needed": true,
      "plan_kept_at": null,
      "commander_name": "Maya Ellison (synthetic)",
      "equipment_ready": false,
      "officers_needed": 0
     },
     "coming": 1,
     "need_work": 1
    },
    "threat": {
     "late": 1,
     "open": 1
    },
    "calendar": {
     "done": 4,
     "next": [
      {
       "id": "5eba9a67-ff9d-4f93-bdb0-e8e59e997800",
       "seq": 1,
       "note": null,
       "rule": {
        "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-08-103-1215.pdf",
        "asks": "At least twice a year the district confirms that doors, window locks, fences and gates, panic alerts, 9-1-1 location data, key boxes and radios all work, and fixes what does not promptly.",
        "cite": "103.1215(d)(3)",
        "code": "door.maintenance",
        "label": "Maintenance checks",
        "confirm": null,
        "read_on": "2026-12-17",
        "citation": "19 TAC 103.1215",
        "standing": "Rule"
       },
       "year": "2026-27",
       "owner": "d1000000-0000-0000-0000-000000000001",
       "state": "Open",
       "title": "Maintenance checks",
       "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a",
       "due_on": "2027-01-31",
       "period": "First half",
       "status": "Open",
       "done_by": null,
       "done_on": null,
       "evidence": null,
       "starts_on": "2026-08-01",
       "owner_name": "Maya Ellison (synthetic)",
       "campus_name": "Riverbend Elementary (demo)",
       "from_record": null,
       "requirement": "door.maintenance"
      },
      {
       "id": "d701beac-cdfe-4b3d-9e7a-ef0d0a61d8e3",
       "seq": 1,
       "note": null,
       "rule": {
        "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
        "asks": "The district names a person to see that each campus reviews every individualized education program and Section 504 plan for safety needs. Accommodations are documented locally, no personal information goes in the plan, and only staff may assist a student.",
        "cite": "103.1209(d)",
        "code": "drill.accommodations",
        "label": "Drill accommodations",
        "confirm": null,
        "read_on": "2026-12-17",
        "citation": "19 TAC 103.1209",
        "standing": "Rule"
       },
       "year": "2026-27",
       "owner": "d1000000-0000-0000-0000-000000000001",
       "state": "Open",
       "title": "Drill accommodations",
       "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a",
       "due_on": "2027-07-31",
       "period": "Year",
       "status": "Open",
       "done_by": null,
       "done_on": null,
       "evidence": null,
       "starts_on": "2026-08-01",
       "owner_name": "Maya Ellison (synthetic)",
       "campus_name": "Riverbend Elementary (demo)",
       "from_record": null,
       "requirement": "drill.accommodations"
      },
      {
       "id": "11c6a278-632c-4288-81ef-33386b5d41cc",
       "seq": 1,
       "note": null,
       "rule": {
        "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
        "asks": "One secure drill each school year: practice locking the perimeter against a threat outside.",
        "cite": "103.1209",
        "code": "drill.secure",
        "label": "Secure drill",
        "confirm": null,
        "read_on": "2026-12-17",
        "citation": "19 TAC 103.1209",
        "standing": "Rule"
       },
       "year": "2026-27",
       "owner": "d1000000-0000-0000-0000-000000000001",
       "state": "Open",
       "title": "Secure drill",
       "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a",
       "due_on": "2027-07-31",
       "period": "Year",
       "status": "Open",
       "done_by": null,
       "done_on": null,
       "evidence": null,
       "starts_on": "2026-08-01",
       "owner_name": "Maya Ellison (synthetic)",
       "campus_name": "Riverbend Elementary (demo)",
       "from_record": null,
       "requirement": "drill.secure"
      },
      {
       "id": "123aacdb-fc40-4837-9c06-aad975d94d93",
       "seq": 1,
       "note": null,
       "rule": {
        "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
        "asks": "One shelter drill each school year, for severe weather or hazardous materials.",
        "cite": "103.1209",
        "code": "drill.shelter",
        "label": "Shelter drill",
        "confirm": null,
        "read_on": "2026-12-17",
        "citation": "19 TAC 103.1209",
        "standing": "Rule"
       },
       "year": "2026-27",
       "owner": "d1000000-0000-0000-0000-000000000001",
       "state": "Open",
       "title": "Shelter drill",
       "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a",
       "due_on": "2027-07-31",
       "period": "Year",
       "status": "Open",
       "done_by": null,
       "done_on": null,
       "evidence": null,
       "starts_on": "2026-08-01",
       "owner_name": "Maya Ellison (synthetic)",
       "campus_name": "Riverbend Elementary (demo)",
       "from_record": null,
       "requirement": "drill.shelter"
      }
     ],
     "open": 8,
     "overdue": 0,
     "due_soon": 0
    },
    "findings": {
     "late": 0,
     "open": 0,
     "next_due": null
    },
    "equipment": {
     "expiring": 0,
     "tests_due": 2,
     "needs_attention": 1
    },
    "incidents": {
     "open": 0,
     "reunifying": false,
     "reports_due": 0
    },
    "principal": "Maya Ellison (synthetic)"
   }
  ],
  "district": null,
  "counsel_open": null,
  "district_more": null,
  "calendar_built": true,
  "whole_district": false
 },
 "ss_sample": true,
 "ss_calendar": {
  "term": "Fall",
  "year": "2026-27",
  "items": [
   {
    "id": "b09907d0-29ba-4876-9719-ea8c89336d23",
    "seq": 2,
    "note": null,
    "rule": {
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
     "asks": "Fire drills follow the local fire authority. Where there is none, four each school year, two in each semester.",
     "cite": "103.1209",
     "code": "drill.fire",
     "label": "Fire drill",
     "confirm": "The count depends on the district's local fire authority. Enter what it asks on the campus's profile; until then the rule's own count is used.",
     "read_on": "2026-12-17",
     "citation": "19 TAC 103.1209",
     "standing": "Rule"
    },
    "year": "2026-27",
    "owner": "d1000000-0000-0000-0000-000000000003",
    "state": "Due soon",
    "title": "Fire drill (2 of 2)",
    "campus": "5c5e8bca-0e0c-4cb6-810d-34fda64a9bca",
    "due_on": "2026-12-31",
    "period": "Fall",
    "status": "Open",
    "done_by": null,
    "done_on": null,
    "evidence": null,
    "starts_on": "2026-08-01",
    "owner_name": "Renee Castillo (synthetic)",
    "campus_name": "Founders High (demo)",
    "from_record": null,
    "requirement": "drill.fire"
   },
   {
    "id": "80e951ee-19d7-409f-a0e3-b1ed9f89a4d2",
    "seq": 3,
    "note": null,
    "rule": {
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
     "asks": "Fire drills follow the local fire authority. Where there is none, four each school year, two in each semester.",
     "cite": "103.1209",
     "code": "drill.fire",
     "label": "Fire drill",
     "confirm": "The count depends on the district's local fire authority. Enter what it asks on the campus's profile; until then the rule's own count is used.",
     "read_on": "2026-12-17",
     "citation": "19 TAC 103.1209",
     "standing": "Rule"
    },
    "year": "2026-27",
    "owner": "d1000000-0000-0000-0000-000000000002",
    "state": "Due soon",
    "title": "Fire drill (3 of 3)",
    "campus": "cd8b5c79-c491-4fed-bf0a-36279027e237",
    "due_on": "2026-12-31",
    "period": "Fall",
    "status": "Open",
    "done_by": null,
    "done_on": null,
    "evidence": null,
    "starts_on": "2026-08-01",
    "owner_name": "Marcus Webb (synthetic)",
    "campus_name": "Lakeview Middle (demo)",
    "from_record": null,
    "requirement": "drill.fire"
   },
   {
    "id": "f6c73cd4-08a9-4385-b726-23172fb3a4ae",
    "seq": 1,
    "note": null,
    "rule": {
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
     "asks": "Two lockdown drills each school year, one in each semester: practice securing rooms against a threat inside.",
     "cite": "103.1209",
     "code": "drill.lockdown",
     "label": "Lockdown drill",
     "confirm": null,
     "read_on": "2026-12-17",
     "citation": "19 TAC 103.1209",
     "standing": "Rule"
    },
    "year": "2026-27",
    "owner": "d1000000-0000-0000-0000-000000000002",
    "state": "Due soon",
    "title": "Lockdown drill",
    "campus": "cd8b5c79-c491-4fed-bf0a-36279027e237",
    "due_on": "2026-12-31",
    "period": "Fall",
    "status": "Open",
    "done_by": null,
    "done_on": null,
    "evidence": null,
    "starts_on": "2026-08-01",
    "owner_name": "Marcus Webb (synthetic)",
    "campus_name": "Lakeview Middle (demo)",
    "from_record": null,
    "requirement": "drill.lockdown"
   },
   {
    "id": "21880ad6-f84b-4b40-8943-bab97f0562f1",
    "seq": 1,
    "note": null,
    "rule": {
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-08-103-1215.pdf",
     "asks": "At least twice a year the district confirms that doors, window locks, fences and gates, panic alerts, 9-1-1 location data, key boxes and radios all work, and fixes what does not promptly.",
     "cite": "103.1215(d)(3)",
     "code": "door.maintenance",
     "label": "Maintenance checks",
     "confirm": null,
     "read_on": "2026-12-17",
     "citation": "19 TAC 103.1215",
     "standing": "Rule"
    },
    "year": "2026-27",
    "owner": "d1000000-0000-0000-0000-000000000003",
    "state": "Open",
    "title": "Maintenance checks",
    "campus": "5c5e8bca-0e0c-4cb6-810d-34fda64a9bca",
    "due_on": "2027-01-31",
    "period": "First half",
    "status": "Open",
    "done_by": null,
    "done_on": null,
    "evidence": null,
    "starts_on": "2026-08-01",
    "owner_name": "Renee Castillo (synthetic)",
    "campus_name": "Founders High (demo)",
    "from_record": null,
    "requirement": "door.maintenance"
   },
   {
    "id": "38b95595-a99f-4584-ada6-fb6450c10f98",
    "seq": 1,
    "note": null,
    "rule": {
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-08-103-1215.pdf",
     "asks": "At least twice a year the district confirms that doors, window locks, fences and gates, panic alerts, 9-1-1 location data, key boxes and radios all work, and fixes what does not promptly.",
     "cite": "103.1215(d)(3)",
     "code": "door.maintenance",
     "label": "Maintenance checks",
     "confirm": null,
     "read_on": "2026-12-17",
     "citation": "19 TAC 103.1215",
     "standing": "Rule"
    },
    "year": "2026-27",
    "owner": "d1000000-0000-0000-0000-000000000002",
    "state": "Open",
    "title": "Maintenance checks",
    "campus": "cd8b5c79-c491-4fed-bf0a-36279027e237",
    "due_on": "2027-01-31",
    "period": "First half",
    "status": "Open",
    "done_by": null,
    "done_on": null,
    "evidence": null,
    "starts_on": "2026-08-01",
    "owner_name": "Marcus Webb (synthetic)",
    "campus_name": "Lakeview Middle (demo)",
    "from_record": null,
    "requirement": "door.maintenance"
   },
   {
    "id": "5eba9a67-ff9d-4f93-bdb0-e8e59e997800",
    "seq": 1,
    "note": null,
    "rule": {
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-08-103-1215.pdf",
     "asks": "At least twice a year the district confirms that doors, window locks, fences and gates, panic alerts, 9-1-1 location data, key boxes and radios all work, and fixes what does not promptly.",
     "cite": "103.1215(d)(3)",
     "code": "door.maintenance",
     "label": "Maintenance checks",
     "confirm": null,
     "read_on": "2026-12-17",
     "citation": "19 TAC 103.1215",
     "standing": "Rule"
    },
    "year": "2026-27",
    "owner": "d1000000-0000-0000-0000-000000000001",
    "state": "Open",
    "title": "Maintenance checks",
    "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a",
    "due_on": "2027-01-31",
    "period": "First half",
    "status": "Open",
    "done_by": null,
    "done_on": null,
    "evidence": null,
    "starts_on": "2026-08-01",
    "owner_name": "Maya Ellison (synthetic)",
    "campus_name": "Riverbend Elementary (demo)",
    "from_record": null,
    "requirement": "door.maintenance"
   },
   {
    "id": "223e4424-715a-4f7d-b4bf-374b6af20951",
    "seq": 1,
    "note": null,
    "rule": {
     "url": "https://texas.public.law/statutes/tex._educ._code_section_37.109",
     "asks": "The committee meets at least once during each academic semester and at least once during the summer.",
     "cite": "37.109(c)",
     "code": "committee.meets",
     "label": "When the committee meets",
     "confirm": "Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
     "read_on": "2026-12-16",
     "citation": "Educ. Code 37.109",
     "standing": "Law"
    },
    "year": "2026-27",
    "owner": "e3000000-0000-0000-0000-000000000001",
    "state": "Not yet open",
    "title": "When the committee meets",
    "campus": null,
    "due_on": "2027-05-31",
    "period": "Spring",
    "status": "Open",
    "done_by": null,
    "done_on": null,
    "evidence": null,
    "starts_on": "2027-01-01",
    "owner_name": "Nadia Brooks",
    "campus_name": "District",
    "from_record": null,
    "requirement": "committee.meets"
   },
   {
    "id": "071bf4fc-0b47-4627-9102-879438189e9f",
    "seq": 1,
    "note": null,
    "rule": {
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
     "asks": "Fire drills follow the local fire authority. Where there is none, four each school year, two in each semester.",
     "cite": "103.1209",
     "code": "drill.fire",
     "label": "Fire drill",
     "confirm": "The count depends on the district's local fire authority. Enter what it asks on the campus's profile; until then the rule's own count is used.",
     "read_on": "2026-12-17",
     "citation": "19 TAC 103.1209",
     "standing": "Rule"
    },
    "year": "2026-27",
    "owner": "d1000000-0000-0000-0000-000000000003",
    "state": "Not yet open",
    "title": "Fire drill (1 of 2)",
    "campus": "5c5e8bca-0e0c-4cb6-810d-34fda64a9bca",
    "due_on": "2027-05-31",
    "period": "Spring",
    "status": "Open",
    "done_by": null,
    "done_on": null,
    "evidence": null,
    "starts_on": "2027-01-01",
    "owner_name": "Renee Castillo (synthetic)",
    "campus_name": "Founders High (demo)",
    "from_record": null,
    "requirement": "drill.fire"
   },
   {
    "id": "feb40304-a7d2-44d7-8493-b78af5ef2a5f",
    "seq": 2,
    "note": null,
    "rule": {
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
     "asks": "Fire drills follow the local fire authority. Where there is none, four each school year, two in each semester.",
     "cite": "103.1209",
     "code": "drill.fire",
     "label": "Fire drill",
     "confirm": "The count depends on the district's local fire authority. Enter what it asks on the campus's profile; until then the rule's own count is used.",
     "read_on": "2026-12-17",
     "citation": "19 TAC 103.1209",
     "standing": "Rule"
    },
    "year": "2026-27",
    "owner": "d1000000-0000-0000-0000-000000000003",
    "state": "Not yet open",
    "title": "Fire drill (2 of 2)",
    "campus": "5c5e8bca-0e0c-4cb6-810d-34fda64a9bca",
    "due_on": "2027-05-31",
    "period": "Spring",
    "status": "Open",
    "done_by": null,
    "done_on": null,
    "evidence": null,
    "starts_on": "2027-01-01",
    "owner_name": "Renee Castillo (synthetic)",
    "campus_name": "Founders High (demo)",
    "from_record": null,
    "requirement": "drill.fire"
   },
   {
    "id": "b730d370-c172-4eb5-b330-420606ff21cb",
    "seq": 1,
    "note": null,
    "rule": {
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
     "asks": "Two lockdown drills each school year, one in each semester: practice securing rooms against a threat inside.",
     "cite": "103.1209",
     "code": "drill.lockdown",
     "label": "Lockdown drill",
     "confirm": null,
     "read_on": "2026-12-17",
     "citation": "19 TAC 103.1209",
     "standing": "Rule"
    },
    "year": "2026-27",
    "owner": "d1000000-0000-0000-0000-000000000003",
    "state": "Not yet open",
    "title": "Lockdown drill",
    "campus": "5c5e8bca-0e0c-4cb6-810d-34fda64a9bca",
    "due_on": "2027-05-31",
    "period": "Spring",
    "status": "Open",
    "done_by": null,
    "done_on": null,
    "evidence": null,
    "starts_on": "2027-01-01",
    "owner_name": "Renee Castillo (synthetic)",
    "campus_name": "Founders High (demo)",
    "from_record": null,
    "requirement": "drill.lockdown"
   },
   {
    "id": "d574b173-fbe2-48a1-ad8f-9e4266c60ec2",
    "seq": 1,
    "note": null,
    "rule": {
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
     "asks": "Fire drills follow the local fire authority. Where there is none, four each school year, two in each semester.",
     "cite": "103.1209",
     "code": "drill.fire",
     "label": "Fire drill",
     "confirm": "The count depends on the district's local fire authority. Enter what it asks on the campus's profile; until then the rule's own count is used.",
     "read_on": "2026-12-17",
     "citation": "19 TAC 103.1209",
     "standing": "Rule"
    },
    "year": "2026-27",
    "owner": "d1000000-0000-0000-0000-000000000002",
    "state": "Not yet open",
    "title": "Fire drill (1 of 3)",
    "campus": "cd8b5c79-c491-4fed-bf0a-36279027e237",
    "due_on": "2027-05-31",
    "period": "Spring",
    "status": "Open",
    "done_by": null,
    "done_on": null,
    "evidence": null,
    "starts_on": "2027-01-01",
    "owner_name": "Marcus Webb (synthetic)",
    "campus_name": "Lakeview Middle (demo)",
    "from_record": null,
    "requirement": "drill.fire"
   },
   {
    "id": "608c3465-c672-4f63-a07f-269a7d7d5be3",
    "seq": 2,
    "note": null,
    "rule": {
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
     "asks": "Fire drills follow the local fire authority. Where there is none, four each school year, two in each semester.",
     "cite": "103.1209",
     "code": "drill.fire",
     "label": "Fire drill",
     "confirm": "The count depends on the district's local fire authority. Enter what it asks on the campus's profile; until then the rule's own count is used.",
     "read_on": "2026-12-17",
     "citation": "19 TAC 103.1209",
     "standing": "Rule"
    },
    "year": "2026-27",
    "owner": "d1000000-0000-0000-0000-000000000002",
    "state": "Not yet open",
    "title": "Fire drill (2 of 3)",
    "campus": "cd8b5c79-c491-4fed-bf0a-36279027e237",
    "due_on": "2027-05-31",
    "period": "Spring",
    "status": "Open",
    "done_by": null,
    "done_on": null,
    "evidence": null,
    "starts_on": "2027-01-01",
    "owner_name": "Marcus Webb (synthetic)",
    "campus_name": "Lakeview Middle (demo)",
    "from_record": null,
    "requirement": "drill.fire"
   },
   {
    "id": "0a0749cb-6c1c-4dc6-a62f-91307de49001",
    "seq": 3,
    "note": null,
    "rule": {
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
     "asks": "Fire drills follow the local fire authority. Where there is none, four each school year, two in each semester.",
     "cite": "103.1209",
     "code": "drill.fire",
     "label": "Fire drill",
     "confirm": "The count depends on the district's local fire authority. Enter what it asks on the campus's profile; until then the rule's own count is used.",
     "read_on": "2026-12-17",
     "citation": "19 TAC 103.1209",
     "standing": "Rule"
    },
    "year": "2026-27",
    "owner": "d1000000-0000-0000-0000-000000000002",
    "state": "Not yet open",
    "title": "Fire drill (3 of 3)",
    "campus": "cd8b5c79-c491-4fed-bf0a-36279027e237",
    "due_on": "2027-05-31",
    "period": "Spring",
    "status": "Open",
    "done_by": null,
    "done_on": null,
    "evidence": null,
    "starts_on": "2027-01-01",
    "owner_name": "Marcus Webb (synthetic)",
    "campus_name": "Lakeview Middle (demo)",
    "from_record": null,
    "requirement": "drill.fire"
   },
   {
    "id": "71a34800-39cd-4890-b36f-b34f907ac10c",
    "seq": 1,
    "note": null,
    "rule": {
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
     "asks": "Two lockdown drills each school year, one in each semester: practice securing rooms against a threat inside.",
     "cite": "103.1209",
     "code": "drill.lockdown",
     "label": "Lockdown drill",
     "confirm": null,
     "read_on": "2026-12-17",
     "citation": "19 TAC 103.1209",
     "standing": "Rule"
    },
    "year": "2026-27",
    "owner": "d1000000-0000-0000-0000-000000000002",
    "state": "Not yet open",
    "title": "Lockdown drill",
    "campus": "cd8b5c79-c491-4fed-bf0a-36279027e237",
    "due_on": "2027-05-31",
    "period": "Spring",
    "status": "Open",
    "done_by": null,
    "done_on": null,
    "evidence": null,
    "starts_on": "2027-01-01",
    "owner_name": "Marcus Webb (synthetic)",
    "campus_name": "Lakeview Middle (demo)",
    "from_record": null,
    "requirement": "drill.lockdown"
   },
   {
    "id": "15fa1e4f-e3c3-43c8-93c8-3dffd34896ab",
    "seq": 1,
    "note": null,
    "rule": {
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
     "asks": "Fire drills follow the local fire authority. Where there is none, four each school year, two in each semester.",
     "cite": "103.1209",
     "code": "drill.fire",
     "label": "Fire drill",
     "confirm": "The count depends on the district's local fire authority. Enter what it asks on the campus's profile; until then the rule's own count is used.",
     "read_on": "2026-12-17",
     "citation": "19 TAC 103.1209",
     "standing": "Rule"
    },
    "year": "2026-27",
    "owner": "d1000000-0000-0000-0000-000000000001",
    "state": "Not yet open",
    "title": "Fire drill (1 of 2)",
    "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a",
    "due_on": "2027-05-31",
    "period": "Spring",
    "status": "Open",
    "done_by": null,
    "done_on": null,
    "evidence": null,
    "starts_on": "2027-01-01",
    "owner_name": "Maya Ellison (synthetic)",
    "campus_name": "Riverbend Elementary (demo)",
    "from_record": null,
    "requirement": "drill.fire"
   },
   {
    "id": "bc3d3ca8-cb57-4f17-b79f-4d7d03950a41",
    "seq": 2,
    "note": null,
    "rule": {
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
     "asks": "Fire drills follow the local fire authority. Where there is none, four each school year, two in each semester.",
     "cite": "103.1209",
     "code": "drill.fire",
     "label": "Fire drill",
     "confirm": "The count depends on the district's local fire authority. Enter what it asks on the campus's profile; until then the rule's own count is used.",
     "read_on": "2026-12-17",
     "citation": "19 TAC 103.1209",
     "standing": "Rule"
    },
    "year": "2026-27",
    "owner": "d1000000-0000-0000-0000-000000000001",
    "state": "Not yet open",
    "title": "Fire drill (2 of 2)",
    "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a",
    "due_on": "2027-05-31",
    "period": "Spring",
    "status": "Open",
    "done_by": null,
    "done_on": null,
    "evidence": null,
    "starts_on": "2027-01-01",
    "owner_name": "Maya Ellison (synthetic)",
    "campus_name": "Riverbend Elementary (demo)",
    "from_record": null,
    "requirement": "drill.fire"
   },
   {
    "id": "bf12ba6a-e53f-47d2-9885-68692fa46808",
    "seq": 1,
    "note": null,
    "rule": {
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
     "asks": "Two lockdown drills each school year, one in each semester: practice securing rooms against a threat inside.",
     "cite": "103.1209",
     "code": "drill.lockdown",
     "label": "Lockdown drill",
     "confirm": null,
     "read_on": "2026-12-17",
     "citation": "19 TAC 103.1209",
     "standing": "Rule"
    },
    "year": "2026-27",
    "owner": "d1000000-0000-0000-0000-000000000001",
    "state": "Not yet open",
    "title": "Lockdown drill",
    "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a",
    "due_on": "2027-05-31",
    "period": "Spring",
    "status": "Open",
    "done_by": null,
    "done_on": null,
    "evidence": null,
    "starts_on": "2027-01-01",
    "owner_name": "Maya Ellison (synthetic)",
    "campus_name": "Riverbend Elementary (demo)",
    "from_record": null,
    "requirement": "drill.lockdown"
   },
   {
    "id": "1b9da68a-8c22-4e72-9662-250da11f78ea",
    "seq": 1,
    "note": null,
    "rule": {
     "url": "https://tea.texas.gov/about-tea/news-and-multimedia/correspondence/taa-letters/school-safety-89th-legislative-updates",
     "asks": "From 2025 a board reviews and renews a good cause exception every year.",
     "cite": "TEA, July 17, 2025",
     "code": "people.exception",
     "label": "Renewing a good cause exception",
     "confirm": "This is the agency's description of the 2025 law. It applies only to a district that claims an exception.",
     "read_on": "2026-12-16",
     "citation": "TEA letter, July 17, 2025",
     "standing": "Guidance"
    },
    "year": "2026-27",
    "owner": "e3000000-0000-0000-0000-000000000001",
    "state": "Open",
    "title": "Renewing a good cause exception",
    "campus": null,
    "due_on": "2027-07-31",
    "period": "Year",
    "status": "Open",
    "done_by": null,
    "done_on": null,
    "evidence": null,
    "starts_on": "2026-08-01",
    "owner_name": "Nadia Brooks",
    "campus_name": "District",
    "from_record": null,
    "requirement": "people.exception"
   },
   {
    "id": "a9862d94-4b5d-4eb3-bc05-2ebf61b6fedc",
    "seq": 1,
    "note": null,
    "rule": {
     "url": "https://regulations.justia.com/states/texas/title-19/part-2/chapter-103/subchapter-cc/section-103-1213",
     "asks": "By June 30 each year the district enters next year's calendar and verifies facility addresses and emergency contacts. Changes are entered within three business days and closures at once.",
     "cite": "103.1213(e)(3)",
     "code": "sentinel.upkeep",
     "label": "Sentinel upkeep",
     "confirm": "Read from an unofficial copy. Confirm the date for the year in hand.",
     "read_on": "2026-12-17",
     "citation": "19 TAC 103.1213",
     "standing": "Rule"
    },
    "year": "2026-27",
    "owner": "e3000000-0000-0000-0000-000000000001",
    "state": "Open",
    "title": "Sentinel upkeep",
    "campus": null,
    "due_on": "2027-07-31",
    "period": "Year",
    "status": "Open",
    "done_by": null,
    "done_on": null,
    "evidence": null,
    "starts_on": "2026-08-01",
    "owner_name": "Nadia Brooks",
    "campus_name": "District",
    "from_record": null,
    "requirement": "sentinel.upkeep"
   },
   {
    "id": "a737a9af-4ef1-4d92-8e43-dad92f149bfd",
    "seq": 1,
    "note": null,
    "rule": {
     "url": "https://texas.public.law/statutes/tex._educ._code_section_37.108",
     "asks": "The public may verify that the plan was reviewed within the last 12 months. The stack keeps the day of each review so the district can answer.",
     "cite": "37.108(c-2)",
     "code": "plan.review",
     "label": "The plan is reviewed each year",
     "confirm": "The stack treats this as a review to hold each school year. Confirm that reading. Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
     "read_on": "2026-12-16",
     "citation": "Educ. Code 37.108",
     "standing": "Law"
    },
    "year": "2026-27",
    "owner": "e3000000-0000-0000-0000-000000000001",
    "state": "Open",
    "title": "The plan is reviewed each year",
    "campus": null,
    "due_on": "2027-07-31",
    "period": "Year",
    "status": "Open",
    "done_by": null,
    "done_on": null,
    "evidence": null,
    "starts_on": "2026-08-01",
    "owner_name": "Nadia Brooks",
    "campus_name": "District",
    "from_record": null,
    "requirement": "plan.review"
   },
   {
    "id": "1ee9ebfe-9684-4baf-a275-a92131efa903",
    "seq": 1,
    "note": null,
    "rule": {
     "url": "https://texas.public.law/statutes/tex._educ._code_section_37.109",
     "asks": "The committee meets at least once during each academic semester and at least once during the summer.",
     "cite": "37.109(c)",
     "code": "committee.meets",
     "label": "When the committee meets",
     "confirm": "Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
     "read_on": "2026-12-16",
     "citation": "Educ. Code 37.109",
     "standing": "Law"
    },
    "year": "2026-27",
    "owner": "e3000000-0000-0000-0000-000000000001",
    "state": "Not yet open",
    "title": "When the committee meets",
    "campus": null,
    "due_on": "2027-07-31",
    "period": "Summer",
    "status": "Open",
    "done_by": null,
    "done_on": null,
    "evidence": null,
    "starts_on": "2027-06-01",
    "owner_name": "Nadia Brooks",
    "campus_name": "District",
    "from_record": null,
    "requirement": "committee.meets"
   },
   {
    "id": "e4aea5dc-207e-4c6b-a2f4-7366f436f5f9",
    "seq": 1,
    "note": null,
    "rule": {
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-08-103-1215.pdf",
     "asks": "Each year the district certifies that it meets the facility and operating standards, as part of the ongoing audit, keeps the certification and gives it to the agency on request.",
     "cite": "103.1215",
     "code": "cert.annual",
     "label": "Yearly certification",
     "confirm": null,
     "read_on": "2026-12-17",
     "citation": "19 TAC 103.1215",
     "standing": "Rule"
    },
    "year": "2026-27",
    "owner": "e3000000-0000-0000-0000-000000000001",
    "state": "Open",
    "title": "Yearly certification",
    "campus": null,
    "due_on": "2027-07-31",
    "period": "Year",
    "status": "Open",
    "done_by": null,
    "done_on": null,
    "evidence": null,
    "starts_on": "2026-08-01",
    "owner_name": "Nadia Brooks",
    "campus_name": "District",
    "from_record": null,
    "requirement": "cert.annual"
   },
   {
    "id": "3a7d3d05-2fe4-4807-a008-415b99ab2900",
    "seq": 1,
    "note": null,
    "rule": {
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
     "asks": "The district names a person to see that each campus reviews every individualized education program and Section 504 plan for safety needs. Accommodations are documented locally, no personal information goes in the plan, and only staff may assist a student.",
     "cite": "103.1209(d)",
     "code": "drill.accommodations",
     "label": "Drill accommodations",
     "confirm": null,
     "read_on": "2026-12-17",
     "citation": "19 TAC 103.1209",
     "standing": "Rule"
    },
    "year": "2026-27",
    "owner": "d1000000-0000-0000-0000-000000000003",
    "state": "Open",
    "title": "Drill accommodations",
    "campus": "5c5e8bca-0e0c-4cb6-810d-34fda64a9bca",
    "due_on": "2027-07-31",
    "period": "Year",
    "status": "Open",
    "done_by": null,
    "done_on": null,
    "evidence": null,
    "starts_on": "2026-08-01",
    "owner_name": "Renee Castillo (synthetic)",
    "campus_name": "Founders High (demo)",
    "from_record": null,
    "requirement": "drill.accommodations"
   },
   {
    "id": "7d21cfc3-f41c-402c-9c82-905ace983b71",
    "seq": 1,
    "note": null,
    "rule": {
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
     "asks": "One evacuation drill each school year: practice leaving the building.",
     "cite": "103.1209",
     "code": "drill.evacuation",
     "label": "Evacuation drill",
     "confirm": null,
     "read_on": "2026-12-17",
     "citation": "19 TAC 103.1209",
     "standing": "Rule"
    },
    "year": "2026-27",
    "owner": "d1000000-0000-0000-0000-000000000003",
    "state": "Open",
    "title": "Evacuation drill",
    "campus": "5c5e8bca-0e0c-4cb6-810d-34fda64a9bca",
    "due_on": "2027-07-31",
    "period": "Year",
    "status": "Open",
    "done_by": null,
    "done_on": null,
    "evidence": null,
    "starts_on": "2026-08-01",
    "owner_name": "Renee Castillo (synthetic)",
    "campus_name": "Founders High (demo)",
    "from_record": null,
    "requirement": "drill.evacuation"
   },
   {
    "id": "8130243f-6db5-4449-b1a4-d1e0e9c84322",
    "seq": 1,
    "note": null,
    "rule": {
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-08-103-1215.pdf",
     "asks": "At least twice a year the district confirms that doors, window locks, fences and gates, panic alerts, 9-1-1 location data, key boxes and radios all work, and fixes what does not promptly.",
     "cite": "103.1215(d)(3)",
     "code": "door.maintenance",
     "label": "Maintenance checks",
     "confirm": null,
     "read_on": "2026-12-17",
     "citation": "19 TAC 103.1215",
     "standing": "Rule"
    },
    "year": "2026-27",
    "owner": "d1000000-0000-0000-0000-000000000003",
    "state": "Not yet open",
    "title": "Maintenance checks",
    "campus": "5c5e8bca-0e0c-4cb6-810d-34fda64a9bca",
    "due_on": "2027-07-31",
    "period": "Second half",
    "status": "Open",
    "done_by": null,
    "done_on": null,
    "evidence": null,
    "starts_on": "2027-02-01",
    "owner_name": "Renee Castillo (synthetic)",
    "campus_name": "Founders High (demo)",
    "from_record": null,
    "requirement": "door.maintenance"
   },
   {
    "id": "c0f1e7b8-4e75-4647-9e8a-41b2d74a3d09",
    "seq": 1,
    "note": null,
    "rule": {
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
     "asks": "One secure drill each school year: practice locking the perimeter against a threat outside.",
     "cite": "103.1209",
     "code": "drill.secure",
     "label": "Secure drill",
     "confirm": null,
     "read_on": "2026-12-17",
     "citation": "19 TAC 103.1209",
     "standing": "Rule"
    },
    "year": "2026-27",
    "owner": "d1000000-0000-0000-0000-000000000003",
    "state": "Open",
    "title": "Secure drill",
    "campus": "5c5e8bca-0e0c-4cb6-810d-34fda64a9bca",
    "due_on": "2027-07-31",
    "period": "Year",
    "status": "Open",
    "done_by": null,
    "done_on": null,
    "evidence": null,
    "starts_on": "2026-08-01",
    "owner_name": "Renee Castillo (synthetic)",
    "campus_name": "Founders High (demo)",
    "from_record": null,
    "requirement": "drill.secure"
   },
   {
    "id": "0996307e-b052-4042-8fab-c2993226b579",
    "seq": 1,
    "note": null,
    "rule": {
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
     "asks": "One shelter drill each school year, for severe weather or hazardous materials.",
     "cite": "103.1209",
     "code": "drill.shelter",
     "label": "Shelter drill",
     "confirm": null,
     "read_on": "2026-12-17",
     "citation": "19 TAC 103.1209",
     "standing": "Rule"
    },
    "year": "2026-27",
    "owner": "d1000000-0000-0000-0000-000000000003",
    "state": "Open",
    "title": "Shelter drill",
    "campus": "5c5e8bca-0e0c-4cb6-810d-34fda64a9bca",
    "due_on": "2027-07-31",
    "period": "Year",
    "status": "Open",
    "done_by": null,
    "done_on": null,
    "evidence": null,
    "starts_on": "2026-08-01",
    "owner_name": "Renee Castillo (synthetic)",
    "campus_name": "Founders High (demo)",
    "from_record": null,
    "requirement": "drill.shelter"
   },
   {
    "id": "f62e6c43-7dfe-4f61-b94b-42bbe072d933",
    "seq": 1,
    "note": null,
    "rule": {
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
     "asks": "The district names a person to see that each campus reviews every individualized education program and Section 504 plan for safety needs. Accommodations are documented locally, no personal information goes in the plan, and only staff may assist a student.",
     "cite": "103.1209(d)",
     "code": "drill.accommodations",
     "label": "Drill accommodations",
     "confirm": null,
     "read_on": "2026-12-17",
     "citation": "19 TAC 103.1209",
     "standing": "Rule"
    },
    "year": "2026-27",
    "owner": "d1000000-0000-0000-0000-000000000002",
    "state": "Open",
    "title": "Drill accommodations",
    "campus": "cd8b5c79-c491-4fed-bf0a-36279027e237",
    "due_on": "2027-07-31",
    "period": "Year",
    "status": "Open",
    "done_by": null,
    "done_on": null,
    "evidence": null,
    "starts_on": "2026-08-01",
    "owner_name": "Marcus Webb (synthetic)",
    "campus_name": "Lakeview Middle (demo)",
    "from_record": null,
    "requirement": "drill.accommodations"
   },
   {
    "id": "f18b5936-299b-4153-bb13-c2fcaf55e8aa",
    "seq": 1,
    "note": null,
    "rule": {
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
     "asks": "One evacuation drill each school year: practice leaving the building.",
     "cite": "103.1209",
     "code": "drill.evacuation",
     "label": "Evacuation drill",
     "confirm": null,
     "read_on": "2026-12-17",
     "citation": "19 TAC 103.1209",
     "standing": "Rule"
    },
    "year": "2026-27",
    "owner": "d1000000-0000-0000-0000-000000000002",
    "state": "Open",
    "title": "Evacuation drill",
    "campus": "cd8b5c79-c491-4fed-bf0a-36279027e237",
    "due_on": "2027-07-31",
    "period": "Year",
    "status": "Open",
    "done_by": null,
    "done_on": null,
    "evidence": null,
    "starts_on": "2026-08-01",
    "owner_name": "Marcus Webb (synthetic)",
    "campus_name": "Lakeview Middle (demo)",
    "from_record": null,
    "requirement": "drill.evacuation"
   },
   {
    "id": "7d15de00-fb5e-4d33-ae3b-dc88827c043a",
    "seq": 1,
    "note": null,
    "rule": {
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-08-103-1215.pdf",
     "asks": "At least twice a year the district confirms that doors, window locks, fences and gates, panic alerts, 9-1-1 location data, key boxes and radios all work, and fixes what does not promptly.",
     "cite": "103.1215(d)(3)",
     "code": "door.maintenance",
     "label": "Maintenance checks",
     "confirm": null,
     "read_on": "2026-12-17",
     "citation": "19 TAC 103.1215",
     "standing": "Rule"
    },
    "year": "2026-27",
    "owner": "d1000000-0000-0000-0000-000000000002",
    "state": "Not yet open",
    "title": "Maintenance checks",
    "campus": "cd8b5c79-c491-4fed-bf0a-36279027e237",
    "due_on": "2027-07-31",
    "period": "Second half",
    "status": "Open",
    "done_by": null,
    "done_on": null,
    "evidence": null,
    "starts_on": "2027-02-01",
    "owner_name": "Marcus Webb (synthetic)",
    "campus_name": "Lakeview Middle (demo)",
    "from_record": null,
    "requirement": "door.maintenance"
   },
   {
    "id": "4b5f7b9b-97e9-4ffc-be8d-6b7d0cde8eb2",
    "seq": 1,
    "note": null,
    "rule": {
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
     "asks": "One shelter drill each school year, for severe weather or hazardous materials.",
     "cite": "103.1209",
     "code": "drill.shelter",
     "label": "Shelter drill",
     "confirm": null,
     "read_on": "2026-12-17",
     "citation": "19 TAC 103.1209",
     "standing": "Rule"
    },
    "year": "2026-27",
    "owner": "d1000000-0000-0000-0000-000000000002",
    "state": "Open",
    "title": "Shelter drill",
    "campus": "cd8b5c79-c491-4fed-bf0a-36279027e237",
    "due_on": "2027-07-31",
    "period": "Year",
    "status": "Open",
    "done_by": null,
    "done_on": null,
    "evidence": null,
    "starts_on": "2026-08-01",
    "owner_name": "Marcus Webb (synthetic)",
    "campus_name": "Lakeview Middle (demo)",
    "from_record": null,
    "requirement": "drill.shelter"
   },
   {
    "id": "d701beac-cdfe-4b3d-9e7a-ef0d0a61d8e3",
    "seq": 1,
    "note": null,
    "rule": {
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
     "asks": "The district names a person to see that each campus reviews every individualized education program and Section 504 plan for safety needs. Accommodations are documented locally, no personal information goes in the plan, and only staff may assist a student.",
     "cite": "103.1209(d)",
     "code": "drill.accommodations",
     "label": "Drill accommodations",
     "confirm": null,
     "read_on": "2026-12-17",
     "citation": "19 TAC 103.1209",
     "standing": "Rule"
    },
    "year": "2026-27",
    "owner": "d1000000-0000-0000-0000-000000000001",
    "state": "Open",
    "title": "Drill accommodations",
    "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a",
    "due_on": "2027-07-31",
    "period": "Year",
    "status": "Open",
    "done_by": null,
    "done_on": null,
    "evidence": null,
    "starts_on": "2026-08-01",
    "owner_name": "Maya Ellison (synthetic)",
    "campus_name": "Riverbend Elementary (demo)",
    "from_record": null,
    "requirement": "drill.accommodations"
   },
   {
    "id": "80f22e61-ba1c-4b1d-8789-e488ea3e121c",
    "seq": 1,
    "note": null,
    "rule": {
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-08-103-1215.pdf",
     "asks": "At least twice a year the district confirms that doors, window locks, fences and gates, panic alerts, 9-1-1 location data, key boxes and radios all work, and fixes what does not promptly.",
     "cite": "103.1215(d)(3)",
     "code": "door.maintenance",
     "label": "Maintenance checks",
     "confirm": null,
     "read_on": "2026-12-17",
     "citation": "19 TAC 103.1215",
     "standing": "Rule"
    },
    "year": "2026-27",
    "owner": "d1000000-0000-0000-0000-000000000001",
    "state": "Not yet open",
    "title": "Maintenance checks",
    "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a",
    "due_on": "2027-07-31",
    "period": "Second half",
    "status": "Open",
    "done_by": null,
    "done_on": null,
    "evidence": null,
    "starts_on": "2027-02-01",
    "owner_name": "Maya Ellison (synthetic)",
    "campus_name": "Riverbend Elementary (demo)",
    "from_record": null,
    "requirement": "door.maintenance"
   },
   {
    "id": "11c6a278-632c-4288-81ef-33386b5d41cc",
    "seq": 1,
    "note": null,
    "rule": {
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
     "asks": "One secure drill each school year: practice locking the perimeter against a threat outside.",
     "cite": "103.1209",
     "code": "drill.secure",
     "label": "Secure drill",
     "confirm": null,
     "read_on": "2026-12-17",
     "citation": "19 TAC 103.1209",
     "standing": "Rule"
    },
    "year": "2026-27",
    "owner": "d1000000-0000-0000-0000-000000000001",
    "state": "Open",
    "title": "Secure drill",
    "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a",
    "due_on": "2027-07-31",
    "period": "Year",
    "status": "Open",
    "done_by": null,
    "done_on": null,
    "evidence": null,
    "starts_on": "2026-08-01",
    "owner_name": "Maya Ellison (synthetic)",
    "campus_name": "Riverbend Elementary (demo)",
    "from_record": null,
    "requirement": "drill.secure"
   },
   {
    "id": "123aacdb-fc40-4837-9c06-aad975d94d93",
    "seq": 1,
    "note": null,
    "rule": {
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
     "asks": "One shelter drill each school year, for severe weather or hazardous materials.",
     "cite": "103.1209",
     "code": "drill.shelter",
     "label": "Shelter drill",
     "confirm": null,
     "read_on": "2026-12-17",
     "citation": "19 TAC 103.1209",
     "standing": "Rule"
    },
    "year": "2026-27",
    "owner": "d1000000-0000-0000-0000-000000000001",
    "state": "Open",
    "title": "Shelter drill",
    "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a",
    "due_on": "2027-07-31",
    "period": "Year",
    "status": "Open",
    "done_by": null,
    "done_on": null,
    "evidence": null,
    "starts_on": "2026-08-01",
    "owner_name": "Maya Ellison (synthetic)",
    "campus_name": "Riverbend Elementary (demo)",
    "from_record": null,
    "requirement": "drill.shelter"
   },
   {
    "id": "b0e18414-6c45-4a5d-8559-d8211aa78cbf",
    "seq": 1,
    "note": null,
    "rule": {
     "url": "https://texas.public.law/statutes/tex._educ._code_section_37.108",
     "asks": "At least once every three years the district audits each facility by the Texas School Safety Center's procedures and reports the results to the board and to the Center.",
     "cite": "37.108(b)",
     "code": "audit.cycle",
     "label": "Safety and security audit",
     "confirm": "Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
     "read_on": "2026-12-16",
     "citation": "Educ. Code 37.108",
     "standing": "Law"
    },
    "year": "2026-2029",
    "owner": "e3000000-0000-0000-0000-000000000001",
    "state": "Open",
    "title": "Safety and security audit",
    "campus": null,
    "due_on": "2029-08-31",
    "period": "Cycle",
    "status": "Open",
    "done_by": null,
    "done_on": null,
    "evidence": null,
    "starts_on": "2026-09-01",
    "owner_name": "Nadia Brooks",
    "campus_name": "District",
    "from_record": null,
    "requirement": "audit.cycle"
   }
  ],
  "today": "2026-12-17",
  "years": [
   "2026-27"
  ],
  "can_manage": true,
  "can_complete_district": true
 },
 "ss_campuses": {
  "rules": {
   "fire": {
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
    "asks": "Fire drills follow the local fire authority. Where there is none, four each school year, two in each semester.",
    "cite": "103.1209",
    "code": "drill.fire",
    "label": "Fire drill",
    "confirm": "The count depends on the district's local fire authority. Enter what it asks on the campus's profile; until then the rule's own count is used.",
    "read_on": "2026-12-17",
    "citation": "19 TAC 103.1209",
    "standing": "Rule"
   },
   "rail": {
    "url": "https://texas.public.law/statutes/tex._educ._code_section_37.108",
    "asks": "A district with a facility within 1,000 yards of a railroad track includes a policy for a train derailment in its plan.",
    "cite": "37.108(d)",
    "code": "plan.rail",
    "label": "Train derailment",
    "confirm": "Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
    "read_on": "2026-12-16",
    "citation": "Educ. Code 37.108",
    "standing": "Law"
   },
   "polling": {
    "url": "https://texas.public.law/statutes/tex._educ._code_section_37.108",
    "asks": "A district includes in its plan a policy for buildings used as polling places.",
    "cite": "37.108(e)",
    "code": "plan.polling",
    "label": "Polling places",
    "confirm": "Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
    "read_on": "2026-12-16",
    "citation": "Educ. Code 37.108",
    "standing": "Law"
   }
  },
  "campuses": [
   {
    "name": "Founders High (demo)",
    "note": "Sample data. Nobody has answered the railroad question yet.",
    "campus": "5c5e8bca-0e0c-4cb6-810d-34fda64a9bca",
    "in_use": true,
    "near_rail": null,
    "principal": "Renee Castillo (synthetic)",
    "polling_place": true,
    "profile_saved": true,
    "fire_authority": null,
    "fire_drills_per_semester": null
   },
   {
    "name": "Lakeview Middle (demo)",
    "note": "Sample data. The made-up track runs behind the practice field.",
    "campus": "cd8b5c79-c491-4fed-bf0a-36279027e237",
    "in_use": true,
    "near_rail": true,
    "principal": "Marcus Webb (synthetic)",
    "polling_place": false,
    "profile_saved": true,
    "fire_authority": "Sample County Fire Marshal (made up)",
    "fire_drills_per_semester": 3
   },
   {
    "name": "Riverbend Elementary (demo)",
    "note": "Sample data",
    "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a",
    "in_use": true,
    "near_rail": false,
    "principal": "Maya Ellison (synthetic)",
    "polling_place": true,
    "profile_saved": true,
    "fire_authority": null,
    "fire_drills_per_semester": null
   }
  ],
  "can_setup": true
 },
 "ss_counsel": {
  "note": "Each default is the design's recommendation, not legal advice. It stays marked until the district records that its counsel has answered.",
  "questions": [
   {
    "id": "C1",
    "default": "Treated as one. Kept with the student record's retention and limited to the campus team.",
    "question": "Is a threat process log kept outside Sentinel an education record, and must it follow the keep-until-24 rule in Educ. Code 37.115(j-1)?",
    "settings": [
     {
      "key": "safety_threat_log_access",
      "label": "C1. Who may open the threat process log",
      "value": "Campus team"
     },
     {
      "key": "safety_threat_log_record_class",
      "label": "C1. How the threat process log is treated",
      "value": "Education record"
     }
    ],
    "confirmed": false
   },
   {
    "id": "C2",
    "default": "Nothing is deleted until counsel answers.",
    "question": "What retention applies to records with no series in the state schedule: weekly door inspections, drills other than fire drills, audits, state findings and corrective actions?",
    "settings": [
     {
      "key": "safety_retention_action",
      "label": "C2. What happens when a retention period ends",
      "value": "Keep everything"
     }
    ],
    "confirmed": false
   },
   {
    "id": "C3",
    "default": "Audits, plans, site plans, door registers and findings are marked security confidential. Every public request goes to the records officer.",
    "question": "Which records may be withheld under Gov. Code 418.177 and 418.181, and is the 37.108(c-2) verification sheet the full extent of what must be released?",
    "settings": [
     {
      "key": "safety_confidential_kinds",
      "label": "C3. Records marked security confidential",
      "value": [
       "Audits",
       "Plans",
       "Site plans",
       "Door registers",
       "Findings"
      ]
     },
     {
      "key": "safety_public_request_route",
      "label": "C3. Where a public request goes",
      "value": "Records officer"
     }
    ],
    "confirmed": false
   },
   {
    "id": "C4",
    "default": "Notice is posted as the board posts it. Each agenda item is marked open or closed. Closed material stays out of the public packet.",
    "question": "Which committee records are public, and what may be heard in closed session?",
    "settings": [
     {
      "key": "safety_committee_notice",
      "label": "C4. How committee meetings are noticed",
      "value": "As the board posts notice"
     }
    ],
    "confirmed": false
   },
   {
    "id": "C5",
    "default": "Kept out. Officers use the stack for site plans, drills and events only.",
    "question": "Are records made by a district police department or a school resource officer law enforcement unit records, and should any sit in this stack?",
    "settings": [
     {
      "key": "safety_police_records",
      "label": "C5. Law enforcement unit records",
      "value": "Kept out"
     }
    ],
    "confirmed": false
   },
   {
    "id": "C6",
    "default": "Site plan storage is on, and a district can switch it off until counsel confirms.",
    "question": "May security-sensitive records such as site plans be held in a hosted system, and does any state standard apply to that choice?",
    "settings": [
     {
      "key": "safety_site_plan_storage",
      "label": "C6. Store site plans here",
      "value": true
     }
    ],
    "confirmed": false
   },
   {
    "id": "C7",
    "default": "Counts only. No student is named in a drill record.",
    "question": "May the stack record that a student has a drill accommodation, or only a count?",
    "settings": [
     {
      "key": "safety_drill_accommodations",
      "label": "C7. Drill accommodations",
      "value": "Counts only"
     }
    ],
    "confirmed": false
   },
   {
    "id": "C8",
    "default": "The stack drafts from templates, a named person sends, and every draft says so until counsel approves the templates.",
    "question": "What must parent and staff notices say after an incident or before an active threat exercise, and who approves them?",
    "settings": [
     {
      "key": "safety_notice_templates_approved",
      "label": "C8. Counsel has approved the notice templates",
      "value": false
     }
    ],
    "confirmed": false
   }
  ]
 },
 "ss_grants": {
  "reads": [],
  "today": "2026-12-17",
  "grants": [
   {
    "id": "7d1fa0c6-b558-4eaa-a0bf-600a5c79b61b",
    "kind": "Threat process log",
    "state": "Active",
    "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a",
    "person": "d1000000-0000-0000-0000-000000000001",
    "reason": "Chairs the campus threat assessment team (sample)",
    "ends_on": "2027-07-05",
    "ended_by": null,
    "end_reason": null,
    "granted_by": "Nadia Brooks",
    "granted_on": "2026-12-17",
    "campus_name": "Riverbend Elementary (demo)",
    "person_name": "Maya Ellison (synthetic)"
   },
   {
    "id": "917d3757-98e4-4deb-8cf6-645593b68b34",
    "kind": "Reunification roster",
    "state": "Active",
    "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a",
    "person": "d1000000-0000-0000-0000-000000000001",
    "reason": "Leads reunification for the campus (sample)",
    "ends_on": "2027-07-05",
    "ended_by": null,
    "end_reason": null,
    "granted_by": "Nadia Brooks",
    "granted_on": "2026-12-17",
    "campus_name": "Riverbend Elementary (demo)",
    "person_name": "Maya Ellison (synthetic)"
   }
  ],
  "can_manage": true
 },
 "ss_rules": {
  "note": "What each source says, as read for this build. Statutes were read from an unofficial copy last verified May 26, 2025. Law, rule and guidance are kept apart. Nothing here is legal advice.",
  "topics": [
   {
    "items": [
     {
      "url": "https://texas.public.law/statutes/tex._educ._code_section_37.108",
      "asks": "The district adopts and carries out a multihazard emergency operations plan. It names a chain of command and covers portable buildings, people with disabilities, notifying parents, psychological safety and access for substitutes.",
      "cite": "37.108(a) and (f)",
      "code": "plan.eop",
      "label": "Emergency operations plan",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": "Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
      "read_on": "2026-12-16",
      "citation": "Educ. Code 37.108",
      "standing": "Law"
     },
     {
      "url": "https://texas.public.law/statutes/tex._educ._code_section_37.108",
      "asks": "The public may verify that the plan was reviewed within the last 12 months. The stack keeps the day of each review so the district can answer.",
      "cite": "37.108(c-2)",
      "code": "plan.review",
      "label": "The plan is reviewed each year",
      "scope": "District",
      "times": 1,
      "cadence": "Each school year",
      "confirm": "The stack treats this as a review to hold each school year. Confirm that reading. Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
      "read_on": "2026-12-16",
      "citation": "Educ. Code 37.108",
      "standing": "Law"
     },
     {
      "url": "https://tea.texas.gov/about-tea/news-and-multimedia/correspondence/taa-letters/school-safety-89th-legislative-updates",
      "asks": "The plan uses standard response protocol terms, covers prevention, mitigation, preparedness, response, reunification and recovery, and adds provisions for extracurricular activities.",
      "cite": "TEA, July 17, 2025",
      "code": "plan.eop_2025",
      "label": "What the plan covers from 2025",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": "This is the agency's description of the 2025 law. Confirm against the statute.",
      "read_on": "2026-12-16",
      "citation": "TEA letter, July 17, 2025",
      "standing": "Guidance"
     },
     {
      "url": "https://texas.public.law/statutes/tex._educ._code_section_37.108",
      "asks": "A district with a facility within 1,000 yards of a railroad track includes a policy for a train derailment in its plan.",
      "cite": "37.108(d)",
      "code": "plan.rail",
      "label": "Train derailment",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": "Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
      "read_on": "2026-12-16",
      "citation": "Educ. Code 37.108",
      "standing": "Law"
     },
     {
      "url": "https://texas.public.law/statutes/tex._educ._code_section_37.108",
      "asks": "A district includes in its plan a policy for buildings used as polling places.",
      "cite": "37.108(e)",
      "code": "plan.polling",
      "label": "Polling places",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": "Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
      "read_on": "2026-12-16",
      "citation": "Educ. Code 37.108",
      "standing": "Law"
     },
     {
      "url": "https://texas.public.law/statutes/tex._educ._code_section_37.2071",
      "asks": "When the Texas School Safety Center asks for the plan, the district sends it within 30 days and corrects what the Center finds. The Center escalates at one month and at three months.",
      "cite": "37.2071",
      "code": "plan.txssc_request",
      "label": "Sending the plan to the Center",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": "Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
      "read_on": "2026-12-17",
      "citation": "Educ. Code 37.2071",
      "standing": "Law"
     },
     {
      "url": "https://texas.public.law/statutes/tex._educ._code_section_37.108",
      "asks": "At least once every three years the district audits each facility by the Texas School Safety Center's procedures and reports the results to the board and to the Center.",
      "cite": "37.108(b)",
      "code": "audit.cycle",
      "label": "Safety and security audit",
      "scope": "District",
      "times": 1,
      "cadence": "Every three years",
      "confirm": "Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
      "read_on": "2026-12-16",
      "citation": "Educ. Code 37.108",
      "standing": "Law"
     },
     {
      "url": "https://txssc.txstate.edu/tools/ss-audit-toolkit/",
      "asks": "The cycle for school districts runs September 1, 2026 to August 31, 2029.",
      "cite": "TxSSC audit toolkit",
      "code": "audit.cycle_dates",
      "label": "The current audit cycle",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": "The Center had not set the reporting dates for this cycle when this was read. Confirm the dates with the Center.",
      "read_on": "2026-12-17",
      "citation": "TxSSC audit toolkit",
      "standing": "Guidance"
     },
     {
      "url": "https://texas.public.law/statutes/tex._educ._code_section_37.109",
      "asks": "The committee includes the board president, a second trustee, the superintendent, a classroom teacher, law enforcement, emergency management and two parents, among others the section names.",
      "cite": "37.109(a-1)",
      "code": "committee.members",
      "label": "Who sits on the committee",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": "The full list was not copied word for word. Confirm each seat against the section. Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
      "read_on": "2026-12-16",
      "citation": "Educ. Code 37.109",
      "standing": "Law"
     },
     {
      "url": "https://tea.texas.gov/about-tea/news-and-multimedia/correspondence/taa-letters/school-safety-89th-legislative-updates",
      "asks": "From 2025 the committee also includes a special education administrator.",
      "cite": "TEA, July 17, 2025",
      "code": "committee.sped",
      "label": "A special education administrator",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": "This is the agency's description of the 2025 law. Confirm against the statute.",
      "read_on": "2026-12-16",
      "citation": "TEA letter, July 17, 2025",
      "standing": "Guidance"
     },
     {
      "url": "https://texas.public.law/statutes/tex._educ._code_section_37.109",
      "asks": "The committee meets at least once during each academic semester and at least once during the summer.",
      "cite": "37.109(c)",
      "code": "committee.meets",
      "label": "When the committee meets",
      "scope": "District",
      "times": 1,
      "cadence": "Each semester and summer",
      "confirm": "Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
      "read_on": "2026-12-16",
      "citation": "Educ. Code 37.109",
      "standing": "Law"
     },
     {
      "url": "https://texas.public.law/statutes/tex._educ._code_section_37.109",
      "asks": "The committee's meetings fall under the open meetings law, with notice posted as for a board meeting. It may meet in closed session as that law allows.",
      "cite": "37.109(d)",
      "code": "committee.notice",
      "label": "Notice and open meetings",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": "Which items may be closed is a question for the district's counsel. Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
      "read_on": "2026-12-16",
      "citation": "Educ. Code 37.109",
      "standing": "Law"
     }
    ],
    "topic": "Plans, committee and audit"
   },
   {
    "items": [
     {
      "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-08-103-1215.pdf",
      "asks": "Exterior doors stay closed, latched and locked unless they are actively monitored or inside a secured area.",
      "cite": "103.1215",
      "code": "door.closed",
      "label": "Exterior doors closed, latched and locked",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": null,
      "read_on": "2026-12-17",
      "citation": "19 TAC 103.1215",
      "standing": "Rule"
     },
     {
      "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-08-103-1215.pdf",
      "asks": "Each exterior door is numbered on the inside and on the outside.",
      "cite": "103.1215",
      "code": "door.numbered",
      "label": "Every exterior door is numbered",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": null,
      "read_on": "2026-12-17",
      "citation": "19 TAC 103.1215",
      "standing": "Rule"
     },
     {
      "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-08-103-1215.pdf",
      "asks": "Board policy requires an inspection of every exterior door, during school hours, at least once a week. The findings go to the principal and the safety committee and are kept for the audit.",
      "cite": "103.1215(d)(1)",
      "code": "door.weekly",
      "label": "Weekly exterior door inspection",
      "scope": "Campus",
      "times": 1,
      "cadence": "Each week",
      "confirm": null,
      "read_on": "2026-12-17",
      "citation": "19 TAC 103.1215",
      "standing": "Rule"
     },
     {
      "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-08-103-1215.pdf",
      "asks": "At least twice a year the district confirms that doors, window locks, fences and gates, panic alerts, 9-1-1 location data, key boxes and radios all work, and fixes what does not promptly.",
      "cite": "103.1215(d)(3)",
      "code": "door.maintenance",
      "label": "Maintenance checks",
      "scope": "Campus",
      "times": 1,
      "cadence": "Twice a year",
      "confirm": null,
      "read_on": "2026-12-17",
      "citation": "19 TAC 103.1215",
      "standing": "Rule"
     },
     {
      "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-08-103-1215.pdf",
      "asks": "An accurate floor plan with door numbers, oriented to true north, is kept in each main office. Electronic copies go to 9-1-1, the Department of Public Safety, emergency service districts, law enforcement and first responders, who are allowed a walk-through.",
      "cite": "103.1215(d)(2)",
      "code": "site.plan",
      "label": "Site plans",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": null,
      "read_on": "2026-12-17",
      "citation": "19 TAC 103.1215",
      "standing": "Rule"
     },
     {
      "url": "https://tea.texas.gov/sites/default/files/taa-letters/taa-2026-09-24-school-safety-updates.pdf",
      "asks": "Each new, acquired or substantially renovated facility has a security review before students occupy it. From August 1, 2026 the review is certified in Sentinel.",
      "cite": "TEA, September 24, 2026",
      "code": "site.review",
      "label": "Security review of new space",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": "Recorded from the agency's letter. Confirm against 19 TAC 103.1215.",
      "read_on": "2026-12-17",
      "citation": "TEA letter, September 24, 2026",
      "standing": "Guidance"
     },
     {
      "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-08-103-1215.pdf",
      "asks": "Each year the district certifies that it meets the facility and operating standards, as part of the ongoing audit, keeps the certification and gives it to the agency on request.",
      "cite": "103.1215",
      "code": "cert.annual",
      "label": "Yearly certification",
      "scope": "District",
      "times": 1,
      "cadence": "Each school year",
      "confirm": null,
      "read_on": "2026-12-17",
      "citation": "19 TAC 103.1215",
      "standing": "Rule"
     },
     {
      "url": "https://tea.texas.gov/about-tea/news-and-multimedia/correspondence/taa-letters/school-safety-89th-legislative-updates",
      "asks": "From 2025-2026 every classroom has silent panic alert technology that reaches emergency services.",
      "cite": "TEA, July 17, 2025 (Educ. Code 37.117)",
      "code": "equip.panic",
      "label": "Silent panic alert technology",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": "This is the agency's description of the 2025 law. Confirm against the statute.",
      "read_on": "2026-12-16",
      "citation": "TEA letter, July 17, 2025",
      "standing": "Guidance"
     },
     {
      "url": "https://tea.texas.gov/about-tea/news-and-multimedia/correspondence/taa-letters/school-safety-89th-legislative-updates",
      "asks": "From 2025-2026 each campus keeps at least one breaching tool and one ballistic shield.",
      "cite": "TEA, July 17, 2025",
      "code": "equip.breach",
      "label": "Breaching tool and ballistic shield",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": "This is the agency's description of the 2025 law. Confirm against the statute.",
      "read_on": "2026-12-16",
      "citation": "TEA letter, July 17, 2025",
      "standing": "Guidance"
     }
    ],
    "topic": "Buildings, doors and equipment"
   },
   {
    "items": [
     {
      "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
      "asks": "One secure drill each school year: practice locking the perimeter against a threat outside.",
      "cite": "103.1209",
      "code": "drill.secure",
      "label": "Secure drill",
      "scope": "Campus",
      "times": 1,
      "cadence": "Each school year",
      "confirm": null,
      "read_on": "2026-12-17",
      "citation": "19 TAC 103.1209",
      "standing": "Rule"
     },
     {
      "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
      "asks": "Two lockdown drills each school year, one in each semester: practice securing rooms against a threat inside.",
      "cite": "103.1209",
      "code": "drill.lockdown",
      "label": "Lockdown drill",
      "scope": "Campus",
      "times": 1,
      "cadence": "Each semester",
      "confirm": null,
      "read_on": "2026-12-17",
      "citation": "19 TAC 103.1209",
      "standing": "Rule"
     },
     {
      "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
      "asks": "One evacuation drill each school year: practice leaving the building.",
      "cite": "103.1209",
      "code": "drill.evacuation",
      "label": "Evacuation drill",
      "scope": "Campus",
      "times": 1,
      "cadence": "Each school year",
      "confirm": null,
      "read_on": "2026-12-17",
      "citation": "19 TAC 103.1209",
      "standing": "Rule"
     },
     {
      "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
      "asks": "One shelter drill each school year, for severe weather or hazardous materials.",
      "cite": "103.1209",
      "code": "drill.shelter",
      "label": "Shelter drill",
      "scope": "Campus",
      "times": 1,
      "cadence": "Each school year",
      "confirm": null,
      "read_on": "2026-12-17",
      "citation": "19 TAC 103.1209",
      "standing": "Rule"
     },
     {
      "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
      "asks": "Fire drills follow the local fire authority. Where there is none, four each school year, two in each semester.",
      "cite": "103.1209",
      "code": "drill.fire",
      "label": "Fire drill",
      "scope": "Campus",
      "times": 2,
      "cadence": "Each semester",
      "confirm": "The count depends on the district's local fire authority. Enter what it asks on the campus's profile; until then the rule's own count is used.",
      "read_on": "2026-12-17",
      "citation": "19 TAC 103.1209",
      "standing": "Rule"
     },
     {
      "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
      "asks": "The district names a person to see that each campus reviews every individualized education program and Section 504 plan for safety needs. Accommodations are documented locally, no personal information goes in the plan, and only staff may assist a student.",
      "cite": "103.1209(d)",
      "code": "drill.accommodations",
      "label": "Drill accommodations",
      "scope": "Campus",
      "times": 1,
      "cadence": "Each school year",
      "confirm": null,
      "read_on": "2026-12-17",
      "citation": "19 TAC 103.1209",
      "standing": "Rule"
     },
     {
      "url": "https://www.law.cornell.edu/regulations/texas/19-Tex-Admin-Code-SS-103-1211",
      "asks": "Optional. If one is held: two weeks' notice, people opt in, no surprise, an after-action review, and data sent to the Texas School Safety Center.",
      "cite": "103.1211",
      "code": "exercise.active",
      "label": "Active threat exercise",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": "Read from an unofficial copy. Confirm the notice period and what is sent before holding one.",
      "read_on": "2026-12-17",
      "citation": "19 TAC 103.1211",
      "standing": "Rule"
     },
     {
      "url": "https://tea.texas.gov/sites/default/files/taa-letters/taa-2026-09-24-school-safety-updates.pdf",
      "asks": "From September 23, 2026: a written site security and medical plan for an event of more than 250 people, one uniformed peace officer for each 1,000 at an event of more than 1,000, emergency equipment ready and a named incident commander.",
      "cite": "TEA, September 24, 2026 (19 TAC 103.1217)",
      "code": "event.plan",
      "label": "Extracurricular events",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": "The rule's text was not read. Recorded from the agency's letter. Confirm against 19 TAC 103.1217.",
      "read_on": "2026-12-17",
      "citation": "TEA letter, September 24, 2026",
      "standing": "Guidance"
     }
    ],
    "topic": "Drills, exercises and events"
   },
   {
    "items": [
     {
      "url": "https://texas.public.law/statutes/tex._educ._code_section_37.115",
      "asks": "The board sets up a threat assessment and safe and supportive school team to serve each campus. Members complete training from the Texas School Safety Center or a regional education service center.",
      "cite": "37.115(c)",
      "code": "threat.team",
      "label": "A team for each campus",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": "Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
      "read_on": "2026-12-16",
      "citation": "Educ. Code 37.115",
      "standing": "Law"
     },
     {
      "url": "https://txssc.txstate.edu/tools/tam-toolkit/requirements",
      "asks": "When the student receives special education, the team adds a member who knows the student's disability.",
      "cite": "TxSSC",
      "code": "threat.sped",
      "label": "Special education knowledge",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": "This is the Center's summary of the 2025 law. Confirm against the statute.",
      "read_on": "2026-12-17",
      "citation": "TxSSC threat assessment requirements",
      "standing": "Guidance"
     },
     {
      "url": "https://texas.public.law/statutes/tex._educ._code_section_37.115",
      "asks": "The parent is told before the assessment, invited to take part, and given the findings afterward.",
      "cite": "37.115(f-1) and (f-2)",
      "code": "threat.parent",
      "label": "Telling the parent",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": "Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
      "read_on": "2026-12-16",
      "citation": "Educ. Code 37.115",
      "standing": "Law"
     },
     {
      "url": "https://texas.public.law/statutes/tex._educ._code_section_37.115",
      "asks": "A serious risk is reported to the superintendent at once, and the superintendent tries at once to reach the parent.",
      "cite": "37.115(h)",
      "code": "threat.serious",
      "label": "A serious risk",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": "Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
      "read_on": "2026-12-16",
      "citation": "Educ. Code 37.115",
      "standing": "Law"
     },
     {
      "url": "https://tea.texas.gov/about-tea/news-and-multimedia/correspondence/taa-letters/school-safety-89th-legislative-updates",
      "asks": "Teaching staff who may be affected are told about a threat to the campus as soon as it is safe and practicable.",
      "cite": "TEA, July 17, 2025",
      "code": "threat.staff",
      "label": "Telling teaching staff",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": "This is the agency's description of the 2025 law. Confirm against the statute.",
      "read_on": "2026-12-16",
      "citation": "TEA letter, July 17, 2025",
      "standing": "Guidance"
     },
     {
      "url": "https://regulations.justia.com/states/texas/title-19/part-2/chapter-103/subchapter-cc/section-103-1213",
      "asks": "Every assessment is conducted and reported in Sentinel with the State's instrument, manual and field guide. Assessments move with a student through Sentinel.",
      "cite": "103.1213",
      "code": "threat.sentinel",
      "label": "Assessments are done in Sentinel",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": "Read from an unofficial copy. No source read says whether a district may keep its own notes outside Sentinel; this stack keeps none.",
      "read_on": "2026-12-17",
      "citation": "19 TAC 103.1213",
      "standing": "Rule"
     },
     {
      "url": "https://texas.public.law/statutes/tex._educ._code_section_37.115",
      "asks": "Team materials stay in the student's school record until the student turns 24.",
      "cite": "37.115(j-1)",
      "code": "threat.record",
      "label": "How long the record is kept",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": "Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
      "read_on": "2026-12-16",
      "citation": "Educ. Code 37.115",
      "standing": "Law"
     }
    ],
    "topic": "Threat assessment"
   },
   {
    "items": [
     {
      "url": "https://texas.public.law/statutes/tex._educ._code_section_37.1084",
      "asks": "A regional team tests campus access each year and reviews door logs. The superintendent has seven days' notice. The report goes to the superintendent and the safety committee.",
      "cite": "37.1084",
      "code": "monitor.ida",
      "label": "Intruder detection audit",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": "Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
      "read_on": "2026-12-17",
      "citation": "Educ. Code 37.1084",
      "standing": "Law"
     },
     {
      "url": "https://tea.texas.gov/about-tea/government-relations-and-legal/government-relations/report-on-school-safety-and-security-in-texas-2024-2025.pdf",
      "asks": "Within 60 calendar days of a finding: put it on a board agenda, fix door defects, train staff and substitutes in person, send the agency an improvement plan, and review it at the next committee meeting.",
      "cite": "TEA report, 2024-2025",
      "code": "monitor.corrective",
      "label": "After a finding",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": "From the agency's report, as guidance. Confirm the steps and the 60 days against the finding letter the district receives.",
      "read_on": "2026-12-17",
      "citation": "TEA report, 2024-2025",
      "standing": "Guidance"
     },
     {
      "url": "https://texas.public.law/statutes/tex._educ._code_section_37.1083",
      "asks": "The agency assesses access control, emergency procedures and the other duties about once every four years, chosen at random, and reports the corrective actions it requires.",
      "cite": "37.1083",
      "code": "monitor.dva",
      "label": "District vulnerability assessment",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": "Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
      "read_on": "2026-12-16",
      "citation": "Educ. Code 37.1083",
      "standing": "Law"
     },
     {
      "url": "https://regulations.justia.com/states/texas/title-19/part-2/chapter-103/subchapter-cc/section-103-1213",
      "asks": "By June 30 each year the district enters next year's calendar and verifies facility addresses and emergency contacts. Changes are entered within three business days and closures at once.",
      "cite": "103.1213(e)(3)",
      "code": "sentinel.upkeep",
      "label": "Sentinel upkeep",
      "scope": "District",
      "times": 1,
      "cadence": "Each school year",
      "confirm": "Read from an unofficial copy. Confirm the date for the year in hand.",
      "read_on": "2026-12-17",
      "citation": "19 TAC 103.1213",
      "standing": "Rule"
     },
     {
      "url": "https://regulations.justia.com/states/texas/title-19/part-2/chapter-103/subchapter-cc/section-103-1213",
      "asks": "Events such as a firearm found on campus or a bomb or terroristic threat are reported in Sentinel. That does not replace the report to local law enforcement.",
      "cite": "103.1213(e)(3)(D)",
      "code": "sentinel.events",
      "label": "Emergency events",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": "Read from an unofficial copy. Confirm which events are listed.",
      "read_on": "2026-12-17",
      "citation": "19 TAC 103.1213",
      "standing": "Rule"
     },
     {
      "url": "https://tea2.tea.texas.gov/system/files/taa-letters/taa-2026-04-16-school-safety-updates.pdf",
      "asks": "Campuses with repeated audit findings are placed in tiers with closer oversight.",
      "cite": "TEA, April 16, 2026",
      "code": "monitor.enhanced",
      "label": "Enhanced monitoring",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": "Agency guidance. The tier is whatever the agency assigns.",
      "read_on": "2026-12-16",
      "citation": "TEA letter, April 16, 2026",
      "standing": "Guidance"
     },
     {
      "url": "https://tea.texas.gov/sites/default/files/taa-letters/taa-2026-09-24-school-safety-updates.pdf",
      "asks": "From September 1, 2026 the commissioner may assign a conservator when a district refuses monitoring or leaves a finding open for a year.",
      "cite": "TEA, September 24, 2026 (19 TAC 103.1219)",
      "code": "monitor.conservator",
      "label": "Conservator",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": "The rule's text was not read. Recorded from the agency's letter.",
      "read_on": "2026-12-17",
      "citation": "TEA letter, September 24, 2026",
      "standing": "Guidance"
     }
    ],
    "topic": "State monitoring"
   },
   {
    "items": [
     {
      "url": "https://tasb.org/resources/faqs-about-armed-security-officers",
      "asks": "An armed security officer is present at each campus in regular school hours, or the board claims a good cause exception with a written alternative standard.",
      "cite": "TASB (Educ. Code 37.0814)",
      "code": "people.officer",
      "label": "Armed officer at each campus",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": "The statute was not read. Recorded from an association's explanation. Confirm against Educ. Code 37.0814.",
      "read_on": "2026-12-17",
      "citation": "TASB, armed security officers",
      "standing": "Guidance"
     },
     {
      "url": "https://tea.texas.gov/about-tea/news-and-multimedia/correspondence/taa-letters/school-safety-89th-legislative-updates",
      "asks": "From 2025 a board reviews and renews a good cause exception every year.",
      "cite": "TEA, July 17, 2025",
      "code": "people.exception",
      "label": "Renewing a good cause exception",
      "scope": "District",
      "times": 1,
      "cadence": "Each school year",
      "confirm": "This is the agency's description of the 2025 law. It applies only to a district that claims an exception.",
      "read_on": "2026-12-16",
      "citation": "TEA letter, July 17, 2025",
      "standing": "Guidance"
     },
     {
      "url": "https://tea.texas.gov/about-tea/news-and-multimedia/correspondence/taa-letters/school-safety-89th-legislative-updates",
      "asks": "A district with school marshals adopts written regulations for them.",
      "cite": "TEA, July 17, 2025",
      "code": "people.marshals",
      "label": "School marshals",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": "This is the agency's description of the 2025 law. Confirm against the statute.",
      "read_on": "2026-12-16",
      "citation": "TEA letter, July 17, 2025",
      "standing": "Guidance"
     },
     {
      "url": "https://www.law.cornell.edu/regulations/texas/19-Tex-Admin-Code-SS-153-1015",
      "asks": "Employees who regularly work with students complete mental health training: half before 2026-2027, three quarters before 2027-2028 and all before 2028-2029.",
      "cite": "153.1015",
      "code": "people.mh_training",
      "label": "Mental health training",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": "Read from an unofficial copy. Confirm the shares and the years.",
      "read_on": "2026-12-17",
      "citation": "19 TAC 153.1015",
      "standing": "Rule"
     },
     {
      "url": "https://tea.texas.gov/about-tea/news-and-multimedia/correspondence/taa-letters/school-safety-89th-legislative-updates",
      "asks": "The district has a public information officer certified by the Texas Division of Emergency Management within a year of appointment, with continuing education each year.",
      "cite": "TEA, July 17, 2025",
      "code": "people.pio",
      "label": "Public information officer",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": "This is the agency's description of the 2025 law. Confirm against the statute.",
      "read_on": "2026-12-16",
      "citation": "TEA letter, July 17, 2025",
      "standing": "Guidance"
     },
     {
      "url": "https://tea.texas.gov/about-tea/news-and-multimedia/correspondence/taa-letters/school-safety-89th-legislative-updates",
      "asks": "The district attends the sheriff's school safety meetings: twice a year in a county of fewer than 350,000 people, once a year in a larger one.",
      "cite": "TEA, July 17, 2025",
      "code": "people.sheriff",
      "label": "Meetings with the sheriff",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": "This is the agency's description of the 2025 law. Confirm against the statute.",
      "read_on": "2026-12-16",
      "citation": "TEA letter, July 17, 2025",
      "standing": "Guidance"
     },
     {
      "url": "https://tea.texas.gov/about-tea/news-and-multimedia/correspondence/taa-letters/school-safety-89th-legislative-updates",
      "asks": "The allotment is spent only as the law allows, and the district certifies that in its audit. The letter gives it as $20 for each student in attendance and $33,540 for each campus.",
      "cite": "TEA, July 17, 2025 (Educ. Code 48.160)",
      "code": "money.allotment",
      "label": "School safety allotment",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": "The statute was not read and the amounts change by appropriation. Pause and confirm.",
      "read_on": "2026-12-16",
      "citation": "TEA letter, July 17, 2025",
      "standing": "Guidance"
     }
    ],
    "topic": "People, training and money"
   },
   {
    "items": [
     {
      "url": "https://texas.public.law/statutes/tex._educ._code_section_37.1083",
      "asks": "Audit and monitoring records are confidential under Government Code 418.177 and 418.181 and are not released as public information.",
      "cite": "37.1083(j)",
      "code": "conf.monitoring",
      "label": "Monitoring records are confidential",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": "The two Government Code sections were not read. What may be withheld is a question for the district's counsel. Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
      "read_on": "2026-12-16",
      "citation": "Educ. Code 37.1083",
      "standing": "Law"
     },
     {
      "url": "https://texas.public.law/statutes/tex._educ._code_section_37.108",
      "asks": "The public may still verify listed facts about the plan, such as that it exists, when it was reviewed, what drills are held and when the audit was done.",
      "cite": "37.108(c-2)",
      "code": "conf.public",
      "label": "What the public may verify",
      "scope": null,
      "times": null,
      "cadence": null,
      "confirm": "The list was not copied word for word. Confirm each item against the subsection before publishing. Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
      "read_on": "2026-12-16",
      "citation": "Educ. Code 37.108",
      "standing": "Law"
     }
    ],
    "topic": "Confidentiality and public access"
   }
  ],
  "sources": [
   {
    "id": "tec-37.108",
    "url": "https://texas.public.law/statutes/tex._educ._code_section_37.108",
    "kind": "Statute",
    "read": "Read from an unofficial copy that showed a verification date of May 26, 2025, before the 2025 changes took effect. The State's own statute pages did not open.",
    "says": "A district adopts and carries out a multihazard emergency operations plan, audits every facility at least once every three years by the Texas School Safety Center's procedures and reports the results to the board and the Center. Subsection (c-2) lists what the public may verify about the plan.",
    "title": "Multihazard emergency operations plan; safety and security audit",
    "read_on": "2026-12-16",
    "citation": "Educ. Code 37.108"
   },
   {
    "id": "tec-37.109",
    "url": "https://texas.public.law/statutes/tex._educ._code_section_37.109",
    "kind": "Statute",
    "read": "Read from an unofficial copy that showed a verification date of May 26, 2025, before the 2025 changes took effect.",
    "says": "Each district has a safety and security committee with named members. It meets at least once in each semester and once in the summer, and the open meetings law applies to it.",
    "title": "School safety and security committee",
    "read_on": "2026-12-16",
    "citation": "Educ. Code 37.109"
   },
   {
    "id": "tec-37.115",
    "url": "https://texas.public.law/statutes/tex._educ._code_section_37.115",
    "kind": "Statute",
    "read": "Read from an unofficial copy that showed a verification date of May 26, 2025, before the 2025 changes took effect.",
    "says": "The board sets up a threat assessment and safe and supportive school team to serve each campus. Members are trained. A parent is told before an assessment and given the findings. A serious risk goes to the superintendent at once. Team materials stay in the student's school record until the student turns 24.",
    "title": "Threat assessment and safe and supportive school program and team",
    "read_on": "2026-12-16",
    "citation": "Educ. Code 37.115"
   },
   {
    "id": "tec-37.1083",
    "url": "https://texas.public.law/statutes/tex._educ._code_section_37.1083",
    "kind": "Statute",
    "read": "Read from an unofficial copy that showed a verification date of May 26, 2025, before the 2025 changes took effect.",
    "says": "The Texas Education Agency monitors districts, including a detailed vulnerability assessment of each district about once every four years, chosen at random. The report goes to the superintendent and the safety committee. Subsection (j) makes the records confidential under Government Code 418.177 and 418.181.",
    "title": "Agency monitoring of school district safety and security requirements",
    "read_on": "2026-12-16",
    "citation": "Educ. Code 37.1083"
   },
   {
    "id": "tec-37.1084",
    "url": "https://texas.public.law/statutes/tex._educ._code_section_37.1084",
    "kind": "Statute",
    "read": "Read from an unofficial copy that showed a verification date of May 26, 2025, before the 2025 changes took effect.",
    "says": "A regional team carries out intruder detection audits each year. The superintendent is told seven days ahead. The report goes to the superintendent and the safety committee.",
    "title": "Regional school safety review teams",
    "read_on": "2026-12-17",
    "citation": "Educ. Code 37.1084"
   },
   {
    "id": "tec-37.117",
    "url": "https://texas.public.law/statutes/tex._educ._code_section_37.117",
    "kind": "Statute",
    "read": "Listed in the design's sources as read on December 16 or 17, 2026; the later day is recorded. Read from an unofficial copy verified May 26, 2025, which predates the 2025 additions, so what it now asks is recorded from the agency's July 17, 2025 letter.",
    "says": "The section the 2025 Legislature used for silent panic alert technology in classrooms and for maps given to emergency responders. Its current words were not read.",
    "title": "Silent panic alert technology; emergency response maps",
    "read_on": "2026-12-17",
    "citation": "Educ. Code 37.117"
   },
   {
    "id": "tec-37.2071",
    "url": "https://texas.public.law/statutes/tex._educ._code_section_37.2071",
    "kind": "Statute",
    "read": "Read from an unofficial copy that showed a verification date of May 26, 2025, before the 2025 changes took effect.",
    "says": "The Texas School Safety Center reviews district plans on a cycle. A district sends its plan within 30 days of a request and corrects what the Center finds. The Center escalates at one month and at three months, and an uncorrected plan leads to a public hearing and can lead to a conservator.",
    "title": "District multihazard emergency operations plan review and verification",
    "read_on": "2026-12-17",
    "citation": "Educ. Code 37.2071"
   },
   {
    "id": "tec-37.0814",
    "url": "https://statutes.capitol.texas.gov/Docs/ED/htm/ED.37.htm#37.0814",
    "kind": "Statute",
    "read": null,
    "says": "NOT READ. What is recorded about the armed officer and the good cause exception comes from the Texas Association of School Boards' explanation and the agency's July 17, 2025 letter, as guidance.",
    "title": "Armed security officer required at each campus",
    "read_on": null,
    "citation": "Educ. Code 37.0814"
   },
   {
    "id": "tec-48.160",
    "url": "https://statutes.capitol.texas.gov/Docs/ED/htm/ED.48.htm#48.160",
    "kind": "Statute",
    "read": null,
    "says": "NOT READ. The allotment's amounts and uses are recorded from the agency's July 17, 2025 letter, as guidance.",
    "title": "School safety allotment",
    "read_on": null,
    "citation": "Educ. Code 48.160"
   },
   {
    "id": "gov-418",
    "url": "https://statutes.capitol.texas.gov/Docs/GV/htm/GV.418.htm",
    "kind": "Statute",
    "read": null,
    "says": "NOT READ. Cited here only through Educ. Code 37.1083(j) and 19 TAC 103.1213(d), which name these two sections.",
    "title": "Confidentiality of certain information relating to emergency response and critical infrastructure",
    "read_on": null,
    "citation": "Gov't Code 418.177 and 418.181"
   },
   {
    "id": "tac-103.1209",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
    "kind": "Regulation",
    "read": "Read word for word from the adopted text on the Texas Education Agency's site (amended effective July 26, 2026).",
    "says": "Sets how many of each drill a campus holds in a school year, and what a district does about drills for students with an individualized education program or a Section 504 plan.",
    "title": "Mandatory school drills",
    "read_on": "2026-12-17",
    "citation": "19 TAC 103.1209"
   },
   {
    "id": "tac-103.1215",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-08-103-1215.pdf",
    "kind": "Regulation",
    "read": "Read word for word from the adopted text on the Texas Education Agency's site (effective September 1, 2026, replacing 19 TAC 61.1031).",
    "says": "The facility and operating standards: door numbering, exterior doors closed, latched and locked, weekly exterior door inspections, twice-yearly maintenance checks, site plans given to responders, a yearly certification, and that the records are kept.",
    "title": "School safety requirements",
    "read_on": "2026-12-17",
    "citation": "19 TAC 103.1215"
   },
   {
    "id": "tac-103.1211",
    "url": "https://www.law.cornell.edu/regulations/texas/19-Tex-Admin-Code-SS-103-1211",
    "kind": "Regulation",
    "read": "Read from an unofficial copy (Cornell Legal Information Institute), not from the State's own site.",
    "says": "An active threat exercise is optional. A district that holds one gives notice, lets people opt in, does not surprise them, reviews it afterward and sends data to the Texas School Safety Center.",
    "title": "Active threat exercises",
    "read_on": "2026-12-17",
    "citation": "19 TAC 103.1211"
   },
   {
    "id": "tac-103.1213",
    "url": "https://regulations.justia.com/states/texas/title-19/part-2/chapter-103/subchapter-cc/section-103-1213",
    "kind": "Regulation",
    "read": "Read from an unofficial copy (Justia), not from the State's own site.",
    "says": "A district uses the State's Sentinel system for threat assessments, monitoring documents, its calendar, addresses, emergency contacts, closures and emergency events.",
    "title": "Sentinel reporting",
    "read_on": "2026-12-17",
    "citation": "19 TAC 103.1213"
   },
   {
    "id": "tac-153.1015",
    "url": "https://www.law.cornell.edu/regulations/texas/19-Tex-Admin-Code-SS-153-1015",
    "kind": "Regulation",
    "read": "Read from an unofficial copy (Cornell Legal Information Institute), not from the State's own site.",
    "says": "Sets the share of employees who regularly work with students that must have completed mental health training before each school year.",
    "title": "Mental health training",
    "read_on": "2026-12-17",
    "citation": "19 TAC 153.1015"
   },
   {
    "id": "tac-103.1217",
    "url": "https://tea.texas.gov/sites/default/files/taa-letters/taa-2026-09-24-school-safety-updates.pdf",
    "kind": "Regulation",
    "read": null,
    "says": "NOT READ. The rule's text was not read. What it asks is recorded from the agency's September 24, 2026 letter, as guidance.",
    "title": "Safety at extracurricular events",
    "read_on": null,
    "citation": "19 TAC 103.1217"
   },
   {
    "id": "tac-103.1219",
    "url": "https://tea.texas.gov/sites/default/files/taa-letters/taa-2026-09-24-school-safety-updates.pdf",
    "kind": "Regulation",
    "read": null,
    "says": "NOT READ. The rule's text was not read. What it does is recorded from the agency's September 24, 2026 letter, as guidance.",
    "title": "Conservator for school safety",
    "read_on": null,
    "citation": "19 TAC 103.1219"
   },
   {
    "id": "tea-2025-07-17",
    "url": "https://tea.texas.gov/about-tea/news-and-multimedia/correspondence/taa-letters/school-safety-89th-legislative-updates",
    "kind": "Agency guidance",
    "read": "Read on the Texas Education Agency's site. It is the agency's description of the 2025 laws, not the laws' text.",
    "says": "Describes what the 2025 Legislature changed: plan contents, the committee's members, silent panic alert technology, a breaching tool and a ballistic shield at each campus, maps for responders, the yearly renewal of a good cause exception, a certified public information officer, meetings with the sheriff, and the safety allotment.",
    "title": "School Safety: 89th Legislative Updates",
    "read_on": "2026-12-16",
    "citation": "TEA letter, July 17, 2025"
   },
   {
    "id": "tea-2025-01-23",
    "url": "https://tea.texas.gov/about-tea/news-and-multimedia/correspondence/taa-letters/required-reporting-through-sentinel",
    "kind": "Agency guidance",
    "read": "Read on the Texas Education Agency's site.",
    "says": "Explains the Sentinel reporting rule: the calendar, addresses and emergency contacts, closures recorded at once, and monitoring documents on request.",
    "title": "Required Reporting Through Sentinel",
    "read_on": "2026-12-16",
    "citation": "TEA letter, January 23, 2025"
   },
   {
    "id": "tea-2025-04-17",
    "url": "https://tea.texas.gov/about-tea/news-and-multimedia/correspondence/taa-letters/behavioral-threat-assessments-in-sentinel",
    "kind": "Agency guidance",
    "read": "Listed in the design's sources as read on December 16 or 17, 2026; the later day is recorded. Read on the Texas Education Agency's site.",
    "says": "From August 1, 2025, threat assessment teams conduct and report every assessment in Sentinel with the State's instrument, manual and field guide.",
    "title": "Behavioral Threat Assessments in Sentinel",
    "read_on": "2026-12-17",
    "citation": "TEA letter, April 17, 2025"
   },
   {
    "id": "tea-2026-04-16",
    "url": "https://tea2.tea.texas.gov/system/files/taa-letters/taa-2026-04-16-school-safety-updates.pdf",
    "kind": "Agency guidance",
    "read": "Read on the Texas Education Agency's site.",
    "says": "Describes the enhanced monitoring tiers for campuses with repeated intruder detection findings, and that emergency events are reported in Sentinel.",
    "title": "School Safety Updates",
    "read_on": "2026-12-16",
    "citation": "TEA letter, April 16, 2026"
   },
   {
    "id": "tea-2026-09-24",
    "url": "https://tea.texas.gov/sites/default/files/taa-letters/taa-2026-09-24-school-safety-updates.pdf",
    "kind": "Agency guidance",
    "read": "Read on the Texas Education Agency's site.",
    "says": "Announces the rules in force for 2026-2027: amended drills (103.1209), the safety requirements (103.1215), extracurricular events (103.1217) and the conservator rule (103.1219), and that security reviews of new space are certified in Sentinel from August 1, 2026.",
    "title": "School Safety Updates",
    "read_on": "2026-12-17",
    "citation": "TEA letter, September 24, 2026"
   },
   {
    "id": "tea-report-2024-25",
    "url": "https://tea.texas.gov/about-tea/government-relations-and-legal/government-relations/report-on-school-safety-and-security-in-texas-2024-2025.pdf",
    "kind": "Agency guidance",
    "read": "Read on the Texas Education Agency's site.",
    "says": "What the agency found in its audits and assessments, and what it asks of a district after an intruder detection finding.",
    "title": "Report on School Safety and Security in Texas, 2024-2025",
    "read_on": "2026-12-17",
    "citation": "TEA report, 2024-2025"
   },
   {
    "id": "txssc-audit",
    "url": "https://txssc.txstate.edu/tools/ss-audit-toolkit/",
    "kind": "Agency guidance",
    "read": "Read on the Texas School Safety Center's site.",
    "says": "The Center's audit procedures. The current cycle for school districts runs September 1, 2026 to August 31, 2029. The reporting dates for the cycle were not yet set when this was read.",
    "title": "Safety and security audit toolkit",
    "read_on": "2026-12-17",
    "citation": "TxSSC audit toolkit"
   },
   {
    "id": "txssc-bta",
    "url": "https://txssc.txstate.edu/tools/tam-toolkit/requirements",
    "kind": "Agency guidance",
    "read": "Read on the Texas School Safety Center's site.",
    "says": "The Center's summary of what the law asks of a threat assessment team, including a member who knows the student's disability when the student receives special education.",
    "title": "Behavioral threat assessment requirements",
    "read_on": "2026-12-17",
    "citation": "TxSSC threat assessment requirements"
   },
   {
    "id": "tasb-armed",
    "url": "https://tasb.org/resources/faqs-about-armed-security-officers",
    "kind": "Other guidance",
    "read": "Listed in the design's sources as read on December 16 or 17, 2026; the later day is recorded. An association's explanation, not the law and not an agency.",
    "says": "Explains the armed officer at each campus and the good cause exception a board may claim with a written alternative standard.",
    "title": "Frequently asked questions about armed security officers",
    "read_on": "2026-12-17",
    "citation": "TASB, armed security officers"
   },
   {
    "id": "tsl-sd",
    "url": "https://www.tsl.texas.gov/slrm/localretention/schedule_sd",
    "kind": "Records schedule",
    "read": "Read on the Texas State Library and Archives Commission's site. The series are also in this repository's records knowledge base, verified December 2, 2026.",
    "says": "Part 14, School Safety Records, names evacuation and fire exit plans, fire drill records and fire safety inspection reports. Part 18 names visitor logs. No series was found that names threat assessments, safety audits, lockdown drills or door inspections.",
    "title": "Retention Schedule for Records of Public School Districts, third edition",
    "read_on": "2026-12-17",
    "citation": "Local Schedule SD"
   }
  ],
  "retention": [
   {
    "what": "A fire drill record",
    "basis": "Local Schedule SD, Part 14: Fire drill records.",
    "period": "3 years.",
    "record": "fire_drill",
    "series": "SD3525-02"
   },
   {
    "what": "A fire safety inspection report",
    "basis": "Local Schedule SD, Part 14: Fire safety inspection reports.",
    "period": "5 years.",
    "record": "fire_inspection",
    "series": "SD3525-03"
   },
   {
    "what": "An evacuation or fire exit plan",
    "basis": "Local Schedule SD, Part 14: Evacuation and fire exit plans. US means until superseded.",
    "period": "US.",
    "record": "evacuation_plan",
    "series": "SD3525-01"
   },
   {
    "what": "Threat assessment team materials",
    "basis": "Educ. Code 37.115(j-1), read from an unofficial copy. The case itself is in Sentinel; this stack holds only that the steps happened. Counsel has not confirmed how this stack's log is classified.",
    "period": "Until the student turns 24.",
    "record": "threat_log",
    "series": null
   },
   {
    "what": "A weekly exterior door inspection or a maintenance check",
    "basis": "No series in Local Schedule SD was found that names it. 19 TAC 103.1215 says the records are kept for the audit and gives no period.",
    "period": "UNVERIFIED — LEGAL REVIEW REQUIRED",
    "record": "door_inspection",
    "series": null
   },
   {
    "what": "A drill other than a fire drill, and its review",
    "basis": "No series in Local Schedule SD was found that names lockdown, secure, evacuation or shelter drills.",
    "period": "UNVERIFIED — LEGAL REVIEW REQUIRED",
    "record": "drill",
    "series": null
   },
   {
    "what": "A safety and security audit, its findings and corrective actions",
    "basis": "No series in Local Schedule SD was found that names a safety and security audit.",
    "period": "UNVERIFIED — LEGAL REVIEW REQUIRED",
    "record": "audit",
    "series": null
   },
   {
    "what": "Safety and security committee agendas and minutes",
    "basis": "Whether the committee's minutes fall under the governing body's minutes series is a question for the records officer and counsel.",
    "period": "UNVERIFIED — LEGAL REVIEW REQUIRED",
    "record": "committee",
    "series": null
   },
   {
    "what": "The emergency operations plan and its reviews",
    "basis": "Only evacuation and fire exit plans are named in Part 14. No series was found for the plan as a whole.",
    "period": "UNVERIFIED — LEGAL REVIEW REQUIRED",
    "record": "plan",
    "series": null
   }
  ],
  "retention_action": "Keep everything"
 },
 "ss_report_options": {
  "campuses": [
   {
    "name": "Founders High (demo)",
    "campus": "5c5e8bca-0e0c-4cb6-810d-34fda64a9bca"
   },
   {
    "name": "Lakeview Middle (demo)",
    "campus": "cd8b5c79-c491-4fed-bf0a-36279027e237"
   },
   {
    "name": "Riverbend Elementary (demo)",
    "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a"
   }
  ],
  "problems": [
   "Unlocked",
   "Does not latch",
   "Does not close",
   "Propped open",
   "Number missing",
   "Lock or hardware broken",
   "Other"
  ]
 },
 "ss_door_walk": {
  "name": "Founders High (demo)",
  "week": {
   "by": "Eli Navarro",
   "day": "2026-12-15",
   "week": "2026-12-14",
   "state": "Inspected",
   "failed": 1,
   "reason": null,
   "checked": 9,
   "entered": "2026-12-15",
   "noted_by": null,
   "noted_on": null,
   "inspection": "42ef13a7-455d-49cf-bb0a-8b4a97bf8738"
  },
  "doors": [
   {
    "id": "4ee79403-aed0-4fe1-a7e6-90134e173689",
    "kind": "Exterior",
    "number": "1",
    "location": "Main entrance, by the front office",
    "open_report": null,
    "primary_entrance": true
   },
   {
    "id": "babee963-cf23-4e26-bb3c-c603c38765a5",
    "kind": "Exterior",
    "number": "2",
    "location": "Student parking entrance",
    "open_report": null,
    "primary_entrance": false
   },
   {
    "id": "b06b9674-ad6e-4ec7-a789-a4fb126449de",
    "kind": "Exterior",
    "number": "3",
    "location": "Fine arts wing",
    "open_report": null,
    "primary_entrance": false
   },
   {
    "id": "9bd720aa-f72a-4cbf-bd2a-db104c95fe8e",
    "kind": "Exterior",
    "number": "4",
    "location": "Career and technical wing, to the shop yard",
    "open_report": "Does not latch",
    "primary_entrance": false
   },
   {
    "id": "6e0c54ba-d8e9-4d99-be1b-922ea4583b7b",
    "kind": "Exterior",
    "number": "5",
    "location": "Gym, north side",
    "open_report": null,
    "primary_entrance": false
   },
   {
    "id": "34fb948c-e1aa-4be5-a893-daf820ebdee9",
    "kind": "Exterior",
    "number": "6",
    "location": "Gym, south side",
    "open_report": null,
    "primary_entrance": false
   },
   {
    "id": "b63068bf-ed93-4bb7-8b54-4ff68a20d884",
    "kind": "Exterior",
    "number": "7",
    "location": "Cafeteria, to the service drive",
    "open_report": null,
    "primary_entrance": false
   },
   {
    "id": "6c863c9b-71e6-4eea-99d3-2a1bc42b0eff",
    "kind": "Exterior",
    "number": "8",
    "location": "Library courtyard",
    "open_report": null,
    "primary_entrance": false
   },
   {
    "id": "75983442-bc90-4905-9e86-8ea2275f9a9b",
    "kind": "Portable",
    "number": "P1",
    "location": "Portable building 1, west lot",
    "open_report": null,
    "primary_entrance": false
   }
  ],
  "rules": [
   {
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-08-103-1215.pdf",
    "asks": "Board policy requires an inspection of every exterior door, during school hours, at least once a week. The findings go to the principal and the safety committee and are kept for the audit.",
    "cite": "103.1215(d)(1)",
    "code": "door.weekly",
    "label": "Weekly exterior door inspection",
    "confirm": null,
    "read_on": "2026-12-17",
    "citation": "19 TAC 103.1215",
    "standing": "Rule"
   },
   {
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-08-103-1215.pdf",
    "asks": "At least twice a year the district confirms that doors, window locks, fences and gates, panic alerts, 9-1-1 location data, key boxes and radios all work, and fixes what does not promptly.",
    "cite": "103.1215(d)(3)",
    "code": "door.maintenance",
    "label": "Maintenance checks",
    "confirm": null,
    "read_on": "2026-12-17",
    "citation": "19 TAC 103.1215",
    "standing": "Rule"
   }
  ],
  "stamp": {
   "says": "Do not release. Send every public request to the district's records officer.",
   "label": "Security confidential",
   "counsel": "Counsel has not confirmed which records may be withheld (question C3). This is the default."
  },
  "today": "2026-12-17",
  "campus": "5c5e8bca-0e0c-4cb6-810d-34fda64a9bca",
  "problems": [
   "Unlocked",
   "Does not latch",
   "Does not close",
   "Propped open",
   "Number missing",
   "Lock or hardware broken",
   "Other"
  ],
  "entry_days": 7,
  "maintenance_items": [
   "Exterior doors",
   "Window locks",
   "Fences and gates",
   "Panic alerts",
   "9-1-1 location data",
   "Key boxes",
   "Radios"
  ]
 },
 "ss_door_weeks": {
  "can": {
   "note": true,
   "inspect": true
  },
  "name": "Founders High (demo)",
  "rule": {
   "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-08-103-1215.pdf",
   "asks": "Board policy requires an inspection of every exterior door, during school hours, at least once a week. The findings go to the principal and the safety committee and are kept for the audit.",
   "cite": "103.1215(d)(1)",
   "code": "door.weekly",
   "label": "Weekly exterior door inspection",
   "confirm": null,
   "read_on": "2026-12-17",
   "citation": "19 TAC 103.1215",
   "standing": "Rule"
  },
  "weeks": [
   {
    "by": "Eli Navarro",
    "day": "2026-12-15",
    "week": "2026-12-14",
    "state": "Inspected",
    "failed": 1,
    "reason": null,
    "checked": 9,
    "entered": "2026-12-15",
    "noted_by": null,
    "noted_on": null,
    "inspection": "42ef13a7-455d-49cf-bb0a-8b4a97bf8738"
   },
   {
    "by": "Eli Navarro",
    "day": "2026-12-08",
    "week": "2026-12-07",
    "state": "Inspected",
    "failed": 0,
    "reason": null,
    "checked": 9,
    "entered": "2026-12-08",
    "noted_by": null,
    "noted_on": null,
    "inspection": "20f7fa3a-e867-43d9-8421-3708902582ba"
   },
   {
    "by": "Eli Navarro",
    "day": "2026-12-01",
    "week": "2026-11-30",
    "state": "Not during school hours",
    "failed": 0,
    "reason": null,
    "checked": 9,
    "entered": "2026-12-01",
    "noted_by": null,
    "noted_on": null,
    "inspection": "de46c164-b66f-4f6a-9565-7d983d25788b"
   },
   {
    "by": "Eli Navarro",
    "day": "2026-11-24",
    "week": "2026-11-23",
    "state": "Inspected",
    "failed": 0,
    "reason": null,
    "checked": 9,
    "entered": "2026-11-24",
    "noted_by": null,
    "noted_on": null,
    "inspection": "6e0b1ecb-4fdd-407b-a1e3-509db3dc663a"
   },
   {
    "by": "Eli Navarro",
    "day": "2026-11-17",
    "week": "2026-11-16",
    "state": "Inspected",
    "failed": 0,
    "reason": null,
    "checked": 9,
    "entered": "2026-11-17",
    "noted_by": null,
    "noted_on": null,
    "inspection": "dea19b60-2d14-48ec-b2d6-31f591b6c52a"
   },
   {
    "by": "Eli Navarro",
    "day": "2026-11-10",
    "week": "2026-11-09",
    "state": "Inspected",
    "failed": 0,
    "reason": null,
    "checked": 9,
    "entered": "2026-11-10",
    "noted_by": null,
    "noted_on": null,
    "inspection": "494577c9-d3fe-454d-b604-ae70cbcb5830"
   },
   {
    "by": "Eli Navarro",
    "day": "2026-11-03",
    "week": "2026-11-02",
    "state": "Inspected",
    "failed": 0,
    "reason": null,
    "checked": 9,
    "entered": "2026-11-03",
    "noted_by": null,
    "noted_on": null,
    "inspection": "0e9492c8-a5c6-4f75-90a9-563fd6aafcc8"
   },
   {
    "by": "Eli Navarro",
    "day": "2026-10-27",
    "week": "2026-10-26",
    "state": "Inspected",
    "failed": 0,
    "reason": null,
    "checked": 9,
    "entered": "2026-10-27",
    "noted_by": null,
    "noted_on": null,
    "inspection": "c9183306-b582-4844-8b34-3f4b7566389a"
   }
  ],
  "campus": "5c5e8bca-0e0c-4cb6-810d-34fda64a9bca",
  "checks": []
 },
 "ss_doors": {
  "can": {
   "manage": true,
   "inspect": true
  },
  "name": "Founders High (demo)",
  "doors": [
   {
    "id": "4ee79403-aed0-4fe1-a7e6-90134e173689",
    "kind": "Exterior",
    "note": null,
    "in_use": true,
    "number": "1",
    "weekly": true,
    "location": "Main entrance, by the front office",
    "last_checked": "2026-12-15",
    "open_reports": 0,
    "numbered_inside": true,
    "numbered_outside": true,
    "primary_entrance": true
   },
   {
    "id": "babee963-cf23-4e26-bb3c-c603c38765a5",
    "kind": "Exterior",
    "note": null,
    "in_use": true,
    "number": "2",
    "weekly": true,
    "location": "Student parking entrance",
    "last_checked": "2026-12-15",
    "open_reports": 0,
    "numbered_inside": true,
    "numbered_outside": true,
    "primary_entrance": false
   },
   {
    "id": "b06b9674-ad6e-4ec7-a789-a4fb126449de",
    "kind": "Exterior",
    "note": null,
    "in_use": true,
    "number": "3",
    "weekly": true,
    "location": "Fine arts wing",
    "last_checked": "2026-12-15",
    "open_reports": 0,
    "numbered_inside": true,
    "numbered_outside": true,
    "primary_entrance": false
   },
   {
    "id": "9bd720aa-f72a-4cbf-bd2a-db104c95fe8e",
    "kind": "Exterior",
    "note": null,
    "in_use": true,
    "number": "4",
    "weekly": true,
    "location": "Career and technical wing, to the shop yard",
    "last_checked": "2026-12-15",
    "open_reports": 1,
    "numbered_inside": true,
    "numbered_outside": true,
    "primary_entrance": false
   },
   {
    "id": "6e0c54ba-d8e9-4d99-be1b-922ea4583b7b",
    "kind": "Exterior",
    "note": null,
    "in_use": true,
    "number": "5",
    "weekly": true,
    "location": "Gym, north side",
    "last_checked": "2026-12-15",
    "open_reports": 0,
    "numbered_inside": true,
    "numbered_outside": true,
    "primary_entrance": false
   },
   {
    "id": "34fb948c-e1aa-4be5-a893-daf820ebdee9",
    "kind": "Exterior",
    "note": null,
    "in_use": true,
    "number": "6",
    "weekly": true,
    "location": "Gym, south side",
    "last_checked": "2026-12-15",
    "open_reports": 0,
    "numbered_inside": true,
    "numbered_outside": true,
    "primary_entrance": false
   },
   {
    "id": "b63068bf-ed93-4bb7-8b54-4ff68a20d884",
    "kind": "Exterior",
    "note": null,
    "in_use": true,
    "number": "7",
    "weekly": true,
    "location": "Cafeteria, to the service drive",
    "last_checked": "2026-12-15",
    "open_reports": 0,
    "numbered_inside": true,
    "numbered_outside": true,
    "primary_entrance": false
   },
   {
    "id": "6c863c9b-71e6-4eea-99d3-2a1bc42b0eff",
    "kind": "Exterior",
    "note": null,
    "in_use": true,
    "number": "8",
    "weekly": true,
    "location": "Library courtyard",
    "last_checked": "2026-12-15",
    "open_reports": 0,
    "numbered_inside": true,
    "numbered_outside": true,
    "primary_entrance": false
   },
   {
    "id": "75983442-bc90-4905-9e86-8ea2275f9a9b",
    "kind": "Portable",
    "note": null,
    "in_use": true,
    "number": "P1",
    "weekly": true,
    "location": "Portable building 1, west lot",
    "last_checked": "2026-12-15",
    "open_reports": 0,
    "numbered_inside": true,
    "numbered_outside": true,
    "primary_entrance": false
   }
  ],
  "kinds": [
   "Exterior",
   "Exterior classroom",
   "Portable",
   "Interior classroom",
   "Other"
  ],
  "rules": [
   {
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-08-103-1215.pdf",
    "asks": "Each exterior door is numbered on the inside and on the outside.",
    "cite": "103.1215",
    "code": "door.numbered",
    "label": "Every exterior door is numbered",
    "confirm": null,
    "read_on": "2026-12-17",
    "citation": "19 TAC 103.1215",
    "standing": "Rule"
   },
   {
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-08-103-1215.pdf",
    "asks": "Exterior doors stay closed, latched and locked unless they are actively monitored or inside a secured area.",
    "cite": "103.1215",
    "code": "door.closed",
    "label": "Exterior doors closed, latched and locked",
    "confirm": null,
    "read_on": "2026-12-17",
    "citation": "19 TAC 103.1215",
    "standing": "Rule"
   },
   {
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-08-103-1215.pdf",
    "asks": "Board policy requires an inspection of every exterior door, during school hours, at least once a week. The findings go to the principal and the safety committee and are kept for the audit.",
    "cite": "103.1215(d)(1)",
    "code": "door.weekly",
    "label": "Weekly exterior door inspection",
    "confirm": null,
    "read_on": "2026-12-17",
    "citation": "19 TAC 103.1215",
    "standing": "Rule"
   },
   {
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-08-103-1215.pdf",
    "asks": "At least twice a year the district confirms that doors, window locks, fences and gates, panic alerts, 9-1-1 location data, key boxes and radios all work, and fixes what does not promptly.",
    "cite": "103.1215(d)(3)",
    "code": "door.maintenance",
    "label": "Maintenance checks",
    "confirm": null,
    "read_on": "2026-12-17",
    "citation": "19 TAC 103.1215",
    "standing": "Rule"
   }
  ],
  "stamp": {
   "says": "Do not release. Send every public request to the district's records officer.",
   "label": "Security confidential",
   "counsel": "Counsel has not confirmed which records may be withheld (question C3). This is the default."
  },
  "campus": "5c5e8bca-0e0c-4cb6-810d-34fda64a9bca",
  "inspectors": []
 },
 "ss_deficiencies": {
  "can": {
   "work": true
  },
  "show": "Open",
  "stamp": {
   "says": "Do not release. Send every public request to the district's records officer.",
   "label": "Security confidential",
   "counsel": "Counsel has not confirmed which records may be withheld (question C3). This is the default."
  },
  "reports": [
   {
    "id": "03297064-cd75-41fd-a1ca-2f2697563f34",
    "door": "9bd720aa-f72a-4cbf-bd2a-db104c95fe8e",
    "what": "Door 4",
    "steps": [
     {
      "at": "2026-12-17T07:32:32.862585-06:00",
      "by": null,
      "note": "Work order WO-1066",
      "step": "Repair opened"
     },
     {
      "at": "2026-12-17T07:32:32.862585-06:00",
      "by": null,
      "note": "Weekly inspection",
      "step": "Reported"
     }
    ],
    "where": "Career and technical wing, to the shop yard",
    "campus": "5c5e8bca-0e0c-4cb6-810d-34fda64a9bca",
    "detail": "Swings shut and bounces back open. Sample data.",
    "source": "Weekly inspection",
    "status": "Repair opened",
    "attempt": 1,
    "problem": "Does not latch",
    "fix_note": null,
    "fixed_by": null,
    "fixed_on": null,
    "priority": "High",
    "days_open": 2,
    "work_order": "WO-1066",
    "campus_name": "Founders High (demo)",
    "recheck_due": null,
    "reported_by": "Eli Navarro",
    "reported_on": "2026-12-15",
    "needs_repair": true,
    "recheck_late": false,
    "recheck_note": null,
    "rechecked_by": null,
    "rechecked_on": null,
    "closed_reason": null,
    "mine_to_recheck": false
   }
  ],
  "recheck_days": 5
 },
 "ss_drills": {
  "can": {
   "record": true,
   "take_back": true
  },
  "asks": [
   {
    "held": 0,
    "kind": "Secure",
    "rule": {
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
     "asks": "One secure drill each school year: practice locking the perimeter against a threat outside.",
     "cite": "103.1209",
     "code": "drill.secure",
     "label": "Secure drill",
     "confirm": null,
     "read_on": "2026-12-17",
     "citation": "19 TAC 103.1209",
     "standing": "Rule"
    },
    "asked": 1,
    "items": [
     {
      "item": "c0f1e7b8-4e75-4647-9e8a-41b2d74a3d09",
      "state": "Open",
      "title": "Secure drill",
      "due_on": "2027-07-31",
      "period": "Year",
      "status": "Open",
      "done_on": null,
      "planned": null,
      "proposed": "2027-04-06",
      "starts_on": "2026-08-01"
     }
    ],
    "overdue": 0
   },
   {
    "held": 1,
    "kind": "Lockdown",
    "rule": {
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
     "asks": "Two lockdown drills each school year, one in each semester: practice securing rooms against a threat inside.",
     "cite": "103.1209",
     "code": "drill.lockdown",
     "label": "Lockdown drill",
     "confirm": null,
     "read_on": "2026-12-17",
     "citation": "19 TAC 103.1209",
     "standing": "Rule"
    },
    "asked": 2,
    "items": [
     {
      "item": "e1a3f38d-411e-4088-af4c-70fff0894da3",
      "state": "Done",
      "title": "Lockdown drill",
      "due_on": "2026-12-31",
      "period": "Fall",
      "status": "Done",
      "done_on": "2026-11-19",
      "planned": null,
      "proposed": null,
      "starts_on": "2026-08-01"
     },
     {
      "item": "b730d370-c172-4eb5-b330-420606ff21cb",
      "state": "Not yet open",
      "title": "Lockdown drill",
      "due_on": "2027-05-31",
      "period": "Spring",
      "status": "Open",
      "done_on": null,
      "planned": null,
      "proposed": "2027-04-13",
      "starts_on": "2027-01-01"
     }
    ],
    "overdue": 0
   },
   {
    "held": 0,
    "kind": "Evacuation",
    "rule": {
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
     "asks": "One evacuation drill each school year: practice leaving the building.",
     "cite": "103.1209",
     "code": "drill.evacuation",
     "label": "Evacuation drill",
     "confirm": null,
     "read_on": "2026-12-17",
     "citation": "19 TAC 103.1209",
     "standing": "Rule"
    },
    "asked": 1,
    "items": [
     {
      "item": "7d21cfc3-f41c-402c-9c82-905ace983b71",
      "state": "Open",
      "title": "Evacuation drill",
      "due_on": "2027-07-31",
      "period": "Year",
      "status": "Open",
      "done_on": null,
      "planned": null,
      "proposed": "2027-02-16",
      "starts_on": "2026-08-01"
     }
    ],
    "overdue": 0
   },
   {
    "held": 0,
    "kind": "Shelter",
    "rule": {
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
     "asks": "One shelter drill each school year, for severe weather or hazardous materials.",
     "cite": "103.1209",
     "code": "drill.shelter",
     "label": "Shelter drill",
     "confirm": null,
     "read_on": "2026-12-17",
     "citation": "19 TAC 103.1209",
     "standing": "Rule"
    },
    "asked": 1,
    "items": [
     {
      "item": "0996307e-b052-4042-8fab-c2993226b579",
      "state": "Open",
      "title": "Shelter drill",
      "due_on": "2027-07-31",
      "period": "Year",
      "status": "Open",
      "done_on": null,
      "planned": null,
      "proposed": "2027-05-26",
      "starts_on": "2026-08-01"
     }
    ],
    "overdue": 0
   },
   {
    "held": 1,
    "kind": "Fire",
    "rule": {
     "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
     "asks": "Fire drills follow the local fire authority. Where there is none, four each school year, two in each semester.",
     "cite": "103.1209",
     "code": "drill.fire",
     "label": "Fire drill",
     "confirm": "The count depends on the district's local fire authority. Enter what it asks on the campus's profile; until then the rule's own count is used.",
     "read_on": "2026-12-17",
     "citation": "19 TAC 103.1209",
     "standing": "Rule"
    },
    "asked": 4,
    "items": [
     {
      "item": "4398b1a6-e8a3-47d3-92e5-126f81eec3e1",
      "state": "Done",
      "title": "Fire drill (1 of 2)",
      "due_on": "2026-12-31",
      "period": "Fall",
      "status": "Done",
      "done_on": "2026-10-15",
      "planned": null,
      "proposed": null,
      "starts_on": "2026-08-01"
     },
     {
      "item": "b09907d0-29ba-4876-9719-ea8c89336d23",
      "state": "Due soon",
      "title": "Fire drill (2 of 2)",
      "due_on": "2026-12-31",
      "period": "Fall",
      "status": "Open",
      "done_on": null,
      "planned": null,
      "proposed": null,
      "starts_on": "2026-08-01"
     },
     {
      "item": "071bf4fc-0b47-4627-9102-879438189e9f",
      "state": "Not yet open",
      "title": "Fire drill (1 of 2)",
      "due_on": "2027-05-31",
      "period": "Spring",
      "status": "Open",
      "done_on": null,
      "planned": null,
      "proposed": "2027-02-04",
      "starts_on": "2027-01-01"
     },
     {
      "item": "feb40304-a7d2-44d7-8493-b78af5ef2a5f",
      "state": "Not yet open",
      "title": "Fire drill (2 of 2)",
      "due_on": "2027-05-31",
      "period": "Spring",
      "status": "Open",
      "done_on": null,
      "planned": null,
      "proposed": "2027-03-10",
      "starts_on": "2027-01-01"
     }
    ],
    "overdue": 0
   }
  ],
  "name": "Founders High (demo)",
  "term": "Fall",
  "year": "2026-27",
  "kinds": [
   "Secure",
   "Lockdown",
   "Evacuation",
   "Shelter",
   "Fire"
  ],
  "campus": "5c5e8bca-0e0c-4cb6-810d-34fda64a9bca",
  "drills": [
   {
    "id": "3e73ad3c-5b85-4b67-93e2-09877e37ba45",
    "day": null,
    "kind": "Evacuation",
    "late": false,
    "notes": null,
    "campus": "5c5e8bca-0e0c-4cb6-810d-34fda64a9bca",
    "led_by": "d1000000-0000-0000-0000-000000000003",
    "status": "Cancelled",
    "minutes": null,
    "announced": null,
    "followups": [],
    "logged_by": null,
    "logged_on": null,
    "planned_on": "2026-12-07",
    "started_at": null,
    "campus_name": "Founders High (demo)",
    "counted_for": null,
    "led_by_name": "Renee Castillo (synthetic)",
    "participants": null,
    "cancelled_reason": "Storm warning that morning (sample data)",
    "accommodations_count": null,
    "accommodations_reviewed": null
   },
   {
    "id": "5d666772-662c-41aa-833f-d74a79749245",
    "day": "2026-11-19",
    "kind": "Lockdown",
    "late": false,
    "notes": "Sample data.",
    "campus": "5c5e8bca-0e0c-4cb6-810d-34fda64a9bca",
    "led_by": "d1000000-0000-0000-0000-000000000003",
    "status": "Held",
    "minutes": 15,
    "announced": true,
    "followups": [],
    "logged_by": "Renee Castillo (synthetic)",
    "logged_on": "2026-11-19",
    "planned_on": "2026-11-19",
    "started_at": "10:45",
    "campus_name": "Founders High (demo)",
    "counted_for": "Lockdown drill",
    "led_by_name": "Renee Castillo (synthetic)",
    "participants": 1165,
    "cancelled_reason": null,
    "accommodations_count": 14,
    "accommodations_reviewed": true
   },
   {
    "id": "25cc4b62-6749-494c-8982-c2160b716767",
    "day": "2026-10-15",
    "kind": "Fire",
    "late": false,
    "notes": "Sample data.",
    "campus": "5c5e8bca-0e0c-4cb6-810d-34fda64a9bca",
    "led_by": "d1000000-0000-0000-0000-000000000003",
    "status": "Held",
    "minutes": 7,
    "announced": true,
    "followups": [],
    "logged_by": "Renee Castillo (synthetic)",
    "logged_on": "2026-10-15",
    "planned_on": "2026-10-15",
    "started_at": "09:55",
    "campus_name": "Founders High (demo)",
    "counted_for": "Fire drill (1 of 2)",
    "led_by_name": "Renee Castillo (synthetic)",
    "participants": 1180,
    "cancelled_reason": null,
    "accommodations_count": 14,
    "accommodations_reviewed": true
   }
  ],
  "retention": [
   {
    "what": "A fire drill record",
    "basis": "Local Schedule SD, Part 14: Fire drill records.",
    "period": "3 years.",
    "series": "SD3525-02"
   },
   {
    "what": "A drill other than a fire drill, and its review",
    "basis": "No series in Local Schedule SD was found that names lockdown, secure, evacuation or shelter drills.",
    "period": "UNVERIFIED — LEGAL REVIEW REQUIRED",
    "series": null
   }
  ],
  "accommodations": {
   "rule": {
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-07-103-1209.pdf",
    "asks": "The district names a person to see that each campus reviews every individualized education program and Section 504 plan for safety needs. Accommodations are documented locally, no personal information goes in the plan, and only staff may assist a student.",
    "cite": "103.1209(d)",
    "code": "drill.accommodations",
    "label": "Drill accommodations",
    "confirm": null,
    "read_on": "2026-12-17",
    "citation": "19 TAC 103.1209",
    "standing": "Rule"
   },
   "counsel": "Counsel has not confirmed what may be recorded (question C7). This is the default: a count, never a name.",
   "records": "Counts only"
  },
  "calendar_built": true,
  "followup_kinds": [
   "Building",
   "Training",
   "Procedure",
   "Communication",
   "Other"
  ]
 },
 "ss_exercises": {
  "can": {
   "manage": true
  },
  "rule": {
   "url": "https://www.law.cornell.edu/regulations/texas/19-Tex-Admin-Code-SS-103-1211",
   "asks": "Optional. If one is held: two weeks' notice, people opt in, no surprise, an after-action review, and data sent to the Texas School Safety Center.",
   "cite": "103.1211",
   "code": "exercise.active",
   "label": "Active threat exercise",
   "confirm": "Read from an unofficial copy. Confirm the notice period and what is sent before holding one.",
   "read_on": "2026-12-17",
   "citation": "19 TAC 103.1211",
   "standing": "Rule"
  },
  "notices": "Counsel has not approved the notice wording (question C8). The stack sends no notice: it records the day the district sent its own.",
  "exercises": [
   {
    "id": "3fa96d29-5ab0-4d44-aca2-60d936e80d52",
    "note": "With the made-up Sample County Sheriff's Office. Sample data.",
    "state": "Planned",
    "campus": "5c5e8bca-0e0c-4cb6-810d-34fda64a9bca",
    "checks": [
     {
      "ok": true,
      "asks": "Notice two weeks before",
      "shows": "Sent 27 days before"
     },
     {
      "ok": true,
      "asks": "People chose to take part",
      "shows": "Yes"
     },
     {
      "ok": true,
      "asks": "Announced as an exercise: no surprise",
      "shows": "Yes"
     },
     {
      "ok": null,
      "asks": "After-action review",
      "shows": "After the exercise"
     },
     {
      "ok": null,
      "asks": "Data sent to the Texas School Safety Center",
      "shows": "After the exercise"
     }
    ],
    "opt_in": true,
    "held_on": null,
    "announced": true,
    "notice_how": "Letter home and a staff message (sample data)",
    "planned_on": "2027-01-10",
    "campus_name": "Founders High (demo)",
    "cancelled_on": null,
    "data_sent_on": null,
    "notice_sent_on": "2026-12-14",
    "review_done_on": null
   }
  ]
 },
 "ss_plans": {
  "can": {
   "district": true,
   "requests": true,
   "restricted": true
  },
  "plans": [
   {
    "id": "2bd22825-4aa2-4747-a5c0-222a0516e80d",
    "can": {
     "manage": true
    },
    "kind": "District plan",
    "note": "Sample data",
    "title": "District multihazard emergency operations plan",
    "campus": null,
    "covers": {
     "rail": true,
     "phases": true,
     "polling": true,
     "portables": true,
     "srp_terms": true,
     "substitutes": true,
     "disabilities": true,
     "extracurricular": false,
     "chain_of_command": true,
     "parent_notification": true,
     "psychological_safety": true
    },
    "parent": null,
    "status": "Adopted",
    "annexes": [
     {
      "id": "f67aa86b-8eeb-4dbd-876c-0a8d81544a8f",
      "can": {
       "manage": true
      },
      "kind": "Annex",
      "note": "Sample data",
      "title": "Annex R: radio channels and call signs",
      "campus": null,
      "covers": {},
      "parent": "2bd22825-4aa2-4747-a5c0-222a0516e80d",
      "status": "Draft",
      "held_at": null,
      "missing": 0,
      "reviews": [],
      "version": null,
      "adopted_by": null,
      "adopted_on": null,
      "restricted": true,
      "campus_name": "District",
      "last_review": null,
      "reviewed_this_year": false
     },
     {
      "id": "f6854da3-be1f-45f4-ab02-4b73d48c6894",
      "can": {
       "manage": true
      },
      "kind": "Annex",
      "note": "Sample data",
      "title": "Annex W: severe weather",
      "campus": null,
      "covers": {},
      "parent": "2bd22825-4aa2-4747-a5c0-222a0516e80d",
      "status": "Draft",
      "held_at": null,
      "missing": 0,
      "reviews": [],
      "version": null,
      "adopted_by": null,
      "adopted_on": null,
      "restricted": false,
      "campus_name": "District",
      "last_review": null,
      "reviewed_this_year": false
     }
    ],
    "held_at": "Safety office, binder 1 (sample)",
    "missing": 1,
    "reviews": [],
    "version": "2026.1",
    "adopted_by": "Board, regular meeting (sample data)",
    "adopted_on": "2026-08-19",
    "restricted": false,
    "campus_name": "District",
    "last_review": null,
    "restricted_hidden": 0,
    "reviewed_this_year": false
   },
   {
    "id": "5a47a174-752d-4f0a-8e8c-4655e97d64f6",
    "can": {
     "manage": true
    },
    "kind": "Campus plan",
    "note": null,
    "title": "Riverbend Elementary campus plan",
    "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a",
    "covers": {},
    "parent": null,
    "status": "Adopted",
    "annexes": [],
    "held_at": "Front office (sample)",
    "missing": 9,
    "reviews": [],
    "version": "2026.1",
    "adopted_by": "Principal (sample data)",
    "adopted_on": "2026-09-18",
    "restricted": false,
    "campus_name": "Riverbend Elementary (demo)",
    "last_review": null,
    "restricted_hidden": 0,
    "reviewed_this_year": false
   },
   {
    "id": "7e501552-ab40-4906-acf8-24bf8a68de2d",
    "can": {
     "manage": true
    },
    "kind": "Campus plan",
    "note": null,
    "title": "Lakeview Middle campus plan",
    "campus": "cd8b5c79-c491-4fed-bf0a-36279027e237",
    "covers": {},
    "parent": null,
    "status": "Adopted",
    "annexes": [],
    "held_at": "Front office (sample)",
    "missing": 9,
    "reviews": [],
    "version": "2026.1",
    "adopted_by": "Principal (sample data)",
    "adopted_on": "2026-09-23",
    "restricted": false,
    "campus_name": "Lakeview Middle (demo)",
    "last_review": null,
    "restricted_hidden": 0,
    "reviewed_this_year": false
   }
  ],
  "rules": [
   {
    "url": "https://texas.public.law/statutes/tex._educ._code_section_37.108",
    "asks": "The district adopts and carries out a multihazard emergency operations plan. It names a chain of command and covers portable buildings, people with disabilities, notifying parents, psychological safety and access for substitutes.",
    "cite": "37.108(a) and (f)",
    "code": "plan.eop",
    "label": "Emergency operations plan",
    "confirm": "Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
    "read_on": "2026-12-16",
    "citation": "Educ. Code 37.108",
    "standing": "Law"
   },
   {
    "url": "https://tea.texas.gov/about-tea/news-and-multimedia/correspondence/taa-letters/school-safety-89th-legislative-updates",
    "asks": "The plan uses standard response protocol terms, covers prevention, mitigation, preparedness, response, reunification and recovery, and adds provisions for extracurricular activities.",
    "cite": "TEA, July 17, 2025",
    "code": "plan.eop_2025",
    "label": "What the plan covers from 2025",
    "confirm": "This is the agency's description of the 2025 law. Confirm against the statute.",
    "read_on": "2026-12-16",
    "citation": "TEA letter, July 17, 2025",
    "standing": "Guidance"
   },
   {
    "url": "https://texas.public.law/statutes/tex._educ._code_section_37.108",
    "asks": "The public may verify that the plan was reviewed within the last 12 months. The stack keeps the day of each review so the district can answer.",
    "cite": "37.108(c-2)",
    "code": "plan.review",
    "label": "The plan is reviewed each year",
    "confirm": "The stack treats this as a review to hold each school year. Confirm that reading. Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
    "read_on": "2026-12-16",
    "citation": "Educ. Code 37.108",
    "standing": "Law"
   },
   {
    "url": "https://texas.public.law/statutes/tex._educ._code_section_37.108",
    "asks": "A district with a facility within 1,000 yards of a railroad track includes a policy for a train derailment in its plan.",
    "cite": "37.108(d)",
    "code": "plan.rail",
    "label": "Train derailment",
    "confirm": "Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
    "read_on": "2026-12-16",
    "citation": "Educ. Code 37.108",
    "standing": "Law"
   },
   {
    "url": "https://texas.public.law/statutes/tex._educ._code_section_37.108",
    "asks": "A district includes in its plan a policy for buildings used as polling places.",
    "cite": "37.108(e)",
    "code": "plan.polling",
    "label": "Polling places",
    "confirm": "Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
    "read_on": "2026-12-16",
    "citation": "Educ. Code 37.108",
    "standing": "Law"
   },
   {
    "url": "https://texas.public.law/statutes/tex._educ._code_section_37.2071",
    "asks": "When the Texas School Safety Center asks for the plan, the district sends it within 30 days and corrects what the Center finds. The Center escalates at one month and at three months.",
    "cite": "37.2071",
    "code": "plan.txssc_request",
    "label": "Sending the plan to the Center",
    "confirm": "Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
    "read_on": "2026-12-17",
    "citation": "Educ. Code 37.2071",
    "standing": "Law"
   }
  ],
  "stamp": {
   "says": "Do not release. Send every public request to the district's records officer.",
   "label": "Security confidential",
   "counsel": "Counsel has not confirmed which records may be withheld (question C3). This is the default."
  },
  "today": "2026-12-17",
  "covers": [
   {
    "key": "chain_of_command",
    "code": "plan.eop",
    "label": "A chain of command"
   },
   {
    "key": "portables",
    "code": "plan.eop",
    "label": "Portable buildings"
   },
   {
    "key": "disabilities",
    "code": "plan.eop",
    "label": "People with disabilities"
   },
   {
    "key": "parent_notification",
    "code": "plan.eop",
    "label": "Notifying parents"
   },
   {
    "key": "psychological_safety",
    "code": "plan.eop",
    "label": "Psychological safety"
   },
   {
    "key": "substitutes",
    "code": "plan.eop",
    "label": "Access for substitutes"
   },
   {
    "key": "srp_terms",
    "code": "plan.eop_2025",
    "label": "Standard response protocol terms"
   },
   {
    "key": "phases",
    "code": "plan.eop_2025",
    "label": "Prevention, mitigation, preparedness, response, reunification and recovery"
   },
   {
    "key": "extracurricular",
    "code": "plan.eop_2025",
    "label": "Extracurricular activities"
   },
   {
    "key": "rail",
    "code": "plan.rail",
    "label": "A train derailment, for campuses near a railroad"
   },
   {
    "key": "polling",
    "code": "plan.polling",
    "label": "Campuses used as polling places"
   }
  ],
  "polling": [
   "Founders High (demo)",
   "Riverbend Elementary (demo)"
  ],
  "requests": [
   {
    "id": "610c494d-8f0c-43e5-a457-ab40b7bddcf6",
    "note": "Sample data: no such request was made",
    "state": "Sent, waiting on the Center",
    "due_on": "2026-12-27",
    "sent_on": "2026-12-11",
    "findings": null,
    "fixed_on": null,
    "days_left": null,
    "escalation": null,
    "findings_on": null,
    "received_on": "2026-11-27"
   }
  ],
  "near_rail": [
   "Lakeview Middle (demo)"
  ],
  "campuses_without_plan": [
   "Founders High (demo)"
  ]
 },
 "ss_plans@safety_principal": {
  "can": {
   "district": false,
   "requests": false,
   "restricted": false
  },
  "plans": [
   {
    "id": "5a47a174-752d-4f0a-8e8c-4655e97d64f6",
    "can": {
     "manage": true
    },
    "kind": "Campus plan",
    "note": null,
    "title": "Riverbend Elementary campus plan",
    "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a",
    "covers": {},
    "parent": null,
    "status": "Adopted",
    "annexes": [],
    "held_at": "Front office (sample)",
    "missing": 9,
    "reviews": [],
    "version": "2026.1",
    "adopted_by": "Principal (sample data)",
    "adopted_on": "2026-09-18",
    "restricted": false,
    "campus_name": "Riverbend Elementary (demo)",
    "last_review": null,
    "restricted_hidden": 0,
    "reviewed_this_year": false
   }
  ],
  "rules": [
   {
    "url": "https://texas.public.law/statutes/tex._educ._code_section_37.108",
    "asks": "The district adopts and carries out a multihazard emergency operations plan. It names a chain of command and covers portable buildings, people with disabilities, notifying parents, psychological safety and access for substitutes.",
    "cite": "37.108(a) and (f)",
    "code": "plan.eop",
    "label": "Emergency operations plan",
    "confirm": "Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
    "read_on": "2026-12-16",
    "citation": "Educ. Code 37.108",
    "standing": "Law"
   },
   {
    "url": "https://tea.texas.gov/about-tea/news-and-multimedia/correspondence/taa-letters/school-safety-89th-legislative-updates",
    "asks": "The plan uses standard response protocol terms, covers prevention, mitigation, preparedness, response, reunification and recovery, and adds provisions for extracurricular activities.",
    "cite": "TEA, July 17, 2025",
    "code": "plan.eop_2025",
    "label": "What the plan covers from 2025",
    "confirm": "This is the agency's description of the 2025 law. Confirm against the statute.",
    "read_on": "2026-12-16",
    "citation": "TEA letter, July 17, 2025",
    "standing": "Guidance"
   },
   {
    "url": "https://texas.public.law/statutes/tex._educ._code_section_37.108",
    "asks": "The public may verify that the plan was reviewed within the last 12 months. The stack keeps the day of each review so the district can answer.",
    "cite": "37.108(c-2)",
    "code": "plan.review",
    "label": "The plan is reviewed each year",
    "confirm": "The stack treats this as a review to hold each school year. Confirm that reading. Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
    "read_on": "2026-12-16",
    "citation": "Educ. Code 37.108",
    "standing": "Law"
   },
   {
    "url": "https://texas.public.law/statutes/tex._educ._code_section_37.108",
    "asks": "A district with a facility within 1,000 yards of a railroad track includes a policy for a train derailment in its plan.",
    "cite": "37.108(d)",
    "code": "plan.rail",
    "label": "Train derailment",
    "confirm": "Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
    "read_on": "2026-12-16",
    "citation": "Educ. Code 37.108",
    "standing": "Law"
   },
   {
    "url": "https://texas.public.law/statutes/tex._educ._code_section_37.108",
    "asks": "A district includes in its plan a policy for buildings used as polling places.",
    "cite": "37.108(e)",
    "code": "plan.polling",
    "label": "Polling places",
    "confirm": "Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
    "read_on": "2026-12-16",
    "citation": "Educ. Code 37.108",
    "standing": "Law"
   },
   {
    "url": "https://texas.public.law/statutes/tex._educ._code_section_37.2071",
    "asks": "When the Texas School Safety Center asks for the plan, the district sends it within 30 days and corrects what the Center finds. The Center escalates at one month and at three months.",
    "cite": "37.2071",
    "code": "plan.txssc_request",
    "label": "Sending the plan to the Center",
    "confirm": "Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
    "read_on": "2026-12-17",
    "citation": "Educ. Code 37.2071",
    "standing": "Law"
   }
  ],
  "stamp": {
   "says": "Do not release. Send every public request to the district's records officer.",
   "label": "Security confidential",
   "counsel": "Counsel has not confirmed which records may be withheld (question C3). This is the default."
  },
  "today": "2026-12-17",
  "covers": [
   {
    "key": "chain_of_command",
    "code": "plan.eop",
    "label": "A chain of command"
   },
   {
    "key": "portables",
    "code": "plan.eop",
    "label": "Portable buildings"
   },
   {
    "key": "disabilities",
    "code": "plan.eop",
    "label": "People with disabilities"
   },
   {
    "key": "parent_notification",
    "code": "plan.eop",
    "label": "Notifying parents"
   },
   {
    "key": "psychological_safety",
    "code": "plan.eop",
    "label": "Psychological safety"
   },
   {
    "key": "substitutes",
    "code": "plan.eop",
    "label": "Access for substitutes"
   },
   {
    "key": "srp_terms",
    "code": "plan.eop_2025",
    "label": "Standard response protocol terms"
   },
   {
    "key": "phases",
    "code": "plan.eop_2025",
    "label": "Prevention, mitigation, preparedness, response, reunification and recovery"
   },
   {
    "key": "extracurricular",
    "code": "plan.eop_2025",
    "label": "Extracurricular activities"
   },
   {
    "key": "rail",
    "code": "plan.rail",
    "label": "A train derailment, for campuses near a railroad"
   },
   {
    "key": "polling",
    "code": "plan.polling",
    "label": "Campuses used as polling places"
   }
  ],
  "polling": [
   "Riverbend Elementary (demo)"
  ],
  "requests": null,
  "near_rail": [],
  "campuses_without_plan": []
 },
 "ss_site_plans": {
  "can": {
   "manage": true
  },
  "name": "Riverbend Elementary (demo)",
  "plans": [
   {
    "id": "a07356d7-68d6-4708-ab73-97a53568a04c",
    "note": "Sample data",
    "shares": [
     {
      "id": "13b73e26-445a-4c46-9897-0117030466c1",
      "note": null,
      "agency": "9-1-1 district",
      "sent_on": "2026-09-13",
      "agency_name": "Sample County 9-1-1 (made up)",
      "walkthrough_on": null,
      "walkthrough_offered_on": "2026-09-13"
     },
     {
      "id": "bf36b90e-e7cc-4f91-ba82-3884cf12fa5b",
      "note": null,
      "agency": "Law enforcement",
      "sent_on": "2026-09-13",
      "agency_name": "Sample County Sheriff's Office (made up)",
      "walkthrough_on": null,
      "walkthrough_offered_on": "2026-09-13"
     }
    ],
    "current": true,
    "version": "A",
    "drawn_on": "2026-09-08",
    "file_ref": null,
    "not_sent": [
     "Department of Public Safety",
     "Fire department"
    ],
    "true_north": true,
    "replaced_on": null,
    "door_numbers": true,
    "in_main_office": true,
    "doors_on_register": 8,
    "doors_changed_since": 8
   }
  ],
  "rules": [
   {
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-08-103-1215.pdf",
    "asks": "An accurate floor plan with door numbers, oriented to true north, is kept in each main office. Electronic copies go to 9-1-1, the Department of Public Safety, emergency service districts, law enforcement and first responders, who are allowed a walk-through.",
    "cite": "103.1215(d)(2)",
    "code": "site.plan",
    "label": "Site plans",
    "confirm": null,
    "read_on": "2026-12-17",
    "citation": "19 TAC 103.1215",
    "standing": "Rule"
   },
   {
    "url": "https://tea.texas.gov/sites/default/files/taa-letters/taa-2026-09-24-school-safety-updates.pdf",
    "asks": "Each new, acquired or substantially renovated facility has a security review before students occupy it. From August 1, 2026 the review is certified in Sentinel.",
    "cite": "TEA, September 24, 2026",
    "code": "site.review",
    "label": "Security review of new space",
    "confirm": "Recorded from the agency's letter. Confirm against 19 TAC 103.1215.",
    "read_on": "2026-12-17",
    "citation": "TEA letter, September 24, 2026",
    "standing": "Guidance"
   }
  ],
  "stamp": {
   "says": "Do not release. Send every public request to the district's records officer.",
   "label": "Security confidential",
   "counsel": "Counsel has not confirmed which records may be withheld (question C3). This is the default."
  },
  "today": "2026-12-17",
  "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a",
  "spaces": [],
  "storage": true,
  "agencies": [
   "9-1-1 district",
   "Department of Public Safety",
   "Emergency services district",
   "Law enforcement",
   "Fire department",
   "Other first responders"
  ],
  "storage_counsel": "Counsel has not confirmed that site plans may be held in a hosted system (question C6). Storing them is on by default."
 },
 "ss_committee": {
  "can": {
   "manage": true
  },
  "rules": [
   {
    "url": "https://texas.public.law/statutes/tex._educ._code_section_37.109",
    "asks": "The committee includes the board president, a second trustee, the superintendent, a classroom teacher, law enforcement, emergency management and two parents, among others the section names.",
    "cite": "37.109(a-1)",
    "code": "committee.members",
    "label": "Who sits on the committee",
    "confirm": "The full list was not copied word for word. Confirm each seat against the section. Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
    "read_on": "2026-12-16",
    "citation": "Educ. Code 37.109",
    "standing": "Law"
   },
   {
    "url": "https://tea.texas.gov/about-tea/news-and-multimedia/correspondence/taa-letters/school-safety-89th-legislative-updates",
    "asks": "From 2025 the committee also includes a special education administrator.",
    "cite": "TEA, July 17, 2025",
    "code": "committee.sped",
    "label": "A special education administrator",
    "confirm": "This is the agency's description of the 2025 law. Confirm against the statute.",
    "read_on": "2026-12-16",
    "citation": "TEA letter, July 17, 2025",
    "standing": "Guidance"
   },
   {
    "url": "https://texas.public.law/statutes/tex._educ._code_section_37.109",
    "asks": "The committee meets at least once during each academic semester and at least once during the summer.",
    "cite": "37.109(c)",
    "code": "committee.meets",
    "label": "When the committee meets",
    "confirm": "Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
    "read_on": "2026-12-16",
    "citation": "Educ. Code 37.109",
    "standing": "Law"
   },
   {
    "url": "https://texas.public.law/statutes/tex._educ._code_section_37.109",
    "asks": "The committee's meetings fall under the open meetings law, with notice posted as for a board meeting. It may meet in closed session as that law allows.",
    "cite": "37.109(d)",
    "code": "committee.notice",
    "label": "Notice and open meetings",
    "confirm": "Which items may be closed is a question for the district's counsel. Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
    "read_on": "2026-12-16",
    "citation": "Educ. Code 37.109",
    "standing": "Law"
   }
  ],
  "seats": [
   {
    "id": "e635ed3c-9c65-45e0-93e8-c2db8cd399e2",
    "note": null,
    "seat": "Board president",
    "holder": "Board president (sample)",
    "person": null,
    "starts_on": "2026-02-20"
   },
   {
    "id": "0e75e123-624e-493d-826a-c983cd6bfe60",
    "note": null,
    "seat": "Second trustee",
    "holder": "Trustee, place 4 (sample)",
    "person": null,
    "starts_on": "2026-02-20"
   },
   {
    "id": "e60c6226-8aac-4dbc-82ed-d287b9438152",
    "note": null,
    "seat": "Superintendent",
    "holder": "Superintendent (sample)",
    "person": null,
    "starts_on": "2026-02-20"
   },
   {
    "id": "0ffcbc6b-769b-4875-b421-51b410b518b6",
    "note": null,
    "seat": "Classroom teacher",
    "holder": "Fourth grade teacher, Riverbend (sample)",
    "person": null,
    "starts_on": "2026-02-20"
   },
   {
    "id": "0507a7db-d5f3-44c1-8ab7-d37074fdcbc3",
    "note": null,
    "seat": "Law enforcement",
    "holder": "Sample County Sheriff's Office (made up)",
    "person": null,
    "starts_on": "2026-02-20"
   },
   {
    "id": "c6785e9d-7c9d-4d37-91b1-7e8d66aa7f36",
    "note": null,
    "seat": "Emergency management",
    "holder": "Director of Safety and Security",
    "person": "e3000000-0000-0000-0000-000000000001",
    "starts_on": "2026-02-20"
   },
   {
    "id": "71374ce7-69f6-40d5-b320-bdd5db9e9135",
    "note": null,
    "seat": "Parent",
    "holder": "Parent, Lakeview Middle (sample)",
    "person": null,
    "starts_on": "2026-02-20"
   }
  ],
  "terms": [
   {
    "held": true,
    "term": "Fall",
    "ends_on": "2026-12-31",
    "scheduled": false,
    "starts_on": "2026-08-01"
   },
   {
    "held": false,
    "term": "Spring",
    "ends_on": "2027-05-31",
    "scheduled": true,
    "starts_on": "2027-01-01"
   },
   {
    "held": false,
    "term": "Summer",
    "ends_on": "2027-07-31",
    "scheduled": false,
    "starts_on": "2027-06-01"
   }
  ],
  "today": "2026-12-17",
  "notice": "As the board posts notice",
  "vacant": [
   "Parent",
   "Special education administrator"
  ],
  "meetings": [
   {
    "id": "9401427d-ffaf-4145-b65a-6b76a8732b7c",
    "note": "Sample data",
    "term": "Spring",
    "year": "2026-27",
    "items": [],
    "status": "Scheduled",
    "held_on": null,
    "meets_on": "2027-02-05",
    "no_notice": true,
    "notice_days": null,
    "notice_posted_on": null,
    "minutes_approved_on": null
   },
   {
    "id": "e219a064-21c3-42a9-8b3e-d398af635f24",
    "note": "Sample data: no such meeting was held",
    "term": "Fall",
    "year": "2026-27",
    "items": [
     {
      "id": "e43c69c9-1ca4-4c21-9af0-a6e7342ef039",
      "title": "Review of the district plan",
      "outcome": "Reviewed; no changes (sample)",
      "session": "Open",
      "closed_basis": null
     },
     {
      "id": "f8a36dba-9b86-4ce0-a794-d68de70f8c9a",
      "title": "Results of the intruder detection audit",
      "outcome": "Corrective plan to be drafted (sample)",
      "session": "Closed",
      "closed_basis": "Security matters (sample)"
     }
    ],
    "status": "Held",
    "held_on": "2026-11-17",
    "meets_on": "2026-11-17",
    "no_notice": false,
    "notice_days": 4,
    "notice_posted_on": "2026-11-13",
    "minutes_approved_on": null
   }
  ],
  "seat_kinds": [
   "Board president",
   "Second trustee",
   "Superintendent",
   "Classroom teacher",
   "Law enforcement",
   "Emergency management",
   "Parent",
   "Special education administrator",
   "Student",
   "Community member",
   "Other"
  ],
  "notice_counsel": "Counsel has not said which committee records are public or what may be heard in closed session (question C4). Each item is marked open or closed, and closed items stay out of the public packet."
 },
 "ss_audits": {
  "can": {
   "work": true,
   "manage": true
  },
  "areas": [
   "Access control",
   "Doors",
   "Communication",
   "Training",
   "Plans",
   "Drills",
   "Equipment",
   "Other"
  ],
  "cycle": {
   "ends_on": "2029-08-31",
   "starts_on": "2026-09-01"
  },
  "kinds": [
   "District safety and security audit",
   "Intruder detection audit",
   "District vulnerability assessment",
   "Other review"
  ],
  "rules": [
   {
    "url": "https://texas.public.law/statutes/tex._educ._code_section_37.108",
    "asks": "At least once every three years the district audits each facility by the Texas School Safety Center's procedures and reports the results to the board and to the Center.",
    "cite": "37.108(b)",
    "code": "audit.cycle",
    "label": "Safety and security audit",
    "confirm": "Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
    "read_on": "2026-12-16",
    "citation": "Educ. Code 37.108",
    "standing": "Law"
   },
   {
    "url": "https://texas.public.law/statutes/tex._educ._code_section_37.1084",
    "asks": "A regional team tests campus access each year and reviews door logs. The superintendent has seven days' notice. The report goes to the superintendent and the safety committee.",
    "cite": "37.1084",
    "code": "monitor.ida",
    "label": "Intruder detection audit",
    "confirm": "Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
    "read_on": "2026-12-17",
    "citation": "Educ. Code 37.1084",
    "standing": "Law"
   },
   {
    "url": "https://texas.public.law/statutes/tex._educ._code_section_37.1083",
    "asks": "The agency assesses access control, emergency procedures and the other duties about once every four years, chosen at random, and reports the corrective actions it requires.",
    "cite": "37.1083",
    "code": "monitor.dva",
    "label": "District vulnerability assessment",
    "confirm": "Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
    "read_on": "2026-12-16",
    "citation": "Educ. Code 37.1083",
    "standing": "Law"
   },
   {
    "url": "https://tea.texas.gov/about-tea/government-relations-and-legal/government-relations/report-on-school-safety-and-security-in-texas-2024-2025.pdf",
    "asks": "Within 60 calendar days of a finding: put it on a board agenda, fix door defects, train staff and substitutes in person, send the agency an improvement plan, and review it at the next committee meeting.",
    "cite": "TEA report, 2024-2025",
    "code": "monitor.corrective",
    "label": "After a finding",
    "confirm": "From the agency's report, as guidance. Confirm the steps and the 60 days against the finding letter the district receives.",
    "read_on": "2026-12-17",
    "citation": "TEA report, 2024-2025",
    "standing": "Guidance"
   },
   {
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-adopted/26-08-103-1215.pdf",
    "asks": "Each year the district certifies that it meets the facility and operating standards, as part of the ongoing audit, keeps the certification and gives it to the agency on request.",
    "cite": "103.1215",
    "code": "cert.annual",
    "label": "Yearly certification",
    "confirm": null,
    "read_on": "2026-12-17",
    "citation": "19 TAC 103.1215",
    "standing": "Rule"
   },
   {
    "url": "https://tea.texas.gov/about-tea/news-and-multimedia/correspondence/taa-letters/school-safety-89th-legislative-updates",
    "asks": "The allotment is spent only as the law allows, and the district certifies that in its audit. The letter gives it as $20 for each student in attendance and $33,540 for each campus.",
    "cite": "TEA, July 17, 2025 (Educ. Code 48.160)",
    "code": "money.allotment",
    "label": "School safety allotment",
    "confirm": "The statute was not read and the amounts change by appropriation. Pause and confirm.",
    "read_on": "2026-12-16",
    "citation": "TEA letter, July 17, 2025",
    "standing": "Guidance"
   }
  ],
  "stamp": {
   "says": "Do not release. Send every public request to the district's records officer.",
   "label": "Security confidential",
   "counsel": "Counsel has not confirmed which records may be withheld (question C3). This is the default."
  },
  "today": "2026-12-17",
  "audits": [
   {
    "id": "f60f948e-46ef-4881-b017-cbf1a5aa13b6",
    "kind": "Intruder detection audit",
    "note": "Sample data: no audit was done",
    "state": true,
    "title": null,
    "campus": "cd8b5c79-c491-4fed-bf0a-36279027e237",
    "kept_at": "Safety office (sample)",
    "findings": [
     {
      "id": "cd7cfd82-7b2f-4652-9481-dca34fb032f0",
      "area": "Access control",
      "door": null,
      "late": false,
      "audit": "f60f948e-46ef-4881-b017-cbf1a5aa13b6",
      "owner": "d1000000-0000-0000-0000-000000000002",
      "proof": null,
      "steps": {
       "plan_sent": null,
       "board_item": null,
       "doors_fixed": null,
       "staff_trained": "2026-12-09",
       "committee_reviewed": null
      },
      "campus": "cd8b5c79-c491-4fed-bf0a-36279027e237",
      "due_on": "2027-01-26",
      "status": "Open",
      "actions": [],
      "summary": "A visitor reached a classroom hallway without being stopped (sample)",
      "found_on": "2026-11-27",
      "closed_by": null,
      "closed_on": null,
      "days_left": 40,
      "audit_kind": "Intruder detection audit",
      "board_item": null,
      "deficiency": null,
      "open_steps": [
       "Put it on a board agenda",
       "Send the agency an improvement plan",
       "Review it at the next committee meeting"
      ],
      "owner_name": "Marcus Webb (synthetic)",
      "campus_name": "Lakeview Middle (demo)",
      "state_finding": true,
      "deficiency_status": null
     }
    ],
    "notice_on": "2026-11-20",
    "report_on": "2026-11-27",
    "started_on": null,
    "campus_name": "Lakeview Middle (demo)",
    "finished_on": null,
    "board_reported_on": null,
    "center_reported_on": null
   },
   {
    "id": "9c5b570b-6cba-4202-b635-b8b8688f8955",
    "kind": "District safety and security audit",
    "note": "Sample data: no audit was done",
    "state": false,
    "title": "Three-year audit, this cycle",
    "campus": null,
    "kept_at": "Safety office (sample)",
    "findings": [
     {
      "id": "20b15e74-9815-4124-aaf7-91879d59d104",
      "area": "Training",
      "door": null,
      "late": false,
      "audit": "9c5b570b-6cba-4202-b635-b8b8688f8955",
      "owner": "e3000000-0000-0000-0000-000000000001",
      "proof": "Orientation slides updated; sign-in sheets in the safety office (sample)",
      "steps": {
       "plan_sent": null,
       "board_item": null,
       "doors_fixed": null,
       "staff_trained": null,
       "committee_reviewed": null
      },
      "campus": null,
      "due_on": "2027-02-10",
      "status": "Closed",
      "actions": [],
      "summary": "Substitute orientation did not cover the standard response terms (sample)",
      "found_on": "2026-11-12",
      "closed_by": "Nadia Brooks",
      "closed_on": "2026-12-12",
      "days_left": null,
      "audit_kind": "District safety and security audit",
      "board_item": null,
      "deficiency": null,
      "open_steps": [],
      "owner_name": "Nadia Brooks",
      "campus_name": "District",
      "state_finding": false,
      "deficiency_status": null
     }
    ],
    "notice_on": null,
    "report_on": null,
    "started_on": "2026-11-07",
    "campus_name": "District",
    "finished_on": null,
    "board_reported_on": null,
    "center_reported_on": null
   }
  ],
  "finding_days": 60,
  "certifications": [],
  "certified_this_year": false
 },
 "ss_findings": {
  "can": {
   "work": true
  },
  "rule": {
   "url": "https://tea.texas.gov/about-tea/government-relations-and-legal/government-relations/report-on-school-safety-and-security-in-texas-2024-2025.pdf",
   "asks": "Within 60 calendar days of a finding: put it on a board agenda, fix door defects, train staff and substitutes in person, send the agency an improvement plan, and review it at the next committee meeting.",
   "cite": "TEA report, 2024-2025",
   "code": "monitor.corrective",
   "label": "After a finding",
   "confirm": "From the agency's report, as guidance. Confirm the steps and the 60 days against the finding letter the district receives.",
   "read_on": "2026-12-17",
   "citation": "TEA report, 2024-2025",
   "standing": "Guidance"
  },
  "show": "All",
  "stamp": {
   "says": "Do not release. Send every public request to the district's records officer.",
   "label": "Security confidential",
   "counsel": "Counsel has not confirmed which records may be withheld (question C3). This is the default."
  },
  "today": "2026-12-17",
  "findings": [
   {
    "id": "20b15e74-9815-4124-aaf7-91879d59d104",
    "area": "Training",
    "door": null,
    "late": false,
    "audit": "9c5b570b-6cba-4202-b635-b8b8688f8955",
    "owner": "e3000000-0000-0000-0000-000000000001",
    "proof": "Orientation slides updated; sign-in sheets in the safety office (sample)",
    "steps": {
     "plan_sent": null,
     "board_item": null,
     "doors_fixed": null,
     "staff_trained": null,
     "committee_reviewed": null
    },
    "campus": null,
    "due_on": "2027-02-10",
    "status": "Closed",
    "actions": [],
    "summary": "Substitute orientation did not cover the standard response terms (sample)",
    "found_on": "2026-11-12",
    "closed_by": "Nadia Brooks",
    "closed_on": "2026-12-12",
    "days_left": null,
    "audit_kind": "District safety and security audit",
    "board_item": null,
    "deficiency": null,
    "open_steps": [],
    "owner_name": "Nadia Brooks",
    "campus_name": "District",
    "state_finding": false,
    "deficiency_status": null
   },
   {
    "id": "cd7cfd82-7b2f-4652-9481-dca34fb032f0",
    "area": "Access control",
    "door": null,
    "late": false,
    "audit": "f60f948e-46ef-4881-b017-cbf1a5aa13b6",
    "owner": "d1000000-0000-0000-0000-000000000002",
    "proof": null,
    "steps": {
     "plan_sent": null,
     "board_item": null,
     "doors_fixed": null,
     "staff_trained": "2026-12-09",
     "committee_reviewed": null
    },
    "campus": "cd8b5c79-c491-4fed-bf0a-36279027e237",
    "due_on": "2027-01-26",
    "status": "Open",
    "actions": [],
    "summary": "A visitor reached a classroom hallway without being stopped (sample)",
    "found_on": "2026-11-27",
    "closed_by": null,
    "closed_on": null,
    "days_left": 40,
    "audit_kind": "Intruder detection audit",
    "board_item": null,
    "deficiency": null,
    "open_steps": [
     "Put it on a board agenda",
     "Send the agency an improvement plan",
     "Review it at the next committee meeting"
    ],
    "owner_name": "Marcus Webb (synthetic)",
    "campus_name": "Lakeview Middle (demo)",
    "state_finding": true,
    "deficiency_status": null
   }
  ]
 },
 "ss_findings@safety_principal": {
  "can": {
   "work": true
  },
  "rule": {
   "url": "https://tea.texas.gov/about-tea/government-relations-and-legal/government-relations/report-on-school-safety-and-security-in-texas-2024-2025.pdf",
   "asks": "Within 60 calendar days of a finding: put it on a board agenda, fix door defects, train staff and substitutes in person, send the agency an improvement plan, and review it at the next committee meeting.",
   "cite": "TEA report, 2024-2025",
   "code": "monitor.corrective",
   "label": "After a finding",
   "confirm": "From the agency's report, as guidance. Confirm the steps and the 60 days against the finding letter the district receives.",
   "read_on": "2026-12-17",
   "citation": "TEA report, 2024-2025",
   "standing": "Guidance"
  },
  "show": "Open",
  "stamp": {
   "says": "Do not release. Send every public request to the district's records officer.",
   "label": "Security confidential",
   "counsel": "Counsel has not confirmed which records may be withheld (question C3). This is the default."
  },
  "today": "2026-12-17",
  "findings": []
 },
 "ss_people": {
  "can": {
   "manage": true
  },
  "pio": {
   "person": "Nadia Brooks",
   "certify_by": "2027-05-31",
   "appointed_on": "2026-05-31",
   "certified_on": "2026-07-20",
   "continuing_on": null
  },
  "year": "2026-27",
  "rules": [
   {
    "url": "https://tasb.org/resources/faqs-about-armed-security-officers",
    "asks": "An armed security officer is present at each campus in regular school hours, or the board claims a good cause exception with a written alternative standard.",
    "cite": "TASB (Educ. Code 37.0814)",
    "code": "people.officer",
    "label": "Armed officer at each campus",
    "confirm": "The statute was not read. Recorded from an association's explanation. Confirm against Educ. Code 37.0814.",
    "read_on": "2026-12-17",
    "citation": "TASB, armed security officers",
    "standing": "Guidance"
   },
   {
    "url": "https://tea.texas.gov/about-tea/news-and-multimedia/correspondence/taa-letters/school-safety-89th-legislative-updates",
    "asks": "From 2025 a board reviews and renews a good cause exception every year.",
    "cite": "TEA, July 17, 2025",
    "code": "people.exception",
    "label": "Renewing a good cause exception",
    "confirm": "This is the agency's description of the 2025 law. It applies only to a district that claims an exception.",
    "read_on": "2026-12-16",
    "citation": "TEA letter, July 17, 2025",
    "standing": "Guidance"
   },
   {
    "url": "https://www.law.cornell.edu/regulations/texas/19-Tex-Admin-Code-SS-153-1015",
    "asks": "Employees who regularly work with students complete mental health training: half before 2026-2027, three quarters before 2027-2028 and all before 2028-2029.",
    "cite": "153.1015",
    "code": "people.mh_training",
    "label": "Mental health training",
    "confirm": "Read from an unofficial copy. Confirm the shares and the years.",
    "read_on": "2026-12-17",
    "citation": "19 TAC 153.1015",
    "standing": "Rule"
   },
   {
    "url": "https://tea.texas.gov/about-tea/news-and-multimedia/correspondence/taa-letters/school-safety-89th-legislative-updates",
    "asks": "The district has a public information officer certified by the Texas Division of Emergency Management within a year of appointment, with continuing education each year.",
    "cite": "TEA, July 17, 2025",
    "code": "people.pio",
    "label": "Public information officer",
    "confirm": "This is the agency's description of the 2025 law. Confirm against the statute.",
    "read_on": "2026-12-16",
    "citation": "TEA letter, July 17, 2025",
    "standing": "Guidance"
   },
   {
    "url": "https://tea.texas.gov/about-tea/news-and-multimedia/correspondence/taa-letters/school-safety-89th-legislative-updates",
    "asks": "A district with school marshals adopts written regulations for them.",
    "cite": "TEA, July 17, 2025",
    "code": "people.marshals",
    "label": "School marshals",
    "confirm": "This is the agency's description of the 2025 law. Confirm against the statute.",
    "read_on": "2026-12-16",
    "citation": "TEA letter, July 17, 2025",
    "standing": "Guidance"
   },
   {
    "url": "https://tea.texas.gov/about-tea/news-and-multimedia/correspondence/taa-letters/school-safety-89th-legislative-updates",
    "asks": "The district attends the sheriff's school safety meetings: twice a year in a county of fewer than 350,000 people, once a year in a larger one.",
    "cite": "TEA, July 17, 2025",
    "code": "people.sheriff",
    "label": "Meetings with the sheriff",
    "confirm": "This is the agency's description of the 2025 law. Confirm against the statute.",
    "read_on": "2026-12-16",
    "citation": "TEA letter, July 17, 2025",
    "standing": "Guidance"
   }
  ],
  "today": "2026-12-17",
  "coverage": [
   {
    "how": "Good cause exception",
    "name": "Founders High (demo)",
    "note": "Sample data",
    "state": "Board renewal due",
    "campus": "5c5e8bca-0e0c-4cb6-810d-34fda64a9bca",
    "officers": 0,
    "board_item": null,
    "officer_kind": null,
    "board_claimed_on": null,
    "alternative_standard": "Two trained staff and a camera feed to dispatch (sample data)"
   },
   {
    "how": "Armed officer present",
    "name": "Lakeview Middle (demo)",
    "note": "Sample data",
    "state": "Officer present",
    "campus": "cd8b5c79-c491-4fed-bf0a-36279027e237",
    "officers": 1,
    "board_item": null,
    "officer_kind": "District police officer",
    "board_claimed_on": null,
    "alternative_standard": null
   },
   {
    "how": "Armed officer present",
    "name": "Riverbend Elementary (demo)",
    "note": "Sample data",
    "state": "Officer present",
    "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a",
    "officers": 1,
    "board_item": null,
    "officer_kind": "School resource officer",
    "board_claimed_on": null,
    "alternative_standard": null
   }
  ],
  "training": {
   "as_of": "2026-12-10",
   "share": 48,
   "target": 50,
   "history": [
    {
     "as_of": "2026-12-10",
     "trained": 198,
     "in_scope": 412
    }
   ],
   "trained": 198,
   "in_scope": 412,
   "short_by": 8
  },
  "marshal_regs_on": null,
  "sheriff_meetings": [
   {
    "on": "2026-10-18",
    "note": "Sample data: no such meeting was held",
    "person": "Nadia Brooks"
   }
  ]
 },
 "ss_equipment": {
  "kinds": [
   "Silent panic alert",
   "Radio",
   "Key box",
   "Breaching tool",
   "Ballistic shield",
   "Bleeding control station",
   "AED",
   "Opioid antagonist",
   "9-1-1 location data",
   "Other"
  ],
  "rules": [
   {
    "url": "https://tea.texas.gov/about-tea/news-and-multimedia/correspondence/taa-letters/school-safety-89th-legislative-updates",
    "asks": "From 2025-2026 every classroom has silent panic alert technology that reaches emergency services.",
    "cite": "TEA, July 17, 2025 (Educ. Code 37.117)",
    "code": "equip.panic",
    "label": "Silent panic alert technology",
    "confirm": "This is the agency's description of the 2025 law. Confirm against the statute.",
    "read_on": "2026-12-16",
    "citation": "TEA letter, July 17, 2025",
    "standing": "Guidance"
   },
   {
    "url": "https://tea.texas.gov/about-tea/news-and-multimedia/correspondence/taa-letters/school-safety-89th-legislative-updates",
    "asks": "From 2025-2026 each campus keeps at least one breaching tool and one ballistic shield.",
    "cite": "TEA, July 17, 2025",
    "code": "equip.breach",
    "label": "Breaching tool and ballistic shield",
    "confirm": "This is the agency's description of the 2025 law. Confirm against the statute.",
    "read_on": "2026-12-16",
    "citation": "TEA letter, July 17, 2025",
    "standing": "Guidance"
   }
  ],
  "today": "2026-12-17",
  "campuses": [
   {
    "can": {
     "test": true,
     "manage": true
    },
    "name": "Founders High (demo)",
    "items": [
     {
      "id": "17babfc6-9dc8-4b9e-a7c2-4f1efa294305",
      "tag": null,
      "kind": "Breaching tool",
      "label": null,
      "state": "Never tested",
      "status": "In service",
      "location": "Police office",
      "last_test": null,
      "test_days": null,
      "expires_on": null,
      "installed_on": "2026-09-08"
     },
     {
      "id": "5efe88d9-9ce7-44f4-812e-3098ca2010d8",
      "tag": null,
      "kind": "Opioid antagonist",
      "label": null,
      "state": "Never tested",
      "status": "In service",
      "location": "Nurse's office",
      "last_test": null,
      "test_days": null,
      "expires_on": "2027-10-13",
      "installed_on": "2026-10-28"
     }
    ],
    "campus": "5c5e8bca-0e0c-4cb6-810d-34fda64a9bca",
    "classrooms": 1,
    "panic_alerts": 0,
    "has_breaching_tool": true,
    "has_ballistic_shield": false
   },
   {
    "can": {
     "test": true,
     "manage": true
    },
    "name": "Lakeview Middle (demo)",
    "items": [
     {
      "id": "fbdcd0fb-f03c-4ad4-b5b3-14130052fa3a",
      "tag": null,
      "kind": "Ballistic shield",
      "label": null,
      "state": "Never tested",
      "status": "In service",
      "location": "Front office, locked cabinet",
      "last_test": null,
      "test_days": null,
      "expires_on": null,
      "installed_on": "2026-09-08"
     },
     {
      "id": "083541f9-b713-4483-9c97-398bfbe4bbf1",
      "tag": null,
      "kind": "Breaching tool",
      "label": null,
      "state": "Never tested",
      "status": "In service",
      "location": "Front office, locked cabinet",
      "last_test": null,
      "test_days": null,
      "expires_on": null,
      "installed_on": "2026-09-08"
     },
     {
      "id": "2481fcc2-60fd-4fa5-ba86-a0efae290452",
      "tag": "PA-210",
      "kind": "Silent panic alert",
      "label": null,
      "state": "Ready",
      "status": "In service",
      "location": "Room 210",
      "last_test": {
       "by": "Eli Navarro",
       "on": "2026-12-03",
       "note": "Signal reached dispatch (sample)",
       "passed": true,
       "deficiency": null
      },
      "test_days": null,
      "expires_on": null,
      "installed_on": "2026-06-20"
     }
    ],
    "campus": "cd8b5c79-c491-4fed-bf0a-36279027e237",
    "classrooms": 0,
    "panic_alerts": 1,
    "has_breaching_tool": true,
    "has_ballistic_shield": true
   },
   {
    "can": {
     "test": true,
     "manage": true
    },
    "name": "Riverbend Elementary (demo)",
    "items": [
     {
      "id": "a280814f-e862-4f8d-8023-0dda5dc20f3b",
      "tag": "AED-1",
      "kind": "AED",
      "label": null,
      "state": "Never tested",
      "status": "In service",
      "location": "Front office",
      "last_test": null,
      "test_days": null,
      "expires_on": "2027-01-06",
      "installed_on": "2025-11-12"
     },
     {
      "id": "d7ae1834-ff44-4122-8bb6-295876bd721f",
      "tag": null,
      "kind": "Bleeding control station",
      "label": null,
      "state": "Never tested",
      "status": "In service",
      "location": "Gym",
      "last_test": null,
      "test_days": null,
      "expires_on": null,
      "installed_on": "2026-02-20"
     },
     {
      "id": "20b6d6f8-b6c6-4322-90f4-e94ba32b0108",
      "tag": "R-1",
      "kind": "Radio",
      "label": null,
      "state": "Failed its last test",
      "status": "In service",
      "location": "Front office",
      "last_test": {
       "by": "Eli Navarro",
       "on": "2026-12-14",
       "note": "Could not reach the far field (sample)",
       "passed": false,
       "deficiency": "7556c4ec-f3e4-4eb7-aa79-b3fb356b3955"
      },
      "test_days": null,
      "expires_on": null,
      "installed_on": "2026-02-20"
     },
     {
      "id": "c46dc740-9b71-49ef-a0ee-443fcbd57d87",
      "tag": "PA-101",
      "kind": "Silent panic alert",
      "label": null,
      "state": "Ready",
      "status": "In service",
      "location": "Room 101",
      "last_test": {
       "by": "Eli Navarro",
       "on": "2026-12-03",
       "note": "Signal reached dispatch (sample)",
       "passed": true,
       "deficiency": null
      },
      "test_days": null,
      "expires_on": null,
      "installed_on": "2026-05-31"
     },
     {
      "id": "83de4f57-ed12-4b65-8f4e-6221527d9407",
      "tag": "PA-102",
      "kind": "Silent panic alert",
      "label": null,
      "state": "Ready",
      "status": "In service",
      "location": "Room 102",
      "last_test": {
       "by": "Eli Navarro",
       "on": "2026-12-03",
       "note": "Signal reached dispatch (sample)",
       "passed": true,
       "deficiency": null
      },
      "test_days": null,
      "expires_on": null,
      "installed_on": "2026-05-31"
     }
    ],
    "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a",
    "classrooms": 4,
    "panic_alerts": 2,
    "has_breaching_tool": false,
    "has_ballistic_shield": false
   }
  ],
  "test_days": 90
 },
 "ss_teams": {
  "roles": [
   "Chair",
   "Administrator",
   "Counselor",
   "Teacher",
   "Special education",
   "Law enforcement",
   "Mental health professional",
   "Other"
  ],
  "rules": [
   {
    "url": "https://texas.public.law/statutes/tex._educ._code_section_37.115",
    "asks": "The board sets up a threat assessment and safe and supportive school team to serve each campus. Members complete training from the Texas School Safety Center or a regional education service center.",
    "cite": "37.115(c)",
    "code": "threat.team",
    "label": "A team for each campus",
    "confirm": "Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
    "read_on": "2026-12-16",
    "citation": "Educ. Code 37.115",
    "standing": "Law"
   },
   {
    "url": "https://txssc.txstate.edu/tools/tam-toolkit/requirements",
    "asks": "When the student receives special education, the team adds a member who knows the student's disability.",
    "cite": "TxSSC",
    "code": "threat.sped",
    "label": "Special education knowledge",
    "confirm": "This is the Center's summary of the 2025 law. Confirm against the statute.",
    "read_on": "2026-12-17",
    "citation": "TxSSC threat assessment requirements",
    "standing": "Guidance"
   },
   {
    "url": "https://regulations.justia.com/states/texas/title-19/part-2/chapter-103/subchapter-cc/section-103-1213",
    "asks": "Every assessment is conducted and reported in Sentinel with the State's instrument, manual and field guide. Assessments move with a student through Sentinel.",
    "cite": "103.1213",
    "code": "threat.sentinel",
    "label": "Assessments are done in Sentinel",
    "confirm": "Read from an unofficial copy. No source read says whether a district may keep its own notes outside Sentinel; this stack keeps none.",
    "read_on": "2026-12-17",
    "citation": "19 TAC 103.1213",
    "standing": "Rule"
   },
   {
    "url": "https://texas.public.law/statutes/tex._educ._code_section_37.115",
    "asks": "Team materials stay in the student's school record until the student turns 24.",
    "cite": "37.115(j-1)",
    "code": "threat.record",
    "label": "How long the record is kept",
    "confirm": "Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
    "read_on": "2026-12-16",
    "citation": "Educ. Code 37.115",
    "standing": "Law"
   }
  ],
  "teams": [
   {
    "note": null,
    "team": null,
    "campus": "5c5e8bca-0e0c-4cb6-810d-34fda64a9bca",
    "kept_at": null,
    "members": [],
    "has_chair": false,
    "untrained": 0,
    "can_manage": true,
    "campus_name": "Founders High (demo)",
    "can_open_log": false,
    "board_action_on": null
   },
   {
    "note": "Sample data",
    "team": "eedfe496-53b3-4120-9cad-55ba1803c949",
    "campus": "cd8b5c79-c491-4fed-bf0a-36279027e237",
    "kept_at": "Board minutes, last August (sample)",
    "members": [
     {
      "id": "dde7b66f-916d-4af8-bdd1-fb304866a6bc",
      "name": "Marcus Webb (synthetic)",
      "role": "Chair",
      "person": "d1000000-0000-0000-0000-000000000002",
      "joined_on": "2026-05-31",
      "trained_by": "Education service center",
      "trained_on": "2026-08-19",
      "designation": "District employee",
      "holds_grant": false
     }
    ],
    "has_chair": true,
    "untrained": 0,
    "can_manage": true,
    "campus_name": "Lakeview Middle (demo)",
    "can_open_log": false,
    "board_action_on": "2026-05-31"
   },
   {
    "note": "Sample data",
    "team": "d3d91880-1251-415e-9a7a-e387666f9a64",
    "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a",
    "kept_at": "Board minutes, last August (sample)",
    "members": [
     {
      "id": "7a996ea8-3c64-4ded-99f2-f24c75b88877",
      "name": "Maya Ellison (synthetic)",
      "role": "Chair",
      "person": "d1000000-0000-0000-0000-000000000001",
      "joined_on": "2026-05-31",
      "trained_by": "Texas School Safety Center",
      "trained_on": "2026-07-20",
      "designation": "District employee",
      "holds_grant": true
     },
     {
      "id": "f943804a-ca39-45da-b4d9-7426eecbd06d",
      "name": "Carmen Ruiz (synthetic)",
      "role": "Administrator",
      "person": "d2000000-0000-0000-0000-000000000001",
      "joined_on": "2026-05-31",
      "trained_by": "Texas School Safety Center",
      "trained_on": "2026-07-20",
      "designation": "District employee",
      "holds_grant": false
     },
     {
      "id": "2038e4f1-7704-41c1-961a-07441dfd2608",
      "name": "Gloria Pham (synthetic)",
      "role": "Other",
      "person": "d2000000-0000-0000-0000-000000000003",
      "joined_on": "2026-05-31",
      "trained_by": null,
      "trained_on": null,
      "designation": "District employee",
      "holds_grant": false
     }
    ],
    "has_chair": true,
    "untrained": 1,
    "can_manage": true,
    "campus_name": "Riverbend Elementary (demo)",
    "can_open_log": false,
    "board_action_on": "2026-05-31"
   }
  ],
  "today": "2026-12-17",
  "counsel": "Counsel has not confirmed how the process log is treated (question C1). The default treats it as an education record, kept as the student record is kept, and open only to the campus team by name.",
  "trainers": [
   "Texas School Safety Center",
   "Education service center"
  ],
  "designations": [
   "District employee",
   "Outside member serving as a school official"
  ],
  "whole_district": true
 },
 "ss_threat_log": null,
 "ss_threat_log@safety_principal": {
  "says": "The case is in Sentinel. This log holds the days each required step happened, and nothing about the student or the threat.",
  "show": "All",
  "rules": [
   {
    "url": "https://texas.public.law/statutes/tex._educ._code_section_37.115",
    "asks": "The parent is told before the assessment, invited to take part, and given the findings afterward.",
    "cite": "37.115(f-1) and (f-2)",
    "code": "threat.parent",
    "label": "Telling the parent",
    "confirm": "Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
    "read_on": "2026-12-16",
    "citation": "Educ. Code 37.115",
    "standing": "Law"
   },
   {
    "url": "https://texas.public.law/statutes/tex._educ._code_section_37.115",
    "asks": "A serious risk is reported to the superintendent at once, and the superintendent tries at once to reach the parent.",
    "cite": "37.115(h)",
    "code": "threat.serious",
    "label": "A serious risk",
    "confirm": "Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
    "read_on": "2026-12-16",
    "citation": "Educ. Code 37.115",
    "standing": "Law"
   },
   {
    "url": "https://tea.texas.gov/about-tea/news-and-multimedia/correspondence/taa-letters/school-safety-89th-legislative-updates",
    "asks": "Teaching staff who may be affected are told about a threat to the campus as soon as it is safe and practicable.",
    "cite": "TEA, July 17, 2025",
    "code": "threat.staff",
    "label": "Telling teaching staff",
    "confirm": "This is the agency's description of the 2025 law. Confirm against the statute.",
    "read_on": "2026-12-16",
    "citation": "TEA letter, July 17, 2025",
    "standing": "Guidance"
   },
   {
    "url": "https://txssc.txstate.edu/tools/tam-toolkit/requirements",
    "asks": "When the student receives special education, the team adds a member who knows the student's disability.",
    "cite": "TxSSC",
    "code": "threat.sped",
    "label": "Special education knowledge",
    "confirm": "This is the Center's summary of the 2025 law. Confirm against the statute.",
    "read_on": "2026-12-17",
    "citation": "TxSSC threat assessment requirements",
    "standing": "Guidance"
   },
   {
    "url": "https://regulations.justia.com/states/texas/title-19/part-2/chapter-103/subchapter-cc/section-103-1213",
    "asks": "Every assessment is conducted and reported in Sentinel with the State's instrument, manual and field guide. Assessments move with a student through Sentinel.",
    "cite": "103.1213",
    "code": "threat.sentinel",
    "label": "Assessments are done in Sentinel",
    "confirm": "Read from an unofficial copy. No source read says whether a district may keep its own notes outside Sentinel; this stack keeps none.",
    "read_on": "2026-12-17",
    "citation": "19 TAC 103.1213",
    "standing": "Rule"
   },
   {
    "url": "https://texas.public.law/statutes/tex._educ._code_section_37.115",
    "asks": "Team materials stay in the student's school record until the student turns 24.",
    "cite": "37.115(j-1)",
    "code": "threat.record",
    "label": "How long the record is kept",
    "confirm": "Read from an unofficial copy last verified May 26, 2025. Confirm against the current text.",
    "read_on": "2026-12-16",
    "citation": "Educ. Code 37.115",
    "standing": "Law"
   }
  ],
  "today": "2026-12-17",
  "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a",
  "counsel": "Counsel has not confirmed how this log is treated (question C1). It is kept as an education record and nothing is deleted.",
  "entries": [
   {
    "id": "693322c8-c3be-4369-8963-c60ee1d07f17",
    "late": 4,
    "steps": [
     {
      "rule": "threat.parent",
      "step": "parent_notified_on",
      "label": "Parent told before the assessment",
      "state": "Done",
      "needed": true,
      "done_on": "2026-12-08"
     },
     {
      "rule": "threat.parent",
      "step": "parent_invited_on",
      "label": "Parent invited to take part",
      "state": "Late",
      "needed": true,
      "done_on": null
     },
     {
      "rule": "threat.sentinel",
      "step": "assessed_on",
      "label": "Assessment held",
      "state": "Late",
      "needed": true,
      "done_on": null
     },
     {
      "rule": "threat.sped",
      "step": "sped_member_on",
      "label": "A member who knows the student's disability joined",
      "state": "Not needed",
      "needed": false,
      "done_on": null
     },
     {
      "rule": "threat.parent",
      "step": "consent_on",
      "label": "Consent before the mental health referral",
      "state": "Not needed",
      "needed": false,
      "done_on": null
     },
     {
      "rule": "threat.serious",
      "step": "superintendent_told_on",
      "label": "Superintendent told of the serious risk",
      "state": "Late",
      "needed": null,
      "done_on": null
     },
     {
      "rule": "threat.staff",
      "step": "staff_told_on",
      "label": "Teaching staff told of the threat to the campus",
      "state": "Not needed",
      "needed": false,
      "done_on": null
     },
     {
      "rule": "threat.parent",
      "step": "findings_shared_on",
      "label": "Findings given to the parent",
      "state": "Not needed",
      "needed": false,
      "done_on": null
     },
     {
      "rule": "threat.sentinel",
      "step": "sentinel_on",
      "label": "Conducted and reported in Sentinel",
      "state": "Late",
      "needed": true,
      "done_on": null
     }
    ],
    "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a",
    "outcome": null,
    "closed_on": null,
    "opened_on": "2026-12-08",
    "open_steps": 4,
    "outcome_on": null,
    "campus_name": "Riverbend Elementary (demo)",
    "referred_on": null,
    "sentinel_ref": "SAMPLE-1002",
    "threat_to_campus": null,
    "special_education": null
   },
   {
    "id": "efb21db8-1db0-451e-8ff6-c9242a7a22f4",
    "late": 0,
    "steps": [
     {
      "rule": "threat.parent",
      "step": "parent_notified_on",
      "label": "Parent told before the assessment",
      "state": "Done",
      "needed": true,
      "done_on": "2026-11-07"
     },
     {
      "rule": "threat.parent",
      "step": "parent_invited_on",
      "label": "Parent invited to take part",
      "state": "Open",
      "needed": true,
      "done_on": null
     },
     {
      "rule": "threat.sentinel",
      "step": "assessed_on",
      "label": "Assessment held",
      "state": "Done",
      "needed": true,
      "done_on": "2026-11-09"
     },
     {
      "rule": "threat.sped",
      "step": "sped_member_on",
      "label": "A member who knows the student's disability joined",
      "state": "Not needed",
      "needed": false,
      "done_on": null
     },
     {
      "rule": "threat.parent",
      "step": "consent_on",
      "label": "Consent before the mental health referral",
      "state": "Not needed",
      "needed": false,
      "done_on": null
     },
     {
      "rule": "threat.serious",
      "step": "superintendent_told_on",
      "label": "Superintendent told of the serious risk",
      "state": "Not needed",
      "needed": false,
      "done_on": null
     },
     {
      "rule": "threat.staff",
      "step": "staff_told_on",
      "label": "Teaching staff told of the threat to the campus",
      "state": "Not needed",
      "needed": false,
      "done_on": null
     },
     {
      "rule": "threat.parent",
      "step": "findings_shared_on",
      "label": "Findings given to the parent",
      "state": "Done",
      "needed": true,
      "done_on": "2026-11-10"
     },
     {
      "rule": "threat.sentinel",
      "step": "sentinel_on",
      "label": "Conducted and reported in Sentinel",
      "state": "Done",
      "needed": true,
      "done_on": "2026-11-10"
     }
    ],
    "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a",
    "outcome": "Not a serious risk",
    "closed_on": "2026-11-17",
    "opened_on": "2026-11-07",
    "open_steps": 1,
    "outcome_on": "2026-11-09",
    "campus_name": "Riverbend Elementary (demo)",
    "referred_on": null,
    "sentinel_ref": "SAMPLE-1001",
    "threat_to_campus": false,
    "special_education": false
   }
  ],
  "step_days": 5,
  "can_record": true,
  "campus_name": "Riverbend Elementary (demo)"
 },
 "ss_events": {
  "rule": {
   "url": "https://tea.texas.gov/sites/default/files/taa-letters/taa-2026-09-24-school-safety-updates.pdf",
   "asks": "From September 23, 2026: a written site security and medical plan for an event of more than 250 people, one uniformed peace officer for each 1,000 at an event of more than 1,000, emergency equipment ready and a named incident commander.",
   "cite": "TEA, September 24, 2026 (19 TAC 103.1217)",
   "code": "event.plan",
   "label": "Extracurricular events",
   "confirm": "The rule's text was not read. Recorded from the agency's letter. Confirm against 19 TAC 103.1217.",
   "read_on": "2026-12-17",
   "citation": "TEA letter, September 24, 2026",
   "standing": "Guidance"
  },
  "show": "All",
  "stamp": null,
  "today": "2026-12-17",
  "events": [
   {
    "id": "dc6f7518-0fd3-4529-a230-e1461df09afa",
    "note": "Sample data",
    "state": "Held",
    "title": "Winter band concert (sample)",
    "venue": "Lakeview cafeteria",
    "campus": "cd8b5c79-c491-4fed-bf0a-36279027e237",
    "status": "Held",
    "attended": 180,
    "event_on": "2026-11-27",
    "expected": 220,
    "officers": 0,
    "problems": [],
    "commander": "d1000000-0000-0000-0000-000000000002",
    "campus_name": "Lakeview Middle (demo)",
    "plan_needed": false,
    "plan_kept_at": "Front office (sample)",
    "commander_name": "Marcus Webb (synthetic)",
    "equipment_ready": true,
    "officers_needed": 0
   },
   {
    "id": "fda3a0d3-68a9-4cd0-91a1-c67d4d4c71b0",
    "note": "Sample data",
    "state": "Needs work",
    "title": "Fall festival (sample)",
    "venue": "Riverbend field",
    "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a",
    "status": "Planned",
    "attended": null,
    "event_on": "2026-12-22",
    "expected": 400,
    "officers": 0,
    "problems": [
     "No written security and medical plan",
     "Emergency equipment not confirmed"
    ],
    "commander": "d1000000-0000-0000-0000-000000000001",
    "campus_name": "Riverbend Elementary (demo)",
    "plan_needed": true,
    "plan_kept_at": null,
    "commander_name": "Maya Ellison (synthetic)",
    "equipment_ready": false,
    "officers_needed": 0
   },
   {
    "id": "4444f0f9-4a30-4c33-8239-45f3edb0763f",
    "note": "Sample data",
    "state": "Needs work",
    "title": "Homecoming football game (sample)",
    "venue": "District stadium (sample)",
    "campus": "5c5e8bca-0e0c-4cb6-810d-34fda64a9bca",
    "status": "Planned",
    "attended": null,
    "event_on": "2026-12-27",
    "expected": 3200,
    "officers": 2,
    "problems": [
     "2 of 4 uniformed officers assigned"
    ],
    "commander": "e3000000-0000-0000-0000-000000000001",
    "campus_name": "Founders High (demo)",
    "plan_needed": true,
    "plan_kept_at": "Safety office, event binder (sample)",
    "commander_name": "Nadia Brooks",
    "equipment_ready": true,
    "officers_needed": 4
   }
  ],
  "can_manage": true
 },
 "ss_incidents": {
  "can": {
   "send": true,
   "record": true,
   "templates": true
  },
  "rule": {
   "url": "https://regulations.justia.com/states/texas/title-19/part-2/chapter-103/subchapter-cc/section-103-1213",
   "asks": "Events such as a firearm found on campus or a bomb or terroristic threat are reported in Sentinel. That does not replace the report to local law enforcement.",
   "cite": "103.1213(e)(3)(D)",
   "code": "sentinel.events",
   "label": "Emergency events",
   "confirm": "Read from an unofficial copy. Confirm which events are listed.",
   "read_on": "2026-12-17",
   "citation": "19 TAC 103.1213",
   "standing": "Rule"
  },
  "says": "This is not an alerting tool. Alerts and lockdown notices go through the district's panic alert system. Name no student here.",
  "show": "All",
  "kinds": [
   "Firearm found",
   "Bomb threat",
   "Terroristic threat",
   "Lockdown",
   "Secure",
   "Evacuation",
   "Shelter",
   "Fire",
   "Medical emergency",
   "Severe weather",
   "Other"
  ],
  "stamp": null,
  "today": "2026-12-17",
  "police": "Counsel has not confirmed whether police records belong here (question C5). Records a district police department or school resource officer makes stay with that unit.",
  "incidents": [
   {
    "id": "3f87816f-cd30-4c4c-b28c-e259d5d7d57e",
    "kind": "Bomb threat",
    "what": "Phoned threat to the front office; building evacuated and searched; nothing found (sample)",
    "state": "Reports due",
    "campus": "cd8b5c79-c491-4fed-bf0a-36279027e237",
    "notices": [
     {
      "id": "4c0b1598-6811-49b8-912c-7ff7db8ece00",
      "how": "Called the police non-emergency line (sample)",
      "body": null,
      "kind": "Law enforcement report",
      "note": null,
      "rule": {
       "url": "https://regulations.justia.com/states/texas/title-19/part-2/chapter-103/subchapter-cc/section-103-1213",
       "asks": "Events such as a firearm found on campus or a bomb or terroristic threat are reported in Sentinel. That does not replace the report to local law enforcement.",
       "cite": "103.1213(e)(3)(D)",
       "code": "sentinel.events",
       "label": "Emergency events",
       "confirm": "Read from an unofficial copy. Confirm which events are listed.",
       "read_on": "2026-12-17",
       "citation": "19 TAC 103.1213",
       "standing": "Rule"
      },
      "title": null,
      "counsel": null,
      "done_at": "2026-12-15T07:42:32.862585-06:00",
      "done_by": "Marcus Webb (synthetic)",
      "drafted": false,
      "required": true
     },
     {
      "id": "90820994-d363-47a3-8220-e2fb91338659",
      "how": null,
      "body": null,
      "kind": "Sentinel event report",
      "note": null,
      "rule": {
       "url": "https://regulations.justia.com/states/texas/title-19/part-2/chapter-103/subchapter-cc/section-103-1213",
       "asks": "Events such as a firearm found on campus or a bomb or terroristic threat are reported in Sentinel. That does not replace the report to local law enforcement.",
       "cite": "103.1213(e)(3)(D)",
       "code": "sentinel.events",
       "label": "Emergency events",
       "confirm": "Read from an unofficial copy. Confirm which events are listed.",
       "read_on": "2026-12-17",
       "citation": "19 TAC 103.1213",
       "standing": "Rule"
      },
      "title": null,
      "counsel": null,
      "done_at": null,
      "done_by": null,
      "drafted": false,
      "required": true
     },
     {
      "id": "5626a578-ab38-4b75-8f2c-b2eeafee0b94",
      "how": null,
      "body": "Dear families,\n\nOn December 15, Lakeview Middle (demo) responded to a safety matter: bomb threat. Students and staff followed the school's safety procedures. Everyone is accounted for and the school day continues as planned unless you hear otherwise from us.\n\nWe will share more when we can. If you have questions, please call the front office.",
      "kind": "Parent notice",
      "note": null,
      "rule": null,
      "title": "Safety update from Lakeview Middle (demo)",
      "counsel": "Counsel has not approved this template (question C8). Read it before it goes.",
      "done_at": null,
      "done_by": null,
      "drafted": true,
      "required": false
     }
    ],
    "closed_on": null,
    "event_plan": null,
    "campus_name": "Lakeview Middle (demo)",
    "event_title": null,
    "occurred_at": "2026-12-15T07:32:32.862585-06:00",
    "reunifications": [],
    "after_action_on": null,
    "after_action_kept_at": null
   },
   {
    "id": "fee6fddc-d544-40d9-aef1-e9eb2731ce23",
    "kind": "Severe weather",
    "what": "Tornado warning; students sheltered in the interior halls for 40 minutes (sample)",
    "state": "Closed",
    "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a",
    "notices": [],
    "closed_on": "2026-11-23",
    "event_plan": null,
    "campus_name": "Riverbend Elementary (demo)",
    "event_title": null,
    "occurred_at": "2026-11-17T07:32:32.862585-06:00",
    "reunifications": [],
    "after_action_on": "2026-11-22",
    "after_action_kept_at": "Safety office (sample)"
   }
  ],
  "notice_kinds": [
   "Law enforcement report",
   "Sentinel event report",
   "Parent notice",
   "Staff notice",
   "Superintendent told",
   "Board told",
   "Other"
  ],
  "reunifications": [
   {
    "id": "1da5e83f-5a81-4f90-96a6-e15b0d9761b5",
    "lead": "Maya Ellison (synthetic)",
    "site": "Church parking lot across the street (sample)",
    "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a",
    "ended_at": "2026-11-02T09:32:32.862585-06:00",
    "incident": null,
    "practice": true,
    "started_at": "2026-11-02T07:32:32.862585-06:00",
    "campus_name": "Riverbend Elementary (demo)",
    "can_open_roster": false
   }
  ],
  "templates_approved": false
 },
 "ss_notice_templates": {
  "says": "Use {campus}, {day} and {what}; they are filled in when a notice is drafted. Counsel reviews these (question C8).",
  "approved": false,
  "can_edit": true,
  "templates": [
   {
    "id": null,
    "body": "Dear families,\n\nOn {day}, {campus} responded to a safety matter: {what}. Students and staff followed the school's safety procedures. Everyone is accounted for and the school day continues as planned unless you hear otherwise from us.\n\nWe will share more when we can. If you have questions, please call the front office.",
    "kind": "Parent notice",
    "title": "Safety update from {campus}",
    "updated_at": null,
    "updated_by": null
   },
   {
    "id": null,
    "body": "Team,\n\nOn {day}, {campus} responded to a safety matter: {what}. Please follow your campus administrator's directions. Do not share details with families or the media; the district will send the family notice.",
    "kind": "Staff notice",
    "title": "Safety update for {campus} staff",
    "updated_at": null,
    "updated_by": null
   }
  ]
 },
 "ss_reunification@safety_principal": {
  "id": "1da5e83f-5a81-4f90-96a6-e15b0d9761b5",
  "site": "Church parking lot across the street (sample)",
  "campus": "8d7ad803-0355-443e-8357-1cfd28b02c9a",
  "roster": null,
  "ended_at": "2026-11-02T09:32:32.862585-06:00",
  "released": 0,
  "share_on": false,
  "share_says": "This district has not turned on \"Reunification roster\" for the safety stack.",
  "started_at": "2026-11-02T07:32:32.862585-06:00",
  "campus_name": "Riverbend Elementary (demo)",
  "can_release": false
 }
};
