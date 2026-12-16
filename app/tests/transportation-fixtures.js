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
    "id": "2172bb96-8574-421a-a752-cc91c0296bd9",
    "name": "Grant Reyes",
    "grade": "7",
    "campus": "0810a759-8e94-46d8-857b-4de8dd91ab92",
    "review": "Student Records moved this rider to another campus. The old runs ended. Assign a run for the new campus.",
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-21T16:28:48.243283+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "d1e5a82c-bdfd-4e51-ab74-ef460769945e",
    "name": "Abel Meyer",
    "grade": "3",
    "campus": "173e9818-f0be-4a0d-aedc-2f35ccbd7432",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "b1ea67b2-08f2-4719-8494-c88c38248245",
     "assignment": "e4de0e82-978d-4467-99bb-690d7c2cce5a"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T16:28:48.243283+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "b9cf856a-119a-4274-a79d-2980d4db1edd",
     "assignment": "b5c0b8f7-462c-438f-b636-91ae2178750e"
    }
   },
   {
    "id": "7023d293-7397-46df-8511-5b202475a272",
    "name": "Amara Santos",
    "grade": "K",
    "campus": "173e9818-f0be-4a0d-aedc-2f35ccbd7432",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "d304e38f-e590-4f9c-ad12-9d3c919f6e88",
    "name": "Ana Patel",
    "grade": "12",
    "campus": "571c76e9-5b6a-4f15-9c3e-4e7f1bebe273",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "0d0d0475-e065-441b-b5de-aa147e9db9ee",
     "assignment": "328842e3-89e4-4902-b780-465bf70f8f96"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "abfcb971-8003-41c4-b741-29fe01cb4386",
     "assignment": "6351385d-52d3-4c79-b096-f4ef9c5c7767"
    }
   },
   {
    "id": "6dc2dc66-6c47-45a7-a4fb-2116f2d04c5b",
    "name": "Ava Morales",
    "grade": "12",
    "campus": "571c76e9-5b6a-4f15-9c3e-4e7f1bebe273",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "0d0d0475-e065-441b-b5de-aa147e9db9ee",
     "assignment": "b5441a3a-91e4-49ca-bb3b-3d1db2968606"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T16:28:48.243283+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "abfcb971-8003-41c4-b741-29fe01cb4386",
     "assignment": "8319d2a8-13de-4b09-8b67-0a73e1c6a489"
    }
   },
   {
    "id": "ac176a0c-e88a-4202-a065-58a95e738448",
    "name": "Ben Lopez",
    "grade": "10",
    "campus": "571c76e9-5b6a-4f15-9c3e-4e7f1bebe273",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "0d0d0475-e065-441b-b5de-aa147e9db9ee",
     "assignment": "cd49271e-fc30-46ed-962b-d6f829b1b524"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T16:28:48.243283+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "abfcb971-8003-41c4-b741-29fe01cb4386",
     "assignment": "e9aef0d7-5b21-4157-adaa-97fcb83ad6f3"
    }
   },
   {
    "id": "fe50c5ca-b578-473b-a761-d5bf1a7ac6df",
    "name": "Caleb Reyes",
    "grade": "10",
    "campus": "571c76e9-5b6a-4f15-9c3e-4e7f1bebe273",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "0d0d0475-e065-441b-b5de-aa147e9db9ee",
     "assignment": "b3f3d0f8-2bdf-4d3d-8a13-74278ef17705"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "abfcb971-8003-41c4-b741-29fe01cb4386",
     "assignment": "e4ac767b-462e-4382-b885-b53bcd1e43ae"
    }
   },
   {
    "id": "e46d6d73-4730-4220-b3d1-53cd58f7723f",
    "name": "Clara Nguyen",
    "grade": "10",
    "campus": "571c76e9-5b6a-4f15-9c3e-4e7f1bebe273",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "0d0d0475-e065-441b-b5de-aa147e9db9ee",
     "assignment": "1a5a10bd-ce74-4949-9bf5-1059e2f5ffff"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "abfcb971-8003-41c4-b741-29fe01cb4386",
     "assignment": "c9300e98-8652-47ed-af65-c40377ba4908"
    }
   },
   {
    "id": "87de85e7-e05d-48e9-b2cb-e1029865c135",
    "name": "Cole Brooks",
    "grade": "K",
    "campus": "173e9818-f0be-4a0d-aedc-2f35ccbd7432",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "b1ea67b2-08f2-4719-8494-c88c38248245",
     "assignment": "4490df5e-5c48-4637-84f1-876a64f8fb52"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "b9cf856a-119a-4274-a79d-2980d4db1edd",
     "assignment": "abd7ddda-732d-4011-8d8a-9c90fa1fd9ba"
    }
   },
   {
    "id": "c455b58b-2498-4352-803c-2b81930a52d1",
    "name": "Daisy Ibarra",
    "grade": "7",
    "campus": "0810a759-8e94-46d8-857b-4de8dd91ab92",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "850021f5-2fac-4b87-8abc-5859d46a6d0a",
     "assignment": "64cb4eed-8e00-45f3-b133-14de3ec95018"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T16:28:48.243283+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "95a8ed05-070f-48d6-9f9d-1f0c2b485e71",
     "assignment": "767d2e39-4a42-447b-a5bf-43282db179c5"
    }
   },
   {
    "id": "dec57123-10ae-4a39-a2f9-e77659971baf",
    "name": "Dean Kim",
    "grade": "3",
    "campus": "173e9818-f0be-4a0d-aedc-2f35ccbd7432",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "b1ea67b2-08f2-4719-8494-c88c38248245",
     "assignment": "c67cefc3-d4b8-4e26-acd5-765327ace372"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "b9cf856a-119a-4274-a79d-2980d4db1edd",
     "assignment": "2dd5732d-faa7-44f7-bdbc-44d83188dac6"
    }
   },
   {
    "id": "d508e5be-6f81-4080-9f2f-13d55a0afb34",
    "name": "Elena Harper",
    "grade": "12",
    "campus": "571c76e9-5b6a-4f15-9c3e-4e7f1bebe273",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "0d0d0475-e065-441b-b5de-aa147e9db9ee",
     "assignment": "45034aad-91fb-4eac-8859-64571d8a0bdf"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T16:28:48.243283+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "abfcb971-8003-41c4-b741-29fe01cb4386",
     "assignment": "528cc9f1-b705-49ea-83f3-baec852b4201"
    }
   },
   {
    "id": "0efc699c-4ab0-4f73-92f1-ee36da84f890",
    "name": "Elena Tran",
    "grade": "10",
    "campus": "571c76e9-5b6a-4f15-9c3e-4e7f1bebe273",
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-21T16:28:48.243283+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "5a811a6b-9a1a-4806-9cf3-8e765dd00394",
    "name": "Eli Rivera",
    "grade": "K",
    "campus": "173e9818-f0be-4a0d-aedc-2f35ccbd7432",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "299c0576-be0c-47a6-ac16-8fa99ba286a9",
    "name": "Esme Harper",
    "grade": "K",
    "campus": "173e9818-f0be-4a0d-aedc-2f35ccbd7432",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "b1ea67b2-08f2-4719-8494-c88c38248245",
     "assignment": "dde8de25-2956-4ddf-a253-05af3e7f981b"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T16:28:48.243283+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "b9cf856a-119a-4274-a79d-2980d4db1edd",
     "assignment": "34ec8ebf-9001-42a2-8aed-1b4cd6aba6e5"
    }
   },
   {
    "id": "2aacf52a-5f0c-429a-ba60-98f2a9a9c70d",
    "name": "Ezra Flores",
    "grade": "6",
    "campus": "0810a759-8e94-46d8-857b-4de8dd91ab92",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "850021f5-2fac-4b87-8abc-5859d46a6d0a",
     "assignment": "7fd8e666-a625-4ea2-a7dd-19337013d096"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T16:28:48.243283+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "95a8ed05-070f-48d6-9f9d-1f0c2b485e71",
     "assignment": "78d8eceb-dbca-4baa-a7c2-8fe1890c304b"
    }
   },
   {
    "id": "fbd7052e-e695-46dd-9b27-20e4577d4c3f",
    "name": "Finn Brooks",
    "grade": "12",
    "campus": "571c76e9-5b6a-4f15-9c3e-4e7f1bebe273",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "0d0d0475-e065-441b-b5de-aa147e9db9ee",
     "assignment": "f9176760-5765-4b1a-9971-c3dc1d581575"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "abfcb971-8003-41c4-b741-29fe01cb4386",
     "assignment": "5df2088f-90a2-4058-8dd2-36046dad89f0"
    }
   },
   {
    "id": "20c28015-b07e-4158-92c7-b48ff9f75534",
    "name": "Hazel Greene",
    "grade": "6",
    "campus": "0810a759-8e94-46d8-857b-4de8dd91ab92",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "850021f5-2fac-4b87-8abc-5859d46a6d0a",
     "assignment": "602dadb6-d48c-406e-95ff-6baf0f3ba4d3"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "95a8ed05-070f-48d6-9f9d-1f0c2b485e71",
     "assignment": "cbfda467-797b-4591-895d-8ebbcde74ab5"
    }
   },
   {
    "id": "a612d37c-3bc3-42aa-9900-127ad7c2a6ae",
    "name": "Hugo Wright",
    "grade": "3",
    "campus": "173e9818-f0be-4a0d-aedc-2f35ccbd7432",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "4cc46721-66a1-4353-b997-3bf20b01a389",
    "name": "Idris Singh",
    "grade": "7",
    "campus": "0810a759-8e94-46d8-857b-4de8dd91ab92",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "f5c008af-740a-4957-9bdd-aa0eab789fbf",
    "name": "Iris Alvarez",
    "grade": "6",
    "campus": "0810a759-8e94-46d8-857b-4de8dd91ab92",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "850021f5-2fac-4b87-8abc-5859d46a6d0a",
     "assignment": "25f98ff2-8c72-49e6-8e75-10fd4c928211"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "95a8ed05-070f-48d6-9f9d-1f0c2b485e71",
     "assignment": "06fb2698-336c-49e6-a3fe-4f0f531935aa"
    }
   },
   {
    "id": "74d30b0d-d45c-4c56-bfc9-4d962f41e0e1",
    "name": "Ivy Mensah",
    "grade": "12",
    "campus": "571c76e9-5b6a-4f15-9c3e-4e7f1bebe273",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "0d0d0475-e065-441b-b5de-aa147e9db9ee",
     "assignment": "f6e7ddcd-3d12-498f-827c-8f9d70777b44"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T16:28:48.243283+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "abfcb971-8003-41c4-b741-29fe01cb4386",
     "assignment": "958c7d3d-de53-42eb-8242-a92c96f253bf"
    }
   },
   {
    "id": "01125f7b-3fd3-4433-8296-f14a74367ae3",
    "name": "Jay Chen",
    "grade": "7",
    "campus": "0810a759-8e94-46d8-857b-4de8dd91ab92",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "850021f5-2fac-4b87-8abc-5859d46a6d0a",
     "assignment": "7f8ce748-1a7b-4f66-a2e1-03f0de182e2f"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "95a8ed05-070f-48d6-9f9d-1f0c2b485e71",
     "assignment": "467e495b-8797-4a49-ae8f-487ed6cad9f0"
    }
   },
   {
    "id": "5d7791d8-bcee-4ded-ae04-0600718d8dc9",
    "name": "Jonah Lindqvist",
    "grade": "6",
    "campus": "0810a759-8e94-46d8-857b-4de8dd91ab92",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "850021f5-2fac-4b87-8abc-5859d46a6d0a",
     "assignment": "a6c05ef6-a9a7-495b-a38a-68afd92242ff"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "95a8ed05-070f-48d6-9f9d-1f0c2b485e71",
     "assignment": "3ff262f6-877f-474f-b886-f4e679ec7688"
    }
   },
   {
    "id": "133fdcea-312d-4bf9-ab6c-00ffbfcdde23",
    "name": "Jude Meyer",
    "grade": "10",
    "campus": "571c76e9-5b6a-4f15-9c3e-4e7f1bebe273",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "0d0d0475-e065-441b-b5de-aa147e9db9ee",
     "assignment": "458b2ec3-0ac2-4a37-b76c-f8756cb57bae"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "abfcb971-8003-41c4-b741-29fe01cb4386",
     "assignment": "df4f1a69-d716-4e9c-a9d1-cd5b019cef20"
    }
   },
   {
    "id": "0b3ea270-4723-4c87-bf35-f294769a9557",
    "name": "June Okoye",
    "grade": "K",
    "campus": "173e9818-f0be-4a0d-aedc-2f35ccbd7432",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "b1ea67b2-08f2-4719-8494-c88c38248245",
     "assignment": "5d8de2e7-ef2a-41d7-870b-4fff7f4f9015"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "b9cf856a-119a-4274-a79d-2980d4db1edd",
     "assignment": "fcdbb925-4cfd-43d1-8a2d-7ca918f99d84"
    }
   },
   {
    "id": "1903d5c1-7ab8-4ebe-a9d5-3364d81eec11",
    "name": "Kira Nguyen",
    "grade": "3",
    "campus": "173e9818-f0be-4a0d-aedc-2f35ccbd7432",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "b1ea67b2-08f2-4719-8494-c88c38248245",
     "assignment": "9478d8c1-8763-4127-8185-202efde60a68"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T16:28:48.243283+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "b9cf856a-119a-4274-a79d-2980d4db1edd",
     "assignment": "58a8b39f-a2fa-4df2-91c6-614296f07c02"
    }
   },
   {
    "id": "a59b2dcb-0c93-4076-a5a6-100bce27b9ea",
    "name": "Kofi Novak",
    "grade": "7",
    "campus": "0810a759-8e94-46d8-857b-4de8dd91ab92",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "850021f5-2fac-4b87-8abc-5859d46a6d0a",
     "assignment": "b9db4cd2-dade-433d-9a68-1fdbb0f4aa35"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T16:28:48.243283+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "95a8ed05-070f-48d6-9f9d-1f0c2b485e71",
     "assignment": "e1d57d45-2779-4dc5-9c3e-63514a19bde1"
    }
   },
   {
    "id": "c8b7a1cd-60ae-421e-a29d-225b17c24889",
    "name": "Lena Ibarra",
    "grade": "3",
    "campus": "173e9818-f0be-4a0d-aedc-2f35ccbd7432",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "b1ea67b2-08f2-4719-8494-c88c38248245",
     "assignment": "3a3376f3-7ea7-4f5b-b822-7e1bb7d97d76"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T16:28:48.243283+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "b9cf856a-119a-4274-a79d-2980d4db1edd",
     "assignment": "c3d73001-ded4-4e7a-af0a-754b0d895475"
    }
   },
   {
    "id": "a508b6ec-a04b-4588-b9d6-80f0f25e61be",
    "name": "Leo Hughes",
    "grade": "6",
    "campus": "0810a759-8e94-46d8-857b-4de8dd91ab92",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "850021f5-2fac-4b87-8abc-5859d46a6d0a",
     "assignment": "56acd677-1f86-4931-8813-fe9b62b1bb55"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T16:28:48.243283+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "95a8ed05-070f-48d6-9f9d-1f0c2b485e71",
     "assignment": "3e60477e-6b21-4983-9a2f-de86edfe5da1"
    }
   },
   {
    "id": "21607bf0-eeff-49b2-b728-7463126aa7c1",
    "name": "Liam Wright",
    "grade": "12",
    "campus": "571c76e9-5b6a-4f15-9c3e-4e7f1bebe273",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Founders High (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "85248174-6de3-4bd2-af9d-792379506365",
    "name": "Lucy Schmidt",
    "grade": "10",
    "campus": "571c76e9-5b6a-4f15-9c3e-4e7f1bebe273",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "0d0d0475-e065-441b-b5de-aa147e9db9ee",
     "assignment": "ee4a4209-375f-4077-ac90-9f5e1adcdd79"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "abfcb971-8003-41c4-b741-29fe01cb4386",
     "assignment": "7ec0fdfa-7502-4edf-86b8-fb3c420a5f14"
    }
   },
   {
    "id": "4647367f-6533-4085-8db5-fa49396736db",
    "name": "Luke Walsh",
    "grade": "12",
    "campus": "571c76e9-5b6a-4f15-9c3e-4e7f1bebe273",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Founders High (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "70eb6d94-62d0-4b31-afbb-6e32d62c54d6",
    "name": "Mateo Singh",
    "grade": "6",
    "campus": "0810a759-8e94-46d8-857b-4de8dd91ab92",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "89bd2fba-fb34-41ea-9b43-65baf6ed6fef",
    "name": "Maya Santos",
    "grade": "12",
    "campus": "571c76e9-5b6a-4f15-9c3e-4e7f1bebe273",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "0d0d0475-e065-441b-b5de-aa147e9db9ee",
     "assignment": "f190d280-a7a8-40f5-955a-0b40d18deb5f"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T16:28:48.243283+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "abfcb971-8003-41c4-b741-29fe01cb4386",
     "assignment": "49065849-d88a-45e3-a520-375fe0bf7968"
    }
   },
   {
    "id": "ed8ac4e4-dfe8-4fa7-a5cf-f454f2b9c8f2",
    "name": "Mia Rivera",
    "grade": "3",
    "campus": "173e9818-f0be-4a0d-aedc-2f35ccbd7432",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "31b2d070-71d5-4b87-acb0-d8de2dc6437f",
    "name": "Miles Haddad",
    "grade": "6",
    "campus": "0810a759-8e94-46d8-857b-4de8dd91ab92",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "850021f5-2fac-4b87-8abc-5859d46a6d0a",
     "assignment": "cbd03be4-f019-4fa2-b23d-9161904f183e"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "95a8ed05-070f-48d6-9f9d-1f0c2b485e71",
     "assignment": "a819f6b2-67b8-4207-9847-661538387162"
    }
   },
   {
    "id": "66d6156b-6321-4ddd-ab98-6892b69b59ed",
    "name": "Miles Kim",
    "grade": "10",
    "campus": "571c76e9-5b6a-4f15-9c3e-4e7f1bebe273",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "0d0d0475-e065-441b-b5de-aa147e9db9ee",
     "assignment": "939c86ea-1522-45b7-b8d1-1067abe94fbb"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "abfcb971-8003-41c4-b741-29fe01cb4386",
     "assignment": "77e511e4-9978-4eb6-a4fe-ea59161b8143"
    }
   },
   {
    "id": "a6f8d479-658d-4aca-b224-ca3fbf2aa5ee",
    "name": "Mina Khan",
    "grade": "7",
    "campus": "0810a759-8e94-46d8-857b-4de8dd91ab92",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "850021f5-2fac-4b87-8abc-5859d46a6d0a",
     "assignment": "09fb6f29-70e5-4ddd-b402-8da1284fb41d"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "95a8ed05-070f-48d6-9f9d-1f0c2b485e71",
     "assignment": "6d0c4e2f-d8f0-456a-997a-377206dc3807"
    }
   },
   {
    "id": "63948706-dde0-4633-87c6-e3048bb2ab29",
    "name": "Mina Mensah",
    "grade": "3",
    "campus": "173e9818-f0be-4a0d-aedc-2f35ccbd7432",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "b1ea67b2-08f2-4719-8494-c88c38248245",
     "assignment": "a2887e3a-f9d2-44b2-bec9-5cd56e275547"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "b9cf856a-119a-4274-a79d-2980d4db1edd",
     "assignment": "a3144248-5b47-44af-b817-70bf0df285ab"
    }
   },
   {
    "id": "d4969e85-c781-4e39-b432-5b8f9099a301",
    "name": "Naomi Ortega",
    "grade": "K",
    "campus": "173e9818-f0be-4a0d-aedc-2f35ccbd7432",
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-21T16:28:48.243283+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "4de8fb71-6978-4474-9009-34caf4bcb235",
    "name": "Nico Dawson",
    "grade": "7",
    "campus": "0810a759-8e94-46d8-857b-4de8dd91ab92",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "850021f5-2fac-4b87-8abc-5859d46a6d0a",
     "assignment": "471b8b49-1803-48c4-ad22-f935afd91da6"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T16:28:48.243283+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "95a8ed05-070f-48d6-9f9d-1f0c2b485e71",
     "assignment": "540dc530-efa4-422f-8f64-116b4ba66af8"
    }
   },
   {
    "id": "abe234db-f49f-4ce0-a6b6-c28bc03798e4",
    "name": "Nina Castillo",
    "grade": "10",
    "campus": "571c76e9-5b6a-4f15-9c3e-4e7f1bebe273",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "0d0d0475-e065-441b-b5de-aa147e9db9ee",
     "assignment": "b8d96c42-de11-4333-8379-5cb6d44c8a74"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T16:28:48.243283+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "abfcb971-8003-41c4-b741-29fe01cb4386",
     "assignment": "92f8a94a-8027-44de-bb1e-86e19ad8cfdb"
    }
   },
   {
    "id": "6e57fbbd-3e97-4c69-ad9d-43e32a59765d",
    "name": "Noah Bennett",
    "grade": "12",
    "campus": "571c76e9-5b6a-4f15-9c3e-4e7f1bebe273",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "0d0d0475-e065-441b-b5de-aa147e9db9ee",
     "assignment": "6bf0ae90-804a-4c48-9cbe-78296a9f7498"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "abfcb971-8003-41c4-b741-29fe01cb4386",
     "assignment": "a8156cfe-8f34-4483-afdf-840d64c269ae"
    }
   },
   {
    "id": "dd0973ef-73ff-41e1-bc6c-5c493d8fb7a6",
    "name": "Nora Okafor",
    "grade": "6",
    "campus": "0810a759-8e94-46d8-857b-4de8dd91ab92",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "850021f5-2fac-4b87-8abc-5859d46a6d0a",
     "assignment": "c4c7c977-68a2-49b7-a4b2-0ce04e49ae3c"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "95a8ed05-070f-48d6-9f9d-1f0c2b485e71",
     "assignment": "649cbd88-bed7-413c-80c0-f3f560d62a9c"
    }
   },
   {
    "id": "1d2a9fbc-dfbf-4761-83f1-d2fdce06b18e",
    "name": "Omar Novak",
    "grade": "10",
    "campus": "571c76e9-5b6a-4f15-9c3e-4e7f1bebe273",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "0d0d0475-e065-441b-b5de-aa147e9db9ee",
     "assignment": "c5ab59b7-a8a7-47d9-8302-452b4b6e6547"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T16:28:48.243283+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "abfcb971-8003-41c4-b741-29fe01cb4386",
     "assignment": "05f17d87-743d-4ca6-b0d4-6ba91ed2246f"
    }
   },
   {
    "id": "eb0c58c6-b44a-407f-beab-689f086815ed",
    "name": "Opal Morales",
    "grade": "3",
    "campus": "173e9818-f0be-4a0d-aedc-2f35ccbd7432",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "b1ea67b2-08f2-4719-8494-c88c38248245",
     "assignment": "3e7b8977-789e-45be-814a-3734fbc1983f"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "b9cf856a-119a-4274-a79d-2980d4db1edd",
     "assignment": "8d4a85c4-303d-4baf-8043-d911f61c4748"
    }
   },
   {
    "id": "b94106f2-4583-4135-9a26-7dfeb482432b",
    "name": "Owen Pham",
    "grade": "12",
    "campus": "571c76e9-5b6a-4f15-9c3e-4e7f1bebe273",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "0d0d0475-e065-441b-b5de-aa147e9db9ee",
     "assignment": "da8d01d1-415d-4109-8810-cf6c93bd154f"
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
     "recorded_at": "2026-12-16T16:28:48.243283+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T16:28:48.243283+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "abfcb971-8003-41c4-b741-29fe01cb4386",
     "assignment": "26a24924-2d2f-453c-b0d1-e3b08c918fbc"
    }
   }
  ],
  "sample": true,
  "allowed": true,
  "campuses": [
   {
    "id": "571c76e9-5b6a-4f15-9c3e-4e7f1bebe273",
    "name": "Founders High (demo)"
   },
   {
    "id": "0810a759-8e94-46d8-857b-4de8dd91ab92",
    "name": "Lakeview Middle (demo)"
   },
   {
    "id": "173e9818-f0be-4a0d-aedc-2f35ccbd7432",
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
    "id": "902b906b-05d9-4d2b-a39f-6419c1e5223a",
    "lat": 31.036,
    "lng": -96.996,
    "name": "Sample Creek Road at Mill",
    "runs": 4,
    "active": true,
    "description": "Gravel pull-off on the east side"
   },
   {
    "id": "4e926725-f98d-4995-8178-cf284d7941d4",
    "lat": 30.959,
    "lng": -97.012,
    "name": "Sample Depot Street at 9th",
    "runs": 2,
    "active": true,
    "description": "Across from the feed store"
   },
   {
    "id": "75a7af66-e4ed-453f-b1c8-de9e2491b621",
    "lat": 31.024,
    "lng": -97.031,
    "name": "Sample Oak Street at 1st",
    "runs": 4,
    "active": true,
    "description": "Corner by the mailbox cluster"
   },
   {
    "id": "80f3af2f-06ba-4489-96dc-4e0038f60e19",
    "lat": 31.021,
    "lng": -97.018,
    "name": "Sample Oak Street at 4th",
    "runs": 2,
    "active": true,
    "description": "In front of the park gate"
   },
   {
    "id": "bfee7e0c-99dd-4498-b27d-e8384493e3db",
    "lat": 30.967,
    "lng": -97.029,
    "name": "Sample Orchard Way",
    "runs": 4,
    "active": true,
    "description": "Entrance to the apartments"
   },
   {
    "id": "eb36d1e5-fcc0-4269-a83f-1b75c40cc69d",
    "lat": 30.972,
    "lng": -96.959,
    "name": "Sample Prairie Lane at County Road 12",
    "runs": 4,
    "active": true,
    "description": "By the green cattle gate"
   },
   {
    "id": "9742abe4-b485-43f0-9545-b39140283fe4",
    "lat": 30.981,
    "lng": -96.973,
    "name": "Sample Prairie Lane at Elm",
    "runs": 4,
    "active": true,
    "description": "Bus shelter"
   },
   {
    "id": "83b6a4c1-eb53-4dfc-bade-e5598078a9c1",
    "lat": 31.058,
    "lng": -97.044,
    "name": "Sample Quarry Road at Farm Road 7",
    "runs": 4,
    "active": true,
    "description": "Wide shoulder, north side"
   },
   {
    "id": "d1efd23b-3451-4cca-9231-b6caa55da4bb",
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
    "id": "9ae6b7bb-9095-4259-95d4-27b3edd63f97",
    "name": "Tier 1, high school",
    "note": null,
    "campuses": [
     "571c76e9-5b6a-4f15-9c3e-4e7f1bebe273"
    ],
    "bells_from": "Entered by Transportation. Campus bell schedules are not in the system yet.",
    "campus_names": [
     "Founders High (demo)"
    ],
    "morning_bell": "07:25",
    "afternoon_bell": "14:35"
   },
   {
    "id": "fffabc48-9c5c-4a81-aaf7-504a0c4d723f",
    "name": "Tier 2, elementary",
    "note": null,
    "campuses": [
     "173e9818-f0be-4a0d-aedc-2f35ccbd7432"
    ],
    "bells_from": "Entered by Transportation. Campus bell schedules are not in the system yet.",
    "campus_names": [
     "Riverbend Elementary (demo)"
    ],
    "morning_bell": "08:05",
    "afternoon_bell": "15:20"
   },
   {
    "id": "73e4a58d-b874-483f-b35b-b9064cdb151e",
    "name": "Tier 3, middle school",
    "note": null,
    "campuses": [
     "0810a759-8e94-46d8-857b-4de8dd91ab92"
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
    "id": "900dc57e-6fc3-4e1c-aca8-3477275b9e33",
    "name": "Central bus barn"
   },
   {
    "id": "b5de5999-ddfd-4e79-92fd-74ed6cf7c92e",
    "name": "North lot"
   }
  ],
  "routes": [
   {
    "id": "2855727a-0f55-404a-bd5a-78577a2478af",
    "name": "Route 2, Lakeview south",
    "runs": [
     {
      "id": "850021f5-2fac-4b87-8abc-5859d46a6d0a",
      "name": "Lakeview south, morning",
      "over": false,
      "tier": "73e4a58d-b874-483f-b35b-b9064cdb151e",
      "seats": 71,
      "stops": [
       {
        "at": "08:05",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "eb36d1e5-fcc0-4269-a83f-1b75c40cc69d"
       },
       {
        "at": "08:11",
        "name": "Sample Prairie Lane at Elm",
        "stop": "9742abe4-b485-43f0-9545-b39140283fe4"
       },
       {
        "at": "08:17",
        "name": "Sample Depot Street at 9th",
        "stop": "4e926725-f98d-4995-8178-cf284d7941d4"
       },
       {
        "at": "08:23",
        "name": "Sample Orchard Way",
        "stop": "bfee7e0c-99dd-4498-b27d-e8384493e3db"
       }
      ],
      "active": true,
      "campus": "0810a759-8e94-46d8-857b-4de8dd91ab92",
      "riders": 16,
      "direction": "To school",
      "tier_name": "Tier 3, middle school",
      "campus_name": "Lakeview Middle (demo)"
     },
     {
      "id": "95a8ed05-070f-48d6-9f9d-1f0c2b485e71",
      "name": "Lakeview south, afternoon",
      "over": false,
      "tier": "73e4a58d-b874-483f-b35b-b9064cdb151e",
      "seats": 71,
      "stops": [
       {
        "at": "16:20",
        "name": "Sample Orchard Way",
        "stop": "bfee7e0c-99dd-4498-b27d-e8384493e3db"
       },
       {
        "at": "16:26",
        "name": "Sample Depot Street at 9th",
        "stop": "4e926725-f98d-4995-8178-cf284d7941d4"
       },
       {
        "at": "16:32",
        "name": "Sample Prairie Lane at Elm",
        "stop": "9742abe4-b485-43f0-9545-b39140283fe4"
       },
       {
        "at": "16:38",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "eb36d1e5-fcc0-4269-a83f-1b75c40cc69d"
       }
      ],
      "active": true,
      "campus": "0810a759-8e94-46d8-857b-4de8dd91ab92",
      "riders": 16,
      "direction": "From school",
      "tier_name": "Tier 3, middle school",
      "campus_name": "Lakeview Middle (demo)"
     }
    ],
    "depot": "900dc57e-6fc3-4e1c-aca8-3477275b9e33",
    "seats": 71,
    "active": true,
    "driver": "4e859866-9595-4eb0-aa07-c1ec3c75bbb8",
    "vehicle": "c4de3dc3-e50f-4280-88f3-95a8108b7511",
    "depot_name": "Central bus barn",
    "driver_name": "Devon Marsh",
    "vehicle_number": "102"
   },
   {
    "id": "4a84c978-12cb-45ae-83a3-40478683d190",
    "name": "Route 3, Founders north",
    "runs": [
     {
      "id": "0d0d0475-e065-441b-b5de-aa147e9db9ee",
      "name": "Founders north, morning",
      "over": true,
      "tier": "9ae6b7bb-9095-4259-95d4-27b3edd63f97",
      "seats": 20,
      "stops": [
       {
        "at": "06:40",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "83b6a4c1-eb53-4dfc-bade-e5598078a9c1"
       },
       {
        "at": "06:46",
        "name": "Sample Ridge Court",
        "stop": "d1efd23b-3451-4cca-9231-b6caa55da4bb"
       },
       {
        "at": "06:52",
        "name": "Sample Creek Road at Mill",
        "stop": "902b906b-05d9-4d2b-a39f-6419c1e5223a"
       },
       {
        "at": "06:58",
        "name": "Sample Oak Street at 1st",
        "stop": "75a7af66-e4ed-453f-b1c8-de9e2491b621"
       }
      ],
      "active": true,
      "campus": "571c76e9-5b6a-4f15-9c3e-4e7f1bebe273",
      "riders": 21,
      "direction": "To school",
      "tier_name": "Tier 1, high school",
      "campus_name": "Founders High (demo)"
     },
     {
      "id": "abfcb971-8003-41c4-b741-29fe01cb4386",
      "name": "Founders north, afternoon",
      "over": true,
      "tier": "9ae6b7bb-9095-4259-95d4-27b3edd63f97",
      "seats": 20,
      "stops": [
       {
        "at": "14:50",
        "name": "Sample Oak Street at 1st",
        "stop": "75a7af66-e4ed-453f-b1c8-de9e2491b621"
       },
       {
        "at": "14:56",
        "name": "Sample Creek Road at Mill",
        "stop": "902b906b-05d9-4d2b-a39f-6419c1e5223a"
       },
       {
        "at": "15:02",
        "name": "Sample Ridge Court",
        "stop": "d1efd23b-3451-4cca-9231-b6caa55da4bb"
       },
       {
        "at": "15:08",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "83b6a4c1-eb53-4dfc-bade-e5598078a9c1"
       }
      ],
      "active": true,
      "campus": "571c76e9-5b6a-4f15-9c3e-4e7f1bebe273",
      "riders": 21,
      "direction": "From school",
      "tier_name": "Tier 1, high school",
      "campus_name": "Founders High (demo)"
     }
    ],
    "depot": "b5de5999-ddfd-4e79-92fd-74ed6cf7c92e",
    "seats": 20,
    "active": true,
    "driver": "9b8af83d-a81f-45cd-984a-2630f9c33c5e",
    "vehicle": "e276dfaf-b7a8-45ec-bf08-38f70c77dd9e",
    "depot_name": "North lot",
    "driver_name": "Hana Kowalski",
    "vehicle_number": "103"
   },
   {
    "id": "422d2cab-3f08-42af-9dba-df4f2341ab7c",
    "name": "Route 1, Riverbend north",
    "runs": [
     {
      "id": "b1ea67b2-08f2-4719-8494-c88c38248245",
      "name": "Riverbend north, morning",
      "over": false,
      "tier": "fffabc48-9c5c-4a81-aaf7-504a0c4d723f",
      "seats": 71,
      "stops": [
       {
        "at": "07:20",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "83b6a4c1-eb53-4dfc-bade-e5598078a9c1"
       },
       {
        "at": "07:26",
        "name": "Sample Oak Street at 1st",
        "stop": "75a7af66-e4ed-453f-b1c8-de9e2491b621"
       },
       {
        "at": "07:32",
        "name": "Sample Oak Street at 4th",
        "stop": "80f3af2f-06ba-4489-96dc-4e0038f60e19"
       },
       {
        "at": "07:38",
        "name": "Sample Creek Road at Mill",
        "stop": "902b906b-05d9-4d2b-a39f-6419c1e5223a"
       }
      ],
      "active": true,
      "campus": "173e9818-f0be-4a0d-aedc-2f35ccbd7432",
      "riders": 14,
      "direction": "To school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     },
     {
      "id": "b9cf856a-119a-4274-a79d-2980d4db1edd",
      "name": "Riverbend north, afternoon",
      "over": false,
      "tier": "fffabc48-9c5c-4a81-aaf7-504a0c4d723f",
      "seats": 71,
      "stops": [
       {
        "at": "15:35",
        "name": "Sample Creek Road at Mill",
        "stop": "902b906b-05d9-4d2b-a39f-6419c1e5223a"
       },
       {
        "at": "15:41",
        "name": "Sample Oak Street at 4th",
        "stop": "80f3af2f-06ba-4489-96dc-4e0038f60e19"
       },
       {
        "at": "15:47",
        "name": "Sample Oak Street at 1st",
        "stop": "75a7af66-e4ed-453f-b1c8-de9e2491b621"
       },
       {
        "at": "15:53",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "83b6a4c1-eb53-4dfc-bade-e5598078a9c1"
       }
      ],
      "active": true,
      "campus": "173e9818-f0be-4a0d-aedc-2f35ccbd7432",
      "riders": 14,
      "direction": "From school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     }
    ],
    "depot": "900dc57e-6fc3-4e1c-aca8-3477275b9e33",
    "seats": 71,
    "active": true,
    "driver": "18332de8-e995-46e2-b92d-d5bcfbc28ca2",
    "vehicle": "568eb144-46b1-46f6-80cc-8115f1fea718",
    "depot_name": "Central bus barn",
    "driver_name": "Ruth Castillo",
    "vehicle_number": "101"
   },
   {
    "id": "aaf99e13-53de-47df-8957-14fd8f971561",
    "name": "Route 4, Riverbend south",
    "runs": [
     {
      "id": "97125fe3-53f6-4db9-bbcc-1f089600e144",
      "name": "Riverbend south, morning",
      "over": false,
      "tier": "fffabc48-9c5c-4a81-aaf7-504a0c4d723f",
      "seats": 47,
      "stops": [
       {
        "at": "07:25",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "eb36d1e5-fcc0-4269-a83f-1b75c40cc69d"
       },
       {
        "at": "07:31",
        "name": "Sample Prairie Lane at Elm",
        "stop": "9742abe4-b485-43f0-9545-b39140283fe4"
       },
       {
        "at": "07:37",
        "name": "Sample Orchard Way",
        "stop": "bfee7e0c-99dd-4498-b27d-e8384493e3db"
       }
      ],
      "active": true,
      "campus": "173e9818-f0be-4a0d-aedc-2f35ccbd7432",
      "riders": 0,
      "direction": "To school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     },
     {
      "id": "b0d6366a-6479-499b-91f2-9b300224e0e4",
      "name": "Riverbend south, afternoon",
      "over": false,
      "tier": "fffabc48-9c5c-4a81-aaf7-504a0c4d723f",
      "seats": 47,
      "stops": [
       {
        "at": "15:35",
        "name": "Sample Orchard Way",
        "stop": "bfee7e0c-99dd-4498-b27d-e8384493e3db"
       },
       {
        "at": "15:41",
        "name": "Sample Prairie Lane at Elm",
        "stop": "9742abe4-b485-43f0-9545-b39140283fe4"
       },
       {
        "at": "15:47",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "eb36d1e5-fcc0-4269-a83f-1b75c40cc69d"
       }
      ],
      "active": true,
      "campus": "173e9818-f0be-4a0d-aedc-2f35ccbd7432",
      "riders": 0,
      "direction": "From school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     }
    ],
    "depot": "900dc57e-6fc3-4e1c-aca8-3477275b9e33",
    "seats": 47,
    "active": true,
    "driver": null,
    "vehicle": "93cf5396-d911-47d4-b4ee-48eab6e8121b",
    "depot_name": "Central bus barn",
    "driver_name": null,
    "vehicle_number": "104"
   }
  ],
  "sample": true,
  "allowed": true,
  "drivers": [
   {
    "id": "4e859866-9595-4eb0-aa07-c1ec3c75bbb8",
    "name": "Devon Marsh"
   },
   {
    "id": "9b8af83d-a81f-45cd-984a-2630f9c33c5e",
    "name": "Hana Kowalski"
   },
   {
    "id": "18332de8-e995-46e2-b92d-d5bcfbc28ca2",
    "name": "Ruth Castillo"
   }
  ],
  "campuses": [
   {
    "id": "571c76e9-5b6a-4f15-9c3e-4e7f1bebe273",
    "name": "Founders High (demo)"
   },
   {
    "id": "0810a759-8e94-46d8-857b-4de8dd91ab92",
    "name": "Lakeview Middle (demo)"
   },
   {
    "id": "173e9818-f0be-4a0d-aedc-2f35ccbd7432",
    "name": "Riverbend Elementary (demo)"
   }
  ],
  "vehicles": [
   {
    "id": "c3ad4b4e-632b-4a32-b7a0-c7c657875460",
    "label": "A1, School activity bus, 44 seats"
   },
   {
    "id": "568eb144-46b1-46f6-80cc-8115f1fea718",
    "label": "101, School bus, 71 seats"
   },
   {
    "id": "c4de3dc3-e50f-4280-88f3-95a8108b7511",
    "label": "102, School bus, 71 seats"
   },
   {
    "id": "e276dfaf-b7a8-45ec-bf08-38f70c77dd9e",
    "label": "103, School bus, 20 seats"
   },
   {
    "id": "93cf5396-d911-47d4-b4ee-48eab6e8121b",
    "label": "104, School bus, 47 seats"
   },
   {
    "id": "5ac869cd-1347-493f-9127-4100be693e0e",
    "label": "105, School bus, 71 seats"
   }
  ],
  "can_route": true
 },
 "tr_map": {
  "runs": [
   {
    "id": "850021f5-2fac-4b87-8abc-5859d46a6d0a",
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
    "id": "95a8ed05-070f-48d6-9f9d-1f0c2b485e71",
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
    "id": "0d0d0475-e065-441b-b5de-aa147e9db9ee",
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
    "id": "abfcb971-8003-41c4-b741-29fe01cb4386",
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
    "id": "b1ea67b2-08f2-4719-8494-c88c38248245",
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
    "id": "b9cf856a-119a-4274-a79d-2980d4db1edd",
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
    "id": "97125fe3-53f6-4db9-bbcc-1f089600e144",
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
    "id": "b0d6366a-6479-499b-91f2-9b300224e0e4",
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
    "id": "902b906b-05d9-4d2b-a39f-6419c1e5223a",
    "lat": 31.036,
    "lng": -96.996,
    "name": "Sample Creek Road at Mill",
    "runs": 4,
    "boarding": 16,
    "description": "Gravel pull-off on the east side"
   },
   {
    "id": "4e926725-f98d-4995-8178-cf284d7941d4",
    "lat": 30.959,
    "lng": -97.012,
    "name": "Sample Depot Street at 9th",
    "runs": 2,
    "boarding": 8,
    "description": "Across from the feed store"
   },
   {
    "id": "75a7af66-e4ed-453f-b1c8-de9e2491b621",
    "lat": 31.024,
    "lng": -97.031,
    "name": "Sample Oak Street at 1st",
    "runs": 4,
    "boarding": 18,
    "description": "Corner by the mailbox cluster"
   },
   {
    "id": "80f3af2f-06ba-4489-96dc-4e0038f60e19",
    "lat": 31.021,
    "lng": -97.018,
    "name": "Sample Oak Street at 4th",
    "runs": 2,
    "boarding": 8,
    "description": "In front of the park gate"
   },
   {
    "id": "bfee7e0c-99dd-4498-b27d-e8384493e3db",
    "lat": 30.967,
    "lng": -97.029,
    "name": "Sample Orchard Way",
    "runs": 4,
    "boarding": 8,
    "description": "Entrance to the apartments"
   },
   {
    "id": "eb36d1e5-fcc0-4269-a83f-1b75c40cc69d",
    "lat": 30.972,
    "lng": -96.959,
    "name": "Sample Prairie Lane at County Road 12",
    "runs": 4,
    "boarding": 8,
    "description": "By the green cattle gate"
   },
   {
    "id": "9742abe4-b485-43f0-9545-b39140283fe4",
    "lat": 30.981,
    "lng": -96.973,
    "name": "Sample Prairie Lane at Elm",
    "runs": 4,
    "boarding": 8,
    "description": "Bus shelter"
   },
   {
    "id": "83b6a4c1-eb53-4dfc-bade-e5598078a9c1",
    "lat": 31.058,
    "lng": -97.044,
    "name": "Sample Quarry Road at Farm Road 7",
    "runs": 4,
    "boarding": 16,
    "description": "Wide shoulder, north side"
   },
   {
    "id": "d1efd23b-3451-4cca-9231-b6caa55da4bb",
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
    "id": "900dc57e-6fc3-4e1c-aca8-3477275b9e33",
    "lat": 30.988,
    "lng": -97.02,
    "name": "Central bus barn"
   },
   {
    "id": "b5de5999-ddfd-4e79-92fd-74ed6cf7c92e",
    "lat": 31.031,
    "lng": -96.994,
    "name": "North lot"
   }
  ],
  "sample": true,
  "allowed": true,
  "history": [
   {
    "at": "2026-12-10T16:28:48.243283+00:00",
    "by": "Sam Whitfield",
    "id": "72e1a4b4-7f7a-4d1e-b3bb-1fac4cad5985",
    "what": "stop",
    "label": "Moved Sample Ridge Court",
    "undone": false,
    "can_undo": true
   },
   {
    "at": "2026-10-02T16:46:48.243283+00:00",
    "by": "Sam Whitfield",
    "id": "971858bc-216f-4faf-b063-a412122cefe7",
    "what": "stop",
    "label": "Added Sample Ridge Court",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T16:44:48.243283+00:00",
    "by": "Sam Whitfield",
    "id": "6285bcfe-cc10-46ae-9293-06ff983ef458",
    "what": "stop",
    "label": "Added Sample Quarry Road at Farm Road 7",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T16:42:48.243283+00:00",
    "by": "Sam Whitfield",
    "id": "22da4c1d-e1a6-4180-8f68-8fb310744a1b",
    "what": "stop",
    "label": "Added Sample Prairie Lane at Elm",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T16:40:48.243283+00:00",
    "by": "Sam Whitfield",
    "id": "415f1ad9-5a26-4c40-94ab-2d2682037c7a",
    "what": "stop",
    "label": "Added Sample Prairie Lane at County Road 12",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T16:38:48.243283+00:00",
    "by": "Sam Whitfield",
    "id": "b16b4a01-7570-432e-acee-51204150ab2e",
    "what": "stop",
    "label": "Added Sample Orchard Way",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T16:36:48.243283+00:00",
    "by": "Sam Whitfield",
    "id": "0298ed8c-88ff-4043-bdbe-e1fc34e8d3fa",
    "what": "stop",
    "label": "Added Sample Oak Street at 4th",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T16:34:48.243283+00:00",
    "by": "Sam Whitfield",
    "id": "a42a5f96-510e-475b-af2f-6bf6da66ef77",
    "what": "stop",
    "label": "Added Sample Oak Street at 1st",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T16:32:48.243283+00:00",
    "by": "Sam Whitfield",
    "id": "4a7269be-b56a-409d-84f0-24069b82148a",
    "what": "stop",
    "label": "Added Sample Depot Street at 9th",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T16:30:48.243283+00:00",
    "by": "Sam Whitfield",
    "id": "d50b6697-dbb9-4f98-b3d4-82b3bc513946",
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
  "id": "b9cf856a-119a-4274-a79d-2980d4db1edd",
  "name": "Riverbend north, afternoon",
  "route": "Route 1, Riverbend north",
  "seats": 71,
  "stops": [
   {
    "at": "15:35",
    "seq": 1,
    "name": "Sample Creek Road at Mill",
    "stop": "902b906b-05d9-4d2b-a39f-6419c1e5223a",
    "riders": 3,
    "description": "Gravel pull-off on the east side"
   },
   {
    "at": "15:41",
    "seq": 2,
    "name": "Sample Oak Street at 4th",
    "stop": "80f3af2f-06ba-4489-96dc-4e0038f60e19",
    "riders": 4,
    "description": "In front of the park gate"
   },
   {
    "at": "15:47",
    "seq": 3,
    "name": "Sample Oak Street at 1st",
    "stop": "75a7af66-e4ed-453f-b1c8-de9e2491b621",
    "riders": 4,
    "description": "Corner by the mailbox cluster"
   },
   {
    "at": "15:53",
    "seq": 4,
    "name": "Sample Quarry Road at Farm Road 7",
    "stop": "83b6a4c1-eb53-4dfc-bade-e5598078a9c1",
    "riders": 3,
    "description": "Wide shoulder, north side"
   }
  ],
  "active": true,
  "campus": "173e9818-f0be-4a0d-aedc-2f35ccbd7432",
  "riders": 14,
  "allowed": true,
  "route_id": "422d2cab-3f08-42af-9dba-df4f2341ab7c",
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
    "id": "900dc57e-6fc3-4e1c-aca8-3477275b9e33",
    "name": "Central bus barn"
   },
   {
    "id": "b5de5999-ddfd-4e79-92fd-74ed6cf7c92e",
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
    "id": "4e859866-9595-4eb0-aa07-c1ec3c75bbb8",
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
     "driver": "4e859866-9595-4eb0-aa07-c1ec3c75bbb8",
     "absence": null,
     "cleared": true,
     "inactive": false,
     "none_required": false
    },
    "depot": "900dc57e-6fc3-4e1c-aca8-3477275b9e33",
    "route": "Route 2, Lakeview south",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000012",
    "status": "Active",
    "depot_name": "Central bus barn"
   },
   {
    "id": "9b8af83d-a81f-45cd-984a-2630f9c33c5e",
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
     "driver": "9b8af83d-a81f-45cd-984a-2630f9c33c5e",
     "absence": "Absent",
     "cleared": true,
     "inactive": false,
     "none_required": false
    },
    "depot": "b5de5999-ddfd-4e79-92fd-74ed6cf7c92e",
    "route": "Route 3, Founders north",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000013",
    "status": "Active",
    "depot_name": "North lot"
   },
   {
    "id": "18332de8-e995-46e2-b92d-d5bcfbc28ca2",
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
     "driver": "18332de8-e995-46e2-b92d-d5bcfbc28ca2",
     "absence": null,
     "cleared": true,
     "inactive": false,
     "none_required": false
    },
    "depot": "900dc57e-6fc3-4e1c-aca8-3477275b9e33",
    "route": "Route 1, Riverbend north",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000011",
    "status": "Active",
    "depot_name": "Central bus barn"
   },
   {
    "id": "50b8a4b6-5fe8-49bf-af83-2d32900586cf",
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
     "driver": "50b8a4b6-5fe8-49bf-af83-2d32900586cf",
     "absence": null,
     "cleared": false,
     "inactive": true,
     "none_required": false
    },
    "depot": "900dc57e-6fc3-4e1c-aca8-3477275b9e33",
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
    "id": "900dc57e-6fc3-4e1c-aca8-3477275b9e33",
    "lat": 30.988,
    "lng": -97.02,
    "name": "Central bus barn",
    "active": true,
    "address": "100 Sample Yard Road (made up)",
    "vehicles": 4
   },
   {
    "id": "b5de5999-ddfd-4e79-92fd-74ed6cf7c92e",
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
    "id": "cb0c1700-7bea-4402-a1e0-04f62f33d3eb",
    "day": "2026-12-13",
    "kind": "Pre-trip",
    "items": "Tires and wheels: Left rear tread looks low (sample data)",
    "number": "103",
    "vehicle": "e276dfaf-b7a8-45ec-bf08-38f70c77dd9e",
    "critical": false,
    "work_order": "WO-1065",
    "work_order_status": "Open"
   }
  ],
  "sample": true,
  "allowed": true,
  "vehicles": [
   {
    "id": "c3ad4b4e-632b-4a32-b7a0-c7c657875460",
    "kind": "School activity bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "b5de5999-ddfd-4e79-92fd-74ed6cf7c92e",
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
    "id": "568eb144-46b1-46f6-80cc-8115f1fea718",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "900dc57e-6fc3-4e1c-aca8-3477275b9e33",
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
    "id": "c4de3dc3-e50f-4280-88f3-95a8108b7511",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "900dc57e-6fc3-4e1c-aca8-3477275b9e33",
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
    "id": "e276dfaf-b7a8-45ec-bf08-38f70c77dd9e",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "b5de5999-ddfd-4e79-92fd-74ed6cf7c92e",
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
    "id": "93cf5396-d911-47d4-b4ee-48eab6e8121b",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "900dc57e-6fc3-4e1c-aca8-3477275b9e33",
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
    "id": "5ac869cd-1347-493f-9127-4100be693e0e",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": "In the shop: brakes (sample data)",
    "depot": "900dc57e-6fc3-4e1c-aca8-3477275b9e33",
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
    "id": "78b240f7-9817-4da2-a3d8-f22cc4baf5f3",
    "kind": "Pre-trip",
    "sort": 10,
    "label": "Brakes and air pressure",
    "active": true,
    "critical": true
   },
   {
    "id": "e6e79f0b-4635-49f9-a0eb-da61059e9d77",
    "kind": "Pre-trip",
    "sort": 20,
    "label": "Lights, flashers and stop arm",
    "active": true,
    "critical": true
   },
   {
    "id": "915b8f34-f370-4297-997e-8417556fd7d6",
    "kind": "Pre-trip",
    "sort": 30,
    "label": "Emergency exits open and the alarm sounds",
    "active": true,
    "critical": true
   },
   {
    "id": "03c31281-26d7-4311-a8d8-1caa6e363f96",
    "kind": "Pre-trip",
    "sort": 40,
    "label": "Tires and wheels",
    "active": true,
    "critical": false
   },
   {
    "id": "afae0cc9-7b63-4bca-9431-77df80540f00",
    "kind": "Pre-trip",
    "sort": 50,
    "label": "Mirrors set and clean",
    "active": true,
    "critical": false
   },
   {
    "id": "cdfbf103-5065-4050-b124-8f2690a084b0",
    "kind": "Pre-trip",
    "sort": 60,
    "label": "First aid kit and fire extinguisher on board",
    "active": true,
    "critical": false
   },
   {
    "id": "80af694c-0925-486b-97a4-24a3e0d9f681",
    "kind": "Post-trip",
    "sort": 10,
    "label": "Walked to the back: no one left on the bus",
    "active": true,
    "critical": true
   },
   {
    "id": "816912ff-e708-45d5-bd82-4120d5eecf5d",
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
   "asks": "For each route the district keeps a turn-by-turn description, and for each eligible route a roster of eligible riders. Odometer readings are kept for the beginning and end of the year.",
   "cite": "Handbook, section 5",
   "label": "Records to keep",
   "confirm": "Guidance, read through a summary. The handbook names the local retention schedule for how long; that was not checked here.",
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
    "id": "438cbb03-0950-47e4-8155-7f567baebf97",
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
    "policy": "5b4cfceb-54b6-41b4-8aa6-15e31fcdc965",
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
    "id": "571c76e9-5b6a-4f15-9c3e-4e7f1bebe273",
    "lat": 30.972,
    "lng": -97.022,
    "name": "Founders High (demo)",
    "set_at": "2026-12-16T16:28:48.243283+00:00",
    "set_by": "Sam Whitfield",
    "source": "Transportation",
    "landmark": "Front door flagpole (made up for the demo)"
   },
   {
    "id": "0810a759-8e94-46d8-857b-4de8dd91ab92",
    "lat": 30.948,
    "lng": -97.024,
    "name": "Lakeview Middle (demo)",
    "set_at": "2026-12-16T16:28:48.243283+00:00",
    "set_by": "Sam Whitfield",
    "source": "Transportation",
    "landmark": "Bus loop entrance (made up for the demo)"
   },
   {
    "id": "173e9818-f0be-4a0d-aedc-2f35ccbd7432",
    "lat": 30.97,
    "lng": -97.002,
    "name": "Riverbend Elementary (demo)",
    "set_at": "2026-12-16T16:28:48.243283+00:00",
    "set_by": "Sam Whitfield",
    "source": "Transportation",
    "landmark": "Front door flagpole (made up for the demo)"
   }
  ],
  "policies": [
   {
    "id": "5b4cfceb-54b6-41b4-8aa6-15e31fcdc965",
    "mine": true,
    "areas": 1,
    "state": "Confirmed",
    "title": "Hazardous traffic areas (sample data)",
    "kept_at": "Made-up board meeting, item 7 (sample data)",
    "ended_on": null,
    "adopted_on": "2026-05-30",
    "recorded_at": "2026-06-04T16:28:48.243283+00:00",
    "recorded_by": "Sam Whitfield",
    "confirmed_at": "2026-06-09T16:28:48.243283+00:00",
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
    "rider": "275d73c7-b71c-4ab7-a6ca-31fd74f3b17a",
    "since": "2026-11-26",
    "sample": true,
    "campus_name": "Riverbend Elementary (demo)"
   }
  ],
  "allowed": true,
  "all_runs": [
   {
    "id": "abfcb971-8003-41c4-b741-29fe01cb4386",
    "aide": null,
    "name": "Founders north, afternoon"
   },
   {
    "id": "0d0d0475-e065-441b-b5de-aa147e9db9ee",
    "aide": null,
    "name": "Founders north, morning"
   },
   {
    "id": "95a8ed05-070f-48d6-9f9d-1f0c2b485e71",
    "aide": null,
    "name": "Lakeview south, afternoon"
   },
   {
    "id": "850021f5-2fac-4b87-8abc-5859d46a6d0a",
    "aide": null,
    "name": "Lakeview south, morning"
   },
   {
    "id": "b9cf856a-119a-4274-a79d-2980d4db1edd",
    "aide": null,
    "name": "Riverbend north, afternoon"
   },
   {
    "id": "b1ea67b2-08f2-4719-8494-c88c38248245",
    "aide": "Mia Torres",
    "name": "Riverbend north, morning"
   },
   {
    "id": "b0d6366a-6479-499b-91f2-9b300224e0e4",
    "aide": null,
    "name": "Riverbend south, afternoon"
   },
   {
    "id": "97125fe3-53f6-4db9-bbcc-1f089600e144",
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
    "id": "abfcb971-8003-41c4-b741-29fe01cb4386",
    "bus": "103",
    "name": "Founders north, afternoon"
   },
   {
    "id": "0d0d0475-e065-441b-b5de-aa147e9db9ee",
    "bus": "103",
    "name": "Founders north, morning"
   },
   {
    "id": "95a8ed05-070f-48d6-9f9d-1f0c2b485e71",
    "bus": "102",
    "name": "Lakeview south, afternoon"
   },
   {
    "id": "850021f5-2fac-4b87-8abc-5859d46a6d0a",
    "bus": "102",
    "name": "Lakeview south, morning"
   },
   {
    "id": "b9cf856a-119a-4274-a79d-2980d4db1edd",
    "bus": "101",
    "name": "Riverbend north, afternoon"
   },
   {
    "id": "b1ea67b2-08f2-4719-8494-c88c38248245",
    "bus": "101",
    "name": "Riverbend north, morning"
   },
   {
    "id": "b0d6366a-6479-499b-91f2-9b300224e0e4",
    "bus": "104",
    "name": "Riverbend south, afternoon"
   },
   {
    "id": "97125fe3-53f6-4db9-bbcc-1f089600e144",
    "bus": "104",
    "name": "Riverbend south, morning"
   }
  ],
  "buses": [
   {
    "id": "568eb144-46b1-46f6-80cc-8115f1fea718",
    "number": "101"
   },
   {
    "id": "c4de3dc3-e50f-4280-88f3-95a8108b7511",
    "number": "102"
   },
   {
    "id": "e276dfaf-b7a8-45ec-bf08-38f70c77dd9e",
    "number": "103"
   },
   {
    "id": "93cf5396-d911-47d4-b4ee-48eab6e8121b",
    "number": "104"
   },
   {
    "id": "5ac869cd-1347-493f-9127-4100be693e0e",
    "number": "105"
   },
   {
    "id": "c3ad4b4e-632b-4a32-b7a0-c7c657875460",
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
    "id": "aeeb688c-2c1c-448b-8f6d-ad6a1aae9a4a",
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
    "id": "2f8da584-a860-428e-966d-a7183788b4f6",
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
    "id": "de8f92bf-2ab6-412e-80dd-beb58032dbb7",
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
 "tr_eligibility_check": {
  "areas": [
   {
    "id": "438cbb03-0950-47e4-8155-7f567baebf97",
    "kind": "Hazardous traffic conditions",
    "name": "Sample Depot Street crossing",
    "counts": true,
    "policy": "Hazardous traffic areas (sample data)",
    "why_not": null
   }
  ],
  "rider": "e46d6d73-4730-4220-b3d1-53cd58f7723f",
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
    "id": "438cbb03-0950-47e4-8155-7f567baebf97",
    "name": "Sample Depot Street crossing"
   },
   "note": "Crossing at Sample Depot Street (sample data)",
   "basis": null,
   "state": "Pause and confirm",
   "detail": null,
   "category": "Hazardous area",
   "distance": 1.3,
   "recorded_at": "2026-12-16T16:28:48.243283+00:00",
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
  "id": "d1e5a82c-bdfd-4e51-ab74-ef460769945e",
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
    "id": "42846fd0-55f3-4a55-967d-2f8142f3463b",
    "name": "Ease the Riverbend north run",
    "note": "Moves its last morning stop to the south run (sample data)",
    "runs": 8,
    "state": "Dry run",
    "created_at": "2026-12-16T16:28:48.432578+00:00",
    "created_by": "Sam Whitfield",
    "planned_on": "2027-01-06",
    "published_runs": 0
   }
  ],
  "can_manage": true,
  "can_publish": true
 },
 "tr_scenario": {
  "id": "42846fd0-55f3-4a55-967d-2f8142f3463b",
  "name": "Ease the Riverbend north run",
  "note": "Moves its last morning stop to the south run (sample data)",
  "open": true,
  "runs": [
   {
    "id": "380dc58b-0ae0-4462-a139-27cb8b589f8d",
    "keep": true,
    "kind": "Same",
    "name": "Founders north, morning",
    "over": true,
    "tier": "9ae6b7bb-9095-4259-95d4-27b3edd63f97",
    "drive": "Not needed",
    "route": "4a84c978-12cb-45ae-83a3-40478683d190",
    "seats": 20,
    "stops": [
     {
      "at": "06:40",
      "name": "Sample Quarry Road at Farm Road 7",
      "stop": "83b6a4c1-eb53-4dfc-bade-e5598078a9c1",
      "riders": 5
     },
     {
      "at": "06:46",
      "name": "Sample Ridge Court",
      "stop": "d1efd23b-3451-4cca-9231-b6caa55da4bb",
      "riders": 6
     },
     {
      "at": "06:52",
      "name": "Sample Creek Road at Mill",
      "stop": "902b906b-05d9-4d2b-a39f-6419c1e5223a",
      "riders": 5
     },
     {
      "at": "06:58",
      "name": "Sample Oak Street at 1st",
      "stop": "75a7af66-e4ed-453f-b1c8-de9e2491b621",
      "riders": 5
     }
    ],
    "campus": "571c76e9-5b6a-4f15-9c3e-4e7f1bebe273",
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
    "id": "d58bac71-0017-4694-af59-1a2081e931fa",
    "keep": true,
    "kind": "Same",
    "name": "Founders north, afternoon",
    "over": true,
    "tier": "9ae6b7bb-9095-4259-95d4-27b3edd63f97",
    "drive": "Not needed",
    "route": "4a84c978-12cb-45ae-83a3-40478683d190",
    "seats": 20,
    "stops": [
     {
      "at": "14:50",
      "name": "Sample Oak Street at 1st",
      "stop": "75a7af66-e4ed-453f-b1c8-de9e2491b621",
      "riders": 5
     },
     {
      "at": "14:56",
      "name": "Sample Creek Road at Mill",
      "stop": "902b906b-05d9-4d2b-a39f-6419c1e5223a",
      "riders": 5
     },
     {
      "at": "15:02",
      "name": "Sample Ridge Court",
      "stop": "d1efd23b-3451-4cca-9231-b6caa55da4bb",
      "riders": 6
     },
     {
      "at": "15:08",
      "name": "Sample Quarry Road at Farm Road 7",
      "stop": "83b6a4c1-eb53-4dfc-bade-e5598078a9c1",
      "riders": 5
     }
    ],
    "campus": "571c76e9-5b6a-4f15-9c3e-4e7f1bebe273",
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
    "id": "4048f37a-d51d-4d90-8f19-1c9e6a86c9a7",
    "keep": true,
    "kind": "Same",
    "name": "Lakeview south, morning",
    "over": false,
    "tier": "73e4a58d-b874-483f-b35b-b9064cdb151e",
    "drive": "Not needed",
    "route": "2855727a-0f55-404a-bd5a-78577a2478af",
    "seats": 71,
    "stops": [
     {
      "at": "08:05",
      "name": "Sample Prairie Lane at County Road 12",
      "stop": "eb36d1e5-fcc0-4269-a83f-1b75c40cc69d",
      "riders": 4
     },
     {
      "at": "08:11",
      "name": "Sample Prairie Lane at Elm",
      "stop": "9742abe4-b485-43f0-9545-b39140283fe4",
      "riders": 4
     },
     {
      "at": "08:17",
      "name": "Sample Depot Street at 9th",
      "stop": "4e926725-f98d-4995-8178-cf284d7941d4",
      "riders": 4
     },
     {
      "at": "08:23",
      "name": "Sample Orchard Way",
      "stop": "bfee7e0c-99dd-4498-b27d-e8384493e3db",
      "riders": 4
     }
    ],
    "campus": "0810a759-8e94-46d8-857b-4de8dd91ab92",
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
    "id": "a4e4d5c7-2436-48dd-9787-8f624762e6d8",
    "keep": true,
    "kind": "Same",
    "name": "Lakeview south, afternoon",
    "over": false,
    "tier": "73e4a58d-b874-483f-b35b-b9064cdb151e",
    "drive": "Not needed",
    "route": "2855727a-0f55-404a-bd5a-78577a2478af",
    "seats": 71,
    "stops": [
     {
      "at": "16:20",
      "name": "Sample Orchard Way",
      "stop": "bfee7e0c-99dd-4498-b27d-e8384493e3db",
      "riders": 4
     },
     {
      "at": "16:26",
      "name": "Sample Depot Street at 9th",
      "stop": "4e926725-f98d-4995-8178-cf284d7941d4",
      "riders": 4
     },
     {
      "at": "16:32",
      "name": "Sample Prairie Lane at Elm",
      "stop": "9742abe4-b485-43f0-9545-b39140283fe4",
      "riders": 4
     },
     {
      "at": "16:38",
      "name": "Sample Prairie Lane at County Road 12",
      "stop": "eb36d1e5-fcc0-4269-a83f-1b75c40cc69d",
      "riders": 4
     }
    ],
    "campus": "0810a759-8e94-46d8-857b-4de8dd91ab92",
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
    "id": "f83f2049-ca35-4ac0-b5a4-5cf20edc5042",
    "keep": true,
    "kind": "Changed",
    "name": "Riverbend north, morning",
    "over": false,
    "tier": "fffabc48-9c5c-4a81-aaf7-504a0c4d723f",
    "drive": "Works",
    "route": "422d2cab-3f08-42af-9dba-df4f2341ab7c",
    "seats": 71,
    "stops": [
     {
      "at": "07:20",
      "name": "Sample Quarry Road at Farm Road 7",
      "stop": "83b6a4c1-eb53-4dfc-bade-e5598078a9c1",
      "riders": 3
     },
     {
      "at": "07:26",
      "name": "Sample Oak Street at 1st",
      "stop": "75a7af66-e4ed-453f-b1c8-de9e2491b621",
      "riders": 4
     },
     {
      "at": "07:32",
      "name": "Sample Oak Street at 4th",
      "stop": "80f3af2f-06ba-4489-96dc-4e0038f60e19",
      "riders": 4
     }
    ],
    "campus": "173e9818-f0be-4a0d-aedc-2f35ccbd7432",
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
    "id": "7f548389-b915-40bc-a722-68a9f94a703b",
    "keep": true,
    "kind": "Changed",
    "name": "Riverbend south, morning",
    "over": false,
    "tier": "fffabc48-9c5c-4a81-aaf7-504a0c4d723f",
    "drive": "Not driven",
    "route": "aaf99e13-53de-47df-8957-14fd8f971561",
    "seats": 47,
    "stops": [
     {
      "at": "07:25",
      "name": "Sample Prairie Lane at County Road 12",
      "stop": "eb36d1e5-fcc0-4269-a83f-1b75c40cc69d",
      "riders": 0
     },
     {
      "at": "07:31",
      "name": "Sample Prairie Lane at Elm",
      "stop": "9742abe4-b485-43f0-9545-b39140283fe4",
      "riders": 0
     },
     {
      "at": "07:37",
      "name": "Sample Orchard Way",
      "stop": "bfee7e0c-99dd-4498-b27d-e8384493e3db",
      "riders": 0
     },
     {
      "at": "07:43",
      "name": "Sample Creek Road at Mill",
      "stop": "902b906b-05d9-4d2b-a39f-6419c1e5223a",
      "riders": 3
     }
    ],
    "campus": "173e9818-f0be-4a0d-aedc-2f35ccbd7432",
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
    "id": "960099fd-59d1-42de-a4e8-48b3e538fd5d",
    "keep": true,
    "kind": "Same",
    "name": "Riverbend north, afternoon",
    "over": false,
    "tier": "fffabc48-9c5c-4a81-aaf7-504a0c4d723f",
    "drive": "Not needed",
    "route": "422d2cab-3f08-42af-9dba-df4f2341ab7c",
    "seats": 71,
    "stops": [
     {
      "at": "15:35",
      "name": "Sample Creek Road at Mill",
      "stop": "902b906b-05d9-4d2b-a39f-6419c1e5223a",
      "riders": 3
     },
     {
      "at": "15:41",
      "name": "Sample Oak Street at 4th",
      "stop": "80f3af2f-06ba-4489-96dc-4e0038f60e19",
      "riders": 4
     },
     {
      "at": "15:47",
      "name": "Sample Oak Street at 1st",
      "stop": "75a7af66-e4ed-453f-b1c8-de9e2491b621",
      "riders": 4
     },
     {
      "at": "15:53",
      "name": "Sample Quarry Road at Farm Road 7",
      "stop": "83b6a4c1-eb53-4dfc-bade-e5598078a9c1",
      "riders": 3
     }
    ],
    "campus": "173e9818-f0be-4a0d-aedc-2f35ccbd7432",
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
    "id": "a3b1b6c7-713a-47b9-8290-b57e2ef8d7bd",
    "keep": true,
    "kind": "Same",
    "name": "Riverbend south, afternoon",
    "over": false,
    "tier": "fffabc48-9c5c-4a81-aaf7-504a0c4d723f",
    "drive": "Not needed",
    "route": "aaf99e13-53de-47df-8957-14fd8f971561",
    "seats": 47,
    "stops": [
     {
      "at": "15:35",
      "name": "Sample Orchard Way",
      "stop": "bfee7e0c-99dd-4498-b27d-e8384493e3db",
      "riders": 0
     },
     {
      "at": "15:41",
      "name": "Sample Prairie Lane at Elm",
      "stop": "9742abe4-b485-43f0-9545-b39140283fe4",
      "riders": 0
     },
     {
      "at": "15:47",
      "name": "Sample Prairie Lane at County Road 12",
      "stop": "eb36d1e5-fcc0-4269-a83f-1b75c40cc69d",
      "riders": 0
     }
    ],
    "campus": "173e9818-f0be-4a0d-aedc-2f35ccbd7432",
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
    "id": "902b906b-05d9-4d2b-a39f-6419c1e5223a",
    "name": "Sample Creek Road at Mill",
    "placed": true
   },
   {
    "id": "4e926725-f98d-4995-8178-cf284d7941d4",
    "name": "Sample Depot Street at 9th",
    "placed": true
   },
   {
    "id": "75a7af66-e4ed-453f-b1c8-de9e2491b621",
    "name": "Sample Oak Street at 1st",
    "placed": true
   },
   {
    "id": "80f3af2f-06ba-4489-96dc-4e0038f60e19",
    "name": "Sample Oak Street at 4th",
    "placed": true
   },
   {
    "id": "bfee7e0c-99dd-4498-b27d-e8384493e3db",
    "name": "Sample Orchard Way",
    "placed": true
   },
   {
    "id": "eb36d1e5-fcc0-4269-a83f-1b75c40cc69d",
    "name": "Sample Prairie Lane at County Road 12",
    "placed": true
   },
   {
    "id": "9742abe4-b485-43f0-9545-b39140283fe4",
    "name": "Sample Prairie Lane at Elm",
    "placed": true
   },
   {
    "id": "83b6a4c1-eb53-4dfc-bade-e5598078a9c1",
    "name": "Sample Quarry Road at Farm Road 7",
    "placed": true
   },
   {
    "id": "d1efd23b-3451-4cca-9231-b6caa55da4bb",
    "name": "Sample Ridge Court",
    "placed": true
   }
  ],
  "tiers": [
   {
    "id": "9ae6b7bb-9095-4259-95d4-27b3edd63f97",
    "name": "Tier 1, high school",
    "campuses": [
     "571c76e9-5b6a-4f15-9c3e-4e7f1bebe273"
    ]
   },
   {
    "id": "fffabc48-9c5c-4a81-aaf7-504a0c4d723f",
    "name": "Tier 2, elementary",
    "campuses": [
     "173e9818-f0be-4a0d-aedc-2f35ccbd7432"
    ]
   },
   {
    "id": "73e4a58d-b874-483f-b35b-b9064cdb151e",
    "name": "Tier 3, middle school",
    "campuses": [
     "0810a759-8e94-46d8-857b-4de8dd91ab92"
    ]
   }
  ],
  "routes": [
   {
    "id": "2855727a-0f55-404a-bd5a-78577a2478af",
    "name": "Route 2, Lakeview south",
    "label": "Route 2, Lakeview south, bus 102, 71 seats"
   },
   {
    "id": "4a84c978-12cb-45ae-83a3-40478683d190",
    "name": "Route 3, Founders north",
    "label": "Route 3, Founders north, bus 103, 20 seats"
   },
   {
    "id": "422d2cab-3f08-42af-9dba-df4f2341ab7c",
    "name": "Route 1, Riverbend north",
    "label": "Route 1, Riverbend north, bus 101, 71 seats"
   },
   {
    "id": "aaf99e13-53de-47df-8957-14fd8f971561",
    "name": "Route 4, Riverbend south",
    "label": "Route 4, Riverbend south, bus 104, 47 seats"
   }
  ],
  "allowed": true,
  "drivers": [
   {
    "id": "4e859866-9595-4eb0-aa07-c1ec3c75bbb8",
    "name": "Devon Marsh"
   },
   {
    "id": "9b8af83d-a81f-45cd-984a-2630f9c33c5e",
    "name": "Hana Kowalski"
   },
   {
    "id": "18332de8-e995-46e2-b92d-d5bcfbc28ca2",
    "name": "Ruth Castillo"
   }
  ],
  "notices": [],
  "campuses": [
   {
    "id": "571c76e9-5b6a-4f15-9c3e-4e7f1bebe273",
    "name": "Founders High (demo)"
   },
   {
    "id": "0810a759-8e94-46d8-857b-4de8dd91ab92",
    "name": "Lakeview Middle (demo)"
   },
   {
    "id": "173e9818-f0be-4a0d-aedc-2f35ccbd7432",
    "name": "Riverbend Elementary (demo)"
   }
  ],
  "copied_at": "2026-12-12T16:28:48.432578+00:00",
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
  "id": "42846fd0-55f3-4a55-967d-2f8142f3463b",
  "name": "Ease the Riverbend north run",
  "state": "Dry run",
  "stages": [
   {
    "runs": 2,
    "campus": "571c76e9-5b6a-4f15-9c3e-4e7f1bebe273",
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
    "campus": "0810a759-8e94-46d8-857b-4de8dd91ab92",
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
    "campus": "173e9818-f0be-4a0d-aedc-2f35ccbd7432",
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
   "campus": "173e9818-f0be-4a0d-aedc-2f35ccbd7432",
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
    "run": "0d0d0475-e065-441b-b5de-aa147e9db9ee",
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
    "run": "b1ea67b2-08f2-4719-8494-c88c38248245",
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
    "run": "97125fe3-53f6-4db9-bbcc-1f089600e144",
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
    "run": "850021f5-2fac-4b87-8abc-5859d46a6d0a",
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
    "run": "abfcb971-8003-41c4-b741-29fe01cb4386",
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
    "run": "b9cf856a-119a-4274-a79d-2980d4db1edd",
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
    "run": "b0d6366a-6479-499b-91f2-9b300224e0e4",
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
    "run": "95a8ed05-070f-48d6-9f9d-1f0c2b485e71",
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
    "vehicle": "568eb144-46b1-46f6-80cc-8115f1fea718",
    "speed_mph": null
   },
   {
    "at": "2026-12-15T13:20:00+00:00",
    "bus": "104",
    "lat": 30.977333,
    "lng": -96.979333,
    "vehicle": "93cf5396-d911-47d4-b4ee-48eab6e8121b",
    "speed_mph": null
   }
  ],
  "units": [
   {
    "bus": "101",
    "unit": null,
    "vehicle": "568eb144-46b1-46f6-80cc-8115f1fea718"
   },
   {
    "bus": "102",
    "unit": null,
    "vehicle": "c4de3dc3-e50f-4280-88f3-95a8108b7511"
   },
   {
    "bus": "103",
    "unit": null,
    "vehicle": "e276dfaf-b7a8-45ec-bf08-38f70c77dd9e"
   },
   {
    "bus": "104",
    "unit": null,
    "vehicle": "93cf5396-d911-47d4-b4ee-48eab6e8121b"
   },
   {
    "bus": "105",
    "unit": null,
    "vehicle": "5ac869cd-1347-493f-9127-4100be693e0e"
   },
   {
    "bus": "A1",
    "unit": null,
    "vehicle": "c3ad4b4e-632b-4a32-b7a0-c7c657875460"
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
  "run": "0d0d0475-e065-441b-b5de-aa147e9db9ee",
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
