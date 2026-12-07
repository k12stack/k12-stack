// Recorded by scripts/energy-fixtures.mjs from the demo district. Do not edit by hand.
export const ENERGY = {
 "energy_command_center": {
  "use": [
   {
    "unit": "kWh",
    "last_30": 797251,
    "prior_30": 144202,
    "commodity": "electricity",
    "change_pct": null
   },
   {
    "unit": "gal",
    "last_30": 134733,
    "prior_30": 18610,
    "commodity": "water",
    "change_pct": null
   }
  ],
  "sites": [
   {
    "id": "4baf7e66-4c1b-4784-bd6c-c24ab14e0e80",
    "eui": 40.7,
    "name": "Main building",
    "open": 3,
    "label": "Founders High (demo)",
    "worst": 67,
    "kwh_30": 303568,
    "at_risk": 4936,
    "cost_12m": 350904,
    "floor_area": 310000,
    "cost_per_sqft": 1.13
   },
   {
    "id": "66fe5e16-813b-4414-a5d0-2ea596aa8c45",
    "eui": 40.7,
    "name": "Main building",
    "open": 3,
    "label": "Riverbend Elementary (demo)",
    "worst": 62,
    "kwh_30": 76431,
    "at_risk": 5851,
    "cost_12m": 95439,
    "floor_area": 78000,
    "cost_per_sqft": 1.22
   },
   {
    "id": "4e4860f5-0a01-4b99-80b6-525ceb6bca41",
    "eui": 45.8,
    "name": "Main building",
    "open": 3,
    "label": "Oak Park Middle (demo)",
    "worst": 56,
    "kwh_30": 150117,
    "at_risk": 6374,
    "cost_12m": 152648,
    "floor_area": 136000,
    "cost_per_sqft": 1.12
   },
   {
    "id": "7fe9cddd-f0f3-4519-bfbb-196c3e9e5a04",
    "eui": 40.6,
    "name": "Main building",
    "open": 2,
    "label": "Cypress Creek Elementary (demo)",
    "worst": 45,
    "kwh_30": 72362,
    "at_risk": 1064,
    "cost_12m": 83549,
    "floor_area": 74000,
    "cost_per_sqft": 1.13
   },
   {
    "id": "41d9eebc-f134-4631-91b2-bd4c7d560784",
    "eui": 34.3,
    "name": "Main building",
    "open": 2,
    "label": "Pecan Grove Elementary (demo)",
    "worst": 27,
    "kwh_30": 66889,
    "at_risk": 920,
    "cost_12m": 81554,
    "floor_area": 81000,
    "cost_per_sqft": 1.01
   },
   {
    "id": "f2328053-80bc-4e28-8172-87aae041d77b",
    "eui": 37.4,
    "name": "Main building",
    "open": 1,
    "label": "Lakeview Middle (demo)",
    "worst": 4,
    "kwh_30": 127886,
    "at_risk": 0,
    "cost_12m": 158583,
    "floor_area": 142000,
    "cost_per_sqft": 1.12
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
   "flagged": 3,
   "received": 7,
   "estimated": 0
  },
  "can_work": true,
  "cost_12m": 947185.66,
  "closed_30": {
   "resolved": 0,
   "dismissed": 0
  },
  "exceptions": [
   {
    "id": "0d4dd796-92a0-4a39-8860-1bfbb439b81e",
    "kind": "overnight",
    "site": "Founders High (demo)",
    "meter": "E-FHS",
    "title": "Overnight electricity use is up 161% at Founders High (demo)",
    "sample": true,
    "status": "Open",
    "evidence": {
     "rate": 0.11,
     "unit": "kWh",
     "nights": 7,
     "cost_is": "an estimate: extra use a night times this account's billed rate times 30",
     "normal_nightly": 840,
     "recent_nightly": 2189.4
    },
    "meter_id": "f1737a25-52fb-4b06-aa6a-2bcbc6af3d95",
    "priority": 67,
    "severity": "High",
    "equipment": null,
    "confidence": 0.9,
    "first_seen": "2026-12-07T21:56:56.925604+00:00",
    "assigned_to": null,
    "description": "Between midnight and 4 a.m. this meter averaged 2189.4 kWh a night over the last week. Its normal over the four weeks before was 840.0.",
    "equipment_id": null,
    "likely_cause": "Equipment left running overnight: a schedule override, a failed controller, or lighting left on.",
    "needs_approval": true,
    "est_monthly_cost": 4453,
    "agent_can_resolve": false,
    "recommended_action": "Check the building's overnight schedule and any overrides set in the last two weeks."
   },
   {
    "id": "3c57c636-a09f-41db-91c1-773d4fb1c6db",
    "kind": "bill_rate",
    "site": "Riverbend Elementary (demo)",
    "meter": "E-RBE",
    "title": "Cost per unit up 42%: account TGE-106, Nov 3 to Dec 2",
    "sample": true,
    "status": "Open",
    "evidence": {
     "cost_is": "an estimate: the change in cost per unit times this bill's use, scaled to 30 days",
     "per_unit": 0.1562,
     "bills_compared": 14,
     "usual_per_unit": 0.11
    },
    "meter_id": "c8de901a-6b37-491c-bed2-727dd5d25cc7",
    "priority": 62,
    "severity": "High",
    "equipment": null,
    "confidence": 0.75,
    "first_seen": "2026-12-07T21:56:56.925604+00:00",
    "assigned_to": null,
    "description": "This bill works out to $0.1562 a unit. Over the 14 bills before it the account averaged $0.1100.",
    "equipment_id": null,
    "likely_cause": "A rate or tariff change, a new rider or fee, a demand charge, or a contract that ended.",
    "needs_approval": true,
    "est_monthly_cost": 3637,
    "agent_can_resolve": false,
    "recommended_action": "Compare the rate lines with the last bill. Check the account's rate name and any contract end date."
   },
   {
    "id": "cd9bb53b-9d13-4c26-9f73-ec4f7ef5fc4c",
    "kind": "bill_jump",
    "site": "Riverbend Elementary (demo)",
    "meter": "E-RBE",
    "title": "Bill for account TGE-106 is 58% above its usual cost",
    "sample": true,
    "status": "Open",
    "evidence": {
     "amount": 12295.6,
     "per_day": 409.85,
     "usual_per_day": 259.92,
     "bills_compared": 14,
     "estimated_read": false
    },
    "meter_id": "c8de901a-6b37-491c-bed2-727dd5d25cc7",
    "priority": 56,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.8,
    "first_seen": "2026-12-07T21:56:56.925604+00:00",
    "assigned_to": null,
    "description": "The bill for Nov 3 to Dec 2 is $12,295.60, or $409.85 a day. Over the 14 bills before it this account averaged $259.92 a day.",
    "equipment_id": null,
    "likely_cause": "More use, a higher rate, a demand charge, or a billing error. The bill audit (next phase) will say which.",
    "needs_approval": true,
    "est_monthly_cost": 4498,
    "agent_can_resolve": false,
    "recommended_action": "Review the bill before it is paid."
   },
   {
    "id": "86a13f84-c2b8-4202-8e95-624f9aa17472",
    "kind": "bill_jump",
    "site": "Oak Park Middle (demo)",
    "meter": "E-OPM",
    "title": "Bill for account TGE-104 is 30% above its usual cost",
    "sample": true,
    "status": "Open",
    "evidence": {
     "amount": 16594.16,
     "per_day": 553.14,
     "usual_per_day": 425.32,
     "bills_compared": 14,
     "estimated_read": false
    },
    "meter_id": "d92f15f0-57fb-4496-87bd-36b2b5d87d62",
    "priority": 56,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.8,
    "first_seen": "2026-12-07T21:56:56.925604+00:00",
    "assigned_to": null,
    "description": "The bill for Nov 3 to Dec 2 is $16,594.16, or $553.14 a day. Over the 14 bills before it this account averaged $425.32 a day.",
    "equipment_id": null,
    "likely_cause": "More use, a higher rate, a demand charge, or a billing error. The bill audit (next phase) will say which.",
    "needs_approval": true,
    "est_monthly_cost": 3835,
    "agent_can_resolve": false,
    "recommended_action": "Review the bill before it is paid."
   },
   {
    "id": "ea35d2d9-ce4d-42ec-92d0-9c521dead120",
    "kind": "over_budget",
    "site": "Riverbend Elementary (demo)",
    "meter": null,
    "title": "Riverbend Elementary (demo) is 16% over its utility budget this year",
    "sample": true,
    "status": "Open",
    "evidence": {
     "actual": true,
     "budget": 26100,
     "months": 3,
     "cost_is": "the average amount over budget a month so far this fiscal year, from bills",
     "actual_cost": 30159,
     "fiscal_year_starts": "2026-09-01"
    },
    "meter_id": null,
    "priority": 52,
    "severity": "High",
    "equipment": null,
    "confidence": 0.9,
    "first_seen": "2026-12-07T21:56:56.925604+00:00",
    "assigned_to": null,
    "description": "Over the 3 months of this fiscal year that are fully billed, the utilities that have a budget cost $30,159 against a budget of $26,100.",
    "equipment_id": null,
    "likely_cause": "More use, a higher rate, or a budget set below last year's cost. The open items for this building say which.",
    "needs_approval": true,
    "est_monthly_cost": 1353,
    "agent_can_resolve": false,
    "recommended_action": "Work the open items for this building first; then decide whether the budget needs a transfer."
   },
   {
    "id": "74c9e2a4-6c9d-4520-a7c2-563e260a7380",
    "kind": "overnight",
    "site": "Cypress Creek Elementary (demo)",
    "meter": "E-CCE",
    "title": "Overnight electricity use is up 162% at Cypress Creek Elementary (demo)",
    "sample": true,
    "status": "Open",
    "evidence": {
     "rate": 0.11,
     "unit": "kWh",
     "nights": 7,
     "cost_is": "an estimate: extra use a night times this account's billed rate times 30",
     "normal_nightly": 198.5,
     "recent_nightly": 520.9
    },
    "meter_id": "c1fbc455-ba9f-457c-b598-8f4e9be07488",
    "priority": 45,
    "severity": "High",
    "equipment": null,
    "confidence": 0.9,
    "first_seen": "2026-12-07T21:56:56.925604+00:00",
    "assigned_to": null,
    "description": "Between midnight and 4 a.m. this meter averaged 520.9 kWh a night over the last week. Its normal over the four weeks before was 198.5.",
    "equipment_id": null,
    "likely_cause": "Equipment left running overnight: a schedule override, a failed controller, or lighting left on.",
    "needs_approval": true,
    "est_monthly_cost": 1064,
    "agent_can_resolve": false,
    "recommended_action": "Check the building's overnight schedule and any overrides set in the last two weeks."
   },
   {
    "id": "1bc67bf6-2733-41c6-bb52-480beee138a8",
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
     "weekend_daily": 4878
    },
    "meter_id": "d92f15f0-57fb-4496-87bd-36b2b5d87d62",
    "priority": 40,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.7,
    "first_seen": "2026-12-07T21:56:56.925604+00:00",
    "assigned_to": null,
    "description": "On 6 weekend days in the last three weeks this meter averaged 4878 kWh a day, against 5082 on weekdays.",
    "equipment_id": null,
    "likely_cause": "The building runs its occupied schedule on weekends, or an event schedule was never cleared.",
    "needs_approval": true,
    "est_monthly_cost": 1385,
    "agent_can_resolve": false,
    "recommended_action": "Compare the building's weekend schedule with what was actually booked there."
   },
   {
    "id": "7dacd525-1ab4-42c5-817b-206a7b839a32",
    "kind": "over_budget",
    "site": "Oak Park Middle (demo)",
    "meter": null,
    "title": "Oak Park Middle (demo) is 8% over its utility budget this year",
    "sample": true,
    "status": "Open",
    "evidence": {
     "actual": true,
     "budget": 42600,
     "months": 3,
     "cost_is": "the average amount over budget a month so far this fiscal year, from bills",
     "actual_cost": 46061,
     "fiscal_year_starts": "2026-09-01"
    },
    "meter_id": null,
    "priority": 39,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.9,
    "first_seen": "2026-12-07T21:56:56.925604+00:00",
    "assigned_to": null,
    "description": "Over the 3 months of this fiscal year that are fully billed, the utilities that have a budget cost $46,061 against a budget of $42,600.",
    "equipment_id": null,
    "likely_cause": "More use, a higher rate, or a budget set below last year's cost. The open items for this building say which.",
    "needs_approval": true,
    "est_monthly_cost": 1154,
    "agent_can_resolve": false,
    "recommended_action": "Work the open items for this building first; then decide whether the budget needs a transfer."
   },
   {
    "id": "be879f14-d0fc-49d2-b6b4-b740d964df32",
    "kind": "overnight",
    "site": "Pecan Grove Elementary (demo)",
    "meter": "W-PGE",
    "title": "Overnight water use is up 2139% at Pecan Grove Elementary (demo)",
    "sample": true,
    "status": "Open",
    "evidence": {
     "rate": 0.009,
     "unit": "gal",
     "nights": 7,
     "cost_is": "an estimate: extra use a night times this account's billed rate times 30",
     "normal_nightly": 48,
     "recent_nightly": 1074.9
    },
    "meter_id": "eb2d7e81-8850-439b-a197-f1f1c0e5d9b8",
    "priority": 27,
    "severity": "High",
    "equipment": null,
    "confidence": 0.9,
    "first_seen": "2026-12-07T21:56:56.925604+00:00",
    "assigned_to": null,
    "description": "Between midnight and 4 a.m. this meter averaged 1074.9 gal a night over the last week. Its normal over the four weeks before was 48.0.",
    "equipment_id": null,
    "likely_cause": "A leak, a stuck valve, or irrigation running at night.",
    "needs_approval": true,
    "est_monthly_cost": 277,
    "agent_can_resolve": false,
    "recommended_action": "Send maintenance to check for running water after hours."
   },
   {
    "id": "90a16cb4-c280-425a-8bca-e8ceee3ab31f",
    "kind": "equip_after_hours",
    "site": "Founders High (demo)",
    "meter": null,
    "title": "RTU-1 (demo) at Founders High (demo) is running overnight",
    "sample": true,
    "status": "Open",
    "evidence": {
     "avg_kw": 14.9,
     "cost_is": "an estimate: average power overnight times the empty hours times 30 nights times the district's billed electricity rate",
     "night_readings": 72,
     "running_readings": 72
    },
    "meter_id": null,
    "priority": 26,
    "severity": "High",
    "equipment": "RTU-1 (demo)",
    "confidence": 0.85,
    "first_seen": "2026-12-07T21:56:56.925604+00:00",
    "assigned_to": null,
    "description": "Between 22:00 and 4:00 over the last three nights this rooftop unit was running in 72 of 72 readings. It drew about 14.9 kW.",
    "equipment_id": "8761c04e-6fc4-4d42-86d5-e9bd2166dd7b",
    "likely_cause": "An override left in hand, a schedule that was never set, or a failed occupancy sensor.",
    "needs_approval": true,
    "est_monthly_cost": 296,
    "agent_can_resolve": false,
    "recommended_action": "Check the unit's schedule and overrides at the controller. Releasing an override is done there, by a person."
   },
   {
    "id": "0a8af6de-9d4d-46aa-bc0c-4ccd138ace39",
    "kind": "drift",
    "site": "Pecan Grove Elementary (demo)",
    "meter": null,
    "title": "Electricity use at Pecan Grove Elementary (demo) has crept up 9% on last year",
    "sample": true,
    "status": "Open",
    "evidence": {
     "cost_is": "an estimate: the share of the last three bills above last year's level, a month",
     "weather_adjusted": true,
     "last_three_bills_use": 210082,
     "same_bills_last_year": 177546
    },
    "meter_id": null,
    "priority": 25,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.8,
    "first_seen": "2026-12-07T21:56:56.925604+00:00",
    "assigned_to": null,
    "description": "Each of the last three bills is above the same bill a year earlier. Together they are 9% higher, compared per degree day so weather is taken out.",
    "equipment_id": null,
    "likely_cause": "A slow change nobody chose: schedules lengthened, setpoints moved, equipment wearing, or space added.",
    "needs_approval": true,
    "est_monthly_cost": 643,
    "agent_can_resolve": false,
    "recommended_action": "Compare this building's schedules and setpoints with a year ago. Check for added space or equipment."
   },
   {
    "id": "516f00c7-4650-4147-8726-13d5d7dfe5b5",
    "kind": "simultaneous_heat_cool",
    "site": "Cypress Creek Elementary (demo)",
    "meter": null,
    "title": "AHU-1 (demo) at Cypress Creek Elementary (demo) is heating and cooling at once",
    "sample": true,
    "status": "Open",
    "evidence": {
     "note": "No dollar figure: the energy wasted depends on valve sizes and plant efficiency, which are not on file.",
     "readings": 93,
     "both_open_readings": 93
    },
    "meter_id": null,
    "priority": 19,
    "severity": "High",
    "equipment": "AHU-1 (demo)",
    "confidence": 0.8,
    "first_seen": "2026-12-07T21:56:56.925604+00:00",
    "assigned_to": null,
    "description": "In 93 of the last 93 readings both the heating and the cooling were more than 10% open.",
    "equipment_id": "8914c6fd-b018-4ce3-9e4b-abf82a29c5eb",
    "likely_cause": "A leaking or stuck valve, sensors that disagree, or control loops fighting each other.",
    "needs_approval": true,
    "est_monthly_cost": null,
    "agent_can_resolve": false,
    "recommended_action": "Send a controls technician. This usually needs a valve or a tuning fix, not a schedule change."
   },
   {
    "id": "91ae46e4-1be6-4c69-bb9a-b2b4da35b3c9",
    "kind": "bill_late_fee",
    "site": "Founders High (demo)",
    "meter": "E-FHS",
    "title": "Late fee of $187.40: account TGE-102, Nov 3 to Dec 2",
    "sample": true,
    "status": "Open",
    "evidence": {
     "actual": true,
     "cost_is": "the fee as billed, not an estimate",
     "late_fee": 187.4
    },
    "meter_id": "f1737a25-52fb-4b06-aa6a-2bcbc6af3d95",
    "priority": 17,
    "severity": "Medium",
    "equipment": null,
    "confidence": 1,
    "first_seen": "2026-12-07T21:56:56.925604+00:00",
    "assigned_to": null,
    "description": "This bill carries a late fee of $187.40.",
    "equipment_id": null,
    "likely_cause": "An earlier bill was paid after its due date, or was never received.",
    "needs_approval": true,
    "est_monthly_cost": 187,
    "agent_can_resolve": false,
    "recommended_action": "Find which bill was late and why. Ask the provider whether the fee can be waived."
   },
   {
    "id": "de2cff8a-f916-4b58-9cb1-16246723cb4b",
    "kind": "missing_bill",
    "site": null,
    "meter": null,
    "title": "No bill yet from Lone Star Gas (demo) for account LSG-401",
    "sample": true,
    "status": "Open",
    "evidence": {
     "days_late": 8,
     "grace_days": 10,
     "last_bill_ends": "2026-10-20",
     "usual_cycle_days": 30
    },
    "meter_id": null,
    "priority": 11,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.85,
    "first_seen": "2026-12-07T21:56:56.925604+00:00",
    "assigned_to": null,
    "description": "The last bill on file ends Oct 20. This account is billed about every 30 days, so the next one was expected by Nov 29. It is 8 days past that.",
    "equipment_id": null,
    "likely_cause": "The bill went to another address or inbox, was not sent, or arrived and was not entered.",
    "needs_approval": true,
    "est_monthly_cost": null,
    "agent_can_resolve": false,
    "recommended_action": "Check the provider's portal or call the provider. A bill paid late can carry a fee."
   },
   {
    "id": "269cb343-f4de-4cf8-a103-e46e71ff8d3b",
    "kind": "missing_bill",
    "site": null,
    "meter": null,
    "title": "No bill yet from Lone Star Gas (demo) for account LSG-402",
    "sample": true,
    "status": "Open",
    "evidence": {
     "days_late": 12,
     "grace_days": 10,
     "last_bill_ends": "2026-10-16",
     "usual_cycle_days": 30
    },
    "meter_id": null,
    "priority": 11,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.85,
    "first_seen": "2026-12-07T21:56:56.925604+00:00",
    "assigned_to": null,
    "description": "The last bill on file ends Oct 16. This account is billed about every 30 days, so the next one was expected by Nov 25. It is 12 days past that.",
    "equipment_id": null,
    "likely_cause": "The bill went to another address or inbox, was not sent, or arrived and was not entered.",
    "needs_approval": true,
    "est_monthly_cost": null,
    "agent_can_resolve": false,
    "recommended_action": "Check the provider's portal or call the provider. A bill paid late can carry a fee."
   },
   {
    "id": "be4b809a-f4d4-4fff-93a2-11fb74166f55",
    "kind": "missing_bill",
    "site": null,
    "meter": null,
    "title": "No bill yet from Lone Star Gas (demo) for account LSG-404",
    "sample": true,
    "status": "Open",
    "evidence": {
     "days_late": 20,
     "grace_days": 10,
     "last_bill_ends": "2026-10-08",
     "usual_cycle_days": 30
    },
    "meter_id": null,
    "priority": 11,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.85,
    "first_seen": "2026-12-07T21:56:56.925604+00:00",
    "assigned_to": null,
    "description": "The last bill on file ends Oct 8. This account is billed about every 30 days, so the next one was expected by Nov 17. It is 20 days past that.",
    "equipment_id": null,
    "likely_cause": "The bill went to another address or inbox, was not sent, or arrived and was not entered.",
    "needs_approval": true,
    "est_monthly_cost": null,
    "agent_can_resolve": false,
    "recommended_action": "Check the provider's portal or call the provider. A bill paid late can carry a fee."
   },
   {
    "id": "7b4f3c74-12ad-42a3-8482-dac3ef27aaf4",
    "kind": "missing_bill",
    "site": null,
    "meter": null,
    "title": "No bill yet from Lone Star Gas (demo) for account LSG-403",
    "sample": true,
    "status": "Open",
    "evidence": {
     "days_late": 16,
     "grace_days": 10,
     "last_bill_ends": "2026-10-12",
     "usual_cycle_days": 30
    },
    "meter_id": null,
    "priority": 11,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.85,
    "first_seen": "2026-12-07T21:56:56.925604+00:00",
    "assigned_to": null,
    "description": "The last bill on file ends Oct 12. This account is billed about every 30 days, so the next one was expected by Nov 21. It is 16 days past that.",
    "equipment_id": null,
    "likely_cause": "The bill went to another address or inbox, was not sent, or arrived and was not entered.",
    "needs_approval": true,
    "est_monthly_cost": null,
    "agent_can_resolve": false,
    "recommended_action": "Check the provider's portal or call the provider. A bill paid late can carry a fee."
   },
   {
    "id": "59a701a4-b9e6-40cc-9c81-a6367f62576f",
    "kind": "missing_data",
    "site": "Lakeview Middle (demo)",
    "meter": "E-LMS",
    "title": "No data from meter E-LMS for 21 hours",
    "sample": true,
    "status": "Open",
    "evidence": {
     "hours_silent": 21,
     "last_reading": "2026-12-06T19:00:00-06:00"
    },
    "meter_id": "eb78b051-bccc-48af-8f6b-11bf4363e838",
    "priority": 4,
    "severity": "Low",
    "equipment": null,
    "confidence": 0.95,
    "first_seen": "2026-12-07T21:56:56.925604+00:00",
    "assigned_to": null,
    "description": "The last reading from meter E-LMS (Main electric service) arrived Dec 6 at 07:00 PM. Everything after that is missing, and nothing has been filled in.",
    "equipment_id": null,
    "likely_cause": "The meter, its communication link, or the feed that delivers its data has stopped.",
    "needs_approval": true,
    "est_monthly_cost": null,
    "agent_can_resolve": false,
    "recommended_action": "Check the meter's data source. If the meter was replaced, record the replacement."
   }
  ],
  "floor_area": 821000,
  "peak_demand": {
   "at": "2026-11-17T22:00:00+00:00",
   "value": 1024
  },
  "cost_prior_12m": 501542.47,
  "cost_by_commodity": [
   {
    "cost": 916305,
    "commodity": "electricity"
   },
   {
    "cost": 24509,
    "commodity": "natural_gas"
   },
   {
    "cost": 6372,
    "commodity": "water"
   }
  ],
  "est_monthly_at_risk": 19145
 },
 "energy_accounts_overview": {
  "bills": [
   {
    "id": "83510e9a-5d0e-4745-aa43-838ce8aec17d",
    "usage": 72397,
    "amount": 7963.67,
    "demand": 230,
    "due_on": "2026-12-23",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-12-02",
    "period_start": "2026-11-03",
    "account_number": "TGE-101",
    "estimated_read": false,
    "invoice_number": "TGE-CCE-18"
   },
   {
    "id": "4f86a118-ed43-4b7b-adc2-564ebdf18269",
    "usage": 304041,
    "amount": 33444.51,
    "demand": 966,
    "due_on": "2026-12-23",
    "source": "simulated",
    "status": "Flagged",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-12-02",
    "period_start": "2026-11-03",
    "account_number": "TGE-102",
    "estimated_read": false,
    "invoice_number": "TGE-FHS-18"
   },
   {
    "id": "e11b034e-14f0-49fe-b8f4-bd8b0db8dbfc",
    "usage": 136094,
    "amount": 14970.34,
    "demand": 437,
    "due_on": "2026-12-23",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-12-02",
    "period_start": "2026-11-03",
    "account_number": "TGE-103",
    "estimated_read": false,
    "invoice_number": "TGE-LMS-18"
   },
   {
    "id": "14616d0e-ba3d-4d3b-9ee9-b27bd3ef1a51",
    "usage": 150856,
    "amount": 16594.16,
    "demand": 414,
    "due_on": "2026-12-23",
    "source": "simulated",
    "status": "Flagged",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-12-02",
    "period_start": "2026-11-03",
    "account_number": "TGE-104",
    "estimated_read": false,
    "invoice_number": "TGE-OPM-18"
   },
   {
    "id": "aea5d6d5-fd84-4ae3-895e-1cb596b896e9",
    "usage": 68848,
    "amount": 7573.28,
    "demand": 221,
    "due_on": "2026-12-23",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-12-02",
    "period_start": "2026-11-03",
    "account_number": "TGE-105",
    "estimated_read": false,
    "invoice_number": "TGE-PGE-18"
   },
   {
    "id": "e16d3d9a-5a6f-4dad-9f78-57d4490c6bda",
    "usage": 78717,
    "amount": 12295.6,
    "demand": 253,
    "due_on": "2026-12-23",
    "source": "simulated",
    "status": "Flagged",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-12-02",
    "period_start": "2026-11-03",
    "account_number": "TGE-106",
    "estimated_read": false,
    "invoice_number": "TGE-RBE-18"
   },
   {
    "id": "1bd2c64c-b270-4243-873d-abe4fd39c4f5",
    "usage": 118000,
    "amount": 1062,
    "demand": null,
    "due_on": "2026-12-19",
    "source": "simulated",
    "status": "Received",
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "period_end": "2026-11-29",
    "period_start": "2026-10-31",
    "account_number": "DCW-2207",
    "estimated_read": false,
    "invoice_number": "DCW-261129"
   },
   {
    "id": "a2f0449a-4320-4865-a951-933e3e5512a1",
    "usage": 72780,
    "amount": 8005.8,
    "demand": 230,
    "due_on": "2026-11-23",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-11-02",
    "period_start": "2026-10-04",
    "account_number": "TGE-101",
    "estimated_read": false,
    "invoice_number": "TGE-CCE-17"
   },
   {
    "id": "fc35c527-dd62-4426-8160-da5034881dfe",
    "usage": 305675,
    "amount": 33624.25,
    "demand": 966,
    "due_on": "2026-11-23",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-11-02",
    "period_start": "2026-10-04",
    "account_number": "TGE-102",
    "estimated_read": false,
    "invoice_number": "TGE-FHS-17"
   },
   {
    "id": "2b8c3fff-d781-4dca-95f7-022f50bcfb40",
    "usage": 138281,
    "amount": 15210.91,
    "demand": 437,
    "due_on": "2026-11-23",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-11-02",
    "period_start": "2026-10-04",
    "account_number": "TGE-103",
    "estimated_read": false,
    "invoice_number": "TGE-LMS-17"
   },
   {
    "id": "27966132-93ed-4ea8-be11-199336e784cc",
    "usage": 131003,
    "amount": 14410.33,
    "demand": 414,
    "due_on": "2026-11-23",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-11-02",
    "period_start": "2026-10-04",
    "account_number": "TGE-104",
    "estimated_read": false,
    "invoice_number": "TGE-OPM-17"
   },
   {
    "id": "0158f910-0092-471c-8fe9-87a3e7ef5836",
    "usage": 69868,
    "amount": 7685.48,
    "demand": 221,
    "due_on": "2026-11-23",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-11-02",
    "period_start": "2026-10-04",
    "account_number": "TGE-105",
    "estimated_read": false,
    "invoice_number": "TGE-PGE-17"
   },
   {
    "id": "a5b68f62-ed67-4ed3-9220-d5a30559f94a",
    "usage": 80058,
    "amount": 8806.38,
    "demand": 253,
    "due_on": "2026-11-23",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-11-02",
    "period_start": "2026-10-04",
    "account_number": "TGE-106",
    "estimated_read": false,
    "invoice_number": "TGE-RBE-17"
   },
   {
    "id": "64c39b0a-24d2-4bb2-823a-b30db02a134e",
    "usage": 118000,
    "amount": 1062,
    "demand": null,
    "due_on": "2026-11-19",
    "source": "simulated",
    "status": "Received",
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "period_end": "2026-10-30",
    "period_start": "2026-10-01",
    "account_number": "DCW-2207",
    "estimated_read": false,
    "invoice_number": "DCW-261030"
   },
   {
    "id": "70d196a6-8bb0-43f0-935e-b7fde4424a46",
    "usage": 960,
    "amount": 883.2,
    "demand": null,
    "due_on": "2026-11-09",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-10-20",
    "period_start": "2026-09-21",
    "account_number": "LSG-401",
    "estimated_read": false,
    "invoice_number": "LSG-CCE-1"
   },
   {
    "id": "66cb5702-787e-463c-9f13-70a875e09efb",
    "usage": 960,
    "amount": 883.2,
    "demand": null,
    "due_on": "2026-11-05",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-10-16",
    "period_start": "2026-09-17",
    "account_number": "LSG-402",
    "estimated_read": false,
    "invoice_number": "LSG-LMS-1"
   },
   {
    "id": "9dea2c20-58c5-4c44-bff6-5795297cfefc",
    "usage": 960,
    "amount": 883.2,
    "demand": null,
    "due_on": "2026-11-01",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-10-12",
    "period_start": "2026-09-13",
    "account_number": "LSG-403",
    "estimated_read": false,
    "invoice_number": "LSG-OPM-1"
   },
   {
    "id": "79d984db-80a4-4869-a56c-a0c92ac00620",
    "usage": 960,
    "amount": 883.2,
    "demand": null,
    "due_on": "2026-10-28",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-10-08",
    "period_start": "2026-09-09",
    "account_number": "LSG-404",
    "estimated_read": false,
    "invoice_number": "LSG-PGE-1"
   },
   {
    "id": "c2ee5515-9bd3-495a-821b-b4fed4a21229",
    "usage": 74339,
    "amount": 8177.29,
    "demand": 230,
    "due_on": "2026-10-24",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-10-03",
    "period_start": "2026-09-04",
    "account_number": "TGE-101",
    "estimated_read": false,
    "invoice_number": "TGE-CCE-16"
   },
   {
    "id": "ee14304b-9ba6-4d84-a2b4-f0088471fa76",
    "usage": 312225,
    "amount": 34344.75,
    "demand": 966,
    "due_on": "2026-10-24",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-10-03",
    "period_start": "2026-09-04",
    "account_number": "TGE-102",
    "estimated_read": false,
    "invoice_number": "TGE-FHS-16"
   },
   {
    "id": "c48a92ad-0ee5-4887-9980-b75656a97655",
    "usage": 141245,
    "amount": 15536.95,
    "demand": 437,
    "due_on": "2026-10-24",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-10-03",
    "period_start": "2026-09-04",
    "account_number": "TGE-103",
    "estimated_read": false,
    "invoice_number": "TGE-LMS-16"
   },
   {
    "id": "6e573e5c-7361-458f-9f39-7373df098d27",
    "usage": 133811,
    "amount": 14719.21,
    "demand": 414,
    "due_on": "2026-10-24",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-10-03",
    "period_start": "2026-09-04",
    "account_number": "TGE-104",
    "estimated_read": false,
    "invoice_number": "TGE-OPM-16"
   },
   {
    "id": "1cecab0c-e87d-4c59-828d-da307561aa28",
    "usage": 71366,
    "amount": 7850.26,
    "demand": 221,
    "due_on": "2026-10-24",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-10-03",
    "period_start": "2026-09-04",
    "account_number": "TGE-105",
    "estimated_read": false,
    "invoice_number": "TGE-PGE-16"
   },
   {
    "id": "f65a6804-ebce-4252-983a-5321d092a269",
    "usage": 81773,
    "amount": 8995.03,
    "demand": 253,
    "due_on": "2026-10-24",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-10-03",
    "period_start": "2026-09-04",
    "account_number": "TGE-106",
    "estimated_read": false,
    "invoice_number": "TGE-RBE-16"
   },
   {
    "id": "b0e661fe-9858-4fda-bd6d-7c11c997e4a5",
    "usage": 118000,
    "amount": 1062,
    "demand": null,
    "due_on": "2026-10-20",
    "source": "simulated",
    "status": "Received",
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "period_end": "2026-09-30",
    "period_start": "2026-09-01",
    "account_number": "DCW-2207",
    "estimated_read": false,
    "invoice_number": "DCW-260930"
   },
   {
    "id": "2adc2a77-66e8-4e06-bc3a-32f53c1ef3f3",
    "usage": 1020,
    "amount": 938.4,
    "demand": null,
    "due_on": "2026-10-10",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-09-20",
    "period_start": "2026-08-22",
    "account_number": "LSG-401",
    "estimated_read": false,
    "invoice_number": "LSG-CCE-2"
   },
   {
    "id": "b5152b84-bee6-49c0-81b2-984687d00e8b",
    "usage": 1020,
    "amount": 938.4,
    "demand": null,
    "due_on": "2026-10-06",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-09-16",
    "period_start": "2026-08-18",
    "account_number": "LSG-402",
    "estimated_read": false,
    "invoice_number": "LSG-LMS-2"
   },
   {
    "id": "5233d29b-2dd4-4c32-9b25-eb76974ea55a",
    "usage": 1020,
    "amount": 938.4,
    "demand": null,
    "due_on": "2026-10-02",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-09-12",
    "period_start": "2026-08-14",
    "account_number": "LSG-403",
    "estimated_read": false,
    "invoice_number": "LSG-OPM-2"
   },
   {
    "id": "47c18b2b-06a3-4ced-b6bd-a544f8a93fb2",
    "usage": 1020,
    "amount": 938.4,
    "demand": null,
    "due_on": "2026-09-28",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-09-08",
    "period_start": "2026-08-10",
    "account_number": "LSG-404",
    "estimated_read": false,
    "invoice_number": "LSG-PGE-2"
   },
   {
    "id": "4ba3e8b9-36fb-4caf-999c-ee2f183d28f5",
    "usage": 72901,
    "amount": 8019.11,
    "demand": 230,
    "due_on": "2026-09-24",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-09-03",
    "period_start": "2026-08-05",
    "account_number": "TGE-101",
    "estimated_read": false,
    "invoice_number": "TGE-CCE-15"
   },
   {
    "id": "a20f78c9-1f6c-48c3-8963-b89b38dbcfa4",
    "usage": 306186,
    "amount": 33680.46,
    "demand": 966,
    "due_on": "2026-09-24",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-09-03",
    "period_start": "2026-08-05",
    "account_number": "TGE-102",
    "estimated_read": false,
    "invoice_number": "TGE-FHS-15"
   },
   {
    "id": "b00bddb0-6cd5-4855-a1e6-690d03cc9e77",
    "usage": 138513,
    "amount": 15236.43,
    "demand": 437,
    "due_on": "2026-09-24",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-09-03",
    "period_start": "2026-08-05",
    "account_number": "TGE-103",
    "estimated_read": false,
    "invoice_number": "TGE-LMS-15"
   },
   {
    "id": "be15243c-93e2-40ec-a4fb-949561577c84",
    "usage": 131222,
    "amount": 14434.42,
    "demand": 414,
    "due_on": "2026-09-24",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-09-03",
    "period_start": "2026-08-05",
    "account_number": "TGE-104",
    "estimated_read": false,
    "invoice_number": "TGE-OPM-15"
   },
   {
    "id": "c2c57737-3091-4e83-8cd7-02a76e4264d1",
    "usage": 69985,
    "amount": 7698.35,
    "demand": 221,
    "due_on": "2026-09-24",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-09-03",
    "period_start": "2026-08-05",
    "account_number": "TGE-105",
    "estimated_read": false,
    "invoice_number": "TGE-PGE-15"
   },
   {
    "id": "a0fde31a-5903-4ac4-8fab-29b8e09775a6",
    "usage": 80191,
    "amount": 8821.01,
    "demand": 253,
    "due_on": "2026-09-24",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-09-03",
    "period_start": "2026-08-05",
    "account_number": "TGE-106",
    "estimated_read": false,
    "invoice_number": "TGE-RBE-15"
   },
   {
    "id": "d36fe2c9-6a47-4f34-9cbf-96ab990ecded",
    "usage": 118000,
    "amount": 1062,
    "demand": null,
    "due_on": "2026-09-20",
    "source": "simulated",
    "status": "Received",
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "period_end": "2026-08-31",
    "period_start": "2026-08-02",
    "account_number": "DCW-2207",
    "estimated_read": false,
    "invoice_number": "DCW-260831"
   },
   {
    "id": "f9fe1f12-9b66-4fec-9207-d398e7e5d08d",
    "usage": 1080,
    "amount": 993.6,
    "demand": null,
    "due_on": "2026-09-10",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-08-21",
    "period_start": "2026-07-23",
    "account_number": "LSG-401",
    "estimated_read": false,
    "invoice_number": "LSG-CCE-3"
   },
   {
    "id": "bfa8f296-2032-4b9d-b3a0-e7e4999221f3",
    "usage": 1080,
    "amount": 993.6,
    "demand": null,
    "due_on": "2026-09-06",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-08-17",
    "period_start": "2026-07-19",
    "account_number": "LSG-402",
    "estimated_read": false,
    "invoice_number": "LSG-LMS-3"
   },
   {
    "id": "9d07334b-ac29-4e5a-ba3b-9a7349309502",
    "usage": 1080,
    "amount": 993.6,
    "demand": null,
    "due_on": "2026-09-02",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-08-13",
    "period_start": "2026-07-15",
    "account_number": "LSG-403",
    "estimated_read": false,
    "invoice_number": "LSG-OPM-3"
   },
   {
    "id": "df276dcd-e72f-4593-8895-544dd12ea947",
    "usage": 1080,
    "amount": 993.6,
    "demand": null,
    "due_on": "2026-08-29",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-08-09",
    "period_start": "2026-07-11",
    "account_number": "LSG-404",
    "estimated_read": false,
    "invoice_number": "LSG-PGE-3"
   },
   {
    "id": "1c5a1764-61c6-46da-8756-56bdf6c54957",
    "usage": 68846,
    "amount": 7573.06,
    "demand": 230,
    "due_on": "2026-08-25",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-08-04",
    "period_start": "2026-07-06",
    "account_number": "TGE-101",
    "estimated_read": false,
    "invoice_number": "TGE-CCE-14"
   },
   {
    "id": "68f7bc84-2da0-46e2-86b7-81420babc424",
    "usage": 289152,
    "amount": 31806.72,
    "demand": 966,
    "due_on": "2026-08-25",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-08-04",
    "period_start": "2026-07-06",
    "account_number": "TGE-102",
    "estimated_read": false,
    "invoice_number": "TGE-FHS-14"
   },
   {
    "id": "f4af9668-1347-457d-b7ff-c75b9336717f",
    "usage": 130807,
    "amount": 14388.77,
    "demand": 437,
    "due_on": "2026-08-25",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-08-04",
    "period_start": "2026-07-06",
    "account_number": "TGE-103",
    "estimated_read": false,
    "invoice_number": "TGE-LMS-14"
   },
   {
    "id": "a9729595-2938-448b-aa55-cbcd92f450be",
    "usage": 123922,
    "amount": 13631.42,
    "demand": 414,
    "due_on": "2026-08-25",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-08-04",
    "period_start": "2026-07-06",
    "account_number": "TGE-104",
    "estimated_read": false,
    "invoice_number": "TGE-OPM-14"
   },
   {
    "id": "b6b677c5-5f27-4f6a-a2e5-68fb84e3f83e",
    "usage": 66092,
    "amount": 7270.12,
    "demand": 221,
    "due_on": "2026-08-25",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-08-04",
    "period_start": "2026-07-06",
    "account_number": "TGE-105",
    "estimated_read": false,
    "invoice_number": "TGE-PGE-14"
   },
   {
    "id": "dad01145-5966-46d3-b129-acad77662c44",
    "usage": 75730,
    "amount": 8330.3,
    "demand": 253,
    "due_on": "2026-08-25",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-08-04",
    "period_start": "2026-07-06",
    "account_number": "TGE-106",
    "estimated_read": false,
    "invoice_number": "TGE-RBE-14"
   },
   {
    "id": "8bb28450-2a46-4f28-b2a1-8dd0922e0d50",
    "usage": 118000,
    "amount": 1062,
    "demand": null,
    "due_on": "2026-08-21",
    "source": "simulated",
    "status": "Received",
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "period_end": "2026-08-01",
    "period_start": "2026-07-03",
    "account_number": "DCW-2207",
    "estimated_read": false,
    "invoice_number": "DCW-260801"
   },
   {
    "id": "5704fc3f-974f-4c30-968c-3e755cb95ff0",
    "usage": 1140,
    "amount": 1048.8,
    "demand": null,
    "due_on": "2026-08-11",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-07-22",
    "period_start": "2026-06-23",
    "account_number": "LSG-401",
    "estimated_read": false,
    "invoice_number": "LSG-CCE-4"
   }
  ],
  "sites": [
   {
    "id": "7fe9cddd-f0f3-4519-bfbb-196c3e9e5a04",
    "name": "Main building",
    "campus": "Cypress Creek Elementary (demo)",
    "students": 540,
    "floor_area": 74000,
    "year_built": 1987,
    "location_key": "CCE"
   },
   {
    "id": "4baf7e66-4c1b-4784-bd6c-c24ab14e0e80",
    "name": "Main building",
    "campus": "Founders High (demo)",
    "students": 2400,
    "floor_area": 310000,
    "year_built": 2012,
    "location_key": "FHS"
   },
   {
    "id": "f2328053-80bc-4e28-8172-87aae041d77b",
    "name": "Main building",
    "campus": "Lakeview Middle (demo)",
    "students": 980,
    "floor_area": 142000,
    "year_built": 2006,
    "location_key": "LMS"
   },
   {
    "id": "4e4860f5-0a01-4b99-80b6-525ceb6bca41",
    "name": "Main building",
    "campus": "Oak Park Middle (demo)",
    "students": 890,
    "floor_area": 136000,
    "year_built": 2001,
    "location_key": "OPM"
   },
   {
    "id": "41d9eebc-f134-4631-91b2-bd4c7d560784",
    "name": "Main building",
    "campus": "Pecan Grove Elementary (demo)",
    "students": 650,
    "floor_area": 81000,
    "year_built": 2016,
    "location_key": "PGE"
   },
   {
    "id": "66fe5e16-813b-4414-a5d0-2ea596aa8c45",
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
    "id": "464298d1-5904-41e6-ba19-05d89244f48e",
    "rate": 0.009,
    "meters": [
     {
      "id": "eb2d7e81-8850-439b-a197-f1f1c0e5d9b8",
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
      "last_reading": "2026-12-07T20:00:00+00:00",
      "meter_number": "W-PGE",
      "interval_minutes": 60
     }
    ],
    "status": "Active",
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "last_bill": "2026-11-29",
    "rate_name": null,
    "cycle_days": 30,
    "account_number": "DCW-2207",
    "ledger_account": null,
    "service_address": "PGE campus (demo)"
   },
   {
    "id": "0f28174a-2f8c-409e-8bde-363ee0736c82",
    "rate": 0.92,
    "meters": [],
    "status": "Active",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "last_bill": "2026-10-20",
    "rate_name": null,
    "cycle_days": 30,
    "account_number": "LSG-401",
    "ledger_account": null,
    "service_address": "CCE campus (demo)"
   },
   {
    "id": "35bcc9be-2699-419b-8bb4-06a6f6ec2f5e",
    "rate": 0.92,
    "meters": [],
    "status": "Active",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "last_bill": "2026-10-16",
    "rate_name": null,
    "cycle_days": 30,
    "account_number": "LSG-402",
    "ledger_account": null,
    "service_address": "LMS campus (demo)"
   },
   {
    "id": "2d479b40-93a3-4cd9-b3ce-c3211ad784e8",
    "rate": 0.92,
    "meters": [],
    "status": "Active",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "last_bill": "2026-10-12",
    "rate_name": null,
    "cycle_days": 30,
    "account_number": "LSG-403",
    "ledger_account": null,
    "service_address": "OPM campus (demo)"
   },
   {
    "id": "54437a64-737a-4758-869f-c2eb8fb02f1b",
    "rate": 0.92,
    "meters": [],
    "status": "Active",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "last_bill": "2026-10-08",
    "rate_name": null,
    "cycle_days": 30,
    "account_number": "LSG-404",
    "ledger_account": null,
    "service_address": "PGE campus (demo)"
   },
   {
    "id": "3067563e-f043-48e6-9492-cba25af471a9",
    "rate": 0.11,
    "meters": [
     {
      "id": "c1fbc455-ba9f-457c-b598-8f4e9be07488",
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
      "last_reading": "2026-12-07T20:00:00+00:00",
      "meter_number": "E-CCE",
      "interval_minutes": 60
     }
    ],
    "status": "Active",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "last_bill": "2026-12-02",
    "rate_name": "Large general service (demo)",
    "cycle_days": 30,
    "account_number": "TGE-101",
    "ledger_account": "UTIL",
    "service_address": "CCE campus (demo)"
   },
   {
    "id": "1c2448a8-b080-45bc-90fa-8ffb3ad088e7",
    "rate": 0.11,
    "meters": [
     {
      "id": "f1737a25-52fb-4b06-aa6a-2bcbc6af3d95",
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
      "last_reading": "2026-12-07T20:00:00+00:00",
      "meter_number": "E-FHS",
      "interval_minutes": 60
     }
    ],
    "status": "Active",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "last_bill": "2026-12-02",
    "rate_name": "Large general service (demo)",
    "cycle_days": 30,
    "account_number": "TGE-102",
    "ledger_account": "UTIL",
    "service_address": "FHS campus (demo)"
   },
   {
    "id": "e299f238-da22-4885-86e8-a1b3e642e7d8",
    "rate": 0.11,
    "meters": [
     {
      "id": "eb78b051-bccc-48af-8f6b-11bf4363e838",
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
      "last_reading": "2026-12-07T01:00:00+00:00",
      "meter_number": "E-LMS",
      "interval_minutes": 60
     }
    ],
    "status": "Active",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "last_bill": "2026-12-02",
    "rate_name": "Large general service (demo)",
    "cycle_days": 30,
    "account_number": "TGE-103",
    "ledger_account": "UTIL",
    "service_address": "LMS campus (demo)"
   },
   {
    "id": "9fe4db60-39fe-4667-8a7d-8a74582140cd",
    "rate": 0.11,
    "meters": [
     {
      "id": "d92f15f0-57fb-4496-87bd-36b2b5d87d62",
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
      "last_reading": "2026-12-07T20:00:00+00:00",
      "meter_number": "E-OPM",
      "interval_minutes": 60
     }
    ],
    "status": "Active",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "last_bill": "2026-12-02",
    "rate_name": "Large general service (demo)",
    "cycle_days": 30,
    "account_number": "TGE-104",
    "ledger_account": "UTIL",
    "service_address": "OPM campus (demo)"
   },
   {
    "id": "53dad4d4-322a-4978-b7fe-9c6e395c8ecb",
    "rate": 0.11,
    "meters": [
     {
      "id": "6bfe6d2e-6948-4862-8881-8dc75dfc742f",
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
      "last_reading": "2026-12-07T20:00:00+00:00",
      "meter_number": "E-PGE",
      "interval_minutes": 60
     }
    ],
    "status": "Active",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "last_bill": "2026-12-02",
    "rate_name": "Large general service (demo)",
    "cycle_days": 30,
    "account_number": "TGE-105",
    "ledger_account": "UTIL",
    "service_address": "PGE campus (demo)"
   },
   {
    "id": "a4bfb63f-d3c6-412a-9554-a73c11246d7c",
    "rate": 0.1137,
    "meters": [
     {
      "id": "c8de901a-6b37-491c-bed2-727dd5d25cc7",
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
      "last_reading": "2026-12-07T20:00:00+00:00",
      "meter_number": "E-RBE",
      "interval_minutes": 60
     }
    ],
    "status": "Active",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "last_bill": "2026-12-02",
    "rate_name": "Large general service (demo)",
    "cycle_days": 30,
    "account_number": "TGE-106",
    "ledger_account": "UTIL",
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
    "id": "a5e279e1-ea50-4d03-a3b1-be36d7bf2a4f",
    "name": "Demo City Water (demo)",
    "phone": null,
    "vendor_key": null,
    "commodities": [
     "water"
    ]
   },
   {
    "id": "ace00154-6852-49c2-bb15-17cafa7a2520",
    "name": "Lone Star Gas (demo)",
    "phone": null,
    "vendor_key": null,
    "commodities": [
     "natural_gas"
    ]
   },
   {
    "id": "d30f5bda-dc06-4b0a-b4ad-0925a836ee1d",
    "name": "Texas Gridline Energy (demo)",
    "phone": null,
    "vendor_key": "V-POWER",
    "commodities": [
     "electricity"
    ]
   }
  ]
 },
 "energy_bills_overview": {
  "me": "de000000-0000-0000-0000-000000000001",
  "bills": [
   {
    "id": "83510e9a-5d0e-4745-aa43-838ce8aec17d",
    "lines": [],
    "ready": true,
    "usage": 72397,
    "amount": 7963.67,
    "demand": 230,
    "due_on": "2026-12-23",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-12-02",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-11-03",
    "account_number": "TGE-101",
    "estimated_read": false,
    "invoice_number": "TGE-CCE-18"
   },
   {
    "id": "4f86a118-ed43-4b7b-adc2-564ebdf18269",
    "lines": [
     {
      "kind": "energy",
      "amount": 25899.32,
      "description": "Energy charge (demo)"
     },
     {
      "kind": "demand",
      "amount": 7357.79,
      "description": "Demand charge (demo)"
     },
     {
      "kind": "late_fee",
      "amount": 187.4,
      "description": "Late payment charge (demo)"
     }
    ],
    "ready": true,
    "usage": 304041,
    "amount": 33444.51,
    "demand": 966,
    "due_on": "2026-12-23",
    "source": "simulated",
    "status": "Flagged",
    "findings": [
     {
      "est": 187,
      "kind": "bill_late_fee",
      "title": "Late fee of $187.40: account TGE-102, Nov 3 to Dec 2",
      "status": "Open",
      "description": "This bill carries a late fee of $187.40."
     }
    ],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-12-02",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-11-03",
    "account_number": "TGE-102",
    "estimated_read": false,
    "invoice_number": "TGE-FHS-18"
   },
   {
    "id": "e11b034e-14f0-49fe-b8f4-bd8b0db8dbfc",
    "lines": [],
    "ready": true,
    "usage": 136094,
    "amount": 14970.34,
    "demand": 437,
    "due_on": "2026-12-23",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-12-02",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-11-03",
    "account_number": "TGE-103",
    "estimated_read": false,
    "invoice_number": "TGE-LMS-18"
   },
   {
    "id": "14616d0e-ba3d-4d3b-9ee9-b27bd3ef1a51",
    "lines": [],
    "ready": true,
    "usage": 150856,
    "amount": 16594.16,
    "demand": 414,
    "due_on": "2026-12-23",
    "source": "simulated",
    "status": "Flagged",
    "findings": [
     {
      "est": 3835,
      "kind": "bill_jump",
      "title": "Bill for account TGE-104 is 30% above its usual cost",
      "status": "Open",
      "description": "The bill for Nov 3 to Dec 2 is $16,594.16, or $553.14 a day. Over the 14 bills before it this account averaged $425.32 a day."
     }
    ],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-12-02",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-11-03",
    "account_number": "TGE-104",
    "estimated_read": false,
    "invoice_number": "TGE-OPM-18"
   },
   {
    "id": "aea5d6d5-fd84-4ae3-895e-1cb596b896e9",
    "lines": [],
    "ready": true,
    "usage": 68848,
    "amount": 7573.28,
    "demand": 221,
    "due_on": "2026-12-23",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-12-02",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-11-03",
    "account_number": "TGE-105",
    "estimated_read": false,
    "invoice_number": "TGE-PGE-18"
   },
   {
    "id": "e16d3d9a-5a6f-4dad-9f78-57d4490c6bda",
    "lines": [],
    "ready": true,
    "usage": 78717,
    "amount": 12295.6,
    "demand": 253,
    "due_on": "2026-12-23",
    "source": "simulated",
    "status": "Flagged",
    "findings": [
     {
      "est": 3637,
      "kind": "bill_rate",
      "title": "Cost per unit up 42%: account TGE-106, Nov 3 to Dec 2",
      "status": "Open",
      "description": "This bill works out to $0.1562 a unit. Over the 14 bills before it the account averaged $0.1100."
     },
     {
      "est": 4498,
      "kind": "bill_jump",
      "title": "Bill for account TGE-106 is 58% above its usual cost",
      "status": "Open",
      "description": "The bill for Nov 3 to Dec 2 is $12,295.60, or $409.85 a day. Over the 14 bills before it this account averaged $259.92 a day."
     }
    ],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-12-02",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-11-03",
    "account_number": "TGE-106",
    "estimated_read": false,
    "invoice_number": "TGE-RBE-18"
   },
   {
    "id": "1bd2c64c-b270-4243-873d-abe4fd39c4f5",
    "lines": [],
    "ready": false,
    "usage": 118000,
    "amount": 1062,
    "demand": null,
    "due_on": "2026-12-19",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-11-29",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-10-31",
    "account_number": "DCW-2207",
    "estimated_read": false,
    "invoice_number": "DCW-261129"
   },
   {
    "id": "a2f0449a-4320-4865-a951-933e3e5512a1",
    "lines": [],
    "ready": true,
    "usage": 72780,
    "amount": 8005.8,
    "demand": 230,
    "due_on": "2026-11-23",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-11-02",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-10-04",
    "account_number": "TGE-101",
    "estimated_read": false,
    "invoice_number": "TGE-CCE-17"
   },
   {
    "id": "fc35c527-dd62-4426-8160-da5034881dfe",
    "lines": [],
    "ready": true,
    "usage": 305675,
    "amount": 33624.25,
    "demand": 966,
    "due_on": "2026-11-23",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-11-02",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-10-04",
    "account_number": "TGE-102",
    "estimated_read": false,
    "invoice_number": "TGE-FHS-17"
   },
   {
    "id": "2b8c3fff-d781-4dca-95f7-022f50bcfb40",
    "lines": [],
    "ready": true,
    "usage": 138281,
    "amount": 15210.91,
    "demand": 437,
    "due_on": "2026-11-23",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-11-02",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-10-04",
    "account_number": "TGE-103",
    "estimated_read": false,
    "invoice_number": "TGE-LMS-17"
   },
   {
    "id": "27966132-93ed-4ea8-be11-199336e784cc",
    "lines": [],
    "ready": true,
    "usage": 131003,
    "amount": 14410.33,
    "demand": 414,
    "due_on": "2026-11-23",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-11-02",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-10-04",
    "account_number": "TGE-104",
    "estimated_read": false,
    "invoice_number": "TGE-OPM-17"
   },
   {
    "id": "0158f910-0092-471c-8fe9-87a3e7ef5836",
    "lines": [],
    "ready": true,
    "usage": 69868,
    "amount": 7685.48,
    "demand": 221,
    "due_on": "2026-11-23",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-11-02",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-10-04",
    "account_number": "TGE-105",
    "estimated_read": false,
    "invoice_number": "TGE-PGE-17"
   },
   {
    "id": "a5b68f62-ed67-4ed3-9220-d5a30559f94a",
    "lines": [],
    "ready": true,
    "usage": 80058,
    "amount": 8806.38,
    "demand": 253,
    "due_on": "2026-11-23",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-11-02",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-10-04",
    "account_number": "TGE-106",
    "estimated_read": false,
    "invoice_number": "TGE-RBE-17"
   },
   {
    "id": "64c39b0a-24d2-4bb2-823a-b30db02a134e",
    "lines": [],
    "ready": false,
    "usage": 118000,
    "amount": 1062,
    "demand": null,
    "due_on": "2026-11-19",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-30",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-10-01",
    "account_number": "DCW-2207",
    "estimated_read": false,
    "invoice_number": "DCW-261030"
   },
   {
    "id": "70d196a6-8bb0-43f0-935e-b7fde4424a46",
    "lines": [],
    "ready": false,
    "usage": 960,
    "amount": 883.2,
    "demand": null,
    "due_on": "2026-11-09",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-20",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-09-21",
    "account_number": "LSG-401",
    "estimated_read": false,
    "invoice_number": "LSG-CCE-1"
   },
   {
    "id": "66cb5702-787e-463c-9f13-70a875e09efb",
    "lines": [],
    "ready": false,
    "usage": 960,
    "amount": 883.2,
    "demand": null,
    "due_on": "2026-11-05",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-16",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-09-17",
    "account_number": "LSG-402",
    "estimated_read": false,
    "invoice_number": "LSG-LMS-1"
   },
   {
    "id": "9dea2c20-58c5-4c44-bff6-5795297cfefc",
    "lines": [],
    "ready": false,
    "usage": 960,
    "amount": 883.2,
    "demand": null,
    "due_on": "2026-11-01",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-12",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-09-13",
    "account_number": "LSG-403",
    "estimated_read": false,
    "invoice_number": "LSG-OPM-1"
   },
   {
    "id": "79d984db-80a4-4869-a56c-a0c92ac00620",
    "lines": [],
    "ready": false,
    "usage": 960,
    "amount": 883.2,
    "demand": null,
    "due_on": "2026-10-28",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-08",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-09-09",
    "account_number": "LSG-404",
    "estimated_read": false,
    "invoice_number": "LSG-PGE-1"
   },
   {
    "id": "c2ee5515-9bd3-495a-821b-b4fed4a21229",
    "lines": [],
    "ready": true,
    "usage": 74339,
    "amount": 8177.29,
    "demand": 230,
    "due_on": "2026-10-24",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-03",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-09-04",
    "account_number": "TGE-101",
    "estimated_read": false,
    "invoice_number": "TGE-CCE-16"
   },
   {
    "id": "ee14304b-9ba6-4d84-a2b4-f0088471fa76",
    "lines": [],
    "ready": true,
    "usage": 312225,
    "amount": 34344.75,
    "demand": 966,
    "due_on": "2026-10-24",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-03",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-09-04",
    "account_number": "TGE-102",
    "estimated_read": false,
    "invoice_number": "TGE-FHS-16"
   },
   {
    "id": "c48a92ad-0ee5-4887-9980-b75656a97655",
    "lines": [],
    "ready": true,
    "usage": 141245,
    "amount": 15536.95,
    "demand": 437,
    "due_on": "2026-10-24",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-03",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-09-04",
    "account_number": "TGE-103",
    "estimated_read": false,
    "invoice_number": "TGE-LMS-16"
   },
   {
    "id": "6e573e5c-7361-458f-9f39-7373df098d27",
    "lines": [],
    "ready": true,
    "usage": 133811,
    "amount": 14719.21,
    "demand": 414,
    "due_on": "2026-10-24",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-03",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-09-04",
    "account_number": "TGE-104",
    "estimated_read": false,
    "invoice_number": "TGE-OPM-16"
   },
   {
    "id": "1cecab0c-e87d-4c59-828d-da307561aa28",
    "lines": [],
    "ready": true,
    "usage": 71366,
    "amount": 7850.26,
    "demand": 221,
    "due_on": "2026-10-24",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-03",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-09-04",
    "account_number": "TGE-105",
    "estimated_read": false,
    "invoice_number": "TGE-PGE-16"
   },
   {
    "id": "f65a6804-ebce-4252-983a-5321d092a269",
    "lines": [],
    "ready": true,
    "usage": 81773,
    "amount": 8995.03,
    "demand": 253,
    "due_on": "2026-10-24",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-03",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-09-04",
    "account_number": "TGE-106",
    "estimated_read": false,
    "invoice_number": "TGE-RBE-16"
   },
   {
    "id": "b0e661fe-9858-4fda-bd6d-7c11c997e4a5",
    "lines": [],
    "ready": false,
    "usage": 118000,
    "amount": 1062,
    "demand": null,
    "due_on": "2026-10-20",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-09-30",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-09-01",
    "account_number": "DCW-2207",
    "estimated_read": false,
    "invoice_number": "DCW-260930"
   },
   {
    "id": "2adc2a77-66e8-4e06-bc3a-32f53c1ef3f3",
    "lines": [],
    "ready": false,
    "usage": 1020,
    "amount": 938.4,
    "demand": null,
    "due_on": "2026-10-10",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-09-20",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-08-22",
    "account_number": "LSG-401",
    "estimated_read": false,
    "invoice_number": "LSG-CCE-2"
   },
   {
    "id": "b5152b84-bee6-49c0-81b2-984687d00e8b",
    "lines": [],
    "ready": false,
    "usage": 1020,
    "amount": 938.4,
    "demand": null,
    "due_on": "2026-10-06",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-09-16",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-08-18",
    "account_number": "LSG-402",
    "estimated_read": false,
    "invoice_number": "LSG-LMS-2"
   },
   {
    "id": "5233d29b-2dd4-4c32-9b25-eb76974ea55a",
    "lines": [],
    "ready": false,
    "usage": 1020,
    "amount": 938.4,
    "demand": null,
    "due_on": "2026-10-02",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-09-12",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-08-14",
    "account_number": "LSG-403",
    "estimated_read": false,
    "invoice_number": "LSG-OPM-2"
   },
   {
    "id": "47c18b2b-06a3-4ced-b6bd-a544f8a93fb2",
    "lines": [],
    "ready": false,
    "usage": 1020,
    "amount": 938.4,
    "demand": null,
    "due_on": "2026-09-28",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-09-08",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-08-10",
    "account_number": "LSG-404",
    "estimated_read": false,
    "invoice_number": "LSG-PGE-2"
   },
   {
    "id": "4ba3e8b9-36fb-4caf-999c-ee2f183d28f5",
    "lines": [],
    "ready": true,
    "usage": 72901,
    "amount": 8019.11,
    "demand": 230,
    "due_on": "2026-09-24",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-09-03",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-08-05",
    "account_number": "TGE-101",
    "estimated_read": false,
    "invoice_number": "TGE-CCE-15"
   },
   {
    "id": "a20f78c9-1f6c-48c3-8963-b89b38dbcfa4",
    "lines": [],
    "ready": true,
    "usage": 306186,
    "amount": 33680.46,
    "demand": 966,
    "due_on": "2026-09-24",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-09-03",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-08-05",
    "account_number": "TGE-102",
    "estimated_read": false,
    "invoice_number": "TGE-FHS-15"
   },
   {
    "id": "b00bddb0-6cd5-4855-a1e6-690d03cc9e77",
    "lines": [],
    "ready": true,
    "usage": 138513,
    "amount": 15236.43,
    "demand": 437,
    "due_on": "2026-09-24",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-09-03",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-08-05",
    "account_number": "TGE-103",
    "estimated_read": false,
    "invoice_number": "TGE-LMS-15"
   },
   {
    "id": "be15243c-93e2-40ec-a4fb-949561577c84",
    "lines": [],
    "ready": true,
    "usage": 131222,
    "amount": 14434.42,
    "demand": 414,
    "due_on": "2026-09-24",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-09-03",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-08-05",
    "account_number": "TGE-104",
    "estimated_read": false,
    "invoice_number": "TGE-OPM-15"
   },
   {
    "id": "c2c57737-3091-4e83-8cd7-02a76e4264d1",
    "lines": [],
    "ready": true,
    "usage": 69985,
    "amount": 7698.35,
    "demand": 221,
    "due_on": "2026-09-24",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-09-03",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-08-05",
    "account_number": "TGE-105",
    "estimated_read": false,
    "invoice_number": "TGE-PGE-15"
   },
   {
    "id": "a0fde31a-5903-4ac4-8fab-29b8e09775a6",
    "lines": [],
    "ready": true,
    "usage": 80191,
    "amount": 8821.01,
    "demand": 253,
    "due_on": "2026-09-24",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-09-03",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-08-05",
    "account_number": "TGE-106",
    "estimated_read": false,
    "invoice_number": "TGE-RBE-15"
   },
   {
    "id": "d36fe2c9-6a47-4f34-9cbf-96ab990ecded",
    "lines": [],
    "ready": false,
    "usage": 118000,
    "amount": 1062,
    "demand": null,
    "due_on": "2026-09-20",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-08-31",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-08-02",
    "account_number": "DCW-2207",
    "estimated_read": false,
    "invoice_number": "DCW-260831"
   },
   {
    "id": "f9fe1f12-9b66-4fec-9207-d398e7e5d08d",
    "lines": [],
    "ready": false,
    "usage": 1080,
    "amount": 993.6,
    "demand": null,
    "due_on": "2026-09-10",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-08-21",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-07-23",
    "account_number": "LSG-401",
    "estimated_read": false,
    "invoice_number": "LSG-CCE-3"
   },
   {
    "id": "bfa8f296-2032-4b9d-b3a0-e7e4999221f3",
    "lines": [],
    "ready": false,
    "usage": 1080,
    "amount": 993.6,
    "demand": null,
    "due_on": "2026-09-06",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-08-17",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-07-19",
    "account_number": "LSG-402",
    "estimated_read": false,
    "invoice_number": "LSG-LMS-3"
   },
   {
    "id": "9d07334b-ac29-4e5a-ba3b-9a7349309502",
    "lines": [],
    "ready": false,
    "usage": 1080,
    "amount": 993.6,
    "demand": null,
    "due_on": "2026-09-02",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-08-13",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-07-15",
    "account_number": "LSG-403",
    "estimated_read": false,
    "invoice_number": "LSG-OPM-3"
   },
   {
    "id": "df276dcd-e72f-4593-8895-544dd12ea947",
    "lines": [],
    "ready": false,
    "usage": 1080,
    "amount": 993.6,
    "demand": null,
    "due_on": "2026-08-29",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-08-09",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-07-11",
    "account_number": "LSG-404",
    "estimated_read": false,
    "invoice_number": "LSG-PGE-3"
   },
   {
    "id": "1c5a1764-61c6-46da-8756-56bdf6c54957",
    "lines": [],
    "ready": true,
    "usage": 68846,
    "amount": 7573.06,
    "demand": 230,
    "due_on": "2026-08-25",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-08-04",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-07-06",
    "account_number": "TGE-101",
    "estimated_read": false,
    "invoice_number": "TGE-CCE-14"
   },
   {
    "id": "68f7bc84-2da0-46e2-86b7-81420babc424",
    "lines": [],
    "ready": true,
    "usage": 289152,
    "amount": 31806.72,
    "demand": 966,
    "due_on": "2026-08-25",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-08-04",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-07-06",
    "account_number": "TGE-102",
    "estimated_read": false,
    "invoice_number": "TGE-FHS-14"
   },
   {
    "id": "f4af9668-1347-457d-b7ff-c75b9336717f",
    "lines": [],
    "ready": true,
    "usage": 130807,
    "amount": 14388.77,
    "demand": 437,
    "due_on": "2026-08-25",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-08-04",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-07-06",
    "account_number": "TGE-103",
    "estimated_read": false,
    "invoice_number": "TGE-LMS-14"
   },
   {
    "id": "a9729595-2938-448b-aa55-cbcd92f450be",
    "lines": [],
    "ready": true,
    "usage": 123922,
    "amount": 13631.42,
    "demand": 414,
    "due_on": "2026-08-25",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-08-04",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-07-06",
    "account_number": "TGE-104",
    "estimated_read": false,
    "invoice_number": "TGE-OPM-14"
   },
   {
    "id": "b6b677c5-5f27-4f6a-a2e5-68fb84e3f83e",
    "lines": [],
    "ready": true,
    "usage": 66092,
    "amount": 7270.12,
    "demand": 221,
    "due_on": "2026-08-25",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-08-04",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-07-06",
    "account_number": "TGE-105",
    "estimated_read": false,
    "invoice_number": "TGE-PGE-14"
   },
   {
    "id": "dad01145-5966-46d3-b129-acad77662c44",
    "lines": [],
    "ready": true,
    "usage": 75730,
    "amount": 8330.3,
    "demand": 253,
    "due_on": "2026-08-25",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-08-04",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-07-06",
    "account_number": "TGE-106",
    "estimated_read": false,
    "invoice_number": "TGE-RBE-14"
   },
   {
    "id": "8bb28450-2a46-4f28-b2a1-8dd0922e0d50",
    "lines": [],
    "ready": false,
    "usage": 118000,
    "amount": 1062,
    "demand": null,
    "due_on": "2026-08-21",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-08-01",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-07-03",
    "account_number": "DCW-2207",
    "estimated_read": false,
    "invoice_number": "DCW-260801"
   },
   {
    "id": "5704fc3f-974f-4c30-968c-3e755cb95ff0",
    "lines": [],
    "ready": false,
    "usage": 1140,
    "amount": 1048.8,
    "demand": null,
    "due_on": "2026-08-11",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-07-22",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-06-23",
    "account_number": "LSG-401",
    "estimated_read": false,
    "invoice_number": "LSG-CCE-4"
   }
  ],
  "month": {
   "amount": 93903.56,
   "flagged": 3,
   "received": 7,
   "requested": 0
  },
  "intake": [
   {
    "id": "7658b299-3d09-4d15-9d5a-6229a63fc493",
    "source": "upload",
    "document": "Texas Gridline bill, Oak Park Middle (demo).pdf",
    "proposed": {},
    "file_name": "Texas Gridline bill, Oak Park Middle (demo).pdf",
    "proposed_by": null,
    "received_at": "2026-12-06T21:56:56.925604+00:00",
    "received_by": "Jordan Vale",
    "storage_path": null
   }
  ],
  "allowed": true,
  "accounts": [
   {
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "account_number": "DCW-2207"
   },
   {
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "account_number": "LSG-401"
   },
   {
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "account_number": "LSG-402"
   },
   {
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "account_number": "LSG-403"
   },
   {
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "account_number": "LSG-404"
   },
   {
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "account_number": "TGE-101"
   },
   {
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "account_number": "TGE-102"
   },
   {
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "account_number": "TGE-103"
   },
   {
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "account_number": "TGE-104"
   },
   {
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "account_number": "TGE-105"
   },
   {
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "account_number": "TGE-106"
   }
  ],
  "expected": [
   {
    "sample": true,
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "days_late": 20,
    "cycle_days": 30,
    "expected_by": "2026-11-17",
    "account_number": "LSG-404",
    "last_bill_ends": "2026-10-08"
   },
   {
    "sample": true,
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "days_late": 16,
    "cycle_days": 30,
    "expected_by": "2026-11-21",
    "account_number": "LSG-403",
    "last_bill_ends": "2026-10-12"
   },
   {
    "sample": true,
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "days_late": 12,
    "cycle_days": 30,
    "expected_by": "2026-11-25",
    "account_number": "LSG-402",
    "last_bill_ends": "2026-10-16"
   },
   {
    "sample": true,
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "days_late": 8,
    "cycle_days": 30,
    "expected_by": "2026-11-29",
    "account_number": "LSG-401",
    "last_bill_ends": "2026-10-20"
   },
   {
    "sample": true,
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "days_late": 0,
    "cycle_days": 30,
    "expected_by": "2027-01-08",
    "account_number": "DCW-2207",
    "last_bill_ends": "2026-11-29"
   },
   {
    "sample": true,
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "days_late": 0,
    "cycle_days": 30,
    "expected_by": "2027-01-11",
    "account_number": "TGE-105",
    "last_bill_ends": "2026-12-02"
   },
   {
    "sample": true,
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "days_late": 0,
    "cycle_days": 30,
    "expected_by": "2027-01-11",
    "account_number": "TGE-106",
    "last_bill_ends": "2026-12-02"
   },
   {
    "sample": true,
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "days_late": 0,
    "cycle_days": 30,
    "expected_by": "2027-01-11",
    "account_number": "TGE-101",
    "last_bill_ends": "2026-12-02"
   },
   {
    "sample": true,
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "days_late": 0,
    "cycle_days": 30,
    "expected_by": "2027-01-11",
    "account_number": "TGE-102",
    "last_bill_ends": "2026-12-02"
   },
   {
    "sample": true,
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "days_late": 0,
    "cycle_days": 30,
    "expected_by": "2027-01-11",
    "account_number": "TGE-103",
    "last_bill_ends": "2026-12-02"
   },
   {
    "sample": true,
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "days_late": 0,
    "cycle_days": 30,
    "expected_by": "2027-01-11",
    "account_number": "TGE-104",
    "last_bill_ends": "2026-12-02"
   }
  ],
  "can_enter": true,
  "can_review": true,
  "can_request": true
 },
 "energy_equipment_overview": {
  "roles": [
   {
    "unit": "on/off",
    "label": "Running (on or off)",
    "value": "run_status"
   },
   {
    "unit": "°F",
    "label": "Room temperature",
    "value": "zone_temp"
   },
   {
    "unit": "°F",
    "label": "Room temperature setpoint",
    "value": "zone_setpoint"
   },
   {
    "unit": "°F",
    "label": "Supply air temperature",
    "value": "supply_air_temp"
   },
   {
    "unit": "°F",
    "label": "Return air temperature",
    "value": "return_air_temp"
   },
   {
    "unit": "°F",
    "label": "Outside air temperature",
    "value": "outside_air_temp"
   },
   {
    "unit": "%",
    "label": "Heating valve or stage (%)",
    "value": "heating_valve"
   },
   {
    "unit": "%",
    "label": "Cooling valve or stage (%)",
    "value": "cooling_valve"
   },
   {
    "unit": "%",
    "label": "Outside air damper (%)",
    "value": "damper"
   },
   {
    "unit": "%",
    "label": "Fan speed (%)",
    "value": "fan_speed"
   },
   {
    "unit": "kW",
    "label": "Power (kW)",
    "value": "power_kw"
   },
   {
    "unit": "kWh",
    "label": "Energy (kWh)",
    "value": "energy_kwh"
   },
   {
    "unit": null,
    "label": "Flow",
    "value": "flow"
   },
   {
    "unit": "on/off",
    "label": "Occupied (yes or no)",
    "value": "occupancy"
   },
   {
    "unit": null,
    "label": "Other",
    "value": "other"
   }
  ],
  "sites": [
   {
    "id": "7fe9cddd-f0f3-4519-bfbb-196c3e9e5a04",
    "name": "Main building",
    "label": "Cypress Creek Elementary (demo)",
    "location_key": "CCE"
   },
   {
    "id": "4baf7e66-4c1b-4784-bd6c-c24ab14e0e80",
    "name": "Main building",
    "label": "Founders High (demo)",
    "location_key": "FHS"
   },
   {
    "id": "f2328053-80bc-4e28-8172-87aae041d77b",
    "name": "Main building",
    "label": "Lakeview Middle (demo)",
    "location_key": "LMS"
   },
   {
    "id": "4e4860f5-0a01-4b99-80b6-525ceb6bca41",
    "name": "Main building",
    "label": "Oak Park Middle (demo)",
    "location_key": "OPM"
   },
   {
    "id": "41d9eebc-f134-4631-91b2-bd4c7d560784",
    "name": "Main building",
    "label": "Pecan Grove Elementary (demo)",
    "location_key": "PGE"
   },
   {
    "id": "66fe5e16-813b-4414-a5d0-2ea596aa8c45",
    "name": "Main building",
    "label": "Riverbend Elementary (demo)",
    "location_key": "RBE"
   }
  ],
  "types": [
   {
    "label": "Air handling unit",
    "value": "ahu"
   },
   {
    "label": "Rooftop unit",
    "value": "rtu"
   },
   {
    "label": "VAV box",
    "value": "vav"
   },
   {
    "label": "Chiller",
    "value": "chiller"
   },
   {
    "label": "Boiler",
    "value": "boiler"
   },
   {
    "label": "Pump",
    "value": "pump"
   },
   {
    "label": "Cooling tower",
    "value": "cooling_tower"
   },
   {
    "label": "Heat pump",
    "value": "heat_pump"
   },
   {
    "label": "Exhaust fan",
    "value": "exhaust_fan"
   },
   {
    "label": "Lighting panel or zone",
    "value": "lighting"
   },
   {
    "label": "Electric, gas or water meter",
    "value": "meter"
   },
   {
    "label": "Other equipment",
    "value": "other"
   }
  ],
  "allowed": true,
  "gateways": [],
  "unmapped": [
   {
    "at": "2026-12-07T21:56:56.925604+00:00",
    "id": "16083c09-2d5a-40cf-8057-15ef25d3a007",
    "name": "Lakeview AHU-2 fan status (demo)",
    "unit": "on/off",
    "value": 1,
    "sample": true,
    "address": "sim/lms/ahu2/run",
    "connection": "Demo simulator"
   },
   {
    "at": "2026-12-07T21:56:56.925604+00:00",
    "id": "da2c523d-67bd-41e6-a52a-7e97917a4e85",
    "name": "Lakeview AHU-2 supply air (demo)",
    "unit": "degF",
    "value": 56.4,
    "sample": true,
    "address": "sim/lms/ahu2/sat",
    "connection": "Demo simulator"
   }
  ],
  "can_setup": true,
  "equipment": [
   {
    "id": "8914c6fd-b018-4ce3-9e4b-abf82a29c5eb",
    "name": "AHU-1 (demo)",
    "open": 1,
    "site": "Cypress Creek Elementary (demo)",
    "type": "Air handling unit",
    "asset": null,
    "under": null,
    "points": [
     {
      "at": "2026-12-07T21:00:00+00:00",
      "id": "fbcbb789-a393-4f67-a5ca-38d2c7589199",
      "name": "AHU-1 (demo) run status",
      "role": "Running (on or off)",
      "unit": "on/off",
      "value": 1,
      "writable_at_source": false
     },
     {
      "at": "2026-12-07T21:00:00+00:00",
      "id": "e31e73b5-cb60-45b6-a2b5-6e353d6c762a",
      "name": "AHU-1 (demo) supply air temp",
      "role": "Supply air temperature",
      "unit": "degF",
      "value": 60.2,
      "writable_at_source": false
     },
     {
      "at": "2026-12-07T21:00:00+00:00",
      "id": "22796d1a-66f8-47c5-8992-ef1c33ab9008",
      "name": "AHU-1 (demo) heating valve",
      "role": "Heating valve or stage (%)",
      "unit": "%",
      "value": 35,
      "writable_at_source": false
     },
     {
      "at": "2026-12-07T21:00:00+00:00",
      "id": "4fddd3fc-69b5-4b2b-8344-ce75232e5b2a",
      "name": "AHU-1 (demo) cooling valve",
      "role": "Cooling valve or stage (%)",
      "unit": "%",
      "value": 60,
      "writable_at_source": false
     }
    ],
    "sample": true,
    "serves": "Classroom wing"
   },
   {
    "id": "8761c04e-6fc4-4d42-86d5-e9bd2166dd7b",
    "name": "RTU-1 (demo)",
    "open": 1,
    "site": "Founders High (demo)",
    "type": "Rooftop unit",
    "asset": null,
    "under": null,
    "points": [
     {
      "at": "2026-12-07T21:00:00+00:00",
      "id": "0d8ff1d0-fc9a-4f1b-9ace-507469e65e23",
      "name": "RTU-1 (demo) run status",
      "role": "Running (on or off)",
      "unit": "on/off",
      "value": 1,
      "writable_at_source": false
     },
     {
      "at": "2026-12-07T21:00:00+00:00",
      "id": "687a4565-27d3-4f8c-aba8-dc73df08e43e",
      "name": "RTU-1 (demo) zone temp",
      "role": "Room temperature",
      "unit": "degF",
      "value": 72.7,
      "writable_at_source": false
     },
     {
      "at": "2026-12-07T21:00:00+00:00",
      "id": "2307798b-d2a4-471c-a0c1-6b79343fbdad",
      "name": "RTU-1 (demo) zone setpoint",
      "role": "Room temperature setpoint",
      "unit": "degF",
      "value": 72,
      "writable_at_source": false
     },
     {
      "at": "2026-12-07T21:00:00+00:00",
      "id": "0ff94610-9b8b-47a4-883d-873f8fd7e341",
      "name": "RTU-1 (demo) power kw",
      "role": "Power (kW)",
      "unit": "kW",
      "value": 15.2,
      "writable_at_source": false
     }
    ],
    "sample": true,
    "serves": "Gym"
   },
   {
    "id": "55af1346-9464-4914-a7a6-ab01fccb1782",
    "name": "RTU-3 (demo)",
    "open": 0,
    "site": "Riverbend Elementary (demo)",
    "type": "Rooftop unit",
    "asset": null,
    "under": null,
    "points": [
     {
      "at": "2026-12-07T21:00:00+00:00",
      "id": "9cc16e07-7467-49c0-bad3-3a99cf9a99f3",
      "name": "RTU-3 (demo) run status",
      "role": "Running (on or off)",
      "unit": "on/off",
      "value": 1,
      "writable_at_source": false
     },
     {
      "at": "2026-12-07T21:00:00+00:00",
      "id": "3e2b9119-55e3-4d40-8fe4-0c6ee943bbcd",
      "name": "RTU-3 (demo) zone temp",
      "role": "Room temperature",
      "unit": "degF",
      "value": 72.5,
      "writable_at_source": false
     },
     {
      "at": "2026-12-07T21:00:00+00:00",
      "id": "96e1911d-9f3a-4e1b-b940-58234c781e4c",
      "name": "RTU-3 (demo) zone setpoint",
      "role": "Room temperature setpoint",
      "unit": "degF",
      "value": 72,
      "writable_at_source": false
     },
     {
      "at": "2026-12-07T21:00:00+00:00",
      "id": "4e58e1bb-bd1b-4339-a3d3-08ed94665b9f",
      "name": "RTU-3 (demo) power kw",
      "role": "Power (kW)",
      "unit": "kW",
      "value": 9.5,
      "writable_at_source": false
     }
    ],
    "sample": true,
    "serves": "Rooms 101 to 118"
   }
  ],
  "read_only": true,
  "can_manage": true,
  "connections": [
   {
    "id": "c642314e-aae9-4d08-8370-49d69d3ba209",
    "name": "Demo simulator",
    "points": 14,
    "sample": true,
    "status": "Connected",
    "address": null,
    "enabled": true,
    "gateway": null,
    "last_ok": "2026-12-07T21:56:56.925604+00:00",
    "protocol": "simulator",
    "unmapped": 2,
    "last_error": null,
    "poll_seconds": 300
   }
  ],
  "codes_waiting": 0
 },
 "point_history": {
  "unit": "on/off",
  "hours": [
   {
    "t": "2026-12-06T21:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-06T22:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-06T23:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-07T00:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-07T01:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-07T02:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-07T03:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-07T04:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-07T05:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-07T06:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-07T07:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-07T08:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-07T09:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-07T10:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-07T11:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-07T12:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-07T13:00:00+00:00",
    "v": 1
   },
   {
    "t": "2026-12-07T14:00:00+00:00",
    "v": 1
   },
   {
    "t": "2026-12-07T15:00:00+00:00",
    "v": 1
   },
   {
    "t": "2026-12-07T16:00:00+00:00",
    "v": 1
   },
   {
    "t": "2026-12-07T17:00:00+00:00",
    "v": 1
   },
   {
    "t": "2026-12-07T18:00:00+00:00",
    "v": 1
   },
   {
    "t": "2026-12-07T19:00:00+00:00",
    "v": 1
   },
   {
    "t": "2026-12-07T20:00:00+00:00",
    "v": 1
   },
   {
    "t": "2026-12-07T21:00:00+00:00",
    "v": 1
   }
  ],
  "meter": "AHU-1 (demo) run status",
  "sample": true,
  "allowed": true
 },
 "energy_budget_overview": {
  "sites": [
   {
    "id": "66fe5e16-813b-4414-a5d0-2ea596aa8c45",
    "name": "Main building",
    "label": "Riverbend Elementary (demo)",
    "actual": 30159,
    "months": 3,
    "sample": true,
    "budget_year": 104400,
    "location_key": "RBE",
    "variance_pct": 15.6,
    "budget_to_date": 26100,
    "weather_station": null
   },
   {
    "id": "4e4860f5-0a01-4b99-80b6-525ceb6bca41",
    "name": "Main building",
    "label": "Oak Park Middle (demo)",
    "actual": 46061,
    "months": 3,
    "sample": true,
    "budget_year": 170400,
    "location_key": "OPM",
    "variance_pct": 8.1,
    "budget_to_date": 42600,
    "weather_station": null
   },
   {
    "id": "7fe9cddd-f0f3-4519-bfbb-196c3e9e5a04",
    "name": "Main building",
    "label": "Cypress Creek Elementary (demo)",
    "actual": 24418,
    "months": 3,
    "sample": true,
    "budget_year": 94800,
    "location_key": "CCE",
    "variance_pct": 3,
    "budget_to_date": 23700,
    "weather_station": null
   },
   {
    "id": "4baf7e66-4c1b-4784-bd6c-c24ab14e0e80",
    "name": "Main building",
    "label": "Founders High (demo)",
    "actual": 102552,
    "months": 3,
    "sample": true,
    "budget_year": 398400,
    "location_key": "FHS",
    "variance_pct": 3,
    "budget_to_date": 99600,
    "weather_station": null
   },
   {
    "id": "f2328053-80bc-4e28-8172-87aae041d77b",
    "name": "Main building",
    "label": "Lakeview Middle (demo)",
    "actual": 46244,
    "months": 3,
    "sample": true,
    "budget_year": 180000,
    "location_key": "LMS",
    "variance_pct": 2.8,
    "budget_to_date": 45000,
    "weather_station": null
   },
   {
    "id": "41d9eebc-f134-4631-91b2-bd4c7d560784",
    "name": "Main building",
    "label": "Pecan Grove Elementary (demo)",
    "actual": 23374,
    "months": 3,
    "sample": true,
    "budget_year": 91200,
    "location_key": "PGE",
    "variance_pct": 2.5,
    "budget_to_date": 22800,
    "weather_station": "DEMO-SIM"
   }
  ],
  "totals": {
   "actual": 272808,
   "budget_year": 1039200,
   "budget_to_date": 259800
  },
  "allowed": true,
  "can_set": true,
  "weather": {
   "days": 561,
   "latest": "2026-12-07",
   "sample": true,
   "stations": 1
  },
  "forecast": [
   {
    "low": 28886,
    "high": 30652,
    "basis": "The bill for the same month last year ($28,880) times how the last three bills compare with a year earlier (100%, 100%, 106%).",
    "expected": 29507,
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "account_number": "TGE-102",
    "last_bill_ends": "2026-12-02"
   },
   {
    "low": 12380,
    "high": 15209,
    "basis": "The bill for the same month last year ($12,377) times how the last three bills compare with a year earlier (100%, 100%, 123%).",
    "expected": 13337,
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "account_number": "TGE-104",
    "last_bill_ends": "2026-12-02"
   },
   {
    "low": 13067,
    "high": 13721,
    "basis": "The bill for the same month last year ($13,065) times how the last three bills compare with a year earlier (100%, 100%, 105%).",
    "expected": 13300,
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "account_number": "TGE-103",
    "last_bill_ends": "2026-12-02"
   },
   {
    "low": 7565,
    "high": 11269,
    "basis": "The bill for the same month last year ($7,564) times how the last three bills compare with a year earlier (100%, 100%, 149%).",
    "expected": 8808,
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "account_number": "TGE-106",
    "last_bill_ends": "2026-12-02"
   },
   {
    "low": 6878,
    "high": 7299,
    "basis": "The bill for the same month last year ($6,876) times how the last three bills compare with a year earlier (100%, 100%, 106%).",
    "expected": 7026,
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "account_number": "TGE-101",
    "last_bill_ends": "2026-12-02"
   },
   {
    "low": 6603,
    "high": 6941,
    "basis": "The bill for the same month last year ($5,677) times how the last three bills compare with a year earlier (116%, 117%, 122%).",
    "expected": 6723,
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "account_number": "TGE-105",
    "last_bill_ends": "2026-12-02"
   },
   {
    "low": null,
    "high": null,
    "basis": null,
    "expected": null,
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "account_number": "DCW-2207",
    "last_bill_ends": "2026-11-29"
   },
   {
    "low": null,
    "high": null,
    "basis": null,
    "expected": null,
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "account_number": "LSG-401",
    "last_bill_ends": "2026-10-20"
   },
   {
    "low": null,
    "high": null,
    "basis": null,
    "expected": null,
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "account_number": "LSG-402",
    "last_bill_ends": "2026-10-16"
   },
   {
    "low": null,
    "high": null,
    "basis": null,
    "expected": null,
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "account_number": "LSG-403",
    "last_bill_ends": "2026-10-12"
   },
   {
    "low": null,
    "high": null,
    "basis": null,
    "expected": null,
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "account_number": "LSG-404",
    "last_bill_ends": "2026-10-08"
   }
  ],
  "forecast_total": {
   "low": 75379,
   "high": 85091,
   "without": 5,
   "accounts": 6,
   "expected": 78701
  },
  "fiscal_year_starts": "2026-09-01"
 },
 "meter_profile": {
  "unit": "kWh",
  "hours": [
   {
    "t": "2026-12-05T21:00:00+00:00",
    "v": 214.2
   },
   {
    "t": "2026-12-05T22:00:00+00:00",
    "v": 201.6
   },
   {
    "t": "2026-12-05T23:00:00+00:00",
    "v": 203.7
   },
   {
    "t": "2026-12-06T00:00:00+00:00",
    "v": 197.4
   },
   {
    "t": "2026-12-06T01:00:00+00:00",
    "v": 197.4
   },
   {
    "t": "2026-12-06T02:00:00+00:00",
    "v": 197.4
   },
   {
    "t": "2026-12-06T03:00:00+00:00",
    "v": 210
   },
   {
    "t": "2026-12-06T04:00:00+00:00",
    "v": 214.2
   },
   {
    "t": "2026-12-06T05:00:00+00:00",
    "v": 203.7
   },
   {
    "t": "2026-12-06T06:00:00+00:00",
    "v": 578.8
   },
   {
    "t": "2026-12-06T07:00:00+00:00",
    "v": 524.2
   },
   {
    "t": "2026-12-06T08:00:00+00:00",
    "v": 551.5
   },
   {
    "t": "2026-12-06T09:00:00+00:00",
    "v": 567.8
   },
   {
    "t": "2026-12-06T10:00:00+00:00",
    "v": 578.8
   },
   {
    "t": "2026-12-06T11:00:00+00:00",
    "v": 216.3
   },
   {
    "t": "2026-12-06T12:00:00+00:00",
    "v": 205.8
   },
   {
    "t": "2026-12-06T13:00:00+00:00",
    "v": 203.7
   },
   {
    "t": "2026-12-06T14:00:00+00:00",
    "v": 201.6
   },
   {
    "t": "2026-12-06T15:00:00+00:00",
    "v": 220.5
   },
   {
    "t": "2026-12-06T16:00:00+00:00",
    "v": 212.1
   },
   {
    "t": "2026-12-06T17:00:00+00:00",
    "v": 205.8
   },
   {
    "t": "2026-12-06T18:00:00+00:00",
    "v": 207.9
   },
   {
    "t": "2026-12-06T19:00:00+00:00",
    "v": 205.8
   },
   {
    "t": "2026-12-06T20:00:00+00:00",
    "v": 199.5
   },
   {
    "t": "2026-12-06T21:00:00+00:00",
    "v": 205.8
   },
   {
    "t": "2026-12-06T22:00:00+00:00",
    "v": 203.7
   },
   {
    "t": "2026-12-06T23:00:00+00:00",
    "v": 203.7
   },
   {
    "t": "2026-12-07T00:00:00+00:00",
    "v": 212.1
   },
   {
    "t": "2026-12-07T01:00:00+00:00",
    "v": 222.6
   },
   {
    "t": "2026-12-07T02:00:00+00:00",
    "v": 207.9
   },
   {
    "t": "2026-12-07T03:00:00+00:00",
    "v": 212.1
   },
   {
    "t": "2026-12-07T04:00:00+00:00",
    "v": 197.4
   },
   {
    "t": "2026-12-07T05:00:00+00:00",
    "v": 216.3
   },
   {
    "t": "2026-12-07T06:00:00+00:00",
    "v": 567.8
   },
   {
    "t": "2026-12-07T07:00:00+00:00",
    "v": 551.5
   },
   {
    "t": "2026-12-07T08:00:00+00:00",
    "v": 518.7
   },
   {
    "t": "2026-12-07T09:00:00+00:00",
    "v": 567.8
   },
   {
    "t": "2026-12-07T10:00:00+00:00",
    "v": 518.7
   },
   {
    "t": "2026-12-07T11:00:00+00:00",
    "v": 197.4
   },
   {
    "t": "2026-12-07T12:00:00+00:00",
    "v": 471.2
   },
   {
    "t": "2026-12-07T13:00:00+00:00",
    "v": 806.4
   },
   {
    "t": "2026-12-07T14:00:00+00:00",
    "v": 873.6
   },
   {
    "t": "2026-12-07T15:00:00+00:00",
    "v": 848.4
   },
   {
    "t": "2026-12-07T16:00:00+00:00",
    "v": 882
   },
   {
    "t": "2026-12-07T17:00:00+00:00",
    "v": 814.8
   },
   {
    "t": "2026-12-07T18:00:00+00:00",
    "v": 882
   },
   {
    "t": "2026-12-07T19:00:00+00:00",
    "v": 865.2
   },
   {
    "t": "2026-12-07T20:00:00+00:00",
    "v": 831.6
   }
  ],
  "meter": "E-FHS",
  "sample": true,
  "allowed": true
 }
};
