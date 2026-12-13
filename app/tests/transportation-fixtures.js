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
  "belts_unrecorded": 1,
  "routes_no_driver": 1,
  "routes_no_vehicle": 0
 },
 "tr_riders": {
  "riders": [
   {
    "id": "0a5f9ba6-43f3-41ae-ae34-216789d396e1",
    "name": "Sofia Yamada",
    "grade": "6",
    "campus": "199e9be9-c747-4e05-9b4f-64c5e4d52d27",
    "review": "Student Records moved this rider to another campus. The old runs ended. Assign a run for the new campus.",
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "b97b38f9-b3d5-4e7a-bfc0-c3c15b1c0202",
    "name": "Abel Meyer",
    "grade": "3",
    "campus": "d8b2829f-5b2e-426f-b879-685a5ac7154f",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "d444c615-8eef-45c8-9e2a-019b6e6b5059",
     "assignment": "1abd00f5-f5c7-454b-962d-af926721a248"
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
     "distance": 1.5,
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-23T23:36:16.368115+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "83de8d8f-e040-49e9-950f-370b25bd116d",
     "assignment": "7af9b1de-50b9-4633-8f8b-cb79bf3021e1"
    }
   },
   {
    "id": "39038370-cd92-49d0-b125-a74ce7ad9e83",
    "name": "Amara Santos",
    "grade": "K",
    "campus": "d8b2829f-5b2e-426f-b879-685a5ac7154f",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "ae7fece6-7e92-4c2f-9bb5-a095178f2b6e",
    "name": "Ana Patel",
    "grade": "12",
    "campus": "f8364e92-ece2-460d-9273-50973835fb45",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "54e84b19-74d7-49c4-90bc-0ed0fcbff5a5",
     "assignment": "e6b2a93e-3329-42f1-98ee-db7e20cd31b8"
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
     "distance": 3.9,
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "f5274559-8897-4e3f-962d-bd539be77640",
     "assignment": "27835d1d-35ea-4837-8c9a-c1c285d8dbd2"
    }
   },
   {
    "id": "89c3948f-9395-4cd4-9dd0-0199b1c07b20",
    "name": "Ava Morales",
    "grade": "12",
    "campus": "f8364e92-ece2-460d-9273-50973835fb45",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "54e84b19-74d7-49c4-90bc-0ed0fcbff5a5",
     "assignment": "0718d341-2ad1-46d9-80b3-2b80f9cb3f64"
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
     "distance": 3.5,
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-13T23:36:16.368115+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "f5274559-8897-4e3f-962d-bd539be77640",
     "assignment": "df7990b6-8614-47e0-a93e-a48de22e173b"
    }
   },
   {
    "id": "8f2eda49-a242-403c-b172-093e4e424a49",
    "name": "Ben Lopez",
    "grade": "10",
    "campus": "f8364e92-ece2-460d-9273-50973835fb45",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "54e84b19-74d7-49c4-90bc-0ed0fcbff5a5",
     "assignment": "f6551956-bccb-4129-876b-b904a72c7dc8"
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
     "distance": 2.3,
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-13T23:36:16.368115+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "f5274559-8897-4e3f-962d-bd539be77640",
     "assignment": "a87d74e6-1122-4185-9813-8890a9b631e5"
    }
   },
   {
    "id": "b6eb7c1d-a781-4db4-8960-8fdd306d0efd",
    "name": "Caleb Reyes",
    "grade": "10",
    "campus": "f8364e92-ece2-460d-9273-50973835fb45",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "54e84b19-74d7-49c4-90bc-0ed0fcbff5a5",
     "assignment": "2f060ae3-0aff-4b62-9018-7a0f7c3b7cd6"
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
     "distance": 4.5,
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "f5274559-8897-4e3f-962d-bd539be77640",
     "assignment": "172ee7d0-ab41-473a-9485-a9238a17d73c"
    }
   },
   {
    "id": "84789bef-9817-492f-8047-663055b4c83c",
    "name": "Clara Nguyen",
    "grade": "10",
    "campus": "f8364e92-ece2-460d-9273-50973835fb45",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "54e84b19-74d7-49c4-90bc-0ed0fcbff5a5",
     "assignment": "3cc9f0bc-70f9-4877-86b9-9ab1eeb1ddde"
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
     "distance": 1.6,
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "f5274559-8897-4e3f-962d-bd539be77640",
     "assignment": "f5f216ea-b153-4506-a190-4492f67c6fe7"
    }
   },
   {
    "id": "f6cb23f4-c794-4c98-a770-2f1870f78d4f",
    "name": "Cole Brooks",
    "grade": "K",
    "campus": "d8b2829f-5b2e-426f-b879-685a5ac7154f",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "d444c615-8eef-45c8-9e2a-019b6e6b5059",
     "assignment": "1fbe1792-a58d-45da-a49f-5fdc6c5f6dd0"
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
     "distance": 2.7,
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "83de8d8f-e040-49e9-950f-370b25bd116d",
     "assignment": "e2c80b97-51d5-4e10-ac4d-50054ba57d22"
    }
   },
   {
    "id": "90b53fb1-8dbd-452e-8d90-c1b7087f455b",
    "name": "Daisy Ibarra",
    "grade": "7",
    "campus": "199e9be9-c747-4e05-9b4f-64c5e4d52d27",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "12da2db5-16c4-44b9-8995-4ca7a0fc0967",
     "assignment": "b19f6425-41ff-437c-a4fd-4134affa8127"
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
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-23T23:36:16.368115+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "e6245102-e1d2-4da2-b49d-333c783723b4",
     "assignment": "42a36e9e-241f-47e0-9d15-6dab85c6ee11"
    }
   },
   {
    "id": "5396d272-3431-4909-a740-ac2f61b5248a",
    "name": "Dean Kim",
    "grade": "3",
    "campus": "d8b2829f-5b2e-426f-b879-685a5ac7154f",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "d444c615-8eef-45c8-9e2a-019b6e6b5059",
     "assignment": "bf70f275-8554-4c7d-912a-012e63e171fb"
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
     "distance": 1.4,
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "83de8d8f-e040-49e9-950f-370b25bd116d",
     "assignment": "591e9b27-7137-4aa4-a61d-ab307eda9d87"
    }
   },
   {
    "id": "9e142072-cb05-4646-a9dd-783de77d271a",
    "name": "Elena Harper",
    "grade": "12",
    "campus": "f8364e92-ece2-460d-9273-50973835fb45",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "54e84b19-74d7-49c4-90bc-0ed0fcbff5a5",
     "assignment": "72d5b2b3-b977-461c-8dc3-8a51c46fd0a3"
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
     "distance": 4.7,
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-13T23:36:16.368115+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "f5274559-8897-4e3f-962d-bd539be77640",
     "assignment": "fa3fd745-c64f-4ffa-b234-5e78b400b41c"
    }
   },
   {
    "id": "cde7a255-8d23-4314-9fa1-c2eabba21faa",
    "name": "Elena Tran",
    "grade": "10",
    "campus": "f8364e92-ece2-460d-9273-50973835fb45",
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
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-18T23:36:16.368115+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "ba97b07a-4294-402c-82b1-f45c39045c44",
    "name": "Eli Rivera",
    "grade": "K",
    "campus": "d8b2829f-5b2e-426f-b879-685a5ac7154f",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "fede1f86-4759-4c7a-88bd-37464a52d267",
    "name": "Esme Harper",
    "grade": "K",
    "campus": "d8b2829f-5b2e-426f-b879-685a5ac7154f",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "d444c615-8eef-45c8-9e2a-019b6e6b5059",
     "assignment": "3504f4d5-2323-4437-acf6-714276c4feb0"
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
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-23T23:36:16.368115+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "83de8d8f-e040-49e9-950f-370b25bd116d",
     "assignment": "de4d1b0d-a943-41ea-92d6-a1bfeca232b2"
    }
   },
   {
    "id": "11756e64-a306-4e05-9316-8fc98bccf0a6",
    "name": "Ezra Flores",
    "grade": "6",
    "campus": "199e9be9-c747-4e05-9b4f-64c5e4d52d27",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "12da2db5-16c4-44b9-8995-4ca7a0fc0967",
     "assignment": "d4ed365d-bfd6-425e-b50b-256694bd884e"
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
     "distance": 4.7,
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-13T23:36:16.368115+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "e6245102-e1d2-4da2-b49d-333c783723b4",
     "assignment": "f0b8553e-638b-4622-ade5-c7724db3a307"
    }
   },
   {
    "id": "753afa99-da8d-49c6-ad7f-91671412e361",
    "name": "Finn Brooks",
    "grade": "12",
    "campus": "f8364e92-ece2-460d-9273-50973835fb45",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "54e84b19-74d7-49c4-90bc-0ed0fcbff5a5",
     "assignment": "389634c1-9a1e-47bb-8a10-be9204edf4a1"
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
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "f5274559-8897-4e3f-962d-bd539be77640",
     "assignment": "3f5f4f18-f29b-4e85-b6f9-274ece01eca6"
    }
   },
   {
    "id": "c04c79d7-a031-471b-8404-e0ab4ee42481",
    "name": "Grant Reyes",
    "grade": "7",
    "campus": "199e9be9-c747-4e05-9b4f-64c5e4d52d27",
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
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-18T23:36:16.368115+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "8a8f5e0b-4bf3-4ab6-a04e-bc48d08c79b6",
    "name": "Hazel Greene",
    "grade": "6",
    "campus": "199e9be9-c747-4e05-9b4f-64c5e4d52d27",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "12da2db5-16c4-44b9-8995-4ca7a0fc0967",
     "assignment": "bdb7679f-6e64-4011-af94-d884d6a558ee"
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
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "e6245102-e1d2-4da2-b49d-333c783723b4",
     "assignment": "d85cac3d-a4c1-4737-bb2d-5cf5ac0fb077"
    }
   },
   {
    "id": "f8577d5f-faa2-480e-96c7-63072acba58a",
    "name": "Hugo Wright",
    "grade": "3",
    "campus": "d8b2829f-5b2e-426f-b879-685a5ac7154f",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "d49f3873-2ed1-45f0-a5f8-82395142d859",
    "name": "Idris Singh",
    "grade": "7",
    "campus": "199e9be9-c747-4e05-9b4f-64c5e4d52d27",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "a189c6d0-5f62-4cb7-911f-bb410dd16c39",
    "name": "Iris Alvarez",
    "grade": "6",
    "campus": "199e9be9-c747-4e05-9b4f-64c5e4d52d27",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "12da2db5-16c4-44b9-8995-4ca7a0fc0967",
     "assignment": "929ffde8-b21d-4537-a514-dbd491ce12e8"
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
     "distance": 2.4,
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "e6245102-e1d2-4da2-b49d-333c783723b4",
     "assignment": "e86f6a3d-6e15-407f-a992-a7307f3e5b16"
    }
   },
   {
    "id": "f6174142-1ebb-4c3d-9115-43234fdf9867",
    "name": "Ivy Mensah",
    "grade": "12",
    "campus": "f8364e92-ece2-460d-9273-50973835fb45",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "54e84b19-74d7-49c4-90bc-0ed0fcbff5a5",
     "assignment": "a29bddc6-71c8-43f6-bcd8-e0274661c519"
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
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-23T23:36:16.368115+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "f5274559-8897-4e3f-962d-bd539be77640",
     "assignment": "f51eb81a-3dd6-499b-a5fd-107f7757064b"
    }
   },
   {
    "id": "1ad7c56b-fe32-4eba-b158-a5c010decf39",
    "name": "Jay Chen",
    "grade": "7",
    "campus": "199e9be9-c747-4e05-9b4f-64c5e4d52d27",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "12da2db5-16c4-44b9-8995-4ca7a0fc0967",
     "assignment": "ea92ce63-b377-4f69-b406-c264e7cc5990"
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
     "distance": 3.3,
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "e6245102-e1d2-4da2-b49d-333c783723b4",
     "assignment": "614369e3-dc0c-48e0-ac52-f9b9ac79eab9"
    }
   },
   {
    "id": "688e82ab-3a95-48b6-ac5b-0b0f89acfdba",
    "name": "Jonah Lindqvist",
    "grade": "6",
    "campus": "199e9be9-c747-4e05-9b4f-64c5e4d52d27",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "12da2db5-16c4-44b9-8995-4ca7a0fc0967",
     "assignment": "e3c74933-774d-48d9-be3f-53ae37ae9d23"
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
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "e6245102-e1d2-4da2-b49d-333c783723b4",
     "assignment": "7014f117-a789-453e-9f17-0fae5f7bdd95"
    }
   },
   {
    "id": "4c022e5c-de69-4e9b-90ed-95d74aebca60",
    "name": "Jude Meyer",
    "grade": "10",
    "campus": "f8364e92-ece2-460d-9273-50973835fb45",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "54e84b19-74d7-49c4-90bc-0ed0fcbff5a5",
     "assignment": "721c7a65-8fb8-4e15-a9d7-9282ef4706d4"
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
     "distance": 2.1,
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "f5274559-8897-4e3f-962d-bd539be77640",
     "assignment": "c9261f75-ba0c-4840-aef3-2c7bcb1bf461"
    }
   },
   {
    "id": "8b5b7107-bea8-4f60-9a4f-01714505888b",
    "name": "June Okoye",
    "grade": "K",
    "campus": "d8b2829f-5b2e-426f-b879-685a5ac7154f",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "d444c615-8eef-45c8-9e2a-019b6e6b5059",
     "assignment": "cb78b90f-bcf8-4f5c-892b-5f09352b62dc"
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
     "distance": 1.6,
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "83de8d8f-e040-49e9-950f-370b25bd116d",
     "assignment": "1124fc32-d0d5-492a-8663-48a2302e15b9"
    }
   },
   {
    "id": "f3818247-7978-4194-a7ad-6f140ee21223",
    "name": "Kira Nguyen",
    "grade": "3",
    "campus": "d8b2829f-5b2e-426f-b879-685a5ac7154f",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "d444c615-8eef-45c8-9e2a-019b6e6b5059",
     "assignment": "a3196094-9dbf-4fdc-b178-4b5be1ecbe91"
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
     "distance": 3.5,
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-13T23:36:16.368115+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "83de8d8f-e040-49e9-950f-370b25bd116d",
     "assignment": "01381dc0-3e72-4503-8b8b-fed75144dca7"
    }
   },
   {
    "id": "17698835-7a24-4f19-adef-efdf0059de44",
    "name": "Kofi Novak",
    "grade": "7",
    "campus": "199e9be9-c747-4e05-9b4f-64c5e4d52d27",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "12da2db5-16c4-44b9-8995-4ca7a0fc0967",
     "assignment": "22ad823d-c773-4250-9341-d6a48e351d0d"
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
     "distance": 1.7,
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-23T23:36:16.368115+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "e6245102-e1d2-4da2-b49d-333c783723b4",
     "assignment": "e0c31e48-7e9e-405f-9e9a-fecdcc9c7709"
    }
   },
   {
    "id": "7d0c6c93-6f5a-4634-8515-7aeec58bca94",
    "name": "Lena Ibarra",
    "grade": "3",
    "campus": "d8b2829f-5b2e-426f-b879-685a5ac7154f",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "d444c615-8eef-45c8-9e2a-019b6e6b5059",
     "assignment": "2fa89a33-a383-43fd-8eb4-f3bf7fbf0ae9"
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
     "distance": 4.7,
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-13T23:36:16.368115+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "83de8d8f-e040-49e9-950f-370b25bd116d",
     "assignment": "977d0cd0-1666-48f9-8831-2d4d15de6656"
    }
   },
   {
    "id": "35409caa-8502-4f88-9088-5e600324df77",
    "name": "Leo Hughes",
    "grade": "6",
    "campus": "199e9be9-c747-4e05-9b4f-64c5e4d52d27",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "12da2db5-16c4-44b9-8995-4ca7a0fc0967",
     "assignment": "3ade753e-0b98-47fc-a93e-01114c3d6d9c"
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
     "distance": 2.3,
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-13T23:36:16.368115+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "e6245102-e1d2-4da2-b49d-333c783723b4",
     "assignment": "e95fb04d-d851-40fe-bfcc-7a926a01d287"
    }
   },
   {
    "id": "7f90668b-4546-43e1-a4a8-a59d29de161b",
    "name": "Liam Wright",
    "grade": "12",
    "campus": "f8364e92-ece2-460d-9273-50973835fb45",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Founders High (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "08e713b8-b19f-465a-8636-f59ee38e4d2b",
    "name": "Lucy Schmidt",
    "grade": "10",
    "campus": "f8364e92-ece2-460d-9273-50973835fb45",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "54e84b19-74d7-49c4-90bc-0ed0fcbff5a5",
     "assignment": "d203141c-3d56-41bc-a91a-369bd478f8cb"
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
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "f5274559-8897-4e3f-962d-bd539be77640",
     "assignment": "e2cda0b6-999b-4326-8111-e1934ded56f1"
    }
   },
   {
    "id": "e403b400-d156-4db7-af25-205c8ec2ccfe",
    "name": "Luke Walsh",
    "grade": "12",
    "campus": "f8364e92-ece2-460d-9273-50973835fb45",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Founders High (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "d4d654f0-0d4c-4a15-b143-22b727862814",
    "name": "Mateo Singh",
    "grade": "6",
    "campus": "199e9be9-c747-4e05-9b4f-64c5e4d52d27",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "7122eee6-a0f3-44ab-9146-89f03f9082a6",
    "name": "Maya Santos",
    "grade": "12",
    "campus": "f8364e92-ece2-460d-9273-50973835fb45",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "54e84b19-74d7-49c4-90bc-0ed0fcbff5a5",
     "assignment": "78a32f72-feb1-4c09-8211-5c7f16c62216"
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
     "distance": 1.1,
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-23T23:36:16.368115+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "f5274559-8897-4e3f-962d-bd539be77640",
     "assignment": "2a938b87-92c0-4ebb-b6e9-cf37974309d1"
    }
   },
   {
    "id": "c6732b45-c61a-48ff-be1b-945f6d47b1c5",
    "name": "Mia Rivera",
    "grade": "3",
    "campus": "d8b2829f-5b2e-426f-b879-685a5ac7154f",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "b5f8b7ab-37d7-4089-9562-05be791bdefd",
    "name": "Miles Haddad",
    "grade": "6",
    "campus": "199e9be9-c747-4e05-9b4f-64c5e4d52d27",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "12da2db5-16c4-44b9-8995-4ca7a0fc0967",
     "assignment": "8acb3fa9-082b-40d8-95e5-372a7f1b37ad"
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
     "distance": 4.5,
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "e6245102-e1d2-4da2-b49d-333c783723b4",
     "assignment": "3493832a-76c9-421b-8e4d-ef0bdb89a18b"
    }
   },
   {
    "id": "fe7fec13-f492-4cf0-aa8b-1c3650f2f0ee",
    "name": "Miles Kim",
    "grade": "10",
    "campus": "f8364e92-ece2-460d-9273-50973835fb45",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "54e84b19-74d7-49c4-90bc-0ed0fcbff5a5",
     "assignment": "6c03184f-1c51-4c7b-812c-d00872053177"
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
     "distance": 4.5,
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "f5274559-8897-4e3f-962d-bd539be77640",
     "assignment": "364b351d-4a54-4028-8701-08f41a7fd558"
    }
   },
   {
    "id": "c17a58f8-b43e-4142-8d3e-c2fa41e73754",
    "name": "Mina Khan",
    "grade": "7",
    "campus": "199e9be9-c747-4e05-9b4f-64c5e4d52d27",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "12da2db5-16c4-44b9-8995-4ca7a0fc0967",
     "assignment": "ae9f7b86-83c0-4656-8937-b79c0c8138f2"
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
     "distance": 2.1,
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "e6245102-e1d2-4da2-b49d-333c783723b4",
     "assignment": "c4f69587-5437-4a10-82a4-e77f009f7c51"
    }
   },
   {
    "id": "2288ea62-9bc8-456f-8cf0-8cd6b609382e",
    "name": "Mina Mensah",
    "grade": "3",
    "campus": "d8b2829f-5b2e-426f-b879-685a5ac7154f",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "d444c615-8eef-45c8-9e2a-019b6e6b5059",
     "assignment": "14b119e2-d2c9-4fb2-a8cb-05f5acd8e396"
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
     "distance": 4.5,
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "83de8d8f-e040-49e9-950f-370b25bd116d",
     "assignment": "35cbb5b0-435f-4a7d-b69f-a93d8d57ddb9"
    }
   },
   {
    "id": "d6e312a7-6bcc-4a59-be67-252f244a62af",
    "name": "Naomi Ortega",
    "grade": "K",
    "campus": "d8b2829f-5b2e-426f-b879-685a5ac7154f",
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
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-18T23:36:16.368115+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "c6adefc3-88a8-46be-97b5-a2b00d98b658",
    "name": "Nico Dawson",
    "grade": "7",
    "campus": "199e9be9-c747-4e05-9b4f-64c5e4d52d27",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "12da2db5-16c4-44b9-8995-4ca7a0fc0967",
     "assignment": "ece10c0b-9723-400b-8578-6c78caa99500"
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
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-23T23:36:16.368115+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "e6245102-e1d2-4da2-b49d-333c783723b4",
     "assignment": "d788c4cf-ff41-492b-af78-e432746dda86"
    }
   },
   {
    "id": "eedaed76-5140-4479-8939-71de8150e827",
    "name": "Nina Castillo",
    "grade": "10",
    "campus": "f8364e92-ece2-460d-9273-50973835fb45",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "54e84b19-74d7-49c4-90bc-0ed0fcbff5a5",
     "assignment": "ff709645-2092-44e9-b86b-0861918276c2"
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
     "distance": 3.5,
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-13T23:36:16.368115+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "f5274559-8897-4e3f-962d-bd539be77640",
     "assignment": "09388bb1-2823-4f2b-80b5-9fda4b818258"
    }
   },
   {
    "id": "88a88029-4e9f-4e51-8129-5639ef757a0e",
    "name": "Noah Bennett",
    "grade": "12",
    "campus": "f8364e92-ece2-460d-9273-50973835fb45",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "54e84b19-74d7-49c4-90bc-0ed0fcbff5a5",
     "assignment": "71872cb3-b0c6-4a17-902b-cfdef3419a50"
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
     "distance": 2.4,
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "f5274559-8897-4e3f-962d-bd539be77640",
     "assignment": "70cd3960-4a85-44f5-a96b-a789dbfaa1c6"
    }
   },
   {
    "id": "66db3fda-4afc-425e-8631-5d31663e16bc",
    "name": "Nora Okafor",
    "grade": "6",
    "campus": "199e9be9-c747-4e05-9b4f-64c5e4d52d27",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "12da2db5-16c4-44b9-8995-4ca7a0fc0967",
     "assignment": "469b1965-1784-41a4-9aa9-8145922fe81e"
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
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "e6245102-e1d2-4da2-b49d-333c783723b4",
     "assignment": "ff502df3-854a-460f-944d-04627fb841c2"
    }
   },
   {
    "id": "50175309-84e0-483e-8bb3-93bdefeb7edd",
    "name": "Omar Novak",
    "grade": "10",
    "campus": "f8364e92-ece2-460d-9273-50973835fb45",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "54e84b19-74d7-49c4-90bc-0ed0fcbff5a5",
     "assignment": "b35609a3-ea18-4753-b87f-7e438433a781"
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
     "distance": 1.7,
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-23T23:36:16.368115+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "f5274559-8897-4e3f-962d-bd539be77640",
     "assignment": "383c57be-9ce5-40d0-8772-e059453d6e3c"
    }
   },
   {
    "id": "a4f2d564-43c2-4b28-98d5-b542b25a9446",
    "name": "Opal Morales",
    "grade": "3",
    "campus": "d8b2829f-5b2e-426f-b879-685a5ac7154f",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "d444c615-8eef-45c8-9e2a-019b6e6b5059",
     "assignment": "2aea60c6-37df-4fb3-9d19-f16b5597fa91"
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
     "distance": 2.1,
     "recorded_at": "2026-12-13T23:36:16.368115+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "83de8d8f-e040-49e9-950f-370b25bd116d",
     "assignment": "2d2393d3-5b9a-4a81-bf37-3ec9e411cdf0"
    }
   }
  ],
  "sample": true,
  "allowed": true,
  "campuses": [
   {
    "id": "f8364e92-ece2-460d-9273-50973835fb45",
    "name": "Founders High (demo)"
   },
   {
    "id": "199e9be9-c747-4e05-9b4f-64c5e4d52d27",
    "name": "Lakeview Middle (demo)"
   },
   {
    "id": "d8b2829f-5b2e-426f-b879-685a5ac7154f",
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
    "id": "95a67f57-87f6-4a17-a696-3699ca7d9f65",
    "lat": 31.036,
    "lng": -96.996,
    "name": "Sample Creek Road at Mill",
    "runs": 4,
    "active": true,
    "description": "Gravel pull-off on the east side"
   },
   {
    "id": "6ea0ea3e-42ec-4a10-b43a-3ff3954c83ef",
    "lat": 30.959,
    "lng": -97.012,
    "name": "Sample Depot Street at 9th",
    "runs": 2,
    "active": true,
    "description": "Across from the feed store"
   },
   {
    "id": "17fe8e3d-0038-4780-a47f-353c49c11ac5",
    "lat": 31.024,
    "lng": -97.031,
    "name": "Sample Oak Street at 1st",
    "runs": 4,
    "active": true,
    "description": "Corner by the mailbox cluster"
   },
   {
    "id": "18822351-2cc3-4bdb-aed1-61a891383e84",
    "lat": 31.021,
    "lng": -97.018,
    "name": "Sample Oak Street at 4th",
    "runs": 2,
    "active": true,
    "description": "In front of the park gate"
   },
   {
    "id": "2f9399fd-8602-477a-8a81-d82b677c5901",
    "lat": 30.967,
    "lng": -97.029,
    "name": "Sample Orchard Way",
    "runs": 4,
    "active": true,
    "description": "Entrance to the apartments"
   },
   {
    "id": "ce783024-8ebb-4bb4-b016-0c0d3c87f40b",
    "lat": 30.972,
    "lng": -96.959,
    "name": "Sample Prairie Lane at County Road 12",
    "runs": 4,
    "active": true,
    "description": "By the green cattle gate"
   },
   {
    "id": "dca595c2-f083-4620-91ae-0bbf0a68065e",
    "lat": 30.981,
    "lng": -96.973,
    "name": "Sample Prairie Lane at Elm",
    "runs": 4,
    "active": true,
    "description": "Bus shelter"
   },
   {
    "id": "cc560397-28c2-4d05-b2e0-8aed1c7a3263",
    "lat": 31.058,
    "lng": -97.044,
    "name": "Sample Quarry Road at Farm Road 7",
    "runs": 4,
    "active": true,
    "description": "Wide shoulder, north side"
   },
   {
    "id": "2623b45c-32e1-4e47-ae80-6cfb9b6b4bd7",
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
    "id": "cfa9c475-2910-4c52-839e-5ee96f0403d1",
    "name": "Tier 1, high school",
    "note": null,
    "campuses": [
     "f8364e92-ece2-460d-9273-50973835fb45"
    ],
    "bells_from": "Entered by Transportation. Campus bell schedules are not in the system yet.",
    "campus_names": [
     "Founders High (demo)"
    ],
    "morning_bell": "07:25",
    "afternoon_bell": "14:35"
   },
   {
    "id": "e065fbac-8a83-4322-8c9d-c6fc4dcd0010",
    "name": "Tier 2, elementary",
    "note": null,
    "campuses": [
     "d8b2829f-5b2e-426f-b879-685a5ac7154f"
    ],
    "bells_from": "Entered by Transportation. Campus bell schedules are not in the system yet.",
    "campus_names": [
     "Riverbend Elementary (demo)"
    ],
    "morning_bell": "08:05",
    "afternoon_bell": "15:20"
   },
   {
    "id": "fba34a74-a1cb-491f-b26f-103eb3ee9a13",
    "name": "Tier 3, middle school",
    "note": null,
    "campuses": [
     "199e9be9-c747-4e05-9b4f-64c5e4d52d27"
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
    "id": "4bfe2665-495e-4a42-b723-279e67217c94",
    "name": "Central bus barn"
   },
   {
    "id": "0d7c7be0-32ab-4158-9cff-eb6c8ea4bae5",
    "name": "North lot"
   }
  ],
  "routes": [
   {
    "id": "6f959f13-3945-4f31-94a3-e42253ba3eb2",
    "name": "Route 2, Lakeview south",
    "runs": [
     {
      "id": "12da2db5-16c4-44b9-8995-4ca7a0fc0967",
      "name": "Lakeview south, morning",
      "over": false,
      "tier": "fba34a74-a1cb-491f-b26f-103eb3ee9a13",
      "seats": 71,
      "stops": [
       {
        "at": "08:05",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "ce783024-8ebb-4bb4-b016-0c0d3c87f40b"
       },
       {
        "at": "08:11",
        "name": "Sample Prairie Lane at Elm",
        "stop": "dca595c2-f083-4620-91ae-0bbf0a68065e"
       },
       {
        "at": "08:17",
        "name": "Sample Depot Street at 9th",
        "stop": "6ea0ea3e-42ec-4a10-b43a-3ff3954c83ef"
       },
       {
        "at": "08:23",
        "name": "Sample Orchard Way",
        "stop": "2f9399fd-8602-477a-8a81-d82b677c5901"
       }
      ],
      "active": true,
      "campus": "199e9be9-c747-4e05-9b4f-64c5e4d52d27",
      "riders": 16,
      "direction": "To school",
      "tier_name": "Tier 3, middle school",
      "campus_name": "Lakeview Middle (demo)"
     },
     {
      "id": "e6245102-e1d2-4da2-b49d-333c783723b4",
      "name": "Lakeview south, afternoon",
      "over": false,
      "tier": "fba34a74-a1cb-491f-b26f-103eb3ee9a13",
      "seats": 71,
      "stops": [
       {
        "at": "16:20",
        "name": "Sample Orchard Way",
        "stop": "2f9399fd-8602-477a-8a81-d82b677c5901"
       },
       {
        "at": "16:26",
        "name": "Sample Depot Street at 9th",
        "stop": "6ea0ea3e-42ec-4a10-b43a-3ff3954c83ef"
       },
       {
        "at": "16:32",
        "name": "Sample Prairie Lane at Elm",
        "stop": "dca595c2-f083-4620-91ae-0bbf0a68065e"
       },
       {
        "at": "16:38",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "ce783024-8ebb-4bb4-b016-0c0d3c87f40b"
       }
      ],
      "active": true,
      "campus": "199e9be9-c747-4e05-9b4f-64c5e4d52d27",
      "riders": 16,
      "direction": "From school",
      "tier_name": "Tier 3, middle school",
      "campus_name": "Lakeview Middle (demo)"
     }
    ],
    "depot": "4bfe2665-495e-4a42-b723-279e67217c94",
    "seats": 71,
    "active": true,
    "driver": "44e8262a-12ff-456e-9e5d-e7d40d9e7ece",
    "vehicle": "6f104f5f-df3e-4d3a-88b3-cbcd8ce91037",
    "depot_name": "Central bus barn",
    "driver_name": "Devon Marsh",
    "vehicle_number": "102"
   },
   {
    "id": "2e982306-8f08-497d-915f-f045c3b43969",
    "name": "Route 3, Founders north",
    "runs": [
     {
      "id": "54e84b19-74d7-49c4-90bc-0ed0fcbff5a5",
      "name": "Founders north, morning",
      "over": true,
      "tier": "cfa9c475-2910-4c52-839e-5ee96f0403d1",
      "seats": 20,
      "stops": [
       {
        "at": "06:40",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "cc560397-28c2-4d05-b2e0-8aed1c7a3263"
       },
       {
        "at": "06:46",
        "name": "Sample Ridge Court",
        "stop": "2623b45c-32e1-4e47-ae80-6cfb9b6b4bd7"
       },
       {
        "at": "06:52",
        "name": "Sample Creek Road at Mill",
        "stop": "95a67f57-87f6-4a17-a696-3699ca7d9f65"
       },
       {
        "at": "06:58",
        "name": "Sample Oak Street at 1st",
        "stop": "17fe8e3d-0038-4780-a47f-353c49c11ac5"
       }
      ],
      "active": true,
      "campus": "f8364e92-ece2-460d-9273-50973835fb45",
      "riders": 21,
      "direction": "To school",
      "tier_name": "Tier 1, high school",
      "campus_name": "Founders High (demo)"
     },
     {
      "id": "f5274559-8897-4e3f-962d-bd539be77640",
      "name": "Founders north, afternoon",
      "over": true,
      "tier": "cfa9c475-2910-4c52-839e-5ee96f0403d1",
      "seats": 20,
      "stops": [
       {
        "at": "14:50",
        "name": "Sample Oak Street at 1st",
        "stop": "17fe8e3d-0038-4780-a47f-353c49c11ac5"
       },
       {
        "at": "14:56",
        "name": "Sample Creek Road at Mill",
        "stop": "95a67f57-87f6-4a17-a696-3699ca7d9f65"
       },
       {
        "at": "15:02",
        "name": "Sample Ridge Court",
        "stop": "2623b45c-32e1-4e47-ae80-6cfb9b6b4bd7"
       },
       {
        "at": "15:08",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "cc560397-28c2-4d05-b2e0-8aed1c7a3263"
       }
      ],
      "active": true,
      "campus": "f8364e92-ece2-460d-9273-50973835fb45",
      "riders": 21,
      "direction": "From school",
      "tier_name": "Tier 1, high school",
      "campus_name": "Founders High (demo)"
     }
    ],
    "depot": "0d7c7be0-32ab-4158-9cff-eb6c8ea4bae5",
    "seats": 20,
    "active": true,
    "driver": "75098c32-a57a-4c35-b3d4-283db5f2e5dc",
    "vehicle": "80c61cd6-d03d-408c-a367-b433c2889367",
    "depot_name": "North lot",
    "driver_name": "Hana Kowalski",
    "vehicle_number": "103"
   },
   {
    "id": "54d1a073-2304-42f2-9660-a12ff549aec4",
    "name": "Route 1, Riverbend north",
    "runs": [
     {
      "id": "d444c615-8eef-45c8-9e2a-019b6e6b5059",
      "name": "Riverbend north, morning",
      "over": false,
      "tier": "e065fbac-8a83-4322-8c9d-c6fc4dcd0010",
      "seats": 71,
      "stops": [
       {
        "at": "07:20",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "cc560397-28c2-4d05-b2e0-8aed1c7a3263"
       },
       {
        "at": "07:26",
        "name": "Sample Oak Street at 1st",
        "stop": "17fe8e3d-0038-4780-a47f-353c49c11ac5"
       },
       {
        "at": "07:32",
        "name": "Sample Oak Street at 4th",
        "stop": "18822351-2cc3-4bdb-aed1-61a891383e84"
       },
       {
        "at": "07:38",
        "name": "Sample Creek Road at Mill",
        "stop": "95a67f57-87f6-4a17-a696-3699ca7d9f65"
       }
      ],
      "active": true,
      "campus": "d8b2829f-5b2e-426f-b879-685a5ac7154f",
      "riders": 14,
      "direction": "To school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     },
     {
      "id": "83de8d8f-e040-49e9-950f-370b25bd116d",
      "name": "Riverbend north, afternoon",
      "over": false,
      "tier": "e065fbac-8a83-4322-8c9d-c6fc4dcd0010",
      "seats": 71,
      "stops": [
       {
        "at": "15:35",
        "name": "Sample Creek Road at Mill",
        "stop": "95a67f57-87f6-4a17-a696-3699ca7d9f65"
       },
       {
        "at": "15:41",
        "name": "Sample Oak Street at 4th",
        "stop": "18822351-2cc3-4bdb-aed1-61a891383e84"
       },
       {
        "at": "15:47",
        "name": "Sample Oak Street at 1st",
        "stop": "17fe8e3d-0038-4780-a47f-353c49c11ac5"
       },
       {
        "at": "15:53",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "cc560397-28c2-4d05-b2e0-8aed1c7a3263"
       }
      ],
      "active": true,
      "campus": "d8b2829f-5b2e-426f-b879-685a5ac7154f",
      "riders": 14,
      "direction": "From school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     }
    ],
    "depot": "4bfe2665-495e-4a42-b723-279e67217c94",
    "seats": 71,
    "active": true,
    "driver": "df6c011b-9d63-4b41-a21e-e03c498c253e",
    "vehicle": "2924ccdc-3257-4713-9b45-6cbe927f2f25",
    "depot_name": "Central bus barn",
    "driver_name": "Ruth Castillo",
    "vehicle_number": "101"
   },
   {
    "id": "6794395f-ff24-46ad-be78-743fbfe629c2",
    "name": "Route 4, Riverbend south",
    "runs": [
     {
      "id": "9f1bd9cc-063e-488c-b46e-6c536362400b",
      "name": "Riverbend south, morning",
      "over": false,
      "tier": "e065fbac-8a83-4322-8c9d-c6fc4dcd0010",
      "seats": 47,
      "stops": [
       {
        "at": "07:25",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "ce783024-8ebb-4bb4-b016-0c0d3c87f40b"
       },
       {
        "at": "07:31",
        "name": "Sample Prairie Lane at Elm",
        "stop": "dca595c2-f083-4620-91ae-0bbf0a68065e"
       },
       {
        "at": "07:37",
        "name": "Sample Orchard Way",
        "stop": "2f9399fd-8602-477a-8a81-d82b677c5901"
       }
      ],
      "active": true,
      "campus": "d8b2829f-5b2e-426f-b879-685a5ac7154f",
      "riders": 0,
      "direction": "To school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     },
     {
      "id": "bdf0bbe9-428f-4455-9e65-fa7449ce4b9c",
      "name": "Riverbend south, afternoon",
      "over": false,
      "tier": "e065fbac-8a83-4322-8c9d-c6fc4dcd0010",
      "seats": 47,
      "stops": [
       {
        "at": "15:35",
        "name": "Sample Orchard Way",
        "stop": "2f9399fd-8602-477a-8a81-d82b677c5901"
       },
       {
        "at": "15:41",
        "name": "Sample Prairie Lane at Elm",
        "stop": "dca595c2-f083-4620-91ae-0bbf0a68065e"
       },
       {
        "at": "15:47",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "ce783024-8ebb-4bb4-b016-0c0d3c87f40b"
       }
      ],
      "active": true,
      "campus": "d8b2829f-5b2e-426f-b879-685a5ac7154f",
      "riders": 0,
      "direction": "From school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     }
    ],
    "depot": "4bfe2665-495e-4a42-b723-279e67217c94",
    "seats": 47,
    "active": true,
    "driver": null,
    "vehicle": "213cce43-235e-4517-aa83-55129bc9ddcf",
    "depot_name": "Central bus barn",
    "driver_name": null,
    "vehicle_number": "104"
   }
  ],
  "sample": true,
  "allowed": true,
  "drivers": [
   {
    "id": "44e8262a-12ff-456e-9e5d-e7d40d9e7ece",
    "name": "Devon Marsh"
   },
   {
    "id": "75098c32-a57a-4c35-b3d4-283db5f2e5dc",
    "name": "Hana Kowalski"
   },
   {
    "id": "df6c011b-9d63-4b41-a21e-e03c498c253e",
    "name": "Ruth Castillo"
   }
  ],
  "campuses": [
   {
    "id": "f8364e92-ece2-460d-9273-50973835fb45",
    "name": "Founders High (demo)"
   },
   {
    "id": "199e9be9-c747-4e05-9b4f-64c5e4d52d27",
    "name": "Lakeview Middle (demo)"
   },
   {
    "id": "d8b2829f-5b2e-426f-b879-685a5ac7154f",
    "name": "Riverbend Elementary (demo)"
   }
  ],
  "vehicles": [
   {
    "id": "51fabae7-7761-4d3e-ad52-5bde89371faa",
    "label": "A1, School activity bus, 44 seats"
   },
   {
    "id": "2924ccdc-3257-4713-9b45-6cbe927f2f25",
    "label": "101, School bus, 71 seats"
   },
   {
    "id": "6f104f5f-df3e-4d3a-88b3-cbcd8ce91037",
    "label": "102, School bus, 71 seats"
   },
   {
    "id": "80c61cd6-d03d-408c-a367-b433c2889367",
    "label": "103, School bus, 20 seats"
   },
   {
    "id": "213cce43-235e-4517-aa83-55129bc9ddcf",
    "label": "104, School bus, 47 seats"
   },
   {
    "id": "a066f6a4-917b-4c75-8970-0861cd89b4da",
    "label": "105, School bus, 71 seats"
   }
  ],
  "can_route": true
 },
 "tr_map": {
  "runs": [
   {
    "id": "12da2db5-16c4-44b9-8995-4ca7a0fc0967",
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
    "id": "e6245102-e1d2-4da2-b49d-333c783723b4",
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
    "id": "54e84b19-74d7-49c4-90bc-0ed0fcbff5a5",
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
    "id": "f5274559-8897-4e3f-962d-bd539be77640",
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
    "id": "d444c615-8eef-45c8-9e2a-019b6e6b5059",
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
    "id": "83de8d8f-e040-49e9-950f-370b25bd116d",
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
    "id": "9f1bd9cc-063e-488c-b46e-6c536362400b",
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
    "id": "bdf0bbe9-428f-4455-9e65-fa7449ce4b9c",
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
    "id": "95a67f57-87f6-4a17-a696-3699ca7d9f65",
    "lat": 31.036,
    "lng": -96.996,
    "name": "Sample Creek Road at Mill",
    "runs": 4,
    "boarding": 16,
    "description": "Gravel pull-off on the east side"
   },
   {
    "id": "6ea0ea3e-42ec-4a10-b43a-3ff3954c83ef",
    "lat": 30.959,
    "lng": -97.012,
    "name": "Sample Depot Street at 9th",
    "runs": 2,
    "boarding": 8,
    "description": "Across from the feed store"
   },
   {
    "id": "17fe8e3d-0038-4780-a47f-353c49c11ac5",
    "lat": 31.024,
    "lng": -97.031,
    "name": "Sample Oak Street at 1st",
    "runs": 4,
    "boarding": 18,
    "description": "Corner by the mailbox cluster"
   },
   {
    "id": "18822351-2cc3-4bdb-aed1-61a891383e84",
    "lat": 31.021,
    "lng": -97.018,
    "name": "Sample Oak Street at 4th",
    "runs": 2,
    "boarding": 8,
    "description": "In front of the park gate"
   },
   {
    "id": "2f9399fd-8602-477a-8a81-d82b677c5901",
    "lat": 30.967,
    "lng": -97.029,
    "name": "Sample Orchard Way",
    "runs": 4,
    "boarding": 8,
    "description": "Entrance to the apartments"
   },
   {
    "id": "ce783024-8ebb-4bb4-b016-0c0d3c87f40b",
    "lat": 30.972,
    "lng": -96.959,
    "name": "Sample Prairie Lane at County Road 12",
    "runs": 4,
    "boarding": 8,
    "description": "By the green cattle gate"
   },
   {
    "id": "dca595c2-f083-4620-91ae-0bbf0a68065e",
    "lat": 30.981,
    "lng": -96.973,
    "name": "Sample Prairie Lane at Elm",
    "runs": 4,
    "boarding": 8,
    "description": "Bus shelter"
   },
   {
    "id": "cc560397-28c2-4d05-b2e0-8aed1c7a3263",
    "lat": 31.058,
    "lng": -97.044,
    "name": "Sample Quarry Road at Farm Road 7",
    "runs": 4,
    "boarding": 16,
    "description": "Wide shoulder, north side"
   },
   {
    "id": "2623b45c-32e1-4e47-ae80-6cfb9b6b4bd7",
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
    "id": "4bfe2665-495e-4a42-b723-279e67217c94",
    "lat": 30.988,
    "lng": -97.02,
    "name": "Central bus barn"
   },
   {
    "id": "0d7c7be0-32ab-4158-9cff-eb6c8ea4bae5",
    "lat": 31.031,
    "lng": -96.994,
    "name": "North lot"
   }
  ],
  "sample": true,
  "allowed": true,
  "history": [
   {
    "at": "2026-12-07T23:36:16.368115+00:00",
    "by": "Sam Whitfield",
    "id": "b5b5e274-0626-43c7-b67a-f5cca6f9ad52",
    "what": "stop",
    "label": "Moved Sample Ridge Court",
    "undone": false,
    "can_undo": true
   },
   {
    "at": "2026-09-29T23:54:16.368115+00:00",
    "by": "Sam Whitfield",
    "id": "30324b67-eda8-4153-8493-bcc636d4af53",
    "what": "stop",
    "label": "Added Sample Ridge Court",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-29T23:52:16.368115+00:00",
    "by": "Sam Whitfield",
    "id": "7b5a86a5-c626-48ab-9abd-06dddcd0ea6f",
    "what": "stop",
    "label": "Added Sample Quarry Road at Farm Road 7",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-29T23:50:16.368115+00:00",
    "by": "Sam Whitfield",
    "id": "3d960e97-21e6-4999-96c6-f90189c7bb33",
    "what": "stop",
    "label": "Added Sample Prairie Lane at Elm",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-29T23:48:16.368115+00:00",
    "by": "Sam Whitfield",
    "id": "e0e5d066-d0b9-4304-90ae-ce2a53b679e8",
    "what": "stop",
    "label": "Added Sample Prairie Lane at County Road 12",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-29T23:46:16.368115+00:00",
    "by": "Sam Whitfield",
    "id": "61fb1c6d-6704-4883-ae35-d7bc4cb9ee55",
    "what": "stop",
    "label": "Added Sample Orchard Way",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-29T23:44:16.368115+00:00",
    "by": "Sam Whitfield",
    "id": "2410894c-be9b-4dc5-ad98-6f3948332c31",
    "what": "stop",
    "label": "Added Sample Oak Street at 4th",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-29T23:42:16.368115+00:00",
    "by": "Sam Whitfield",
    "id": "dfdeffd0-4b07-43b2-a125-17255df9140a",
    "what": "stop",
    "label": "Added Sample Oak Street at 1st",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-29T23:40:16.368115+00:00",
    "by": "Sam Whitfield",
    "id": "0b321b1f-ee8b-4c11-a61c-cbfa5d43dd02",
    "what": "stop",
    "label": "Added Sample Depot Street at 9th",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-29T23:38:16.368115+00:00",
    "by": "Sam Whitfield",
    "id": "2c215be6-95f1-4caf-8f3b-364cd90a3fb0",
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
  "id": "83de8d8f-e040-49e9-950f-370b25bd116d",
  "name": "Riverbend north, afternoon",
  "route": "Route 1, Riverbend north",
  "seats": 71,
  "stops": [
   {
    "at": "15:35",
    "seq": 1,
    "name": "Sample Creek Road at Mill",
    "stop": "95a67f57-87f6-4a17-a696-3699ca7d9f65",
    "riders": 3,
    "description": "Gravel pull-off on the east side"
   },
   {
    "at": "15:41",
    "seq": 2,
    "name": "Sample Oak Street at 4th",
    "stop": "18822351-2cc3-4bdb-aed1-61a891383e84",
    "riders": 4,
    "description": "In front of the park gate"
   },
   {
    "at": "15:47",
    "seq": 3,
    "name": "Sample Oak Street at 1st",
    "stop": "17fe8e3d-0038-4780-a47f-353c49c11ac5",
    "riders": 4,
    "description": "Corner by the mailbox cluster"
   },
   {
    "at": "15:53",
    "seq": 4,
    "name": "Sample Quarry Road at Farm Road 7",
    "stop": "cc560397-28c2-4d05-b2e0-8aed1c7a3263",
    "riders": 3,
    "description": "Wide shoulder, north side"
   }
  ],
  "active": true,
  "campus": "d8b2829f-5b2e-426f-b879-685a5ac7154f",
  "riders": 14,
  "allowed": true,
  "route_id": "54d1a073-2304-42f2-9660-a12ff549aec4",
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
    "id": "4bfe2665-495e-4a42-b723-279e67217c94",
    "name": "Central bus barn"
   },
   {
    "id": "0d7c7be0-32ab-4158-9cff-eb6c8ea4bae5",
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
    "id": "e2000000-0000-0000-0000-000000000002",
    "name": "Sam Whitfield",
    "title": "Routing Specialist"
   }
  ],
  "sample": true,
  "allowed": true,
  "drivers": [
   {
    "id": "44e8262a-12ff-456e-9e5d-e7d40d9e7ece",
    "name": "Devon Marsh",
    "note": null,
    "depot": "4bfe2665-495e-4a42-b723-279e67217c94",
    "route": "Route 2, Lakeview south",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000012",
    "status": "Active",
    "depot_name": "Central bus barn"
   },
   {
    "id": "75098c32-a57a-4c35-b3d4-283db5f2e5dc",
    "name": "Hana Kowalski",
    "note": null,
    "depot": "0d7c7be0-32ab-4158-9cff-eb6c8ea4bae5",
    "route": "Route 3, Founders north",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000013",
    "status": "Active",
    "depot_name": "North lot"
   },
   {
    "id": "df6c011b-9d63-4b41-a21e-e03c498c253e",
    "name": "Ruth Castillo",
    "note": null,
    "depot": "4bfe2665-495e-4a42-b723-279e67217c94",
    "route": "Route 1, Riverbend north",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000011",
    "status": "Active",
    "depot_name": "Central bus barn"
   },
   {
    "id": "74698ddf-1461-4e26-b3c0-324a0e000836",
    "name": "Otis Bell",
    "note": "On leave until spring (sample data)",
    "depot": "4bfe2665-495e-4a42-b723-279e67217c94",
    "route": null,
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000014",
    "status": "Inactive",
    "depot_name": "Central bus barn"
   }
  ],
  "can_drivers": true
 },
 "tr_fleet": {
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
    "id": "4bfe2665-495e-4a42-b723-279e67217c94",
    "lat": 30.988,
    "lng": -97.02,
    "name": "Central bus barn",
    "active": true,
    "address": "100 Sample Yard Road (made up)",
    "vehicles": 4
   },
   {
    "id": "0d7c7be0-32ab-4158-9cff-eb6c8ea4bae5",
    "lat": 31.031,
    "lng": -96.994,
    "name": "North lot",
    "active": true,
    "address": "9 Sample Mill Lane (made up)",
    "vehicles": 2
   }
  ],
  "sample": true,
  "allowed": true,
  "vehicles": [
   {
    "id": "51fabae7-7761-4d3e-ad52-5bde89371faa",
    "kind": "School activity bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "0d7c7be0-32ab-4158-9cff-eb6c8ea4bae5",
    "plate": null,
    "route": null,
    "number": "A1",
    "status": "In service",
    "capacity": 44,
    "depot_name": "North lot",
    "model_year": 2020,
    "three_point_belts": true,
    "wheelchair_positions": 0
   },
   {
    "id": "2924ccdc-3257-4713-9b45-6cbe927f2f25",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "4bfe2665-495e-4a42-b723-279e67217c94",
    "plate": null,
    "route": "Route 1, Riverbend north",
    "number": "101",
    "status": "In service",
    "capacity": 71,
    "depot_name": "Central bus barn",
    "model_year": 2021,
    "three_point_belts": true,
    "wheelchair_positions": 0
   },
   {
    "id": "6f104f5f-df3e-4d3a-88b3-cbcd8ce91037",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "4bfe2665-495e-4a42-b723-279e67217c94",
    "plate": null,
    "route": "Route 2, Lakeview south",
    "number": "102",
    "status": "In service",
    "capacity": 71,
    "depot_name": "Central bus barn",
    "model_year": 2019,
    "three_point_belts": true,
    "wheelchair_positions": 0
   },
   {
    "id": "80c61cd6-d03d-408c-a367-b433c2889367",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "0d7c7be0-32ab-4158-9cff-eb6c8ea4bae5",
    "plate": null,
    "route": "Route 3, Founders north",
    "number": "103",
    "status": "In service",
    "capacity": 20,
    "depot_name": "North lot",
    "model_year": 2022,
    "three_point_belts": true,
    "wheelchair_positions": 2
   },
   {
    "id": "213cce43-235e-4517-aa83-55129bc9ddcf",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "4bfe2665-495e-4a42-b723-279e67217c94",
    "plate": null,
    "route": "Route 4, Riverbend south",
    "number": "104",
    "status": "In service",
    "capacity": 47,
    "depot_name": "Central bus barn",
    "model_year": 2014,
    "three_point_belts": null,
    "wheelchair_positions": 0
   },
   {
    "id": "a066f6a4-917b-4c75-8970-0861cd89b4da",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": "In the shop: brakes (sample data)",
    "depot": "4bfe2665-495e-4a42-b723-279e67217c94",
    "plate": null,
    "route": null,
    "number": "105",
    "status": "Out of service",
    "capacity": 71,
    "depot_name": "Central bus barn",
    "model_year": 2012,
    "three_point_belts": false,
    "wheelchair_positions": 0
   }
  ],
  "can_fleet": true,
  "kinds_rule": {
   "asks": "On a route with 10 or more students a district uses school buses or mass transit motor buses; passenger cars may carry fewer than 10. For a school activity, buses carry 15 or more students in one vehicle; passenger cars or passenger vans may carry fewer than 15. A car or van carries no more than it was designed for and each person is secured by a safety belt. A passenger van is built for 15 or fewer people, the driver included.",
   "cite": "34.003",
   "label": "Which vehicle for which trip",
   "confirm": null,
   "citation": "Tex. Educ. Code ch. 34"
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
    "asks": "Buses may be used for trips other than home to school as the board allows, and the cost of that use is kept apart from home-to-school transportation in what the district reports.",
    "cite": "34.010",
    "code": "use.other",
    "kind": "Statute",
    "label": "Other uses of buses",
    "topic": "Reports and records",
    "source": "tec-34",
    "confirm": "Only the outline of this section was noted. Read it before building the cost screens.",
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
 "tr_rider_reveal": {
  "id": "b97b38f9-b3d5-4e7a-bfc0-c3c15b1c0202",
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
  "home_lat": 30.9571,
  "home_lng": -96.9832,
  "home_source": "Made up for the demo",
  "address_note": null,
  "pickup_adults": [
   "Maya Meyer"
  ],
  "review_detail": null
 }
};
