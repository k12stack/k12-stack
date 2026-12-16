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
    "id": "12f72577-869b-4c0d-9026-b79cdad00d47",
    "name": "Idris Singh",
    "grade": "7",
    "campus": "8c5bcf69-d704-4de2-affd-a85c67580f19",
    "review": "Student Records moved this rider to another campus. The old runs ended. Assign a run for the new campus.",
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "ed901679-9d1f-4e87-996c-a5fc299cd1b5",
    "name": "Abel Meyer",
    "grade": "3",
    "campus": "6fab867d-acca-4307-b5b0-324724f03fa7",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "404ca91a-8f07-4855-809e-9533ec61499e",
     "assignment": "f8dc804b-d3ac-4316-9914-86255e2c8a99"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T18:14:53.106344+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "26150a10-5ed7-4386-bd68-f78b72c1301b",
     "assignment": "b0861493-117c-412f-b7c3-31b3f1134174"
    }
   },
   {
    "id": "ef503611-4211-4448-890a-6441e2014ca3",
    "name": "Amara Santos",
    "grade": "K",
    "campus": "6fab867d-acca-4307-b5b0-324724f03fa7",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "2791e604-cb0d-4221-bd29-0f7246d1a024",
    "name": "Ana Patel",
    "grade": "12",
    "campus": "b1b40bdb-8421-4609-9e1a-611165c53017",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "a304f0e7-376b-4896-85ec-90819148a7e7",
     "assignment": "f5a0495e-23d3-477b-ad61-222f330f3e51"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "dd839d63-e7fb-4195-937e-612150ee0ab5",
     "assignment": "89135d62-f279-4dcf-8b57-2a59f706c6cf"
    }
   },
   {
    "id": "c1970202-af8e-486d-915a-0687808765cc",
    "name": "Ava Morales",
    "grade": "12",
    "campus": "b1b40bdb-8421-4609-9e1a-611165c53017",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "a304f0e7-376b-4896-85ec-90819148a7e7",
     "assignment": "1e01944d-cf72-4e3b-a220-0c380c32686e"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T18:14:53.106344+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "dd839d63-e7fb-4195-937e-612150ee0ab5",
     "assignment": "3ec4fd2f-2aa4-4e2b-86aa-f32ecda56a2d"
    }
   },
   {
    "id": "9cbd60b9-069b-495b-b725-e4f1d9d7cf65",
    "name": "Ben Lopez",
    "grade": "10",
    "campus": "b1b40bdb-8421-4609-9e1a-611165c53017",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "a304f0e7-376b-4896-85ec-90819148a7e7",
     "assignment": "b44be1c3-eca0-4868-8402-b5899cb78307"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T18:14:53.106344+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "dd839d63-e7fb-4195-937e-612150ee0ab5",
     "assignment": "8e9054f0-b186-47a2-959f-6de912fb38dc"
    }
   },
   {
    "id": "813befaf-37aa-47cb-ad4c-ad567aae3572",
    "name": "Caleb Reyes",
    "grade": "10",
    "campus": "b1b40bdb-8421-4609-9e1a-611165c53017",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "a304f0e7-376b-4896-85ec-90819148a7e7",
     "assignment": "3f78f252-4b59-48e3-bab8-cac95edb292e"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "dd839d63-e7fb-4195-937e-612150ee0ab5",
     "assignment": "13dda149-75e1-4a15-8bda-af4c98117b3e"
    }
   },
   {
    "id": "686e10ba-d13f-45bc-b01a-04fa09fe63b4",
    "name": "Clara Nguyen",
    "grade": "10",
    "campus": "b1b40bdb-8421-4609-9e1a-611165c53017",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "a304f0e7-376b-4896-85ec-90819148a7e7",
     "assignment": "ff7b272e-8128-4036-9696-1dce3829d356"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "dd839d63-e7fb-4195-937e-612150ee0ab5",
     "assignment": "9d6dc0d1-a541-4b18-82fd-dba77f38f858"
    }
   },
   {
    "id": "ceb094e0-df9b-4e9b-9403-e646389bc949",
    "name": "Cole Brooks",
    "grade": "K",
    "campus": "6fab867d-acca-4307-b5b0-324724f03fa7",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "404ca91a-8f07-4855-809e-9533ec61499e",
     "assignment": "f2ed7516-ec5c-4c89-8947-3ed3653e9b73"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "26150a10-5ed7-4386-bd68-f78b72c1301b",
     "assignment": "55b88c36-e43d-4396-9bff-74455a1ab1dd"
    }
   },
   {
    "id": "bbb0b805-b3b9-473e-9f80-7ee9236a653f",
    "name": "Daisy Ibarra",
    "grade": "7",
    "campus": "8c5bcf69-d704-4de2-affd-a85c67580f19",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "07c60bff-2f13-4476-abef-21828b7f7696",
     "assignment": "3c54b57d-8a83-4578-badc-5141b14e7797"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T18:14:53.106344+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "76dab033-5b53-402b-82da-1b1a3a237028",
     "assignment": "63849bfa-2fe8-4b07-aa74-c509066cf39c"
    }
   },
   {
    "id": "75b3b4e8-ffe5-4865-80b1-dd0422c0b378",
    "name": "Dean Kim",
    "grade": "3",
    "campus": "6fab867d-acca-4307-b5b0-324724f03fa7",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "404ca91a-8f07-4855-809e-9533ec61499e",
     "assignment": "ea2b7a77-60d2-4928-99e3-763e266c5e83"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "26150a10-5ed7-4386-bd68-f78b72c1301b",
     "assignment": "1816a90d-4f5b-4599-b911-87bf99babf05"
    }
   },
   {
    "id": "5abd609b-ea2f-40e9-95bb-dd32bcc99642",
    "name": "Elena Harper",
    "grade": "12",
    "campus": "b1b40bdb-8421-4609-9e1a-611165c53017",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "a304f0e7-376b-4896-85ec-90819148a7e7",
     "assignment": "e43111dd-c210-416e-9643-a5c4d7f592fd"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T18:14:53.106344+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "dd839d63-e7fb-4195-937e-612150ee0ab5",
     "assignment": "a3ee5b15-2c32-4597-8420-9ff1d9f8f839"
    }
   },
   {
    "id": "3645f405-3e46-47bc-8426-b9f7070a7e92",
    "name": "Elena Tran",
    "grade": "10",
    "campus": "b1b40bdb-8421-4609-9e1a-611165c53017",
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-21T18:14:53.106344+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "2cb22e9b-305c-4c91-89ee-5fc270f7a2e9",
    "name": "Eli Rivera",
    "grade": "K",
    "campus": "6fab867d-acca-4307-b5b0-324724f03fa7",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "034b7cf1-5db4-4cf6-97f1-28849f2707ad",
    "name": "Esme Harper",
    "grade": "K",
    "campus": "6fab867d-acca-4307-b5b0-324724f03fa7",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "404ca91a-8f07-4855-809e-9533ec61499e",
     "assignment": "509f7383-60fb-46a1-a589-6d585b2953ae"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T18:14:53.106344+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "26150a10-5ed7-4386-bd68-f78b72c1301b",
     "assignment": "86d02719-1c61-4390-ab7e-43a74ec10aaa"
    }
   },
   {
    "id": "619c642c-099e-4053-9c26-1be1052eb9ac",
    "name": "Ezra Flores",
    "grade": "6",
    "campus": "8c5bcf69-d704-4de2-affd-a85c67580f19",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "07c60bff-2f13-4476-abef-21828b7f7696",
     "assignment": "0673ec7f-e11b-4a8c-b9a4-333a8e7683ec"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T18:14:53.106344+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "76dab033-5b53-402b-82da-1b1a3a237028",
     "assignment": "4213dfc5-b013-4318-ab14-af85c4ba17c1"
    }
   },
   {
    "id": "b2df2f6e-f111-46d4-818e-ff0be7358c6f",
    "name": "Finn Brooks",
    "grade": "12",
    "campus": "b1b40bdb-8421-4609-9e1a-611165c53017",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "a304f0e7-376b-4896-85ec-90819148a7e7",
     "assignment": "79ec671d-c615-43aa-a346-47dd4ba97320"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "dd839d63-e7fb-4195-937e-612150ee0ab5",
     "assignment": "cf2619fe-e6af-4c4f-a194-2de0fabd80bd"
    }
   },
   {
    "id": "92bde4f2-c0fb-4ea8-93da-ad34668c4032",
    "name": "Grant Reyes",
    "grade": "7",
    "campus": "8c5bcf69-d704-4de2-affd-a85c67580f19",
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-21T18:14:53.106344+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "dc3de97d-0ebe-4272-bf76-ace30f3e29ab",
    "name": "Hazel Greene",
    "grade": "6",
    "campus": "8c5bcf69-d704-4de2-affd-a85c67580f19",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "07c60bff-2f13-4476-abef-21828b7f7696",
     "assignment": "3ec2bad8-9605-4e85-a51b-5e35ff48fff2"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "76dab033-5b53-402b-82da-1b1a3a237028",
     "assignment": "cf38749d-b2af-45e9-96b1-cfe857c91a86"
    }
   },
   {
    "id": "123c08f2-fab1-458c-9bdf-4b26e54d0e0d",
    "name": "Hugo Wright",
    "grade": "3",
    "campus": "6fab867d-acca-4307-b5b0-324724f03fa7",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "7d9c29f9-3be6-45f7-beb3-4e0ff02f95ac",
    "name": "Iris Alvarez",
    "grade": "6",
    "campus": "8c5bcf69-d704-4de2-affd-a85c67580f19",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "07c60bff-2f13-4476-abef-21828b7f7696",
     "assignment": "85c926c7-58c5-49e2-b3db-b657a3c8e0ac"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "76dab033-5b53-402b-82da-1b1a3a237028",
     "assignment": "e6a5c289-6b5f-446f-8940-49fec325d923"
    }
   },
   {
    "id": "37afaa3a-6474-46d4-b878-9d7c46645120",
    "name": "Ivy Mensah",
    "grade": "12",
    "campus": "b1b40bdb-8421-4609-9e1a-611165c53017",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "a304f0e7-376b-4896-85ec-90819148a7e7",
     "assignment": "bcee37ab-5dda-42dd-aef2-903d2c3b06ac"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T18:14:53.106344+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "dd839d63-e7fb-4195-937e-612150ee0ab5",
     "assignment": "dbd19170-1878-43ba-b917-0308813d19bd"
    }
   },
   {
    "id": "2e772c9d-34f5-4846-96d2-0a7789cff6ce",
    "name": "Jay Chen",
    "grade": "7",
    "campus": "8c5bcf69-d704-4de2-affd-a85c67580f19",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "07c60bff-2f13-4476-abef-21828b7f7696",
     "assignment": "f2d4d185-2bcd-47bd-a967-4b46ad8ea39c"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "76dab033-5b53-402b-82da-1b1a3a237028",
     "assignment": "707eaa72-a013-410f-88bd-9acaaa812bd6"
    }
   },
   {
    "id": "9c655b55-8099-4782-bca6-a0c76332304f",
    "name": "Jonah Lindqvist",
    "grade": "6",
    "campus": "8c5bcf69-d704-4de2-affd-a85c67580f19",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "07c60bff-2f13-4476-abef-21828b7f7696",
     "assignment": "2c61818d-c6a3-4dc6-a745-c6daa8248f07"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "76dab033-5b53-402b-82da-1b1a3a237028",
     "assignment": "7c0429b6-f4ba-4177-983d-98b10672cfad"
    }
   },
   {
    "id": "c3961a15-11b6-4e17-8c5e-d40b82464fde",
    "name": "Jude Meyer",
    "grade": "10",
    "campus": "b1b40bdb-8421-4609-9e1a-611165c53017",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "a304f0e7-376b-4896-85ec-90819148a7e7",
     "assignment": "dfb99d6e-15f2-414f-b002-a33d6d1c7e4d"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "dd839d63-e7fb-4195-937e-612150ee0ab5",
     "assignment": "e5ce9a12-081d-4dd7-adcb-2681502bfe4e"
    }
   },
   {
    "id": "520ac642-57ba-4a47-abe4-152da229d3c1",
    "name": "June Okoye",
    "grade": "K",
    "campus": "6fab867d-acca-4307-b5b0-324724f03fa7",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "404ca91a-8f07-4855-809e-9533ec61499e",
     "assignment": "0ec4de15-f584-4a4b-ba12-f47423f27370"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "26150a10-5ed7-4386-bd68-f78b72c1301b",
     "assignment": "2338874e-0063-43c8-8803-644c482fe1b1"
    }
   },
   {
    "id": "801fe44e-34c3-462a-91e2-d6be33d6728e",
    "name": "Kira Nguyen",
    "grade": "3",
    "campus": "6fab867d-acca-4307-b5b0-324724f03fa7",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "404ca91a-8f07-4855-809e-9533ec61499e",
     "assignment": "9a628c81-c3a7-419a-9d2b-348ce2811dde"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T18:14:53.106344+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "26150a10-5ed7-4386-bd68-f78b72c1301b",
     "assignment": "0fb72ea3-6dbc-44bd-88f2-64aaca13e128"
    }
   },
   {
    "id": "795409bb-14e5-4859-a449-a98f999fc941",
    "name": "Kofi Novak",
    "grade": "7",
    "campus": "8c5bcf69-d704-4de2-affd-a85c67580f19",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "07c60bff-2f13-4476-abef-21828b7f7696",
     "assignment": "c04e1056-a638-4214-9f8d-5bb5901ce0cc"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T18:14:53.106344+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "76dab033-5b53-402b-82da-1b1a3a237028",
     "assignment": "bffc90a1-7c6c-4616-8511-36dfb7596981"
    }
   },
   {
    "id": "2eaa4797-abcb-46fe-924e-471a469c2cd4",
    "name": "Lena Ibarra",
    "grade": "3",
    "campus": "6fab867d-acca-4307-b5b0-324724f03fa7",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "404ca91a-8f07-4855-809e-9533ec61499e",
     "assignment": "b4a5d525-fdfc-407a-b13c-d4141e994477"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T18:14:53.106344+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "26150a10-5ed7-4386-bd68-f78b72c1301b",
     "assignment": "8342b37f-51c9-429b-9f14-d65015e6d4db"
    }
   },
   {
    "id": "8f2f0a28-b9e3-4472-a144-6883eecbcbf8",
    "name": "Leo Hughes",
    "grade": "6",
    "campus": "8c5bcf69-d704-4de2-affd-a85c67580f19",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "07c60bff-2f13-4476-abef-21828b7f7696",
     "assignment": "6c9a780d-d6f1-4ebc-b679-de572b46dbde"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T18:14:53.106344+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "76dab033-5b53-402b-82da-1b1a3a237028",
     "assignment": "7990df12-3f3a-4eb3-94ca-d750ec085511"
    }
   },
   {
    "id": "25d40b05-e1f1-4760-8f68-9dd0e7e756bb",
    "name": "Liam Wright",
    "grade": "12",
    "campus": "b1b40bdb-8421-4609-9e1a-611165c53017",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Founders High (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "9a4dc73e-0d69-4eda-a2c5-5893d07ab012",
    "name": "Lucy Schmidt",
    "grade": "10",
    "campus": "b1b40bdb-8421-4609-9e1a-611165c53017",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "a304f0e7-376b-4896-85ec-90819148a7e7",
     "assignment": "be20fd37-ccfe-4f62-a103-d4ccd8b64729"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "dd839d63-e7fb-4195-937e-612150ee0ab5",
     "assignment": "66794565-6ae7-4ed4-8f99-537869fc7c93"
    }
   },
   {
    "id": "e38bf0e8-ac94-4aa2-bbdb-cec66d9441dd",
    "name": "Luke Walsh",
    "grade": "12",
    "campus": "b1b40bdb-8421-4609-9e1a-611165c53017",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Founders High (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "c45a8dbe-2e3b-43bf-b218-ddea044fbb68",
    "name": "Mateo Singh",
    "grade": "6",
    "campus": "8c5bcf69-d704-4de2-affd-a85c67580f19",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "81b90677-43bf-4331-bcc4-d7150909a1ff",
    "name": "Maya Santos",
    "grade": "12",
    "campus": "b1b40bdb-8421-4609-9e1a-611165c53017",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "a304f0e7-376b-4896-85ec-90819148a7e7",
     "assignment": "c9322e06-1f13-49af-b465-b5403bc0ee89"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T18:14:53.106344+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "dd839d63-e7fb-4195-937e-612150ee0ab5",
     "assignment": "ae644421-d224-487b-972d-f2a5d6289e10"
    }
   },
   {
    "id": "b995e57c-1b1a-4b6b-a45a-38e0d14885d0",
    "name": "Mia Rivera",
    "grade": "3",
    "campus": "6fab867d-acca-4307-b5b0-324724f03fa7",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "3b01c3f7-fa78-453b-b05d-6f7cb886503e",
    "name": "Miles Haddad",
    "grade": "6",
    "campus": "8c5bcf69-d704-4de2-affd-a85c67580f19",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "07c60bff-2f13-4476-abef-21828b7f7696",
     "assignment": "ab7b5747-7309-427e-b3ed-76027d2ae9ea"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "76dab033-5b53-402b-82da-1b1a3a237028",
     "assignment": "2c7f5f1c-d8bd-402d-b0d5-a8e42fe41703"
    }
   },
   {
    "id": "ed778d4e-debe-4071-98cc-4572e19a5cb4",
    "name": "Miles Kim",
    "grade": "10",
    "campus": "b1b40bdb-8421-4609-9e1a-611165c53017",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "a304f0e7-376b-4896-85ec-90819148a7e7",
     "assignment": "73452250-4d6f-4fef-b914-f01d7649fea6"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "dd839d63-e7fb-4195-937e-612150ee0ab5",
     "assignment": "df784951-c93e-4acb-8043-887f8873b63c"
    }
   },
   {
    "id": "0e398e7e-75a6-42f6-9f74-56643c2b65a3",
    "name": "Mina Khan",
    "grade": "7",
    "campus": "8c5bcf69-d704-4de2-affd-a85c67580f19",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "07c60bff-2f13-4476-abef-21828b7f7696",
     "assignment": "2c923701-de01-4e66-a459-6e25b2aeed4f"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "76dab033-5b53-402b-82da-1b1a3a237028",
     "assignment": "abb2cc1e-3ed3-41e5-bba1-f93e479e007b"
    }
   },
   {
    "id": "9cc53826-24ba-495b-90be-bea1b8637036",
    "name": "Mina Mensah",
    "grade": "3",
    "campus": "6fab867d-acca-4307-b5b0-324724f03fa7",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "404ca91a-8f07-4855-809e-9533ec61499e",
     "assignment": "18c636b6-d538-4192-a49b-446bc8a25b6c"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "26150a10-5ed7-4386-bd68-f78b72c1301b",
     "assignment": "3c70710b-58aa-420f-88b1-db5497f7b0eb"
    }
   },
   {
    "id": "9babaf00-a979-45a6-8236-e5e990db0f5d",
    "name": "Naomi Ortega",
    "grade": "K",
    "campus": "6fab867d-acca-4307-b5b0-324724f03fa7",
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-21T18:14:53.106344+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "0b344d6d-8532-43d3-b298-4f899c74d7e9",
    "name": "Nico Dawson",
    "grade": "7",
    "campus": "8c5bcf69-d704-4de2-affd-a85c67580f19",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "07c60bff-2f13-4476-abef-21828b7f7696",
     "assignment": "e760efc6-ddd9-4af8-9d6a-ec602842b0b5"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T18:14:53.106344+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "76dab033-5b53-402b-82da-1b1a3a237028",
     "assignment": "ae1a962c-6678-4265-9952-fc723ebeee7e"
    }
   },
   {
    "id": "3a4e45c0-528f-4948-9824-789a6ac2a72e",
    "name": "Nina Castillo",
    "grade": "10",
    "campus": "b1b40bdb-8421-4609-9e1a-611165c53017",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "a304f0e7-376b-4896-85ec-90819148a7e7",
     "assignment": "dfc7727d-b546-4438-be5c-555c64eb99cf"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T18:14:53.106344+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "dd839d63-e7fb-4195-937e-612150ee0ab5",
     "assignment": "1f1ee62c-b1d5-4e48-a6c3-4aae1fd0d1b4"
    }
   },
   {
    "id": "06e18c50-54bb-4485-82f8-eed14456f15a",
    "name": "Noah Bennett",
    "grade": "12",
    "campus": "b1b40bdb-8421-4609-9e1a-611165c53017",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "a304f0e7-376b-4896-85ec-90819148a7e7",
     "assignment": "0707505a-6901-44b8-84a0-b91e73458903"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "dd839d63-e7fb-4195-937e-612150ee0ab5",
     "assignment": "f96e8df2-ac7a-445a-86a9-b3decb9b149f"
    }
   },
   {
    "id": "2d316d10-3d7d-4077-b2b8-81a03b4719a0",
    "name": "Nora Okafor",
    "grade": "6",
    "campus": "8c5bcf69-d704-4de2-affd-a85c67580f19",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "07c60bff-2f13-4476-abef-21828b7f7696",
     "assignment": "2c938c93-b93a-41c4-8ad7-81e52ee171bd"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "76dab033-5b53-402b-82da-1b1a3a237028",
     "assignment": "3eb21d62-b07f-4c06-9713-f443d6afaf3d"
    }
   },
   {
    "id": "638e6b1e-2e1a-4aba-bf3a-874e8d552723",
    "name": "Omar Novak",
    "grade": "10",
    "campus": "b1b40bdb-8421-4609-9e1a-611165c53017",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "a304f0e7-376b-4896-85ec-90819148a7e7",
     "assignment": "ee2176b2-ef89-4ef7-b419-aadb72fb9bbb"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T18:14:53.106344+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "dd839d63-e7fb-4195-937e-612150ee0ab5",
     "assignment": "f6bd9c68-324e-40c3-bef7-4ffda73981d0"
    }
   },
   {
    "id": "725ddea3-8738-48c8-b9d4-c316376a609e",
    "name": "Opal Morales",
    "grade": "3",
    "campus": "6fab867d-acca-4307-b5b0-324724f03fa7",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "404ca91a-8f07-4855-809e-9533ec61499e",
     "assignment": "df376f18-ed07-4fb8-90d2-75ddf850216d"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "26150a10-5ed7-4386-bd68-f78b72c1301b",
     "assignment": "ab310fc6-979a-452f-a225-17c99fce2b74"
    }
   },
   {
    "id": "c45d6e64-32e4-4ab5-bb24-05881fcd584a",
    "name": "Owen Pham",
    "grade": "12",
    "campus": "b1b40bdb-8421-4609-9e1a-611165c53017",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "a304f0e7-376b-4896-85ec-90819148a7e7",
     "assignment": "90e9710b-37c5-4be0-aa30-0c19f31755c3"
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
     "recorded_at": "2026-12-16T18:14:53.106344+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T18:14:53.106344+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "dd839d63-e7fb-4195-937e-612150ee0ab5",
     "assignment": "7c05c4ae-1701-43d9-bf9c-32a851b5da93"
    }
   }
  ],
  "sample": true,
  "allowed": true,
  "campuses": [
   {
    "id": "b1b40bdb-8421-4609-9e1a-611165c53017",
    "name": "Founders High (demo)"
   },
   {
    "id": "8c5bcf69-d704-4de2-affd-a85c67580f19",
    "name": "Lakeview Middle (demo)"
   },
   {
    "id": "6fab867d-acca-4307-b5b0-324724f03fa7",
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
    "id": "33ebae48-b4ee-41e5-9375-14b0072e9c46",
    "lat": 31.036,
    "lng": -96.996,
    "name": "Sample Creek Road at Mill",
    "runs": 4,
    "active": true,
    "description": "Gravel pull-off on the east side"
   },
   {
    "id": "1a9b24a6-972d-416f-af99-25676600c914",
    "lat": 30.959,
    "lng": -97.012,
    "name": "Sample Depot Street at 9th",
    "runs": 2,
    "active": true,
    "description": "Across from the feed store"
   },
   {
    "id": "207bdf11-ad99-4390-bee0-314fbb215b2d",
    "lat": 31.024,
    "lng": -97.031,
    "name": "Sample Oak Street at 1st",
    "runs": 4,
    "active": true,
    "description": "Corner by the mailbox cluster"
   },
   {
    "id": "b8d8da81-5483-4969-9b99-af77b260958e",
    "lat": 31.021,
    "lng": -97.018,
    "name": "Sample Oak Street at 4th",
    "runs": 2,
    "active": true,
    "description": "In front of the park gate"
   },
   {
    "id": "80f476f2-8d8b-41d8-8691-90fff2465ca7",
    "lat": 30.967,
    "lng": -97.029,
    "name": "Sample Orchard Way",
    "runs": 4,
    "active": true,
    "description": "Entrance to the apartments"
   },
   {
    "id": "35097808-090f-4ae3-b4a0-934140e84b8a",
    "lat": 30.972,
    "lng": -96.959,
    "name": "Sample Prairie Lane at County Road 12",
    "runs": 4,
    "active": true,
    "description": "By the green cattle gate"
   },
   {
    "id": "237027dd-c5ca-4d71-bd90-1b0577be5866",
    "lat": 30.981,
    "lng": -96.973,
    "name": "Sample Prairie Lane at Elm",
    "runs": 4,
    "active": true,
    "description": "Bus shelter"
   },
   {
    "id": "279cb524-4812-43ff-bb72-d4ca8b771c7a",
    "lat": 31.058,
    "lng": -97.044,
    "name": "Sample Quarry Road at Farm Road 7",
    "runs": 4,
    "active": true,
    "description": "Wide shoulder, north side"
   },
   {
    "id": "0c2c1a67-aec2-467d-82ec-95b94f544c4b",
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
    "id": "3fab5e27-6468-446b-bd1f-2d8a688c9dcc",
    "name": "Tier 1, high school",
    "note": null,
    "campuses": [
     "b1b40bdb-8421-4609-9e1a-611165c53017"
    ],
    "bells_from": "Entered by Transportation. Campus bell schedules are not in the system yet.",
    "campus_names": [
     "Founders High (demo)"
    ],
    "morning_bell": "07:25",
    "afternoon_bell": "14:35"
   },
   {
    "id": "fd636171-a417-42c3-91a6-241f3e2c319f",
    "name": "Tier 2, elementary",
    "note": null,
    "campuses": [
     "6fab867d-acca-4307-b5b0-324724f03fa7"
    ],
    "bells_from": "Entered by Transportation. Campus bell schedules are not in the system yet.",
    "campus_names": [
     "Riverbend Elementary (demo)"
    ],
    "morning_bell": "08:05",
    "afternoon_bell": "15:20"
   },
   {
    "id": "caea27a4-f63f-4ae8-955e-5819f4f466a0",
    "name": "Tier 3, middle school",
    "note": null,
    "campuses": [
     "8c5bcf69-d704-4de2-affd-a85c67580f19"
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
    "id": "bdaf62b9-4b63-4c9e-9ea8-732def6b58c9",
    "name": "Central bus barn"
   },
   {
    "id": "c2faa8ff-348b-42f5-8de7-3dab3978eec8",
    "name": "North lot"
   }
  ],
  "routes": [
   {
    "id": "c867eaeb-d9af-4426-bfb1-24467c68b911",
    "name": "Route 2, Lakeview south",
    "runs": [
     {
      "id": "07c60bff-2f13-4476-abef-21828b7f7696",
      "name": "Lakeview south, morning",
      "over": false,
      "tier": "caea27a4-f63f-4ae8-955e-5819f4f466a0",
      "seats": 71,
      "stops": [
       {
        "at": "08:05",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "35097808-090f-4ae3-b4a0-934140e84b8a"
       },
       {
        "at": "08:11",
        "name": "Sample Prairie Lane at Elm",
        "stop": "237027dd-c5ca-4d71-bd90-1b0577be5866"
       },
       {
        "at": "08:17",
        "name": "Sample Depot Street at 9th",
        "stop": "1a9b24a6-972d-416f-af99-25676600c914"
       },
       {
        "at": "08:23",
        "name": "Sample Orchard Way",
        "stop": "80f476f2-8d8b-41d8-8691-90fff2465ca7"
       }
      ],
      "active": true,
      "campus": "8c5bcf69-d704-4de2-affd-a85c67580f19",
      "riders": 16,
      "direction": "To school",
      "tier_name": "Tier 3, middle school",
      "campus_name": "Lakeview Middle (demo)"
     },
     {
      "id": "76dab033-5b53-402b-82da-1b1a3a237028",
      "name": "Lakeview south, afternoon",
      "over": false,
      "tier": "caea27a4-f63f-4ae8-955e-5819f4f466a0",
      "seats": 71,
      "stops": [
       {
        "at": "16:20",
        "name": "Sample Orchard Way",
        "stop": "80f476f2-8d8b-41d8-8691-90fff2465ca7"
       },
       {
        "at": "16:26",
        "name": "Sample Depot Street at 9th",
        "stop": "1a9b24a6-972d-416f-af99-25676600c914"
       },
       {
        "at": "16:32",
        "name": "Sample Prairie Lane at Elm",
        "stop": "237027dd-c5ca-4d71-bd90-1b0577be5866"
       },
       {
        "at": "16:38",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "35097808-090f-4ae3-b4a0-934140e84b8a"
       }
      ],
      "active": true,
      "campus": "8c5bcf69-d704-4de2-affd-a85c67580f19",
      "riders": 16,
      "direction": "From school",
      "tier_name": "Tier 3, middle school",
      "campus_name": "Lakeview Middle (demo)"
     }
    ],
    "depot": "bdaf62b9-4b63-4c9e-9ea8-732def6b58c9",
    "seats": 71,
    "active": true,
    "driver": "a57b1836-633c-4ee7-9f70-9e472b91a64c",
    "vehicle": "66a7d80e-1155-45b7-8946-eaf3970a4a1c",
    "depot_name": "Central bus barn",
    "driver_name": "Devon Marsh",
    "vehicle_number": "102"
   },
   {
    "id": "85d5b1d1-c06e-4fe6-a054-0fc3c95be5e5",
    "name": "Route 3, Founders north",
    "runs": [
     {
      "id": "a304f0e7-376b-4896-85ec-90819148a7e7",
      "name": "Founders north, morning",
      "over": true,
      "tier": "3fab5e27-6468-446b-bd1f-2d8a688c9dcc",
      "seats": 20,
      "stops": [
       {
        "at": "06:40",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "279cb524-4812-43ff-bb72-d4ca8b771c7a"
       },
       {
        "at": "06:46",
        "name": "Sample Ridge Court",
        "stop": "0c2c1a67-aec2-467d-82ec-95b94f544c4b"
       },
       {
        "at": "06:52",
        "name": "Sample Creek Road at Mill",
        "stop": "33ebae48-b4ee-41e5-9375-14b0072e9c46"
       },
       {
        "at": "06:58",
        "name": "Sample Oak Street at 1st",
        "stop": "207bdf11-ad99-4390-bee0-314fbb215b2d"
       }
      ],
      "active": true,
      "campus": "b1b40bdb-8421-4609-9e1a-611165c53017",
      "riders": 21,
      "direction": "To school",
      "tier_name": "Tier 1, high school",
      "campus_name": "Founders High (demo)"
     },
     {
      "id": "dd839d63-e7fb-4195-937e-612150ee0ab5",
      "name": "Founders north, afternoon",
      "over": true,
      "tier": "3fab5e27-6468-446b-bd1f-2d8a688c9dcc",
      "seats": 20,
      "stops": [
       {
        "at": "14:50",
        "name": "Sample Oak Street at 1st",
        "stop": "207bdf11-ad99-4390-bee0-314fbb215b2d"
       },
       {
        "at": "14:56",
        "name": "Sample Creek Road at Mill",
        "stop": "33ebae48-b4ee-41e5-9375-14b0072e9c46"
       },
       {
        "at": "15:02",
        "name": "Sample Ridge Court",
        "stop": "0c2c1a67-aec2-467d-82ec-95b94f544c4b"
       },
       {
        "at": "15:08",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "279cb524-4812-43ff-bb72-d4ca8b771c7a"
       }
      ],
      "active": true,
      "campus": "b1b40bdb-8421-4609-9e1a-611165c53017",
      "riders": 21,
      "direction": "From school",
      "tier_name": "Tier 1, high school",
      "campus_name": "Founders High (demo)"
     }
    ],
    "depot": "c2faa8ff-348b-42f5-8de7-3dab3978eec8",
    "seats": 20,
    "active": true,
    "driver": "f2ccd7db-720e-4dc5-9ea1-984cf4c39189",
    "vehicle": "17c84800-4d9c-4f80-8a96-9da0bc166fe2",
    "depot_name": "North lot",
    "driver_name": "Hana Kowalski",
    "vehicle_number": "103"
   },
   {
    "id": "ff293992-0a0f-4a97-ab00-345ba3f0e3cc",
    "name": "Route 1, Riverbend north",
    "runs": [
     {
      "id": "404ca91a-8f07-4855-809e-9533ec61499e",
      "name": "Riverbend north, morning",
      "over": false,
      "tier": "fd636171-a417-42c3-91a6-241f3e2c319f",
      "seats": 71,
      "stops": [
       {
        "at": "07:20",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "279cb524-4812-43ff-bb72-d4ca8b771c7a"
       },
       {
        "at": "07:26",
        "name": "Sample Oak Street at 1st",
        "stop": "207bdf11-ad99-4390-bee0-314fbb215b2d"
       },
       {
        "at": "07:32",
        "name": "Sample Oak Street at 4th",
        "stop": "b8d8da81-5483-4969-9b99-af77b260958e"
       },
       {
        "at": "07:38",
        "name": "Sample Creek Road at Mill",
        "stop": "33ebae48-b4ee-41e5-9375-14b0072e9c46"
       }
      ],
      "active": true,
      "campus": "6fab867d-acca-4307-b5b0-324724f03fa7",
      "riders": 14,
      "direction": "To school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     },
     {
      "id": "26150a10-5ed7-4386-bd68-f78b72c1301b",
      "name": "Riverbend north, afternoon",
      "over": false,
      "tier": "fd636171-a417-42c3-91a6-241f3e2c319f",
      "seats": 71,
      "stops": [
       {
        "at": "15:35",
        "name": "Sample Creek Road at Mill",
        "stop": "33ebae48-b4ee-41e5-9375-14b0072e9c46"
       },
       {
        "at": "15:41",
        "name": "Sample Oak Street at 4th",
        "stop": "b8d8da81-5483-4969-9b99-af77b260958e"
       },
       {
        "at": "15:47",
        "name": "Sample Oak Street at 1st",
        "stop": "207bdf11-ad99-4390-bee0-314fbb215b2d"
       },
       {
        "at": "15:53",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "279cb524-4812-43ff-bb72-d4ca8b771c7a"
       }
      ],
      "active": true,
      "campus": "6fab867d-acca-4307-b5b0-324724f03fa7",
      "riders": 14,
      "direction": "From school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     }
    ],
    "depot": "bdaf62b9-4b63-4c9e-9ea8-732def6b58c9",
    "seats": 71,
    "active": true,
    "driver": "cfe647bb-7f53-4ddf-a004-776d542a2712",
    "vehicle": "485aa100-ef1f-4bbf-b46f-56c90b2627fe",
    "depot_name": "Central bus barn",
    "driver_name": "Ruth Castillo",
    "vehicle_number": "101"
   },
   {
    "id": "ebe6f6bf-5b66-483d-ab17-12af85498769",
    "name": "Route 4, Riverbend south",
    "runs": [
     {
      "id": "3a65d680-4ec2-4e34-a645-05c391a8d623",
      "name": "Riverbend south, morning",
      "over": false,
      "tier": "fd636171-a417-42c3-91a6-241f3e2c319f",
      "seats": 47,
      "stops": [
       {
        "at": "07:25",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "35097808-090f-4ae3-b4a0-934140e84b8a"
       },
       {
        "at": "07:31",
        "name": "Sample Prairie Lane at Elm",
        "stop": "237027dd-c5ca-4d71-bd90-1b0577be5866"
       },
       {
        "at": "07:37",
        "name": "Sample Orchard Way",
        "stop": "80f476f2-8d8b-41d8-8691-90fff2465ca7"
       }
      ],
      "active": true,
      "campus": "6fab867d-acca-4307-b5b0-324724f03fa7",
      "riders": 0,
      "direction": "To school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     },
     {
      "id": "b56b0450-c664-4255-a464-dc9837f0d636",
      "name": "Riverbend south, afternoon",
      "over": false,
      "tier": "fd636171-a417-42c3-91a6-241f3e2c319f",
      "seats": 47,
      "stops": [
       {
        "at": "15:35",
        "name": "Sample Orchard Way",
        "stop": "80f476f2-8d8b-41d8-8691-90fff2465ca7"
       },
       {
        "at": "15:41",
        "name": "Sample Prairie Lane at Elm",
        "stop": "237027dd-c5ca-4d71-bd90-1b0577be5866"
       },
       {
        "at": "15:47",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "35097808-090f-4ae3-b4a0-934140e84b8a"
       }
      ],
      "active": true,
      "campus": "6fab867d-acca-4307-b5b0-324724f03fa7",
      "riders": 0,
      "direction": "From school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     }
    ],
    "depot": "bdaf62b9-4b63-4c9e-9ea8-732def6b58c9",
    "seats": 47,
    "active": true,
    "driver": null,
    "vehicle": "8e1cf3b6-7257-456b-9aab-cef07d8f1301",
    "depot_name": "Central bus barn",
    "driver_name": null,
    "vehicle_number": "104"
   }
  ],
  "sample": true,
  "allowed": true,
  "drivers": [
   {
    "id": "a57b1836-633c-4ee7-9f70-9e472b91a64c",
    "name": "Devon Marsh"
   },
   {
    "id": "f2ccd7db-720e-4dc5-9ea1-984cf4c39189",
    "name": "Hana Kowalski"
   },
   {
    "id": "cfe647bb-7f53-4ddf-a004-776d542a2712",
    "name": "Ruth Castillo"
   }
  ],
  "campuses": [
   {
    "id": "b1b40bdb-8421-4609-9e1a-611165c53017",
    "name": "Founders High (demo)"
   },
   {
    "id": "8c5bcf69-d704-4de2-affd-a85c67580f19",
    "name": "Lakeview Middle (demo)"
   },
   {
    "id": "6fab867d-acca-4307-b5b0-324724f03fa7",
    "name": "Riverbend Elementary (demo)"
   }
  ],
  "vehicles": [
   {
    "id": "b0cd212a-cb49-46ed-a73f-985cf0533d82",
    "label": "A1, School activity bus, 44 seats"
   },
   {
    "id": "485aa100-ef1f-4bbf-b46f-56c90b2627fe",
    "label": "101, School bus, 71 seats"
   },
   {
    "id": "66a7d80e-1155-45b7-8946-eaf3970a4a1c",
    "label": "102, School bus, 71 seats"
   },
   {
    "id": "17c84800-4d9c-4f80-8a96-9da0bc166fe2",
    "label": "103, School bus, 20 seats"
   },
   {
    "id": "8e1cf3b6-7257-456b-9aab-cef07d8f1301",
    "label": "104, School bus, 47 seats"
   },
   {
    "id": "a55b76f5-8647-47a8-bb3c-91c0e8ae8c99",
    "label": "105, School bus, 71 seats"
   }
  ],
  "can_route": true
 },
 "tr_map": {
  "runs": [
   {
    "id": "07c60bff-2f13-4476-abef-21828b7f7696",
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
    "id": "76dab033-5b53-402b-82da-1b1a3a237028",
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
    "id": "a304f0e7-376b-4896-85ec-90819148a7e7",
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
    "id": "dd839d63-e7fb-4195-937e-612150ee0ab5",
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
    "id": "404ca91a-8f07-4855-809e-9533ec61499e",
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
    "id": "26150a10-5ed7-4386-bd68-f78b72c1301b",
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
    "id": "3a65d680-4ec2-4e34-a645-05c391a8d623",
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
    "id": "b56b0450-c664-4255-a464-dc9837f0d636",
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
    "id": "33ebae48-b4ee-41e5-9375-14b0072e9c46",
    "lat": 31.036,
    "lng": -96.996,
    "name": "Sample Creek Road at Mill",
    "runs": 4,
    "boarding": 16,
    "description": "Gravel pull-off on the east side"
   },
   {
    "id": "1a9b24a6-972d-416f-af99-25676600c914",
    "lat": 30.959,
    "lng": -97.012,
    "name": "Sample Depot Street at 9th",
    "runs": 2,
    "boarding": 8,
    "description": "Across from the feed store"
   },
   {
    "id": "207bdf11-ad99-4390-bee0-314fbb215b2d",
    "lat": 31.024,
    "lng": -97.031,
    "name": "Sample Oak Street at 1st",
    "runs": 4,
    "boarding": 18,
    "description": "Corner by the mailbox cluster"
   },
   {
    "id": "b8d8da81-5483-4969-9b99-af77b260958e",
    "lat": 31.021,
    "lng": -97.018,
    "name": "Sample Oak Street at 4th",
    "runs": 2,
    "boarding": 8,
    "description": "In front of the park gate"
   },
   {
    "id": "80f476f2-8d8b-41d8-8691-90fff2465ca7",
    "lat": 30.967,
    "lng": -97.029,
    "name": "Sample Orchard Way",
    "runs": 4,
    "boarding": 8,
    "description": "Entrance to the apartments"
   },
   {
    "id": "35097808-090f-4ae3-b4a0-934140e84b8a",
    "lat": 30.972,
    "lng": -96.959,
    "name": "Sample Prairie Lane at County Road 12",
    "runs": 4,
    "boarding": 8,
    "description": "By the green cattle gate"
   },
   {
    "id": "237027dd-c5ca-4d71-bd90-1b0577be5866",
    "lat": 30.981,
    "lng": -96.973,
    "name": "Sample Prairie Lane at Elm",
    "runs": 4,
    "boarding": 8,
    "description": "Bus shelter"
   },
   {
    "id": "279cb524-4812-43ff-bb72-d4ca8b771c7a",
    "lat": 31.058,
    "lng": -97.044,
    "name": "Sample Quarry Road at Farm Road 7",
    "runs": 4,
    "boarding": 16,
    "description": "Wide shoulder, north side"
   },
   {
    "id": "0c2c1a67-aec2-467d-82ec-95b94f544c4b",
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
    "id": "bdaf62b9-4b63-4c9e-9ea8-732def6b58c9",
    "lat": 30.988,
    "lng": -97.02,
    "name": "Central bus barn"
   },
   {
    "id": "c2faa8ff-348b-42f5-8de7-3dab3978eec8",
    "lat": 31.031,
    "lng": -96.994,
    "name": "North lot"
   }
  ],
  "sample": true,
  "allowed": true,
  "history": [
   {
    "at": "2026-12-10T18:14:53.106344+00:00",
    "by": "Sam Whitfield",
    "id": "070da39d-1647-42cd-8d58-3be060ba4a93",
    "what": "stop",
    "label": "Moved Sample Ridge Court",
    "undone": false,
    "can_undo": true
   },
   {
    "at": "2026-10-02T18:32:53.106344+00:00",
    "by": "Sam Whitfield",
    "id": "140f9cd1-32f0-459c-8bc1-96adaa6a2c8c",
    "what": "stop",
    "label": "Added Sample Ridge Court",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T18:30:53.106344+00:00",
    "by": "Sam Whitfield",
    "id": "c9b547db-52b2-4959-b8ae-a3eb0ed0f73c",
    "what": "stop",
    "label": "Added Sample Quarry Road at Farm Road 7",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T18:28:53.106344+00:00",
    "by": "Sam Whitfield",
    "id": "2c7fc099-99d5-4ad8-ba39-47cec1660612",
    "what": "stop",
    "label": "Added Sample Prairie Lane at Elm",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T18:26:53.106344+00:00",
    "by": "Sam Whitfield",
    "id": "ce40ca1c-d4d7-4b59-8dc8-fbc51242fa2c",
    "what": "stop",
    "label": "Added Sample Prairie Lane at County Road 12",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T18:24:53.106344+00:00",
    "by": "Sam Whitfield",
    "id": "e2605178-1d9d-46eb-b5f3-2fc07d1815b1",
    "what": "stop",
    "label": "Added Sample Orchard Way",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T18:22:53.106344+00:00",
    "by": "Sam Whitfield",
    "id": "e1360ade-a2e4-410f-85b9-5382d4d261bd",
    "what": "stop",
    "label": "Added Sample Oak Street at 4th",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T18:20:53.106344+00:00",
    "by": "Sam Whitfield",
    "id": "1df2e5ea-4e95-425e-ac3b-c12b993a5053",
    "what": "stop",
    "label": "Added Sample Oak Street at 1st",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T18:18:53.106344+00:00",
    "by": "Sam Whitfield",
    "id": "11c75b7f-a438-4c66-8405-e02b9159db9d",
    "what": "stop",
    "label": "Added Sample Depot Street at 9th",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T18:16:53.106344+00:00",
    "by": "Sam Whitfield",
    "id": "4dcdd4e5-3ef0-485c-9f5c-4941abf59ee9",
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
  "id": "26150a10-5ed7-4386-bd68-f78b72c1301b",
  "name": "Riverbend north, afternoon",
  "route": "Route 1, Riverbend north",
  "seats": 71,
  "stops": [
   {
    "at": "15:35",
    "seq": 1,
    "name": "Sample Creek Road at Mill",
    "stop": "33ebae48-b4ee-41e5-9375-14b0072e9c46",
    "riders": 3,
    "description": "Gravel pull-off on the east side"
   },
   {
    "at": "15:41",
    "seq": 2,
    "name": "Sample Oak Street at 4th",
    "stop": "b8d8da81-5483-4969-9b99-af77b260958e",
    "riders": 4,
    "description": "In front of the park gate"
   },
   {
    "at": "15:47",
    "seq": 3,
    "name": "Sample Oak Street at 1st",
    "stop": "207bdf11-ad99-4390-bee0-314fbb215b2d",
    "riders": 4,
    "description": "Corner by the mailbox cluster"
   },
   {
    "at": "15:53",
    "seq": 4,
    "name": "Sample Quarry Road at Farm Road 7",
    "stop": "279cb524-4812-43ff-bb72-d4ca8b771c7a",
    "riders": 3,
    "description": "Wide shoulder, north side"
   }
  ],
  "active": true,
  "campus": "6fab867d-acca-4307-b5b0-324724f03fa7",
  "riders": 14,
  "allowed": true,
  "route_id": "ff293992-0a0f-4a97-ab00-345ba3f0e3cc",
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
    "id": "bdaf62b9-4b63-4c9e-9ea8-732def6b58c9",
    "name": "Central bus barn"
   },
   {
    "id": "c2faa8ff-348b-42f5-8de7-3dab3978eec8",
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
    "id": "a57b1836-633c-4ee7-9f70-9e472b91a64c",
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
     "driver": "a57b1836-633c-4ee7-9f70-9e472b91a64c",
     "absence": null,
     "cleared": true,
     "inactive": false,
     "none_required": false
    },
    "depot": "bdaf62b9-4b63-4c9e-9ea8-732def6b58c9",
    "route": "Route 2, Lakeview south",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000012",
    "status": "Active",
    "depot_name": "Central bus barn"
   },
   {
    "id": "f2ccd7db-720e-4dc5-9ea1-984cf4c39189",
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
     "driver": "f2ccd7db-720e-4dc5-9ea1-984cf4c39189",
     "absence": "Absent",
     "cleared": true,
     "inactive": false,
     "none_required": false
    },
    "depot": "c2faa8ff-348b-42f5-8de7-3dab3978eec8",
    "route": "Route 3, Founders north",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000013",
    "status": "Active",
    "depot_name": "North lot"
   },
   {
    "id": "cfe647bb-7f53-4ddf-a004-776d542a2712",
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
     "driver": "cfe647bb-7f53-4ddf-a004-776d542a2712",
     "absence": null,
     "cleared": true,
     "inactive": false,
     "none_required": false
    },
    "depot": "bdaf62b9-4b63-4c9e-9ea8-732def6b58c9",
    "route": "Route 1, Riverbend north",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000011",
    "status": "Active",
    "depot_name": "Central bus barn"
   },
   {
    "id": "5108bce6-7afe-40c4-9ac3-d4d36bf9a94e",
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
     "driver": "5108bce6-7afe-40c4-9ac3-d4d36bf9a94e",
     "absence": null,
     "cleared": false,
     "inactive": true,
     "none_required": false
    },
    "depot": "bdaf62b9-4b63-4c9e-9ea8-732def6b58c9",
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
    "id": "bdaf62b9-4b63-4c9e-9ea8-732def6b58c9",
    "lat": 30.988,
    "lng": -97.02,
    "name": "Central bus barn",
    "active": true,
    "address": "100 Sample Yard Road (made up)",
    "vehicles": 4
   },
   {
    "id": "c2faa8ff-348b-42f5-8de7-3dab3978eec8",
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
    "id": "ad08b811-2fee-4ae8-afed-8bd7f7ce2cdd",
    "day": "2026-12-13",
    "kind": "Pre-trip",
    "items": "Tires and wheels: Left rear tread looks low (sample data)",
    "number": "103",
    "vehicle": "17c84800-4d9c-4f80-8a96-9da0bc166fe2",
    "critical": false,
    "work_order": "WO-1065",
    "work_order_status": "Open"
   }
  ],
  "sample": true,
  "allowed": true,
  "vehicles": [
   {
    "id": "b0cd212a-cb49-46ed-a73f-985cf0533d82",
    "kind": "School activity bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "c2faa8ff-348b-42f5-8de7-3dab3978eec8",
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
    "id": "485aa100-ef1f-4bbf-b46f-56c90b2627fe",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "bdaf62b9-4b63-4c9e-9ea8-732def6b58c9",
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
    "id": "66a7d80e-1155-45b7-8946-eaf3970a4a1c",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "bdaf62b9-4b63-4c9e-9ea8-732def6b58c9",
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
    "id": "17c84800-4d9c-4f80-8a96-9da0bc166fe2",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "c2faa8ff-348b-42f5-8de7-3dab3978eec8",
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
    "id": "8e1cf3b6-7257-456b-9aab-cef07d8f1301",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "bdaf62b9-4b63-4c9e-9ea8-732def6b58c9",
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
    "id": "a55b76f5-8647-47a8-bb3c-91c0e8ae8c99",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": "In the shop: brakes (sample data)",
    "depot": "bdaf62b9-4b63-4c9e-9ea8-732def6b58c9",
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
    "id": "92e37528-16f4-441c-8b24-cc2a90cc41d2",
    "kind": "Pre-trip",
    "sort": 10,
    "label": "Brakes and air pressure",
    "active": true,
    "critical": true
   },
   {
    "id": "e2b832a7-e399-46e8-936e-c709f14b8d5d",
    "kind": "Pre-trip",
    "sort": 20,
    "label": "Lights, flashers and stop arm",
    "active": true,
    "critical": true
   },
   {
    "id": "d7e87838-ebf4-4bd7-ad01-bd3075c49777",
    "kind": "Pre-trip",
    "sort": 30,
    "label": "Emergency exits open and the alarm sounds",
    "active": true,
    "critical": true
   },
   {
    "id": "3e9d9e1b-98af-4128-8b27-d80a5483cbb7",
    "kind": "Pre-trip",
    "sort": 40,
    "label": "Tires and wheels",
    "active": true,
    "critical": false
   },
   {
    "id": "9d0ab82c-760e-4370-9963-364548db1c08",
    "kind": "Pre-trip",
    "sort": 50,
    "label": "Mirrors set and clean",
    "active": true,
    "critical": false
   },
   {
    "id": "2b316c6c-6421-4ff9-b8fa-cbfd3a3cb76a",
    "kind": "Pre-trip",
    "sort": 60,
    "label": "First aid kit and fire extinguisher on board",
    "active": true,
    "critical": false
   },
   {
    "id": "16dd4097-d92d-419e-a5a6-b6b27c457667",
    "kind": "Post-trip",
    "sort": 10,
    "label": "Walked to the back: no one left on the bus",
    "active": true,
    "critical": true
   },
   {
    "id": "499d3484-ada4-483c-97ae-5d690a9124eb",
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
    "id": "346585e4-1434-4c35-9f3a-116eaa616919",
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
    "policy": "f80ff1fd-6d90-4d90-861d-bf17d87e1d8f",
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
    "id": "b1b40bdb-8421-4609-9e1a-611165c53017",
    "lat": 30.972,
    "lng": -97.022,
    "name": "Founders High (demo)",
    "set_at": "2026-12-16T18:14:53.106344+00:00",
    "set_by": "Sam Whitfield",
    "source": "Transportation",
    "landmark": "Front door flagpole (made up for the demo)"
   },
   {
    "id": "8c5bcf69-d704-4de2-affd-a85c67580f19",
    "lat": 30.948,
    "lng": -97.024,
    "name": "Lakeview Middle (demo)",
    "set_at": "2026-12-16T18:14:53.106344+00:00",
    "set_by": "Sam Whitfield",
    "source": "Transportation",
    "landmark": "Bus loop entrance (made up for the demo)"
   },
   {
    "id": "6fab867d-acca-4307-b5b0-324724f03fa7",
    "lat": 30.97,
    "lng": -97.002,
    "name": "Riverbend Elementary (demo)",
    "set_at": "2026-12-16T18:14:53.106344+00:00",
    "set_by": "Sam Whitfield",
    "source": "Transportation",
    "landmark": "Front door flagpole (made up for the demo)"
   }
  ],
  "policies": [
   {
    "id": "f80ff1fd-6d90-4d90-861d-bf17d87e1d8f",
    "mine": true,
    "areas": 1,
    "state": "Confirmed",
    "title": "Hazardous traffic areas (sample data)",
    "kept_at": "Made-up board meeting, item 7 (sample data)",
    "ended_on": null,
    "adopted_on": "2026-05-30",
    "recorded_at": "2026-06-04T18:14:53.106344+00:00",
    "recorded_by": "Sam Whitfield",
    "confirmed_at": "2026-06-09T18:14:53.106344+00:00",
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
    "rider": "94ec77fa-b70c-4326-8338-ea225144c052",
    "since": "2026-11-26",
    "sample": true,
    "campus_name": "Riverbend Elementary (demo)"
   }
  ],
  "allowed": true,
  "all_runs": [
   {
    "id": "dd839d63-e7fb-4195-937e-612150ee0ab5",
    "aide": null,
    "name": "Founders north, afternoon"
   },
   {
    "id": "a304f0e7-376b-4896-85ec-90819148a7e7",
    "aide": null,
    "name": "Founders north, morning"
   },
   {
    "id": "76dab033-5b53-402b-82da-1b1a3a237028",
    "aide": null,
    "name": "Lakeview south, afternoon"
   },
   {
    "id": "07c60bff-2f13-4476-abef-21828b7f7696",
    "aide": null,
    "name": "Lakeview south, morning"
   },
   {
    "id": "26150a10-5ed7-4386-bd68-f78b72c1301b",
    "aide": null,
    "name": "Riverbend north, afternoon"
   },
   {
    "id": "404ca91a-8f07-4855-809e-9533ec61499e",
    "aide": "Mia Torres",
    "name": "Riverbend north, morning"
   },
   {
    "id": "b56b0450-c664-4255-a464-dc9837f0d636",
    "aide": null,
    "name": "Riverbend south, afternoon"
   },
   {
    "id": "3a65d680-4ec2-4e34-a645-05c391a8d623",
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
    "id": "dd839d63-e7fb-4195-937e-612150ee0ab5",
    "bus": "103",
    "name": "Founders north, afternoon"
   },
   {
    "id": "a304f0e7-376b-4896-85ec-90819148a7e7",
    "bus": "103",
    "name": "Founders north, morning"
   },
   {
    "id": "76dab033-5b53-402b-82da-1b1a3a237028",
    "bus": "102",
    "name": "Lakeview south, afternoon"
   },
   {
    "id": "07c60bff-2f13-4476-abef-21828b7f7696",
    "bus": "102",
    "name": "Lakeview south, morning"
   },
   {
    "id": "26150a10-5ed7-4386-bd68-f78b72c1301b",
    "bus": "101",
    "name": "Riverbend north, afternoon"
   },
   {
    "id": "404ca91a-8f07-4855-809e-9533ec61499e",
    "bus": "101",
    "name": "Riverbend north, morning"
   },
   {
    "id": "b56b0450-c664-4255-a464-dc9837f0d636",
    "bus": "104",
    "name": "Riverbend south, afternoon"
   },
   {
    "id": "3a65d680-4ec2-4e34-a645-05c391a8d623",
    "bus": "104",
    "name": "Riverbend south, morning"
   }
  ],
  "buses": [
   {
    "id": "485aa100-ef1f-4bbf-b46f-56c90b2627fe",
    "number": "101"
   },
   {
    "id": "66a7d80e-1155-45b7-8946-eaf3970a4a1c",
    "number": "102"
   },
   {
    "id": "17c84800-4d9c-4f80-8a96-9da0bc166fe2",
    "number": "103"
   },
   {
    "id": "8e1cf3b6-7257-456b-9aab-cef07d8f1301",
    "number": "104"
   },
   {
    "id": "a55b76f5-8647-47a8-bb3c-91c0e8ae8c99",
    "number": "105"
   },
   {
    "id": "b0cd212a-cb49-46ed-a73f-985cf0533d82",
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
    "id": "2ed039b6-bd39-4f87-86f9-1672adb683e0",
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
    "id": "81cae345-5631-48bb-a770-4259967f4354",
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
    "id": "be24e6e0-ad48-4207-ab09-7e51904487c9",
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
    "route": "ff293992-0a0f-4a97-ab00-345ba3f0e3cc",
    "active": true,
    "counts": [
     {
      "id": "117d9abc-c1f9-41c1-8099-9ece57fb071c",
      "riders": 12,
      "counted_on": "2026-09-01"
     },
     {
      "id": "14e49d58-9837-43e7-8bf3-2f72c1d20da3",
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
    "route": "c867eaeb-d9af-4426-bfb1-24467c68b911",
    "active": true,
    "counts": [
     {
      "id": "6e902f0d-a37c-4339-ba47-87ae2e6377a3",
      "riders": 14,
      "counted_on": "2026-09-01"
     },
     {
      "id": "7eef2f21-ee30-46d8-a42b-01be94401696",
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
    "route": "85d5b1d1-c06e-4fe6-a054-0fc3c95be5e5",
    "active": true,
    "counts": [
     {
      "id": "879895ae-69ef-4c8c-8ea8-335845eeb52c",
      "riders": 19,
      "counted_on": "2026-09-01"
     },
     {
      "id": "2edb7251-287e-4d72-8795-3bffb6fd5ff4",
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
    "route": "ebe6f6bf-5b66-483d-ab17-12af85498769",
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
    "id": "e9f5e9e1-0b3d-47cf-aed7-b47f9843fdc8",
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
     "id": "66418f9a-e707-4a54-9dbf-ed3b9888c00a",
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
    "vehicle": "485aa100-ef1f-4bbf-b46f-56c90b2627fe",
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
    "vehicle": "66a7d80e-1155-45b7-8946-eaf3970a4a1c",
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
    "vehicle": "17c84800-4d9c-4f80-8a96-9da0bc166fe2",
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
    "vehicle": "8e1cf3b6-7257-456b-9aab-cef07d8f1301",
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
    "vehicle": "a55b76f5-8647-47a8-bb3c-91c0e8ae8c99",
    "category": null,
    "program_state": "Confirmed",
    "category_state": "Pause and confirm"
   },
   {
    "end": 104020,
    "kind": "School activity bus",
    "begin": 94000,
    "label": "School activity bus A1",
    "looks": [],
    "miles": 10020,
    "sample": true,
    "status": "In service",
    "program": "Regular",
    "vehicle": "b0cd212a-cb49-46ed-a73f-985cf0533d82",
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
    "id": "50c04115-e365-465d-aaa9-b940dfdab32d",
    "basis": "Sample data: a made-up due date for the demo, not one the State set.",
    "state": "Confirmed",
    "due_on": "2026-12-30",
    "report": "Operations Report",
    "filed_by": null,
    "filed_on": null,
    "filed_note": null,
    "remind_days": 30,
    "confirmed_at": "2026-12-16T18:14:53.477635+00:00",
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
 "tr_eligibility_check": {
  "areas": [
   {
    "id": "346585e4-1434-4c35-9f3a-116eaa616919",
    "kind": "Hazardous traffic conditions",
    "name": "Sample Depot Street crossing",
    "counts": true,
    "policy": "Hazardous traffic areas (sample data)",
    "why_not": null
   }
  ],
  "rider": "686e10ba-d13f-45bc-b01a-04fa09fe63b4",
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
    "id": "346585e4-1434-4c35-9f3a-116eaa616919",
    "name": "Sample Depot Street crossing"
   },
   "note": "Crossing at Sample Depot Street (sample data)",
   "basis": null,
   "state": "Pause and confirm",
   "detail": null,
   "category": "Hazardous area",
   "distance": 1.3,
   "recorded_at": "2026-12-16T18:14:53.106344+00:00",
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
  "id": "ed901679-9d1f-4e87-996c-a5fc299cd1b5",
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
    "id": "b45fd9ec-bf78-40b8-a50d-8a1468f4fb82",
    "name": "Ease the Riverbend north run",
    "note": "Moves its last morning stop to the south run (sample data)",
    "runs": 8,
    "state": "Dry run",
    "created_at": "2026-12-16T18:14:53.31042+00:00",
    "created_by": "Sam Whitfield",
    "planned_on": "2027-01-06",
    "published_runs": 0
   }
  ],
  "can_manage": true,
  "can_publish": true
 },
 "tr_scenario": {
  "id": "b45fd9ec-bf78-40b8-a50d-8a1468f4fb82",
  "name": "Ease the Riverbend north run",
  "note": "Moves its last morning stop to the south run (sample data)",
  "open": true,
  "runs": [
   {
    "id": "e3528026-2a9e-49e8-a468-886dfc83df76",
    "keep": true,
    "kind": "Same",
    "name": "Founders north, morning",
    "over": true,
    "tier": "3fab5e27-6468-446b-bd1f-2d8a688c9dcc",
    "drive": "Not needed",
    "route": "85d5b1d1-c06e-4fe6-a054-0fc3c95be5e5",
    "seats": 20,
    "stops": [
     {
      "at": "06:40",
      "name": "Sample Quarry Road at Farm Road 7",
      "stop": "279cb524-4812-43ff-bb72-d4ca8b771c7a",
      "riders": 5
     },
     {
      "at": "06:46",
      "name": "Sample Ridge Court",
      "stop": "0c2c1a67-aec2-467d-82ec-95b94f544c4b",
      "riders": 6
     },
     {
      "at": "06:52",
      "name": "Sample Creek Road at Mill",
      "stop": "33ebae48-b4ee-41e5-9375-14b0072e9c46",
      "riders": 5
     },
     {
      "at": "06:58",
      "name": "Sample Oak Street at 1st",
      "stop": "207bdf11-ad99-4390-bee0-314fbb215b2d",
      "riders": 5
     }
    ],
    "campus": "b1b40bdb-8421-4609-9e1a-611165c53017",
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
    "id": "23fc65b1-be20-41b8-b32e-3c37a97d5549",
    "keep": true,
    "kind": "Same",
    "name": "Founders north, afternoon",
    "over": true,
    "tier": "3fab5e27-6468-446b-bd1f-2d8a688c9dcc",
    "drive": "Not needed",
    "route": "85d5b1d1-c06e-4fe6-a054-0fc3c95be5e5",
    "seats": 20,
    "stops": [
     {
      "at": "14:50",
      "name": "Sample Oak Street at 1st",
      "stop": "207bdf11-ad99-4390-bee0-314fbb215b2d",
      "riders": 5
     },
     {
      "at": "14:56",
      "name": "Sample Creek Road at Mill",
      "stop": "33ebae48-b4ee-41e5-9375-14b0072e9c46",
      "riders": 5
     },
     {
      "at": "15:02",
      "name": "Sample Ridge Court",
      "stop": "0c2c1a67-aec2-467d-82ec-95b94f544c4b",
      "riders": 6
     },
     {
      "at": "15:08",
      "name": "Sample Quarry Road at Farm Road 7",
      "stop": "279cb524-4812-43ff-bb72-d4ca8b771c7a",
      "riders": 5
     }
    ],
    "campus": "b1b40bdb-8421-4609-9e1a-611165c53017",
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
    "id": "94ad398e-d6a9-47cf-808c-5aa9b6606ff3",
    "keep": true,
    "kind": "Same",
    "name": "Lakeview south, morning",
    "over": false,
    "tier": "caea27a4-f63f-4ae8-955e-5819f4f466a0",
    "drive": "Not needed",
    "route": "c867eaeb-d9af-4426-bfb1-24467c68b911",
    "seats": 71,
    "stops": [
     {
      "at": "08:05",
      "name": "Sample Prairie Lane at County Road 12",
      "stop": "35097808-090f-4ae3-b4a0-934140e84b8a",
      "riders": 4
     },
     {
      "at": "08:11",
      "name": "Sample Prairie Lane at Elm",
      "stop": "237027dd-c5ca-4d71-bd90-1b0577be5866",
      "riders": 4
     },
     {
      "at": "08:17",
      "name": "Sample Depot Street at 9th",
      "stop": "1a9b24a6-972d-416f-af99-25676600c914",
      "riders": 4
     },
     {
      "at": "08:23",
      "name": "Sample Orchard Way",
      "stop": "80f476f2-8d8b-41d8-8691-90fff2465ca7",
      "riders": 4
     }
    ],
    "campus": "8c5bcf69-d704-4de2-affd-a85c67580f19",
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
    "id": "ceb311a1-a7b9-4834-8081-273cd5c43be5",
    "keep": true,
    "kind": "Same",
    "name": "Lakeview south, afternoon",
    "over": false,
    "tier": "caea27a4-f63f-4ae8-955e-5819f4f466a0",
    "drive": "Not needed",
    "route": "c867eaeb-d9af-4426-bfb1-24467c68b911",
    "seats": 71,
    "stops": [
     {
      "at": "16:20",
      "name": "Sample Orchard Way",
      "stop": "80f476f2-8d8b-41d8-8691-90fff2465ca7",
      "riders": 4
     },
     {
      "at": "16:26",
      "name": "Sample Depot Street at 9th",
      "stop": "1a9b24a6-972d-416f-af99-25676600c914",
      "riders": 4
     },
     {
      "at": "16:32",
      "name": "Sample Prairie Lane at Elm",
      "stop": "237027dd-c5ca-4d71-bd90-1b0577be5866",
      "riders": 4
     },
     {
      "at": "16:38",
      "name": "Sample Prairie Lane at County Road 12",
      "stop": "35097808-090f-4ae3-b4a0-934140e84b8a",
      "riders": 4
     }
    ],
    "campus": "8c5bcf69-d704-4de2-affd-a85c67580f19",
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
    "id": "54f6ee7b-eca4-4117-8f6b-e6ef5132c86d",
    "keep": true,
    "kind": "Changed",
    "name": "Riverbend north, morning",
    "over": false,
    "tier": "fd636171-a417-42c3-91a6-241f3e2c319f",
    "drive": "Works",
    "route": "ff293992-0a0f-4a97-ab00-345ba3f0e3cc",
    "seats": 71,
    "stops": [
     {
      "at": "07:20",
      "name": "Sample Quarry Road at Farm Road 7",
      "stop": "279cb524-4812-43ff-bb72-d4ca8b771c7a",
      "riders": 3
     },
     {
      "at": "07:26",
      "name": "Sample Oak Street at 1st",
      "stop": "207bdf11-ad99-4390-bee0-314fbb215b2d",
      "riders": 4
     },
     {
      "at": "07:32",
      "name": "Sample Oak Street at 4th",
      "stop": "b8d8da81-5483-4969-9b99-af77b260958e",
      "riders": 4
     }
    ],
    "campus": "6fab867d-acca-4307-b5b0-324724f03fa7",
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
    "id": "4021ea49-a1e3-46aa-898e-786d6e02967f",
    "keep": true,
    "kind": "Changed",
    "name": "Riverbend south, morning",
    "over": false,
    "tier": "fd636171-a417-42c3-91a6-241f3e2c319f",
    "drive": "Not driven",
    "route": "ebe6f6bf-5b66-483d-ab17-12af85498769",
    "seats": 47,
    "stops": [
     {
      "at": "07:25",
      "name": "Sample Prairie Lane at County Road 12",
      "stop": "35097808-090f-4ae3-b4a0-934140e84b8a",
      "riders": 0
     },
     {
      "at": "07:31",
      "name": "Sample Prairie Lane at Elm",
      "stop": "237027dd-c5ca-4d71-bd90-1b0577be5866",
      "riders": 0
     },
     {
      "at": "07:37",
      "name": "Sample Orchard Way",
      "stop": "80f476f2-8d8b-41d8-8691-90fff2465ca7",
      "riders": 0
     },
     {
      "at": "07:43",
      "name": "Sample Creek Road at Mill",
      "stop": "33ebae48-b4ee-41e5-9375-14b0072e9c46",
      "riders": 3
     }
    ],
    "campus": "6fab867d-acca-4307-b5b0-324724f03fa7",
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
    "id": "a53822b9-5637-49f0-9ea1-8961a56c09b8",
    "keep": true,
    "kind": "Same",
    "name": "Riverbend north, afternoon",
    "over": false,
    "tier": "fd636171-a417-42c3-91a6-241f3e2c319f",
    "drive": "Not needed",
    "route": "ff293992-0a0f-4a97-ab00-345ba3f0e3cc",
    "seats": 71,
    "stops": [
     {
      "at": "15:35",
      "name": "Sample Creek Road at Mill",
      "stop": "33ebae48-b4ee-41e5-9375-14b0072e9c46",
      "riders": 3
     },
     {
      "at": "15:41",
      "name": "Sample Oak Street at 4th",
      "stop": "b8d8da81-5483-4969-9b99-af77b260958e",
      "riders": 4
     },
     {
      "at": "15:47",
      "name": "Sample Oak Street at 1st",
      "stop": "207bdf11-ad99-4390-bee0-314fbb215b2d",
      "riders": 4
     },
     {
      "at": "15:53",
      "name": "Sample Quarry Road at Farm Road 7",
      "stop": "279cb524-4812-43ff-bb72-d4ca8b771c7a",
      "riders": 3
     }
    ],
    "campus": "6fab867d-acca-4307-b5b0-324724f03fa7",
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
    "id": "fd94c98f-2405-4d71-ac47-c62d430a618f",
    "keep": true,
    "kind": "Same",
    "name": "Riverbend south, afternoon",
    "over": false,
    "tier": "fd636171-a417-42c3-91a6-241f3e2c319f",
    "drive": "Not needed",
    "route": "ebe6f6bf-5b66-483d-ab17-12af85498769",
    "seats": 47,
    "stops": [
     {
      "at": "15:35",
      "name": "Sample Orchard Way",
      "stop": "80f476f2-8d8b-41d8-8691-90fff2465ca7",
      "riders": 0
     },
     {
      "at": "15:41",
      "name": "Sample Prairie Lane at Elm",
      "stop": "237027dd-c5ca-4d71-bd90-1b0577be5866",
      "riders": 0
     },
     {
      "at": "15:47",
      "name": "Sample Prairie Lane at County Road 12",
      "stop": "35097808-090f-4ae3-b4a0-934140e84b8a",
      "riders": 0
     }
    ],
    "campus": "6fab867d-acca-4307-b5b0-324724f03fa7",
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
    "id": "33ebae48-b4ee-41e5-9375-14b0072e9c46",
    "name": "Sample Creek Road at Mill",
    "placed": true
   },
   {
    "id": "1a9b24a6-972d-416f-af99-25676600c914",
    "name": "Sample Depot Street at 9th",
    "placed": true
   },
   {
    "id": "207bdf11-ad99-4390-bee0-314fbb215b2d",
    "name": "Sample Oak Street at 1st",
    "placed": true
   },
   {
    "id": "b8d8da81-5483-4969-9b99-af77b260958e",
    "name": "Sample Oak Street at 4th",
    "placed": true
   },
   {
    "id": "80f476f2-8d8b-41d8-8691-90fff2465ca7",
    "name": "Sample Orchard Way",
    "placed": true
   },
   {
    "id": "35097808-090f-4ae3-b4a0-934140e84b8a",
    "name": "Sample Prairie Lane at County Road 12",
    "placed": true
   },
   {
    "id": "237027dd-c5ca-4d71-bd90-1b0577be5866",
    "name": "Sample Prairie Lane at Elm",
    "placed": true
   },
   {
    "id": "279cb524-4812-43ff-bb72-d4ca8b771c7a",
    "name": "Sample Quarry Road at Farm Road 7",
    "placed": true
   },
   {
    "id": "0c2c1a67-aec2-467d-82ec-95b94f544c4b",
    "name": "Sample Ridge Court",
    "placed": true
   }
  ],
  "tiers": [
   {
    "id": "3fab5e27-6468-446b-bd1f-2d8a688c9dcc",
    "name": "Tier 1, high school",
    "campuses": [
     "b1b40bdb-8421-4609-9e1a-611165c53017"
    ]
   },
   {
    "id": "fd636171-a417-42c3-91a6-241f3e2c319f",
    "name": "Tier 2, elementary",
    "campuses": [
     "6fab867d-acca-4307-b5b0-324724f03fa7"
    ]
   },
   {
    "id": "caea27a4-f63f-4ae8-955e-5819f4f466a0",
    "name": "Tier 3, middle school",
    "campuses": [
     "8c5bcf69-d704-4de2-affd-a85c67580f19"
    ]
   }
  ],
  "routes": [
   {
    "id": "c867eaeb-d9af-4426-bfb1-24467c68b911",
    "name": "Route 2, Lakeview south",
    "label": "Route 2, Lakeview south, bus 102, 71 seats"
   },
   {
    "id": "85d5b1d1-c06e-4fe6-a054-0fc3c95be5e5",
    "name": "Route 3, Founders north",
    "label": "Route 3, Founders north, bus 103, 20 seats"
   },
   {
    "id": "ff293992-0a0f-4a97-ab00-345ba3f0e3cc",
    "name": "Route 1, Riverbend north",
    "label": "Route 1, Riverbend north, bus 101, 71 seats"
   },
   {
    "id": "ebe6f6bf-5b66-483d-ab17-12af85498769",
    "name": "Route 4, Riverbend south",
    "label": "Route 4, Riverbend south, bus 104, 47 seats"
   }
  ],
  "allowed": true,
  "drivers": [
   {
    "id": "a57b1836-633c-4ee7-9f70-9e472b91a64c",
    "name": "Devon Marsh"
   },
   {
    "id": "f2ccd7db-720e-4dc5-9ea1-984cf4c39189",
    "name": "Hana Kowalski"
   },
   {
    "id": "cfe647bb-7f53-4ddf-a004-776d542a2712",
    "name": "Ruth Castillo"
   }
  ],
  "notices": [],
  "campuses": [
   {
    "id": "b1b40bdb-8421-4609-9e1a-611165c53017",
    "name": "Founders High (demo)"
   },
   {
    "id": "8c5bcf69-d704-4de2-affd-a85c67580f19",
    "name": "Lakeview Middle (demo)"
   },
   {
    "id": "6fab867d-acca-4307-b5b0-324724f03fa7",
    "name": "Riverbend Elementary (demo)"
   }
  ],
  "copied_at": "2026-12-12T18:14:53.31042+00:00",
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
  "id": "b45fd9ec-bf78-40b8-a50d-8a1468f4fb82",
  "name": "Ease the Riverbend north run",
  "state": "Dry run",
  "stages": [
   {
    "runs": 2,
    "campus": "b1b40bdb-8421-4609-9e1a-611165c53017",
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
    "campus": "8c5bcf69-d704-4de2-affd-a85c67580f19",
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
    "campus": "6fab867d-acca-4307-b5b0-324724f03fa7",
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
   "campus": "6fab867d-acca-4307-b5b0-324724f03fa7",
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
    "run": "a304f0e7-376b-4896-85ec-90819148a7e7",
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
    "run": "404ca91a-8f07-4855-809e-9533ec61499e",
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
    "run": "3a65d680-4ec2-4e34-a645-05c391a8d623",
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
    "run": "07c60bff-2f13-4476-abef-21828b7f7696",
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
    "run": "dd839d63-e7fb-4195-937e-612150ee0ab5",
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
    "run": "26150a10-5ed7-4386-bd68-f78b72c1301b",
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
    "run": "b56b0450-c664-4255-a464-dc9837f0d636",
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
    "run": "76dab033-5b53-402b-82da-1b1a3a237028",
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
    "vehicle": "485aa100-ef1f-4bbf-b46f-56c90b2627fe",
    "speed_mph": null
   },
   {
    "at": "2026-12-15T13:20:00+00:00",
    "bus": "104",
    "lat": 30.988,
    "lng": -97.02,
    "vehicle": "8e1cf3b6-7257-456b-9aab-cef07d8f1301",
    "speed_mph": null
   }
  ],
  "units": [
   {
    "bus": "101",
    "unit": null,
    "vehicle": "485aa100-ef1f-4bbf-b46f-56c90b2627fe"
   },
   {
    "bus": "102",
    "unit": null,
    "vehicle": "66a7d80e-1155-45b7-8946-eaf3970a4a1c"
   },
   {
    "bus": "103",
    "unit": null,
    "vehicle": "17c84800-4d9c-4f80-8a96-9da0bc166fe2"
   },
   {
    "bus": "104",
    "unit": null,
    "vehicle": "8e1cf3b6-7257-456b-9aab-cef07d8f1301"
   },
   {
    "bus": "105",
    "unit": null,
    "vehicle": "a55b76f5-8647-47a8-bb3c-91c0e8ae8c99"
   },
   {
    "bus": "A1",
    "unit": null,
    "vehicle": "b0cd212a-cb49-46ed-a73f-985cf0533d82"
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
  "run": "a304f0e7-376b-4896-85ec-90819148a7e7",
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
