// Recorded by scripts/energy-fixtures.mjs from the demo district. Do not edit by hand.
export const ENERGY = {
 "energy_command_center": {
  "use": [
   {
    "unit": "kWh",
    "last_30": 800198,
    "prior_30": 140507,
    "commodity": "electricity",
    "change_pct": null
   },
   {
    "unit": "gal",
    "last_30": 136339,
    "prior_30": 17777,
    "commodity": "water",
    "change_pct": null
   }
  ],
  "sites": [
   {
    "id": "48e24690-1210-4904-9cab-84d36719d2c9",
    "eui": 40.8,
    "name": "Main building",
    "open": 3,
    "label": "Founders High (demo)",
    "worst": 67,
    "kwh_30": 305016,
    "at_risk": 4936,
    "cost_12m": 350904,
    "floor_area": 310000,
    "cost_per_sqft": 1.13
   },
   {
    "id": "11ab3bc5-0ebb-4f4b-b3e9-819f769cf6da",
    "eui": 40.9,
    "name": "Main building",
    "open": 3,
    "label": "Riverbend Elementary (demo)",
    "worst": 62,
    "kwh_30": 76807,
    "at_risk": 5851,
    "cost_12m": 95439,
    "floor_area": 78000,
    "cost_per_sqft": 1.22
   },
   {
    "id": "06ce68ca-a110-4700-a45f-41b18421554d",
    "eui": 45.9,
    "name": "Main building",
    "open": 3,
    "label": "Oak Park Middle (demo)",
    "worst": 56,
    "kwh_30": 150524,
    "at_risk": 6374,
    "cost_12m": 152648,
    "floor_area": 136000,
    "cost_per_sqft": 1.12
   },
   {
    "id": "ed64bc7a-dbfa-487e-944c-ccefce8768bb",
    "eui": 40.8,
    "name": "Main building",
    "open": 2,
    "label": "Cypress Creek Elementary (demo)",
    "worst": 45,
    "kwh_30": 72742,
    "at_risk": 1064,
    "cost_12m": 83549,
    "floor_area": 74000,
    "cost_per_sqft": 1.13
   },
   {
    "id": "d83e589a-8d44-4204-8e72-d7a3c394e8e8",
    "eui": 34.5,
    "name": "Main building",
    "open": 2,
    "label": "Pecan Grove Elementary (demo)",
    "worst": 27,
    "kwh_30": 67221,
    "at_risk": 920,
    "cost_12m": 81554,
    "floor_area": 81000,
    "cost_per_sqft": 1.01
   },
   {
    "id": "fe448b5e-fa43-4d23-b41f-c6c9eb06b8f4",
    "eui": 37.4,
    "name": "Main building",
    "open": 1,
    "label": "Lakeview Middle (demo)",
    "worst": 4,
    "kwh_30": 127889,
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
    "id": "26f5f324-4e31-47d7-b9f5-9336425b7488",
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
    "meter_id": "fc9402d6-3dae-4b1f-9f20-02af65f667a6",
    "priority": 67,
    "severity": "High",
    "equipment": null,
    "confidence": 0.9,
    "first_seen": "2026-12-08T00:06:06.349659+00:00",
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
    "id": "1db1c3db-d49d-4838-826b-1d0a91a16ecd",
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
    "meter_id": "e7424101-80f9-44a3-997d-f97552b9bfc6",
    "priority": 62,
    "severity": "High",
    "equipment": null,
    "confidence": 0.75,
    "first_seen": "2026-12-08T00:06:06.349659+00:00",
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
    "id": "c41f9894-4863-4eb6-bb1b-b7a8f216a40d",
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
    "meter_id": "05434914-fd09-43b3-8e15-257cc598a17e",
    "priority": 56,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.8,
    "first_seen": "2026-12-08T00:06:06.349659+00:00",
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
    "id": "0dc6a559-625f-49a6-8de3-ada7a20c3e4f",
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
    "meter_id": "e7424101-80f9-44a3-997d-f97552b9bfc6",
    "priority": 56,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.8,
    "first_seen": "2026-12-08T00:06:06.349659+00:00",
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
    "id": "dbbe44bd-b80c-4f7f-8eb1-ae67f013d8a7",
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
    "first_seen": "2026-12-08T00:06:06.349659+00:00",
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
    "id": "95c44e76-e4f8-4e5c-9d3f-8326b44cdcd5",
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
    "meter_id": "f18faa34-d9fb-44cb-9e06-37a1e3eadf5e",
    "priority": 45,
    "severity": "High",
    "equipment": null,
    "confidence": 0.9,
    "first_seen": "2026-12-08T00:06:06.349659+00:00",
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
    "id": "0237f26c-34cf-4395-9bbe-9740067c1b38",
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
    "meter_id": "05434914-fd09-43b3-8e15-257cc598a17e",
    "priority": 40,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.7,
    "first_seen": "2026-12-08T00:06:06.349659+00:00",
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
    "id": "f2bdf70b-9704-4938-80a0-8567c529b921",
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
    "first_seen": "2026-12-08T00:06:06.349659+00:00",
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
    "id": "79bbf4a6-b0f3-4150-89ad-981c9f17a8d0",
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
    "meter_id": "cffe0c38-a387-4c58-8ab2-213fb4077710",
    "priority": 27,
    "severity": "High",
    "equipment": null,
    "confidence": 0.9,
    "first_seen": "2026-12-08T00:06:06.349659+00:00",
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
    "id": "0bc7ff24-0321-4466-92fa-4cedaba3ca4e",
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
    "first_seen": "2026-12-08T00:06:06.349659+00:00",
    "assigned_to": null,
    "description": "Between 22:00 and 4:00 over the last three nights this rooftop unit was running in 72 of 72 readings. It drew about 14.9 kW.",
    "equipment_id": "81174ece-ffd2-4a4e-a638-74faf43d7130",
    "likely_cause": "An override left in hand, a schedule that was never set, or a failed occupancy sensor.",
    "needs_approval": true,
    "est_monthly_cost": 296,
    "agent_can_resolve": false,
    "recommended_action": "Check the unit's schedule and overrides at the controller. Releasing an override is done there, by a person."
   },
   {
    "id": "f05c7d5a-430d-4c3f-bd86-7d29ec736896",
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
    "first_seen": "2026-12-08T00:06:06.349659+00:00",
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
    "id": "2da7ae96-cb79-45f4-9e99-97dd4317af40",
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
    "first_seen": "2026-12-08T00:06:06.349659+00:00",
    "assigned_to": null,
    "description": "In 96 of the last 96 readings both the heating and the cooling were more than 10% open.",
    "equipment_id": "590878c6-cd39-4b87-a029-7b03a2e367a5",
    "likely_cause": "A leaking or stuck valve, sensors that disagree, or control loops fighting each other.",
    "needs_approval": true,
    "est_monthly_cost": null,
    "agent_can_resolve": false,
    "recommended_action": "Send a controls technician. This usually needs a valve or a tuning fix, not a schedule change."
   },
   {
    "id": "8a71f8e6-a6d3-4b6c-97f8-db2c2eb2b30d",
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
    "meter_id": "fc9402d6-3dae-4b1f-9f20-02af65f667a6",
    "priority": 17,
    "severity": "Medium",
    "equipment": null,
    "confidence": 1,
    "first_seen": "2026-12-08T00:06:06.349659+00:00",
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
    "id": "30a58253-f76d-4454-9fc3-fe7a3e9aa1ba",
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
    "first_seen": "2026-12-08T00:06:06.349659+00:00",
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
    "id": "f686d8c3-15a0-498b-bef2-5f66c504eaa1",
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
    "first_seen": "2026-12-08T00:06:06.349659+00:00",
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
    "id": "98599342-915b-448a-a032-53686f1bbcb1",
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
    "first_seen": "2026-12-08T00:06:06.349659+00:00",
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
    "id": "1bc6cb26-5542-4600-af71-39ba3cb587c2",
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
    "first_seen": "2026-12-08T00:06:06.349659+00:00",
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
    "id": "4ed8db6e-b6fe-4d1e-af51-f7f5c623f0ba",
    "kind": "missing_data",
    "site": "Lakeview Middle (demo)",
    "meter": "E-LMS",
    "title": "No data from meter E-LMS for 20 hours",
    "sample": true,
    "status": "Open",
    "evidence": {
     "hours_silent": 20,
     "last_reading": "2026-12-06T22:00:00-06:00"
    },
    "meter_id": "c6851211-538b-4fbb-9c8e-2a6edfe4e8e9",
    "priority": 4,
    "severity": "Low",
    "equipment": null,
    "confidence": 0.95,
    "first_seen": "2026-12-08T00:06:06.349659+00:00",
    "assigned_to": null,
    "description": "The last reading from meter E-LMS (Main electric service) arrived Dec 6 at 10:00 PM. Everything after that is missing, and nothing has been filled in.",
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
   "at": "2026-11-09T17:00:00+00:00",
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
    "id": "34acfd7a-5009-43d3-af17-6908e0de06f5",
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
    "id": "1c0ad9f0-407f-433b-a11c-6975bfff1f21",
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
    "id": "72523fc1-7c4b-468d-902a-31c0bbc56f8f",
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
    "id": "eaac13ad-41e6-4c90-8a8d-73860fd8bca7",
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
    "id": "46ed753c-9cdd-4221-9ee9-3262cdd5c7ad",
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
    "id": "05e9172c-6354-4606-9a1b-1899b056fc39",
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
    "id": "a09d7001-e30e-4bb1-a73b-2315942c05d5",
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
    "id": "e187c0ca-287e-424b-8b06-669b477ce65b",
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
    "id": "d08dc3aa-18cb-43ef-bdb5-059483b3d317",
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
    "id": "11966441-9753-4bf7-af00-905ac6708df7",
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
    "id": "69c8a5c6-afb4-4fc4-a3e9-19f09ed533d5",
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
    "id": "2905190b-913a-4a37-a947-6d6e7c093e15",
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
    "id": "06e85369-13e7-4205-9ba9-771c6e403c62",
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
    "id": "9d6d5415-978f-446b-80d4-9fff1146278d",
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
    "id": "be05a398-cbf6-4e06-a26f-5c7e03979f88",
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
    "id": "5095367a-f920-4da2-8a69-e1650ff5469a",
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
    "id": "9e189e60-9f57-4422-af86-ba7bda4d5ac4",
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
    "id": "2ad17cf3-8806-42f8-8081-9d8daa13be1f",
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
    "id": "28e7fdfc-32b1-410d-b870-56de3f8fb5f1",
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
    "id": "966a8344-e088-4a5a-b47c-e67816e53122",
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
    "id": "8550001f-75e0-451f-aa48-c9900321fb6f",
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
    "id": "2aca4f36-9af3-4ab8-9664-d40b88ca9b47",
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
    "id": "0ee6717c-29d3-4955-b27d-2ade10b7d9cf",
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
    "id": "0e85991a-dce0-4e79-bbee-9bed04892dd3",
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
    "id": "3ca9e21d-53f7-44c3-89aa-085764447e21",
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
    "id": "0879c857-185c-4b7d-8f91-ee8c99785d48",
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
    "id": "d5cee0f6-ea4c-4a14-bf78-861f4322dfe0",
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
    "id": "09e926bf-5c28-4eb5-89db-ad4474c28758",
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
    "id": "55bb7764-a4ee-4a86-b3b9-ae5cce0dc269",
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
    "id": "c47a31ea-846f-46e9-bd6b-d898c71bf688",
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
    "id": "345edecd-65da-4f87-9c8d-c946ecc84325",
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
    "id": "ae7b5f91-46df-414a-b9be-619d14a2a4bb",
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
    "id": "f04d6814-3aa1-461e-882e-68164890ae99",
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
    "id": "06099cdf-4a52-47b7-bddf-bc11bfb84ab2",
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
    "id": "3b87f636-f552-4186-8823-69f896b52023",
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
    "id": "0dc17dc1-3991-4d96-8bd1-9973b96b2b13",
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
    "id": "9ed068aa-a121-40e2-b83c-07769aa34d44",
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
    "id": "cb2142c0-b61a-4531-a26a-156a4c12e95b",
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
    "id": "bb543ad1-68d1-49e8-b7a2-398557091a18",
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
    "id": "da345948-302a-47fc-be1e-8a1fbe770b55",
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
    "id": "197aeac9-734c-4ded-b1a6-721b6c42a7d7",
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
    "id": "dc6a2c22-4962-4bef-9815-7269312b8c27",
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
    "id": "eff5c2da-3571-44cd-9f9f-57e0d25175ac",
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
    "id": "68cc765b-fb7a-4f99-8da2-cfa438d22587",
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
    "id": "8a90946e-dcbd-4ee5-a471-2be01d307a68",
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
    "id": "8fc0eb95-a127-40cf-abb5-eb002fa0c273",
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
    "id": "5a5b5159-4366-44b8-985e-8f657ecb736c",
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
    "id": "77ef9d75-bce3-4e24-9a16-45d06092f4d7",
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
    "id": "ed64bc7a-dbfa-487e-944c-ccefce8768bb",
    "name": "Main building",
    "campus": "Cypress Creek Elementary (demo)",
    "students": 540,
    "floor_area": 74000,
    "year_built": 1987,
    "location_key": "CCE"
   },
   {
    "id": "48e24690-1210-4904-9cab-84d36719d2c9",
    "name": "Main building",
    "campus": "Founders High (demo)",
    "students": 2400,
    "floor_area": 310000,
    "year_built": 2012,
    "location_key": "FHS"
   },
   {
    "id": "fe448b5e-fa43-4d23-b41f-c6c9eb06b8f4",
    "name": "Main building",
    "campus": "Lakeview Middle (demo)",
    "students": 980,
    "floor_area": 142000,
    "year_built": 2006,
    "location_key": "LMS"
   },
   {
    "id": "06ce68ca-a110-4700-a45f-41b18421554d",
    "name": "Main building",
    "campus": "Oak Park Middle (demo)",
    "students": 890,
    "floor_area": 136000,
    "year_built": 2001,
    "location_key": "OPM"
   },
   {
    "id": "d83e589a-8d44-4204-8e72-d7a3c394e8e8",
    "name": "Main building",
    "campus": "Pecan Grove Elementary (demo)",
    "students": 650,
    "floor_area": 81000,
    "year_built": 2016,
    "location_key": "PGE"
   },
   {
    "id": "11ab3bc5-0ebb-4f4b-b3e9-819f769cf6da",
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
    "id": "b5d41b57-eec4-45f3-85fd-544044225fb2",
    "rate": 0.009,
    "meters": [
     {
      "id": "cffe0c38-a387-4c58-8ab2-213fb4077710",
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
      "last_reading": "2026-12-07T23:00:00+00:00",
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
    "id": "cc5a3b98-571a-4e79-a587-a0254cdb8ae4",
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
    "id": "04390e76-c609-411b-8bce-5d64aa492e8c",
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
    "id": "e78444fb-32e4-4267-9380-28993e0ee051",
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
    "id": "4c600d4c-8105-4313-ab3e-e3052f727b7e",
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
    "id": "0eb21177-0660-4a53-9c0d-19f54e73cbf7",
    "rate": 0.11,
    "meters": [
     {
      "id": "f18faa34-d9fb-44cb-9e06-37a1e3eadf5e",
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
      "last_reading": "2026-12-07T23:00:00+00:00",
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
    "id": "f9c3cd88-7af6-4dcf-8b8f-60590a51dfff",
    "rate": 0.11,
    "meters": [
     {
      "id": "fc9402d6-3dae-4b1f-9f20-02af65f667a6",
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
      "last_reading": "2026-12-07T23:00:00+00:00",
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
    "id": "3d0bbe0d-b8c1-4a03-901e-c8116752e407",
    "rate": 0.11,
    "meters": [
     {
      "id": "c6851211-538b-4fbb-9c8e-2a6edfe4e8e9",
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
      "last_reading": "2026-12-07T04:00:00+00:00",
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
    "id": "41993571-a8a6-41f5-8086-359c25bde288",
    "rate": 0.11,
    "meters": [
     {
      "id": "05434914-fd09-43b3-8e15-257cc598a17e",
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
      "last_reading": "2026-12-07T23:00:00+00:00",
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
    "id": "437436a6-ff15-4b12-b440-826d47ff9995",
    "rate": 0.11,
    "meters": [
     {
      "id": "f733bd41-8841-4173-9ac0-a5f8ba2a02c6",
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
      "last_reading": "2026-12-07T23:00:00+00:00",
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
    "id": "5d979973-cf56-483b-84b6-074885667fd0",
    "rate": 0.1137,
    "meters": [
     {
      "id": "e7424101-80f9-44a3-997d-f97552b9bfc6",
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
      "last_reading": "2026-12-07T23:00:00+00:00",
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
    "id": "9ce2917c-0c5c-4c16-b19e-d5491b399c24",
    "name": "Demo City Water (demo)",
    "phone": null,
    "vendor_key": null,
    "commodities": [
     "water"
    ]
   },
   {
    "id": "46a16250-b511-4878-a369-c3c0b1c00a4d",
    "name": "Lone Star Gas (demo)",
    "phone": null,
    "vendor_key": null,
    "commodities": [
     "natural_gas"
    ]
   },
   {
    "id": "7d2796ff-f726-4e6d-9f64-ba78a9a8db86",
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
    "id": "34acfd7a-5009-43d3-af17-6908e0de06f5",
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
    "id": "1c0ad9f0-407f-433b-a11c-6975bfff1f21",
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
    "id": "72523fc1-7c4b-468d-902a-31c0bbc56f8f",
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
    "id": "eaac13ad-41e6-4c90-8a8d-73860fd8bca7",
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
    "id": "46ed753c-9cdd-4221-9ee9-3262cdd5c7ad",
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
    "id": "05e9172c-6354-4606-9a1b-1899b056fc39",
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
    "id": "a09d7001-e30e-4bb1-a73b-2315942c05d5",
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
    "id": "e187c0ca-287e-424b-8b06-669b477ce65b",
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
    "id": "d08dc3aa-18cb-43ef-bdb5-059483b3d317",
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
    "id": "11966441-9753-4bf7-af00-905ac6708df7",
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
    "id": "69c8a5c6-afb4-4fc4-a3e9-19f09ed533d5",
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
    "id": "2905190b-913a-4a37-a947-6d6e7c093e15",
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
    "id": "06e85369-13e7-4205-9ba9-771c6e403c62",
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
    "id": "9d6d5415-978f-446b-80d4-9fff1146278d",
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
    "id": "be05a398-cbf6-4e06-a26f-5c7e03979f88",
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
    "id": "5095367a-f920-4da2-8a69-e1650ff5469a",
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
    "id": "9e189e60-9f57-4422-af86-ba7bda4d5ac4",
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
    "id": "2ad17cf3-8806-42f8-8081-9d8daa13be1f",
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
    "id": "28e7fdfc-32b1-410d-b870-56de3f8fb5f1",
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
    "id": "966a8344-e088-4a5a-b47c-e67816e53122",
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
    "id": "8550001f-75e0-451f-aa48-c9900321fb6f",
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
    "id": "2aca4f36-9af3-4ab8-9664-d40b88ca9b47",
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
    "id": "0ee6717c-29d3-4955-b27d-2ade10b7d9cf",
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
    "id": "0e85991a-dce0-4e79-bbee-9bed04892dd3",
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
    "id": "3ca9e21d-53f7-44c3-89aa-085764447e21",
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
    "id": "0879c857-185c-4b7d-8f91-ee8c99785d48",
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
    "id": "d5cee0f6-ea4c-4a14-bf78-861f4322dfe0",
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
    "id": "09e926bf-5c28-4eb5-89db-ad4474c28758",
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
    "id": "55bb7764-a4ee-4a86-b3b9-ae5cce0dc269",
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
    "id": "c47a31ea-846f-46e9-bd6b-d898c71bf688",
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
    "id": "345edecd-65da-4f87-9c8d-c946ecc84325",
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
    "id": "ae7b5f91-46df-414a-b9be-619d14a2a4bb",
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
    "id": "f04d6814-3aa1-461e-882e-68164890ae99",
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
    "id": "06099cdf-4a52-47b7-bddf-bc11bfb84ab2",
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
    "id": "3b87f636-f552-4186-8823-69f896b52023",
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
    "id": "0dc17dc1-3991-4d96-8bd1-9973b96b2b13",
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
    "id": "9ed068aa-a121-40e2-b83c-07769aa34d44",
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
    "id": "cb2142c0-b61a-4531-a26a-156a4c12e95b",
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
    "id": "bb543ad1-68d1-49e8-b7a2-398557091a18",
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
    "id": "da345948-302a-47fc-be1e-8a1fbe770b55",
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
    "id": "197aeac9-734c-4ded-b1a6-721b6c42a7d7",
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
    "id": "dc6a2c22-4962-4bef-9815-7269312b8c27",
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
    "id": "eff5c2da-3571-44cd-9f9f-57e0d25175ac",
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
    "id": "68cc765b-fb7a-4f99-8da2-cfa438d22587",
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
    "id": "8a90946e-dcbd-4ee5-a471-2be01d307a68",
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
    "id": "8fc0eb95-a127-40cf-abb5-eb002fa0c273",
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
    "id": "5a5b5159-4366-44b8-985e-8f657ecb736c",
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
    "id": "77ef9d75-bce3-4e24-9a16-45d06092f4d7",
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
    "id": "a356a371-e8a2-4baf-8040-7626489a5c60",
    "source": "upload",
    "document": "Texas Gridline bill, Oak Park Middle (demo).pdf",
    "proposed": {},
    "file_name": "Texas Gridline bill, Oak Park Middle (demo).pdf",
    "proposed_by": null,
    "received_at": "2026-12-07T00:06:06.349659+00:00",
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
    "id": "ed64bc7a-dbfa-487e-944c-ccefce8768bb",
    "name": "Main building",
    "label": "Cypress Creek Elementary (demo)",
    "location_key": "CCE"
   },
   {
    "id": "48e24690-1210-4904-9cab-84d36719d2c9",
    "name": "Main building",
    "label": "Founders High (demo)",
    "location_key": "FHS"
   },
   {
    "id": "fe448b5e-fa43-4d23-b41f-c6c9eb06b8f4",
    "name": "Main building",
    "label": "Lakeview Middle (demo)",
    "location_key": "LMS"
   },
   {
    "id": "06ce68ca-a110-4700-a45f-41b18421554d",
    "name": "Main building",
    "label": "Oak Park Middle (demo)",
    "location_key": "OPM"
   },
   {
    "id": "d83e589a-8d44-4204-8e72-d7a3c394e8e8",
    "name": "Main building",
    "label": "Pecan Grove Elementary (demo)",
    "location_key": "PGE"
   },
   {
    "id": "11ab3bc5-0ebb-4f4b-b3e9-819f769cf6da",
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
    "at": "2026-12-08T00:06:06.349659+00:00",
    "id": "5362261c-1f3c-4e37-8d87-df57c4bc25fc",
    "name": "Lakeview AHU-2 fan status (demo)",
    "unit": "on/off",
    "value": 1,
    "sample": true,
    "address": "sim/lms/ahu2/run",
    "connection": "Demo simulator"
   },
   {
    "at": "2026-12-08T00:06:06.349659+00:00",
    "id": "24c98ca4-22b9-4fd2-9f62-1452f887e929",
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
    "id": "590878c6-cd39-4b87-a029-7b03a2e367a5",
    "name": "AHU-1 (demo)",
    "open": 1,
    "site": "Cypress Creek Elementary (demo)",
    "type": "Air handling unit",
    "asset": null,
    "under": null,
    "points": [
     {
      "at": "2026-12-08T00:00:00+00:00",
      "id": "998426eb-7a18-4640-b0ee-02e3c99d12c6",
      "name": "AHU-1 (demo) run status",
      "role": "Running (on or off)",
      "unit": "on/off",
      "value": 0,
      "writable_at_source": false
     },
     {
      "at": "2026-12-08T00:00:00+00:00",
      "id": "c25a106e-a095-4aa8-9bfc-06664f848a49",
      "name": "AHU-1 (demo) supply air temp",
      "role": "Supply air temperature",
      "unit": "degF",
      "value": 58.6,
      "writable_at_source": false
     },
     {
      "at": "2026-12-08T00:00:00+00:00",
      "id": "4ee460c6-7eca-4b9e-acdc-444c4f1c0da5",
      "name": "AHU-1 (demo) heating valve",
      "role": "Heating valve or stage (%)",
      "unit": "%",
      "value": 35,
      "writable_at_source": false
     },
     {
      "at": "2026-12-08T00:00:00+00:00",
      "id": "1b05c86d-a52c-4267-8a0f-163b6dc8b8a5",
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
    "id": "81174ece-ffd2-4a4e-a638-74faf43d7130",
    "name": "RTU-1 (demo)",
    "open": 1,
    "site": "Founders High (demo)",
    "type": "Rooftop unit",
    "asset": null,
    "under": null,
    "points": [
     {
      "at": "2026-12-08T00:00:00+00:00",
      "id": "ff0b2711-82b2-4ad4-b013-6d82086c1597",
      "name": "RTU-1 (demo) run status",
      "role": "Running (on or off)",
      "unit": "on/off",
      "value": 1,
      "writable_at_source": false
     },
     {
      "at": "2026-12-08T00:00:00+00:00",
      "id": "f0745f6b-1f22-4ac0-a713-d58e17e15532",
      "name": "RTU-1 (demo) zone temp",
      "role": "Room temperature",
      "unit": "degF",
      "value": 76.2,
      "writable_at_source": false
     },
     {
      "at": "2026-12-08T00:00:00+00:00",
      "id": "bd0e4cfb-b78f-4725-baed-d61de6042fe5",
      "name": "RTU-1 (demo) zone setpoint",
      "role": "Room temperature setpoint",
      "unit": "degF",
      "value": 72,
      "writable_at_source": false
     },
     {
      "at": "2026-12-08T00:00:00+00:00",
      "id": "e0d96c4f-7854-4b3a-af60-1f1d7a82fc6f",
      "name": "RTU-1 (demo) power kw",
      "role": "Power (kW)",
      "unit": "kW",
      "value": 14.6,
      "writable_at_source": false
     }
    ],
    "sample": true,
    "serves": "Gym"
   },
   {
    "id": "b7b9472e-a493-487e-9df5-6cf55e8c1243",
    "name": "RTU-3 (demo)",
    "open": 0,
    "site": "Riverbend Elementary (demo)",
    "type": "Rooftop unit",
    "asset": null,
    "under": null,
    "points": [
     {
      "at": "2026-12-08T00:00:00+00:00",
      "id": "7682b35f-10f2-4fae-8a96-46ada9a167d1",
      "name": "RTU-3 (demo) run status",
      "role": "Running (on or off)",
      "unit": "on/off",
      "value": 0,
      "writable_at_source": false
     },
     {
      "at": "2026-12-08T00:00:00+00:00",
      "id": "98354fd6-8a1b-4db3-a390-68c27c588ba8",
      "name": "RTU-3 (demo) zone temp",
      "role": "Room temperature",
      "unit": "degF",
      "value": 76.1,
      "writable_at_source": false
     },
     {
      "at": "2026-12-08T00:00:00+00:00",
      "id": "69dcb874-0f16-4190-b74d-012b81b6ebde",
      "name": "RTU-3 (demo) zone setpoint",
      "role": "Room temperature setpoint",
      "unit": "degF",
      "value": 72,
      "writable_at_source": false
     },
     {
      "at": "2026-12-08T00:00:00+00:00",
      "id": "d36067bc-4b8c-4393-a126-ffafc7550dc1",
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
    "id": "a08ab3f7-59a7-4528-b644-e9583da3cb45",
    "name": "Demo simulator",
    "points": 14,
    "sample": true,
    "status": "Connected",
    "address": null,
    "enabled": true,
    "gateway": null,
    "last_ok": "2026-12-08T00:06:06.349659+00:00",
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
   }
  ],
  "meter": "AHU-1 (demo) run status",
  "sample": true,
  "allowed": true
 },
 "energy_budget_overview": {
  "sites": [
   {
    "id": "11ab3bc5-0ebb-4f4b-b3e9-819f769cf6da",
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
    "id": "06ce68ca-a110-4700-a45f-41b18421554d",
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
    "id": "ed64bc7a-dbfa-487e-944c-ccefce8768bb",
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
    "id": "48e24690-1210-4904-9cab-84d36719d2c9",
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
    "id": "fe448b5e-fa43-4d23-b41f-c6c9eb06b8f4",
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
    "id": "d83e589a-8d44-4204-8e72-d7a3c394e8e8",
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
   }
  ],
  "meter": "E-FHS",
  "sample": true,
  "allowed": true
 }
};
