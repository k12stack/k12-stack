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
    "id": "10244c89-4dc1-4a6c-8437-716e1370736b",
    "name": "Sofia Yamada",
    "grade": "6",
    "campus": "a0b2f368-4564-4688-ab03-57d24da02431",
    "review": "Student Records moved this rider to another campus. The old runs ended. Assign a run for the new campus.",
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "626dca79-cc3c-42a6-a301-527313c478ea",
    "name": "Abel Meyer",
    "grade": "3",
    "campus": "3f060111-d7eb-4a3e-b558-dcc7613f5fce",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "d2028bbf-9629-4b49-b57e-b632121cf303",
     "assignment": "5769f656-64a4-4ee3-9d06-e3dbfd903408"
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T17:45:14.151215+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "6b1b2251-2cdc-4e9d-a99d-0706da0a69da",
     "assignment": "c1261beb-370f-479c-a012-1ed1cfcda7f3"
    }
   },
   {
    "id": "b6b62555-b34e-40f0-abae-48b8c82714fd",
    "name": "Amara Santos",
    "grade": "K",
    "campus": "3f060111-d7eb-4a3e-b558-dcc7613f5fce",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "5f6df9a6-ce19-45ee-b04a-1765efc554bf",
    "name": "Ana Patel",
    "grade": "12",
    "campus": "bdbe92c3-0fb4-4356-a792-7c7c63fb844b",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "b429fdde-67d0-4a1e-947b-1c7262c98d7a",
     "assignment": "bd89bcbe-c143-4a91-9490-d1315b9b00aa"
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "97353c06-3e5e-4cf7-8f69-41f17676638b",
     "assignment": "cd7733b1-51d5-4c58-8663-4e5780179a78"
    }
   },
   {
    "id": "8846e610-41a1-42f6-8745-9731f10949f9",
    "name": "Ava Morales",
    "grade": "12",
    "campus": "bdbe92c3-0fb4-4356-a792-7c7c63fb844b",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "b429fdde-67d0-4a1e-947b-1c7262c98d7a",
     "assignment": "988c57b5-2539-4241-a2c6-b29152ffcb67"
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T17:45:14.151215+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "97353c06-3e5e-4cf7-8f69-41f17676638b",
     "assignment": "c6d178b6-c04a-45cb-a246-0c6bb677b04f"
    }
   },
   {
    "id": "9e2c556c-718d-4b64-ba91-cf7c14f3c275",
    "name": "Ben Lopez",
    "grade": "10",
    "campus": "bdbe92c3-0fb4-4356-a792-7c7c63fb844b",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "b429fdde-67d0-4a1e-947b-1c7262c98d7a",
     "assignment": "c4320498-039b-4c6c-aec0-b8410ebcbff8"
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T17:45:14.151215+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "97353c06-3e5e-4cf7-8f69-41f17676638b",
     "assignment": "0cf2c94e-c441-4512-a922-330173579d04"
    }
   },
   {
    "id": "bde5c893-92e2-4251-b2a6-0ba8c99743bc",
    "name": "Caleb Reyes",
    "grade": "10",
    "campus": "bdbe92c3-0fb4-4356-a792-7c7c63fb844b",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "b429fdde-67d0-4a1e-947b-1c7262c98d7a",
     "assignment": "da1cdc80-00d2-4c08-8ba1-af8a340dca54"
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "97353c06-3e5e-4cf7-8f69-41f17676638b",
     "assignment": "706d3e8d-46ae-4055-8ad4-d672ce27abfb"
    }
   },
   {
    "id": "8bab443d-f2fd-4265-8d7c-3d95f6f60090",
    "name": "Clara Nguyen",
    "grade": "10",
    "campus": "bdbe92c3-0fb4-4356-a792-7c7c63fb844b",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "b429fdde-67d0-4a1e-947b-1c7262c98d7a",
     "assignment": "0acecfde-eb6c-45ee-8ba5-af955fdc3b04"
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "97353c06-3e5e-4cf7-8f69-41f17676638b",
     "assignment": "c8923514-5433-4b52-b802-d435b95c0d17"
    }
   },
   {
    "id": "c2a853b5-5064-47b5-a0b1-669c31c6d0b9",
    "name": "Cole Brooks",
    "grade": "K",
    "campus": "3f060111-d7eb-4a3e-b558-dcc7613f5fce",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "d2028bbf-9629-4b49-b57e-b632121cf303",
     "assignment": "45aecfe1-0892-4da9-9cf9-fe5804fd60da"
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "6b1b2251-2cdc-4e9d-a99d-0706da0a69da",
     "assignment": "603ab614-ef60-45d6-bc04-60bb27fef0a3"
    }
   },
   {
    "id": "7ba8d60c-ab2b-4965-ab8a-bb1c144b6b53",
    "name": "Daisy Ibarra",
    "grade": "7",
    "campus": "a0b2f368-4564-4688-ab03-57d24da02431",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "093349e6-0ee7-45bc-b81b-eb8a7adcce05",
     "assignment": "6da5e6bb-379a-4d11-91d6-7c6b93b30ffb"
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T17:45:14.151215+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "dbe4fc1a-fee3-4144-8ac7-97204f838894",
     "assignment": "42bc227b-1df7-4168-840b-7b102b9c8a2a"
    }
   },
   {
    "id": "08f99e4f-4afe-45a4-897e-2e8621746499",
    "name": "Dean Kim",
    "grade": "3",
    "campus": "3f060111-d7eb-4a3e-b558-dcc7613f5fce",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "d2028bbf-9629-4b49-b57e-b632121cf303",
     "assignment": "c21d4bed-deca-4bc7-837d-d0f7e666608d"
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "6b1b2251-2cdc-4e9d-a99d-0706da0a69da",
     "assignment": "1a9373b0-e8df-4665-b11e-187a285a5dbd"
    }
   },
   {
    "id": "78c80a77-4b0b-4bea-84ac-270bc9e57395",
    "name": "Elena Harper",
    "grade": "12",
    "campus": "bdbe92c3-0fb4-4356-a792-7c7c63fb844b",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "b429fdde-67d0-4a1e-947b-1c7262c98d7a",
     "assignment": "110b040c-4dcf-4938-a1c4-4a9ab2862f9d"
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T17:45:14.151215+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "97353c06-3e5e-4cf7-8f69-41f17676638b",
     "assignment": "51b47a60-7a58-44ce-8109-743bc8b2b44a"
    }
   },
   {
    "id": "d0bdd201-dbbd-400f-90d5-2708e06e9c48",
    "name": "Elena Tran",
    "grade": "10",
    "campus": "bdbe92c3-0fb4-4356-a792-7c7c63fb844b",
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-21T17:45:14.151215+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "3f59a260-004e-4f33-be7f-e4e2e2c3ac04",
    "name": "Eli Rivera",
    "grade": "K",
    "campus": "3f060111-d7eb-4a3e-b558-dcc7613f5fce",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "8f1cebad-2b63-4ebf-8def-f2706739105b",
    "name": "Esme Harper",
    "grade": "K",
    "campus": "3f060111-d7eb-4a3e-b558-dcc7613f5fce",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "d2028bbf-9629-4b49-b57e-b632121cf303",
     "assignment": "1974d2b2-4054-4eaf-9f27-474469fa8144"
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T17:45:14.151215+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "6b1b2251-2cdc-4e9d-a99d-0706da0a69da",
     "assignment": "c5649271-8854-4224-b165-6efe08f16a37"
    }
   },
   {
    "id": "c44cacae-307c-4c3d-ac10-00ffcf08c5c0",
    "name": "Ezra Flores",
    "grade": "6",
    "campus": "a0b2f368-4564-4688-ab03-57d24da02431",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "093349e6-0ee7-45bc-b81b-eb8a7adcce05",
     "assignment": "3178e0bc-a464-42ff-8a0c-d2bcba6a47ac"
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T17:45:14.151215+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "dbe4fc1a-fee3-4144-8ac7-97204f838894",
     "assignment": "4b5b936d-d77c-4365-aa97-eadfb91df42a"
    }
   },
   {
    "id": "04759f6d-d446-4cfa-b38d-d164eb64d44a",
    "name": "Finn Brooks",
    "grade": "12",
    "campus": "bdbe92c3-0fb4-4356-a792-7c7c63fb844b",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "b429fdde-67d0-4a1e-947b-1c7262c98d7a",
     "assignment": "691ab8c5-41df-4c9b-9789-706c9534aef9"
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "97353c06-3e5e-4cf7-8f69-41f17676638b",
     "assignment": "a6cbdd7d-8975-49f6-ba80-a0d08e68f5ae"
    }
   },
   {
    "id": "a8b88832-3209-4a48-ad3d-42f660124afb",
    "name": "Grant Reyes",
    "grade": "7",
    "campus": "a0b2f368-4564-4688-ab03-57d24da02431",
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-21T17:45:14.151215+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "acb3871a-40be-407c-8084-6fb28411b6b6",
    "name": "Hazel Greene",
    "grade": "6",
    "campus": "a0b2f368-4564-4688-ab03-57d24da02431",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "093349e6-0ee7-45bc-b81b-eb8a7adcce05",
     "assignment": "29941374-b834-40c2-8821-1c60345177e7"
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "dbe4fc1a-fee3-4144-8ac7-97204f838894",
     "assignment": "5f02c561-a734-49a6-bee5-73928070124e"
    }
   },
   {
    "id": "51cd8af0-9279-4e11-8a11-34a67edd239c",
    "name": "Hugo Wright",
    "grade": "3",
    "campus": "3f060111-d7eb-4a3e-b558-dcc7613f5fce",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "7a20fd0c-3da8-4e26-9f15-7b6e990a0e3a",
    "name": "Idris Singh",
    "grade": "7",
    "campus": "a0b2f368-4564-4688-ab03-57d24da02431",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "aa1371d5-c88c-4c42-a1e1-ed9b6e1f6fb4",
    "name": "Iris Alvarez",
    "grade": "6",
    "campus": "a0b2f368-4564-4688-ab03-57d24da02431",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "093349e6-0ee7-45bc-b81b-eb8a7adcce05",
     "assignment": "ea480aa6-19de-4258-b943-4ffcebe54d1d"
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "dbe4fc1a-fee3-4144-8ac7-97204f838894",
     "assignment": "2f38a1ca-eced-433b-b460-81732ec5a80b"
    }
   },
   {
    "id": "da5731a1-e05f-4245-bea7-2c244be1a11c",
    "name": "Ivy Mensah",
    "grade": "12",
    "campus": "bdbe92c3-0fb4-4356-a792-7c7c63fb844b",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "b429fdde-67d0-4a1e-947b-1c7262c98d7a",
     "assignment": "4474fa48-cc58-4834-b104-0043a27ae156"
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T17:45:14.151215+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "97353c06-3e5e-4cf7-8f69-41f17676638b",
     "assignment": "4c9b9259-493b-47c4-afa8-85a9ae75ba0f"
    }
   },
   {
    "id": "ca67871c-4f6b-4af2-8a9e-45cb8d3c0cce",
    "name": "Jay Chen",
    "grade": "7",
    "campus": "a0b2f368-4564-4688-ab03-57d24da02431",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "093349e6-0ee7-45bc-b81b-eb8a7adcce05",
     "assignment": "af94f8cb-cb90-42cf-90bd-7b145579513b"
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "dbe4fc1a-fee3-4144-8ac7-97204f838894",
     "assignment": "40dd4dda-9ab6-40d9-92c7-fd7495d5f7c0"
    }
   },
   {
    "id": "4f174e55-697d-44bc-a2b3-64b1e3961c98",
    "name": "Jonah Lindqvist",
    "grade": "6",
    "campus": "a0b2f368-4564-4688-ab03-57d24da02431",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "093349e6-0ee7-45bc-b81b-eb8a7adcce05",
     "assignment": "3e91b663-5306-44e5-b07e-5b405d5fa601"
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "dbe4fc1a-fee3-4144-8ac7-97204f838894",
     "assignment": "b850363c-3d40-4098-b295-d0e4790c4680"
    }
   },
   {
    "id": "89808cfb-7173-48d2-ac56-f33b4477f6e1",
    "name": "Jude Meyer",
    "grade": "10",
    "campus": "bdbe92c3-0fb4-4356-a792-7c7c63fb844b",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "b429fdde-67d0-4a1e-947b-1c7262c98d7a",
     "assignment": "5fc37288-374f-4444-9599-815f88f6da93"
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "97353c06-3e5e-4cf7-8f69-41f17676638b",
     "assignment": "650e070f-209c-434a-9075-5091a9aed255"
    }
   },
   {
    "id": "645dbcb1-9492-4ea3-a25b-07b353861ca3",
    "name": "June Okoye",
    "grade": "K",
    "campus": "3f060111-d7eb-4a3e-b558-dcc7613f5fce",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "d2028bbf-9629-4b49-b57e-b632121cf303",
     "assignment": "b0bcb57b-5868-4853-b001-b636bed52c79"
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "6b1b2251-2cdc-4e9d-a99d-0706da0a69da",
     "assignment": "6e8d85c0-dc0d-41fa-9eee-5b049b6af362"
    }
   },
   {
    "id": "a293ca5d-566b-43d8-9a48-7a455cc70cd5",
    "name": "Kira Nguyen",
    "grade": "3",
    "campus": "3f060111-d7eb-4a3e-b558-dcc7613f5fce",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "d2028bbf-9629-4b49-b57e-b632121cf303",
     "assignment": "c5f409a5-8622-48aa-ae01-e5f68a14cf66"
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T17:45:14.151215+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "6b1b2251-2cdc-4e9d-a99d-0706da0a69da",
     "assignment": "55ecd7ff-5db1-43a3-ad52-73da9aa32cd6"
    }
   },
   {
    "id": "9324325e-f003-43d6-8f27-a287adc37c27",
    "name": "Kofi Novak",
    "grade": "7",
    "campus": "a0b2f368-4564-4688-ab03-57d24da02431",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "093349e6-0ee7-45bc-b81b-eb8a7adcce05",
     "assignment": "30f4d5ca-e0fe-4e15-93ab-64b0f15e81d5"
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T17:45:14.151215+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "dbe4fc1a-fee3-4144-8ac7-97204f838894",
     "assignment": "197cba8c-db5a-43b8-a939-f517ee3ba0ff"
    }
   },
   {
    "id": "fc794823-1484-465b-8e17-cf4f3a559c29",
    "name": "Lena Ibarra",
    "grade": "3",
    "campus": "3f060111-d7eb-4a3e-b558-dcc7613f5fce",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "d2028bbf-9629-4b49-b57e-b632121cf303",
     "assignment": "8922d340-8b1d-4d24-87fe-b4b660780676"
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T17:45:14.151215+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "6b1b2251-2cdc-4e9d-a99d-0706da0a69da",
     "assignment": "4d1d3094-bf1d-45b0-9ffb-673aebe4e26e"
    }
   },
   {
    "id": "eb968489-5b39-40ef-9a2e-f6d3ea4f1bc7",
    "name": "Leo Hughes",
    "grade": "6",
    "campus": "a0b2f368-4564-4688-ab03-57d24da02431",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "093349e6-0ee7-45bc-b81b-eb8a7adcce05",
     "assignment": "6e812a27-f5f8-4ef2-8458-c6ec69d68f2b"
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T17:45:14.151215+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "dbe4fc1a-fee3-4144-8ac7-97204f838894",
     "assignment": "183b8184-a0fc-4ee9-aded-5f8c4051bfa8"
    }
   },
   {
    "id": "eeb76958-71ec-4181-ac16-34571217633f",
    "name": "Liam Wright",
    "grade": "12",
    "campus": "bdbe92c3-0fb4-4356-a792-7c7c63fb844b",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Founders High (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "67b93cf8-7a61-48fd-9028-e26ccd06934e",
    "name": "Lucy Schmidt",
    "grade": "10",
    "campus": "bdbe92c3-0fb4-4356-a792-7c7c63fb844b",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "b429fdde-67d0-4a1e-947b-1c7262c98d7a",
     "assignment": "df90a221-db5c-4ef0-9d16-b15536fc26ce"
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "97353c06-3e5e-4cf7-8f69-41f17676638b",
     "assignment": "5345ab06-35a8-4184-a530-293c615d0f63"
    }
   },
   {
    "id": "adf95879-eb10-4924-bc74-bf40e03e1fb6",
    "name": "Luke Walsh",
    "grade": "12",
    "campus": "bdbe92c3-0fb4-4356-a792-7c7c63fb844b",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Founders High (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "b1c63c2e-ac17-4233-a8dd-eee87244f03a",
    "name": "Mateo Singh",
    "grade": "6",
    "campus": "a0b2f368-4564-4688-ab03-57d24da02431",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Lakeview Middle (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "664255a4-27be-468a-9c40-0c5644806a62",
    "name": "Maya Santos",
    "grade": "12",
    "campus": "bdbe92c3-0fb4-4356-a792-7c7c63fb844b",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "b429fdde-67d0-4a1e-947b-1c7262c98d7a",
     "assignment": "28a19c0e-6c75-4ebe-842a-2d67b3da3695"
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T17:45:14.151215+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "97353c06-3e5e-4cf7-8f69-41f17676638b",
     "assignment": "c512af15-eeb9-456a-84e4-55536e958674"
    }
   },
   {
    "id": "d37f08d6-66e7-4275-8ef0-81f7877e424f",
    "name": "Mia Rivera",
    "grade": "3",
    "campus": "3f060111-d7eb-4a3e-b558-dcc7613f5fce",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": null,
    "campus_name": "Riverbend Elementary (demo)",
    "eligibility": null,
    "from_school": null
   },
   {
    "id": "f7ba4da6-5b08-4582-baa0-024758b66957",
    "name": "Miles Haddad",
    "grade": "6",
    "campus": "a0b2f368-4564-4688-ab03-57d24da02431",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "093349e6-0ee7-45bc-b81b-eb8a7adcce05",
     "assignment": "363477f6-231f-4612-89a1-4f8cde6bc748"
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "dbe4fc1a-fee3-4144-8ac7-97204f838894",
     "assignment": "e8839565-4762-4448-99ec-f3729b9e5dbc"
    }
   },
   {
    "id": "1b0bead5-3fb4-4fd5-86cc-95ca6ad596f0",
    "name": "Miles Kim",
    "grade": "10",
    "campus": "bdbe92c3-0fb4-4356-a792-7c7c63fb844b",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "b429fdde-67d0-4a1e-947b-1c7262c98d7a",
     "assignment": "230025b4-0c68-4317-9668-95330c82ce5d"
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "97353c06-3e5e-4cf7-8f69-41f17676638b",
     "assignment": "575fb27a-37d4-4214-b7dc-0a68ce6f808a"
    }
   },
   {
    "id": "6204e7ed-fed2-4e53-a9a1-9f47ce746d2f",
    "name": "Mina Khan",
    "grade": "7",
    "campus": "a0b2f368-4564-4688-ab03-57d24da02431",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "093349e6-0ee7-45bc-b81b-eb8a7adcce05",
     "assignment": "87a99a31-83e0-4934-8c5d-41866225de7b"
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "dbe4fc1a-fee3-4144-8ac7-97204f838894",
     "assignment": "861c6375-d815-4831-bb37-1f3996d04419"
    }
   },
   {
    "id": "a51c8f2f-9e77-46ce-ba60-b2d8c58323d9",
    "name": "Mina Mensah",
    "grade": "3",
    "campus": "3f060111-d7eb-4a3e-b558-dcc7613f5fce",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "d2028bbf-9629-4b49-b57e-b632121cf303",
     "assignment": "c6075207-fbf1-4664-ba04-3a27558d6217"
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "6b1b2251-2cdc-4e9d-a99d-0706da0a69da",
     "assignment": "5dba9e69-5017-4182-aeb6-ada121f2a08e"
    }
   },
   {
    "id": "99b5480f-825d-4455-b17c-8e75190247eb",
    "name": "Naomi Ortega",
    "grade": "K",
    "campus": "3f060111-d7eb-4a3e-b558-dcc7613f5fce",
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-21T17:45:14.151215+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": null
   },
   {
    "id": "acffea6f-9517-403c-93bf-1c12f928254f",
    "name": "Nico Dawson",
    "grade": "7",
    "campus": "a0b2f368-4564-4688-ab03-57d24da02431",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "093349e6-0ee7-45bc-b81b-eb8a7adcce05",
     "assignment": "18060ff1-43ec-4691-badb-91cfbd418ec4"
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T17:45:14.151215+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "dbe4fc1a-fee3-4144-8ac7-97204f838894",
     "assignment": "161c63d0-992e-4816-b7f1-aa0756ac52a1"
    }
   },
   {
    "id": "c6633178-7bff-4220-b912-944dfe17c6ca",
    "name": "Nina Castillo",
    "grade": "10",
    "campus": "bdbe92c3-0fb4-4356-a792-7c7c63fb844b",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "b429fdde-67d0-4a1e-947b-1c7262c98d7a",
     "assignment": "2cc29f56-e9ad-4e3c-aa95-3231b271fb01"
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-16T17:45:14.151215+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "97353c06-3e5e-4cf7-8f69-41f17676638b",
     "assignment": "0093e79a-5984-48de-a107-e744f2407ec7"
    }
   },
   {
    "id": "b67e821e-83fc-480d-af14-6cc816700fec",
    "name": "Noah Bennett",
    "grade": "12",
    "campus": "bdbe92c3-0fb4-4356-a792-7c7c63fb844b",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "b429fdde-67d0-4a1e-947b-1c7262c98d7a",
     "assignment": "24556902-2aee-4c41-a9f5-c0f93ac7b7aa"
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "97353c06-3e5e-4cf7-8f69-41f17676638b",
     "assignment": "4812729d-2ee6-4d5f-91a1-805054e01053"
    }
   },
   {
    "id": "0a6bc293-4abc-4671-8485-e6a764cf1f71",
    "name": "Nora Okafor",
    "grade": "6",
    "campus": "a0b2f368-4564-4688-ab03-57d24da02431",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Lakeview south, morning",
     "run_id": "093349e6-0ee7-45bc-b81b-eb8a7adcce05",
     "assignment": "736acb48-8ef3-452a-848e-40ab79d12c6b"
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Lakeview south, afternoon",
     "run_id": "dbe4fc1a-fee3-4144-8ac7-97204f838894",
     "assignment": "737fe1b9-16bd-4d81-9486-367cf9788355"
    }
   },
   {
    "id": "bd161fe4-3b9a-4509-896b-bf62ade797d6",
    "name": "Omar Novak",
    "grade": "10",
    "campus": "bdbe92c3-0fb4-4356-a792-7c7c63fb844b",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Founders north, morning",
     "run_id": "b429fdde-67d0-4a1e-947b-1c7262c98d7a",
     "assignment": "a3280009-8663-4968-9fa8-3f40bef2e2bb"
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": "2026-11-26T17:45:14.151215+00:00",
     "confirmed_by": "Lena Okafor",
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Founders north, afternoon",
     "run_id": "97353c06-3e5e-4cf7-8f69-41f17676638b",
     "assignment": "9991fe79-e7c5-453a-b2d2-d44d44341ee5"
    }
   },
   {
    "id": "89da9a78-599f-4e4e-8f83-1fc6b4677e38",
    "name": "Opal Morales",
    "grade": "3",
    "campus": "3f060111-d7eb-4a3e-b558-dcc7613f5fce",
    "review": null,
    "enrolled": true,
    "has_home": true,
    "to_school": {
     "run": "Riverbend north, morning",
     "run_id": "d2028bbf-9629-4b49-b57e-b632121cf303",
     "assignment": "fe197841-f8bf-4a9c-8b1a-3962aff9c58e"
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
     "recorded_at": "2026-12-16T17:45:14.151215+00:00",
     "recorded_by": "Sam Whitfield",
     "confirmed_at": null,
     "confirmed_by": null,
     "measured_how": "Measured on a map by a person"
    },
    "from_school": {
     "run": "Riverbend north, afternoon",
     "run_id": "6b1b2251-2cdc-4e9d-a99d-0706da0a69da",
     "assignment": "0e1636c4-96db-4b2b-acc9-7a0f9b5a76ca"
    }
   }
  ],
  "sample": true,
  "allowed": true,
  "campuses": [
   {
    "id": "bdbe92c3-0fb4-4356-a792-7c7c63fb844b",
    "name": "Founders High (demo)"
   },
   {
    "id": "a0b2f368-4564-4688-ab03-57d24da02431",
    "name": "Lakeview Middle (demo)"
   },
   {
    "id": "3f060111-d7eb-4a3e-b558-dcc7613f5fce",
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
    "id": "c3c347f7-8235-4a80-80c6-611a86046ac8",
    "lat": 31.036,
    "lng": -96.996,
    "name": "Sample Creek Road at Mill",
    "runs": 4,
    "active": true,
    "description": "Gravel pull-off on the east side"
   },
   {
    "id": "b871fa41-4b38-4808-bbef-7c0e51a695ad",
    "lat": 30.959,
    "lng": -97.012,
    "name": "Sample Depot Street at 9th",
    "runs": 2,
    "active": true,
    "description": "Across from the feed store"
   },
   {
    "id": "bdf6bc42-b8cf-43a2-b048-e337d37a34a4",
    "lat": 31.024,
    "lng": -97.031,
    "name": "Sample Oak Street at 1st",
    "runs": 4,
    "active": true,
    "description": "Corner by the mailbox cluster"
   },
   {
    "id": "9063429e-d745-4436-a081-f4a1b0f1c2dd",
    "lat": 31.021,
    "lng": -97.018,
    "name": "Sample Oak Street at 4th",
    "runs": 2,
    "active": true,
    "description": "In front of the park gate"
   },
   {
    "id": "908bea07-8488-48c9-ab45-477a07661806",
    "lat": 30.967,
    "lng": -97.029,
    "name": "Sample Orchard Way",
    "runs": 4,
    "active": true,
    "description": "Entrance to the apartments"
   },
   {
    "id": "94503f42-6be7-494d-97fc-46645cc409bc",
    "lat": 30.972,
    "lng": -96.959,
    "name": "Sample Prairie Lane at County Road 12",
    "runs": 4,
    "active": true,
    "description": "By the green cattle gate"
   },
   {
    "id": "4f934386-7028-466c-9e64-ea7a61ad3ab4",
    "lat": 30.981,
    "lng": -96.973,
    "name": "Sample Prairie Lane at Elm",
    "runs": 4,
    "active": true,
    "description": "Bus shelter"
   },
   {
    "id": "bd976582-b58b-4dde-9838-617db9b73d50",
    "lat": 31.058,
    "lng": -97.044,
    "name": "Sample Quarry Road at Farm Road 7",
    "runs": 4,
    "active": true,
    "description": "Wide shoulder, north side"
   },
   {
    "id": "af7f3291-d217-499c-a6dc-bb0b0d5af00d",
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
    "id": "ea60c917-5719-4c3e-9766-4e8e13b63dc3",
    "name": "Tier 1, high school",
    "note": null,
    "campuses": [
     "bdbe92c3-0fb4-4356-a792-7c7c63fb844b"
    ],
    "bells_from": "Entered by Transportation. Campus bell schedules are not in the system yet.",
    "campus_names": [
     "Founders High (demo)"
    ],
    "morning_bell": "07:25",
    "afternoon_bell": "14:35"
   },
   {
    "id": "2982cfb3-22f3-4d36-9894-bef843e3bf75",
    "name": "Tier 2, elementary",
    "note": null,
    "campuses": [
     "3f060111-d7eb-4a3e-b558-dcc7613f5fce"
    ],
    "bells_from": "Entered by Transportation. Campus bell schedules are not in the system yet.",
    "campus_names": [
     "Riverbend Elementary (demo)"
    ],
    "morning_bell": "08:05",
    "afternoon_bell": "15:20"
   },
   {
    "id": "a148b636-315b-4c8a-aacd-dd407b80e0a1",
    "name": "Tier 3, middle school",
    "note": null,
    "campuses": [
     "a0b2f368-4564-4688-ab03-57d24da02431"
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
    "id": "7158f314-da50-4704-b5a3-1cea730cb038",
    "name": "Central bus barn"
   },
   {
    "id": "abcfcac7-1fac-42c8-8c38-082e75dd6737",
    "name": "North lot"
   }
  ],
  "routes": [
   {
    "id": "89445d3d-9584-45d0-ba80-329a49067f06",
    "name": "Route 2, Lakeview south",
    "runs": [
     {
      "id": "093349e6-0ee7-45bc-b81b-eb8a7adcce05",
      "name": "Lakeview south, morning",
      "over": false,
      "tier": "a148b636-315b-4c8a-aacd-dd407b80e0a1",
      "seats": 71,
      "stops": [
       {
        "at": "08:05",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "94503f42-6be7-494d-97fc-46645cc409bc"
       },
       {
        "at": "08:11",
        "name": "Sample Prairie Lane at Elm",
        "stop": "4f934386-7028-466c-9e64-ea7a61ad3ab4"
       },
       {
        "at": "08:17",
        "name": "Sample Depot Street at 9th",
        "stop": "b871fa41-4b38-4808-bbef-7c0e51a695ad"
       },
       {
        "at": "08:23",
        "name": "Sample Orchard Way",
        "stop": "908bea07-8488-48c9-ab45-477a07661806"
       }
      ],
      "active": true,
      "campus": "a0b2f368-4564-4688-ab03-57d24da02431",
      "riders": 16,
      "direction": "To school",
      "tier_name": "Tier 3, middle school",
      "campus_name": "Lakeview Middle (demo)"
     },
     {
      "id": "dbe4fc1a-fee3-4144-8ac7-97204f838894",
      "name": "Lakeview south, afternoon",
      "over": false,
      "tier": "a148b636-315b-4c8a-aacd-dd407b80e0a1",
      "seats": 71,
      "stops": [
       {
        "at": "16:20",
        "name": "Sample Orchard Way",
        "stop": "908bea07-8488-48c9-ab45-477a07661806"
       },
       {
        "at": "16:26",
        "name": "Sample Depot Street at 9th",
        "stop": "b871fa41-4b38-4808-bbef-7c0e51a695ad"
       },
       {
        "at": "16:32",
        "name": "Sample Prairie Lane at Elm",
        "stop": "4f934386-7028-466c-9e64-ea7a61ad3ab4"
       },
       {
        "at": "16:38",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "94503f42-6be7-494d-97fc-46645cc409bc"
       }
      ],
      "active": true,
      "campus": "a0b2f368-4564-4688-ab03-57d24da02431",
      "riders": 16,
      "direction": "From school",
      "tier_name": "Tier 3, middle school",
      "campus_name": "Lakeview Middle (demo)"
     }
    ],
    "depot": "7158f314-da50-4704-b5a3-1cea730cb038",
    "seats": 71,
    "active": true,
    "driver": "9cb8eed9-d148-45d1-87f6-d1570907dec8",
    "vehicle": "24b14831-2346-4fdf-8f66-635d0ffd5ff9",
    "depot_name": "Central bus barn",
    "driver_name": "Devon Marsh",
    "vehicle_number": "102"
   },
   {
    "id": "7355c300-9eee-43de-bef5-e3a1023057e4",
    "name": "Route 3, Founders north",
    "runs": [
     {
      "id": "b429fdde-67d0-4a1e-947b-1c7262c98d7a",
      "name": "Founders north, morning",
      "over": true,
      "tier": "ea60c917-5719-4c3e-9766-4e8e13b63dc3",
      "seats": 20,
      "stops": [
       {
        "at": "06:40",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "bd976582-b58b-4dde-9838-617db9b73d50"
       },
       {
        "at": "06:46",
        "name": "Sample Ridge Court",
        "stop": "af7f3291-d217-499c-a6dc-bb0b0d5af00d"
       },
       {
        "at": "06:52",
        "name": "Sample Creek Road at Mill",
        "stop": "c3c347f7-8235-4a80-80c6-611a86046ac8"
       },
       {
        "at": "06:58",
        "name": "Sample Oak Street at 1st",
        "stop": "bdf6bc42-b8cf-43a2-b048-e337d37a34a4"
       }
      ],
      "active": true,
      "campus": "bdbe92c3-0fb4-4356-a792-7c7c63fb844b",
      "riders": 21,
      "direction": "To school",
      "tier_name": "Tier 1, high school",
      "campus_name": "Founders High (demo)"
     },
     {
      "id": "97353c06-3e5e-4cf7-8f69-41f17676638b",
      "name": "Founders north, afternoon",
      "over": true,
      "tier": "ea60c917-5719-4c3e-9766-4e8e13b63dc3",
      "seats": 20,
      "stops": [
       {
        "at": "14:50",
        "name": "Sample Oak Street at 1st",
        "stop": "bdf6bc42-b8cf-43a2-b048-e337d37a34a4"
       },
       {
        "at": "14:56",
        "name": "Sample Creek Road at Mill",
        "stop": "c3c347f7-8235-4a80-80c6-611a86046ac8"
       },
       {
        "at": "15:02",
        "name": "Sample Ridge Court",
        "stop": "af7f3291-d217-499c-a6dc-bb0b0d5af00d"
       },
       {
        "at": "15:08",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "bd976582-b58b-4dde-9838-617db9b73d50"
       }
      ],
      "active": true,
      "campus": "bdbe92c3-0fb4-4356-a792-7c7c63fb844b",
      "riders": 21,
      "direction": "From school",
      "tier_name": "Tier 1, high school",
      "campus_name": "Founders High (demo)"
     }
    ],
    "depot": "abcfcac7-1fac-42c8-8c38-082e75dd6737",
    "seats": 20,
    "active": true,
    "driver": "424f280f-77ac-4333-b6a0-0cc4e06e438d",
    "vehicle": "e770ebed-bd28-40dc-89ad-657529f3f32f",
    "depot_name": "North lot",
    "driver_name": "Hana Kowalski",
    "vehicle_number": "103"
   },
   {
    "id": "cc9bbe5f-488a-4730-b691-ba6ade168129",
    "name": "Route 1, Riverbend north",
    "runs": [
     {
      "id": "d2028bbf-9629-4b49-b57e-b632121cf303",
      "name": "Riverbend north, morning",
      "over": false,
      "tier": "2982cfb3-22f3-4d36-9894-bef843e3bf75",
      "seats": 71,
      "stops": [
       {
        "at": "07:20",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "bd976582-b58b-4dde-9838-617db9b73d50"
       },
       {
        "at": "07:26",
        "name": "Sample Oak Street at 1st",
        "stop": "bdf6bc42-b8cf-43a2-b048-e337d37a34a4"
       },
       {
        "at": "07:32",
        "name": "Sample Oak Street at 4th",
        "stop": "9063429e-d745-4436-a081-f4a1b0f1c2dd"
       },
       {
        "at": "07:38",
        "name": "Sample Creek Road at Mill",
        "stop": "c3c347f7-8235-4a80-80c6-611a86046ac8"
       }
      ],
      "active": true,
      "campus": "3f060111-d7eb-4a3e-b558-dcc7613f5fce",
      "riders": 14,
      "direction": "To school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     },
     {
      "id": "6b1b2251-2cdc-4e9d-a99d-0706da0a69da",
      "name": "Riverbend north, afternoon",
      "over": false,
      "tier": "2982cfb3-22f3-4d36-9894-bef843e3bf75",
      "seats": 71,
      "stops": [
       {
        "at": "15:35",
        "name": "Sample Creek Road at Mill",
        "stop": "c3c347f7-8235-4a80-80c6-611a86046ac8"
       },
       {
        "at": "15:41",
        "name": "Sample Oak Street at 4th",
        "stop": "9063429e-d745-4436-a081-f4a1b0f1c2dd"
       },
       {
        "at": "15:47",
        "name": "Sample Oak Street at 1st",
        "stop": "bdf6bc42-b8cf-43a2-b048-e337d37a34a4"
       },
       {
        "at": "15:53",
        "name": "Sample Quarry Road at Farm Road 7",
        "stop": "bd976582-b58b-4dde-9838-617db9b73d50"
       }
      ],
      "active": true,
      "campus": "3f060111-d7eb-4a3e-b558-dcc7613f5fce",
      "riders": 14,
      "direction": "From school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     }
    ],
    "depot": "7158f314-da50-4704-b5a3-1cea730cb038",
    "seats": 71,
    "active": true,
    "driver": "079c3260-25e5-4950-9001-2b7aa36e747c",
    "vehicle": "63651bbe-6c02-412e-ad27-776c5427b11c",
    "depot_name": "Central bus barn",
    "driver_name": "Ruth Castillo",
    "vehicle_number": "101"
   },
   {
    "id": "ed912d63-ea64-4e60-98dc-e6de289e3a80",
    "name": "Route 4, Riverbend south",
    "runs": [
     {
      "id": "8878e7fd-0758-442a-bcff-864416b8408f",
      "name": "Riverbend south, morning",
      "over": false,
      "tier": "2982cfb3-22f3-4d36-9894-bef843e3bf75",
      "seats": 47,
      "stops": [
       {
        "at": "07:25",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "94503f42-6be7-494d-97fc-46645cc409bc"
       },
       {
        "at": "07:31",
        "name": "Sample Prairie Lane at Elm",
        "stop": "4f934386-7028-466c-9e64-ea7a61ad3ab4"
       },
       {
        "at": "07:37",
        "name": "Sample Orchard Way",
        "stop": "908bea07-8488-48c9-ab45-477a07661806"
       }
      ],
      "active": true,
      "campus": "3f060111-d7eb-4a3e-b558-dcc7613f5fce",
      "riders": 0,
      "direction": "To school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     },
     {
      "id": "757cb4c6-3aa1-4a5d-b14a-f30ced8b48b1",
      "name": "Riverbend south, afternoon",
      "over": false,
      "tier": "2982cfb3-22f3-4d36-9894-bef843e3bf75",
      "seats": 47,
      "stops": [
       {
        "at": "15:35",
        "name": "Sample Orchard Way",
        "stop": "908bea07-8488-48c9-ab45-477a07661806"
       },
       {
        "at": "15:41",
        "name": "Sample Prairie Lane at Elm",
        "stop": "4f934386-7028-466c-9e64-ea7a61ad3ab4"
       },
       {
        "at": "15:47",
        "name": "Sample Prairie Lane at County Road 12",
        "stop": "94503f42-6be7-494d-97fc-46645cc409bc"
       }
      ],
      "active": true,
      "campus": "3f060111-d7eb-4a3e-b558-dcc7613f5fce",
      "riders": 0,
      "direction": "From school",
      "tier_name": "Tier 2, elementary",
      "campus_name": "Riverbend Elementary (demo)"
     }
    ],
    "depot": "7158f314-da50-4704-b5a3-1cea730cb038",
    "seats": 47,
    "active": true,
    "driver": null,
    "vehicle": "cff4cd88-2aa2-4280-a865-6922b22e6399",
    "depot_name": "Central bus barn",
    "driver_name": null,
    "vehicle_number": "104"
   }
  ],
  "sample": true,
  "allowed": true,
  "drivers": [
   {
    "id": "9cb8eed9-d148-45d1-87f6-d1570907dec8",
    "name": "Devon Marsh"
   },
   {
    "id": "424f280f-77ac-4333-b6a0-0cc4e06e438d",
    "name": "Hana Kowalski"
   },
   {
    "id": "079c3260-25e5-4950-9001-2b7aa36e747c",
    "name": "Ruth Castillo"
   }
  ],
  "campuses": [
   {
    "id": "bdbe92c3-0fb4-4356-a792-7c7c63fb844b",
    "name": "Founders High (demo)"
   },
   {
    "id": "a0b2f368-4564-4688-ab03-57d24da02431",
    "name": "Lakeview Middle (demo)"
   },
   {
    "id": "3f060111-d7eb-4a3e-b558-dcc7613f5fce",
    "name": "Riverbend Elementary (demo)"
   }
  ],
  "vehicles": [
   {
    "id": "7b43257a-de2c-4931-96e0-73fbecb1a15b",
    "label": "A1, School activity bus, 44 seats"
   },
   {
    "id": "63651bbe-6c02-412e-ad27-776c5427b11c",
    "label": "101, School bus, 71 seats"
   },
   {
    "id": "24b14831-2346-4fdf-8f66-635d0ffd5ff9",
    "label": "102, School bus, 71 seats"
   },
   {
    "id": "e770ebed-bd28-40dc-89ad-657529f3f32f",
    "label": "103, School bus, 20 seats"
   },
   {
    "id": "cff4cd88-2aa2-4280-a865-6922b22e6399",
    "label": "104, School bus, 47 seats"
   },
   {
    "id": "77280dab-6343-4cd6-bb5a-b9c78f2592e9",
    "label": "105, School bus, 71 seats"
   }
  ],
  "can_route": true
 },
 "tr_map": {
  "runs": [
   {
    "id": "093349e6-0ee7-45bc-b81b-eb8a7adcce05",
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
    "id": "dbe4fc1a-fee3-4144-8ac7-97204f838894",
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
    "id": "b429fdde-67d0-4a1e-947b-1c7262c98d7a",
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
    "id": "97353c06-3e5e-4cf7-8f69-41f17676638b",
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
    "id": "d2028bbf-9629-4b49-b57e-b632121cf303",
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
    "id": "6b1b2251-2cdc-4e9d-a99d-0706da0a69da",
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
    "id": "8878e7fd-0758-442a-bcff-864416b8408f",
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
    "id": "757cb4c6-3aa1-4a5d-b14a-f30ced8b48b1",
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
    "id": "c3c347f7-8235-4a80-80c6-611a86046ac8",
    "lat": 31.036,
    "lng": -96.996,
    "name": "Sample Creek Road at Mill",
    "runs": 4,
    "boarding": 16,
    "description": "Gravel pull-off on the east side"
   },
   {
    "id": "b871fa41-4b38-4808-bbef-7c0e51a695ad",
    "lat": 30.959,
    "lng": -97.012,
    "name": "Sample Depot Street at 9th",
    "runs": 2,
    "boarding": 8,
    "description": "Across from the feed store"
   },
   {
    "id": "bdf6bc42-b8cf-43a2-b048-e337d37a34a4",
    "lat": 31.024,
    "lng": -97.031,
    "name": "Sample Oak Street at 1st",
    "runs": 4,
    "boarding": 18,
    "description": "Corner by the mailbox cluster"
   },
   {
    "id": "9063429e-d745-4436-a081-f4a1b0f1c2dd",
    "lat": 31.021,
    "lng": -97.018,
    "name": "Sample Oak Street at 4th",
    "runs": 2,
    "boarding": 8,
    "description": "In front of the park gate"
   },
   {
    "id": "908bea07-8488-48c9-ab45-477a07661806",
    "lat": 30.967,
    "lng": -97.029,
    "name": "Sample Orchard Way",
    "runs": 4,
    "boarding": 8,
    "description": "Entrance to the apartments"
   },
   {
    "id": "94503f42-6be7-494d-97fc-46645cc409bc",
    "lat": 30.972,
    "lng": -96.959,
    "name": "Sample Prairie Lane at County Road 12",
    "runs": 4,
    "boarding": 8,
    "description": "By the green cattle gate"
   },
   {
    "id": "4f934386-7028-466c-9e64-ea7a61ad3ab4",
    "lat": 30.981,
    "lng": -96.973,
    "name": "Sample Prairie Lane at Elm",
    "runs": 4,
    "boarding": 8,
    "description": "Bus shelter"
   },
   {
    "id": "bd976582-b58b-4dde-9838-617db9b73d50",
    "lat": 31.058,
    "lng": -97.044,
    "name": "Sample Quarry Road at Farm Road 7",
    "runs": 4,
    "boarding": 16,
    "description": "Wide shoulder, north side"
   },
   {
    "id": "af7f3291-d217-499c-a6dc-bb0b0d5af00d",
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
    "id": "7158f314-da50-4704-b5a3-1cea730cb038",
    "lat": 30.988,
    "lng": -97.02,
    "name": "Central bus barn"
   },
   {
    "id": "abcfcac7-1fac-42c8-8c38-082e75dd6737",
    "lat": 31.031,
    "lng": -96.994,
    "name": "North lot"
   }
  ],
  "sample": true,
  "allowed": true,
  "history": [
   {
    "at": "2026-12-10T17:45:14.151215+00:00",
    "by": "Sam Whitfield",
    "id": "a95b535f-747c-472a-b208-91db850b70f4",
    "what": "stop",
    "label": "Moved Sample Ridge Court",
    "undone": false,
    "can_undo": true
   },
   {
    "at": "2026-10-02T18:03:14.151215+00:00",
    "by": "Sam Whitfield",
    "id": "e20c8885-12f8-47d3-89c9-a3a2560d5780",
    "what": "stop",
    "label": "Added Sample Ridge Court",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T18:01:14.151215+00:00",
    "by": "Sam Whitfield",
    "id": "40b97362-3fa8-416e-b341-83424e67fb1b",
    "what": "stop",
    "label": "Added Sample Quarry Road at Farm Road 7",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T17:59:14.151215+00:00",
    "by": "Sam Whitfield",
    "id": "b000b2c9-b052-4a42-a435-01fd3e285eaa",
    "what": "stop",
    "label": "Added Sample Prairie Lane at Elm",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T17:57:14.151215+00:00",
    "by": "Sam Whitfield",
    "id": "6093fa7b-d01e-4590-83b2-259614de083d",
    "what": "stop",
    "label": "Added Sample Prairie Lane at County Road 12",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T17:55:14.151215+00:00",
    "by": "Sam Whitfield",
    "id": "c0274b46-ea0b-42b2-9a75-8ae643f3af84",
    "what": "stop",
    "label": "Added Sample Orchard Way",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T17:53:14.151215+00:00",
    "by": "Sam Whitfield",
    "id": "f20eddba-398e-4bb6-ab30-5131fdbda6e9",
    "what": "stop",
    "label": "Added Sample Oak Street at 4th",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T17:51:14.151215+00:00",
    "by": "Sam Whitfield",
    "id": "fe11a697-e855-41f3-bc9c-f9051aa45588",
    "what": "stop",
    "label": "Added Sample Oak Street at 1st",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T17:49:14.151215+00:00",
    "by": "Sam Whitfield",
    "id": "1694c6aa-f19c-425e-aff7-139c0087c365",
    "what": "stop",
    "label": "Added Sample Depot Street at 9th",
    "undone": false,
    "can_undo": false
   },
   {
    "at": "2026-10-02T17:47:14.151215+00:00",
    "by": "Sam Whitfield",
    "id": "405eebde-361e-4efb-9cc9-278087dc3c4d",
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
  "id": "6b1b2251-2cdc-4e9d-a99d-0706da0a69da",
  "name": "Riverbend north, afternoon",
  "route": "Route 1, Riverbend north",
  "seats": 71,
  "stops": [
   {
    "at": "15:35",
    "seq": 1,
    "name": "Sample Creek Road at Mill",
    "stop": "c3c347f7-8235-4a80-80c6-611a86046ac8",
    "riders": 3,
    "description": "Gravel pull-off on the east side"
   },
   {
    "at": "15:41",
    "seq": 2,
    "name": "Sample Oak Street at 4th",
    "stop": "9063429e-d745-4436-a081-f4a1b0f1c2dd",
    "riders": 4,
    "description": "In front of the park gate"
   },
   {
    "at": "15:47",
    "seq": 3,
    "name": "Sample Oak Street at 1st",
    "stop": "bdf6bc42-b8cf-43a2-b048-e337d37a34a4",
    "riders": 4,
    "description": "Corner by the mailbox cluster"
   },
   {
    "at": "15:53",
    "seq": 4,
    "name": "Sample Quarry Road at Farm Road 7",
    "stop": "bd976582-b58b-4dde-9838-617db9b73d50",
    "riders": 3,
    "description": "Wide shoulder, north side"
   }
  ],
  "active": true,
  "campus": "3f060111-d7eb-4a3e-b558-dcc7613f5fce",
  "riders": 14,
  "allowed": true,
  "route_id": "cc9bbe5f-488a-4730-b691-ba6ade168129",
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
    "id": "7158f314-da50-4704-b5a3-1cea730cb038",
    "name": "Central bus barn"
   },
   {
    "id": "abcfcac7-1fac-42c8-8c38-082e75dd6737",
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
    "id": "9cb8eed9-d148-45d1-87f6-d1570907dec8",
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
     "driver": "9cb8eed9-d148-45d1-87f6-d1570907dec8",
     "absence": null,
     "cleared": true,
     "inactive": false,
     "none_required": false
    },
    "depot": "7158f314-da50-4704-b5a3-1cea730cb038",
    "route": "Route 2, Lakeview south",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000012",
    "status": "Active",
    "depot_name": "Central bus barn"
   },
   {
    "id": "424f280f-77ac-4333-b6a0-0cc4e06e438d",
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
     "driver": "424f280f-77ac-4333-b6a0-0cc4e06e438d",
     "absence": "Absent",
     "cleared": true,
     "inactive": false,
     "none_required": false
    },
    "depot": "abcfcac7-1fac-42c8-8c38-082e75dd6737",
    "route": "Route 3, Founders north",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000013",
    "status": "Active",
    "depot_name": "North lot"
   },
   {
    "id": "079c3260-25e5-4950-9001-2b7aa36e747c",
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
     "driver": "079c3260-25e5-4950-9001-2b7aa36e747c",
     "absence": null,
     "cleared": true,
     "inactive": false,
     "none_required": false
    },
    "depot": "7158f314-da50-4704-b5a3-1cea730cb038",
    "route": "Route 1, Riverbend north",
    "title": "Bus Driver",
    "person": "e2000000-0000-0000-0000-000000000011",
    "status": "Active",
    "depot_name": "Central bus barn"
   },
   {
    "id": "60d6e71c-fab8-481f-a9cf-dbb90d69eb9a",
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
     "driver": "60d6e71c-fab8-481f-a9cf-dbb90d69eb9a",
     "absence": null,
     "cleared": false,
     "inactive": true,
     "none_required": false
    },
    "depot": "7158f314-da50-4704-b5a3-1cea730cb038",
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
    "id": "7158f314-da50-4704-b5a3-1cea730cb038",
    "lat": 30.988,
    "lng": -97.02,
    "name": "Central bus barn",
    "active": true,
    "address": "100 Sample Yard Road (made up)",
    "vehicles": 4
   },
   {
    "id": "abcfcac7-1fac-42c8-8c38-082e75dd6737",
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
    "id": "eb055327-9ebc-474b-a031-15791aa32bea",
    "day": "2026-12-13",
    "kind": "Pre-trip",
    "items": "Tires and wheels: Left rear tread looks low (sample data)",
    "number": "103",
    "vehicle": "e770ebed-bd28-40dc-89ad-657529f3f32f",
    "critical": false,
    "work_order": "WO-1065",
    "work_order_status": "Open"
   }
  ],
  "sample": true,
  "allowed": true,
  "vehicles": [
   {
    "id": "7b43257a-de2c-4931-96e0-73fbecb1a15b",
    "kind": "School activity bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "abcfcac7-1fac-42c8-8c38-082e75dd6737",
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
    "id": "63651bbe-6c02-412e-ad27-776c5427b11c",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "7158f314-da50-4704-b5a3-1cea730cb038",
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
    "id": "24b14831-2346-4fdf-8f66-635d0ffd5ff9",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "7158f314-da50-4704-b5a3-1cea730cb038",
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
    "id": "e770ebed-bd28-40dc-89ad-657529f3f32f",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "abcfcac7-1fac-42c8-8c38-082e75dd6737",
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
    "id": "cff4cd88-2aa2-4280-a865-6922b22e6399",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": null,
    "depot": "7158f314-da50-4704-b5a3-1cea730cb038",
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
    "id": "77280dab-6343-4cd6-bb5a-b9c78f2592e9",
    "kind": "School bus",
    "make": "Sample Coach",
    "note": "In the shop: brakes (sample data)",
    "depot": "7158f314-da50-4704-b5a3-1cea730cb038",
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
    "id": "3664443c-8d84-43eb-9532-f27b2773f74e",
    "kind": "Pre-trip",
    "sort": 10,
    "label": "Brakes and air pressure",
    "active": true,
    "critical": true
   },
   {
    "id": "e36f771f-5078-46c2-929c-38b973c2a92e",
    "kind": "Pre-trip",
    "sort": 20,
    "label": "Lights, flashers and stop arm",
    "active": true,
    "critical": true
   },
   {
    "id": "8a7e5173-d341-4cd0-bac8-f0c2b7f5ae94",
    "kind": "Pre-trip",
    "sort": 30,
    "label": "Emergency exits open and the alarm sounds",
    "active": true,
    "critical": true
   },
   {
    "id": "070a2d0d-767e-4838-b6f1-3e1901ecfe63",
    "kind": "Pre-trip",
    "sort": 40,
    "label": "Tires and wheels",
    "active": true,
    "critical": false
   },
   {
    "id": "6cac3ae0-6d29-463b-8b47-c119d6e23d84",
    "kind": "Pre-trip",
    "sort": 50,
    "label": "Mirrors set and clean",
    "active": true,
    "critical": false
   },
   {
    "id": "6d25a718-a323-4105-b2a6-fbe8a1b69129",
    "kind": "Pre-trip",
    "sort": 60,
    "label": "First aid kit and fire extinguisher on board",
    "active": true,
    "critical": false
   },
   {
    "id": "848adeb1-fb24-4714-b848-4488c77827b4",
    "kind": "Post-trip",
    "sort": 10,
    "label": "Walked to the back: no one left on the bus",
    "active": true,
    "critical": true
   },
   {
    "id": "d99d1033-7107-4fa2-84f3-a944a481b59c",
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
    "id": "ad19aa57-63b9-4942-8aa8-2d6251ec7898",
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
    "policy": "669fdeaa-e7d7-46d2-b9d4-164dab5b9db5",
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
    "id": "bdbe92c3-0fb4-4356-a792-7c7c63fb844b",
    "lat": 30.972,
    "lng": -97.022,
    "name": "Founders High (demo)",
    "set_at": "2026-12-16T17:45:14.151215+00:00",
    "set_by": "Sam Whitfield",
    "source": "Transportation",
    "landmark": "Front door flagpole (made up for the demo)"
   },
   {
    "id": "a0b2f368-4564-4688-ab03-57d24da02431",
    "lat": 30.948,
    "lng": -97.024,
    "name": "Lakeview Middle (demo)",
    "set_at": "2026-12-16T17:45:14.151215+00:00",
    "set_by": "Sam Whitfield",
    "source": "Transportation",
    "landmark": "Bus loop entrance (made up for the demo)"
   },
   {
    "id": "3f060111-d7eb-4a3e-b558-dcc7613f5fce",
    "lat": 30.97,
    "lng": -97.002,
    "name": "Riverbend Elementary (demo)",
    "set_at": "2026-12-16T17:45:14.151215+00:00",
    "set_by": "Sam Whitfield",
    "source": "Transportation",
    "landmark": "Front door flagpole (made up for the demo)"
   }
  ],
  "policies": [
   {
    "id": "669fdeaa-e7d7-46d2-b9d4-164dab5b9db5",
    "mine": true,
    "areas": 1,
    "state": "Confirmed",
    "title": "Hazardous traffic areas (sample data)",
    "kept_at": "Made-up board meeting, item 7 (sample data)",
    "ended_on": null,
    "adopted_on": "2026-05-30",
    "recorded_at": "2026-06-04T17:45:14.151215+00:00",
    "recorded_by": "Sam Whitfield",
    "confirmed_at": "2026-06-09T17:45:14.151215+00:00",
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
    "rider": "29be02bb-35c0-4357-af84-b3466f4c9133",
    "since": "2026-11-26",
    "sample": true,
    "campus_name": "Riverbend Elementary (demo)"
   }
  ],
  "allowed": true,
  "all_runs": [
   {
    "id": "97353c06-3e5e-4cf7-8f69-41f17676638b",
    "aide": null,
    "name": "Founders north, afternoon"
   },
   {
    "id": "b429fdde-67d0-4a1e-947b-1c7262c98d7a",
    "aide": null,
    "name": "Founders north, morning"
   },
   {
    "id": "dbe4fc1a-fee3-4144-8ac7-97204f838894",
    "aide": null,
    "name": "Lakeview south, afternoon"
   },
   {
    "id": "093349e6-0ee7-45bc-b81b-eb8a7adcce05",
    "aide": null,
    "name": "Lakeview south, morning"
   },
   {
    "id": "6b1b2251-2cdc-4e9d-a99d-0706da0a69da",
    "aide": null,
    "name": "Riverbend north, afternoon"
   },
   {
    "id": "d2028bbf-9629-4b49-b57e-b632121cf303",
    "aide": "Mia Torres",
    "name": "Riverbend north, morning"
   },
   {
    "id": "757cb4c6-3aa1-4a5d-b14a-f30ced8b48b1",
    "aide": null,
    "name": "Riverbend south, afternoon"
   },
   {
    "id": "8878e7fd-0758-442a-bcff-864416b8408f",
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
    "id": "97353c06-3e5e-4cf7-8f69-41f17676638b",
    "bus": "103",
    "name": "Founders north, afternoon"
   },
   {
    "id": "b429fdde-67d0-4a1e-947b-1c7262c98d7a",
    "bus": "103",
    "name": "Founders north, morning"
   },
   {
    "id": "dbe4fc1a-fee3-4144-8ac7-97204f838894",
    "bus": "102",
    "name": "Lakeview south, afternoon"
   },
   {
    "id": "093349e6-0ee7-45bc-b81b-eb8a7adcce05",
    "bus": "102",
    "name": "Lakeview south, morning"
   },
   {
    "id": "6b1b2251-2cdc-4e9d-a99d-0706da0a69da",
    "bus": "101",
    "name": "Riverbend north, afternoon"
   },
   {
    "id": "d2028bbf-9629-4b49-b57e-b632121cf303",
    "bus": "101",
    "name": "Riverbend north, morning"
   },
   {
    "id": "757cb4c6-3aa1-4a5d-b14a-f30ced8b48b1",
    "bus": "104",
    "name": "Riverbend south, afternoon"
   },
   {
    "id": "8878e7fd-0758-442a-bcff-864416b8408f",
    "bus": "104",
    "name": "Riverbend south, morning"
   }
  ],
  "buses": [
   {
    "id": "63651bbe-6c02-412e-ad27-776c5427b11c",
    "number": "101"
   },
   {
    "id": "24b14831-2346-4fdf-8f66-635d0ffd5ff9",
    "number": "102"
   },
   {
    "id": "e770ebed-bd28-40dc-89ad-657529f3f32f",
    "number": "103"
   },
   {
    "id": "cff4cd88-2aa2-4280-a865-6922b22e6399",
    "number": "104"
   },
   {
    "id": "77280dab-6343-4cd6-bb5a-b9c78f2592e9",
    "number": "105"
   },
   {
    "id": "7b43257a-de2c-4931-96e0-73fbecb1a15b",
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
    "id": "ce48f698-699e-4f14-9c9b-25a0dcff40a0",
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
    "id": "943cd96f-1353-47a7-955c-7e2846647735",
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
    "id": "be3d4a3c-5c58-426c-9a03-86fa6caa7ad5",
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
    "route": "cc9bbe5f-488a-4730-b691-ba6ade168129",
    "active": true,
    "counts": [
     {
      "id": "acaf1aba-8b86-4b0b-8798-369126a29f82",
      "riders": 12,
      "counted_on": "2026-09-01"
     },
     {
      "id": "062a69d5-4ab3-47aa-88e6-5d3e23b55b63",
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
    "route": "89445d3d-9584-45d0-ba80-329a49067f06",
    "active": true,
    "counts": [
     {
      "id": "40100621-b1c0-4f7b-a029-dc5f555b9555",
      "riders": 14,
      "counted_on": "2026-09-01"
     },
     {
      "id": "f11ed4a3-bfca-4695-9479-979ffe1d1746",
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
    "route": "7355c300-9eee-43de-bef5-e3a1023057e4",
    "active": true,
    "counts": [
     {
      "id": "09c7b53e-68f9-4e13-b57f-7d605002ed8b",
      "riders": 19,
      "counted_on": "2026-09-01"
     },
     {
      "id": "e0718a7a-2443-4f68-8639-7addf591c808",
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
    "route": "ed912d63-ea64-4e60-98dc-e6de289e3a80",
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
    "id": "0fd8c440-c9a6-410a-a1ea-ca64dee7c50c",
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
     "id": "2300bf10-8381-4be2-9fcc-2f7338349156",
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
    "vehicle": "63651bbe-6c02-412e-ad27-776c5427b11c",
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
    "vehicle": "24b14831-2346-4fdf-8f66-635d0ffd5ff9",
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
    "vehicle": "e770ebed-bd28-40dc-89ad-657529f3f32f",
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
    "vehicle": "cff4cd88-2aa2-4280-a865-6922b22e6399",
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
    "vehicle": "77280dab-6343-4cd6-bb5a-b9c78f2592e9",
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
    "vehicle": "7b43257a-de2c-4931-96e0-73fbecb1a15b",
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
    "id": "5767a9b4-a95c-4fab-9d1d-8c8e488c244c",
    "basis": "Sample data: a made-up due date for the demo, not one the State set.",
    "state": "Confirmed",
    "due_on": "2026-12-30",
    "report": "Operations Report",
    "filed_by": null,
    "filed_on": null,
    "filed_note": null,
    "remind_days": 30,
    "confirmed_at": "2026-12-16T17:45:14.507261+00:00",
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
    "id": "ad19aa57-63b9-4942-8aa8-2d6251ec7898",
    "kind": "Hazardous traffic conditions",
    "name": "Sample Depot Street crossing",
    "counts": true,
    "policy": "Hazardous traffic areas (sample data)",
    "why_not": null
   }
  ],
  "rider": "8bab443d-f2fd-4265-8d7c-3d95f6f60090",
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
    "id": "ad19aa57-63b9-4942-8aa8-2d6251ec7898",
    "name": "Sample Depot Street crossing"
   },
   "note": "Crossing at Sample Depot Street (sample data)",
   "basis": null,
   "state": "Pause and confirm",
   "detail": null,
   "category": "Hazardous area",
   "distance": 1.3,
   "recorded_at": "2026-12-16T17:45:14.151215+00:00",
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
  "id": "626dca79-cc3c-42a6-a301-527313c478ea",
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
    "id": "413b1835-5c6e-4fef-912d-65973460ee0f",
    "name": "Ease the Riverbend north run",
    "note": "Moves its last morning stop to the south run (sample data)",
    "runs": 8,
    "state": "Dry run",
    "created_at": "2026-12-16T17:45:14.348427+00:00",
    "created_by": "Sam Whitfield",
    "planned_on": "2027-01-06",
    "published_runs": 0
   }
  ],
  "can_manage": true,
  "can_publish": true
 },
 "tr_scenario": {
  "id": "413b1835-5c6e-4fef-912d-65973460ee0f",
  "name": "Ease the Riverbend north run",
  "note": "Moves its last morning stop to the south run (sample data)",
  "open": true,
  "runs": [
   {
    "id": "eeb2af97-5bfc-4ea3-8a13-982d324a7944",
    "keep": true,
    "kind": "Same",
    "name": "Founders north, morning",
    "over": true,
    "tier": "ea60c917-5719-4c3e-9766-4e8e13b63dc3",
    "drive": "Not needed",
    "route": "7355c300-9eee-43de-bef5-e3a1023057e4",
    "seats": 20,
    "stops": [
     {
      "at": "06:40",
      "name": "Sample Quarry Road at Farm Road 7",
      "stop": "bd976582-b58b-4dde-9838-617db9b73d50",
      "riders": 5
     },
     {
      "at": "06:46",
      "name": "Sample Ridge Court",
      "stop": "af7f3291-d217-499c-a6dc-bb0b0d5af00d",
      "riders": 6
     },
     {
      "at": "06:52",
      "name": "Sample Creek Road at Mill",
      "stop": "c3c347f7-8235-4a80-80c6-611a86046ac8",
      "riders": 5
     },
     {
      "at": "06:58",
      "name": "Sample Oak Street at 1st",
      "stop": "bdf6bc42-b8cf-43a2-b048-e337d37a34a4",
      "riders": 5
     }
    ],
    "campus": "bdbe92c3-0fb4-4356-a792-7c7c63fb844b",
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
    "id": "1b10c076-4f61-4ede-8f94-c6f9128b3f9f",
    "keep": true,
    "kind": "Same",
    "name": "Founders north, afternoon",
    "over": true,
    "tier": "ea60c917-5719-4c3e-9766-4e8e13b63dc3",
    "drive": "Not needed",
    "route": "7355c300-9eee-43de-bef5-e3a1023057e4",
    "seats": 20,
    "stops": [
     {
      "at": "14:50",
      "name": "Sample Oak Street at 1st",
      "stop": "bdf6bc42-b8cf-43a2-b048-e337d37a34a4",
      "riders": 5
     },
     {
      "at": "14:56",
      "name": "Sample Creek Road at Mill",
      "stop": "c3c347f7-8235-4a80-80c6-611a86046ac8",
      "riders": 5
     },
     {
      "at": "15:02",
      "name": "Sample Ridge Court",
      "stop": "af7f3291-d217-499c-a6dc-bb0b0d5af00d",
      "riders": 6
     },
     {
      "at": "15:08",
      "name": "Sample Quarry Road at Farm Road 7",
      "stop": "bd976582-b58b-4dde-9838-617db9b73d50",
      "riders": 5
     }
    ],
    "campus": "bdbe92c3-0fb4-4356-a792-7c7c63fb844b",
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
    "id": "b96d0aae-7206-4a42-aab0-6e3f91484b7e",
    "keep": true,
    "kind": "Same",
    "name": "Lakeview south, morning",
    "over": false,
    "tier": "a148b636-315b-4c8a-aacd-dd407b80e0a1",
    "drive": "Not needed",
    "route": "89445d3d-9584-45d0-ba80-329a49067f06",
    "seats": 71,
    "stops": [
     {
      "at": "08:05",
      "name": "Sample Prairie Lane at County Road 12",
      "stop": "94503f42-6be7-494d-97fc-46645cc409bc",
      "riders": 4
     },
     {
      "at": "08:11",
      "name": "Sample Prairie Lane at Elm",
      "stop": "4f934386-7028-466c-9e64-ea7a61ad3ab4",
      "riders": 4
     },
     {
      "at": "08:17",
      "name": "Sample Depot Street at 9th",
      "stop": "b871fa41-4b38-4808-bbef-7c0e51a695ad",
      "riders": 4
     },
     {
      "at": "08:23",
      "name": "Sample Orchard Way",
      "stop": "908bea07-8488-48c9-ab45-477a07661806",
      "riders": 4
     }
    ],
    "campus": "a0b2f368-4564-4688-ab03-57d24da02431",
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
    "id": "3cfa3ec6-92a6-4ddd-bd0f-751da0b3309a",
    "keep": true,
    "kind": "Same",
    "name": "Lakeview south, afternoon",
    "over": false,
    "tier": "a148b636-315b-4c8a-aacd-dd407b80e0a1",
    "drive": "Not needed",
    "route": "89445d3d-9584-45d0-ba80-329a49067f06",
    "seats": 71,
    "stops": [
     {
      "at": "16:20",
      "name": "Sample Orchard Way",
      "stop": "908bea07-8488-48c9-ab45-477a07661806",
      "riders": 4
     },
     {
      "at": "16:26",
      "name": "Sample Depot Street at 9th",
      "stop": "b871fa41-4b38-4808-bbef-7c0e51a695ad",
      "riders": 4
     },
     {
      "at": "16:32",
      "name": "Sample Prairie Lane at Elm",
      "stop": "4f934386-7028-466c-9e64-ea7a61ad3ab4",
      "riders": 4
     },
     {
      "at": "16:38",
      "name": "Sample Prairie Lane at County Road 12",
      "stop": "94503f42-6be7-494d-97fc-46645cc409bc",
      "riders": 4
     }
    ],
    "campus": "a0b2f368-4564-4688-ab03-57d24da02431",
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
    "id": "5d97c9ca-516f-4522-9599-1fc27563839f",
    "keep": true,
    "kind": "Changed",
    "name": "Riverbend north, morning",
    "over": false,
    "tier": "2982cfb3-22f3-4d36-9894-bef843e3bf75",
    "drive": "Works",
    "route": "cc9bbe5f-488a-4730-b691-ba6ade168129",
    "seats": 71,
    "stops": [
     {
      "at": "07:20",
      "name": "Sample Quarry Road at Farm Road 7",
      "stop": "bd976582-b58b-4dde-9838-617db9b73d50",
      "riders": 3
     },
     {
      "at": "07:26",
      "name": "Sample Oak Street at 1st",
      "stop": "bdf6bc42-b8cf-43a2-b048-e337d37a34a4",
      "riders": 4
     },
     {
      "at": "07:32",
      "name": "Sample Oak Street at 4th",
      "stop": "9063429e-d745-4436-a081-f4a1b0f1c2dd",
      "riders": 4
     }
    ],
    "campus": "3f060111-d7eb-4a3e-b558-dcc7613f5fce",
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
    "id": "6e67e4ca-69b0-401b-ab9b-ed777df19e22",
    "keep": true,
    "kind": "Changed",
    "name": "Riverbend south, morning",
    "over": false,
    "tier": "2982cfb3-22f3-4d36-9894-bef843e3bf75",
    "drive": "Not driven",
    "route": "ed912d63-ea64-4e60-98dc-e6de289e3a80",
    "seats": 47,
    "stops": [
     {
      "at": "07:25",
      "name": "Sample Prairie Lane at County Road 12",
      "stop": "94503f42-6be7-494d-97fc-46645cc409bc",
      "riders": 0
     },
     {
      "at": "07:31",
      "name": "Sample Prairie Lane at Elm",
      "stop": "4f934386-7028-466c-9e64-ea7a61ad3ab4",
      "riders": 0
     },
     {
      "at": "07:37",
      "name": "Sample Orchard Way",
      "stop": "908bea07-8488-48c9-ab45-477a07661806",
      "riders": 0
     },
     {
      "at": "07:43",
      "name": "Sample Creek Road at Mill",
      "stop": "c3c347f7-8235-4a80-80c6-611a86046ac8",
      "riders": 3
     }
    ],
    "campus": "3f060111-d7eb-4a3e-b558-dcc7613f5fce",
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
    "id": "982995bb-5e19-4757-8eef-7903c86401b7",
    "keep": true,
    "kind": "Same",
    "name": "Riverbend north, afternoon",
    "over": false,
    "tier": "2982cfb3-22f3-4d36-9894-bef843e3bf75",
    "drive": "Not needed",
    "route": "cc9bbe5f-488a-4730-b691-ba6ade168129",
    "seats": 71,
    "stops": [
     {
      "at": "15:35",
      "name": "Sample Creek Road at Mill",
      "stop": "c3c347f7-8235-4a80-80c6-611a86046ac8",
      "riders": 3
     },
     {
      "at": "15:41",
      "name": "Sample Oak Street at 4th",
      "stop": "9063429e-d745-4436-a081-f4a1b0f1c2dd",
      "riders": 4
     },
     {
      "at": "15:47",
      "name": "Sample Oak Street at 1st",
      "stop": "bdf6bc42-b8cf-43a2-b048-e337d37a34a4",
      "riders": 4
     },
     {
      "at": "15:53",
      "name": "Sample Quarry Road at Farm Road 7",
      "stop": "bd976582-b58b-4dde-9838-617db9b73d50",
      "riders": 3
     }
    ],
    "campus": "3f060111-d7eb-4a3e-b558-dcc7613f5fce",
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
    "id": "e7341feb-ed17-4179-8362-08acf8ab2ecd",
    "keep": true,
    "kind": "Same",
    "name": "Riverbend south, afternoon",
    "over": false,
    "tier": "2982cfb3-22f3-4d36-9894-bef843e3bf75",
    "drive": "Not needed",
    "route": "ed912d63-ea64-4e60-98dc-e6de289e3a80",
    "seats": 47,
    "stops": [
     {
      "at": "15:35",
      "name": "Sample Orchard Way",
      "stop": "908bea07-8488-48c9-ab45-477a07661806",
      "riders": 0
     },
     {
      "at": "15:41",
      "name": "Sample Prairie Lane at Elm",
      "stop": "4f934386-7028-466c-9e64-ea7a61ad3ab4",
      "riders": 0
     },
     {
      "at": "15:47",
      "name": "Sample Prairie Lane at County Road 12",
      "stop": "94503f42-6be7-494d-97fc-46645cc409bc",
      "riders": 0
     }
    ],
    "campus": "3f060111-d7eb-4a3e-b558-dcc7613f5fce",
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
    "id": "c3c347f7-8235-4a80-80c6-611a86046ac8",
    "name": "Sample Creek Road at Mill",
    "placed": true
   },
   {
    "id": "b871fa41-4b38-4808-bbef-7c0e51a695ad",
    "name": "Sample Depot Street at 9th",
    "placed": true
   },
   {
    "id": "bdf6bc42-b8cf-43a2-b048-e337d37a34a4",
    "name": "Sample Oak Street at 1st",
    "placed": true
   },
   {
    "id": "9063429e-d745-4436-a081-f4a1b0f1c2dd",
    "name": "Sample Oak Street at 4th",
    "placed": true
   },
   {
    "id": "908bea07-8488-48c9-ab45-477a07661806",
    "name": "Sample Orchard Way",
    "placed": true
   },
   {
    "id": "94503f42-6be7-494d-97fc-46645cc409bc",
    "name": "Sample Prairie Lane at County Road 12",
    "placed": true
   },
   {
    "id": "4f934386-7028-466c-9e64-ea7a61ad3ab4",
    "name": "Sample Prairie Lane at Elm",
    "placed": true
   },
   {
    "id": "bd976582-b58b-4dde-9838-617db9b73d50",
    "name": "Sample Quarry Road at Farm Road 7",
    "placed": true
   },
   {
    "id": "af7f3291-d217-499c-a6dc-bb0b0d5af00d",
    "name": "Sample Ridge Court",
    "placed": true
   }
  ],
  "tiers": [
   {
    "id": "ea60c917-5719-4c3e-9766-4e8e13b63dc3",
    "name": "Tier 1, high school",
    "campuses": [
     "bdbe92c3-0fb4-4356-a792-7c7c63fb844b"
    ]
   },
   {
    "id": "2982cfb3-22f3-4d36-9894-bef843e3bf75",
    "name": "Tier 2, elementary",
    "campuses": [
     "3f060111-d7eb-4a3e-b558-dcc7613f5fce"
    ]
   },
   {
    "id": "a148b636-315b-4c8a-aacd-dd407b80e0a1",
    "name": "Tier 3, middle school",
    "campuses": [
     "a0b2f368-4564-4688-ab03-57d24da02431"
    ]
   }
  ],
  "routes": [
   {
    "id": "89445d3d-9584-45d0-ba80-329a49067f06",
    "name": "Route 2, Lakeview south",
    "label": "Route 2, Lakeview south, bus 102, 71 seats"
   },
   {
    "id": "7355c300-9eee-43de-bef5-e3a1023057e4",
    "name": "Route 3, Founders north",
    "label": "Route 3, Founders north, bus 103, 20 seats"
   },
   {
    "id": "cc9bbe5f-488a-4730-b691-ba6ade168129",
    "name": "Route 1, Riverbend north",
    "label": "Route 1, Riverbend north, bus 101, 71 seats"
   },
   {
    "id": "ed912d63-ea64-4e60-98dc-e6de289e3a80",
    "name": "Route 4, Riverbend south",
    "label": "Route 4, Riverbend south, bus 104, 47 seats"
   }
  ],
  "allowed": true,
  "drivers": [
   {
    "id": "9cb8eed9-d148-45d1-87f6-d1570907dec8",
    "name": "Devon Marsh"
   },
   {
    "id": "424f280f-77ac-4333-b6a0-0cc4e06e438d",
    "name": "Hana Kowalski"
   },
   {
    "id": "079c3260-25e5-4950-9001-2b7aa36e747c",
    "name": "Ruth Castillo"
   }
  ],
  "notices": [],
  "campuses": [
   {
    "id": "bdbe92c3-0fb4-4356-a792-7c7c63fb844b",
    "name": "Founders High (demo)"
   },
   {
    "id": "a0b2f368-4564-4688-ab03-57d24da02431",
    "name": "Lakeview Middle (demo)"
   },
   {
    "id": "3f060111-d7eb-4a3e-b558-dcc7613f5fce",
    "name": "Riverbend Elementary (demo)"
   }
  ],
  "copied_at": "2026-12-12T17:45:14.348427+00:00",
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
  "id": "413b1835-5c6e-4fef-912d-65973460ee0f",
  "name": "Ease the Riverbend north run",
  "state": "Dry run",
  "stages": [
   {
    "runs": 2,
    "campus": "bdbe92c3-0fb4-4356-a792-7c7c63fb844b",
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
    "campus": "a0b2f368-4564-4688-ab03-57d24da02431",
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
    "campus": "3f060111-d7eb-4a3e-b558-dcc7613f5fce",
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
   "campus": "3f060111-d7eb-4a3e-b558-dcc7613f5fce",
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
    "run": "b429fdde-67d0-4a1e-947b-1c7262c98d7a",
    "last": "06:58:00",
    "late": {
     "note": null,
     "cleared": true,
     "minutes": 12,
     "simulated": true,
     "acknowledged_by": null
    },
    "name": "Founders north, morning",
    "first": "06:40:00",
    "route": "Route 3, Founders north",
    "state": "Done",
    "campus": "Founders High (demo)",
    "direction": "To school",
    "last_seen": "2026-12-15T13:10:00+00:00",
    "minutes_late": null
   },
   {
    "bus": "101",
    "run": "d2028bbf-9629-4b49-b57e-b632121cf303",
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
    "run": "8878e7fd-0758-442a-bcff-864416b8408f",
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
    "run": "093349e6-0ee7-45bc-b81b-eb8a7adcce05",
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
    "run": "97353c06-3e5e-4cf7-8f69-41f17676638b",
    "last": "15:08:00",
    "late": null,
    "name": "Founders north, afternoon",
    "first": "14:50:00",
    "route": "Route 3, Founders north",
    "state": "Not started",
    "campus": "Founders High (demo)",
    "direction": "From school",
    "last_seen": "2026-12-15T13:10:00+00:00",
    "minutes_late": null
   },
   {
    "bus": "101",
    "run": "6b1b2251-2cdc-4e9d-a99d-0706da0a69da",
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
    "run": "757cb4c6-3aa1-4a5d-b14a-f30ced8b48b1",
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
    "run": "dbe4fc1a-fee3-4144-8ac7-97204f838894",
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
    "vehicle": "63651bbe-6c02-412e-ad27-776c5427b11c",
    "speed_mph": null
   },
   {
    "at": "2026-12-15T13:20:00+00:00",
    "bus": "104",
    "lat": 30.977333,
    "lng": -96.979333,
    "vehicle": "cff4cd88-2aa2-4280-a865-6922b22e6399",
    "speed_mph": null
   }
  ],
  "units": [
   {
    "bus": "101",
    "unit": null,
    "vehicle": "63651bbe-6c02-412e-ad27-776c5427b11c"
   },
   {
    "bus": "102",
    "unit": null,
    "vehicle": "24b14831-2346-4fdf-8f66-635d0ffd5ff9"
   },
   {
    "bus": "103",
    "unit": null,
    "vehicle": "e770ebed-bd28-40dc-89ad-657529f3f32f"
   },
   {
    "bus": "104",
    "unit": null,
    "vehicle": "cff4cd88-2aa2-4280-a865-6922b22e6399"
   },
   {
    "bus": "105",
    "unit": null,
    "vehicle": "77280dab-6343-4cd6-bb5a-b9c78f2592e9"
   },
   {
    "bus": "A1",
    "unit": null,
    "vehicle": "7b43257a-de2c-4931-96e0-73fbecb1a15b"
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
  "run": "b429fdde-67d0-4a1e-947b-1c7262c98d7a",
  "late": {
   "note": null,
   "minutes": 12,
   "simulated": true,
   "first_late_at": "2026-12-15T12:51:00+00:00",
   "acknowledged_by": null
  },
  "name": "Founders north, morning",
  "route": "Route 3, Founders north",
  "stops": [
   {
    "seq": 1,
    "stop": "Sample Quarry Road at Farm Road 7",
    "state": "Reached",
    "planned": "06:40",
    "reached": "06:52",
    "minutes_off": 12
   },
   {
    "seq": 2,
    "stop": "Sample Ridge Court",
    "state": "Reached",
    "planned": "06:46",
    "reached": "06:58",
    "minutes_off": 12
   },
   {
    "seq": 3,
    "stop": "Sample Creek Road at Mill",
    "state": "Reached",
    "planned": "06:52",
    "reached": "07:04",
    "minutes_off": 12
   },
   {
    "seq": 4,
    "stop": "Sample Oak Street at 1st",
    "state": "Reached",
    "planned": "06:58",
    "reached": "07:10",
    "minutes_off": 12
   }
  ],
  "allowed": true
 }
};
