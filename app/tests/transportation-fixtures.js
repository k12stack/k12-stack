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
    "id": "03064674-cdd9-44fe-b44a-3fadeefc02c9",
    "name": "Sofia Yamada",
    "grade": "6",
    "campus": "2e1a28df-109d-4f65-807f-3a87b5e6dddc",
    "review": "Student Records moved this rider to another campus. The old runs ended. Assign a run for the new campus.",
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "124a4f2d-3992-4420-8983-37607cea1863",
    "name": "Abel Meyer",
    "grade": "3",
    "campus": "481b5b6d-9d5a-4ae5-9dd1-571893924203",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "91623a93-d8f8-4bfe-8ebf-2da639c01a3c",
     "assignment": "25880e24-0fda-4cec-8250-21c77a132157"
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T19:30:20.880883+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "83548409-e3e0-49a1-a5a7-d12a9d50c564",
     "assignment": "575539fb-ddd3-4c31-9672-79bef5ab3a14"
    }
   },
   {
    "id": "90fd91cb-7183-41c7-b584-e29c81465681",
    "name": "Amara Santos",
    "grade": "K",
    "campus": "481b5b6d-9d5a-4ae5-9dd1-571893924203",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "7f96809f-aba0-4282-b297-798767f438e0",
    "name": "Ana Patel",
    "grade": "12",
    "campus": "41fc5060-5bd9-403c-9fc7-e2f3ab9be109",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "4accbccb-c287-4f36-b7cd-0e37f9cd93e1",
     "assignment": "6e6b1370-2ef0-42dc-bc26-88a0d63a437d"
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "82ab02a7-0de6-4906-b9c5-f504d849e4de",
     "assignment": "a09007d9-3c3c-49be-8523-f040fb1da88f"
    }
   },
   {
    "id": "5ccb1717-571f-4b63-a8e6-5bc8048a6a37",
    "name": "Ava Morales",
    "grade": "12",
    "campus": "41fc5060-5bd9-403c-9fc7-e2f3ab9be109",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "4accbccb-c287-4f36-b7cd-0e37f9cd93e1",
     "assignment": "b417e163-79f2-423d-a855-5b09c963e8e7"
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T19:30:20.880883+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "82ab02a7-0de6-4906-b9c5-f504d849e4de",
     "assignment": "8f8ef00f-9660-41bf-ac08-a2154732f514"
    }
   },
   {
    "id": "17410009-4645-45fa-903d-852b4a2d0e54",
    "name": "Ben Lopez",
    "grade": "10",
    "campus": "41fc5060-5bd9-403c-9fc7-e2f3ab9be109",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "4accbccb-c287-4f36-b7cd-0e37f9cd93e1",
     "assignment": "f4b5f891-a45e-4129-9d06-6faa00576659"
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T19:30:20.880883+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "82ab02a7-0de6-4906-b9c5-f504d849e4de",
     "assignment": "c54bbcf4-0a15-4416-8ff4-7ea56c8444dd"
    }
   },
   {
    "id": "bbe16f35-8706-476e-a372-ccf34106c4b3",
    "name": "Caleb Reyes",
    "grade": "10",
    "campus": "41fc5060-5bd9-403c-9fc7-e2f3ab9be109",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "4accbccb-c287-4f36-b7cd-0e37f9cd93e1",
     "assignment": "929389c3-3167-430f-8d8e-1bb79c0aed41"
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "82ab02a7-0de6-4906-b9c5-f504d849e4de",
     "assignment": "f019860c-0d95-4577-9db5-a16a59ceb940"
    }
   },
   {
    "id": "7aff48d4-f010-4278-b702-cd7e55412b0f",
    "name": "Clara Nguyen",
    "grade": "10",
    "campus": "41fc5060-5bd9-403c-9fc7-e2f3ab9be109",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "4accbccb-c287-4f36-b7cd-0e37f9cd93e1",
     "assignment": "54bec5a8-7205-4dce-9eb8-931bd9cfb334"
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "82ab02a7-0de6-4906-b9c5-f504d849e4de",
     "assignment": "d7eca62f-081a-404c-b01a-8c44ac465083"
    }
   },
   {
    "id": "6b23b489-170e-4253-93fc-4a34d6d48c73",
    "name": "Cole Brooks",
    "grade": "K",
    "campus": "481b5b6d-9d5a-4ae5-9dd1-571893924203",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "91623a93-d8f8-4bfe-8ebf-2da639c01a3c",
     "assignment": "2341338e-fe12-45a1-bd12-38d337a98e20"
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "83548409-e3e0-49a1-a5a7-d12a9d50c564",
     "assignment": "0e2fcc99-1471-4e4f-860d-e5917385ee2e"
    }
   },
   {
    "id": "71ae72ed-dffe-4b8b-9685-7b99eaea1fb6",
    "name": "Daisy Ibarra",
    "grade": "7",
    "campus": "2e1a28df-109d-4f65-807f-3a87b5e6dddc",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "2adeb5ef-1904-4026-b54a-bb90ee3de19c",
     "assignment": "41edfd43-bb36-4769-9701-08ed49fbdd48"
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T19:30:20.880883+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "3eb6a3d5-293e-4cac-8664-dea4ae96495b",
     "assignment": "16362507-ab44-4b69-b908-f1feeaa34a98"
    }
   },
   {
    "id": "864d8e61-11ac-4dd8-a51e-2fa97b1003ab",
    "name": "Dean Kim",
    "grade": "3",
    "campus": "481b5b6d-9d5a-4ae5-9dd1-571893924203",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "91623a93-d8f8-4bfe-8ebf-2da639c01a3c",
     "assignment": "6a842e97-28c2-4f50-af7a-907c543b25f2"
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "83548409-e3e0-49a1-a5a7-d12a9d50c564",
     "assignment": "f50eecae-0a4f-46db-8130-d2ab05b6bf26"
    }
   },
   {
    "id": "34be2618-daf8-4a7d-b6d5-878dac8087a5",
    "name": "Elena Harper",
    "grade": "12",
    "campus": "41fc5060-5bd9-403c-9fc7-e2f3ab9be109",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "4accbccb-c287-4f36-b7cd-0e37f9cd93e1",
     "assignment": "c356e46e-fa2a-466a-8b68-3ec064f2163b"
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T19:30:20.880883+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "82ab02a7-0de6-4906-b9c5-f504d849e4de",
     "assignment": "3f01f537-72fb-4cc3-a640-f8bfab04a1a9"
    }
   },
   {
    "id": "996c96ea-94aa-45ef-affa-2969d59cdce8",
    "name": "Elena Tran",
    "grade": "10",
    "campus": "41fc5060-5bd9-403c-9fc7-e2f3ab9be109",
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-21T19:30:20.880883+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "48d744c8-3222-4759-9d07-ed215efd6ea0",
    "name": "Eli Rivera",
    "grade": "K",
    "campus": "481b5b6d-9d5a-4ae5-9dd1-571893924203",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "b09cb345-60e3-4175-a3fa-ee4949a8ed41",
    "name": "Esme Harper",
    "grade": "K",
    "campus": "481b5b6d-9d5a-4ae5-9dd1-571893924203",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "91623a93-d8f8-4bfe-8ebf-2da639c01a3c",
     "assignment": "7f4dc0b9-9be2-4179-9ea1-944ae887eb2b"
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T19:30:20.880883+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "83548409-e3e0-49a1-a5a7-d12a9d50c564",
     "assignment": "60dad974-f80d-4ae5-93bf-45448fd48c67"
    }
   },
   {
    "id": "e03a79f0-c85d-4ee2-b14d-ed0fdd9258ff",
    "name": "Ezra Flores",
    "grade": "6",
    "campus": "2e1a28df-109d-4f65-807f-3a87b5e6dddc",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "2adeb5ef-1904-4026-b54a-bb90ee3de19c",
     "assignment": "6d6626bb-21ac-4627-9b69-dde6abcc2b74"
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T19:30:20.880883+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "3eb6a3d5-293e-4cac-8664-dea4ae96495b",
     "assignment": "3c2de61a-3eb4-484c-8621-a7e27ca12554"
    }
   },
   {
    "id": "6d6ceca4-6413-4414-a063-2534021b1ef7",
    "name": "Finn Brooks",
    "grade": "12",
    "campus": "41fc5060-5bd9-403c-9fc7-e2f3ab9be109",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "4accbccb-c287-4f36-b7cd-0e37f9cd93e1",
     "assignment": "2ebdf898-ae90-4898-9d12-df21e9788476"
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "82ab02a7-0de6-4906-b9c5-f504d849e4de",
     "assignment": "6e8d8d5e-7635-4eb3-ba56-77fbc140d6ed"
    }
   },
   {
    "id": "d69676ab-57fb-4ed5-8013-f42ea46b713c",
    "name": "Grant Reyes",
    "grade": "7",
    "campus": "2e1a28df-109d-4f65-807f-3a87b5e6dddc",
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-21T19:30:20.880883+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "59fb3483-2e97-41d2-8996-f592bf057b0d",
    "name": "Hazel Greene",
    "grade": "6",
    "campus": "2e1a28df-109d-4f65-807f-3a87b5e6dddc",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "2adeb5ef-1904-4026-b54a-bb90ee3de19c",
     "assignment": "45175857-47f9-4112-8f3d-09f4427e44f6"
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "3eb6a3d5-293e-4cac-8664-dea4ae96495b",
     "assignment": "ff6d6490-fcc5-4a74-a566-dd1c719c298e"
    }
   },
   {
    "id": "cbc89da9-b50b-456b-aa12-3f234d1c63b4",
    "name": "Hugo Wright",
    "grade": "3",
    "campus": "481b5b6d-9d5a-4ae5-9dd1-571893924203",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "c44db4b8-8fa4-4480-9d5d-35566669228c",
    "name": "Idris Singh",
    "grade": "7",
    "campus": "2e1a28df-109d-4f65-807f-3a87b5e6dddc",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "a9f45f4c-0ebe-4cbb-9a89-cbc733a39421",
    "name": "Iris Alvarez",
    "grade": "6",
    "campus": "2e1a28df-109d-4f65-807f-3a87b5e6dddc",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "2adeb5ef-1904-4026-b54a-bb90ee3de19c",
     "assignment": "f62a1e86-546e-4edd-9463-6f2c1db48162"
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "3eb6a3d5-293e-4cac-8664-dea4ae96495b",
     "assignment": "21926939-8e3f-4287-8b0f-5eda04bed6ea"
    }
   },
   {
    "id": "6fe2638d-a0ed-4f96-bf3f-6942d76567db",
    "name": "Ivy Mensah",
    "grade": "12",
    "campus": "41fc5060-5bd9-403c-9fc7-e2f3ab9be109",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "4accbccb-c287-4f36-b7cd-0e37f9cd93e1",
     "assignment": "c4293c43-85f5-40d1-970e-880a22e8a610"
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T19:30:20.880883+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "82ab02a7-0de6-4906-b9c5-f504d849e4de",
     "assignment": "1f7127bf-fa45-44e1-888a-a85e5d9fda61"
    }
   },
   {
    "id": "3d062b35-68d0-414b-bdd4-096ba5ff9419",
    "name": "Jay Chen",
    "grade": "7",
    "campus": "2e1a28df-109d-4f65-807f-3a87b5e6dddc",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "2adeb5ef-1904-4026-b54a-bb90ee3de19c",
     "assignment": "5fd656c7-7ee3-44db-9737-3b501448400e"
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "3eb6a3d5-293e-4cac-8664-dea4ae96495b",
     "assignment": "3fe169e1-e63c-46ea-85b2-cd6e2257a9e9"
    }
   },
   {
    "id": "ff0933c7-6d82-4801-bd11-d75c32840b83",
    "name": "Jonah Lindqvist",
    "grade": "6",
    "campus": "2e1a28df-109d-4f65-807f-3a87b5e6dddc",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "2adeb5ef-1904-4026-b54a-bb90ee3de19c",
     "assignment": "c1e9894d-e20c-4612-b29a-45a7462e0127"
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "3eb6a3d5-293e-4cac-8664-dea4ae96495b",
     "assignment": "7159a3a7-dd37-4a2b-8f7f-69cc9bfac684"
    }
   },
   {
    "id": "092bd166-6c27-49bd-878e-bc27c46d0311",
    "name": "Jude Meyer",
    "grade": "10",
    "campus": "41fc5060-5bd9-403c-9fc7-e2f3ab9be109",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "4accbccb-c287-4f36-b7cd-0e37f9cd93e1",
     "assignment": "26f1e34a-1d96-4d02-b92b-644549b8d618"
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "82ab02a7-0de6-4906-b9c5-f504d849e4de",
     "assignment": "73e5b2ac-d5dd-4111-b848-dbb43defe5bb"
    }
   },
   {
    "id": "0463baf5-cbdb-4945-951c-e23bb1dafb50",
    "name": "June Okoye",
    "grade": "K",
    "campus": "481b5b6d-9d5a-4ae5-9dd1-571893924203",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "91623a93-d8f8-4bfe-8ebf-2da639c01a3c",
     "assignment": "8a605849-c06e-48ec-8dc8-5433866b6804"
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "83548409-e3e0-49a1-a5a7-d12a9d50c564",
     "assignment": "6bd6b855-3ca3-41fc-9111-d34ed992663d"
    }
   },
   {
    "id": "7a8017c0-d89d-4390-9c3f-0ded44e8235f",
    "name": "Kira Nguyen",
    "grade": "3",
    "campus": "481b5b6d-9d5a-4ae5-9dd1-571893924203",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "91623a93-d8f8-4bfe-8ebf-2da639c01a3c",
     "assignment": "91802519-bbea-4cf6-8874-3f6bca882f4f"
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T19:30:20.880883+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "83548409-e3e0-49a1-a5a7-d12a9d50c564",
     "assignment": "04ed785c-71ae-41e2-b5fc-bf86ff2ca184"
    }
   },
   {
    "id": "abb5a90b-fb9d-448a-8853-b10221ffa2a1",
    "name": "Kofi Novak",
    "grade": "7",
    "campus": "2e1a28df-109d-4f65-807f-3a87b5e6dddc",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "2adeb5ef-1904-4026-b54a-bb90ee3de19c",
     "assignment": "7123b5bb-d063-4499-9b32-0701abf1ea84"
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T19:30:20.880883+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "3eb6a3d5-293e-4cac-8664-dea4ae96495b",
     "assignment": "624a1add-3bd2-4e50-a258-f2225c3b361e"
    }
   },
   {
    "id": "275449c1-2236-4d9e-beaf-918d38daff5d",
    "name": "Lena Ibarra",
    "grade": "3",
    "campus": "481b5b6d-9d5a-4ae5-9dd1-571893924203",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "91623a93-d8f8-4bfe-8ebf-2da639c01a3c",
     "assignment": "43467ad8-a2b1-4072-8ca6-3d33e9f5f082"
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T19:30:20.880883+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "83548409-e3e0-49a1-a5a7-d12a9d50c564",
     "assignment": "c3cc3489-2237-4ebe-9489-8295e95bbec4"
    }
   },
   {
    "id": "3b7b33c5-931e-41d9-9290-a2394cbaa9e0",
    "name": "Leo Hughes",
    "grade": "6",
    "campus": "2e1a28df-109d-4f65-807f-3a87b5e6dddc",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "2adeb5ef-1904-4026-b54a-bb90ee3de19c",
     "assignment": "9f437777-d9c3-46b8-80e6-18ddd32f75a4"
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T19:30:20.880883+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "3eb6a3d5-293e-4cac-8664-dea4ae96495b",
     "assignment": "05565d5e-e153-4490-816b-519bfb538384"
    }
   },
   {
    "id": "fa6e6bbf-a966-421c-9bd7-2687a5f79b0b",
    "name": "Liam Wright",
    "grade": "12",
    "campus": "41fc5060-5bd9-403c-9fc7-e2f3ab9be109",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Founders High (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "7bba61cb-c986-4e09-b381-b2d3b9716d2e",
    "name": "Lucy Schmidt",
    "grade": "10",
    "campus": "41fc5060-5bd9-403c-9fc7-e2f3ab9be109",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "4accbccb-c287-4f36-b7cd-0e37f9cd93e1",
     "assignment": "7fc7cc66-d404-4a70-a29c-4b4c97bfb2da"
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "82ab02a7-0de6-4906-b9c5-f504d849e4de",
     "assignment": "7c444d1a-4b4b-465f-b557-46fb926779e5"
    }
   },
   {
    "id": "3bd5cee8-abf1-48f9-b6e2-d1568c253830",
    "name": "Luke Walsh",
    "grade": "12",
    "campus": "41fc5060-5bd9-403c-9fc7-e2f3ab9be109",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Founders High (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "83e1cd37-a12f-439b-8d00-e257e9c77c46",
    "name": "Mateo Singh",
    "grade": "6",
    "campus": "2e1a28df-109d-4f65-807f-3a87b5e6dddc",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "24faef6b-6275-4845-a989-152d41e7fbe0",
    "name": "Maya Santos",
    "grade": "12",
    "campus": "41fc5060-5bd9-403c-9fc7-e2f3ab9be109",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "4accbccb-c287-4f36-b7cd-0e37f9cd93e1",
     "assignment": "5f2097dc-1b43-4929-ac57-2be4051f3e1f"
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T19:30:20.880883+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "82ab02a7-0de6-4906-b9c5-f504d849e4de",
     "assignment": "390d8255-6cde-4dce-af8d-d6b82e846199"
    }
   },
   {
    "id": "50642ff2-b3ec-4f77-8f3f-e68f9c8af3e1",
    "name": "Mia Rivera",
    "grade": "3",
    "campus": "481b5b6d-9d5a-4ae5-9dd1-571893924203",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "1af2a510-8965-4d94-9fea-9044ecc064d9",
    "name": "Miles Haddad",
    "grade": "6",
    "campus": "2e1a28df-109d-4f65-807f-3a87b5e6dddc",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "2adeb5ef-1904-4026-b54a-bb90ee3de19c",
     "assignment": "69aefcac-e0aa-46ac-81f4-3b3bdb66d1d3"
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "3eb6a3d5-293e-4cac-8664-dea4ae96495b",
     "assignment": "e9ffcefe-0582-4223-a5e1-79b9fbcb60d5"
    }
   },
   {
    "id": "b9c99985-1bd8-422b-8d47-1389f9acd94a",
    "name": "Miles Kim",
    "grade": "10",
    "campus": "41fc5060-5bd9-403c-9fc7-e2f3ab9be109",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "4accbccb-c287-4f36-b7cd-0e37f9cd93e1",
     "assignment": "a7004999-ca6f-414f-8e99-9ab4baa77bb8"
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "82ab02a7-0de6-4906-b9c5-f504d849e4de",
     "assignment": "a2d97535-6ef4-4fb4-9746-c0d84676c405"
    }
   },
   {
    "id": "9145cfa0-2eda-4736-82f1-9dee7e042196",
    "name": "Mina Khan",
    "grade": "7",
    "campus": "2e1a28df-109d-4f65-807f-3a87b5e6dddc",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "2adeb5ef-1904-4026-b54a-bb90ee3de19c",
     "assignment": "6bcb74c1-a1fe-4c1e-b4f1-4def10a91a66"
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "3eb6a3d5-293e-4cac-8664-dea4ae96495b",
     "assignment": "c6504172-8744-4b66-a15c-b3b227753363"
    }
   },
   {
    "id": "fc9bc510-a5d0-439d-828d-feb5cac9131e",
    "name": "Mina Mensah",
    "grade": "3",
    "campus": "481b5b6d-9d5a-4ae5-9dd1-571893924203",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "91623a93-d8f8-4bfe-8ebf-2da639c01a3c",
     "assignment": "4942edd2-69b5-40ff-96b3-95c27727a455"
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "83548409-e3e0-49a1-a5a7-d12a9d50c564",
     "assignment": "5cb171e7-405e-4fba-9645-46cd293998ca"
    }
   },
   {
    "id": "a08feb39-b2a8-40ff-acd8-4c9e14d10fd5",
    "name": "Naomi Ortega",
    "grade": "K",
    "campus": "481b5b6d-9d5a-4ae5-9dd1-571893924203",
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-21T19:30:20.880883+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "0d1d2696-a2a0-4f94-8650-2ee9a16b8783",
    "name": "Nico Dawson",
    "grade": "7",
    "campus": "2e1a28df-109d-4f65-807f-3a87b5e6dddc",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "2adeb5ef-1904-4026-b54a-bb90ee3de19c",
     "assignment": "a182b264-a4bc-488c-96d5-03c67ec556a9"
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T19:30:20.880883+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "3eb6a3d5-293e-4cac-8664-dea4ae96495b",
     "assignment": "7f286497-6464-466d-a78c-199d84649fb8"
    }
   },
   {
    "id": "6593cd5f-f2f0-40bc-9608-16d8d1f49657",
    "name": "Nina Castillo",
    "grade": "10",
    "campus": "41fc5060-5bd9-403c-9fc7-e2f3ab9be109",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "4accbccb-c287-4f36-b7cd-0e37f9cd93e1",
     "assignment": "72c95e33-97c0-4809-bafd-53459c4bba34"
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T19:30:20.880883+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "82ab02a7-0de6-4906-b9c5-f504d849e4de",
     "assignment": "7012fba5-0593-40f3-98dc-3f5402cc7bbb"
    }
   },
   {
    "id": "d15c9e54-173f-471c-8afd-203fbb44dde0",
    "name": "Noah Bennett",
    "grade": "12",
    "campus": "41fc5060-5bd9-403c-9fc7-e2f3ab9be109",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "4accbccb-c287-4f36-b7cd-0e37f9cd93e1",
     "assignment": "b7083635-b2cd-4522-bf89-24a20ba6b91f"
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "82ab02a7-0de6-4906-b9c5-f504d849e4de",
     "assignment": "ab4298bd-890f-4b22-9e42-209dfc21404a"
    }
   },
   {
    "id": "612a0104-7946-47c6-892d-cae6dff84ffe",
    "name": "Nora Okafor",
    "grade": "6",
    "campus": "2e1a28df-109d-4f65-807f-3a87b5e6dddc",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "2adeb5ef-1904-4026-b54a-bb90ee3de19c",
     "assignment": "86b07c8e-495d-4cad-bc9a-12a3a554c5bd"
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "3eb6a3d5-293e-4cac-8664-dea4ae96495b",
     "assignment": "5922af14-dc42-4919-a0b3-0d3198883183"
    }
   },
   {
    "id": "4a978472-14b9-409b-82b4-d49c9e58029f",
    "name": "Omar Novak",
    "grade": "10",
    "campus": "41fc5060-5bd9-403c-9fc7-e2f3ab9be109",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "4accbccb-c287-4f36-b7cd-0e37f9cd93e1",
     "assignment": "8bdb7e5b-78cb-411c-9704-f79469a5bf3e"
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T19:30:20.880883+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "82ab02a7-0de6-4906-b9c5-f504d849e4de",
     "assignment": "0a49af04-d892-47c8-bf6a-6a94d2a7ddb8"
    }
   },
   {
    "id": "25744c10-6d81-4c2c-811c-f82ea6aa8738",
    "name": "Opal Morales",
    "grade": "3",
    "campus": "481b5b6d-9d5a-4ae5-9dd1-571893924203",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "91623a93-d8f8-4bfe-8ebf-2da639c01a3c",
     "assignment": "4c235b0e-b98e-40fd-b015-6510fca83715"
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
     "recorded_at": "2026-12-16T19:30:20.880883+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "83548409-e3e0-49a1-a5a7-d12a9d50c564",
     "assignment": "9373d799-3a58-4082-8327-5840950a49da"
    }
   }
  ],
  "sample": true,
  "allowed": true,
  "campuses": [
   {
    "id": "41fc5060-5bd9-403c-9fc7-e2f3ab9be109",
    "name": "Founders High (demo)"
   },
   {
    "id": "2e1a28df-109d-4f65-807f-3a87b5e6dddc",
    "name": "Lakeview Middle (demo)"
   },
   {
    "id": "481b5b6d-9d5a-4ae5-9dd1-571893924203",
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
    "id": "ea722d06-6abb-4ff8-a709-6c6f1e721bad",
    "lat": 31.036,
    "lng": -96.996,
    "name": "Sample Creek Road at Mill",
    "runs": 4,
    "active": true,
    "description": "Gravel pull-off on the east side"
   },
   {
    "id": "7d76a4f6-776a-4020-af17-ed93d6f641b7",
    "lat": 30.959,
    "lng": -97.012,
    "name": "Sample Depot Street at 9th",
    "runs": 2,
    "active": true,
    "description": "Across from the feed store"
   },
   {
    "id": "3f70f665-f356-431c-ae31-0b174e3baf9b",
    "lat": 31.024,
    "lng": -97.031,
    "name": "Sample Oak Street at 1st",
    "runs": 4,
    "active": true,
    "description": "Corner by the mailbox cluster"
   },
   {
    "id": "3ece1424-3a31-4d75-8c88-42c70413f97d",
    "lat": 31.021,
    "lng": -97.018,
    "name": "Sample Oak Street at 4th",
    "runs": 2,
    "active": true,
    "description": "In front of the park gate"
   },
   {
    "id": "b0ccea4e-74d2-4fa0-805a-b36d627c6671",
    "lat": 30.967,
    "lng": -97.029,
    "name": "Sample Orchard Way",
    "runs": 4,
    "active": true,
    "description": "Entrance to the apartments"
   },
   {
    "id": "f048896a-fc40-495e-881e-f08a7fd2df60",
    "lat": 30.972,
    "lng": -96.959,
    "name": "Sample Prairie Lane at County Road 12",
    "runs": 4,
    "active": true,
    "description": "By the green cattle gate"
   },
   {
    "id": "8d65cff8-bfb4-49a8-b56a-10cceffa3fa9",
    "lat": 30.981,
    "lng": -96.973,
    "name": "Sample Prairie Lane at Elm",
    "runs": 4,
    "active": true,
    "description": "Bus shelter"
   },
   {
    "id": "50befdf1-8443-40d7-bd54-de76034a4532",
    "lat": 31.058,
    "lng": -97.044,
    "name": "Sample Quarry Road at Farm Road 7",
    "runs": 4,
    "active": true,
    "description": "Wide shoulder, north side"
   },
   {
    "id": "c1deae70-4650-4ae9-bab6-90b7b8c4c5a3",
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
    "id": "9cb3dea8-0c41-484b-8157-8ef95c4164eb",
    "name": "Tier 1, high school",
    "note": null,
    "campuses": [
     "41fc5060-5bd9-403c-9fc7-e2f3ab9be109"
    ],
    "bells_from": "Entered by Transportation. Campus bell schedules are not in the system yet.",
    "campus_names": [
     "Founders High (demo)"
    ],
    "morning_bell": "07:25",
    "afternoon_bell": "14:35"
   },
   {
    "id": "77512088-ddea-42df-84d0-11c4a8342682",
    "name": "Tier 2, elementary",
    "note": null,
    "campuses": [
     "481b5b6d-9d5a-4ae5-9dd1-571893924203"
    ],
    "bells_from": "Entered by Transportation. Campus bell schedules are not in the system yet.",
    "campus_names": [
     "Riverbend Elementary (demo)"
    ],
    "morning_bell": "08:05",
    "afternoon_bell": "15:20"
   },
   {
    "id": "98cccd2a-53e6-4f1a-b4d2-f006b1807b80",
    "name": "Tier 3, middle school",
    "note": null,
    "campuses": [
     "2e1a28df-109d-4f65-807f-3a87b5e6dddc"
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
    "id": "46db28e8-ce9d-40b8-a258-334a6cbe7f7b",
    "name": "Central bus barn"
   },
   {
    "id": "b3347448-95dc-4a6e-b677-fc7e9d49bc0f",
    "name": "North lot"
   }
  ],
  "routes": [
   {
    "id": "06d90eba-3398-4b87-8fc9-b41f2549ecc3",
    "name": "Route 2, Lakeview south",
    "runs": [
     {
      "id": "2adeb5ef-1904-4026-b54a-bb90ee3de19c",
      "name": "Lakeview south, morning",
      "over": false,
      "tier": "98cccd2a-53e6-4f1a-b4d2-f006b1807b80",
      "seats": 71,
      "stops": [
       {
        "at": "08:05",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "f048896a-fc40-495e-881e-f08a7fd2df60"
       },
       {
        "at": "08:11",
        "name": "Sample Prairie Lane at Elm",
        "stop": "8d65cff8-bfb4-49a8-b56a-10cceffa3fa9"
       },
       {
        "at": "08:17",
        "name": "Sample Depot Street at 9th",
        "stop": "7d76a4f6-776a-4020-af17-ed93d6f641b7"
       },
       {
        "at": "08:23",
        "name": "Sample Orchard Way",
        "stop": "b0ccea4e-74d2-4fa0-805a-b36d627c6671"
       }
      ],
      "active": true,
      "campus": "2e1a28df-109d-4f65-807f-3a87b5e6dddc",
      "riders": 16,
      "direction": "To school",
      "tier_name": "Tier 3, middle school",
      "campus_name": "Lakeview Middle (demo)"
     },
     {
      "id": "3eb6a3d5-293e-4cac-8664-dea4ae96495b",
      "name": "Lakeview south, afternoon",
      "over": false,
      "tier": "98cccd2a-53e6-4f1a-b4d2-f006b1807b80",
      "seats": 71,
      "stops": [
       {
        "at": "16:20",
        "name": "Sample Orchard Way",
        "stop": "b0ccea4e-74d2-4fa0-805a-b36d627c6671"
       },
       {
        "at": "16:26",
        "name": "Sample Depot Street at 9th",
        "stop": "7d76a4f6-776a-4020-af17-ed93d6f641b7"
       },
       {
        "at": "16:32",
        "name": "Sample Prairie Lane at Elm",
        "stop": "8d65cff8-bfb4-49a8-b56a-10cceffa3fa9"
       },
       {
        "at": "16:38",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "f048896a-fc40-495e-881e-f08a7fd2df60"
       }
      ],
      "active": true,
      "campus": "2e1a28df-109d-4f65-807f-3a87b5e6dddc",
      "riders": 16,
      "direction": "From school",
      "tier_name": "Tier 3, middle school",
      "campus_name": "Lakeview Middle (demo)"
     }
    ],
    "depot": "46db28e8-ce9d-40b8-a258-334a6cbe7f7b",
    "seats": 71,
    "active": true,
    "driver": "d7d717e6-e353-4886-bb2c-e145ea7244a2",
    "vehicle": "49f0224a-1c8e-4d01-9074-3cef0eaecd42",
    "depot_name": "Central bus barn",
    "driver_name": "Devon Marsh",
    "vehicle_number": "102"
   },
   {
    "id": "1e06e627-8f6a-438b-9609-964cd4ba8566",
    "name": "Route 3, Founders north",
    "runs": [
     {
      "id": "4accbccb-c287-4f36-b7cd-0e37f9cd93e1",
      "name": "Founders north, morning",
      "over": true,
      "tier": "9cb3dea8-0c41-484b-8157-8ef95c4164eb",
      "seats": 20,
      "stops": [
       {
        "at": "06:40",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "50befdf1-8443-40d7-bd54-de76034a4532"
       },
       {
        "at": "06:46",
        "name": "Sample Ridge Court",
        "stop": "c1deae70-4650-4ae9-bab6-90b7b8c4c5a3"
       },
       {
        "at": "06:52",
        "name": "Sample Creek Road at Mill",
        "stop": "ea722d06-6abb-4ff8-a709-6c6f1e721bad"
       },
       {
        "at": "06:58",
        "name": "Sample Oak Street at 1st",
        "stop": "3f70f665-f356-431c-ae31-0b174e3baf9b"
       }
      ],
      "active": true,
      "campus": "41fc5060-5bd9-403c-9fc7-e2f3ab9be109",
      "riders": 21,
      "direction": "To school",
      "tier_name": "Tier 1, high school",
      "campus_name": "Founders High (demo)"
     },
     {
      "id": "82ab02a7-0de6-4906-b9c5-f504d849e4de",
      "name": "Founders north, afternoon",
      "over": true,
      "tier": "9cb3dea8-0c41-484b-8157-8ef95c4164eb",
      "seats": 20,
      "stops": [
       {
        "at": "14:50",
        "name": "Sample Oak Street at 1st",
        "stop": "3f70f665-f356-431c-ae31-0b174e3baf9b"
       },
       {
        "at": "14:56",
        "name": "Sample Creek Road at Mill",
        "stop": "ea722d06-6abb-4ff8-a709-6c6f1e721bad"
       },
       {
        "at": "15:02",
        "name": "Sample Ridge Court",
        "stop": "c1deae70-4650-4ae9-bab6-90b7b8c4c5a3"
       },
       {
        "at": "15:08",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "50befdf1-8443-40d7-bd54-de76034a4532"
       }
      ],
      "active": true,
      "campus": "41fc5060-5bd9-403c-9fc7-e2f3ab9be109",
      "riders": 21,
      "direction": "From school",
      "tier_name": "Tier 1, high school",
      "campus_name": "Founders High (demo)"
     }
    ],
    "depot": "b3347448-95dc-4a6e-b677-fc7e9d49bc0f",
    "seats": 20,
    "active": true,
    "driver": "92d0c919-09d9-4783-9dcb-acaacb9ca43c",
    "vehicle": "b65ca4de-0ea6-4ee5-a27e-b090576301fa",
    "depot_name": "North lot",
    "driver_name": "Hana Kowalski",
    "vehicle_number": "103"
   },
   {
    "id": "a86bb2b2-2a07-473a-9731-a081c0ada039",
    "name": "Route 1, Riverbend north",
    "runs": [
     {
      "id": "91623a93-d8f8-4bfe-8ebf-2da639c01a3c",
      "name": "Riverbend north, morning",
      "over": false,
      "tier": "77512088-ddea-42df-84d0-11c4a8342682",
      "seats": 71,
      "stops": [
       {
        "at": "07:20",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "50befdf1-8443-40d7-bd54-de76034a4532"
       },
       {
        "at": "07:26",
        "name": "Sample Oak Street at 1st",
        "stop": "3f70f665-f356-431c-ae31-0b174e3baf9b"
       },
       {
        "at": "07:32",
        "name": "Sample Oak Street at 4th",
        "stop": "3ece1424-3a31-4d75-8c88-42c70413f97d"
       },
       {
        "at": "07:38",
        "name": "Sample Creek Road at Mill",
        "stop": "ea722d06-6abb-4ff8-a709-6c6f1e721bad"
       }
      ],
      "active": true,
      "campus": "481b5b6d-9d5a-4ae5-9dd1-571893924203",
      "riders": 14,
      "direction": "To school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     },
     {
      "id": "83548409-e3e0-49a1-a5a7-d12a9d50c564",
      "name": "Riverbend north, afternoon",
      "over": false,
      "tier": "77512088-ddea-42df-84d0-11c4a8342682",
      "seats": 71,
      "stops": [
       {
        "at": "15:35",
        "name": "Sample Creek Road at Mill",
        "stop": "ea722d06-6abb-4ff8-a709-6c6f1e721bad"
       },
       {
        "at": "15:41",
        "name": "Sample Oak Street at 4th",
        "stop": "3ece1424-3a31-4d75-8c88-42c70413f97d"
       },
       {
        "at": "15:47",
        "name": "Sample Oak Street at 1st",
        "stop": "3f70f665-f356-431c-ae31-0b174e3baf9b"
       },
       {
        "at": "15:53",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "50befdf1-8443-40d7-bd54-de76034a4532"
       }
      ],
      "active": true,
      "campus": "481b5b6d-9d5a-4ae5-9dd1-571893924203",
      "riders": 14,
      "direction": "From school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     }
    ],
    "depot": "46db28e8-ce9d-40b8-a258-334a6cbe7f7b",
    "seats": 71,
    "active": true,
    "driver": "01c111a0-edfd-41c2-b9c7-5907fd3211f3",
    "vehicle": "5f690f7a-7ae1-4e33-b860-4e3b53130840",
    "depot_name": "Central bus barn",
    "driver_name": "Ruth Castillo",
    "vehicle_number": "101"
   },
   {
    "id": "1e46ed94-07b5-449c-b05a-cae5c072371b",
    "name": "Route 4, Riverbend south",
    "runs": [
     {
      "id": "a9a9914d-52cd-43ee-a201-24b5678ba008",
      "name": "Riverbend south, morning",
      "over": false,
      "tier": "77512088-ddea-42df-84d0-11c4a8342682",
      "seats": 47,
      "stops": [
       {
        "at": "07:25",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "f048896a-fc40-495e-881e-f08a7fd2df60"
       },
       {
        "at": "07:31",
        "name": "Sample Prairie Lane at Elm",
        "stop": "8d65cff8-bfb4-49a8-b56a-10cceffa3fa9"
       },
       {
        "at": "07:37",
        "name": "Sample Orchard Way",
        "stop": "b0ccea4e-74d2-4fa0-805a-b36d627c6671"
       }
      ],
      "active": true,
      "campus": "481b5b6d-9d5a-4ae5-9dd1-571893924203",
      "riders": 0,
      "direction": "To school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     },
     {
      "id": "73c4f2cb-5f8d-4d77-93e6-5bf03b06ec9a",
      "name": "Riverbend south, afternoon",
      "over": false,
      "tier": "77512088-ddea-42df-84d0-11c4a8342682",
      "seats": 47,
      "stops": [
       {
        "at": "15:35",
        "name": "Sample Orchard Way",
        "stop": "b0ccea4e-74d2-4fa0-805a-b36d627c6671"
       },
       {
        "at": "15:41",
        "name": "Sample Prairie Lane at Elm",
        "stop": "8d65cff8-bfb4-49a8-b56a-10cceffa3fa9"
       },
       {
        "at": "15:47",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "f048896a-fc40-495e-881e-f08a7fd2df60"
       }
      ],
      "active": true,
      "campus": "481b5b6d-9d5a-4ae5-9dd1-571893924203",
      "riders": 0,
      "direction": "From school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     }
    ],
    "depot": "46db28e8-ce9d-40b8-a258-334a6cbe7f7b",
    "seats": 47,
    "active": true,
    "driver": null,
    "vehicle": "355698e2-4be7-4899-abde-658062c2e624",
    "depot_name": "Central bus barn",
    "driver_name": null,
    "vehicle_number": "104"
   }
  ],
  "sample": true,
  "allowed": true,
  "drivers": [
   {
    "id": "d7d717e6-e353-4886-bb2c-e145ea7244a2",
    "name": "Devon Marsh"
   },
   {
    "id": "92d0c919-09d9-4783-9dcb-acaacb9ca43c",
    "name": "Hana Kowalski"
   },
   {
    "id": "01c111a0-edfd-41c2-b9c7-5907fd3211f3",
    "name": "Ruth Castillo"
   }
  ],
  "campuses": [
   {
    "id": "41fc5060-5bd9-403c-9fc7-e2f3ab9be109",
    "name": "Founders High (demo)"
   },
   {
    "id": "2e1a28df-109d-4f65-807f-3a87b5e6dddc",
    "name": "Lakeview Middle (demo)"
   },
   {
    "id": "481b5b6d-9d5a-4ae5-9dd1-571893924203",
    "name": "Riverbend Elementary (demo)"
   }
  ],
  "vehicles": [
   {
    "id": "dc0d22f1-9799-4f51-9453-766e5c4730e9",
    "label": "A1, School activity bus, 44 seats"
   },
   {
    "id": "5f690f7a-7ae1-4e33-b860-4e3b53130840",
    "label": "101, School bus, 71 seats"
   },
   {
    "id": "49f0224a-1c8e-4d01-9074-3cef0eaecd42",
    "label": "102, School bus, 71 seats"
   },
   {
    "id": "b65ca4de-0ea6-4ee5-a27e-b090576301fa",
    "label": "103, School bus, 20 seats"
   },
   {
    "id": "355698e2-4be7-4899-abde-658062c2e624",
    "label": "104, School bus, 47 seats"
   },
   {
    "id": "ddf47591-cc4f-423d-9500-60f67ef4f68b",
    "label": "105, School bus, 71 seats"
   }
  ],
  "can_route": true
 },
 "tr_map": {
  "runs": [
   {
    "id": "2adeb5ef-1904-4026-b54a-bb90ee3de19c",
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
    "id": "3eb6a3d5-293e-4cac-8664-dea4ae96495b",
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
    "id": "4accbccb-c287-4f36-b7cd-0e37f9cd93e1",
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
    "id": "82ab02a7-0de6-4906-b9c5-f504d849e4de",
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
    "id": "91623a93-d8f8-4bfe-8ebf-2da639c01a3c",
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
    "id": "83548409-e3e0-49a1-a5a7-d12a9d50c564",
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
    "id": "a9a9914d-52cd-43ee-a201-24b5678ba008",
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
    "id": "73c4f2cb-5f8d-4d77-93e6-5bf03b06ec9a",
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
    "id": "ea722d06-6abb-4ff8-a709-6c6f1e721bad",
    "lat": 31.036,
    "lng": -96.996,
    "name": "Sample Creek Road at Mill",
    "runs": 4,
    "boarding": 16,
    "description": "Gravel pull-off on the east side"
   },
   {
    "id": "7d76a4f6-776a-4020-af17-ed93d6f641b7",
    "lat": 30.959,
    "lng": -97.012,
    "name": "Sample Depot Street at 9th",
    "runs": 2,
    "boarding": 8,
    "description": "Across from the feed store"
   },
   {
    "id": "3f70f665-f356-431c-ae31-0b174e3baf9b",
    "lat": 31.024,
    "lng": -97.031,
    "name": "Sample Oak Street at 1st",
    "runs": 4,
    "boarding": 18,
    "description": "Corner by the mailbox cluster"
   },
   {
    "id": "3ece1424-3a31-4d75-8c88-42c70413f97d",
    "lat": 31.021,
    "lng": -97.018,
    "name": "Sample Oak Street at 4th",
    "runs": 2,
    "boarding": 8,
    "description": "In front of the park gate"
   },
   {
    "id": "b0ccea4e-74d2-4fa0-805a-b36d627c6671",
    "lat": 30.967,
    "lng": -97.029,
    "name": "Sample Orchard Way",
    "runs": 4,
    "boarding": 8,
    "description": "Entrance to the apartments"
   },
   {
    "id": "f048896a-fc40-495e-881e-f08a7fd2df60",
    "lat": 30.972,
    "lng": -96.959,
    "name": "Sample Prairie Lane at County Road 12",
    "runs": 4,
    "boarding": 8,
    "description": "By the green cattle gate"
   },
   {
    "id": "8d65cff8-bfb4-49a8-b56a-10cceffa3fa9",
    "lat": 30.981,
    "lng": -96.973,
    "name": "Sample Prairie Lane at Elm",
    "runs": 4,
    "boarding": 8,
    "description": "Bus shelter"
   },
   {
    "id": "50befdf1-8443-40d7-bd54-de76034a4532",
    "lat": 31.058,
    "lng": -97.044,
    "name": "Sample Quarry Road at Farm Road 7",
    "runs": 4,
    "boarding": 16,
    "description": "Wide shoulder, north side"
   },
   {
    "id": "c1deae70-4650-4ae9-bab6-90b7b8c4c5a3",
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
    "id": "46db28e8-ce9d-40b8-a258-334a6cbe7f7b",
    "lat": 30.988,
    "lng": -97.02,
    "name": "Central bus barn"
   },
   {
    "id": "b3347448-95dc-4a6e-b677-fc7e9d49bc0f",
    "lat": 31.031,
    "lng": -96.994,
    "name": "North lot"
   }
  ],
  "sample": true,
  "allowed": true,
  "history": [
   {
    "at": "2026-12-10T19:30:20.880883+00:00",
    "by": "Sam Whitfield",
    "id": "7f7408a5-2af7-45ef-a44b-92620af1db1a",
    "what": "stop",
    "label": "Moved Sample Ridge Court",
    "undone": false,
    "can_undo": true
   },
   {
    "at": "2026-10-02T19:48:20.880883+00:00",
    "by": "Sam Whitfield",
    "id": "d06d6457-a885-4a3e-8040-6a74cc8909b7",
    "what": "stop",
    "label": "Added Sample Ridge Court",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T19:46:20.880883+00:00",
    "by": "Sam Whitfield",
    "id": "3225c104-e7e2-4abc-9b95-c856f087b26f",
    "what": "stop",
    "label": "Added Sample Quarry Road at Farm Road 7",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T19:44:20.880883+00:00",
    "by": "Sam Whitfield",
    "id": "290587f3-ae1b-4135-be1c-33634ae5bf1d",
    "what": "stop",
    "label": "Added Sample Prairie Lane at Elm",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T19:42:20.880883+00:00",
    "by": "Sam Whitfield",
    "id": "2a954aff-dd8c-498a-97ca-4ce72c4473f4",
    "what": "stop",
    "label": "Added Sample Prairie Lane at County Road 12",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T19:40:20.880883+00:00",
    "by": "Sam Whitfield",
    "id": "80338345-ffe8-4c86-a4da-6c8971cecf2e",
    "what": "stop",
    "label": "Added Sample Orchard Way",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T19:38:20.880883+00:00",
    "by": "Sam Whitfield",
    "id": "8f2fed04-bf53-440f-85c6-5e6487b7bbb6",
    "what": "stop",
    "label": "Added Sample Oak Street at 4th",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T19:36:20.880883+00:00",
    "by": "Sam Whitfield",
    "id": "00901bc4-edb9-43e8-bd78-43ea779d694c",
    "what": "stop",
    "label": "Added Sample Oak Street at 1st",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T19:34:20.880883+00:00",
    "by": "Sam Whitfield",
    "id": "08184f2e-58bd-4dd3-83fd-08dda63a8f04",
    "what": "stop",
    "label": "Added Sample Depot Street at 9th",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T19:32:20.880883+00:00",
    "by": "Sam Whitfield",
    "id": "5821639f-6b66-445b-90a2-2dc2e9de921a",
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
  "id": "83548409-e3e0-49a1-a5a7-d12a9d50c564",
  "name": "Riverbend north, afternoon",
  "route": "Route 1, Riverbend north",
  "seats": 71,
  "stops": [
   {
    "at": "15:35",
    "seq": 1,
    "name": "Sample Creek Road at Mill",
    "stop": "ea722d06-6abb-4ff8-a709-6c6f1e721bad",
    "riders": 3,
    "description": "Gravel pull-off on the east side"
   },
   {
    "at": "15:41",
    "seq": 2,
    "name": "Sample Oak Street at 4th",
    "stop": "3ece1424-3a31-4d75-8c88-42c70413f97d",
    "riders": 4,
    "description": "In front of the park gate"
   },
   {
    "at": "15:47",
    "seq": 3,
    "name": "Sample Oak Street at 1st",
    "stop": "3f70f665-f356-431c-ae31-0b174e3baf9b",
    "riders": 4,
    "description": "Corner by the mailbox cluster"
   },
   {
    "at": "15:53",
    "seq": 4,
    "name": "Sample Quarry Road at Farm Road 7",
    "stop": "50befdf1-8443-40d7-bd54-de76034a4532",
    "riders": 3,
    "description": "Wide shoulder, north side"
   }
  ],
  "active": true,
  "campus": "481b5b6d-9d5a-4ae5-9dd1-571893924203",
  "riders": 14,
  "allowed": true,
  "route_id": "a86bb2b2-2a07-473a-9731-a081c0ada039",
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
    "id": "46db28e8-ce9d-40b8-a258-334a6cbe7f7b",
    "name": "Central bus barn"
   },
   {
    "id": "b3347448-95dc-4a6e-b677-fc7e9d49bc0f",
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
    "id": "d7d717e6-e353-4886-bb2c-e145ea7244a2",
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
     "driver": "d7d717e6-e353-4886-bb2c-e145ea7244a2",
     "absence": null,
     "cleared": true,
     "inactive": false,
     "none_required": false
    },
    "depot": "46db28e8-ce9d-40b8-a258-334a6cbe7f7b",
    "route": "Route 2, Lakeview south",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000012",
    "status": "Active",
    "depot_name": "Central bus barn"
   },
   {
    "id": "92d0c919-09d9-4783-9dcb-acaacb9ca43c",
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
     "driver": "92d0c919-09d9-4783-9dcb-acaacb9ca43c",
     "absence": "Absent",
     "cleared": true,
     "inactive": false,
     "none_required": false
    },
    "depot": "b3347448-95dc-4a6e-b677-fc7e9d49bc0f",
    "route": "Route 3, Founders north",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000013",
    "status": "Active",
    "depot_name": "North lot"
   },
   {
    "id": "01c111a0-edfd-41c2-b9c7-5907fd3211f3",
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
     "driver": "01c111a0-edfd-41c2-b9c7-5907fd3211f3",
     "absence": null,
     "cleared": true,
     "inactive": false,
     "none_required": false
    },
    "depot": "46db28e8-ce9d-40b8-a258-334a6cbe7f7b",
    "route": "Route 1, Riverbend north",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000011",
    "status": "Active",
    "depot_name": "Central bus barn"
   },
   {
    "id": "f3df5f2b-f012-407a-ad2a-b024dc69f108",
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
     "driver": "f3df5f2b-f012-407a-ad2a-b024dc69f108",
     "absence": null,
     "cleared": false,
     "inactive": true,
     "none_required": false
    },
    "depot": "46db28e8-ce9d-40b8-a258-334a6cbe7f7b",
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
    "id": "46db28e8-ce9d-40b8-a258-334a6cbe7f7b",
    "lat": 30.988,
    "lng": -97.02,
    "name": "Central bus barn",
    "active": true,
    "address": "100 Sample Yard Road (made up)",
    "vehicles": 4
   },
   {
    "id": "b3347448-95dc-4a6e-b677-fc7e9d49bc0f",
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
    "id": "cfdb821a-0d81-4d43-aaa4-d84c92de435b",
    "day": "2026-12-13",
    "kind": "Pre-trip",
    "items": "Tires and wheels: Left rear tread looks low (sample data)",
    "number": "103",
    "vehicle": "b65ca4de-0ea6-4ee5-a27e-b090576301fa",
    "critical": false,
    "work_order": "WO-1065",
    "work_order_status": "Open"
   }
  ],
  "sample": true,
  "allowed": true,
  "vehicles": [
   {
    "id": "dc0d22f1-9799-4f51-9453-766e5c4730e9",
    "kind": "School activity bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "b3347448-95dc-4a6e-b677-fc7e9d49bc0f",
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
    "id": "5f690f7a-7ae1-4e33-b860-4e3b53130840",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "46db28e8-ce9d-40b8-a258-334a6cbe7f7b",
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
    "id": "49f0224a-1c8e-4d01-9074-3cef0eaecd42",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "46db28e8-ce9d-40b8-a258-334a6cbe7f7b",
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
    "id": "b65ca4de-0ea6-4ee5-a27e-b090576301fa",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "b3347448-95dc-4a6e-b677-fc7e9d49bc0f",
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
    "id": "355698e2-4be7-4899-abde-658062c2e624",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "46db28e8-ce9d-40b8-a258-334a6cbe7f7b",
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
    "id": "ddf47591-cc4f-423d-9500-60f67ef4f68b",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": "In the shop: brakes (sample data)",
    "depot": "46db28e8-ce9d-40b8-a258-334a6cbe7f7b",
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
    "id": "b5f62bd0-f764-4425-979c-2662d55261d4",
    "kind": "Pre-trip",
    "sort": 10,
    "label": "Brakes and air pressure",
    "active": true,
    "critical": true
   },
   {
    "id": "333f8743-6ab5-4060-8515-033fdef77d71",
    "kind": "Pre-trip",
    "sort": 20,
    "label": "Lights, flashers and stop arm",
    "active": true,
    "critical": true
   },
   {
    "id": "e1965570-6ef2-4108-abda-c0ac5b313949",
    "kind": "Pre-trip",
    "sort": 30,
    "label": "Emergency exits open and the alarm sounds",
    "active": true,
    "critical": true
   },
   {
    "id": "55e5f319-d791-44b4-add7-91f22acc8401",
    "kind": "Pre-trip",
    "sort": 40,
    "label": "Tires and wheels",
    "active": true,
    "critical": false
   },
   {
    "id": "fb662410-6133-46fe-ab48-06d09ce53fab",
    "kind": "Pre-trip",
    "sort": 50,
    "label": "Mirrors set and clean",
    "active": true,
    "critical": false
   },
   {
    "id": "d7b95dc1-40b2-4396-ad69-89a220095c85",
    "kind": "Pre-trip",
    "sort": 60,
    "label": "First aid kit and fire extinguisher on board",
    "active": true,
    "critical": false
   },
   {
    "id": "885c9658-8920-4282-bc3e-a0b1e35d4f52",
    "kind": "Post-trip",
    "sort": 10,
    "label": "Walked to the back: no one left on the bus",
    "active": true,
    "critical": true
   },
   {
    "id": "28ef7fe2-0ea3-4167-bbe3-a2db3cedaaa0",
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
    "id": "75035c22-9d9e-444e-856c-45fb847fe5bd",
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
    "policy": "5cef7907-4345-4d8d-b492-7c3b6b7ee391",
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
    "id": "41fc5060-5bd9-403c-9fc7-e2f3ab9be109",
    "lat": 30.972,
    "lng": -97.022,
    "name": "Founders High (demo)",
    "set_at": "2026-12-16T19:30:20.880883+00:00",
    "set_by": "Sam Whitfield",
    "source": "Transportation",
    "landmark": "Front door flagpole (made up for the demo)"
   },
   {
    "id": "2e1a28df-109d-4f65-807f-3a87b5e6dddc",
    "lat": 30.948,
    "lng": -97.024,
    "name": "Lakeview Middle (demo)",
    "set_at": "2026-12-16T19:30:20.880883+00:00",
    "set_by": "Sam Whitfield",
    "source": "Transportation",
    "landmark": "Bus loop entrance (made up for the demo)"
   },
   {
    "id": "481b5b6d-9d5a-4ae5-9dd1-571893924203",
    "lat": 30.97,
    "lng": -97.002,
    "name": "Riverbend Elementary (demo)",
    "set_at": "2026-12-16T19:30:20.880883+00:00",
    "set_by": "Sam Whitfield",
    "source": "Transportation",
    "landmark": "Front door flagpole (made up for the demo)"
   }
  ],
  "policies": [
   {
    "id": "5cef7907-4345-4d8d-b492-7c3b6b7ee391",
    "mine": true,
    "areas": 1,
    "state": "Confirmed",
    "title": "Hazardous traffic areas (sample data)",
    "kept_at": "Made-up board meeting, item 7 (sample data)",
    "ended_on": null,
    "adopted_on": "2026-05-30",
    "recorded_at": "2026-06-04T19:30:20.880883+00:00",
    "recorded_by": "Sam Whitfield",
    "confirmed_at": "2026-06-09T19:30:20.880883+00:00",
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
    "rider": "7594558a-cbf0-427e-8a74-0e7418e504b0",
    "since": "2026-11-26",
    "sample": true,
    "campus_name": "Riverbend Elementary (demo)"
   }
  ],
  "allowed": true,
  "all_runs": [
   {
    "id": "82ab02a7-0de6-4906-b9c5-f504d849e4de",
    "aide": null,
    "name": "Founders north, afternoon"
   },
   {
    "id": "4accbccb-c287-4f36-b7cd-0e37f9cd93e1",
    "aide": null,
    "name": "Founders north, morning"
   },
   {
    "id": "3eb6a3d5-293e-4cac-8664-dea4ae96495b",
    "aide": null,
    "name": "Lakeview south, afternoon"
   },
   {
    "id": "2adeb5ef-1904-4026-b54a-bb90ee3de19c",
    "aide": null,
    "name": "Lakeview south, morning"
   },
   {
    "id": "83548409-e3e0-49a1-a5a7-d12a9d50c564",
    "aide": null,
    "name": "Riverbend north, afternoon"
   },
   {
    "id": "91623a93-d8f8-4bfe-8ebf-2da639c01a3c",
    "aide": "Mia Torres",
    "name": "Riverbend north, morning"
   },
   {
    "id": "73c4f2cb-5f8d-4d77-93e6-5bf03b06ec9a",
    "aide": null,
    "name": "Riverbend south, afternoon"
   },
   {
    "id": "a9a9914d-52cd-43ee-a201-24b5678ba008",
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
    "id": "82ab02a7-0de6-4906-b9c5-f504d849e4de",
    "bus": "103",
    "name": "Founders north, afternoon"
   },
   {
    "id": "4accbccb-c287-4f36-b7cd-0e37f9cd93e1",
    "bus": "103",
    "name": "Founders north, morning"
   },
   {
    "id": "3eb6a3d5-293e-4cac-8664-dea4ae96495b",
    "bus": "102",
    "name": "Lakeview south, afternoon"
   },
   {
    "id": "2adeb5ef-1904-4026-b54a-bb90ee3de19c",
    "bus": "102",
    "name": "Lakeview south, morning"
   },
   {
    "id": "83548409-e3e0-49a1-a5a7-d12a9d50c564",
    "bus": "101",
    "name": "Riverbend north, afternoon"
   },
   {
    "id": "91623a93-d8f8-4bfe-8ebf-2da639c01a3c",
    "bus": "101",
    "name": "Riverbend north, morning"
   },
   {
    "id": "73c4f2cb-5f8d-4d77-93e6-5bf03b06ec9a",
    "bus": "104",
    "name": "Riverbend south, afternoon"
   },
   {
    "id": "a9a9914d-52cd-43ee-a201-24b5678ba008",
    "bus": "104",
    "name": "Riverbend south, morning"
   }
  ],
  "buses": [
   {
    "id": "5f690f7a-7ae1-4e33-b860-4e3b53130840",
    "number": "101"
   },
   {
    "id": "49f0224a-1c8e-4d01-9074-3cef0eaecd42",
    "number": "102"
   },
   {
    "id": "b65ca4de-0ea6-4ee5-a27e-b090576301fa",
    "number": "103"
   },
   {
    "id": "355698e2-4be7-4899-abde-658062c2e624",
    "number": "104"
   },
   {
    "id": "ddf47591-cc4f-423d-9500-60f67ef4f68b",
    "number": "105"
   },
   {
    "id": "dc0d22f1-9799-4f51-9453-766e5c4730e9",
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
    "id": "6aec5618-b094-4d60-8613-5df71446afe1",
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
    "id": "f1a44117-dbda-4d75-88b4-29269090f2a1",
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
    "id": "8557925b-fa4b-4d1a-b15b-d54374a16bcf",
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
    "route": "a86bb2b2-2a07-473a-9731-a081c0ada039",
    "active": true,
    "counts": [
     {
      "id": "5fe6c76e-36fa-48ba-855e-fa0af1119fc4",
      "riders": 12,
      "counted_on": "2026-09-01"
     },
     {
      "id": "2371e685-75fb-4175-8b53-772aa603e6e8",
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
    "route": "06d90eba-3398-4b87-8fc9-b41f2549ecc3",
    "active": true,
    "counts": [
     {
      "id": "97cf8de3-7cd0-4d7a-a396-7ad741b780e7",
      "riders": 14,
      "counted_on": "2026-09-01"
     },
     {
      "id": "cce264d2-0eb6-4252-93ef-e765a78c08bf",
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
    "route": "1e06e627-8f6a-438b-9609-964cd4ba8566",
    "active": true,
    "counts": [
     {
      "id": "7a7cc8c0-f600-4a32-9591-f200f8e5972c",
      "riders": 19,
      "counted_on": "2026-09-01"
     },
     {
      "id": "c8e2cb38-5b45-42b4-966a-3a897915735a",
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
    "route": "1e46ed94-07b5-449c-b05a-cae5c072371b",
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
    "id": "33f406d2-e976-48bc-be47-642d0db98f6d",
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
     "id": "7429a669-4b87-49af-9b3c-f50cb8e3cc0a",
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
    "vehicle": "5f690f7a-7ae1-4e33-b860-4e3b53130840",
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
    "vehicle": "49f0224a-1c8e-4d01-9074-3cef0eaecd42",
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
    "vehicle": "b65ca4de-0ea6-4ee5-a27e-b090576301fa",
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
    "vehicle": "355698e2-4be7-4899-abde-658062c2e624",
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
    "vehicle": "ddf47591-cc4f-423d-9500-60f67ef4f68b",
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
    "vehicle": "dc0d22f1-9799-4f51-9453-766e5c4730e9",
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
    "id": "8bce18d1-245f-47a9-af2a-2f8675bee4b0",
    "basis": "Sample data: a made-up due date for the demo, not one the State set.",
    "state": "Confirmed",
    "due_on": "2026-12-30",
    "report": "Operations Report",
    "filed_by": null,
    "filed_on": null,
    "filed_note": null,
    "remind_days": 30,
    "confirmed_at": "2026-12-16T19:30:21.416765+00:00",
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
    "id": "75035c22-9d9e-444e-856c-45fb847fe5bd",
    "kind": "Hazardous traffic conditions",
    "name": "Sample Depot Street crossing",
    "counts": true,
    "policy": "Hazardous traffic areas (sample data)",
    "why_not": null
   }
  ],
  "rider": "7aff48d4-f010-4278-b702-cd7e55412b0f",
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
    "id": "75035c22-9d9e-444e-856c-45fb847fe5bd",
    "name": "Sample Depot Street crossing"
   },
   "note": "Crossing at Sample Depot Street (sample data)",
   "basis": null,
   "state": "Pause and confirm",
   "detail": null,
   "category": "Hazardous area",
   "distance": 1.3,
   "recorded_at": "2026-12-16T19:30:20.880883+00:00",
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
  "id": "124a4f2d-3992-4420-8983-37607cea1863",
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
    "id": "74579cb3-981e-4ff0-a676-e864ce05a816",
    "name": "Ease the Riverbend north run",
    "note": "Moves its last morning stop to the south run (sample data)",
    "runs": 8,
    "state": "Dry run",
    "created_at": "2026-12-16T19:30:21.134977+00:00",
    "created_by": "Sam Whitfield",
    "planned_on": "2027-01-06",
    "published_runs": 0
   }
  ],
  "can_manage": true,
  "can_publish": true
 },
 "tr_scenario": {
  "id": "74579cb3-981e-4ff0-a676-e864ce05a816",
  "name": "Ease the Riverbend north run",
  "note": "Moves its last morning stop to the south run (sample data)",
  "open": true,
  "runs": [
   {
    "id": "9497907b-9fe7-424a-8230-dfc742664950",
    "keep": true,
    "kind": "Same",
    "name": "Founders north, morning",
    "over": true,
    "tier": "9cb3dea8-0c41-484b-8157-8ef95c4164eb",
    "drive": "Not needed",
    "route": "1e06e627-8f6a-438b-9609-964cd4ba8566",
    "seats": 20,
    "stops": [
     {
      "at": "06:40",
      "name": "Sample Quarry Road at Farm Road 7",
      "stop": "50befdf1-8443-40d7-bd54-de76034a4532",
      "riders": 5
     },
     {
      "at": "06:46",
      "name": "Sample Ridge Court",
      "stop": "c1deae70-4650-4ae9-bab6-90b7b8c4c5a3",
      "riders": 6
     },
     {
      "at": "06:52",
      "name": "Sample Creek Road at Mill",
      "stop": "ea722d06-6abb-4ff8-a709-6c6f1e721bad",
      "riders": 5
     },
     {
      "at": "06:58",
      "name": "Sample Oak Street at 1st",
      "stop": "3f70f665-f356-431c-ae31-0b174e3baf9b",
      "riders": 5
     }
    ],
    "campus": "41fc5060-5bd9-403c-9fc7-e2f3ab9be109",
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
    "id": "e406cc15-68b2-48ab-a6e0-3631e9168998",
    "keep": true,
    "kind": "Same",
    "name": "Founders north, afternoon",
    "over": true,
    "tier": "9cb3dea8-0c41-484b-8157-8ef95c4164eb",
    "drive": "Not needed",
    "route": "1e06e627-8f6a-438b-9609-964cd4ba8566",
    "seats": 20,
    "stops": [
     {
      "at": "14:50",
      "name": "Sample Oak Street at 1st",
      "stop": "3f70f665-f356-431c-ae31-0b174e3baf9b",
      "riders": 5
     },
     {
      "at": "14:56",
      "name": "Sample Creek Road at Mill",
      "stop": "ea722d06-6abb-4ff8-a709-6c6f1e721bad",
      "riders": 5
     },
     {
      "at": "15:02",
      "name": "Sample Ridge Court",
      "stop": "c1deae70-4650-4ae9-bab6-90b7b8c4c5a3",
      "riders": 6
     },
     {
      "at": "15:08",
      "name": "Sample Quarry Road at Farm Road 7",
      "stop": "50befdf1-8443-40d7-bd54-de76034a4532",
      "riders": 5
     }
    ],
    "campus": "41fc5060-5bd9-403c-9fc7-e2f3ab9be109",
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
    "id": "35c69ff8-0c8d-4211-9798-578f920cc966",
    "keep": true,
    "kind": "Same",
    "name": "Lakeview south, morning",
    "over": false,
    "tier": "98cccd2a-53e6-4f1a-b4d2-f006b1807b80",
    "drive": "Not needed",
    "route": "06d90eba-3398-4b87-8fc9-b41f2549ecc3",
    "seats": 71,
    "stops": [
     {
      "at": "08:05",
      "name": "Sample Prairie Lane at County Road 12",
      "stop": "f048896a-fc40-495e-881e-f08a7fd2df60",
      "riders": 4
     },
     {
      "at": "08:11",
      "name": "Sample Prairie Lane at Elm",
      "stop": "8d65cff8-bfb4-49a8-b56a-10cceffa3fa9",
      "riders": 4
     },
     {
      "at": "08:17",
      "name": "Sample Depot Street at 9th",
      "stop": "7d76a4f6-776a-4020-af17-ed93d6f641b7",
      "riders": 4
     },
     {
      "at": "08:23",
      "name": "Sample Orchard Way",
      "stop": "b0ccea4e-74d2-4fa0-805a-b36d627c6671",
      "riders": 4
     }
    ],
    "campus": "2e1a28df-109d-4f65-807f-3a87b5e6dddc",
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
    "id": "a5b0a83c-b7a4-41ed-8467-05df83d83fb9",
    "keep": true,
    "kind": "Same",
    "name": "Lakeview south, afternoon",
    "over": false,
    "tier": "98cccd2a-53e6-4f1a-b4d2-f006b1807b80",
    "drive": "Not needed",
    "route": "06d90eba-3398-4b87-8fc9-b41f2549ecc3",
    "seats": 71,
    "stops": [
     {
      "at": "16:20",
      "name": "Sample Orchard Way",
      "stop": "b0ccea4e-74d2-4fa0-805a-b36d627c6671",
      "riders": 4
     },
     {
      "at": "16:26",
      "name": "Sample Depot Street at 9th",
      "stop": "7d76a4f6-776a-4020-af17-ed93d6f641b7",
      "riders": 4
     },
     {
      "at": "16:32",
      "name": "Sample Prairie Lane at Elm",
      "stop": "8d65cff8-bfb4-49a8-b56a-10cceffa3fa9",
      "riders": 4
     },
     {
      "at": "16:38",
      "name": "Sample Prairie Lane at County Road 12",
      "stop": "f048896a-fc40-495e-881e-f08a7fd2df60",
      "riders": 4
     }
    ],
    "campus": "2e1a28df-109d-4f65-807f-3a87b5e6dddc",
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
    "id": "e2b9dfa4-4c9b-4f56-b520-4e753a33cc26",
    "keep": true,
    "kind": "Changed",
    "name": "Riverbend north, morning",
    "over": false,
    "tier": "77512088-ddea-42df-84d0-11c4a8342682",
    "drive": "Works",
    "route": "a86bb2b2-2a07-473a-9731-a081c0ada039",
    "seats": 71,
    "stops": [
     {
      "at": "07:20",
      "name": "Sample Quarry Road at Farm Road 7",
      "stop": "50befdf1-8443-40d7-bd54-de76034a4532",
      "riders": 3
     },
     {
      "at": "07:26",
      "name": "Sample Oak Street at 1st",
      "stop": "3f70f665-f356-431c-ae31-0b174e3baf9b",
      "riders": 4
     },
     {
      "at": "07:32",
      "name": "Sample Oak Street at 4th",
      "stop": "3ece1424-3a31-4d75-8c88-42c70413f97d",
      "riders": 4
     }
    ],
    "campus": "481b5b6d-9d5a-4ae5-9dd1-571893924203",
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
    "id": "5c9a170f-c2cd-4e52-ba54-96581b5282ad",
    "keep": true,
    "kind": "Changed",
    "name": "Riverbend south, morning",
    "over": false,
    "tier": "77512088-ddea-42df-84d0-11c4a8342682",
    "drive": "Not driven",
    "route": "1e46ed94-07b5-449c-b05a-cae5c072371b",
    "seats": 47,
    "stops": [
     {
      "at": "07:25",
      "name": "Sample Prairie Lane at County Road 12",
      "stop": "f048896a-fc40-495e-881e-f08a7fd2df60",
      "riders": 0
     },
     {
      "at": "07:31",
      "name": "Sample Prairie Lane at Elm",
      "stop": "8d65cff8-bfb4-49a8-b56a-10cceffa3fa9",
      "riders": 0
     },
     {
      "at": "07:37",
      "name": "Sample Orchard Way",
      "stop": "b0ccea4e-74d2-4fa0-805a-b36d627c6671",
      "riders": 0
     },
     {
      "at": "07:43",
      "name": "Sample Creek Road at Mill",
      "stop": "ea722d06-6abb-4ff8-a709-6c6f1e721bad",
      "riders": 3
     }
    ],
    "campus": "481b5b6d-9d5a-4ae5-9dd1-571893924203",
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
    "id": "6438e2cc-4d11-4c3d-ad65-876fc73cac89",
    "keep": true,
    "kind": "Same",
    "name": "Riverbend north, afternoon",
    "over": false,
    "tier": "77512088-ddea-42df-84d0-11c4a8342682",
    "drive": "Not needed",
    "route": "a86bb2b2-2a07-473a-9731-a081c0ada039",
    "seats": 71,
    "stops": [
     {
      "at": "15:35",
      "name": "Sample Creek Road at Mill",
      "stop": "ea722d06-6abb-4ff8-a709-6c6f1e721bad",
      "riders": 3
     },
     {
      "at": "15:41",
      "name": "Sample Oak Street at 4th",
      "stop": "3ece1424-3a31-4d75-8c88-42c70413f97d",
      "riders": 4
     },
     {
      "at": "15:47",
      "name": "Sample Oak Street at 1st",
      "stop": "3f70f665-f356-431c-ae31-0b174e3baf9b",
      "riders": 4
     },
     {
      "at": "15:53",
      "name": "Sample Quarry Road at Farm Road 7",
      "stop": "50befdf1-8443-40d7-bd54-de76034a4532",
      "riders": 3
     }
    ],
    "campus": "481b5b6d-9d5a-4ae5-9dd1-571893924203",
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
    "id": "c3fd0521-b4ff-4b23-8d58-921728794cde",
    "keep": true,
    "kind": "Same",
    "name": "Riverbend south, afternoon",
    "over": false,
    "tier": "77512088-ddea-42df-84d0-11c4a8342682",
    "drive": "Not needed",
    "route": "1e46ed94-07b5-449c-b05a-cae5c072371b",
    "seats": 47,
    "stops": [
     {
      "at": "15:35",
      "name": "Sample Orchard Way",
      "stop": "b0ccea4e-74d2-4fa0-805a-b36d627c6671",
      "riders": 0
     },
     {
      "at": "15:41",
      "name": "Sample Prairie Lane at Elm",
      "stop": "8d65cff8-bfb4-49a8-b56a-10cceffa3fa9",
      "riders": 0
     },
     {
      "at": "15:47",
      "name": "Sample Prairie Lane at County Road 12",
      "stop": "f048896a-fc40-495e-881e-f08a7fd2df60",
      "riders": 0
     }
    ],
    "campus": "481b5b6d-9d5a-4ae5-9dd1-571893924203",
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
    "id": "ea722d06-6abb-4ff8-a709-6c6f1e721bad",
    "name": "Sample Creek Road at Mill",
    "placed": true
   },
   {
    "id": "7d76a4f6-776a-4020-af17-ed93d6f641b7",
    "name": "Sample Depot Street at 9th",
    "placed": true
   },
   {
    "id": "3f70f665-f356-431c-ae31-0b174e3baf9b",
    "name": "Sample Oak Street at 1st",
    "placed": true
   },
   {
    "id": "3ece1424-3a31-4d75-8c88-42c70413f97d",
    "name": "Sample Oak Street at 4th",
    "placed": true
   },
   {
    "id": "b0ccea4e-74d2-4fa0-805a-b36d627c6671",
    "name": "Sample Orchard Way",
    "placed": true
   },
   {
    "id": "f048896a-fc40-495e-881e-f08a7fd2df60",
    "name": "Sample Prairie Lane at County Road 12",
    "placed": true
   },
   {
    "id": "8d65cff8-bfb4-49a8-b56a-10cceffa3fa9",
    "name": "Sample Prairie Lane at Elm",
    "placed": true
   },
   {
    "id": "50befdf1-8443-40d7-bd54-de76034a4532",
    "name": "Sample Quarry Road at Farm Road 7",
    "placed": true
   },
   {
    "id": "c1deae70-4650-4ae9-bab6-90b7b8c4c5a3",
    "name": "Sample Ridge Court",
    "placed": true
   }
  ],
  "tiers": [
   {
    "id": "9cb3dea8-0c41-484b-8157-8ef95c4164eb",
    "name": "Tier 1, high school",
    "campuses": [
     "41fc5060-5bd9-403c-9fc7-e2f3ab9be109"
    ]
   },
   {
    "id": "77512088-ddea-42df-84d0-11c4a8342682",
    "name": "Tier 2, elementary",
    "campuses": [
     "481b5b6d-9d5a-4ae5-9dd1-571893924203"
    ]
   },
   {
    "id": "98cccd2a-53e6-4f1a-b4d2-f006b1807b80",
    "name": "Tier 3, middle school",
    "campuses": [
     "2e1a28df-109d-4f65-807f-3a87b5e6dddc"
    ]
   }
  ],
  "routes": [
   {
    "id": "06d90eba-3398-4b87-8fc9-b41f2549ecc3",
    "name": "Route 2, Lakeview south",
    "label": "Route 2, Lakeview south, bus 102, 71 seats"
   },
   {
    "id": "1e06e627-8f6a-438b-9609-964cd4ba8566",
    "name": "Route 3, Founders north",
    "label": "Route 3, Founders north, bus 103, 20 seats"
   },
   {
    "id": "a86bb2b2-2a07-473a-9731-a081c0ada039",
    "name": "Route 1, Riverbend north",
    "label": "Route 1, Riverbend north, bus 101, 71 seats"
   },
   {
    "id": "1e46ed94-07b5-449c-b05a-cae5c072371b",
    "name": "Route 4, Riverbend south",
    "label": "Route 4, Riverbend south, bus 104, 47 seats"
   }
  ],
  "allowed": true,
  "drivers": [
   {
    "id": "d7d717e6-e353-4886-bb2c-e145ea7244a2",
    "name": "Devon Marsh"
   },
   {
    "id": "92d0c919-09d9-4783-9dcb-acaacb9ca43c",
    "name": "Hana Kowalski"
   },
   {
    "id": "01c111a0-edfd-41c2-b9c7-5907fd3211f3",
    "name": "Ruth Castillo"
   }
  ],
  "notices": [],
  "campuses": [
   {
    "id": "41fc5060-5bd9-403c-9fc7-e2f3ab9be109",
    "name": "Founders High (demo)"
   },
   {
    "id": "2e1a28df-109d-4f65-807f-3a87b5e6dddc",
    "name": "Lakeview Middle (demo)"
   },
   {
    "id": "481b5b6d-9d5a-4ae5-9dd1-571893924203",
    "name": "Riverbend Elementary (demo)"
   }
  ],
  "copied_at": "2026-12-12T19:30:21.134977+00:00",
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
  "id": "74579cb3-981e-4ff0-a676-e864ce05a816",
  "name": "Ease the Riverbend north run",
  "state": "Dry run",
  "stages": [
   {
    "runs": 2,
    "campus": "41fc5060-5bd9-403c-9fc7-e2f3ab9be109",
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
    "campus": "2e1a28df-109d-4f65-807f-3a87b5e6dddc",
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
    "campus": "481b5b6d-9d5a-4ae5-9dd1-571893924203",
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
   "campus": "481b5b6d-9d5a-4ae5-9dd1-571893924203",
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
    "run": "4accbccb-c287-4f36-b7cd-0e37f9cd93e1",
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
    "run": "91623a93-d8f8-4bfe-8ebf-2da639c01a3c",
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
    "run": "a9a9914d-52cd-43ee-a201-24b5678ba008",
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
    "run": "2adeb5ef-1904-4026-b54a-bb90ee3de19c",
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
    "run": "82ab02a7-0de6-4906-b9c5-f504d849e4de",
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
    "run": "83548409-e3e0-49a1-a5a7-d12a9d50c564",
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
    "run": "73c4f2cb-5f8d-4d77-93e6-5bf03b06ec9a",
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
    "run": "3eb6a3d5-293e-4cac-8664-dea4ae96495b",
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
    "vehicle": "5f690f7a-7ae1-4e33-b860-4e3b53130840",
    "speed_mph": null
   },
   {
    "at": "2026-12-15T13:20:00+00:00",
    "bus": "104",
    "lat": 30.977333,
    "lng": -96.979333,
    "vehicle": "355698e2-4be7-4899-abde-658062c2e624",
    "speed_mph": null
   }
  ],
  "units": [
   {
    "bus": "101",
    "unit": null,
    "vehicle": "5f690f7a-7ae1-4e33-b860-4e3b53130840"
   },
   {
    "bus": "102",
    "unit": null,
    "vehicle": "49f0224a-1c8e-4d01-9074-3cef0eaecd42"
   },
   {
    "bus": "103",
    "unit": null,
    "vehicle": "b65ca4de-0ea6-4ee5-a27e-b090576301fa"
   },
   {
    "bus": "104",
    "unit": null,
    "vehicle": "355698e2-4be7-4899-abde-658062c2e624"
   },
   {
    "bus": "105",
    "unit": null,
    "vehicle": "ddf47591-cc4f-423d-9500-60f67ef4f68b"
   },
   {
    "bus": "A1",
    "unit": null,
    "vehicle": "dc0d22f1-9799-4f51-9453-766e5c4730e9"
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
  "run": "4accbccb-c287-4f36-b7cd-0e37f9cd93e1",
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
