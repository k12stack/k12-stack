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
    "id": "12d62242-ae62-4af7-b316-cc4a6f025a7d",
    "name": "Rosa Tran",
    "grade": "7",
    "campus": "44de64c0-b3c7-49bf-930a-399de552f0eb",
    "review": "Student Records moved this rider to another campus. The old runs ended. Assign a run for the new campus.",
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "16803f12-bd9b-4bef-8529-11124ddb9653",
    "name": "Abel Meyer",
    "grade": "3",
    "campus": "64955125-13ea-4e86-97a4-3a05ebb538bd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "2e4d46cf-feae-426f-81e1-8239a556f4bb",
     "assignment": "3b2435c5-99b1-4b72-85e3-1dacba912465"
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T17:57:45.092307+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "0ed90967-afc3-4d9b-a1fd-703cdf411d10",
     "assignment": "6671c311-f292-46cc-9c56-899376875998"
    }
   },
   {
    "id": "a7770767-75aa-4f8c-bd05-3fd622f17068",
    "name": "Amara Santos",
    "grade": "K",
    "campus": "64955125-13ea-4e86-97a4-3a05ebb538bd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "de718f89-b81a-43bf-9ba4-a3285ccb3708",
    "name": "Ana Patel",
    "grade": "12",
    "campus": "912edfa1-f1fe-41b4-97fc-32a1dc488923",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "a1e01de0-9f96-47ec-b832-37c5912979d6",
     "assignment": "ddcfec53-7aa5-432a-89f8-ba698355c713"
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "c7d5e2ab-e404-43f0-be3f-12ff4e07dc3f",
     "assignment": "eb818f78-2c58-432d-a5d6-81e6a083c3a9"
    }
   },
   {
    "id": "858b0f4c-ae75-4ded-a425-1b1098ff3874",
    "name": "Ava Morales",
    "grade": "12",
    "campus": "912edfa1-f1fe-41b4-97fc-32a1dc488923",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "a1e01de0-9f96-47ec-b832-37c5912979d6",
     "assignment": "6d78d525-6e4b-4853-b460-2196ea4a5682"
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-14T17:57:45.092307+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "c7d5e2ab-e404-43f0-be3f-12ff4e07dc3f",
     "assignment": "ae12548c-47f7-4f80-b266-61e9d0eeccc9"
    }
   },
   {
    "id": "ed8d310b-5ed0-4345-931e-f96b52ed1b45",
    "name": "Ben Lopez",
    "grade": "10",
    "campus": "912edfa1-f1fe-41b4-97fc-32a1dc488923",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "a1e01de0-9f96-47ec-b832-37c5912979d6",
     "assignment": "10fa125d-9b25-4455-9f41-d6aeedb7f566"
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-14T17:57:45.092307+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "c7d5e2ab-e404-43f0-be3f-12ff4e07dc3f",
     "assignment": "a68874b0-8e7a-450d-9827-c35f6301147e"
    }
   },
   {
    "id": "e04bd490-1337-41ba-9e46-64fdaef79475",
    "name": "Caleb Reyes",
    "grade": "10",
    "campus": "912edfa1-f1fe-41b4-97fc-32a1dc488923",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "a1e01de0-9f96-47ec-b832-37c5912979d6",
     "assignment": "8e5edab9-55e2-45e6-869b-b550f16de2ef"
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "c7d5e2ab-e404-43f0-be3f-12ff4e07dc3f",
     "assignment": "df2ea119-b9f2-44a1-a26b-4ad5ef17232f"
    }
   },
   {
    "id": "34d6e098-c608-47ae-9b93-38e1956c8eb1",
    "name": "Clara Nguyen",
    "grade": "10",
    "campus": "912edfa1-f1fe-41b4-97fc-32a1dc488923",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "a1e01de0-9f96-47ec-b832-37c5912979d6",
     "assignment": "a0f09f56-e7fc-4e4e-9a11-bba902447bcc"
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "c7d5e2ab-e404-43f0-be3f-12ff4e07dc3f",
     "assignment": "a24fcc3a-dd97-4e80-87ea-d6feb5863cbd"
    }
   },
   {
    "id": "8e9caa26-9b5a-4a15-9d44-0f889de246e9",
    "name": "Cole Brooks",
    "grade": "K",
    "campus": "64955125-13ea-4e86-97a4-3a05ebb538bd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "2e4d46cf-feae-426f-81e1-8239a556f4bb",
     "assignment": "d3060503-7153-41e2-8daa-1bb72334e8c4"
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "0ed90967-afc3-4d9b-a1fd-703cdf411d10",
     "assignment": "da665193-13a2-4a60-927e-734f5a83c208"
    }
   },
   {
    "id": "00407289-d515-42fc-8015-d17a77ffe9f3",
    "name": "Daisy Ibarra",
    "grade": "7",
    "campus": "44de64c0-b3c7-49bf-930a-399de552f0eb",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "b25c8f60-2ad2-48b9-868e-f8896958d962",
     "assignment": "6a186205-79bd-45aa-9542-a2fc7b9a37cb"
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T17:57:45.092307+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "a692edf0-605b-4289-b90c-8674f3c4a19f",
     "assignment": "7f22f93c-d231-41a7-b8c1-7b58e0613f9d"
    }
   },
   {
    "id": "36663b9b-f01b-4da9-8d35-135d5fa9841b",
    "name": "Dean Kim",
    "grade": "3",
    "campus": "64955125-13ea-4e86-97a4-3a05ebb538bd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "2e4d46cf-feae-426f-81e1-8239a556f4bb",
     "assignment": "f2ba01e7-3c8f-4ce4-a6d9-b4231f45ed17"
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "0ed90967-afc3-4d9b-a1fd-703cdf411d10",
     "assignment": "c6c15a74-6044-4f22-8d0d-116cbe186127"
    }
   },
   {
    "id": "521e87ee-561d-45d5-8043-a0ebdc1f3d2e",
    "name": "Elena Harper",
    "grade": "12",
    "campus": "912edfa1-f1fe-41b4-97fc-32a1dc488923",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "a1e01de0-9f96-47ec-b832-37c5912979d6",
     "assignment": "e80192db-2674-4809-a7f9-f3b3f6e60e0b"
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-14T17:57:45.092307+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "c7d5e2ab-e404-43f0-be3f-12ff4e07dc3f",
     "assignment": "8cdadb92-6534-46b0-bec4-50ae65bc2fff"
    }
   },
   {
    "id": "11e85e44-1076-45b6-bd12-f473505b87b0",
    "name": "Elena Tran",
    "grade": "10",
    "campus": "912edfa1-f1fe-41b4-97fc-32a1dc488923",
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-19T17:57:45.092307+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "19a82d9a-4de1-48a7-b576-77914ab47755",
    "name": "Eli Rivera",
    "grade": "K",
    "campus": "64955125-13ea-4e86-97a4-3a05ebb538bd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "9774095d-df68-4ef8-9460-00368314b57c",
    "name": "Esme Harper",
    "grade": "K",
    "campus": "64955125-13ea-4e86-97a4-3a05ebb538bd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "2e4d46cf-feae-426f-81e1-8239a556f4bb",
     "assignment": "88b84f8a-1a1e-48b2-b344-f4cf7d410370"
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T17:57:45.092307+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "0ed90967-afc3-4d9b-a1fd-703cdf411d10",
     "assignment": "34a89616-702f-479d-a117-4e50d7b0e495"
    }
   },
   {
    "id": "084f3987-72a0-412f-8551-814623cba0a1",
    "name": "Ezra Flores",
    "grade": "6",
    "campus": "44de64c0-b3c7-49bf-930a-399de552f0eb",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "b25c8f60-2ad2-48b9-868e-f8896958d962",
     "assignment": "62459de7-c3cb-4716-9fb4-babae114bdce"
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-14T17:57:45.092307+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "a692edf0-605b-4289-b90c-8674f3c4a19f",
     "assignment": "fb0db2d7-2cd9-4069-b0a4-18b940f16bf1"
    }
   },
   {
    "id": "2af8d3eb-8a68-421b-a949-56b82ff0f668",
    "name": "Finn Brooks",
    "grade": "12",
    "campus": "912edfa1-f1fe-41b4-97fc-32a1dc488923",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "a1e01de0-9f96-47ec-b832-37c5912979d6",
     "assignment": "2d7b97bd-5680-4647-834f-87509aa0808d"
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "c7d5e2ab-e404-43f0-be3f-12ff4e07dc3f",
     "assignment": "f48d4c5b-8815-4204-8f6d-c2060d0d2833"
    }
   },
   {
    "id": "5b73f901-55c9-4d1f-aa31-d80650686d1c",
    "name": "Grant Reyes",
    "grade": "7",
    "campus": "44de64c0-b3c7-49bf-930a-399de552f0eb",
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-19T17:57:45.092307+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "9a87e6d0-43d8-4a75-9723-6f11dd0280d0",
    "name": "Hazel Greene",
    "grade": "6",
    "campus": "44de64c0-b3c7-49bf-930a-399de552f0eb",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "b25c8f60-2ad2-48b9-868e-f8896958d962",
     "assignment": "16d402d1-cb00-4892-89a1-1fea80ecd7df"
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "a692edf0-605b-4289-b90c-8674f3c4a19f",
     "assignment": "26380af9-7ff9-496d-b0e4-96fce67f5fcf"
    }
   },
   {
    "id": "17d4b251-fe1a-45e5-8dbb-b5b3b827dad6",
    "name": "Hugo Wright",
    "grade": "3",
    "campus": "64955125-13ea-4e86-97a4-3a05ebb538bd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "ec5fde67-d9b9-46ed-b7ba-863a4ac312f8",
    "name": "Idris Singh",
    "grade": "7",
    "campus": "44de64c0-b3c7-49bf-930a-399de552f0eb",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "21a6e823-4e64-4582-bcd8-bc25801b1967",
    "name": "Iris Alvarez",
    "grade": "6",
    "campus": "44de64c0-b3c7-49bf-930a-399de552f0eb",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "b25c8f60-2ad2-48b9-868e-f8896958d962",
     "assignment": "62057990-c2e3-40fd-9fbb-d495ca1e4e27"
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "a692edf0-605b-4289-b90c-8674f3c4a19f",
     "assignment": "044c59d1-c0ad-4ce8-8f51-f1235a8b16c3"
    }
   },
   {
    "id": "6f1705cf-3819-4322-9700-0d3d886a5a16",
    "name": "Ivy Mensah",
    "grade": "12",
    "campus": "912edfa1-f1fe-41b4-97fc-32a1dc488923",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "a1e01de0-9f96-47ec-b832-37c5912979d6",
     "assignment": "bcffbc96-c9fb-4f84-acc4-4b4f6b64ac51"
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T17:57:45.092307+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "c7d5e2ab-e404-43f0-be3f-12ff4e07dc3f",
     "assignment": "e5a14cfd-44db-42d3-b7ad-ecdd740472d2"
    }
   },
   {
    "id": "d2940be5-faa8-4b7a-ac1b-137b292689a2",
    "name": "Jay Chen",
    "grade": "7",
    "campus": "44de64c0-b3c7-49bf-930a-399de552f0eb",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "b25c8f60-2ad2-48b9-868e-f8896958d962",
     "assignment": "38fb39c0-5b8b-4680-86f2-87de02b40c4f"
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "a692edf0-605b-4289-b90c-8674f3c4a19f",
     "assignment": "8287b785-b453-4930-8791-ffd4f60ca878"
    }
   },
   {
    "id": "5a2ca733-cca7-4ee5-b8d3-7fbca15019d2",
    "name": "Jonah Lindqvist",
    "grade": "6",
    "campus": "44de64c0-b3c7-49bf-930a-399de552f0eb",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "b25c8f60-2ad2-48b9-868e-f8896958d962",
     "assignment": "813ca3a4-1dec-4a0c-b87c-b464c947e52e"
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "a692edf0-605b-4289-b90c-8674f3c4a19f",
     "assignment": "3ed0dd89-ce89-48fe-8b38-5f6e2fbe54b8"
    }
   },
   {
    "id": "8955fd3a-59f6-4add-b2f0-f0f107f9c44f",
    "name": "Jude Meyer",
    "grade": "10",
    "campus": "912edfa1-f1fe-41b4-97fc-32a1dc488923",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "a1e01de0-9f96-47ec-b832-37c5912979d6",
     "assignment": "6020130c-a12a-45e1-bfc5-016b19f5ee4b"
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "c7d5e2ab-e404-43f0-be3f-12ff4e07dc3f",
     "assignment": "6c0b73dd-b950-40ca-b6d3-7ab445727444"
    }
   },
   {
    "id": "e8a0d70e-02c3-4f30-b8d3-f8b49da2468a",
    "name": "June Okoye",
    "grade": "K",
    "campus": "64955125-13ea-4e86-97a4-3a05ebb538bd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "2e4d46cf-feae-426f-81e1-8239a556f4bb",
     "assignment": "2a44eb3b-93a0-4df2-9881-9523712fcb05"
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "0ed90967-afc3-4d9b-a1fd-703cdf411d10",
     "assignment": "6a4ec1ec-41c2-46ab-bb9e-80026828ba2a"
    }
   },
   {
    "id": "86273190-b5e6-44cb-b795-fba539b1c214",
    "name": "Kira Nguyen",
    "grade": "3",
    "campus": "64955125-13ea-4e86-97a4-3a05ebb538bd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "2e4d46cf-feae-426f-81e1-8239a556f4bb",
     "assignment": "48f15ef4-d0a5-41b3-82d6-ffb0170467d0"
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-14T17:57:45.092307+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "0ed90967-afc3-4d9b-a1fd-703cdf411d10",
     "assignment": "39a04e2e-b5cc-47fc-98ad-0c3a4f1cd810"
    }
   },
   {
    "id": "cf667c13-fea1-42b0-b865-c86193190407",
    "name": "Kofi Novak",
    "grade": "7",
    "campus": "44de64c0-b3c7-49bf-930a-399de552f0eb",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "b25c8f60-2ad2-48b9-868e-f8896958d962",
     "assignment": "22588a7a-184b-4b13-85db-47b486742931"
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T17:57:45.092307+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "a692edf0-605b-4289-b90c-8674f3c4a19f",
     "assignment": "e4e97355-0650-4705-be40-7a4bcfcf5a2e"
    }
   },
   {
    "id": "989d638c-2bd9-4f36-9b73-30b6825f20ed",
    "name": "Lena Ibarra",
    "grade": "3",
    "campus": "64955125-13ea-4e86-97a4-3a05ebb538bd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "2e4d46cf-feae-426f-81e1-8239a556f4bb",
     "assignment": "aacbdce4-31fe-4b09-bf12-813696c75f42"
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-14T17:57:45.092307+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "0ed90967-afc3-4d9b-a1fd-703cdf411d10",
     "assignment": "a3658375-5154-4eef-9dd2-9cfff716c766"
    }
   },
   {
    "id": "be72abd3-b1dd-4a44-8c2d-ebd90a491a6b",
    "name": "Leo Hughes",
    "grade": "6",
    "campus": "44de64c0-b3c7-49bf-930a-399de552f0eb",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "b25c8f60-2ad2-48b9-868e-f8896958d962",
     "assignment": "2db7fe74-0cd2-43b5-b698-838ac2191dfd"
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-14T17:57:45.092307+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "a692edf0-605b-4289-b90c-8674f3c4a19f",
     "assignment": "acf58ee9-c760-4976-bfc8-265a07805906"
    }
   },
   {
    "id": "9c58a360-35c5-4874-b079-000ad942000a",
    "name": "Liam Wright",
    "grade": "12",
    "campus": "912edfa1-f1fe-41b4-97fc-32a1dc488923",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Founders High (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "392312f0-c1a9-4135-8bdc-7df831083dd9",
    "name": "Lucy Schmidt",
    "grade": "10",
    "campus": "912edfa1-f1fe-41b4-97fc-32a1dc488923",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "a1e01de0-9f96-47ec-b832-37c5912979d6",
     "assignment": "c3066572-c2e7-4fed-9375-98276360a429"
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "c7d5e2ab-e404-43f0-be3f-12ff4e07dc3f",
     "assignment": "46408d88-f1e3-42da-8128-510189b4c34b"
    }
   },
   {
    "id": "3a8c82ab-5ff7-4de2-b689-82a519af2f65",
    "name": "Luke Walsh",
    "grade": "12",
    "campus": "912edfa1-f1fe-41b4-97fc-32a1dc488923",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Founders High (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "6b3703b0-ebeb-48ea-89f0-9836c4afd6d2",
    "name": "Mateo Singh",
    "grade": "6",
    "campus": "44de64c0-b3c7-49bf-930a-399de552f0eb",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "808b3965-a2f3-4915-8ee2-2efa19e842e3",
    "name": "Maya Santos",
    "grade": "12",
    "campus": "912edfa1-f1fe-41b4-97fc-32a1dc488923",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "a1e01de0-9f96-47ec-b832-37c5912979d6",
     "assignment": "80360f69-687f-4177-b852-e6c66cebc6ae"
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T17:57:45.092307+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "c7d5e2ab-e404-43f0-be3f-12ff4e07dc3f",
     "assignment": "15cf0c5d-b744-4a05-a5fb-eee7ec134f77"
    }
   },
   {
    "id": "ae8df435-3f48-4a69-9bf6-f5aee4c68253",
    "name": "Mia Rivera",
    "grade": "3",
    "campus": "64955125-13ea-4e86-97a4-3a05ebb538bd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "e2f084ce-c4a2-4a76-8d99-ccbdce549a2a",
    "name": "Miles Haddad",
    "grade": "6",
    "campus": "44de64c0-b3c7-49bf-930a-399de552f0eb",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "b25c8f60-2ad2-48b9-868e-f8896958d962",
     "assignment": "74d6c5ff-9d83-43ce-8f04-ccc74237d135"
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "a692edf0-605b-4289-b90c-8674f3c4a19f",
     "assignment": "895b4f7a-ed07-4534-9cb1-4dce32023af3"
    }
   },
   {
    "id": "babe58aa-74b9-40f9-aa6a-b851a2fe80ce",
    "name": "Miles Kim",
    "grade": "10",
    "campus": "912edfa1-f1fe-41b4-97fc-32a1dc488923",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "a1e01de0-9f96-47ec-b832-37c5912979d6",
     "assignment": "f36c69c9-36d9-40f3-8a70-5956005fed77"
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "c7d5e2ab-e404-43f0-be3f-12ff4e07dc3f",
     "assignment": "e9ea9d10-a26e-4a40-b0f8-d05875a942a3"
    }
   },
   {
    "id": "d508d85b-2126-45e4-a80d-7a761e712147",
    "name": "Mina Khan",
    "grade": "7",
    "campus": "44de64c0-b3c7-49bf-930a-399de552f0eb",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "b25c8f60-2ad2-48b9-868e-f8896958d962",
     "assignment": "cba5aa57-d342-41bc-bc3c-58cf8d223538"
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "a692edf0-605b-4289-b90c-8674f3c4a19f",
     "assignment": "51e2ca34-2f50-40aa-8ede-84146eba27b6"
    }
   },
   {
    "id": "8317453a-d4dd-48c2-ae35-aa497ab5caff",
    "name": "Mina Mensah",
    "grade": "3",
    "campus": "64955125-13ea-4e86-97a4-3a05ebb538bd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "2e4d46cf-feae-426f-81e1-8239a556f4bb",
     "assignment": "b0b9fb03-aa2f-4561-b9ff-2fe002753006"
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "0ed90967-afc3-4d9b-a1fd-703cdf411d10",
     "assignment": "bce96185-174e-4d2a-bb03-b60608a98be3"
    }
   },
   {
    "id": "34fc4969-165f-4f7e-bde1-c267b2e3d7df",
    "name": "Naomi Ortega",
    "grade": "K",
    "campus": "64955125-13ea-4e86-97a4-3a05ebb538bd",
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-19T17:57:45.092307+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "a82fafea-85ff-41ec-a742-4396ea82600d",
    "name": "Nico Dawson",
    "grade": "7",
    "campus": "44de64c0-b3c7-49bf-930a-399de552f0eb",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "b25c8f60-2ad2-48b9-868e-f8896958d962",
     "assignment": "8594226c-dbd8-467c-ab72-06dc48644483"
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T17:57:45.092307+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "a692edf0-605b-4289-b90c-8674f3c4a19f",
     "assignment": "41724feb-68b6-4fa4-bff3-191c9a35ec4d"
    }
   },
   {
    "id": "caed46dc-a1d6-41ba-9d08-9b5bf59f3040",
    "name": "Nina Castillo",
    "grade": "10",
    "campus": "912edfa1-f1fe-41b4-97fc-32a1dc488923",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "a1e01de0-9f96-47ec-b832-37c5912979d6",
     "assignment": "1e60f795-edba-43b3-9acb-3bb42e3f59a1"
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-14T17:57:45.092307+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "c7d5e2ab-e404-43f0-be3f-12ff4e07dc3f",
     "assignment": "9093d834-cc80-45fc-9ca8-ee3188e764ce"
    }
   },
   {
    "id": "15c99fa5-54f5-4a50-81d5-c9833065726a",
    "name": "Noah Bennett",
    "grade": "12",
    "campus": "912edfa1-f1fe-41b4-97fc-32a1dc488923",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "a1e01de0-9f96-47ec-b832-37c5912979d6",
     "assignment": "35d9f75e-1cdd-46e7-8949-09f53dbe529b"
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "c7d5e2ab-e404-43f0-be3f-12ff4e07dc3f",
     "assignment": "289040ec-8c17-48f0-a3b8-05dd7d1f5c35"
    }
   },
   {
    "id": "75d04b11-2e88-4965-86c6-83fdb89b6f11",
    "name": "Nora Okafor",
    "grade": "6",
    "campus": "44de64c0-b3c7-49bf-930a-399de552f0eb",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "b25c8f60-2ad2-48b9-868e-f8896958d962",
     "assignment": "ab2ae8a7-65c1-49c9-a84e-f3a540ebb22a"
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "a692edf0-605b-4289-b90c-8674f3c4a19f",
     "assignment": "664e8f36-4760-4200-8d48-0d767aea2ea5"
    }
   },
   {
    "id": "0ba94b75-ca44-476e-8cc0-99c15c2f2487",
    "name": "Omar Novak",
    "grade": "10",
    "campus": "912edfa1-f1fe-41b4-97fc-32a1dc488923",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "a1e01de0-9f96-47ec-b832-37c5912979d6",
     "assignment": "02b6b53e-8236-42b6-8149-4c2f76c614ad"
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T17:57:45.092307+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "c7d5e2ab-e404-43f0-be3f-12ff4e07dc3f",
     "assignment": "90e4c600-1662-494f-8e92-3f7c5611d765"
    }
   },
   {
    "id": "d11a4783-e3ef-4383-97ff-53cfa14de6f5",
    "name": "Opal Morales",
    "grade": "3",
    "campus": "64955125-13ea-4e86-97a4-3a05ebb538bd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "2e4d46cf-feae-426f-81e1-8239a556f4bb",
     "assignment": "f5b795a2-4a18-4ca0-a42c-51e655a80731"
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
     "recorded_at": "2026-12-14T17:57:45.092307+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "0ed90967-afc3-4d9b-a1fd-703cdf411d10",
     "assignment": "c32d7bfa-56cb-4309-b555-d115d52e1c37"
    }
   }
  ],
  "sample": true,
  "allowed": true,
  "campuses": [
   {
    "id": "912edfa1-f1fe-41b4-97fc-32a1dc488923",
    "name": "Founders High (demo)"
   },
   {
    "id": "44de64c0-b3c7-49bf-930a-399de552f0eb",
    "name": "Lakeview Middle (demo)"
   },
   {
    "id": "64955125-13ea-4e86-97a4-3a05ebb538bd",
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
    "id": "3f0d2ee3-8965-4593-b663-f93931d7a86f",
    "lat": 31.036,
    "lng": -96.996,
    "name": "Sample Creek Road at Mill",
    "runs": 4,
    "active": true,
    "description": "Gravel pull-off on the east side"
   },
   {
    "id": "90c4ec8e-36cc-45e6-84bd-9f8327a3f349",
    "lat": 30.959,
    "lng": -97.012,
    "name": "Sample Depot Street at 9th",
    "runs": 2,
    "active": true,
    "description": "Across from the feed store"
   },
   {
    "id": "621b1b93-1b05-4b3c-8ed2-82f2c12112c2",
    "lat": 31.024,
    "lng": -97.031,
    "name": "Sample Oak Street at 1st",
    "runs": 4,
    "active": true,
    "description": "Corner by the mailbox cluster"
   },
   {
    "id": "390318ce-ee12-4ee3-aaae-596b45c1250f",
    "lat": 31.021,
    "lng": -97.018,
    "name": "Sample Oak Street at 4th",
    "runs": 2,
    "active": true,
    "description": "In front of the park gate"
   },
   {
    "id": "597a0f3d-c08d-4e97-9d7c-cce143427025",
    "lat": 30.967,
    "lng": -97.029,
    "name": "Sample Orchard Way",
    "runs": 4,
    "active": true,
    "description": "Entrance to the apartments"
   },
   {
    "id": "4b97b001-82a0-48c8-ab91-8d75ae745537",
    "lat": 30.972,
    "lng": -96.959,
    "name": "Sample Prairie Lane at County Road 12",
    "runs": 4,
    "active": true,
    "description": "By the green cattle gate"
   },
   {
    "id": "32055d75-492f-44bb-86c2-957c9e514dc1",
    "lat": 30.981,
    "lng": -96.973,
    "name": "Sample Prairie Lane at Elm",
    "runs": 4,
    "active": true,
    "description": "Bus shelter"
   },
   {
    "id": "6f9a70fd-414c-47de-94b5-cb0c786cb4bf",
    "lat": 31.058,
    "lng": -97.044,
    "name": "Sample Quarry Road at Farm Road 7",
    "runs": 4,
    "active": true,
    "description": "Wide shoulder, north side"
   },
   {
    "id": "43afa359-8771-4a6f-ab3e-4cb830912010",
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
    "id": "0af7f792-3e9d-4c9e-8f2e-e2374d7966db",
    "name": "Tier 1, high school",
    "note": null,
    "campuses": [
     "912edfa1-f1fe-41b4-97fc-32a1dc488923"
    ],
    "bells_from": "Entered by Transportation. Campus bell schedules are not in the system yet.",
    "campus_names": [
     "Founders High (demo)"
    ],
    "morning_bell": "07:25",
    "afternoon_bell": "14:35"
   },
   {
    "id": "ec54ca6e-ae6e-4c76-894e-4d485c04194e",
    "name": "Tier 2, elementary",
    "note": null,
    "campuses": [
     "64955125-13ea-4e86-97a4-3a05ebb538bd"
    ],
    "bells_from": "Entered by Transportation. Campus bell schedules are not in the system yet.",
    "campus_names": [
     "Riverbend Elementary (demo)"
    ],
    "morning_bell": "08:05",
    "afternoon_bell": "15:20"
   },
   {
    "id": "5f7d098e-5b14-4c0d-9494-fe1fa109bd5b",
    "name": "Tier 3, middle school",
    "note": null,
    "campuses": [
     "44de64c0-b3c7-49bf-930a-399de552f0eb"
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
    "id": "5455841b-e980-437f-865d-9924bc2f385d",
    "name": "Central bus barn"
   },
   {
    "id": "519ea36d-c3f6-492b-842b-6aaa279dbab8",
    "name": "North lot"
   }
  ],
  "routes": [
   {
    "id": "af78a535-2bbd-4b7f-b2ac-8fd6ffcb852d",
    "name": "Route 2, Lakeview south",
    "runs": [
     {
      "id": "b25c8f60-2ad2-48b9-868e-f8896958d962",
      "name": "Lakeview south, morning",
      "over": false,
      "tier": "5f7d098e-5b14-4c0d-9494-fe1fa109bd5b",
      "seats": 71,
      "stops": [
       {
        "at": "08:05",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "4b97b001-82a0-48c8-ab91-8d75ae745537"
       },
       {
        "at": "08:11",
        "name": "Sample Prairie Lane at Elm",
        "stop": "32055d75-492f-44bb-86c2-957c9e514dc1"
       },
       {
        "at": "08:17",
        "name": "Sample Depot Street at 9th",
        "stop": "90c4ec8e-36cc-45e6-84bd-9f8327a3f349"
       },
       {
        "at": "08:23",
        "name": "Sample Orchard Way",
        "stop": "597a0f3d-c08d-4e97-9d7c-cce143427025"
       }
      ],
      "active": true,
      "campus": "44de64c0-b3c7-49bf-930a-399de552f0eb",
      "riders": 16,
      "direction": "To school",
      "tier_name": "Tier 3, middle school",
      "campus_name": "Lakeview Middle (demo)"
     },
     {
      "id": "a692edf0-605b-4289-b90c-8674f3c4a19f",
      "name": "Lakeview south, afternoon",
      "over": false,
      "tier": "5f7d098e-5b14-4c0d-9494-fe1fa109bd5b",
      "seats": 71,
      "stops": [
       {
        "at": "16:20",
        "name": "Sample Orchard Way",
        "stop": "597a0f3d-c08d-4e97-9d7c-cce143427025"
       },
       {
        "at": "16:26",
        "name": "Sample Depot Street at 9th",
        "stop": "90c4ec8e-36cc-45e6-84bd-9f8327a3f349"
       },
       {
        "at": "16:32",
        "name": "Sample Prairie Lane at Elm",
        "stop": "32055d75-492f-44bb-86c2-957c9e514dc1"
       },
       {
        "at": "16:38",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "4b97b001-82a0-48c8-ab91-8d75ae745537"
       }
      ],
      "active": true,
      "campus": "44de64c0-b3c7-49bf-930a-399de552f0eb",
      "riders": 16,
      "direction": "From school",
      "tier_name": "Tier 3, middle school",
      "campus_name": "Lakeview Middle (demo)"
     }
    ],
    "depot": "5455841b-e980-437f-865d-9924bc2f385d",
    "seats": 71,
    "active": true,
    "driver": "aea5b4ca-1f3c-494a-ab41-cd710b661d2d",
    "vehicle": "c7293f2b-6a47-4440-bed9-1ac7a33d6580",
    "depot_name": "Central bus barn",
    "driver_name": "Devon Marsh",
    "vehicle_number": "102"
   },
   {
    "id": "fea9e0b5-16be-4211-addd-3de784e3d73f",
    "name": "Route 3, Founders north",
    "runs": [
     {
      "id": "a1e01de0-9f96-47ec-b832-37c5912979d6",
      "name": "Founders north, morning",
      "over": true,
      "tier": "0af7f792-3e9d-4c9e-8f2e-e2374d7966db",
      "seats": 20,
      "stops": [
       {
        "at": "06:40",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "6f9a70fd-414c-47de-94b5-cb0c786cb4bf"
       },
       {
        "at": "06:46",
        "name": "Sample Ridge Court",
        "stop": "43afa359-8771-4a6f-ab3e-4cb830912010"
       },
       {
        "at": "06:52",
        "name": "Sample Creek Road at Mill",
        "stop": "3f0d2ee3-8965-4593-b663-f93931d7a86f"
       },
       {
        "at": "06:58",
        "name": "Sample Oak Street at 1st",
        "stop": "621b1b93-1b05-4b3c-8ed2-82f2c12112c2"
       }
      ],
      "active": true,
      "campus": "912edfa1-f1fe-41b4-97fc-32a1dc488923",
      "riders": 21,
      "direction": "To school",
      "tier_name": "Tier 1, high school",
      "campus_name": "Founders High (demo)"
     },
     {
      "id": "c7d5e2ab-e404-43f0-be3f-12ff4e07dc3f",
      "name": "Founders north, afternoon",
      "over": true,
      "tier": "0af7f792-3e9d-4c9e-8f2e-e2374d7966db",
      "seats": 20,
      "stops": [
       {
        "at": "14:50",
        "name": "Sample Oak Street at 1st",
        "stop": "621b1b93-1b05-4b3c-8ed2-82f2c12112c2"
       },
       {
        "at": "14:56",
        "name": "Sample Creek Road at Mill",
        "stop": "3f0d2ee3-8965-4593-b663-f93931d7a86f"
       },
       {
        "at": "15:02",
        "name": "Sample Ridge Court",
        "stop": "43afa359-8771-4a6f-ab3e-4cb830912010"
       },
       {
        "at": "15:08",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "6f9a70fd-414c-47de-94b5-cb0c786cb4bf"
       }
      ],
      "active": true,
      "campus": "912edfa1-f1fe-41b4-97fc-32a1dc488923",
      "riders": 21,
      "direction": "From school",
      "tier_name": "Tier 1, high school",
      "campus_name": "Founders High (demo)"
     }
    ],
    "depot": "519ea36d-c3f6-492b-842b-6aaa279dbab8",
    "seats": 20,
    "active": true,
    "driver": "d70f9556-f195-4802-ad2c-3ac287e768a1",
    "vehicle": "8bb4131c-1da9-4bac-87f1-9575df1afdfd",
    "depot_name": "North lot",
    "driver_name": "Hana Kowalski",
    "vehicle_number": "103"
   },
   {
    "id": "586e3e3a-0607-4b6e-bf66-1eda9ff765cc",
    "name": "Route 1, Riverbend north",
    "runs": [
     {
      "id": "2e4d46cf-feae-426f-81e1-8239a556f4bb",
      "name": "Riverbend north, morning",
      "over": false,
      "tier": "ec54ca6e-ae6e-4c76-894e-4d485c04194e",
      "seats": 71,
      "stops": [
       {
        "at": "07:20",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "6f9a70fd-414c-47de-94b5-cb0c786cb4bf"
       },
       {
        "at": "07:26",
        "name": "Sample Oak Street at 1st",
        "stop": "621b1b93-1b05-4b3c-8ed2-82f2c12112c2"
       },
       {
        "at": "07:32",
        "name": "Sample Oak Street at 4th",
        "stop": "390318ce-ee12-4ee3-aaae-596b45c1250f"
       },
       {
        "at": "07:38",
        "name": "Sample Creek Road at Mill",
        "stop": "3f0d2ee3-8965-4593-b663-f93931d7a86f"
       }
      ],
      "active": true,
      "campus": "64955125-13ea-4e86-97a4-3a05ebb538bd",
      "riders": 14,
      "direction": "To school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     },
     {
      "id": "0ed90967-afc3-4d9b-a1fd-703cdf411d10",
      "name": "Riverbend north, afternoon",
      "over": false,
      "tier": "ec54ca6e-ae6e-4c76-894e-4d485c04194e",
      "seats": 71,
      "stops": [
       {
        "at": "15:35",
        "name": "Sample Creek Road at Mill",
        "stop": "3f0d2ee3-8965-4593-b663-f93931d7a86f"
       },
       {
        "at": "15:41",
        "name": "Sample Oak Street at 4th",
        "stop": "390318ce-ee12-4ee3-aaae-596b45c1250f"
       },
       {
        "at": "15:47",
        "name": "Sample Oak Street at 1st",
        "stop": "621b1b93-1b05-4b3c-8ed2-82f2c12112c2"
       },
       {
        "at": "15:53",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "6f9a70fd-414c-47de-94b5-cb0c786cb4bf"
       }
      ],
      "active": true,
      "campus": "64955125-13ea-4e86-97a4-3a05ebb538bd",
      "riders": 14,
      "direction": "From school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     }
    ],
    "depot": "5455841b-e980-437f-865d-9924bc2f385d",
    "seats": 71,
    "active": true,
    "driver": "7deb3036-c301-45fd-8a53-a319c28aefea",
    "vehicle": "4f7e1653-006a-4078-811b-994323740db0",
    "depot_name": "Central bus barn",
    "driver_name": "Ruth Castillo",
    "vehicle_number": "101"
   },
   {
    "id": "91681e05-37f6-4cc6-96e1-a3b9a435fd2e",
    "name": "Route 4, Riverbend south",
    "runs": [
     {
      "id": "88c99e55-ee2b-40dd-99bf-87eb5368232d",
      "name": "Riverbend south, morning",
      "over": false,
      "tier": "ec54ca6e-ae6e-4c76-894e-4d485c04194e",
      "seats": 47,
      "stops": [
       {
        "at": "07:25",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "4b97b001-82a0-48c8-ab91-8d75ae745537"
       },
       {
        "at": "07:31",
        "name": "Sample Prairie Lane at Elm",
        "stop": "32055d75-492f-44bb-86c2-957c9e514dc1"
       },
       {
        "at": "07:37",
        "name": "Sample Orchard Way",
        "stop": "597a0f3d-c08d-4e97-9d7c-cce143427025"
       }
      ],
      "active": true,
      "campus": "64955125-13ea-4e86-97a4-3a05ebb538bd",
      "riders": 0,
      "direction": "To school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     },
     {
      "id": "7dcabc60-c3dd-4426-a410-4e39613d7a9c",
      "name": "Riverbend south, afternoon",
      "over": false,
      "tier": "ec54ca6e-ae6e-4c76-894e-4d485c04194e",
      "seats": 47,
      "stops": [
       {
        "at": "15:35",
        "name": "Sample Orchard Way",
        "stop": "597a0f3d-c08d-4e97-9d7c-cce143427025"
       },
       {
        "at": "15:41",
        "name": "Sample Prairie Lane at Elm",
        "stop": "32055d75-492f-44bb-86c2-957c9e514dc1"
       },
       {
        "at": "15:47",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "4b97b001-82a0-48c8-ab91-8d75ae745537"
       }
      ],
      "active": true,
      "campus": "64955125-13ea-4e86-97a4-3a05ebb538bd",
      "riders": 0,
      "direction": "From school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     }
    ],
    "depot": "5455841b-e980-437f-865d-9924bc2f385d",
    "seats": 47,
    "active": true,
    "driver": null,
    "vehicle": "e6c1ee2d-6316-4532-9823-e5661c6fb079",
    "depot_name": "Central bus barn",
    "driver_name": null,
    "vehicle_number": "104"
   }
  ],
  "sample": true,
  "allowed": true,
  "drivers": [
   {
    "id": "aea5b4ca-1f3c-494a-ab41-cd710b661d2d",
    "name": "Devon Marsh"
   },
   {
    "id": "d70f9556-f195-4802-ad2c-3ac287e768a1",
    "name": "Hana Kowalski"
   },
   {
    "id": "7deb3036-c301-45fd-8a53-a319c28aefea",
    "name": "Ruth Castillo"
   }
  ],
  "campuses": [
   {
    "id": "912edfa1-f1fe-41b4-97fc-32a1dc488923",
    "name": "Founders High (demo)"
   },
   {
    "id": "44de64c0-b3c7-49bf-930a-399de552f0eb",
    "name": "Lakeview Middle (demo)"
   },
   {
    "id": "64955125-13ea-4e86-97a4-3a05ebb538bd",
    "name": "Riverbend Elementary (demo)"
   }
  ],
  "vehicles": [
   {
    "id": "2e848388-1e5c-4b10-b97c-5826fab7920d",
    "label": "A1, School activity bus, 44 seats"
   },
   {
    "id": "4f7e1653-006a-4078-811b-994323740db0",
    "label": "101, School bus, 71 seats"
   },
   {
    "id": "c7293f2b-6a47-4440-bed9-1ac7a33d6580",
    "label": "102, School bus, 71 seats"
   },
   {
    "id": "8bb4131c-1da9-4bac-87f1-9575df1afdfd",
    "label": "103, School bus, 20 seats"
   },
   {
    "id": "e6c1ee2d-6316-4532-9823-e5661c6fb079",
    "label": "104, School bus, 47 seats"
   },
   {
    "id": "e1043408-e79c-4b2d-b377-ef4ab975ea71",
    "label": "105, School bus, 71 seats"
   }
  ],
  "can_route": true
 },
 "tr_map": {
  "runs": [
   {
    "id": "b25c8f60-2ad2-48b9-868e-f8896958d962",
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
    "id": "a692edf0-605b-4289-b90c-8674f3c4a19f",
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
    "id": "a1e01de0-9f96-47ec-b832-37c5912979d6",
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
    "id": "c7d5e2ab-e404-43f0-be3f-12ff4e07dc3f",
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
    "id": "2e4d46cf-feae-426f-81e1-8239a556f4bb",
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
    "id": "0ed90967-afc3-4d9b-a1fd-703cdf411d10",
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
    "id": "88c99e55-ee2b-40dd-99bf-87eb5368232d",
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
    "id": "7dcabc60-c3dd-4426-a410-4e39613d7a9c",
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
    "id": "3f0d2ee3-8965-4593-b663-f93931d7a86f",
    "lat": 31.036,
    "lng": -96.996,
    "name": "Sample Creek Road at Mill",
    "runs": 4,
    "boarding": 16,
    "description": "Gravel pull-off on the east side"
   },
   {
    "id": "90c4ec8e-36cc-45e6-84bd-9f8327a3f349",
    "lat": 30.959,
    "lng": -97.012,
    "name": "Sample Depot Street at 9th",
    "runs": 2,
    "boarding": 8,
    "description": "Across from the feed store"
   },
   {
    "id": "621b1b93-1b05-4b3c-8ed2-82f2c12112c2",
    "lat": 31.024,
    "lng": -97.031,
    "name": "Sample Oak Street at 1st",
    "runs": 4,
    "boarding": 18,
    "description": "Corner by the mailbox cluster"
   },
   {
    "id": "390318ce-ee12-4ee3-aaae-596b45c1250f",
    "lat": 31.021,
    "lng": -97.018,
    "name": "Sample Oak Street at 4th",
    "runs": 2,
    "boarding": 8,
    "description": "In front of the park gate"
   },
   {
    "id": "597a0f3d-c08d-4e97-9d7c-cce143427025",
    "lat": 30.967,
    "lng": -97.029,
    "name": "Sample Orchard Way",
    "runs": 4,
    "boarding": 8,
    "description": "Entrance to the apartments"
   },
   {
    "id": "4b97b001-82a0-48c8-ab91-8d75ae745537",
    "lat": 30.972,
    "lng": -96.959,
    "name": "Sample Prairie Lane at County Road 12",
    "runs": 4,
    "boarding": 8,
    "description": "By the green cattle gate"
   },
   {
    "id": "32055d75-492f-44bb-86c2-957c9e514dc1",
    "lat": 30.981,
    "lng": -96.973,
    "name": "Sample Prairie Lane at Elm",
    "runs": 4,
    "boarding": 8,
    "description": "Bus shelter"
   },
   {
    "id": "6f9a70fd-414c-47de-94b5-cb0c786cb4bf",
    "lat": 31.058,
    "lng": -97.044,
    "name": "Sample Quarry Road at Farm Road 7",
    "runs": 4,
    "boarding": 16,
    "description": "Wide shoulder, north side"
   },
   {
    "id": "43afa359-8771-4a6f-ab3e-4cb830912010",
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
    "id": "5455841b-e980-437f-865d-9924bc2f385d",
    "lat": 30.988,
    "lng": -97.02,
    "name": "Central bus barn"
   },
   {
    "id": "519ea36d-c3f6-492b-842b-6aaa279dbab8",
    "lat": 31.031,
    "lng": -96.994,
    "name": "North lot"
   }
  ],
  "sample": true,
  "allowed": true,
  "history": [
   {
    "at": "2026-12-08T17:57:45.092307+00:00",
    "by": "Sam Whitfield",
    "id": "e7398d70-d35b-4a11-b86d-cb2cce15c62f",
    "what": "stop",
    "label": "Moved Sample Ridge Court",
    "undone": false,
    "can_undo": true
   },
   {
    "at": "2026-09-30T18:15:45.092307+00:00",
    "by": "Sam Whitfield",
    "id": "83228885-c6fe-4ce2-8521-d00087ef1dd4",
    "what": "stop",
    "label": "Added Sample Ridge Court",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-30T18:13:45.092307+00:00",
    "by": "Sam Whitfield",
    "id": "4b42bc07-fd47-445c-a71b-44fe56ec0034",
    "what": "stop",
    "label": "Added Sample Quarry Road at Farm Road 7",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-30T18:11:45.092307+00:00",
    "by": "Sam Whitfield",
    "id": "36086505-3f8a-4ec1-a020-1d88398b988c",
    "what": "stop",
    "label": "Added Sample Prairie Lane at Elm",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-30T18:09:45.092307+00:00",
    "by": "Sam Whitfield",
    "id": "c7458bfe-ee3d-49fe-9d1a-cff422e466db",
    "what": "stop",
    "label": "Added Sample Prairie Lane at County Road 12",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-30T18:07:45.092307+00:00",
    "by": "Sam Whitfield",
    "id": "e9444268-c682-4fae-9d16-4480a65f8526",
    "what": "stop",
    "label": "Added Sample Orchard Way",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-30T18:05:45.092307+00:00",
    "by": "Sam Whitfield",
    "id": "c516d380-3fd5-4161-9361-0888518b2a11",
    "what": "stop",
    "label": "Added Sample Oak Street at 4th",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-30T18:03:45.092307+00:00",
    "by": "Sam Whitfield",
    "id": "384f7ffd-73dc-4608-8852-7641af1aab61",
    "what": "stop",
    "label": "Added Sample Oak Street at 1st",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-30T18:01:45.092307+00:00",
    "by": "Sam Whitfield",
    "id": "18934866-8e3d-491b-90ee-dc1c01690076",
    "what": "stop",
    "label": "Added Sample Depot Street at 9th",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-30T17:59:45.092307+00:00",
    "by": "Sam Whitfield",
    "id": "059e45f8-a65c-4859-a1f9-9d639cbdfb4e",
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
  "id": "0ed90967-afc3-4d9b-a1fd-703cdf411d10",
  "name": "Riverbend north, afternoon",
  "route": "Route 1, Riverbend north",
  "seats": 71,
  "stops": [
   {
    "at": "15:35",
    "seq": 1,
    "name": "Sample Creek Road at Mill",
    "stop": "3f0d2ee3-8965-4593-b663-f93931d7a86f",
    "riders": 3,
    "description": "Gravel pull-off on the east side"
   },
   {
    "at": "15:41",
    "seq": 2,
    "name": "Sample Oak Street at 4th",
    "stop": "390318ce-ee12-4ee3-aaae-596b45c1250f",
    "riders": 4,
    "description": "In front of the park gate"
   },
   {
    "at": "15:47",
    "seq": 3,
    "name": "Sample Oak Street at 1st",
    "stop": "621b1b93-1b05-4b3c-8ed2-82f2c12112c2",
    "riders": 4,
    "description": "Corner by the mailbox cluster"
   },
   {
    "at": "15:53",
    "seq": 4,
    "name": "Sample Quarry Road at Farm Road 7",
    "stop": "6f9a70fd-414c-47de-94b5-cb0c786cb4bf",
    "riders": 3,
    "description": "Wide shoulder, north side"
   }
  ],
  "active": true,
  "campus": "64955125-13ea-4e86-97a4-3a05ebb538bd",
  "riders": 14,
  "allowed": true,
  "route_id": "586e3e3a-0607-4b6e-bf66-1eda9ff765cc",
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
    "id": "5455841b-e980-437f-865d-9924bc2f385d",
    "name": "Central bus barn"
   },
   {
    "id": "519ea36d-c3f6-492b-842b-6aaa279dbab8",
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
    "id": "aea5b4ca-1f3c-494a-ab41-cd710b661d2d",
    "name": "Devon Marsh",
    "note": null,
    "depot": "5455841b-e980-437f-865d-9924bc2f385d",
    "route": "Route 2, Lakeview south",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000012",
    "status": "Active",
    "depot_name": "Central bus barn"
   },
   {
    "id": "d70f9556-f195-4802-ad2c-3ac287e768a1",
    "name": "Hana Kowalski",
    "note": null,
    "depot": "519ea36d-c3f6-492b-842b-6aaa279dbab8",
    "route": "Route 3, Founders north",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000013",
    "status": "Active",
    "depot_name": "North lot"
   },
   {
    "id": "7deb3036-c301-45fd-8a53-a319c28aefea",
    "name": "Ruth Castillo",
    "note": null,
    "depot": "5455841b-e980-437f-865d-9924bc2f385d",
    "route": "Route 1, Riverbend north",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000011",
    "status": "Active",
    "depot_name": "Central bus barn"
   },
   {
    "id": "85963682-f6d0-4f23-841e-b89d049fa081",
    "name": "Otis Bell",
    "note": "On leave until spring (sample data)",
    "depot": "5455841b-e980-437f-865d-9924bc2f385d",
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
    "id": "5455841b-e980-437f-865d-9924bc2f385d",
    "lat": 30.988,
    "lng": -97.02,
    "name": "Central bus barn",
    "active": true,
    "address": "100 Sample Yard Road (made up)",
    "vehicles": 4
   },
   {
    "id": "519ea36d-c3f6-492b-842b-6aaa279dbab8",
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
    "id": "2e848388-1e5c-4b10-b97c-5826fab7920d",
    "kind": "School activity bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "519ea36d-c3f6-492b-842b-6aaa279dbab8",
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
    "id": "4f7e1653-006a-4078-811b-994323740db0",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "5455841b-e980-437f-865d-9924bc2f385d",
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
    "id": "c7293f2b-6a47-4440-bed9-1ac7a33d6580",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "5455841b-e980-437f-865d-9924bc2f385d",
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
    "id": "8bb4131c-1da9-4bac-87f1-9575df1afdfd",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "519ea36d-c3f6-492b-842b-6aaa279dbab8",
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
    "id": "e6c1ee2d-6316-4532-9823-e5661c6fb079",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "5455841b-e980-437f-865d-9924bc2f385d",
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
    "id": "e1043408-e79c-4b2d-b377-ef4ab975ea71",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": "In the shop: brakes (sample data)",
    "depot": "5455841b-e980-437f-865d-9924bc2f385d",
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
    "id": "b20add94-0e33-4f27-93a9-fe399f684be9",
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
    "policy": "fd8a40c1-2b95-46fd-9906-38f440b5246d",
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
    "id": "912edfa1-f1fe-41b4-97fc-32a1dc488923",
    "lat": 30.972,
    "lng": -97.022,
    "name": "Founders High (demo)",
    "set_at": "2026-12-14T17:57:45.092307+00:00",
    "set_by": "Sam Whitfield",
    "source": "Transportation",
    "landmark": "Front door flagpole (made up for the demo)"
   },
   {
    "id": "44de64c0-b3c7-49bf-930a-399de552f0eb",
    "lat": 30.948,
    "lng": -97.024,
    "name": "Lakeview Middle (demo)",
    "set_at": "2026-12-14T17:57:45.092307+00:00",
    "set_by": "Sam Whitfield",
    "source": "Transportation",
    "landmark": "Bus loop entrance (made up for the demo)"
   },
   {
    "id": "64955125-13ea-4e86-97a4-3a05ebb538bd",
    "lat": 30.97,
    "lng": -97.002,
    "name": "Riverbend Elementary (demo)",
    "set_at": "2026-12-14T17:57:45.092307+00:00",
    "set_by": "Sam Whitfield",
    "source": "Transportation",
    "landmark": "Front door flagpole (made up for the demo)"
   }
  ],
  "policies": [
   {
    "id": "fd8a40c1-2b95-46fd-9906-38f440b5246d",
    "mine": true,
    "areas": 1,
    "state": "Confirmed",
    "title": "Hazardous traffic areas (sample data)",
    "kept_at": "Made-up board meeting, item 7 (sample data)",
    "ended_on": null,
    "adopted_on": "2026-05-28",
    "recorded_at": "2026-06-02T17:57:45.092307+00:00",
    "recorded_by": "Sam Whitfield",
    "confirmed_at": "2026-06-07T17:57:45.092307+00:00",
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
    "id": "b20add94-0e33-4f27-93a9-fe399f684be9",
    "kind": "Hazardous traffic conditions",
    "name": "Sample Depot Street crossing",
    "counts": true,
    "policy": "Hazardous traffic areas (sample data)",
    "why_not": null
   }
  ],
  "rider": "34d6e098-c608-47ae-9b93-38e1956c8eb1",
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
    "text": "The record shows 1.30 miles, measured on a map by a person, recorded by Sam Whitfield on December 14, 2026."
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
  "record": {
   "area": {
    "id": "b20add94-0e33-4f27-93a9-fe399f684be9",
    "name": "Sample Depot Street crossing"
   },
   "note": "Crossing at Sample Depot Street (sample data)",
   "basis": null,
   "state": "Pause and confirm",
   "detail": null,
   "category": "Hazardous area",
   "distance": 1.3,
   "recorded_at": "2026-12-14T17:57:45.092307+00:00",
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
  "id": "16803f12-bd9b-4bef-8529-11124ddb9653",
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
    "id": "c0e76f4c-31c9-4f7d-8bd9-f783c82889f6",
    "name": "Ease the Riverbend north run",
    "note": "Moves its last morning stop to the south run (sample data)",
    "runs": 8,
    "state": "Dry run",
    "created_at": "2026-12-14T17:57:45.282778+00:00",
    "created_by": "Sam Whitfield",
    "planned_on": "2027-01-04",
    "published_runs": 0
   }
  ],
  "can_manage": true,
  "can_publish": true
 },
 "tr_scenario": {
  "id": "c0e76f4c-31c9-4f7d-8bd9-f783c82889f6",
  "name": "Ease the Riverbend north run",
  "note": "Moves its last morning stop to the south run (sample data)",
  "open": true,
  "runs": [
   {
    "id": "27f924ad-f1ea-4b39-b98b-4bf6c4fbb100",
    "keep": true,
    "kind": "Same",
    "name": "Founders north, morning",
    "over": true,
    "tier": "0af7f792-3e9d-4c9e-8f2e-e2374d7966db",
    "drive": "Not needed",
    "route": "fea9e0b5-16be-4211-addd-3de784e3d73f",
    "seats": 20,
    "stops": [
     {
      "at": "06:40",
      "name": "Sample Quarry Road at Farm Road 7",
      "stop": "6f9a70fd-414c-47de-94b5-cb0c786cb4bf",
      "riders": 5
     },
     {
      "at": "06:46",
      "name": "Sample Ridge Court",
      "stop": "43afa359-8771-4a6f-ab3e-4cb830912010",
      "riders": 6
     },
     {
      "at": "06:52",
      "name": "Sample Creek Road at Mill",
      "stop": "3f0d2ee3-8965-4593-b663-f93931d7a86f",
      "riders": 5
     },
     {
      "at": "06:58",
      "name": "Sample Oak Street at 1st",
      "stop": "621b1b93-1b05-4b3c-8ed2-82f2c12112c2",
      "riders": 5
     }
    ],
    "campus": "912edfa1-f1fe-41b4-97fc-32a1dc488923",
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
    "id": "fdb99b12-c860-425c-9077-912575ff74c5",
    "keep": true,
    "kind": "Same",
    "name": "Founders north, afternoon",
    "over": true,
    "tier": "0af7f792-3e9d-4c9e-8f2e-e2374d7966db",
    "drive": "Not needed",
    "route": "fea9e0b5-16be-4211-addd-3de784e3d73f",
    "seats": 20,
    "stops": [
     {
      "at": "14:50",
      "name": "Sample Oak Street at 1st",
      "stop": "621b1b93-1b05-4b3c-8ed2-82f2c12112c2",
      "riders": 5
     },
     {
      "at": "14:56",
      "name": "Sample Creek Road at Mill",
      "stop": "3f0d2ee3-8965-4593-b663-f93931d7a86f",
      "riders": 5
     },
     {
      "at": "15:02",
      "name": "Sample Ridge Court",
      "stop": "43afa359-8771-4a6f-ab3e-4cb830912010",
      "riders": 6
     },
     {
      "at": "15:08",
      "name": "Sample Quarry Road at Farm Road 7",
      "stop": "6f9a70fd-414c-47de-94b5-cb0c786cb4bf",
      "riders": 5
     }
    ],
    "campus": "912edfa1-f1fe-41b4-97fc-32a1dc488923",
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
    "id": "0ee17147-bcd9-4fcd-90a0-33cf53f78497",
    "keep": true,
    "kind": "Same",
    "name": "Lakeview south, morning",
    "over": false,
    "tier": "5f7d098e-5b14-4c0d-9494-fe1fa109bd5b",
    "drive": "Not needed",
    "route": "af78a535-2bbd-4b7f-b2ac-8fd6ffcb852d",
    "seats": 71,
    "stops": [
     {
      "at": "08:05",
      "name": "Sample Prairie Lane at County Road 12",
      "stop": "4b97b001-82a0-48c8-ab91-8d75ae745537",
      "riders": 4
     },
     {
      "at": "08:11",
      "name": "Sample Prairie Lane at Elm",
      "stop": "32055d75-492f-44bb-86c2-957c9e514dc1",
      "riders": 4
     },
     {
      "at": "08:17",
      "name": "Sample Depot Street at 9th",
      "stop": "90c4ec8e-36cc-45e6-84bd-9f8327a3f349",
      "riders": 4
     },
     {
      "at": "08:23",
      "name": "Sample Orchard Way",
      "stop": "597a0f3d-c08d-4e97-9d7c-cce143427025",
      "riders": 4
     }
    ],
    "campus": "44de64c0-b3c7-49bf-930a-399de552f0eb",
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
    "id": "ab0fe235-d07f-4f89-82b2-b4702b4dd693",
    "keep": true,
    "kind": "Same",
    "name": "Lakeview south, afternoon",
    "over": false,
    "tier": "5f7d098e-5b14-4c0d-9494-fe1fa109bd5b",
    "drive": "Not needed",
    "route": "af78a535-2bbd-4b7f-b2ac-8fd6ffcb852d",
    "seats": 71,
    "stops": [
     {
      "at": "16:20",
      "name": "Sample Orchard Way",
      "stop": "597a0f3d-c08d-4e97-9d7c-cce143427025",
      "riders": 4
     },
     {
      "at": "16:26",
      "name": "Sample Depot Street at 9th",
      "stop": "90c4ec8e-36cc-45e6-84bd-9f8327a3f349",
      "riders": 4
     },
     {
      "at": "16:32",
      "name": "Sample Prairie Lane at Elm",
      "stop": "32055d75-492f-44bb-86c2-957c9e514dc1",
      "riders": 4
     },
     {
      "at": "16:38",
      "name": "Sample Prairie Lane at County Road 12",
      "stop": "4b97b001-82a0-48c8-ab91-8d75ae745537",
      "riders": 4
     }
    ],
    "campus": "44de64c0-b3c7-49bf-930a-399de552f0eb",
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
    "id": "d31f318d-b6ef-446f-995d-eb6eef905835",
    "keep": true,
    "kind": "Changed",
    "name": "Riverbend north, morning",
    "over": false,
    "tier": "ec54ca6e-ae6e-4c76-894e-4d485c04194e",
    "drive": "Works",
    "route": "586e3e3a-0607-4b6e-bf66-1eda9ff765cc",
    "seats": 71,
    "stops": [
     {
      "at": "07:20",
      "name": "Sample Quarry Road at Farm Road 7",
      "stop": "6f9a70fd-414c-47de-94b5-cb0c786cb4bf",
      "riders": 3
     },
     {
      "at": "07:26",
      "name": "Sample Oak Street at 1st",
      "stop": "621b1b93-1b05-4b3c-8ed2-82f2c12112c2",
      "riders": 4
     },
     {
      "at": "07:32",
      "name": "Sample Oak Street at 4th",
      "stop": "390318ce-ee12-4ee3-aaae-596b45c1250f",
      "riders": 4
     }
    ],
    "campus": "64955125-13ea-4e86-97a4-3a05ebb538bd",
    "riders": 11,
    "changed": true,
    "dry_run": {
     "note": "On time at every stop (sample data)",
     "result": "Works",
     "driven_on": "2026-12-13",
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
    "id": "e0aa6a61-05d2-4e82-8e1d-d15df054e3b0",
    "keep": true,
    "kind": "Changed",
    "name": "Riverbend south, morning",
    "over": false,
    "tier": "ec54ca6e-ae6e-4c76-894e-4d485c04194e",
    "drive": "Not driven",
    "route": "91681e05-37f6-4cc6-96e1-a3b9a435fd2e",
    "seats": 47,
    "stops": [
     {
      "at": "07:25",
      "name": "Sample Prairie Lane at County Road 12",
      "stop": "4b97b001-82a0-48c8-ab91-8d75ae745537",
      "riders": 0
     },
     {
      "at": "07:31",
      "name": "Sample Prairie Lane at Elm",
      "stop": "32055d75-492f-44bb-86c2-957c9e514dc1",
      "riders": 0
     },
     {
      "at": "07:37",
      "name": "Sample Orchard Way",
      "stop": "597a0f3d-c08d-4e97-9d7c-cce143427025",
      "riders": 0
     },
     {
      "at": "07:43",
      "name": "Sample Creek Road at Mill",
      "stop": "3f0d2ee3-8965-4593-b663-f93931d7a86f",
      "riders": 3
     }
    ],
    "campus": "64955125-13ea-4e86-97a4-3a05ebb538bd",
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
    "id": "b07e065d-66ab-4608-9d7a-1069128d6a5f",
    "keep": true,
    "kind": "Same",
    "name": "Riverbend north, afternoon",
    "over": false,
    "tier": "ec54ca6e-ae6e-4c76-894e-4d485c04194e",
    "drive": "Not needed",
    "route": "586e3e3a-0607-4b6e-bf66-1eda9ff765cc",
    "seats": 71,
    "stops": [
     {
      "at": "15:35",
      "name": "Sample Creek Road at Mill",
      "stop": "3f0d2ee3-8965-4593-b663-f93931d7a86f",
      "riders": 3
     },
     {
      "at": "15:41",
      "name": "Sample Oak Street at 4th",
      "stop": "390318ce-ee12-4ee3-aaae-596b45c1250f",
      "riders": 4
     },
     {
      "at": "15:47",
      "name": "Sample Oak Street at 1st",
      "stop": "621b1b93-1b05-4b3c-8ed2-82f2c12112c2",
      "riders": 4
     },
     {
      "at": "15:53",
      "name": "Sample Quarry Road at Farm Road 7",
      "stop": "6f9a70fd-414c-47de-94b5-cb0c786cb4bf",
      "riders": 3
     }
    ],
    "campus": "64955125-13ea-4e86-97a4-3a05ebb538bd",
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
    "id": "4f29a377-4c32-4e69-979a-7992a8af50c0",
    "keep": true,
    "kind": "Same",
    "name": "Riverbend south, afternoon",
    "over": false,
    "tier": "ec54ca6e-ae6e-4c76-894e-4d485c04194e",
    "drive": "Not needed",
    "route": "91681e05-37f6-4cc6-96e1-a3b9a435fd2e",
    "seats": 47,
    "stops": [
     {
      "at": "15:35",
      "name": "Sample Orchard Way",
      "stop": "597a0f3d-c08d-4e97-9d7c-cce143427025",
      "riders": 0
     },
     {
      "at": "15:41",
      "name": "Sample Prairie Lane at Elm",
      "stop": "32055d75-492f-44bb-86c2-957c9e514dc1",
      "riders": 0
     },
     {
      "at": "15:47",
      "name": "Sample Prairie Lane at County Road 12",
      "stop": "4b97b001-82a0-48c8-ab91-8d75ae745537",
      "riders": 0
     }
    ],
    "campus": "64955125-13ea-4e86-97a4-3a05ebb538bd",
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
    "id": "3f0d2ee3-8965-4593-b663-f93931d7a86f",
    "name": "Sample Creek Road at Mill",
    "placed": true
   },
   {
    "id": "90c4ec8e-36cc-45e6-84bd-9f8327a3f349",
    "name": "Sample Depot Street at 9th",
    "placed": true
   },
   {
    "id": "621b1b93-1b05-4b3c-8ed2-82f2c12112c2",
    "name": "Sample Oak Street at 1st",
    "placed": true
   },
   {
    "id": "390318ce-ee12-4ee3-aaae-596b45c1250f",
    "name": "Sample Oak Street at 4th",
    "placed": true
   },
   {
    "id": "597a0f3d-c08d-4e97-9d7c-cce143427025",
    "name": "Sample Orchard Way",
    "placed": true
   },
   {
    "id": "4b97b001-82a0-48c8-ab91-8d75ae745537",
    "name": "Sample Prairie Lane at County Road 12",
    "placed": true
   },
   {
    "id": "32055d75-492f-44bb-86c2-957c9e514dc1",
    "name": "Sample Prairie Lane at Elm",
    "placed": true
   },
   {
    "id": "6f9a70fd-414c-47de-94b5-cb0c786cb4bf",
    "name": "Sample Quarry Road at Farm Road 7",
    "placed": true
   },
   {
    "id": "43afa359-8771-4a6f-ab3e-4cb830912010",
    "name": "Sample Ridge Court",
    "placed": true
   }
  ],
  "tiers": [
   {
    "id": "0af7f792-3e9d-4c9e-8f2e-e2374d7966db",
    "name": "Tier 1, high school",
    "campuses": [
     "912edfa1-f1fe-41b4-97fc-32a1dc488923"
    ]
   },
   {
    "id": "ec54ca6e-ae6e-4c76-894e-4d485c04194e",
    "name": "Tier 2, elementary",
    "campuses": [
     "64955125-13ea-4e86-97a4-3a05ebb538bd"
    ]
   },
   {
    "id": "5f7d098e-5b14-4c0d-9494-fe1fa109bd5b",
    "name": "Tier 3, middle school",
    "campuses": [
     "44de64c0-b3c7-49bf-930a-399de552f0eb"
    ]
   }
  ],
  "routes": [
   {
    "id": "af78a535-2bbd-4b7f-b2ac-8fd6ffcb852d",
    "name": "Route 2, Lakeview south",
    "label": "Route 2, Lakeview south, bus 102, 71 seats"
   },
   {
    "id": "fea9e0b5-16be-4211-addd-3de784e3d73f",
    "name": "Route 3, Founders north",
    "label": "Route 3, Founders north, bus 103, 20 seats"
   },
   {
    "id": "586e3e3a-0607-4b6e-bf66-1eda9ff765cc",
    "name": "Route 1, Riverbend north",
    "label": "Route 1, Riverbend north, bus 101, 71 seats"
   },
   {
    "id": "91681e05-37f6-4cc6-96e1-a3b9a435fd2e",
    "name": "Route 4, Riverbend south",
    "label": "Route 4, Riverbend south, bus 104, 47 seats"
   }
  ],
  "allowed": true,
  "drivers": [
   {
    "id": "aea5b4ca-1f3c-494a-ab41-cd710b661d2d",
    "name": "Devon Marsh"
   },
   {
    "id": "d70f9556-f195-4802-ad2c-3ac287e768a1",
    "name": "Hana Kowalski"
   },
   {
    "id": "7deb3036-c301-45fd-8a53-a319c28aefea",
    "name": "Ruth Castillo"
   }
  ],
  "notices": [],
  "campuses": [
   {
    "id": "912edfa1-f1fe-41b4-97fc-32a1dc488923",
    "name": "Founders High (demo)"
   },
   {
    "id": "44de64c0-b3c7-49bf-930a-399de552f0eb",
    "name": "Lakeview Middle (demo)"
   },
   {
    "id": "64955125-13ea-4e86-97a4-3a05ebb538bd",
    "name": "Riverbend Elementary (demo)"
   }
  ],
  "copied_at": "2026-12-10T17:57:45.282778+00:00",
  "publishes": [],
  "can_manage": true,
  "created_by": "Sam Whitfield",
  "planned_on": "2027-01-04",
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
  "id": "c0e76f4c-31c9-4f7d-8bd9-f783c82889f6",
  "name": "Ease the Riverbend north run",
  "state": "Dry run",
  "stages": [
   {
    "runs": 2,
    "campus": "912edfa1-f1fe-41b4-97fc-32a1dc488923",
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
    "campus": "44de64c0-b3c7-49bf-930a-399de552f0eb",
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
    "campus": "64955125-13ea-4e86-97a4-3a05ebb538bd",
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
   "campus": "64955125-13ea-4e86-97a4-3a05ebb538bd",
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
  "at": "2026-12-11T13:20:00+00:00",
  "day": "2026-12-11",
  "runs": [
   {
    "bus": "103",
    "run": "a1e01de0-9f96-47ec-b832-37c5912979d6",
    "last": "06:58:00",
    "late": null,
    "name": "Founders north, morning",
    "first": "06:40:00",
    "route": "Route 3, Founders north",
    "state": "Done",
    "campus": "Founders High (demo)",
    "direction": "To school",
    "last_seen": "2026-12-11T12:58:00+00:00",
    "minutes_late": null
   },
   {
    "bus": "101",
    "run": "2e4d46cf-feae-426f-81e1-8239a556f4bb",
    "last": "07:38:00",
    "late": null,
    "name": "Riverbend north, morning",
    "first": "07:20:00",
    "route": "Route 1, Riverbend north",
    "state": "On time",
    "campus": "Riverbend Elementary (demo)",
    "direction": "To school",
    "last_seen": "2026-12-11T13:20:00+00:00",
    "minutes_late": 0
   },
   {
    "bus": "104",
    "run": "88c99e55-ee2b-40dd-99bf-87eb5368232d",
    "last": "07:37:00",
    "late": null,
    "name": "Riverbend south, morning",
    "first": "07:25:00",
    "route": "Route 4, Riverbend south",
    "state": "On time",
    "campus": "Riverbend Elementary (demo)",
    "direction": "To school",
    "last_seen": "2026-12-11T13:20:00+00:00",
    "minutes_late": 0
   },
   {
    "bus": "102",
    "run": "b25c8f60-2ad2-48b9-868e-f8896958d962",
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
    "run": "c7d5e2ab-e404-43f0-be3f-12ff4e07dc3f",
    "last": "15:08:00",
    "late": null,
    "name": "Founders north, afternoon",
    "first": "14:50:00",
    "route": "Route 3, Founders north",
    "state": "Not started",
    "campus": "Founders High (demo)",
    "direction": "From school",
    "last_seen": "2026-12-11T12:58:00+00:00",
    "minutes_late": null
   },
   {
    "bus": "101",
    "run": "0ed90967-afc3-4d9b-a1fd-703cdf411d10",
    "last": "15:53:00",
    "late": null,
    "name": "Riverbend north, afternoon",
    "first": "15:35:00",
    "route": "Route 1, Riverbend north",
    "state": "Not started",
    "campus": "Riverbend Elementary (demo)",
    "direction": "From school",
    "last_seen": "2026-12-11T13:20:00+00:00",
    "minutes_late": null
   },
   {
    "bus": "104",
    "run": "7dcabc60-c3dd-4426-a410-4e39613d7a9c",
    "last": "15:47:00",
    "late": null,
    "name": "Riverbend south, afternoon",
    "first": "15:35:00",
    "route": "Route 4, Riverbend south",
    "state": "Not started",
    "campus": "Riverbend Elementary (demo)",
    "direction": "From school",
    "last_seen": "2026-12-11T13:20:00+00:00",
    "minutes_late": null
   },
   {
    "bus": "102",
    "run": "a692edf0-605b-4289-b90c-8674f3c4a19f",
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
    "at": "2026-12-11T13:20:00+00:00",
    "bus": "101",
    "lat": 31.058,
    "lng": -97.044,
    "vehicle": "4f7e1653-006a-4078-811b-994323740db0",
    "speed_mph": null
   },
   {
    "at": "2026-12-11T13:20:00+00:00",
    "bus": "104",
    "lat": 30.977333,
    "lng": -96.979333,
    "vehicle": "e6c1ee2d-6316-4532-9823-e5661c6fb079",
    "speed_mph": null
   }
  ],
  "units": [
   {
    "bus": "101",
    "unit": null,
    "vehicle": "4f7e1653-006a-4078-811b-994323740db0"
   },
   {
    "bus": "102",
    "unit": null,
    "vehicle": "c7293f2b-6a47-4440-bed9-1ac7a33d6580"
   },
   {
    "bus": "103",
    "unit": null,
    "vehicle": "8bb4131c-1da9-4bac-87f1-9575df1afdfd"
   },
   {
    "bus": "104",
    "unit": null,
    "vehicle": "e6c1ee2d-6316-4532-9823-e5661c6fb079"
   },
   {
    "bus": "105",
    "unit": null,
    "vehicle": "e1043408-e79c-4b2d-b377-ef4ab975ea71"
   },
   {
    "bus": "A1",
    "unit": null,
    "vehicle": "2e848388-1e5c-4b10-b97c-5826fab7920d"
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
  "day": "2026-12-11",
  "run": "a1e01de0-9f96-47ec-b832-37c5912979d6",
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
