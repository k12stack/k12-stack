// Recorded by scripts/sis-fixtures.mjs from the demo district. Do not edit by hand.
export const SIS = {
 "student_roster": [
  {
   "id": "d5000000-0000-0000-0000-0000000000f2",
   "born": "2018",
   "grade": "2",
   "adults": [],
   "campus": "a079d3af-6407-4870-be3f-b3585fc21ae9",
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
   "campus": "a079d3af-6407-4870-be3f-b3585fc21ae9",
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
   "campus": "a079d3af-6407-4870-be3f-b3585fc21ae9",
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
   "campus": "a079d3af-6407-4870-be3f-b3585fc21ae9",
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
   "campus": "a079d3af-6407-4870-be3f-b3585fc21ae9",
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
   "campus": "a079d3af-6407-4870-be3f-b3585fc21ae9",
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
   "campus": "a079d3af-6407-4870-be3f-b3585fc21ae9",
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
   "campus": "a079d3af-6407-4870-be3f-b3585fc21ae9",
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
    "id": "d0666b76-c511-43ce-aef1-832c30e19334",
    "name": "Founders High",
    "enrolled": 24
   },
   {
    "id": "50f20b26-39fd-44dd-8c3f-d9dce2de31fa",
    "name": "Lakeview Middle",
    "enrolled": 24
   },
   {
    "id": "a079d3af-6407-4870-be3f-b3585fc21ae9",
    "name": "Riverbend Elementary",
    "enrolled": 22
   }
  ],
  "requests": [
   {
    "id": "d716f279-875b-415e-88e7-d8d57d18ee97",
    "late": false,
    "due_on": "2026-12-25",
    "status": "Open",
    "student": "Nora Okafor",
    "direction": "incoming",
    "other_school": "Cedar Valley ISD (demo)",
    "requested_on": "2026-12-11"
   },
   {
    "id": "3f754084-36a7-48ec-aba7-a348ea245885",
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
      "requirement": "f399c2ce-d569-4104-8358-c7310035c8b9"
     },
     {
      "label": "Immunization record",
      "status": "Missing",
      "required": true,
      "requirement": "55a41428-5c5c-4e32-9092-1dc75c925d92"
     },
     {
      "label": "Proof of residency",
      "status": "Missing",
      "required": true,
      "requirement": "47f52963-203a-4ec6-8e88-e6f133133eaa"
     },
     {
      "label": "Records from the previous school",
      "status": "Missing",
      "required": false,
      "requirement": "d5113e6c-f117-4bd7-b293-844a12df23c5"
     }
    ],
    "adult_phone": null,
    "submitted_at": "2026-12-23T06:25:57.485961+00:00"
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
      "requirement": "f399c2ce-d569-4104-8358-c7310035c8b9"
     },
     {
      "label": "Immunization record",
      "status": "Missing",
      "required": true,
      "requirement": "55a41428-5c5c-4e32-9092-1dc75c925d92"
     },
     {
      "label": "Proof of residency",
      "status": "Verified",
      "required": true,
      "requirement": "47f52963-203a-4ec6-8e88-e6f133133eaa"
     },
     {
      "label": "Records from the previous school",
      "status": "Missing",
      "required": false,
      "requirement": "d5113e6c-f117-4bd7-b293-844a12df23c5"
     }
    ],
    "adult_phone": "•••• 0163",
    "submitted_at": "2026-12-22T09:25:56.965769+00:00"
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
      "requirement": "f399c2ce-d569-4104-8358-c7310035c8b9"
     },
     {
      "label": "Immunization record",
      "status": "Missing",
      "required": true,
      "requirement": "55a41428-5c5c-4e32-9092-1dc75c925d92"
     },
     {
      "label": "Proof of residency",
      "status": "Missing",
      "required": true,
      "requirement": "47f52963-203a-4ec6-8e88-e6f133133eaa"
     },
     {
      "label": "Records from the previous school",
      "status": "Missing",
      "required": false,
      "requirement": "d5113e6c-f117-4bd7-b293-844a12df23c5"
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
    "id": "87038150-2c88-4ec5-9549-439b51293424",
    "to": "2026-12-18",
    "from": "2026-12-18",
    "sent": "2026-12-23T09:25:56.978307+00:00",
    "student": "Mia Rivera"
   }
  ],
  "watch": [],
  "allowed": true,
  "changes": [
   {
    "at": "2026-12-18T09:25:56.978307+00:00",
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
    "id": "a079d3af-6407-4870-be3f-b3585fc21ae9",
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
    "course_id": "c6b37630-9a7e-4433-bc98-852757009d21"
   },
   {
    "seats": 16,
    "short": 0,
    "course": "Algebra II",
    "seated": 12,
    "requests": 12,
    "sections": 2,
    "course_id": "2d6213e3-88a0-4ff7-adc2-3b789056ccbf"
   },
   {
    "seats": 16,
    "short": 0,
    "course": "Chemistry",
    "seated": 12,
    "requests": 12,
    "sections": 2,
    "course_id": "c464aed6-d9f4-494b-b173-76b150f5e5fd"
   },
   {
    "seats": 14,
    "short": 0,
    "course": "English III",
    "seated": 12,
    "requests": 12,
    "sections": 1,
    "course_id": "f1bf1339-6253-4b18-8339-5f1aaa38da4e"
   },
   {
    "seats": 10,
    "short": 0,
    "course": "Spanish II",
    "seated": 6,
    "requests": 0,
    "sections": 1,
    "course_id": "340f38d2-bb7d-4d9e-8f1f-5ae4a219efd6"
   }
  ],
  "allowed": true,
  "changes": [],
  "clashes": [],
  "courses": [
   {
    "id": "2d6213e3-88a0-4ff7-adc2-3b789056ccbf",
    "name": "DEMO-ALG2 Algebra II"
   },
   {
    "id": "c6b37630-9a7e-4433-bc98-852757009d21",
    "name": "DEMO-ART1 Art I"
   },
   {
    "id": "c4ff4a40-28b0-4c9d-ac5c-1b6065c99db6",
    "name": "DEMO-BIO Biology"
   },
   {
    "id": "c464aed6-d9f4-494b-b173-76b150f5e5fd",
    "name": "DEMO-CHEM Chemistry"
   },
   {
    "id": "f1bf1339-6253-4b18-8339-5f1aaa38da4e",
    "name": "DEMO-ENG3 English III"
   },
   {
    "id": "b597d802-09d0-4835-9fa1-10bcb25f1475",
    "name": "DEMO-ENG6 English, Grade 6"
   },
   {
    "id": "20a58f8d-23b4-41e0-8cf2-4651cbb75aca",
    "name": "DEMO-HLTH Health"
   },
   {
    "id": "0cda06f7-4479-44ff-ada0-fe09cd9aa257",
    "name": "DEMO-K Kindergarten"
   }
  ],
  "campuses": [
   {
    "id": "d0666b76-c511-43ce-aef1-832c30e19334",
    "name": "Founders High",
    "draft": 9
   },
   {
    "id": "50f20b26-39fd-44dd-8c3f-d9dce2de31fa",
    "name": "Lakeview Middle",
    "draft": 0
   },
   {
    "id": "a079d3af-6407-4870-be3f-b3585fc21ae9",
    "name": "Riverbend Elementary",
    "draft": 0
   }
  ],
  "sections": [
   {
    "id": "8b25d392-e03b-4db1-94fd-734a7244ff19",
    "room": "Room 101",
    "term": null,
    "seats": 8,
    "campus": "d0666b76-c511-43ce-aef1-832c30e19334",
    "course": "Algebra II",
    "filled": 6,
    "period": "1",
    "status": "Draft",
    "section": "01",
    "teacher": "David Chen (synthetic)",
    "term_id": null,
    "course_id": "2d6213e3-88a0-4ff7-adc2-3b789056ccbf",
    "teacher_id": "d1000000-0000-0000-0000-000000000013"
   },
   {
    "id": "219dd171-a856-4711-87ca-847adfbf57e6",
    "room": "Room 102",
    "term": null,
    "seats": 8,
    "campus": "d0666b76-c511-43ce-aef1-832c30e19334",
    "course": "Algebra II",
    "filled": 6,
    "period": "2",
    "status": "Draft",
    "section": "02",
    "teacher": "Aaron Fisher (synthetic)",
    "term_id": null,
    "course_id": "2d6213e3-88a0-4ff7-adc2-3b789056ccbf",
    "teacher_id": "d1000000-0000-0000-0000-000000000014"
   },
   {
    "id": "ee9584b1-fe34-4ebb-8f02-3e81e04efe0c",
    "room": "Room 106",
    "term": null,
    "seats": 6,
    "campus": "d0666b76-c511-43ce-aef1-832c30e19334",
    "course": "Art I",
    "filled": 6,
    "period": "1",
    "status": "Draft",
    "section": "01",
    "teacher": "Hannah Lee (synthetic)",
    "term_id": null,
    "course_id": "c6b37630-9a7e-4433-bc98-852757009d21",
    "teacher_id": "d1000000-0000-0000-0000-000000000012"
   },
   {
    "id": "be6658b8-b54a-48af-bb9c-9a78c34034ac",
    "room": "Room 103",
    "term": null,
    "seats": 8,
    "campus": "d0666b76-c511-43ce-aef1-832c30e19334",
    "course": "Chemistry",
    "filled": 6,
    "period": "2",
    "status": "Draft",
    "section": "01",
    "teacher": "Hannah Lee (synthetic)",
    "term_id": null,
    "course_id": "c464aed6-d9f4-494b-b173-76b150f5e5fd",
    "teacher_id": "d1000000-0000-0000-0000-000000000012"
   },
   {
    "id": "8cb14028-fe55-465c-b337-e8d165c7ca3b",
    "room": "Room 104",
    "term": null,
    "seats": 8,
    "campus": "d0666b76-c511-43ce-aef1-832c30e19334",
    "course": "Chemistry",
    "filled": 6,
    "period": "3",
    "status": "Draft",
    "section": "02",
    "teacher": "David Chen (synthetic)",
    "term_id": null,
    "course_id": "c464aed6-d9f4-494b-b173-76b150f5e5fd",
    "teacher_id": "d1000000-0000-0000-0000-000000000013"
   },
   {
    "id": "70947316-32d1-473e-802c-629b5ebfc5d9",
    "room": "Room 105",
    "term": null,
    "seats": 14,
    "campus": "d0666b76-c511-43ce-aef1-832c30e19334",
    "course": "English III",
    "filled": 12,
    "period": "4",
    "status": "Draft",
    "section": "01",
    "teacher": "Aaron Fisher (synthetic)",
    "term_id": null,
    "course_id": "f1bf1339-6253-4b18-8339-5f1aaa38da4e",
    "teacher_id": "d1000000-0000-0000-0000-000000000014"
   },
   {
    "id": "cf17b66b-af19-4988-b2c2-8743e1284eba",
    "room": "Room 110",
    "term": "Fall",
    "seats": 14,
    "campus": "d0666b76-c511-43ce-aef1-832c30e19334",
    "course": "Health",
    "filled": 0,
    "period": "5",
    "status": "Draft",
    "section": "01",
    "teacher": "David Chen (synthetic)",
    "term_id": "da200000-0000-0000-0000-000000000001",
    "course_id": "20a58f8d-23b4-41e0-8cf2-4651cbb75aca",
    "teacher_id": "d1000000-0000-0000-0000-000000000013"
   },
   {
    "id": "adccae36-5636-4427-970c-e539e9677f04",
    "room": "Room 107",
    "term": null,
    "seats": 10,
    "campus": "d0666b76-c511-43ce-aef1-832c30e19334",
    "course": "Spanish II",
    "filled": 6,
    "period": "3",
    "status": "Draft",
    "section": "01",
    "teacher": null,
    "term_id": null,
    "course_id": "340f38d2-bb7d-4d9e-8f1f-5ae4a219efd6",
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
   "made_at": "2026-12-21T09:25:57.485961+00:00",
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
    "campus_id": "50f20b26-39fd-44dd-8c3f-d9dce2de31fa"
   },
   {
    "to": "Riverbend Elementary",
    "set": false,
    "grade": "1",
    "to_id": "a079d3af-6407-4870-be3f-b3585fc21ae9",
    "campus": "Riverbend Elementary",
    "students": 10,
    "campus_id": "a079d3af-6407-4870-be3f-b3585fc21ae9"
   },
   {
    "to": "Riverbend Elementary",
    "set": true,
    "grade": "4",
    "to_id": "a079d3af-6407-4870-be3f-b3585fc21ae9",
    "campus": "Riverbend Elementary",
    "students": 10,
    "campus_id": "a079d3af-6407-4870-be3f-b3585fc21ae9"
   },
   {
    "to": "Lakeview Middle",
    "set": false,
    "grade": "7",
    "to_id": "50f20b26-39fd-44dd-8c3f-d9dce2de31fa",
    "campus": "Lakeview Middle",
    "students": 12,
    "campus_id": "50f20b26-39fd-44dd-8c3f-d9dce2de31fa"
   },
   {
    "to": "Founders High",
    "set": false,
    "grade": "11",
    "to_id": "d0666b76-c511-43ce-aef1-832c30e19334",
    "campus": "Founders High",
    "students": 12,
    "campus_id": "d0666b76-c511-43ce-aef1-832c30e19334"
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
    "campus_id": "a079d3af-6407-4870-be3f-b3585fc21ae9",
    "same_grade": 1
   },
   {
    "next": 12,
    "campus": "Founders High",
    "by_hand": 0,
    "leaving": 0,
    "finished": 12,
    "students": 24,
    "campus_id": "d0666b76-c511-43ce-aef1-832c30e19334",
    "same_grade": 0
   },
   {
    "next": 24,
    "campus": "Lakeview Middle",
    "by_hand": 0,
    "leaving": 0,
    "finished": 0,
    "students": 24,
    "campus_id": "50f20b26-39fd-44dd-8c3f-d9dce2de31fa",
    "same_grade": 0
   }
  ],
  "allowed": true,
  "campuses": [
   {
    "id": "d0666b76-c511-43ce-aef1-832c30e19334",
    "name": "Founders High"
   },
   {
    "id": "50f20b26-39fd-44dd-8c3f-d9dce2de31fa",
    "name": "Lakeview Middle"
   },
   {
    "id": "a079d3af-6407-4870-be3f-b3585fc21ae9",
    "name": "Riverbend Elementary"
   }
  ],
  "can_plan": true,
  "students": [
   {
    "id": "d5100000-0000-0000-0000-000000000088",
    "to": "Riverbend Elementary",
    "move": "b1e1a6be-0aa7-4779-a5bf-ec0db87ab90a",
    "name": "Foster, Talia",
    "grade": "3",
    "to_id": "a079d3af-6407-4870-be3f-b3585fc21ae9",
    "action": "same_grade",
    "campus": "Riverbend Elementary",
    "number": "DEMO-S1088",
    "by_hand": true,
    "to_grade": "3",
    "campus_id": "a079d3af-6407-4870-be3f-b3585fc21ae9",
    "has_reason": true
   },
   {
    "id": "d5100000-0000-0000-0000-000000000090",
    "to": null,
    "move": "bf80f9a5-8c07-4550-8fd3-1e1876bb5ccf",
    "name": "Mensah, Mina",
    "grade": "3",
    "to_id": null,
    "action": "leaving",
    "campus": "Riverbend Elementary",
    "number": "DEMO-S1090",
    "by_hand": true,
    "to_grade": null,
    "campus_id": "a079d3af-6407-4870-be3f-b3585fc21ae9",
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
    "at": "2026-12-22T09:25:57.485961+00:00",
    "by": "Demo Director of Student Services",
    "id": "0be3b8ea-3540-49dd-8ec3-b4ad11896eee",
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
    "at": "2026-12-15T09:25:57.485961+00:00",
    "by": "Demo Assistant Director of Student Services",
    "id": "9fa5b1d6-701a-4a0b-ba29-b36c015a420c",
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
    "at": "2026-12-08T09:25:57.485961+00:00",
    "by": "Demo Assistant Director of Student Services",
    "id": "d5efdefc-2c9f-48d9-9ef2-d919a539a0f6",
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
   "id": "c8ec45ef-ab19-4709-a988-527d00325fa6",
   "name": "Second nine weeks"
  },
  "year": "da000000-0000-0000-0000-000000000001",
  "allowed": true,
  "changes": [
   {
    "at": "2026-12-14T09:25:57.074523+00:00",
    "by": "Dana Whitfield (synthetic)",
    "new": 82,
    "old": 76,
    "course": "Biology",
    "reason": "Teacher regraded the unit test; change form on file",
    "student": "Miles Kim"
   }
  ],
  "classes": [
   {
    "name": "Biology (period 4)",
    "campus": "Founders High (demo)",
    "posted": 0,
    "teacher": "Hannah Lee (synthetic)",
    "students": 12
   },
   {
    "name": "English, Grade 6 (period 2)",
    "campus": "Lakeview Middle (demo)",
    "posted": 0,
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
    "posted": 12,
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
    "posted": 0,
    "teacher": "David Chen (synthetic)",
    "students": 12
   }
  ],
  "failing": [
   {
    "id": "aab52b4b-5e00-47be-97a2-8fe3926a8977",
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
    "id": "f7b4daaf-619b-4655-9c22-1296f9501ee0",
    "seq": 1,
    "name": "First nine weeks",
    "posted": 82,
    "status": "Closed",
    "ends_on": "2026-10-21",
    "starts_on": "2026-08-13"
   },
   {
    "id": "c8ec45ef-ab19-4709-a988-527d00325fa6",
    "seq": 2,
    "name": "Second nine weeks",
    "posted": 36,
    "status": "Open",
    "ends_on": "2026-12-30",
    "starts_on": "2026-10-22"
   },
   {
    "id": "b67b0b8a-7643-4896-a82d-c0a5d4ec59eb",
    "seq": 3,
    "name": "Third nine weeks",
    "posted": 0,
    "status": "Upcoming",
    "ends_on": "2027-03-10",
    "starts_on": "2026-12-31"
   },
   {
    "id": "7511afb5-610c-4dc7-9734-8597f8d649d0",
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
    "id": "d0666b76-c511-43ce-aef1-832c30e19334",
    "name": "Founders High"
   },
   {
    "id": "50f20b26-39fd-44dd-8c3f-d9dce2de31fa",
    "name": "Lakeview Middle"
   },
   {
    "id": "a079d3af-6407-4870-be3f-b3585fc21ae9",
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
  ],
  "weights": {
   "on": false,
   "courses": [
    {
     "id": "8699aa79-aaa0-4c19-a3d1-392944e77c96",
     "name": "DEMO-ALG2 Algebra II",
     "extra": 0,
     "label": null
    },
    {
     "id": "7b9ff798-8096-4e72-90dd-b40e9bd08aba",
     "name": "DEMO-ART1 Art I",
     "extra": 0,
     "label": null
    },
    {
     "id": "cb320cc2-76b1-4ed3-940f-97ee07d3f67e",
     "name": "DEMO-BIO Biology",
     "extra": 0,
     "label": null
    },
    {
     "id": "7e3db437-5351-456a-b350-d6908b825dc1",
     "name": "DEMO-CHEM Chemistry",
     "extra": 0,
     "label": null
    },
    {
     "id": "5558dc0f-ff07-445d-8e32-27a3e40ca208",
     "name": "DEMO-ENG3 English III",
     "extra": 0,
     "label": null
    },
    {
     "id": "92c63b2f-a181-42d2-98d9-ea6712e7a075",
     "name": "DEMO-ENG6 English, Grade 6",
     "extra": 0,
     "label": null
    },
    {
     "id": "8839b622-5a03-4e01-b86f-5720e5ba3a74",
     "name": "DEMO-HLTH Health",
     "extra": 0,
     "label": null
    },
    {
     "id": "82312097-f209-44a9-9a43-d375d47296e1",
     "name": "DEMO-K Kindergarten",
     "extra": 0,
     "label": null
    }
   ]
  }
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
    "id": "a079d3af-6407-4870-be3f-b3585fc21ae9",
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
    "campus": "a079d3af-6407-4870-be3f-b3585fc21ae9"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000066",
    "name": "Brooks, Cole",
    "campus": "a079d3af-6407-4870-be3f-b3585fc21ae9"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000068",
    "name": "Ellis, Tariq",
    "campus": "a079d3af-6407-4870-be3f-b3585fc21ae9"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000088",
    "name": "Foster, Talia",
    "campus": "a079d3af-6407-4870-be3f-b3585fc21ae9"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000067",
    "name": "Harper, Esme",
    "campus": "a079d3af-6407-4870-be3f-b3585fc21ae9"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000082",
    "name": "Ibarra, Lena",
    "campus": "a079d3af-6407-4870-be3f-b3585fc21ae9"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000085",
    "name": "Kim, Dean",
    "campus": "a079d3af-6407-4870-be3f-b3585fc21ae9"
   },
   {
    "id": "d5100000-0000-0000-0000-000000000090",
    "name": "Mensah, Mina",
    "campus": "a079d3af-6407-4870-be3f-b3585fc21ae9"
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
    "occurred_at": "2026-12-21T09:25:57.215695+00:00",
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
    "occurred_at": "2026-12-14T09:25:57.215695+00:00",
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
    "occurred_at": "2026-12-03T09:25:57.215695+00:00",
    "reported_by": "Demo Teacher"
   }
  ],
  "can_manage": true,
  "restraints": [
   {
    "id": "09d89cf6-d3dd-4bce-91b3-85d0d05cb903",
    "kind": "restraint",
    "minutes": 2,
    "student": "Reid Pham",
    "occurred_at": "2026-12-08T09:25:57.215695+00:00",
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
    "id": "66589d31-a26b-44ef-83d4-4bbf7c8ee5a6",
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
    "id": "7cb12014-a155-4026-a7e6-38506dd38bdb",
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
    "id": "bc17abb8-a865-4a11-a1dc-5a67ba60c9b3",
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
    "id": "d67b2e32-2f36-4ce2-9020-a01d66456892",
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
    "at": "2026-12-22T09:25:56.955202+00:00",
    "who": "Gloria Pham (synthetic)",
    "field": "guardians.phone",
    "action": "reveal",
    "reason": "Calling home about early pickup",
    "student": "Mia Rivera"
   },
   {
    "at": "2026-12-19T09:25:56.955202+00:00",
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
    "at": "2026-12-23T07:25:56.955202+00:00",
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
    "at": "2026-12-20T09:25:56.955202+00:00",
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
