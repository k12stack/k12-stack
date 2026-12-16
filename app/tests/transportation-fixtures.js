// Recorded by scripts/transportation-fixtures.mjs from the demo district. Do not edit by hand.
export const TRANSPORTATION = {
 "tr_overview": {
  "runs": 8,
  "stops": 9,
  "riders": 70,
  "routes": 4,
  "sample": true,
  "allowed": true,
  "drivers": 3,
  "assigned": 51,
  "vehicles": 5,
  "can_fleet": true,
  "can_route": true,
  "runs_over": 2,
  "to_review": 1,
  "to_confirm": 29,
  "unassigned": 19,
  "can_confirm": true,
  "can_drivers": true,
  "not_assessed": 16,
  "vehicles_out": 1,
  "capacity_rule": {
   "asks": "A school bus is not driven with its door open or with more passengers than the manufacturer designed it for. The driver does not let a passenger stand, or sit on the floor or anywhere that is not a seat.",
   "cite": "545.426",
   "label": "Door, capacity and seats",
   "confirm": null,
   "citation": "Tex. Transp. Code 545.2535 and 545.426"
  },
  "routes_to_cover": 1,
  "belts_unrecorded": 1,
  "routes_no_driver": 1,
  "drivers_not_ready": 0,
  "routes_no_vehicle": 0,
  "inspections_failed_today": 0
 },
 "tr_riders": {
  "riders": [
   {
    "id": "226547a4-3aa2-4073-a80e-78bee2a0adee",
    "name": "Reid Reyes",
    "grade": "6",
    "campus": "3e22d292-d863-4d8e-bede-7370fd9be136",
    "review": "Student Records moved this rider to another campus. The old runs ended. Assign a run for the new campus.",
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "9d2c6533-c0ec-44b7-bf39-1f8ad0715150",
    "name": "Abel Meyer",
    "grade": "3",
    "campus": "e0f45087-6ff7-4915-ae84-98d89b0c02e9",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "0ae98df1-1236-45b6-9b47-628b91d7eb1a",
     "assignment": "35fff7c9-79cb-4778-8bcb-46486d6f26cc"
    },
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": {
     "asks": null,
     "cite": null,
     "note": "Seat available on the run (sample data)",
     "basis": "Local decision of the district (sample data)",
     "state": "Confirmed",
     "category": "District choice",
     "citation": null,
     "distance": 1.3,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T19:54:46.156909+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "f6d11c4a-a56c-493b-88a7-6241d62e90ea",
     "assignment": "2df77138-e6e8-416e-a023-ab42d091e75e"
    }
   },
   {
    "id": "44034f4a-af6a-49fc-8d77-4a235fb2379e",
    "name": "Amara Santos",
    "grade": "K",
    "campus": "e0f45087-6ff7-4915-ae84-98d89b0c02e9",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "caacbc9d-70b1-4dea-a2d2-62b18b94d615",
    "name": "Ana Patel",
    "grade": "12",
    "campus": "5c177c10-26a6-4a20-857d-1dcc6fc37897",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "41fbfc1b-5f3a-4fd7-85ab-1a981d2331ba",
     "assignment": "7a2970e1-3211-48ae-a26e-88b7ec24a559"
    },
    "campus_name": "Founders High (demo)",
    "eligibility": {
     "asks": "A regular eligible student lives two or more miles from the campus of regular attendance, measured along the shortest route that may be traveled on public roads, and is not classified as eligible for special education services; or is a homeless child or youth as federal law defines one.",
     "cite": "48.151(b)(1)",
     "note": null,
     "basis": null,
     "state": "Pause and confirm",
     "category": "Two or more miles",
     "citation": "Tex. Educ. Code 48.151",
     "distance": 5,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "da334e31-c32d-47d1-ae3d-9bb4afd11f64",
     "assignment": "41a3c49a-8eb8-41ed-aa34-b55327887906"
    }
   },
   {
    "id": "5fdd6c36-f66e-4ade-8090-a18a5a4439af",
    "name": "Ava Morales",
    "grade": "12",
    "campus": "5c177c10-26a6-4a20-857d-1dcc6fc37897",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "41fbfc1b-5f3a-4fd7-85ab-1a981d2331ba",
     "assignment": "62340e7e-c82b-4de6-a4fb-22d2786d6ca7"
    },
    "campus_name": "Founders High (demo)",
    "eligibility": {
     "asks": "A regular eligible student lives two or more miles from the campus of regular attendance, measured along the shortest route that may be traveled on public roads, and is not classified as eligible for special education services; or is a homeless child or youth as federal law defines one.",
     "cite": "48.151(b)(1)",
     "note": null,
     "basis": "Read off the district map, nearest practical route (sample data)",
     "state": "Confirmed",
     "category": "Two or more miles",
     "citation": "Tex. Educ. Code 48.151",
     "distance": 3.2,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T19:54:46.156909+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "da334e31-c32d-47d1-ae3d-9bb4afd11f64",
     "assignment": "f68d9ce5-2d5f-4678-8668-f84d5d2240b5"
    }
   },
   {
    "id": "9d4fe3e8-ce8d-435f-8058-8ef4231fd6ec",
    "name": "Ben Lopez",
    "grade": "10",
    "campus": "5c177c10-26a6-4a20-857d-1dcc6fc37897",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "41fbfc1b-5f3a-4fd7-85ab-1a981d2331ba",
     "assignment": "a183c3fc-82e7-4fb1-861a-8c4a3cfaf9d6"
    },
    "campus_name": "Founders High (demo)",
    "eligibility": {
     "asks": "A regular eligible student lives two or more miles from the campus of regular attendance, measured along the shortest route that may be traveled on public roads, and is not classified as eligible for special education services; or is a homeless child or youth as federal law defines one.",
     "cite": "48.151(b)(1)",
     "note": null,
     "basis": "Read off the district map, nearest practical route (sample data)",
     "state": "Confirmed",
     "category": "Two or more miles",
     "citation": "Tex. Educ. Code 48.151",
     "distance": 2.2,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T19:54:46.156909+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "da334e31-c32d-47d1-ae3d-9bb4afd11f64",
     "assignment": "aaf49cbf-65b9-4b17-827e-9f461105ef25"
    }
   },
   {
    "id": "03fa36ae-fd9b-4fb4-97f3-d5446b02623e",
    "name": "Caleb Reyes",
    "grade": "10",
    "campus": "5c177c10-26a6-4a20-857d-1dcc6fc37897",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "41fbfc1b-5f3a-4fd7-85ab-1a981d2331ba",
     "assignment": "aed58fab-87fa-4525-a887-f3590a93f0db"
    },
    "campus_name": "Founders High (demo)",
    "eligibility": {
     "asks": "A regular eligible student lives two or more miles from the campus of regular attendance, measured along the shortest route that may be traveled on public roads, and is not classified as eligible for special education services; or is a homeless child or youth as federal law defines one.",
     "cite": "48.151(b)(1)",
     "note": null,
     "basis": null,
     "state": "Pause and confirm",
     "category": "Two or more miles",
     "citation": "Tex. Educ. Code 48.151",
     "distance": 2.7,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "da334e31-c32d-47d1-ae3d-9bb4afd11f64",
     "assignment": "4426b97a-a697-407a-8e40-28293e79ca9d"
    }
   },
   {
    "id": "f3e44e64-012e-4723-82bd-19640a887dde",
    "name": "Clara Nguyen",
    "grade": "10",
    "campus": "5c177c10-26a6-4a20-857d-1dcc6fc37897",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "41fbfc1b-5f3a-4fd7-85ab-1a981d2331ba",
     "assignment": "3d2395e0-9981-4e7f-9192-8017a022edca"
    },
    "campus_name": "Founders High (demo)",
    "eligibility": {
     "asks": "A district may receive up to 10 percent more of its regular allotment for carrying children who live within two miles of their campus and would face hazardous traffic conditions or a high risk of violence if they walked.",
     "cite": "48.151(d)",
     "note": "Crossing at Sample Depot Street (sample data)",
     "basis": null,
     "state": "Pause and confirm",
     "category": "Hazardous area",
     "citation": "Tex. Educ. Code 48.151",
     "distance": 1.3,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "da334e31-c32d-47d1-ae3d-9bb4afd11f64",
     "assignment": "5a2fd864-3518-4df8-b7ea-61f34d640af4"
    }
   },
   {
    "id": "bdf4d7f7-177c-47fd-955a-a3a2176c2529",
    "name": "Cole Brooks",
    "grade": "K",
    "campus": "e0f45087-6ff7-4915-ae84-98d89b0c02e9",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "0ae98df1-1236-45b6-9b47-628b91d7eb1a",
     "assignment": "1f53daa1-6020-4225-bc06-fdb4bcce87cb"
    },
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": {
     "asks": "A regular eligible student lives two or more miles from the campus of regular attendance, measured along the shortest route that may be traveled on public roads, and is not classified as eligible for special education services; or is a homeless child or youth as federal law defines one.",
     "cite": "48.151(b)(1)",
     "note": null,
     "basis": null,
     "state": "Pause and confirm",
     "category": "Two or more miles",
     "citation": "Tex. Educ. Code 48.151",
     "distance": 3.1,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "f6d11c4a-a56c-493b-88a7-6241d62e90ea",
     "assignment": "7656eb57-b62c-435a-9169-a250c943c5f0"
    }
   },
   {
    "id": "ffbd36d2-421a-4381-b560-32ddf21f4834",
    "name": "Daisy Ibarra",
    "grade": "7",
    "campus": "3e22d292-d863-4d8e-bede-7370fd9be136",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "d21dc95f-7fc9-4c6e-ab93-1dfcbd821bbb",
     "assignment": "65e33da2-9864-42af-b347-0227515954b0"
    },
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": {
     "asks": null,
     "cite": null,
     "note": "Seat available on the run (sample data)",
     "basis": "Local decision of the district (sample data)",
     "state": "Confirmed",
     "category": "District choice",
     "citation": null,
     "distance": 1.3,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T19:54:46.156909+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "ab00e601-f67c-4b12-8f5b-b20e855f569c",
     "assignment": "4fdeb63d-2f7d-474d-a8d4-482ec659b103"
    }
   },
   {
    "id": "5cf28343-9556-44f7-be94-27b943ce639f",
    "name": "Dean Kim",
    "grade": "3",
    "campus": "e0f45087-6ff7-4915-ae84-98d89b0c02e9",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "0ae98df1-1236-45b6-9b47-628b91d7eb1a",
     "assignment": "f7c40a7b-2322-40d5-ba6b-0a0295121a21"
    },
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": {
     "asks": "A district may receive up to 10 percent more of its regular allotment for carrying children who live within two miles of their campus and would face hazardous traffic conditions or a high risk of violence if they walked.",
     "cite": "48.151(d)",
     "note": "Crossing at Sample Depot Street (sample data)",
     "basis": null,
     "state": "Pause and confirm",
     "category": "Hazardous area",
     "citation": "Tex. Educ. Code 48.151",
     "distance": 1.2,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "f6d11c4a-a56c-493b-88a7-6241d62e90ea",
     "assignment": "c72f180a-abe2-4711-be73-b6c6e398f69b"
    }
   },
   {
    "id": "f23f0c6c-f48a-4b35-9e79-221e2b157815",
    "name": "Elena Harper",
    "grade": "12",
    "campus": "5c177c10-26a6-4a20-857d-1dcc6fc37897",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "41fbfc1b-5f3a-4fd7-85ab-1a981d2331ba",
     "assignment": "d61f8973-f48b-4d57-9443-348de42ebce4"
    },
    "campus_name": "Founders High (demo)",
    "eligibility": {
     "asks": "A regular eligible student lives two or more miles from the campus of regular attendance, measured along the shortest route that may be traveled on public roads, and is not classified as eligible for special education services; or is a homeless child or youth as federal law defines one.",
     "cite": "48.151(b)(1)",
     "note": null,
     "basis": "Read off the district map, nearest practical route (sample data)",
     "state": "Confirmed",
     "category": "Two or more miles",
     "citation": "Tex. Educ. Code 48.151",
     "distance": 4.2,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T19:54:46.156909+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "da334e31-c32d-47d1-ae3d-9bb4afd11f64",
     "assignment": "bb4b7b51-0576-4287-879e-c77d150c2c15"
    }
   },
   {
    "id": "c74b403b-fdce-4d8e-b49c-31bf2790298c",
    "name": "Elena Tran",
    "grade": "10",
    "campus": "5c177c10-26a6-4a20-857d-1dcc6fc37897",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Founders High (demo)",
    "eligibility": {
     "asks": null,
     "cite": null,
     "note": null,
     "basis": "Under two miles and no hazardous area on the way (sample data)",
     "state": "Confirmed",
     "category": "Not eligible",
     "citation": null,
     "distance": 0.8,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-21T19:54:46.156909+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "79fb8d31-0de1-4f6a-ba71-d73885cf6a80",
    "name": "Eli Rivera",
    "grade": "K",
    "campus": "e0f45087-6ff7-4915-ae84-98d89b0c02e9",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "7ce5649f-5b62-4b27-9ecf-b4ddcfaf7a16",
    "name": "Esme Harper",
    "grade": "K",
    "campus": "e0f45087-6ff7-4915-ae84-98d89b0c02e9",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "0ae98df1-1236-45b6-9b47-628b91d7eb1a",
     "assignment": "257ed1ac-3d18-4182-a004-8aa4f8abb400"
    },
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": {
     "asks": null,
     "cite": null,
     "note": "Seat available on the run (sample data)",
     "basis": "Local decision of the district (sample data)",
     "state": "Confirmed",
     "category": "District choice",
     "citation": null,
     "distance": 1.1,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T19:54:46.156909+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "f6d11c4a-a56c-493b-88a7-6241d62e90ea",
     "assignment": "a62e510d-645e-45c5-94de-e41b9f7b77b5"
    }
   },
   {
    "id": "595fc01e-9756-48e3-8e31-78dd7decaab9",
    "name": "Ezra Flores",
    "grade": "6",
    "campus": "3e22d292-d863-4d8e-bede-7370fd9be136",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "d21dc95f-7fc9-4c6e-ab93-1dfcbd821bbb",
     "assignment": "3b46712f-e5da-4f65-9a9f-075c20914b6d"
    },
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": {
     "asks": "A regular eligible student lives two or more miles from the campus of regular attendance, measured along the shortest route that may be traveled on public roads, and is not classified as eligible for special education services; or is a homeless child or youth as federal law defines one.",
     "cite": "48.151(b)(1)",
     "note": null,
     "basis": "Read off the district map, nearest practical route (sample data)",
     "state": "Confirmed",
     "category": "Two or more miles",
     "citation": "Tex. Educ. Code 48.151",
     "distance": 4.2,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T19:54:46.156909+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "ab00e601-f67c-4b12-8f5b-b20e855f569c",
     "assignment": "f05ebf07-dba7-4c71-aa25-4a69b8273cdf"
    }
   },
   {
    "id": "f92dc27c-fdf2-422c-ad7b-a63ec49854a8",
    "name": "Finn Brooks",
    "grade": "12",
    "campus": "5c177c10-26a6-4a20-857d-1dcc6fc37897",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "41fbfc1b-5f3a-4fd7-85ab-1a981d2331ba",
     "assignment": "e3b04a51-e46e-4dbf-94e2-2979afe753b4"
    },
    "campus_name": "Founders High (demo)",
    "eligibility": {
     "asks": "A regular eligible student lives two or more miles from the campus of regular attendance, measured along the shortest route that may be traveled on public roads, and is not classified as eligible for special education services; or is a homeless child or youth as federal law defines one.",
     "cite": "48.151(b)(1)",
     "note": null,
     "basis": null,
     "state": "Pause and confirm",
     "category": "Two or more miles",
     "citation": "Tex. Educ. Code 48.151",
     "distance": 3.1,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "da334e31-c32d-47d1-ae3d-9bb4afd11f64",
     "assignment": "76a2f682-8ef5-4e16-93be-bdfc9f57c45e"
    }
   },
   {
    "id": "69bedede-b1d9-4328-b82f-518ce8f99b62",
    "name": "Grant Reyes",
    "grade": "7",
    "campus": "3e22d292-d863-4d8e-bede-7370fd9be136",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": {
     "asks": null,
     "cite": null,
     "note": null,
     "basis": "Under two miles and no hazardous area on the way (sample data)",
     "state": "Confirmed",
     "category": "Not eligible",
     "citation": null,
     "distance": 0.8,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-21T19:54:46.156909+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "fdc2884a-cd86-4786-85a5-9d25b9c6d452",
    "name": "Hazel Greene",
    "grade": "6",
    "campus": "3e22d292-d863-4d8e-bede-7370fd9be136",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "d21dc95f-7fc9-4c6e-ab93-1dfcbd821bbb",
     "assignment": "3a783b49-1bac-4c70-a6d2-5657b05c5a66"
    },
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": {
     "asks": "A district may receive up to 10 percent more of its regular allotment for carrying children who live within two miles of their campus and would face hazardous traffic conditions or a high risk of violence if they walked.",
     "cite": "48.151(d)",
     "note": "Crossing at Sample Depot Street (sample data)",
     "basis": null,
     "state": "Pause and confirm",
     "category": "Hazardous area",
     "citation": "Tex. Educ. Code 48.151",
     "distance": 1.4,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "ab00e601-f67c-4b12-8f5b-b20e855f569c",
     "assignment": "8917b479-ce43-474e-af48-cfd8e447caa1"
    }
   },
   {
    "id": "0873b3bb-3987-49da-9a24-22e41a9ee176",
    "name": "Hugo Wright",
    "grade": "3",
    "campus": "e0f45087-6ff7-4915-ae84-98d89b0c02e9",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "bfcc0e9a-48be-42cb-99a0-8c47f7c18d9c",
    "name": "Idris Singh",
    "grade": "7",
    "campus": "3e22d292-d863-4d8e-bede-7370fd9be136",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "326c1a30-2266-43a7-a520-9ca519e7855e",
    "name": "Iris Alvarez",
    "grade": "6",
    "campus": "3e22d292-d863-4d8e-bede-7370fd9be136",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "d21dc95f-7fc9-4c6e-ab93-1dfcbd821bbb",
     "assignment": "4505bd69-b745-40b0-8e19-7ab055def38f"
    },
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": {
     "asks": "A regular eligible student lives two or more miles from the campus of regular attendance, measured along the shortest route that may be traveled on public roads, and is not classified as eligible for special education services; or is a homeless child or youth as federal law defines one.",
     "cite": "48.151(b)(1)",
     "note": null,
     "basis": null,
     "state": "Pause and confirm",
     "category": "Two or more miles",
     "citation": "Tex. Educ. Code 48.151",
     "distance": 2.7,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "ab00e601-f67c-4b12-8f5b-b20e855f569c",
     "assignment": "cec1576c-8e0f-4d82-9ddc-200ab34fec99"
    }
   },
   {
    "id": "8a0d4cd6-27d1-4137-b34d-88ebf87edb55",
    "name": "Ivy Mensah",
    "grade": "12",
    "campus": "5c177c10-26a6-4a20-857d-1dcc6fc37897",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "41fbfc1b-5f3a-4fd7-85ab-1a981d2331ba",
     "assignment": "c2830b5e-cd0a-4b3a-80c4-0430532a423c"
    },
    "campus_name": "Founders High (demo)",
    "eligibility": {
     "asks": null,
     "cite": null,
     "note": "Seat available on the run (sample data)",
     "basis": "Local decision of the district (sample data)",
     "state": "Confirmed",
     "category": "District choice",
     "citation": null,
     "distance": 1.3,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T19:54:46.156909+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "da334e31-c32d-47d1-ae3d-9bb4afd11f64",
     "assignment": "e6dd96cb-87df-4f16-8c1e-b48a7ed56aab"
    }
   },
   {
    "id": "e333a5a9-d0f2-4776-9a07-46db42348d3d",
    "name": "Jay Chen",
    "grade": "7",
    "campus": "3e22d292-d863-4d8e-bede-7370fd9be136",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "d21dc95f-7fc9-4c6e-ab93-1dfcbd821bbb",
     "assignment": "51bb63dc-61b4-499c-a634-e9e84de5c616"
    },
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": {
     "asks": "A regular eligible student lives two or more miles from the campus of regular attendance, measured along the shortest route that may be traveled on public roads, and is not classified as eligible for special education services; or is a homeless child or youth as federal law defines one.",
     "cite": "48.151(b)(1)",
     "note": null,
     "basis": null,
     "state": "Pause and confirm",
     "category": "Two or more miles",
     "citation": "Tex. Educ. Code 48.151",
     "distance": 3.6,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "ab00e601-f67c-4b12-8f5b-b20e855f569c",
     "assignment": "43636d67-38a2-40fc-a7b5-d7160d79be8a"
    }
   },
   {
    "id": "c498f399-555c-4eee-9c2b-9f5a91aa28d3",
    "name": "Jonah Lindqvist",
    "grade": "6",
    "campus": "3e22d292-d863-4d8e-bede-7370fd9be136",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "d21dc95f-7fc9-4c6e-ab93-1dfcbd821bbb",
     "assignment": "46f74990-5a27-405d-b237-5922b90012fe"
    },
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": {
     "asks": "A regular eligible student lives two or more miles from the campus of regular attendance, measured along the shortest route that may be traveled on public roads, and is not classified as eligible for special education services; or is a homeless child or youth as federal law defines one.",
     "cite": "48.151(b)(1)",
     "note": null,
     "basis": null,
     "state": "Pause and confirm",
     "category": "Two or more miles",
     "citation": "Tex. Educ. Code 48.151",
     "distance": 3.6,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "ab00e601-f67c-4b12-8f5b-b20e855f569c",
     "assignment": "679350f7-36f4-48c7-a3a1-d2429da59c10"
    }
   },
   {
    "id": "41f82558-23e7-4b9c-ae71-002c161ae1b4",
    "name": "Jude Meyer",
    "grade": "10",
    "campus": "5c177c10-26a6-4a20-857d-1dcc6fc37897",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "41fbfc1b-5f3a-4fd7-85ab-1a981d2331ba",
     "assignment": "b2991c04-0860-4ab7-88e5-2809872f83a9"
    },
    "campus_name": "Founders High (demo)",
    "eligibility": {
     "asks": "A regular eligible student lives two or more miles from the campus of regular attendance, measured along the shortest route that may be traveled on public roads, and is not classified as eligible for special education services; or is a homeless child or youth as federal law defines one.",
     "cite": "48.151(b)(1)",
     "note": null,
     "basis": null,
     "state": "Pause and confirm",
     "category": "Two or more miles",
     "citation": "Tex. Educ. Code 48.151",
     "distance": 3.1,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "da334e31-c32d-47d1-ae3d-9bb4afd11f64",
     "assignment": "3eae43e6-93fa-4ea8-be99-eb61038569ed"
    }
   },
   {
    "id": "eb6b0e9b-5f6d-42c2-a610-744ca7dd44a9",
    "name": "June Okoye",
    "grade": "K",
    "campus": "e0f45087-6ff7-4915-ae84-98d89b0c02e9",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "0ae98df1-1236-45b6-9b47-628b91d7eb1a",
     "assignment": "670a61ee-0b32-4432-b8c2-b924db37e6ec"
    },
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": {
     "asks": "A district may receive up to 10 percent more of its regular allotment for carrying children who live within two miles of their campus and would face hazardous traffic conditions or a high risk of violence if they walked.",
     "cite": "48.151(d)",
     "note": "Crossing at Sample Depot Street (sample data)",
     "basis": null,
     "state": "Pause and confirm",
     "category": "Hazardous area",
     "citation": "Tex. Educ. Code 48.151",
     "distance": 1.2,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "f6d11c4a-a56c-493b-88a7-6241d62e90ea",
     "assignment": "fef8739b-469b-429e-bde4-41cf33901a4c"
    }
   },
   {
    "id": "8fa05251-d3ca-4c4f-8376-7e52d906e75a",
    "name": "Kira Nguyen",
    "grade": "3",
    "campus": "e0f45087-6ff7-4915-ae84-98d89b0c02e9",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "0ae98df1-1236-45b6-9b47-628b91d7eb1a",
     "assignment": "d18aef4a-8186-421d-8e78-0402fd93c26e"
    },
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": {
     "asks": "A regular eligible student lives two or more miles from the campus of regular attendance, measured along the shortest route that may be traveled on public roads, and is not classified as eligible for special education services; or is a homeless child or youth as federal law defines one.",
     "cite": "48.151(b)(1)",
     "note": null,
     "basis": "Read off the district map, nearest practical route (sample data)",
     "state": "Confirmed",
     "category": "Two or more miles",
     "citation": "Tex. Educ. Code 48.151",
     "distance": 3.2,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T19:54:46.156909+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "f6d11c4a-a56c-493b-88a7-6241d62e90ea",
     "assignment": "b2f37971-7280-49a0-902c-b006cf428a31"
    }
   },
   {
    "id": "54361117-963f-4777-8253-099f5373a38f",
    "name": "Kofi Novak",
    "grade": "7",
    "campus": "3e22d292-d863-4d8e-bede-7370fd9be136",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "d21dc95f-7fc9-4c6e-ab93-1dfcbd821bbb",
     "assignment": "f9e3f9af-f4b2-4bc7-963a-716391c74687"
    },
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": {
     "asks": null,
     "cite": null,
     "note": "Seat available on the run (sample data)",
     "basis": "Local decision of the district (sample data)",
     "state": "Confirmed",
     "category": "District choice",
     "citation": null,
     "distance": 1.5,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T19:54:46.156909+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "ab00e601-f67c-4b12-8f5b-b20e855f569c",
     "assignment": "3bd6d53c-033c-4836-9f46-fe39c8f180c3"
    }
   },
   {
    "id": "20427c0e-0b9a-4ca6-b5ab-46c547994cc3",
    "name": "Lena Ibarra",
    "grade": "3",
    "campus": "e0f45087-6ff7-4915-ae84-98d89b0c02e9",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "0ae98df1-1236-45b6-9b47-628b91d7eb1a",
     "assignment": "0ca420d0-543d-42e7-a7a5-8e7f23e51f61"
    },
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": {
     "asks": "A regular eligible student lives two or more miles from the campus of regular attendance, measured along the shortest route that may be traveled on public roads, and is not classified as eligible for special education services; or is a homeless child or youth as federal law defines one.",
     "cite": "48.151(b)(1)",
     "note": null,
     "basis": "Read off the district map, nearest practical route (sample data)",
     "state": "Confirmed",
     "category": "Two or more miles",
     "citation": "Tex. Educ. Code 48.151",
     "distance": 4.2,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T19:54:46.156909+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "f6d11c4a-a56c-493b-88a7-6241d62e90ea",
     "assignment": "df2d8956-7f82-44c9-8a73-f6ac27fef626"
    }
   },
   {
    "id": "9a8098c1-d9e5-4417-91ea-3e96f21e5033",
    "name": "Leo Hughes",
    "grade": "6",
    "campus": "3e22d292-d863-4d8e-bede-7370fd9be136",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "d21dc95f-7fc9-4c6e-ab93-1dfcbd821bbb",
     "assignment": "18f55b7f-227f-4fc7-a107-d5ca5d4b53e4"
    },
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": {
     "asks": "A regular eligible student lives two or more miles from the campus of regular attendance, measured along the shortest route that may be traveled on public roads, and is not classified as eligible for special education services; or is a homeless child or youth as federal law defines one.",
     "cite": "48.151(b)(1)",
     "note": null,
     "basis": "Read off the district map, nearest practical route (sample data)",
     "state": "Confirmed",
     "category": "Two or more miles",
     "citation": "Tex. Educ. Code 48.151",
     "distance": 2.2,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T19:54:46.156909+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "ab00e601-f67c-4b12-8f5b-b20e855f569c",
     "assignment": "d074b38f-3363-4aa5-898e-c8da31fa82a8"
    }
   },
   {
    "id": "ed6911d7-1193-4a79-98de-de0b677d3468",
    "name": "Liam Wright",
    "grade": "12",
    "campus": "5c177c10-26a6-4a20-857d-1dcc6fc37897",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Founders High (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "f537206c-02f2-4ee7-a9d3-c0bc4ecf5b82",
    "name": "Lucy Schmidt",
    "grade": "10",
    "campus": "5c177c10-26a6-4a20-857d-1dcc6fc37897",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "41fbfc1b-5f3a-4fd7-85ab-1a981d2331ba",
     "assignment": "a26f477d-2546-4f2d-9a80-ad957339002f"
    },
    "campus_name": "Founders High (demo)",
    "eligibility": {
     "asks": "A district may receive up to 10 percent more of its regular allotment for carrying children who live within two miles of their campus and would face hazardous traffic conditions or a high risk of violence if they walked.",
     "cite": "48.151(d)",
     "note": "Crossing at Sample Depot Street (sample data)",
     "basis": null,
     "state": "Pause and confirm",
     "category": "Hazardous area",
     "citation": "Tex. Educ. Code 48.151",
     "distance": 1.5,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "da334e31-c32d-47d1-ae3d-9bb4afd11f64",
     "assignment": "4d70690e-8b72-448d-9146-7a9bcbc501ff"
    }
   },
   {
    "id": "50c0f02e-4356-43ee-9624-a5d0977e97aa",
    "name": "Luke Walsh",
    "grade": "12",
    "campus": "5c177c10-26a6-4a20-857d-1dcc6fc37897",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Founders High (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "f88386ae-ac50-4e29-86f0-be49f0c6a0d1",
    "name": "Mateo Singh",
    "grade": "6",
    "campus": "3e22d292-d863-4d8e-bede-7370fd9be136",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "64a786df-6b05-4851-8b1c-718275c011f9",
    "name": "Maya Santos",
    "grade": "12",
    "campus": "5c177c10-26a6-4a20-857d-1dcc6fc37897",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "41fbfc1b-5f3a-4fd7-85ab-1a981d2331ba",
     "assignment": "fac03462-223b-4991-8d28-b415fa0444a3"
    },
    "campus_name": "Founders High (demo)",
    "eligibility": {
     "asks": null,
     "cite": null,
     "note": "Seat available on the run (sample data)",
     "basis": "Local decision of the district (sample data)",
     "state": "Confirmed",
     "category": "District choice",
     "citation": null,
     "distance": 0.9,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T19:54:46.156909+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "da334e31-c32d-47d1-ae3d-9bb4afd11f64",
     "assignment": "c4cc81e4-0858-4a5a-9a9e-1a4c0f785c07"
    }
   },
   {
    "id": "3a2f2398-bc6e-4e9c-863a-235662b72742",
    "name": "Mia Rivera",
    "grade": "3",
    "campus": "e0f45087-6ff7-4915-ae84-98d89b0c02e9",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "dfd1b50b-9b59-4378-8f52-dbfdaf0d4ea6",
    "name": "Miles Haddad",
    "grade": "6",
    "campus": "3e22d292-d863-4d8e-bede-7370fd9be136",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "d21dc95f-7fc9-4c6e-ab93-1dfcbd821bbb",
     "assignment": "889f969f-96ff-483d-95e7-75264ce06476"
    },
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": {
     "asks": "A regular eligible student lives two or more miles from the campus of regular attendance, measured along the shortest route that may be traveled on public roads, and is not classified as eligible for special education services; or is a homeless child or youth as federal law defines one.",
     "cite": "48.151(b)(1)",
     "note": null,
     "basis": null,
     "state": "Pause and confirm",
     "category": "Two or more miles",
     "citation": "Tex. Educ. Code 48.151",
     "distance": 5,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "ab00e601-f67c-4b12-8f5b-b20e855f569c",
     "assignment": "bcfdbc8e-7697-4be2-8e49-501f9d44ed79"
    }
   },
   {
    "id": "3c9d6da6-deed-4024-8880-0877b073c534",
    "name": "Miles Kim",
    "grade": "10",
    "campus": "5c177c10-26a6-4a20-857d-1dcc6fc37897",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "41fbfc1b-5f3a-4fd7-85ab-1a981d2331ba",
     "assignment": "baea7659-268d-4b8d-8c76-d7eaa0f88421"
    },
    "campus_name": "Founders High (demo)",
    "eligibility": {
     "asks": "A regular eligible student lives two or more miles from the campus of regular attendance, measured along the shortest route that may be traveled on public roads, and is not classified as eligible for special education services; or is a homeless child or youth as federal law defines one.",
     "cite": "48.151(b)(1)",
     "note": null,
     "basis": null,
     "state": "Pause and confirm",
     "category": "Two or more miles",
     "citation": "Tex. Educ. Code 48.151",
     "distance": 5,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "da334e31-c32d-47d1-ae3d-9bb4afd11f64",
     "assignment": "a1645aef-0e10-4251-83d4-e119189ff18b"
    }
   },
   {
    "id": "4322b73d-2a28-4c6c-8675-d03b1074fb0f",
    "name": "Mina Khan",
    "grade": "7",
    "campus": "3e22d292-d863-4d8e-bede-7370fd9be136",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "d21dc95f-7fc9-4c6e-ab93-1dfcbd821bbb",
     "assignment": "b86bddab-41ed-43c8-93ef-03755f7e7828"
    },
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": {
     "asks": "A regular eligible student lives two or more miles from the campus of regular attendance, measured along the shortest route that may be traveled on public roads, and is not classified as eligible for special education services; or is a homeless child or youth as federal law defines one.",
     "cite": "48.151(b)(1)",
     "note": null,
     "basis": null,
     "state": "Pause and confirm",
     "category": "Two or more miles",
     "citation": "Tex. Educ. Code 48.151",
     "distance": 3.1,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "ab00e601-f67c-4b12-8f5b-b20e855f569c",
     "assignment": "30194a09-466b-40b1-a45e-5f5f16f16c68"
    }
   },
   {
    "id": "7c9eed1c-8fac-4710-964d-a24074835994",
    "name": "Mina Mensah",
    "grade": "3",
    "campus": "e0f45087-6ff7-4915-ae84-98d89b0c02e9",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "0ae98df1-1236-45b6-9b47-628b91d7eb1a",
     "assignment": "1ba33bae-824e-4a72-924f-f388cbc81c6b"
    },
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": {
     "asks": "A regular eligible student lives two or more miles from the campus of regular attendance, measured along the shortest route that may be traveled on public roads, and is not classified as eligible for special education services; or is a homeless child or youth as federal law defines one.",
     "cite": "48.151(b)(1)",
     "note": null,
     "basis": null,
     "state": "Pause and confirm",
     "category": "Two or more miles",
     "citation": "Tex. Educ. Code 48.151",
     "distance": 5,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "f6d11c4a-a56c-493b-88a7-6241d62e90ea",
     "assignment": "f44fece6-2413-43ac-b127-78c9bfff53ce"
    }
   },
   {
    "id": "05dd692d-a312-4a73-8494-4e42ac6bb979",
    "name": "Naomi Ortega",
    "grade": "K",
    "campus": "e0f45087-6ff7-4915-ae84-98d89b0c02e9",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": {
     "asks": null,
     "cite": null,
     "note": null,
     "basis": "Under two miles and no hazardous area on the way (sample data)",
     "state": "Confirmed",
     "category": "Not eligible",
     "citation": null,
     "distance": 0.8,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-21T19:54:46.156909+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "54223ea2-6c92-4134-b312-8e983650024e",
    "name": "Nico Dawson",
    "grade": "7",
    "campus": "3e22d292-d863-4d8e-bede-7370fd9be136",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "d21dc95f-7fc9-4c6e-ab93-1dfcbd821bbb",
     "assignment": "9e04ee35-8bf8-4edb-91fa-fa9d39dec538"
    },
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": {
     "asks": null,
     "cite": null,
     "note": "Seat available on the run (sample data)",
     "basis": "Local decision of the district (sample data)",
     "state": "Confirmed",
     "category": "District choice",
     "citation": null,
     "distance": 1.1,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T19:54:46.156909+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "ab00e601-f67c-4b12-8f5b-b20e855f569c",
     "assignment": "e1a387ca-2b1b-4bef-944e-a5572b6e6c6a"
    }
   },
   {
    "id": "d912fe19-dab1-4e6b-b929-e464b9893e28",
    "name": "Nina Castillo",
    "grade": "10",
    "campus": "5c177c10-26a6-4a20-857d-1dcc6fc37897",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "41fbfc1b-5f3a-4fd7-85ab-1a981d2331ba",
     "assignment": "8a0fef34-00b1-4fcf-be44-9c1b74015112"
    },
    "campus_name": "Founders High (demo)",
    "eligibility": {
     "asks": "A regular eligible student lives two or more miles from the campus of regular attendance, measured along the shortest route that may be traveled on public roads, and is not classified as eligible for special education services; or is a homeless child or youth as federal law defines one.",
     "cite": "48.151(b)(1)",
     "note": null,
     "basis": "Read off the district map, nearest practical route (sample data)",
     "state": "Confirmed",
     "category": "Two or more miles",
     "citation": "Tex. Educ. Code 48.151",
     "distance": 3.2,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T19:54:46.156909+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "da334e31-c32d-47d1-ae3d-9bb4afd11f64",
     "assignment": "f244c0f1-775b-46d9-87fc-3b53ac11e04d"
    }
   },
   {
    "id": "640c09bb-c97a-4678-a433-8afa775291f6",
    "name": "Noah Bennett",
    "grade": "12",
    "campus": "5c177c10-26a6-4a20-857d-1dcc6fc37897",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "41fbfc1b-5f3a-4fd7-85ab-1a981d2331ba",
     "assignment": "285cde22-dfca-4a66-8713-dd29d49aa014"
    },
    "campus_name": "Founders High (demo)",
    "eligibility": {
     "asks": "A regular eligible student lives two or more miles from the campus of regular attendance, measured along the shortest route that may be traveled on public roads, and is not classified as eligible for special education services; or is a homeless child or youth as federal law defines one.",
     "cite": "48.151(b)(1)",
     "note": null,
     "basis": null,
     "state": "Pause and confirm",
     "category": "Two or more miles",
     "citation": "Tex. Educ. Code 48.151",
     "distance": 2.7,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "da334e31-c32d-47d1-ae3d-9bb4afd11f64",
     "assignment": "affb77bc-7df4-40f5-930b-a41c515e4121"
    }
   },
   {
    "id": "698cdb42-9290-4a80-9735-b4a2a70402c9",
    "name": "Nora Okafor",
    "grade": "6",
    "campus": "3e22d292-d863-4d8e-bede-7370fd9be136",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "d21dc95f-7fc9-4c6e-ab93-1dfcbd821bbb",
     "assignment": "3f2f465d-d37d-4a96-8468-9f2e4ee916b2"
    },
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": {
     "asks": "A regular eligible student lives two or more miles from the campus of regular attendance, measured along the shortest route that may be traveled on public roads, and is not classified as eligible for special education services; or is a homeless child or youth as federal law defines one.",
     "cite": "48.151(b)(1)",
     "note": null,
     "basis": null,
     "state": "Pause and confirm",
     "category": "Two or more miles",
     "citation": "Tex. Educ. Code 48.151",
     "distance": 4.6,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "ab00e601-f67c-4b12-8f5b-b20e855f569c",
     "assignment": "9cfc2a20-147b-454b-8456-3c60ca86e907"
    }
   },
   {
    "id": "450de76f-52d4-4feb-b63e-af95b5f044f3",
    "name": "Omar Novak",
    "grade": "10",
    "campus": "5c177c10-26a6-4a20-857d-1dcc6fc37897",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "41fbfc1b-5f3a-4fd7-85ab-1a981d2331ba",
     "assignment": "54aa3028-1642-4fc3-8c00-ce4210dccf98"
    },
    "campus_name": "Founders High (demo)",
    "eligibility": {
     "asks": null,
     "cite": null,
     "note": "Seat available on the run (sample data)",
     "basis": "Local decision of the district (sample data)",
     "state": "Confirmed",
     "category": "District choice",
     "citation": null,
     "distance": 1.5,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T19:54:46.156909+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "da334e31-c32d-47d1-ae3d-9bb4afd11f64",
     "assignment": "8ace8689-68a0-4796-8a95-b26c1e327c56"
    }
   },
   {
    "id": "b2de4cdc-1149-43e9-b14b-51f36c6de603",
    "name": "Opal Morales",
    "grade": "3",
    "campus": "e0f45087-6ff7-4915-ae84-98d89b0c02e9",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "0ae98df1-1236-45b6-9b47-628b91d7eb1a",
     "assignment": "5ebecc2d-15d9-4108-81b0-348c950aef11"
    },
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": {
     "asks": "A regular eligible student lives two or more miles from the campus of regular attendance, measured along the shortest route that may be traveled on public roads, and is not classified as eligible for special education services; or is a homeless child or youth as federal law defines one.",
     "cite": "48.151(b)(1)",
     "note": null,
     "basis": null,
     "state": "Pause and confirm",
     "category": "Two or more miles",
     "citation": "Tex. Educ. Code 48.151",
     "distance": 3.1,
     "recorded_at": "2026-12-16T19:54:46.156909+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "f6d11c4a-a56c-493b-88a7-6241d62e90ea",
     "assignment": "22f9398c-22e2-4dc0-b3a9-c35a4b10c66d"
    }
   }
  ],
  "sample": true,
  "allowed": true,
  "campuses": [
   {
    "id": "5c177c10-26a6-4a20-857d-1dcc6fc37897",
    "name": "Founders High (demo)"
   },
   {
    "id": "3e22d292-d863-4d8e-bede-7370fd9be136",
    "name": "Lakeview Middle (demo)"
   },
   {
    "id": "e0f45087-6ff7-4915-ae84-98d89b0c02e9",
    "name": "Riverbend Elementary (demo)"
   }
  ],
  "measures": [
   "Measured on a map by a person",
   "Driven and read from the odometer",
   "From a routing engine",
   "Built-in estimate"
  ],
  "share_on": true,
  "can_route": true,
  "can_record": true,
  "can_reveal": true,
  "categories": [
   "Two or more miles",
   "Hazardous area",
   "District choice",
   "Not eligible"
  ],
  "share_note": null,
  "can_confirm": false
 },
 "tr_routes": {
  "stops": [
   {
    "id": "cfef1f75-292e-477f-964d-883d372c3fd2",
    "lat": 31.036,
    "lng": -96.996,
    "name": "Sample Creek Road at Mill",
    "runs": 4,
    "active": true,
    "description": "Gravel pull-off on the east side"
   },
   {
    "id": "1817e36b-1389-47d3-9eef-d3009d9ef47e",
    "lat": 30.959,
    "lng": -97.012,
    "name": "Sample Depot Street at 9th",
    "runs": 2,
    "active": true,
    "description": "Across from the feed store"
   },
   {
    "id": "4d0710e1-eab6-4bc1-9f93-6719970a30c3",
    "lat": 31.024,
    "lng": -97.031,
    "name": "Sample Oak Street at 1st",
    "runs": 4,
    "active": true,
    "description": "Corner by the mailbox cluster"
   },
   {
    "id": "03d011e1-cd05-4b3b-b75b-8ba50ee829f0",
    "lat": 31.021,
    "lng": -97.018,
    "name": "Sample Oak Street at 4th",
    "runs": 2,
    "active": true,
    "description": "In front of the park gate"
   },
   {
    "id": "a1748603-85df-4492-b97d-72587aef068b",
    "lat": 30.967,
    "lng": -97.029,
    "name": "Sample Orchard Way",
    "runs": 4,
    "active": true,
    "description": "Entrance to the apartments"
   },
   {
    "id": "5b85c046-86bd-4a0b-9228-a9eaf4a7098f",
    "lat": 30.972,
    "lng": -96.959,
    "name": "Sample Prairie Lane at County Road 12",
    "runs": 4,
    "active": true,
    "description": "By the green cattle gate"
   },
   {
    "id": "07b1bfde-b324-4e76-8cd5-5855e70883cb",
    "lat": 30.981,
    "lng": -96.973,
    "name": "Sample Prairie Lane at Elm",
    "runs": 4,
    "active": true,
    "description": "Bus shelter"
   },
   {
    "id": "564d0d87-b816-45db-bade-cd660d769f9a",
    "lat": 31.058,
    "lng": -97.044,
    "name": "Sample Quarry Road at Farm Road 7",
    "runs": 4,
    "active": true,
    "description": "Wide shoulder, north side"
   },
   {
    "id": "65623b33-69a9-4f63-9127-c62813afdc70",
    "lat": 31.0476,
    "lng": -96.9814,
    "name": "Sample Ridge Court",
    "runs": 2,
    "active": true,
    "description": "End of the cul-de-sac"
   }
  ],
  "tiers": [
   {
    "id": "f908e8ee-8c0d-4455-be95-143b08e00859",
    "name": "Tier 1, high school",
    "note": null,
    "campuses": [
     "5c177c10-26a6-4a20-857d-1dcc6fc37897"
    ],
    "bells_from": "Entered by Transportation. Campus bell schedules are not in the system yet.",
    "campus_names": [
     "Founders High (demo)"
    ],
    "morning_bell": "07:25",
    "afternoon_bell": "14:35"
   },
   {
    "id": "338f1df2-98ad-4aa3-8aa0-14f397fd59f7",
    "name": "Tier 2, elementary",
    "note": null,
    "campuses": [
     "e0f45087-6ff7-4915-ae84-98d89b0c02e9"
    ],
    "bells_from": "Entered by Transportation. Campus bell schedules are not in the system yet.",
    "campus_names": [
     "Riverbend Elementary (demo)"
    ],
    "morning_bell": "08:05",
    "afternoon_bell": "15:20"
   },
   {
    "id": "96f22534-c24c-46a9-af3c-22b44feb4a12",
    "name": "Tier 3, middle school",
    "note": null,
    "campuses": [
     "3e22d292-d863-4d8e-bede-7370fd9be136"
    ],
    "bells_from": "Entered by Transportation. Campus bell schedules are not in the system yet.",
    "campus_names": [
     "Lakeview Middle (demo)"
    ],
    "morning_bell": "08:50",
    "afternoon_bell": "16:05"
   }
  ],
  "depots": [
   {
    "id": "411c77e0-8661-44c9-93ad-fd46dab69f08",
    "name": "Central bus barn"
   },
   {
    "id": "3ca0af45-2cfd-4f4e-9841-dc11029d97fc",
    "name": "North lot"
   }
  ],
  "routes": [
   {
    "id": "ee9e5067-0319-4ee1-8ddb-8dd9814d6444",
    "name": "Route 2, Lakeview south",
    "runs": [
     {
      "id": "d21dc95f-7fc9-4c6e-ab93-1dfcbd821bbb",
      "name": "Lakeview south, morning",
      "over": false,
      "tier": "96f22534-c24c-46a9-af3c-22b44feb4a12",
      "seats": 71,
      "stops": [
       {
        "at": "08:05",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "5b85c046-86bd-4a0b-9228-a9eaf4a7098f"
       },
       {
        "at": "08:11",
        "name": "Sample Prairie Lane at Elm",
        "stop": "07b1bfde-b324-4e76-8cd5-5855e70883cb"
       },
       {
        "at": "08:17",
        "name": "Sample Depot Street at 9th",
        "stop": "1817e36b-1389-47d3-9eef-d3009d9ef47e"
       },
       {
        "at": "08:23",
        "name": "Sample Orchard Way",
        "stop": "a1748603-85df-4492-b97d-72587aef068b"
       }
      ],
      "active": true,
      "campus": "3e22d292-d863-4d8e-bede-7370fd9be136",
      "riders": 16,
      "direction": "To school",
      "tier_name": "Tier 3, middle school",
      "campus_name": "Lakeview Middle (demo)"
     },
     {
      "id": "ab00e601-f67c-4b12-8f5b-b20e855f569c",
      "name": "Lakeview south, afternoon",
      "over": false,
      "tier": "96f22534-c24c-46a9-af3c-22b44feb4a12",
      "seats": 71,
      "stops": [
       {
        "at": "16:20",
        "name": "Sample Orchard Way",
        "stop": "a1748603-85df-4492-b97d-72587aef068b"
       },
       {
        "at": "16:26",
        "name": "Sample Depot Street at 9th",
        "stop": "1817e36b-1389-47d3-9eef-d3009d9ef47e"
       },
       {
        "at": "16:32",
        "name": "Sample Prairie Lane at Elm",
        "stop": "07b1bfde-b324-4e76-8cd5-5855e70883cb"
       },
       {
        "at": "16:38",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "5b85c046-86bd-4a0b-9228-a9eaf4a7098f"
       }
      ],
      "active": true,
      "campus": "3e22d292-d863-4d8e-bede-7370fd9be136",
      "riders": 16,
      "direction": "From school",
      "tier_name": "Tier 3, middle school",
      "campus_name": "Lakeview Middle (demo)"
     }
    ],
    "depot": "411c77e0-8661-44c9-93ad-fd46dab69f08",
    "seats": 71,
    "active": true,
    "driver": "a64962dc-a05f-4223-847e-3e301c149690",
    "vehicle": "dbc13f0f-1e93-4da0-a922-a9d5e79ee894",
    "depot_name": "Central bus barn",
    "driver_name": "Devon Marsh",
    "vehicle_number": "102"
   },
   {
    "id": "eddb0584-a73d-4beb-99e1-722c666191a0",
    "name": "Route 3, Founders north",
    "runs": [
     {
      "id": "41fbfc1b-5f3a-4fd7-85ab-1a981d2331ba",
      "name": "Founders north, morning",
      "over": true,
      "tier": "f908e8ee-8c0d-4455-be95-143b08e00859",
      "seats": 20,
      "stops": [
       {
        "at": "06:40",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "564d0d87-b816-45db-bade-cd660d769f9a"
       },
       {
        "at": "06:46",
        "name": "Sample Ridge Court",
        "stop": "65623b33-69a9-4f63-9127-c62813afdc70"
       },
       {
        "at": "06:52",
        "name": "Sample Creek Road at Mill",
        "stop": "cfef1f75-292e-477f-964d-883d372c3fd2"
       },
       {
        "at": "06:58",
        "name": "Sample Oak Street at 1st",
        "stop": "4d0710e1-eab6-4bc1-9f93-6719970a30c3"
       }
      ],
      "active": true,
      "campus": "5c177c10-26a6-4a20-857d-1dcc6fc37897",
      "riders": 21,
      "direction": "To school",
      "tier_name": "Tier 1, high school",
      "campus_name": "Founders High (demo)"
     },
     {
      "id": "da334e31-c32d-47d1-ae3d-9bb4afd11f64",
      "name": "Founders north, afternoon",
      "over": true,
      "tier": "f908e8ee-8c0d-4455-be95-143b08e00859",
      "seats": 20,
      "stops": [
       {
        "at": "14:50",
        "name": "Sample Oak Street at 1st",
        "stop": "4d0710e1-eab6-4bc1-9f93-6719970a30c3"
       },
       {
        "at": "14:56",
        "name": "Sample Creek Road at Mill",
        "stop": "cfef1f75-292e-477f-964d-883d372c3fd2"
       },
       {
        "at": "15:02",
        "name": "Sample Ridge Court",
        "stop": "65623b33-69a9-4f63-9127-c62813afdc70"
       },
       {
        "at": "15:08",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "564d0d87-b816-45db-bade-cd660d769f9a"
       }
      ],
      "active": true,
      "campus": "5c177c10-26a6-4a20-857d-1dcc6fc37897",
      "riders": 21,
      "direction": "From school",
      "tier_name": "Tier 1, high school",
      "campus_name": "Founders High (demo)"
     }
    ],
    "depot": "3ca0af45-2cfd-4f4e-9841-dc11029d97fc",
    "seats": 20,
    "active": true,
    "driver": "d9fba4e7-5f04-49d0-ab1c-940d2eb21210",
    "vehicle": "181ef2b1-cfd6-4678-942f-c195591add47",
    "depot_name": "North lot",
    "driver_name": "Hana Kowalski",
    "vehicle_number": "103"
   },
   {
    "id": "34a6c691-fa7e-4f4f-8d9f-659c43c1e556",
    "name": "Route 1, Riverbend north",
    "runs": [
     {
      "id": "0ae98df1-1236-45b6-9b47-628b91d7eb1a",
      "name": "Riverbend north, morning",
      "over": false,
      "tier": "338f1df2-98ad-4aa3-8aa0-14f397fd59f7",
      "seats": 71,
      "stops": [
       {
        "at": "07:20",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "564d0d87-b816-45db-bade-cd660d769f9a"
       },
       {
        "at": "07:26",
        "name": "Sample Oak Street at 1st",
        "stop": "4d0710e1-eab6-4bc1-9f93-6719970a30c3"
       },
       {
        "at": "07:32",
        "name": "Sample Oak Street at 4th",
        "stop": "03d011e1-cd05-4b3b-b75b-8ba50ee829f0"
       },
       {
        "at": "07:38",
        "name": "Sample Creek Road at Mill",
        "stop": "cfef1f75-292e-477f-964d-883d372c3fd2"
       }
      ],
      "active": true,
      "campus": "e0f45087-6ff7-4915-ae84-98d89b0c02e9",
      "riders": 14,
      "direction": "To school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     },
     {
      "id": "f6d11c4a-a56c-493b-88a7-6241d62e90ea",
      "name": "Riverbend north, afternoon",
      "over": false,
      "tier": "338f1df2-98ad-4aa3-8aa0-14f397fd59f7",
      "seats": 71,
      "stops": [
       {
        "at": "15:35",
        "name": "Sample Creek Road at Mill",
        "stop": "cfef1f75-292e-477f-964d-883d372c3fd2"
       },
       {
        "at": "15:41",
        "name": "Sample Oak Street at 4th",
        "stop": "03d011e1-cd05-4b3b-b75b-8ba50ee829f0"
       },
       {
        "at": "15:47",
        "name": "Sample Oak Street at 1st",
        "stop": "4d0710e1-eab6-4bc1-9f93-6719970a30c3"
       },
       {
        "at": "15:53",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "564d0d87-b816-45db-bade-cd660d769f9a"
       }
      ],
      "active": true,
      "campus": "e0f45087-6ff7-4915-ae84-98d89b0c02e9",
      "riders": 14,
      "direction": "From school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     }
    ],
    "depot": "411c77e0-8661-44c9-93ad-fd46dab69f08",
    "seats": 71,
    "active": true,
    "driver": "35e59a34-8016-44b4-b585-bbaf81e1a32d",
    "vehicle": "a860f10a-b4fb-447e-87e1-7ad9661fb9bc",
    "depot_name": "Central bus barn",
    "driver_name": "Ruth Castillo",
    "vehicle_number": "101"
   },
   {
    "id": "6b1f534d-480b-489f-b64a-32d9c1638609",
    "name": "Route 4, Riverbend south",
    "runs": [
     {
      "id": "4ec4cde0-aa38-4345-9aa8-6e639bcf0425",
      "name": "Riverbend south, morning",
      "over": false,
      "tier": "338f1df2-98ad-4aa3-8aa0-14f397fd59f7",
      "seats": 47,
      "stops": [
       {
        "at": "07:25",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "5b85c046-86bd-4a0b-9228-a9eaf4a7098f"
       },
       {
        "at": "07:31",
        "name": "Sample Prairie Lane at Elm",
        "stop": "07b1bfde-b324-4e76-8cd5-5855e70883cb"
       },
       {
        "at": "07:37",
        "name": "Sample Orchard Way",
        "stop": "a1748603-85df-4492-b97d-72587aef068b"
       }
      ],
      "active": true,
      "campus": "e0f45087-6ff7-4915-ae84-98d89b0c02e9",
      "riders": 0,
      "direction": "To school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     },
     {
      "id": "121e27f7-bbf0-4043-b929-e0974fdb7593",
      "name": "Riverbend south, afternoon",
      "over": false,
      "tier": "338f1df2-98ad-4aa3-8aa0-14f397fd59f7",
      "seats": 47,
      "stops": [
       {
        "at": "15:35",
        "name": "Sample Orchard Way",
        "stop": "a1748603-85df-4492-b97d-72587aef068b"
       },
       {
        "at": "15:41",
        "name": "Sample Prairie Lane at Elm",
        "stop": "07b1bfde-b324-4e76-8cd5-5855e70883cb"
       },
       {
        "at": "15:47",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "5b85c046-86bd-4a0b-9228-a9eaf4a7098f"
       }
      ],
      "active": true,
      "campus": "e0f45087-6ff7-4915-ae84-98d89b0c02e9",
      "riders": 0,
      "direction": "From school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     }
    ],
    "depot": "411c77e0-8661-44c9-93ad-fd46dab69f08",
    "seats": 47,
    "active": true,
    "driver": null,
    "vehicle": "9335a5a8-aee4-4c87-91ed-06068934c40c",
    "depot_name": "Central bus barn",
    "driver_name": null,
    "vehicle_number": "104"
   }
  ],
  "sample": true,
  "allowed": true,
  "drivers": [
   {
    "id": "a64962dc-a05f-4223-847e-3e301c149690",
    "name": "Devon Marsh"
   },
   {
    "id": "d9fba4e7-5f04-49d0-ab1c-940d2eb21210",
    "name": "Hana Kowalski"
   },
   {
    "id": "35e59a34-8016-44b4-b585-bbaf81e1a32d",
    "name": "Ruth Castillo"
   }
  ],
  "campuses": [
   {
    "id": "5c177c10-26a6-4a20-857d-1dcc6fc37897",
    "name": "Founders High (demo)"
   },
   {
    "id": "3e22d292-d863-4d8e-bede-7370fd9be136",
    "name": "Lakeview Middle (demo)"
   },
   {
    "id": "e0f45087-6ff7-4915-ae84-98d89b0c02e9",
    "name": "Riverbend Elementary (demo)"
   }
  ],
  "vehicles": [
   {
    "id": "05d60c20-fca3-4548-b133-e0368549e057",
    "label": "A1, School activity bus, 44 seats"
   },
   {
    "id": "a860f10a-b4fb-447e-87e1-7ad9661fb9bc",
    "label": "101, School bus, 71 seats"
   },
   {
    "id": "dbc13f0f-1e93-4da0-a922-a9d5e79ee894",
    "label": "102, School bus, 71 seats"
   },
   {
    "id": "181ef2b1-cfd6-4678-942f-c195591add47",
    "label": "103, School bus, 20 seats"
   },
   {
    "id": "9335a5a8-aee4-4c87-91ed-06068934c40c",
    "label": "104, School bus, 47 seats"
   },
   {
    "id": "fae0c641-1840-4418-99ba-07045a2d05d9",
    "label": "105, School bus, 71 seats"
   }
  ],
  "can_route": true
 },
 "tr_map": {
  "runs": [
   {
    "id": "d21dc95f-7fc9-4c6e-ab93-1dfcbd821bbb",
    "line": [
     [
      -96.959,
      30.972
     ],
     [
      -96.973,
      30.981
     ],
     [
      -97.012,
      30.959
     ],
     [
      -97.029,
      30.967
     ]
    ],
    "name": "Lakeview south, morning",
    "route": "Route 2, Lakeview south",
    "stops": 4,
    "unplaced": 0,
    "direction": "To school",
    "campus_name": "Lakeview Middle (demo)"
   },
   {
    "id": "ab00e601-f67c-4b12-8f5b-b20e855f569c",
    "line": [
     [
      -97.029,
      30.967
     ],
     [
      -97.012,
      30.959
     ],
     [
      -96.973,
      30.981
     ],
     [
      -96.959,
      30.972
     ]
    ],
    "name": "Lakeview south, afternoon",
    "route": "Route 2, Lakeview south",
    "stops": 4,
    "unplaced": 0,
    "direction": "From school",
    "campus_name": "Lakeview Middle (demo)"
   },
   {
    "id": "41fbfc1b-5f3a-4fd7-85ab-1a981d2331ba",
    "line": [
     [
      -97.044,
      31.058
     ],
     [
      -96.9814,
      31.0476
     ],
     [
      -96.996,
      31.036
     ],
     [
      -97.031,
      31.024
     ]
    ],
    "name": "Founders north, morning",
    "route": "Route 3, Founders north",
    "stops": 4,
    "unplaced": 0,
    "direction": "To school",
    "campus_name": "Founders High (demo)"
   },
   {
    "id": "da334e31-c32d-47d1-ae3d-9bb4afd11f64",
    "line": [
     [
      -97.031,
      31.024
     ],
     [
      -96.996,
      31.036
     ],
     [
      -96.9814,
      31.0476
     ],
     [
      -97.044,
      31.058
     ]
    ],
    "name": "Founders north, afternoon",
    "route": "Route 3, Founders north",
    "stops": 4,
    "unplaced": 0,
    "direction": "From school",
    "campus_name": "Founders High (demo)"
   },
   {
    "id": "0ae98df1-1236-45b6-9b47-628b91d7eb1a",
    "line": [
     [
      -97.044,
      31.058
     ],
     [
      -97.031,
      31.024
     ],
     [
      -97.018,
      31.021
     ],
     [
      -96.996,
      31.036
     ]
    ],
    "name": "Riverbend north, morning",
    "route": "Route 1, Riverbend north",
    "stops": 4,
    "unplaced": 0,
    "direction": "To school",
    "campus_name": "Riverbend Elementary (demo)"
   },
   {
    "id": "f6d11c4a-a56c-493b-88a7-6241d62e90ea",
    "line": [
     [
      -96.996,
      31.036
     ],
     [
      -97.018,
      31.021
     ],
     [
      -97.031,
      31.024
     ],
     [
      -97.044,
      31.058
     ]
    ],
    "name": "Riverbend north, afternoon",
    "route": "Route 1, Riverbend north",
    "stops": 4,
    "unplaced": 0,
    "direction": "From school",
    "campus_name": "Riverbend Elementary (demo)"
   },
   {
    "id": "4ec4cde0-aa38-4345-9aa8-6e639bcf0425",
    "line": [
     [
      -96.959,
      30.972
     ],
     [
      -96.973,
      30.981
     ],
     [
      -97.029,
      30.967
     ]
    ],
    "name": "Riverbend south, morning",
    "route": "Route 4, Riverbend south",
    "stops": 3,
    "unplaced": 0,
    "direction": "To school",
    "campus_name": "Riverbend Elementary (demo)"
   },
   {
    "id": "121e27f7-bbf0-4043-b929-e0974fdb7593",
    "line": [
     [
      -97.029,
      30.967
     ],
     [
      -96.973,
      30.981
     ],
     [
      -96.959,
      30.972
     ]
    ],
    "name": "Riverbend south, afternoon",
    "route": "Route 4, Riverbend south",
    "stops": 3,
    "unplaced": 0,
    "direction": "From school",
    "campus_name": "Riverbend Elementary (demo)"
   }
  ],
  "stops": [
   {
    "id": "cfef1f75-292e-477f-964d-883d372c3fd2",
    "lat": 31.036,
    "lng": -96.996,
    "name": "Sample Creek Road at Mill",
    "runs": 4,
    "boarding": 16,
    "description": "Gravel pull-off on the east side"
   },
   {
    "id": "1817e36b-1389-47d3-9eef-d3009d9ef47e",
    "lat": 30.959,
    "lng": -97.012,
    "name": "Sample Depot Street at 9th",
    "runs": 2,
    "boarding": 8,
    "description": "Across from the feed store"
   },
   {
    "id": "4d0710e1-eab6-4bc1-9f93-6719970a30c3",
    "lat": 31.024,
    "lng": -97.031,
    "name": "Sample Oak Street at 1st",
    "runs": 4,
    "boarding": 18,
    "description": "Corner by the mailbox cluster"
   },
   {
    "id": "03d011e1-cd05-4b3b-b75b-8ba50ee829f0",
    "lat": 31.021,
    "lng": -97.018,
    "name": "Sample Oak Street at 4th",
    "runs": 2,
    "boarding": 8,
    "description": "In front of the park gate"
   },
   {
    "id": "a1748603-85df-4492-b97d-72587aef068b",
    "lat": 30.967,
    "lng": -97.029,
    "name": "Sample Orchard Way",
    "runs": 4,
    "boarding": 8,
    "description": "Entrance to the apartments"
   },
   {
    "id": "5b85c046-86bd-4a0b-9228-a9eaf4a7098f",
    "lat": 30.972,
    "lng": -96.959,
    "name": "Sample Prairie Lane at County Road 12",
    "runs": 4,
    "boarding": 8,
    "description": "By the green cattle gate"
   },
   {
    "id": "07b1bfde-b324-4e76-8cd5-5855e70883cb",
    "lat": 30.981,
    "lng": -96.973,
    "name": "Sample Prairie Lane at Elm",
    "runs": 4,
    "boarding": 8,
    "description": "Bus shelter"
   },
   {
    "id": "564d0d87-b816-45db-bade-cd660d769f9a",
    "lat": 31.058,
    "lng": -97.044,
    "name": "Sample Quarry Road at Farm Road 7",
    "runs": 4,
    "boarding": 16,
    "description": "Wide shoulder, north side"
   },
   {
    "id": "65623b33-69a9-4f63-9127-c62813afdc70",
    "lat": 31.0476,
    "lng": -96.9814,
    "name": "Sample Ridge Court",
    "runs": 2,
    "boarding": 12,
    "description": "End of the cul-de-sac"
   }
  ],
  "tiles": {
   "file": null,
   "provider": "None"
  },
  "depots": [
   {
    "id": "411c77e0-8661-44c9-93ad-fd46dab69f08",
    "lat": 30.988,
    "lng": -97.02,
    "name": "Central bus barn"
   },
   {
    "id": "3ca0af45-2cfd-4f4e-9841-dc11029d97fc",
    "lat": 31.031,
    "lng": -96.994,
    "name": "North lot"
   }
  ],
  "sample": true,
  "allowed": true,
  "history": [
   {
    "at": "2026-12-10T19:54:46.156909+00:00",
    "by": "Sam Whitfield",
    "id": "27f5dabb-7f88-4889-8ac1-0082d54657aa",
    "what": "stop",
    "label": "Moved Sample Ridge Court",
    "undone": false,
    "can_undo": true
   },
   {
    "at": "2026-10-02T20:12:46.156909+00:00",
    "by": "Sam Whitfield",
    "id": "41b93c6c-3d5e-4a19-9304-b565ad2af84a",
    "what": "stop",
    "label": "Added Sample Ridge Court",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T20:10:46.156909+00:00",
    "by": "Sam Whitfield",
    "id": "e4c60798-2b89-46e3-b253-5405b2d622cf",
    "what": "stop",
    "label": "Added Sample Quarry Road at Farm Road 7",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T20:08:46.156909+00:00",
    "by": "Sam Whitfield",
    "id": "f809e8f7-b60e-4bd1-9232-07ca37821f97",
    "what": "stop",
    "label": "Added Sample Prairie Lane at Elm",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T20:06:46.156909+00:00",
    "by": "Sam Whitfield",
    "id": "83e99b60-8238-44ae-aba2-f7e22bd4dc42",
    "what": "stop",
    "label": "Added Sample Prairie Lane at County Road 12",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T20:04:46.156909+00:00",
    "by": "Sam Whitfield",
    "id": "86d39d32-07fe-4d73-9c7f-0500867e5487",
    "what": "stop",
    "label": "Added Sample Orchard Way",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T20:02:46.156909+00:00",
    "by": "Sam Whitfield",
    "id": "117ca369-9ea2-4df0-b7ba-299cb3f4d314",
    "what": "stop",
    "label": "Added Sample Oak Street at 4th",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T20:00:46.156909+00:00",
    "by": "Sam Whitfield",
    "id": "44a6be23-6de8-45c3-b0f0-3c19cf6dd1f4",
    "what": "stop",
    "label": "Added Sample Oak Street at 1st",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T19:58:46.156909+00:00",
    "by": "Sam Whitfield",
    "id": "12452693-0043-48ba-8397-66b3a3fd5097",
    "what": "stop",
    "label": "Added Sample Depot Street at 9th",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T19:56:46.156909+00:00",
    "by": "Sam Whitfield",
    "id": "ddb5c6d5-50f4-4ac4-839a-ebff5ffb52b8",
    "what": "stop",
    "label": "Added Sample Creek Road at Mill",
    "undone": false,
    "can_undo": false
   }
  ],
  "can_route": true,
  "line_note": "Lines run straight from stop to stop in the order the run makes them. They are not the road the bus takes, and they measure nothing.",
  "stops_without_point": 0
 },
 "tr_run": {
  "id": "f6d11c4a-a56c-493b-88a7-6241d62e90ea",
  "name": "Riverbend north, afternoon",
  "route": "Route 1, Riverbend north",
  "seats": 71,
  "stops": [
   {
    "at": "15:35",
    "seq": 1,
    "name": "Sample Creek Road at Mill",
    "stop": "cfef1f75-292e-477f-964d-883d372c3fd2",
    "riders": 3,
    "description": "Gravel pull-off on the east side"
   },
   {
    "at": "15:41",
    "seq": 2,
    "name": "Sample Oak Street at 4th",
    "stop": "03d011e1-cd05-4b3b-b75b-8ba50ee829f0",
    "riders": 4,
    "description": "In front of the park gate"
   },
   {
    "at": "15:47",
    "seq": 3,
    "name": "Sample Oak Street at 1st",
    "stop": "4d0710e1-eab6-4bc1-9f93-6719970a30c3",
    "riders": 4,
    "description": "Corner by the mailbox cluster"
   },
   {
    "at": "15:53",
    "seq": 4,
    "name": "Sample Quarry Road at Farm Road 7",
    "stop": "564d0d87-b816-45db-bade-cd660d769f9a",
    "riders": 3,
    "description": "Wide shoulder, north side"
   }
  ],
  "active": true,
  "campus": "e0f45087-6ff7-4915-ae84-98d89b0c02e9",
  "riders": 14,
  "allowed": true,
  "route_id": "34a6c691-fa7e-4f4f-8d9f-659c43c1e556",
  "can_route": true,
  "direction": "From school",
  "tier_name": "Tier 2, elementary",
  "campus_name": "Riverbend Elementary (demo)",
  "driver_name": "Ruth Castillo",
  "capacity_rule": {
   "asks": "A school bus is not driven with its door open or with more passengers than the manufacturer designed it for. The driver does not let a passenger stand, or sit on the floor or anywhere that is not a seat.",
   "cite": "545.426",
   "label": "Door, capacity and seats",
   "confirm": null,
   "citation": "Tex. Transp. Code 545.2535 and 545.426"
  },
  "vehicle_number": "101"
 },
 "tr_drivers": {
  "rules": [
   {
    "asks": "A person under 18 may not drive a school bus carrying students. A driver 18 or older holds the appropriate class of licence for the vehicle.",
    "cite": "521.022(a) and (b)",
    "label": "Age and licence",
    "confirm": null,
    "citation": "Tex. Transp. Code 521.022"
   },
   {
    "asks": "A driver meets the Department's mental and physical requirements and passes an examination each year.",
    "cite": "521.022(c)",
    "label": "The yearly physical",
    "confirm": "The federal standard the Department's rule points to (49 CFR 391.41 and 391.43) was not read.",
    "citation": "Tex. Transp. Code 521.022"
   },
   {
    "asks": "The driver's record is checked with the Department each year and is acceptable under the Department's minimum standards. It is not acceptable if the driver was convicted of one of four intoxication offenses within the ten years before the check.",
    "cite": "521.022(d)",
    "label": "The yearly driving record check",
    "confirm": "The Penal Code sections named were not read.",
    "citation": "Tex. Transp. Code 521.022"
   },
   {
    "asks": "A driver is certified in school bus safety education or enrolled in the course. The card is valid for three years.",
    "cite": "521.022(e)",
    "label": "School bus safety education",
    "confirm": null,
    "citation": "Tex. Transp. Code 521.022"
   },
   {
    "asks": "The employer obtains a criminal history record check before employing a driver. A felony, or a misdemeanor involving moral turpitude, bars employment unless the board or its designee approves it.",
    "cite": "521.022(f)",
    "label": "Criminal history before hiring",
    "confirm": "Educ. Code ch. 22 was not read. Human Resource keeps the check; Transportation sees only whether a driver is cleared to drive.",
    "citation": "Tex. Transp. Code 521.022"
   },
   {
    "asks": "A person is at least 18; holds a valid licence of the right class, with the endorsement a commercial licence needs, for the bus's weight and seats; meets the medical qualifications; keeps an acceptable driving record; keeps an acceptable criminal history record; and holds a valid Texas School Bus Driver Safety Training Certificate or an enrollment certificate.",
    "cite": "14.11",
    "label": "To be and stay a school bus driver",
    "confirm": null,
    "citation": "37 Tex. Admin. Code ch. 14"
   },
   {
    "asks": "A driver has a physical examination each year under the federal standard and carries the original or a photographic copy of a valid medical examiner's certificate.",
    "cite": "14.12",
    "label": "The medical examiner's certificate",
    "confirm": "The federal standard (49 CFR 391.41 and 391.43) was not read.",
    "citation": "37 Tex. Admin. Code ch. 14"
   },
   {
    "asks": "Before hiring, the applicant discloses violations in the last three years, serious traffic violations in the last ten and any suspension, and the employer asks the Department and other states for the complete driving record of the last seven years, keeping a note of its efforts where none is found. At least once every twelve months the employer asks for and reviews each driver's record.",
    "cite": "14.14(b) and (c)",
    "label": "Driving record: before hiring and every twelve months",
    "confirm": null,
    "citation": "37 Tex. Admin. Code ch. 14"
   },
   {
    "asks": "A driver with ten or more penalty points is ineligible to drive a school bus. Points are assigned from five tables by kind of violation or crash and count for three or ten years.",
    "cite": "14.14(d)",
    "label": "Penalty points",
    "confirm": "The five point tables are a picture on the rules site and were not read. The stack records the number a person enters from the Department's evaluation; it does not compute points.",
    "citation": "37 Tex. Admin. Code ch. 14"
   },
   {
    "asks": "A driver is disqualified while the licence is suspended or revoked, and tells the employer by the end of the next business day.",
    "cite": "14.14(g)",
    "label": "A suspended licence",
    "confirm": null,
    "citation": "37 Tex. Admin. Code ch. 14"
   },
   {
    "asks": "A driver is disqualified for ten years after a conviction for one of four intoxication offenses, or after a licence suspension from an alcohol or drug enforcement contact.",
    "cite": "14.14(h)",
    "label": "Ten-year disqualification",
    "confirm": "The Penal Code sections and Transp. Code 524.001 named by the rule were not read.",
    "citation": "37 Tex. Admin. Code ch. 14"
   },
   {
    "asks": "The certificate is valid for three years. A driver whose certificate has expired may not drive a school bus until recertified or holding an enrollment certificate. Recertifying within the 180 days before it expires renews it for three years from the expiration date. Within twelve months after it expires the recertification course is enough; after that the driver takes the first course again.",
    "cite": "14.35",
    "label": "The safety training certificate",
    "confirm": "Section 14.36 on the enrollment certificate was not read.",
    "citation": "37 Tex. Admin. Code ch. 14"
   }
  ],
  "depots": [
   {
    "id": "411c77e0-8661-44c9-93ad-fd46dab69f08",
    "name": "Central bus barn"
   },
   {
    "id": "3ca0af45-2cfd-4f4e-9841-dc11029d97fc",
    "name": "North lot"
   }
  ],
  "people": [
   {
    "id": "e2000000-0000-0000-0000-000000000001",
    "name": "Lena Okafor",
    "title": "Director of Transportation"
   },
   {
    "id": "e2000000-0000-0000-0000-000000000015",
    "name": "Mia Torres",
    "title": "Bus Aide"
   },
   {
    "id": "e2000000-0000-0000-0000-000000000002",
    "name": "Sam Whitfield",
    "title": "Routing Specialist"
   }
  ],
  "sample": true,
  "allowed": true,
  "drivers": [
   {
    "id": "a64962dc-a05f-4223-847e-3e301c149690",
    "name": "Devon Marsh",
    "note": null,
    "check": {
     "day": "2026-12-16",
     "name": "Devon Marsh",
     "items": [
      {
       "name": "School bus driver certificate (sample)",
       "type": "SCHOOL-BUS",
       "state": "Valid",
       "expires": "2029-02-18"
      },
      {
       "name": "Medical examiner's certificate (sample)",
       "type": "DOT-MEDICAL",
       "state": "Expiring",
       "expires": "2026-12-28"
      }
     ],
     "ready": true,
     "driver": "a64962dc-a05f-4223-847e-3e301c149690",
     "absence": null,
     "cleared": true,
     "inactive": false,
     "none_required": false
    },
    "depot": "411c77e0-8661-44c9-93ad-fd46dab69f08",
    "route": "Route 2, Lakeview south",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000012",
    "status": "Active",
    "depot_name": "Central bus barn"
   },
   {
    "id": "d9fba4e7-5f04-49d0-ab1c-940d2eb21210",
    "name": "Hana Kowalski",
    "note": null,
    "check": {
     "day": "2026-12-16",
     "name": "Hana Kowalski",
     "items": [
      {
       "name": "School bus driver certificate (sample)",
       "type": "SCHOOL-BUS",
       "state": "Valid",
       "expires": "2029-09-06"
      },
      {
       "name": "Medical examiner's certificate (sample)",
       "type": "DOT-MEDICAL",
       "state": "Valid",
       "expires": "2028-09-06"
      }
     ],
     "ready": true,
     "driver": "d9fba4e7-5f04-49d0-ab1c-940d2eb21210",
     "absence": "Absent",
     "cleared": true,
     "inactive": false,
     "none_required": false
    },
    "depot": "3ca0af45-2cfd-4f4e-9841-dc11029d97fc",
    "route": "Route 3, Founders north",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000013",
    "status": "Active",
    "depot_name": "North lot"
   },
   {
    "id": "35e59a34-8016-44b4-b585-bbaf81e1a32d",
    "name": "Ruth Castillo",
    "note": null,
    "check": {
     "day": "2026-12-16",
     "name": "Ruth Castillo",
     "items": [
      {
       "name": "School bus driver certificate (sample)",
       "type": "SCHOOL-BUS",
       "state": "Valid",
       "expires": "2028-11-10"
      },
      {
       "name": "Medical examiner's certificate (sample)",
       "type": "DOT-MEDICAL",
       "state": "Valid",
       "expires": "2028-05-29"
      }
     ],
     "ready": true,
     "driver": "35e59a34-8016-44b4-b585-bbaf81e1a32d",
     "absence": null,
     "cleared": true,
     "inactive": false,
     "none_required": false
    },
    "depot": "411c77e0-8661-44c9-93ad-fd46dab69f08",
    "route": "Route 1, Riverbend north",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000011",
    "status": "Active",
    "depot_name": "Central bus barn"
   },
   {
    "id": "05afd676-818f-4492-a7b8-8b8588ef14d6",
    "name": "Otis Bell",
    "note": "On leave until spring (sample data)",
    "check": {
     "day": "2026-12-16",
     "name": "Otis Bell",
     "items": [
      {
       "name": "School bus driver certificate (sample)",
       "type": "SCHOOL-BUS",
       "state": "Missing",
       "expires": null
      },
      {
       "name": "Medical examiner's certificate (sample)",
       "type": "DOT-MEDICAL",
       "state": "Missing",
       "expires": null
      }
     ],
     "ready": false,
     "driver": "05afd676-818f-4492-a7b8-8b8588ef14d6",
     "absence": null,
     "cleared": false,
     "inactive": true,
     "none_required": false
    },
    "depot": "411c77e0-8661-44c9-93ad-fd46dab69f08",
    "route": null,
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000014",
    "status": "Inactive",
    "depot_name": "Central bus barn"
   }
  ],
  "required": [
   {
    "name": "School bus driver certificate (sample)",
    "type": "SCHOOL-BUS"
   },
   {
    "name": "Medical examiner's certificate (sample)",
    "type": "DOT-MEDICAL"
   }
  ],
  "can_cover": true,
  "can_drivers": true
 },
 "tr_fleet": {
  "day": "2026-12-16",
  "rule": {
   "asks": "A bus a district operates or contracts for has a three-point seat belt for each passenger and the driver, unless the board determines that the district's budget does not permit buying a bus so equipped, or fitting belts would void the bus's warranty. Here a bus includes a school activity bus, a multifunction school activity bus and a school-chartered bus.",
   "cite": "547.701(e)",
   "label": "Three-point seat belts",
   "confirm": null,
   "citation": "Tex. Transp. Code 547.701, 547.7011, 547.7012 and 547.7015"
  },
  "kinds": [
   "School bus",
   "School activity bus",
   "Multifunction school activity bus",
   "Motor bus",
   "Passenger van",
   "Passenger car",
   "Other"
  ],
  "depots": [
   {
    "id": "411c77e0-8661-44c9-93ad-fd46dab69f08",
    "lat": 30.988,
    "lng": -97.02,
    "name": "Central bus barn",
    "active": true,
    "address": "100 Sample Yard Road (made up)",
    "vehicles": 4
   },
   {
    "id": "3ca0af45-2cfd-4f4e-9841-dc11029d97fc",
    "lat": 31.031,
    "lng": -96.994,
    "name": "North lot",
    "active": true,
    "address": "9 Sample Mill Lane (made up)",
    "vehicles": 2
   }
  ],
  "failed": [
   {
    "by": "Hana Kowalski",
    "id": "863fb6e8-a813-4332-87a3-c1c97a804cf3",
    "day": "2026-12-13",
    "kind": "Pre-trip",
    "items": "Tires and wheels: Left rear tread looks low (sample data)",
    "number": "103",
    "vehicle": "181ef2b1-cfd6-4678-942f-c195591add47",
    "critical": false,
    "work_order": "WO-1065",
    "work_order_status": "Open"
   }
  ],
  "sample": true,
  "allowed": true,
  "vehicles": [
   {
    "id": "05d60c20-fca3-4548-b133-e0368549e057",
    "kind": "School activity bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "3ca0af45-2cfd-4f4e-9841-dc11029d97fc",
    "plate": null,
    "route": null,
    "today": {},
    "number": "A1",
    "status": "In service",
    "capacity": 44,
    "odometer": 104020,
    "depot_name": "North lot",
    "model_year": 2020,
    "odometer_on": "2026-12-15",
    "gallons_this_year": 38.5,
    "three_point_belts": true,
    "year_start_odometer": 94000,
    "wheelchair_positions": 0
   },
   {
    "id": "a860f10a-b4fb-447e-87e1-7ad9661fb9bc",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "411c77e0-8661-44c9-93ad-fd46dab69f08",
    "plate": null,
    "route": "Route 1, Riverbend north",
    "today": {},
    "number": "101",
    "status": "In service",
    "capacity": 71,
    "odometer": 59020,
    "depot_name": "Central bus barn",
    "model_year": 2021,
    "odometer_on": "2026-12-15",
    "gallons_this_year": 38.5,
    "three_point_belts": true,
    "year_start_odometer": 49000,
    "wheelchair_positions": 0
   },
   {
    "id": "dbc13f0f-1e93-4da0-a922-a9d5e79ee894",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "411c77e0-8661-44c9-93ad-fd46dab69f08",
    "plate": null,
    "route": "Route 2, Lakeview south",
    "today": {},
    "number": "102",
    "status": "In service",
    "capacity": 71,
    "odometer": 68020,
    "depot_name": "Central bus barn",
    "model_year": 2019,
    "odometer_on": "2026-12-15",
    "gallons_this_year": 38.5,
    "three_point_belts": true,
    "year_start_odometer": 58000,
    "wheelchair_positions": 0
   },
   {
    "id": "181ef2b1-cfd6-4678-942f-c195591add47",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "3ca0af45-2cfd-4f4e-9841-dc11029d97fc",
    "plate": null,
    "route": "Route 3, Founders north",
    "today": {},
    "number": "103",
    "status": "In service",
    "capacity": 20,
    "odometer": 77020,
    "depot_name": "North lot",
    "model_year": 2022,
    "odometer_on": "2026-12-15",
    "gallons_this_year": 38.5,
    "three_point_belts": true,
    "year_start_odometer": 67000,
    "wheelchair_positions": 2
   },
   {
    "id": "9335a5a8-aee4-4c87-91ed-06068934c40c",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "411c77e0-8661-44c9-93ad-fd46dab69f08",
    "plate": null,
    "route": "Route 4, Riverbend south",
    "today": {},
    "number": "104",
    "status": "In service",
    "capacity": 47,
    "odometer": 86020,
    "depot_name": "Central bus barn",
    "model_year": 2014,
    "odometer_on": "2026-12-15",
    "gallons_this_year": 38.5,
    "three_point_belts": null,
    "year_start_odometer": 76000,
    "wheelchair_positions": 0
   },
   {
    "id": "fae0c641-1840-4418-99ba-07045a2d05d9",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": "In the shop: brakes (sample data)",
    "depot": "411c77e0-8661-44c9-93ad-fd46dab69f08",
    "plate": null,
    "route": null,
    "today": {},
    "number": "105",
    "status": "Out of service",
    "capacity": 71,
    "odometer": 95020,
    "depot_name": "Central bus barn",
    "model_year": 2012,
    "odometer_on": "2026-12-15",
    "gallons_this_year": 38.5,
    "three_point_belts": false,
    "year_start_odometer": 85000,
    "wheelchair_positions": 0
   }
  ],
  "can_fleet": true,
  "checklist": [
   {
    "id": "58072e01-a12b-4386-ac32-e36057d988d5",
    "kind": "Pre-trip",
    "sort": 10,
    "label": "Brakes and air pressure",
    "active": true,
    "critical": true
   },
   {
    "id": "5fdcaf3a-985d-419f-9fe2-5c3765f3e8f3",
    "kind": "Pre-trip",
    "sort": 20,
    "label": "Lights, flashers and stop arm",
    "active": true,
    "critical": true
   },
   {
    "id": "84a47c7e-9430-45ad-9b8a-fec84d395cc9",
    "kind": "Pre-trip",
    "sort": 30,
    "label": "Emergency exits open and the alarm sounds",
    "active": true,
    "critical": true
   },
   {
    "id": "3518a2be-4c05-4f76-b8a0-3b7b18e066f9",
    "kind": "Pre-trip",
    "sort": 40,
    "label": "Tires and wheels",
    "active": true,
    "critical": false
   },
   {
    "id": "bc344f3d-a163-4be2-93e3-c546c439b203",
    "kind": "Pre-trip",
    "sort": 50,
    "label": "Mirrors set and clean",
    "active": true,
    "critical": false
   },
   {
    "id": "cc7fd613-9d72-456d-a742-d12767599108",
    "kind": "Pre-trip",
    "sort": 60,
    "label": "First aid kit and fire extinguisher on board",
    "active": true,
    "critical": false
   },
   {
    "id": "9047dd07-d36a-4ef9-8365-f1a9e758f087",
    "kind": "Post-trip",
    "sort": 10,
    "label": "Walked to the back: no one left on the bus",
    "active": true,
    "critical": true
   },
   {
    "id": "cdfaf56d-161d-4caf-a811-08064b6f3047",
    "kind": "Post-trip",
    "sort": 20,
    "label": "Windows closed and the bus locked",
    "active": true,
    "critical": false
   }
  ],
  "year_from": "2026-07-01",
  "kinds_rule": {
   "asks": "On a route with 10 or more students a district uses school buses or mass transit motor buses; passenger cars may carry fewer than 10. For a school activity, buses carry 15 or more students in one vehicle; passenger cars or passenger vans may carry fewer than 15. A car or van carries no more than it was designed for and each person is secured by a safety belt. A passenger van is built for 15 or fewer people, the driver included.",
   "cite": "34.003",
   "label": "Which vehicle for which trip",
   "confirm": null,
   "citation": "Tex. Educ. Code ch. 34"
  },
  "records_rule": {
   "asks": "For each route the district keeps a turn-by-turn description, and for each eligible route a roster of eligible riders, the two official counts, the hazardous-area policy, odometer readings for the beginning and end of the year, and the records of bus passes bought.",
   "cite": "Handbook, section 5",
   "label": "Records to keep",
   "confirm": "Guidance, read through quoted excerpts of a stored copy of the handbook. The handbook names the local retention schedule for how long; that was not checked here.",
   "citation": "TEA School Transportation Allotment Handbook, effective beginning with the 2023-2024 school year"
  }
 },
 "tr_rules_overview": {
  "topics": [
   "Who rides and funding",
   "Reports and records",
   "Drivers",
   "Buses and equipment",
   "On the road",
   "Maps and addresses"
  ],
  "allowed": true,
  "sources": [
   {
    "id": "tec-34",
    "url": "https://statutes.capitol.texas.gov/Docs/ED/htm/ED.34.htm",
    "kind": "Statute",
    "read": "Sections 34.001 to 34.015 on the official statutes site, in a browser. The page said it was current through the 89th Legislature, 2nd Called Session, 2025.",
    "says": "Who may run buses and with which vehicles, the safety standards the Department of Public Safety sets, seat belts, other uses of buses, and the yearly collision report. No section 34.0021 is on the page: the evacuation training an earlier note named was not found, so nothing is built on it.",
    "sort": 10,
    "title": "Transportation",
    "read_on": "2026-12-13",
    "citation": "Tex. Educ. Code ch. 34"
   },
   {
    "id": "tec-48.151",
    "url": "https://statutes.capitol.texas.gov/Docs/ED/htm/ED.48.htm",
    "kind": "Statute",
    "read": "Subsections (a) to (n) on the official statutes site, in a browser. The history lines under the section were not read.",
    "says": "Who counts as an eligible rider and what the State pays for: regular and special routes, hazardous and high-risk areas, career and technology, private transportation and bus passes. The rates are set in the General Appropriations Act, which was not read. Subsections (i), (j), (m) and (n) (county systems, the Texas School for the Deaf, dual credit and disaster meals) are not itemised.",
    "sort": 11,
    "title": "Transportation allotment",
    "read_on": "2026-12-13",
    "citation": "Tex. Educ. Code 48.151"
   },
   {
    "id": "tac-19-61.1016",
    "url": "https://tea.texas.gov/laws-and-rules/commissioner-rules-tac/coe-tac-currently-effect/ch061aa.pdf",
    "kind": "Regulation",
    "read": "The Texas Education Agency's copy of the chapter (page header: February 2024 update), through a tool that summarised it. Not read word for word, and the Secretary of State's copy was not read.",
    "says": "The board policy a district files before it reports hazardous-area miles, when the miles are reported, and the limit on them. The copy said the rule was adopted in 2018 and amended effective March 2, 2021.",
    "sort": 12,
    "title": "Hazardous transportation funding",
    "read_on": "2026-12-13",
    "citation": "19 Tex. Admin. Code 61.1016"
   },
   {
    "id": "tea-handbook-2023",
    "url": "https://tea.texas.gov/finance-and-grants/state-funding/2023-2024-school-transportation-allotment-handbook1.pdf",
    "kind": "Agency guidance",
    "read": "Sections 1 to 13 of the agency's PDF (cover dated October 2023), through a tool that summarised it. Not read word for word. Section 14 and the appendices were not read.",
    "says": "Guidance, not law. How the agency expects riders, miles and route days to be counted and recorded, and the two yearly reports. It prints rates; they are not stored here.",
    "sort": 20,
    "title": "School Transportation Allotment Handbook",
    "read_on": "2026-12-13",
    "citation": "TEA School Transportation Allotment Handbook, effective beginning with the 2023-2024 school year"
   },
   {
    "id": "tc-547.701",
    "url": "https://statutes.capitol.texas.gov/Docs/TN/htm/TN.547.htm",
    "kind": "Statute",
    "read": "The four sections in full on the official statutes site, in a browser. 547.701 showed its last amendment as Acts 2025, 89th Leg., R.S., ch. 772 (S.B. 546), effective September 1, 2025. The rest of the chapter was not read.",
    "says": "Lamps, the stop arm, when warning lights are used, advertising, three-point seat belts and the one-time seat belt report, and that the Department's school bus rules are part of every district transportation contract.",
    "sort": 30,
    "title": "School bus equipment and the Department's rules",
    "read_on": "2026-12-13",
    "citation": "Tex. Transp. Code 547.701, 547.7011, 547.7012 and 547.7015"
   },
   {
    "id": "tc-521.022",
    "url": "https://statutes.capitol.texas.gov/Docs/TN/htm/TN.521.htm",
    "kind": "Statute",
    "read": "The section on the official statutes site, in a browser. Subsection (h)(1) was not read.",
    "says": "Who may drive a school bus: age, licence, the yearly physical and driving record check, the safety certificate and the criminal history check before hiring.",
    "sort": 31,
    "title": "Restrictions on operators of certain school buses",
    "read_on": "2026-12-13",
    "citation": "Tex. Transp. Code 521.022"
   },
   {
    "id": "tc-545",
    "url": "https://statutes.capitol.texas.gov/Docs/TN/htm/TN.545.htm",
    "kind": "Statute",
    "read": "The two sections in full on the official statutes site, in a browser. The chapter's sections on passing a stopped bus, school bus speed limits, the driver's seat belt and wireless devices were seen only in part and are not itemised.",
    "says": "The stop at a railroad crossing, the closed door, the design capacity, and no standing or sitting on the floor.",
    "sort": 32,
    "title": "Operating a school bus",
    "read_on": "2026-12-13",
    "citation": "Tex. Transp. Code 545.2535 and 545.426"
   },
   {
    "id": "tac-37-14",
    "url": "https://texas-sos.appianportalsgov.com/rules-and-meetings?interface=VIEW_TAC&part=1&title=37",
    "kind": "Regulation",
    "read": "Sections 14.11, 14.12, 14.14 and 14.35 in full on the Secretary of State's rules site, in a browser. The point tables of 14.14 are a picture on that site and were not read. Not read: 14.13, 14.31 to 14.34, 14.36, and subchapters A, D and E.",
    "says": "What a district checks before it employs a school bus driver and every year after, and how long the safety training certificate lasts. The chapter showed a review date of May 8, 2026.",
    "sort": 33,
    "title": "School bus safety standards (Department of Public Safety)",
    "read_on": "2026-12-13",
    "citation": "37 Tex. Admin. Code ch. 14"
   },
   {
    "id": "gaa-rates",
    "url": "https://www.lbb.texas.gov/",
    "kind": "Statute",
    "read": null,
    "says": "NOT READ. Educ. Code 48.151(c) and (g) say the rates are set here. Until a person confirms a rate with its year, no screen shows one.",
    "sort": 40,
    "title": "The rates for each mile",
    "read_on": null,
    "citation": "General Appropriations Act, transportation allotment rates"
   },
   {
    "id": "tec-29.003",
    "url": "https://statutes.capitol.texas.gov/Docs/ED/htm/ED.29.htm",
    "kind": "Statute",
    "read": null,
    "says": "NOT READ. Named by Educ. Code 48.151(b)(2).",
    "sort": 41,
    "title": "Eligibility for special education",
    "read_on": null,
    "citation": "Tex. Educ. Code 29.003"
   },
   {
    "id": "tec-22",
    "url": "https://statutes.capitol.texas.gov/Docs/ED/htm/ED.22.htm",
    "kind": "Statute",
    "read": null,
    "says": "NOT READ. Named by 37 Tex. Admin. Code 14.11 for a driver's criminal history record.",
    "sort": 42,
    "title": "Criminal history records of school employees",
    "read_on": null,
    "citation": "Tex. Educ. Code ch. 22"
   },
   {
    "id": "penal-49",
    "url": "https://statutes.capitol.texas.gov/Docs/PE/htm/PE.49.htm",
    "kind": "Statute",
    "read": null,
    "says": "NOT READ. Named by Transp. Code 521.022(d) and 37 Tex. Admin. Code 14.14(h) as the convictions that bar a driver for ten years.",
    "sort": 43,
    "title": "Intoxication offenses",
    "read_on": null,
    "citation": "Tex. Penal Code 49.04, 49.045, 49.07 and 49.08"
   },
   {
    "id": "usc-42-11434a",
    "url": "https://uscode.house.gov/",
    "kind": "Statute",
    "read": null,
    "says": "NOT READ. Named by Educ. Code 48.151(b)(1). The transportation federal law requires to a student's school of origin was not read either.",
    "sort": 44,
    "title": "Homeless children and youths: definitions",
    "read_on": null,
    "citation": "42 U.S.C. 11434a"
   },
   {
    "id": "cfr-49-391",
    "url": "https://www.ecfr.gov/current/title-49/part-391",
    "kind": "Regulation",
    "read": null,
    "says": "NOT READ. Named by 37 Tex. Admin. Code 14.12 as the standard for the yearly physical.",
    "sort": 45,
    "title": "Physical qualifications and the medical examination of drivers",
    "read_on": null,
    "citation": "49 CFR 391.41 and 391.43"
   },
   {
    "id": "federal-drivers",
    "url": "https://www.ecfr.gov/current/title-49",
    "kind": "Regulation",
    "read": null,
    "says": "NOT READ. No section is cited until it is read.",
    "sort": 46,
    "title": "Commercial drivers",
    "read_on": null,
    "citation": "Federal rules on commercial driver licences and on drug and alcohol testing"
   },
   {
    "id": "federal-plans",
    "url": "https://www.ecfr.gov/current/title-34",
    "kind": "Statute",
    "read": null,
    "says": "NOT READ. No section is cited until it is read. The TEA handbook, as guidance, describes a special-program rider by the student's plan.",
    "sort": 47,
    "title": "Transportation as a related service",
    "read_on": null,
    "citation": "Federal law on transportation written into a student's plan (special education and Section 504)"
   },
   {
    "id": "dps-bus-specs-2025",
    "url": "https://www.dps.texas.gov/sites/default/files/documents/schoolbus/txschoolbusspecs/2025txschoolbusspecs.pdf",
    "kind": "Agency guidance",
    "read": null,
    "says": "NOT READ. 37 Tex. Admin. Code ch. 14, subchapter D was not read either, so how these specifications bind a district is not confirmed.",
    "sort": 48,
    "title": "School bus specifications",
    "read_on": null,
    "citation": "Texas School Bus Specifications, 2025 (Department of Public Safety)"
   },
   {
    "id": "census-geocoder",
    "url": "https://geocoding.geo.census.gov/geocoder/Geocoding_Services_API.html",
    "kind": "Provider terms",
    "read": "The API documentation page, through a tool that summarised a copy stored on October 26, 2026. Not read word for word. The page states no terms of use and no rate limit; none was read elsewhere.",
    "says": "A public service for addresses in the United States that needs no key. Using it sends addresses to the Census Bureau.",
    "sort": 60,
    "title": "Census Geocoder",
    "read_on": "2026-12-13",
    "citation": "U.S. Census Bureau Geocoder, Geocoding Services API"
   },
   {
    "id": "nominatim-policy",
    "url": "https://operations.osmfoundation.org/policies/nominatim/",
    "kind": "Provider terms",
    "read": "The policy page, through a tool that summarised a copy stored on December 13, 2026. Not read word for word.",
    "says": "The free public service is for light use. A district that wants this geocoder runs its own copy.",
    "sort": 61,
    "title": "Nominatim public service",
    "read_on": "2026-12-13",
    "citation": "OpenStreetMap Foundation, Nominatim Usage Policy"
   },
   {
    "id": "google-maps-terms",
    "url": "https://cloud.google.com/maps-platform/terms/maps-service-terms",
    "kind": "Provider terms",
    "read": "The terms page in its Spanish edition (last modified October 15, 2026), through a tool that summarised a copy stored on October 26, 2026. Not read word for word and not read in English.",
    "says": "Google's geocoding and routing results may not be shown with a map that is not Google's, and coordinates from its geocoder may be kept only for a limited time. The open map of this stack and Google's results do not mix.",
    "sort": 62,
    "title": "Google Maps Platform",
    "read_on": "2026-12-13",
    "citation": "Google Maps Platform Service Specific Terms"
   }
  ],
  "not_read": 9,
  "requirements": [
   {
    "asks": "A regular eligible student lives two or more miles from the campus of regular attendance, measured along the shortest route that may be traveled on public roads, and is not classified as eligible for special education services; or is a homeless child or youth as federal law defines one.",
    "cite": "48.151(b)(1)",
    "code": "elig.two_miles",
    "kind": "Statute",
    "label": "Regular eligible student",
    "topic": "Who rides and funding",
    "source": "tec-48.151",
    "confirm": null,
    "citation": "Tex. Educ. Code 48.151"
   },
   {
    "asks": "A student who is eligible for special education services under Educ. Code 29.003 and who would be unable to attend classes without special transportation services.",
    "cite": "48.151(b)(2)",
    "code": "elig.special",
    "kind": "Statute",
    "label": "Eligible special education student",
    "topic": "Who rides and funding",
    "source": "tec-48.151",
    "confirm": "Section 29.003 was not read. The student's plan decides; the stack records what Student Records shows.",
    "citation": "Tex. Educ. Code 48.151"
   },
   {
    "asks": "The district is entitled to an allotment at a rate for each mile for each regular eligible student, set by the Legislature in the General Appropriations Act.",
    "cite": "48.151(c)",
    "code": "fund.rate",
    "kind": "Statute",
    "label": "The regular rate",
    "topic": "Who rides and funding",
    "source": "tec-48.151",
    "confirm": "The appropriations act was not read. A rate is a dated value a person confirms.",
    "citation": "Tex. Educ. Code 48.151"
   },
   {
    "asks": "A district may receive up to 10 percent more of its regular allotment for carrying children who live within two miles of their campus and would face hazardous traffic conditions or a high risk of violence if they walked.",
    "cite": "48.151(d)",
    "code": "fund.hazard",
    "kind": "Statute",
    "label": "Hazardous and high-risk areas",
    "topic": "Who rides and funding",
    "source": "tec-48.151",
    "confirm": null,
    "citation": "Tex. Educ. Code 48.151"
   },
   {
    "asks": "For that funding the board explains the hazardous traffic conditions or the risk of violence and identifies the specific areas. The subsection defines both terms and refers to law enforcement records for a high-risk area.",
    "cite": "48.151(d-1)",
    "code": "fund.hazard_board",
    "kind": "Statute",
    "label": "The board names the areas",
    "topic": "Who rides and funding",
    "source": "tec-48.151",
    "confirm": null,
    "citation": "Tex. Educ. Code 48.151"
   },
   {
    "asks": "A district may use that funding for a walking program for students in those areas, and reports the program's finances each semester.",
    "cite": "48.151(d-2)",
    "code": "fund.walking",
    "kind": "Statute",
    "label": "Walking programs",
    "topic": "Who rides and funding",
    "source": "tec-48.151",
    "confirm": "Only the outline of this subsection was noted. Read it before building a screen on it.",
    "citation": "Tex. Educ. Code 48.151"
   },
   {
    "asks": "Private or commercial transportation may be paid for eligible students in isolated areas or to avoid extreme hardship.",
    "cite": "48.151(e)",
    "code": "fund.private",
    "kind": "Statute",
    "label": "Private or commercial transportation",
    "topic": "Who rides and funding",
    "source": "tec-48.151",
    "confirm": "Only the outline of this subsection was noted, and the amounts are set elsewhere. The handbook, as guidance, says requests are decided case by case and inconvenience is not hardship.",
    "citation": "Tex. Educ. Code 48.151"
   },
   {
    "asks": "Transportation to another campus or site for a career and technology program is paid on the actual miles, at the district's official per-mile rate for extracurricular travel.",
    "cite": "48.151(f)",
    "code": "fund.cte",
    "kind": "Statute",
    "label": "Career and technology routes",
    "topic": "Who rides and funding",
    "source": "tec-48.151",
    "confirm": "The handbook's summary gave a different basis (the district's regular cost per mile for the year before). The two were not reconciled. Pause and confirm.",
    "citation": "Tex. Educ. Code 48.151"
   },
   {
    "asks": "The rate for special transportation is the regular rate plus $0.13, or a greater amount set by appropriation.",
    "cite": "48.151(g)",
    "code": "fund.special_rate",
    "kind": "Statute",
    "label": "The special rate",
    "topic": "Who rides and funding",
    "source": "tec-48.151",
    "confirm": "The appropriations act was not read. A rate is a dated value a person confirms.",
    "citation": "Tex. Educ. Code 48.151"
   },
   {
    "asks": "The allotment is used only to provide transportation services.",
    "cite": "48.151(h)",
    "code": "fund.use",
    "kind": "Statute",
    "label": "What the money is for",
    "topic": "Who rides and funding",
    "source": "tec-48.151",
    "confirm": null,
    "citation": "Tex. Educ. Code 48.151"
   },
   {
    "asks": "The allotment is not reduced because a student rides to or from a child-care facility or a grandparent's residence that the parent designated under Educ. Code 34.007.",
    "cite": "48.151(k)",
    "code": "fund.child_care",
    "kind": "Statute",
    "label": "Child-care and grandparent stops",
    "topic": "Who rides and funding",
    "source": "tec-48.151",
    "confirm": null,
    "citation": "Tex. Educ. Code 48.151"
   },
   {
    "asks": "A district may serve an eligible student with a bus pass or card for another transportation system.",
    "cite": "48.151(l)",
    "code": "fund.pass",
    "kind": "Statute",
    "label": "Bus passes",
    "topic": "Who rides and funding",
    "source": "tec-48.151",
    "confirm": "Only the outline of this subsection was noted. The handbook, as guidance, lists daily, weekly and monthly passes and says replacements are not paid.",
    "citation": "Tex. Educ. Code 48.151"
   },
   {
    "asks": "To report hazardous-area miles, a district sends the Texas Education Agency a policy its board adopted that explains the specific areas, before the school year. A request for a high-risk area includes law enforcement records. A walking program uses trained adults with background checks.",
    "cite": "61.1016(c) and (d)",
    "code": "hazard.policy",
    "kind": "Regulation",
    "label": "The hazardous area policy",
    "topic": "Who rides and funding",
    "source": "tac-19-61.1016",
    "confirm": "Read through a summary, not word for word. Confirm the rule's text and the date before relying on it.",
    "citation": "19 Tex. Admin. Code 61.1016"
   },
   {
    "asks": "The year's hazardous area miles are reported by August 1, on the Route Services Report.",
    "cite": "61.1016(d)",
    "code": "hazard.mileage",
    "kind": "Regulation",
    "label": "Hazardous area miles",
    "topic": "Reports and records",
    "source": "tac-19-61.1016",
    "confirm": "Read through a summary, not word for word. Confirm the date for the year in hand.",
    "citation": "19 Tex. Admin. Code 61.1016"
   },
   {
    "asks": "Hazardous area funding is limited to 10 percent of the district's two-or-more-mile service. Riders on a bus are paid at the regular rate; walking in a high-risk area is paid at $1.00 a mile.",
    "cite": "61.1016(e)",
    "code": "hazard.limit",
    "kind": "Regulation",
    "label": "The limit",
    "topic": "Who rides and funding",
    "source": "tac-19-61.1016",
    "confirm": "Read through a summary, not word for word. The dollar figure is not stored as a rate. Pause and confirm.",
    "citation": "19 Tex. Admin. Code 61.1016"
   },
   {
    "asks": "The Department of Public Safety, with the Texas Education Agency's advice, sets safety standards for school buses. A district meets or exceeds them. A district that does not is ineligible for the transportation allotment until the first anniversary of the day it began to comply.",
    "cite": "34.002",
    "code": "safety.standards",
    "kind": "Statute",
    "label": "Safety standards",
    "topic": "Buses and equipment",
    "source": "tec-34",
    "confirm": null,
    "citation": "Tex. Educ. Code ch. 34"
   },
   {
    "asks": "On a route with 10 or more students a district uses school buses or mass transit motor buses; passenger cars may carry fewer than 10. For a school activity, buses carry 15 or more students in one vehicle; passenger cars or passenger vans may carry fewer than 15. A car or van carries no more than it was designed for and each person is secured by a safety belt. A passenger van is built for 15 or fewer people, the driver included.",
    "cite": "34.003",
    "code": "vehicle.kinds",
    "kind": "Statute",
    "label": "Which vehicle for which trip",
    "topic": "Buses and equipment",
    "source": "tec-34",
    "confirm": null,
    "citation": "Tex. Educ. Code ch. 34"
   },
   {
    "asks": "A district may not let a child stand on a school bus or passenger van that is moving.",
    "cite": "34.004",
    "code": "road.no_standing_34",
    "kind": "Statute",
    "label": "No standing",
    "topic": "On the road",
    "source": "tec-34",
    "confirm": null,
    "citation": "Tex. Educ. Code ch. 34"
   },
   {
    "asks": "A board may establish and operate an economical public school transportation system. Its drivers are certified under the Department of Public Safety's standards.",
    "cite": "34.007(a)",
    "code": "system.board",
    "kind": "Statute",
    "label": "The board may run a system",
    "topic": "Who rides and funding",
    "source": "tec-34",
    "confirm": null,
    "citation": "Tex. Educ. Code ch. 34"
   },
   {
    "asks": "A parent may designate a child-care facility or a grandparent's residence, in place of the child's home, as the regular place to be picked up or dropped off, if it is an approved stop on an approved route.",
    "cite": "34.007(b)(2)",
    "code": "rider.designated_stop",
    "kind": "Statute",
    "label": "A child-care facility or a grandparent's home",
    "topic": "Who rides and funding",
    "source": "tec-34",
    "confirm": null,
    "citation": "Tex. Educ. Code ch. 34"
   },
   {
    "asks": "A board may contract for all or part of its transportation with a mass transit authority, a commercial transportation company or a juvenile board.",
    "cite": "34.008",
    "code": "system.contracts",
    "kind": "Statute",
    "label": "Contracts",
    "topic": "Who rides and funding",
    "source": "tec-34",
    "confirm": null,
    "citation": "Tex. Educ. Code ch. 34"
   },
   {
    "asks": "A board, or a county board running a countywide system, may contract with organizations outside the schools for the use of school buses, and may maintain and operate the buses under the contract. The commissioner sees that the cost of using school buses for anything other than taking students to and from school, such as an extracurricular activity, a field trip or carrying members of an organization outside the schools, is identified in the Public Education Information Management System (PEIMS).",
    "cite": "34.010",
    "code": "use.other",
    "kind": "Statute",
    "label": "Other uses of buses, and their cost",
    "topic": "Reports and records",
    "source": "tec-34",
    "confirm": null,
    "citation": "Tex. Educ. Code ch. 34"
   },
   {
    "asks": "The chapter provides for a program that teaches the proper use of seat belts on buses.",
    "cite": "34.012",
    "code": "belt.instruction",
    "kind": "Statute",
    "label": "Seat belt instruction",
    "topic": "Buses and equipment",
    "source": "tec-34",
    "confirm": "Who runs the program and what a district owes under it was not noted. Read the section before a screen cites it.",
    "citation": "Tex. Educ. Code ch. 34"
   },
   {
    "asks": "A district requires a student riding a bus to wear a seat belt if the bus is equipped with seat belts for all passengers.",
    "cite": "34.013",
    "code": "belt.wear",
    "kind": "Statute",
    "label": "Students wear seat belts",
    "topic": "On the road",
    "source": "tec-34",
    "confirm": null,
    "citation": "Tex. Educ. Code ch. 34"
   },
   {
    "asks": "A district reports each year to the Texas Education Agency the collisions its buses were in: the type of bus, whether it had seat belts and which kind, the students and adults involved, the number and kinds of injuries, and whether each injured person was wearing a belt. The agency publishes the reports.",
    "cite": "34.015",
    "code": "report.collisions",
    "kind": "Statute",
    "label": "The yearly collision report",
    "topic": "Reports and records",
    "source": "tec-34",
    "confirm": null,
    "citation": "Tex. Educ. Code ch. 34"
   },
   {
    "asks": "A school bus has a convex mirror and four alternately flashing red signal lamps that can be seen at 500 feet. It may have rooftop warning lamps and movable stop arms that meet the State's specifications; a stop arm is used only while the bus is stopped to load or unload.",
    "cite": "547.701(a) and (b)",
    "code": "bus.lamps",
    "kind": "Statute",
    "label": "Lamps, mirror and stop arm",
    "topic": "Buses and equipment",
    "source": "tc-547.701",
    "confirm": null,
    "citation": "Tex. Transp. Code 547.701, 547.7011, 547.7012 and 547.7015"
   },
   {
    "asks": "The driver turns on all flashing warning lights when stopping or stopped on a highway for students to board or leave. The lights are used only for that, or while stopped to hand food or technology equipment to a student or a parent.",
    "cite": "547.701(c) and (c-1)",
    "code": "road.warning_lights",
    "kind": "Statute",
    "label": "Warning lights",
    "topic": "On the road",
    "source": "tc-547.701",
    "confirm": null,
    "citation": "Tex. Transp. Code 547.701, 547.7011, 547.7012 and 547.7015"
   },
   {
    "asks": "A bus may not carry outside advertising that distracts from its safety warning equipment. A bus that does is out of service until it complies.",
    "cite": "547.701(d)",
    "code": "bus.advertising",
    "kind": "Statute",
    "label": "Advertising",
    "topic": "Buses and equipment",
    "source": "tc-547.701",
    "confirm": null,
    "citation": "Tex. Transp. Code 547.701, 547.7011, 547.7012 and 547.7015"
   },
   {
    "asks": "A bus a district operates or contracts for has a three-point seat belt for each passenger and the driver, unless the board determines that the district's budget does not permit buying a bus so equipped, or fitting belts would void the bus's warranty. Here a bus includes a school activity bus, a multifunction school activity bus and a school-chartered bus.",
    "cite": "547.701(e)",
    "code": "bus.three_point",
    "kind": "Statute",
    "label": "Three-point seat belts",
    "topic": "Buses and equipment",
    "source": "tc-547.701",
    "confirm": null,
    "citation": "Tex. Transp. Code 547.701, 547.7011, 547.7012 and 547.7015"
   },
   {
    "asks": "A board that makes that budget determination sends the Texas Education Agency, and presents at a public meeting, a report of how many of its buses have no seat belts, two-point belts and three-point belts, and the estimated cost of equipping the rest. It was due not later than the end of the 2025-2026 school year. The requirement expires January 1, 2028.",
    "cite": "547.701(f)",
    "code": "report.seat_belts_once",
    "kind": "Statute",
    "label": "The one-time seat belt report",
    "topic": "Reports and records",
    "source": "tc-547.701",
    "confirm": "Whether your board made the determination, and whether the report was presented and sent, is for a person to confirm. The stack reminds; it does not file.",
    "citation": "Tex. Transp. Code 547.701, 547.7011, 547.7012 and 547.7015"
   },
   {
    "asks": "A multifunction school activity bus may not be painted National School Bus Glossy Yellow.",
    "cite": "547.7012",
    "code": "bus.activity_colour",
    "kind": "Statute",
    "label": "Multifunction activity buses",
    "topic": "Buses and equipment",
    "source": "tc-547.701",
    "confirm": null,
    "citation": "Tex. Transp. Code 547.701, 547.7011, 547.7012 and 547.7015"
   },
   {
    "asks": "The Department of Public Safety adopts and enforces rules on the design, color, lighting, equipment, construction and operation of school buses a district owns, operates or contracts for. The rules bind each district, its officers, employees and contractors, and are part of any district transportation contract.",
    "cite": "547.7015",
    "code": "bus.department_rules",
    "kind": "Statute",
    "label": "The Department's rules",
    "topic": "Buses and equipment",
    "source": "tc-547.701",
    "confirm": "The rules themselves (37 Tex. Admin. Code ch. 14, subchapter D, and the 2025 specifications) were not read.",
    "citation": "Tex. Transp. Code 547.701, 547.7011, 547.7012 and 547.7015"
   },
   {
    "asks": "A person under 18 may not drive a school bus carrying students. A driver 18 or older holds the appropriate class of licence for the vehicle.",
    "cite": "521.022(a) and (b)",
    "code": "driver.age_licence",
    "kind": "Statute",
    "label": "Age and licence",
    "topic": "Drivers",
    "source": "tc-521.022",
    "confirm": null,
    "citation": "Tex. Transp. Code 521.022"
   },
   {
    "asks": "A driver meets the Department's mental and physical requirements and passes an examination each year.",
    "cite": "521.022(c)",
    "code": "driver.physical",
    "kind": "Statute",
    "label": "The yearly physical",
    "topic": "Drivers",
    "source": "tc-521.022",
    "confirm": "The federal standard the Department's rule points to (49 CFR 391.41 and 391.43) was not read.",
    "citation": "Tex. Transp. Code 521.022"
   },
   {
    "asks": "The driver's record is checked with the Department each year and is acceptable under the Department's minimum standards. It is not acceptable if the driver was convicted of one of four intoxication offenses within the ten years before the check.",
    "cite": "521.022(d)",
    "code": "driver.record",
    "kind": "Statute",
    "label": "The yearly driving record check",
    "topic": "Drivers",
    "source": "tc-521.022",
    "confirm": "The Penal Code sections named were not read.",
    "citation": "Tex. Transp. Code 521.022"
   },
   {
    "asks": "A driver is certified in school bus safety education or enrolled in the course. The card is valid for three years.",
    "cite": "521.022(e)",
    "code": "driver.certificate",
    "kind": "Statute",
    "label": "School bus safety education",
    "topic": "Drivers",
    "source": "tc-521.022",
    "confirm": null,
    "citation": "Tex. Transp. Code 521.022"
   },
   {
    "asks": "The employer obtains a criminal history record check before employing a driver. A felony, or a misdemeanor involving moral turpitude, bars employment unless the board or its designee approves it.",
    "cite": "521.022(f)",
    "code": "driver.criminal_history",
    "kind": "Statute",
    "label": "Criminal history before hiring",
    "topic": "Drivers",
    "source": "tc-521.022",
    "confirm": "Educ. Code ch. 22 was not read. Human Resource keeps the check; Transportation sees only whether a driver is cleared to drive.",
    "citation": "Tex. Transp. Code 521.022"
   },
   {
    "asks": "Before crossing a railroad track a school bus driver stops no closer than 15 feet and no farther than 50 feet from it, listens and looks both ways, and goes on only when it is safe. The section excepts tracks marked out of service and exempt crossings.",
    "cite": "545.2535",
    "code": "road.rail",
    "kind": "Statute",
    "label": "Railroad crossings",
    "topic": "On the road",
    "source": "tc-545",
    "confirm": null,
    "citation": "Tex. Transp. Code 545.2535 and 545.426"
   },
   {
    "asks": "A school bus is not driven with its door open or with more passengers than the manufacturer designed it for. The driver does not let a passenger stand, or sit on the floor or anywhere that is not a seat.",
    "cite": "545.426",
    "code": "road.door_capacity",
    "kind": "Statute",
    "label": "Door, capacity and seats",
    "topic": "On the road",
    "source": "tc-545",
    "confirm": null,
    "citation": "Tex. Transp. Code 545.2535 and 545.426"
   },
   {
    "asks": "A person is at least 18; holds a valid licence of the right class, with the endorsement a commercial licence needs, for the bus's weight and seats; meets the medical qualifications; keeps an acceptable driving record; keeps an acceptable criminal history record; and holds a valid Texas School Bus Driver Safety Training Certificate or an enrollment certificate.",
    "cite": "14.11",
    "code": "driver.qualifications",
    "kind": "Regulation",
    "label": "To be and stay a school bus driver",
    "topic": "Drivers",
    "source": "tac-37-14",
    "confirm": null,
    "citation": "37 Tex. Admin. Code ch. 14"
   },
   {
    "asks": "A driver has a physical examination each year under the federal standard and carries the original or a photographic copy of a valid medical examiner's certificate.",
    "cite": "14.12",
    "code": "driver.medical_card",
    "kind": "Regulation",
    "label": "The medical examiner's certificate",
    "topic": "Drivers",
    "source": "tac-37-14",
    "confirm": "The federal standard (49 CFR 391.41 and 391.43) was not read.",
    "citation": "37 Tex. Admin. Code ch. 14"
   },
   {
    "asks": "Before hiring, the applicant discloses violations in the last three years, serious traffic violations in the last ten and any suspension, and the employer asks the Department and other states for the complete driving record of the last seven years, keeping a note of its efforts where none is found. At least once every twelve months the employer asks for and reviews each driver's record.",
    "cite": "14.14(b) and (c)",
    "code": "driver.record_review",
    "kind": "Regulation",
    "label": "Driving record: before hiring and every twelve months",
    "topic": "Drivers",
    "source": "tac-37-14",
    "confirm": null,
    "citation": "37 Tex. Admin. Code ch. 14"
   },
   {
    "asks": "A driver with ten or more penalty points is ineligible to drive a school bus. Points are assigned from five tables by kind of violation or crash and count for three or ten years.",
    "cite": "14.14(d)",
    "code": "driver.points",
    "kind": "Regulation",
    "label": "Penalty points",
    "topic": "Drivers",
    "source": "tac-37-14",
    "confirm": "The five point tables are a picture on the rules site and were not read. The stack records the number a person enters from the Department's evaluation; it does not compute points.",
    "citation": "37 Tex. Admin. Code ch. 14"
   },
   {
    "asks": "A driver is disqualified while the licence is suspended or revoked, and tells the employer by the end of the next business day.",
    "cite": "14.14(g)",
    "code": "driver.notify",
    "kind": "Regulation",
    "label": "A suspended licence",
    "topic": "Drivers",
    "source": "tac-37-14",
    "confirm": null,
    "citation": "37 Tex. Admin. Code ch. 14"
   },
   {
    "asks": "A driver is disqualified for ten years after a conviction for one of four intoxication offenses, or after a licence suspension from an alcohol or drug enforcement contact.",
    "cite": "14.14(h)",
    "code": "driver.disqualified",
    "kind": "Regulation",
    "label": "Ten-year disqualification",
    "topic": "Drivers",
    "source": "tac-37-14",
    "confirm": "The Penal Code sections and Transp. Code 524.001 named by the rule were not read.",
    "citation": "37 Tex. Admin. Code ch. 14"
   },
   {
    "asks": "The certificate is valid for three years. A driver whose certificate has expired may not drive a school bus until recertified or holding an enrollment certificate. Recertifying within the 180 days before it expires renews it for three years from the expiration date. Within twelve months after it expires the recertification course is enough; after that the driver takes the first course again.",
    "cite": "14.35",
    "code": "driver.certificate_term",
    "kind": "Regulation",
    "label": "The safety training certificate",
    "topic": "Drivers",
    "source": "tac-37-14",
    "confirm": "Section 14.36 on the enrollment certificate was not read.",
    "citation": "37 Tex. Admin. Code ch. 14"
   },
   {
    "asks": "The agency counts as a special-program rider a student with a disability who requires specialized transportation, documented by the admission, review and dismissal committee in the student's program or in a Section 504 plan. Other riders are regular-program riders.",
    "cite": "Handbook, section 2.2",
    "code": "guide.special_rider",
    "kind": "Agency guidance",
    "label": "Special-program riders",
    "topic": "Who rides and funding",
    "source": "tea-handbook-2023",
    "confirm": "Guidance, read through a summary. The student's plan is the record; confirm against the handbook for the year in hand.",
    "citation": "TEA School Transportation Allotment Handbook, effective beginning with the 2023-2024 school year"
   },
   {
    "asks": "The agency asks that distance be measured reasonably accurately and consistently, by the shortest route on publicly maintained roads between a landmark at the campus and one at the residence. A district may set a stricter standard for who rides.",
    "cite": "Handbook, section 6.1",
    "code": "guide.distance",
    "kind": "Agency guidance",
    "label": "Measuring the two miles",
    "topic": "Who rides and funding",
    "source": "tea-handbook-2023",
    "confirm": "Guidance, read through a summary. An estimate is never enough to decide: a person confirms how the distance was measured.",
    "citation": "TEA School Transportation Allotment Handbook, effective beginning with the 2023-2024 school year"
   }
  ]
 },
 "tr_hazards": {
  "areas": [
   {
    "id": "b5adf370-2fff-4f4a-af4c-65f0d4958a73",
    "kind": "Hazardous traffic conditions",
    "name": "Sample Depot Street crossing",
    "shape": [
     [
      30.953,
      -97.019
     ],
     [
      30.953,
      -97.007
     ],
     [
      30.964,
      -97.007
     ],
     [
      30.964,
      -97.019
     ]
    ],
    "active": true,
    "counts": true,
    "policy": "bb3636df-b23b-4a6f-943f-c995c396ab95",
    "riders": 7,
    "why_not": null,
    "conditions": "Four lanes, no sidewalk and no signal at the crossing (sample data)",
    "policy_title": "Hazardous traffic areas (sample data)"
   }
  ],
  "kinds": [
   "Hazardous traffic conditions",
   "High risk of violence"
  ],
  "rules": [
   {
    "asks": "A district may receive up to 10 percent more of its regular allotment for carrying children who live within two miles of their campus and would face hazardous traffic conditions or a high risk of violence if they walked.",
    "cite": "48.151(d)",
    "code": "fund.hazard",
    "label": "Hazardous and high-risk areas",
    "confirm": null,
    "citation": "Tex. Educ. Code 48.151"
   },
   {
    "asks": "For that funding the board explains the hazardous traffic conditions or the risk of violence and identifies the specific areas. The subsection defines both terms and refers to law enforcement records for a high-risk area.",
    "cite": "48.151(d-1)",
    "code": "fund.hazard_board",
    "label": "The board names the areas",
    "confirm": null,
    "citation": "Tex. Educ. Code 48.151"
   },
   {
    "asks": "To report hazardous-area miles, a district sends the Texas Education Agency a policy its board adopted that explains the specific areas, before the school year. A request for a high-risk area includes law enforcement records. A walking program uses trained adults with background checks.",
    "cite": "61.1016(c) and (d)",
    "code": "hazard.policy",
    "label": "The hazardous area policy",
    "confirm": "Read through a summary, not word for word. Confirm the rule's text and the date before relying on it.",
    "citation": "19 Tex. Admin. Code 61.1016"
   },
   {
    "asks": "The agency treats riders in a hazardous area as eligible from the date the board adopts the local policy.",
    "cite": "Handbook, section 6.2",
    "code": "guide.hazard_effective",
    "label": "When a hazardous area counts",
    "confirm": "Guidance, read through a summary. Confirm against the handbook for the year in hand.",
    "citation": "TEA School Transportation Allotment Handbook, effective beginning with the 2023-2024 school year"
   },
   {
    "asks": "Hazardous area funding is limited to 10 percent of the district's two-or-more-mile service. Riders on a bus are paid at the regular rate; walking in a high-risk area is paid at $1.00 a mile.",
    "cite": "61.1016(e)",
    "code": "hazard.limit",
    "label": "The limit",
    "confirm": "Read through a summary, not word for word. The dollar figure is not stored as a rate. Pause and confirm.",
    "citation": "19 Tex. Admin. Code 61.1016"
   }
  ],
  "sample": true,
  "allowed": true,
  "campuses": [
   {
    "id": "5c177c10-26a6-4a20-857d-1dcc6fc37897",
    "lat": 30.972,
    "lng": -97.022,
    "name": "Founders High (demo)",
    "set_at": "2026-12-16T19:54:46.156909+00:00",
    "set_by": "Sam Whitfield",
    "source": "Transportation",
    "landmark": "Front door flagpole (made up for the demo)"
   },
   {
    "id": "3e22d292-d863-4d8e-bede-7370fd9be136",
    "lat": 30.948,
    "lng": -97.024,
    "name": "Lakeview Middle (demo)",
    "set_at": "2026-12-16T19:54:46.156909+00:00",
    "set_by": "Sam Whitfield",
    "source": "Transportation",
    "landmark": "Bus loop entrance (made up for the demo)"
   },
   {
    "id": "e0f45087-6ff7-4915-ae84-98d89b0c02e9",
    "lat": 30.97,
    "lng": -97.002,
    "name": "Riverbend Elementary (demo)",
    "set_at": "2026-12-16T19:54:46.156909+00:00",
    "set_by": "Sam Whitfield",
    "source": "Transportation",
    "landmark": "Front door flagpole (made up for the demo)"
   }
  ],
  "policies": [
   {
    "id": "bb3636df-b23b-4a6f-943f-c995c396ab95",
    "mine": true,
    "areas": 1,
    "state": "Confirmed",
    "title": "Hazardous traffic areas (sample data)",
    "kept_at": "Made-up board meeting, item 7 (sample data)",
    "ended_on": null,
    "adopted_on": "2026-05-30",
    "recorded_at": "2026-06-04T19:54:46.156909+00:00",
    "recorded_by": "Sam Whitfield",
    "confirmed_at": "2026-06-09T19:54:46.156909+00:00",
    "confirmed_by": "Lena Okafor"
   }
  ],
  "can_route": true,
  "can_write": true,
  "to_review": 0,
  "can_confirm": false
 },
 "tr_special": {
  "day": "2026-12-16",
  "runs": [],
  "plans": [
   "Special education",
   "Section 504"
  ],
  "people": [
   {
    "id": "e2000000-0000-0000-0000-000000000012",
    "name": "Devon Marsh",
    "title": "Bus Driver"
   },
   {
    "id": "e2000000-0000-0000-0000-000000000013",
    "name": "Hana Kowalski",
    "title": "Bus Driver"
   },
   {
    "id": "e2000000-0000-0000-0000-000000000001",
    "name": "Lena Okafor",
    "title": "Director of Transportation"
   },
   {
    "id": "e2000000-0000-0000-0000-000000000015",
    "name": "Mia Torres",
    "title": "Bus Aide"
   },
   {
    "id": "e2000000-0000-0000-0000-000000000014",
    "name": "Otis Bell",
    "title": "Bus Driver"
   },
   {
    "id": "e2000000-0000-0000-0000-000000000011",
    "name": "Ruth Castillo",
    "title": "Bus Driver"
   },
   {
    "id": "e2000000-0000-0000-0000-000000000002",
    "name": "Sam Whitfield",
    "title": "Routing Specialist"
   }
  ],
  "riders": [
   {
    "name": "Silas Walsh",
    "runs": [],
    "rider": "4dba0bd6-2c06-4c3c-8583-1e161db81b2b",
    "since": "2026-11-26",
    "sample": true,
    "campus_name": "Riverbend Elementary (demo)"
   }
  ],
  "allowed": true,
  "all_runs": [
   {
    "id": "da334e31-c32d-47d1-ae3d-9bb4afd11f64",
    "aide": null,
    "name": "Founders north, afternoon"
   },
   {
    "id": "41fbfc1b-5f3a-4fd7-85ab-1a981d2331ba",
    "aide": null,
    "name": "Founders north, morning"
   },
   {
    "id": "ab00e601-f67c-4b12-8f5b-b20e855f569c",
    "aide": null,
    "name": "Lakeview south, afternoon"
   },
   {
    "id": "d21dc95f-7fc9-4c6e-ab93-1dfcbd821bbb",
    "aide": null,
    "name": "Lakeview south, morning"
   },
   {
    "id": "f6d11c4a-a56c-493b-88a7-6241d62e90ea",
    "aide": null,
    "name": "Riverbend north, afternoon"
   },
   {
    "id": "0ae98df1-1236-45b6-9b47-628b91d7eb1a",
    "aide": "Mia Torres",
    "name": "Riverbend north, morning"
   },
   {
    "id": "121e27f7-bbf0-4043-b929-e0974fdb7593",
    "aide": null,
    "name": "Riverbend south, afternoon"
   },
   {
    "id": "4ec4cde0-aa38-4345-9aa8-6e639bcf0425",
    "aide": null,
    "name": "Riverbend south, morning"
   }
  ],
  "restraints": [
   "Car seat",
   "Safety vest",
   "Other restraint"
  ]
 },
 "tr_incidents": {
  "runs": [
   {
    "id": "da334e31-c32d-47d1-ae3d-9bb4afd11f64",
    "bus": "103",
    "name": "Founders north, afternoon"
   },
   {
    "id": "41fbfc1b-5f3a-4fd7-85ab-1a981d2331ba",
    "bus": "103",
    "name": "Founders north, morning"
   },
   {
    "id": "ab00e601-f67c-4b12-8f5b-b20e855f569c",
    "bus": "102",
    "name": "Lakeview south, afternoon"
   },
   {
    "id": "d21dc95f-7fc9-4c6e-ab93-1dfcbd821bbb",
    "bus": "102",
    "name": "Lakeview south, morning"
   },
   {
    "id": "f6d11c4a-a56c-493b-88a7-6241d62e90ea",
    "bus": "101",
    "name": "Riverbend north, afternoon"
   },
   {
    "id": "0ae98df1-1236-45b6-9b47-628b91d7eb1a",
    "bus": "101",
    "name": "Riverbend north, morning"
   },
   {
    "id": "121e27f7-bbf0-4043-b929-e0974fdb7593",
    "bus": "104",
    "name": "Riverbend south, afternoon"
   },
   {
    "id": "4ec4cde0-aa38-4345-9aa8-6e639bcf0425",
    "bus": "104",
    "name": "Riverbend south, morning"
   }
  ],
  "buses": [
   {
    "id": "a860f10a-b4fb-447e-87e1-7ad9661fb9bc",
    "number": "101"
   },
   {
    "id": "dbc13f0f-1e93-4da0-a922-a9d5e79ee894",
    "number": "102"
   },
   {
    "id": "181ef2b1-cfd6-4678-942f-c195591add47",
    "number": "103"
   },
   {
    "id": "9335a5a8-aee4-4c87-91ed-06068934c40c",
    "number": "104"
   },
   {
    "id": "fae0c641-1840-4418-99ba-07045a2d05d9",
    "number": "105"
   },
   {
    "id": "05d60c20-fca3-4548-b133-e0368549e057",
    "number": "A1"
   }
  ],
  "kinds": [
   "Student behavior",
   "Injury",
   "Medical",
   "Collision",
   "Equipment",
   "Other"
  ],
  "office": true,
  "allowed": true,
  "incidents": [
   {
    "at": "2026-12-15T21:40:00+00:00",
    "id": "1b3c5986-92d9-4308-b94c-9a7dc859b7f4",
    "bus": "101",
    "run": "Riverbend north, afternoon",
    "kind": "Student behavior",
    "number": "TI-1",
    "sample": true,
    "status": "Referred",
    "to_file": 1,
    "students": 1,
    "collision": null
   },
   {
    "at": "2026-12-15T13:10:00+00:00",
    "id": "78df7514-d29b-45e4-a51a-831b381800f3",
    "bus": "102",
    "run": null,
    "kind": "Collision",
    "number": "TI-2",
    "sample": true,
    "status": "Open",
    "to_file": 0,
    "students": 0,
    "collision": "Complete"
   }
  ]
 },
 "tr_drills": {
  "rule": "The rule for bus evacuation drills (Education Code 34.0021) was not read: it was not on the official page. This is the district's own record, and the district decides how often.",
  "drills": [
   {
    "by": "Sam Whitfield",
    "id": "a69d5302-7254-43a6-88ce-9c957326fa3c",
    "bus": "101",
    "day": "2026-12-15",
    "run": "Riverbend north, morning",
    "note": "Sample data: rear door, everyone off in under two minutes.",
    "riders": 18,
    "sample": true
   }
  ],
  "office": true,
  "allowed": true,
  "runs_without": [
   "Founders north, afternoon",
   "Founders north, morning",
   "Lakeview south, afternoon",
   "Lakeview south, morning",
   "Riverbend north, afternoon",
   "Riverbend south, afternoon",
   "Riverbend south, morning"
  ]
 },
 "tr_route_services": {
  "rule": {
   "asks": "The Route Services Report is due August 1. For each route it gives the route service type (regular, special, career and technical, or private), the daily mileage on the route description, the number of days the route operated and the average daily ridership; the State's system works out total miles from the daily mileage. Hazardous-area service is reported together with two-or-more-mile service. Bus passes are reported by month in the regular program section, with the number bought and the cost of each. Route days are the days the route ran, plus missed instructional days the TEA State Waivers Unit approved while the route was in service and approved staff development days, and never more than 180. A route for a single student leaves out a day it did not run.",
   "cite": "Handbook, section 4.2",
   "label": "Route Services Report",
   "confirm": "Guidance, read through quoted excerpts of a stored copy of the handbook. A deadline is a dated value a person confirms. The stack prepares a worksheet; a person files in the State's system.",
   "citation": "TEA School Transportation Allotment Handbook, effective beginning with the 2023-2024 school year"
  },
  "says": "Worksheets from this year's records, for a person to carry into the State's system. The system does not file. Every figure here, cost per mile and per rider included, is worked out from the records: check before using. Pause and confirm marks what a person still has to say.",
  "year": {
   "id": "da000000-0000-0000-0000-000000000001",
   "name": "2026-27",
   "status": "Current",
   "ends_on": "2027-05-27",
   "starts_on": "2026-08-13"
  },
  "routes": [
   {
    "adr": 12.5,
    "days": 38,
    "name": "Route 1, Riverbend north",
    "looks": [
     "8 riders' eligibility is not confirmed yet."
    ],
    "miles": 931,
    "route": "34a6c691-fa7e-4f4f-8d9f-659c43c1e556",
    "active": true,
    "counts": [
     {
      "id": "ae990dc1-3277-46e3-8e33-59c272a25d21",
      "riders": 12,
      "counted_on": "2026-09-01"
     },
     {
      "id": "e8320f55-7ad0-45ef-9fc2-968baf96b470",
      "riders": 13,
      "counted_on": "2026-10-01"
     }
    ],
    "riders": 14,
    "sample": true,
    "service": "Regular",
    "adr_state": "Worked out",
    "daily_miles": 24.5,
    "eligibility": {
     "other": 2,
     "waiting": 8,
     "confirmed": 4
    },
    "waiver_days": 0,
    "days_counted": 38,
    "on_two_routes": 0,
    "service_state": "Confirmed"
   },
   {
    "adr": 14.5,
    "days": 38,
    "name": "Route 2, Lakeview south",
    "looks": [
     "9 riders' eligibility is not confirmed yet."
    ],
    "miles": 1159,
    "route": "ee9e5067-0319-4ee1-8ddb-8dd9814d6444",
    "active": true,
    "counts": [
     {
      "id": "6b24053a-e32a-4d0e-b2d4-9fc20b98d75b",
      "riders": 14,
      "counted_on": "2026-09-01"
     },
     {
      "id": "3c4582bd-adac-4ec3-ae09-bc3b974b0592",
      "riders": 15,
      "counted_on": "2026-10-01"
     }
    ],
    "riders": 16,
    "sample": true,
    "service": "Regular",
    "adr_state": "Worked out",
    "daily_miles": 30.5,
    "eligibility": {
     "other": 3,
     "waiting": 9,
     "confirmed": 4
    },
    "waiver_days": 0,
    "days_counted": 38,
    "on_two_routes": 0,
    "service_state": "Confirmed"
   },
   {
    "adr": 19.5,
    "days": 38,
    "name": "Route 3, Founders north",
    "looks": [
     "12 riders' eligibility is not confirmed yet."
    ],
    "miles": 1387,
    "route": "eddb0584-a73d-4beb-99e1-722c666191a0",
    "active": true,
    "counts": [
     {
      "id": "575b00bd-6d7a-45f7-b4fe-311d0a9b263a",
      "riders": 19,
      "counted_on": "2026-09-01"
     },
     {
      "id": "d30cbfb8-34cb-49af-b1e3-ddd20d2c3675",
      "riders": 20,
      "counted_on": "2026-10-01"
     }
    ],
    "riders": 21,
    "sample": true,
    "service": "Regular",
    "adr_state": "Worked out",
    "daily_miles": 36.5,
    "eligibility": {
     "other": 4,
     "waiting": 12,
     "confirmed": 5
    },
    "waiver_days": 0,
    "days_counted": 38,
    "on_two_routes": 0,
    "service_state": "Confirmed"
   },
   {
    "adr": null,
    "days": 0,
    "name": "Route 4, Riverbend south",
    "looks": [
     "Say the route's service: Regular, Special, Career and technical, or Private.",
     "Enter the daily miles from the route's turn-by-turn description.",
     "Enter official counts from two different months."
    ],
    "miles": null,
    "route": "6b1f534d-480b-489f-b64a-32d9c1638609",
    "active": true,
    "counts": [],
    "riders": 0,
    "sample": true,
    "service": null,
    "adr_state": "Pause and confirm",
    "daily_miles": null,
    "eligibility": {
     "other": 0,
     "waiting": 0,
     "confirmed": 0
    },
    "waiver_days": 0,
    "days_counted": 0,
    "on_two_routes": 0,
    "service_state": "Pause and confirm"
   }
  ],
  "totals": {
   "adr": 46.5,
   "days": 114,
   "miles": 3477,
   "routes": 4,
   "waiting": 4
  },
  "allowed": true,
  "bus_passes": [
   {
    "id": "a88802f1-4281-4305-bec8-36ab1174244f",
    "month": "2026-09-01",
    "total": 300,
    "passes": 12,
    "cost_each": 25
   }
  ],
  "can_manage": true,
  "counts_rule": {
   "asks": "Official rider counts are taken in at least two months. Average daily ridership for a route is the two counts, or the two highest, from different months, added and divided by two. A student is counted on no more than one route.",
   "cite": "Handbook, sections 6.5 and 6.6",
   "label": "Average daily ridership",
   "confirm": "Guidance, read through quoted excerpts of a stored copy of the handbook. Confirm how counts are taken for the year in hand.",
   "citation": "TEA School Transportation Allotment Handbook, effective beginning with the 2023-2024 school year"
  },
  "waiver_days": []
 },
 "tr_operations": {
  "rule": {
   "asks": "The Operations Report is due December 1. It gives the actual cost of student transportation by object: 6100 salaries and benefits, 6200 purchased and contracted services, 6300 supplies and materials, 6400 depreciation and other operating expenses, 6500 debt service, with the costs of each program (regular and special). Miles fall into four groups: route-related, extracurricular and cocurricular, non-school organizations, and other use, each rounded to the nearest whole mile and split between the regular and special programs. Odometer readings are taken at the beginning and the end of the year; route-related miles may be found by tracking the other three groups. A reasonable estimate is allowed only in an extraordinary case, with the method kept. Vehicles are counted by type (Type A, B, C or D school bus, passenger car, passenger van, motor bus or activity bus) and by program.",
   "cite": "Handbook, section 4.3",
   "label": "Operations Report",
   "confirm": "Guidance, read through quoted excerpts of a stored copy of the handbook. A deadline is a dated value a person confirms. The stack prepares a worksheet; a person files in the State's system.",
   "citation": "TEA School Transportation Allotment Handbook, effective beginning with the 2023-2024 school year"
  },
  "says": "Worksheets from this year's records, for a person to carry into the State's system. The system does not file. Every figure here, cost per mile and per rider included, is worked out from the records: check before using. Pause and confirm marks what a person still has to say.",
  "year": {
   "id": "da000000-0000-0000-0000-000000000001",
   "name": "2026-27",
   "status": "Current",
   "ends_on": "2027-05-27",
   "starts_on": "2026-08-13"
  },
  "costs": {
   "to": "2027-06-30",
   "from": "2026-07-01",
   "total": 0,
   "by_object": [
    {
     "code": "6100",
     "name": "Salaries and benefits",
     "amount": 0
    },
    {
     "code": "6200",
     "name": "Purchased and contracted services",
     "amount": 0
    },
    {
     "code": "6300",
     "name": "Supplies and materials",
     "amount": 0
    },
    {
     "code": "6400",
     "name": "Depreciation and other operating expenses",
     "amount": 0
    },
    {
     "code": "6500",
     "name": "Debt service",
     "amount": 0
    }
   ],
   "by_program": [],
   "special_suggested": 0
  },
  "fleet": [
   {
    "regular": 1,
    "special": 0,
    "category": "Motor bus or activity bus",
    "not_said": 0
   },
   {
    "regular": 5,
    "special": 0,
    "category": "Type not said",
    "not_said": 0
   }
  ],
  "looks": [],
  "miles": {
   "other": 140,
   "total": 60120,
   "trips": 0,
   "entries": [
    {
     "id": "46d91f5e-3010-4313-bbb8-7a2158223d68",
     "group": "Other use",
     "miles": 140,
     "method": "Sample data: odometer readings before and after each driver training run.",
     "entered_by": "Sam Whitfield"
    }
   ],
   "non_school": 0,
   "route_related": 59980,
   "route_description": {
    "Regular": 3477
   }
  },
  "allowed": true,
  "per_mile": 0,
  "vehicles": [
   {
    "end": 59020,
    "kind": "School bus",
    "begin": 49000,
    "label": "Bus 101",
    "looks": [
     "Say the bus's type, A to D."
    ],
    "miles": 10020,
    "sample": true,
    "status": "In service",
    "program": "Regular",
    "vehicle": "a860f10a-b4fb-447e-87e1-7ad9661fb9bc",
    "category": null,
    "program_state": "Confirmed",
    "category_state": "Pause and confirm"
   },
   {
    "end": 68020,
    "kind": "School bus",
    "begin": 58000,
    "label": "Bus 102",
    "looks": [
     "Say the bus's type, A to D."
    ],
    "miles": 10020,
    "sample": true,
    "status": "In service",
    "program": "Regular",
    "vehicle": "dbc13f0f-1e93-4da0-a922-a9d5e79ee894",
    "category": null,
    "program_state": "Confirmed",
    "category_state": "Pause and confirm"
   },
   {
    "end": 77020,
    "kind": "School bus",
    "begin": 67000,
    "label": "Bus 103",
    "looks": [
     "Say the bus's type, A to D."
    ],
    "miles": 10020,
    "sample": true,
    "status": "In service",
    "program": "Regular",
    "vehicle": "181ef2b1-cfd6-4678-942f-c195591add47",
    "category": null,
    "program_state": "Confirmed",
    "category_state": "Pause and confirm"
   },
   {
    "end": 86020,
    "kind": "School bus",
    "begin": 76000,
    "label": "Bus 104",
    "looks": [
     "Say the bus's type, A to D."
    ],
    "miles": 10020,
    "sample": true,
    "status": "In service",
    "program": "Regular",
    "vehicle": "9335a5a8-aee4-4c87-91ed-06068934c40c",
    "category": null,
    "program_state": "Confirmed",
    "category_state": "Pause and confirm"
   },
   {
    "end": 95020,
    "kind": "School bus",
    "begin": 85000,
    "label": "Bus 105",
    "looks": [
     "Say the bus's type, A to D."
    ],
    "miles": 10020,
    "sample": true,
    "status": "Out of service",
    "program": "Regular",
    "vehicle": "fae0c641-1840-4418-99ba-07045a2d05d9",
    "category": null,
    "program_state": "Confirmed",
    "category_state": "Pause and confirm"
   },
   {
    "end": 104020,
    "kind": "School activity bus",
    "begin": 94000,
    "label": "Bus A1",
    "looks": [],
    "miles": 10020,
    "sample": true,
    "status": "In service",
    "program": "Regular",
    "vehicle": "05d60c20-fca3-4548-b133-e0368549e057",
    "category": "Motor bus or activity bus",
    "program_state": "Confirmed",
    "category_state": "Suggested"
   }
  ],
  "per_rider": 0,
  "can_manage": true,
  "special_per_mile": null
 },
 "tr_reports": {
  "says": "Worksheets from this year's records, for a person to carry into the State's system. The system does not file. Every figure here, cost per mile and per rider included, is worked out from the records: check before using. Pause and confirm marks what a person still has to say.",
  "year": {
   "id": "da000000-0000-0000-0000-000000000001",
   "name": "2026-27",
   "status": "Current",
   "ends_on": "2027-05-27",
   "starts_on": "2026-08-13"
  },
  "dates": [
   {
    "id": "b9663efd-3dd4-4254-bacf-dbe1b57b0494",
    "basis": "Sample data: a made-up due date for the demo, not one the State set.",
    "state": "Confirmed",
    "due_on": "2026-12-30",
    "report": "Operations Report",
    "filed_by": null,
    "filed_on": null,
    "filed_note": null,
    "remind_days": 30,
    "confirmed_at": "2026-12-16T19:54:46.675765+00:00",
    "confirmed_by": "Sam Whitfield"
   },
   {
    "due": "August 1",
    "rule": {
     "asks": "The Route Services Report is due August 1. For each route it gives the route service type (regular, special, career and technical, or private), the daily mileage on the route description, the number of days the route operated and the average daily ridership; the State's system works out total miles from the daily mileage. Hazardous-area service is reported together with two-or-more-mile service. Bus passes are reported by month in the regular program section, with the number bought and the cost of each. Route days are the days the route ran, plus missed instructional days the TEA State Waivers Unit approved while the route was in service and approved staff development days, and never more than 180. A route for a single student leaves out a day it did not run.",
     "cite": "Handbook, section 4.2",
     "label": "Route Services Report",
     "confirm": "Guidance, read through quoted excerpts of a stored copy of the handbook. A deadline is a dated value a person confirms. The stack prepares a worksheet; a person files in the State's system.",
     "citation": "TEA School Transportation Allotment Handbook, effective beginning with the 2023-2024 school year"
    },
    "state": "Pause and confirm",
    "report": "Route Services Report"
   }
  ],
  "years": [
   {
    "id": "da000000-0000-0000-0000-000000000002",
    "name": "2027-28",
    "status": "Planning",
    "ends_on": "2028-05-25",
    "starts_on": "2027-08-12"
   },
   {
    "id": "da000000-0000-0000-0000-000000000001",
    "name": "2026-27",
    "status": "Current",
    "ends_on": "2027-05-27",
    "starts_on": "2026-08-13"
   }
  ],
  "allowed": true,
  "can_manage": true
 },
 "tr_records_kept": {
  "says": "How Transportation's records are kept, from TSLAC Schedule SD, items SD3500 and SD3300. No destruction date is set here, and any destruction needs a person's approval in Core. A district may keep records longer, never shorter (Loc. Gov't Code §203.042). Not legal advice; no attorney has reviewed these readings.",
  "allowed": true,
  "records": [
   {
    "note": "Vehicle master record. LA: kept for as long as it has value; no date is computed.",
    "what": "A vehicle: its description, numbers and history",
    "title": "SCHOOL TRANSPORTATION COST AND MAINTENANCE RECORDS",
    "period": "LA.",
    "record": "vehicle",
    "series": "SD3500-07a",
    "automatic": true,
    "classified": 6
   },
   {
    "note": "Daily activity report: 2 years from its day.",
    "what": "A pre-trip or post-trip inspection",
    "title": "SCHOOL TRANSPORTATION COST AND MAINTENANCE RECORDS",
    "period": "2 years.",
    "record": "inspection",
    "series": "SD3500-07c",
    "automatic": true,
    "classified": 1
   },
   {
    "note": "Daily activity report: 2 years from its day.",
    "what": "An odometer or fuel reading",
    "title": "SCHOOL TRANSPORTATION COST AND MAINTENANCE RECORDS",
    "period": "2 years.",
    "record": "reading",
    "series": "SD3500-07c",
    "automatic": true,
    "classified": 12
   },
   {
    "note": "School bus usage report: 2 years from the day it returned. A trip that was denied or cancelled is not one.",
    "what": "A completed field trip or extracurricular trip",
    "title": "SCHOOL TRANSPORTATION COST AND MAINTENANCE RECORDS",
    "period": "2 years.",
    "record": "trip",
    "series": "SD3500-07d",
    "automatic": true,
    "classified": 0
   },
   {
    "note": "Eligible rider documentation (lists of riders by route): 3 years from the last day it was in force.",
    "what": "A rider's assignment to a run and stop, once it ends",
    "title": "ELIGIBLE RIDER DOCUMENTATION",
    "period": "3 years.",
    "record": "assignment",
    "series": "SD3500-04",
    "automatic": true,
    "classified": 0
   },
   {
    "note": "Source for the ridership sections of the State reports: 3 years from the count.",
    "what": "A count of riders on a route",
    "title": "ELIGIBLE RIDER DOCUMENTATION",
    "period": "3 years.",
    "record": "rider_count",
    "series": "SD3500-04",
    "automatic": true,
    "classified": 6
   },
   {
    "note": "Route description: US + 3 years. The date a route is superseded is not recorded, so a person classifies it.",
    "what": "A route and its runs, stops and times",
    "title": "ROUTE DESCRIPTIONS",
    "period": "US + 3 years.",
    "record": "route",
    "series": "SD3500-06",
    "automatic": false,
    "classified": 0
   },
   {
    "note": "Accident report, when a student was hurt; a compound period. A person classifies it.",
    "what": "A bus collision",
    "title": "ACCIDENT REPORTS",
    "period": "Date minor reaches majority age + 3 years, if no claim filed; 3 years after settlement or denial of claim if a claim is filed, whichever applicable.",
    "record": "collision",
    "series": "SD3300-01",
    "automatic": false,
    "classified": 0
   },
   {
    "note": "Classified by a person, by what happened: a student's discipline or an accident follows that record's series.",
    "what": "A bus incident",
    "title": null,
    "period": null,
    "record": "incident",
    "series": "A person classifies it",
    "automatic": false,
    "classified": null
   },
   {
    "note": "The report itself is in the State's system: keep the copy filed there under SD3500-05 (Route Services, 3 years) or SD3500-07e (Operations, FE + 5 years).",
    "what": "That a State report was filed",
    "title": null,
    "period": null,
    "record": "report",
    "series": "A person classifies it",
    "automatic": false,
    "classified": null
   },
   {
    "note": "No transportation series describes it. The nearest is Transitory information (GR1000-50), which is AV: the district sets the period in writing. Until then the district's days setting (30 to start) applies, and readings are kept while a legal hold is on.",
    "what": "A GPS reading",
    "title": null,
    "period": null,
    "record": "position",
    "series": "A person classifies it",
    "automatic": false,
    "classified": null
   }
  ],
  "positions": "GPS readings follow no transportation series. The nearest is Transitory information (GR1000-50), which is AV: the district sets the period in writing. Until it does, readings are deleted after the district's days setting, and kept while a legal hold is on."
 },
 "tr_eligibility_check": {
  "areas": [
   {
    "id": "b5adf370-2fff-4f4a-af4c-65f0d4958a73",
    "kind": "Hazardous traffic conditions",
    "name": "Sample Depot Street crossing",
    "counts": true,
    "policy": "Hazardous traffic areas (sample data)",
    "why_not": null
   }
  ],
  "rider": "f3e44e64-012e-4723-82bd-19640a887dde",
  "rules": [
   {
    "asks": "A regular eligible student lives two or more miles from the campus of regular attendance, measured along the shortest route that may be traveled on public roads, and is not classified as eligible for special education services; or is a homeless child or youth as federal law defines one.",
    "cite": "48.151(b)(1)",
    "code": "elig.two_miles",
    "label": "Regular eligible student",
    "confirm": null,
    "citation": "Tex. Educ. Code 48.151"
   },
   {
    "asks": "The agency asks that distance be measured reasonably accurately and consistently, by the shortest route on publicly maintained roads between a landmark at the campus and one at the residence. A district may set a stricter standard for who rides.",
    "cite": "Handbook, section 6.1",
    "code": "guide.distance",
    "label": "Measuring the two miles",
    "confirm": "Guidance, read through a summary. An estimate is never enough to decide: a person confirms how the distance was measured.",
    "citation": "TEA School Transportation Allotment Handbook, effective beginning with the 2023-2024 school year"
   },
   {
    "asks": "A district may receive up to 10 percent more of its regular allotment for carrying children who live within two miles of their campus and would face hazardous traffic conditions or a high risk of violence if they walked.",
    "cite": "48.151(d)",
    "code": "fund.hazard",
    "label": "Hazardous and high-risk areas",
    "confirm": null,
    "citation": "Tex. Educ. Code 48.151"
   },
   {
    "asks": "For that funding the board explains the hazardous traffic conditions or the risk of violence and identifies the specific areas. The subsection defines both terms and refers to law enforcement records for a high-risk area.",
    "cite": "48.151(d-1)",
    "code": "fund.hazard_board",
    "label": "The board names the areas",
    "confirm": null,
    "citation": "Tex. Educ. Code 48.151"
   },
   {
    "asks": "The agency treats riders in a hazardous area as eligible from the date the board adopts the local policy.",
    "cite": "Handbook, section 6.2",
    "code": "guide.hazard_effective",
    "label": "When a hazardous area counts",
    "confirm": "Guidance, read through a summary. Confirm against the handbook for the year in hand.",
    "citation": "TEA School Transportation Allotment Handbook, effective beginning with the 2023-2024 school year"
   }
  ],
  "checks": [
   {
    "ok": true,
    "name": "Home point",
    "text": "A home point is on record (made up for the demo). It is not shown here."
   },
   {
    "ok": true,
    "name": "Campus point",
    "text": "Founders High (demo) is measured to at the landmark Transportation set: Front door flagpole (made up for the demo)."
   },
   {
    "ok": true,
    "name": "Distance",
    "text": "The record shows 1.30 miles, measured on a map by a person, recorded by Sam Whitfield on December 16, 2026."
   },
   {
    "ok": true,
    "name": "Record and estimate",
    "text": "The record (1.30 miles) and the built-in estimate (1.25) are close."
   },
   {
    "ok": true,
    "name": "Hazardous area",
    "text": "Sample Depot Street crossing, named in \"Hazardous traffic areas (sample data)\", which the board adopted on May 30, 2026. Confirmed against the board's record by Lena Okafor."
   },
   {
    "ok": true,
    "name": "Home point and the area",
    "text": "The home point is inside the area as drawn."
   },
   {
    "ok": true,
    "name": "Measuring standard",
    "text": "The district measures: From the landmark at the campus to the end of the driveway, along public roads (sample data)."
   },
   {
    "ok": null,
    "name": "Confirmed by a second person",
    "text": "It waits for a Manager or above who did not record it."
   }
  ],
  "record": {
   "area": {
    "id": "b5adf370-2fff-4f4a-af4c-65f0d4958a73",
    "name": "Sample Depot Street crossing"
   },
   "note": "Crossing at Sample Depot Street (sample data)",
   "basis": null,
   "state": "Pause and confirm",
   "detail": null,
   "category": "Hazardous area",
   "distance": 1.3,
   "recorded_at": "2026-12-16T19:54:46.156909+00:00",
   "recorded_by": "Sam Whitfield",
   "confirmed_at": null,
   "confirmed_by": null,
   "measured_how": "Measured on a map by a person"
  },
  "allowed": true,
  "estimate": {
   "how": "Built-in estimate",
   "miles": 1.25,
   "factor": 1.3,
   "estimate": true,
   "provider": "builtin",
   "straight_miles": 0.96
  },
  "has_home": true,
  "measures": [
   "Measured on a map by a person",
   "Driven and read from the odometer",
   "Built-in estimate"
  ],
  "standard": "From the landmark at the campus to the end of the driveway, along public roads (sample data).",
  "can_record": true,
  "categories": [
   "Two or more miles",
   "Hazardous area",
   "District choice",
   "Not eligible"
  ],
  "campus_name": "Founders High (demo)",
  "can_confirm": false,
  "estimate_note": null,
  "campus_has_point": true
 },
 "tr_rider_reveal": {
  "id": "9d2c6533-c0ec-44b7-bf39-1f8ad0715150",
  "name": "Abel Meyer",
  "stops": [
   {
    "at": "07:32",
    "run": "Riverbend north, morning",
    "stop": "Sample Oak Street at 4th",
    "direction": "To school"
   },
   {
    "at": "15:41",
    "run": "Riverbend north, afternoon",
    "stop": "Sample Oak Street at 4th",
    "direction": "From school"
   }
  ],
  "reason": null,
  "address": "183 Demo Street",
  "allowed": true,
  "home_lat": 30.976135,
  "home_lng": -97.017289,
  "home_source": "Made up for the demo",
  "address_note": null,
  "pickup_adults": [
   "Maya Meyer"
  ],
  "review_detail": null
 },
 "tr_scenarios": {
  "sample": true,
  "allowed": true,
  "scenarios": [
   {
    "id": "5e8d0742-fecf-44c8-b5fe-81986f55d9b2",
    "name": "Ease the Riverbend north run",
    "note": "Moves its last morning stop to the south run (sample data)",
    "runs": 8,
    "state": "Dry run",
    "created_at": "2026-12-16T19:54:46.421374+00:00",
    "created_by": "Sam Whitfield",
    "planned_on": "2027-01-06",
    "published_runs": 0
   }
  ],
  "can_manage": true,
  "can_publish": true
 },
 "tr_scenario": {
  "id": "5e8d0742-fecf-44c8-b5fe-81986f55d9b2",
  "name": "Ease the Riverbend north run",
  "note": "Moves its last morning stop to the south run (sample data)",
  "open": true,
  "runs": [
   {
    "id": "b8c4a379-f173-4cd1-9cba-af9b7a9084c2",
    "keep": true,
    "kind": "Same",
    "name": "Founders north, morning",
    "over": true,
    "tier": "f908e8ee-8c0d-4455-be95-143b08e00859",
    "drive": "Not needed",
    "route": "eddb0584-a73d-4beb-99e1-722c666191a0",
    "seats": 20,
    "stops": [
     {
      "at": "06:40",
      "name": "Sample Quarry Road at Farm Road 7",
      "stop": "564d0d87-b816-45db-bade-cd660d769f9a",
      "riders": 5
     },
     {
      "at": "06:46",
      "name": "Sample Ridge Court",
      "stop": "65623b33-69a9-4f63-9127-c62813afdc70",
      "riders": 6
     },
     {
      "at": "06:52",
      "name": "Sample Creek Road at Mill",
      "stop": "cfef1f75-292e-477f-964d-883d372c3fd2",
      "riders": 5
     },
     {
      "at": "06:58",
      "name": "Sample Oak Street at 1st",
      "stop": "4d0710e1-eab6-4bc1-9f93-6719970a30c3",
      "riders": 5
     }
    ],
    "campus": "5c177c10-26a6-4a20-857d-1dcc6fc37897",
    "riders": 21,
    "changed": false,
    "dry_run": null,
    "direction": "To school",
    "published": false,
    "tier_name": "Tier 1, high school",
    "route_name": "Route 3, Founders north",
    "campus_name": "Founders High (demo)",
    "driver_name": "Hana Kowalski",
    "proposed_by": "A person",
    "vehicle_number": "103",
    "times_estimated": false
   },
   {
    "id": "c3f46bd3-c4b5-4321-9959-03d15c18ecc2",
    "keep": true,
    "kind": "Same",
    "name": "Founders north, afternoon",
    "over": true,
    "tier": "f908e8ee-8c0d-4455-be95-143b08e00859",
    "drive": "Not needed",
    "route": "eddb0584-a73d-4beb-99e1-722c666191a0",
    "seats": 20,
    "stops": [
     {
      "at": "14:50",
      "name": "Sample Oak Street at 1st",
      "stop": "4d0710e1-eab6-4bc1-9f93-6719970a30c3",
      "riders": 5
     },
     {
      "at": "14:56",
      "name": "Sample Creek Road at Mill",
      "stop": "cfef1f75-292e-477f-964d-883d372c3fd2",
      "riders": 5
     },
     {
      "at": "15:02",
      "name": "Sample Ridge Court",
      "stop": "65623b33-69a9-4f63-9127-c62813afdc70",
      "riders": 6
     },
     {
      "at": "15:08",
      "name": "Sample Quarry Road at Farm Road 7",
      "stop": "564d0d87-b816-45db-bade-cd660d769f9a",
      "riders": 5
     }
    ],
    "campus": "5c177c10-26a6-4a20-857d-1dcc6fc37897",
    "riders": 21,
    "changed": false,
    "dry_run": null,
    "direction": "From school",
    "published": false,
    "tier_name": "Tier 1, high school",
    "route_name": "Route 3, Founders north",
    "campus_name": "Founders High (demo)",
    "driver_name": "Hana Kowalski",
    "proposed_by": "A person",
    "vehicle_number": "103",
    "times_estimated": false
   },
   {
    "id": "82915a1e-3bbd-49be-b964-5932506b800b",
    "keep": true,
    "kind": "Same",
    "name": "Lakeview south, morning",
    "over": false,
    "tier": "96f22534-c24c-46a9-af3c-22b44feb4a12",
    "drive": "Not needed",
    "route": "ee9e5067-0319-4ee1-8ddb-8dd9814d6444",
    "seats": 71,
    "stops": [
     {
      "at": "08:05",
      "name": "Sample Prairie Lane at County Road 12",
      "stop": "5b85c046-86bd-4a0b-9228-a9eaf4a7098f",
      "riders": 4
     },
     {
      "at": "08:11",
      "name": "Sample Prairie Lane at Elm",
      "stop": "07b1bfde-b324-4e76-8cd5-5855e70883cb",
      "riders": 4
     },
     {
      "at": "08:17",
      "name": "Sample Depot Street at 9th",
      "stop": "1817e36b-1389-47d3-9eef-d3009d9ef47e",
      "riders": 4
     },
     {
      "at": "08:23",
      "name": "Sample Orchard Way",
      "stop": "a1748603-85df-4492-b97d-72587aef068b",
      "riders": 4
     }
    ],
    "campus": "3e22d292-d863-4d8e-bede-7370fd9be136",
    "riders": 16,
    "changed": false,
    "dry_run": null,
    "direction": "To school",
    "published": false,
    "tier_name": "Tier 3, middle school",
    "route_name": "Route 2, Lakeview south",
    "campus_name": "Lakeview Middle (demo)",
    "driver_name": "Devon Marsh",
    "proposed_by": "A person",
    "vehicle_number": "102",
    "times_estimated": false
   },
   {
    "id": "5c63a49b-a0d3-414f-96a3-826481964510",
    "keep": true,
    "kind": "Same",
    "name": "Lakeview south, afternoon",
    "over": false,
    "tier": "96f22534-c24c-46a9-af3c-22b44feb4a12",
    "drive": "Not needed",
    "route": "ee9e5067-0319-4ee1-8ddb-8dd9814d6444",
    "seats": 71,
    "stops": [
     {
      "at": "16:20",
      "name": "Sample Orchard Way",
      "stop": "a1748603-85df-4492-b97d-72587aef068b",
      "riders": 4
     },
     {
      "at": "16:26",
      "name": "Sample Depot Street at 9th",
      "stop": "1817e36b-1389-47d3-9eef-d3009d9ef47e",
      "riders": 4
     },
     {
      "at": "16:32",
      "name": "Sample Prairie Lane at Elm",
      "stop": "07b1bfde-b324-4e76-8cd5-5855e70883cb",
      "riders": 4
     },
     {
      "at": "16:38",
      "name": "Sample Prairie Lane at County Road 12",
      "stop": "5b85c046-86bd-4a0b-9228-a9eaf4a7098f",
      "riders": 4
     }
    ],
    "campus": "3e22d292-d863-4d8e-bede-7370fd9be136",
    "riders": 16,
    "changed": false,
    "dry_run": null,
    "direction": "From school",
    "published": false,
    "tier_name": "Tier 3, middle school",
    "route_name": "Route 2, Lakeview south",
    "campus_name": "Lakeview Middle (demo)",
    "driver_name": "Devon Marsh",
    "proposed_by": "A person",
    "vehicle_number": "102",
    "times_estimated": false
   },
   {
    "id": "3bd860f3-d578-4b2f-8020-f4e0474c00b6",
    "keep": true,
    "kind": "Changed",
    "name": "Riverbend north, morning",
    "over": false,
    "tier": "338f1df2-98ad-4aa3-8aa0-14f397fd59f7",
    "drive": "Works",
    "route": "34a6c691-fa7e-4f4f-8d9f-659c43c1e556",
    "seats": 71,
    "stops": [
     {
      "at": "07:20",
      "name": "Sample Quarry Road at Farm Road 7",
      "stop": "564d0d87-b816-45db-bade-cd660d769f9a",
      "riders": 3
     },
     {
      "at": "07:26",
      "name": "Sample Oak Street at 1st",
      "stop": "4d0710e1-eab6-4bc1-9f93-6719970a30c3",
      "riders": 4
     },
     {
      "at": "07:32",
      "name": "Sample Oak Street at 4th",
      "stop": "03d011e1-cd05-4b3b-b75b-8ba50ee829f0",
      "riders": 4
     }
    ],
    "campus": "e0f45087-6ff7-4915-ae84-98d89b0c02e9",
    "riders": 11,
    "changed": true,
    "dry_run": {
     "note": "On time at every stop (sample data)",
     "result": "Works",
     "driven_on": "2026-12-15",
     "driver_name": "Ruth Castillo",
     "recorded_by": "Sam Whitfield"
    },
    "direction": "To school",
    "published": false,
    "tier_name": "Tier 2, elementary",
    "route_name": "Route 1, Riverbend north",
    "campus_name": "Riverbend Elementary (demo)",
    "driver_name": "Ruth Castillo",
    "proposed_by": "A person",
    "vehicle_number": "101",
    "times_estimated": false
   },
   {
    "id": "4fa98231-1c4b-404c-ba1e-d93d44509cb7",
    "keep": true,
    "kind": "Changed",
    "name": "Riverbend south, morning",
    "over": false,
    "tier": "338f1df2-98ad-4aa3-8aa0-14f397fd59f7",
    "drive": "Not driven",
    "route": "6b1f534d-480b-489f-b64a-32d9c1638609",
    "seats": 47,
    "stops": [
     {
      "at": "07:25",
      "name": "Sample Prairie Lane at County Road 12",
      "stop": "5b85c046-86bd-4a0b-9228-a9eaf4a7098f",
      "riders": 0
     },
     {
      "at": "07:31",
      "name": "Sample Prairie Lane at Elm",
      "stop": "07b1bfde-b324-4e76-8cd5-5855e70883cb",
      "riders": 0
     },
     {
      "at": "07:37",
      "name": "Sample Orchard Way",
      "stop": "a1748603-85df-4492-b97d-72587aef068b",
      "riders": 0
     },
     {
      "at": "07:43",
      "name": "Sample Creek Road at Mill",
      "stop": "cfef1f75-292e-477f-964d-883d372c3fd2",
      "riders": 3
     }
    ],
    "campus": "e0f45087-6ff7-4915-ae84-98d89b0c02e9",
    "riders": 3,
    "changed": true,
    "dry_run": null,
    "direction": "To school",
    "published": false,
    "tier_name": "Tier 2, elementary",
    "route_name": "Route 4, Riverbend south",
    "campus_name": "Riverbend Elementary (demo)",
    "driver_name": null,
    "proposed_by": "A person",
    "vehicle_number": "104",
    "times_estimated": false
   },
   {
    "id": "be7737b2-c8fc-4409-b792-78dd9b3704d8",
    "keep": true,
    "kind": "Same",
    "name": "Riverbend north, afternoon",
    "over": false,
    "tier": "338f1df2-98ad-4aa3-8aa0-14f397fd59f7",
    "drive": "Not needed",
    "route": "34a6c691-fa7e-4f4f-8d9f-659c43c1e556",
    "seats": 71,
    "stops": [
     {
      "at": "15:35",
      "name": "Sample Creek Road at Mill",
      "stop": "cfef1f75-292e-477f-964d-883d372c3fd2",
      "riders": 3
     },
     {
      "at": "15:41",
      "name": "Sample Oak Street at 4th",
      "stop": "03d011e1-cd05-4b3b-b75b-8ba50ee829f0",
      "riders": 4
     },
     {
      "at": "15:47",
      "name": "Sample Oak Street at 1st",
      "stop": "4d0710e1-eab6-4bc1-9f93-6719970a30c3",
      "riders": 4
     },
     {
      "at": "15:53",
      "name": "Sample Quarry Road at Farm Road 7",
      "stop": "564d0d87-b816-45db-bade-cd660d769f9a",
      "riders": 3
     }
    ],
    "campus": "e0f45087-6ff7-4915-ae84-98d89b0c02e9",
    "riders": 14,
    "changed": false,
    "dry_run": null,
    "direction": "From school",
    "published": false,
    "tier_name": "Tier 2, elementary",
    "route_name": "Route 1, Riverbend north",
    "campus_name": "Riverbend Elementary (demo)",
    "driver_name": "Ruth Castillo",
    "proposed_by": "A person",
    "vehicle_number": "101",
    "times_estimated": false
   },
   {
    "id": "9f9b1032-2f7c-4428-8faf-c1b97957f5df",
    "keep": true,
    "kind": "Same",
    "name": "Riverbend south, afternoon",
    "over": false,
    "tier": "338f1df2-98ad-4aa3-8aa0-14f397fd59f7",
    "drive": "Not needed",
    "route": "6b1f534d-480b-489f-b64a-32d9c1638609",
    "seats": 47,
    "stops": [
     {
      "at": "15:35",
      "name": "Sample Orchard Way",
      "stop": "a1748603-85df-4492-b97d-72587aef068b",
      "riders": 0
     },
     {
      "at": "15:41",
      "name": "Sample Prairie Lane at Elm",
      "stop": "07b1bfde-b324-4e76-8cd5-5855e70883cb",
      "riders": 0
     },
     {
      "at": "15:47",
      "name": "Sample Prairie Lane at County Road 12",
      "stop": "5b85c046-86bd-4a0b-9228-a9eaf4a7098f",
      "riders": 0
     }
    ],
    "campus": "e0f45087-6ff7-4915-ae84-98d89b0c02e9",
    "riders": 0,
    "changed": false,
    "dry_run": null,
    "direction": "From school",
    "published": false,
    "tier_name": "Tier 2, elementary",
    "route_name": "Route 4, Riverbend south",
    "campus_name": "Riverbend Elementary (demo)",
    "driver_name": null,
    "proposed_by": "A person",
    "vehicle_number": "104",
    "times_estimated": false
   }
  ],
  "state": "Dry run",
  "stops": [
   {
    "id": "cfef1f75-292e-477f-964d-883d372c3fd2",
    "name": "Sample Creek Road at Mill",
    "placed": true
   },
   {
    "id": "1817e36b-1389-47d3-9eef-d3009d9ef47e",
    "name": "Sample Depot Street at 9th",
    "placed": true
   },
   {
    "id": "4d0710e1-eab6-4bc1-9f93-6719970a30c3",
    "name": "Sample Oak Street at 1st",
    "placed": true
   },
   {
    "id": "03d011e1-cd05-4b3b-b75b-8ba50ee829f0",
    "name": "Sample Oak Street at 4th",
    "placed": true
   },
   {
    "id": "a1748603-85df-4492-b97d-72587aef068b",
    "name": "Sample Orchard Way",
    "placed": true
   },
   {
    "id": "5b85c046-86bd-4a0b-9228-a9eaf4a7098f",
    "name": "Sample Prairie Lane at County Road 12",
    "placed": true
   },
   {
    "id": "07b1bfde-b324-4e76-8cd5-5855e70883cb",
    "name": "Sample Prairie Lane at Elm",
    "placed": true
   },
   {
    "id": "564d0d87-b816-45db-bade-cd660d769f9a",
    "name": "Sample Quarry Road at Farm Road 7",
    "placed": true
   },
   {
    "id": "65623b33-69a9-4f63-9127-c62813afdc70",
    "name": "Sample Ridge Court",
    "placed": true
   }
  ],
  "tiers": [
   {
    "id": "f908e8ee-8c0d-4455-be95-143b08e00859",
    "name": "Tier 1, high school",
    "campuses": [
     "5c177c10-26a6-4a20-857d-1dcc6fc37897"
    ]
   },
   {
    "id": "338f1df2-98ad-4aa3-8aa0-14f397fd59f7",
    "name": "Tier 2, elementary",
    "campuses": [
     "e0f45087-6ff7-4915-ae84-98d89b0c02e9"
    ]
   },
   {
    "id": "96f22534-c24c-46a9-af3c-22b44feb4a12",
    "name": "Tier 3, middle school",
    "campuses": [
     "3e22d292-d863-4d8e-bede-7370fd9be136"
    ]
   }
  ],
  "routes": [
   {
    "id": "ee9e5067-0319-4ee1-8ddb-8dd9814d6444",
    "name": "Route 2, Lakeview south",
    "label": "Route 2, Lakeview south, bus 102, 71 seats"
   },
   {
    "id": "eddb0584-a73d-4beb-99e1-722c666191a0",
    "name": "Route 3, Founders north",
    "label": "Route 3, Founders north, bus 103, 20 seats"
   },
   {
    "id": "34a6c691-fa7e-4f4f-8d9f-659c43c1e556",
    "name": "Route 1, Riverbend north",
    "label": "Route 1, Riverbend north, bus 101, 71 seats"
   },
   {
    "id": "6b1f534d-480b-489f-b64a-32d9c1638609",
    "name": "Route 4, Riverbend south",
    "label": "Route 4, Riverbend south, bus 104, 47 seats"
   }
  ],
  "allowed": true,
  "drivers": [
   {
    "id": "a64962dc-a05f-4223-847e-3e301c149690",
    "name": "Devon Marsh"
   },
   {
    "id": "d9fba4e7-5f04-49d0-ab1c-940d2eb21210",
    "name": "Hana Kowalski"
   },
   {
    "id": "35e59a34-8016-44b4-b585-bbaf81e1a32d",
    "name": "Ruth Castillo"
   }
  ],
  "notices": [],
  "campuses": [
   {
    "id": "5c177c10-26a6-4a20-857d-1dcc6fc37897",
    "name": "Founders High (demo)"
   },
   {
    "id": "3e22d292-d863-4d8e-bede-7370fd9be136",
    "name": "Lakeview Middle (demo)"
   },
   {
    "id": "e0f45087-6ff7-4915-ae84-98d89b0c02e9",
    "name": "Riverbend Elementary (demo)"
   }
  ],
  "copied_at": "2026-12-12T19:54:46.421374+00:00",
  "publishes": [],
  "can_manage": true,
  "created_by": "Sam Whitfield",
  "planned_on": "2027-01-06",
  "can_publish": true,
  "notices_note": "The system sends nothing. A person copies a notice, sends it their own way, and marks it sent here. The notice to families names no stop, time or child: the office tells each family its own."
 },
 "tr_routing": {
  "jobs": [],
  "note": "A routing job holds points and counts: the campus point, each stop where riders board with how many, and each bus with its seats and its bell. It holds no name and no rider. An answer changes nothing until a person applies it to a draft.",
  "road": [],
  "allowed": true,
  "can_ask": true,
  "workers": [],
  "can_manage": true,
  "codes_waiting": 0
 },
 "tr_scenario_compare": {
  "id": "5e8d0742-fecf-44c8-b5fe-81986f55d9b2",
  "name": "Ease the Riverbend north run",
  "state": "Dry run",
  "stages": [
   {
    "runs": 2,
    "campus": "5c177c10-26a6-4a20-857d-1dcc6fc37897",
    "runs_new": 0,
    "campus_name": "Founders High (demo)",
    "runs_closed": 0,
    "riders_moved": 0,
    "runs_changed": 0,
    "runs_published": 0,
    "riders_without_seat": 0
   },
   {
    "runs": 2,
    "campus": "3e22d292-d863-4d8e-bede-7370fd9be136",
    "runs_new": 0,
    "campus_name": "Lakeview Middle (demo)",
    "runs_closed": 0,
    "riders_moved": 0,
    "runs_changed": 0,
    "runs_published": 0,
    "riders_without_seat": 0
   },
   {
    "runs": 4,
    "campus": "e0f45087-6ff7-4915-ae84-98d89b0c02e9",
    "runs_new": 0,
    "campus_name": "Riverbend Elementary (demo)",
    "runs_closed": 0,
    "riders_moved": 3,
    "runs_changed": 2,
    "runs_published": 0,
    "riders_without_seat": 0
   }
  ],
  "allowed": true,
  "in_force": {
   "runs": 8,
   "buses": 4,
   "miles": 85.1,
   "riders": 102,
   "longest_minutes": 18,
   "miles_known_for": 8
  },
  "runs_new": 0,
  "scenario": {
   "runs": 8,
   "buses": 4,
   "miles": 92.27,
   "riders": 102,
   "routes": 4,
   "longest_minutes": 18,
   "miles_known_for": 8
  },
  "miles_note": "Miles are a built-in estimate: straight lines from stop to stop and to the campus, times the district's factor. They are not road miles. A run is counted only when every one of its points is on file.",
  "runs_closed": 0,
  "minutes_note": "Minutes run from the first stop to the last stop of a run, read from the stop times on file. The ride between the campus and the nearest stop is not counted.",
  "riders_moved": 3,
  "runs_changed": 2,
  "runs_published": 0,
  "riders_without_seat": 0
 },
 "tr_publish_check": {
  "stage": {
   "runs": 4,
   "tier": null,
   "campus": "e0f45087-6ff7-4915-ae84-98d89b0c02e9",
   "tier_name": null,
   "campus_name": "Riverbend Elementary (demo)",
   "riders_moved": 3,
   "takes_effect": "The day it is published."
  },
  "checks": [
   {
    "ok": true,
    "name": "Dry run started",
    "text": "The scenario is in its dry run."
   },
   {
    "ok": true,
    "name": "Something to publish",
    "text": "4 runs of the scenario are in this stage."
   },
   {
    "ok": true,
    "name": "A bus for every run",
    "text": "Every run in this stage is on a route."
   },
   {
    "ok": true,
    "name": "Seats",
    "text": "No run in this stage carries more riders than its bus seats."
   },
   {
    "ok": false,
    "name": "Dry runs",
    "text": "Riverbend south, morning has not been driven since it last changed."
   },
   {
    "ok": true,
    "name": "No rider left without a seat",
    "text": "Every rider on a run this stage changes or closes still has a run and a stop."
   },
   {
    "ok": true,
    "name": "Changed in force since the copy",
    "text": "Nothing this stage replaces was changed in force after the scenario was copied."
   },
   {
    "ok": true,
    "name": "Estimated times",
    "text": "No stop time in this stage is an estimate."
   },
   {
    "ok": true,
    "name": "Empty runs",
    "text": "Every run this stage keeps makes at least one stop."
   },
   {
    "ok": null,
    "name": "Notices",
    "text": "No notice is drafted for this stage. The system sends nothing: a person tells families and drivers."
   }
  ],
  "allowed": true,
  "can_publish": false,
  "your_role_publishes": true
 },
 "tr_live": {
  "at": "2026-12-15T13:20:00+00:00",
  "day": "2026-12-15",
  "runs": [
   {
    "bus": "103",
    "run": "41fbfc1b-5f3a-4fd7-85ab-1a981d2331ba",
    "last": "06:58:00",
    "late": null,
    "name": "Founders north, morning",
    "first": "06:40:00",
    "route": "Route 3, Founders north",
    "state": "Done",
    "campus": "Founders High (demo)",
    "direction": "To school",
    "last_seen": "2026-12-15T12:58:00+00:00",
    "minutes_late": null
   },
   {
    "bus": "101",
    "run": "0ae98df1-1236-45b6-9b47-628b91d7eb1a",
    "last": "07:38:00",
    "late": null,
    "name": "Riverbend north, morning",
    "first": "07:20:00",
    "route": "Route 1, Riverbend north",
    "state": "On time",
    "campus": "Riverbend Elementary (demo)",
    "direction": "To school",
    "last_seen": "2026-12-15T13:20:00+00:00",
    "minutes_late": 0
   },
   {
    "bus": "104",
    "run": "4ec4cde0-aa38-4345-9aa8-6e639bcf0425",
    "last": "07:37:00",
    "late": null,
    "name": "Riverbend south, morning",
    "first": "07:25:00",
    "route": "Route 4, Riverbend south",
    "state": "On time",
    "campus": "Riverbend Elementary (demo)",
    "direction": "To school",
    "last_seen": "2026-12-15T13:20:00+00:00",
    "minutes_late": 0
   },
   {
    "bus": "102",
    "run": "d21dc95f-7fc9-4c6e-ab93-1dfcbd821bbb",
    "last": "08:23:00",
    "late": null,
    "name": "Lakeview south, morning",
    "first": "08:05:00",
    "route": "Route 2, Lakeview south",
    "state": "Not started",
    "campus": "Lakeview Middle (demo)",
    "direction": "To school",
    "last_seen": null,
    "minutes_late": null
   },
   {
    "bus": "103",
    "run": "da334e31-c32d-47d1-ae3d-9bb4afd11f64",
    "last": "15:08:00",
    "late": null,
    "name": "Founders north, afternoon",
    "first": "14:50:00",
    "route": "Route 3, Founders north",
    "state": "Not started",
    "campus": "Founders High (demo)",
    "direction": "From school",
    "last_seen": "2026-12-15T12:58:00+00:00",
    "minutes_late": null
   },
   {
    "bus": "101",
    "run": "f6d11c4a-a56c-493b-88a7-6241d62e90ea",
    "last": "15:53:00",
    "late": null,
    "name": "Riverbend north, afternoon",
    "first": "15:35:00",
    "route": "Route 1, Riverbend north",
    "state": "Not started",
    "campus": "Riverbend Elementary (demo)",
    "direction": "From school",
    "last_seen": "2026-12-15T13:20:00+00:00",
    "minutes_late": null
   },
   {
    "bus": "104",
    "run": "121e27f7-bbf0-4043-b929-e0974fdb7593",
    "last": "15:47:00",
    "late": null,
    "name": "Riverbend south, afternoon",
    "first": "15:35:00",
    "route": "Route 4, Riverbend south",
    "state": "Not started",
    "campus": "Riverbend Elementary (demo)",
    "direction": "From school",
    "last_seen": "2026-12-15T13:20:00+00:00",
    "minutes_late": null
   },
   {
    "bus": "102",
    "run": "ab00e601-f67c-4b12-8f5b-b20e855f569c",
    "last": "16:38:00",
    "late": null,
    "name": "Lakeview south, afternoon",
    "first": "16:20:00",
    "route": "Route 2, Lakeview south",
    "state": "Not started",
    "campus": "Lakeview Middle (demo)",
    "direction": "From school",
    "last_seen": null,
    "minutes_late": null
   }
  ],
  "buses": [
   {
    "at": "2026-12-15T13:20:00+00:00",
    "bus": "101",
    "lat": 31.058,
    "lng": -97.044,
    "vehicle": "a860f10a-b4fb-447e-87e1-7ad9661fb9bc",
    "speed_mph": null
   },
   {
    "at": "2026-12-15T13:20:00+00:00",
    "bus": "104",
    "lat": 30.977333,
    "lng": -96.979333,
    "vehicle": "9335a5a8-aee4-4c87-91ed-06068934c40c",
    "speed_mph": null
   }
  ],
  "units": [
   {
    "bus": "101",
    "unit": null,
    "vehicle": "a860f10a-b4fb-447e-87e1-7ad9661fb9bc"
   },
   {
    "bus": "102",
    "unit": null,
    "vehicle": "dbc13f0f-1e93-4da0-a922-a9d5e79ee894"
   },
   {
    "bus": "103",
    "unit": null,
    "vehicle": "181ef2b1-cfd6-4678-942f-c195591add47"
   },
   {
    "bus": "104",
    "unit": null,
    "vehicle": "9335a5a8-aee4-4c87-91ed-06068934c40c"
   },
   {
    "bus": "105",
    "unit": null,
    "vehicle": "fae0c641-1840-4418-99ba-07045a2d05d9"
   },
   {
    "bus": "A1",
    "unit": null,
    "vehicle": "05d60c20-fca3-4548-b133-e0368549e057"
   }
  ],
  "allowed": true,
  "provider": "Simulator",
  "simulated": true,
  "can_manage": true,
  "connection": null,
  "school_day": true,
  "can_dispatch": true,
  "late_minutes": 10
 },
 "tr_run_actual": {
  "bus": "103",
  "day": "2026-12-15",
  "run": "41fbfc1b-5f3a-4fd7-85ab-1a981d2331ba",
  "late": null,
  "name": "Founders north, morning",
  "route": "Route 3, Founders north",
  "stops": [
   {
    "seq": 1,
    "stop": "Sample Quarry Road at Farm Road 7",
    "state": "Reached",
    "planned": "06:40",
    "reached": "06:40",
    "minutes_off": 0
   },
   {
    "seq": 2,
    "stop": "Sample Ridge Court",
    "state": "Reached",
    "planned": "06:46",
    "reached": "06:46",
    "minutes_off": 0
   },
   {
    "seq": 3,
    "stop": "Sample Creek Road at Mill",
    "state": "Reached",
    "planned": "06:52",
    "reached": "06:52",
    "minutes_off": 0
   },
   {
    "seq": 4,
    "stop": "Sample Oak Street at 1st",
    "state": "Reached",
    "planned": "06:58",
    "reached": "06:58",
    "minutes_off": 0
   }
  ],
  "allowed": true
 }
};
