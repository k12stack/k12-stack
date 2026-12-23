// Answers of the server functions behind downloads, full copies, the reporting copy, depreciation, the asset list and old
// checks (0368 to 0370), recorded from the demo district. core/tests/downloads_and_copies_demo.test.sql and
// stacks/finance/tests/assets_and_old_checks_demo.test.sql check the server side.
export default {
 "depreciation_schedule": {
  "run": null,
  "ends": "2026-06-30",
  "note": "Straight line. UNVERIFIED — LEGAL REVIEW REQUIRED: K12 Stack has not read the State's accounting guide or the GASB statements on capital assets, so it supplies no lives. The district's accountant confirms the classes, the first-year rule, and which statements the entry belongs to.",
  "rows": [
   {
    "tag": "FA-DEMO-0001",
    "book": 156521.99,
    "cost": 185000.0,
    "name": "Chiller CH-1, 300 ton",
    "after": 28478.01,
    "asset": "10ed834c-f91b-403d-b907-c4e074c02d6b",
    "class": "HVAC",
    "before": 18714.12,
    "salvage": 9250.0,
    "this_year": 9763.89,
    "life_years": 18.0,
    "in_service_on": "2023-08-12",
    "posted_before": 0
   },
   {
    "tag": "FA-DEMO-0003",
    "book": 38666.67,
    "cost": 64000.0,
    "name": "AHU-2, gym",
    "after": 25333.33,
    "asset": "7ef839a7-c702-4ed2-b336-8f542559aa95",
    "class": "HVAC",
    "before": 21955.56,
    "salvage": 3200.0,
    "this_year": 3377.77,
    "life_years": 18.0,
    "in_service_on": "2019-01-05",
    "posted_before": 0
   },
   {
    "tag": "FA-DEMO-0005",
    "book": 12571.59,
    "cost": 18500.0,
    "name": "Walk-in freezer (demo)",
    "after": 5928.41,
    "asset": "84b29509-040c-4360-ab61-4a665ed08b40",
    "class": "KITCHEN",
    "before": 4414.77,
    "salvage": 1850.0,
    "this_year": 1513.64,
    "life_years": 11.0,
    "in_service_on": "2022-08-01",
    "posted_before": 0
   },
   {
    "tag": "FA-DEMO-0004",
    "book": 105.97,
    "cost": 289.0,
    "name": "Chromebook, Grade 4 cart B #12",
    "after": 183.03,
    "asset": "8b75411b-61db-4858-b3f9-ed7dae7ba93c",
    "class": "TECH",
    "before": 125.23,
    "salvage": 0.0,
    "this_year": 57.8,
    "life_years": 5.0,
    "in_service_on": "2023-05-16",
    "posted_before": 0
   },
   {
    "tag": "FA-DEMO-0007",
    "book": 0.0,
    "cost": 28000.0,
    "name": "Old firewall (demo)",
    "after": 28000.0,
    "asset": "e23f7108-edfd-4577-942a-cd3af85f92b5",
    "class": "TECH",
    "before": 28000.0,
    "salvage": 0.0,
    "this_year": 0.0,
    "life_years": 5.0,
    "in_service_on": "2019-03-20",
    "posted_before": 0
   }
  ],
  "starts": "2025-07-01",
  "allowed": true,
  "classes": [
   {
    "code": "HVAC",
    "name": "Heating and cooling (demo)",
    "basis": "Made up for the demo. Not a State or GASB life.",
    "assets": 2,
    "expense": "DEP-EXP",
    "this_year": 13141.66,
    "life_years": 18.0,
    "accumulated": "DEP-ACC",
    "salvage_percent": 5.0
   },
   {
    "code": "KITCHEN",
    "name": "Kitchen equipment (demo)",
    "basis": "Made up for the demo. Not a State or GASB life.",
    "assets": 1,
    "expense": "DEP-EXP",
    "this_year": 1513.64,
    "life_years": 11.0,
    "accumulated": "DEP-ACC",
    "salvage_percent": 10.0
   },
   {
    "code": "LAND",
    "name": "Land (demo)",
    "basis": "Made up for the demo: not depreciated.",
    "assets": 0,
    "expense": null,
    "this_year": 0,
    "life_years": null,
    "accumulated": null,
    "salvage_percent": 0.0
   },
   {
    "code": "TECH",
    "name": "Servers and devices (demo)",
    "basis": "Made up for the demo. Not a State or GASB life.",
    "assets": 1,
    "expense": "DEP-EXP",
    "this_year": 57.8,
    "life_years": 5.0,
    "accumulated": "DEP-ACC",
    "salvage_percent": 0.0
   }
  ],
  "finished": true,
  "no_class": [
   {
    "tag": "FA-DEMO-0006",
    "cost": 42000.0,
    "name": "Core switch, spare (demo)",
    "asset": "4d00581d-f7be-4263-83d4-303fd3ef94a6",
    "acquired_on": "2024-02-12"
   }
  ],
  "can_manage": true,
  "first_year": "By month",
  "can_classes": true,
  "can_propose": true,
  "fiscal_year": 2026
 },
 "asset_mismatches": {
  "open": [
   {
    "key": "gone|e23f7108-edfd-4577-942a-cd3af85f92b5|b49cbd9e-8df9-46fa-93a3-7c101668b2dd",
    "ref": "b49cbd9e-8df9-46fa-93a3-7c101668b2dd",
    "kind": "Disposed of, still in service",
    "list": "Technology",
    "says": "Finance disposed of FA-DEMO-0007 (Old firewall (demo)), and Technology still lists it as up.",
    "asset": "e23f7108-edfd-4577-942a-cd3af85f92b5"
   },
   {
    "key": "place|7ef839a7-c702-4ed2-b336-8f542559aa95|7ef839a7-c702-4ed2-b336-8f542559aa95|Lakeview Middle (demo)|Riverbend Elementary (demo)",
    "ref": "7ef839a7-c702-4ed2-b336-8f542559aa95",
    "kind": "In two places",
    "list": "Maintenance",
    "says": "Finance counted FA-DEMO-0003 (AHU-2, gym) at Lakeview Middle (demo). Maintenance has it at Riverbend Elementary (demo).",
    "asset": "7ef839a7-c702-4ed2-b336-8f542559aa95"
   },
   {
    "key": "same|4d00581d-f7be-4263-83d4-303fd3ef94a6|542b078b-739e-4da5-b985-71afb0272a65",
    "ref": "542b078b-739e-4da5-b985-71afb0272a65",
    "kind": "Maybe the same thing",
    "list": "Technology",
    "says": "Finance's FA-DEMO-0006 (Core switch, spare (demo)) and Technology's DC-CORE-2 (CX 8400) have the same serial number.",
    "asset": "4d00581d-f7be-4263-83d4-303fd3ef94a6"
   },
   {
    "key": "alone|84b29509-040c-4360-ab61-4a665ed08b40",
    "ref": null,
    "kind": "Only Finance has it",
    "list": null,
    "says": "Neither Technology nor Maintenance has FA-DEMO-0005 (Walk-in freezer (demo)).",
    "asset": "84b29509-040c-4360-ab61-4a665ed08b40"
   }
  ],
  "allowed": true,
  "settled": [],
  "threshold": null,
  "can_settle": true
 },
 "asset_find": {
  "rows": [
   {
    "lists": [
     {
      "tag": "FA-DEMO-0003",
      "cost": 64000.0,
      "list": "Finance",
      "name": "AHU-2, gym",
      "place": "Lakeview Middle (demo)",
      "serial": null,
      "status": "Active"
     },
     {
      "tag": "AHU-2",
      "cost": 64000.0,
      "list": "Maintenance",
      "name": "AHU-2, gym",
      "place": "Riverbend Elementary (demo)",
      "serial": null,
      "status": "In service"
     }
    ],
    "thing": "7ef839a7-c702-4ed2-b336-8f542559aa95"
   },
   {
    "lists": [
     {
      "tag": "FA-DEMO-0004",
      "cost": 289.0,
      "list": "Finance",
      "name": "Chromebook, Grade 4 cart B #12",
      "place": null,
      "serial": "SN933813EE4",
      "status": "Active"
     },
     {
      "tag": "CB-RBE-0412",
      "cost": 289,
      "list": "Technology",
      "name": "Chromebook, Grade 4 cart B #12",
      "place": "Riverbend Elementary (demo)",
      "serial": "SN933813EE4",
      "status": "In service"
     }
    ],
    "thing": "8b75411b-61db-4858-b3f9-ed7dae7ba93c"
   },
   {
    "lists": [
     {
      "tag": "FA-DEMO-0001",
      "cost": 185000.0,
      "list": "Finance",
      "name": "Chiller CH-1, 300 ton",
      "place": null,
      "serial": null,
      "status": "Active"
     },
     {
      "tag": "CH-1",
      "cost": 412000.0,
      "list": "Maintenance",
      "name": "Chiller CH-1, 300 ton",
      "place": "Lakeview Middle (demo)",
      "serial": null,
      "status": "In service"
     }
    ],
    "thing": "10ed834c-f91b-403d-b907-c4e074c02d6b"
   },
   {
    "lists": [
     {
      "tag": "FA-DEMO-0007",
      "cost": 28000.0,
      "list": "Finance",
      "name": "Old firewall (demo)",
      "place": null,
      "serial": "OLD-FW-1",
      "status": "Disposed"
     },
     {
      "tag": "DC-FW-2",
      "cost": 28000,
      "list": "Technology",
      "name": "PA-5410",
      "place": "District data center (demo)",
      "serial": "PA54-15135",
      "status": "Up"
     }
    ],
    "thing": "e23f7108-edfd-4577-942a-cd3af85f92b5"
   },
   {
    "lists": [
     {
      "tag": "FA-DEMO-0002",
      "cost": 92000.0,
      "list": "Finance",
      "name": "Emergency generator, 150 kW",
      "place": null,
      "serial": null,
      "status": "Proposed"
     },
     {
      "tag": "GEN-1",
      "cost": 88000.0,
      "list": "Maintenance",
      "name": "Emergency generator, 150 kW",
      "place": "Founders High (demo)",
      "serial": null,
      "status": "In service"
     }
    ],
    "thing": "9e876ef9-cfff-452c-8bab-199391186b89"
   },
   {
    "lists": [
     {
      "tag": "FA-DEMO-0005",
      "cost": 18500.0,
      "list": "Finance",
      "name": "Walk-in freezer (demo)",
      "place": "Riverbend Elementary (demo)",
      "serial": "WF-2291",
      "status": "Active"
     }
    ],
    "thing": "84b29509-040c-4360-ab61-4a665ed08b40"
   },
   {
    "lists": [
     {
      "tag": "FA-DEMO-0006",
      "cost": 42000.0,
      "list": "Finance",
      "name": "Core switch, spare (demo)",
      "place": null,
      "serial": "CX84-96607",
      "status": "Active"
     }
    ],
    "thing": "4d00581d-f7be-4263-83d4-303fd3ef94a6"
   }
  ],
  "total": 7,
  "allowed": true,
  "in_finance": 7,
  "in_technology": 2658,
  "in_maintenance": 12
 },
 "old_checks": {
  "days": 90,
  "done": [
   {
    "id": "PMT-DEMO-OLD4",
    "age": 305,
    "why": "The check was lost in the mail (demo)",
    "kind": "Vendor",
    "payee": "Lone Star School Supply (demo)",
    "state": "Voided",
    "steps": [],
    "amount": 640.0,
    "number": 910404,
    "written_on": "2026-02-21",
    "reissued_in": null
   }
  ],
  "open": [
   {
    "id": "PMT-DEMO-OLD1",
    "age": 398,
    "why": null,
    "kind": "Vendor",
    "payee": "Lone Star School Supply (demo)",
    "state": "Being followed up",
    "steps": [
     {
      "by": "Demo AP Clerk",
      "on": "2026-10-24",
      "note": "Left a message at the front desk (demo)",
      "step": "Called"
     },
     {
      "by": "Demo AP Clerk",
      "on": "2026-11-08",
      "note": "To the address on the W-9 (demo)",
      "step": "Letter sent"
     }
    ],
    "amount": 412.6,
    "number": 910401,
    "written_on": "2025-11-20",
    "reissued_in": null
   },
   {
    "id": "PMT-DEMO-OLD2",
    "age": 221,
    "why": null,
    "kind": "Vendor",
    "payee": "Coastal HVAC Supply (demo)",
    "state": "Being followed up",
    "steps": [
     {
      "by": "Demo AP Clerk",
      "on": "2026-12-11",
      "note": "Their bookkeeper is looking for it (demo)",
      "step": "Called"
     }
    ],
    "amount": 1180.0,
    "number": 910402,
    "written_on": "2026-05-16",
    "reissued_in": null
   },
   {
    "id": "PC-DEMO-OLD",
    "age": 150,
    "why": null,
    "kind": "Payroll",
    "payee": "Iris Fontaine (synthetic)",
    "state": "Nothing done yet",
    "steps": [],
    "amount": 291.17,
    "number": 910501,
    "written_on": "2026-07-26",
    "reissued_in": null
   },
   {
    "id": "PMT-DEMO-OLD3",
    "age": 137,
    "why": null,
    "kind": "Vendor",
    "payee": "Brightline Electrical (demo)",
    "state": "Nothing done yet",
    "steps": [],
    "amount": 96.25,
    "number": 910403,
    "written_on": "2026-08-08",
    "reissued_in": null
   }
  ],
  "sees": {
   "vendor": true,
   "payroll": true
  },
  "allowed": true,
  "can_days": true,
  "can_vendor": true,
  "open_total": 1980.02,
  "can_payroll": true,
  "statements_through": "2026-12-23"
 },
 "unclaimed_property_draft": {
  "note": "UNVERIFIED — LEGAL REVIEW REQUIRED. A draft for counsel and the Business Office, not a report to the State. Counsel confirms the periods, whether small amounts stay with the district, the letters to owners and the due date, all in the Texas Property Code.",
  "rows": [],
  "as_of": "2026-12-23",
  "allowed": true,
  "can_set": true,
  "vendor_months": null,
  "payroll_months": null
 },
 "district_copies_overview": {
  "days": 7,
  "copies": [
   {
    "id": "1bbd2184-5a8e-48f7-a48a-dd2dbda80e4c",
    "note": null,
    "rows": 459,
    "bytes": null,
    "error": null,
    "state": "Waiting",
    "reason": "The yearly check that the district could move its records if it had to (demo).",
    "sha256": null,
    "status": "Waiting",
    "contents": [
     {
      "rows": 248,
      "table": "attendance",
      "left_out": [],
      "students": true
     },
     {
      "rows": 14,
      "table": "journal_entries",
      "left_out": [],
      "students": false
     },
     {
      "rows": 95,
      "table": "people",
      "left_out": [],
      "students": false
     },
     {
      "rows": 70,
      "table": "students",
      "left_out": [],
      "students": true
     },
     {
      "rows": 32,
      "table": "work_orders",
      "left_out": [],
      "students": false
     }
    ],
    "going_to": "The district's own server, encrypted (demo)",
    "receiver": "Demo Technology Chief",
    "can_decide": true,
    "decided_at": null,
    "decided_by": null,
    "expires_at": null,
    "can_download": false,
    "can_withdraw": false,
    "requested_at": "2026-12-22T06:14:18.433597+00:00",
    "requested_by": "Demo System Architect",
    "downloaded_at": null
   }
  ],
  "allowed": true,
  "can_ask": false,
  "has_key": false,
  "receivers": [
   {
    "id": "d0000000-0000-0000-0000-000000000019",
    "name": "Demo Technology Chief",
    "title": "Chief Technology Officer"
   },
   {
    "id": "d0000000-0000-0000-0000-000000000014",
    "name": "Demo IT Director",
    "title": "Director of Technology"
   }
  ],
  "never_in_it": "Passwords, sign-in secrets and device enrolments, saved keys, the backup keys themselves, and uploaded files (documents and photos). Fields sealed with the district's encryption key stay sealed."
 },
 "reporting_copy_overview": {
  "on": false,
  "least": 10,
  "views": [
   {
    "name": "attendance_by_month",
    "what": "Attendance marks each month at each campus: present, absent, tardy. A month is blank when few students stand behind any one of them.",
    "columns": [
     "campus",
     "month",
     "kind",
     "marks",
     "hidden"
    ]
   },
   {
    "name": "capital_projects",
    "what": "Each capital project by number, with its phase, dates, budget and spending.",
    "columns": [
     "project",
     "phase",
     "campus",
     "starts",
     "substantial_completion",
     "budget",
     "spent"
    ]
   },
   {
    "name": "purchase_orders_by_month",
    "what": "Purchase orders issued each month by department and state, with their total.",
    "columns": [
     "month",
     "department",
     "status",
     "purchase_orders",
     "amount"
    ]
   },
   {
    "name": "rentals_by_month",
    "what": "Facility reservations each month at each campus, by state.",
    "columns": [
     "campus",
     "month",
     "status",
     "reservations"
    ]
   },
   {
    "name": "spending_by_month",
    "what": "Posted spending each month by fund, function and object. Pay and benefits are one line for the whole district.",
    "columns": [
     "month",
     "fund",
     "function",
     "object",
     "spent"
    ]
   },
   {
    "name": "staff_by_department",
    "what": "People working in each department today. Small departments are blank.",
    "columns": [
     "department",
     "staff",
     "hidden"
    ]
   },
   {
    "name": "students_by_campus",
    "what": "Students enrolled today at each campus and grade. Small groups are blank, and enough of the others that a small one can't be worked out.",
    "columns": [
     "campus",
     "grade",
     "students",
     "hidden"
    ]
   },
   {
    "name": "technology_tickets_by_month",
    "what": "Technology tickets each month at each campus, by kind and priority, with the hours to resolve.",
    "columns": [
     "campus",
     "month",
     "category",
     "priority",
     "tickets",
     "resolved",
     "average_hours_to_resolve"
    ]
   },
   {
    "name": "utilities_by_month",
    "what": "Utility bills by the month they end: how many, how much was used and what it cost.",
    "columns": [
     "month",
     "commodity",
     "bills",
     "usage",
     "amount"
    ]
   },
   {
    "name": "work_orders_by_month",
    "what": "Work orders opened each month at each campus, by priority and state, with the average days to finish.",
    "columns": [
     "campus",
     "month",
     "priority",
     "status",
     "work_orders",
     "average_days_to_finish"
    ]
   }
  ],
  "allowed": true,
  "may_read": true,
  "may_change": false
 },
 "log_list_download": {
  "allowed": true
 },
 "propose_depreciation": {
  "allowed": true,
  "id": "DEP-1",
  "entry": "JE-15",
  "total": 14713.1,
  "period_closed": null
 }
};
