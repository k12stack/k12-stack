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
    "id": "02c9945e-20b4-4853-8667-7f14960933c2",
    "name": "Sofia Yamada",
    "grade": "6",
    "campus": "63a4b556-a5b7-4aeb-b7ac-e19d4617f92f",
    "review": "Student Records moved this rider to another campus. The old runs ended. Assign a run for the new campus.",
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "6fae72d9-f61a-42b0-b5ad-906f1efefdb7",
    "name": "Abel Meyer",
    "grade": "3",
    "campus": "aa5b93cc-6373-45e4-afbb-89edc07654c6",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "2f94235d-4778-406f-8660-7549383a6968",
     "assignment": "143ab241-4da1-4c90-9ed9-ddaddc74ed4c"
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T00:16:10.442621+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "9cd32c8e-63be-4aac-8955-93ee578f9d75",
     "assignment": "f35fc091-cf62-405b-92eb-2333c338d6f6"
    }
   },
   {
    "id": "fb52c501-3fb1-4524-9b1b-ec85d60bc3ff",
    "name": "Amara Santos",
    "grade": "K",
    "campus": "aa5b93cc-6373-45e4-afbb-89edc07654c6",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "b9b4da02-1d56-4638-a99c-3886980458ad",
    "name": "Ana Patel",
    "grade": "12",
    "campus": "837fd0cc-8c93-436d-a600-16aff8d91a49",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "1722410a-1825-493e-a8a8-bcdfbb4d1c49",
     "assignment": "c79f6c79-e2f2-4411-ad77-a1ef222ff1a2"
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "814266ae-d98a-442f-a3d1-a7c10955c066",
     "assignment": "ed0b4473-2ae1-4237-b52c-6e3dca45f816"
    }
   },
   {
    "id": "e988d183-5be6-49af-83cb-d1f2f63e5661",
    "name": "Ava Morales",
    "grade": "12",
    "campus": "837fd0cc-8c93-436d-a600-16aff8d91a49",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "1722410a-1825-493e-a8a8-bcdfbb4d1c49",
     "assignment": "0aded512-a3c9-4dcb-b043-26b8cd929013"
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-14T00:16:10.442621+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "814266ae-d98a-442f-a3d1-a7c10955c066",
     "assignment": "c683b633-0b52-4742-a4ac-079190db5879"
    }
   },
   {
    "id": "9f50d20b-fb5d-4d82-a61b-97f1ba3eb38f",
    "name": "Ben Lopez",
    "grade": "10",
    "campus": "837fd0cc-8c93-436d-a600-16aff8d91a49",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "1722410a-1825-493e-a8a8-bcdfbb4d1c49",
     "assignment": "2199c439-e181-4129-a870-095b731bc001"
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-14T00:16:10.442621+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "814266ae-d98a-442f-a3d1-a7c10955c066",
     "assignment": "0b03d12a-f77a-4d36-96d4-51879dcba0f4"
    }
   },
   {
    "id": "fe18f8d4-f550-4c93-97f1-66de189984d1",
    "name": "Caleb Reyes",
    "grade": "10",
    "campus": "837fd0cc-8c93-436d-a600-16aff8d91a49",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "1722410a-1825-493e-a8a8-bcdfbb4d1c49",
     "assignment": "834c2c69-ea8b-46cc-ba66-acb7d75283bb"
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "814266ae-d98a-442f-a3d1-a7c10955c066",
     "assignment": "1785e0fd-79d0-493b-a7ad-b882bffe0853"
    }
   },
   {
    "id": "a4b6586f-a88c-4404-9a65-8571d96b5279",
    "name": "Clara Nguyen",
    "grade": "10",
    "campus": "837fd0cc-8c93-436d-a600-16aff8d91a49",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "1722410a-1825-493e-a8a8-bcdfbb4d1c49",
     "assignment": "fde20675-d4d9-493b-a6a5-e566d75a9fc9"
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "814266ae-d98a-442f-a3d1-a7c10955c066",
     "assignment": "614a9cad-13e1-4cf4-80b0-90388e28e9ed"
    }
   },
   {
    "id": "d1abead5-d09e-408b-aff3-54caad50ab6f",
    "name": "Cole Brooks",
    "grade": "K",
    "campus": "aa5b93cc-6373-45e4-afbb-89edc07654c6",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "2f94235d-4778-406f-8660-7549383a6968",
     "assignment": "e1bb8fef-52e9-4e27-8c4b-b55af7b5ff9b"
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "9cd32c8e-63be-4aac-8955-93ee578f9d75",
     "assignment": "e8b01993-90b6-44c5-9f13-5a74d55388eb"
    }
   },
   {
    "id": "e9a90ac4-79a5-49d2-ab5a-c63359d85e53",
    "name": "Daisy Ibarra",
    "grade": "7",
    "campus": "63a4b556-a5b7-4aeb-b7ac-e19d4617f92f",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "dcdb9f7a-ab27-44bb-9417-9db2f5217160",
     "assignment": "1614a94c-5ea3-4b1f-a900-debd554095ad"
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T00:16:10.442621+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "7340fac8-1c88-41ab-92a0-d41124c5b7bc",
     "assignment": "f3987fcc-2b83-4873-97a3-2fbeb0c76a8a"
    }
   },
   {
    "id": "23b6ed08-60fa-450f-a687-1f3c81b55239",
    "name": "Dean Kim",
    "grade": "3",
    "campus": "aa5b93cc-6373-45e4-afbb-89edc07654c6",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "2f94235d-4778-406f-8660-7549383a6968",
     "assignment": "e538ae3e-b6cb-46b3-9012-a74db94bd381"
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "9cd32c8e-63be-4aac-8955-93ee578f9d75",
     "assignment": "33ce2132-7649-4502-8459-f02b19b5e2b2"
    }
   },
   {
    "id": "5aa5444c-6bb1-4d38-8798-b66249e4921b",
    "name": "Elena Harper",
    "grade": "12",
    "campus": "837fd0cc-8c93-436d-a600-16aff8d91a49",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "1722410a-1825-493e-a8a8-bcdfbb4d1c49",
     "assignment": "799daa24-c031-4ce9-9e70-7962f271614a"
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-14T00:16:10.442621+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "814266ae-d98a-442f-a3d1-a7c10955c066",
     "assignment": "90a2abad-2062-4ac6-aa0a-f38904238135"
    }
   },
   {
    "id": "56b7c751-f89f-4438-982b-f63f0dcc7557",
    "name": "Elena Tran",
    "grade": "10",
    "campus": "837fd0cc-8c93-436d-a600-16aff8d91a49",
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-19T00:16:10.442621+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "d165372d-c225-49df-b9a3-7d14e1c17d89",
    "name": "Eli Rivera",
    "grade": "K",
    "campus": "aa5b93cc-6373-45e4-afbb-89edc07654c6",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "0360836c-eb75-413a-97e0-6745f5553c02",
    "name": "Esme Harper",
    "grade": "K",
    "campus": "aa5b93cc-6373-45e4-afbb-89edc07654c6",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "2f94235d-4778-406f-8660-7549383a6968",
     "assignment": "e5b91977-ca83-4dc2-b317-aaa7fea0e4a9"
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T00:16:10.442621+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "9cd32c8e-63be-4aac-8955-93ee578f9d75",
     "assignment": "0a0a059c-1881-4472-8ee6-35055a334729"
    }
   },
   {
    "id": "a20a08be-9015-4904-93f7-b5aa62633fbe",
    "name": "Ezra Flores",
    "grade": "6",
    "campus": "63a4b556-a5b7-4aeb-b7ac-e19d4617f92f",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "dcdb9f7a-ab27-44bb-9417-9db2f5217160",
     "assignment": "8608eb66-7ea1-4912-a195-677e9546485d"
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-14T00:16:10.442621+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "7340fac8-1c88-41ab-92a0-d41124c5b7bc",
     "assignment": "709f894b-d83e-4677-a1d6-86ac7693221c"
    }
   },
   {
    "id": "c2454dde-a054-438e-ac51-0d56fdb8bc74",
    "name": "Finn Brooks",
    "grade": "12",
    "campus": "837fd0cc-8c93-436d-a600-16aff8d91a49",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "1722410a-1825-493e-a8a8-bcdfbb4d1c49",
     "assignment": "b16bab34-af27-4821-9904-4f52866944bb"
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "814266ae-d98a-442f-a3d1-a7c10955c066",
     "assignment": "d389ea7f-9c2f-4d19-9f35-a9de1d092689"
    }
   },
   {
    "id": "14ead8b6-eed1-463c-87d7-8d7333b3734e",
    "name": "Grant Reyes",
    "grade": "7",
    "campus": "63a4b556-a5b7-4aeb-b7ac-e19d4617f92f",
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-19T00:16:10.442621+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "f84899a5-7aff-4b80-8268-21683df222a4",
    "name": "Hazel Greene",
    "grade": "6",
    "campus": "63a4b556-a5b7-4aeb-b7ac-e19d4617f92f",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "dcdb9f7a-ab27-44bb-9417-9db2f5217160",
     "assignment": "05de68a1-fa75-4c88-840c-b520b5a1e965"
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "7340fac8-1c88-41ab-92a0-d41124c5b7bc",
     "assignment": "a8fb50f6-a67f-4501-be1c-c7a6d92a6941"
    }
   },
   {
    "id": "4bb6238c-7575-4e16-8a17-79f731878e17",
    "name": "Hugo Wright",
    "grade": "3",
    "campus": "aa5b93cc-6373-45e4-afbb-89edc07654c6",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "7318dee5-8a3a-41a5-a2cb-d75db0751733",
    "name": "Idris Singh",
    "grade": "7",
    "campus": "63a4b556-a5b7-4aeb-b7ac-e19d4617f92f",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "ebec3335-a886-403a-a518-72ff3d3ca45f",
    "name": "Iris Alvarez",
    "grade": "6",
    "campus": "63a4b556-a5b7-4aeb-b7ac-e19d4617f92f",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "dcdb9f7a-ab27-44bb-9417-9db2f5217160",
     "assignment": "eb2287d1-858a-443f-8559-985fca6c49ec"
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "7340fac8-1c88-41ab-92a0-d41124c5b7bc",
     "assignment": "a7a2b1c8-e953-4893-888e-f7226c552810"
    }
   },
   {
    "id": "6dbb9d28-f6d3-4862-a4aa-881168351be5",
    "name": "Ivy Mensah",
    "grade": "12",
    "campus": "837fd0cc-8c93-436d-a600-16aff8d91a49",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "1722410a-1825-493e-a8a8-bcdfbb4d1c49",
     "assignment": "7e67ac40-a781-4d16-ad84-c127637209c4"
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T00:16:10.442621+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "814266ae-d98a-442f-a3d1-a7c10955c066",
     "assignment": "5361398b-a867-4f4a-b3a9-f223ceb22f07"
    }
   },
   {
    "id": "dd24f5ad-fa8a-44c1-8788-0954c19a0c8b",
    "name": "Jay Chen",
    "grade": "7",
    "campus": "63a4b556-a5b7-4aeb-b7ac-e19d4617f92f",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "dcdb9f7a-ab27-44bb-9417-9db2f5217160",
     "assignment": "ba60b775-b704-43d6-9fdd-948dd9e9b1e4"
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "7340fac8-1c88-41ab-92a0-d41124c5b7bc",
     "assignment": "2767a454-d17d-4315-baad-6d3df9ac682b"
    }
   },
   {
    "id": "59d4643c-6a4f-4d0b-b4a4-7d1b65b46fa2",
    "name": "Jonah Lindqvist",
    "grade": "6",
    "campus": "63a4b556-a5b7-4aeb-b7ac-e19d4617f92f",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "dcdb9f7a-ab27-44bb-9417-9db2f5217160",
     "assignment": "3ffe8c31-86ab-4c55-add4-25bab076c4c1"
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "7340fac8-1c88-41ab-92a0-d41124c5b7bc",
     "assignment": "fbbe6920-1b07-4d4a-bc7a-41926749ff6c"
    }
   },
   {
    "id": "9d4a8b9c-419b-4805-a6db-3b0e9cbe6d28",
    "name": "Jude Meyer",
    "grade": "10",
    "campus": "837fd0cc-8c93-436d-a600-16aff8d91a49",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "1722410a-1825-493e-a8a8-bcdfbb4d1c49",
     "assignment": "99428dbe-b261-42ed-922c-49c2e9df8684"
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "814266ae-d98a-442f-a3d1-a7c10955c066",
     "assignment": "f232753c-54d9-4da7-8d3f-23fbacb56103"
    }
   },
   {
    "id": "aceb1b30-70b5-4298-b762-5b12f5cbc29c",
    "name": "June Okoye",
    "grade": "K",
    "campus": "aa5b93cc-6373-45e4-afbb-89edc07654c6",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "2f94235d-4778-406f-8660-7549383a6968",
     "assignment": "ffecd422-3380-47b0-a58d-09ce405ae00c"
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "9cd32c8e-63be-4aac-8955-93ee578f9d75",
     "assignment": "510c971d-d2f3-4c45-b829-94b6808e932a"
    }
   },
   {
    "id": "bac3b33e-568e-4826-8457-ad36d56a02c5",
    "name": "Kira Nguyen",
    "grade": "3",
    "campus": "aa5b93cc-6373-45e4-afbb-89edc07654c6",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "2f94235d-4778-406f-8660-7549383a6968",
     "assignment": "8f05ba7b-7418-4c8a-a694-0e6ffbcacffa"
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-14T00:16:10.442621+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "9cd32c8e-63be-4aac-8955-93ee578f9d75",
     "assignment": "acf1a025-3cf7-4f11-a109-62c572e1cfb9"
    }
   },
   {
    "id": "de378a8e-b46e-4073-b02e-ac30ac594a6a",
    "name": "Kofi Novak",
    "grade": "7",
    "campus": "63a4b556-a5b7-4aeb-b7ac-e19d4617f92f",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "dcdb9f7a-ab27-44bb-9417-9db2f5217160",
     "assignment": "2e28e758-d627-4942-ae24-7a1ca72b12c5"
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T00:16:10.442621+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "7340fac8-1c88-41ab-92a0-d41124c5b7bc",
     "assignment": "4fb7d4d2-af22-4d96-ba57-45ef8e19d201"
    }
   },
   {
    "id": "39ac0257-deff-4e16-b566-1bc41167d516",
    "name": "Lena Ibarra",
    "grade": "3",
    "campus": "aa5b93cc-6373-45e4-afbb-89edc07654c6",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "2f94235d-4778-406f-8660-7549383a6968",
     "assignment": "054915b3-93df-4792-8d47-326f869ba2d5"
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-14T00:16:10.442621+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "9cd32c8e-63be-4aac-8955-93ee578f9d75",
     "assignment": "ae78dd30-0dd7-41ae-aa31-60c327f1943b"
    }
   },
   {
    "id": "7e3ab3df-2690-47bc-9b45-cbf9aefee484",
    "name": "Leo Hughes",
    "grade": "6",
    "campus": "63a4b556-a5b7-4aeb-b7ac-e19d4617f92f",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "dcdb9f7a-ab27-44bb-9417-9db2f5217160",
     "assignment": "c75cbb46-62bb-4cb1-88a4-de72daf85716"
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-14T00:16:10.442621+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "7340fac8-1c88-41ab-92a0-d41124c5b7bc",
     "assignment": "d571f8ae-7d03-482b-920c-947b53d9c032"
    }
   },
   {
    "id": "670ea57b-084d-4d9e-9418-7e2c2f184216",
    "name": "Liam Wright",
    "grade": "12",
    "campus": "837fd0cc-8c93-436d-a600-16aff8d91a49",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Founders High (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "48fe3284-4fb9-41d1-95fd-c1e295d63fb2",
    "name": "Lucy Schmidt",
    "grade": "10",
    "campus": "837fd0cc-8c93-436d-a600-16aff8d91a49",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "1722410a-1825-493e-a8a8-bcdfbb4d1c49",
     "assignment": "4e8ee4fc-22d6-4bbe-8b32-30ac0dcd2568"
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "814266ae-d98a-442f-a3d1-a7c10955c066",
     "assignment": "b4b5a085-9bf0-4e9d-b3f2-e2ef070943ce"
    }
   },
   {
    "id": "666492e5-d140-4a00-b461-5a4d21a4a2d6",
    "name": "Luke Walsh",
    "grade": "12",
    "campus": "837fd0cc-8c93-436d-a600-16aff8d91a49",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Founders High (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "5099f87b-da55-4fdb-9893-14b129e6da9d",
    "name": "Mateo Singh",
    "grade": "6",
    "campus": "63a4b556-a5b7-4aeb-b7ac-e19d4617f92f",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "bc8fbecc-5270-4ed8-9ec6-cb0fadda7024",
    "name": "Maya Santos",
    "grade": "12",
    "campus": "837fd0cc-8c93-436d-a600-16aff8d91a49",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "1722410a-1825-493e-a8a8-bcdfbb4d1c49",
     "assignment": "5972d48c-ff3a-4152-9130-f9f5919d99e6"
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T00:16:10.442621+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "814266ae-d98a-442f-a3d1-a7c10955c066",
     "assignment": "dc244b14-2b04-48c9-bcae-f1987719c4d6"
    }
   },
   {
    "id": "916c58f3-d173-4ddd-a5bc-7c7b5ea921e7",
    "name": "Mia Rivera",
    "grade": "3",
    "campus": "aa5b93cc-6373-45e4-afbb-89edc07654c6",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "c979732a-b475-4c5e-8942-9b0ebfd868f7",
    "name": "Miles Haddad",
    "grade": "6",
    "campus": "63a4b556-a5b7-4aeb-b7ac-e19d4617f92f",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "dcdb9f7a-ab27-44bb-9417-9db2f5217160",
     "assignment": "e643245c-09ee-454e-b8a8-b34039902e05"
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "7340fac8-1c88-41ab-92a0-d41124c5b7bc",
     "assignment": "8a2e4934-16be-40c0-a41a-39701e106c72"
    }
   },
   {
    "id": "7dd7282c-e8a3-4551-9dd4-48a58cd01876",
    "name": "Miles Kim",
    "grade": "10",
    "campus": "837fd0cc-8c93-436d-a600-16aff8d91a49",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "1722410a-1825-493e-a8a8-bcdfbb4d1c49",
     "assignment": "69f4461c-3b92-4330-b5bc-114190930593"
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "814266ae-d98a-442f-a3d1-a7c10955c066",
     "assignment": "ea8e964a-4daf-4af3-8056-38fb99b5b612"
    }
   },
   {
    "id": "a6366c0b-7b19-49f8-ad9c-e5a40c8507a4",
    "name": "Mina Khan",
    "grade": "7",
    "campus": "63a4b556-a5b7-4aeb-b7ac-e19d4617f92f",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "dcdb9f7a-ab27-44bb-9417-9db2f5217160",
     "assignment": "12df15e3-aad5-47d4-9bd9-0d7ab540b3d6"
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "7340fac8-1c88-41ab-92a0-d41124c5b7bc",
     "assignment": "a756cdd2-53e0-4341-97ea-d70a9f4d0bf8"
    }
   },
   {
    "id": "5a0e127e-faf9-4193-bf36-a1a393ca2ae0",
    "name": "Mina Mensah",
    "grade": "3",
    "campus": "aa5b93cc-6373-45e4-afbb-89edc07654c6",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "2f94235d-4778-406f-8660-7549383a6968",
     "assignment": "d4111156-4873-4243-be84-7df60de4a3a3"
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "9cd32c8e-63be-4aac-8955-93ee578f9d75",
     "assignment": "293d4303-0e9f-4dda-a3f5-dc98254aef3c"
    }
   },
   {
    "id": "fb0b8690-9323-485c-9000-5ffe303da90d",
    "name": "Naomi Ortega",
    "grade": "K",
    "campus": "aa5b93cc-6373-45e4-afbb-89edc07654c6",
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-19T00:16:10.442621+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "f2f5edcb-30e1-4717-b031-b5fce8d45e24",
    "name": "Nico Dawson",
    "grade": "7",
    "campus": "63a4b556-a5b7-4aeb-b7ac-e19d4617f92f",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "dcdb9f7a-ab27-44bb-9417-9db2f5217160",
     "assignment": "80cec46a-37f5-4107-80cb-bff22b3f03ed"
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T00:16:10.442621+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "7340fac8-1c88-41ab-92a0-d41124c5b7bc",
     "assignment": "da72e1b1-1095-4ce6-9a55-bc316e9042a3"
    }
   },
   {
    "id": "a1bf8a28-6942-49fb-9424-78a89e0b1a1a",
    "name": "Nina Castillo",
    "grade": "10",
    "campus": "837fd0cc-8c93-436d-a600-16aff8d91a49",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "1722410a-1825-493e-a8a8-bcdfbb4d1c49",
     "assignment": "5794a672-c784-4479-9507-fe3e8009eee4"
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-14T00:16:10.442621+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "814266ae-d98a-442f-a3d1-a7c10955c066",
     "assignment": "fb2e347b-97ce-44a4-a0a1-cfc5e5e7b3a1"
    }
   },
   {
    "id": "736d73d1-17d9-41f5-990c-6f7133d8d87d",
    "name": "Noah Bennett",
    "grade": "12",
    "campus": "837fd0cc-8c93-436d-a600-16aff8d91a49",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "1722410a-1825-493e-a8a8-bcdfbb4d1c49",
     "assignment": "93c161de-e7d1-4822-94d3-1443f85aa395"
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "814266ae-d98a-442f-a3d1-a7c10955c066",
     "assignment": "ee720b12-1f3b-4f38-9a44-24525f0fc3f7"
    }
   },
   {
    "id": "501fcd9e-3bb7-4ab3-a3df-4e9a05be1f1c",
    "name": "Nora Okafor",
    "grade": "6",
    "campus": "63a4b556-a5b7-4aeb-b7ac-e19d4617f92f",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "dcdb9f7a-ab27-44bb-9417-9db2f5217160",
     "assignment": "4616e087-f704-4fa2-b494-04a4708231be"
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "7340fac8-1c88-41ab-92a0-d41124c5b7bc",
     "assignment": "e7d5fcd5-039d-422d-a717-0c1d5bccaa55"
    }
   },
   {
    "id": "42a1f922-4383-494a-b7d6-b39b8e273e22",
    "name": "Omar Novak",
    "grade": "10",
    "campus": "837fd0cc-8c93-436d-a600-16aff8d91a49",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "1722410a-1825-493e-a8a8-bcdfbb4d1c49",
     "assignment": "508c0baf-dd64-43d6-9b97-e5b46605f518"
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T00:16:10.442621+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "814266ae-d98a-442f-a3d1-a7c10955c066",
     "assignment": "40381488-d705-4348-ae6c-c11856be56b8"
    }
   },
   {
    "id": "bfff7014-eea0-457f-be78-91b8b442be6c",
    "name": "Opal Morales",
    "grade": "3",
    "campus": "aa5b93cc-6373-45e4-afbb-89edc07654c6",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "2f94235d-4778-406f-8660-7549383a6968",
     "assignment": "41be2d0b-3a2e-4872-8f6a-e02d2e73f1d1"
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
     "recorded_at": "2026-12-14T00:16:10.442621+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "9cd32c8e-63be-4aac-8955-93ee578f9d75",
     "assignment": "3fefb0eb-05e0-4289-b0c1-1219a1789f12"
    }
   }
  ],
  "sample": true,
  "allowed": true,
  "campuses": [
   {
    "id": "837fd0cc-8c93-436d-a600-16aff8d91a49",
    "name": "Founders High (demo)"
   },
   {
    "id": "63a4b556-a5b7-4aeb-b7ac-e19d4617f92f",
    "name": "Lakeview Middle (demo)"
   },
   {
    "id": "aa5b93cc-6373-45e4-afbb-89edc07654c6",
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
    "id": "6c89d721-36b7-4642-a556-e87459009410",
    "lat": 31.036,
    "lng": -96.996,
    "name": "Sample Creek Road at Mill",
    "runs": 4,
    "active": true,
    "description": "Gravel pull-off on the east side"
   },
   {
    "id": "70af4ca1-b95c-4247-8b0e-53a7586e77bc",
    "lat": 30.959,
    "lng": -97.012,
    "name": "Sample Depot Street at 9th",
    "runs": 2,
    "active": true,
    "description": "Across from the feed store"
   },
   {
    "id": "5d577ee7-8ad0-4755-83f2-ebfa28624b93",
    "lat": 31.024,
    "lng": -97.031,
    "name": "Sample Oak Street at 1st",
    "runs": 4,
    "active": true,
    "description": "Corner by the mailbox cluster"
   },
   {
    "id": "5f23496b-7efd-4830-b7c3-2bf3336f0918",
    "lat": 31.021,
    "lng": -97.018,
    "name": "Sample Oak Street at 4th",
    "runs": 2,
    "active": true,
    "description": "In front of the park gate"
   },
   {
    "id": "bd5eb70e-b73b-4498-8911-1f7635172bba",
    "lat": 30.967,
    "lng": -97.029,
    "name": "Sample Orchard Way",
    "runs": 4,
    "active": true,
    "description": "Entrance to the apartments"
   },
   {
    "id": "d8cb5bbe-400b-48bd-8d62-5b74e2e4f42f",
    "lat": 30.972,
    "lng": -96.959,
    "name": "Sample Prairie Lane at County Road 12",
    "runs": 4,
    "active": true,
    "description": "By the green cattle gate"
   },
   {
    "id": "7d5b96b8-26e7-4f24-839a-31201944f288",
    "lat": 30.981,
    "lng": -96.973,
    "name": "Sample Prairie Lane at Elm",
    "runs": 4,
    "active": true,
    "description": "Bus shelter"
   },
   {
    "id": "6b81ba77-4aec-4adf-9028-1eea72cf7cfd",
    "lat": 31.058,
    "lng": -97.044,
    "name": "Sample Quarry Road at Farm Road 7",
    "runs": 4,
    "active": true,
    "description": "Wide shoulder, north side"
   },
   {
    "id": "d1ea17f0-50d0-4835-bbc8-2c5d163fb227",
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
    "id": "618278df-baf6-4eaa-bb80-0fbd540abd7c",
    "name": "Tier 1, high school",
    "note": null,
    "campuses": [
     "837fd0cc-8c93-436d-a600-16aff8d91a49"
    ],
    "bells_from": "Entered by Transportation. Campus bell schedules are not in the system yet.",
    "campus_names": [
     "Founders High (demo)"
    ],
    "morning_bell": "07:25",
    "afternoon_bell": "14:35"
   },
   {
    "id": "7505a07f-f646-4e05-be90-0be907ee3c6e",
    "name": "Tier 2, elementary",
    "note": null,
    "campuses": [
     "aa5b93cc-6373-45e4-afbb-89edc07654c6"
    ],
    "bells_from": "Entered by Transportation. Campus bell schedules are not in the system yet.",
    "campus_names": [
     "Riverbend Elementary (demo)"
    ],
    "morning_bell": "08:05",
    "afternoon_bell": "15:20"
   },
   {
    "id": "ea9ce691-122f-4f4e-a777-c756972c0111",
    "name": "Tier 3, middle school",
    "note": null,
    "campuses": [
     "63a4b556-a5b7-4aeb-b7ac-e19d4617f92f"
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
    "id": "b7ff0c97-6c50-4084-9355-a6da6c8200eb",
    "name": "Central bus barn"
   },
   {
    "id": "6ee34620-ebee-4e41-96b6-ab31e54bc21d",
    "name": "North lot"
   }
  ],
  "routes": [
   {
    "id": "1a234f01-972c-4adc-ad64-53bd81376789",
    "name": "Route 2, Lakeview south",
    "runs": [
     {
      "id": "dcdb9f7a-ab27-44bb-9417-9db2f5217160",
      "name": "Lakeview south, morning",
      "over": false,
      "tier": "ea9ce691-122f-4f4e-a777-c756972c0111",
      "seats": 71,
      "stops": [
       {
        "at": "08:05",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "d8cb5bbe-400b-48bd-8d62-5b74e2e4f42f"
       },
       {
        "at": "08:11",
        "name": "Sample Prairie Lane at Elm",
        "stop": "7d5b96b8-26e7-4f24-839a-31201944f288"
       },
       {
        "at": "08:17",
        "name": "Sample Depot Street at 9th",
        "stop": "70af4ca1-b95c-4247-8b0e-53a7586e77bc"
       },
       {
        "at": "08:23",
        "name": "Sample Orchard Way",
        "stop": "bd5eb70e-b73b-4498-8911-1f7635172bba"
       }
      ],
      "active": true,
      "campus": "63a4b556-a5b7-4aeb-b7ac-e19d4617f92f",
      "riders": 16,
      "direction": "To school",
      "tier_name": "Tier 3, middle school",
      "campus_name": "Lakeview Middle (demo)"
     },
     {
      "id": "7340fac8-1c88-41ab-92a0-d41124c5b7bc",
      "name": "Lakeview south, afternoon",
      "over": false,
      "tier": "ea9ce691-122f-4f4e-a777-c756972c0111",
      "seats": 71,
      "stops": [
       {
        "at": "16:20",
        "name": "Sample Orchard Way",
        "stop": "bd5eb70e-b73b-4498-8911-1f7635172bba"
       },
       {
        "at": "16:26",
        "name": "Sample Depot Street at 9th",
        "stop": "70af4ca1-b95c-4247-8b0e-53a7586e77bc"
       },
       {
        "at": "16:32",
        "name": "Sample Prairie Lane at Elm",
        "stop": "7d5b96b8-26e7-4f24-839a-31201944f288"
       },
       {
        "at": "16:38",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "d8cb5bbe-400b-48bd-8d62-5b74e2e4f42f"
       }
      ],
      "active": true,
      "campus": "63a4b556-a5b7-4aeb-b7ac-e19d4617f92f",
      "riders": 16,
      "direction": "From school",
      "tier_name": "Tier 3, middle school",
      "campus_name": "Lakeview Middle (demo)"
     }
    ],
    "depot": "b7ff0c97-6c50-4084-9355-a6da6c8200eb",
    "seats": 71,
    "active": true,
    "driver": "28104c8e-78bc-43b8-ade1-80da3f350abf",
    "vehicle": "b92f935b-436e-4d46-b59f-16a5b297365b",
    "depot_name": "Central bus barn",
    "driver_name": "Devon Marsh",
    "vehicle_number": "102"
   },
   {
    "id": "c82d3102-7b27-4360-8e84-4cf6494a5fd4",
    "name": "Route 3, Founders north",
    "runs": [
     {
      "id": "1722410a-1825-493e-a8a8-bcdfbb4d1c49",
      "name": "Founders north, morning",
      "over": true,
      "tier": "618278df-baf6-4eaa-bb80-0fbd540abd7c",
      "seats": 20,
      "stops": [
       {
        "at": "06:40",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "6b81ba77-4aec-4adf-9028-1eea72cf7cfd"
       },
       {
        "at": "06:46",
        "name": "Sample Ridge Court",
        "stop": "d1ea17f0-50d0-4835-bbc8-2c5d163fb227"
       },
       {
        "at": "06:52",
        "name": "Sample Creek Road at Mill",
        "stop": "6c89d721-36b7-4642-a556-e87459009410"
       },
       {
        "at": "06:58",
        "name": "Sample Oak Street at 1st",
        "stop": "5d577ee7-8ad0-4755-83f2-ebfa28624b93"
       }
      ],
      "active": true,
      "campus": "837fd0cc-8c93-436d-a600-16aff8d91a49",
      "riders": 21,
      "direction": "To school",
      "tier_name": "Tier 1, high school",
      "campus_name": "Founders High (demo)"
     },
     {
      "id": "814266ae-d98a-442f-a3d1-a7c10955c066",
      "name": "Founders north, afternoon",
      "over": true,
      "tier": "618278df-baf6-4eaa-bb80-0fbd540abd7c",
      "seats": 20,
      "stops": [
       {
        "at": "14:50",
        "name": "Sample Oak Street at 1st",
        "stop": "5d577ee7-8ad0-4755-83f2-ebfa28624b93"
       },
       {
        "at": "14:56",
        "name": "Sample Creek Road at Mill",
        "stop": "6c89d721-36b7-4642-a556-e87459009410"
       },
       {
        "at": "15:02",
        "name": "Sample Ridge Court",
        "stop": "d1ea17f0-50d0-4835-bbc8-2c5d163fb227"
       },
       {
        "at": "15:08",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "6b81ba77-4aec-4adf-9028-1eea72cf7cfd"
       }
      ],
      "active": true,
      "campus": "837fd0cc-8c93-436d-a600-16aff8d91a49",
      "riders": 21,
      "direction": "From school",
      "tier_name": "Tier 1, high school",
      "campus_name": "Founders High (demo)"
     }
    ],
    "depot": "6ee34620-ebee-4e41-96b6-ab31e54bc21d",
    "seats": 20,
    "active": true,
    "driver": "0ac03832-f23e-4504-809a-b97878b78698",
    "vehicle": "1460bfea-e7c2-4cf4-a6ad-4c5806669c23",
    "depot_name": "North lot",
    "driver_name": "Hana Kowalski",
    "vehicle_number": "103"
   },
   {
    "id": "ff6e0cb5-81d7-45f0-94bc-9ecbbb8067b3",
    "name": "Route 1, Riverbend north",
    "runs": [
     {
      "id": "2f94235d-4778-406f-8660-7549383a6968",
      "name": "Riverbend north, morning",
      "over": false,
      "tier": "7505a07f-f646-4e05-be90-0be907ee3c6e",
      "seats": 71,
      "stops": [
       {
        "at": "07:20",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "6b81ba77-4aec-4adf-9028-1eea72cf7cfd"
       },
       {
        "at": "07:26",
        "name": "Sample Oak Street at 1st",
        "stop": "5d577ee7-8ad0-4755-83f2-ebfa28624b93"
       },
       {
        "at": "07:32",
        "name": "Sample Oak Street at 4th",
        "stop": "5f23496b-7efd-4830-b7c3-2bf3336f0918"
       },
       {
        "at": "07:38",
        "name": "Sample Creek Road at Mill",
        "stop": "6c89d721-36b7-4642-a556-e87459009410"
       }
      ],
      "active": true,
      "campus": "aa5b93cc-6373-45e4-afbb-89edc07654c6",
      "riders": 14,
      "direction": "To school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     },
     {
      "id": "9cd32c8e-63be-4aac-8955-93ee578f9d75",
      "name": "Riverbend north, afternoon",
      "over": false,
      "tier": "7505a07f-f646-4e05-be90-0be907ee3c6e",
      "seats": 71,
      "stops": [
       {
        "at": "15:35",
        "name": "Sample Creek Road at Mill",
        "stop": "6c89d721-36b7-4642-a556-e87459009410"
       },
       {
        "at": "15:41",
        "name": "Sample Oak Street at 4th",
        "stop": "5f23496b-7efd-4830-b7c3-2bf3336f0918"
       },
       {
        "at": "15:47",
        "name": "Sample Oak Street at 1st",
        "stop": "5d577ee7-8ad0-4755-83f2-ebfa28624b93"
       },
       {
        "at": "15:53",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "6b81ba77-4aec-4adf-9028-1eea72cf7cfd"
       }
      ],
      "active": true,
      "campus": "aa5b93cc-6373-45e4-afbb-89edc07654c6",
      "riders": 14,
      "direction": "From school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     }
    ],
    "depot": "b7ff0c97-6c50-4084-9355-a6da6c8200eb",
    "seats": 71,
    "active": true,
    "driver": "a8789788-e5d6-49b2-8347-2ed293abd61b",
    "vehicle": "ef576dce-2f21-423e-a588-3e1da61cd39f",
    "depot_name": "Central bus barn",
    "driver_name": "Ruth Castillo",
    "vehicle_number": "101"
   },
   {
    "id": "bef2fae6-31ed-46ce-872c-c68125651620",
    "name": "Route 4, Riverbend south",
    "runs": [
     {
      "id": "89a49ccc-96dc-403c-9a61-c27a5a9cd269",
      "name": "Riverbend south, morning",
      "over": false,
      "tier": "7505a07f-f646-4e05-be90-0be907ee3c6e",
      "seats": 47,
      "stops": [
       {
        "at": "07:25",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "d8cb5bbe-400b-48bd-8d62-5b74e2e4f42f"
       },
       {
        "at": "07:31",
        "name": "Sample Prairie Lane at Elm",
        "stop": "7d5b96b8-26e7-4f24-839a-31201944f288"
       },
       {
        "at": "07:37",
        "name": "Sample Orchard Way",
        "stop": "bd5eb70e-b73b-4498-8911-1f7635172bba"
       }
      ],
      "active": true,
      "campus": "aa5b93cc-6373-45e4-afbb-89edc07654c6",
      "riders": 0,
      "direction": "To school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     },
     {
      "id": "7f5638cc-7054-4d64-8b00-119533270aa7",
      "name": "Riverbend south, afternoon",
      "over": false,
      "tier": "7505a07f-f646-4e05-be90-0be907ee3c6e",
      "seats": 47,
      "stops": [
       {
        "at": "15:35",
        "name": "Sample Orchard Way",
        "stop": "bd5eb70e-b73b-4498-8911-1f7635172bba"
       },
       {
        "at": "15:41",
        "name": "Sample Prairie Lane at Elm",
        "stop": "7d5b96b8-26e7-4f24-839a-31201944f288"
       },
       {
        "at": "15:47",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "d8cb5bbe-400b-48bd-8d62-5b74e2e4f42f"
       }
      ],
      "active": true,
      "campus": "aa5b93cc-6373-45e4-afbb-89edc07654c6",
      "riders": 0,
      "direction": "From school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     }
    ],
    "depot": "b7ff0c97-6c50-4084-9355-a6da6c8200eb",
    "seats": 47,
    "active": true,
    "driver": null,
    "vehicle": "cad76c6c-9da3-4e98-b38b-b77d63ea5ad1",
    "depot_name": "Central bus barn",
    "driver_name": null,
    "vehicle_number": "104"
   }
  ],
  "sample": true,
  "allowed": true,
  "drivers": [
   {
    "id": "28104c8e-78bc-43b8-ade1-80da3f350abf",
    "name": "Devon Marsh"
   },
   {
    "id": "0ac03832-f23e-4504-809a-b97878b78698",
    "name": "Hana Kowalski"
   },
   {
    "id": "a8789788-e5d6-49b2-8347-2ed293abd61b",
    "name": "Ruth Castillo"
   }
  ],
  "campuses": [
   {
    "id": "837fd0cc-8c93-436d-a600-16aff8d91a49",
    "name": "Founders High (demo)"
   },
   {
    "id": "63a4b556-a5b7-4aeb-b7ac-e19d4617f92f",
    "name": "Lakeview Middle (demo)"
   },
   {
    "id": "aa5b93cc-6373-45e4-afbb-89edc07654c6",
    "name": "Riverbend Elementary (demo)"
   }
  ],
  "vehicles": [
   {
    "id": "2ec690fa-ca6a-4de1-abd4-1130f5187735",
    "label": "A1, School activity bus, 44 seats"
   },
   {
    "id": "ef576dce-2f21-423e-a588-3e1da61cd39f",
    "label": "101, School bus, 71 seats"
   },
   {
    "id": "b92f935b-436e-4d46-b59f-16a5b297365b",
    "label": "102, School bus, 71 seats"
   },
   {
    "id": "1460bfea-e7c2-4cf4-a6ad-4c5806669c23",
    "label": "103, School bus, 20 seats"
   },
   {
    "id": "cad76c6c-9da3-4e98-b38b-b77d63ea5ad1",
    "label": "104, School bus, 47 seats"
   },
   {
    "id": "543c66bb-5ea3-449f-ac25-979946d029ee",
    "label": "105, School bus, 71 seats"
   }
  ],
  "can_route": true
 },
 "tr_map": {
  "runs": [
   {
    "id": "dcdb9f7a-ab27-44bb-9417-9db2f5217160",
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
    "id": "7340fac8-1c88-41ab-92a0-d41124c5b7bc",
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
    "id": "1722410a-1825-493e-a8a8-bcdfbb4d1c49",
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
    "id": "814266ae-d98a-442f-a3d1-a7c10955c066",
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
    "id": "2f94235d-4778-406f-8660-7549383a6968",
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
    "id": "9cd32c8e-63be-4aac-8955-93ee578f9d75",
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
    "id": "89a49ccc-96dc-403c-9a61-c27a5a9cd269",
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
    "id": "7f5638cc-7054-4d64-8b00-119533270aa7",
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
    "id": "6c89d721-36b7-4642-a556-e87459009410",
    "lat": 31.036,
    "lng": -96.996,
    "name": "Sample Creek Road at Mill",
    "runs": 4,
    "boarding": 16,
    "description": "Gravel pull-off on the east side"
   },
   {
    "id": "70af4ca1-b95c-4247-8b0e-53a7586e77bc",
    "lat": 30.959,
    "lng": -97.012,
    "name": "Sample Depot Street at 9th",
    "runs": 2,
    "boarding": 8,
    "description": "Across from the feed store"
   },
   {
    "id": "5d577ee7-8ad0-4755-83f2-ebfa28624b93",
    "lat": 31.024,
    "lng": -97.031,
    "name": "Sample Oak Street at 1st",
    "runs": 4,
    "boarding": 18,
    "description": "Corner by the mailbox cluster"
   },
   {
    "id": "5f23496b-7efd-4830-b7c3-2bf3336f0918",
    "lat": 31.021,
    "lng": -97.018,
    "name": "Sample Oak Street at 4th",
    "runs": 2,
    "boarding": 8,
    "description": "In front of the park gate"
   },
   {
    "id": "bd5eb70e-b73b-4498-8911-1f7635172bba",
    "lat": 30.967,
    "lng": -97.029,
    "name": "Sample Orchard Way",
    "runs": 4,
    "boarding": 8,
    "description": "Entrance to the apartments"
   },
   {
    "id": "d8cb5bbe-400b-48bd-8d62-5b74e2e4f42f",
    "lat": 30.972,
    "lng": -96.959,
    "name": "Sample Prairie Lane at County Road 12",
    "runs": 4,
    "boarding": 8,
    "description": "By the green cattle gate"
   },
   {
    "id": "7d5b96b8-26e7-4f24-839a-31201944f288",
    "lat": 30.981,
    "lng": -96.973,
    "name": "Sample Prairie Lane at Elm",
    "runs": 4,
    "boarding": 8,
    "description": "Bus shelter"
   },
   {
    "id": "6b81ba77-4aec-4adf-9028-1eea72cf7cfd",
    "lat": 31.058,
    "lng": -97.044,
    "name": "Sample Quarry Road at Farm Road 7",
    "runs": 4,
    "boarding": 16,
    "description": "Wide shoulder, north side"
   },
   {
    "id": "d1ea17f0-50d0-4835-bbc8-2c5d163fb227",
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
    "id": "b7ff0c97-6c50-4084-9355-a6da6c8200eb",
    "lat": 30.988,
    "lng": -97.02,
    "name": "Central bus barn"
   },
   {
    "id": "6ee34620-ebee-4e41-96b6-ab31e54bc21d",
    "lat": 31.031,
    "lng": -96.994,
    "name": "North lot"
   }
  ],
  "sample": true,
  "allowed": true,
  "history": [
   {
    "at": "2026-12-08T00:16:10.442621+00:00",
    "by": "Sam Whitfield",
    "id": "de48118f-5531-42db-8fd7-73cd9ceb3f3f",
    "what": "stop",
    "label": "Moved Sample Ridge Court",
    "undone": false,
    "can_undo": true
   },
   {
    "at": "2026-09-30T00:34:10.442621+00:00",
    "by": "Sam Whitfield",
    "id": "5688e87b-6f2d-40c7-80e0-dba11088f725",
    "what": "stop",
    "label": "Added Sample Ridge Court",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-30T00:32:10.442621+00:00",
    "by": "Sam Whitfield",
    "id": "6af1afc3-368c-4457-b339-4b03c4bf819e",
    "what": "stop",
    "label": "Added Sample Quarry Road at Farm Road 7",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-30T00:30:10.442621+00:00",
    "by": "Sam Whitfield",
    "id": "a6354a8f-2852-45e5-bf8b-4f1200851b30",
    "what": "stop",
    "label": "Added Sample Prairie Lane at Elm",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-30T00:28:10.442621+00:00",
    "by": "Sam Whitfield",
    "id": "f1d16f56-ea7f-4d7d-8bf9-c63696905aaa",
    "what": "stop",
    "label": "Added Sample Prairie Lane at County Road 12",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-30T00:26:10.442621+00:00",
    "by": "Sam Whitfield",
    "id": "e3f4b48c-0d6e-41a0-8731-2469043a3195",
    "what": "stop",
    "label": "Added Sample Orchard Way",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-30T00:24:10.442621+00:00",
    "by": "Sam Whitfield",
    "id": "17b7ab9e-be6c-423e-862a-3f01c24ce5f9",
    "what": "stop",
    "label": "Added Sample Oak Street at 4th",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-30T00:22:10.442621+00:00",
    "by": "Sam Whitfield",
    "id": "0a8bae84-1ff7-4220-8370-956bc4ef62e6",
    "what": "stop",
    "label": "Added Sample Oak Street at 1st",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-30T00:20:10.442621+00:00",
    "by": "Sam Whitfield",
    "id": "4f808818-5962-44a2-af9c-39beabf406bb",
    "what": "stop",
    "label": "Added Sample Depot Street at 9th",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-30T00:18:10.442621+00:00",
    "by": "Sam Whitfield",
    "id": "aef69ff7-4558-4e03-9fc4-3f403f93e801",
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
  "id": "9cd32c8e-63be-4aac-8955-93ee578f9d75",
  "name": "Riverbend north, afternoon",
  "route": "Route 1, Riverbend north",
  "seats": 71,
  "stops": [
   {
    "at": "15:35",
    "seq": 1,
    "name": "Sample Creek Road at Mill",
    "stop": "6c89d721-36b7-4642-a556-e87459009410",
    "riders": 3,
    "description": "Gravel pull-off on the east side"
   },
   {
    "at": "15:41",
    "seq": 2,
    "name": "Sample Oak Street at 4th",
    "stop": "5f23496b-7efd-4830-b7c3-2bf3336f0918",
    "riders": 4,
    "description": "In front of the park gate"
   },
   {
    "at": "15:47",
    "seq": 3,
    "name": "Sample Oak Street at 1st",
    "stop": "5d577ee7-8ad0-4755-83f2-ebfa28624b93",
    "riders": 4,
    "description": "Corner by the mailbox cluster"
   },
   {
    "at": "15:53",
    "seq": 4,
    "name": "Sample Quarry Road at Farm Road 7",
    "stop": "6b81ba77-4aec-4adf-9028-1eea72cf7cfd",
    "riders": 3,
    "description": "Wide shoulder, north side"
   }
  ],
  "active": true,
  "campus": "aa5b93cc-6373-45e4-afbb-89edc07654c6",
  "riders": 14,
  "allowed": true,
  "route_id": "ff6e0cb5-81d7-45f0-94bc-9ecbbb8067b3",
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
    "id": "b7ff0c97-6c50-4084-9355-a6da6c8200eb",
    "name": "Central bus barn"
   },
   {
    "id": "6ee34620-ebee-4e41-96b6-ab31e54bc21d",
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
    "id": "28104c8e-78bc-43b8-ade1-80da3f350abf",
    "name": "Devon Marsh",
    "note": null,
    "depot": "b7ff0c97-6c50-4084-9355-a6da6c8200eb",
    "route": "Route 2, Lakeview south",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000012",
    "status": "Active",
    "depot_name": "Central bus barn"
   },
   {
    "id": "0ac03832-f23e-4504-809a-b97878b78698",
    "name": "Hana Kowalski",
    "note": null,
    "depot": "6ee34620-ebee-4e41-96b6-ab31e54bc21d",
    "route": "Route 3, Founders north",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000013",
    "status": "Active",
    "depot_name": "North lot"
   },
   {
    "id": "a8789788-e5d6-49b2-8347-2ed293abd61b",
    "name": "Ruth Castillo",
    "note": null,
    "depot": "b7ff0c97-6c50-4084-9355-a6da6c8200eb",
    "route": "Route 1, Riverbend north",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000011",
    "status": "Active",
    "depot_name": "Central bus barn"
   },
   {
    "id": "09b021ac-fe03-4fa9-8db6-ca666ba26b71",
    "name": "Otis Bell",
    "note": "On leave until spring (sample data)",
    "depot": "b7ff0c97-6c50-4084-9355-a6da6c8200eb",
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
    "id": "b7ff0c97-6c50-4084-9355-a6da6c8200eb",
    "lat": 30.988,
    "lng": -97.02,
    "name": "Central bus barn",
    "active": true,
    "address": "100 Sample Yard Road (made up)",
    "vehicles": 4
   },
   {
    "id": "6ee34620-ebee-4e41-96b6-ab31e54bc21d",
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
    "id": "2ec690fa-ca6a-4de1-abd4-1130f5187735",
    "kind": "School activity bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "6ee34620-ebee-4e41-96b6-ab31e54bc21d",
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
    "id": "ef576dce-2f21-423e-a588-3e1da61cd39f",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "b7ff0c97-6c50-4084-9355-a6da6c8200eb",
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
    "id": "b92f935b-436e-4d46-b59f-16a5b297365b",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "b7ff0c97-6c50-4084-9355-a6da6c8200eb",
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
    "id": "1460bfea-e7c2-4cf4-a6ad-4c5806669c23",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "6ee34620-ebee-4e41-96b6-ab31e54bc21d",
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
    "id": "cad76c6c-9da3-4e98-b38b-b77d63ea5ad1",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "b7ff0c97-6c50-4084-9355-a6da6c8200eb",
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
    "id": "543c66bb-5ea3-449f-ac25-979946d029ee",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": "In the shop: brakes (sample data)",
    "depot": "b7ff0c97-6c50-4084-9355-a6da6c8200eb",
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
 "tr_hazards": {
  "areas": [
   {
    "id": "cdd314cd-e582-4339-a013-153db201bfe6",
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
    "policy": "f83922a7-3ac9-4fb7-9f2d-da5ea7fba6ae",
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
    "id": "837fd0cc-8c93-436d-a600-16aff8d91a49",
    "lat": 30.972,
    "lng": -97.022,
    "name": "Founders High (demo)",
    "source": "Transportation",
    "landmark": "Front door flagpole (made up for the demo)"
   },
   {
    "id": "63a4b556-a5b7-4aeb-b7ac-e19d4617f92f",
    "lat": 30.948,
    "lng": -97.024,
    "name": "Lakeview Middle (demo)",
    "source": "Transportation",
    "landmark": "Bus loop entrance (made up for the demo)"
   },
   {
    "id": "aa5b93cc-6373-45e4-afbb-89edc07654c6",
    "lat": 30.97,
    "lng": -97.002,
    "name": "Riverbend Elementary (demo)",
    "source": "Transportation",
    "landmark": "Front door flagpole (made up for the demo)"
   }
  ],
  "policies": [
   {
    "id": "f83922a7-3ac9-4fb7-9f2d-da5ea7fba6ae",
    "mine": true,
    "areas": 1,
    "state": "Confirmed",
    "title": "Hazardous traffic areas (sample data)",
    "kept_at": "Made-up board meeting, item 7 (sample data)",
    "ended_on": null,
    "adopted_on": "2026-05-28",
    "recorded_at": "2026-06-02T00:16:10.442621+00:00",
    "recorded_by": "Sam Whitfield",
    "confirmed_at": "2026-06-07T00:16:10.442621+00:00",
    "confirmed_by": "Lena Okafor"
   }
  ],
  "can_route": true,
  "can_write": true,
  "to_review": 0,
  "can_confirm": false
 },
 "tr_eligibility_check": {
  "areas": [
   {
    "id": "cdd314cd-e582-4339-a013-153db201bfe6",
    "kind": "Hazardous traffic conditions",
    "name": "Sample Depot Street crossing",
    "counts": true,
    "policy": "Hazardous traffic areas (sample data)",
    "why_not": null
   }
  ],
  "rider": "a4b6586f-a88c-4404-9a65-8571d96b5279",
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
    "text": "The record shows 1.30 miles, measured on a map by a person, recorded by Sam Whitfield on December 13, 2026."
   },
   {
    "ok": true,
    "name": "Record and estimate",
    "text": "The record (1.30 miles) and the built-in estimate (1.25) are close."
   },
   {
    "ok": true,
    "name": "Hazardous area",
    "text": "Sample Depot Street crossing, named in \"Hazardous traffic areas (sample data)\", which the board adopted on May 28, 2026. Confirmed against the board's record by Lena Okafor."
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
  "inside": [
   {
    "id": "cdd314cd-e582-4339-a013-153db201bfe6",
    "kind": "Hazardous traffic conditions",
    "name": "Sample Depot Street crossing",
    "counts": true,
    "policy": "Hazardous traffic areas (sample data)"
   }
  ],
  "record": {
   "area": {
    "id": "cdd314cd-e582-4339-a013-153db201bfe6",
    "name": "Sample Depot Street crossing"
   },
   "note": "Crossing at Sample Depot Street (sample data)",
   "basis": null,
   "state": "Pause and confirm",
   "detail": null,
   "category": "Hazardous area",
   "distance": 1.3,
   "recorded_at": "2026-12-14T00:16:10.442621+00:00",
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
  "id": "6fae72d9-f61a-42b0-b5ad-906f1efefdb7",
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
 }
};
