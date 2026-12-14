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
    "id": "0005016e-b04d-47ee-8bc1-a9aec5fa9aef",
    "name": "Mateo Singh",
    "grade": "6",
    "campus": "8c4c35b2-02a7-4d8d-9c15-99110b895177",
    "review": "Student Records moved this rider to another campus. The old runs ended. Assign a run for the new campus.",
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "7a590582-c91d-4f3e-b652-a075e3d4ece8",
    "name": "Abel Meyer",
    "grade": "3",
    "campus": "c9001587-8fae-4b3b-890b-facb46c5ec7b",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "ca85ceee-245b-474c-98a1-c38dfa8643da",
     "assignment": "e440f21e-39f0-4e44-8591-3fd24d76323f"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T04:18:56.572207+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "07f7bcb5-7c63-4815-8cfe-3afdd7b114e7",
     "assignment": "87f578a1-307c-4560-b4dd-5353e5b561c7"
    }
   },
   {
    "id": "15aeaa89-7d3e-436d-bd23-1674f8df8781",
    "name": "Amara Santos",
    "grade": "K",
    "campus": "c9001587-8fae-4b3b-890b-facb46c5ec7b",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "9ca73884-fb68-4ec7-a89f-478a888a70c6",
    "name": "Ana Patel",
    "grade": "12",
    "campus": "989d726e-b67e-483f-b22d-83318b9aa21a",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "8001771c-ecb0-4dc5-929e-caf2583e0ee4",
     "assignment": "0c7f828b-f852-4480-ad80-83a959f9a5c8"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "be136f44-225d-45d5-935f-304382b31ad5",
     "assignment": "4a2db497-e63b-4a64-9c3a-70e757ee7f2c"
    }
   },
   {
    "id": "af438d9c-e9e1-43d4-a69d-6f318348b153",
    "name": "Ava Morales",
    "grade": "12",
    "campus": "989d726e-b67e-483f-b22d-83318b9aa21a",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "8001771c-ecb0-4dc5-929e-caf2583e0ee4",
     "assignment": "4ff24673-3a95-477c-8f45-6a5c1259bece"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-14T04:18:56.572207+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "be136f44-225d-45d5-935f-304382b31ad5",
     "assignment": "e32dcd02-083a-4271-8762-263cf69c292f"
    }
   },
   {
    "id": "56e952ea-66a0-48bf-a0de-888ef010911e",
    "name": "Ben Lopez",
    "grade": "10",
    "campus": "989d726e-b67e-483f-b22d-83318b9aa21a",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "8001771c-ecb0-4dc5-929e-caf2583e0ee4",
     "assignment": "aa99feaa-4b70-4836-9ac9-b15b6778556b"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-14T04:18:56.572207+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "be136f44-225d-45d5-935f-304382b31ad5",
     "assignment": "2af56b8b-74b6-4350-b607-79b142635275"
    }
   },
   {
    "id": "bb2d5567-cb65-4c15-9740-cc79fc0c898d",
    "name": "Caleb Reyes",
    "grade": "10",
    "campus": "989d726e-b67e-483f-b22d-83318b9aa21a",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "8001771c-ecb0-4dc5-929e-caf2583e0ee4",
     "assignment": "dc9a41c3-c36c-4225-a7ae-466ca4cf35ab"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "be136f44-225d-45d5-935f-304382b31ad5",
     "assignment": "15fee810-446b-418e-bea2-5ed94096f2ce"
    }
   },
   {
    "id": "7d6de244-72b8-4a03-a673-3696b84a0748",
    "name": "Clara Nguyen",
    "grade": "10",
    "campus": "989d726e-b67e-483f-b22d-83318b9aa21a",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "8001771c-ecb0-4dc5-929e-caf2583e0ee4",
     "assignment": "6776a146-076f-4f08-8e41-9d597cf42f48"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "be136f44-225d-45d5-935f-304382b31ad5",
     "assignment": "7c634a26-19e8-47b5-8f43-4871a8d126ef"
    }
   },
   {
    "id": "542033c1-44e6-49a0-98b8-c493d593d3b0",
    "name": "Cole Brooks",
    "grade": "K",
    "campus": "c9001587-8fae-4b3b-890b-facb46c5ec7b",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "ca85ceee-245b-474c-98a1-c38dfa8643da",
     "assignment": "8d23debc-3206-433a-be6b-ae9da16394df"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "07f7bcb5-7c63-4815-8cfe-3afdd7b114e7",
     "assignment": "70083584-12b9-486c-ba8e-00f7e0d4c533"
    }
   },
   {
    "id": "eb6f4955-cf7a-46f0-a12b-455e76b5fc91",
    "name": "Daisy Ibarra",
    "grade": "7",
    "campus": "8c4c35b2-02a7-4d8d-9c15-99110b895177",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "8f7bda50-1f1b-4a88-85e6-2244f1041ec7",
     "assignment": "fdfc5e1e-02c9-44b0-9a03-5355c3f6b404"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T04:18:56.572207+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "ac295306-72c3-47aa-961b-aa95b67bfc4d",
     "assignment": "e0b0ee81-70b4-4a27-9418-23a8ca3088e1"
    }
   },
   {
    "id": "8cd2184a-c3e7-4f13-9d0d-eb87d1d730e1",
    "name": "Dean Kim",
    "grade": "3",
    "campus": "c9001587-8fae-4b3b-890b-facb46c5ec7b",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "ca85ceee-245b-474c-98a1-c38dfa8643da",
     "assignment": "d45dceb0-6767-47e1-8d91-dd777dee8773"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "07f7bcb5-7c63-4815-8cfe-3afdd7b114e7",
     "assignment": "3ae67931-d664-464c-ad91-f9df200e4345"
    }
   },
   {
    "id": "0db3efb5-d5fb-434a-ac62-16fc45a29a44",
    "name": "Elena Harper",
    "grade": "12",
    "campus": "989d726e-b67e-483f-b22d-83318b9aa21a",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "8001771c-ecb0-4dc5-929e-caf2583e0ee4",
     "assignment": "f68811f1-50c0-4313-b4f1-ee63d80ce40a"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-14T04:18:56.572207+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "be136f44-225d-45d5-935f-304382b31ad5",
     "assignment": "534d9609-fdcc-4525-b37c-4308cc29ae6a"
    }
   },
   {
    "id": "bb93b184-af29-4e4e-9394-4ad3743b4675",
    "name": "Elena Tran",
    "grade": "10",
    "campus": "989d726e-b67e-483f-b22d-83318b9aa21a",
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-19T04:18:56.572207+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "bc542539-8003-4b10-a710-756ae070ee5b",
    "name": "Eli Rivera",
    "grade": "K",
    "campus": "c9001587-8fae-4b3b-890b-facb46c5ec7b",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "04b9b82f-931d-48ad-86d6-0c8ac1a5ecb6",
    "name": "Esme Harper",
    "grade": "K",
    "campus": "c9001587-8fae-4b3b-890b-facb46c5ec7b",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "ca85ceee-245b-474c-98a1-c38dfa8643da",
     "assignment": "09b4c2b5-154b-449b-8294-7b8d40098040"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T04:18:56.572207+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "07f7bcb5-7c63-4815-8cfe-3afdd7b114e7",
     "assignment": "a653e44c-5866-41a5-9115-2903b1e1d11d"
    }
   },
   {
    "id": "703f9c0c-7ba3-4d7e-a0b6-cda5f3ce2a86",
    "name": "Ezra Flores",
    "grade": "6",
    "campus": "8c4c35b2-02a7-4d8d-9c15-99110b895177",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "8f7bda50-1f1b-4a88-85e6-2244f1041ec7",
     "assignment": "951ff6ea-6ef1-4a2b-9bf0-b9fe8c43ac47"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-14T04:18:56.572207+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "ac295306-72c3-47aa-961b-aa95b67bfc4d",
     "assignment": "761cfa6c-b4e0-4de4-a1b6-1a13affccfd7"
    }
   },
   {
    "id": "7f6934cb-1b86-4594-be36-1c5ee9138ff6",
    "name": "Finn Brooks",
    "grade": "12",
    "campus": "989d726e-b67e-483f-b22d-83318b9aa21a",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "8001771c-ecb0-4dc5-929e-caf2583e0ee4",
     "assignment": "eb690ede-d534-42e2-ba03-939a691fea47"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "be136f44-225d-45d5-935f-304382b31ad5",
     "assignment": "9f66f520-11e6-4154-9d85-12350c3cdb62"
    }
   },
   {
    "id": "e11d5825-668f-4e32-92be-90c32e1f06e8",
    "name": "Grant Reyes",
    "grade": "7",
    "campus": "8c4c35b2-02a7-4d8d-9c15-99110b895177",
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-19T04:18:56.572207+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "8b2a6228-0c01-42d5-a600-e4efea46637c",
    "name": "Hazel Greene",
    "grade": "6",
    "campus": "8c4c35b2-02a7-4d8d-9c15-99110b895177",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "8f7bda50-1f1b-4a88-85e6-2244f1041ec7",
     "assignment": "dbc8fbe3-5297-4fad-9c60-abba744dd19c"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "ac295306-72c3-47aa-961b-aa95b67bfc4d",
     "assignment": "b72c3855-9418-45fb-bd7d-055601a30c53"
    }
   },
   {
    "id": "e0038a82-0d30-4e0d-85ca-89afd391cf0b",
    "name": "Hugo Wright",
    "grade": "3",
    "campus": "c9001587-8fae-4b3b-890b-facb46c5ec7b",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "0f185400-4b45-4df2-9763-3b1f2d16c2a7",
    "name": "Idris Singh",
    "grade": "7",
    "campus": "8c4c35b2-02a7-4d8d-9c15-99110b895177",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "b9473b6a-7900-445c-b6c6-413fabda5485",
    "name": "Iris Alvarez",
    "grade": "6",
    "campus": "8c4c35b2-02a7-4d8d-9c15-99110b895177",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "8f7bda50-1f1b-4a88-85e6-2244f1041ec7",
     "assignment": "201efda3-eca4-47b7-970a-6c50cf1dfffd"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "ac295306-72c3-47aa-961b-aa95b67bfc4d",
     "assignment": "998e550e-ca78-458d-a9a0-90c4fd19f574"
    }
   },
   {
    "id": "226ee1ca-b979-4727-9c37-0182d2682385",
    "name": "Ivy Mensah",
    "grade": "12",
    "campus": "989d726e-b67e-483f-b22d-83318b9aa21a",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "8001771c-ecb0-4dc5-929e-caf2583e0ee4",
     "assignment": "b7302495-afb1-4a2d-8794-37b76bac6958"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T04:18:56.572207+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "be136f44-225d-45d5-935f-304382b31ad5",
     "assignment": "e5bb4666-29dd-4ccd-a554-eaf8fd5b4b83"
    }
   },
   {
    "id": "4548fb24-9650-454e-b5af-88dd41637340",
    "name": "Jay Chen",
    "grade": "7",
    "campus": "8c4c35b2-02a7-4d8d-9c15-99110b895177",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "8f7bda50-1f1b-4a88-85e6-2244f1041ec7",
     "assignment": "8fa20db2-e0fa-4b39-9509-fe1292b5ea41"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "ac295306-72c3-47aa-961b-aa95b67bfc4d",
     "assignment": "4835380c-6b63-437e-a197-1f53d817bca9"
    }
   },
   {
    "id": "e766e6f1-feef-4608-9f0c-9307f5964f90",
    "name": "Jonah Lindqvist",
    "grade": "6",
    "campus": "8c4c35b2-02a7-4d8d-9c15-99110b895177",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "8f7bda50-1f1b-4a88-85e6-2244f1041ec7",
     "assignment": "1438b5a0-fecd-4a24-a487-cd7c34e916d8"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "ac295306-72c3-47aa-961b-aa95b67bfc4d",
     "assignment": "83384d2f-6dd9-4232-958f-ab99c03e7943"
    }
   },
   {
    "id": "7a4d7112-53ad-4e71-ab13-0a50863d7893",
    "name": "Jude Meyer",
    "grade": "10",
    "campus": "989d726e-b67e-483f-b22d-83318b9aa21a",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "8001771c-ecb0-4dc5-929e-caf2583e0ee4",
     "assignment": "a330a9e5-4072-448d-852e-5976caa23540"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "be136f44-225d-45d5-935f-304382b31ad5",
     "assignment": "a4c5637d-40a6-4c20-babe-7b606a0d693b"
    }
   },
   {
    "id": "fb9d492e-db5c-4899-98ec-07125e334b1a",
    "name": "June Okoye",
    "grade": "K",
    "campus": "c9001587-8fae-4b3b-890b-facb46c5ec7b",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "ca85ceee-245b-474c-98a1-c38dfa8643da",
     "assignment": "f7673209-8ce8-4de1-b326-fb8e5ff165c3"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "07f7bcb5-7c63-4815-8cfe-3afdd7b114e7",
     "assignment": "d44d38a6-e388-4bf6-8a4b-f3e7bab7ebac"
    }
   },
   {
    "id": "864f5dc8-a785-4c18-b6cf-eeb6c3fc4a07",
    "name": "Kira Nguyen",
    "grade": "3",
    "campus": "c9001587-8fae-4b3b-890b-facb46c5ec7b",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "ca85ceee-245b-474c-98a1-c38dfa8643da",
     "assignment": "9ca84101-873d-4f4b-9966-7f27f78cb28a"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-14T04:18:56.572207+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "07f7bcb5-7c63-4815-8cfe-3afdd7b114e7",
     "assignment": "e0786065-b630-459c-9518-e7ba50fd28aa"
    }
   },
   {
    "id": "cc1a0510-88f1-4106-95f9-dca157cbf685",
    "name": "Kofi Novak",
    "grade": "7",
    "campus": "8c4c35b2-02a7-4d8d-9c15-99110b895177",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "8f7bda50-1f1b-4a88-85e6-2244f1041ec7",
     "assignment": "3953887d-f9d7-4242-9f0a-9d1b30ae58fb"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T04:18:56.572207+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "ac295306-72c3-47aa-961b-aa95b67bfc4d",
     "assignment": "d94a2bec-7d91-4c26-b174-7cee93e52516"
    }
   },
   {
    "id": "5dd232d1-6a9e-4926-b4d3-a4395c6872d3",
    "name": "Lena Ibarra",
    "grade": "3",
    "campus": "c9001587-8fae-4b3b-890b-facb46c5ec7b",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "ca85ceee-245b-474c-98a1-c38dfa8643da",
     "assignment": "f1b4322b-c099-4f62-b8f7-7ccdea50dd3d"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-14T04:18:56.572207+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "07f7bcb5-7c63-4815-8cfe-3afdd7b114e7",
     "assignment": "8f0c384c-1e6f-40fc-af20-4ba317b0ff92"
    }
   },
   {
    "id": "070b5159-69b7-403e-a4f2-c3be7c112c74",
    "name": "Leo Hughes",
    "grade": "6",
    "campus": "8c4c35b2-02a7-4d8d-9c15-99110b895177",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "8f7bda50-1f1b-4a88-85e6-2244f1041ec7",
     "assignment": "64bcf460-745e-49eb-a87e-6d4aaaf1d7f8"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-14T04:18:56.572207+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "ac295306-72c3-47aa-961b-aa95b67bfc4d",
     "assignment": "3b9476f9-eaa9-46fa-a8ea-e0dbd9b891bc"
    }
   },
   {
    "id": "87bf3ef2-9321-465d-872a-e49ad39f83fd",
    "name": "Liam Wright",
    "grade": "12",
    "campus": "989d726e-b67e-483f-b22d-83318b9aa21a",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Founders High (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "b83694ab-adae-43c7-99a6-7083e6f23496",
    "name": "Lucy Schmidt",
    "grade": "10",
    "campus": "989d726e-b67e-483f-b22d-83318b9aa21a",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "8001771c-ecb0-4dc5-929e-caf2583e0ee4",
     "assignment": "683627d2-c2b3-462c-ab8e-a9328b110882"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "be136f44-225d-45d5-935f-304382b31ad5",
     "assignment": "31c8d105-e94e-436c-a108-99a32a51fec3"
    }
   },
   {
    "id": "919f960d-4358-4396-9c4a-28c1cbfa787e",
    "name": "Luke Walsh",
    "grade": "12",
    "campus": "989d726e-b67e-483f-b22d-83318b9aa21a",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Founders High (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "e1dee88e-dc43-44a9-b465-69c556e96b20",
    "name": "Maya Santos",
    "grade": "12",
    "campus": "989d726e-b67e-483f-b22d-83318b9aa21a",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "8001771c-ecb0-4dc5-929e-caf2583e0ee4",
     "assignment": "a29b4de2-c896-4247-bb89-75206c2853a0"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T04:18:56.572207+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "be136f44-225d-45d5-935f-304382b31ad5",
     "assignment": "116ffbcf-230a-40c4-887e-5cf80891b5b7"
    }
   },
   {
    "id": "e0fcc05d-189c-4f28-ba46-9952e6bed392",
    "name": "Mia Rivera",
    "grade": "3",
    "campus": "c9001587-8fae-4b3b-890b-facb46c5ec7b",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "da3ee6c4-6d49-4e0d-9dcd-4457abed2f68",
    "name": "Miles Haddad",
    "grade": "6",
    "campus": "8c4c35b2-02a7-4d8d-9c15-99110b895177",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "8f7bda50-1f1b-4a88-85e6-2244f1041ec7",
     "assignment": "adfb7b36-ce3e-4287-9472-1d720cfc05bb"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "ac295306-72c3-47aa-961b-aa95b67bfc4d",
     "assignment": "c1cbaf23-46bd-442e-8d42-4a02dfd89cd7"
    }
   },
   {
    "id": "917aeba8-7a4f-4247-a0a4-ca15467e7b01",
    "name": "Miles Kim",
    "grade": "10",
    "campus": "989d726e-b67e-483f-b22d-83318b9aa21a",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "8001771c-ecb0-4dc5-929e-caf2583e0ee4",
     "assignment": "5c4d5e0b-1f4b-454a-8a6b-119b9d91db34"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "be136f44-225d-45d5-935f-304382b31ad5",
     "assignment": "46086813-baf0-4397-8cfa-3b077c935c1e"
    }
   },
   {
    "id": "2da2ec3b-259a-4a20-b017-c59d827755d4",
    "name": "Mina Khan",
    "grade": "7",
    "campus": "8c4c35b2-02a7-4d8d-9c15-99110b895177",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "8f7bda50-1f1b-4a88-85e6-2244f1041ec7",
     "assignment": "8d55c515-884a-4dfe-b4e5-34a23020c2f9"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "ac295306-72c3-47aa-961b-aa95b67bfc4d",
     "assignment": "1faffa1d-5010-4588-8be4-8e51241d063d"
    }
   },
   {
    "id": "bcc38ff3-c800-4188-af25-0422000e3b91",
    "name": "Mina Mensah",
    "grade": "3",
    "campus": "c9001587-8fae-4b3b-890b-facb46c5ec7b",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "ca85ceee-245b-474c-98a1-c38dfa8643da",
     "assignment": "540f0fdc-e7d3-42b9-803e-ad1e3c180bdd"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "07f7bcb5-7c63-4815-8cfe-3afdd7b114e7",
     "assignment": "150dc924-b22b-4717-9b62-b999cb263dcd"
    }
   },
   {
    "id": "8d734570-96b3-41aa-8b12-b6057eef2fcf",
    "name": "Naomi Ortega",
    "grade": "K",
    "campus": "c9001587-8fae-4b3b-890b-facb46c5ec7b",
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-19T04:18:56.572207+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "118a1270-e098-4a64-9421-7b9abe750bd9",
    "name": "Nico Dawson",
    "grade": "7",
    "campus": "8c4c35b2-02a7-4d8d-9c15-99110b895177",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "8f7bda50-1f1b-4a88-85e6-2244f1041ec7",
     "assignment": "d50eccea-040e-4b6e-80f2-6b9532d1bf22"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T04:18:56.572207+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "ac295306-72c3-47aa-961b-aa95b67bfc4d",
     "assignment": "abdeb275-62d3-4e3f-9ae2-8b0aba6dbd5d"
    }
   },
   {
    "id": "266050a9-56a6-4aba-8b6f-cf8c04056fb9",
    "name": "Nina Castillo",
    "grade": "10",
    "campus": "989d726e-b67e-483f-b22d-83318b9aa21a",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "8001771c-ecb0-4dc5-929e-caf2583e0ee4",
     "assignment": "8a588d06-a096-4ce2-baba-1c31242da545"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-14T04:18:56.572207+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "be136f44-225d-45d5-935f-304382b31ad5",
     "assignment": "120ad820-1d9c-4e24-b24e-efaaee7bc30a"
    }
   },
   {
    "id": "0d772333-e8e0-458e-be16-fb3de854debe",
    "name": "Noah Bennett",
    "grade": "12",
    "campus": "989d726e-b67e-483f-b22d-83318b9aa21a",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "8001771c-ecb0-4dc5-929e-caf2583e0ee4",
     "assignment": "4854640a-2a32-4f0f-9154-d09ae1afe6b8"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "be136f44-225d-45d5-935f-304382b31ad5",
     "assignment": "afcd7167-265f-4ee8-98b8-5788b9138339"
    }
   },
   {
    "id": "4a386072-dfac-415f-a98d-f229bd9ee631",
    "name": "Nora Okafor",
    "grade": "6",
    "campus": "8c4c35b2-02a7-4d8d-9c15-99110b895177",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "8f7bda50-1f1b-4a88-85e6-2244f1041ec7",
     "assignment": "ef35516f-66fc-4764-b087-2e8ecbffd16a"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "ac295306-72c3-47aa-961b-aa95b67bfc4d",
     "assignment": "e53aeaee-56d5-41a6-9550-a12ca154852a"
    }
   },
   {
    "id": "223e5ab0-a216-4171-9514-4cfcc391086e",
    "name": "Omar Novak",
    "grade": "10",
    "campus": "989d726e-b67e-483f-b22d-83318b9aa21a",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "8001771c-ecb0-4dc5-929e-caf2583e0ee4",
     "assignment": "3cfab347-a9c6-4105-956c-cc3ed3fca37d"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-24T04:18:56.572207+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "be136f44-225d-45d5-935f-304382b31ad5",
     "assignment": "9e180434-55bc-4e98-8ee1-e11f02731715"
    }
   },
   {
    "id": "7c21cd27-0645-4d49-9cdf-24addb2c559d",
    "name": "Opal Morales",
    "grade": "3",
    "campus": "c9001587-8fae-4b3b-890b-facb46c5ec7b",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "ca85ceee-245b-474c-98a1-c38dfa8643da",
     "assignment": "91ecf9e6-203c-4f11-95fb-7eb0c03fbff5"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "07f7bcb5-7c63-4815-8cfe-3afdd7b114e7",
     "assignment": "6945d6ef-1677-4516-9247-b119409b072c"
    }
   },
   {
    "id": "cbf9b7d0-1275-46fa-ad66-44909c8788a1",
    "name": "Owen Pham",
    "grade": "12",
    "campus": "989d726e-b67e-483f-b22d-83318b9aa21a",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "8001771c-ecb0-4dc5-929e-caf2583e0ee4",
     "assignment": "3ae9b621-b81e-44bb-af1f-07fb11818b9b"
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
     "recorded_at": "2026-12-14T04:18:56.572207+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-14T04:18:56.572207+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "be136f44-225d-45d5-935f-304382b31ad5",
     "assignment": "df20b72e-b910-479a-a9c9-3ad84fdc6d9f"
    }
   }
  ],
  "sample": true,
  "allowed": true,
  "campuses": [
   {
    "id": "989d726e-b67e-483f-b22d-83318b9aa21a",
    "name": "Founders High (demo)"
   },
   {
    "id": "8c4c35b2-02a7-4d8d-9c15-99110b895177",
    "name": "Lakeview Middle (demo)"
   },
   {
    "id": "c9001587-8fae-4b3b-890b-facb46c5ec7b",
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
    "id": "546754ce-61a3-462d-b853-b720c4cc3b7a",
    "lat": 31.036,
    "lng": -96.996,
    "name": "Sample Creek Road at Mill",
    "runs": 4,
    "active": true,
    "description": "Gravel pull-off on the east side"
   },
   {
    "id": "acb8f0c1-ae03-4854-a68c-32b32097d605",
    "lat": 30.959,
    "lng": -97.012,
    "name": "Sample Depot Street at 9th",
    "runs": 2,
    "active": true,
    "description": "Across from the feed store"
   },
   {
    "id": "7fd40b66-2a2e-4ddb-a7d1-bd17d5dfdd72",
    "lat": 31.024,
    "lng": -97.031,
    "name": "Sample Oak Street at 1st",
    "runs": 4,
    "active": true,
    "description": "Corner by the mailbox cluster"
   },
   {
    "id": "51b9cff8-f398-4ad5-aaed-13016ef50f14",
    "lat": 31.021,
    "lng": -97.018,
    "name": "Sample Oak Street at 4th",
    "runs": 2,
    "active": true,
    "description": "In front of the park gate"
   },
   {
    "id": "dbbcad57-a69d-4869-853c-9f6eb5c447ff",
    "lat": 30.967,
    "lng": -97.029,
    "name": "Sample Orchard Way",
    "runs": 4,
    "active": true,
    "description": "Entrance to the apartments"
   },
   {
    "id": "4aeb0e62-39ef-4356-8c50-fddde07b55ea",
    "lat": 30.972,
    "lng": -96.959,
    "name": "Sample Prairie Lane at County Road 12",
    "runs": 4,
    "active": true,
    "description": "By the green cattle gate"
   },
   {
    "id": "e0f623ed-14b4-4a3c-8358-54b453a26129",
    "lat": 30.981,
    "lng": -96.973,
    "name": "Sample Prairie Lane at Elm",
    "runs": 4,
    "active": true,
    "description": "Bus shelter"
   },
   {
    "id": "d0dd6ba4-e63e-4946-aa33-6572c6a4cdec",
    "lat": 31.058,
    "lng": -97.044,
    "name": "Sample Quarry Road at Farm Road 7",
    "runs": 4,
    "active": true,
    "description": "Wide shoulder, north side"
   },
   {
    "id": "467130e7-dfc2-4e94-9500-0ab580f73fa9",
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
    "id": "f5d12a5d-7d85-44e2-a11e-401d1662ce75",
    "name": "Tier 1, high school",
    "note": null,
    "campuses": [
     "989d726e-b67e-483f-b22d-83318b9aa21a"
    ],
    "bells_from": "Entered by Transportation. Campus bell schedules are not in the system yet.",
    "campus_names": [
     "Founders High (demo)"
    ],
    "morning_bell": "07:25",
    "afternoon_bell": "14:35"
   },
   {
    "id": "578636f8-bd82-4a05-9ede-84bae1752425",
    "name": "Tier 2, elementary",
    "note": null,
    "campuses": [
     "c9001587-8fae-4b3b-890b-facb46c5ec7b"
    ],
    "bells_from": "Entered by Transportation. Campus bell schedules are not in the system yet.",
    "campus_names": [
     "Riverbend Elementary (demo)"
    ],
    "morning_bell": "08:05",
    "afternoon_bell": "15:20"
   },
   {
    "id": "67bb1246-4951-45de-a44c-c5d5b9cdc146",
    "name": "Tier 3, middle school",
    "note": null,
    "campuses": [
     "8c4c35b2-02a7-4d8d-9c15-99110b895177"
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
    "id": "54e30fd3-c140-4a93-85a5-d22998394961",
    "name": "Central bus barn"
   },
   {
    "id": "f137fed6-42b0-442b-8804-e8ea7d0fa04d",
    "name": "North lot"
   }
  ],
  "routes": [
   {
    "id": "142db9ab-9975-42d8-aade-fad7faf4bd89",
    "name": "Route 2, Lakeview south",
    "runs": [
     {
      "id": "8f7bda50-1f1b-4a88-85e6-2244f1041ec7",
      "name": "Lakeview south, morning",
      "over": false,
      "tier": "67bb1246-4951-45de-a44c-c5d5b9cdc146",
      "seats": 71,
      "stops": [
       {
        "at": "08:05",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "4aeb0e62-39ef-4356-8c50-fddde07b55ea"
       },
       {
        "at": "08:11",
        "name": "Sample Prairie Lane at Elm",
        "stop": "e0f623ed-14b4-4a3c-8358-54b453a26129"
       },
       {
        "at": "08:17",
        "name": "Sample Depot Street at 9th",
        "stop": "acb8f0c1-ae03-4854-a68c-32b32097d605"
       },
       {
        "at": "08:23",
        "name": "Sample Orchard Way",
        "stop": "dbbcad57-a69d-4869-853c-9f6eb5c447ff"
       }
      ],
      "active": true,
      "campus": "8c4c35b2-02a7-4d8d-9c15-99110b895177",
      "riders": 16,
      "direction": "To school",
      "tier_name": "Tier 3, middle school",
      "campus_name": "Lakeview Middle (demo)"
     },
     {
      "id": "ac295306-72c3-47aa-961b-aa95b67bfc4d",
      "name": "Lakeview south, afternoon",
      "over": false,
      "tier": "67bb1246-4951-45de-a44c-c5d5b9cdc146",
      "seats": 71,
      "stops": [
       {
        "at": "16:20",
        "name": "Sample Orchard Way",
        "stop": "dbbcad57-a69d-4869-853c-9f6eb5c447ff"
       },
       {
        "at": "16:26",
        "name": "Sample Depot Street at 9th",
        "stop": "acb8f0c1-ae03-4854-a68c-32b32097d605"
       },
       {
        "at": "16:32",
        "name": "Sample Prairie Lane at Elm",
        "stop": "e0f623ed-14b4-4a3c-8358-54b453a26129"
       },
       {
        "at": "16:38",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "4aeb0e62-39ef-4356-8c50-fddde07b55ea"
       }
      ],
      "active": true,
      "campus": "8c4c35b2-02a7-4d8d-9c15-99110b895177",
      "riders": 16,
      "direction": "From school",
      "tier_name": "Tier 3, middle school",
      "campus_name": "Lakeview Middle (demo)"
     }
    ],
    "depot": "54e30fd3-c140-4a93-85a5-d22998394961",
    "seats": 71,
    "active": true,
    "driver": "b949ad00-000b-47a0-ab53-12c97dd83c1e",
    "vehicle": "98e79128-5863-4b8c-be90-66dcf2df4202",
    "depot_name": "Central bus barn",
    "driver_name": "Devon Marsh",
    "vehicle_number": "102"
   },
   {
    "id": "9764d446-6af0-40ef-b2ab-0fa0ea2d9153",
    "name": "Route 3, Founders north",
    "runs": [
     {
      "id": "8001771c-ecb0-4dc5-929e-caf2583e0ee4",
      "name": "Founders north, morning",
      "over": true,
      "tier": "f5d12a5d-7d85-44e2-a11e-401d1662ce75",
      "seats": 20,
      "stops": [
       {
        "at": "06:40",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "d0dd6ba4-e63e-4946-aa33-6572c6a4cdec"
       },
       {
        "at": "06:46",
        "name": "Sample Ridge Court",
        "stop": "467130e7-dfc2-4e94-9500-0ab580f73fa9"
       },
       {
        "at": "06:52",
        "name": "Sample Creek Road at Mill",
        "stop": "546754ce-61a3-462d-b853-b720c4cc3b7a"
       },
       {
        "at": "06:58",
        "name": "Sample Oak Street at 1st",
        "stop": "7fd40b66-2a2e-4ddb-a7d1-bd17d5dfdd72"
       }
      ],
      "active": true,
      "campus": "989d726e-b67e-483f-b22d-83318b9aa21a",
      "riders": 21,
      "direction": "To school",
      "tier_name": "Tier 1, high school",
      "campus_name": "Founders High (demo)"
     },
     {
      "id": "be136f44-225d-45d5-935f-304382b31ad5",
      "name": "Founders north, afternoon",
      "over": true,
      "tier": "f5d12a5d-7d85-44e2-a11e-401d1662ce75",
      "seats": 20,
      "stops": [
       {
        "at": "14:50",
        "name": "Sample Oak Street at 1st",
        "stop": "7fd40b66-2a2e-4ddb-a7d1-bd17d5dfdd72"
       },
       {
        "at": "14:56",
        "name": "Sample Creek Road at Mill",
        "stop": "546754ce-61a3-462d-b853-b720c4cc3b7a"
       },
       {
        "at": "15:02",
        "name": "Sample Ridge Court",
        "stop": "467130e7-dfc2-4e94-9500-0ab580f73fa9"
       },
       {
        "at": "15:08",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "d0dd6ba4-e63e-4946-aa33-6572c6a4cdec"
       }
      ],
      "active": true,
      "campus": "989d726e-b67e-483f-b22d-83318b9aa21a",
      "riders": 21,
      "direction": "From school",
      "tier_name": "Tier 1, high school",
      "campus_name": "Founders High (demo)"
     }
    ],
    "depot": "f137fed6-42b0-442b-8804-e8ea7d0fa04d",
    "seats": 20,
    "active": true,
    "driver": "8cb3551e-f234-45e4-a125-f2edaabdf9e4",
    "vehicle": "46724348-f66c-4993-b3e3-a4ad3d958dc5",
    "depot_name": "North lot",
    "driver_name": "Hana Kowalski",
    "vehicle_number": "103"
   },
   {
    "id": "e9dec2f8-7bfb-4d9c-9aa1-8048849193ff",
    "name": "Route 1, Riverbend north",
    "runs": [
     {
      "id": "ca85ceee-245b-474c-98a1-c38dfa8643da",
      "name": "Riverbend north, morning",
      "over": false,
      "tier": "578636f8-bd82-4a05-9ede-84bae1752425",
      "seats": 71,
      "stops": [
       {
        "at": "07:20",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "d0dd6ba4-e63e-4946-aa33-6572c6a4cdec"
       },
       {
        "at": "07:26",
        "name": "Sample Oak Street at 1st",
        "stop": "7fd40b66-2a2e-4ddb-a7d1-bd17d5dfdd72"
       },
       {
        "at": "07:32",
        "name": "Sample Oak Street at 4th",
        "stop": "51b9cff8-f398-4ad5-aaed-13016ef50f14"
       },
       {
        "at": "07:38",
        "name": "Sample Creek Road at Mill",
        "stop": "546754ce-61a3-462d-b853-b720c4cc3b7a"
       }
      ],
      "active": true,
      "campus": "c9001587-8fae-4b3b-890b-facb46c5ec7b",
      "riders": 14,
      "direction": "To school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     },
     {
      "id": "07f7bcb5-7c63-4815-8cfe-3afdd7b114e7",
      "name": "Riverbend north, afternoon",
      "over": false,
      "tier": "578636f8-bd82-4a05-9ede-84bae1752425",
      "seats": 71,
      "stops": [
       {
        "at": "15:35",
        "name": "Sample Creek Road at Mill",
        "stop": "546754ce-61a3-462d-b853-b720c4cc3b7a"
       },
       {
        "at": "15:41",
        "name": "Sample Oak Street at 4th",
        "stop": "51b9cff8-f398-4ad5-aaed-13016ef50f14"
       },
       {
        "at": "15:47",
        "name": "Sample Oak Street at 1st",
        "stop": "7fd40b66-2a2e-4ddb-a7d1-bd17d5dfdd72"
       },
       {
        "at": "15:53",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "d0dd6ba4-e63e-4946-aa33-6572c6a4cdec"
       }
      ],
      "active": true,
      "campus": "c9001587-8fae-4b3b-890b-facb46c5ec7b",
      "riders": 14,
      "direction": "From school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     }
    ],
    "depot": "54e30fd3-c140-4a93-85a5-d22998394961",
    "seats": 71,
    "active": true,
    "driver": "663fdae4-a79a-433d-ae41-ddc2db88c3d9",
    "vehicle": "d26a0f00-f0b1-4843-88ba-9872dcffe8ea",
    "depot_name": "Central bus barn",
    "driver_name": "Ruth Castillo",
    "vehicle_number": "101"
   },
   {
    "id": "99c182b7-d517-4115-9c94-e29ac0e646e5",
    "name": "Route 4, Riverbend south",
    "runs": [
     {
      "id": "d57197e9-5815-4ad3-8b02-6961b374b85d",
      "name": "Riverbend south, morning",
      "over": false,
      "tier": "578636f8-bd82-4a05-9ede-84bae1752425",
      "seats": 47,
      "stops": [
       {
        "at": "07:25",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "4aeb0e62-39ef-4356-8c50-fddde07b55ea"
       },
       {
        "at": "07:31",
        "name": "Sample Prairie Lane at Elm",
        "stop": "e0f623ed-14b4-4a3c-8358-54b453a26129"
       },
       {
        "at": "07:37",
        "name": "Sample Orchard Way",
        "stop": "dbbcad57-a69d-4869-853c-9f6eb5c447ff"
       }
      ],
      "active": true,
      "campus": "c9001587-8fae-4b3b-890b-facb46c5ec7b",
      "riders": 0,
      "direction": "To school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     },
     {
      "id": "2ec15280-7de9-4669-a89d-cf34dc168f2f",
      "name": "Riverbend south, afternoon",
      "over": false,
      "tier": "578636f8-bd82-4a05-9ede-84bae1752425",
      "seats": 47,
      "stops": [
       {
        "at": "15:35",
        "name": "Sample Orchard Way",
        "stop": "dbbcad57-a69d-4869-853c-9f6eb5c447ff"
       },
       {
        "at": "15:41",
        "name": "Sample Prairie Lane at Elm",
        "stop": "e0f623ed-14b4-4a3c-8358-54b453a26129"
       },
       {
        "at": "15:47",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "4aeb0e62-39ef-4356-8c50-fddde07b55ea"
       }
      ],
      "active": true,
      "campus": "c9001587-8fae-4b3b-890b-facb46c5ec7b",
      "riders": 0,
      "direction": "From school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     }
    ],
    "depot": "54e30fd3-c140-4a93-85a5-d22998394961",
    "seats": 47,
    "active": true,
    "driver": null,
    "vehicle": "81a1bf21-e1a5-4880-a10a-d7e083541d0e",
    "depot_name": "Central bus barn",
    "driver_name": null,
    "vehicle_number": "104"
   }
  ],
  "sample": true,
  "allowed": true,
  "drivers": [
   {
    "id": "b949ad00-000b-47a0-ab53-12c97dd83c1e",
    "name": "Devon Marsh"
   },
   {
    "id": "8cb3551e-f234-45e4-a125-f2edaabdf9e4",
    "name": "Hana Kowalski"
   },
   {
    "id": "663fdae4-a79a-433d-ae41-ddc2db88c3d9",
    "name": "Ruth Castillo"
   }
  ],
  "campuses": [
   {
    "id": "989d726e-b67e-483f-b22d-83318b9aa21a",
    "name": "Founders High (demo)"
   },
   {
    "id": "8c4c35b2-02a7-4d8d-9c15-99110b895177",
    "name": "Lakeview Middle (demo)"
   },
   {
    "id": "c9001587-8fae-4b3b-890b-facb46c5ec7b",
    "name": "Riverbend Elementary (demo)"
   }
  ],
  "vehicles": [
   {
    "id": "e0b3e39e-ed26-49aa-bad6-84fe4de63fd4",
    "label": "A1, School activity bus, 44 seats"
   },
   {
    "id": "d26a0f00-f0b1-4843-88ba-9872dcffe8ea",
    "label": "101, School bus, 71 seats"
   },
   {
    "id": "98e79128-5863-4b8c-be90-66dcf2df4202",
    "label": "102, School bus, 71 seats"
   },
   {
    "id": "46724348-f66c-4993-b3e3-a4ad3d958dc5",
    "label": "103, School bus, 20 seats"
   },
   {
    "id": "81a1bf21-e1a5-4880-a10a-d7e083541d0e",
    "label": "104, School bus, 47 seats"
   },
   {
    "id": "88def118-4215-487e-abb9-25f7ba7b7af6",
    "label": "105, School bus, 71 seats"
   }
  ],
  "can_route": true
 },
 "tr_map": {
  "runs": [
   {
    "id": "8f7bda50-1f1b-4a88-85e6-2244f1041ec7",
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
    "id": "ac295306-72c3-47aa-961b-aa95b67bfc4d",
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
    "id": "8001771c-ecb0-4dc5-929e-caf2583e0ee4",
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
    "id": "be136f44-225d-45d5-935f-304382b31ad5",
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
    "id": "ca85ceee-245b-474c-98a1-c38dfa8643da",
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
    "id": "07f7bcb5-7c63-4815-8cfe-3afdd7b114e7",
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
    "id": "d57197e9-5815-4ad3-8b02-6961b374b85d",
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
    "id": "2ec15280-7de9-4669-a89d-cf34dc168f2f",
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
    "id": "546754ce-61a3-462d-b853-b720c4cc3b7a",
    "lat": 31.036,
    "lng": -96.996,
    "name": "Sample Creek Road at Mill",
    "runs": 4,
    "boarding": 16,
    "description": "Gravel pull-off on the east side"
   },
   {
    "id": "acb8f0c1-ae03-4854-a68c-32b32097d605",
    "lat": 30.959,
    "lng": -97.012,
    "name": "Sample Depot Street at 9th",
    "runs": 2,
    "boarding": 8,
    "description": "Across from the feed store"
   },
   {
    "id": "7fd40b66-2a2e-4ddb-a7d1-bd17d5dfdd72",
    "lat": 31.024,
    "lng": -97.031,
    "name": "Sample Oak Street at 1st",
    "runs": 4,
    "boarding": 18,
    "description": "Corner by the mailbox cluster"
   },
   {
    "id": "51b9cff8-f398-4ad5-aaed-13016ef50f14",
    "lat": 31.021,
    "lng": -97.018,
    "name": "Sample Oak Street at 4th",
    "runs": 2,
    "boarding": 8,
    "description": "In front of the park gate"
   },
   {
    "id": "dbbcad57-a69d-4869-853c-9f6eb5c447ff",
    "lat": 30.967,
    "lng": -97.029,
    "name": "Sample Orchard Way",
    "runs": 4,
    "boarding": 8,
    "description": "Entrance to the apartments"
   },
   {
    "id": "4aeb0e62-39ef-4356-8c50-fddde07b55ea",
    "lat": 30.972,
    "lng": -96.959,
    "name": "Sample Prairie Lane at County Road 12",
    "runs": 4,
    "boarding": 8,
    "description": "By the green cattle gate"
   },
   {
    "id": "e0f623ed-14b4-4a3c-8358-54b453a26129",
    "lat": 30.981,
    "lng": -96.973,
    "name": "Sample Prairie Lane at Elm",
    "runs": 4,
    "boarding": 8,
    "description": "Bus shelter"
   },
   {
    "id": "d0dd6ba4-e63e-4946-aa33-6572c6a4cdec",
    "lat": 31.058,
    "lng": -97.044,
    "name": "Sample Quarry Road at Farm Road 7",
    "runs": 4,
    "boarding": 16,
    "description": "Wide shoulder, north side"
   },
   {
    "id": "467130e7-dfc2-4e94-9500-0ab580f73fa9",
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
    "id": "54e30fd3-c140-4a93-85a5-d22998394961",
    "lat": 30.988,
    "lng": -97.02,
    "name": "Central bus barn"
   },
   {
    "id": "f137fed6-42b0-442b-8804-e8ea7d0fa04d",
    "lat": 31.031,
    "lng": -96.994,
    "name": "North lot"
   }
  ],
  "sample": true,
  "allowed": true,
  "history": [
   {
    "at": "2026-12-08T04:18:56.572207+00:00",
    "by": "Sam Whitfield",
    "id": "b4d09921-6b49-40ca-a8bc-fa111140d36c",
    "what": "stop",
    "label": "Moved Sample Ridge Court",
    "undone": false,
    "can_undo": true
   },
   {
    "at": "2026-09-30T04:36:56.572207+00:00",
    "by": "Sam Whitfield",
    "id": "6f497260-dcfb-4551-afa7-dd83940c9594",
    "what": "stop",
    "label": "Added Sample Ridge Court",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-30T04:34:56.572207+00:00",
    "by": "Sam Whitfield",
    "id": "c3e1f0e0-7f1d-477d-ad0d-a4c851664f7a",
    "what": "stop",
    "label": "Added Sample Quarry Road at Farm Road 7",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-30T04:32:56.572207+00:00",
    "by": "Sam Whitfield",
    "id": "20baef3a-07aa-44ab-b14f-ca49e9090c4f",
    "what": "stop",
    "label": "Added Sample Prairie Lane at Elm",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-30T04:30:56.572207+00:00",
    "by": "Sam Whitfield",
    "id": "79582761-64b1-4763-be79-4aa9904c8f56",
    "what": "stop",
    "label": "Added Sample Prairie Lane at County Road 12",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-30T04:28:56.572207+00:00",
    "by": "Sam Whitfield",
    "id": "d57ce5cd-65b2-45c9-be0c-0e17b67e0794",
    "what": "stop",
    "label": "Added Sample Orchard Way",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-30T04:26:56.572207+00:00",
    "by": "Sam Whitfield",
    "id": "7eadd96e-07d1-40cd-8f98-cc90afa0fd22",
    "what": "stop",
    "label": "Added Sample Oak Street at 4th",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-30T04:24:56.572207+00:00",
    "by": "Sam Whitfield",
    "id": "8554790a-4e05-4539-8af5-54ec00945da0",
    "what": "stop",
    "label": "Added Sample Oak Street at 1st",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-30T04:22:56.572207+00:00",
    "by": "Sam Whitfield",
    "id": "e4aa65f8-8555-4372-a360-308fc0a39b49",
    "what": "stop",
    "label": "Added Sample Depot Street at 9th",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-09-30T04:20:56.572207+00:00",
    "by": "Sam Whitfield",
    "id": "4e747df0-912d-4b7e-8c1f-50159a7b6ac0",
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
  "id": "07f7bcb5-7c63-4815-8cfe-3afdd7b114e7",
  "name": "Riverbend north, afternoon",
  "route": "Route 1, Riverbend north",
  "seats": 71,
  "stops": [
   {
    "at": "15:35",
    "seq": 1,
    "name": "Sample Creek Road at Mill",
    "stop": "546754ce-61a3-462d-b853-b720c4cc3b7a",
    "riders": 3,
    "description": "Gravel pull-off on the east side"
   },
   {
    "at": "15:41",
    "seq": 2,
    "name": "Sample Oak Street at 4th",
    "stop": "51b9cff8-f398-4ad5-aaed-13016ef50f14",
    "riders": 4,
    "description": "In front of the park gate"
   },
   {
    "at": "15:47",
    "seq": 3,
    "name": "Sample Oak Street at 1st",
    "stop": "7fd40b66-2a2e-4ddb-a7d1-bd17d5dfdd72",
    "riders": 4,
    "description": "Corner by the mailbox cluster"
   },
   {
    "at": "15:53",
    "seq": 4,
    "name": "Sample Quarry Road at Farm Road 7",
    "stop": "d0dd6ba4-e63e-4946-aa33-6572c6a4cdec",
    "riders": 3,
    "description": "Wide shoulder, north side"
   }
  ],
  "active": true,
  "campus": "c9001587-8fae-4b3b-890b-facb46c5ec7b",
  "riders": 14,
  "allowed": true,
  "route_id": "e9dec2f8-7bfb-4d9c-9aa1-8048849193ff",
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
    "id": "54e30fd3-c140-4a93-85a5-d22998394961",
    "name": "Central bus barn"
   },
   {
    "id": "f137fed6-42b0-442b-8804-e8ea7d0fa04d",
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
    "id": "b949ad00-000b-47a0-ab53-12c97dd83c1e",
    "name": "Devon Marsh",
    "note": null,
    "depot": "54e30fd3-c140-4a93-85a5-d22998394961",
    "route": "Route 2, Lakeview south",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000012",
    "status": "Active",
    "depot_name": "Central bus barn"
   },
   {
    "id": "8cb3551e-f234-45e4-a125-f2edaabdf9e4",
    "name": "Hana Kowalski",
    "note": null,
    "depot": "f137fed6-42b0-442b-8804-e8ea7d0fa04d",
    "route": "Route 3, Founders north",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000013",
    "status": "Active",
    "depot_name": "North lot"
   },
   {
    "id": "663fdae4-a79a-433d-ae41-ddc2db88c3d9",
    "name": "Ruth Castillo",
    "note": null,
    "depot": "54e30fd3-c140-4a93-85a5-d22998394961",
    "route": "Route 1, Riverbend north",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000011",
    "status": "Active",
    "depot_name": "Central bus barn"
   },
   {
    "id": "f6947368-b4ce-4e50-b4f6-ac04cb282b92",
    "name": "Otis Bell",
    "note": "On leave until spring (sample data)",
    "depot": "54e30fd3-c140-4a93-85a5-d22998394961",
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
    "id": "54e30fd3-c140-4a93-85a5-d22998394961",
    "lat": 30.988,
    "lng": -97.02,
    "name": "Central bus barn",
    "active": true,
    "address": "100 Sample Yard Road (made up)",
    "vehicles": 4
   },
   {
    "id": "f137fed6-42b0-442b-8804-e8ea7d0fa04d",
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
    "id": "e0b3e39e-ed26-49aa-bad6-84fe4de63fd4",
    "kind": "School activity bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "f137fed6-42b0-442b-8804-e8ea7d0fa04d",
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
    "id": "d26a0f00-f0b1-4843-88ba-9872dcffe8ea",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "54e30fd3-c140-4a93-85a5-d22998394961",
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
    "id": "98e79128-5863-4b8c-be90-66dcf2df4202",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "54e30fd3-c140-4a93-85a5-d22998394961",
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
    "id": "46724348-f66c-4993-b3e3-a4ad3d958dc5",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "f137fed6-42b0-442b-8804-e8ea7d0fa04d",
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
    "id": "81a1bf21-e1a5-4880-a10a-d7e083541d0e",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "54e30fd3-c140-4a93-85a5-d22998394961",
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
    "id": "88def118-4215-487e-abb9-25f7ba7b7af6",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": "In the shop: brakes (sample data)",
    "depot": "54e30fd3-c140-4a93-85a5-d22998394961",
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
    "id": "81c7c3be-e29a-4ab4-9a50-0db56d8192d5",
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
    "policy": "a5f570ea-8c9f-4e80-9bbe-e44c7359f72a",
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
    "id": "989d726e-b67e-483f-b22d-83318b9aa21a",
    "lat": 30.972,
    "lng": -97.022,
    "name": "Founders High (demo)",
    "set_at": "2026-12-14T04:18:56.572207+00:00",
    "set_by": "Sam Whitfield",
    "source": "Transportation",
    "landmark": "Front door flagpole (made up for the demo)"
   },
   {
    "id": "8c4c35b2-02a7-4d8d-9c15-99110b895177",
    "lat": 30.948,
    "lng": -97.024,
    "name": "Lakeview Middle (demo)",
    "set_at": "2026-12-14T04:18:56.572207+00:00",
    "set_by": "Sam Whitfield",
    "source": "Transportation",
    "landmark": "Bus loop entrance (made up for the demo)"
   },
   {
    "id": "c9001587-8fae-4b3b-890b-facb46c5ec7b",
    "lat": 30.97,
    "lng": -97.002,
    "name": "Riverbend Elementary (demo)",
    "set_at": "2026-12-14T04:18:56.572207+00:00",
    "set_by": "Sam Whitfield",
    "source": "Transportation",
    "landmark": "Front door flagpole (made up for the demo)"
   }
  ],
  "policies": [
   {
    "id": "a5f570ea-8c9f-4e80-9bbe-e44c7359f72a",
    "mine": true,
    "areas": 1,
    "state": "Confirmed",
    "title": "Hazardous traffic areas (sample data)",
    "kept_at": "Made-up board meeting, item 7 (sample data)",
    "ended_on": null,
    "adopted_on": "2026-05-28",
    "recorded_at": "2026-06-02T04:18:56.572207+00:00",
    "recorded_by": "Sam Whitfield",
    "confirmed_at": "2026-06-07T04:18:56.572207+00:00",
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
    "id": "81c7c3be-e29a-4ab4-9a50-0db56d8192d5",
    "kind": "Hazardous traffic conditions",
    "name": "Sample Depot Street crossing",
    "counts": true,
    "policy": "Hazardous traffic areas (sample data)",
    "why_not": null
   }
  ],
  "rider": "7d6de244-72b8-4a03-a673-3696b84a0748",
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
  "record": {
   "area": {
    "id": "81c7c3be-e29a-4ab4-9a50-0db56d8192d5",
    "name": "Sample Depot Street crossing"
   },
   "note": "Crossing at Sample Depot Street (sample data)",
   "basis": null,
   "state": "Pause and confirm",
   "detail": null,
   "category": "Hazardous area",
   "distance": 1.3,
   "recorded_at": "2026-12-14T04:18:56.572207+00:00",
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
  "id": "7a590582-c91d-4f3e-b652-a075e3d4ece8",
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
