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
    "id": "19aad4f9-5318-4b04-93e3-fd974126e5ce",
    "name": "Vera Schmidt",
    "grade": "7",
    "campus": "8736ad98-002d-4b16-aad1-578bda9947c1",
    "review": "Student Records moved this rider to another campus. The old runs ended. Assign a run for the new campus.",
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "f2242ba9-950b-4bc2-93be-91ec61c1e1ba",
    "name": "Abel Meyer",
    "grade": "3",
    "campus": "24ba2ce4-76ac-4188-951c-3fa87f09a175",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "59a00eb3-c887-4a35-ba11-49256ca7ce1f",
     "assignment": "6aa3dd97-c76b-4cbb-a2f9-4fa2cbbd6f4d"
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-12-04T19:15:41.482142+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "8eb16590-2fdf-4a16-8634-021807ff9488",
     "assignment": "551888e8-fcf3-41e6-bf30-472cb11b372f"
    }
   },
   {
    "id": "96b52f1b-3e5f-4839-93a2-5cd20a4001cf",
    "name": "Amara Santos",
    "grade": "K",
    "campus": "24ba2ce4-76ac-4188-951c-3fa87f09a175",
    "review": null,
    "enrolled": true,
    "has_home": false,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "fdec0271-ea8e-409c-8250-62ba6b72f6f3",
    "name": "Ana Patel",
    "grade": "12",
    "campus": "28c0b46f-da34-47d3-b387-8520dbb9bfae",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "ba564b3f-7319-4e53-bdcc-7f30c898af5a",
     "assignment": "fe14a3c9-2876-4185-8db3-b29c5f762d90"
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "a73d637d-f636-44ff-aa0c-191e907f1fdc",
     "assignment": "0887a305-97fc-4bab-92ec-c910106285ac"
    }
   },
   {
    "id": "1fed9576-ff3a-4664-a57a-787dce8d3367",
    "name": "Ava Morales",
    "grade": "12",
    "campus": "28c0b46f-da34-47d3-b387-8520dbb9bfae",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "ba564b3f-7319-4e53-bdcc-7f30c898af5a",
     "assignment": "0493a5ce-5d07-4444-8fb9-e03dfee5f3f0"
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T19:15:41.482142+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "a73d637d-f636-44ff-aa0c-191e907f1fdc",
     "assignment": "846132b9-d67a-4cd5-af65-80f4e64bb0cf"
    }
   },
   {
    "id": "344a96e7-d513-4aa9-9d22-cd16e71b4a37",
    "name": "Ben Lopez",
    "grade": "10",
    "campus": "28c0b46f-da34-47d3-b387-8520dbb9bfae",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "ba564b3f-7319-4e53-bdcc-7f30c898af5a",
     "assignment": "ae5c7f0c-72ec-4c03-b513-0017cb1f9080"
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T19:15:41.482142+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "a73d637d-f636-44ff-aa0c-191e907f1fdc",
     "assignment": "f25a839d-997e-4d6e-b5e8-5a8525d30543"
    }
   },
   {
    "id": "5a5f1717-472f-4e75-97ec-795397684eed",
    "name": "Caleb Reyes",
    "grade": "10",
    "campus": "28c0b46f-da34-47d3-b387-8520dbb9bfae",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "ba564b3f-7319-4e53-bdcc-7f30c898af5a",
     "assignment": "0e0902f4-e8f3-49e7-b9d6-99770eb96c12"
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "a73d637d-f636-44ff-aa0c-191e907f1fdc",
     "assignment": "b4596ae8-15e4-414a-a869-e0e78cefdc99"
    }
   },
   {
    "id": "34a984c5-f32a-476b-977f-18488372c736",
    "name": "Clara Nguyen",
    "grade": "10",
    "campus": "28c0b46f-da34-47d3-b387-8520dbb9bfae",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "ba564b3f-7319-4e53-bdcc-7f30c898af5a",
     "assignment": "31aa6c01-0bf1-45a5-89b0-29a7c441315e"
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "a73d637d-f636-44ff-aa0c-191e907f1fdc",
     "assignment": "fa644e13-dbd1-409f-b7c9-b23362059352"
    }
   },
   {
    "id": "881d4e06-8a91-47eb-a02e-174e6f61be30",
    "name": "Cole Brooks",
    "grade": "K",
    "campus": "24ba2ce4-76ac-4188-951c-3fa87f09a175",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "59a00eb3-c887-4a35-ba11-49256ca7ce1f",
     "assignment": "e6bf8c3c-537f-4794-b483-9670e5e8b5c5"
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "8eb16590-2fdf-4a16-8634-021807ff9488",
     "assignment": "6b7133fc-919a-4e32-a55b-bb7cdce3ced3"
    }
   },
   {
    "id": "60bd9ab9-071b-45fd-8ecd-28f1ff4a7a88",
    "name": "Daisy Ibarra",
    "grade": "7",
    "campus": "8736ad98-002d-4b16-aad1-578bda9947c1",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "833e70e2-d119-4b7d-b6fc-21374d9e99e1",
     "assignment": "ea000887-7129-4065-9590-916d44221f1c"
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-12-04T19:15:41.482142+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "5cfe4177-296c-4b93-90e9-bf1d762fcd9a",
     "assignment": "bf79ce3a-458e-4141-9353-63725e1f6f61"
    }
   },
   {
    "id": "ccd987a9-f7ff-48b0-80fc-994ed6fdac2a",
    "name": "Dean Kim",
    "grade": "3",
    "campus": "24ba2ce4-76ac-4188-951c-3fa87f09a175",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "59a00eb3-c887-4a35-ba11-49256ca7ce1f",
     "assignment": "80693d19-f104-4503-b397-5d82bf5d1cab"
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "8eb16590-2fdf-4a16-8634-021807ff9488",
     "assignment": "3e782688-aeac-403a-b921-c931aa11e5ce"
    }
   },
   {
    "id": "9fc588f1-2eb8-4ff8-8f98-3bf14c8cf1bd",
    "name": "Elena Harper",
    "grade": "12",
    "campus": "28c0b46f-da34-47d3-b387-8520dbb9bfae",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "ba564b3f-7319-4e53-bdcc-7f30c898af5a",
     "assignment": "c58d7944-2a73-4f64-8475-3c4e4bd86f31"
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T19:15:41.482142+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "a73d637d-f636-44ff-aa0c-191e907f1fdc",
     "assignment": "415263fd-83a0-458f-9e84-34c6a0203aa7"
    }
   },
   {
    "id": "479e143e-aa71-4135-b692-26cae662449e",
    "name": "Elena Tran",
    "grade": "10",
    "campus": "28c0b46f-da34-47d3-b387-8520dbb9bfae",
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-29T19:15:41.482142+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "62eb216e-f415-46b5-b840-c4baa24e10b8",
    "name": "Eli Rivera",
    "grade": "K",
    "campus": "24ba2ce4-76ac-4188-951c-3fa87f09a175",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "d140c12f-a6a5-4893-b776-57b548bdcb54",
    "name": "Esme Harper",
    "grade": "K",
    "campus": "24ba2ce4-76ac-4188-951c-3fa87f09a175",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "59a00eb3-c887-4a35-ba11-49256ca7ce1f",
     "assignment": "5be1aa5d-f8c0-4dba-920c-f91a0a525468"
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-12-04T19:15:41.482142+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "8eb16590-2fdf-4a16-8634-021807ff9488",
     "assignment": "d366492f-2a28-40a8-944c-6ace855ff6ac"
    }
   },
   {
    "id": "78bcbf98-d0d8-4766-89a2-8ee77fe0793c",
    "name": "Ezra Flores",
    "grade": "6",
    "campus": "8736ad98-002d-4b16-aad1-578bda9947c1",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "833e70e2-d119-4b7d-b6fc-21374d9e99e1",
     "assignment": "77379e12-747a-435c-865c-b45d34d2f779"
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T19:15:41.482142+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "5cfe4177-296c-4b93-90e9-bf1d762fcd9a",
     "assignment": "31e43414-7959-4835-a898-8c7c80a755da"
    }
   },
   {
    "id": "b017d39c-40af-447a-84f0-9cd51b3c0e40",
    "name": "Finn Brooks",
    "grade": "12",
    "campus": "28c0b46f-da34-47d3-b387-8520dbb9bfae",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "ba564b3f-7319-4e53-bdcc-7f30c898af5a",
     "assignment": "2d126d71-f7d1-438e-b1b2-dc3c156eb8ee"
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "a73d637d-f636-44ff-aa0c-191e907f1fdc",
     "assignment": "9482b5d5-d11d-4541-9a38-fd440c792f90"
    }
   },
   {
    "id": "af3fc406-ad27-435b-af5b-3e462d3dfc9a",
    "name": "Grant Reyes",
    "grade": "7",
    "campus": "8736ad98-002d-4b16-aad1-578bda9947c1",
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-29T19:15:41.482142+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "135176a7-8117-40d4-a9da-d9e9bd8f6b2c",
    "name": "Hazel Greene",
    "grade": "6",
    "campus": "8736ad98-002d-4b16-aad1-578bda9947c1",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "833e70e2-d119-4b7d-b6fc-21374d9e99e1",
     "assignment": "36e60fc0-7017-4430-bab2-f33b6abfbd2b"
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "5cfe4177-296c-4b93-90e9-bf1d762fcd9a",
     "assignment": "aa73964b-d58c-4745-a7a8-3452ade2ad67"
    }
   },
   {
    "id": "d50ffab5-aba0-4769-b5fc-c8c9e6d3710a",
    "name": "Hugo Wright",
    "grade": "3",
    "campus": "24ba2ce4-76ac-4188-951c-3fa87f09a175",
    "review": null,
    "enrolled": true,
    "has_home": false,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "2f169f92-509a-47fe-93a5-f2ed06f0f488",
    "name": "Idris Singh",
    "grade": "7",
    "campus": "8736ad98-002d-4b16-aad1-578bda9947c1",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "22f297fe-0bd4-41ae-a6ec-20b26432b514",
    "name": "Iris Alvarez",
    "grade": "6",
    "campus": "8736ad98-002d-4b16-aad1-578bda9947c1",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "833e70e2-d119-4b7d-b6fc-21374d9e99e1",
     "assignment": "bd1f9033-f958-4dde-bc38-f5aec9127c14"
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "5cfe4177-296c-4b93-90e9-bf1d762fcd9a",
     "assignment": "85f0ab21-974e-44ec-b640-5e1f2d4e9bcd"
    }
   },
   {
    "id": "45e14252-4fb8-4d17-bd05-552931260594",
    "name": "Ivy Mensah",
    "grade": "12",
    "campus": "28c0b46f-da34-47d3-b387-8520dbb9bfae",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "ba564b3f-7319-4e53-bdcc-7f30c898af5a",
     "assignment": "8f168a3e-817b-4d4f-b26e-5032c5aa1785"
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-12-04T19:15:41.482142+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "a73d637d-f636-44ff-aa0c-191e907f1fdc",
     "assignment": "272aa8a9-12c6-4055-b3f5-a0dffe09d2cd"
    }
   },
   {
    "id": "56f0c1da-ec13-436e-bd1c-69e0da21ffa7",
    "name": "Jay Chen",
    "grade": "7",
    "campus": "8736ad98-002d-4b16-aad1-578bda9947c1",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "833e70e2-d119-4b7d-b6fc-21374d9e99e1",
     "assignment": "f68a1230-0b88-48ed-a766-22010fa72523"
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "5cfe4177-296c-4b93-90e9-bf1d762fcd9a",
     "assignment": "e3f57aa2-2272-4cd0-8b7c-be885295ead3"
    }
   },
   {
    "id": "d88e53d9-eac3-4b80-a4c3-08ccf7dc701b",
    "name": "Jonah Lindqvist",
    "grade": "6",
    "campus": "8736ad98-002d-4b16-aad1-578bda9947c1",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "833e70e2-d119-4b7d-b6fc-21374d9e99e1",
     "assignment": "16663ac8-ec3c-439c-9797-cccd2fd1467d"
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "5cfe4177-296c-4b93-90e9-bf1d762fcd9a",
     "assignment": "4abb6077-2bc7-43d9-80d0-0e37bcba85f6"
    }
   },
   {
    "id": "769426a1-a024-467d-b6f5-f0d06b5d435c",
    "name": "Jude Meyer",
    "grade": "10",
    "campus": "28c0b46f-da34-47d3-b387-8520dbb9bfae",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "ba564b3f-7319-4e53-bdcc-7f30c898af5a",
     "assignment": "8e24ab5d-5779-427b-97e6-324444196dff"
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "a73d637d-f636-44ff-aa0c-191e907f1fdc",
     "assignment": "06b9569e-8f3c-4096-8de5-d68b141c1f08"
    }
   },
   {
    "id": "ae7de6d5-a29f-4d14-be90-b1a0db4c0dfc",
    "name": "June Okoye",
    "grade": "K",
    "campus": "24ba2ce4-76ac-4188-951c-3fa87f09a175",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "59a00eb3-c887-4a35-ba11-49256ca7ce1f",
     "assignment": "ad6b6f9a-6f12-4261-bfc0-2f7c6f3f6706"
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "8eb16590-2fdf-4a16-8634-021807ff9488",
     "assignment": "cb2f9cbb-de1c-4ce8-80f8-ead5d01c921d"
    }
   },
   {
    "id": "0e79163d-df96-42c3-807c-1c8275928b37",
    "name": "Kira Nguyen",
    "grade": "3",
    "campus": "24ba2ce4-76ac-4188-951c-3fa87f09a175",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "59a00eb3-c887-4a35-ba11-49256ca7ce1f",
     "assignment": "9b9665f9-f192-4ba6-a93d-c822af5c6138"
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T19:15:41.482142+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "8eb16590-2fdf-4a16-8634-021807ff9488",
     "assignment": "aea97b75-0f49-4f6d-b11e-197f503e3dee"
    }
   },
   {
    "id": "791d530e-dd17-4b04-b7fd-fc60fba3a7fe",
    "name": "Kofi Novak",
    "grade": "7",
    "campus": "8736ad98-002d-4b16-aad1-578bda9947c1",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "833e70e2-d119-4b7d-b6fc-21374d9e99e1",
     "assignment": "3cc48ec7-d8b1-44a9-bc4d-7c0a7fd54fb2"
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-12-04T19:15:41.482142+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "5cfe4177-296c-4b93-90e9-bf1d762fcd9a",
     "assignment": "d808619d-6633-4755-b59d-a8b87be06b6f"
    }
   },
   {
    "id": "488de0a1-6260-4dc7-aefa-81085ef12775",
    "name": "Lena Ibarra",
    "grade": "3",
    "campus": "24ba2ce4-76ac-4188-951c-3fa87f09a175",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "59a00eb3-c887-4a35-ba11-49256ca7ce1f",
     "assignment": "2b70aabd-aaf5-4242-9d64-5f45d1eed1d6"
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T19:15:41.482142+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "8eb16590-2fdf-4a16-8634-021807ff9488",
     "assignment": "04e2bbe3-46fe-4dbf-98f6-81e84d2098a4"
    }
   },
   {
    "id": "11f4156d-c9b8-48c0-aab6-6fd27283565e",
    "name": "Leo Hughes",
    "grade": "6",
    "campus": "8736ad98-002d-4b16-aad1-578bda9947c1",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "833e70e2-d119-4b7d-b6fc-21374d9e99e1",
     "assignment": "f7bb4041-4248-4600-9c85-b83518139642"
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T19:15:41.482142+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "5cfe4177-296c-4b93-90e9-bf1d762fcd9a",
     "assignment": "0a640de8-258f-4703-9d3e-67d50bc95e99"
    }
   },
   {
    "id": "f4f46b55-c69e-4a90-a064-42d673451215",
    "name": "Liam Wright",
    "grade": "12",
    "campus": "28c0b46f-da34-47d3-b387-8520dbb9bfae",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Founders High (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "7fa0235f-69cb-4077-985f-b34970c96d4e",
    "name": "Lucy Schmidt",
    "grade": "10",
    "campus": "28c0b46f-da34-47d3-b387-8520dbb9bfae",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "ba564b3f-7319-4e53-bdcc-7f30c898af5a",
     "assignment": "f44d13cc-86ce-496b-b435-e25189941ea8"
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "a73d637d-f636-44ff-aa0c-191e907f1fdc",
     "assignment": "58269232-dd3d-4592-a3d1-1a9803f5dde8"
    }
   },
   {
    "id": "b69a716c-d0e8-4565-bf3b-353d8495689b",
    "name": "Luke Walsh",
    "grade": "12",
    "campus": "28c0b46f-da34-47d3-b387-8520dbb9bfae",
    "review": null,
    "enrolled": true,
    "has_home": false,
    "to_school": null,
    "campus_name": "Founders High (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "5dc09180-2b61-48db-af06-3c426d577a17",
    "name": "Mateo Singh",
    "grade": "6",
    "campus": "8736ad98-002d-4b16-aad1-578bda9947c1",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "77cea8c2-4e9a-46e3-b373-3997a6209a13",
    "name": "Maya Santos",
    "grade": "12",
    "campus": "28c0b46f-da34-47d3-b387-8520dbb9bfae",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "ba564b3f-7319-4e53-bdcc-7f30c898af5a",
     "assignment": "eec54bf6-20db-4a9a-921d-61afa95dce0c"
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-12-04T19:15:41.482142+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "a73d637d-f636-44ff-aa0c-191e907f1fdc",
     "assignment": "0516529e-1ed5-48fd-ba5c-b545169a3527"
    }
   },
   {
    "id": "ff1aa700-34ff-49d4-8fec-11f11cf7e34c",
    "name": "Mia Rivera",
    "grade": "3",
    "campus": "24ba2ce4-76ac-4188-951c-3fa87f09a175",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "d83df3a3-a7e5-475e-bcc3-f0940bf727ba",
    "name": "Miles Haddad",
    "grade": "6",
    "campus": "8736ad98-002d-4b16-aad1-578bda9947c1",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "833e70e2-d119-4b7d-b6fc-21374d9e99e1",
     "assignment": "7df7023a-9a59-45fc-8622-fc41341f4439"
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "5cfe4177-296c-4b93-90e9-bf1d762fcd9a",
     "assignment": "b4d1d622-e037-4bbc-a936-302e52d72d14"
    }
   },
   {
    "id": "fa7fa8d5-62af-4448-a8e9-a80bcb035067",
    "name": "Miles Kim",
    "grade": "10",
    "campus": "28c0b46f-da34-47d3-b387-8520dbb9bfae",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "ba564b3f-7319-4e53-bdcc-7f30c898af5a",
     "assignment": "a2f04990-8088-4dee-a3e1-cc4a689f6b85"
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "a73d637d-f636-44ff-aa0c-191e907f1fdc",
     "assignment": "cda803ee-8df7-418b-b3d6-0fd47342872c"
    }
   },
   {
    "id": "341d2a34-4009-41c4-b459-588841e995e7",
    "name": "Mina Khan",
    "grade": "7",
    "campus": "8736ad98-002d-4b16-aad1-578bda9947c1",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "833e70e2-d119-4b7d-b6fc-21374d9e99e1",
     "assignment": "6f6abb8e-1e17-4a0f-aa8c-626bba420951"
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "5cfe4177-296c-4b93-90e9-bf1d762fcd9a",
     "assignment": "6d41c2c4-58e0-48b9-88b6-8072393f7a78"
    }
   },
   {
    "id": "eaa1b759-cc6d-4d19-ac5b-5e15afe9198f",
    "name": "Mina Mensah",
    "grade": "3",
    "campus": "24ba2ce4-76ac-4188-951c-3fa87f09a175",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "59a00eb3-c887-4a35-ba11-49256ca7ce1f",
     "assignment": "82a92310-3d8c-478e-8d6d-cfee31f8ff3c"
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "8eb16590-2fdf-4a16-8634-021807ff9488",
     "assignment": "c2af99f6-d9a5-4f31-9eed-27f2f64759b8"
    }
   },
   {
    "id": "375c4bae-ff71-4f60-8fdb-89fcc25d4074",
    "name": "Naomi Ortega",
    "grade": "K",
    "campus": "24ba2ce4-76ac-4188-951c-3fa87f09a175",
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-29T19:15:41.482142+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "43dab6de-ef2d-4309-8672-d9ed601dff21",
    "name": "Nico Dawson",
    "grade": "7",
    "campus": "8736ad98-002d-4b16-aad1-578bda9947c1",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "833e70e2-d119-4b7d-b6fc-21374d9e99e1",
     "assignment": "c6a00d7b-e8b2-4ee4-8996-a89700e2aa07"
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-12-04T19:15:41.482142+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "5cfe4177-296c-4b93-90e9-bf1d762fcd9a",
     "assignment": "65fd68d6-bf02-41d3-b400-af0ae3c7c8b7"
    }
   },
   {
    "id": "41d029f1-cfc8-4708-99b0-1baa92075fba",
    "name": "Nina Castillo",
    "grade": "10",
    "campus": "28c0b46f-da34-47d3-b387-8520dbb9bfae",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "ba564b3f-7319-4e53-bdcc-7f30c898af5a",
     "assignment": "6d9f7085-f542-4e19-9089-4d653c18ff54"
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T19:15:41.482142+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "a73d637d-f636-44ff-aa0c-191e907f1fdc",
     "assignment": "7714f961-d9c3-44a7-b2eb-19e8705cbe07"
    }
   },
   {
    "id": "f58deaaa-a1e3-4881-87b0-2961ea6f39f8",
    "name": "Noah Bennett",
    "grade": "12",
    "campus": "28c0b46f-da34-47d3-b387-8520dbb9bfae",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "ba564b3f-7319-4e53-bdcc-7f30c898af5a",
     "assignment": "62deece6-9884-4f93-b244-f0dc2df7754c"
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "a73d637d-f636-44ff-aa0c-191e907f1fdc",
     "assignment": "e4e7c900-588b-4925-8465-4895366ed637"
    }
   },
   {
    "id": "6727d547-b0e6-4016-9ce6-74ec77438367",
    "name": "Nora Okafor",
    "grade": "6",
    "campus": "8736ad98-002d-4b16-aad1-578bda9947c1",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "833e70e2-d119-4b7d-b6fc-21374d9e99e1",
     "assignment": "3aad5f6e-c74e-4e58-bbbb-82900ae8bb58"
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "5cfe4177-296c-4b93-90e9-bf1d762fcd9a",
     "assignment": "239d5eaf-1f7c-4686-b2aa-64bae8113698"
    }
   },
   {
    "id": "58e450a1-1862-4414-8877-e6483d8510e6",
    "name": "Omar Novak",
    "grade": "10",
    "campus": "28c0b46f-da34-47d3-b387-8520dbb9bfae",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "ba564b3f-7319-4e53-bdcc-7f30c898af5a",
     "assignment": "b23f82bc-7e3a-48f6-a37d-316ff950936f"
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-12-04T19:15:41.482142+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "a73d637d-f636-44ff-aa0c-191e907f1fdc",
     "assignment": "7d0a70c4-7951-471b-9532-b419acc6ecae"
    }
   },
   {
    "id": "c9f73235-169d-4776-b068-e68f815ef08f",
    "name": "Opal Morales",
    "grade": "3",
    "campus": "24ba2ce4-76ac-4188-951c-3fa87f09a175",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "59a00eb3-c887-4a35-ba11-49256ca7ce1f",
     "assignment": "88f3c20e-2453-4ea8-a6c3-f524b073d548"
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
     "recorded_at": "2026-12-24T19:15:41.482142+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "8eb16590-2fdf-4a16-8634-021807ff9488",
     "assignment": "b97356cf-150e-4bcf-9cab-5ac50ae36745"
    }
   }
  ],
  "sample": true,
  "allowed": true,
  "campuses": [
   {
    "id": "9632e164-b27e-4669-a21b-0b4bdfcb5e6e",
    "name": "Cypress Creek Elementary (demo)"
   },
   {
    "id": "28c0b46f-da34-47d3-b387-8520dbb9bfae",
    "name": "Founders High (demo)"
   },
   {
    "id": "8736ad98-002d-4b16-aad1-578bda9947c1",
    "name": "Lakeview Middle (demo)"
   },
   {
    "id": "24ba2ce4-76ac-4188-951c-3fa87f09a175",
    "name": "Riverbend Elementary (demo)"
   }
  ],
  "measures": [
   "Measured on a map by a person",
   "Driven and read from the odometer",
   "From a routing engine",
   "Measured on the road map",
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
    "id": "f319c14d-7549-4d87-b14d-408b426ef685",
    "lat": 31.036,
    "lng": -96.996,
    "name": "Sample Creek Road at Mill",
    "runs": 4,
    "active": true,
    "description": "Gravel pull-off on the east side"
   },
   {
    "id": "d2b244f8-35ab-43e5-935e-d9ee24699427",
    "lat": 30.959,
    "lng": -97.012,
    "name": "Sample Depot Street at 9th",
    "runs": 2,
    "active": true,
    "description": "Across from the feed store"
   },
   {
    "id": "fdd337ea-c995-4ce4-8ce1-7013a1f47962",
    "lat": 31.024,
    "lng": -97.031,
    "name": "Sample Oak Street at 1st",
    "runs": 4,
    "active": true,
    "description": "Corner by the mailbox cluster"
   },
   {
    "id": "dc81bd0f-4575-4247-9ca6-eadd146e0ffc",
    "lat": 31.021,
    "lng": -97.018,
    "name": "Sample Oak Street at 4th",
    "runs": 2,
    "active": true,
    "description": "In front of the park gate"
   },
   {
    "id": "8646cb13-4e51-4ff4-9583-39f2c8bf8ca3",
    "lat": 30.967,
    "lng": -97.029,
    "name": "Sample Orchard Way",
    "runs": 4,
    "active": true,
    "description": "Entrance to the apartments"
   },
   {
    "id": "d9e5cda4-f076-4698-86da-ab97581337c8",
    "lat": 30.972,
    "lng": -96.959,
    "name": "Sample Prairie Lane at County Road 12",
    "runs": 4,
    "active": true,
    "description": "By the green cattle gate"
   },
   {
    "id": "3db32909-8eab-48b4-b7dd-8181a4c689a7",
    "lat": 30.981,
    "lng": -96.973,
    "name": "Sample Prairie Lane at Elm",
    "runs": 4,
    "active": true,
    "description": "Bus shelter"
   },
   {
    "id": "e3389168-a3d3-4192-bf52-3ea6722091c0",
    "lat": 31.058,
    "lng": -97.044,
    "name": "Sample Quarry Road at Farm Road 7",
    "runs": 4,
    "active": true,
    "description": "Wide shoulder, north side"
   },
   {
    "id": "483df8bf-d2f2-47fc-a00c-298ba9fef97c",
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
    "id": "596048b0-9f1b-48f1-8826-b49de3a124e8",
    "name": "Tier 1, high school",
    "note": null,
    "campuses": [
     "28c0b46f-da34-47d3-b387-8520dbb9bfae"
    ],
    "bells_from": "Entered by Transportation. Campus bell schedules are not in the system yet.",
    "campus_names": [
     "Founders High (demo)"
    ],
    "morning_bell": "07:25",
    "afternoon_bell": "14:35"
   },
   {
    "id": "0569f50d-4d2a-427e-b18a-41b399f93b41",
    "name": "Tier 2, elementary",
    "note": null,
    "campuses": [
     "24ba2ce4-76ac-4188-951c-3fa87f09a175"
    ],
    "bells_from": "Entered by Transportation. Campus bell schedules are not in the system yet.",
    "campus_names": [
     "Riverbend Elementary (demo)"
    ],
    "morning_bell": "08:05",
    "afternoon_bell": "15:20"
   },
   {
    "id": "0a58a1d0-2f49-4635-b58f-d01f1c2d5da3",
    "name": "Tier 3, middle school",
    "note": null,
    "campuses": [
     "8736ad98-002d-4b16-aad1-578bda9947c1"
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
    "id": "43f35044-bc5a-4a4e-9e04-a26190456b99",
    "name": "Central bus barn"
   },
   {
    "id": "595856b0-478f-4689-ac4d-f50f565a89d2",
    "name": "North lot"
   }
  ],
  "routes": [
   {
    "id": "b4861b46-a086-49ac-8b51-77fe19a25d6c",
    "name": "Route 2, Lakeview south",
    "runs": [
     {
      "id": "833e70e2-d119-4b7d-b6fc-21374d9e99e1",
      "name": "Lakeview south, morning",
      "over": false,
      "tier": "0a58a1d0-2f49-4635-b58f-d01f1c2d5da3",
      "seats": 71,
      "stops": [
       {
        "at": "08:05",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "d9e5cda4-f076-4698-86da-ab97581337c8"
       },
       {
        "at": "08:11",
        "name": "Sample Prairie Lane at Elm",
        "stop": "3db32909-8eab-48b4-b7dd-8181a4c689a7"
       },
       {
        "at": "08:17",
        "name": "Sample Depot Street at 9th",
        "stop": "d2b244f8-35ab-43e5-935e-d9ee24699427"
       },
       {
        "at": "08:23",
        "name": "Sample Orchard Way",
        "stop": "8646cb13-4e51-4ff4-9583-39f2c8bf8ca3"
       }
      ],
      "active": true,
      "campus": "8736ad98-002d-4b16-aad1-578bda9947c1",
      "riders": 16,
      "direction": "To school",
      "tier_name": "Tier 3, middle school",
      "campus_name": "Lakeview Middle (demo)"
     },
     {
      "id": "5cfe4177-296c-4b93-90e9-bf1d762fcd9a",
      "name": "Lakeview south, afternoon",
      "over": false,
      "tier": "0a58a1d0-2f49-4635-b58f-d01f1c2d5da3",
      "seats": 71,
      "stops": [
       {
        "at": "16:20",
        "name": "Sample Orchard Way",
        "stop": "8646cb13-4e51-4ff4-9583-39f2c8bf8ca3"
       },
       {
        "at": "16:26",
        "name": "Sample Depot Street at 9th",
        "stop": "d2b244f8-35ab-43e5-935e-d9ee24699427"
       },
       {
        "at": "16:32",
        "name": "Sample Prairie Lane at Elm",
        "stop": "3db32909-8eab-48b4-b7dd-8181a4c689a7"
       },
       {
        "at": "16:38",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "d9e5cda4-f076-4698-86da-ab97581337c8"
       }
      ],
      "active": true,
      "campus": "8736ad98-002d-4b16-aad1-578bda9947c1",
      "riders": 16,
      "direction": "From school",
      "tier_name": "Tier 3, middle school",
      "campus_name": "Lakeview Middle (demo)"
     }
    ],
    "depot": "43f35044-bc5a-4a4e-9e04-a26190456b99",
    "seats": 71,
    "active": true,
    "driver": "ce4b456a-1764-4abb-9dcf-c83bdc2f3675",
    "vehicle": "7c84837e-c081-4443-992b-795123ba606c",
    "depot_name": "Central bus barn",
    "driver_name": "Devon Marsh",
    "vehicle_number": "102"
   },
   {
    "id": "81277b38-e861-4ba2-9fd7-68c090bbc49f",
    "name": "Route 3, Founders north",
    "runs": [
     {
      "id": "ba564b3f-7319-4e53-bdcc-7f30c898af5a",
      "name": "Founders north, morning",
      "over": true,
      "tier": "596048b0-9f1b-48f1-8826-b49de3a124e8",
      "seats": 20,
      "stops": [
       {
        "at": "06:40",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "e3389168-a3d3-4192-bf52-3ea6722091c0"
       },
       {
        "at": "06:46",
        "name": "Sample Ridge Court",
        "stop": "483df8bf-d2f2-47fc-a00c-298ba9fef97c"
       },
       {
        "at": "06:52",
        "name": "Sample Creek Road at Mill",
        "stop": "f319c14d-7549-4d87-b14d-408b426ef685"
       },
       {
        "at": "06:58",
        "name": "Sample Oak Street at 1st",
        "stop": "fdd337ea-c995-4ce4-8ce1-7013a1f47962"
       }
      ],
      "active": true,
      "campus": "28c0b46f-da34-47d3-b387-8520dbb9bfae",
      "riders": 21,
      "direction": "To school",
      "tier_name": "Tier 1, high school",
      "campus_name": "Founders High (demo)"
     },
     {
      "id": "a73d637d-f636-44ff-aa0c-191e907f1fdc",
      "name": "Founders north, afternoon",
      "over": true,
      "tier": "596048b0-9f1b-48f1-8826-b49de3a124e8",
      "seats": 20,
      "stops": [
       {
        "at": "14:50",
        "name": "Sample Oak Street at 1st",
        "stop": "fdd337ea-c995-4ce4-8ce1-7013a1f47962"
       },
       {
        "at": "14:56",
        "name": "Sample Creek Road at Mill",
        "stop": "f319c14d-7549-4d87-b14d-408b426ef685"
       },
       {
        "at": "15:02",
        "name": "Sample Ridge Court",
        "stop": "483df8bf-d2f2-47fc-a00c-298ba9fef97c"
       },
       {
        "at": "15:08",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "e3389168-a3d3-4192-bf52-3ea6722091c0"
       }
      ],
      "active": true,
      "campus": "28c0b46f-da34-47d3-b387-8520dbb9bfae",
      "riders": 21,
      "direction": "From school",
      "tier_name": "Tier 1, high school",
      "campus_name": "Founders High (demo)"
     }
    ],
    "depot": "595856b0-478f-4689-ac4d-f50f565a89d2",
    "seats": 20,
    "active": true,
    "driver": "1ff9c6c0-d77f-4c6f-97d5-276d6f0a09c7",
    "vehicle": "3cdb2a78-129f-430e-be7a-2066d8ea6d6b",
    "depot_name": "North lot",
    "driver_name": "Hana Kowalski",
    "vehicle_number": "103"
   },
   {
    "id": "6bb152b7-9cde-4a6f-bb45-252662ab9572",
    "name": "Route 1, Riverbend north",
    "runs": [
     {
      "id": "59a00eb3-c887-4a35-ba11-49256ca7ce1f",
      "name": "Riverbend north, morning",
      "over": false,
      "tier": "0569f50d-4d2a-427e-b18a-41b399f93b41",
      "seats": 71,
      "stops": [
       {
        "at": "07:20",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "e3389168-a3d3-4192-bf52-3ea6722091c0"
       },
       {
        "at": "07:26",
        "name": "Sample Oak Street at 1st",
        "stop": "fdd337ea-c995-4ce4-8ce1-7013a1f47962"
       },
       {
        "at": "07:32",
        "name": "Sample Oak Street at 4th",
        "stop": "dc81bd0f-4575-4247-9ca6-eadd146e0ffc"
       },
       {
        "at": "07:38",
        "name": "Sample Creek Road at Mill",
        "stop": "f319c14d-7549-4d87-b14d-408b426ef685"
       }
      ],
      "active": true,
      "campus": "24ba2ce4-76ac-4188-951c-3fa87f09a175",
      "riders": 14,
      "direction": "To school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     },
     {
      "id": "8eb16590-2fdf-4a16-8634-021807ff9488",
      "name": "Riverbend north, afternoon",
      "over": false,
      "tier": "0569f50d-4d2a-427e-b18a-41b399f93b41",
      "seats": 71,
      "stops": [
       {
        "at": "15:35",
        "name": "Sample Creek Road at Mill",
        "stop": "f319c14d-7549-4d87-b14d-408b426ef685"
       },
       {
        "at": "15:41",
        "name": "Sample Oak Street at 4th",
        "stop": "dc81bd0f-4575-4247-9ca6-eadd146e0ffc"
       },
       {
        "at": "15:47",
        "name": "Sample Oak Street at 1st",
        "stop": "fdd337ea-c995-4ce4-8ce1-7013a1f47962"
       },
       {
        "at": "15:53",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "e3389168-a3d3-4192-bf52-3ea6722091c0"
       }
      ],
      "active": true,
      "campus": "24ba2ce4-76ac-4188-951c-3fa87f09a175",
      "riders": 14,
      "direction": "From school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     }
    ],
    "depot": "43f35044-bc5a-4a4e-9e04-a26190456b99",
    "seats": 71,
    "active": true,
    "driver": "08e184fd-19da-4b44-9b50-f374754930df",
    "vehicle": "e74298cd-df27-4963-ab16-58eed65a772a",
    "depot_name": "Central bus barn",
    "driver_name": "Ruth Castillo",
    "vehicle_number": "101"
   },
   {
    "id": "fa277cb7-8294-4ac4-a027-4ea80b1abc6e",
    "name": "Route 4, Riverbend south",
    "runs": [
     {
      "id": "65fc4590-fbb8-49a7-a2bd-29bcf05bd5cf",
      "name": "Riverbend south, morning",
      "over": false,
      "tier": "0569f50d-4d2a-427e-b18a-41b399f93b41",
      "seats": 47,
      "stops": [
       {
        "at": "07:25",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "d9e5cda4-f076-4698-86da-ab97581337c8"
       },
       {
        "at": "07:31",
        "name": "Sample Prairie Lane at Elm",
        "stop": "3db32909-8eab-48b4-b7dd-8181a4c689a7"
       },
       {
        "at": "07:37",
        "name": "Sample Orchard Way",
        "stop": "8646cb13-4e51-4ff4-9583-39f2c8bf8ca3"
       }
      ],
      "active": true,
      "campus": "24ba2ce4-76ac-4188-951c-3fa87f09a175",
      "riders": 0,
      "direction": "To school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     },
     {
      "id": "f07ca441-8e2a-4f6e-a953-ecc498d92189",
      "name": "Riverbend south, afternoon",
      "over": false,
      "tier": "0569f50d-4d2a-427e-b18a-41b399f93b41",
      "seats": 47,
      "stops": [
       {
        "at": "15:35",
        "name": "Sample Orchard Way",
        "stop": "8646cb13-4e51-4ff4-9583-39f2c8bf8ca3"
       },
       {
        "at": "15:41",
        "name": "Sample Prairie Lane at Elm",
        "stop": "3db32909-8eab-48b4-b7dd-8181a4c689a7"
       },
       {
        "at": "15:47",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "d9e5cda4-f076-4698-86da-ab97581337c8"
       }
      ],
      "active": true,
      "campus": "24ba2ce4-76ac-4188-951c-3fa87f09a175",
      "riders": 0,
      "direction": "From school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     }
    ],
    "depot": "43f35044-bc5a-4a4e-9e04-a26190456b99",
    "seats": 47,
    "active": true,
    "driver": null,
    "vehicle": "265cd5b7-1b0e-4042-825e-d8ab7f7d5a6f",
    "depot_name": "Central bus barn",
    "driver_name": null,
    "vehicle_number": "104"
   }
  ],
  "sample": true,
  "allowed": true,
  "drivers": [
   {
    "id": "ce4b456a-1764-4abb-9dcf-c83bdc2f3675",
    "name": "Devon Marsh"
   },
   {
    "id": "1ff9c6c0-d77f-4c6f-97d5-276d6f0a09c7",
    "name": "Hana Kowalski"
   },
   {
    "id": "08e184fd-19da-4b44-9b50-f374754930df",
    "name": "Ruth Castillo"
   }
  ],
  "campuses": [
   {
    "id": "9632e164-b27e-4669-a21b-0b4bdfcb5e6e",
    "name": "Cypress Creek Elementary (demo)"
   },
   {
    "id": "28c0b46f-da34-47d3-b387-8520dbb9bfae",
    "name": "Founders High (demo)"
   },
   {
    "id": "8736ad98-002d-4b16-aad1-578bda9947c1",
    "name": "Lakeview Middle (demo)"
   },
   {
    "id": "24ba2ce4-76ac-4188-951c-3fa87f09a175",
    "name": "Riverbend Elementary (demo)"
   }
  ],
  "vehicles": [
   {
    "id": "838f8a0f-5f85-4996-9abb-c75cf4a81b54",
    "label": "A1, School activity bus, 44 seats"
   },
   {
    "id": "e74298cd-df27-4963-ab16-58eed65a772a",
    "label": "101, School bus, 71 seats"
   },
   {
    "id": "7c84837e-c081-4443-992b-795123ba606c",
    "label": "102, School bus, 71 seats"
   },
   {
    "id": "3cdb2a78-129f-430e-be7a-2066d8ea6d6b",
    "label": "103, School bus, 20 seats"
   },
   {
    "id": "265cd5b7-1b0e-4042-825e-d8ab7f7d5a6f",
    "label": "104, School bus, 47 seats"
   },
   {
    "id": "4fc9a84b-24d6-4b7f-999e-70db3cbaf7ce",
    "label": "105, School bus, 71 seats"
   }
  ],
  "can_route": true
 },
 "tr_map": {
  "runs": [
   {
    "id": "833e70e2-d119-4b7d-b6fc-21374d9e99e1",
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
    "id": "5cfe4177-296c-4b93-90e9-bf1d762fcd9a",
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
    "id": "ba564b3f-7319-4e53-bdcc-7f30c898af5a",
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
    "id": "a73d637d-f636-44ff-aa0c-191e907f1fdc",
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
    "id": "59a00eb3-c887-4a35-ba11-49256ca7ce1f",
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
    "id": "8eb16590-2fdf-4a16-8634-021807ff9488",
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
    "id": "65fc4590-fbb8-49a7-a2bd-29bcf05bd5cf",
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
    "id": "f07ca441-8e2a-4f6e-a953-ecc498d92189",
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
    "id": "f319c14d-7549-4d87-b14d-408b426ef685",
    "lat": 31.036,
    "lng": -96.996,
    "name": "Sample Creek Road at Mill",
    "runs": 4,
    "boarding": 16,
    "description": "Gravel pull-off on the east side"
   },
   {
    "id": "d2b244f8-35ab-43e5-935e-d9ee24699427",
    "lat": 30.959,
    "lng": -97.012,
    "name": "Sample Depot Street at 9th",
    "runs": 2,
    "boarding": 8,
    "description": "Across from the feed store"
   },
   {
    "id": "fdd337ea-c995-4ce4-8ce1-7013a1f47962",
    "lat": 31.024,
    "lng": -97.031,
    "name": "Sample Oak Street at 1st",
    "runs": 4,
    "boarding": 18,
    "description": "Corner by the mailbox cluster"
   },
   {
    "id": "dc81bd0f-4575-4247-9ca6-eadd146e0ffc",
    "lat": 31.021,
    "lng": -97.018,
    "name": "Sample Oak Street at 4th",
    "runs": 2,
    "boarding": 8,
    "description": "In front of the park gate"
   },
   {
    "id": "8646cb13-4e51-4ff4-9583-39f2c8bf8ca3",
    "lat": 30.967,
    "lng": -97.029,
    "name": "Sample Orchard Way",
    "runs": 4,
    "boarding": 8,
    "description": "Entrance to the apartments"
   },
   {
    "id": "d9e5cda4-f076-4698-86da-ab97581337c8",
    "lat": 30.972,
    "lng": -96.959,
    "name": "Sample Prairie Lane at County Road 12",
    "runs": 4,
    "boarding": 8,
    "description": "By the green cattle gate"
   },
   {
    "id": "3db32909-8eab-48b4-b7dd-8181a4c689a7",
    "lat": 30.981,
    "lng": -96.973,
    "name": "Sample Prairie Lane at Elm",
    "runs": 4,
    "boarding": 8,
    "description": "Bus shelter"
   },
   {
    "id": "e3389168-a3d3-4192-bf52-3ea6722091c0",
    "lat": 31.058,
    "lng": -97.044,
    "name": "Sample Quarry Road at Farm Road 7",
    "runs": 4,
    "boarding": 16,
    "description": "Wide shoulder, north side"
   },
   {
    "id": "483df8bf-d2f2-47fc-a00c-298ba9fef97c",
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
    "id": "43f35044-bc5a-4a4e-9e04-a26190456b99",
    "lat": 30.988,
    "lng": -97.02,
    "name": "Central bus barn"
   },
   {
    "id": "595856b0-478f-4689-ac4d-f50f565a89d2",
    "lat": 31.031,
    "lng": -96.994,
    "name": "North lot"
   }
  ],
  "sample": true,
  "allowed": true,
  "history": [
   {
    "at": "2026-12-18T19:15:41.482142+00:00",
    "by": "Sam Whitfield",
    "id": "fde081d9-174d-44ed-b45d-68519a5748b9",
    "what": "stop",
    "label": "Moved Sample Ridge Court",
    "undone": false,
    "can_undo": true
   },
   {
    "at": "2026-10-10T19:33:41.482142+00:00",
    "by": "Sam Whitfield",
    "id": "640e2d7c-7bf1-47c3-a169-5ede1cad5e22",
    "what": "stop",
    "label": "Added Sample Ridge Court",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-10T19:31:41.482142+00:00",
    "by": "Sam Whitfield",
    "id": "5d46f6c4-3d5f-4312-ad23-48ed39504f52",
    "what": "stop",
    "label": "Added Sample Quarry Road at Farm Road 7",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-10T19:29:41.482142+00:00",
    "by": "Sam Whitfield",
    "id": "33fd92c4-6da7-4782-84f6-807eae0641b0",
    "what": "stop",
    "label": "Added Sample Prairie Lane at Elm",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-10T19:27:41.482142+00:00",
    "by": "Sam Whitfield",
    "id": "a111888d-20c6-48d9-b377-a62634838ae8",
    "what": "stop",
    "label": "Added Sample Prairie Lane at County Road 12",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-10T19:25:41.482142+00:00",
    "by": "Sam Whitfield",
    "id": "104052fe-ab07-4aa4-a163-f4ab4f577112",
    "what": "stop",
    "label": "Added Sample Orchard Way",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-10T19:23:41.482142+00:00",
    "by": "Sam Whitfield",
    "id": "17eed511-ec0c-4e47-9f8c-a64987022e11",
    "what": "stop",
    "label": "Added Sample Oak Street at 4th",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-10T19:21:41.482142+00:00",
    "by": "Sam Whitfield",
    "id": "0077cedd-70bc-4629-9ec5-71aaaa58deb3",
    "what": "stop",
    "label": "Added Sample Oak Street at 1st",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-10T19:19:41.482142+00:00",
    "by": "Sam Whitfield",
    "id": "1d89a503-7d9c-4c7b-97f3-004e77bfe421",
    "what": "stop",
    "label": "Added Sample Depot Street at 9th",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-10T19:17:41.482142+00:00",
    "by": "Sam Whitfield",
    "id": "076136ed-b7bf-43d7-9167-006febcd62ef",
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
  "id": "8eb16590-2fdf-4a16-8634-021807ff9488",
  "name": "Riverbend north, afternoon",
  "route": "Route 1, Riverbend north",
  "seats": 71,
  "stops": [
   {
    "at": "15:35",
    "seq": 1,
    "name": "Sample Creek Road at Mill",
    "stop": "f319c14d-7549-4d87-b14d-408b426ef685",
    "riders": 3,
    "description": "Gravel pull-off on the east side"
   },
   {
    "at": "15:41",
    "seq": 2,
    "name": "Sample Oak Street at 4th",
    "stop": "dc81bd0f-4575-4247-9ca6-eadd146e0ffc",
    "riders": 4,
    "description": "In front of the park gate"
   },
   {
    "at": "15:47",
    "seq": 3,
    "name": "Sample Oak Street at 1st",
    "stop": "fdd337ea-c995-4ce4-8ce1-7013a1f47962",
    "riders": 4,
    "description": "Corner by the mailbox cluster"
   },
   {
    "at": "15:53",
    "seq": 4,
    "name": "Sample Quarry Road at Farm Road 7",
    "stop": "e3389168-a3d3-4192-bf52-3ea6722091c0",
    "riders": 3,
    "description": "Wide shoulder, north side"
   }
  ],
  "active": true,
  "campus": "24ba2ce4-76ac-4188-951c-3fa87f09a175",
  "riders": 14,
  "allowed": true,
  "route_id": "6bb152b7-9cde-4a6f-bb45-252662ab9572",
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
    "id": "43f35044-bc5a-4a4e-9e04-a26190456b99",
    "name": "Central bus barn"
   },
   {
    "id": "595856b0-478f-4689-ac4d-f50f565a89d2",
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
    "id": "ce4b456a-1764-4abb-9dcf-c83bdc2f3675",
    "name": "Devon Marsh",
    "note": null,
    "check": {
     "day": "2026-12-24",
     "name": "Devon Marsh",
     "items": [
      {
       "name": "School bus driver certificate (sample)",
       "type": "SCHOOL-BUS",
       "state": "Valid",
       "expires": "2029-02-26"
      },
      {
       "name": "Medical examiner's certificate (sample)",
       "type": "DOT-MEDICAL",
       "state": "Expiring",
       "expires": "2027-01-05"
      }
     ],
     "ready": true,
     "driver": "ce4b456a-1764-4abb-9dcf-c83bdc2f3675",
     "absence": null,
     "cleared": true,
     "inactive": false,
     "none_required": false
    },
    "depot": "43f35044-bc5a-4a4e-9e04-a26190456b99",
    "route": "Route 2, Lakeview south",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000012",
    "status": "Active",
    "depot_name": "Central bus barn"
   },
   {
    "id": "1ff9c6c0-d77f-4c6f-97d5-276d6f0a09c7",
    "name": "Hana Kowalski",
    "note": null,
    "check": {
     "day": "2026-12-24",
     "name": "Hana Kowalski",
     "items": [
      {
       "name": "School bus driver certificate (sample)",
       "type": "SCHOOL-BUS",
       "state": "Valid",
       "expires": "2029-09-14"
      },
      {
       "name": "Medical examiner's certificate (sample)",
       "type": "DOT-MEDICAL",
       "state": "Valid",
       "expires": "2028-09-14"
      }
     ],
     "ready": true,
     "driver": "1ff9c6c0-d77f-4c6f-97d5-276d6f0a09c7",
     "absence": "Absent",
     "cleared": true,
     "inactive": false,
     "none_required": false
    },
    "depot": "595856b0-478f-4689-ac4d-f50f565a89d2",
    "route": "Route 3, Founders north",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000013",
    "status": "Active",
    "depot_name": "North lot"
   },
   {
    "id": "08e184fd-19da-4b44-9b50-f374754930df",
    "name": "Ruth Castillo",
    "note": null,
    "check": {
     "day": "2026-12-24",
     "name": "Ruth Castillo",
     "items": [
      {
       "name": "School bus driver certificate (sample)",
       "type": "SCHOOL-BUS",
       "state": "Valid",
       "expires": "2028-11-18"
      },
      {
       "name": "Medical examiner's certificate (sample)",
       "type": "DOT-MEDICAL",
       "state": "Valid",
       "expires": "2028-06-06"
      }
     ],
     "ready": true,
     "driver": "08e184fd-19da-4b44-9b50-f374754930df",
     "absence": null,
     "cleared": true,
     "inactive": false,
     "none_required": false
    },
    "depot": "43f35044-bc5a-4a4e-9e04-a26190456b99",
    "route": "Route 1, Riverbend north",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000011",
    "status": "Active",
    "depot_name": "Central bus barn"
   },
   {
    "id": "8bdde576-105d-4cd8-9404-83b5ce200397",
    "name": "Otis Bell",
    "note": "On leave until spring (sample data)",
    "check": {
     "day": "2026-12-24",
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
     "driver": "8bdde576-105d-4cd8-9404-83b5ce200397",
     "absence": null,
     "cleared": false,
     "inactive": true,
     "none_required": false
    },
    "depot": "43f35044-bc5a-4a4e-9e04-a26190456b99",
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
  "day": "2026-12-24",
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
    "id": "43f35044-bc5a-4a4e-9e04-a26190456b99",
    "lat": 30.988,
    "lng": -97.02,
    "name": "Central bus barn",
    "active": true,
    "address": "100 Sample Yard Road (made up)",
    "vehicles": 4
   },
   {
    "id": "595856b0-478f-4689-ac4d-f50f565a89d2",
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
    "id": "639b7023-1029-43f5-b590-78b7644f36a8",
    "day": "2026-12-21",
    "kind": "Pre-trip",
    "items": "Tires and wheels: Left rear tread looks low (sample data)",
    "number": "103",
    "vehicle": "3cdb2a78-129f-430e-be7a-2066d8ea6d6b",
    "critical": false,
    "work_order": "WO-1065",
    "work_order_status": "Open"
   }
  ],
  "sample": true,
  "allowed": true,
  "vehicles": [
   {
    "id": "838f8a0f-5f85-4996-9abb-c75cf4a81b54",
    "kind": "School activity bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "595856b0-478f-4689-ac4d-f50f565a89d2",
    "plate": null,
    "route": null,
    "today": {},
    "number": "A1",
    "status": "In service",
    "capacity": 44,
    "odometer": 104500,
    "depot_name": "North lot",
    "model_year": 2020,
    "odometer_on": "2026-12-23",
    "gallons_this_year": 38.5,
    "three_point_belts": true,
    "year_start_odometer": 94000,
    "wheelchair_positions": 0
   },
   {
    "id": "e74298cd-df27-4963-ab16-58eed65a772a",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "43f35044-bc5a-4a4e-9e04-a26190456b99",
    "plate": null,
    "route": "Route 1, Riverbend north",
    "today": {},
    "number": "101",
    "status": "In service",
    "capacity": 71,
    "odometer": 59500,
    "depot_name": "Central bus barn",
    "model_year": 2021,
    "odometer_on": "2026-12-23",
    "gallons_this_year": 38.5,
    "three_point_belts": true,
    "year_start_odometer": 49000,
    "wheelchair_positions": 0
   },
   {
    "id": "7c84837e-c081-4443-992b-795123ba606c",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "43f35044-bc5a-4a4e-9e04-a26190456b99",
    "plate": null,
    "route": "Route 2, Lakeview south",
    "today": {},
    "number": "102",
    "status": "In service",
    "capacity": 71,
    "odometer": 68500,
    "depot_name": "Central bus barn",
    "model_year": 2019,
    "odometer_on": "2026-12-23",
    "gallons_this_year": 38.5,
    "three_point_belts": true,
    "year_start_odometer": 58000,
    "wheelchair_positions": 0
   },
   {
    "id": "3cdb2a78-129f-430e-be7a-2066d8ea6d6b",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "595856b0-478f-4689-ac4d-f50f565a89d2",
    "plate": null,
    "route": "Route 3, Founders north",
    "today": {},
    "number": "103",
    "status": "In service",
    "capacity": 20,
    "odometer": 77500,
    "depot_name": "North lot",
    "model_year": 2022,
    "odometer_on": "2026-12-23",
    "gallons_this_year": 38.5,
    "three_point_belts": true,
    "year_start_odometer": 67000,
    "wheelchair_positions": 2
   },
   {
    "id": "265cd5b7-1b0e-4042-825e-d8ab7f7d5a6f",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "43f35044-bc5a-4a4e-9e04-a26190456b99",
    "plate": null,
    "route": "Route 4, Riverbend south",
    "today": {},
    "number": "104",
    "status": "In service",
    "capacity": 47,
    "odometer": 86500,
    "depot_name": "Central bus barn",
    "model_year": 2014,
    "odometer_on": "2026-12-23",
    "gallons_this_year": 38.5,
    "three_point_belts": null,
    "year_start_odometer": 76000,
    "wheelchair_positions": 0
   },
   {
    "id": "4fc9a84b-24d6-4b7f-999e-70db3cbaf7ce",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": "In the shop: brakes (sample data)",
    "depot": "43f35044-bc5a-4a4e-9e04-a26190456b99",
    "plate": null,
    "route": null,
    "today": {},
    "number": "105",
    "status": "Out of service",
    "capacity": 71,
    "odometer": 95500,
    "depot_name": "Central bus barn",
    "model_year": 2012,
    "odometer_on": "2026-12-23",
    "gallons_this_year": 38.5,
    "three_point_belts": false,
    "year_start_odometer": 85000,
    "wheelchair_positions": 0
   }
  ],
  "can_fleet": true,
  "checklist": [
   {
    "id": "3408e698-5577-4408-a0ad-3866d0e41d94",
    "kind": "Pre-trip",
    "sort": 10,
    "label": "Brakes and air pressure",
    "active": true,
    "critical": true
   },
   {
    "id": "735dc84d-8de8-4972-a89f-928ef4dcffd1",
    "kind": "Pre-trip",
    "sort": 20,
    "label": "Lights, flashers and stop arm",
    "active": true,
    "critical": true
   },
   {
    "id": "31b94636-46fa-4e8b-81be-f369db58805d",
    "kind": "Pre-trip",
    "sort": 30,
    "label": "Emergency exits open and the alarm sounds",
    "active": true,
    "critical": true
   },
   {
    "id": "473731d3-6a81-4b36-9b34-118a517af6d3",
    "kind": "Pre-trip",
    "sort": 40,
    "label": "Tires and wheels",
    "active": true,
    "critical": false
   },
   {
    "id": "cb243e80-7eca-499a-ad95-6a0363ea87e1",
    "kind": "Pre-trip",
    "sort": 50,
    "label": "Mirrors set and clean",
    "active": true,
    "critical": false
   },
   {
    "id": "feb1a92c-7489-41dd-aa69-1981a6271198",
    "kind": "Pre-trip",
    "sort": 60,
    "label": "First aid kit and fire extinguisher on board",
    "active": true,
    "critical": false
   },
   {
    "id": "c6a64445-4337-48b2-9f87-48bf4a6fd60e",
    "kind": "Post-trip",
    "sort": 10,
    "label": "Walked to the back: no one left on the bus",
    "active": true,
    "critical": true
   },
   {
    "id": "193e8d85-7aa7-42f0-9c71-9262bf25d818",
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
    "id": "012195c0-f026-4317-95fd-82c65541a7d2",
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
    "policy": "0a5d8db2-23c9-4799-b201-5aa101dd2910",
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
    "id": "9632e164-b27e-4669-a21b-0b4bdfcb5e6e",
    "lat": 30.99,
    "lng": -97.03,
    "name": "Cypress Creek Elementary (demo)",
    "set_at": "2026-12-24T19:15:44.87595+00:00",
    "set_by": null,
    "source": "Transportation",
    "landmark": "Front door (made up for the demo)"
   },
   {
    "id": "28c0b46f-da34-47d3-b387-8520dbb9bfae",
    "lat": 30.972,
    "lng": -97.022,
    "name": "Founders High (demo)",
    "set_at": "2026-12-24T19:15:41.482142+00:00",
    "set_by": "Sam Whitfield",
    "source": "Transportation",
    "landmark": "Front door flagpole (made up for the demo)"
   },
   {
    "id": "8736ad98-002d-4b16-aad1-578bda9947c1",
    "lat": 30.948,
    "lng": -97.024,
    "name": "Lakeview Middle (demo)",
    "set_at": "2026-12-24T19:15:41.482142+00:00",
    "set_by": "Sam Whitfield",
    "source": "Transportation",
    "landmark": "Bus loop entrance (made up for the demo)"
   },
   {
    "id": "24ba2ce4-76ac-4188-951c-3fa87f09a175",
    "lat": 30.97,
    "lng": -97.002,
    "name": "Riverbend Elementary (demo)",
    "set_at": "2026-12-24T19:15:41.482142+00:00",
    "set_by": "Sam Whitfield",
    "source": "Transportation",
    "landmark": "Front door flagpole (made up for the demo)"
   }
  ],
  "policies": [
   {
    "id": "0a5d8db2-23c9-4799-b201-5aa101dd2910",
    "mine": true,
    "areas": 1,
    "state": "Confirmed",
    "title": "Hazardous traffic areas (sample data)",
    "kept_at": "Made-up board meeting, item 7 (sample data)",
    "ended_on": null,
    "adopted_on": "2026-06-07",
    "recorded_at": "2026-06-12T19:15:41.482142+00:00",
    "recorded_by": "Sam Whitfield",
    "confirmed_at": "2026-06-17T19:15:41.482142+00:00",
    "confirmed_by": "Lena Okafor"
   }
  ],
  "can_route": true,
  "can_write": true,
  "to_review": 0,
  "can_confirm": false
 },
 "tr_special": {
  "day": "2026-12-24",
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
    "rider": "321c36f8-fabb-4f92-a54c-706fc3360aa1",
    "since": "2026-12-04",
    "sample": true,
    "campus_name": "Riverbend Elementary (demo)"
   }
  ],
  "allowed": true,
  "all_runs": [
   {
    "id": "a73d637d-f636-44ff-aa0c-191e907f1fdc",
    "aide": null,
    "name": "Founders north, afternoon"
   },
   {
    "id": "ba564b3f-7319-4e53-bdcc-7f30c898af5a",
    "aide": null,
    "name": "Founders north, morning"
   },
   {
    "id": "5cfe4177-296c-4b93-90e9-bf1d762fcd9a",
    "aide": null,
    "name": "Lakeview south, afternoon"
   },
   {
    "id": "833e70e2-d119-4b7d-b6fc-21374d9e99e1",
    "aide": null,
    "name": "Lakeview south, morning"
   },
   {
    "id": "8eb16590-2fdf-4a16-8634-021807ff9488",
    "aide": null,
    "name": "Riverbend north, afternoon"
   },
   {
    "id": "59a00eb3-c887-4a35-ba11-49256ca7ce1f",
    "aide": "Mia Torres",
    "name": "Riverbend north, morning"
   },
   {
    "id": "f07ca441-8e2a-4f6e-a953-ecc498d92189",
    "aide": null,
    "name": "Riverbend south, afternoon"
   },
   {
    "id": "65fc4590-fbb8-49a7-a2bd-29bcf05bd5cf",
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
    "id": "a73d637d-f636-44ff-aa0c-191e907f1fdc",
    "bus": "103",
    "name": "Founders north, afternoon"
   },
   {
    "id": "ba564b3f-7319-4e53-bdcc-7f30c898af5a",
    "bus": "103",
    "name": "Founders north, morning"
   },
   {
    "id": "5cfe4177-296c-4b93-90e9-bf1d762fcd9a",
    "bus": "102",
    "name": "Lakeview south, afternoon"
   },
   {
    "id": "833e70e2-d119-4b7d-b6fc-21374d9e99e1",
    "bus": "102",
    "name": "Lakeview south, morning"
   },
   {
    "id": "8eb16590-2fdf-4a16-8634-021807ff9488",
    "bus": "101",
    "name": "Riverbend north, afternoon"
   },
   {
    "id": "59a00eb3-c887-4a35-ba11-49256ca7ce1f",
    "bus": "101",
    "name": "Riverbend north, morning"
   },
   {
    "id": "f07ca441-8e2a-4f6e-a953-ecc498d92189",
    "bus": "104",
    "name": "Riverbend south, afternoon"
   },
   {
    "id": "65fc4590-fbb8-49a7-a2bd-29bcf05bd5cf",
    "bus": "104",
    "name": "Riverbend south, morning"
   }
  ],
  "buses": [
   {
    "id": "e74298cd-df27-4963-ab16-58eed65a772a",
    "number": "101"
   },
   {
    "id": "7c84837e-c081-4443-992b-795123ba606c",
    "number": "102"
   },
   {
    "id": "3cdb2a78-129f-430e-be7a-2066d8ea6d6b",
    "number": "103"
   },
   {
    "id": "265cd5b7-1b0e-4042-825e-d8ab7f7d5a6f",
    "number": "104"
   },
   {
    "id": "4fc9a84b-24d6-4b7f-999e-70db3cbaf7ce",
    "number": "105"
   },
   {
    "id": "838f8a0f-5f85-4996-9abb-c75cf4a81b54",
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
    "at": "2026-12-18T21:40:00+00:00",
    "id": "cecd109e-7081-423b-8281-ab4e3826f0cc",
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
    "at": "2026-12-18T13:10:00+00:00",
    "id": "1d8feeff-381b-4b5d-bbc7-b457a0ad02a9",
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
    "id": "d8c6858e-b4f9-4399-a859-b2e5017e8a8c",
    "bus": "101",
    "day": "2026-12-18",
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
    "days": 35,
    "name": "Route 1, Riverbend north",
    "looks": [
     "8 riders' eligibility is not confirmed yet."
    ],
    "miles": 857.5,
    "route": "6bb152b7-9cde-4a6f-bb45-252662ab9572",
    "active": true,
    "counts": [
     {
      "id": "69beb2e2-0747-4f49-bd92-cf9d4a3a267e",
      "riders": 12,
      "counted_on": "2026-09-01"
     },
     {
      "id": "0a50a7f6-1ba1-4281-99dd-e500a776591f",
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
    "days_counted": 35,
    "on_two_routes": 0,
    "service_state": "Confirmed"
   },
   {
    "adr": 14.5,
    "days": 35,
    "name": "Route 2, Lakeview south",
    "looks": [
     "9 riders' eligibility is not confirmed yet."
    ],
    "miles": 1067.5,
    "route": "b4861b46-a086-49ac-8b51-77fe19a25d6c",
    "active": true,
    "counts": [
     {
      "id": "02175d93-62d1-4644-99ae-0d522a60ad6a",
      "riders": 14,
      "counted_on": "2026-09-01"
     },
     {
      "id": "1bbaaea3-683e-41dc-8023-480d440e8a11",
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
    "days_counted": 35,
    "on_two_routes": 0,
    "service_state": "Confirmed"
   },
   {
    "adr": 19.5,
    "days": 35,
    "name": "Route 3, Founders north",
    "looks": [
     "12 riders' eligibility is not confirmed yet."
    ],
    "miles": 1277.5,
    "route": "81277b38-e861-4ba2-9fd7-68c090bbc49f",
    "active": true,
    "counts": [
     {
      "id": "aa1ae131-6545-4a05-9fdc-7530d1efad29",
      "riders": 19,
      "counted_on": "2026-09-01"
     },
     {
      "id": "81a60111-3066-4eb9-b37d-b554cc73b766",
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
    "days_counted": 35,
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
    "route": "fa277cb7-8294-4ac4-a027-4ea80b1abc6e",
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
   "days": 105,
   "miles": 3202.5,
   "routes": 4,
   "waiting": 4
  },
  "allowed": true,
  "bus_passes": [
   {
    "id": "f7ab192b-2586-4708-a6a6-3951984671fd",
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
   "total": 63000,
   "trips": 32,
   "entries": [
    {
     "id": "f8482850-32ee-4b95-960b-25641d714f5f",
     "group": "Other use",
     "miles": 140,
     "method": "Sample data: odometer readings before and after each driver training run.",
     "entered_by": "Sam Whitfield"
    }
   ],
   "non_school": 0,
   "route_related": 62828,
   "route_description": {
    "Regular": 3202.5
   }
  },
  "allowed": true,
  "per_mile": 0,
  "vehicles": [
   {
    "end": 59500,
    "kind": "School bus",
    "begin": 49000,
    "label": "Bus 101",
    "looks": [
     "Say the bus's type, A to D."
    ],
    "miles": 10500,
    "sample": true,
    "status": "In service",
    "program": "Regular",
    "vehicle": "e74298cd-df27-4963-ab16-58eed65a772a",
    "category": null,
    "program_state": "Confirmed",
    "category_state": "Pause and confirm"
   },
   {
    "end": 68500,
    "kind": "School bus",
    "begin": 58000,
    "label": "Bus 102",
    "looks": [
     "Say the bus's type, A to D."
    ],
    "miles": 10500,
    "sample": true,
    "status": "In service",
    "program": "Regular",
    "vehicle": "7c84837e-c081-4443-992b-795123ba606c",
    "category": null,
    "program_state": "Confirmed",
    "category_state": "Pause and confirm"
   },
   {
    "end": 77500,
    "kind": "School bus",
    "begin": 67000,
    "label": "Bus 103",
    "looks": [
     "Say the bus's type, A to D."
    ],
    "miles": 10500,
    "sample": true,
    "status": "In service",
    "program": "Regular",
    "vehicle": "3cdb2a78-129f-430e-be7a-2066d8ea6d6b",
    "category": null,
    "program_state": "Confirmed",
    "category_state": "Pause and confirm"
   },
   {
    "end": 86500,
    "kind": "School bus",
    "begin": 76000,
    "label": "Bus 104",
    "looks": [
     "Say the bus's type, A to D."
    ],
    "miles": 10500,
    "sample": true,
    "status": "In service",
    "program": "Regular",
    "vehicle": "265cd5b7-1b0e-4042-825e-d8ab7f7d5a6f",
    "category": null,
    "program_state": "Confirmed",
    "category_state": "Pause and confirm"
   },
   {
    "end": 95500,
    "kind": "School bus",
    "begin": 85000,
    "label": "Bus 105",
    "looks": [
     "Say the bus's type, A to D."
    ],
    "miles": 10500,
    "sample": true,
    "status": "Out of service",
    "program": "Regular",
    "vehicle": "4fc9a84b-24d6-4b7f-999e-70db3cbaf7ce",
    "category": null,
    "program_state": "Confirmed",
    "category_state": "Pause and confirm"
   },
   {
    "end": 104500,
    "kind": "School activity bus",
    "begin": 94000,
    "label": "Bus A1",
    "looks": [],
    "miles": 10500,
    "sample": true,
    "status": "In service",
    "program": "Regular",
    "vehicle": "838f8a0f-5f85-4996-9abb-c75cf4a81b54",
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
    "id": "bc7a6ae6-fe6b-44ea-80ba-a18427edbc78",
    "basis": "Sample data: a made-up due date for the demo, not one the State set.",
    "state": "Confirmed",
    "due_on": "2027-01-07",
    "report": "Operations Report",
    "filed_by": null,
    "filed_on": null,
    "filed_note": null,
    "remind_days": 30,
    "confirmed_at": "2026-12-24T19:15:41.593415+00:00",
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
    "classified": 55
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
    "classified": 1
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
    "note": "Route description: US + 3 years. The turn-by-turn description above carries the date it was replaced. For the route itself no such date is recorded, so a person classifies it.",
    "what": "A route and its runs, stops and times",
    "title": "ROUTE DESCRIPTIONS",
    "period": "US + 3 years.",
    "record": "route",
    "series": "SD3500-06",
    "automatic": false,
    "classified": 0
   },
   {
    "note": "Route description: US + 3 years, from the day a newer one replaced it.",
    "what": "A route's turn-by-turn description",
    "title": "ROUTE DESCRIPTIONS",
    "period": "US + 3 years.",
    "record": "directions",
    "series": "SD3500-06",
    "automatic": true,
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
  "road": {
   "close": null,
   "miles": null,
   "why_not": "This home has not been measured on the road map yet.",
   "campus_road": null,
   "can_measure": true,
   "measured_at": null,
   "home_off_feet": null,
   "campus_off_feet": null
  },
  "areas": [
   {
    "id": "012195c0-f026-4317-95fd-82c65541a7d2",
    "kind": "Hazardous traffic conditions",
    "name": "Sample Depot Street crossing",
    "counts": true,
    "policy": "Hazardous traffic areas (sample data)",
    "why_not": null
   }
  ],
  "rider": "34a984c5-f32a-476b-977f-18488372c736",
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
  "campus": "28c0b46f-da34-47d3-b387-8520dbb9bfae",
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
    "ok": null,
    "fix": "Measure this home on the road map.",
    "name": "Road map",
    "text": "This home has not been measured on the road map yet."
   },
   {
    "ok": true,
    "name": "Distance",
    "text": "The record shows 1.30 miles, measured on a map by a person, recorded by Sam Whitfield on December 24, 2026."
   },
   {
    "ok": true,
    "name": "Record and estimate",
    "text": "The record (1.30 miles) and the built-in estimate (1.25) are close."
   },
   {
    "ok": true,
    "name": "Hazardous area",
    "text": "Sample Depot Street crossing, named in \"Hazardous traffic areas (sample data)\", which the board adopted on June 7, 2026. Confirmed against the board's record by Lena Okafor."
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
    "id": "012195c0-f026-4317-95fd-82c65541a7d2",
    "name": "Sample Depot Street crossing"
   },
   "note": "Crossing at Sample Depot Street (sample data)",
   "basis": null,
   "state": "Pause and confirm",
   "detail": null,
   "category": "Hazardous area",
   "distance": 1.3,
   "recorded_at": "2026-12-24T19:15:41.482142+00:00",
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
  "id": "f2242ba9-950b-4bc2-93be-91ec61c1e1ba",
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
    "id": "66c64170-fc9d-42ea-b143-5dca88c25440",
    "name": "Ease the Riverbend north run",
    "note": "Moves its last morning stop to the south run (sample data)",
    "runs": 8,
    "state": "Dry run",
    "created_at": "2026-12-24T19:15:41.531029+00:00",
    "created_by": "Sam Whitfield",
    "planned_on": "2027-01-14",
    "published_runs": 0
   }
  ],
  "can_manage": true,
  "can_publish": true
 },
 "tr_homes": {
  "note": "Homes, addresses and roads stay in this district's own database. Distance runs from the campus landmark to the public road nearest the home, by the shortest way along public roads that a vehicle may drive. A road map can be wrong, so a person records the category and a second person confirms it.",
  "rule": {
   "asks": "The agency asks that distance be measured reasonably accurately and consistently, by the shortest route on publicly maintained roads between a landmark at the campus and one at the residence. A district may set a stricter standard for who rides.",
   "cite": "Handbook, section 6.1",
   "label": "Measuring the two miles",
   "confirm": "Guidance, read through a summary. An estimate is never enough to decide: a person confirms how the distance was measured.",
   "citation": "TEA School Transportation Allotment Handbook, effective beginning with the 2023-2024 school year"
  },
  "riders": 70,
  "allowed": true,
  "campuses": [
   {
    "id": "28c0b46f-da34-47d3-b387-8520dbb9bfae",
    "look": 0,
    "name": "Founders High (demo)",
    "close": 0,
    "homes": 23,
    "yours": 0,
    "riders": 24,
    "differs": 0,
    "landmark": "Front door flagpole (made up for the demo)",
    "measured": 0,
    "problems": 0,
    "two_plus": 0,
    "has_point": true,
    "not_found": 0,
    "to_record": 0,
    "no_address": 0,
    "to_confirm": 0
   },
   {
    "id": "8736ad98-002d-4b16-aad1-578bda9947c1",
    "look": 0,
    "name": "Lakeview Middle (demo)",
    "close": 0,
    "homes": 24,
    "yours": 0,
    "riders": 24,
    "differs": 0,
    "landmark": "Bus loop entrance (made up for the demo)",
    "measured": 24,
    "problems": 2,
    "two_plus": 19,
    "has_point": true,
    "not_found": 0,
    "to_record": 7,
    "no_address": 0,
    "to_confirm": 0
   },
   {
    "id": "24ba2ce4-76ac-4188-951c-3fa87f09a175",
    "look": 0,
    "name": "Riverbend Elementary (demo)",
    "close": 0,
    "homes": 17,
    "yours": 0,
    "riders": 22,
    "differs": 0,
    "landmark": "Front door flagpole (made up for the demo)",
    "measured": 0,
    "problems": 0,
    "two_plus": 0,
    "has_point": true,
    "not_found": 0,
    "to_record": 0,
    "no_address": 0,
    "to_confirm": 0
   }
  ],
  "can_load": true,
  "can_place": true,
  "road_maps": [
   {
    "id": "2fe89ea6-3298-4c28-b6ab-b4076147e427",
    "box": [
     30.88,
     -97.13,
     31.12,
     -96.87
    ],
    "miles": 1294.6,
    "roads": 1637,
    "state": "In use",
    "credit": "These roads do not exist",
    "sample": true,
    "source": "Made up for the demo",
    "made_on": "2026-11-24",
    "used_at": "2026-12-04T19:15:41.674667+00:00",
    "used_by": "Sam Whitfield",
    "ready_at": "2026-12-24T19:15:41.674667+00:00",
    "started_at": "2026-12-24T19:15:41.674667+00:00"
   }
  ],
  "can_confirm": false,
  "can_measure": true,
  "close_miles": 0.1,
  "address_books": [
   {
    "id": "77a212fe-3bec-4f2b-9fd4-1a7e5a3f7567",
    "state": "In use",
    "credit": "These addresses do not exist",
    "sample": true,
    "source": "Made up for the demo",
    "made_on": "2026-11-24",
    "streets": 7,
    "used_at": "2026-12-04T19:15:41.674667+00:00",
    "used_by": "Sam Whitfield",
    "ready_at": "2026-12-24T19:15:41.674667+00:00",
    "addresses": 3822,
    "started_at": "2026-12-24T19:15:41.674667+00:00"
   }
  ]
 },
 "tr_homes_to_look": {
  "campus": "8736ad98-002d-4b16-aad1-578bda9947c1",
  "riders": [
   {
    "why": "The home point is 554 feet from the nearest public road on the map. A person measures this one.",
    "name": "Jay Chen",
    "what": "Distance",
    "grade": "7",
    "miles": 3.47,
    "rider": "56f0c1da-ec13-436e-bd1c-69e0da21ffa7"
   },
   {
    "why": "The home point is 532 feet from the nearest public road on the map. A person measures this one.",
    "name": "Nico Dawson",
    "what": "Distance",
    "grade": "7",
    "miles": 1.41,
    "rider": "43dab6de-ef2d-4309-8672-d9ed601dff21"
   }
  ],
  "allowed": true,
  "campus_name": "Lakeview Middle (demo)"
 },
 "tr_directions_list": {
  "routes": [
   {
    "name": "Route 2, Lakeview south",
    "miles": null,
    "route": "b4861b46-a086-49ac-8b51-77fe19a25d6c",
    "state": "None yet",
    "whole": null,
    "daily_miles": 30.5,
    "description": null
   },
   {
    "name": "Route 3, Founders north",
    "miles": null,
    "route": "81277b38-e861-4ba2-9fd7-68c090bbc49f",
    "state": "None yet",
    "whole": null,
    "daily_miles": 36.5,
    "description": null
   },
   {
    "name": "Route 1, Riverbend north",
    "miles": "44.5",
    "route": "6bb152b7-9cde-4a6f-bb45-252662ab9572",
    "state": "Waits to be checked",
    "whole": true,
    "daily_miles": 24.5,
    "description": "Route 1, Riverbend north, description 1"
   },
   {
    "name": "Route 4, Riverbend south",
    "miles": null,
    "route": "fa277cb7-8294-4ac4-a027-4ea80b1abc6e",
    "state": "None yet",
    "whole": null,
    "daily_miles": null,
    "description": null
   }
  ],
  "allowed": true,
  "has_map": true,
  "can_write": true
 },
 "tr_directions": {
  "note": "Worked out on the district's road map. It knows one-way roads. It does not know every turn that is not allowed, a low bridge, a closed road or today's traffic. A person checks it before a bus drives it.",
  "rule": {
   "asks": "For each route the district keeps a turn-by-turn description, and for each eligible route a roster of eligible riders, the two official counts, the hazardous-area policy, odometer readings for the beginning and end of the year, and the records of bus passes bought.",
   "cite": "Handbook, section 5",
   "label": "Records to keep",
   "confirm": "Guidance, read through quoted excerpts of a stored copy of the handbook. The handbook names the local retention schedule for how long; that was not checked here.",
   "citation": "TEA School Transportation Allotment Handbook, effective beginning with the 2023-2024 school year"
  },
  "depot": "Central bus barn",
  "route": "6bb152b7-9cde-4a6f-bb45-252662ab9572",
  "allowed": true,
  "has_map": true,
  "missing": [],
  "untimed": 0,
  "versions": [
   {
    "id": "ff847596-c30b-4bfd-9471-d729c6683047",
    "name": "Route 1, Riverbend north, description 1",
    "miles": "44.5",
    "state": "Current",
    "version": 1,
    "built_at": "2026-12-14T19:15:41.674667+00:00",
    "replaced_on": null
   }
  ],
  "can_check": true,
  "can_write": true,
  "has_depot": true,
  "route_name": "Route 1, Riverbend north",
  "daily_miles": 24.5,
  "description": {
   "id": "ff847596-c30b-4bfd-9471-d729c6683047",
   "legs": [
    {
     "at": "07:20",
     "to": "Sample Quarry Road at Farm Road 7",
     "run": null,
     "from": "Central bus barn",
     "line": [
      30988000,
      -97018000,
      31000000,
      -97018000,
      31020000,
      -97018000,
      31020000,
      -97022000,
      31020000,
      -97026000,
      31020000,
      -97030000,
      31020000,
      -97034000,
      31020000,
      -97038000,
      31020000,
      -97042000,
      31040000,
      -97042000,
      31058000,
      -97042000
     ],
     "note": "Sample Quarry Road at Farm Road 7 is 625 feet from the nearest public road on the map.",
     "found": true,
     "miles": 6.258,
     "steps": [
      {
       "say": "Go north on Sample 29th Street",
       "miles": 2.211,
       "so_far": "2.2",
       "tenths": "2.2"
      },
      {
       "say": "Turn left on Sample Oak Street",
       "miles": 1.421,
       "so_far": "3.6",
       "tenths": "1.4"
      },
      {
       "say": "Turn right on Sample 23rd Street",
       "miles": 2.626,
       "so_far": "6.3",
       "tenths": "2.6"
      }
     ],
     "minutes": 13.7,
     "to_kind": "stop",
     "direction": null,
     "from_kind": "depot"
    },
    {
     "at": "07:26",
     "to": "Sample Oak Street at 1st",
     "run": "Riverbend north, morning",
     "from": "Sample Quarry Road at Farm Road 7",
     "line": [
      31058000,
      -97042000,
      31060000,
      -97042000,
      31060000,
      -97038000,
      31060000,
      -97034000,
      31060000,
      -97030000,
      31040000,
      -97030000,
      31024000,
      -97030000
     ],
     "note": null,
     "found": true,
     "miles": 3.336,
     "steps": [
      {
       "say": "Go north on Sample 23rd Street",
       "miles": 0.138,
       "so_far": "6.4",
       "tenths": "0.1"
      },
      {
       "say": "Turn right on Sample Quarry Road",
       "miles": 0.711,
       "so_far": "7.1",
       "tenths": "0.7"
      },
      {
       "say": "Turn right on Sample 26th Street",
       "miles": 2.487,
       "so_far": "9.6",
       "tenths": "2.5"
      }
     ],
     "minutes": 7.7,
     "to_kind": "stop",
     "direction": "To school",
     "from_kind": "stop"
    },
    {
     "at": "07:32",
     "to": "Sample Oak Street at 4th",
     "run": "Riverbend north, morning",
     "from": "Sample Oak Street at 1st",
     "line": [
      31024000,
      -97030000,
      31020000,
      -97030000,
      31020000,
      -97026000,
      31020000,
      -97022000,
      31020000,
      -97018000,
      31021000,
      -97018000
     ],
     "note": null,
     "found": true,
     "miles": 1.056,
     "steps": [
      {
       "say": "Go south on Sample 26th Street",
       "miles": 0.276,
       "so_far": "9.9",
       "tenths": "0.3"
      },
      {
       "say": "Turn left on Sample Oak Street",
       "miles": 0.711,
       "so_far": "10.6",
       "tenths": "0.7"
      },
      {
       "say": "Turn left on Sample 29th Street",
       "miles": 0.069,
       "so_far": "10.7",
       "tenths": "under 0.1"
      }
     ],
     "minutes": 1.9,
     "to_kind": "stop",
     "direction": "To school",
     "from_kind": "stop"
    },
    {
     "at": "07:38",
     "to": "Sample Creek Road at Mill",
     "run": "Riverbend north, morning",
     "from": "Sample Oak Street at 4th",
     "line": [
      31021000,
      -97018000,
      31040000,
      -97018000,
      31040000,
      -97014000,
      31040000,
      -97010000,
      31040000,
      -97006000,
      31040000,
      -97002000,
      31040000,
      -96998000,
      31040000,
      -96994000,
      31036000,
      -96994000
     ],
     "note": "Sample Creek Road at Mill is 625 feet from the nearest public road on the map.",
     "found": true,
     "miles": 3.011,
     "steps": [
      {
       "say": "Go north on Sample 29th Street",
       "miles": 1.313,
       "so_far": "12.0",
       "tenths": "1.3"
      },
      {
       "say": "Turn right on Sample Creek Road",
       "miles": 1.421,
       "so_far": "13.4",
       "tenths": "1.4"
      },
      {
       "say": "Turn right on Sample 35th Street",
       "miles": 0.276,
       "so_far": "13.7",
       "tenths": "0.3"
      }
     ],
     "minutes": 6.7,
     "to_kind": "stop",
     "direction": "To school",
     "from_kind": "stop"
    },
    {
     "at": null,
     "to": "Riverbend Elementary (demo)",
     "run": "Riverbend north, morning",
     "from": "Sample Creek Road at Mill",
     "line": [
      31036000,
      -96994000,
      31020000,
      -96994000,
      31020000,
      -96998000,
      31020000,
      -97002000,
      31000000,
      -97002000,
      30980000,
      -97002000,
      30970000,
      -97002000
     ],
     "note": null,
     "found": true,
     "miles": 5.034,
     "steps": [
      {
       "say": "Go south on Sample 35th Street",
       "miles": 1.105,
       "so_far": "14.8",
       "tenths": "1.1"
      },
      {
       "say": "Turn right on Sample Oak Street",
       "miles": 0.474,
       "so_far": "15.2",
       "tenths": "0.5"
      },
      {
       "say": "Turn left on Sample 33rd Street",
       "miles": 3.455,
       "so_far": "18.7",
       "tenths": "3.5"
      }
     ],
     "minutes": 11.7,
     "to_kind": "campus",
     "direction": "To school",
     "from_kind": "stop"
    },
    {
     "at": null,
     "to": "Central bus barn",
     "run": null,
     "from": "Riverbend Elementary (demo)",
     "line": [
      30970000,
      -97002000,
      30980000,
      -97002000,
      30980000,
      -97006000,
      30980000,
      -97010000,
      30980000,
      -97014000,
      30980000,
      -97018000,
      30988000,
      -97018000
     ],
     "note": "Central bus barn is 625 feet from the nearest public road on the map.",
     "found": true,
     "miles": 2.191,
     "steps": [
      {
       "say": "Go north on Sample 33rd Street",
       "miles": 0.691,
       "so_far": "19.4",
       "tenths": "0.7"
      },
      {
       "say": "Turn left on Sample Prairie Lane",
       "miles": 0.948,
       "so_far": "20.3",
       "tenths": "0.9"
      },
      {
       "say": "Turn right on Sample 29th Street",
       "miles": 0.553,
       "so_far": "20.9",
       "tenths": "0.6"
      }
     ],
     "minutes": 4.9,
     "to_kind": "depot",
     "direction": null,
     "from_kind": "campus"
    },
    {
     "at": null,
     "to": "Riverbend Elementary (demo)",
     "run": null,
     "from": "Central bus barn",
     "line": [
      30988000,
      -97018000,
      30980000,
      -97018000,
      30980000,
      -97014000,
      30980000,
      -97010000,
      30980000,
      -97006000,
      30980000,
      -97002000,
      30970000,
      -97002000
     ],
     "note": null,
     "found": true,
     "miles": 2.191,
     "steps": [
      {
       "say": "Go south on Sample 29th Street",
       "miles": 0.553,
       "so_far": "21.4",
       "tenths": "0.6"
      },
      {
       "say": "Turn left on Sample Prairie Lane",
       "miles": 0.948,
       "so_far": "22.4",
       "tenths": "0.9"
      },
      {
       "say": "Turn right on Sample 33rd Street",
       "miles": 0.691,
       "so_far": "23.1",
       "tenths": "0.7"
      }
     ],
     "minutes": 4.9,
     "to_kind": "campus",
     "direction": null,
     "from_kind": "depot"
    },
    {
     "at": "15:35",
     "to": "Sample Creek Road at Mill",
     "run": "Riverbend north, afternoon",
     "from": "Riverbend Elementary (demo)",
     "line": [
      30970000,
      -97002000,
      30980000,
      -97002000,
      31000000,
      -97002000,
      31020000,
      -97002000,
      31020000,
      -96998000,
      31020000,
      -96994000,
      31036000,
      -96994000
     ],
     "note": "Sample Creek Road at Mill is 625 feet from the nearest public road on the map.",
     "found": true,
     "miles": 5.034,
     "steps": [
      {
       "say": "Go north on Sample 33rd Street",
       "miles": 3.455,
       "so_far": "26.5",
       "tenths": "3.5"
      },
      {
       "say": "Turn right on Sample Oak Street",
       "miles": 0.474,
       "so_far": "27.0",
       "tenths": "0.5"
      },
      {
       "say": "Turn left on Sample 35th Street",
       "miles": 1.105,
       "so_far": "28.1",
       "tenths": "1.1"
      }
     ],
     "minutes": 11.7,
     "to_kind": "stop",
     "direction": "From school",
     "from_kind": "campus"
    },
    {
     "at": "15:41",
     "to": "Sample Oak Street at 4th",
     "run": "Riverbend north, afternoon",
     "from": "Sample Creek Road at Mill",
     "line": [
      31036000,
      -96994000,
      31040000,
      -96994000,
      31040000,
      -96998000,
      31020000,
      -96998000,
      31020000,
      -97002000,
      31020000,
      -97006000,
      31020000,
      -97010000,
      31020000,
      -97014000,
      31020000,
      -97018000,
      31021000,
      -97018000
     ],
     "note": null,
     "found": true,
     "miles": 3.149,
     "steps": [
      {
       "say": "Go north on Sample 35th Street",
       "miles": 0.276,
       "so_far": "28.4",
       "tenths": "0.3"
      },
      {
       "say": "Turn left on Sample Creek Road",
       "miles": 0.237,
       "so_far": "28.6",
       "tenths": "0.2"
      },
      {
       "say": "Turn left on Sample 34th Street",
       "miles": 1.382,
       "so_far": "30.0",
       "tenths": "1.4"
      },
      {
       "say": "Turn right on Sample Oak Street",
       "miles": 1.184,
       "so_far": "31.2",
       "tenths": "1.2"
      },
      {
       "say": "Turn right on Sample 29th Street",
       "miles": 0.069,
       "so_far": "31.3",
       "tenths": "under 0.1"
      }
     ],
     "minutes": 6.4,
     "to_kind": "stop",
     "direction": "From school",
     "from_kind": "stop"
    },
    {
     "at": "15:47",
     "to": "Sample Oak Street at 1st",
     "run": "Riverbend north, afternoon",
     "from": "Sample Oak Street at 4th",
     "line": [
      31021000,
      -97018000,
      31040000,
      -97018000,
      31040000,
      -97022000,
      31040000,
      -97026000,
      31040000,
      -97030000,
      31024000,
      -97030000
     ],
     "note": null,
     "found": true,
     "miles": 3.129,
     "steps": [
      {
       "say": "Go north on Sample 29th Street",
       "miles": 1.313,
       "so_far": "32.6",
       "tenths": "1.3"
      },
      {
       "say": "Turn left on Sample Creek Road",
       "miles": 0.711,
       "so_far": "33.3",
       "tenths": "0.7"
      },
      {
       "say": "Turn left on Sample 26th Street",
       "miles": 1.105,
       "so_far": "34.4",
       "tenths": "1.1"
      }
     ],
     "minutes": 7.2,
     "to_kind": "stop",
     "direction": "From school",
     "from_kind": "stop"
    },
    {
     "at": "15:53",
     "to": "Sample Quarry Road at Farm Road 7",
     "run": "Riverbend north, afternoon",
     "from": "Sample Oak Street at 1st",
     "line": [
      31024000,
      -97030000,
      31020000,
      -97030000,
      31020000,
      -97034000,
      31020000,
      -97038000,
      31020000,
      -97042000,
      31040000,
      -97042000,
      31058000,
      -97042000
     ],
     "note": "Sample Quarry Road at Farm Road 7 is 625 feet from the nearest public road on the map.",
     "found": true,
     "miles": 3.613,
     "steps": [
      {
       "say": "Go south on Sample 26th Street",
       "miles": 0.276,
       "so_far": "34.7",
       "tenths": "0.3"
      },
      {
       "say": "Turn right on Sample Oak Street",
       "miles": 0.711,
       "so_far": "35.4",
       "tenths": "0.7"
      },
      {
       "say": "Turn right on Sample 23rd Street",
       "miles": 2.626,
       "so_far": "38.0",
       "tenths": "2.6"
      }
     ],
     "minutes": 8,
     "to_kind": "stop",
     "direction": "From school",
     "from_kind": "stop"
    },
    {
     "at": null,
     "to": "Central bus barn",
     "run": null,
     "from": "Sample Quarry Road at Farm Road 7",
     "line": [
      31058000,
      -97042000,
      31060000,
      -97042000,
      31060000,
      -97038000,
      31040000,
      -97038000,
      31020000,
      -97038000,
      31020000,
      -97034000,
      31020000,
      -97030000,
      31020000,
      -97026000,
      31020000,
      -97022000,
      31020000,
      -97018000,
      31000000,
      -97018000,
      30988000,
      -97018000
     ],
     "note": "Central bus barn is 625 feet from the nearest public road on the map.",
     "found": true,
     "miles": 6.534,
     "steps": [
      {
       "say": "Go north on Sample 23rd Street",
       "miles": 0.138,
       "so_far": "38.1",
       "tenths": "0.1"
      },
      {
       "say": "Turn right on Sample Quarry Road",
       "miles": 0.237,
       "so_far": "38.4",
       "tenths": "0.2"
      },
      {
       "say": "Turn right on Sample 24th Street",
       "miles": 2.764,
       "so_far": "41.1",
       "tenths": "2.8"
      },
      {
       "say": "Turn left on Sample Oak Street",
       "miles": 1.184,
       "so_far": "42.3",
       "tenths": "1.2"
      },
      {
       "say": "Turn right on Sample 29th Street",
       "miles": 2.211,
       "so_far": "44.5",
       "tenths": "2.2"
      }
     ],
     "minutes": 14.5,
     "to_kind": "depot",
     "direction": null,
     "from_kind": "stop"
    }
   ],
   "name": "Route 1, Riverbend north, description 1",
   "fresh": true,
   "miles": "44.5",
   "state": "Current",
   "whole": true,
   "credit": "These roads do not exist",
   "sample": true,
   "source": "Made up for the demo",
   "minutes": 99,
   "version": 1,
   "built_at": "2026-12-14T19:15:41.674667+00:00",
   "built_by": "Sam Whitfield",
   "checked_at": null,
   "checked_by": null,
   "checked_how": null,
   "replaced_on": null
  }
 },
 "tr_find_place": {
  "places": [
   {
    "how": "Corner on the road map",
    "lat": 31.02,
    "lng": -97.03,
    "label": "Sample Oak Street and Sample 26th Street"
   }
  ],
  "allowed": true
 },
 "tr_scenario": {
  "id": "66c64170-fc9d-42ea-b143-5dca88c25440",
  "name": "Ease the Riverbend north run",
  "note": "Moves its last morning stop to the south run (sample data)",
  "open": true,
  "runs": [
   {
    "id": "203140af-d40c-434d-9f56-ac0548f6651b",
    "keep": true,
    "kind": "Same",
    "name": "Founders north, morning",
    "over": true,
    "tier": "596048b0-9f1b-48f1-8826-b49de3a124e8",
    "drive": "Not needed",
    "route": "81277b38-e861-4ba2-9fd7-68c090bbc49f",
    "seats": 20,
    "stops": [
     {
      "at": "06:40",
      "name": "Sample Quarry Road at Farm Road 7",
      "stop": "e3389168-a3d3-4192-bf52-3ea6722091c0",
      "riders": 5
     },
     {
      "at": "06:46",
      "name": "Sample Ridge Court",
      "stop": "483df8bf-d2f2-47fc-a00c-298ba9fef97c",
      "riders": 6
     },
     {
      "at": "06:52",
      "name": "Sample Creek Road at Mill",
      "stop": "f319c14d-7549-4d87-b14d-408b426ef685",
      "riders": 5
     },
     {
      "at": "06:58",
      "name": "Sample Oak Street at 1st",
      "stop": "fdd337ea-c995-4ce4-8ce1-7013a1f47962",
      "riders": 5
     }
    ],
    "campus": "28c0b46f-da34-47d3-b387-8520dbb9bfae",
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
    "id": "2addcf6b-e58f-48b7-a06d-7bbd00e43e80",
    "keep": true,
    "kind": "Same",
    "name": "Founders north, afternoon",
    "over": true,
    "tier": "596048b0-9f1b-48f1-8826-b49de3a124e8",
    "drive": "Not needed",
    "route": "81277b38-e861-4ba2-9fd7-68c090bbc49f",
    "seats": 20,
    "stops": [
     {
      "at": "14:50",
      "name": "Sample Oak Street at 1st",
      "stop": "fdd337ea-c995-4ce4-8ce1-7013a1f47962",
      "riders": 5
     },
     {
      "at": "14:56",
      "name": "Sample Creek Road at Mill",
      "stop": "f319c14d-7549-4d87-b14d-408b426ef685",
      "riders": 5
     },
     {
      "at": "15:02",
      "name": "Sample Ridge Court",
      "stop": "483df8bf-d2f2-47fc-a00c-298ba9fef97c",
      "riders": 6
     },
     {
      "at": "15:08",
      "name": "Sample Quarry Road at Farm Road 7",
      "stop": "e3389168-a3d3-4192-bf52-3ea6722091c0",
      "riders": 5
     }
    ],
    "campus": "28c0b46f-da34-47d3-b387-8520dbb9bfae",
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
    "id": "0ce7e87f-22cb-42ac-95a5-f12e19930ea3",
    "keep": true,
    "kind": "Same",
    "name": "Lakeview south, morning",
    "over": false,
    "tier": "0a58a1d0-2f49-4635-b58f-d01f1c2d5da3",
    "drive": "Not needed",
    "route": "b4861b46-a086-49ac-8b51-77fe19a25d6c",
    "seats": 71,
    "stops": [
     {
      "at": "08:05",
      "name": "Sample Prairie Lane at County Road 12",
      "stop": "d9e5cda4-f076-4698-86da-ab97581337c8",
      "riders": 4
     },
     {
      "at": "08:11",
      "name": "Sample Prairie Lane at Elm",
      "stop": "3db32909-8eab-48b4-b7dd-8181a4c689a7",
      "riders": 4
     },
     {
      "at": "08:17",
      "name": "Sample Depot Street at 9th",
      "stop": "d2b244f8-35ab-43e5-935e-d9ee24699427",
      "riders": 4
     },
     {
      "at": "08:23",
      "name": "Sample Orchard Way",
      "stop": "8646cb13-4e51-4ff4-9583-39f2c8bf8ca3",
      "riders": 4
     }
    ],
    "campus": "8736ad98-002d-4b16-aad1-578bda9947c1",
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
    "id": "d5eccea8-30c7-42da-a234-e30ee25d8a5b",
    "keep": true,
    "kind": "Same",
    "name": "Lakeview south, afternoon",
    "over": false,
    "tier": "0a58a1d0-2f49-4635-b58f-d01f1c2d5da3",
    "drive": "Not needed",
    "route": "b4861b46-a086-49ac-8b51-77fe19a25d6c",
    "seats": 71,
    "stops": [
     {
      "at": "16:20",
      "name": "Sample Orchard Way",
      "stop": "8646cb13-4e51-4ff4-9583-39f2c8bf8ca3",
      "riders": 4
     },
     {
      "at": "16:26",
      "name": "Sample Depot Street at 9th",
      "stop": "d2b244f8-35ab-43e5-935e-d9ee24699427",
      "riders": 4
     },
     {
      "at": "16:32",
      "name": "Sample Prairie Lane at Elm",
      "stop": "3db32909-8eab-48b4-b7dd-8181a4c689a7",
      "riders": 4
     },
     {
      "at": "16:38",
      "name": "Sample Prairie Lane at County Road 12",
      "stop": "d9e5cda4-f076-4698-86da-ab97581337c8",
      "riders": 4
     }
    ],
    "campus": "8736ad98-002d-4b16-aad1-578bda9947c1",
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
    "id": "bd4b6052-9344-43ca-be3e-307df9a89c87",
    "keep": true,
    "kind": "Changed",
    "name": "Riverbend north, morning",
    "over": false,
    "tier": "0569f50d-4d2a-427e-b18a-41b399f93b41",
    "drive": "Works",
    "route": "6bb152b7-9cde-4a6f-bb45-252662ab9572",
    "seats": 71,
    "stops": [
     {
      "at": "07:20",
      "name": "Sample Quarry Road at Farm Road 7",
      "stop": "e3389168-a3d3-4192-bf52-3ea6722091c0",
      "riders": 3
     },
     {
      "at": "07:26",
      "name": "Sample Oak Street at 1st",
      "stop": "fdd337ea-c995-4ce4-8ce1-7013a1f47962",
      "riders": 4
     },
     {
      "at": "07:32",
      "name": "Sample Oak Street at 4th",
      "stop": "dc81bd0f-4575-4247-9ca6-eadd146e0ffc",
      "riders": 4
     }
    ],
    "campus": "24ba2ce4-76ac-4188-951c-3fa87f09a175",
    "riders": 11,
    "changed": true,
    "dry_run": {
     "note": "On time at every stop (sample data)",
     "result": "Works",
     "driven_on": "2026-12-23",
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
    "id": "ceff74f8-4ff7-44d2-bc25-73a1f4eca6e1",
    "keep": true,
    "kind": "Changed",
    "name": "Riverbend south, morning",
    "over": false,
    "tier": "0569f50d-4d2a-427e-b18a-41b399f93b41",
    "drive": "Not driven",
    "route": "fa277cb7-8294-4ac4-a027-4ea80b1abc6e",
    "seats": 47,
    "stops": [
     {
      "at": "07:25",
      "name": "Sample Prairie Lane at County Road 12",
      "stop": "d9e5cda4-f076-4698-86da-ab97581337c8",
      "riders": 0
     },
     {
      "at": "07:31",
      "name": "Sample Prairie Lane at Elm",
      "stop": "3db32909-8eab-48b4-b7dd-8181a4c689a7",
      "riders": 0
     },
     {
      "at": "07:37",
      "name": "Sample Orchard Way",
      "stop": "8646cb13-4e51-4ff4-9583-39f2c8bf8ca3",
      "riders": 0
     },
     {
      "at": "07:43",
      "name": "Sample Creek Road at Mill",
      "stop": "f319c14d-7549-4d87-b14d-408b426ef685",
      "riders": 3
     }
    ],
    "campus": "24ba2ce4-76ac-4188-951c-3fa87f09a175",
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
    "id": "904e269c-f4ba-440e-a8e2-cf4f2ec55aa2",
    "keep": true,
    "kind": "Same",
    "name": "Riverbend north, afternoon",
    "over": false,
    "tier": "0569f50d-4d2a-427e-b18a-41b399f93b41",
    "drive": "Not needed",
    "route": "6bb152b7-9cde-4a6f-bb45-252662ab9572",
    "seats": 71,
    "stops": [
     {
      "at": "15:35",
      "name": "Sample Creek Road at Mill",
      "stop": "f319c14d-7549-4d87-b14d-408b426ef685",
      "riders": 3
     },
     {
      "at": "15:41",
      "name": "Sample Oak Street at 4th",
      "stop": "dc81bd0f-4575-4247-9ca6-eadd146e0ffc",
      "riders": 4
     },
     {
      "at": "15:47",
      "name": "Sample Oak Street at 1st",
      "stop": "fdd337ea-c995-4ce4-8ce1-7013a1f47962",
      "riders": 4
     },
     {
      "at": "15:53",
      "name": "Sample Quarry Road at Farm Road 7",
      "stop": "e3389168-a3d3-4192-bf52-3ea6722091c0",
      "riders": 3
     }
    ],
    "campus": "24ba2ce4-76ac-4188-951c-3fa87f09a175",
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
    "id": "9e83dc59-911e-49c6-83f1-90aefcc5321a",
    "keep": true,
    "kind": "Same",
    "name": "Riverbend south, afternoon",
    "over": false,
    "tier": "0569f50d-4d2a-427e-b18a-41b399f93b41",
    "drive": "Not needed",
    "route": "fa277cb7-8294-4ac4-a027-4ea80b1abc6e",
    "seats": 47,
    "stops": [
     {
      "at": "15:35",
      "name": "Sample Orchard Way",
      "stop": "8646cb13-4e51-4ff4-9583-39f2c8bf8ca3",
      "riders": 0
     },
     {
      "at": "15:41",
      "name": "Sample Prairie Lane at Elm",
      "stop": "3db32909-8eab-48b4-b7dd-8181a4c689a7",
      "riders": 0
     },
     {
      "at": "15:47",
      "name": "Sample Prairie Lane at County Road 12",
      "stop": "d9e5cda4-f076-4698-86da-ab97581337c8",
      "riders": 0
     }
    ],
    "campus": "24ba2ce4-76ac-4188-951c-3fa87f09a175",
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
    "id": "f319c14d-7549-4d87-b14d-408b426ef685",
    "name": "Sample Creek Road at Mill",
    "placed": true
   },
   {
    "id": "d2b244f8-35ab-43e5-935e-d9ee24699427",
    "name": "Sample Depot Street at 9th",
    "placed": true
   },
   {
    "id": "fdd337ea-c995-4ce4-8ce1-7013a1f47962",
    "name": "Sample Oak Street at 1st",
    "placed": true
   },
   {
    "id": "dc81bd0f-4575-4247-9ca6-eadd146e0ffc",
    "name": "Sample Oak Street at 4th",
    "placed": true
   },
   {
    "id": "8646cb13-4e51-4ff4-9583-39f2c8bf8ca3",
    "name": "Sample Orchard Way",
    "placed": true
   },
   {
    "id": "d9e5cda4-f076-4698-86da-ab97581337c8",
    "name": "Sample Prairie Lane at County Road 12",
    "placed": true
   },
   {
    "id": "3db32909-8eab-48b4-b7dd-8181a4c689a7",
    "name": "Sample Prairie Lane at Elm",
    "placed": true
   },
   {
    "id": "e3389168-a3d3-4192-bf52-3ea6722091c0",
    "name": "Sample Quarry Road at Farm Road 7",
    "placed": true
   },
   {
    "id": "483df8bf-d2f2-47fc-a00c-298ba9fef97c",
    "name": "Sample Ridge Court",
    "placed": true
   }
  ],
  "tiers": [
   {
    "id": "596048b0-9f1b-48f1-8826-b49de3a124e8",
    "name": "Tier 1, high school",
    "campuses": [
     "28c0b46f-da34-47d3-b387-8520dbb9bfae"
    ]
   },
   {
    "id": "0569f50d-4d2a-427e-b18a-41b399f93b41",
    "name": "Tier 2, elementary",
    "campuses": [
     "24ba2ce4-76ac-4188-951c-3fa87f09a175"
    ]
   },
   {
    "id": "0a58a1d0-2f49-4635-b58f-d01f1c2d5da3",
    "name": "Tier 3, middle school",
    "campuses": [
     "8736ad98-002d-4b16-aad1-578bda9947c1"
    ]
   }
  ],
  "routes": [
   {
    "id": "b4861b46-a086-49ac-8b51-77fe19a25d6c",
    "name": "Route 2, Lakeview south",
    "label": "Route 2, Lakeview south, bus 102, 71 seats"
   },
   {
    "id": "81277b38-e861-4ba2-9fd7-68c090bbc49f",
    "name": "Route 3, Founders north",
    "label": "Route 3, Founders north, bus 103, 20 seats"
   },
   {
    "id": "6bb152b7-9cde-4a6f-bb45-252662ab9572",
    "name": "Route 1, Riverbend north",
    "label": "Route 1, Riverbend north, bus 101, 71 seats"
   },
   {
    "id": "fa277cb7-8294-4ac4-a027-4ea80b1abc6e",
    "name": "Route 4, Riverbend south",
    "label": "Route 4, Riverbend south, bus 104, 47 seats"
   }
  ],
  "allowed": true,
  "drivers": [
   {
    "id": "ce4b456a-1764-4abb-9dcf-c83bdc2f3675",
    "name": "Devon Marsh"
   },
   {
    "id": "1ff9c6c0-d77f-4c6f-97d5-276d6f0a09c7",
    "name": "Hana Kowalski"
   },
   {
    "id": "08e184fd-19da-4b44-9b50-f374754930df",
    "name": "Ruth Castillo"
   }
  ],
  "notices": [],
  "campuses": [
   {
    "id": "9632e164-b27e-4669-a21b-0b4bdfcb5e6e",
    "name": "Cypress Creek Elementary (demo)"
   },
   {
    "id": "28c0b46f-da34-47d3-b387-8520dbb9bfae",
    "name": "Founders High (demo)"
   },
   {
    "id": "8736ad98-002d-4b16-aad1-578bda9947c1",
    "name": "Lakeview Middle (demo)"
   },
   {
    "id": "24ba2ce4-76ac-4188-951c-3fa87f09a175",
    "name": "Riverbend Elementary (demo)"
   }
  ],
  "copied_at": "2026-12-20T19:15:41.531029+00:00",
  "publishes": [],
  "can_manage": true,
  "created_by": "Sam Whitfield",
  "planned_on": "2027-01-14",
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
  "id": "66c64170-fc9d-42ea-b143-5dca88c25440",
  "name": "Ease the Riverbend north run",
  "state": "Dry run",
  "stages": [
   {
    "runs": 2,
    "campus": "28c0b46f-da34-47d3-b387-8520dbb9bfae",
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
    "campus": "8736ad98-002d-4b16-aad1-578bda9947c1",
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
    "campus": "24ba2ce4-76ac-4188-951c-3fa87f09a175",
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
   "campus": "24ba2ce4-76ac-4188-951c-3fa87f09a175",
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
  "at": "2026-12-18T13:20:00+00:00",
  "day": "2026-12-18",
  "runs": [
   {
    "bus": "103",
    "run": "ba564b3f-7319-4e53-bdcc-7f30c898af5a",
    "last": "06:58:00",
    "late": null,
    "name": "Founders north, morning",
    "first": "06:40:00",
    "route": "Route 3, Founders north",
    "state": "Done",
    "campus": "Founders High (demo)",
    "direction": "To school",
    "last_seen": "2026-12-18T12:58:00+00:00",
    "minutes_late": null
   },
   {
    "bus": "101",
    "run": "59a00eb3-c887-4a35-ba11-49256ca7ce1f",
    "last": "07:38:00",
    "late": null,
    "name": "Riverbend north, morning",
    "first": "07:20:00",
    "route": "Route 1, Riverbend north",
    "state": "On time",
    "campus": "Riverbend Elementary (demo)",
    "direction": "To school",
    "last_seen": "2026-12-18T13:20:00+00:00",
    "minutes_late": 0
   },
   {
    "bus": "104",
    "run": "65fc4590-fbb8-49a7-a2bd-29bcf05bd5cf",
    "last": "07:37:00",
    "late": null,
    "name": "Riverbend south, morning",
    "first": "07:25:00",
    "route": "Route 4, Riverbend south",
    "state": "On time",
    "campus": "Riverbend Elementary (demo)",
    "direction": "To school",
    "last_seen": "2026-12-18T13:20:00+00:00",
    "minutes_late": 0
   },
   {
    "bus": "102",
    "run": "833e70e2-d119-4b7d-b6fc-21374d9e99e1",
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
    "run": "a73d637d-f636-44ff-aa0c-191e907f1fdc",
    "last": "15:08:00",
    "late": null,
    "name": "Founders north, afternoon",
    "first": "14:50:00",
    "route": "Route 3, Founders north",
    "state": "Not started",
    "campus": "Founders High (demo)",
    "direction": "From school",
    "last_seen": "2026-12-18T12:58:00+00:00",
    "minutes_late": null
   },
   {
    "bus": "101",
    "run": "8eb16590-2fdf-4a16-8634-021807ff9488",
    "last": "15:53:00",
    "late": null,
    "name": "Riverbend north, afternoon",
    "first": "15:35:00",
    "route": "Route 1, Riverbend north",
    "state": "Not started",
    "campus": "Riverbend Elementary (demo)",
    "direction": "From school",
    "last_seen": "2026-12-18T13:20:00+00:00",
    "minutes_late": null
   },
   {
    "bus": "104",
    "run": "f07ca441-8e2a-4f6e-a953-ecc498d92189",
    "last": "15:47:00",
    "late": null,
    "name": "Riverbend south, afternoon",
    "first": "15:35:00",
    "route": "Route 4, Riverbend south",
    "state": "Not started",
    "campus": "Riverbend Elementary (demo)",
    "direction": "From school",
    "last_seen": "2026-12-18T13:20:00+00:00",
    "minutes_late": null
   },
   {
    "bus": "102",
    "run": "5cfe4177-296c-4b93-90e9-bf1d762fcd9a",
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
    "at": "2026-12-18T13:20:00+00:00",
    "bus": "101",
    "lat": 31.058,
    "lng": -97.044,
    "vehicle": "e74298cd-df27-4963-ab16-58eed65a772a",
    "speed_mph": null
   },
   {
    "at": "2026-12-18T13:20:00+00:00",
    "bus": "104",
    "lat": 30.977333,
    "lng": -96.979333,
    "vehicle": "265cd5b7-1b0e-4042-825e-d8ab7f7d5a6f",
    "speed_mph": null
   }
  ],
  "units": [
   {
    "bus": "101",
    "unit": null,
    "vehicle": "e74298cd-df27-4963-ab16-58eed65a772a"
   },
   {
    "bus": "102",
    "unit": null,
    "vehicle": "7c84837e-c081-4443-992b-795123ba606c"
   },
   {
    "bus": "103",
    "unit": null,
    "vehicle": "3cdb2a78-129f-430e-be7a-2066d8ea6d6b"
   },
   {
    "bus": "104",
    "unit": null,
    "vehicle": "265cd5b7-1b0e-4042-825e-d8ab7f7d5a6f"
   },
   {
    "bus": "105",
    "unit": null,
    "vehicle": "4fc9a84b-24d6-4b7f-999e-70db3cbaf7ce"
   },
   {
    "bus": "A1",
    "unit": null,
    "vehicle": "838f8a0f-5f85-4996-9abb-c75cf4a81b54"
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
  "day": "2026-12-18",
  "run": "ba564b3f-7319-4e53-bdcc-7f30c898af5a",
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
