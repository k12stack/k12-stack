// Recorded by scripts/sis-fixtures.mjs from the demo district. Do not edit by hand.
export const SIS = {
 "student_roster": [
  {
   "id": "d5000000-0000-0000-0000-0000000000f2",
   "born": "2018",
   "grade": "2",
   "adults": [],
   "campus": "baaf883c-ea35-466e-b4d0-8d08e1fbcbab",
   "status": "withdrawn",
   "local_id": "S-0998",
   "last_name": "Bennett",
   "first_name": "Rhys"
  },
  {
   "id": "d5100000-0000-0000-0000-000000000087",
   "born": "2017",
   "grade": "3",
   "adults": [
    {
     "name": "Elena Bennett",
     "email": "f•••@demo.example",
     "phone": "•••• 1087",
     "pickup": true,
     "guardian": "d6100000-0000-0000-0000-000000000087",
     "is_primary": true,
     "identity_verified": true
    }
   ],
   "campus": "baaf883c-ea35-466e-b4d0-8d08e1fbcbab",
   "status": "enrolled",
   "local_id": "DEMO-S1087",
   "last_name": "Bennett",
   "first_name": "Rhys"
  },
  {
   "id": "d5100000-0000-0000-0000-000000000066",
   "born": "2020",
   "grade": "K",
   "adults": [
    {
     "name": "Ava Brooks",
     "email": "f•••@demo.example",
     "phone": "•••• 1066",
     "pickup": true,
     "guardian": "d6100000-0000-0000-0000-000000000066",
     "is_primary": true,
     "identity_verified": true
    }
   ],
   "campus": "baaf883c-ea35-466e-b4d0-8d08e1fbcbab",
   "status": "enrolled",
   "local_id": "DEMO-S1066",
   "last_name": "Brooks",
   "first_name": "Cole"
  },
  {
   "id": "d5000000-0000-0000-0000-0000000000f1",
   "born": "2015",
   "grade": "5",
   "adults": [],
   "campus": "baaf883c-ea35-466e-b4d0-8d08e1fbcbab",
   "status": "withdrawn",
   "local_id": "S-0999",
   "last_name": "Delacruz",
   "first_name": "Jose"
  },
  {
   "id": "d5100000-0000-0000-0000-000000000068",
   "born": "2020",
   "grade": "K",
   "adults": [
    {
     "name": "Zoe Ellis",
     "email": "f•••@demo.example",
     "phone": "•••• 1068",
     "pickup": true,
     "guardian": "d6100000-0000-0000-0000-000000000068",
     "is_primary": true,
     "identity_verified": true
    }
   ],
   "campus": "baaf883c-ea35-466e-b4d0-8d08e1fbcbab",
   "status": "enrolled",
   "local_id": "DEMO-S1068",
   "last_name": "Ellis",
   "first_name": "Tariq"
  },
  {
   "id": "d5100000-0000-0000-0000-000000000088",
   "born": "2017",
   "grade": "3",
   "adults": [
    {
     "name": "Caleb Foster",
     "email": "f•••@demo.example",
     "phone": "•••• 1088",
     "pickup": true,
     "guardian": "d6100000-0000-0000-0000-000000000088",
     "is_primary": true,
     "identity_verified": true
    }
   ],
   "campus": "baaf883c-ea35-466e-b4d0-8d08e1fbcbab",
   "status": "enrolled",
   "local_id": "DEMO-S1088",
   "last_name": "Foster",
   "first_name": "Talia"
  },
  {
   "id": "d5100000-0000-0000-0000-000000000067",
   "born": "2020",
   "grade": "K",
   "adults": [
    {
     "name": "Noah Harper",
     "email": "f•••@demo.example",
     "phone": "•••• 1067",
     "pickup": true,
     "guardian": "d6100000-0000-0000-0000-000000000067",
     "is_primary": true,
     "identity_verified": true
    }
   ],
   "campus": "baaf883c-ea35-466e-b4d0-8d08e1fbcbab",
   "status": "enrolled",
   "local_id": "DEMO-S1067",
   "last_name": "Harper",
   "first_name": "Esme"
  },
  {
   "id": "d5100000-0000-0000-0000-000000000082",
   "born": "2017",
   "grade": "3",
   "adults": [
    {
     "name": "Owen Ibarra",
     "email": "f•••@demo.example",
     "phone": "•••• 1082",
     "pickup": true,
     "guardian": "d6100000-0000-0000-0000-000000000082",
     "is_primary": true,
     "identity_verified": true
    }
   ],
   "campus": "baaf883c-ea35-466e-b4d0-8d08e1fbcbab",
   "status": "enrolled",
   "local_id": "DEMO-S1082",
   "last_name": "Ibarra",
   "first_name": "Lena"
  }
 ],
 "enrollment_overview": {
  "codes": [
   {
    "code": "E1",
    "kind": "entry",
    "label": "New to the district",
    "state_code": null
   },
   {
    "code": "E2",
    "kind": "entry",
    "label": "Returning",
    "state_code": null
   },
   {
    "code": "X1",
    "kind": "exit",
    "label": "Moved to another Texas district",
    "state_code": null
   },
   {
    "code": "X2",
    "kind": "exit",
    "label": "Moved out of state",
    "state_code": null
   },
   {
    "code": "X3",
    "kind": "exit",
    "label": "Graduated",
    "state_code": null
   }
  ],
  "moves": [
   {
    "code": "New to the district",
    "grade": "6",
    "campus": "Lakeview Middle (demo)",
    "student": "Nora Okafor",
    "exited_on": null,
    "entered_on": "2026-12-11",
    "student_id": "d5000000-0000-0000-0000-000000000003"
   }
  ],
  "years": [
   {
    "id": "da000000-0000-0000-0000-000000000002",
    "name": "2027-28",
    "status": "Planning",
    "ends_on": "2028-05-25",
    "days_off": [],
    "starts_on": "2027-08-12",
    "instruction_days": 0
   },
   {
    "id": "da000000-0000-0000-0000-000000000001",
    "name": "2026-27",
    "status": "Current",
    "ends_on": "2027-05-27",
    "days_off": [
     {
      "day": "2026-12-23",
      "kind": "holiday",
      "note": "Winter break"
     },
     {
      "day": "2026-12-24",
      "kind": "holiday",
      "note": "Winter break"
     },
     {
      "day": "2026-12-25",
      "kind": "holiday",
      "note": "Winter break"
     },
     {
      "day": "2026-12-28",
      "kind": "holiday",
      "note": "Winter break"
     },
     {
      "day": "2026-12-29",
      "kind": "holiday",
      "note": "Winter break"
     },
     {
      "day": "2026-12-30",
      "kind": "holiday",
      "note": "Winter break"
     }
    ],
    "starts_on": "2026-08-13",
    "instruction_days": 186
   }
  ],
  "allowed": true,
  "by_grade": [
   {
    "n": 10,
    "grade": "K"
   },
   {
    "n": 12,
    "grade": "3"
   },
   {
    "n": 12,
    "grade": "6"
   },
   {
    "n": 12,
    "grade": "7"
   },
   {
    "n": 12,
    "grade": "10"
   },
   {
    "n": 12,
    "grade": "12"
   }
  ],
  "campuses": [
   {
    "id": "1977cc31-6027-4014-8479-a6075bb360b8",
    "name": "Founders High",
    "enrolled": 24
   },
   {
    "id": "b97c367c-0a08-4a44-94f4-47b8c03abb44",
    "name": "Lakeview Middle",
    "enrolled": 24
   },
   {
    "id": "baaf883c-ea35-466e-b4d0-8d08e1fbcbab",
    "name": "Riverbend Elementary",
    "enrolled": 22
   }
  ],
  "requests": [
   {
    "id": "d6dcf62b-69d1-41e3-b33b-ff427eae23b9",
    "late": false,
    "due_on": "2026-12-25",
    "status": "Open",
    "student": "Nora Okafor",
    "direction": "incoming",
    "other_school": "Cedar Valley ISD (demo)",
    "requested_on": "2026-12-11"
   },
   {
    "id": "b529d385-9b9d-4f60-953b-b421cd603fa2",
    "late": false,
    "due_on": "2027-01-01",
    "status": "Open",
    "student": "Ben Lopez",
    "direction": "outgoing",
    "other_school": "Lone Prairie ISD (demo)",
    "requested_on": "2026-12-20"
   }
  ],
  "students": [
   {
    "id": "d5100000-0000-0000-0000-000000000048",
    "name": "Alvarez, Iris",
    "grade": "6"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000103",
    "name": "Alvarez, Paige",
    "grade": "7"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000142",
    "name": "Bennett, Noah",
    "grade": "12"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000087",
    "name": "Bennett, Rhys",
    "grade": "3"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000066",
    "name": "Brooks, Cole",
    "grade": "K"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000150",
    "name": "Brooks, Finn",
    "grade": "12"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000023",
    "name": "Castillo, Nina",
    "grade": "10"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000107",
    "name": "Castillo, Thea",
    "grade": "7"
   }
  ],
  "can_manage": true,
  "can_calendar": true,
  "not_enrolled": 0,
  "requirements": [
   {
    "key": "birth",
    "basis": "Demo entry. The district cites its own policy here.",
    "label": "Birth certificate or other proof of identity",
    "required": true,
    "applies_to": "new"
   },
   {
    "key": "immunization",
    "basis": "Demo entry. The district cites its own policy here.",
    "label": "Immunization record",
    "required": true,
    "applies_to": "new"
   },
   {
    "key": "residency",
    "basis": "Demo entry. The district cites its own policy here.",
    "label": "Proof of residency",
    "required": true,
    "applies_to": "all"
   },
   {
    "key": "records",
    "basis": null,
    "label": "Records from the previous school",
    "required": false,
    "applies_to": "new"
   }
  ],
  "registrations": [
   {
    "id": "d5100000-0000-0000-0000-0000000000f1",
    "born": "2015",
    "kind": "new",
    "mine": false,
    "name": "José De La Cruz",
    "year": "2026-27",
    "adult": "Demo Parent of José",
    "grade": "6",
    "campus": "Lakeview Middle (demo)",
    "status": "Submitted",
    "by_family": false,
    "documents": [
     {
      "label": "Birth certificate or other proof of identity",
      "status": "Missing",
      "required": true,
      "requirement": "3a31fdf6-5e67-48cc-aa84-2f1bb361367c"
     },
     {
      "label": "Immunization record",
      "status": "Missing",
      "required": true,
      "requirement": "c0e014e1-5ecf-4203-8811-61a2b2498e8b"
     },
     {
      "label": "Proof of residency",
      "status": "Missing",
      "required": true,
      "requirement": "5099820f-ae14-45bb-8cd7-43bf393400ea"
     },
     {
      "label": "Records from the previous school",
      "status": "Missing",
      "required": false,
      "requirement": "4b198d38-f89b-4be9-be86-4908f4f792f9"
     }
    ],
    "adult_phone": null,
    "submitted_at": "2026-12-23T06:06:58.421624+00:00"
   },
   {
    "id": "db000000-0000-0000-0000-000000000001",
    "born": "2018",
    "kind": "new",
    "mine": null,
    "name": "Theo Marsh",
    "year": "2026-27",
    "adult": "Dana Marsh (synthetic)",
    "grade": "2",
    "campus": "Riverbend Elementary (demo)",
    "status": "Submitted",
    "by_family": true,
    "documents": [
     {
      "label": "Birth certificate or other proof of identity",
      "status": "Verified",
      "required": true,
      "requirement": "3a31fdf6-5e67-48cc-aa84-2f1bb361367c"
     },
     {
      "label": "Immunization record",
      "status": "Missing",
      "required": true,
      "requirement": "c0e014e1-5ecf-4203-8811-61a2b2498e8b"
     },
     {
      "label": "Proof of residency",
      "status": "Verified",
      "required": true,
      "requirement": "5099820f-ae14-45bb-8cd7-43bf393400ea"
     },
     {
      "label": "Records from the previous school",
      "status": "Missing",
      "required": false,
      "requirement": "4b198d38-f89b-4be9-be86-4908f4f792f9"
     }
    ],
    "adult_phone": "•••• 0163",
    "submitted_at": "2026-12-22T09:06:57.689202+00:00"
   },
   {
    "id": "db000000-0000-0000-0000-000000000002",
    "born": "2021",
    "kind": "new",
    "mine": false,
    "name": "Ivy Castell",
    "year": "2026-27",
    "adult": "Rosa Castell (synthetic)",
    "grade": "K",
    "campus": "Riverbend Elementary (demo)",
    "status": "Draft",
    "by_family": false,
    "documents": [
     {
      "label": "Birth certificate or other proof of identity",
      "status": "Missing",
      "required": true,
      "requirement": "3a31fdf6-5e67-48cc-aa84-2f1bb361367c"
     },
     {
      "label": "Immunization record",
      "status": "Missing",
      "required": true,
      "requirement": "c0e014e1-5ecf-4203-8811-61a2b2498e8b"
     },
     {
      "label": "Proof of residency",
      "status": "Missing",
      "required": true,
      "requirement": "5099820f-ae14-45bb-8cd7-43bf393400ea"
     },
     {
      "label": "Records from the previous school",
      "status": "Missing",
      "required": false,
      "requirement": "4b198d38-f89b-4be9-be86-4908f4f792f9"
     }
    ],
    "adult_phone": "•••• 0127",
    "submitted_at": null
   }
  ],
  "registration_open": false
 },
 "attendance_overview": {
  "day": "2026-12-23",
  "codes": [
   {
    "code": "A",
    "kind": "absent",
    "label": "Absent, unexcused",
    "excused": false,
    "state_code": null
   },
   {
    "code": "E",
    "kind": "absent",
    "label": "Absent, excused",
    "excused": true,
    "state_code": null
   },
   {
    "code": "F",
    "kind": "present",
    "label": "Field trip",
    "excused": true,
    "state_code": null
   },
   {
    "code": "T",
    "kind": "tardy",
    "label": "Tardy",
    "excused": false,
    "state_code": null
   }
  ],
  "notes": [
   {
    "by": "Maria Rivera",
    "id": "253390bc-bb71-45bd-a7f2-33f32e9c399c",
    "to": "2026-12-18",
    "from": "2026-12-18",
    "sent": "2026-12-23T09:06:57.705663+00:00",
    "student": "Mia Rivera"
   }
  ],
  "watch": [],
  "allowed": true,
  "changes": [
   {
    "at": "2026-12-18T09:06:57.705663+00:00",
    "by": "Ray Thompson (synthetic)",
    "day": "2026-12-11",
    "new": "E",
    "old": "A",
    "reason": "Doctor's note brought in",
    "student": "Mia Rivera"
   }
  ],
  "campuses": [
   {
    "id": "baaf883c-ea35-466e-b4d0-8d08e1fbcbab",
    "name": "Riverbend Elementary",
    "tardy": 0,
    "absent": 0,
    "enrolled": 22,
    "rolls_due": 3,
    "school_day": false
   }
  ],
  "students": [
   {
    "id": "d5100000-0000-0000-0000-000000000087",
    "name": "Bennett, Rhys"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000066",
    "name": "Brooks, Cole"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000068",
    "name": "Ellis, Tariq"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000088",
    "name": "Foster, Talia"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000067",
    "name": "Harper, Esme"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000082",
    "name": "Ibarra, Lena"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000085",
    "name": "Kim, Dean"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000090",
    "name": "Mensah, Mina"
   }
  ],
  "can_codes": false,
  "not_taken": [],
  "can_manage": true,
  "exceptions": [],
  "my_classes": [],
  "watch_rule": {
   "days": 28,
   "absences": 3
  },
  "official_period": "2"
 },
 "schedule_overview": {
  "year": {
   "id": "da000000-0000-0000-0000-000000000002",
   "name": "2027-28"
  },
  "terms": [
   {
    "id": "da200000-0000-0000-0000-000000000001",
    "name": "Fall",
    "ends_on": "2027-12-18",
    "sections": 1,
    "starts_on": "2027-08-12"
   },
   {
    "id": "da200000-0000-0000-0000-000000000002",
    "name": "Spring",
    "ends_on": "2028-05-25",
    "sections": 1,
    "starts_on": "2028-01-04"
   }
  ],
  "years": [
   {
    "id": "da000000-0000-0000-0000-000000000002",
    "name": "2027-28"
   },
   {
    "id": "da000000-0000-0000-0000-000000000001",
    "name": "2026-27"
   }
  ],
  "demand": [
   {
    "seats": 6,
    "short": 6,
    "course": "Art I",
    "seated": 6,
    "requests": 12,
    "sections": 1,
    "course_id": "ea1698e7-cc70-40e9-9872-81e6b28e34e5"
   },
   {
    "seats": 16,
    "short": 0,
    "course": "Algebra II",
    "seated": 12,
    "requests": 12,
    "sections": 2,
    "course_id": "8f4ac985-1294-42ce-a69b-d8f282ce1b30"
   },
   {
    "seats": 16,
    "short": 0,
    "course": "Chemistry",
    "seated": 12,
    "requests": 12,
    "sections": 2,
    "course_id": "35856d3f-7288-4f0c-83a2-b8e896ec5f05"
   },
   {
    "seats": 14,
    "short": 0,
    "course": "English III",
    "seated": 12,
    "requests": 12,
    "sections": 1,
    "course_id": "dde1e610-d0ba-4967-9d9a-8dfe800fe82f"
   },
   {
    "seats": 10,
    "short": 0,
    "course": "Spanish II",
    "seated": 6,
    "requests": 0,
    "sections": 1,
    "course_id": "5d8a02b9-27de-4959-8a1c-6e980065e3ee"
   }
  ],
  "allowed": true,
  "changes": [],
  "clashes": [],
  "courses": [
   {
    "id": "8f4ac985-1294-42ce-a69b-d8f282ce1b30",
    "name": "DEMO-ALG2 Algebra II"
   },
   {
    "id": "ea1698e7-cc70-40e9-9872-81e6b28e34e5",
    "name": "DEMO-ART1 Art I"
   },
   {
    "id": "68c708b2-c30e-4f4d-ac3e-0f5c77704c69",
    "name": "DEMO-BIO Biology"
   },
   {
    "id": "35856d3f-7288-4f0c-83a2-b8e896ec5f05",
    "name": "DEMO-CHEM Chemistry"
   },
   {
    "id": "dde1e610-d0ba-4967-9d9a-8dfe800fe82f",
    "name": "DEMO-ENG3 English III"
   },
   {
    "id": "25582630-1535-40e5-b3ea-be893ccac88c",
    "name": "DEMO-ENG6 English, Grade 6"
   },
   {
    "id": "762e57ef-f1f6-48d6-b4df-48f0a7ddba90",
    "name": "DEMO-HLTH Health"
   },
   {
    "id": "3704b0ab-3198-40e4-8b09-9d27553bfbc0",
    "name": "DEMO-K Kindergarten"
   }
  ],
  "campuses": [
   {
    "id": "1977cc31-6027-4014-8479-a6075bb360b8",
    "name": "Founders High",
    "draft": 9
   },
   {
    "id": "b97c367c-0a08-4a44-94f4-47b8c03abb44",
    "name": "Lakeview Middle",
    "draft": 0
   },
   {
    "id": "baaf883c-ea35-466e-b4d0-8d08e1fbcbab",
    "name": "Riverbend Elementary",
    "draft": 0
   }
  ],
  "sections": [
   {
    "id": "9db2dcd5-f1f6-4675-8b67-fcdf58b804c3",
    "room": "Room 101",
    "term": null,
    "seats": 8,
    "campus": "1977cc31-6027-4014-8479-a6075bb360b8",
    "course": "Algebra II",
    "filled": 6,
    "period": "1",
    "status": "Draft",
    "section": "01",
    "teacher": "David Chen (synthetic)",
    "term_id": null,
    "course_id": "8f4ac985-1294-42ce-a69b-d8f282ce1b30",
    "teacher_id": "d1000000-0000-0000-0000-000000000013"
   },
   {
    "id": "92cc90d7-9822-415f-b95c-7965214a17f4",
    "room": "Room 102",
    "term": null,
    "seats": 8,
    "campus": "1977cc31-6027-4014-8479-a6075bb360b8",
    "course": "Algebra II",
    "filled": 6,
    "period": "2",
    "status": "Draft",
    "section": "02",
    "teacher": "Aaron Fisher (synthetic)",
    "term_id": null,
    "course_id": "8f4ac985-1294-42ce-a69b-d8f282ce1b30",
    "teacher_id": "d1000000-0000-0000-0000-000000000014"
   },
   {
    "id": "9b4ca7b7-4a42-4ee4-a1b3-8489e77b02e9",
    "room": "Room 106",
    "term": null,
    "seats": 6,
    "campus": "1977cc31-6027-4014-8479-a6075bb360b8",
    "course": "Art I",
    "filled": 6,
    "period": "1",
    "status": "Draft",
    "section": "01",
    "teacher": "Hannah Lee (synthetic)",
    "term_id": null,
    "course_id": "ea1698e7-cc70-40e9-9872-81e6b28e34e5",
    "teacher_id": "d1000000-0000-0000-0000-000000000012"
   },
   {
    "id": "837fa7fe-f9c4-4ab8-b6cd-b0b52e22001f",
    "room": "Room 103",
    "term": null,
    "seats": 8,
    "campus": "1977cc31-6027-4014-8479-a6075bb360b8",
    "course": "Chemistry",
    "filled": 6,
    "period": "2",
    "status": "Draft",
    "section": "01",
    "teacher": "Hannah Lee (synthetic)",
    "term_id": null,
    "course_id": "35856d3f-7288-4f0c-83a2-b8e896ec5f05",
    "teacher_id": "d1000000-0000-0000-0000-000000000012"
   },
   {
    "id": "ac1b1627-8946-40e4-a097-39e0d5eacb5e",
    "room": "Room 104",
    "term": null,
    "seats": 8,
    "campus": "1977cc31-6027-4014-8479-a6075bb360b8",
    "course": "Chemistry",
    "filled": 6,
    "period": "3",
    "status": "Draft",
    "section": "02",
    "teacher": "David Chen (synthetic)",
    "term_id": null,
    "course_id": "35856d3f-7288-4f0c-83a2-b8e896ec5f05",
    "teacher_id": "d1000000-0000-0000-0000-000000000013"
   },
   {
    "id": "8b82cb12-1ce7-4b71-9b3a-b0d5fe8ec7fb",
    "room": "Room 105",
    "term": null,
    "seats": 14,
    "campus": "1977cc31-6027-4014-8479-a6075bb360b8",
    "course": "English III",
    "filled": 12,
    "period": "4",
    "status": "Draft",
    "section": "01",
    "teacher": "Aaron Fisher (synthetic)",
    "term_id": null,
    "course_id": "dde1e610-d0ba-4967-9d9a-8dfe800fe82f",
    "teacher_id": "d1000000-0000-0000-0000-000000000014"
   },
   {
    "id": "f23d56f1-135e-414f-9ddf-9f04bbe36f49",
    "room": "Room 110",
    "term": "Fall",
    "seats": 14,
    "campus": "1977cc31-6027-4014-8479-a6075bb360b8",
    "course": "Health",
    "filled": 0,
    "period": "5",
    "status": "Draft",
    "section": "01",
    "teacher": "David Chen (synthetic)",
    "term_id": "da200000-0000-0000-0000-000000000001",
    "course_id": "762e57ef-f1f6-48d6-b4df-48f0a7ddba90",
    "teacher_id": "d1000000-0000-0000-0000-000000000013"
   },
   {
    "id": "5a239fd7-6696-4f7f-b537-a49ac3d22507",
    "room": "Room 107",
    "term": null,
    "seats": 10,
    "campus": "1977cc31-6027-4014-8479-a6075bb360b8",
    "course": "Spanish II",
    "filled": 6,
    "period": "3",
    "status": "Draft",
    "section": "01",
    "teacher": null,
    "term_id": null,
    "course_id": "5d8a02b9-27de-4959-8a1c-6e980065e3ee",
    "teacher_id": null
   }
  ],
  "students": [
   {
    "id": "d5100000-0000-0000-0000-000000000048",
    "name": "Alvarez, Iris"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000103",
    "name": "Alvarez, Paige"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000142",
    "name": "Bennett, Noah"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000087",
    "name": "Bennett, Rhys"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000066",
    "name": "Brooks, Cole"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000150",
    "name": "Brooks, Finn"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000023",
    "name": "Castillo, Nina"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000107",
    "name": "Castillo, Thea"
   }
  ],
  "teachers": [
   {
    "id": "d0000000-0000-0000-0000-000000000012",
    "name": "Demo Teacher"
   },
   {
    "id": "d1000000-0000-0000-0000-000000000004",
    "name": "Jordan Patel (synthetic)"
   },
   {
    "id": "d1000000-0000-0000-0000-000000000005",
    "name": "Lena Ortiz (synthetic)"
   },
   {
    "id": "d1000000-0000-0000-0000-000000000006",
    "name": "Sam Rivera (synthetic)"
   },
   {
    "id": "d1000000-0000-0000-0000-000000000007",
    "name": "Grace Kim (synthetic)"
   },
   {
    "id": "d1000000-0000-0000-0000-000000000008",
    "name": "Omar Haddad (synthetic)"
   },
   {
    "id": "d1000000-0000-0000-0000-000000000009",
    "name": "Priya Nair (synthetic)"
   },
   {
    "id": "d1000000-0000-0000-0000-000000000010",
    "name": "Tyrell Brooks (synthetic)"
   }
  ],
  "unfilled": [
   {
    "why": "Every section is full",
    "course": "Art I",
    "student": "Lopez, Ben",
    "student_id": "d5000000-0000-0000-0000-000000000006"
   },
   {
    "why": "Every section is full",
    "course": "Art I",
    "student": "Reyes, Caleb",
    "student_id": "d5100000-0000-0000-0000-000000000022"
   },
   {
    "why": "Every section is full",
    "course": "Art I",
    "student": "Dawson, Theo",
    "student_id": "d5100000-0000-0000-0000-000000000024"
   },
   {
    "why": "Every section is full",
    "course": "Art I",
    "student": "Novak, Omar",
    "student_id": "d5100000-0000-0000-0000-000000000026"
   },
   {
    "why": "Every section is full",
    "course": "Art I",
    "student": "Meyer, Jude",
    "student_id": "d5100000-0000-0000-0000-000000000028"
   },
   {
    "why": "Every section is full",
    "course": "Art I",
    "student": "Kim, Miles",
    "student_id": "d5100000-0000-0000-0000-000000000030"
   }
  ],
  "can_terms": true
 },
 "next_year_overview": {
  "from": {
   "id": "da000000-0000-0000-0000-000000000001",
   "name": "2026-27",
   "over": false,
   "ends_on": "2027-05-27"
  },
  "plan": {
   "mine": false,
   "counts": null,
   "status": "Draft",
   "made_at": "2026-12-21T09:06:58.421624+00:00",
   "made_by": "Demo Assistant Director of Student Services",
   "no_undo": null,
   "problems": [
    {
     "what": "students have no campus for their next grade. Choose where each grade goes.",
     "count": 12
    }
   ],
   "started_at": null,
   "approved_at": null,
   "approved_by": null
  },
  "year": {
   "id": "da000000-0000-0000-0000-000000000002",
   "name": "2027-28",
   "status": "Planning",
   "starts_on": "2027-08-12"
  },
  "paths": [
   {
    "to": null,
    "set": false,
    "grade": "8",
    "to_id": null,
    "campus": "Lakeview Middle",
    "students": 12,
    "campus_id": "b97c367c-0a08-4a44-94f4-47b8c03abb44"
   },
   {
    "to": "Riverbend Elementary",
    "set": false,
    "grade": "1",
    "to_id": "baaf883c-ea35-466e-b4d0-8d08e1fbcbab",
    "campus": "Riverbend Elementary",
    "students": 10,
    "campus_id": "baaf883c-ea35-466e-b4d0-8d08e1fbcbab"
   },
   {
    "to": "Riverbend Elementary",
    "set": true,
    "grade": "4",
    "to_id": "baaf883c-ea35-466e-b4d0-8d08e1fbcbab",
    "campus": "Riverbend Elementary",
    "students": 10,
    "campus_id": "baaf883c-ea35-466e-b4d0-8d08e1fbcbab"
   },
   {
    "to": "Lakeview Middle",
    "set": false,
    "grade": "7",
    "to_id": "b97c367c-0a08-4a44-94f4-47b8c03abb44",
    "campus": "Lakeview Middle",
    "students": 12,
    "campus_id": "b97c367c-0a08-4a44-94f4-47b8c03abb44"
   },
   {
    "to": "Founders High",
    "set": false,
    "grade": "11",
    "to_id": "1977cc31-6027-4014-8479-a6075bb360b8",
    "campus": "Founders High",
    "students": 12,
    "campus_id": "1977cc31-6027-4014-8479-a6075bb360b8"
   }
  ],
  "totals": [
   {
    "next": 20,
    "campus": "Riverbend Elementary",
    "by_hand": 2,
    "leaving": 1,
    "finished": 0,
    "students": 22,
    "campus_id": "baaf883c-ea35-466e-b4d0-8d08e1fbcbab",
    "same_grade": 1
   },
   {
    "next": 12,
    "campus": "Founders High",
    "by_hand": 0,
    "leaving": 0,
    "finished": 12,
    "students": 24,
    "campus_id": "1977cc31-6027-4014-8479-a6075bb360b8",
    "same_grade": 0
   },
   {
    "next": 24,
    "campus": "Lakeview Middle",
    "by_hand": 0,
    "leaving": 0,
    "finished": 0,
    "students": 24,
    "campus_id": "b97c367c-0a08-4a44-94f4-47b8c03abb44",
    "same_grade": 0
   }
  ],
  "allowed": true,
  "campuses": [
   {
    "id": "1977cc31-6027-4014-8479-a6075bb360b8",
    "name": "Founders High"
   },
   {
    "id": "b97c367c-0a08-4a44-94f4-47b8c03abb44",
    "name": "Lakeview Middle"
   },
   {
    "id": "baaf883c-ea35-466e-b4d0-8d08e1fbcbab",
    "name": "Riverbend Elementary"
   }
  ],
  "can_plan": true,
  "students": [
   {
    "id": "d5100000-0000-0000-0000-000000000088",
    "to": "Riverbend Elementary",
    "move": "397352fc-e914-4c2e-b217-0b17508fc62a",
    "name": "Foster, Talia",
    "grade": "3",
    "to_id": "baaf883c-ea35-466e-b4d0-8d08e1fbcbab",
    "action": "same_grade",
    "campus": "Riverbend Elementary",
    "number": "DEMO-S1088",
    "by_hand": true,
    "to_grade": "3",
    "campus_id": "baaf883c-ea35-466e-b4d0-8d08e1fbcbab",
    "has_reason": true
   },
   {
    "id": "d5100000-0000-0000-0000-000000000090",
    "to": null,
    "move": "f85af7c7-9232-46bf-9e91-8e96d3979f59",
    "name": "Mensah, Mina",
    "grade": "3",
    "to_id": null,
    "action": "leaving",
    "campus": "Riverbend Elementary",
    "number": "DEMO-S1090",
    "by_hand": true,
    "to_grade": null,
    "campus_id": "baaf883c-ea35-466e-b4d0-8d08e1fbcbab",
    "has_reason": true
   }
  ],
  "can_change": true,
  "grades_open": 3,
  "unconfirmed": 0
 },
 "same_students": {
  "count": 1,
  "pairs": [
   {
    "a": {
     "id": "d5000000-0000-0000-0000-0000000000f2",
     "mine": true,
     "name": "Bennett, Rhys",
     "grade": "2",
     "campus": "Riverbend Elementary (demo)",
     "number": "S-0998",
     "status": "withdrawn"
    },
    "b": {
     "id": "d5100000-0000-0000-0000-000000000087",
     "mine": true,
     "name": "Bennett, Rhys",
     "grade": "3",
     "campus": "Riverbend Elementary (demo)",
     "number": "DEMO-S1087",
     "status": "enrolled"
    },
    "why": "Same name, and the birth dates differ by a slip of the pen"
   }
  ],
  "allowed": true
 },
 "registration_matches": {
  "allowed": true,
  "matches": [
   {
    "id": "d5000000-0000-0000-0000-0000000000f1",
    "why": "Same name and birth date",
    "mine": true,
    "name": "Delacruz, Jose",
    "grade": "5",
    "campus": "Riverbend Elementary (demo)",
    "number": "S-0999",
    "status": "withdrawn",
    "can_use": true,
    "left_on": "2026-10-24"
   }
  ]
 },
 "comparison_history": {
  "checks": [
   {
    "at": "2026-12-22T09:06:58.421624+00:00",
    "by": "Demo Director of Student Services",
    "id": "8b8348b0-bc23-4351-9036-76c359943a6f",
    "rows": 70,
    "same": 69,
    "fields": {
     "Credits earned": 1
    },
    "filename": "old-system-students.csv",
    "not_here": 0,
    "different": 1,
    "not_there": 0
   },
   {
    "at": "2026-12-15T09:06:58.421624+00:00",
    "by": "Demo Assistant Director of Student Services",
    "id": "3917a99c-5f20-4007-9b9c-f730aad6402b",
    "rows": 70,
    "same": 63,
    "fields": {
     "Last name": 2,
     "Credits earned": 4
    },
    "filename": "old-system-students.csv",
    "not_here": 1,
    "different": 6,
    "not_there": 1
   },
   {
    "at": "2026-12-08T09:06:58.421624+00:00",
    "by": "Demo Assistant Director of Student Services",
    "id": "e580ac9e-53b4-4836-a8c2-6699978718c4",
    "rows": 71,
    "same": 52,
    "fields": {
     "Grade": 6,
     "Campus": 5,
     "Last name": 3,
     "Credits earned": 4
    },
    "filename": "old-system-students.csv",
    "not_here": 4,
    "different": 15,
    "not_there": 3
   }
  ],
  "allowed": true,
  "students": 70
 },
 "grades_overview": {
  "open": {
   "id": "c134bc95-893f-4ff1-8707-065d2f180d7f",
   "name": "Second nine weeks"
  },
  "year": "da000000-0000-0000-0000-000000000001",
  "allowed": true,
  "changes": [
   {
    "at": "2026-12-14T09:06:57.857777+00:00",
    "by": "Dana Whitfield (synthetic)",
    "new": 83,
    "old": 77,
    "course": "Math, Grade 3",
    "reason": "Teacher regraded the unit test; change form on file",
    "student": "Talia Foster"
   }
  ],
  "classes": [
   {
    "name": "Biology (period 4)",
    "campus": "Founders High (demo)",
    "posted": 12,
    "teacher": "Hannah Lee (synthetic)",
    "students": 12
   },
   {
    "name": "English, Grade 6 (period 2)",
    "campus": "Lakeview Middle (demo)",
    "posted": 12,
    "teacher": "Priya Nair (synthetic)",
    "students": 12
   },
   {
    "name": "Kindergarten (period AM)",
    "campus": "Riverbend Elementary (demo)",
    "posted": 0,
    "teacher": "Lena Ortiz (synthetic)",
    "students": 10
   },
   {
    "name": "Math, Grade 3 (period 1)",
    "campus": "Riverbend Elementary (demo)",
    "posted": 12,
    "teacher": "Demo Teacher",
    "students": 12
   },
   {
    "name": "Math, Grade 7 (period 3)",
    "campus": "Lakeview Middle (demo)",
    "posted": 0,
    "teacher": "Grace Kim (synthetic)",
    "students": 12
   },
   {
    "name": "Reading, Grade 3 (period 2)",
    "campus": "Riverbend Elementary (demo)",
    "posted": 12,
    "teacher": "Demo Teacher",
    "students": 12
   },
   {
    "name": "U.S. History (period 1)",
    "campus": "Founders High (demo)",
    "posted": 12,
    "teacher": "David Chen (synthetic)",
    "students": 12
   }
  ],
  "failing": [
   {
    "id": "2ab09c02-1f70-48ca-bdaf-1ee0b46c3dd0",
    "grade": 46,
    "course": "Biology",
    "student": "Lopez, Ben",
    "teacher": "Hannah Lee (synthetic)",
    "student_id": "d5000000-0000-0000-0000-000000000006"
   },
   {
    "id": "a3f7db48-016b-4a2d-9e48-6dc5a0422cc2",
    "grade": 62,
    "course": "Math, Grade 3",
    "student": "Bennett, Rhys",
    "teacher": "Demo Teacher",
    "student_id": "d5100000-0000-0000-0000-000000000087"
   }
  ],
  "passing": 70,
  "periods": [
   {
    "id": "cc262251-195e-4d5d-b228-a83f1d9cc6d6",
    "seq": 1,
    "name": "First nine weeks",
    "posted": 82,
    "status": "Closed",
    "ends_on": "2026-10-21",
    "starts_on": "2026-08-13"
   },
   {
    "id": "c134bc95-893f-4ff1-8707-065d2f180d7f",
    "seq": 2,
    "name": "Second nine weeks",
    "posted": 60,
    "status": "Open",
    "ends_on": "2026-12-30",
    "starts_on": "2026-10-22"
   },
   {
    "id": "d2aabe18-95a9-4d14-aa24-98638905f928",
    "seq": 3,
    "name": "Third nine weeks",
    "posted": 0,
    "status": "Upcoming",
    "ends_on": "2027-03-10",
    "starts_on": "2026-12-31"
   },
   {
    "id": "89746766-1b15-4031-9689-842f12a6e682",
    "seq": 4,
    "name": "Fourth nine weeks",
    "posted": 0,
    "status": "Upcoming",
    "ends_on": "2027-05-19",
    "starts_on": "2027-03-11"
   }
  ],
  "campuses": [
   {
    "id": "1977cc31-6027-4014-8479-a6075bb360b8",
    "name": "Founders High"
   },
   {
    "id": "b97c367c-0a08-4a44-94f4-47b8c03abb44",
    "name": "Lakeview Middle"
   },
   {
    "id": "baaf883c-ea35-466e-b4d0-8d08e1fbcbab",
    "name": "Riverbend Elementary"
   }
  ],
  "students": [
   {
    "id": "d5100000-0000-0000-0000-000000000048",
    "name": "Alvarez, Iris"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000103",
    "name": "Alvarez, Paige"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000142",
    "name": "Bennett, Noah"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000087",
    "name": "Bennett, Rhys"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000066",
    "name": "Brooks, Cole"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000150",
    "name": "Brooks, Finn"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000023",
    "name": "Castillo, Nina"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000107",
    "name": "Castillo, Thea"
   }
  ],
  "can_setup": true,
  "year_name": "2026-27",
  "can_manage": true,
  "my_classes": [],
  "last_period": "Second nine weeks",
  "requirements": [
   {
    "plan": "Demo district plan",
    "basis": "Demo entry. The district enters its plan and cites the rule.",
    "credits": 4,
    "subject": "English"
   },
   {
    "plan": "Demo district plan",
    "basis": null,
    "credits": 1,
    "subject": "Fine Arts"
   },
   {
    "plan": "Demo district plan",
    "basis": null,
    "credits": 2,
    "subject": "Languages"
   },
   {
    "plan": "Demo district plan",
    "basis": null,
    "credits": 4,
    "subject": "Mathematics"
   },
   {
    "plan": "Demo district plan",
    "basis": null,
    "credits": 4,
    "subject": "Science"
   },
   {
    "plan": "Demo district plan",
    "basis": null,
    "credits": 3,
    "subject": "Social Studies"
   }
  ]
 },
 "discipline_overview": {
  "mine": [],
  "codes": [
   {
    "code": "A01",
    "kind": "action",
    "label": "Conference with the parent",
    "removal": false,
    "state_code": null
   },
   {
    "code": "A02",
    "kind": "action",
    "label": "Lunch detention",
    "removal": false,
    "state_code": null
   },
   {
    "code": "A03",
    "kind": "action",
    "label": "In-school suspension",
    "removal": true,
    "state_code": null
   },
   {
    "code": "A04",
    "kind": "action",
    "label": "Out-of-school suspension",
    "removal": true,
    "state_code": null
   },
   {
    "code": "B01",
    "kind": "behavior",
    "label": "Classroom disruption",
    "removal": false,
    "state_code": null
   },
   {
    "code": "B02",
    "kind": "behavior",
    "label": "Fighting",
    "removal": false,
    "state_code": null
   },
   {
    "code": "B03",
    "kind": "behavior",
    "label": "Leaving class without permission",
    "removal": false,
    "state_code": null
   }
  ],
  "allowed": true,
  "campuses": [
   {
    "id": "baaf883c-ea35-466e-b4d0-8d08e1fbcbab",
    "name": "Riverbend Elementary"
   }
  ],
  "removals": [
   {
    "days": 5,
    "grade": "K",
    "student": "Mensah, Willa"
   }
  ],
  "students": [
   {
    "id": "d5100000-0000-0000-0000-000000000087",
    "name": "Bennett, Rhys",
    "campus": "baaf883c-ea35-466e-b4d0-8d08e1fbcbab"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000066",
    "name": "Brooks, Cole",
    "campus": "baaf883c-ea35-466e-b4d0-8d08e1fbcbab"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000068",
    "name": "Ellis, Tariq",
    "campus": "baaf883c-ea35-466e-b4d0-8d08e1fbcbab"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000088",
    "name": "Foster, Talia",
    "campus": "baaf883c-ea35-466e-b4d0-8d08e1fbcbab"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000067",
    "name": "Harper, Esme",
    "campus": "baaf883c-ea35-466e-b4d0-8d08e1fbcbab"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000082",
    "name": "Ibarra, Lena",
    "campus": "baaf883c-ea35-466e-b4d0-8d08e1fbcbab"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000085",
    "name": "Kim, Dean",
    "campus": "baaf883c-ea35-466e-b4d0-8d08e1fbcbab"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000090",
    "name": "Mensah, Mina",
    "campus": "baaf883c-ea35-466e-b4d0-8d08e1fbcbab"
   }
  ],
  "can_codes": false,
  "incidents": [
   {
    "id": "dc000000-0000-0000-0000-000000000001",
    "campus": "Riverbend Elementary (demo)",
    "status": "Open",
    "actions": 1,
    "behavior": "Fighting",
    "students": 2,
    "notice_due": 1,
    "occurred_at": "2026-12-21T09:06:58.025263+00:00",
    "reported_by": "Demo Teacher"
   },
   {
    "id": "dc000000-0000-0000-0000-000000000002",
    "campus": "Riverbend Elementary (demo)",
    "status": "Closed",
    "actions": 1,
    "behavior": "Classroom disruption",
    "students": 1,
    "notice_due": 0,
    "occurred_at": "2026-12-14T09:06:58.025263+00:00",
    "reported_by": "Demo Teacher"
   },
   {
    "id": "dc000000-0000-0000-0000-000000000003",
    "campus": "Riverbend Elementary (demo)",
    "status": "Closed",
    "actions": 1,
    "behavior": "Leaving class without permission",
    "students": 1,
    "notice_due": 0,
    "occurred_at": "2026-12-03T09:06:58.025263+00:00",
    "reported_by": "Demo Teacher"
   }
  ],
  "can_manage": true,
  "restraints": [
   {
    "id": "bfbe7fec-f78d-4ef4-9c39-28186ec848ac",
    "kind": "restraint",
    "minutes": 2,
    "student": "Reid Pham",
    "occurred_at": "2026-12-08T09:06:58.025263+00:00",
    "written_notice_on": "2026-12-09",
    "parent_notified_on": "2026-12-08"
   }
  ],
  "watch_days": 5,
  "by_behavior": [
   {
    "n": 1,
    "behavior": "Classroom disruption"
   },
   {
    "n": 1,
    "behavior": "Fighting"
   },
   {
    "n": 1,
    "behavior": "Leaving class without permission"
   }
  ]
 },
 "programs_overview": {
  "cases": [
   {
    "id": "772a34e4-931c-460a-8069-32cf3ee40a0c",
    "late": false,
    "status": "Active",
    "program": "Special education",
    "student": "Walsh, Silas",
    "next_due": null,
    "opened_on": "2026-12-23",
    "next_label": null,
    "review_due": "2027-12-03",
    "case_manager": "Dana Whitfield (synthetic)"
   },
   {
    "id": "caf10882-351d-486c-8f11-153bb0eb125c",
    "late": false,
    "status": "Evaluation",
    "program": "Special education",
    "student": "Ortega, Naomi",
    "next_due": "2027-02-26",
    "opened_on": "2026-12-23",
    "next_label": "Evaluation report",
    "review_due": null,
    "case_manager": "Dana Whitfield (synthetic)"
   },
   {
    "id": "5785a5b6-bad1-481e-ae07-5b0632065b5f",
    "late": false,
    "status": "Referral",
    "program": "Section 504",
    "student": "Brooks, Cole",
    "next_due": "2027-01-22",
    "opened_on": "2026-12-23",
    "next_label": "Section 504 evaluation",
    "review_due": null,
    "case_manager": null
   },
   {
    "id": "ccc6d39d-12a7-4915-b2b8-673744a43c7c",
    "late": false,
    "status": "Referral",
    "program": "Gifted and talented",
    "student": "Harper, Esme",
    "next_due": null,
    "opened_on": "2026-12-23",
    "next_label": null,
    "review_due": null,
    "case_manager": null
   }
  ],
  "rules": [
   {
    "days": 30,
    "basis": "Demo entry: a local practice, not a rule in law.",
    "label": "Section 504 evaluation",
    "program": "Section 504",
    "day_kind": "calendar"
   },
   {
    "days": 30,
    "basis": "Demo entry. The district enters the timeline and cites the rule.",
    "label": "Eligibility meeting",
    "program": "Special education",
    "day_kind": "calendar"
   },
   {
    "days": 45,
    "basis": "Demo entry. The district enters the timeline and cites the rule.",
    "label": "Evaluation report",
    "program": "Special education",
    "day_kind": "school"
   }
  ],
  "staff": [
   {
    "id": "d0000000-0000-0000-0000-000000000012",
    "name": "Demo Teacher"
   },
   {
    "id": "d0000000-0000-0000-0000-000000000013",
    "name": "Demo Instructional Aide"
   },
   {
    "id": "d0000000-0000-0000-0000-000000000041",
    "name": "Demo Director of Student Services"
   },
   {
    "id": "d0000000-0000-0000-0000-000000000042",
    "name": "Demo Assistant Director of Student Services"
   },
   {
    "id": "d1000000-0000-0000-0000-000000000001",
    "name": "Maya Ellison (synthetic)"
   },
   {
    "id": "d1000000-0000-0000-0000-000000000002",
    "name": "Marcus Webb (synthetic)"
   },
   {
    "id": "d1000000-0000-0000-0000-000000000003",
    "name": "Renee Castillo (synthetic)"
   },
   {
    "id": "d1000000-0000-0000-0000-000000000004",
    "name": "Jordan Patel (synthetic)"
   }
  ],
  "allowed": true,
  "students": [
   {
    "id": "d5100000-0000-0000-0000-000000000048",
    "name": "Alvarez, Iris"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000103",
    "name": "Alvarez, Paige"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000142",
    "name": "Bennett, Noah"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000087",
    "name": "Bennett, Rhys"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000066",
    "name": "Brooks, Cole"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000150",
    "name": "Brooks, Finn"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000023",
    "name": "Castillo, Nina"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000107",
    "name": "Castillo, Thea"
   }
  ],
  "can_rules": true,
  "by_program": [
   {
    "open": 1,
    "active": 0,
    "program": "Gifted and talented"
   },
   {
    "open": 1,
    "active": 0,
    "program": "Section 504"
   },
   {
    "open": 2,
    "active": 1,
    "program": "Special education"
   }
  ],
  "can_manage": true,
  "sees_cases": true
 },
 "my_accommodations": {
  "allowed": true,
  "students": []
 },
 "sis_protection_overview": {
  "log": [
   {
    "at": "2026-12-22T09:06:57.674693+00:00",
    "who": "Gloria Pham (synthetic)",
    "field": "guardians.phone",
    "action": "reveal",
    "reason": "Calling home about early pickup",
    "student": "Mia Rivera"
   },
   {
    "at": "2026-12-19T09:06:57.674693+00:00",
    "who": "Maya Ellison (synthetic)",
    "field": "students.birth_date",
    "action": "reveal",
    "reason": "Checking age for a program",
    "student": "Mia Rivera"
   }
  ],
  "kinds": [
   {
    "kind": "attendance",
    "label": "Attendance totals by student",
    "classes": [
     "directory",
     "education"
    ]
   },
   {
    "kind": "roster",
    "label": "Class or campus roster",
    "classes": [
     "directory",
     "education"
    ]
   },
   {
    "kind": "contacts",
    "label": "Family contact list",
    "classes": [
     "directory",
     "education",
     "restricted"
    ]
   }
  ],
  "fields": [
   {
    "col": "reason",
    "tbl": "absence_notes",
    "mask": "hidden",
    "class": "restricted",
    "label": "Reason a parent gave"
   },
   {
    "col": "code",
    "tbl": "attendance",
    "mask": "none",
    "class": "education",
    "label": "Attendance code"
   },
   {
    "col": "day",
    "tbl": "attendance",
    "mask": "none",
    "class": "education",
    "label": "Day"
   },
   {
    "col": "note",
    "tbl": "attendance",
    "mask": "hidden",
    "class": "restricted",
    "label": "Attendance note"
   },
   {
    "col": "reason",
    "tbl": "attendance_changes",
    "mask": "none",
    "class": "education",
    "label": "Why attendance was changed"
   },
   {
    "col": "course",
    "tbl": "course_requests",
    "mask": "none",
    "class": "education",
    "label": "Requested course"
   },
   {
    "col": "action_code",
    "tbl": "discipline_actions",
    "mask": "hidden",
    "class": "high",
    "label": "Discipline action"
   },
   {
    "col": "days",
    "tbl": "discipline_actions",
    "mask": "hidden",
    "class": "high",
    "label": "Days removed"
   }
  ],
  "review": null,
  "shares": [
   {
    "key": "safety.reunification",
    "label": "Reunification roster",
    "fields": [
     "name",
     "grade",
     "campus",
     "pickup adults"
    ],
    "classes": [
     "directory",
     "restricted"
    ],
    "enabled": false,
    "consumer": "safety"
   },
   {
    "key": "transportation.riders",
    "label": "Riders for routing",
    "fields": [
     "name",
     "grade",
     "campus",
     "pickup adults",
     "home address unless confidential"
    ],
    "classes": [
     "directory",
     "restricted"
    ],
    "enabled": true,
    "consumer": "transportation"
   }
  ],
  "allowed": true,
  "exports": [
   {
    "at": "2026-12-23T07:06:57.674693+00:00",
    "id": "d9000000-0000-0000-0000-000000000001",
    "who": "Gloria Pham (synthetic)",
    "kind": "contacts",
    "mine": false,
    "count": 22,
    "status": "Waiting",
    "classes": [
     "directory",
     "education",
     "restricted"
    ],
    "purpose": "Call list for the grade 3 field trip on Friday",
    "destination": "Printed for the trip lead"
   },
   {
    "at": "2026-12-20T09:06:57.674693+00:00",
    "id": "d9000000-0000-0000-0000-000000000002",
    "who": "Gloria Pham (synthetic)",
    "kind": "roster",
    "mine": false,
    "count": 8,
    "status": "Downloaded",
    "classes": [
     "directory",
     "education"
    ],
    "purpose": "Sign-in sheet for family night",
    "destination": "Printed"
   }
  ],
  "manager": true,
  "can_export": true,
  "can_approve": true
 }
};
