// Recorded by scripts/energy-fixtures.mjs from the demo district. Do not edit by hand.
export const ENERGY = {
 "energy_command_center": {
  "use": [
   {
    "unit": "kWh",
    "last_30": 813570,
    "prior_30": 128708,
    "commodity": "electricity",
    "change_pct": null
   },
   {
    "unit": "gal",
    "last_30": 136908,
    "prior_30": 14566,
    "commodity": "water",
    "change_pct": null
   }
  ],
  "sites": [
   {
    "id": "5a0a731f-4493-4e02-b1fa-d97bcc1b4d94",
    "eui": 41.6,
    "name": "Main building",
    "open": 1,
    "label": "Founders High (demo)",
    "worst": 67,
    "kwh_30": 310326,
    "at_risk": 4427,
    "cost_12m": 349168,
    "floor_area": 310000,
    "cost_per_sqft": 1.13
   },
   {
    "id": "0f202f28-0829-4da5-86a7-96f0dbaedf5d",
    "eui": 41.7,
    "name": "Main building",
    "open": 1,
    "label": "Riverbend Elementary (demo)",
    "worst": 56,
    "kwh_30": 78267,
    "at_risk": 4234,
    "cost_12m": 94937,
    "floor_area": 78000,
    "cost_per_sqft": 1.22
   },
   {
    "id": "9086d77f-b09b-429e-ac52-8da6a5326417",
    "eui": 41.5,
    "name": "Main building",
    "open": 1,
    "label": "Cypress Creek Elementary (demo)",
    "worst": 45,
    "kwh_30": 73938,
    "at_risk": 1038,
    "cost_12m": 83135,
    "floor_area": 74000,
    "cost_per_sqft": 1.12
   },
   {
    "id": "bd60829c-0a87-4bc9-98b8-40e348f4bd64",
    "eui": 45.9,
    "name": "Main building",
    "open": 1,
    "label": "Oak Park Middle (demo)",
    "worst": 39,
    "kwh_30": 150325,
    "at_risk": 1375,
    "cost_12m": 149643,
    "floor_area": 136000,
    "cost_per_sqft": 1.1
   },
   {
    "id": "04f2c66b-b396-4b03-a0f6-3dad8ea34601",
    "eui": 35.1,
    "name": "Main building",
    "open": 1,
    "label": "Pecan Grove Elementary (demo)",
    "worst": 27,
    "kwh_30": 68475,
    "at_risk": 278,
    "cost_12m": 86182,
    "floor_area": 81000,
    "cost_per_sqft": 1.06
   },
   {
    "id": "1048244e-c6ca-4fb6-8651-406928887398",
    "eui": 38.7,
    "name": "Main building",
    "open": 1,
    "label": "Lakeview Middle (demo)",
    "worst": 4,
    "kwh_30": 132240,
    "at_risk": 0,
    "cost_12m": 157957,
    "floor_area": 142000,
    "cost_per_sqft": 1.11
   }
  ],
  "meters": {
   "total": 7,
   "interval": 7,
   "reporting": 6
  },
  "sample": true,
  "allowed": true,
  "can_run": true,
  "bills_30": {
   "flagged": 1,
   "received": 7,
   "estimated": 0
  },
  "can_work": true,
  "cost_12m": 921022.24,
  "closed_30": {
   "resolved": 0,
   "dismissed": 0
  },
  "exceptions": [
   {
    "id": "51a181a6-81cc-4a81-858f-d4d99157b6bb",
    "kind": "overnight",
    "site": "Founders High (demo)",
    "meter": "E-FHS",
    "title": "Overnight electricity use is up 160% at Founders High (demo)",
    "sample": true,
    "status": "Open",
    "evidence": {
     "rate": 0.11,
     "unit": "kWh",
     "nights": 7,
     "cost_is": "an estimate: extra use a night times this account's billed rate times 30",
     "normal_nightly": 837.9,
     "recent_nightly": 2179.3
    },
    "meter_id": "1d082e13-e4d2-421c-8f07-41b1920b7fc1",
    "priority": 67,
    "severity": "High",
    "confidence": 0.9,
    "first_seen": "2026-12-05T14:58:07.271096+00:00",
    "assigned_to": null,
    "description": "Between midnight and 4 a.m. this meter averaged 2179.3 kWh a night over the last week. Its normal over the four weeks before was 837.9.",
    "likely_cause": "Equipment left running overnight: a schedule override, a failed controller, or lighting left on.",
    "needs_approval": true,
    "est_monthly_cost": 4427,
    "agent_can_resolve": false,
    "recommended_action": "Check the building's overnight schedule and any overrides set in the last two weeks."
   },
   {
    "id": "d77df31e-d4c8-4d3e-a033-c703c97f9862",
    "kind": "bill_jump",
    "site": "Riverbend Elementary (demo)",
    "meter": "E-RBE",
    "title": "Bill for account TGE-106 is 56% above its usual cost",
    "sample": true,
    "status": "Open",
    "evidence": {
     "amount": 11792.79,
     "per_day": 393.09,
     "usual_per_day": 251.95,
     "bills_compared": 11,
     "estimated_read": false
    },
    "meter_id": "bd3f1cac-d3e4-449a-91b9-83653c614a36",
    "priority": 56,
    "severity": "Medium",
    "confidence": 0.8,
    "first_seen": "2026-12-05T14:58:07.271096+00:00",
    "assigned_to": null,
    "description": "The bill for Nov 1 to Nov 30 is $11,792.79, or $393.09 a day. Over the 11 bills before it this account averaged $251.95 a day.",
    "likely_cause": "More use, a higher rate, a demand charge, or a billing error. The bill audit (next phase) will say which.",
    "needs_approval": true,
    "est_monthly_cost": 4234,
    "agent_can_resolve": false,
    "recommended_action": "Review the bill before it is paid."
   },
   {
    "id": "13c6c196-b8dc-4af7-bc8e-de5d2b8cf5ac",
    "kind": "overnight",
    "site": "Cypress Creek Elementary (demo)",
    "meter": "E-CCE",
    "title": "Overnight electricity use is up 158% at Cypress Creek Elementary (demo)",
    "sample": true,
    "status": "Open",
    "evidence": {
     "rate": 0.11,
     "unit": "kWh",
     "nights": 7,
     "cost_is": "an estimate: extra use a night times this account's billed rate times 30",
     "normal_nightly": 199,
     "recent_nightly": 513.5
    },
    "meter_id": "68efe9de-ad86-4a3d-9338-18aa2f9f4432",
    "priority": 45,
    "severity": "High",
    "confidence": 0.9,
    "first_seen": "2026-12-05T14:58:07.271096+00:00",
    "assigned_to": null,
    "description": "Between midnight and 4 a.m. this meter averaged 513.5 kWh a night over the last week. Its normal over the four weeks before was 199.0.",
    "likely_cause": "Equipment left running overnight: a schedule override, a failed controller, or lighting left on.",
    "needs_approval": true,
    "est_monthly_cost": 1038,
    "agent_can_resolve": false,
    "recommended_action": "Check the building's overnight schedule and any overrides set in the last two weeks."
   },
   {
    "id": "d5d1f01e-8334-473a-8350-198795d14c1b",
    "kind": "weekend",
    "site": "Oak Park Middle (demo)",
    "meter": "E-OPM",
    "title": "Oak Park Middle (demo) uses 96% of a weekday's electricity on weekends",
    "sample": true,
    "status": "Open",
    "evidence": {
     "days": 6,
     "unit": "kWh",
     "cost_is": "an estimate: use above the district's limit times the billed rate times 8 weekend days a month",
     "weekday_daily": 5082,
     "weekend_daily": 4866
    },
    "meter_id": "9d0159e6-67e2-4d48-8b63-cab169c81480",
    "priority": 39,
    "severity": "Medium",
    "confidence": 0.7,
    "first_seen": "2026-12-05T14:58:07.271096+00:00",
    "assigned_to": null,
    "description": "On 6 weekend days in the last three weeks this meter averaged 4866 kWh a day, against 5082 on weekdays.",
    "likely_cause": "The building runs its occupied schedule on weekends, or an event schedule was never cleared.",
    "needs_approval": true,
    "est_monthly_cost": 1375,
    "agent_can_resolve": false,
    "recommended_action": "Compare the building's weekend schedule with what was actually booked there."
   },
   {
    "id": "7c1dd8be-7ed3-4ee3-ac0d-1a7867b74d52",
    "kind": "overnight",
    "site": "Pecan Grove Elementary (demo)",
    "meter": "W-PGE",
    "title": "Overnight water use is up 2147% at Pecan Grove Elementary (demo)",
    "sample": true,
    "status": "Open",
    "evidence": {
     "rate": 0.009,
     "unit": "gal",
     "nights": 7,
     "cost_is": "an estimate: extra use a night times this account's billed rate times 30",
     "normal_nightly": 48,
     "recent_nightly": 1078.4
    },
    "meter_id": "addb2249-aa72-4b90-9529-e6e750fb885b",
    "priority": 27,
    "severity": "High",
    "confidence": 0.9,
    "first_seen": "2026-12-05T14:58:07.271096+00:00",
    "assigned_to": null,
    "description": "Between midnight and 4 a.m. this meter averaged 1078.4 gal a night over the last week. Its normal over the four weeks before was 48.0.",
    "likely_cause": "A leak, a stuck valve, or irrigation running at night.",
    "needs_approval": true,
    "est_monthly_cost": 278,
    "agent_can_resolve": false,
    "recommended_action": "Send maintenance to check for running water after hours."
   },
   {
    "id": "944b96bf-26f9-416a-8c3f-7483222b7938",
    "kind": "missing_data",
    "site": "Lakeview Middle (demo)",
    "meter": "E-LMS",
    "title": "No data from meter E-LMS for 21 hours",
    "sample": true,
    "status": "Open",
    "evidence": {
     "hours_silent": 21,
     "last_reading": "2026-12-04T12:00:00-06:00"
    },
    "meter_id": "79656a11-ec15-4a46-a289-4a20f728bce6",
    "priority": 4,
    "severity": "Low",
    "confidence": 0.95,
    "first_seen": "2026-12-05T14:58:07.271096+00:00",
    "assigned_to": null,
    "description": "The last reading from meter E-LMS (Main electric service) arrived Dec 4 at 12:00 PM. Everything after that is missing, and nothing has been filled in.",
    "likely_cause": "The meter, its communication link, or the feed that delivers its data has stopped.",
    "needs_approval": true,
    "est_monthly_cost": null,
    "agent_can_resolve": false,
    "recommended_action": "Check the meter's data source. If the meter was replaced, record the replacement."
   }
  ],
  "floor_area": 821000,
  "peak_demand": {
   "at": "2026-12-01T17:00:00+00:00",
   "value": 1024
  },
  "cost_prior_12m": null,
  "cost_by_commodity": [
   {
    "cost": 914650,
    "commodity": "electricity"
   },
   {
    "cost": 6372,
    "commodity": "water"
   }
  ],
  "est_monthly_at_risk": 11352
 },
 "energy_accounts_overview": {
  "bills": [
   {
    "id": "87cc2598-c36f-4183-bc2a-6bbfcc33fc3f",
    "usage": 68635,
    "amount": 7549.85,
    "demand": 230,
    "due_on": "2026-12-21",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-11-30",
    "period_start": "2026-11-01",
    "account_number": "TGE-101",
    "estimated_read": false,
    "invoice_number": "TGE-CCE-2611"
   },
   {
    "id": "8f2bbb12-02a2-48ee-985b-3705d19b1ad8",
    "usage": 288265,
    "amount": 31709.15,
    "demand": 966,
    "due_on": "2026-12-21",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-11-30",
    "period_start": "2026-11-01",
    "account_number": "TGE-102",
    "estimated_read": false,
    "invoice_number": "TGE-FHS-2611"
   },
   {
    "id": "9b2211b2-f19b-40d3-a56c-f6d6b0aba164",
    "usage": 130406,
    "amount": 14344.66,
    "demand": 437,
    "due_on": "2026-12-21",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-11-30",
    "period_start": "2026-11-01",
    "account_number": "TGE-103",
    "estimated_read": false,
    "invoice_number": "TGE-LMS-2611"
   },
   {
    "id": "0eacec5a-6fff-4c8f-b248-db1de47b86b2",
    "usage": 123542,
    "amount": 13589.62,
    "demand": 414,
    "due_on": "2026-12-21",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-11-30",
    "period_start": "2026-11-01",
    "account_number": "TGE-104",
    "estimated_read": false,
    "invoice_number": "TGE-OPM-2611"
   },
   {
    "id": "b5d74049-c2a0-4106-a426-2b692e4df6e1",
    "usage": 65889,
    "amount": 7247.79,
    "demand": 221,
    "due_on": "2026-12-21",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-11-30",
    "period_start": "2026-11-01",
    "account_number": "TGE-105",
    "estimated_read": false,
    "invoice_number": "TGE-PGE-2611"
   },
   {
    "id": "5cbc9ee7-6979-4324-a197-378c0018b1b2",
    "usage": 75498,
    "amount": 11792.79,
    "demand": 253,
    "due_on": "2026-12-21",
    "source": "simulated",
    "status": "Flagged",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-11-30",
    "period_start": "2026-11-01",
    "account_number": "TGE-106",
    "estimated_read": false,
    "invoice_number": "TGE-RBE-2611"
   },
   {
    "id": "ea317a07-552f-4288-a422-bcfa860f1669",
    "usage": 118000,
    "amount": 1062,
    "demand": null,
    "due_on": "2026-12-17",
    "source": "simulated",
    "status": "Received",
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "period_end": "2026-11-27",
    "period_start": "2026-10-29",
    "account_number": "DCW-2207",
    "estimated_read": false,
    "invoice_number": "DCW-2611"
   },
   {
    "id": "c05875be-99f6-4491-ac11-4154ac1dbf41",
    "usage": 72780,
    "amount": 8005.8,
    "demand": 230,
    "due_on": "2026-11-21",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-10-31",
    "period_start": "2026-10-02",
    "account_number": "TGE-101",
    "estimated_read": false,
    "invoice_number": "TGE-CCE-2610"
   },
   {
    "id": "646df7d6-413f-4cfa-b32e-1af3912c0da7",
    "usage": 305675,
    "amount": 33624.25,
    "demand": 966,
    "due_on": "2026-11-21",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-10-31",
    "period_start": "2026-10-02",
    "account_number": "TGE-102",
    "estimated_read": false,
    "invoice_number": "TGE-FHS-2610"
   },
   {
    "id": "51b6d7dc-9c80-4c91-abeb-691477f74169",
    "usage": 138281,
    "amount": 15210.91,
    "demand": 437,
    "due_on": "2026-11-21",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-10-31",
    "period_start": "2026-10-02",
    "account_number": "TGE-103",
    "estimated_read": false,
    "invoice_number": "TGE-LMS-2610"
   },
   {
    "id": "116fedbf-d5c0-4242-9137-f1079c555c0f",
    "usage": 131003,
    "amount": 14410.33,
    "demand": 414,
    "due_on": "2026-11-21",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-10-31",
    "period_start": "2026-10-02",
    "account_number": "TGE-104",
    "estimated_read": false,
    "invoice_number": "TGE-OPM-2610"
   },
   {
    "id": "d390ff72-a1d7-42f3-a35c-bcff103502cf",
    "usage": 69868,
    "amount": 7685.48,
    "demand": 221,
    "due_on": "2026-11-21",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-10-31",
    "period_start": "2026-10-02",
    "account_number": "TGE-105",
    "estimated_read": false,
    "invoice_number": "TGE-PGE-2610"
   },
   {
    "id": "23c429c2-00fc-4adc-904c-e32f6dd509bb",
    "usage": 80058,
    "amount": 8806.38,
    "demand": 253,
    "due_on": "2026-11-21",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-10-31",
    "period_start": "2026-10-02",
    "account_number": "TGE-106",
    "estimated_read": false,
    "invoice_number": "TGE-RBE-2610"
   },
   {
    "id": "f9fd847e-767c-46cc-b8f0-099d6ce93a9d",
    "usage": 118000,
    "amount": 1062,
    "demand": null,
    "due_on": "2026-11-17",
    "source": "simulated",
    "status": "Received",
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "period_end": "2026-10-28",
    "period_start": "2026-09-29",
    "account_number": "DCW-2207",
    "estimated_read": false,
    "invoice_number": "DCW-2610"
   },
   {
    "id": "8fa79e3d-6ba6-4ec1-9f06-04d10e6a6902",
    "usage": 74339,
    "amount": 8177.29,
    "demand": 230,
    "due_on": "2026-10-22",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-10-01",
    "period_start": "2026-09-02",
    "account_number": "TGE-101",
    "estimated_read": false,
    "invoice_number": "TGE-CCE-2610"
   },
   {
    "id": "e47653bc-4491-494b-8641-b24dcd3a69c6",
    "usage": 312225,
    "amount": 34344.75,
    "demand": 966,
    "due_on": "2026-10-22",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-10-01",
    "period_start": "2026-09-02",
    "account_number": "TGE-102",
    "estimated_read": false,
    "invoice_number": "TGE-FHS-2610"
   },
   {
    "id": "e1fbb8d2-6cdc-4f1e-ac49-dfe04ddc0356",
    "usage": 141245,
    "amount": 15536.95,
    "demand": 437,
    "due_on": "2026-10-22",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-10-01",
    "period_start": "2026-09-02",
    "account_number": "TGE-103",
    "estimated_read": false,
    "invoice_number": "TGE-LMS-2610"
   },
   {
    "id": "54c8acc2-725a-4c90-82f9-3be4aa44bb75",
    "usage": 133811,
    "amount": 14719.21,
    "demand": 414,
    "due_on": "2026-10-22",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-10-01",
    "period_start": "2026-09-02",
    "account_number": "TGE-104",
    "estimated_read": false,
    "invoice_number": "TGE-OPM-2610"
   },
   {
    "id": "d4b24c0e-a20c-4082-b855-70be2c04de0e",
    "usage": 71366,
    "amount": 7850.26,
    "demand": 221,
    "due_on": "2026-10-22",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-10-01",
    "period_start": "2026-09-02",
    "account_number": "TGE-105",
    "estimated_read": false,
    "invoice_number": "TGE-PGE-2610"
   },
   {
    "id": "e0a8fabe-8cc9-44f3-b4bd-b7dcf237168c",
    "usage": 81773,
    "amount": 8995.03,
    "demand": 253,
    "due_on": "2026-10-22",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-10-01",
    "period_start": "2026-09-02",
    "account_number": "TGE-106",
    "estimated_read": false,
    "invoice_number": "TGE-RBE-2610"
   },
   {
    "id": "3beca7fc-8d36-432d-8900-ceb6a0b7b81a",
    "usage": 118000,
    "amount": 1062,
    "demand": null,
    "due_on": "2026-10-18",
    "source": "simulated",
    "status": "Received",
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "period_end": "2026-09-28",
    "period_start": "2026-08-30",
    "account_number": "DCW-2207",
    "estimated_read": false,
    "invoice_number": "DCW-2609"
   },
   {
    "id": "777e7033-1e74-4d95-af25-de7e928a48a0",
    "usage": 72901,
    "amount": 8019.11,
    "demand": 230,
    "due_on": "2026-09-22",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-09-01",
    "period_start": "2026-08-03",
    "account_number": "TGE-101",
    "estimated_read": false,
    "invoice_number": "TGE-CCE-2609"
   },
   {
    "id": "4c4fa7bb-fa92-45e6-aecc-757674c74a08",
    "usage": 306186,
    "amount": 33680.46,
    "demand": 966,
    "due_on": "2026-09-22",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-09-01",
    "period_start": "2026-08-03",
    "account_number": "TGE-102",
    "estimated_read": false,
    "invoice_number": "TGE-FHS-2609"
   },
   {
    "id": "b85d9dc8-16ec-4ff7-96fd-f2b954cff1c4",
    "usage": 138513,
    "amount": 15236.43,
    "demand": 437,
    "due_on": "2026-09-22",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-09-01",
    "period_start": "2026-08-03",
    "account_number": "TGE-103",
    "estimated_read": false,
    "invoice_number": "TGE-LMS-2609"
   },
   {
    "id": "bce0dc20-6dcf-4e76-9440-ef2c220fb043",
    "usage": 131222,
    "amount": 14434.42,
    "demand": 414,
    "due_on": "2026-09-22",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-09-01",
    "period_start": "2026-08-03",
    "account_number": "TGE-104",
    "estimated_read": false,
    "invoice_number": "TGE-OPM-2609"
   },
   {
    "id": "1e7096bb-e60e-4f5a-a0e5-20af2f18a3ef",
    "usage": 69985,
    "amount": 7698.35,
    "demand": 221,
    "due_on": "2026-09-22",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-09-01",
    "period_start": "2026-08-03",
    "account_number": "TGE-105",
    "estimated_read": false,
    "invoice_number": "TGE-PGE-2609"
   },
   {
    "id": "82377edb-7ee8-46b6-b631-173b04246d66",
    "usage": 80191,
    "amount": 8821.01,
    "demand": 253,
    "due_on": "2026-09-22",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-09-01",
    "period_start": "2026-08-03",
    "account_number": "TGE-106",
    "estimated_read": false,
    "invoice_number": "TGE-RBE-2609"
   },
   {
    "id": "1973f8f8-bfa1-4eef-83e9-b2550d0fea01",
    "usage": 118000,
    "amount": 1062,
    "demand": null,
    "due_on": "2026-09-18",
    "source": "simulated",
    "status": "Received",
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "period_end": "2026-08-29",
    "period_start": "2026-07-31",
    "account_number": "DCW-2207",
    "estimated_read": false,
    "invoice_number": "DCW-2608"
   },
   {
    "id": "ac2b4fb1-a11a-48b3-81aa-8f29e47c8fb6",
    "usage": 68846,
    "amount": 7573.06,
    "demand": 230,
    "due_on": "2026-08-23",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-08-02",
    "period_start": "2026-07-04",
    "account_number": "TGE-101",
    "estimated_read": false,
    "invoice_number": "TGE-CCE-2608"
   },
   {
    "id": "757b1ab5-f1cf-4890-8246-9ee108bb9d1c",
    "usage": 289152,
    "amount": 31806.72,
    "demand": 966,
    "due_on": "2026-08-23",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-08-02",
    "period_start": "2026-07-04",
    "account_number": "TGE-102",
    "estimated_read": false,
    "invoice_number": "TGE-FHS-2608"
   },
   {
    "id": "a5cfc3e4-47ef-4a9e-81ba-2488d53672ab",
    "usage": 130807,
    "amount": 14388.77,
    "demand": 437,
    "due_on": "2026-08-23",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-08-02",
    "period_start": "2026-07-04",
    "account_number": "TGE-103",
    "estimated_read": false,
    "invoice_number": "TGE-LMS-2608"
   },
   {
    "id": "77e1fe69-61c8-4a4c-953b-58901cda037f",
    "usage": 123922,
    "amount": 13631.42,
    "demand": 414,
    "due_on": "2026-08-23",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-08-02",
    "period_start": "2026-07-04",
    "account_number": "TGE-104",
    "estimated_read": false,
    "invoice_number": "TGE-OPM-2608"
   },
   {
    "id": "8705fc95-9e05-496b-8cd6-2712bacffa41",
    "usage": 66092,
    "amount": 7270.12,
    "demand": 221,
    "due_on": "2026-08-23",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-08-02",
    "period_start": "2026-07-04",
    "account_number": "TGE-105",
    "estimated_read": false,
    "invoice_number": "TGE-PGE-2608"
   },
   {
    "id": "ab9ab050-ca43-41b8-9465-38e229324bae",
    "usage": 75730,
    "amount": 8330.3,
    "demand": 253,
    "due_on": "2026-08-23",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-08-02",
    "period_start": "2026-07-04",
    "account_number": "TGE-106",
    "estimated_read": false,
    "invoice_number": "TGE-RBE-2608"
   },
   {
    "id": "da022830-168c-468e-9e80-519077c02788",
    "usage": 118000,
    "amount": 1062,
    "demand": null,
    "due_on": "2026-08-19",
    "source": "simulated",
    "status": "Received",
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "period_end": "2026-07-30",
    "period_start": "2026-07-01",
    "account_number": "DCW-2207",
    "estimated_read": false,
    "invoice_number": "DCW-2607"
   },
   {
    "id": "dee8d502-bd22-4774-9736-4ac5b0d455eb",
    "usage": 63245,
    "amount": 6956.95,
    "demand": 230,
    "due_on": "2026-07-24",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-07-03",
    "period_start": "2026-06-04",
    "account_number": "TGE-101",
    "estimated_read": false,
    "invoice_number": "TGE-CCE-2607"
   },
   {
    "id": "5bf7e97a-88d9-4859-961d-883369f483e6",
    "usage": 265628,
    "amount": 29219.08,
    "demand": 966,
    "due_on": "2026-07-24",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-07-03",
    "period_start": "2026-06-04",
    "account_number": "TGE-102",
    "estimated_read": false,
    "invoice_number": "TGE-FHS-2607"
   },
   {
    "id": "4195c833-9e3f-4ac8-8984-bd4cfd21484d",
    "usage": 120165,
    "amount": 13218.15,
    "demand": 437,
    "due_on": "2026-07-24",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-07-03",
    "period_start": "2026-06-04",
    "account_number": "TGE-103",
    "estimated_read": false,
    "invoice_number": "TGE-LMS-2607"
   },
   {
    "id": "4e6b4503-c229-489e-8ae4-d300ca6350a6",
    "usage": 113841,
    "amount": 12522.51,
    "demand": 414,
    "due_on": "2026-07-24",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-07-03",
    "period_start": "2026-06-04",
    "account_number": "TGE-104",
    "estimated_read": false,
    "invoice_number": "TGE-OPM-2607"
   },
   {
    "id": "4a84fe20-8c59-4444-bde8-c2561f063dbe",
    "usage": 60715,
    "amount": 6678.65,
    "demand": 221,
    "due_on": "2026-07-24",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-07-03",
    "period_start": "2026-06-04",
    "account_number": "TGE-105",
    "estimated_read": false,
    "invoice_number": "TGE-PGE-2607"
   },
   {
    "id": "a375e153-3d2d-445a-866e-bdfe131001a5",
    "usage": 69569,
    "amount": 7652.59,
    "demand": 253,
    "due_on": "2026-07-24",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-07-03",
    "period_start": "2026-06-04",
    "account_number": "TGE-106",
    "estimated_read": false,
    "invoice_number": "TGE-RBE-2607"
   },
   {
    "id": "fcc82e1a-2e52-4161-9c22-75b435293ff3",
    "usage": 118000,
    "amount": 1062,
    "demand": null,
    "due_on": "2026-07-20",
    "source": "simulated",
    "status": "Received",
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "period_end": "2026-06-30",
    "period_start": "2026-06-01",
    "account_number": "DCW-2207",
    "estimated_read": false,
    "invoice_number": "DCW-2606"
   },
   {
    "id": "5d2a5ca1-e372-4670-98e0-8c494a2f985c",
    "usage": 57579,
    "amount": 6333.69,
    "demand": 230,
    "due_on": "2026-06-24",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-06-03",
    "period_start": "2026-05-05",
    "account_number": "TGE-101",
    "estimated_read": false,
    "invoice_number": "TGE-CCE-2606"
   },
   {
    "id": "27ea22c8-ee70-4ca5-8694-95f6b99bc5bf",
    "usage": 241833,
    "amount": 26601.63,
    "demand": 966,
    "due_on": "2026-06-24",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-06-03",
    "period_start": "2026-05-05",
    "account_number": "TGE-102",
    "estimated_read": false,
    "invoice_number": "TGE-FHS-2606"
   },
   {
    "id": "76c3985e-a9dd-4b21-8f3e-485309556862",
    "usage": 109400,
    "amount": 12034,
    "demand": 437,
    "due_on": "2026-06-24",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-06-03",
    "period_start": "2026-05-05",
    "account_number": "TGE-103",
    "estimated_read": false,
    "invoice_number": "TGE-LMS-2606"
   },
   {
    "id": "73aed678-e18e-4682-b115-a45b5c501b07",
    "usage": 103643,
    "amount": 11400.73,
    "demand": 414,
    "due_on": "2026-06-24",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-06-03",
    "period_start": "2026-05-05",
    "account_number": "TGE-104",
    "estimated_read": false,
    "invoice_number": "TGE-OPM-2606"
   },
   {
    "id": "f8bdb8d2-1930-4bac-958b-729d96c9f231",
    "usage": 55276,
    "amount": 6080.36,
    "demand": 221,
    "due_on": "2026-06-24",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-06-03",
    "period_start": "2026-05-05",
    "account_number": "TGE-105",
    "estimated_read": false,
    "invoice_number": "TGE-PGE-2606"
   },
   {
    "id": "6953fce3-d732-48b6-9949-4941b5f781a6",
    "usage": 63337,
    "amount": 6967.07,
    "demand": 253,
    "due_on": "2026-06-24",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-06-03",
    "period_start": "2026-05-05",
    "account_number": "TGE-106",
    "estimated_read": false,
    "invoice_number": "TGE-RBE-2606"
   }
  ],
  "sites": [
   {
    "id": "9086d77f-b09b-429e-ac52-8da6a5326417",
    "name": "Main building",
    "campus": "Cypress Creek Elementary (demo)",
    "students": 540,
    "floor_area": 74000,
    "year_built": 1987,
    "location_key": "CCE"
   },
   {
    "id": "5a0a731f-4493-4e02-b1fa-d97bcc1b4d94",
    "name": "Main building",
    "campus": "Founders High (demo)",
    "students": 2400,
    "floor_area": 310000,
    "year_built": 2012,
    "location_key": "FHS"
   },
   {
    "id": "1048244e-c6ca-4fb6-8651-406928887398",
    "name": "Main building",
    "campus": "Lakeview Middle (demo)",
    "students": 980,
    "floor_area": 142000,
    "year_built": 2006,
    "location_key": "LMS"
   },
   {
    "id": "bd60829c-0a87-4bc9-98b8-40e348f4bd64",
    "name": "Main building",
    "campus": "Oak Park Middle (demo)",
    "students": 890,
    "floor_area": 136000,
    "year_built": 2001,
    "location_key": "OPM"
   },
   {
    "id": "04f2c66b-b396-4b03-a0f6-3dad8ea34601",
    "name": "Main building",
    "campus": "Pecan Grove Elementary (demo)",
    "students": 650,
    "floor_area": 81000,
    "year_built": 2016,
    "location_key": "PGE"
   },
   {
    "id": "0f202f28-0829-4da5-86a7-96f0dbaedf5d",
    "name": "Main building",
    "campus": "Riverbend Elementary (demo)",
    "students": 610,
    "floor_area": 78000,
    "year_built": 1998,
    "location_key": "RBE"
   }
  ],
  "allowed": true,
  "accounts": [
   {
    "id": "38c0662e-3fad-4367-8377-0530d9177afe",
    "rate": 0.009,
    "meters": [
     {
      "id": "addb2249-aa72-4b90-9529-e6e750fb885b",
      "name": "Domestic water",
      "unit": "gal",
      "under": null,
      "serves": [
       {
        "site": "Main building",
        "share": 1
       }
      ],
      "source": "simulated",
      "multiplier": 1,
      "last_reading": "2026-12-05T13:00:00+00:00",
      "meter_number": "W-PGE",
      "interval_minutes": 60
     }
    ],
    "status": "Active",
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "last_bill": "2026-11-27",
    "rate_name": null,
    "cycle_days": 30,
    "account_number": "DCW-2207",
    "ledger_account": null,
    "service_address": "PGE campus (demo)"
   },
   {
    "id": "09458031-1d0a-443f-a071-190d72377d8b",
    "rate": 0.11,
    "meters": [
     {
      "id": "68efe9de-ad86-4a3d-9338-18aa2f9f4432",
      "name": "Main electric service",
      "unit": "kWh",
      "under": null,
      "serves": [
       {
        "site": "Main building",
        "share": 1
       }
      ],
      "source": "simulated",
      "multiplier": 1,
      "last_reading": "2026-12-05T13:00:00+00:00",
      "meter_number": "E-CCE",
      "interval_minutes": 60
     }
    ],
    "status": "Active",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "last_bill": "2026-11-30",
    "rate_name": "Large general service (demo)",
    "cycle_days": 30,
    "account_number": "TGE-101",
    "ledger_account": null,
    "service_address": "CCE campus (demo)"
   },
   {
    "id": "03a0b1af-d809-46e0-81c8-44bfd33111b9",
    "rate": 0.11,
    "meters": [
     {
      "id": "1d082e13-e4d2-421c-8f07-41b1920b7fc1",
      "name": "Main electric service",
      "unit": "kWh",
      "under": null,
      "serves": [
       {
        "site": "Main building",
        "share": 1
       }
      ],
      "source": "simulated",
      "multiplier": 1,
      "last_reading": "2026-12-05T13:00:00+00:00",
      "meter_number": "E-FHS",
      "interval_minutes": 60
     }
    ],
    "status": "Active",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "last_bill": "2026-11-30",
    "rate_name": "Large general service (demo)",
    "cycle_days": 30,
    "account_number": "TGE-102",
    "ledger_account": null,
    "service_address": "FHS campus (demo)"
   },
   {
    "id": "1ed32ce3-0422-4789-b87d-c12cbab05038",
    "rate": 0.11,
    "meters": [
     {
      "id": "79656a11-ec15-4a46-a289-4a20f728bce6",
      "name": "Main electric service",
      "unit": "kWh",
      "under": null,
      "serves": [
       {
        "site": "Main building",
        "share": 1
       }
      ],
      "source": "simulated",
      "multiplier": 1,
      "last_reading": "2026-12-04T18:00:00+00:00",
      "meter_number": "E-LMS",
      "interval_minutes": 60
     }
    ],
    "status": "Active",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "last_bill": "2026-11-30",
    "rate_name": "Large general service (demo)",
    "cycle_days": 30,
    "account_number": "TGE-103",
    "ledger_account": null,
    "service_address": "LMS campus (demo)"
   },
   {
    "id": "fe7a4829-4ce9-4672-81cc-5fa406a67270",
    "rate": 0.11,
    "meters": [
     {
      "id": "9d0159e6-67e2-4d48-8b63-cab169c81480",
      "name": "Main electric service",
      "unit": "kWh",
      "under": null,
      "serves": [
       {
        "site": "Main building",
        "share": 1
       }
      ],
      "source": "simulated",
      "multiplier": 1,
      "last_reading": "2026-12-05T13:00:00+00:00",
      "meter_number": "E-OPM",
      "interval_minutes": 60
     }
    ],
    "status": "Active",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "last_bill": "2026-11-30",
    "rate_name": "Large general service (demo)",
    "cycle_days": 30,
    "account_number": "TGE-104",
    "ledger_account": null,
    "service_address": "OPM campus (demo)"
   },
   {
    "id": "a58c20aa-4ae3-46e6-a934-c010a46fc329",
    "rate": 0.11,
    "meters": [
     {
      "id": "de480aa8-01f6-4e91-9093-aaae0fe77b34",
      "name": "Main electric service",
      "unit": "kWh",
      "under": null,
      "serves": [
       {
        "site": "Main building",
        "share": 1
       }
      ],
      "source": "simulated",
      "multiplier": 1,
      "last_reading": "2026-12-05T13:00:00+00:00",
      "meter_number": "E-PGE",
      "interval_minutes": 60
     }
    ],
    "status": "Active",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "last_bill": "2026-11-30",
    "rate_name": "Large general service (demo)",
    "cycle_days": 30,
    "account_number": "TGE-105",
    "ledger_account": null,
    "service_address": "PGE campus (demo)"
   },
   {
    "id": "965a5d05-d8dd-4862-bd44-73bebf8f1d9c",
    "rate": 0.1142,
    "meters": [
     {
      "id": "bd3f1cac-d3e4-449a-91b9-83653c614a36",
      "name": "Main electric service",
      "unit": "kWh",
      "under": null,
      "serves": [
       {
        "site": "Main building",
        "share": 1
       }
      ],
      "source": "simulated",
      "multiplier": 1,
      "last_reading": "2026-12-05T13:00:00+00:00",
      "meter_number": "E-RBE",
      "interval_minutes": 60
     }
    ],
    "status": "Active",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "last_bill": "2026-11-30",
    "rate_name": "Large general service (demo)",
    "cycle_days": 30,
    "account_number": "TGE-106",
    "ledger_account": null,
    "service_address": "RBE campus (demo)"
   }
  ],
  "can_enter": true,
  "can_setup": true,
  "locations": [
   {
    "key": "WH-MAIN",
    "name": "Central warehouse (demo)"
   },
   {
    "key": "CCE",
    "name": "Cypress Creek Elementary (demo)"
   },
   {
    "key": "FHS",
    "name": "Founders High (demo)"
   },
   {
    "key": "LMS",
    "name": "Lakeview Middle (demo)"
   },
   {
    "key": "OPM",
    "name": "Oak Park Middle (demo)"
   },
   {
    "key": "PGE",
    "name": "Pecan Grove Elementary (demo)"
   },
   {
    "key": "RBE",
    "name": "Riverbend Elementary (demo)"
   },
   {
    "key": "IT-DEPOT",
    "name": "Technology depot (demo)"
   }
  ],
  "providers": [
   {
    "id": "0703bc5c-102b-4d36-a8e4-cb4002f810da",
    "name": "Demo City Water (demo)",
    "phone": null,
    "vendor_key": null,
    "commodities": [
     "water"
    ]
   },
   {
    "id": "e894c6f4-0040-4c0d-b501-1a59297cdb27",
    "name": "Texas Gridline Energy (demo)",
    "phone": null,
    "vendor_key": "V-POWER",
    "commodities": [
     "electricity"
    ]
   }
  ]
 },
 "meter_profile": {
  "unit": "kWh",
  "hours": [
   {
    "t": "2026-12-03T14:00:00+00:00",
    "v": 798
   },
   {
    "t": "2026-12-03T15:00:00+00:00",
    "v": 865.2
   },
   {
    "t": "2026-12-03T16:00:00+00:00",
    "v": 840
   },
   {
    "t": "2026-12-03T17:00:00+00:00",
    "v": 865.2
   },
   {
    "t": "2026-12-03T18:00:00+00:00",
    "v": 806.4
   },
   {
    "t": "2026-12-03T19:00:00+00:00",
    "v": 831.6
   },
   {
    "t": "2026-12-03T20:00:00+00:00",
    "v": 789.6
   },
   {
    "t": "2026-12-03T21:00:00+00:00",
    "v": 840
   },
   {
    "t": "2026-12-03T22:00:00+00:00",
    "v": 831.6
   },
   {
    "t": "2026-12-03T23:00:00+00:00",
    "v": 438.9
   },
   {
    "t": "2026-12-04T00:00:00+00:00",
    "v": 197.4
   },
   {
    "t": "2026-12-04T01:00:00+00:00",
    "v": 201.6
   },
   {
    "t": "2026-12-04T02:00:00+00:00",
    "v": 218.4
   },
   {
    "t": "2026-12-04T03:00:00+00:00",
    "v": 205.8
   },
   {
    "t": "2026-12-04T04:00:00+00:00",
    "v": 218.4
   },
   {
    "t": "2026-12-04T05:00:00+00:00",
    "v": 222.6
   },
   {
    "t": "2026-12-04T06:00:00+00:00",
    "v": 567.8
   },
   {
    "t": "2026-12-04T07:00:00+00:00",
    "v": 513.2
   },
   {
    "t": "2026-12-04T08:00:00+00:00",
    "v": 518.7
   },
   {
    "t": "2026-12-04T09:00:00+00:00",
    "v": 578.8
   },
   {
    "t": "2026-12-04T10:00:00+00:00",
    "v": 578.8
   },
   {
    "t": "2026-12-04T11:00:00+00:00",
    "v": 201.6
   },
   {
    "t": "2026-12-04T12:00:00+00:00",
    "v": 434.3
   },
   {
    "t": "2026-12-04T13:00:00+00:00",
    "v": 848.4
   },
   {
    "t": "2026-12-04T14:00:00+00:00",
    "v": 840
   },
   {
    "t": "2026-12-04T15:00:00+00:00",
    "v": 823.2
   },
   {
    "t": "2026-12-04T16:00:00+00:00",
    "v": 865.2
   },
   {
    "t": "2026-12-04T17:00:00+00:00",
    "v": 856.8
   },
   {
    "t": "2026-12-04T18:00:00+00:00",
    "v": 789.6
   },
   {
    "t": "2026-12-04T19:00:00+00:00",
    "v": 798
   },
   {
    "t": "2026-12-04T20:00:00+00:00",
    "v": 798
   },
   {
    "t": "2026-12-04T21:00:00+00:00",
    "v": 823.2
   },
   {
    "t": "2026-12-04T22:00:00+00:00",
    "v": 856.8
   },
   {
    "t": "2026-12-04T23:00:00+00:00",
    "v": 475.9
   },
   {
    "t": "2026-12-05T00:00:00+00:00",
    "v": 207.9
   },
   {
    "t": "2026-12-05T01:00:00+00:00",
    "v": 212.1
   },
   {
    "t": "2026-12-05T02:00:00+00:00",
    "v": 214.2
   },
   {
    "t": "2026-12-05T03:00:00+00:00",
    "v": 212.1
   },
   {
    "t": "2026-12-05T04:00:00+00:00",
    "v": 197.4
   },
   {
    "t": "2026-12-05T05:00:00+00:00",
    "v": 214.2
   },
   {
    "t": "2026-12-05T06:00:00+00:00",
    "v": 518.7
   },
   {
    "t": "2026-12-05T07:00:00+00:00",
    "v": 540.5
   },
   {
    "t": "2026-12-05T08:00:00+00:00",
    "v": 529.6
   },
   {
    "t": "2026-12-05T09:00:00+00:00",
    "v": 578.8
   },
   {
    "t": "2026-12-05T10:00:00+00:00",
    "v": 562.4
   },
   {
    "t": "2026-12-05T11:00:00+00:00",
    "v": 203.7
   },
   {
    "t": "2026-12-05T12:00:00+00:00",
    "v": 199.5
   },
   {
    "t": "2026-12-05T13:00:00+00:00",
    "v": 222.6
   }
  ],
  "meter": "E-FHS",
  "sample": true,
  "allowed": true
 }
};
