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
    "id": "53b14f84-e241-49a7-b986-6e76fd381abf",
    "name": "Grant Reyes",
    "grade": "7",
    "campus": "929fa134-74fb-486e-b3aa-cb776baa8e83",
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-18T23:08:36.58632+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "e68eb297-d3b4-4dd3-ad3e-edffa9f3fbb3",
    "name": "Abel Meyer",
    "grade": "3",
    "campus": "04d6a597-7a16-4dd3-9eef-78240e993eef",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "c5ab109d-832b-4da5-bb9a-c6b5b38e41c7",
     "assignment": "c14c73b3-5517-4928-8437-d8d6225b63f2"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-23T23:08:36.58632+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "2d990f9c-5d56-400d-a745-f805eba54218",
     "assignment": "65b9eacf-8fb7-43f6-980c-69292c119baa"
    }
   },
   {
    "id": "46077302-a64c-4454-9000-513118cb96a4",
    "name": "Amara Santos",
    "grade": "K",
    "campus": "04d6a597-7a16-4dd3-9eef-78240e993eef",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "73f6f3ca-6ba8-46b9-810e-cb5afed56aa1",
    "name": "Ana Patel",
    "grade": "12",
    "campus": "3de0dd2b-7cae-4b79-9dab-8b416b3a1195",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "222d8b03-bb5b-47b5-b89c-9638c4580c1a",
     "assignment": "b7fd4d41-3c55-4be2-a3c5-398d878c658c"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "8b24c3ae-8179-462a-bd0f-551ed3265f95",
     "assignment": "41102a75-0e6e-4877-ad2b-f2825c4a310e"
    }
   },
   {
    "id": "04608447-3854-4558-88a8-3ca327297129",
    "name": "Ava Morales",
    "grade": "12",
    "campus": "3de0dd2b-7cae-4b79-9dab-8b416b3a1195",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "222d8b03-bb5b-47b5-b89c-9638c4580c1a",
     "assignment": "92830ca6-3387-4aa1-80c3-9facab197840"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-13T23:08:36.58632+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "8b24c3ae-8179-462a-bd0f-551ed3265f95",
     "assignment": "2c288612-06c6-40cc-af91-19e066914066"
    }
   },
   {
    "id": "56693482-3997-4d6a-b986-163b17eb18cf",
    "name": "Ben Lopez",
    "grade": "10",
    "campus": "3de0dd2b-7cae-4b79-9dab-8b416b3a1195",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "222d8b03-bb5b-47b5-b89c-9638c4580c1a",
     "assignment": "6c5dd706-8a64-4ade-b000-245921a89d0f"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-13T23:08:36.58632+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "8b24c3ae-8179-462a-bd0f-551ed3265f95",
     "assignment": "2b69ef00-638f-423d-86c4-bd6bf0c54497"
    }
   },
   {
    "id": "88fb6dfb-1549-4173-9431-8569c43fc9a1",
    "name": "Caleb Reyes",
    "grade": "10",
    "campus": "3de0dd2b-7cae-4b79-9dab-8b416b3a1195",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "222d8b03-bb5b-47b5-b89c-9638c4580c1a",
     "assignment": "8f8e1eb6-6a07-414b-ab91-a854540eb92c"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "8b24c3ae-8179-462a-bd0f-551ed3265f95",
     "assignment": "dc85f6a3-5792-4ff0-9576-c93b911a6304"
    }
   },
   {
    "id": "7b7dce00-fab9-4770-8c56-81b02e49abb1",
    "name": "Clara Nguyen",
    "grade": "10",
    "campus": "3de0dd2b-7cae-4b79-9dab-8b416b3a1195",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "222d8b03-bb5b-47b5-b89c-9638c4580c1a",
     "assignment": "085686b4-14b6-41eb-bd7f-652330f90c46"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "8b24c3ae-8179-462a-bd0f-551ed3265f95",
     "assignment": "963ea530-0ad6-4d6c-844a-7c88e5efc869"
    }
   },
   {
    "id": "0f9943ae-0b61-4474-8ff1-2d05bab10cf4",
    "name": "Cole Brooks",
    "grade": "K",
    "campus": "04d6a597-7a16-4dd3-9eef-78240e993eef",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "c5ab109d-832b-4da5-bb9a-c6b5b38e41c7",
     "assignment": "55026436-568c-4ab8-9ad8-95f698cfa179"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "2d990f9c-5d56-400d-a745-f805eba54218",
     "assignment": "1b3ec668-8b20-48d6-b794-1ac908bb4138"
    }
   },
   {
    "id": "aa1cdbb0-f049-448a-8872-06be4b86f22f",
    "name": "Daisy Ibarra",
    "grade": "7",
    "campus": "929fa134-74fb-486e-b3aa-cb776baa8e83",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "0531e8f5-71db-4387-8636-bd3db9b86bbb",
     "assignment": "3e2c22c8-c5ef-4157-b456-615388e302fc"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-23T23:08:36.58632+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "aa81ed3f-9253-4752-84af-4c835f605e08",
     "assignment": "ca592536-c937-4aeb-8aea-328732888dcf"
    }
   },
   {
    "id": "40671999-aff8-49de-93dd-848bfd20de60",
    "name": "Dean Kim",
    "grade": "3",
    "campus": "04d6a597-7a16-4dd3-9eef-78240e993eef",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "c5ab109d-832b-4da5-bb9a-c6b5b38e41c7",
     "assignment": "40764698-33e2-4ca1-b2d3-92bc9296166b"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "2d990f9c-5d56-400d-a745-f805eba54218",
     "assignment": "98f9c337-e04d-4b32-a568-d92355b5595d"
    }
   },
   {
    "id": "560c5465-93e9-4ef5-a0a5-db380210889b",
    "name": "Elena Harper",
    "grade": "12",
    "campus": "3de0dd2b-7cae-4b79-9dab-8b416b3a1195",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "222d8b03-bb5b-47b5-b89c-9638c4580c1a",
     "assignment": "90366313-b81d-41eb-ac67-1eec074cc554"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-13T23:08:36.58632+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "8b24c3ae-8179-462a-bd0f-551ed3265f95",
     "assignment": "2135b4b5-7306-4923-9558-45039437c221"
    }
   },
   {
    "id": "f67008bf-e4e6-4123-a88e-e0d5ee436ea3",
    "name": "Elena Tran",
    "grade": "10",
    "campus": "3de0dd2b-7cae-4b79-9dab-8b416b3a1195",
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-18T23:08:36.58632+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "7c26a638-384c-4b90-b2dc-532852753f5a",
    "name": "Eli Rivera",
    "grade": "K",
    "campus": "04d6a597-7a16-4dd3-9eef-78240e993eef",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "eb583ca7-d54b-4ac5-9a6f-9ec2376e4633",
    "name": "Esme Harper",
    "grade": "K",
    "campus": "04d6a597-7a16-4dd3-9eef-78240e993eef",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "c5ab109d-832b-4da5-bb9a-c6b5b38e41c7",
     "assignment": "9a100324-3226-4fc0-aa58-b452d892e92c"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-23T23:08:36.58632+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "2d990f9c-5d56-400d-a745-f805eba54218",
     "assignment": "3b90d055-abd0-46e4-a6e6-0b4464c6e60b"
    }
   },
   {
    "id": "4a40618e-bff5-4de4-a9f4-677fd27452ab",
    "name": "Ezra Flores",
    "grade": "6",
    "campus": "929fa134-74fb-486e-b3aa-cb776baa8e83",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "0531e8f5-71db-4387-8636-bd3db9b86bbb",
     "assignment": "760f72fd-8dc4-421b-8f21-e04309bbddf5"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-13T23:08:36.58632+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "aa81ed3f-9253-4752-84af-4c835f605e08",
     "assignment": "cf81a350-0c5f-4e0c-b273-223574716542"
    }
   },
   {
    "id": "9470ef91-2b8a-422e-b216-fd6fd87dc463",
    "name": "Finn Brooks",
    "grade": "12",
    "campus": "3de0dd2b-7cae-4b79-9dab-8b416b3a1195",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "222d8b03-bb5b-47b5-b89c-9638c4580c1a",
     "assignment": "483947ad-4509-4698-acb5-45e27a098826"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "8b24c3ae-8179-462a-bd0f-551ed3265f95",
     "assignment": "7d5fc08e-22a4-4e59-a987-7004f336663a"
    }
   },
   {
    "id": "a738f0e0-3366-46b8-96f9-501461a295e6",
    "name": "Hazel Greene",
    "grade": "6",
    "campus": "929fa134-74fb-486e-b3aa-cb776baa8e83",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "0531e8f5-71db-4387-8636-bd3db9b86bbb",
     "assignment": "bbecaeb1-b08e-4121-918f-2283de89454d"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "aa81ed3f-9253-4752-84af-4c835f605e08",
     "assignment": "11a283cf-3bf3-4120-bdc9-3e90cd55e42c"
    }
   },
   {
    "id": "7f20afda-40c7-48d8-bbc6-f63d68166455",
    "name": "Hugo Wright",
    "grade": "3",
    "campus": "04d6a597-7a16-4dd3-9eef-78240e993eef",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "55d7162c-3b9b-4fa9-b43f-a68963c831be",
    "name": "Idris Singh",
    "grade": "7",
    "campus": "929fa134-74fb-486e-b3aa-cb776baa8e83",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "04c71867-a59d-4252-9cc7-29a35588a143",
    "name": "Iris Alvarez",
    "grade": "6",
    "campus": "929fa134-74fb-486e-b3aa-cb776baa8e83",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "0531e8f5-71db-4387-8636-bd3db9b86bbb",
     "assignment": "e44a7da8-a376-4304-bcef-1aa2310d80bf"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "aa81ed3f-9253-4752-84af-4c835f605e08",
     "assignment": "4df68847-026b-44b8-8754-9f88049436cd"
    }
   },
   {
    "id": "2b69b3ec-b364-4982-98b2-b7b2bb82a789",
    "name": "Ivy Mensah",
    "grade": "12",
    "campus": "3de0dd2b-7cae-4b79-9dab-8b416b3a1195",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "222d8b03-bb5b-47b5-b89c-9638c4580c1a",
     "assignment": "33901ce5-ddce-48a9-9580-bea23c4f7945"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-23T23:08:36.58632+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "8b24c3ae-8179-462a-bd0f-551ed3265f95",
     "assignment": "6dbf7e50-fee9-4909-b2fb-0f8bb2a22997"
    }
   },
   {
    "id": "3f63aaf2-418a-4611-b488-efd76408ecb1",
    "name": "Jay Chen",
    "grade": "7",
    "campus": "929fa134-74fb-486e-b3aa-cb776baa8e83",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "0531e8f5-71db-4387-8636-bd3db9b86bbb",
     "assignment": "97d46349-092c-485c-a6e1-af00526f3ed0"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "aa81ed3f-9253-4752-84af-4c835f605e08",
     "assignment": "0127a848-06e9-42a0-94fb-d5f79c43f7bb"
    }
   },
   {
    "id": "8f702cd0-90f8-410c-8098-6bf5c12f0c53",
    "name": "Jonah Lindqvist",
    "grade": "6",
    "campus": "929fa134-74fb-486e-b3aa-cb776baa8e83",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "0531e8f5-71db-4387-8636-bd3db9b86bbb",
     "assignment": "69fe75b2-d798-4e95-bee3-adc100a40731"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "aa81ed3f-9253-4752-84af-4c835f605e08",
     "assignment": "c8cd09fa-0106-4eee-a185-a38695b2707b"
    }
   },
   {
    "id": "6ddb7318-ed9c-4551-b7a4-48c811fe04d9",
    "name": "Jude Meyer",
    "grade": "10",
    "campus": "3de0dd2b-7cae-4b79-9dab-8b416b3a1195",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "222d8b03-bb5b-47b5-b89c-9638c4580c1a",
     "assignment": "6e9e115c-c3ba-4c0e-a3fb-c8f4ea6a70e4"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "8b24c3ae-8179-462a-bd0f-551ed3265f95",
     "assignment": "3b0c04a2-10e5-422b-814e-8b7453011d31"
    }
   },
   {
    "id": "5b8262f0-bd58-43d3-bad0-b075d46d5368",
    "name": "June Okoye",
    "grade": "K",
    "campus": "04d6a597-7a16-4dd3-9eef-78240e993eef",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "c5ab109d-832b-4da5-bb9a-c6b5b38e41c7",
     "assignment": "93697182-9e31-4743-a9ef-64e3ac3d4a5a"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "2d990f9c-5d56-400d-a745-f805eba54218",
     "assignment": "caa62876-f8bd-4938-8f98-4029c3497eec"
    }
   },
   {
    "id": "51647dfb-c137-4542-9246-b82dfa100d1a",
    "name": "Kira Nguyen",
    "grade": "3",
    "campus": "04d6a597-7a16-4dd3-9eef-78240e993eef",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "c5ab109d-832b-4da5-bb9a-c6b5b38e41c7",
     "assignment": "ac5f6378-db14-44f1-80c0-64d2e2334c1b"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-13T23:08:36.58632+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "2d990f9c-5d56-400d-a745-f805eba54218",
     "assignment": "6f199977-3af6-4327-ae98-860b0547d132"
    }
   },
   {
    "id": "0070983d-803e-43b9-aa0b-d758081d9dca",
    "name": "Kofi Novak",
    "grade": "7",
    "campus": "929fa134-74fb-486e-b3aa-cb776baa8e83",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "0531e8f5-71db-4387-8636-bd3db9b86bbb",
     "assignment": "18464e78-3435-470f-8ef4-9e9b42ab6b85"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-23T23:08:36.58632+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "aa81ed3f-9253-4752-84af-4c835f605e08",
     "assignment": "7e741a5c-0862-477f-9dbc-edcd555bdc28"
    }
   },
   {
    "id": "6978dad2-358d-4425-ac16-03193331fbb3",
    "name": "Lena Ibarra",
    "grade": "3",
    "campus": "04d6a597-7a16-4dd3-9eef-78240e993eef",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "c5ab109d-832b-4da5-bb9a-c6b5b38e41c7",
     "assignment": "0730789a-750d-4e0c-aabb-e6d66b2f0d49"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-13T23:08:36.58632+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "2d990f9c-5d56-400d-a745-f805eba54218",
     "assignment": "58e0deca-f870-4494-9998-74faeeca77af"
    }
   },
   {
    "id": "1fabbdd9-f351-4515-9e08-f03a5858fcfb",
    "name": "Leo Hughes",
    "grade": "6",
    "campus": "929fa134-74fb-486e-b3aa-cb776baa8e83",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "0531e8f5-71db-4387-8636-bd3db9b86bbb",
     "assignment": "032aca64-d921-49ae-bd3d-69207db223d4"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-13T23:08:36.58632+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "aa81ed3f-9253-4752-84af-4c835f605e08",
     "assignment": "f05700a7-525e-48e7-baab-0cb6aa64a713"
    }
   },
   {
    "id": "b4c91ee8-cfba-40f6-a575-c33e07a6000d",
    "name": "Liam Wright",
    "grade": "12",
    "campus": "3de0dd2b-7cae-4b79-9dab-8b416b3a1195",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Founders High (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "7f18fb24-6533-4e63-b23c-770976f0b96f",
    "name": "Lucy Schmidt",
    "grade": "10",
    "campus": "3de0dd2b-7cae-4b79-9dab-8b416b3a1195",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "222d8b03-bb5b-47b5-b89c-9638c4580c1a",
     "assignment": "c69efb5a-4178-4fed-9468-f54913c3c3cd"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "8b24c3ae-8179-462a-bd0f-551ed3265f95",
     "assignment": "6790f093-e5d9-4bf5-9b55-4809461936c8"
    }
   },
   {
    "id": "3f704b41-d7fe-41fd-a97b-b5669914e22d",
    "name": "Luke Walsh",
    "grade": "12",
    "campus": "3de0dd2b-7cae-4b79-9dab-8b416b3a1195",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Founders High (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "da7e30ae-f9d8-4d63-9973-f5e6843340e4",
    "name": "Mateo Singh",
    "grade": "6",
    "campus": "929fa134-74fb-486e-b3aa-cb776baa8e83",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "ea9d8f15-bec0-4228-91ff-7a21c890de27",
    "name": "Maya Santos",
    "grade": "12",
    "campus": "3de0dd2b-7cae-4b79-9dab-8b416b3a1195",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "222d8b03-bb5b-47b5-b89c-9638c4580c1a",
     "assignment": "a88c64a1-9809-44e2-bf67-50ef5f407fe8"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-23T23:08:36.58632+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "8b24c3ae-8179-462a-bd0f-551ed3265f95",
     "assignment": "357bae82-3a34-4fe3-8762-a76c21194b47"
    }
   },
   {
    "id": "ec8e1ddf-eab3-47f7-ae3d-c59b7d2f581d",
    "name": "Mia Rivera",
    "grade": "3",
    "campus": "04d6a597-7a16-4dd3-9eef-78240e993eef",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "71da7c7a-327f-4802-89a0-6d96d959a23d",
    "name": "Miles Haddad",
    "grade": "6",
    "campus": "929fa134-74fb-486e-b3aa-cb776baa8e83",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "0531e8f5-71db-4387-8636-bd3db9b86bbb",
     "assignment": "0ff5ae0e-6a2d-4152-8d27-ef5674630cd4"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "aa81ed3f-9253-4752-84af-4c835f605e08",
     "assignment": "1478f68e-f549-4efd-9e18-4eedaa61458f"
    }
   },
   {
    "id": "01a6b00c-a995-49be-953d-6d16b2fe3d16",
    "name": "Miles Kim",
    "grade": "10",
    "campus": "3de0dd2b-7cae-4b79-9dab-8b416b3a1195",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "222d8b03-bb5b-47b5-b89c-9638c4580c1a",
     "assignment": "34671e3a-ecb1-4b4e-a403-b6dd29db7f62"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "8b24c3ae-8179-462a-bd0f-551ed3265f95",
     "assignment": "abe5f1fd-3696-454c-b57c-f4d4ae9fee02"
    }
   },
   {
    "id": "da7533dd-1eff-44a1-a87f-82afa9d95f00",
    "name": "Mina Khan",
    "grade": "7",
    "campus": "929fa134-74fb-486e-b3aa-cb776baa8e83",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "0531e8f5-71db-4387-8636-bd3db9b86bbb",
     "assignment": "33bb5b5b-244b-4cbd-9a21-b73315f31f64"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "aa81ed3f-9253-4752-84af-4c835f605e08",
     "assignment": "280ed283-54d8-46be-bdb1-081a59f7bd30"
    }
   },
   {
    "id": "24ae797a-2257-468f-89e9-e4d60e025e63",
    "name": "Mina Mensah",
    "grade": "3",
    "campus": "04d6a597-7a16-4dd3-9eef-78240e993eef",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "c5ab109d-832b-4da5-bb9a-c6b5b38e41c7",
     "assignment": "30c83612-323d-4e48-8562-ff3476e6f93e"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "2d990f9c-5d56-400d-a745-f805eba54218",
     "assignment": "95807d17-4515-4f11-983d-39faf9ed84de"
    }
   },
   {
    "id": "7da9757f-c7b4-4f4e-b355-11d605fcfc55",
    "name": "Naomi Ortega",
    "grade": "K",
    "campus": "04d6a597-7a16-4dd3-9eef-78240e993eef",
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-18T23:08:36.58632+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "23c70b6b-7649-464a-ac5f-ed0f5f87c186",
    "name": "Nico Dawson",
    "grade": "7",
    "campus": "929fa134-74fb-486e-b3aa-cb776baa8e83",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "0531e8f5-71db-4387-8636-bd3db9b86bbb",
     "assignment": "2052b781-0bf9-4bfc-a67c-09b89dde694c"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-23T23:08:36.58632+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "aa81ed3f-9253-4752-84af-4c835f605e08",
     "assignment": "f6923ad2-8a0a-4787-a915-d3a222d70914"
    }
   },
   {
    "id": "04588c17-3082-443d-b765-1003c90eb118",
    "name": "Nina Castillo",
    "grade": "10",
    "campus": "3de0dd2b-7cae-4b79-9dab-8b416b3a1195",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "222d8b03-bb5b-47b5-b89c-9638c4580c1a",
     "assignment": "acc00e9e-7b1b-46ef-bcbb-f0a3bf02802a"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-13T23:08:36.58632+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "8b24c3ae-8179-462a-bd0f-551ed3265f95",
     "assignment": "d29f9b54-354b-4328-8f80-57a57ab779a2"
    }
   },
   {
    "id": "9360d9e1-407d-4cb6-a5d0-72b8093ef080",
    "name": "Noah Bennett",
    "grade": "12",
    "campus": "3de0dd2b-7cae-4b79-9dab-8b416b3a1195",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "222d8b03-bb5b-47b5-b89c-9638c4580c1a",
     "assignment": "797b7f7b-87c9-4f63-a2ed-9df4d3b8da0a"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "8b24c3ae-8179-462a-bd0f-551ed3265f95",
     "assignment": "57eb3f07-6254-4f30-83bc-ecbaa897f3c3"
    }
   },
   {
    "id": "0bbc1853-7af0-4470-9bc5-b423cd020ce8",
    "name": "Nora Okafor",
    "grade": "6",
    "campus": "929fa134-74fb-486e-b3aa-cb776baa8e83",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "0531e8f5-71db-4387-8636-bd3db9b86bbb",
     "assignment": "d4d61899-6df2-4b25-b7e1-f30278d4fd83"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "aa81ed3f-9253-4752-84af-4c835f605e08",
     "assignment": "69ba9674-7a34-48c4-afb5-5bd409cd2a36"
    }
   },
   {
    "id": "77820495-07db-42cc-ab73-c75a0c6ceb77",
    "name": "Omar Novak",
    "grade": "10",
    "campus": "3de0dd2b-7cae-4b79-9dab-8b416b3a1195",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "222d8b03-bb5b-47b5-b89c-9638c4580c1a",
     "assignment": "6fc09b0a-2920-418c-b868-610fcab20851"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-23T23:08:36.58632+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "8b24c3ae-8179-462a-bd0f-551ed3265f95",
     "assignment": "3f605750-31a8-4a47-8050-b7647ddbd68e"
    }
   },
   {
    "id": "908ba707-f7fc-4f3d-b037-3bfa59f0ef2a",
    "name": "Opal Morales",
    "grade": "3",
    "campus": "04d6a597-7a16-4dd3-9eef-78240e993eef",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "c5ab109d-832b-4da5-bb9a-c6b5b38e41c7",
     "assignment": "6f1bb976-8e56-4f72-8a35-31e644edd8db"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "2d990f9c-5d56-400d-a745-f805eba54218",
     "assignment": "e38b6e8a-ee0e-4f1d-8dd5-7b86ab4fe0f0"
    }
   },
   {
    "id": "3d83f545-13e2-40b5-800e-3e6e1233db70",
    "name": "Owen Pham",
    "grade": "12",
    "campus": "3de0dd2b-7cae-4b79-9dab-8b416b3a1195",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "222d8b03-bb5b-47b5-b89c-9638c4580c1a",
     "assignment": "3b51654e-35bd-42b5-a870-5995a8bd2e77"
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
     "recorded_at": "2026-12-13T23:08:36.58632+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-13T23:08:36.58632+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "8b24c3ae-8179-462a-bd0f-551ed3265f95",
     "assignment": "cf1b6772-2c54-4b10-bfbd-225df864b756"
    }
   }
  ],
  "sample": true,
  "allowed": true,
  "campuses": [
   {
    "id": "3de0dd2b-7cae-4b79-9dab-8b416b3a1195",
    "name": "Founders High (demo)"
   },
   {
    "id": "929fa134-74fb-486e-b3aa-cb776baa8e83",
    "name": "Lakeview Middle (demo)"
   },
   {
    "id": "04d6a597-7a16-4dd3-9eef-78240e993eef",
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
    "id": "abbfbc77-9dd6-4ace-8c19-faa5e3b16a0c",
    "lat": 31.036,
    "lng": -96.996,
    "name": "Sample Creek Road at Mill",
    "runs": 4,
    "active": true,
    "description": "Gravel pull-off on the east side"
   },
   {
    "id": "c2f5a475-2288-4d6a-881b-4fefea04df8b",
    "lat": 30.959,
    "lng": -97.012,
    "name": "Sample Depot Street at 9th",
    "runs": 2,
    "active": true,
    "description": "Across from the feed store"
   },
   {
    "id": "800a84f9-8a3b-4da3-affe-748567161cf6",
    "lat": 31.024,
    "lng": -97.031,
    "name": "Sample Oak Street at 1st",
    "runs": 4,
    "active": true,
    "description": "Corner by the mailbox cluster"
   },
   {
    "id": "8b4def62-1505-4534-9d18-85cd82e93579",
    "lat": 31.021,
    "lng": -97.018,
    "name": "Sample Oak Street at 4th",
    "runs": 2,
    "active": true,
    "description": "In front of the park gate"
   },
   {
    "id": "b8780acc-613c-400c-ac9f-45c697666395",
    "lat": 30.967,
    "lng": -97.029,
    "name": "Sample Orchard Way",
    "runs": 4,
    "active": true,
    "description": "Entrance to the apartments"
   },
   {
    "id": "783bba79-c7e2-4ef6-82a2-ab45402af215",
    "lat": 30.972,
    "lng": -96.959,
    "name": "Sample Prairie Lane at County Road 12",
    "runs": 4,
    "active": true,
    "description": "By the green cattle gate"
   },
   {
    "id": "d5384f55-82b5-44b9-8333-7568bc1a31c0",
    "lat": 30.981,
    "lng": -96.973,
    "name": "Sample Prairie Lane at Elm",
    "runs": 4,
    "active": true,
    "description": "Bus shelter"
   },
   {
    "id": "05890971-dd10-4b8b-b8eb-9e480c605a42",
    "lat": 31.058,
    "lng": -97.044,
    "name": "Sample Quarry Road at Farm Road 7",
    "runs": 4,
    "active": true,
    "description": "Wide shoulder, north side"
   },
   {
    "id": "9d450bd9-6943-4334-852e-cb97311cdde4",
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
    "id": "f0cf57b7-d028-493e-9574-5bb77d294f11",
    "name": "Tier 1, high school",
    "note": null,
    "campuses": [
     "3de0dd2b-7cae-4b79-9dab-8b416b3a1195"
    ],
    "bells_from": "Entered by Transportation. Campus bell schedules are not in the system yet.",
    "campus_names": [
     "Founders High (demo)"
    ],
    "morning_bell": "07:25",
    "afternoon_bell": "14:35"
   },
   {
    "id": "c71e6a6c-7efb-421f-a9ae-9f862f483d23",
    "name": "Tier 2, elementary",
    "note": null,
    "campuses": [
     "04d6a597-7a16-4dd3-9eef-78240e993eef"
    ],
    "bells_from": "Entered by Transportation. Campus bell schedules are not in the system yet.",
    "campus_names": [
     "Riverbend Elementary (demo)"
    ],
    "morning_bell": "08:05",
    "afternoon_bell": "15:20"
   },
   {
    "id": "f3f37487-6262-416a-ad18-cbc8892a6e49",
    "name": "Tier 3, middle school",
    "note": null,
    "campuses": [
     "929fa134-74fb-486e-b3aa-cb776baa8e83"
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
    "id": "f7963e54-6da8-4580-8225-a41eb3232249",
    "name": "Central bus barn"
   },
   {
    "id": "ba5f8496-dab7-408d-8900-3d6d92996389",
    "name": "North lot"
   }
  ],
  "routes": [
   {
    "id": "983c5b88-16e1-4fb5-a09d-8a70d8d04e7c",
    "name": "Route 2, Lakeview south",
    "runs": [
     {
      "id": "0531e8f5-71db-4387-8636-bd3db9b86bbb",
      "name": "Lakeview south, morning",
      "over": false,
      "tier": "f3f37487-6262-416a-ad18-cbc8892a6e49",
      "seats": 71,
      "stops": [
       {
        "at": "08:05",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "783bba79-c7e2-4ef6-82a2-ab45402af215"
       },
       {
        "at": "08:11",
        "name": "Sample Prairie Lane at Elm",
        "stop": "d5384f55-82b5-44b9-8333-7568bc1a31c0"
       },
       {
        "at": "08:17",
        "name": "Sample Depot Street at 9th",
        "stop": "c2f5a475-2288-4d6a-881b-4fefea04df8b"
       },
       {
        "at": "08:23",
        "name": "Sample Orchard Way",
        "stop": "b8780acc-613c-400c-ac9f-45c697666395"
       }
      ],
      "active": true,
      "campus": "929fa134-74fb-486e-b3aa-cb776baa8e83",
      "riders": 16,
      "direction": "To school",
      "tier_name": "Tier 3, middle school",
      "campus_name": "Lakeview Middle (demo)"
     },
     {
      "id": "aa81ed3f-9253-4752-84af-4c835f605e08",
      "name": "Lakeview south, afternoon",
      "over": false,
      "tier": "f3f37487-6262-416a-ad18-cbc8892a6e49",
      "seats": 71,
      "stops": [
       {
        "at": "16:20",
        "name": "Sample Orchard Way",
        "stop": "b8780acc-613c-400c-ac9f-45c697666395"
       },
       {
        "at": "16:26",
        "name": "Sample Depot Street at 9th",
        "stop": "c2f5a475-2288-4d6a-881b-4fefea04df8b"
       },
       {
        "at": "16:32",
        "name": "Sample Prairie Lane at Elm",
        "stop": "d5384f55-82b5-44b9-8333-7568bc1a31c0"
       },
       {
        "at": "16:38",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "783bba79-c7e2-4ef6-82a2-ab45402af215"
       }
      ],
      "active": true,
      "campus": "929fa134-74fb-486e-b3aa-cb776baa8e83",
      "riders": 16,
      "direction": "From school",
      "tier_name": "Tier 3, middle school",
      "campus_name": "Lakeview Middle (demo)"
     }
    ],
    "depot": "f7963e54-6da8-4580-8225-a41eb3232249",
    "seats": 71,
    "active": true,
    "driver": "e340df1e-7a0a-4ad5-89bf-d2e7fbf5c3a1",
    "vehicle": "6bf14b36-12d2-4c98-a223-1cf7fec476fc",
    "depot_name": "Central bus barn",
    "driver_name": "Devon Marsh",
    "vehicle_number": "102"
   },
   {
    "id": "38e55485-5714-4251-805c-2c3f246d4c78",
    "name": "Route 3, Founders north",
    "runs": [
     {
      "id": "222d8b03-bb5b-47b5-b89c-9638c4580c1a",
      "name": "Founders north, morning",
      "over": true,
      "tier": "f0cf57b7-d028-493e-9574-5bb77d294f11",
      "seats": 20,
      "stops": [
       {
        "at": "06:40",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "05890971-dd10-4b8b-b8eb-9e480c605a42"
       },
       {
        "at": "06:46",
        "name": "Sample Ridge Court",
        "stop": "9d450bd9-6943-4334-852e-cb97311cdde4"
       },
       {
        "at": "06:52",
        "name": "Sample Creek Road at Mill",
        "stop": "abbfbc77-9dd6-4ace-8c19-faa5e3b16a0c"
       },
       {
        "at": "06:58",
        "name": "Sample Oak Street at 1st",
        "stop": "800a84f9-8a3b-4da3-affe-748567161cf6"
       }
      ],
      "active": true,
      "campus": "3de0dd2b-7cae-4b79-9dab-8b416b3a1195",
      "riders": 21,
      "direction": "To school",
      "tier_name": "Tier 1, high school",
      "campus_name": "Founders High (demo)"
     },
     {
      "id": "8b24c3ae-8179-462a-bd0f-551ed3265f95",
      "name": "Founders north, afternoon",
      "over": true,
      "tier": "f0cf57b7-d028-493e-9574-5bb77d294f11",
      "seats": 20,
      "stops": [
       {
        "at": "14:50",
        "name": "Sample Oak Street at 1st",
        "stop": "800a84f9-8a3b-4da3-affe-748567161cf6"
       },
       {
        "at": "14:56",
        "name": "Sample Creek Road at Mill",
        "stop": "abbfbc77-9dd6-4ace-8c19-faa5e3b16a0c"
       },
       {
        "at": "15:02",
        "name": "Sample Ridge Court",
        "stop": "9d450bd9-6943-4334-852e-cb97311cdde4"
       },
       {
        "at": "15:08",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "05890971-dd10-4b8b-b8eb-9e480c605a42"
       }
      ],
      "active": true,
      "campus": "3de0dd2b-7cae-4b79-9dab-8b416b3a1195",
      "riders": 21,
      "direction": "From school",
      "tier_name": "Tier 1, high school",
      "campus_name": "Founders High (demo)"
     }
    ],
    "depot": "ba5f8496-dab7-408d-8900-3d6d92996389",
    "seats": 20,
    "active": true,
    "driver": "0dcef72b-4190-4dec-a9db-9947fb520b16",
    "vehicle": "b9014450-40f9-4926-b0d0-6830cbe8b2f7",
    "depot_name": "North lot",
    "driver_name": "Hana Kowalski",
    "vehicle_number": "103"
   },
   {
    "id": "079c968f-3638-44a6-9bde-38c660511eb0",
    "name": "Route 1, Riverbend north",
    "runs": [
     {
      "id": "c5ab109d-832b-4da5-bb9a-c6b5b38e41c7",
      "name": "Riverbend north, morning",
      "over": false,
      "tier": "c71e6a6c-7efb-421f-a9ae-9f862f483d23",
      "seats": 71,
      "stops": [
       {
        "at": "07:20",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "05890971-dd10-4b8b-b8eb-9e480c605a42"
       },
       {
        "at": "07:26",
        "name": "Sample Oak Street at 1st",
        "stop": "800a84f9-8a3b-4da3-affe-748567161cf6"
       },
       {
        "at": "07:32",
        "name": "Sample Oak Street at 4th",
        "stop": "8b4def62-1505-4534-9d18-85cd82e93579"
       },
       {
        "at": "07:38",
        "name": "Sample Creek Road at Mill",
        "stop": "abbfbc77-9dd6-4ace-8c19-faa5e3b16a0c"
       }
      ],
      "active": true,
      "campus": "04d6a597-7a16-4dd3-9eef-78240e993eef",
      "riders": 14,
      "direction": "To school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     },
     {
      "id": "2d990f9c-5d56-400d-a745-f805eba54218",
      "name": "Riverbend north, afternoon",
      "over": false,
      "tier": "c71e6a6c-7efb-421f-a9ae-9f862f483d23",
      "seats": 71,
      "stops": [
       {
        "at": "15:35",
        "name": "Sample Creek Road at Mill",
        "stop": "abbfbc77-9dd6-4ace-8c19-faa5e3b16a0c"
       },
       {
        "at": "15:41",
        "name": "Sample Oak Street at 4th",
        "stop": "8b4def62-1505-4534-9d18-85cd82e93579"
       },
       {
        "at": "15:47",
        "name": "Sample Oak Street at 1st",
        "stop": "800a84f9-8a3b-4da3-affe-748567161cf6"
       },
       {
        "at": "15:53",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "05890971-dd10-4b8b-b8eb-9e480c605a42"
       }
      ],
      "active": true,
      "campus": "04d6a597-7a16-4dd3-9eef-78240e993eef",
      "riders": 14,
      "direction": "From school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     }
    ],
    "depot": "f7963e54-6da8-4580-8225-a41eb3232249",
    "seats": 71,
    "active": true,
    "driver": "39d9e848-543c-443e-9dfc-6660bf669879",
    "vehicle": "a14a005a-f761-4b95-a56d-ded2b03e17b0",
    "depot_name": "Central bus barn",
    "driver_name": "Ruth Castillo",
    "vehicle_number": "101"
   },
   {
    "id": "c1f6f448-dfdb-4b4c-99ab-f9fb9bee9f2b",
    "name": "Route 4, Riverbend south",
    "runs": [
     {
      "id": "11684ec1-9040-4bcc-883a-9c2dc3625255",
      "name": "Riverbend south, morning",
      "over": false,
      "tier": "c71e6a6c-7efb-421f-a9ae-9f862f483d23",
      "seats": 47,
      "stops": [
       {
        "at": "07:25",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "783bba79-c7e2-4ef6-82a2-ab45402af215"
       },
       {
        "at": "07:31",
        "name": "Sample Prairie Lane at Elm",
        "stop": "d5384f55-82b5-44b9-8333-7568bc1a31c0"
       },
       {
        "at": "07:37",
        "name": "Sample Orchard Way",
        "stop": "b8780acc-613c-400c-ac9f-45c697666395"
       }
      ],
      "active": true,
      "campus": "04d6a597-7a16-4dd3-9eef-78240e993eef",
      "riders": 0,
      "direction": "To school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     },
     {
      "id": "6ba25789-59ba-440e-b97b-bfe21859566b",
      "name": "Riverbend south, afternoon",
      "over": false,
      "tier": "c71e6a6c-7efb-421f-a9ae-9f862f483d23",
      "seats": 47,
      "stops": [
       {
        "at": "15:35",
        "name": "Sample Orchard Way",
        "stop": "b8780acc-613c-400c-ac9f-45c697666395"
       },
       {
        "at": "15:41",
        "name": "Sample Prairie Lane at Elm",
        "stop": "d5384f55-82b5-44b9-8333-7568bc1a31c0"
       },
       {
        "at": "15:47",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "783bba79-c7e2-4ef6-82a2-ab45402af215"
       }
      ],
      "active": true,
      "campus": "04d6a597-7a16-4dd3-9eef-78240e993eef",
      "riders": 0,
      "direction": "From school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     }
    ],
    "depot": "f7963e54-6da8-4580-8225-a41eb3232249",
    "seats": 47,
    "active": true,
    "driver": null,
    "vehicle": "ca155444-1079-419a-9a94-ba0c78e5d54e",
    "depot_name": "Central bus barn",
    "driver_name": null,
    "vehicle_number": "104"
   }
  ],
  "sample": true,
  "allowed": true,
  "drivers": [
   {
    "id": "e340df1e-7a0a-4ad5-89bf-d2e7fbf5c3a1",
    "name": "Devon Marsh"
   },
   {
    "id": "0dcef72b-4190-4dec-a9db-9947fb520b16",
    "name": "Hana Kowalski"
   },
   {
    "id": "39d9e848-543c-443e-9dfc-6660bf669879",
    "name": "Ruth Castillo"
   }
  ],
  "campuses": [
   {
    "id": "3de0dd2b-7cae-4b79-9dab-8b416b3a1195",
    "name": "Founders High (demo)"
   },
   {
    "id": "929fa134-74fb-486e-b3aa-cb776baa8e83",
    "name": "Lakeview Middle (demo)"
   },
   {
    "id": "04d6a597-7a16-4dd3-9eef-78240e993eef",
    "name": "Riverbend Elementary (demo)"
   }
  ],
  "vehicles": [
   {
    "id": "3c7c24f9-c299-4ffd-9e51-fc657c3dc369",
    "label": "A1, School activity bus, 44 seats"
   },
   {
    "id": "a14a005a-f761-4b95-a56d-ded2b03e17b0",
    "label": "101, School bus, 71 seats"
   },
   {
    "id": "6bf14b36-12d2-4c98-a223-1cf7fec476fc",
    "label": "102, School bus, 71 seats"
   },
   {
    "id": "b9014450-40f9-4926-b0d0-6830cbe8b2f7",
    "label": "103, School bus, 20 seats"
   },
   {
    "id": "ca155444-1079-419a-9a94-ba0c78e5d54e",
    "label": "104, School bus, 47 seats"
   },
   {
    "id": "700e6781-41be-4361-9c55-8c3b6b43210a",
    "label": "105, School bus, 71 seats"
   }
  ],
  "can_route": true
 },
 "tr_map": {
  "runs": [
   {
    "id": "0531e8f5-71db-4387-8636-bd3db9b86bbb",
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
    "id": "aa81ed3f-9253-4752-84af-4c835f605e08",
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
    "id": "222d8b03-bb5b-47b5-b89c-9638c4580c1a",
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
    "id": "8b24c3ae-8179-462a-bd0f-551ed3265f95",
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
    "id": "c5ab109d-832b-4da5-bb9a-c6b5b38e41c7",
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
    "id": "2d990f9c-5d56-400d-a745-f805eba54218",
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
    "id": "11684ec1-9040-4bcc-883a-9c2dc3625255",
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
    "id": "6ba25789-59ba-440e-b97b-bfe21859566b",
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
    "id": "abbfbc77-9dd6-4ace-8c19-faa5e3b16a0c",
    "lat": 31.036,
    "lng": -96.996,
    "name": "Sample Creek Road at Mill",
    "runs": 4,
    "boarding": 16,
    "description": "Gravel pull-off on the east side"
   },
   {
    "id": "c2f5a475-2288-4d6a-881b-4fefea04df8b",
    "lat": 30.959,
    "lng": -97.012,
    "name": "Sample Depot Street at 9th",
    "runs": 2,
    "boarding": 8,
    "description": "Across from the feed store"
   },
   {
    "id": "800a84f9-8a3b-4da3-affe-748567161cf6",
    "lat": 31.024,
    "lng": -97.031,
    "name": "Sample Oak Street at 1st",
    "runs": 4,
    "boarding": 18,
    "description": "Corner by the mailbox cluster"
   },
   {
    "id": "8b4def62-1505-4534-9d18-85cd82e93579",
    "lat": 31.021,
    "lng": -97.018,
    "name": "Sample Oak Street at 4th",
    "runs": 2,
    "boarding": 8,
    "description": "In front of the park gate"
   },
   {
    "id": "b8780acc-613c-400c-ac9f-45c697666395",
    "lat": 30.967,
    "lng": -97.029,
    "name": "Sample Orchard Way",
    "runs": 4,
    "boarding": 8,
    "description": "Entrance to the apartments"
   },
   {
    "id": "783bba79-c7e2-4ef6-82a2-ab45402af215",
    "lat": 30.972,
    "lng": -96.959,
    "name": "Sample Prairie Lane at County Road 12",
    "runs": 4,
    "boarding": 8,
    "description": "By the green cattle gate"
   },
   {
    "id": "d5384f55-82b5-44b9-8333-7568bc1a31c0",
    "lat": 30.981,
    "lng": -96.973,
    "name": "Sample Prairie Lane at Elm",
    "runs": 4,
    "boarding": 8,
    "description": "Bus shelter"
   },
   {
    "id": "05890971-dd10-4b8b-b8eb-9e480c605a42",
    "lat": 31.058,
    "lng": -97.044,
    "name": "Sample Quarry Road at Farm Road 7",
    "runs": 4,
    "boarding": 16,
    "description": "Wide shoulder, north side"
   },
   {
    "id": "9d450bd9-6943-4334-852e-cb97311cdde4",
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
    "id": "f7963e54-6da8-4580-8225-a41eb3232249",
    "lat": 30.988,
    "lng": -97.02,
    "name": "Central bus barn"
   },
   {
    "id": "ba5f8496-dab7-408d-8900-3d6d92996389",
    "lat": 31.031,
    "lng": -96.994,
    "name": "North lot"
   }
  ],
  "sample": true,
  "allowed": true,
  "history": [
   {
    "at": "2026-12-07T23:08:36.58632+00:00",
    "by": "Sam Whitfield",
    "id": "fcd3abf0-ce62-40f8-a12d-38a1e407d955",
    "what": "stop",
    "label": "Moved Sample Ridge Court",
    "undone": false,
    "can_undo": true
   },
   {
    "at": "2026-09-29T23:26:36.58632+00:00",
    "by": "Sam Whitfield",
    "id": "5215b26c-c40b-450a-8fdd-475fdda5562a",
    "what": "stop",
    "label": "Added Sample Ridge Court",
    "undone": false,
    "can_undo": true
   },
   {
    "at": "2026-09-29T23:24:36.58632+00:00",
    "by": "Sam Whitfield",
    "id": "f826fab9-b8a6-4e32-812b-2d2c263d0df5",
    "what": "stop",
    "label": "Added Sample Quarry Road at Farm Road 7",
    "undone": false,
    "can_undo": true
   },
   {
    "at": "2026-09-29T23:22:36.58632+00:00",
    "by": "Sam Whitfield",
    "id": "6a89b08b-a672-41d5-8fd5-5241e2502ce6",
    "what": "stop",
    "label": "Added Sample Prairie Lane at Elm",
    "undone": false,
    "can_undo": true
   },
   {
    "at": "2026-09-29T23:20:36.58632+00:00",
    "by": "Sam Whitfield",
    "id": "a1e400ae-da2b-4647-8d92-cf6b2fd3f513",
    "what": "stop",
    "label": "Added Sample Prairie Lane at County Road 12",
    "undone": false,
    "can_undo": true
   },
   {
    "at": "2026-09-29T23:18:36.58632+00:00",
    "by": "Sam Whitfield",
    "id": "39dba307-7285-4162-b5d4-8605278832cf",
    "what": "stop",
    "label": "Added Sample Orchard Way",
    "undone": false,
    "can_undo": true
   },
   {
    "at": "2026-09-29T23:16:36.58632+00:00",
    "by": "Sam Whitfield",
    "id": "e4c8a23e-df29-479d-a8c8-e2694f621218",
    "what": "stop",
    "label": "Added Sample Oak Street at 4th",
    "undone": false,
    "can_undo": true
   },
   {
    "at": "2026-09-29T23:14:36.58632+00:00",
    "by": "Sam Whitfield",
    "id": "51676a07-63d4-4fa0-94ac-658845f73969",
    "what": "stop",
    "label": "Added Sample Oak Street at 1st",
    "undone": false,
    "can_undo": true
   },
   {
    "at": "2026-09-29T23:12:36.58632+00:00",
    "by": "Sam Whitfield",
    "id": "0988fc45-b449-4be3-b1a4-43c4b6a38bc4",
    "what": "stop",
    "label": "Added Sample Depot Street at 9th",
    "undone": false,
    "can_undo": true
   },
   {
    "at": "2026-09-29T23:10:36.58632+00:00",
    "by": "Sam Whitfield",
    "id": "5bb9ef4c-e4d7-42a4-9bf2-f6c635ced2e2",
    "what": "stop",
    "label": "Added Sample Creek Road at Mill",
    "undone": false,
    "can_undo": true
   }
  ],
  "can_route": true,
  "line_note": "Lines run straight from stop to stop in the order the run makes them. They are not the road the bus takes, and they measure nothing.",
  "stops_without_point": 0
 },
 "tr_run": {
  "id": "2d990f9c-5d56-400d-a745-f805eba54218",
  "name": "Riverbend north, afternoon",
  "route": "Route 1, Riverbend north",
  "seats": 71,
  "stops": [
   {
    "at": "15:35",
    "seq": 1,
    "name": "Sample Creek Road at Mill",
    "stop": "abbfbc77-9dd6-4ace-8c19-faa5e3b16a0c",
    "riders": 3,
    "description": "Gravel pull-off on the east side"
   },
   {
    "at": "15:41",
    "seq": 2,
    "name": "Sample Oak Street at 4th",
    "stop": "8b4def62-1505-4534-9d18-85cd82e93579",
    "riders": 4,
    "description": "In front of the park gate"
   },
   {
    "at": "15:47",
    "seq": 3,
    "name": "Sample Oak Street at 1st",
    "stop": "800a84f9-8a3b-4da3-affe-748567161cf6",
    "riders": 4,
    "description": "Corner by the mailbox cluster"
   },
   {
    "at": "15:53",
    "seq": 4,
    "name": "Sample Quarry Road at Farm Road 7",
    "stop": "05890971-dd10-4b8b-b8eb-9e480c605a42",
    "riders": 3,
    "description": "Wide shoulder, north side"
   }
  ],
  "active": true,
  "campus": "04d6a597-7a16-4dd3-9eef-78240e993eef",
  "riders": 14,
  "allowed": true,
  "route_id": "079c968f-3638-44a6-9bde-38c660511eb0",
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
    "id": "f7963e54-6da8-4580-8225-a41eb3232249",
    "name": "Central bus barn"
   },
   {
    "id": "ba5f8496-dab7-408d-8900-3d6d92996389",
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
    "id": "e340df1e-7a0a-4ad5-89bf-d2e7fbf5c3a1",
    "name": "Devon Marsh",
    "note": null,
    "depot": "f7963e54-6da8-4580-8225-a41eb3232249",
    "route": "Route 2, Lakeview south",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000012",
    "status": "Active",
    "depot_name": "Central bus barn"
   },
   {
    "id": "0dcef72b-4190-4dec-a9db-9947fb520b16",
    "name": "Hana Kowalski",
    "note": null,
    "depot": "ba5f8496-dab7-408d-8900-3d6d92996389",
    "route": "Route 3, Founders north",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000013",
    "status": "Active",
    "depot_name": "North lot"
   },
   {
    "id": "39d9e848-543c-443e-9dfc-6660bf669879",
    "name": "Ruth Castillo",
    "note": null,
    "depot": "f7963e54-6da8-4580-8225-a41eb3232249",
    "route": "Route 1, Riverbend north",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000011",
    "status": "Active",
    "depot_name": "Central bus barn"
   },
   {
    "id": "d5d7ff6a-2e40-4f99-baef-97e3c816b765",
    "name": "Otis Bell",
    "note": "On leave until spring (sample data)",
    "depot": "f7963e54-6da8-4580-8225-a41eb3232249",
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
    "id": "f7963e54-6da8-4580-8225-a41eb3232249",
    "lat": 30.988,
    "lng": -97.02,
    "name": "Central bus barn",
    "active": true,
    "address": "100 Sample Yard Road (made up)",
    "vehicles": 4
   },
   {
    "id": "ba5f8496-dab7-408d-8900-3d6d92996389",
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
    "id": "3c7c24f9-c299-4ffd-9e51-fc657c3dc369",
    "kind": "School activity bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "ba5f8496-dab7-408d-8900-3d6d92996389",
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
    "id": "a14a005a-f761-4b95-a56d-ded2b03e17b0",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "f7963e54-6da8-4580-8225-a41eb3232249",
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
    "id": "6bf14b36-12d2-4c98-a223-1cf7fec476fc",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "f7963e54-6da8-4580-8225-a41eb3232249",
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
    "id": "b9014450-40f9-4926-b0d0-6830cbe8b2f7",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "ba5f8496-dab7-408d-8900-3d6d92996389",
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
    "id": "ca155444-1079-419a-9a94-ba0c78e5d54e",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "f7963e54-6da8-4580-8225-a41eb3232249",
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
    "id": "700e6781-41be-4361-9c55-8c3b6b43210a",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": "In the shop: brakes (sample data)",
    "depot": "f7963e54-6da8-4580-8225-a41eb3232249",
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
  "id": "e68eb297-d3b4-4dd3-ad3e-edffa9f3fbb3",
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
