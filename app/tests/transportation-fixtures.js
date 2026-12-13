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
    "id": "03062b14-4950-457a-97f7-ae08770645b8",
    "name": "Mateo Singh",
    "grade": "6",
    "campus": "11c4c334-354a-4fe3-937e-3448f2c0e6a7",
    "review": "Student Records moved this rider to another campus. The old runs ended. Assign a run for the new campus.",
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "9bf2e22a-6850-4acf-b706-1f3bbf629740",
    "name": "Abel Meyer",
    "grade": "3",
    "campus": "184606d0-dacd-4652-a2ba-229baa86bea5",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "33088ec6-8b9f-4375-9dd3-a33658f920b8",
     "assignment": "25a428fe-93e5-492e-9c01-ee625f6d9d15"
    },
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": {
     "asks": null,
     "cite": null,
     "note": "Seat available on the run (sample data)",
     "basis": "Local decision; not claimed for state funding (sample data)",
     "state": "Confirmed",
     "category": "District choice",
     "citation": null,
     "distance": 1.5,
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-23T21:53:03.911049+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "f39a5242-3fc2-4985-b1df-e90fa79244ab",
     "assignment": "17683772-4516-4b35-8bbb-1b17d56f2368"
    }
   },
   {
    "id": "cab808f3-c2f5-40af-bf75-a991ef856b2e",
    "name": "Amara Santos",
    "grade": "K",
    "campus": "184606d0-dacd-4652-a2ba-229baa86bea5",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "c5bf7e19-f9f0-4af3-907f-01c47d85c9f3",
    "name": "Ana Patel",
    "grade": "12",
    "campus": "06de66e0-8abb-4cf3-a73e-7f31e36afadd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "f170a082-2708-4de9-81ce-d929a5e69779",
     "assignment": "c7322dda-22fd-420d-9340-8d945a1d02e6"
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
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "22a8e9ee-78c5-45ce-beb3-018a045264a9",
     "assignment": "25f208fe-d960-4405-a103-6f9e19372014"
    }
   },
   {
    "id": "53253257-c938-4caf-8ff1-bee522de8231",
    "name": "Ava Morales",
    "grade": "12",
    "campus": "06de66e0-8abb-4cf3-a73e-7f31e36afadd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "f170a082-2708-4de9-81ce-d929a5e69779",
     "assignment": "a271ff77-3af8-4df2-b8ac-a988fbb74b0e"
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
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-13T21:53:03.911049+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "22a8e9ee-78c5-45ce-beb3-018a045264a9",
     "assignment": "46d7ec57-4789-4673-9a69-85fb81a7d93d"
    }
   },
   {
    "id": "371a41ad-01c7-4016-b375-d561454325d0",
    "name": "Ben Lopez",
    "grade": "10",
    "campus": "06de66e0-8abb-4cf3-a73e-7f31e36afadd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "f170a082-2708-4de9-81ce-d929a5e69779",
     "assignment": "ff2937be-bcda-4006-b8a9-5733cc425a5c"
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
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-13T21:53:03.911049+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "22a8e9ee-78c5-45ce-beb3-018a045264a9",
     "assignment": "1bb42f08-9264-4016-98fc-cb2b1906e961"
    }
   },
   {
    "id": "4bf477a3-c736-46c6-9498-0037d80a5394",
    "name": "Caleb Reyes",
    "grade": "10",
    "campus": "06de66e0-8abb-4cf3-a73e-7f31e36afadd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "f170a082-2708-4de9-81ce-d929a5e69779",
     "assignment": "ddf484bb-8b5a-4952-8ca3-9316d43975d9"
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
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "22a8e9ee-78c5-45ce-beb3-018a045264a9",
     "assignment": "18215830-8783-4f4f-b772-5887fff7dddd"
    }
   },
   {
    "id": "04945d6e-86e6-49b1-86d5-c0fc39fd7769",
    "name": "Clara Nguyen",
    "grade": "10",
    "campus": "06de66e0-8abb-4cf3-a73e-7f31e36afadd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "f170a082-2708-4de9-81ce-d929a5e69779",
     "assignment": "c170f6d2-bd79-435f-8e95-7194d3062cc9"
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
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "22a8e9ee-78c5-45ce-beb3-018a045264a9",
     "assignment": "2289492c-b727-427d-b917-686ca3a27396"
    }
   },
   {
    "id": "0c59fde6-9616-4b57-9983-d73f21c219ef",
    "name": "Cole Brooks",
    "grade": "K",
    "campus": "184606d0-dacd-4652-a2ba-229baa86bea5",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "33088ec6-8b9f-4375-9dd3-a33658f920b8",
     "assignment": "fcc8fcd8-46de-4c15-a56c-a0b07f839cfa"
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
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "f39a5242-3fc2-4985-b1df-e90fa79244ab",
     "assignment": "c2cf03c4-641c-42d3-9dff-6a07b7d0b30c"
    }
   },
   {
    "id": "4654fe86-5270-418a-a01d-14541aade33f",
    "name": "Daisy Ibarra",
    "grade": "7",
    "campus": "11c4c334-354a-4fe3-937e-3448f2c0e6a7",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "a6fe2e20-fe3a-4e32-b690-18b81ba22d8d",
     "assignment": "ac843255-47bd-489c-a7a1-11ca1ed83a7c"
    },
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": {
     "asks": null,
     "cite": null,
     "note": "Seat available on the run (sample data)",
     "basis": "Local decision; not claimed for state funding (sample data)",
     "state": "Confirmed",
     "category": "District choice",
     "citation": null,
     "distance": 1.5,
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-23T21:53:03.911049+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "1c0b0170-eddd-4b5c-aa72-2a84a9d6766b",
     "assignment": "968dc44a-bff1-4081-9f6e-23633ea3e27a"
    }
   },
   {
    "id": "34568bcf-8b13-4e70-8c3c-e2cf698811bd",
    "name": "Dean Kim",
    "grade": "3",
    "campus": "184606d0-dacd-4652-a2ba-229baa86bea5",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "33088ec6-8b9f-4375-9dd3-a33658f920b8",
     "assignment": "4beda045-c617-47df-acf0-85419575aab0"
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
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "f39a5242-3fc2-4985-b1df-e90fa79244ab",
     "assignment": "362d29b0-f3d1-47da-93bf-8a5f6d309f3e"
    }
   },
   {
    "id": "18c3f4f1-71dd-468b-bbf8-21a2400b085e",
    "name": "Elena Harper",
    "grade": "12",
    "campus": "06de66e0-8abb-4cf3-a73e-7f31e36afadd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "f170a082-2708-4de9-81ce-d929a5e69779",
     "assignment": "4e87ac1a-6872-4289-9da8-b5deca9fafb2"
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
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-13T21:53:03.911049+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "22a8e9ee-78c5-45ce-beb3-018a045264a9",
     "assignment": "171d80cf-a152-499f-bfbc-22e893c4e16c"
    }
   },
   {
    "id": "850947bb-d7d4-422a-b999-078700a4151f",
    "name": "Elena Tran",
    "grade": "10",
    "campus": "06de66e0-8abb-4cf3-a73e-7f31e36afadd",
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
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-18T21:53:03.911049+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "93c437ae-3d89-4fd9-8df9-1eea9661ebb9",
    "name": "Eli Rivera",
    "grade": "K",
    "campus": "184606d0-dacd-4652-a2ba-229baa86bea5",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "069c3074-ad28-4874-aa7c-daa7dafd1ffd",
    "name": "Esme Harper",
    "grade": "K",
    "campus": "184606d0-dacd-4652-a2ba-229baa86bea5",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "33088ec6-8b9f-4375-9dd3-a33658f920b8",
     "assignment": "85329c9f-ce92-41c2-bd32-83c3e880f8e3"
    },
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": {
     "asks": null,
     "cite": null,
     "note": "Seat available on the run (sample data)",
     "basis": "Local decision; not claimed for state funding (sample data)",
     "state": "Confirmed",
     "category": "District choice",
     "citation": null,
     "distance": 1.3,
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-23T21:53:03.911049+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "f39a5242-3fc2-4985-b1df-e90fa79244ab",
     "assignment": "4688749c-bf50-4717-a5ad-f7215eb4d8a9"
    }
   },
   {
    "id": "bcc4397a-5a5c-4ba1-b80c-12b043799649",
    "name": "Ezra Flores",
    "grade": "6",
    "campus": "11c4c334-354a-4fe3-937e-3448f2c0e6a7",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "a6fe2e20-fe3a-4e32-b690-18b81ba22d8d",
     "assignment": "6bdc6318-96d2-4a79-b11a-fed152444eb4"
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
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-13T21:53:03.911049+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "1c0b0170-eddd-4b5c-aa72-2a84a9d6766b",
     "assignment": "9e4bd8c3-b19e-4a86-9de7-02925b8394e0"
    }
   },
   {
    "id": "82b6d79a-0614-4a22-bb6c-d743497d0a4f",
    "name": "Finn Brooks",
    "grade": "12",
    "campus": "06de66e0-8abb-4cf3-a73e-7f31e36afadd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "f170a082-2708-4de9-81ce-d929a5e69779",
     "assignment": "bc799eb3-ff21-4292-b120-2815453f99b7"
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
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "22a8e9ee-78c5-45ce-beb3-018a045264a9",
     "assignment": "0317c3dc-c49d-48d1-b42d-36d8db47e247"
    }
   },
   {
    "id": "4f2c7bfc-fee2-4c22-9329-691cea6bc85c",
    "name": "Grant Reyes",
    "grade": "7",
    "campus": "11c4c334-354a-4fe3-937e-3448f2c0e6a7",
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
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-18T21:53:03.911049+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "762f5951-e588-4897-a6cf-f8952db7ce38",
    "name": "Hazel Greene",
    "grade": "6",
    "campus": "11c4c334-354a-4fe3-937e-3448f2c0e6a7",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "a6fe2e20-fe3a-4e32-b690-18b81ba22d8d",
     "assignment": "1a4decb8-21b8-4f87-86c0-7dbc39e7ab3a"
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
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "1c0b0170-eddd-4b5c-aa72-2a84a9d6766b",
     "assignment": "d6151eec-cfb5-4d1d-aa1f-d6c2983b903d"
    }
   },
   {
    "id": "06223add-ab58-4516-bf16-f5655eff532a",
    "name": "Hugo Wright",
    "grade": "3",
    "campus": "184606d0-dacd-4652-a2ba-229baa86bea5",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "d4e1c71d-5d4a-4112-9325-555b8d32bc9e",
    "name": "Idris Singh",
    "grade": "7",
    "campus": "11c4c334-354a-4fe3-937e-3448f2c0e6a7",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "0e5ae89a-88a8-4456-bf3a-1117a09dab27",
    "name": "Iris Alvarez",
    "grade": "6",
    "campus": "11c4c334-354a-4fe3-937e-3448f2c0e6a7",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "a6fe2e20-fe3a-4e32-b690-18b81ba22d8d",
     "assignment": "23b819e5-2e3b-4d1b-9865-c0c343492b27"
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
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "1c0b0170-eddd-4b5c-aa72-2a84a9d6766b",
     "assignment": "28c2a49c-f64a-43d1-8685-13666b1a99d2"
    }
   },
   {
    "id": "afc4b5b2-4b7a-4ae7-a83d-45e1066b326b",
    "name": "Ivy Mensah",
    "grade": "12",
    "campus": "06de66e0-8abb-4cf3-a73e-7f31e36afadd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "f170a082-2708-4de9-81ce-d929a5e69779",
     "assignment": "ff760996-3265-4b95-9dea-012609a8dfb7"
    },
    "campus_name": "Founders High (demo)",
    "eligibility": {
     "asks": null,
     "cite": null,
     "note": "Seat available on the run (sample data)",
     "basis": "Local decision; not claimed for state funding (sample data)",
     "state": "Confirmed",
     "category": "District choice",
     "citation": null,
     "distance": 1.5,
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-23T21:53:03.911049+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "22a8e9ee-78c5-45ce-beb3-018a045264a9",
     "assignment": "0f8db76b-228b-487f-ab8c-7992ff421445"
    }
   },
   {
    "id": "6b5aa9a1-e660-4c2a-845f-aaabfec54889",
    "name": "Jay Chen",
    "grade": "7",
    "campus": "11c4c334-354a-4fe3-937e-3448f2c0e6a7",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "a6fe2e20-fe3a-4e32-b690-18b81ba22d8d",
     "assignment": "3e52ba4a-e54c-4dbe-85f3-fff746883eeb"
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
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "1c0b0170-eddd-4b5c-aa72-2a84a9d6766b",
     "assignment": "dcffee5c-217a-4291-9a65-1ddfd6a46a8f"
    }
   },
   {
    "id": "b372e855-21b5-46a9-832f-e2e21d356e23",
    "name": "Jonah Lindqvist",
    "grade": "6",
    "campus": "11c4c334-354a-4fe3-937e-3448f2c0e6a7",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "a6fe2e20-fe3a-4e32-b690-18b81ba22d8d",
     "assignment": "8ee33f7f-06b8-4f71-922b-f9e2afb51ccf"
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
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "1c0b0170-eddd-4b5c-aa72-2a84a9d6766b",
     "assignment": "04ab72ac-ed3d-46a1-ae8e-692e39082eaa"
    }
   },
   {
    "id": "a0eda818-14e8-4ea6-9c72-eb00d48be2b4",
    "name": "Jude Meyer",
    "grade": "10",
    "campus": "06de66e0-8abb-4cf3-a73e-7f31e36afadd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "f170a082-2708-4de9-81ce-d929a5e69779",
     "assignment": "efaf5d6a-6d23-4414-bda3-dec14bf97972"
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
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "22a8e9ee-78c5-45ce-beb3-018a045264a9",
     "assignment": "ccfa41e6-c852-4e18-a3a5-df899051be11"
    }
   },
   {
    "id": "41a9eb76-71e5-49e4-a019-00ceeddc3fe4",
    "name": "June Okoye",
    "grade": "K",
    "campus": "184606d0-dacd-4652-a2ba-229baa86bea5",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "33088ec6-8b9f-4375-9dd3-a33658f920b8",
     "assignment": "b25fbeb0-0a85-4a09-bf6d-a5849cd9a4c7"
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
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "f39a5242-3fc2-4985-b1df-e90fa79244ab",
     "assignment": "df7e4902-acaf-4f6c-9e44-283e60fd4c88"
    }
   },
   {
    "id": "174d8e04-7768-4aa6-af7b-5370adeac612",
    "name": "Kira Nguyen",
    "grade": "3",
    "campus": "184606d0-dacd-4652-a2ba-229baa86bea5",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "33088ec6-8b9f-4375-9dd3-a33658f920b8",
     "assignment": "c2451c81-e7c3-4db4-9fb0-2c5a0f15bfd4"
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
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-13T21:53:03.911049+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "f39a5242-3fc2-4985-b1df-e90fa79244ab",
     "assignment": "5ad40035-12bd-4355-b953-13a517210d64"
    }
   },
   {
    "id": "3a1d9775-d71e-4c12-9084-de29fceb82a8",
    "name": "Kofi Novak",
    "grade": "7",
    "campus": "11c4c334-354a-4fe3-937e-3448f2c0e6a7",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "a6fe2e20-fe3a-4e32-b690-18b81ba22d8d",
     "assignment": "17bff6ee-c27f-4954-985e-8045947ba8a0"
    },
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": {
     "asks": null,
     "cite": null,
     "note": "Seat available on the run (sample data)",
     "basis": "Local decision; not claimed for state funding (sample data)",
     "state": "Confirmed",
     "category": "District choice",
     "citation": null,
     "distance": 1.7,
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-23T21:53:03.911049+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "1c0b0170-eddd-4b5c-aa72-2a84a9d6766b",
     "assignment": "00f244ab-86f7-4375-9ecf-2412087a3044"
    }
   },
   {
    "id": "f5222c9a-882b-49e2-a492-c7285a8f8499",
    "name": "Lena Ibarra",
    "grade": "3",
    "campus": "184606d0-dacd-4652-a2ba-229baa86bea5",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "33088ec6-8b9f-4375-9dd3-a33658f920b8",
     "assignment": "5bfd3447-3c77-4016-bf51-e5d9f7fd0e38"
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
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-13T21:53:03.911049+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "f39a5242-3fc2-4985-b1df-e90fa79244ab",
     "assignment": "4386cd92-70cb-4266-bc3c-93e6e83c6a49"
    }
   },
   {
    "id": "9b04a1aa-4049-489e-9cf3-1affe6159513",
    "name": "Leo Hughes",
    "grade": "6",
    "campus": "11c4c334-354a-4fe3-937e-3448f2c0e6a7",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "a6fe2e20-fe3a-4e32-b690-18b81ba22d8d",
     "assignment": "44f87a82-fcc8-498c-8636-7987a4b4e311"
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
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-13T21:53:03.911049+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "1c0b0170-eddd-4b5c-aa72-2a84a9d6766b",
     "assignment": "4f5b0f4e-7320-45c9-8ea7-e2cb2e004bd9"
    }
   },
   {
    "id": "b9b1428d-b3c4-4cd7-af6e-7b90f0b4e1f5",
    "name": "Liam Wright",
    "grade": "12",
    "campus": "06de66e0-8abb-4cf3-a73e-7f31e36afadd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Founders High (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "b6a0089d-6838-4836-8395-57f0da61b85d",
    "name": "Lucy Schmidt",
    "grade": "10",
    "campus": "06de66e0-8abb-4cf3-a73e-7f31e36afadd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "f170a082-2708-4de9-81ce-d929a5e69779",
     "assignment": "c8c646e6-8f34-4c58-ad14-8f592bf71d96"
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
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "22a8e9ee-78c5-45ce-beb3-018a045264a9",
     "assignment": "53a850be-5b90-4d63-9802-2478001a6a47"
    }
   },
   {
    "id": "40b0f3ed-8a79-46ee-908c-8faa63721df0",
    "name": "Luke Walsh",
    "grade": "12",
    "campus": "06de66e0-8abb-4cf3-a73e-7f31e36afadd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Founders High (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "64069e5a-5f7f-47a8-a6f6-de45a89c022a",
    "name": "Maya Santos",
    "grade": "12",
    "campus": "06de66e0-8abb-4cf3-a73e-7f31e36afadd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "f170a082-2708-4de9-81ce-d929a5e69779",
     "assignment": "8c823d8f-7590-4dfc-a9d3-a9925c22cfb7"
    },
    "campus_name": "Founders High (demo)",
    "eligibility": {
     "asks": null,
     "cite": null,
     "note": "Seat available on the run (sample data)",
     "basis": "Local decision; not claimed for state funding (sample data)",
     "state": "Confirmed",
     "category": "District choice",
     "citation": null,
     "distance": 1.1,
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-23T21:53:03.911049+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "22a8e9ee-78c5-45ce-beb3-018a045264a9",
     "assignment": "8671246d-aa3c-4f6b-ac1c-28fa41de0ad2"
    }
   },
   {
    "id": "27008ee8-3fe8-4a38-aa37-edee069f8b9e",
    "name": "Mia Rivera",
    "grade": "3",
    "campus": "184606d0-dacd-4652-a2ba-229baa86bea5",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "9681779d-f243-4b75-a858-65a598b28313",
    "name": "Miles Haddad",
    "grade": "6",
    "campus": "11c4c334-354a-4fe3-937e-3448f2c0e6a7",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "a6fe2e20-fe3a-4e32-b690-18b81ba22d8d",
     "assignment": "0c7beaab-5090-4a81-b18c-32d238eff7d1"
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
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "1c0b0170-eddd-4b5c-aa72-2a84a9d6766b",
     "assignment": "5cb83e79-7fee-44d1-9f55-604a025a7504"
    }
   },
   {
    "id": "fee4eafe-5dca-410b-ab76-3fb35ec2f6b1",
    "name": "Miles Kim",
    "grade": "10",
    "campus": "06de66e0-8abb-4cf3-a73e-7f31e36afadd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "f170a082-2708-4de9-81ce-d929a5e69779",
     "assignment": "2008514e-da8f-4d8b-be1e-8deefab57a3b"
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
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "22a8e9ee-78c5-45ce-beb3-018a045264a9",
     "assignment": "6cadb6b6-3e2d-48bd-9de9-cd264d5ea939"
    }
   },
   {
    "id": "71114c7b-6e71-485f-b5fa-e638d1c569ef",
    "name": "Mina Khan",
    "grade": "7",
    "campus": "11c4c334-354a-4fe3-937e-3448f2c0e6a7",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "a6fe2e20-fe3a-4e32-b690-18b81ba22d8d",
     "assignment": "3a84b225-2c5e-48d9-9997-9fd2ec716e0e"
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
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "1c0b0170-eddd-4b5c-aa72-2a84a9d6766b",
     "assignment": "61e8729d-f6fd-4e98-8202-859b36915803"
    }
   },
   {
    "id": "cf0f2f83-540b-4132-8126-8ae29aa2b182",
    "name": "Mina Mensah",
    "grade": "3",
    "campus": "184606d0-dacd-4652-a2ba-229baa86bea5",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "33088ec6-8b9f-4375-9dd3-a33658f920b8",
     "assignment": "f31a5864-e18c-4236-8053-56dcbfc5936f"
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
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "f39a5242-3fc2-4985-b1df-e90fa79244ab",
     "assignment": "43d85b0e-c819-4a21-9e1f-b7035b57db03"
    }
   },
   {
    "id": "6e5d552b-895e-4741-9820-4915f2c2973f",
    "name": "Naomi Ortega",
    "grade": "K",
    "campus": "184606d0-dacd-4652-a2ba-229baa86bea5",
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
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-18T21:53:03.911049+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "255a002a-103c-419d-b1d2-8237a04ac460",
    "name": "Nico Dawson",
    "grade": "7",
    "campus": "11c4c334-354a-4fe3-937e-3448f2c0e6a7",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "a6fe2e20-fe3a-4e32-b690-18b81ba22d8d",
     "assignment": "f47f0d0d-7c6c-4944-ab70-33442bd62c97"
    },
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": {
     "asks": null,
     "cite": null,
     "note": "Seat available on the run (sample data)",
     "basis": "Local decision; not claimed for state funding (sample data)",
     "state": "Confirmed",
     "category": "District choice",
     "citation": null,
     "distance": 1.3,
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-23T21:53:03.911049+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "1c0b0170-eddd-4b5c-aa72-2a84a9d6766b",
     "assignment": "5bb2ad71-cb84-45a5-8fdf-2bff5cc135ad"
    }
   },
   {
    "id": "f8501647-33ce-4cea-9ef2-b68dc74db253",
    "name": "Nina Castillo",
    "grade": "10",
    "campus": "06de66e0-8abb-4cf3-a73e-7f31e36afadd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "f170a082-2708-4de9-81ce-d929a5e69779",
     "assignment": "54a9bf93-0183-4c67-b91a-d8fe894f88ba"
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
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-13T21:53:03.911049+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "22a8e9ee-78c5-45ce-beb3-018a045264a9",
     "assignment": "48a51a0f-b967-4205-bdde-9ff3b6bf996b"
    }
   },
   {
    "id": "90bd2f3d-af2b-4a59-92ac-6af1357f2f9d",
    "name": "Noah Bennett",
    "grade": "12",
    "campus": "06de66e0-8abb-4cf3-a73e-7f31e36afadd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "f170a082-2708-4de9-81ce-d929a5e69779",
     "assignment": "9b20b9a3-b156-4e62-b046-b4a917639210"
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
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "22a8e9ee-78c5-45ce-beb3-018a045264a9",
     "assignment": "04aabf26-a402-4a79-a692-519917639969"
    }
   },
   {
    "id": "a7373db7-1eda-485d-b753-26ae76b40264",
    "name": "Nora Okafor",
    "grade": "6",
    "campus": "11c4c334-354a-4fe3-937e-3448f2c0e6a7",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "a6fe2e20-fe3a-4e32-b690-18b81ba22d8d",
     "assignment": "ab93ac8c-1f5e-4025-b278-2db0dbc7f523"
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
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "1c0b0170-eddd-4b5c-aa72-2a84a9d6766b",
     "assignment": "cdd2dd0a-5a98-4be5-9879-57a602968a77"
    }
   },
   {
    "id": "9bf049ce-c8a8-4387-872f-354e6b769acd",
    "name": "Omar Novak",
    "grade": "10",
    "campus": "06de66e0-8abb-4cf3-a73e-7f31e36afadd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "f170a082-2708-4de9-81ce-d929a5e69779",
     "assignment": "8c61c4fc-ec0b-459b-8b09-7131effcf3ed"
    },
    "campus_name": "Founders High (demo)",
    "eligibility": {
     "asks": null,
     "cite": null,
     "note": "Seat available on the run (sample data)",
     "basis": "Local decision; not claimed for state funding (sample data)",
     "state": "Confirmed",
     "category": "District choice",
     "citation": null,
     "distance": 1.7,
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-23T21:53:03.911049+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "22a8e9ee-78c5-45ce-beb3-018a045264a9",
     "assignment": "2ee7a634-ff08-4d11-b1d5-d9633f517944"
    }
   },
   {
    "id": "6b928c84-7bb5-49e5-8e98-c5356af33bc8",
    "name": "Opal Morales",
    "grade": "3",
    "campus": "184606d0-dacd-4652-a2ba-229baa86bea5",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "33088ec6-8b9f-4375-9dd3-a33658f920b8",
     "assignment": "4c906654-4b3d-44f8-9079-576aee1ac435"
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
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "f39a5242-3fc2-4985-b1df-e90fa79244ab",
     "assignment": "b401e390-12bb-4b37-9654-af75b1570605"
    }
   },
   {
    "id": "60887d5b-6ca7-4703-86d9-65fafcf459b7",
    "name": "Owen Pham",
    "grade": "12",
    "campus": "06de66e0-8abb-4cf3-a73e-7f31e36afadd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "f170a082-2708-4de9-81ce-d929a5e69779",
     "assignment": "af0229f4-8470-45e7-9d36-7739cf73bd22"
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
     "recorded_at": "2026-12-13T21:53:03.911049+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-13T21:53:03.911049+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "22a8e9ee-78c5-45ce-beb3-018a045264a9",
     "assignment": "7a94bb17-0d26-400d-9442-e2da82d71de0"
    }
   }
  ],
  "sample": true,
  "allowed": true,
  "campuses": [
   {
    "id": "06de66e0-8abb-4cf3-a73e-7f31e36afadd",
    "name": "Founders High (demo)"
   },
   {
    "id": "11c4c334-354a-4fe3-937e-3448f2c0e6a7",
    "name": "Lakeview Middle (demo)"
   },
   {
    "id": "184606d0-dacd-4652-a2ba-229baa86bea5",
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
    "id": "08879be8-cde4-47b9-bfa3-bbdb2e7c2412",
    "lat": 31.036,
    "lng": -96.996,
    "name": "Sample Creek Road at Mill",
    "runs": 4,
    "active": true,
    "description": "Gravel pull-off on the east side"
   },
   {
    "id": "9955e4fc-440c-4754-9804-3fb1fc4aaefa",
    "lat": 30.959,
    "lng": -97.012,
    "name": "Sample Depot Street at 9th",
    "runs": 2,
    "active": true,
    "description": "Across from the feed store"
   },
   {
    "id": "8d26a38e-d743-4051-90ce-03fd129983bf",
    "lat": 31.024,
    "lng": -97.031,
    "name": "Sample Oak Street at 1st",
    "runs": 4,
    "active": true,
    "description": "Corner by the mailbox cluster"
   },
   {
    "id": "e6ea3759-81df-47e6-98d4-fb1850fd3f53",
    "lat": 31.021,
    "lng": -97.018,
    "name": "Sample Oak Street at 4th",
    "runs": 2,
    "active": true,
    "description": "In front of the park gate"
   },
   {
    "id": "cb4bd531-b296-4dfa-8cc9-0f60b8631de2",
    "lat": 30.967,
    "lng": -97.029,
    "name": "Sample Orchard Way",
    "runs": 4,
    "active": true,
    "description": "Entrance to the apartments"
   },
   {
    "id": "b7db2439-9eab-49c0-a2bd-fe2a5e96339d",
    "lat": 30.972,
    "lng": -96.959,
    "name": "Sample Prairie Lane at County Road 12",
    "runs": 4,
    "active": true,
    "description": "By the green cattle gate"
   },
   {
    "id": "d7529fbd-4fff-4ae3-8d31-f6ff902ea7fb",
    "lat": 30.981,
    "lng": -96.973,
    "name": "Sample Prairie Lane at Elm",
    "runs": 4,
    "active": true,
    "description": "Bus shelter"
   },
   {
    "id": "4a3adbab-80c7-42a6-b382-8ceb1957195c",
    "lat": 31.058,
    "lng": -97.044,
    "name": "Sample Quarry Road at Farm Road 7",
    "runs": 4,
    "active": true,
    "description": "Wide shoulder, north side"
   },
   {
    "id": "198387c3-7d10-4c50-9dca-34bb7f938b68",
    "lat": 31.047,
    "lng": -96.981,
    "name": "Sample Ridge Court",
    "runs": 2,
    "active": true,
    "description": "End of the cul-de-sac"
   }
  ],
  "tiers": [
   {
    "id": "dfd89787-b2d0-4da3-b622-3f727326cb5b",
    "name": "Tier 1, high school",
    "note": null,
    "campuses": [
     "06de66e0-8abb-4cf3-a73e-7f31e36afadd"
    ],
    "bells_from": "Entered by Transportation. Campus bell schedules are not in the system yet.",
    "campus_names": [
     "Founders High (demo)"
    ],
    "morning_bell": "07:25",
    "afternoon_bell": "14:35"
   },
   {
    "id": "29981e64-47ad-45dc-965a-202ba172b91d",
    "name": "Tier 2, elementary",
    "note": null,
    "campuses": [
     "184606d0-dacd-4652-a2ba-229baa86bea5"
    ],
    "bells_from": "Entered by Transportation. Campus bell schedules are not in the system yet.",
    "campus_names": [
     "Riverbend Elementary (demo)"
    ],
    "morning_bell": "08:05",
    "afternoon_bell": "15:20"
   },
   {
    "id": "e3acdfb4-7f46-4bb0-a675-2fef4684c6fa",
    "name": "Tier 3, middle school",
    "note": null,
    "campuses": [
     "11c4c334-354a-4fe3-937e-3448f2c0e6a7"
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
    "id": "5a71ded2-0306-4e7b-b440-8e977d4848fa",
    "name": "Central bus barn"
   },
   {
    "id": "feb726e0-aa3d-4492-9a0f-27ee30414b1c",
    "name": "North lot"
   }
  ],
  "routes": [
   {
    "id": "b1ac3d59-03a2-4124-9ae4-3a8b02cf09d1",
    "name": "Route 2, Lakeview south",
    "runs": [
     {
      "id": "a6fe2e20-fe3a-4e32-b690-18b81ba22d8d",
      "name": "Lakeview south, morning",
      "over": false,
      "tier": "e3acdfb4-7f46-4bb0-a675-2fef4684c6fa",
      "seats": 71,
      "stops": [
       {
        "at": "08:05",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "b7db2439-9eab-49c0-a2bd-fe2a5e96339d"
       },
       {
        "at": "08:11",
        "name": "Sample Prairie Lane at Elm",
        "stop": "d7529fbd-4fff-4ae3-8d31-f6ff902ea7fb"
       },
       {
        "at": "08:17",
        "name": "Sample Depot Street at 9th",
        "stop": "9955e4fc-440c-4754-9804-3fb1fc4aaefa"
       },
       {
        "at": "08:23",
        "name": "Sample Orchard Way",
        "stop": "cb4bd531-b296-4dfa-8cc9-0f60b8631de2"
       }
      ],
      "active": true,
      "campus": "11c4c334-354a-4fe3-937e-3448f2c0e6a7",
      "riders": 16,
      "direction": "To school",
      "tier_name": "Tier 3, middle school",
      "campus_name": "Lakeview Middle (demo)"
     },
     {
      "id": "1c0b0170-eddd-4b5c-aa72-2a84a9d6766b",
      "name": "Lakeview south, afternoon",
      "over": false,
      "tier": "e3acdfb4-7f46-4bb0-a675-2fef4684c6fa",
      "seats": 71,
      "stops": [
       {
        "at": "16:20",
        "name": "Sample Orchard Way",
        "stop": "cb4bd531-b296-4dfa-8cc9-0f60b8631de2"
       },
       {
        "at": "16:26",
        "name": "Sample Depot Street at 9th",
        "stop": "9955e4fc-440c-4754-9804-3fb1fc4aaefa"
       },
       {
        "at": "16:32",
        "name": "Sample Prairie Lane at Elm",
        "stop": "d7529fbd-4fff-4ae3-8d31-f6ff902ea7fb"
       },
       {
        "at": "16:38",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "b7db2439-9eab-49c0-a2bd-fe2a5e96339d"
       }
      ],
      "active": true,
      "campus": "11c4c334-354a-4fe3-937e-3448f2c0e6a7",
      "riders": 16,
      "direction": "From school",
      "tier_name": "Tier 3, middle school",
      "campus_name": "Lakeview Middle (demo)"
     }
    ],
    "depot": "5a71ded2-0306-4e7b-b440-8e977d4848fa",
    "seats": 71,
    "active": true,
    "driver": "48837671-07b8-40c7-80bd-9536de22ab84",
    "vehicle": "dc99b8d6-24e0-49c1-aa2e-3189162435ba",
    "depot_name": "Central bus barn",
    "driver_name": "Devon Marsh",
    "vehicle_number": "102"
   },
   {
    "id": "84015a38-f7b6-435f-b91f-71f76c703aef",
    "name": "Route 3, Founders north",
    "runs": [
     {
      "id": "f170a082-2708-4de9-81ce-d929a5e69779",
      "name": "Founders north, morning",
      "over": true,
      "tier": "dfd89787-b2d0-4da3-b622-3f727326cb5b",
      "seats": 20,
      "stops": [
       {
        "at": "06:40",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "4a3adbab-80c7-42a6-b382-8ceb1957195c"
       },
       {
        "at": "06:46",
        "name": "Sample Ridge Court",
        "stop": "198387c3-7d10-4c50-9dca-34bb7f938b68"
       },
       {
        "at": "06:52",
        "name": "Sample Creek Road at Mill",
        "stop": "08879be8-cde4-47b9-bfa3-bbdb2e7c2412"
       },
       {
        "at": "06:58",
        "name": "Sample Oak Street at 1st",
        "stop": "8d26a38e-d743-4051-90ce-03fd129983bf"
       }
      ],
      "active": true,
      "campus": "06de66e0-8abb-4cf3-a73e-7f31e36afadd",
      "riders": 21,
      "direction": "To school",
      "tier_name": "Tier 1, high school",
      "campus_name": "Founders High (demo)"
     },
     {
      "id": "22a8e9ee-78c5-45ce-beb3-018a045264a9",
      "name": "Founders north, afternoon",
      "over": true,
      "tier": "dfd89787-b2d0-4da3-b622-3f727326cb5b",
      "seats": 20,
      "stops": [
       {
        "at": "14:50",
        "name": "Sample Oak Street at 1st",
        "stop": "8d26a38e-d743-4051-90ce-03fd129983bf"
       },
       {
        "at": "14:56",
        "name": "Sample Creek Road at Mill",
        "stop": "08879be8-cde4-47b9-bfa3-bbdb2e7c2412"
       },
       {
        "at": "15:02",
        "name": "Sample Ridge Court",
        "stop": "198387c3-7d10-4c50-9dca-34bb7f938b68"
       },
       {
        "at": "15:08",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "4a3adbab-80c7-42a6-b382-8ceb1957195c"
       }
      ],
      "active": true,
      "campus": "06de66e0-8abb-4cf3-a73e-7f31e36afadd",
      "riders": 21,
      "direction": "From school",
      "tier_name": "Tier 1, high school",
      "campus_name": "Founders High (demo)"
     }
    ],
    "depot": "feb726e0-aa3d-4492-9a0f-27ee30414b1c",
    "seats": 20,
    "active": true,
    "driver": "e1fbc467-0ff0-4f09-bb0f-6734d4d1bb99",
    "vehicle": "806072c5-f381-46a7-bb25-9482d69b0347",
    "depot_name": "North lot",
    "driver_name": "Hana Kowalski",
    "vehicle_number": "103"
   },
   {
    "id": "a76d7e92-2c18-4506-b877-b0e23864bbf0",
    "name": "Route 1, Riverbend north",
    "runs": [
     {
      "id": "33088ec6-8b9f-4375-9dd3-a33658f920b8",
      "name": "Riverbend north, morning",
      "over": false,
      "tier": "29981e64-47ad-45dc-965a-202ba172b91d",
      "seats": 71,
      "stops": [
       {
        "at": "07:20",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "4a3adbab-80c7-42a6-b382-8ceb1957195c"
       },
       {
        "at": "07:26",
        "name": "Sample Oak Street at 1st",
        "stop": "8d26a38e-d743-4051-90ce-03fd129983bf"
       },
       {
        "at": "07:32",
        "name": "Sample Oak Street at 4th",
        "stop": "e6ea3759-81df-47e6-98d4-fb1850fd3f53"
       },
       {
        "at": "07:38",
        "name": "Sample Creek Road at Mill",
        "stop": "08879be8-cde4-47b9-bfa3-bbdb2e7c2412"
       }
      ],
      "active": true,
      "campus": "184606d0-dacd-4652-a2ba-229baa86bea5",
      "riders": 14,
      "direction": "To school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     },
     {
      "id": "f39a5242-3fc2-4985-b1df-e90fa79244ab",
      "name": "Riverbend north, afternoon",
      "over": false,
      "tier": "29981e64-47ad-45dc-965a-202ba172b91d",
      "seats": 71,
      "stops": [
       {
        "at": "15:35",
        "name": "Sample Creek Road at Mill",
        "stop": "08879be8-cde4-47b9-bfa3-bbdb2e7c2412"
       },
       {
        "at": "15:41",
        "name": "Sample Oak Street at 4th",
        "stop": "e6ea3759-81df-47e6-98d4-fb1850fd3f53"
       },
       {
        "at": "15:47",
        "name": "Sample Oak Street at 1st",
        "stop": "8d26a38e-d743-4051-90ce-03fd129983bf"
       },
       {
        "at": "15:53",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "4a3adbab-80c7-42a6-b382-8ceb1957195c"
       }
      ],
      "active": true,
      "campus": "184606d0-dacd-4652-a2ba-229baa86bea5",
      "riders": 14,
      "direction": "From school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     }
    ],
    "depot": "5a71ded2-0306-4e7b-b440-8e977d4848fa",
    "seats": 71,
    "active": true,
    "driver": "7ae66e2a-d887-41b4-8457-05834fad56d6",
    "vehicle": "3af183f2-6504-4548-aa8e-f27448523044",
    "depot_name": "Central bus barn",
    "driver_name": "Ruth Castillo",
    "vehicle_number": "101"
   },
   {
    "id": "83837002-1805-4e18-9ee8-0611f4648258",
    "name": "Route 4, Riverbend south",
    "runs": [
     {
      "id": "c0f26e4c-2bcb-4f11-b71d-33d8bf19722d",
      "name": "Riverbend south, morning",
      "over": false,
      "tier": "29981e64-47ad-45dc-965a-202ba172b91d",
      "seats": 47,
      "stops": [
       {
        "at": "07:25",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "b7db2439-9eab-49c0-a2bd-fe2a5e96339d"
       },
       {
        "at": "07:31",
        "name": "Sample Prairie Lane at Elm",
        "stop": "d7529fbd-4fff-4ae3-8d31-f6ff902ea7fb"
       },
       {
        "at": "07:37",
        "name": "Sample Orchard Way",
        "stop": "cb4bd531-b296-4dfa-8cc9-0f60b8631de2"
       }
      ],
      "active": true,
      "campus": "184606d0-dacd-4652-a2ba-229baa86bea5",
      "riders": 0,
      "direction": "To school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     },
     {
      "id": "4948ad40-78eb-482a-bb1d-53a0c21fc28f",
      "name": "Riverbend south, afternoon",
      "over": false,
      "tier": "29981e64-47ad-45dc-965a-202ba172b91d",
      "seats": 47,
      "stops": [
       {
        "at": "15:35",
        "name": "Sample Orchard Way",
        "stop": "cb4bd531-b296-4dfa-8cc9-0f60b8631de2"
       },
       {
        "at": "15:41",
        "name": "Sample Prairie Lane at Elm",
        "stop": "d7529fbd-4fff-4ae3-8d31-f6ff902ea7fb"
       },
       {
        "at": "15:47",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "b7db2439-9eab-49c0-a2bd-fe2a5e96339d"
       }
      ],
      "active": true,
      "campus": "184606d0-dacd-4652-a2ba-229baa86bea5",
      "riders": 0,
      "direction": "From school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     }
    ],
    "depot": "5a71ded2-0306-4e7b-b440-8e977d4848fa",
    "seats": 47,
    "active": true,
    "driver": null,
    "vehicle": "0abb48c8-f07d-495e-be80-d214165573d2",
    "depot_name": "Central bus barn",
    "driver_name": null,
    "vehicle_number": "104"
   }
  ],
  "sample": true,
  "allowed": true,
  "drivers": [
   {
    "id": "48837671-07b8-40c7-80bd-9536de22ab84",
    "name": "Devon Marsh"
   },
   {
    "id": "e1fbc467-0ff0-4f09-bb0f-6734d4d1bb99",
    "name": "Hana Kowalski"
   },
   {
    "id": "7ae66e2a-d887-41b4-8457-05834fad56d6",
    "name": "Ruth Castillo"
   }
  ],
  "campuses": [
   {
    "id": "06de66e0-8abb-4cf3-a73e-7f31e36afadd",
    "name": "Founders High (demo)"
   },
   {
    "id": "11c4c334-354a-4fe3-937e-3448f2c0e6a7",
    "name": "Lakeview Middle (demo)"
   },
   {
    "id": "184606d0-dacd-4652-a2ba-229baa86bea5",
    "name": "Riverbend Elementary (demo)"
   }
  ],
  "vehicles": [
   {
    "id": "db67a0a4-a6d5-4fb7-914b-80775b25583c",
    "label": "A1, School activity bus, 44 seats"
   },
   {
    "id": "3af183f2-6504-4548-aa8e-f27448523044",
    "label": "101, School bus, 71 seats"
   },
   {
    "id": "dc99b8d6-24e0-49c1-aa2e-3189162435ba",
    "label": "102, School bus, 71 seats"
   },
   {
    "id": "806072c5-f381-46a7-bb25-9482d69b0347",
    "label": "103, School bus, 20 seats"
   },
   {
    "id": "0abb48c8-f07d-495e-be80-d214165573d2",
    "label": "104, School bus, 47 seats"
   },
   {
    "id": "eff88ef8-d654-4734-a37d-d40d799c8f14",
    "label": "105, School bus, 71 seats"
   }
  ],
  "can_route": true
 },
 "tr_run": {
  "id": "f39a5242-3fc2-4985-b1df-e90fa79244ab",
  "name": "Riverbend north, afternoon",
  "route": "Route 1, Riverbend north",
  "seats": 71,
  "stops": [
   {
    "at": "15:35",
    "seq": 1,
    "name": "Sample Creek Road at Mill",
    "stop": "08879be8-cde4-47b9-bfa3-bbdb2e7c2412",
    "riders": 3,
    "description": "Gravel pull-off on the east side"
   },
   {
    "at": "15:41",
    "seq": 2,
    "name": "Sample Oak Street at 4th",
    "stop": "e6ea3759-81df-47e6-98d4-fb1850fd3f53",
    "riders": 4,
    "description": "In front of the park gate"
   },
   {
    "at": "15:47",
    "seq": 3,
    "name": "Sample Oak Street at 1st",
    "stop": "8d26a38e-d743-4051-90ce-03fd129983bf",
    "riders": 4,
    "description": "Corner by the mailbox cluster"
   },
   {
    "at": "15:53",
    "seq": 4,
    "name": "Sample Quarry Road at Farm Road 7",
    "stop": "4a3adbab-80c7-42a6-b382-8ceb1957195c",
    "riders": 3,
    "description": "Wide shoulder, north side"
   }
  ],
  "active": true,
  "campus": "184606d0-dacd-4652-a2ba-229baa86bea5",
  "riders": 14,
  "allowed": true,
  "route_id": "a76d7e92-2c18-4506-b877-b0e23864bbf0",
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
    "id": "5a71ded2-0306-4e7b-b440-8e977d4848fa",
    "name": "Central bus barn"
   },
   {
    "id": "feb726e0-aa3d-4492-9a0f-27ee30414b1c",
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
    "id": "48837671-07b8-40c7-80bd-9536de22ab84",
    "name": "Devon Marsh",
    "note": null,
    "depot": "5a71ded2-0306-4e7b-b440-8e977d4848fa",
    "route": "Route 2, Lakeview south",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000012",
    "status": "Active",
    "depot_name": "Central bus barn"
   },
   {
    "id": "e1fbc467-0ff0-4f09-bb0f-6734d4d1bb99",
    "name": "Hana Kowalski",
    "note": null,
    "depot": "feb726e0-aa3d-4492-9a0f-27ee30414b1c",
    "route": "Route 3, Founders north",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000013",
    "status": "Active",
    "depot_name": "North lot"
   },
   {
    "id": "7ae66e2a-d887-41b4-8457-05834fad56d6",
    "name": "Ruth Castillo",
    "note": null,
    "depot": "5a71ded2-0306-4e7b-b440-8e977d4848fa",
    "route": "Route 1, Riverbend north",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000011",
    "status": "Active",
    "depot_name": "Central bus barn"
   },
   {
    "id": "8024ecdb-661d-4a19-8d79-539b278e4e0d",
    "name": "Otis Bell",
    "note": "On leave until spring (sample data)",
    "depot": "5a71ded2-0306-4e7b-b440-8e977d4848fa",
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
    "id": "5a71ded2-0306-4e7b-b440-8e977d4848fa",
    "lat": 30.988,
    "lng": -97.02,
    "name": "Central bus barn",
    "active": true,
    "address": "100 Sample Yard Road (made up)",
    "vehicles": 4
   },
   {
    "id": "feb726e0-aa3d-4492-9a0f-27ee30414b1c",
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
    "id": "db67a0a4-a6d5-4fb7-914b-80775b25583c",
    "kind": "School activity bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "feb726e0-aa3d-4492-9a0f-27ee30414b1c",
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
    "id": "3af183f2-6504-4548-aa8e-f27448523044",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "5a71ded2-0306-4e7b-b440-8e977d4848fa",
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
    "id": "dc99b8d6-24e0-49c1-aa2e-3189162435ba",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "5a71ded2-0306-4e7b-b440-8e977d4848fa",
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
    "id": "806072c5-f381-46a7-bb25-9482d69b0347",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "feb726e0-aa3d-4492-9a0f-27ee30414b1c",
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
    "id": "0abb48c8-f07d-495e-be80-d214165573d2",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "5a71ded2-0306-4e7b-b440-8e977d4848fa",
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
    "id": "eff88ef8-d654-4734-a37d-d40d799c8f14",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": "In the shop: brakes (sample data)",
    "depot": "5a71ded2-0306-4e7b-b440-8e977d4848fa",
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
  "id": "9bf2e22a-6850-4acf-b706-1f3bbf629740",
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
  ]
 }
};
