// Recorded by scripts/sis-fixtures.mjs from the demo district. Do not edit by hand.
export const SIS = {
 "student_roster": [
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
   "campus": "ce9a0899-b5f8-4088-b7d8-1a266042cedb",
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
   "campus": "ce9a0899-b5f8-4088-b7d8-1a266042cedb",
   "status": "enrolled",
   "local_id": "DEMO-S1066",
   "last_name": "Brooks",
   "first_name": "Cole"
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
   "campus": "ce9a0899-b5f8-4088-b7d8-1a266042cedb",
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
   "campus": "ce9a0899-b5f8-4088-b7d8-1a266042cedb",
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
   "campus": "ce9a0899-b5f8-4088-b7d8-1a266042cedb",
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
   "campus": "ce9a0899-b5f8-4088-b7d8-1a266042cedb",
   "status": "enrolled",
   "local_id": "DEMO-S1082",
   "last_name": "Ibarra",
   "first_name": "Lena"
  },
  {
   "id": "d5100000-0000-0000-0000-000000000085",
   "born": "2017",
   "grade": "3",
   "adults": [
    {
     "name": "Ruby Kim",
     "email": "f•••@demo.example",
     "phone": "•••• 1085",
     "pickup": true,
     "guardian": "d6100000-0000-0000-0000-000000000085",
     "is_primary": true,
     "identity_verified": true
    }
   ],
   "campus": "ce9a0899-b5f8-4088-b7d8-1a266042cedb",
   "status": "enrolled",
   "local_id": "DEMO-S1085",
   "last_name": "Kim",
   "first_name": "Dean"
  },
  {
   "id": "d5100000-0000-0000-0000-000000000090",
   "born": "2017",
   "grade": "3",
   "adults": [
    {
     "name": "Theo Mensah",
     "email": "f•••@demo.example",
     "phone": "•••• 1090",
     "pickup": true,
     "guardian": "d6100000-0000-0000-0000-000000000090",
     "is_primary": true,
     "identity_verified": true
    }
   ],
   "campus": "ce9a0899-b5f8-4088-b7d8-1a266042cedb",
   "status": "enrolled",
   "local_id": "DEMO-S1090",
   "last_name": "Mensah",
   "first_name": "Mina"
  }
 ],
 "sis_protection_overview": {
  "log": [
   {
    "at": "2026-12-03T13:36:29.027473+00:00",
    "who": "Gloria Pham (synthetic)",
    "field": "guardians.phone",
    "action": "reveal",
    "reason": "Calling home about early pickup",
    "student": "Mia Rivera"
   },
   {
    "at": "2026-11-30T13:36:29.027473+00:00",
    "who": "Maya Ellison (synthetic)",
    "field": "students.birth_date",
    "action": "reveal",
    "reason": "Checking age for a program",
    "student": "Mia Rivera"
   }
  ],
  "kinds": [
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
    "col": "full_name",
    "tbl": "guardians",
    "mask": "none",
    "class": "education",
    "label": "Adult's name"
   },
   {
    "col": "language",
    "tbl": "guardians",
    "mask": "none",
    "class": "education",
    "label": "Home language for messages"
   },
   {
    "col": "address",
    "tbl": "guardians",
    "mask": "hidden",
    "class": "restricted",
    "label": "Home address"
   },
   {
    "col": "email",
    "tbl": "guardians",
    "mask": "initial",
    "class": "restricted",
    "label": "Adult's email"
   },
   {
    "col": "phone",
    "tbl": "guardians",
    "mask": "last4",
    "class": "restricted",
    "label": "Adult's phone"
   },
   {
    "col": "campus",
    "tbl": "students",
    "mask": "none",
    "class": "directory",
    "label": "Campus"
   },
   {
    "col": "first_name",
    "tbl": "students",
    "mask": "none",
    "class": "directory",
    "label": "First name"
   },
   {
    "col": "grade",
    "tbl": "students",
    "mask": "none",
    "class": "directory",
    "label": "Grade"
   }
  ],
  "review": null,
  "shares": [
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
    "enabled": false,
    "consumer": "transportation"
   }
  ],
  "allowed": true,
  "exports": [
   {
    "at": "2026-12-04T11:36:29.027473+00:00",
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
    "at": "2026-12-01T13:36:29.027473+00:00",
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
