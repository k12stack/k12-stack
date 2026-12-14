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
    "id": "406e9239-4563-49a1-8da5-cf76478bb4ad",
    "name": "Willa Tran",
    "grade": "6",
    "campus": "ca634cfd-3c71-4a37-a813-0d04ec9d37c3",
    "review": "Student Records moved this rider to another campus. The old runs ended. Assign a run for the new campus.",
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "1f46ebab-7b11-4535-bd76-b896d9dabe5b",
    "name": "Abel Meyer",
    "grade": "3",
    "campus": "fa79fa2a-b4c5-455f-b985-d23b474c94cd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "2f655456-6846-409e-9015-3839d6dcc6a8",
     "assignment": "0463f4bf-e909-4e21-a4bc-84770cf67e6d"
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T12:30:40.471967+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "21b22db6-00b8-4654-887e-e6961ff00f2a",
     "assignment": "5b9ef169-20b1-4fc8-b298-6dca4aeedde0"
    }
   },
   {
    "id": "b57dd155-f262-46f1-b1e4-989347a35ced",
    "name": "Amara Santos",
    "grade": "K",
    "campus": "fa79fa2a-b4c5-455f-b985-d23b474c94cd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "a6c6c14c-18df-48c2-9352-458b4e6c38ad",
    "name": "Ana Patel",
    "grade": "12",
    "campus": "d21316fb-8588-45b8-9b54-853bd62ac802",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "99cf36e6-30b9-4cc5-9ddf-f56fec8235be",
     "assignment": "3f7cc4bb-7ff4-47bf-8bb3-abc2dfadc7c3"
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "f2f0c9d5-9a5c-48cc-86e0-9992f2555aaa",
     "assignment": "2ac19d18-c9a0-40a8-be83-6c58985c6237"
    }
   },
   {
    "id": "27d3e320-b709-48f2-b6d9-1cfad012295f",
    "name": "Ava Morales",
    "grade": "12",
    "campus": "d21316fb-8588-45b8-9b54-853bd62ac802",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "99cf36e6-30b9-4cc5-9ddf-f56fec8235be",
     "assignment": "6bccfaab-9163-40cf-aeb0-feb871e4a8ec"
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-14T12:30:40.471967+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "f2f0c9d5-9a5c-48cc-86e0-9992f2555aaa",
     "assignment": "d9db4c33-24bf-4338-a0f6-fc28502341af"
    }
   },
   {
    "id": "ac116000-b2fb-4c07-a561-6ed68a9942ae",
    "name": "Ben Lopez",
    "grade": "10",
    "campus": "d21316fb-8588-45b8-9b54-853bd62ac802",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "99cf36e6-30b9-4cc5-9ddf-f56fec8235be",
     "assignment": "0abdc2fc-955e-4981-8172-2e6e76e4c309"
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-14T12:30:40.471967+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "f2f0c9d5-9a5c-48cc-86e0-9992f2555aaa",
     "assignment": "e3c8beb2-522a-4cf3-b23f-e7ac6a654990"
    }
   },
   {
    "id": "109ebf1d-b27e-4c84-b4b9-ddf4de985aec",
    "name": "Caleb Reyes",
    "grade": "10",
    "campus": "d21316fb-8588-45b8-9b54-853bd62ac802",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "99cf36e6-30b9-4cc5-9ddf-f56fec8235be",
     "assignment": "4c0725fa-de0c-4047-8fce-2a972f0ce7d1"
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "f2f0c9d5-9a5c-48cc-86e0-9992f2555aaa",
     "assignment": "467b5de5-1f6e-4440-8fcb-3c811552ec44"
    }
   },
   {
    "id": "7e65c83b-1886-48c4-86c4-e466adec5658",
    "name": "Clara Nguyen",
    "grade": "10",
    "campus": "d21316fb-8588-45b8-9b54-853bd62ac802",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "99cf36e6-30b9-4cc5-9ddf-f56fec8235be",
     "assignment": "83e4b2ee-7c15-4185-bce0-06c9f031fd5f"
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "f2f0c9d5-9a5c-48cc-86e0-9992f2555aaa",
     "assignment": "b7f1f555-87d0-4ab8-8f8e-f959446f3e5c"
    }
   },
   {
    "id": "38f41dd1-de5d-4862-8cb5-fd702dd90c38",
    "name": "Cole Brooks",
    "grade": "K",
    "campus": "fa79fa2a-b4c5-455f-b985-d23b474c94cd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "2f655456-6846-409e-9015-3839d6dcc6a8",
     "assignment": "ee68ebdb-75f8-493e-b907-5d2d698dc9d3"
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "21b22db6-00b8-4654-887e-e6961ff00f2a",
     "assignment": "a6a51cfb-785f-454d-8021-5c006de53a73"
    }
   },
   {
    "id": "4c50f79f-2a6b-44ed-8866-c31595755c02",
    "name": "Daisy Ibarra",
    "grade": "7",
    "campus": "ca634cfd-3c71-4a37-a813-0d04ec9d37c3",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "59b17362-3d7c-4a47-9c09-6d37b4078ceb",
     "assignment": "2837373c-6b79-439e-a8e0-1a5e826a09ba"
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T12:30:40.471967+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "834b2f31-d744-47a5-8bad-a25b426f89be",
     "assignment": "39e9a01b-365e-44b6-ac28-940bcb288f87"
    }
   },
   {
    "id": "38cc48ba-64d7-4ae3-aec5-6a73aef7dd05",
    "name": "Dean Kim",
    "grade": "3",
    "campus": "fa79fa2a-b4c5-455f-b985-d23b474c94cd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "2f655456-6846-409e-9015-3839d6dcc6a8",
     "assignment": "18abd0c0-936f-4606-b000-01d323f47877"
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "21b22db6-00b8-4654-887e-e6961ff00f2a",
     "assignment": "a8dfb6cd-7b02-49ff-a8cc-a8cc50be969e"
    }
   },
   {
    "id": "74af7c67-5886-4e80-bbfe-cdea7affa6a2",
    "name": "Elena Harper",
    "grade": "12",
    "campus": "d21316fb-8588-45b8-9b54-853bd62ac802",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "99cf36e6-30b9-4cc5-9ddf-f56fec8235be",
     "assignment": "12fbbc4a-47f9-42f3-9dd2-4d04c45364a4"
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-14T12:30:40.471967+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "f2f0c9d5-9a5c-48cc-86e0-9992f2555aaa",
     "assignment": "56b6bb6c-6f5a-4b6b-bf24-c6e4c91a1b9e"
    }
   },
   {
    "id": "479b67da-e6bc-4f5d-80a8-097fe83160b1",
    "name": "Elena Tran",
    "grade": "10",
    "campus": "d21316fb-8588-45b8-9b54-853bd62ac802",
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-19T12:30:40.471967+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "5bb13b53-42ff-4fa7-bdc1-74d2dde55eaa",
    "name": "Eli Rivera",
    "grade": "K",
    "campus": "fa79fa2a-b4c5-455f-b985-d23b474c94cd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "9fa134e6-b3b3-4da0-9549-90109fd3e505",
    "name": "Esme Harper",
    "grade": "K",
    "campus": "fa79fa2a-b4c5-455f-b985-d23b474c94cd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "2f655456-6846-409e-9015-3839d6dcc6a8",
     "assignment": "8da3786f-49b7-4b8a-ac71-694e5f4a7c7a"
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T12:30:40.471967+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "21b22db6-00b8-4654-887e-e6961ff00f2a",
     "assignment": "d48d18df-7b07-4b8d-a082-fbb96e99c92c"
    }
   },
   {
    "id": "f2c73f94-5871-44a1-8016-80601d9b48cf",
    "name": "Ezra Flores",
    "grade": "6",
    "campus": "ca634cfd-3c71-4a37-a813-0d04ec9d37c3",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "59b17362-3d7c-4a47-9c09-6d37b4078ceb",
     "assignment": "70ac0997-3565-4137-853e-8efd9733f3d1"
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-14T12:30:40.471967+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "834b2f31-d744-47a5-8bad-a25b426f89be",
     "assignment": "a696f0fd-8a02-48f0-bace-b0c8b211f527"
    }
   },
   {
    "id": "2aae7ea7-ac32-48dd-8603-1934f981d1e7",
    "name": "Finn Brooks",
    "grade": "12",
    "campus": "d21316fb-8588-45b8-9b54-853bd62ac802",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "99cf36e6-30b9-4cc5-9ddf-f56fec8235be",
     "assignment": "2699969e-013d-476d-9bf5-7b9b0b7b07b5"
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "f2f0c9d5-9a5c-48cc-86e0-9992f2555aaa",
     "assignment": "6feb7a9b-dcfe-4648-8ea0-49e094b13a80"
    }
   },
   {
    "id": "c4dd0267-0d4a-4baf-ab57-8945fd6b22bd",
    "name": "Grant Reyes",
    "grade": "7",
    "campus": "ca634cfd-3c71-4a37-a813-0d04ec9d37c3",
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-19T12:30:40.471967+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "4a588830-b2cf-499a-acf9-1ce730a2a523",
    "name": "Hazel Greene",
    "grade": "6",
    "campus": "ca634cfd-3c71-4a37-a813-0d04ec9d37c3",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "59b17362-3d7c-4a47-9c09-6d37b4078ceb",
     "assignment": "90ca8c40-969b-41dc-b71a-d241759428b9"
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "834b2f31-d744-47a5-8bad-a25b426f89be",
     "assignment": "27eb9a29-a272-4fb2-8afe-0a7e863d3ae0"
    }
   },
   {
    "id": "63155c29-c935-4439-aadf-53353ad825c1",
    "name": "Hugo Wright",
    "grade": "3",
    "campus": "fa79fa2a-b4c5-455f-b985-d23b474c94cd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "d6906777-c464-4a99-ac35-0a4239ec2837",
    "name": "Idris Singh",
    "grade": "7",
    "campus": "ca634cfd-3c71-4a37-a813-0d04ec9d37c3",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "68c2257e-c5f6-4611-b846-2ca5786ab38c",
    "name": "Iris Alvarez",
    "grade": "6",
    "campus": "ca634cfd-3c71-4a37-a813-0d04ec9d37c3",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "59b17362-3d7c-4a47-9c09-6d37b4078ceb",
     "assignment": "1547dd67-ae08-4383-a55d-045cc1b0f833"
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "834b2f31-d744-47a5-8bad-a25b426f89be",
     "assignment": "9ef28320-7161-4c4c-aa93-f689302c3080"
    }
   },
   {
    "id": "0884e036-4213-4c69-a3c8-db5fe3aa6538",
    "name": "Ivy Mensah",
    "grade": "12",
    "campus": "d21316fb-8588-45b8-9b54-853bd62ac802",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "99cf36e6-30b9-4cc5-9ddf-f56fec8235be",
     "assignment": "7d03c7d6-2c37-4e20-ad7f-b06bd0352641"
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T12:30:40.471967+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "f2f0c9d5-9a5c-48cc-86e0-9992f2555aaa",
     "assignment": "6998d1f9-ff5d-48c6-92a1-dfcd65dea109"
    }
   },
   {
    "id": "95757613-4bb6-4273-a03d-c399baa17129",
    "name": "Jay Chen",
    "grade": "7",
    "campus": "ca634cfd-3c71-4a37-a813-0d04ec9d37c3",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "59b17362-3d7c-4a47-9c09-6d37b4078ceb",
     "assignment": "bb071e44-6bee-46b2-803f-d1b69b0783c1"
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "834b2f31-d744-47a5-8bad-a25b426f89be",
     "assignment": "a64f7ef0-9099-4814-9fc4-71231992d9a0"
    }
   },
   {
    "id": "bdafa313-ec50-4841-a5cd-61c908505db2",
    "name": "Jonah Lindqvist",
    "grade": "6",
    "campus": "ca634cfd-3c71-4a37-a813-0d04ec9d37c3",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "59b17362-3d7c-4a47-9c09-6d37b4078ceb",
     "assignment": "2bcc34d9-82b5-4435-9078-5db2e048ff71"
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "834b2f31-d744-47a5-8bad-a25b426f89be",
     "assignment": "2831dbb5-65a6-434e-8cd9-9669b1926bac"
    }
   },
   {
    "id": "e8d946d3-aa98-47a9-9fe4-555a5657a236",
    "name": "Jude Meyer",
    "grade": "10",
    "campus": "d21316fb-8588-45b8-9b54-853bd62ac802",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "99cf36e6-30b9-4cc5-9ddf-f56fec8235be",
     "assignment": "eccf83ac-b8f0-4b89-96cb-580a78e939dc"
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "f2f0c9d5-9a5c-48cc-86e0-9992f2555aaa",
     "assignment": "39bf701a-3bea-4172-93b7-4c9f8043ce8b"
    }
   },
   {
    "id": "b5af5b26-8cdb-4ff5-91a6-2e6172fa92d5",
    "name": "June Okoye",
    "grade": "K",
    "campus": "fa79fa2a-b4c5-455f-b985-d23b474c94cd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "2f655456-6846-409e-9015-3839d6dcc6a8",
     "assignment": "a6111f44-acb4-41ee-828d-e59a2a4e1638"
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "21b22db6-00b8-4654-887e-e6961ff00f2a",
     "assignment": "67c40500-db40-47ce-9ce5-46b04553fbad"
    }
   },
   {
    "id": "7333c6b6-ae3e-4a4a-950a-bca5a044a670",
    "name": "Kira Nguyen",
    "grade": "3",
    "campus": "fa79fa2a-b4c5-455f-b985-d23b474c94cd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "2f655456-6846-409e-9015-3839d6dcc6a8",
     "assignment": "ce2d9335-7efa-486d-b1f2-07de335ae421"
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-14T12:30:40.471967+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "21b22db6-00b8-4654-887e-e6961ff00f2a",
     "assignment": "d4a3bd1e-34ad-41aa-9dc2-5979f481cba9"
    }
   },
   {
    "id": "6686d29a-cfa9-476e-88f0-6d2ca4f0babf",
    "name": "Kofi Novak",
    "grade": "7",
    "campus": "ca634cfd-3c71-4a37-a813-0d04ec9d37c3",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "59b17362-3d7c-4a47-9c09-6d37b4078ceb",
     "assignment": "2fd2cc8c-d2a7-489c-a0bd-3ed5774102bc"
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T12:30:40.471967+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "834b2f31-d744-47a5-8bad-a25b426f89be",
     "assignment": "1c1775d9-334b-47bb-aab0-6c1d64f67e97"
    }
   },
   {
    "id": "4b3de1dd-4296-4f75-a95e-3c96a0d89a8d",
    "name": "Lena Ibarra",
    "grade": "3",
    "campus": "fa79fa2a-b4c5-455f-b985-d23b474c94cd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "2f655456-6846-409e-9015-3839d6dcc6a8",
     "assignment": "1446481c-5bdf-4c61-a24f-d76bf9b96fd8"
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-14T12:30:40.471967+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "21b22db6-00b8-4654-887e-e6961ff00f2a",
     "assignment": "1c01cd24-2dab-49cf-8073-1ae26cfd9a62"
    }
   },
   {
    "id": "bc8a9950-2418-42de-a533-e7c5b1688837",
    "name": "Leo Hughes",
    "grade": "6",
    "campus": "ca634cfd-3c71-4a37-a813-0d04ec9d37c3",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "59b17362-3d7c-4a47-9c09-6d37b4078ceb",
     "assignment": "a6225b68-2a7d-48fa-879b-aa88b18c9754"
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-14T12:30:40.471967+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "834b2f31-d744-47a5-8bad-a25b426f89be",
     "assignment": "ac9eb246-f998-4c7f-9201-2da05cd8c92c"
    }
   },
   {
    "id": "797bd618-a30c-4175-aadc-a72dd60bd3af",
    "name": "Liam Wright",
    "grade": "12",
    "campus": "d21316fb-8588-45b8-9b54-853bd62ac802",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Founders High (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "9d590406-1766-45a9-b3dd-0d62a0aad2c5",
    "name": "Lucy Schmidt",
    "grade": "10",
    "campus": "d21316fb-8588-45b8-9b54-853bd62ac802",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "99cf36e6-30b9-4cc5-9ddf-f56fec8235be",
     "assignment": "202285a1-2d30-4e24-82bc-9960acf56d4b"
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "f2f0c9d5-9a5c-48cc-86e0-9992f2555aaa",
     "assignment": "1dacb3d2-362f-417f-8409-54ddfc350822"
    }
   },
   {
    "id": "b20b11df-512d-41bd-9f32-5018f166c1db",
    "name": "Luke Walsh",
    "grade": "12",
    "campus": "d21316fb-8588-45b8-9b54-853bd62ac802",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Founders High (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "414e7690-c941-4aa6-ae7e-d8017781e87b",
    "name": "Mateo Singh",
    "grade": "6",
    "campus": "ca634cfd-3c71-4a37-a813-0d04ec9d37c3",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "114e5108-5c22-4dea-8dd5-dc40cf16014b",
    "name": "Maya Santos",
    "grade": "12",
    "campus": "d21316fb-8588-45b8-9b54-853bd62ac802",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "99cf36e6-30b9-4cc5-9ddf-f56fec8235be",
     "assignment": "4f92db98-3a9e-4584-9b58-1ab4928cabb9"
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T12:30:40.471967+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "f2f0c9d5-9a5c-48cc-86e0-9992f2555aaa",
     "assignment": "95ea4587-677c-4ea6-8aa8-11ec6cd870f8"
    }
   },
   {
    "id": "61ed4575-c3d7-454a-99e0-56afdca4f1ab",
    "name": "Mia Rivera",
    "grade": "3",
    "campus": "fa79fa2a-b4c5-455f-b985-d23b474c94cd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "3ae0eefc-8969-4b61-bb9f-0037611163dc",
    "name": "Miles Haddad",
    "grade": "6",
    "campus": "ca634cfd-3c71-4a37-a813-0d04ec9d37c3",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "59b17362-3d7c-4a47-9c09-6d37b4078ceb",
     "assignment": "efc0d196-a835-435b-8aed-0a5fa4e89423"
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "834b2f31-d744-47a5-8bad-a25b426f89be",
     "assignment": "67c803e0-cb4a-450d-96f9-ef09e71e1c09"
    }
   },
   {
    "id": "1e30f9eb-fd18-4bf8-a3d6-75c9f5e177ba",
    "name": "Miles Kim",
    "grade": "10",
    "campus": "d21316fb-8588-45b8-9b54-853bd62ac802",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "99cf36e6-30b9-4cc5-9ddf-f56fec8235be",
     "assignment": "0cf00419-4757-487a-9457-c7e1cdd536b8"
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "f2f0c9d5-9a5c-48cc-86e0-9992f2555aaa",
     "assignment": "539bd779-67bf-4039-837d-60707cd39d55"
    }
   },
   {
    "id": "4f387a0d-3212-484f-8463-f4a711b315bb",
    "name": "Mina Khan",
    "grade": "7",
    "campus": "ca634cfd-3c71-4a37-a813-0d04ec9d37c3",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "59b17362-3d7c-4a47-9c09-6d37b4078ceb",
     "assignment": "3f026551-88f1-4a05-a372-2fe88776f7b0"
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "834b2f31-d744-47a5-8bad-a25b426f89be",
     "assignment": "2dcb3b37-6128-4e31-9cbe-3af28408b07d"
    }
   },
   {
    "id": "e8e492b1-a32c-485b-9840-c4cea3a3ab55",
    "name": "Mina Mensah",
    "grade": "3",
    "campus": "fa79fa2a-b4c5-455f-b985-d23b474c94cd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "2f655456-6846-409e-9015-3839d6dcc6a8",
     "assignment": "bf7efa6b-802b-4b05-b866-6611fe3d5626"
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "21b22db6-00b8-4654-887e-e6961ff00f2a",
     "assignment": "405c6926-2349-43d1-8e59-1e61d7f8bed0"
    }
   },
   {
    "id": "4b37f1d0-1415-45c6-a45e-61a47dbb8b3a",
    "name": "Naomi Ortega",
    "grade": "K",
    "campus": "fa79fa2a-b4c5-455f-b985-d23b474c94cd",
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-19T12:30:40.471967+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "cb0a4f3f-1bfa-46c5-b06c-728053e72ee1",
    "name": "Nico Dawson",
    "grade": "7",
    "campus": "ca634cfd-3c71-4a37-a813-0d04ec9d37c3",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "59b17362-3d7c-4a47-9c09-6d37b4078ceb",
     "assignment": "e03736d8-3d5d-4809-a83b-854e6a78f4af"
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T12:30:40.471967+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "834b2f31-d744-47a5-8bad-a25b426f89be",
     "assignment": "da6b8f3f-9d16-4d42-9e0e-08b315bfaf6a"
    }
   },
   {
    "id": "5a2322f7-12bd-4079-880c-42d5cc360101",
    "name": "Nina Castillo",
    "grade": "10",
    "campus": "d21316fb-8588-45b8-9b54-853bd62ac802",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "99cf36e6-30b9-4cc5-9ddf-f56fec8235be",
     "assignment": "e723d56c-1c90-4550-8129-8d2dd088c57d"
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-14T12:30:40.471967+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "f2f0c9d5-9a5c-48cc-86e0-9992f2555aaa",
     "assignment": "94fdf42b-5e42-408d-aab8-051986af7b5a"
    }
   },
   {
    "id": "fdcccf56-58f4-4667-946b-494a053d7852",
    "name": "Noah Bennett",
    "grade": "12",
    "campus": "d21316fb-8588-45b8-9b54-853bd62ac802",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "99cf36e6-30b9-4cc5-9ddf-f56fec8235be",
     "assignment": "494314b1-cf28-4583-b0a8-2f9ee9a795d2"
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "f2f0c9d5-9a5c-48cc-86e0-9992f2555aaa",
     "assignment": "68178fb5-329b-4b8b-8645-de89a3446fa2"
    }
   },
   {
    "id": "647fc735-8308-4a09-a427-09c2d67bd221",
    "name": "Nora Okafor",
    "grade": "6",
    "campus": "ca634cfd-3c71-4a37-a813-0d04ec9d37c3",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "59b17362-3d7c-4a47-9c09-6d37b4078ceb",
     "assignment": "9c2a4097-77c4-49fc-8d5d-6daaf6fdede9"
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "834b2f31-d744-47a5-8bad-a25b426f89be",
     "assignment": "293ee15f-2248-4293-933f-6c80f30832a0"
    }
   },
   {
    "id": "6a7ab1e5-a0fa-4d1f-aacb-c9c20b0b7985",
    "name": "Omar Novak",
    "grade": "10",
    "campus": "d21316fb-8588-45b8-9b54-853bd62ac802",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "99cf36e6-30b9-4cc5-9ddf-f56fec8235be",
     "assignment": "897aad35-9327-4f49-bdb9-5380f0e8ed54"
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T12:30:40.471967+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "f2f0c9d5-9a5c-48cc-86e0-9992f2555aaa",
     "assignment": "cb2d33e5-4880-4692-9084-93b59629161a"
    }
   },
   {
    "id": "da9c2dc6-7bd5-4c12-ac69-5f6fb3d0fa5f",
    "name": "Opal Morales",
    "grade": "3",
    "campus": "fa79fa2a-b4c5-455f-b985-d23b474c94cd",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "2f655456-6846-409e-9015-3839d6dcc6a8",
     "assignment": "daa1b907-59a8-4155-bf2b-b025fe2ff0fc"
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
     "recorded_at": "2026-12-14T12:30:40.471967+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "21b22db6-00b8-4654-887e-e6961ff00f2a",
     "assignment": "ea18d72a-0eb3-455b-86b3-8704c077d883"
    }
   }
  ],
  "sample": true,
  "allowed": true,
  "campuses": [
   {
    "id": "d21316fb-8588-45b8-9b54-853bd62ac802",
    "name": "Founders High (demo)"
   },
   {
    "id": "ca634cfd-3c71-4a37-a813-0d04ec9d37c3",
    "name": "Lakeview Middle (demo)"
   },
   {
    "id": "fa79fa2a-b4c5-455f-b985-d23b474c94cd",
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
    "id": "85f95de8-68a5-4e4b-883c-b7ca4ef4e077",
    "lat": 31.036,
    "lng": -96.996,
    "name": "Sample Creek Road at Mill",
    "runs": 4,
    "active": true,
    "description": "Gravel pull-off on the east side"
   },
   {
    "id": "88df23f9-0826-4300-b0fc-5a1cd31cc424",
    "lat": 30.959,
    "lng": -97.012,
    "name": "Sample Depot Street at 9th",
    "runs": 2,
    "active": true,
    "description": "Across from the feed store"
   },
   {
    "id": "f8cba00e-765b-411b-af2b-87508379c76d",
    "lat": 31.024,
    "lng": -97.031,
    "name": "Sample Oak Street at 1st",
    "runs": 4,
    "active": true,
    "description": "Corner by the mailbox cluster"
   },
   {
    "id": "e859be1a-3b43-46e8-889e-4d9b71ef879f",
    "lat": 31.021,
    "lng": -97.018,
    "name": "Sample Oak Street at 4th",
    "runs": 2,
    "active": true,
    "description": "In front of the park gate"
   },
   {
    "id": "d312814a-e5ad-4c99-a594-469b6f9b2589",
    "lat": 30.967,
    "lng": -97.029,
    "name": "Sample Orchard Way",
    "runs": 4,
    "active": true,
    "description": "Entrance to the apartments"
   },
   {
    "id": "0b39dd55-e87d-46e5-a21b-3cc2b5609993",
    "lat": 30.972,
    "lng": -96.959,
    "name": "Sample Prairie Lane at County Road 12",
    "runs": 4,
    "active": true,
    "description": "By the green cattle gate"
   },
   {
    "id": "bdbee050-ace0-49db-9bb2-cc5b1ceba971",
    "lat": 30.981,
    "lng": -96.973,
    "name": "Sample Prairie Lane at Elm",
    "runs": 4,
    "active": true,
    "description": "Bus shelter"
   },
   {
    "id": "188822a0-4c3e-4706-a638-483b4593b876",
    "lat": 31.058,
    "lng": -97.044,
    "name": "Sample Quarry Road at Farm Road 7",
    "runs": 4,
    "active": true,
    "description": "Wide shoulder, north side"
   },
   {
    "id": "b1a93e35-e017-4a16-9b84-49a974ee3ec8",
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
    "id": "8cd914be-dc53-4cdd-9d34-a4159f0b6d7e",
    "name": "Tier 1, high school",
    "note": null,
    "campuses": [
     "d21316fb-8588-45b8-9b54-853bd62ac802"
    ],
    "bells_from": "Entered by Transportation. Campus bell schedules are not in the system yet.",
    "campus_names": [
     "Founders High (demo)"
    ],
    "morning_bell": "07:25",
    "afternoon_bell": "14:35"
   },
   {
    "id": "c116a46a-6bf0-4caf-964b-7fc4c06c5541",
    "name": "Tier 2, elementary",
    "note": null,
    "campuses": [
     "fa79fa2a-b4c5-455f-b985-d23b474c94cd"
    ],
    "bells_from": "Entered by Transportation. Campus bell schedules are not in the system yet.",
    "campus_names": [
     "Riverbend Elementary (demo)"
    ],
    "morning_bell": "08:05",
    "afternoon_bell": "15:20"
   },
   {
    "id": "aeffd77a-0f5f-4a5b-97fa-b61d333bc3c0",
    "name": "Tier 3, middle school",
    "note": null,
    "campuses": [
     "ca634cfd-3c71-4a37-a813-0d04ec9d37c3"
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
    "id": "3b142cc6-bf6a-4737-969b-7c95f55662b8",
    "name": "Central bus barn"
   },
   {
    "id": "c3d573db-a832-4a7d-972b-a06ba7d88b4c",
    "name": "North lot"
   }
  ],
  "routes": [
   {
    "id": "88fa086c-bf2b-4bf3-821e-7574b5d64704",
    "name": "Route 2, Lakeview south",
    "runs": [
     {
      "id": "59b17362-3d7c-4a47-9c09-6d37b4078ceb",
      "name": "Lakeview south, morning",
      "over": false,
      "tier": "aeffd77a-0f5f-4a5b-97fa-b61d333bc3c0",
      "seats": 71,
      "stops": [
       {
        "at": "08:05",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "0b39dd55-e87d-46e5-a21b-3cc2b5609993"
       },
       {
        "at": "08:11",
        "name": "Sample Prairie Lane at Elm",
        "stop": "bdbee050-ace0-49db-9bb2-cc5b1ceba971"
       },
       {
        "at": "08:17",
        "name": "Sample Depot Street at 9th",
        "stop": "88df23f9-0826-4300-b0fc-5a1cd31cc424"
       },
       {
        "at": "08:23",
        "name": "Sample Orchard Way",
        "stop": "d312814a-e5ad-4c99-a594-469b6f9b2589"
       }
      ],
      "active": true,
      "campus": "ca634cfd-3c71-4a37-a813-0d04ec9d37c3",
      "riders": 16,
      "direction": "To school",
      "tier_name": "Tier 3, middle school",
      "campus_name": "Lakeview Middle (demo)"
     },
     {
      "id": "834b2f31-d744-47a5-8bad-a25b426f89be",
      "name": "Lakeview south, afternoon",
      "over": false,
      "tier": "aeffd77a-0f5f-4a5b-97fa-b61d333bc3c0",
      "seats": 71,
      "stops": [
       {
        "at": "16:20",
        "name": "Sample Orchard Way",
        "stop": "d312814a-e5ad-4c99-a594-469b6f9b2589"
       },
       {
        "at": "16:26",
        "name": "Sample Depot Street at 9th",
        "stop": "88df23f9-0826-4300-b0fc-5a1cd31cc424"
       },
       {
        "at": "16:32",
        "name": "Sample Prairie Lane at Elm",
        "stop": "bdbee050-ace0-49db-9bb2-cc5b1ceba971"
       },
       {
        "at": "16:38",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "0b39dd55-e87d-46e5-a21b-3cc2b5609993"
       }
      ],
      "active": true,
      "campus": "ca634cfd-3c71-4a37-a813-0d04ec9d37c3",
      "riders": 16,
      "direction": "From school",
      "tier_name": "Tier 3, middle school",
      "campus_name": "Lakeview Middle (demo)"
     }
    ],
    "depot": "3b142cc6-bf6a-4737-969b-7c95f55662b8",
    "seats": 71,
    "active": true,
    "driver": "18a9e6c6-7e46-45e9-9771-1be411f6d998",
    "vehicle": "31572509-a65f-44e1-97de-3bd4c2dadf9a",
    "depot_name": "Central bus barn",
    "driver_name": "Devon Marsh",
    "vehicle_number": "102"
   },
   {
    "id": "f4640b92-cbc9-4562-85ff-9af7d0d44004",
    "name": "Route 3, Founders north",
    "runs": [
     {
      "id": "99cf36e6-30b9-4cc5-9ddf-f56fec8235be",
      "name": "Founders north, morning",
      "over": true,
      "tier": "8cd914be-dc53-4cdd-9d34-a4159f0b6d7e",
      "seats": 20,
      "stops": [
       {
        "at": "06:40",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "188822a0-4c3e-4706-a638-483b4593b876"
       },
       {
        "at": "06:46",
        "name": "Sample Ridge Court",
        "stop": "b1a93e35-e017-4a16-9b84-49a974ee3ec8"
       },
       {
        "at": "06:52",
        "name": "Sample Creek Road at Mill",
        "stop": "85f95de8-68a5-4e4b-883c-b7ca4ef4e077"
       },
       {
        "at": "06:58",
        "name": "Sample Oak Street at 1st",
        "stop": "f8cba00e-765b-411b-af2b-87508379c76d"
       }
      ],
      "active": true,
      "campus": "d21316fb-8588-45b8-9b54-853bd62ac802",
      "riders": 21,
      "direction": "To school",
      "tier_name": "Tier 1, high school",
      "campus_name": "Founders High (demo)"
     },
     {
      "id": "f2f0c9d5-9a5c-48cc-86e0-9992f2555aaa",
      "name": "Founders north, afternoon",
      "over": true,
      "tier": "8cd914be-dc53-4cdd-9d34-a4159f0b6d7e",
      "seats": 20,
      "stops": [
       {
        "at": "14:50",
        "name": "Sample Oak Street at 1st",
        "stop": "f8cba00e-765b-411b-af2b-87508379c76d"
       },
       {
        "at": "14:56",
        "name": "Sample Creek Road at Mill",
        "stop": "85f95de8-68a5-4e4b-883c-b7ca4ef4e077"
       },
       {
        "at": "15:02",
        "name": "Sample Ridge Court",
        "stop": "b1a93e35-e017-4a16-9b84-49a974ee3ec8"
       },
       {
        "at": "15:08",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "188822a0-4c3e-4706-a638-483b4593b876"
       }
      ],
      "active": true,
      "campus": "d21316fb-8588-45b8-9b54-853bd62ac802",
      "riders": 21,
      "direction": "From school",
      "tier_name": "Tier 1, high school",
      "campus_name": "Founders High (demo)"
     }
    ],
    "depot": "c3d573db-a832-4a7d-972b-a06ba7d88b4c",
    "seats": 20,
    "active": true,
    "driver": "5396785a-5882-4429-8045-7617fcddd2b7",
    "vehicle": "c37bf853-a59c-41e1-a6f1-d8c055a26b87",
    "depot_name": "North lot",
    "driver_name": "Hana Kowalski",
    "vehicle_number": "103"
   },
   {
    "id": "dc0a6885-a17f-42cb-94d1-753b966dffa1",
    "name": "Route 1, Riverbend north",
    "runs": [
     {
      "id": "2f655456-6846-409e-9015-3839d6dcc6a8",
      "name": "Riverbend north, morning",
      "over": false,
      "tier": "c116a46a-6bf0-4caf-964b-7fc4c06c5541",
      "seats": 71,
      "stops": [
       {
        "at": "07:20",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "188822a0-4c3e-4706-a638-483b4593b876"
       },
       {
        "at": "07:26",
        "name": "Sample Oak Street at 1st",
        "stop": "f8cba00e-765b-411b-af2b-87508379c76d"
       },
       {
        "at": "07:32",
        "name": "Sample Oak Street at 4th",
        "stop": "e859be1a-3b43-46e8-889e-4d9b71ef879f"
       },
       {
        "at": "07:38",
        "name": "Sample Creek Road at Mill",
        "stop": "85f95de8-68a5-4e4b-883c-b7ca4ef4e077"
       }
      ],
      "active": true,
      "campus": "fa79fa2a-b4c5-455f-b985-d23b474c94cd",
      "riders": 14,
      "direction": "To school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     },
     {
      "id": "21b22db6-00b8-4654-887e-e6961ff00f2a",
      "name": "Riverbend north, afternoon",
      "over": false,
      "tier": "c116a46a-6bf0-4caf-964b-7fc4c06c5541",
      "seats": 71,
      "stops": [
       {
        "at": "15:35",
        "name": "Sample Creek Road at Mill",
        "stop": "85f95de8-68a5-4e4b-883c-b7ca4ef4e077"
       },
       {
        "at": "15:41",
        "name": "Sample Oak Street at 4th",
        "stop": "e859be1a-3b43-46e8-889e-4d9b71ef879f"
       },
       {
        "at": "15:47",
        "name": "Sample Oak Street at 1st",
        "stop": "f8cba00e-765b-411b-af2b-87508379c76d"
       },
       {
        "at": "15:53",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "188822a0-4c3e-4706-a638-483b4593b876"
       }
      ],
      "active": true,
      "campus": "fa79fa2a-b4c5-455f-b985-d23b474c94cd",
      "riders": 14,
      "direction": "From school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     }
    ],
    "depot": "3b142cc6-bf6a-4737-969b-7c95f55662b8",
    "seats": 71,
    "active": true,
    "driver": "bb66a1ff-58a0-421b-9850-9bdff74406e1",
    "vehicle": "aeb80fbf-2959-4b08-b837-0fcc1dc68fdc",
    "depot_name": "Central bus barn",
    "driver_name": "Ruth Castillo",
    "vehicle_number": "101"
   },
   {
    "id": "4c6db2bb-bf48-4628-9cff-2ebe9858d8ca",
    "name": "Route 4, Riverbend south",
    "runs": [
     {
      "id": "9323c8e3-961b-4fa0-821f-f063111eb61a",
      "name": "Riverbend south, morning",
      "over": false,
      "tier": "c116a46a-6bf0-4caf-964b-7fc4c06c5541",
      "seats": 47,
      "stops": [
       {
        "at": "07:25",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "0b39dd55-e87d-46e5-a21b-3cc2b5609993"
       },
       {
        "at": "07:31",
        "name": "Sample Prairie Lane at Elm",
        "stop": "bdbee050-ace0-49db-9bb2-cc5b1ceba971"
       },
       {
        "at": "07:37",
        "name": "Sample Orchard Way",
        "stop": "d312814a-e5ad-4c99-a594-469b6f9b2589"
       }
      ],
      "active": true,
      "campus": "fa79fa2a-b4c5-455f-b985-d23b474c94cd",
      "riders": 0,
      "direction": "To school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     },
     {
      "id": "e49542c3-099f-4bc4-8810-260df1609141",
      "name": "Riverbend south, afternoon",
      "over": false,
      "tier": "c116a46a-6bf0-4caf-964b-7fc4c06c5541",
      "seats": 47,
      "stops": [
       {
        "at": "15:35",
        "name": "Sample Orchard Way",
        "stop": "d312814a-e5ad-4c99-a594-469b6f9b2589"
       },
       {
        "at": "15:41",
        "name": "Sample Prairie Lane at Elm",
        "stop": "bdbee050-ace0-49db-9bb2-cc5b1ceba971"
       },
       {
        "at": "15:47",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "0b39dd55-e87d-46e5-a21b-3cc2b5609993"
       }
      ],
      "active": true,
      "campus": "fa79fa2a-b4c5-455f-b985-d23b474c94cd",
      "riders": 0,
      "direction": "From school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     }
    ],
    "depot": "3b142cc6-bf6a-4737-969b-7c95f55662b8",
    "seats": 47,
    "active": true,
    "driver": null,
    "vehicle": "8ef5d92b-f0d2-4337-98b4-72bb0e54a42c",
    "depot_name": "Central bus barn",
    "driver_name": null,
    "vehicle_number": "104"
   }
  ],
  "sample": true,
  "allowed": true,
  "drivers": [
   {
    "id": "18a9e6c6-7e46-45e9-9771-1be411f6d998",
    "name": "Devon Marsh"
   },
   {
    "id": "5396785a-5882-4429-8045-7617fcddd2b7",
    "name": "Hana Kowalski"
   },
   {
    "id": "bb66a1ff-58a0-421b-9850-9bdff74406e1",
    "name": "Ruth Castillo"
   }
  ],
  "campuses": [
   {
    "id": "d21316fb-8588-45b8-9b54-853bd62ac802",
    "name": "Founders High (demo)"
   },
   {
    "id": "ca634cfd-3c71-4a37-a813-0d04ec9d37c3",
    "name": "Lakeview Middle (demo)"
   },
   {
    "id": "fa79fa2a-b4c5-455f-b985-d23b474c94cd",
    "name": "Riverbend Elementary (demo)"
   }
  ],
  "vehicles": [
   {
    "id": "c48a3eec-1d90-426a-be8e-2c3139637cd9",
    "label": "A1, School activity bus, 44 seats"
   },
   {
    "id": "aeb80fbf-2959-4b08-b837-0fcc1dc68fdc",
    "label": "101, School bus, 71 seats"
   },
   {
    "id": "31572509-a65f-44e1-97de-3bd4c2dadf9a",
    "label": "102, School bus, 71 seats"
   },
   {
    "id": "c37bf853-a59c-41e1-a6f1-d8c055a26b87",
    "label": "103, School bus, 20 seats"
   },
   {
    "id": "8ef5d92b-f0d2-4337-98b4-72bb0e54a42c",
    "label": "104, School bus, 47 seats"
   },
   {
    "id": "195e9df7-1fd7-4645-b496-0f24e172ed0c",
    "label": "105, School bus, 71 seats"
   }
  ],
  "can_route": true
 },
 "tr_map": {
  "runs": [
   {
    "id": "59b17362-3d7c-4a47-9c09-6d37b4078ceb",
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
    "id": "834b2f31-d744-47a5-8bad-a25b426f89be",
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
    "id": "99cf36e6-30b9-4cc5-9ddf-f56fec8235be",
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
    "id": "f2f0c9d5-9a5c-48cc-86e0-9992f2555aaa",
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
    "id": "2f655456-6846-409e-9015-3839d6dcc6a8",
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
    "id": "21b22db6-00b8-4654-887e-e6961ff00f2a",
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
    "id": "9323c8e3-961b-4fa0-821f-f063111eb61a",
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
    "id": "e49542c3-099f-4bc4-8810-260df1609141",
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
    "id": "85f95de8-68a5-4e4b-883c-b7ca4ef4e077",
    "lat": 31.036,
    "lng": -96.996,
    "name": "Sample Creek Road at Mill",
    "runs": 4,
    "boarding": 16,
    "description": "Gravel pull-off on the east side"
   },
   {
    "id": "88df23f9-0826-4300-b0fc-5a1cd31cc424",
    "lat": 30.959,
    "lng": -97.012,
    "name": "Sample Depot Street at 9th",
    "runs": 2,
    "boarding": 8,
    "description": "Across from the feed store"
   },
   {
    "id": "f8cba00e-765b-411b-af2b-87508379c76d",
    "lat": 31.024,
    "lng": -97.031,
    "name": "Sample Oak Street at 1st",
    "runs": 4,
    "boarding": 18,
    "description": "Corner by the mailbox cluster"
   },
   {
    "id": "e859be1a-3b43-46e8-889e-4d9b71ef879f",
    "lat": 31.021,
    "lng": -97.018,
    "name": "Sample Oak Street at 4th",
    "runs": 2,
    "boarding": 8,
    "description": "In front of the park gate"
   },
   {
    "id": "d312814a-e5ad-4c99-a594-469b6f9b2589",
    "lat": 30.967,
    "lng": -97.029,
    "name": "Sample Orchard Way",
    "runs": 4,
    "boarding": 8,
    "description": "Entrance to the apartments"
   },
   {
    "id": "0b39dd55-e87d-46e5-a21b-3cc2b5609993",
    "lat": 30.972,
    "lng": -96.959,
    "name": "Sample Prairie Lane at County Road 12",
    "runs": 4,
    "boarding": 8,
    "description": "By the green cattle gate"
   },
   {
    "id": "bdbee050-ace0-49db-9bb2-cc5b1ceba971",
    "lat": 30.981,
    "lng": -96.973,
    "name": "Sample Prairie Lane at Elm",
    "runs": 4,
    "boarding": 8,
    "description": "Bus shelter"
   },
   {
    "id": "188822a0-4c3e-4706-a638-483b4593b876",
    "lat": 31.058,
    "lng": -97.044,
    "name": "Sample Quarry Road at Farm Road 7",
    "runs": 4,
    "boarding": 16,
    "description": "Wide shoulder, north side"
   },
   {
    "id": "b1a93e35-e017-4a16-9b84-49a974ee3ec8",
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
    "id": "3b142cc6-bf6a-4737-969b-7c95f55662b8",
    "lat": 30.988,
    "lng": -97.02,
    "name": "Central bus barn"
   },
   {
    "id": "c3d573db-a832-4a7d-972b-a06ba7d88b4c",
    "lat": 31.031,
    "lng": -96.994,
    "name": "North lot"
   }
  ],
  "sample": true,
  "allowed": true,
  "history": [
   {
    "at": "2026-12-08T12:30:40.471967+00:00",
    "by": "Sam Whitfield",
    "id": "4d60e0f3-22c0-4f1b-a0b6-c61f7155400d",
    "what": "stop",
    "label": "Moved Sample Ridge Court",
    "undone": false,
    "can_undo": true
   },
   {
    "at": "2026-09-30T12:48:40.471967+00:00",
    "by": "Sam Whitfield",
    "id": "3a928bc4-c8b3-434e-8369-dfdb468701b8",
    "what": "stop",
    "label": "Added Sample Ridge Court",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-30T12:46:40.471967+00:00",
    "by": "Sam Whitfield",
    "id": "60dfced4-6be5-409a-bae5-418ca45327c5",
    "what": "stop",
    "label": "Added Sample Quarry Road at Farm Road 7",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-30T12:44:40.471967+00:00",
    "by": "Sam Whitfield",
    "id": "bbd02974-e124-40f1-aa18-8e755db7d9fc",
    "what": "stop",
    "label": "Added Sample Prairie Lane at Elm",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-30T12:42:40.471967+00:00",
    "by": "Sam Whitfield",
    "id": "d63bd671-8a22-40b2-9df4-aefac7320554",
    "what": "stop",
    "label": "Added Sample Prairie Lane at County Road 12",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-30T12:40:40.471967+00:00",
    "by": "Sam Whitfield",
    "id": "69854fb2-c7e4-4fb6-a0d8-d11fad45f031",
    "what": "stop",
    "label": "Added Sample Orchard Way",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-30T12:38:40.471967+00:00",
    "by": "Sam Whitfield",
    "id": "ffe9d797-2e81-4191-8cf5-08e0ab219b38",
    "what": "stop",
    "label": "Added Sample Oak Street at 4th",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-30T12:36:40.471967+00:00",
    "by": "Sam Whitfield",
    "id": "1dd40f9b-79fa-45bd-a684-a9a529eb4a70",
    "what": "stop",
    "label": "Added Sample Oak Street at 1st",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-30T12:34:40.471967+00:00",
    "by": "Sam Whitfield",
    "id": "b62fe438-948d-4f56-a4cd-fa756b77e221",
    "what": "stop",
    "label": "Added Sample Depot Street at 9th",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-30T12:32:40.471967+00:00",
    "by": "Sam Whitfield",
    "id": "03c2c633-1216-4d71-99e7-7870b7fc6cd0",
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
  "id": "21b22db6-00b8-4654-887e-e6961ff00f2a",
  "name": "Riverbend north, afternoon",
  "route": "Route 1, Riverbend north",
  "seats": 71,
  "stops": [
   {
    "at": "15:35",
    "seq": 1,
    "name": "Sample Creek Road at Mill",
    "stop": "85f95de8-68a5-4e4b-883c-b7ca4ef4e077",
    "riders": 3,
    "description": "Gravel pull-off on the east side"
   },
   {
    "at": "15:41",
    "seq": 2,
    "name": "Sample Oak Street at 4th",
    "stop": "e859be1a-3b43-46e8-889e-4d9b71ef879f",
    "riders": 4,
    "description": "In front of the park gate"
   },
   {
    "at": "15:47",
    "seq": 3,
    "name": "Sample Oak Street at 1st",
    "stop": "f8cba00e-765b-411b-af2b-87508379c76d",
    "riders": 4,
    "description": "Corner by the mailbox cluster"
   },
   {
    "at": "15:53",
    "seq": 4,
    "name": "Sample Quarry Road at Farm Road 7",
    "stop": "188822a0-4c3e-4706-a638-483b4593b876",
    "riders": 3,
    "description": "Wide shoulder, north side"
   }
  ],
  "active": true,
  "campus": "fa79fa2a-b4c5-455f-b985-d23b474c94cd",
  "riders": 14,
  "allowed": true,
  "route_id": "dc0a6885-a17f-42cb-94d1-753b966dffa1",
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
    "id": "3b142cc6-bf6a-4737-969b-7c95f55662b8",
    "name": "Central bus barn"
   },
   {
    "id": "c3d573db-a832-4a7d-972b-a06ba7d88b4c",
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
    "id": "18a9e6c6-7e46-45e9-9771-1be411f6d998",
    "name": "Devon Marsh",
    "note": null,
    "depot": "3b142cc6-bf6a-4737-969b-7c95f55662b8",
    "route": "Route 2, Lakeview south",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000012",
    "status": "Active",
    "depot_name": "Central bus barn"
   },
   {
    "id": "5396785a-5882-4429-8045-7617fcddd2b7",
    "name": "Hana Kowalski",
    "note": null,
    "depot": "c3d573db-a832-4a7d-972b-a06ba7d88b4c",
    "route": "Route 3, Founders north",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000013",
    "status": "Active",
    "depot_name": "North lot"
   },
   {
    "id": "bb66a1ff-58a0-421b-9850-9bdff74406e1",
    "name": "Ruth Castillo",
    "note": null,
    "depot": "3b142cc6-bf6a-4737-969b-7c95f55662b8",
    "route": "Route 1, Riverbend north",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000011",
    "status": "Active",
    "depot_name": "Central bus barn"
   },
   {
    "id": "f04fc0b3-c352-467b-89b5-7a09c4f7ffea",
    "name": "Otis Bell",
    "note": "On leave until spring (sample data)",
    "depot": "3b142cc6-bf6a-4737-969b-7c95f55662b8",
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
    "id": "3b142cc6-bf6a-4737-969b-7c95f55662b8",
    "lat": 30.988,
    "lng": -97.02,
    "name": "Central bus barn",
    "active": true,
    "address": "100 Sample Yard Road (made up)",
    "vehicles": 4
   },
   {
    "id": "c3d573db-a832-4a7d-972b-a06ba7d88b4c",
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
    "id": "c48a3eec-1d90-426a-be8e-2c3139637cd9",
    "kind": "School activity bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "c3d573db-a832-4a7d-972b-a06ba7d88b4c",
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
    "id": "aeb80fbf-2959-4b08-b837-0fcc1dc68fdc",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "3b142cc6-bf6a-4737-969b-7c95f55662b8",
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
    "id": "31572509-a65f-44e1-97de-3bd4c2dadf9a",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "3b142cc6-bf6a-4737-969b-7c95f55662b8",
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
    "id": "c37bf853-a59c-41e1-a6f1-d8c055a26b87",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "c3d573db-a832-4a7d-972b-a06ba7d88b4c",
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
    "id": "8ef5d92b-f0d2-4337-98b4-72bb0e54a42c",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "3b142cc6-bf6a-4737-969b-7c95f55662b8",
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
    "id": "195e9df7-1fd7-4645-b496-0f24e172ed0c",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": "In the shop: brakes (sample data)",
    "depot": "3b142cc6-bf6a-4737-969b-7c95f55662b8",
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
    "id": "ed600d0b-bb0a-4839-98c4-75458a9ac1d5",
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
    "policy": "6c941968-b0a0-4869-8f27-1efde5e5ea6a",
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
    "id": "d21316fb-8588-45b8-9b54-853bd62ac802",
    "lat": 30.972,
    "lng": -97.022,
    "name": "Founders High (demo)",
    "set_at": "2026-12-14T12:30:40.471967+00:00",
    "set_by": "Sam Whitfield",
    "source": "Transportation",
    "landmark": "Front door flagpole (made up for the demo)"
   },
   {
    "id": "ca634cfd-3c71-4a37-a813-0d04ec9d37c3",
    "lat": 30.948,
    "lng": -97.024,
    "name": "Lakeview Middle (demo)",
    "set_at": "2026-12-14T12:30:40.471967+00:00",
    "set_by": "Sam Whitfield",
    "source": "Transportation",
    "landmark": "Bus loop entrance (made up for the demo)"
   },
   {
    "id": "fa79fa2a-b4c5-455f-b985-d23b474c94cd",
    "lat": 30.97,
    "lng": -97.002,
    "name": "Riverbend Elementary (demo)",
    "set_at": "2026-12-14T12:30:40.471967+00:00",
    "set_by": "Sam Whitfield",
    "source": "Transportation",
    "landmark": "Front door flagpole (made up for the demo)"
   }
  ],
  "policies": [
   {
    "id": "6c941968-b0a0-4869-8f27-1efde5e5ea6a",
    "mine": true,
    "areas": 1,
    "state": "Confirmed",
    "title": "Hazardous traffic areas (sample data)",
    "kept_at": "Made-up board meeting, item 7 (sample data)",
    "ended_on": null,
    "adopted_on": "2026-05-28",
    "recorded_at": "2026-06-02T12:30:40.471967+00:00",
    "recorded_by": "Sam Whitfield",
    "confirmed_at": "2026-06-07T12:30:40.471967+00:00",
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
    "id": "ed600d0b-bb0a-4839-98c4-75458a9ac1d5",
    "kind": "Hazardous traffic conditions",
    "name": "Sample Depot Street crossing",
    "counts": true,
    "policy": "Hazardous traffic areas (sample data)",
    "why_not": null
   }
  ],
  "rider": "7e65c83b-1886-48c4-86c4-e466adec5658",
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
    "id": "ed600d0b-bb0a-4839-98c4-75458a9ac1d5",
    "name": "Sample Depot Street crossing"
   },
   "note": "Crossing at Sample Depot Street (sample data)",
   "basis": null,
   "state": "Pause and confirm",
   "detail": null,
   "category": "Hazardous area",
   "distance": 1.3,
   "recorded_at": "2026-12-14T12:30:40.471967+00:00",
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
  "id": "1f46ebab-7b11-4535-bd76-b896d9dabe5b",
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
