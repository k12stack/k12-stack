// Recorded by scripts/energy-fixtures.mjs from the demo district. Do not edit by hand.
export const ENERGY = {
 "energy_command_center": {
  "use": [
   {
    "unit": "kWh",
    "last_30": 801292,
    "prior_30": 140568,
    "commodity": "electricity",
    "change_pct": null
   },
   {
    "unit": "gal",
    "last_30": 133268,
    "prior_30": 17778,
    "commodity": "water",
    "change_pct": null
   }
  ],
  "sites": [
   {
    "id": "3f476367-0617-4b06-88d2-a4603343b2e5",
    "eui": 40.8,
    "name": "Main building",
    "open": 3,
    "label": "Founders High (demo)",
    "worst": 67,
    "kwh_30": 304883,
    "at_risk": 4893,
    "cost_12m": 350881,
    "floor_area": 310000,
    "cost_per_sqft": 1.13
   },
   {
    "id": "40e41e88-c7b3-469c-b966-c3cd75630bb0",
    "eui": 40.9,
    "name": "Main building",
    "open": 3,
    "label": "Riverbend Elementary (demo)",
    "worst": 62,
    "kwh_30": 76803,
    "at_risk": 5805,
    "cost_12m": 95433,
    "floor_area": 78000,
    "cost_per_sqft": 1.22
   },
   {
    "id": "35a96efb-87f8-477e-9674-1a0a8f77feb7",
    "eui": 45.9,
    "name": "Main building",
    "open": 3,
    "label": "Oak Park Middle (demo)",
    "worst": 56,
    "kwh_30": 150513,
    "at_risk": 6360,
    "cost_12m": 152655,
    "floor_area": 136000,
    "cost_per_sqft": 1.12
   },
   {
    "id": "8afa97ac-c59d-4230-b2e3-9c7fed657d0a",
    "eui": 40.8,
    "name": "Main building",
    "open": 2,
    "label": "Cypress Creek Elementary (demo)",
    "worst": 45,
    "kwh_30": 72758,
    "at_risk": 1073,
    "cost_12m": 83547,
    "floor_area": 74000,
    "cost_per_sqft": 1.13
   },
   {
    "id": "522f76db-9517-497e-bc40-48d1cbb5fc21",
    "eui": 34.4,
    "name": "Main building",
    "open": 2,
    "label": "Pecan Grove Elementary (demo)",
    "worst": 27,
    "kwh_30": 67217,
    "at_risk": 925,
    "cost_12m": 81556,
    "floor_area": 81000,
    "cost_per_sqft": 1.01
   },
   {
    "id": "d83c21f9-ad29-4014-a644-78308b76413b",
    "eui": 37.7,
    "name": "Main building",
    "open": 1,
    "label": "Lakeview Middle (demo)",
    "worst": 4,
    "kwh_30": 129120,
    "at_risk": 0,
    "cost_12m": 158585,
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
  "cost_12m": 947166.67,
  "closed_30": {
   "resolved": 0,
   "dismissed": 0
  },
  "exceptions": [
   {
    "id": "f72fa265-5722-4c84-9414-a7f2ba221a3f",
    "kind": "overnight",
    "site": "Founders High (demo)",
    "meter": "E-FHS",
    "title": "Overnight electricity use is up 158% at Founders High (demo)",
    "sample": true,
    "status": "Open",
    "evidence": {
     "rate": 0.11,
     "unit": "kWh",
     "nights": 7,
     "cost_is": "an estimate: extra use a night times this account's billed rate times 30",
     "normal_nightly": 843.2,
     "recent_nightly": 2179.3
    },
    "meter_id": "40137232-5235-4bed-a83f-9cf666fd972a",
    "priority": 67,
    "severity": "High",
    "equipment": null,
    "confidence": 0.9,
    "first_seen": "2026-12-08T12:06:34.154438+00:00",
    "assigned_to": null,
    "description": "Between midnight and 4 a.m. this meter averaged 2179.3 kWh a night over the last week. Its normal over the four weeks before was 843.2.",
    "equipment_id": null,
    "likely_cause": "Equipment left running overnight: a schedule override, a failed controller, or lighting left on.",
    "needs_approval": true,
    "est_monthly_cost": 4409,
    "agent_can_resolve": false,
    "recommended_action": "Check the building's overnight schedule and any overrides set in the last two weeks."
   },
   {
    "id": "b3902a87-a3f1-4b08-9ed4-7016d8cfb038",
    "kind": "bill_rate",
    "site": "Riverbend Elementary (demo)",
    "meter": "E-RBE",
    "title": "Cost per unit up 42%: account TGE-106, Nov 4 to Dec 3",
    "sample": true,
    "status": "Open",
    "evidence": {
     "cost_is": "an estimate: the change in cost per unit times this bill's use, scaled to 30 days",
     "per_unit": 0.1562,
     "bills_compared": 14,
     "usual_per_unit": 0.11
    },
    "meter_id": "35e04300-537e-48c4-bbe7-80b80a378684",
    "priority": 62,
    "severity": "High",
    "equipment": null,
    "confidence": 0.75,
    "first_seen": "2026-12-08T12:06:34.154438+00:00",
    "assigned_to": null,
    "description": "This bill works out to $0.1562 a unit. Over the 14 bills before it the account averaged $0.1100.",
    "equipment_id": null,
    "likely_cause": "A rate or tariff change, a new rider or fee, a demand charge, or a contract that ended.",
    "needs_approval": true,
    "est_monthly_cost": 3635,
    "agent_can_resolve": false,
    "recommended_action": "Compare the rate lines with the last bill. Check the account's rate name and any contract end date."
   },
   {
    "id": "7b040b47-7fe1-4a4a-8dd1-e6d118acaba4",
    "kind": "bill_jump",
    "site": "Oak Park Middle (demo)",
    "meter": "E-OPM",
    "title": "Bill for account TGE-104 is 30% above its usual cost",
    "sample": true,
    "status": "Open",
    "evidence": {
     "amount": 16601.31,
     "per_day": 553.38,
     "usual_per_day": 425.32,
     "bills_compared": 14,
     "estimated_read": false
    },
    "meter_id": "6c415b65-6e82-41bb-b884-51a20e444a44",
    "priority": 56,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.8,
    "first_seen": "2026-12-08T12:06:34.154438+00:00",
    "assigned_to": null,
    "description": "The bill for Nov 4 to Dec 3 is $16,601.31, or $553.38 a day. Over the 14 bills before it this account averaged $425.32 a day.",
    "equipment_id": null,
    "likely_cause": "More use, a higher rate, a demand charge, or a billing error. The bill audit (next phase) will say which.",
    "needs_approval": true,
    "est_monthly_cost": 3842,
    "agent_can_resolve": false,
    "recommended_action": "Review the bill before it is paid."
   },
   {
    "id": "6ee7d3b6-2a88-4ba8-8db0-7403b89ec7d8",
    "kind": "bill_jump",
    "site": "Riverbend Elementary (demo)",
    "meter": "E-RBE",
    "title": "Bill for account TGE-106 is 58% above its usual cost",
    "sample": true,
    "status": "Open",
    "evidence": {
     "amount": 12289.04,
     "per_day": 409.63,
     "usual_per_day": 259.92,
     "bills_compared": 14,
     "estimated_read": false
    },
    "meter_id": "35e04300-537e-48c4-bbe7-80b80a378684",
    "priority": 56,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.8,
    "first_seen": "2026-12-08T12:06:34.154438+00:00",
    "assigned_to": null,
    "description": "The bill for Nov 4 to Dec 3 is $12,289.04, or $409.63 a day. Over the 14 bills before it this account averaged $259.92 a day.",
    "equipment_id": null,
    "likely_cause": "More use, a higher rate, a demand charge, or a billing error. The bill audit (next phase) will say which.",
    "needs_approval": true,
    "est_monthly_cost": 4492,
    "agent_can_resolve": false,
    "recommended_action": "Review the bill before it is paid."
   },
   {
    "id": "450846a6-3ba3-42e4-9efd-6667e3ac1ec1",
    "kind": "over_budget",
    "site": "Riverbend Elementary (demo)",
    "meter": null,
    "title": "Riverbend Elementary (demo) is 15% over its utility budget this year",
    "sample": true,
    "status": "Open",
    "evidence": {
     "actual": true,
     "budget": 26100,
     "months": 3,
     "cost_is": "the average amount over budget a month so far this fiscal year, from bills",
     "actual_cost": 30038,
     "fiscal_year_starts": "2026-09-01"
    },
    "meter_id": null,
    "priority": 51,
    "severity": "High",
    "equipment": null,
    "confidence": 0.9,
    "first_seen": "2026-12-08T12:06:34.154438+00:00",
    "assigned_to": null,
    "description": "Over the 3 months of this fiscal year that are fully billed, the utilities that have a budget cost $30,038 against a budget of $26,100.",
    "equipment_id": null,
    "likely_cause": "More use, a higher rate, or a budget set below last year's cost. The open items for this building say which.",
    "needs_approval": true,
    "est_monthly_cost": 1313,
    "agent_can_resolve": false,
    "recommended_action": "Work the open items for this building first; then decide whether the budget needs a transfer."
   },
   {
    "id": "866339a3-d850-4f16-b394-ce2ee71e4ab4",
    "kind": "overnight",
    "site": "Cypress Creek Elementary (demo)",
    "meter": "E-CCE",
    "title": "Overnight electricity use is up 164% at Cypress Creek Elementary (demo)",
    "sample": true,
    "status": "Open",
    "evidence": {
     "rate": 0.11,
     "unit": "kWh",
     "nights": 7,
     "cost_is": "an estimate: extra use a night times this account's billed rate times 30",
     "normal_nightly": 198.5,
     "recent_nightly": 523.5
    },
    "meter_id": "26a3706a-66ee-40e4-a8ca-124cf80a029c",
    "priority": 45,
    "severity": "High",
    "equipment": null,
    "confidence": 0.9,
    "first_seen": "2026-12-08T12:06:34.154438+00:00",
    "assigned_to": null,
    "description": "Between midnight and 4 a.m. this meter averaged 523.5 kWh a night over the last week. Its normal over the four weeks before was 198.5.",
    "equipment_id": null,
    "likely_cause": "Equipment left running overnight: a schedule override, a failed controller, or lighting left on.",
    "needs_approval": true,
    "est_monthly_cost": 1073,
    "agent_can_resolve": false,
    "recommended_action": "Check the building's overnight schedule and any overrides set in the last two weeks."
   },
   {
    "id": "fe9de71f-8d70-45c7-bf46-ed19beb64c56",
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
     "weekday_daily": 5081,
     "weekend_daily": 4878
    },
    "meter_id": "6c415b65-6e82-41bb-b884-51a20e444a44",
    "priority": 40,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.7,
    "first_seen": "2026-12-08T12:06:34.154438+00:00",
    "assigned_to": null,
    "description": "On 6 weekend days in the last three weeks this meter averaged 4878 kWh a day, against 5081 on weekdays.",
    "equipment_id": null,
    "likely_cause": "The building runs its occupied schedule on weekends, or an event schedule was never cleared.",
    "needs_approval": true,
    "est_monthly_cost": 1386,
    "agent_can_resolve": false,
    "recommended_action": "Compare the building's weekend schedule with what was actually booked there."
   },
   {
    "id": "9affe0b2-611a-467c-976f-517163eb58c6",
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
     "actual_cost": 45995,
     "fiscal_year_starts": "2026-09-01"
    },
    "meter_id": null,
    "priority": 38,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.9,
    "first_seen": "2026-12-08T12:06:34.154438+00:00",
    "assigned_to": null,
    "description": "Over the 3 months of this fiscal year that are fully billed, the utilities that have a budget cost $45,995 against a budget of $42,600.",
    "equipment_id": null,
    "likely_cause": "More use, a higher rate, or a budget set below last year's cost. The open items for this building say which.",
    "needs_approval": true,
    "est_monthly_cost": 1132,
    "agent_can_resolve": false,
    "recommended_action": "Work the open items for this building first; then decide whether the budget needs a transfer."
   },
   {
    "id": "48f4e49b-37f4-4b00-bd64-7ce331cecb90",
    "kind": "overnight",
    "site": "Pecan Grove Elementary (demo)",
    "meter": "W-PGE",
    "title": "Overnight water use is up 2142% at Pecan Grove Elementary (demo)",
    "sample": true,
    "status": "Open",
    "evidence": {
     "rate": 0.009,
     "unit": "gal",
     "nights": 7,
     "cost_is": "an estimate: extra use a night times this account's billed rate times 30",
     "normal_nightly": 48,
     "recent_nightly": 1076
    },
    "meter_id": "8e5b92b2-2ec3-4695-ac4e-28250c74f454",
    "priority": 27,
    "severity": "High",
    "equipment": null,
    "confidence": 0.9,
    "first_seen": "2026-12-08T12:06:34.154438+00:00",
    "assigned_to": null,
    "description": "Between midnight and 4 a.m. this meter averaged 1076.0 gal a night over the last week. Its normal over the four weeks before was 48.0.",
    "equipment_id": null,
    "likely_cause": "A leak, a stuck valve, or irrigation running at night.",
    "needs_approval": true,
    "est_monthly_cost": 278,
    "agent_can_resolve": false,
    "recommended_action": "Send maintenance to check for running water after hours."
   },
   {
    "id": "bc72bc64-012a-49a5-b35e-5ec3de86df1e",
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
    "first_seen": "2026-12-08T12:06:34.154438+00:00",
    "assigned_to": null,
    "description": "Between 22:00 and 4:00 over the last three nights this rooftop unit was running in 72 of 72 readings. It drew about 14.9 kW.",
    "equipment_id": "3eb5f631-b4b6-4f10-ac99-d65a26bb452e",
    "likely_cause": "An override left in hand, a schedule that was never set, or a failed occupancy sensor.",
    "needs_approval": true,
    "est_monthly_cost": 297,
    "agent_can_resolve": false,
    "recommended_action": "Check the unit's schedule and overrides at the controller. Releasing an override is done there, by a person."
   },
   {
    "id": "46de4fc4-f30b-4f45-b8bd-6cb9050735c5",
    "kind": "drift",
    "site": "Pecan Grove Elementary (demo)",
    "meter": null,
    "title": "Electricity use at Pecan Grove Elementary (demo) has crept up 9% on last year",
    "sample": true,
    "status": "Open",
    "evidence": {
     "cost_is": "an estimate: the share of the last three bills above last year's level, a month",
     "weather_adjusted": true,
     "last_three_bills_use": 210098,
     "same_bills_last_year": 177546
    },
    "meter_id": null,
    "priority": 25,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.8,
    "first_seen": "2026-12-08T12:06:34.154438+00:00",
    "assigned_to": null,
    "description": "Each of the last three bills is above the same bill a year earlier. Together they are 9% higher, compared per degree day so weather is taken out.",
    "equipment_id": null,
    "likely_cause": "A slow change nobody chose: schedules lengthened, setpoints moved, equipment wearing, or space added.",
    "needs_approval": true,
    "est_monthly_cost": 647,
    "agent_can_resolve": false,
    "recommended_action": "Compare this building's schedules and setpoints with a year ago. Check for added space or equipment."
   },
   {
    "id": "a244bd48-cd22-40cb-a3b7-41c83960cfc4",
    "kind": "simultaneous_heat_cool",
    "site": "Cypress Creek Elementary (demo)",
    "meter": null,
    "title": "AHU-1 (demo) at Cypress Creek Elementary (demo) is heating and cooling at once",
    "sample": true,
    "status": "Open",
    "evidence": {
     "note": "No dollar figure: the energy wasted depends on valve sizes and plant efficiency, which are not on file.",
     "readings": 96,
     "both_open_readings": 96
    },
    "meter_id": null,
    "priority": 19,
    "severity": "High",
    "equipment": "AHU-1 (demo)",
    "confidence": 0.8,
    "first_seen": "2026-12-08T12:06:34.154438+00:00",
    "assigned_to": null,
    "description": "In 96 of the last 96 readings both the heating and the cooling were more than 10% open.",
    "equipment_id": "ff940b5d-c33f-41f1-80db-d66427185b27",
    "likely_cause": "A leaking or stuck valve, sensors that disagree, or control loops fighting each other.",
    "needs_approval": true,
    "est_monthly_cost": null,
    "agent_can_resolve": false,
    "recommended_action": "Send a controls technician. This usually needs a valve or a tuning fix, not a schedule change."
   },
   {
    "id": "6291e3d5-1c50-4d61-bddb-53ee04ee51d7",
    "kind": "bill_late_fee",
    "site": "Founders High (demo)",
    "meter": "E-FHS",
    "title": "Late fee of $187.40: account TGE-102, Nov 4 to Dec 3",
    "sample": true,
    "status": "Open",
    "evidence": {
     "actual": true,
     "cost_is": "the fee as billed, not an estimate",
     "late_fee": 187.4
    },
    "meter_id": "40137232-5235-4bed-a83f-9cf666fd972a",
    "priority": 17,
    "severity": "Medium",
    "equipment": null,
    "confidence": 1,
    "first_seen": "2026-12-08T12:06:34.154438+00:00",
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
    "id": "9d416b52-6f44-46ea-ab89-f7dd65b36218",
    "kind": "missing_bill",
    "site": null,
    "meter": null,
    "title": "No bill yet from Lone Star Gas (demo) for account LSG-402",
    "sample": true,
    "status": "Open",
    "evidence": {
     "days_late": 12,
     "grace_days": 10,
     "last_bill_ends": "2026-10-17",
     "usual_cycle_days": 30
    },
    "meter_id": null,
    "priority": 11,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.85,
    "first_seen": "2026-12-08T12:06:34.154438+00:00",
    "assigned_to": null,
    "description": "The last bill on file ends Oct 17. This account is billed about every 30 days, so the next one was expected by Nov 26. It is 12 days past that.",
    "equipment_id": null,
    "likely_cause": "The bill went to another address or inbox, was not sent, or arrived and was not entered.",
    "needs_approval": true,
    "est_monthly_cost": null,
    "agent_can_resolve": false,
    "recommended_action": "Check the provider's portal or call the provider. A bill paid late can carry a fee."
   },
   {
    "id": "0821a427-a4ed-4816-a62c-1ed7fd95a368",
    "kind": "missing_bill",
    "site": null,
    "meter": null,
    "title": "No bill yet from Lone Star Gas (demo) for account LSG-404",
    "sample": true,
    "status": "Open",
    "evidence": {
     "days_late": 20,
     "grace_days": 10,
     "last_bill_ends": "2026-10-09",
     "usual_cycle_days": 30
    },
    "meter_id": null,
    "priority": 11,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.85,
    "first_seen": "2026-12-08T12:06:34.154438+00:00",
    "assigned_to": null,
    "description": "The last bill on file ends Oct 9. This account is billed about every 30 days, so the next one was expected by Nov 18. It is 20 days past that.",
    "equipment_id": null,
    "likely_cause": "The bill went to another address or inbox, was not sent, or arrived and was not entered.",
    "needs_approval": true,
    "est_monthly_cost": null,
    "agent_can_resolve": false,
    "recommended_action": "Check the provider's portal or call the provider. A bill paid late can carry a fee."
   },
   {
    "id": "ae57dc36-942b-4ec9-80e0-7927f448c578",
    "kind": "missing_bill",
    "site": null,
    "meter": null,
    "title": "No bill yet from Lone Star Gas (demo) for account LSG-403",
    "sample": true,
    "status": "Open",
    "evidence": {
     "days_late": 16,
     "grace_days": 10,
     "last_bill_ends": "2026-10-13",
     "usual_cycle_days": 30
    },
    "meter_id": null,
    "priority": 11,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.85,
    "first_seen": "2026-12-08T12:06:34.154438+00:00",
    "assigned_to": null,
    "description": "The last bill on file ends Oct 13. This account is billed about every 30 days, so the next one was expected by Nov 22. It is 16 days past that.",
    "equipment_id": null,
    "likely_cause": "The bill went to another address or inbox, was not sent, or arrived and was not entered.",
    "needs_approval": true,
    "est_monthly_cost": null,
    "agent_can_resolve": false,
    "recommended_action": "Check the provider's portal or call the provider. A bill paid late can carry a fee."
   },
   {
    "id": "5b2c6186-e05d-4331-b4e0-d058e876e3c0",
    "kind": "missing_bill",
    "site": null,
    "meter": null,
    "title": "No bill yet from Lone Star Gas (demo) for account LSG-401",
    "sample": true,
    "status": "Open",
    "evidence": {
     "days_late": 8,
     "grace_days": 10,
     "last_bill_ends": "2026-10-21",
     "usual_cycle_days": 30
    },
    "meter_id": null,
    "priority": 11,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.85,
    "first_seen": "2026-12-08T12:06:34.154438+00:00",
    "assigned_to": null,
    "description": "The last bill on file ends Oct 21. This account is billed about every 30 days, so the next one was expected by Nov 30. It is 8 days past that.",
    "equipment_id": null,
    "likely_cause": "The bill went to another address or inbox, was not sent, or arrived and was not entered.",
    "needs_approval": true,
    "est_monthly_cost": null,
    "agent_can_resolve": false,
    "recommended_action": "Check the provider's portal or call the provider. A bill paid late can carry a fee."
   },
   {
    "id": "f823003f-b147-4d32-adf9-84d8055f0c8c",
    "kind": "missing_data",
    "site": "Lakeview Middle (demo)",
    "meter": "E-LMS",
    "title": "No data from meter E-LMS for 20 hours",
    "sample": true,
    "status": "Open",
    "evidence": {
     "hours_silent": 20,
     "last_reading": "2026-12-07T10:00:00-06:00"
    },
    "meter_id": "626a9f29-891e-4239-8fec-aeabaa28903a",
    "priority": 4,
    "severity": "Low",
    "equipment": null,
    "confidence": 0.95,
    "first_seen": "2026-12-08T12:06:34.154438+00:00",
    "assigned_to": null,
    "description": "The last reading from meter E-LMS (Main electric service) arrived Dec 7 at 10:00 AM. Everything after that is missing, and nothing has been filled in.",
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
   "at": "2026-11-13T20:00:00+00:00",
   "value": 1024
  },
  "cost_prior_12m": 501542.47,
  "cost_by_commodity": [
   {
    "cost": 916286,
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
  "est_monthly_at_risk": 19056
 },
 "energy_accounts_overview": {
  "bills": [
   {
    "id": "b3d0cb2f-bcc6-4a67-9dd7-b71926bef9f0",
    "usage": 72379,
    "amount": 7961.69,
    "demand": 230,
    "due_on": "2026-12-24",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-12-03",
    "period_start": "2026-11-04",
    "account_number": "TGE-101",
    "estimated_read": false,
    "invoice_number": "TGE-CCE-18"
   },
   {
    "id": "89e80dcb-df40-40be-8fe7-e286d053e31d",
    "usage": 303839,
    "amount": 33422.29,
    "demand": 966,
    "due_on": "2026-12-24",
    "source": "simulated",
    "status": "Flagged",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-12-03",
    "period_start": "2026-11-04",
    "account_number": "TGE-102",
    "estimated_read": false,
    "invoice_number": "TGE-FHS-18"
   },
   {
    "id": "bfafde1f-d991-42f3-9141-fb0d8b9294e0",
    "usage": 136120,
    "amount": 14973.2,
    "demand": 437,
    "due_on": "2026-12-24",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-12-03",
    "period_start": "2026-11-04",
    "account_number": "TGE-103",
    "estimated_read": false,
    "invoice_number": "TGE-LMS-18"
   },
   {
    "id": "f6188009-e5ab-44c3-ba13-5a9103d428c4",
    "usage": 150921,
    "amount": 16601.31,
    "demand": 414,
    "due_on": "2026-12-24",
    "source": "simulated",
    "status": "Flagged",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-12-03",
    "period_start": "2026-11-04",
    "account_number": "TGE-104",
    "estimated_read": false,
    "invoice_number": "TGE-OPM-18"
   },
   {
    "id": "325c4c06-e896-40ba-bf67-d7b63e767ea4",
    "usage": 68864,
    "amount": 7575.04,
    "demand": 221,
    "due_on": "2026-12-24",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-12-03",
    "period_start": "2026-11-04",
    "account_number": "TGE-105",
    "estimated_read": false,
    "invoice_number": "TGE-PGE-18"
   },
   {
    "id": "4fae8583-5ab0-423e-88ac-1fa75109541d",
    "usage": 78675,
    "amount": 12289.04,
    "demand": 253,
    "due_on": "2026-12-24",
    "source": "simulated",
    "status": "Flagged",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-12-03",
    "period_start": "2026-11-04",
    "account_number": "TGE-106",
    "estimated_read": false,
    "invoice_number": "TGE-RBE-18"
   },
   {
    "id": "00e1ab0e-7ec5-43dd-9c5e-5096a501e307",
    "usage": 118000,
    "amount": 1062,
    "demand": null,
    "due_on": "2026-12-20",
    "source": "simulated",
    "status": "Received",
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "period_end": "2026-11-30",
    "period_start": "2026-11-01",
    "account_number": "DCW-2207",
    "estimated_read": false,
    "invoice_number": "DCW-261130"
   },
   {
    "id": "3aef2ace-8c48-4501-8be7-d421e0ad7268",
    "usage": 72780,
    "amount": 8005.8,
    "demand": 230,
    "due_on": "2026-11-24",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-11-03",
    "period_start": "2026-10-05",
    "account_number": "TGE-101",
    "estimated_read": false,
    "invoice_number": "TGE-CCE-17"
   },
   {
    "id": "431e75df-931c-40d4-b371-80a696d248c8",
    "usage": 305675,
    "amount": 33624.25,
    "demand": 966,
    "due_on": "2026-11-24",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-11-03",
    "period_start": "2026-10-05",
    "account_number": "TGE-102",
    "estimated_read": false,
    "invoice_number": "TGE-FHS-17"
   },
   {
    "id": "41786e32-e7e8-4eda-b2f8-4c0fdc17a2f1",
    "usage": 138281,
    "amount": 15210.91,
    "demand": 437,
    "due_on": "2026-11-24",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-11-03",
    "period_start": "2026-10-05",
    "account_number": "TGE-103",
    "estimated_read": false,
    "invoice_number": "TGE-LMS-17"
   },
   {
    "id": "c07f6684-4606-4cc9-a240-c513094ebf1f",
    "usage": 131003,
    "amount": 14410.33,
    "demand": 414,
    "due_on": "2026-11-24",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-11-03",
    "period_start": "2026-10-05",
    "account_number": "TGE-104",
    "estimated_read": false,
    "invoice_number": "TGE-OPM-17"
   },
   {
    "id": "0691fe72-5199-438d-a7bd-06d247bfa3d6",
    "usage": 69868,
    "amount": 7685.48,
    "demand": 221,
    "due_on": "2026-11-24",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-11-03",
    "period_start": "2026-10-05",
    "account_number": "TGE-105",
    "estimated_read": false,
    "invoice_number": "TGE-PGE-17"
   },
   {
    "id": "2d648dd4-0375-4a48-a6f2-595506f8838f",
    "usage": 80058,
    "amount": 8806.38,
    "demand": 253,
    "due_on": "2026-11-24",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-11-03",
    "period_start": "2026-10-05",
    "account_number": "TGE-106",
    "estimated_read": false,
    "invoice_number": "TGE-RBE-17"
   },
   {
    "id": "146a7896-3a48-4b1a-99df-c519e3669545",
    "usage": 118000,
    "amount": 1062,
    "demand": null,
    "due_on": "2026-11-20",
    "source": "simulated",
    "status": "Received",
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "period_end": "2026-10-31",
    "period_start": "2026-10-02",
    "account_number": "DCW-2207",
    "estimated_read": false,
    "invoice_number": "DCW-261031"
   },
   {
    "id": "44a77d29-2dcd-4e6c-a43e-894434245b3d",
    "usage": 960,
    "amount": 883.2,
    "demand": null,
    "due_on": "2026-11-10",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-10-21",
    "period_start": "2026-09-22",
    "account_number": "LSG-401",
    "estimated_read": false,
    "invoice_number": "LSG-CCE-1"
   },
   {
    "id": "0165b3a1-cec9-4ccc-8b5e-83f6368f55b2",
    "usage": 960,
    "amount": 883.2,
    "demand": null,
    "due_on": "2026-11-06",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-10-17",
    "period_start": "2026-09-18",
    "account_number": "LSG-402",
    "estimated_read": false,
    "invoice_number": "LSG-LMS-1"
   },
   {
    "id": "a2297a14-da81-4874-ae9b-018c79edf1c8",
    "usage": 960,
    "amount": 883.2,
    "demand": null,
    "due_on": "2026-11-02",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-10-13",
    "period_start": "2026-09-14",
    "account_number": "LSG-403",
    "estimated_read": false,
    "invoice_number": "LSG-OPM-1"
   },
   {
    "id": "47a4841e-fac3-4b4e-944f-030fa9e0824a",
    "usage": 960,
    "amount": 883.2,
    "demand": null,
    "due_on": "2026-10-29",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-10-09",
    "period_start": "2026-09-10",
    "account_number": "LSG-404",
    "estimated_read": false,
    "invoice_number": "LSG-PGE-1"
   },
   {
    "id": "a1180d05-7d7a-437b-878b-4d7d6d52ebfb",
    "usage": 74339,
    "amount": 8177.29,
    "demand": 230,
    "due_on": "2026-10-25",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-10-04",
    "period_start": "2026-09-05",
    "account_number": "TGE-101",
    "estimated_read": false,
    "invoice_number": "TGE-CCE-16"
   },
   {
    "id": "554f8b1e-a387-42c3-896e-b8942179215e",
    "usage": 312225,
    "amount": 34344.75,
    "demand": 966,
    "due_on": "2026-10-25",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-10-04",
    "period_start": "2026-09-05",
    "account_number": "TGE-102",
    "estimated_read": false,
    "invoice_number": "TGE-FHS-16"
   },
   {
    "id": "197985d8-c568-4c0f-9941-003626ee53ae",
    "usage": 141245,
    "amount": 15536.95,
    "demand": 437,
    "due_on": "2026-10-25",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-10-04",
    "period_start": "2026-09-05",
    "account_number": "TGE-103",
    "estimated_read": false,
    "invoice_number": "TGE-LMS-16"
   },
   {
    "id": "6be05603-6550-4fe6-b408-62e4eaec2007",
    "usage": 133811,
    "amount": 14719.21,
    "demand": 414,
    "due_on": "2026-10-25",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-10-04",
    "period_start": "2026-09-05",
    "account_number": "TGE-104",
    "estimated_read": false,
    "invoice_number": "TGE-OPM-16"
   },
   {
    "id": "79f94d64-2711-43da-a3df-bf1abb98b7db",
    "usage": 71366,
    "amount": 7850.26,
    "demand": 221,
    "due_on": "2026-10-25",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-10-04",
    "period_start": "2026-09-05",
    "account_number": "TGE-105",
    "estimated_read": false,
    "invoice_number": "TGE-PGE-16"
   },
   {
    "id": "48d658ce-bc98-4f37-b73d-e4f70866ff1c",
    "usage": 81773,
    "amount": 8995.03,
    "demand": 253,
    "due_on": "2026-10-25",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-10-04",
    "period_start": "2026-09-05",
    "account_number": "TGE-106",
    "estimated_read": false,
    "invoice_number": "TGE-RBE-16"
   },
   {
    "id": "0983de72-a90f-4426-abd1-150649ba51df",
    "usage": 118000,
    "amount": 1062,
    "demand": null,
    "due_on": "2026-10-21",
    "source": "simulated",
    "status": "Received",
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "period_end": "2026-10-01",
    "period_start": "2026-09-02",
    "account_number": "DCW-2207",
    "estimated_read": false,
    "invoice_number": "DCW-261001"
   },
   {
    "id": "0e8137ea-1940-45c7-b506-a6dc98291861",
    "usage": 1020,
    "amount": 938.4,
    "demand": null,
    "due_on": "2026-10-11",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-09-21",
    "period_start": "2026-08-23",
    "account_number": "LSG-401",
    "estimated_read": false,
    "invoice_number": "LSG-CCE-2"
   },
   {
    "id": "18552ef7-2a66-41af-9a81-5146bb392846",
    "usage": 1020,
    "amount": 938.4,
    "demand": null,
    "due_on": "2026-10-07",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-09-17",
    "period_start": "2026-08-19",
    "account_number": "LSG-402",
    "estimated_read": false,
    "invoice_number": "LSG-LMS-2"
   },
   {
    "id": "1fe2a0e7-e352-40fc-9621-d7b68ed19d0a",
    "usage": 1020,
    "amount": 938.4,
    "demand": null,
    "due_on": "2026-10-03",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-09-13",
    "period_start": "2026-08-15",
    "account_number": "LSG-403",
    "estimated_read": false,
    "invoice_number": "LSG-OPM-2"
   },
   {
    "id": "a5d17af1-36e7-4b35-b043-3be8c7beb1fb",
    "usage": 1020,
    "amount": 938.4,
    "demand": null,
    "due_on": "2026-09-29",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-09-09",
    "period_start": "2026-08-11",
    "account_number": "LSG-404",
    "estimated_read": false,
    "invoice_number": "LSG-PGE-2"
   },
   {
    "id": "7cca023d-3f64-4951-ae80-f922d8d793bb",
    "usage": 72901,
    "amount": 8019.11,
    "demand": 230,
    "due_on": "2026-09-25",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-09-04",
    "period_start": "2026-08-06",
    "account_number": "TGE-101",
    "estimated_read": false,
    "invoice_number": "TGE-CCE-15"
   },
   {
    "id": "09aab9fe-5a3b-43bc-bd5d-2a8565403dd0",
    "usage": 306186,
    "amount": 33680.46,
    "demand": 966,
    "due_on": "2026-09-25",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-09-04",
    "period_start": "2026-08-06",
    "account_number": "TGE-102",
    "estimated_read": false,
    "invoice_number": "TGE-FHS-15"
   },
   {
    "id": "baf72890-9901-4e3a-b193-2db24414dc0b",
    "usage": 138513,
    "amount": 15236.43,
    "demand": 437,
    "due_on": "2026-09-25",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-09-04",
    "period_start": "2026-08-06",
    "account_number": "TGE-103",
    "estimated_read": false,
    "invoice_number": "TGE-LMS-15"
   },
   {
    "id": "d2980663-2542-487e-b1dc-b107bd139c66",
    "usage": 131222,
    "amount": 14434.42,
    "demand": 414,
    "due_on": "2026-09-25",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-09-04",
    "period_start": "2026-08-06",
    "account_number": "TGE-104",
    "estimated_read": false,
    "invoice_number": "TGE-OPM-15"
   },
   {
    "id": "84c34063-6eb1-4bf4-a335-e6d7785909ef",
    "usage": 69985,
    "amount": 7698.35,
    "demand": 221,
    "due_on": "2026-09-25",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-09-04",
    "period_start": "2026-08-06",
    "account_number": "TGE-105",
    "estimated_read": false,
    "invoice_number": "TGE-PGE-15"
   },
   {
    "id": "0b602ee8-d1e2-4d02-856c-6e62d2719a75",
    "usage": 80191,
    "amount": 8821.01,
    "demand": 253,
    "due_on": "2026-09-25",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-09-04",
    "period_start": "2026-08-06",
    "account_number": "TGE-106",
    "estimated_read": false,
    "invoice_number": "TGE-RBE-15"
   },
   {
    "id": "c096f81e-87cb-41db-a5cc-eeabfaa29efc",
    "usage": 118000,
    "amount": 1062,
    "demand": null,
    "due_on": "2026-09-21",
    "source": "simulated",
    "status": "Received",
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "period_end": "2026-09-01",
    "period_start": "2026-08-03",
    "account_number": "DCW-2207",
    "estimated_read": false,
    "invoice_number": "DCW-260901"
   },
   {
    "id": "c9ccc7ef-1139-47df-af7f-c4102b37db6c",
    "usage": 1080,
    "amount": 993.6,
    "demand": null,
    "due_on": "2026-09-11",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-08-22",
    "period_start": "2026-07-24",
    "account_number": "LSG-401",
    "estimated_read": false,
    "invoice_number": "LSG-CCE-3"
   },
   {
    "id": "303098a5-9903-4131-87db-5387709db702",
    "usage": 1080,
    "amount": 993.6,
    "demand": null,
    "due_on": "2026-09-07",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-08-18",
    "period_start": "2026-07-20",
    "account_number": "LSG-402",
    "estimated_read": false,
    "invoice_number": "LSG-LMS-3"
   },
   {
    "id": "57329af5-0b88-4841-9824-1c05e7cbca22",
    "usage": 1080,
    "amount": 993.6,
    "demand": null,
    "due_on": "2026-09-03",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-08-14",
    "period_start": "2026-07-16",
    "account_number": "LSG-403",
    "estimated_read": false,
    "invoice_number": "LSG-OPM-3"
   },
   {
    "id": "6adf3f9d-8288-448d-960c-07fb8ea3b9ca",
    "usage": 1080,
    "amount": 993.6,
    "demand": null,
    "due_on": "2026-08-30",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-08-10",
    "period_start": "2026-07-12",
    "account_number": "LSG-404",
    "estimated_read": false,
    "invoice_number": "LSG-PGE-3"
   },
   {
    "id": "1d352f36-68cd-4081-b338-ae0cc5fcddf7",
    "usage": 68846,
    "amount": 7573.06,
    "demand": 230,
    "due_on": "2026-08-26",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-08-05",
    "period_start": "2026-07-07",
    "account_number": "TGE-101",
    "estimated_read": false,
    "invoice_number": "TGE-CCE-14"
   },
   {
    "id": "8f08b04e-ee5f-4a7f-ab4e-fa5b9ea972f5",
    "usage": 289152,
    "amount": 31806.72,
    "demand": 966,
    "due_on": "2026-08-26",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-08-05",
    "period_start": "2026-07-07",
    "account_number": "TGE-102",
    "estimated_read": false,
    "invoice_number": "TGE-FHS-14"
   },
   {
    "id": "ac3f0b7f-434a-4d8a-8175-59ec59cfefcd",
    "usage": 130807,
    "amount": 14388.77,
    "demand": 437,
    "due_on": "2026-08-26",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-08-05",
    "period_start": "2026-07-07",
    "account_number": "TGE-103",
    "estimated_read": false,
    "invoice_number": "TGE-LMS-14"
   },
   {
    "id": "d49be86a-8574-4145-858a-5c4855bd77a4",
    "usage": 123922,
    "amount": 13631.42,
    "demand": 414,
    "due_on": "2026-08-26",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-08-05",
    "period_start": "2026-07-07",
    "account_number": "TGE-104",
    "estimated_read": false,
    "invoice_number": "TGE-OPM-14"
   },
   {
    "id": "ce425963-fe55-4e68-b650-5a8996752924",
    "usage": 66092,
    "amount": 7270.12,
    "demand": 221,
    "due_on": "2026-08-26",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-08-05",
    "period_start": "2026-07-07",
    "account_number": "TGE-105",
    "estimated_read": false,
    "invoice_number": "TGE-PGE-14"
   },
   {
    "id": "78885e26-db57-4d02-afd3-2b6f2e842bd4",
    "usage": 75730,
    "amount": 8330.3,
    "demand": 253,
    "due_on": "2026-08-26",
    "source": "simulated",
    "status": "Received",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-08-05",
    "period_start": "2026-07-07",
    "account_number": "TGE-106",
    "estimated_read": false,
    "invoice_number": "TGE-RBE-14"
   },
   {
    "id": "f0b08189-89fa-49ee-9734-65d8b9875ba2",
    "usage": 118000,
    "amount": 1062,
    "demand": null,
    "due_on": "2026-08-22",
    "source": "simulated",
    "status": "Received",
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "period_end": "2026-08-02",
    "period_start": "2026-07-04",
    "account_number": "DCW-2207",
    "estimated_read": false,
    "invoice_number": "DCW-260802"
   },
   {
    "id": "c6e271e1-c0c7-47e5-a450-1467c54e3776",
    "usage": 1140,
    "amount": 1048.8,
    "demand": null,
    "due_on": "2026-08-12",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-07-23",
    "period_start": "2026-06-24",
    "account_number": "LSG-401",
    "estimated_read": false,
    "invoice_number": "LSG-CCE-4"
   }
  ],
  "sites": [
   {
    "id": "8afa97ac-c59d-4230-b2e3-9c7fed657d0a",
    "name": "Main building",
    "campus": "Cypress Creek Elementary (demo)",
    "students": 540,
    "floor_area": 74000,
    "year_built": 1987,
    "location_key": "CCE"
   },
   {
    "id": "3f476367-0617-4b06-88d2-a4603343b2e5",
    "name": "Main building",
    "campus": "Founders High (demo)",
    "students": 2400,
    "floor_area": 310000,
    "year_built": 2012,
    "location_key": "FHS"
   },
   {
    "id": "d83c21f9-ad29-4014-a644-78308b76413b",
    "name": "Main building",
    "campus": "Lakeview Middle (demo)",
    "students": 980,
    "floor_area": 142000,
    "year_built": 2006,
    "location_key": "LMS"
   },
   {
    "id": "35a96efb-87f8-477e-9674-1a0a8f77feb7",
    "name": "Main building",
    "campus": "Oak Park Middle (demo)",
    "students": 890,
    "floor_area": 136000,
    "year_built": 2001,
    "location_key": "OPM"
   },
   {
    "id": "522f76db-9517-497e-bc40-48d1cbb5fc21",
    "name": "Main building",
    "campus": "Pecan Grove Elementary (demo)",
    "students": 650,
    "floor_area": 81000,
    "year_built": 2016,
    "location_key": "PGE"
   },
   {
    "id": "40e41e88-c7b3-469c-b966-c3cd75630bb0",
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
    "id": "879d0cc9-4437-48a5-83ea-449bbbe579c7",
    "rate": 0.009,
    "meters": [
     {
      "id": "8e5b92b2-2ec3-4695-ac4e-28250c74f454",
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
      "last_reading": "2026-12-08T11:00:00+00:00",
      "meter_number": "W-PGE",
      "interval_minutes": 60
     }
    ],
    "status": "Active",
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "last_bill": "2026-11-30",
    "rate_name": null,
    "cycle_days": 30,
    "account_number": "DCW-2207",
    "ledger_account": null,
    "service_address": "PGE campus (demo)"
   },
   {
    "id": "57f0754e-607c-4acb-a5eb-00e45ac121ee",
    "rate": 0.92,
    "meters": [],
    "status": "Active",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "last_bill": "2026-10-21",
    "rate_name": null,
    "cycle_days": 30,
    "account_number": "LSG-401",
    "ledger_account": null,
    "service_address": "CCE campus (demo)"
   },
   {
    "id": "03662855-18a3-4365-ba98-c02fe689d6e5",
    "rate": 0.92,
    "meters": [],
    "status": "Active",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "last_bill": "2026-10-17",
    "rate_name": null,
    "cycle_days": 30,
    "account_number": "LSG-402",
    "ledger_account": null,
    "service_address": "LMS campus (demo)"
   },
   {
    "id": "b9cb4555-056d-4afc-9c95-16c5452dee00",
    "rate": 0.92,
    "meters": [],
    "status": "Active",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "last_bill": "2026-10-13",
    "rate_name": null,
    "cycle_days": 30,
    "account_number": "LSG-403",
    "ledger_account": null,
    "service_address": "OPM campus (demo)"
   },
   {
    "id": "58ee71ee-5005-4c1d-bb9d-c259ccc12aca",
    "rate": 0.92,
    "meters": [],
    "status": "Active",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "last_bill": "2026-10-09",
    "rate_name": null,
    "cycle_days": 30,
    "account_number": "LSG-404",
    "ledger_account": null,
    "service_address": "PGE campus (demo)"
   },
   {
    "id": "84d6e86e-8639-4884-9e97-b077e9893117",
    "rate": 0.11,
    "meters": [
     {
      "id": "26a3706a-66ee-40e4-a8ca-124cf80a029c",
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
      "last_reading": "2026-12-08T11:00:00+00:00",
      "meter_number": "E-CCE",
      "interval_minutes": 60
     }
    ],
    "status": "Active",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "last_bill": "2026-12-03",
    "rate_name": "Large general service (demo)",
    "cycle_days": 30,
    "account_number": "TGE-101",
    "ledger_account": "UTIL",
    "service_address": "CCE campus (demo)"
   },
   {
    "id": "3c282524-26bc-46e7-8ec9-cd6e5dd41cbe",
    "rate": 0.11,
    "meters": [
     {
      "id": "40137232-5235-4bed-a83f-9cf666fd972a",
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
      "last_reading": "2026-12-08T11:00:00+00:00",
      "meter_number": "E-FHS",
      "interval_minutes": 60
     }
    ],
    "status": "Active",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "last_bill": "2026-12-03",
    "rate_name": "Large general service (demo)",
    "cycle_days": 30,
    "account_number": "TGE-102",
    "ledger_account": "UTIL",
    "service_address": "FHS campus (demo)"
   },
   {
    "id": "2d155b08-9a9b-4fe6-8fe4-c51f01c2b233",
    "rate": 0.11,
    "meters": [
     {
      "id": "626a9f29-891e-4239-8fec-aeabaa28903a",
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
      "last_reading": "2026-12-07T16:00:00+00:00",
      "meter_number": "E-LMS",
      "interval_minutes": 60
     }
    ],
    "status": "Active",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "last_bill": "2026-12-03",
    "rate_name": "Large general service (demo)",
    "cycle_days": 30,
    "account_number": "TGE-103",
    "ledger_account": "UTIL",
    "service_address": "LMS campus (demo)"
   },
   {
    "id": "ffbbf13b-1c56-4705-af45-29ff48cc1d68",
    "rate": 0.11,
    "meters": [
     {
      "id": "6c415b65-6e82-41bb-b884-51a20e444a44",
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
      "last_reading": "2026-12-08T11:00:00+00:00",
      "meter_number": "E-OPM",
      "interval_minutes": 60
     }
    ],
    "status": "Active",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "last_bill": "2026-12-03",
    "rate_name": "Large general service (demo)",
    "cycle_days": 30,
    "account_number": "TGE-104",
    "ledger_account": "UTIL",
    "service_address": "OPM campus (demo)"
   },
   {
    "id": "ca795dce-7192-498e-947b-04aad7bcd040",
    "rate": 0.11,
    "meters": [
     {
      "id": "ed9829f8-166a-40f7-a3b9-cc4005d622dd",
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
      "last_reading": "2026-12-08T11:00:00+00:00",
      "meter_number": "E-PGE",
      "interval_minutes": 60
     }
    ],
    "status": "Active",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "last_bill": "2026-12-03",
    "rate_name": "Large general service (demo)",
    "cycle_days": 30,
    "account_number": "TGE-105",
    "ledger_account": "UTIL",
    "service_address": "PGE campus (demo)"
   },
   {
    "id": "79219b53-1a4d-4dd5-a424-3e1756314abd",
    "rate": 0.1137,
    "meters": [
     {
      "id": "35e04300-537e-48c4-bbe7-80b80a378684",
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
      "last_reading": "2026-12-08T11:00:00+00:00",
      "meter_number": "E-RBE",
      "interval_minutes": 60
     }
    ],
    "status": "Active",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "last_bill": "2026-12-03",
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
    "id": "050774c8-33c4-4f66-9b53-101330eca8e5",
    "name": "Demo City Water (demo)",
    "phone": null,
    "vendor_key": null,
    "commodities": [
     "water"
    ]
   },
   {
    "id": "d9ff9d48-25d1-40ba-80a7-0c3670d53ea3",
    "name": "Lone Star Gas (demo)",
    "phone": null,
    "vendor_key": null,
    "commodities": [
     "natural_gas"
    ]
   },
   {
    "id": "ab28f281-b11d-42cc-ba78-71d24d46dfa6",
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
    "id": "b3d0cb2f-bcc6-4a67-9dd7-b71926bef9f0",
    "lines": [],
    "ready": true,
    "usage": 72379,
    "amount": 7961.69,
    "demand": 230,
    "due_on": "2026-12-24",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-12-03",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-11-04",
    "account_number": "TGE-101",
    "estimated_read": false,
    "invoice_number": "TGE-CCE-18"
   },
   {
    "id": "89e80dcb-df40-40be-8fe7-e286d053e31d",
    "lines": [
     {
      "kind": "energy",
      "amount": 25881.99,
      "description": "Energy charge (demo)"
     },
     {
      "kind": "demand",
      "amount": 7352.9,
      "description": "Demand charge (demo)"
     },
     {
      "kind": "late_fee",
      "amount": 187.4,
      "description": "Late payment charge (demo)"
     }
    ],
    "ready": true,
    "usage": 303839,
    "amount": 33422.29,
    "demand": 966,
    "due_on": "2026-12-24",
    "source": "simulated",
    "status": "Flagged",
    "findings": [
     {
      "est": 187,
      "kind": "bill_late_fee",
      "title": "Late fee of $187.40: account TGE-102, Nov 4 to Dec 3",
      "status": "Open",
      "description": "This bill carries a late fee of $187.40."
     }
    ],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-12-03",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-11-04",
    "account_number": "TGE-102",
    "estimated_read": false,
    "invoice_number": "TGE-FHS-18"
   },
   {
    "id": "bfafde1f-d991-42f3-9141-fb0d8b9294e0",
    "lines": [],
    "ready": true,
    "usage": 136120,
    "amount": 14973.2,
    "demand": 437,
    "due_on": "2026-12-24",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-12-03",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-11-04",
    "account_number": "TGE-103",
    "estimated_read": false,
    "invoice_number": "TGE-LMS-18"
   },
   {
    "id": "f6188009-e5ab-44c3-ba13-5a9103d428c4",
    "lines": [],
    "ready": true,
    "usage": 150921,
    "amount": 16601.31,
    "demand": 414,
    "due_on": "2026-12-24",
    "source": "simulated",
    "status": "Flagged",
    "findings": [
     {
      "est": 3842,
      "kind": "bill_jump",
      "title": "Bill for account TGE-104 is 30% above its usual cost",
      "status": "Open",
      "description": "The bill for Nov 4 to Dec 3 is $16,601.31, or $553.38 a day. Over the 14 bills before it this account averaged $425.32 a day."
     }
    ],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-12-03",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-11-04",
    "account_number": "TGE-104",
    "estimated_read": false,
    "invoice_number": "TGE-OPM-18"
   },
   {
    "id": "325c4c06-e896-40ba-bf67-d7b63e767ea4",
    "lines": [],
    "ready": true,
    "usage": 68864,
    "amount": 7575.04,
    "demand": 221,
    "due_on": "2026-12-24",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-12-03",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-11-04",
    "account_number": "TGE-105",
    "estimated_read": false,
    "invoice_number": "TGE-PGE-18"
   },
   {
    "id": "4fae8583-5ab0-423e-88ac-1fa75109541d",
    "lines": [],
    "ready": true,
    "usage": 78675,
    "amount": 12289.04,
    "demand": 253,
    "due_on": "2026-12-24",
    "source": "simulated",
    "status": "Flagged",
    "findings": [
     {
      "est": 3635,
      "kind": "bill_rate",
      "title": "Cost per unit up 42%: account TGE-106, Nov 4 to Dec 3",
      "status": "Open",
      "description": "This bill works out to $0.1562 a unit. Over the 14 bills before it the account averaged $0.1100."
     },
     {
      "est": 4492,
      "kind": "bill_jump",
      "title": "Bill for account TGE-106 is 58% above its usual cost",
      "status": "Open",
      "description": "The bill for Nov 4 to Dec 3 is $12,289.04, or $409.63 a day. Over the 14 bills before it this account averaged $259.92 a day."
     }
    ],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-12-03",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-11-04",
    "account_number": "TGE-106",
    "estimated_read": false,
    "invoice_number": "TGE-RBE-18"
   },
   {
    "id": "00e1ab0e-7ec5-43dd-9c5e-5096a501e307",
    "lines": [],
    "ready": false,
    "usage": 118000,
    "amount": 1062,
    "demand": null,
    "due_on": "2026-12-20",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-11-30",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-11-01",
    "account_number": "DCW-2207",
    "estimated_read": false,
    "invoice_number": "DCW-261130"
   },
   {
    "id": "3aef2ace-8c48-4501-8be7-d421e0ad7268",
    "lines": [],
    "ready": true,
    "usage": 72780,
    "amount": 8005.8,
    "demand": 230,
    "due_on": "2026-11-24",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-11-03",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-10-05",
    "account_number": "TGE-101",
    "estimated_read": false,
    "invoice_number": "TGE-CCE-17"
   },
   {
    "id": "431e75df-931c-40d4-b371-80a696d248c8",
    "lines": [],
    "ready": true,
    "usage": 305675,
    "amount": 33624.25,
    "demand": 966,
    "due_on": "2026-11-24",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-11-03",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-10-05",
    "account_number": "TGE-102",
    "estimated_read": false,
    "invoice_number": "TGE-FHS-17"
   },
   {
    "id": "41786e32-e7e8-4eda-b2f8-4c0fdc17a2f1",
    "lines": [],
    "ready": true,
    "usage": 138281,
    "amount": 15210.91,
    "demand": 437,
    "due_on": "2026-11-24",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-11-03",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-10-05",
    "account_number": "TGE-103",
    "estimated_read": false,
    "invoice_number": "TGE-LMS-17"
   },
   {
    "id": "c07f6684-4606-4cc9-a240-c513094ebf1f",
    "lines": [],
    "ready": true,
    "usage": 131003,
    "amount": 14410.33,
    "demand": 414,
    "due_on": "2026-11-24",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-11-03",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-10-05",
    "account_number": "TGE-104",
    "estimated_read": false,
    "invoice_number": "TGE-OPM-17"
   },
   {
    "id": "0691fe72-5199-438d-a7bd-06d247bfa3d6",
    "lines": [],
    "ready": true,
    "usage": 69868,
    "amount": 7685.48,
    "demand": 221,
    "due_on": "2026-11-24",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-11-03",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-10-05",
    "account_number": "TGE-105",
    "estimated_read": false,
    "invoice_number": "TGE-PGE-17"
   },
   {
    "id": "2d648dd4-0375-4a48-a6f2-595506f8838f",
    "lines": [],
    "ready": true,
    "usage": 80058,
    "amount": 8806.38,
    "demand": 253,
    "due_on": "2026-11-24",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-11-03",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-10-05",
    "account_number": "TGE-106",
    "estimated_read": false,
    "invoice_number": "TGE-RBE-17"
   },
   {
    "id": "146a7896-3a48-4b1a-99df-c519e3669545",
    "lines": [],
    "ready": false,
    "usage": 118000,
    "amount": 1062,
    "demand": null,
    "due_on": "2026-11-20",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-31",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-10-02",
    "account_number": "DCW-2207",
    "estimated_read": false,
    "invoice_number": "DCW-261031"
   },
   {
    "id": "44a77d29-2dcd-4e6c-a43e-894434245b3d",
    "lines": [],
    "ready": false,
    "usage": 960,
    "amount": 883.2,
    "demand": null,
    "due_on": "2026-11-10",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-21",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-09-22",
    "account_number": "LSG-401",
    "estimated_read": false,
    "invoice_number": "LSG-CCE-1"
   },
   {
    "id": "0165b3a1-cec9-4ccc-8b5e-83f6368f55b2",
    "lines": [],
    "ready": false,
    "usage": 960,
    "amount": 883.2,
    "demand": null,
    "due_on": "2026-11-06",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-17",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-09-18",
    "account_number": "LSG-402",
    "estimated_read": false,
    "invoice_number": "LSG-LMS-1"
   },
   {
    "id": "a2297a14-da81-4874-ae9b-018c79edf1c8",
    "lines": [],
    "ready": false,
    "usage": 960,
    "amount": 883.2,
    "demand": null,
    "due_on": "2026-11-02",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-13",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-09-14",
    "account_number": "LSG-403",
    "estimated_read": false,
    "invoice_number": "LSG-OPM-1"
   },
   {
    "id": "47a4841e-fac3-4b4e-944f-030fa9e0824a",
    "lines": [],
    "ready": false,
    "usage": 960,
    "amount": 883.2,
    "demand": null,
    "due_on": "2026-10-29",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-09",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-09-10",
    "account_number": "LSG-404",
    "estimated_read": false,
    "invoice_number": "LSG-PGE-1"
   },
   {
    "id": "a1180d05-7d7a-437b-878b-4d7d6d52ebfb",
    "lines": [],
    "ready": true,
    "usage": 74339,
    "amount": 8177.29,
    "demand": 230,
    "due_on": "2026-10-25",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-04",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-09-05",
    "account_number": "TGE-101",
    "estimated_read": false,
    "invoice_number": "TGE-CCE-16"
   },
   {
    "id": "554f8b1e-a387-42c3-896e-b8942179215e",
    "lines": [],
    "ready": true,
    "usage": 312225,
    "amount": 34344.75,
    "demand": 966,
    "due_on": "2026-10-25",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-04",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-09-05",
    "account_number": "TGE-102",
    "estimated_read": false,
    "invoice_number": "TGE-FHS-16"
   },
   {
    "id": "197985d8-c568-4c0f-9941-003626ee53ae",
    "lines": [],
    "ready": true,
    "usage": 141245,
    "amount": 15536.95,
    "demand": 437,
    "due_on": "2026-10-25",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-04",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-09-05",
    "account_number": "TGE-103",
    "estimated_read": false,
    "invoice_number": "TGE-LMS-16"
   },
   {
    "id": "6be05603-6550-4fe6-b408-62e4eaec2007",
    "lines": [],
    "ready": true,
    "usage": 133811,
    "amount": 14719.21,
    "demand": 414,
    "due_on": "2026-10-25",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-04",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-09-05",
    "account_number": "TGE-104",
    "estimated_read": false,
    "invoice_number": "TGE-OPM-16"
   },
   {
    "id": "79f94d64-2711-43da-a3df-bf1abb98b7db",
    "lines": [],
    "ready": true,
    "usage": 71366,
    "amount": 7850.26,
    "demand": 221,
    "due_on": "2026-10-25",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-04",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-09-05",
    "account_number": "TGE-105",
    "estimated_read": false,
    "invoice_number": "TGE-PGE-16"
   },
   {
    "id": "48d658ce-bc98-4f37-b73d-e4f70866ff1c",
    "lines": [],
    "ready": true,
    "usage": 81773,
    "amount": 8995.03,
    "demand": 253,
    "due_on": "2026-10-25",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-04",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-09-05",
    "account_number": "TGE-106",
    "estimated_read": false,
    "invoice_number": "TGE-RBE-16"
   },
   {
    "id": "0983de72-a90f-4426-abd1-150649ba51df",
    "lines": [],
    "ready": false,
    "usage": 118000,
    "amount": 1062,
    "demand": null,
    "due_on": "2026-10-21",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-01",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-09-02",
    "account_number": "DCW-2207",
    "estimated_read": false,
    "invoice_number": "DCW-261001"
   },
   {
    "id": "0e8137ea-1940-45c7-b506-a6dc98291861",
    "lines": [],
    "ready": false,
    "usage": 1020,
    "amount": 938.4,
    "demand": null,
    "due_on": "2026-10-11",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-09-21",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-08-23",
    "account_number": "LSG-401",
    "estimated_read": false,
    "invoice_number": "LSG-CCE-2"
   },
   {
    "id": "18552ef7-2a66-41af-9a81-5146bb392846",
    "lines": [],
    "ready": false,
    "usage": 1020,
    "amount": 938.4,
    "demand": null,
    "due_on": "2026-10-07",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-09-17",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-08-19",
    "account_number": "LSG-402",
    "estimated_read": false,
    "invoice_number": "LSG-LMS-2"
   },
   {
    "id": "1fe2a0e7-e352-40fc-9621-d7b68ed19d0a",
    "lines": [],
    "ready": false,
    "usage": 1020,
    "amount": 938.4,
    "demand": null,
    "due_on": "2026-10-03",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-09-13",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-08-15",
    "account_number": "LSG-403",
    "estimated_read": false,
    "invoice_number": "LSG-OPM-2"
   },
   {
    "id": "a5d17af1-36e7-4b35-b043-3be8c7beb1fb",
    "lines": [],
    "ready": false,
    "usage": 1020,
    "amount": 938.4,
    "demand": null,
    "due_on": "2026-09-29",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-09-09",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-08-11",
    "account_number": "LSG-404",
    "estimated_read": false,
    "invoice_number": "LSG-PGE-2"
   },
   {
    "id": "7cca023d-3f64-4951-ae80-f922d8d793bb",
    "lines": [],
    "ready": true,
    "usage": 72901,
    "amount": 8019.11,
    "demand": 230,
    "due_on": "2026-09-25",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-09-04",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-08-06",
    "account_number": "TGE-101",
    "estimated_read": false,
    "invoice_number": "TGE-CCE-15"
   },
   {
    "id": "09aab9fe-5a3b-43bc-bd5d-2a8565403dd0",
    "lines": [],
    "ready": true,
    "usage": 306186,
    "amount": 33680.46,
    "demand": 966,
    "due_on": "2026-09-25",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-09-04",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-08-06",
    "account_number": "TGE-102",
    "estimated_read": false,
    "invoice_number": "TGE-FHS-15"
   },
   {
    "id": "baf72890-9901-4e3a-b193-2db24414dc0b",
    "lines": [],
    "ready": true,
    "usage": 138513,
    "amount": 15236.43,
    "demand": 437,
    "due_on": "2026-09-25",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-09-04",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-08-06",
    "account_number": "TGE-103",
    "estimated_read": false,
    "invoice_number": "TGE-LMS-15"
   },
   {
    "id": "d2980663-2542-487e-b1dc-b107bd139c66",
    "lines": [],
    "ready": true,
    "usage": 131222,
    "amount": 14434.42,
    "demand": 414,
    "due_on": "2026-09-25",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-09-04",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-08-06",
    "account_number": "TGE-104",
    "estimated_read": false,
    "invoice_number": "TGE-OPM-15"
   },
   {
    "id": "84c34063-6eb1-4bf4-a335-e6d7785909ef",
    "lines": [],
    "ready": true,
    "usage": 69985,
    "amount": 7698.35,
    "demand": 221,
    "due_on": "2026-09-25",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-09-04",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-08-06",
    "account_number": "TGE-105",
    "estimated_read": false,
    "invoice_number": "TGE-PGE-15"
   },
   {
    "id": "0b602ee8-d1e2-4d02-856c-6e62d2719a75",
    "lines": [],
    "ready": true,
    "usage": 80191,
    "amount": 8821.01,
    "demand": 253,
    "due_on": "2026-09-25",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-09-04",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-08-06",
    "account_number": "TGE-106",
    "estimated_read": false,
    "invoice_number": "TGE-RBE-15"
   },
   {
    "id": "c096f81e-87cb-41db-a5cc-eeabfaa29efc",
    "lines": [],
    "ready": false,
    "usage": 118000,
    "amount": 1062,
    "demand": null,
    "due_on": "2026-09-21",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-09-01",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-08-03",
    "account_number": "DCW-2207",
    "estimated_read": false,
    "invoice_number": "DCW-260901"
   },
   {
    "id": "c9ccc7ef-1139-47df-af7f-c4102b37db6c",
    "lines": [],
    "ready": false,
    "usage": 1080,
    "amount": 993.6,
    "demand": null,
    "due_on": "2026-09-11",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-08-22",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-07-24",
    "account_number": "LSG-401",
    "estimated_read": false,
    "invoice_number": "LSG-CCE-3"
   },
   {
    "id": "303098a5-9903-4131-87db-5387709db702",
    "lines": [],
    "ready": false,
    "usage": 1080,
    "amount": 993.6,
    "demand": null,
    "due_on": "2026-09-07",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-08-18",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-07-20",
    "account_number": "LSG-402",
    "estimated_read": false,
    "invoice_number": "LSG-LMS-3"
   },
   {
    "id": "57329af5-0b88-4841-9824-1c05e7cbca22",
    "lines": [],
    "ready": false,
    "usage": 1080,
    "amount": 993.6,
    "demand": null,
    "due_on": "2026-09-03",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-08-14",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-07-16",
    "account_number": "LSG-403",
    "estimated_read": false,
    "invoice_number": "LSG-OPM-3"
   },
   {
    "id": "6adf3f9d-8288-448d-960c-07fb8ea3b9ca",
    "lines": [],
    "ready": false,
    "usage": 1080,
    "amount": 993.6,
    "demand": null,
    "due_on": "2026-08-30",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-08-10",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-07-12",
    "account_number": "LSG-404",
    "estimated_read": false,
    "invoice_number": "LSG-PGE-3"
   },
   {
    "id": "1d352f36-68cd-4081-b338-ae0cc5fcddf7",
    "lines": [],
    "ready": true,
    "usage": 68846,
    "amount": 7573.06,
    "demand": 230,
    "due_on": "2026-08-26",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-08-05",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-07-07",
    "account_number": "TGE-101",
    "estimated_read": false,
    "invoice_number": "TGE-CCE-14"
   },
   {
    "id": "8f08b04e-ee5f-4a7f-ab4e-fa5b9ea972f5",
    "lines": [],
    "ready": true,
    "usage": 289152,
    "amount": 31806.72,
    "demand": 966,
    "due_on": "2026-08-26",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-08-05",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-07-07",
    "account_number": "TGE-102",
    "estimated_read": false,
    "invoice_number": "TGE-FHS-14"
   },
   {
    "id": "ac3f0b7f-434a-4d8a-8175-59ec59cfefcd",
    "lines": [],
    "ready": true,
    "usage": 130807,
    "amount": 14388.77,
    "demand": 437,
    "due_on": "2026-08-26",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-08-05",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-07-07",
    "account_number": "TGE-103",
    "estimated_read": false,
    "invoice_number": "TGE-LMS-14"
   },
   {
    "id": "d49be86a-8574-4145-858a-5c4855bd77a4",
    "lines": [],
    "ready": true,
    "usage": 123922,
    "amount": 13631.42,
    "demand": 414,
    "due_on": "2026-08-26",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-08-05",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-07-07",
    "account_number": "TGE-104",
    "estimated_read": false,
    "invoice_number": "TGE-OPM-14"
   },
   {
    "id": "ce425963-fe55-4e68-b650-5a8996752924",
    "lines": [],
    "ready": true,
    "usage": 66092,
    "amount": 7270.12,
    "demand": 221,
    "due_on": "2026-08-26",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-08-05",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-07-07",
    "account_number": "TGE-105",
    "estimated_read": false,
    "invoice_number": "TGE-PGE-14"
   },
   {
    "id": "78885e26-db57-4d02-afd3-2b6f2e842bd4",
    "lines": [],
    "ready": true,
    "usage": 75730,
    "amount": 8330.3,
    "demand": 253,
    "due_on": "2026-08-26",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-08-05",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-07-07",
    "account_number": "TGE-106",
    "estimated_read": false,
    "invoice_number": "TGE-RBE-14"
   },
   {
    "id": "f0b08189-89fa-49ee-9734-65d8b9875ba2",
    "lines": [],
    "ready": false,
    "usage": 118000,
    "amount": 1062,
    "demand": null,
    "due_on": "2026-08-22",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-08-02",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-07-04",
    "account_number": "DCW-2207",
    "estimated_read": false,
    "invoice_number": "DCW-260802"
   },
   {
    "id": "c6e271e1-c0c7-47e5-a450-1467c54e3776",
    "lines": [],
    "ready": false,
    "usage": 1140,
    "amount": 1048.8,
    "demand": null,
    "due_on": "2026-08-12",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-07-23",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-06-24",
    "account_number": "LSG-401",
    "estimated_read": false,
    "invoice_number": "LSG-CCE-4"
   }
  ],
  "month": {
   "amount": 93884.57,
   "flagged": 3,
   "received": 7,
   "requested": 0
  },
  "intake": [
   {
    "id": "c357d597-1669-4959-ba44-7e69efaead1e",
    "source": "upload",
    "document": "Texas Gridline bill, Oak Park Middle (demo).pdf",
    "proposed": {},
    "file_name": "Texas Gridline bill, Oak Park Middle (demo).pdf",
    "proposed_by": null,
    "received_at": "2026-12-07T12:06:34.154438+00:00",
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
    "expected_by": "2026-11-18",
    "account_number": "LSG-404",
    "last_bill_ends": "2026-10-09"
   },
   {
    "sample": true,
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "days_late": 16,
    "cycle_days": 30,
    "expected_by": "2026-11-22",
    "account_number": "LSG-403",
    "last_bill_ends": "2026-10-13"
   },
   {
    "sample": true,
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "days_late": 12,
    "cycle_days": 30,
    "expected_by": "2026-11-26",
    "account_number": "LSG-402",
    "last_bill_ends": "2026-10-17"
   },
   {
    "sample": true,
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "days_late": 8,
    "cycle_days": 30,
    "expected_by": "2026-11-30",
    "account_number": "LSG-401",
    "last_bill_ends": "2026-10-21"
   },
   {
    "sample": true,
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "days_late": 0,
    "cycle_days": 30,
    "expected_by": "2027-01-09",
    "account_number": "DCW-2207",
    "last_bill_ends": "2026-11-30"
   },
   {
    "sample": true,
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "days_late": 0,
    "cycle_days": 30,
    "expected_by": "2027-01-12",
    "account_number": "TGE-105",
    "last_bill_ends": "2026-12-03"
   },
   {
    "sample": true,
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "days_late": 0,
    "cycle_days": 30,
    "expected_by": "2027-01-12",
    "account_number": "TGE-106",
    "last_bill_ends": "2026-12-03"
   },
   {
    "sample": true,
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "days_late": 0,
    "cycle_days": 30,
    "expected_by": "2027-01-12",
    "account_number": "TGE-104",
    "last_bill_ends": "2026-12-03"
   },
   {
    "sample": true,
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "days_late": 0,
    "cycle_days": 30,
    "expected_by": "2027-01-12",
    "account_number": "TGE-103",
    "last_bill_ends": "2026-12-03"
   },
   {
    "sample": true,
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "days_late": 0,
    "cycle_days": 30,
    "expected_by": "2027-01-12",
    "account_number": "TGE-102",
    "last_bill_ends": "2026-12-03"
   },
   {
    "sample": true,
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "days_late": 0,
    "cycle_days": 30,
    "expected_by": "2027-01-12",
    "account_number": "TGE-101",
    "last_bill_ends": "2026-12-03"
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
    "id": "8afa97ac-c59d-4230-b2e3-9c7fed657d0a",
    "name": "Main building",
    "label": "Cypress Creek Elementary (demo)",
    "location_key": "CCE"
   },
   {
    "id": "3f476367-0617-4b06-88d2-a4603343b2e5",
    "name": "Main building",
    "label": "Founders High (demo)",
    "location_key": "FHS"
   },
   {
    "id": "d83c21f9-ad29-4014-a644-78308b76413b",
    "name": "Main building",
    "label": "Lakeview Middle (demo)",
    "location_key": "LMS"
   },
   {
    "id": "35a96efb-87f8-477e-9674-1a0a8f77feb7",
    "name": "Main building",
    "label": "Oak Park Middle (demo)",
    "location_key": "OPM"
   },
   {
    "id": "522f76db-9517-497e-bc40-48d1cbb5fc21",
    "name": "Main building",
    "label": "Pecan Grove Elementary (demo)",
    "location_key": "PGE"
   },
   {
    "id": "40e41e88-c7b3-469c-b966-c3cd75630bb0",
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
    "at": "2026-12-08T12:06:34.154438+00:00",
    "id": "402ffca3-0ff4-49f2-b6b7-d88d8a8e504d",
    "name": "Lakeview AHU-2 fan status (demo)",
    "unit": "on/off",
    "value": 1,
    "sample": true,
    "address": "sim/lms/ahu2/run",
    "connection": "Demo simulator"
   },
   {
    "at": "2026-12-08T12:06:34.154438+00:00",
    "id": "0020a96a-c844-43e2-9fd2-f0aa8db03368",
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
    "id": "ff940b5d-c33f-41f1-80db-d66427185b27",
    "name": "AHU-1 (demo)",
    "open": 1,
    "site": "Cypress Creek Elementary (demo)",
    "type": "Air handling unit",
    "asset": null,
    "under": null,
    "points": [
     {
      "at": "2026-12-08T12:00:00+00:00",
      "id": "4916367c-e462-49c1-928c-a7bd46ba5ce3",
      "name": "AHU-1 (demo) run status",
      "role": "Running (on or off)",
      "unit": "on/off",
      "value": 0,
      "writable_at_source": false
     },
     {
      "at": "2026-12-08T12:00:00+00:00",
      "id": "9964cbdf-1ada-4bb9-a1dd-a83bb942278b",
      "name": "AHU-1 (demo) supply air temp",
      "role": "Supply air temperature",
      "unit": "degF",
      "value": 58.4,
      "writable_at_source": false
     },
     {
      "at": "2026-12-08T12:00:00+00:00",
      "id": "70038e03-f2e7-45fb-b4f5-3154cbac4b7a",
      "name": "AHU-1 (demo) heating valve",
      "role": "Heating valve or stage (%)",
      "unit": "%",
      "value": 35,
      "writable_at_source": false
     },
     {
      "at": "2026-12-08T12:00:00+00:00",
      "id": "17d5b937-707f-41a7-8a7d-417e395bac28",
      "name": "AHU-1 (demo) cooling valve",
      "role": "Cooling valve or stage (%)",
      "unit": "%",
      "value": 15,
      "writable_at_source": false
     }
    ],
    "sample": true,
    "serves": "Classroom wing"
   },
   {
    "id": "3eb5f631-b4b6-4f10-ac99-d65a26bb452e",
    "name": "RTU-1 (demo)",
    "open": 1,
    "site": "Founders High (demo)",
    "type": "Rooftop unit",
    "asset": null,
    "under": null,
    "points": [
     {
      "at": "2026-12-08T12:00:00+00:00",
      "id": "01a3b57a-66a6-4abb-9e04-8652406d40db",
      "name": "RTU-1 (demo) run status",
      "role": "Running (on or off)",
      "unit": "on/off",
      "value": 1,
      "writable_at_source": false
     },
     {
      "at": "2026-12-08T12:00:00+00:00",
      "id": "fe89081b-4ded-404d-a6ea-378027aa6e80",
      "name": "RTU-1 (demo) zone temp",
      "role": "Room temperature",
      "unit": "degF",
      "value": 76.4,
      "writable_at_source": false
     },
     {
      "at": "2026-12-08T12:00:00+00:00",
      "id": "77824b4a-4acc-4955-bcb9-79d5aaa62503",
      "name": "RTU-1 (demo) zone setpoint",
      "role": "Room temperature setpoint",
      "unit": "degF",
      "value": 72,
      "writable_at_source": false
     },
     {
      "at": "2026-12-08T12:00:00+00:00",
      "id": "43d9e4a0-b61f-45df-91b0-3554b95fe9bb",
      "name": "RTU-1 (demo) power kw",
      "role": "Power (kW)",
      "unit": "kW",
      "value": 14.4,
      "writable_at_source": false
     }
    ],
    "sample": true,
    "serves": "Gym"
   },
   {
    "id": "ba564db5-1d4a-4a28-a06f-c153e849c9cf",
    "name": "RTU-3 (demo)",
    "open": 0,
    "site": "Riverbend Elementary (demo)",
    "type": "Rooftop unit",
    "asset": null,
    "under": null,
    "points": [
     {
      "at": "2026-12-08T12:00:00+00:00",
      "id": "11069533-0eca-4ed4-8aa4-1a8868935080",
      "name": "RTU-3 (demo) run status",
      "role": "Running (on or off)",
      "unit": "on/off",
      "value": 0,
      "writable_at_source": false
     },
     {
      "at": "2026-12-08T12:00:00+00:00",
      "id": "4e309276-3d70-4330-80a3-ee317231064e",
      "name": "RTU-3 (demo) zone temp",
      "role": "Room temperature",
      "unit": "degF",
      "value": 76.8,
      "writable_at_source": false
     },
     {
      "at": "2026-12-08T12:00:00+00:00",
      "id": "e3dc438d-9e8f-472d-9397-9e637fd58871",
      "name": "RTU-3 (demo) zone setpoint",
      "role": "Room temperature setpoint",
      "unit": "degF",
      "value": 72,
      "writable_at_source": false
     },
     {
      "at": "2026-12-08T12:00:00+00:00",
      "id": "daee462f-deac-48b9-85f7-afcbd03813ca",
      "name": "RTU-3 (demo) power kw",
      "role": "Power (kW)",
      "unit": "kW",
      "value": 0.3,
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
    "id": "8df0ce19-eab8-483c-836e-0c007d0deb0b",
    "name": "Demo simulator",
    "points": 14,
    "sample": true,
    "status": "Connected",
    "address": null,
    "enabled": true,
    "gateway": null,
    "last_ok": "2026-12-08T12:06:34.154438+00:00",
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
   },
   {
    "t": "2026-12-07T22:00:00+00:00",
    "v": 1
   },
   {
    "t": "2026-12-07T23:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-08T00:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-08T01:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-08T02:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-08T03:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-08T04:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-08T05:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-08T06:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-08T07:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-08T08:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-08T09:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-08T10:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-08T11:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-08T12:00:00+00:00",
    "v": 0
   }
  ],
  "meter": "AHU-1 (demo) run status",
  "sample": true,
  "allowed": true
 },
 "energy_budget_overview": {
  "sites": [
   {
    "id": "40e41e88-c7b3-469c-b966-c3cd75630bb0",
    "name": "Main building",
    "label": "Riverbend Elementary (demo)",
    "actual": 30038,
    "months": 3,
    "sample": true,
    "budget_year": 104400,
    "location_key": "RBE",
    "variance_pct": 15.1,
    "budget_to_date": 26100,
    "weather_station": null
   },
   {
    "id": "35a96efb-87f8-477e-9674-1a0a8f77feb7",
    "name": "Main building",
    "label": "Oak Park Middle (demo)",
    "actual": 45995,
    "months": 3,
    "sample": true,
    "budget_year": 170400,
    "location_key": "OPM",
    "variance_pct": 8,
    "budget_to_date": 42600,
    "weather_station": null
   },
   {
    "id": "8afa97ac-c59d-4230-b2e3-9c7fed657d0a",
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
    "id": "3f476367-0617-4b06-88d2-a4603343b2e5",
    "name": "Main building",
    "label": "Founders High (demo)",
    "actual": 102540,
    "months": 3,
    "sample": true,
    "budget_year": 398400,
    "location_key": "FHS",
    "variance_pct": 3,
    "budget_to_date": 99600,
    "weather_station": null
   },
   {
    "id": "d83c21f9-ad29-4014-a644-78308b76413b",
    "name": "Main building",
    "label": "Lakeview Middle (demo)",
    "actual": 46255,
    "months": 3,
    "sample": true,
    "budget_year": 180000,
    "location_key": "LMS",
    "variance_pct": 2.8,
    "budget_to_date": 45000,
    "weather_station": null
   },
   {
    "id": "522f76db-9517-497e-bc40-48d1cbb5fc21",
    "name": "Main building",
    "label": "Pecan Grove Elementary (demo)",
    "actual": 23380,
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
   "actual": 272626,
   "budget_year": 1039200,
   "budget_to_date": 259800
  },
  "allowed": true,
  "can_set": true,
  "weather": {
   "days": 561,
   "latest": "2026-12-08",
   "sample": true,
   "stations": 1
  },
  "forecast": [
   {
    "low": 28886,
    "high": 30632,
    "basis": "The bill for the same month last year ($28,880) times how the last three bills compare with a year earlier (100%, 100%, 106%).",
    "expected": 29500,
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "account_number": "TGE-102",
    "last_bill_ends": "2026-12-03"
   },
   {
    "low": 12380,
    "high": 15215,
    "basis": "The bill for the same month last year ($12,377) times how the last three bills compare with a year earlier (100%, 100%, 123%).",
    "expected": 13339,
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "account_number": "TGE-104",
    "last_bill_ends": "2026-12-03"
   },
   {
    "low": 13067,
    "high": 13723,
    "basis": "The bill for the same month last year ($13,065) times how the last three bills compare with a year earlier (100%, 100%, 105%).",
    "expected": 13301,
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "account_number": "TGE-103",
    "last_bill_ends": "2026-12-03"
   },
   {
    "low": 7565,
    "high": 11263,
    "basis": "The bill for the same month last year ($7,564) times how the last three bills compare with a year earlier (100%, 100%, 149%).",
    "expected": 8806,
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "account_number": "TGE-106",
    "last_bill_ends": "2026-12-03"
   },
   {
    "low": 6878,
    "high": 7297,
    "basis": "The bill for the same month last year ($6,876) times how the last three bills compare with a year earlier (100%, 100%, 106%).",
    "expected": 7025,
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "account_number": "TGE-101",
    "last_bill_ends": "2026-12-03"
   },
   {
    "low": 6603,
    "high": 6943,
    "basis": "The bill for the same month last year ($5,677) times how the last three bills compare with a year earlier (116%, 117%, 122%).",
    "expected": 6723,
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "account_number": "TGE-105",
    "last_bill_ends": "2026-12-03"
   },
   {
    "low": null,
    "high": null,
    "basis": null,
    "expected": null,
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "account_number": "DCW-2207",
    "last_bill_ends": "2026-11-30"
   },
   {
    "low": null,
    "high": null,
    "basis": null,
    "expected": null,
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "account_number": "LSG-401",
    "last_bill_ends": "2026-10-21"
   },
   {
    "low": null,
    "high": null,
    "basis": null,
    "expected": null,
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "account_number": "LSG-402",
    "last_bill_ends": "2026-10-17"
   },
   {
    "low": null,
    "high": null,
    "basis": null,
    "expected": null,
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "account_number": "LSG-403",
    "last_bill_ends": "2026-10-13"
   },
   {
    "low": null,
    "high": null,
    "basis": null,
    "expected": null,
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "account_number": "LSG-404",
    "last_bill_ends": "2026-10-09"
   }
  ],
  "forecast_total": {
   "low": 75379,
   "high": 85073,
   "without": 5,
   "accounts": 6,
   "expected": 78694
  },
  "fiscal_year_starts": "2026-09-01"
 },
 "meter_profile": {
  "unit": "kWh",
  "hours": [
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
   },
   {
    "t": "2026-12-07T21:00:00+00:00",
    "v": 831.6
   },
   {
    "t": "2026-12-07T22:00:00+00:00",
    "v": 806.4
   },
   {
    "t": "2026-12-07T23:00:00+00:00",
    "v": 434.3
   },
   {
    "t": "2026-12-08T00:00:00+00:00",
    "v": 205.8
   },
   {
    "t": "2026-12-08T01:00:00+00:00",
    "v": 205.8
   },
   {
    "t": "2026-12-08T02:00:00+00:00",
    "v": 201.6
   },
   {
    "t": "2026-12-08T03:00:00+00:00",
    "v": 216.3
   },
   {
    "t": "2026-12-08T04:00:00+00:00",
    "v": 210
   },
   {
    "t": "2026-12-08T05:00:00+00:00",
    "v": 207.9
   },
   {
    "t": "2026-12-08T06:00:00+00:00",
    "v": 535.1
   },
   {
    "t": "2026-12-08T07:00:00+00:00",
    "v": 546
   },
   {
    "t": "2026-12-08T08:00:00+00:00",
    "v": 529.6
   },
   {
    "t": "2026-12-08T09:00:00+00:00",
    "v": 518.7
   },
   {
    "t": "2026-12-08T10:00:00+00:00",
    "v": 535.1
   },
   {
    "t": "2026-12-08T11:00:00+00:00",
    "v": 201.6
   }
  ],
  "meter": "E-FHS",
  "sample": true,
  "allowed": true
 }
};
