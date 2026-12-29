// Recorded by scripts/energy-fixtures.mjs from the demo district. Do not edit by hand.
export const ENERGY = {
 "energy_command_center": {
  "use": [
   {
    "unit": "kWh",
    "last_30": 805934,
    "prior_30": 136066,
    "commodity": "electricity",
    "change_pct": null
   },
   {
    "unit": "gal",
    "last_30": 135515,
    "prior_30": 16573,
    "commodity": "water",
    "change_pct": null
   }
  ],
  "sites": [
   {
    "id": "262c4d06-12aa-4ce6-9bf9-1c3f48483bb6",
    "eui": 41.1,
    "name": "Main building",
    "open": 3,
    "label": "Founders High (demo)",
    "worst": 67,
    "kwh_30": 307088,
    "at_risk": 4893,
    "cost_12m": 350881,
    "floor_area": 310000,
    "cost_per_sqft": 1.13
   },
   {
    "id": "1f221942-48cc-4374-82e2-84deb1e1f1b4",
    "eui": 41.2,
    "name": "Main building",
    "open": 3,
    "label": "Riverbend Elementary (demo)",
    "worst": 62,
    "kwh_30": 77344,
    "at_risk": 5805,
    "cost_12m": 95433,
    "floor_area": 78000,
    "cost_per_sqft": 1.22
   },
   {
    "id": "11b9e11e-c6cc-4749-9118-767b329d3085",
    "eui": 45.9,
    "name": "Main building",
    "open": 3,
    "label": "Oak Park Middle (demo)",
    "worst": 56,
    "kwh_30": 150262,
    "at_risk": 6360,
    "cost_12m": 152655,
    "floor_area": 136000,
    "cost_per_sqft": 1.12
   },
   {
    "id": "56c16113-d040-42f0-b46b-c8d51f9ee4d4",
    "eui": 41.1,
    "name": "Main building",
    "open": 2,
    "label": "Cypress Creek Elementary (demo)",
    "worst": 45,
    "kwh_30": 73287,
    "at_risk": 1073,
    "cost_12m": 83547,
    "floor_area": 74000,
    "cost_per_sqft": 1.13
   },
   {
    "id": "795515e8-868d-4c44-86a2-65b97a85d66b",
    "eui": 34.7,
    "name": "Main building",
    "open": 2,
    "label": "Pecan Grove Elementary (demo)",
    "worst": 27,
    "kwh_30": 67709,
    "at_risk": 925,
    "cost_12m": 81556,
    "floor_area": 81000,
    "cost_per_sqft": 1.01
   },
   {
    "id": "3417ca9e-9fd6-4686-8381-b7b1e55e9fa0",
    "eui": 38.1,
    "name": "Main building",
    "open": 1,
    "label": "Lakeview Middle (demo)",
    "worst": 4,
    "kwh_30": 130244,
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
    "id": "fdc287e7-5175-45ca-abbc-c10b321293d4",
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
    "meter_id": "c809d4f3-f9c9-4184-b96e-12b669713d4d",
    "priority": 67,
    "severity": "High",
    "equipment": null,
    "confidence": 0.9,
    "first_seen": "2026-12-08T16:12:49.725324+00:00",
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
    "id": "2e999403-b3df-4b8a-9be1-6585e3495aef",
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
    "meter_id": "431529b3-97c8-417f-ad4b-e0a9b916a6ef",
    "priority": 62,
    "severity": "High",
    "equipment": null,
    "confidence": 0.75,
    "first_seen": "2026-12-08T16:12:49.725324+00:00",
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
    "id": "68665c37-7f42-4001-a461-69ca4603f1ce",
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
    "meter_id": "403614d9-54dc-45ff-87b6-d5be99335806",
    "priority": 56,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.8,
    "first_seen": "2026-12-08T16:12:49.725324+00:00",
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
    "id": "f6d22c7b-5996-4efd-94a3-49c51727aa12",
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
    "meter_id": "431529b3-97c8-417f-ad4b-e0a9b916a6ef",
    "priority": 56,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.8,
    "first_seen": "2026-12-08T16:12:49.725324+00:00",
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
    "id": "77f5f26f-c4de-4f0b-8f34-bb660486cdf2",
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
    "first_seen": "2026-12-08T16:12:49.725324+00:00",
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
    "id": "9d53ab84-bfad-4a12-be6e-aa757296f6da",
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
    "meter_id": "ab0e7d22-105b-40c8-a05c-085559ee2613",
    "priority": 45,
    "severity": "High",
    "equipment": null,
    "confidence": 0.9,
    "first_seen": "2026-12-08T16:12:49.725324+00:00",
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
    "id": "1023c3b0-1ddf-4452-946b-c492968adbd2",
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
    "meter_id": "403614d9-54dc-45ff-87b6-d5be99335806",
    "priority": 40,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.7,
    "first_seen": "2026-12-08T16:12:49.725324+00:00",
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
    "id": "0d97380b-467a-4efe-89e7-be34e02f230a",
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
    "first_seen": "2026-12-08T16:12:49.725324+00:00",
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
    "id": "15a3641f-a16c-45bd-b4c2-b734100a1218",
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
    "meter_id": "97423d32-dafe-479d-9d96-d010c36df1c1",
    "priority": 27,
    "severity": "High",
    "equipment": null,
    "confidence": 0.9,
    "first_seen": "2026-12-08T16:12:49.725324+00:00",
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
    "id": "7ce961ea-27e0-42e3-a686-01d8fa5f0fe1",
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
    "first_seen": "2026-12-08T16:12:49.725324+00:00",
    "assigned_to": null,
    "description": "Between 22:00 and 4:00 over the last three nights this rooftop unit was running in 72 of 72 readings. It drew about 14.9 kW.",
    "equipment_id": "0d168817-136c-4147-8cd4-655e395b56d7",
    "likely_cause": "An override left in hand, a schedule that was never set, or a failed occupancy sensor.",
    "needs_approval": true,
    "est_monthly_cost": 297,
    "agent_can_resolve": false,
    "recommended_action": "Check the unit's schedule and overrides at the controller. Releasing an override is done there, by a person."
   },
   {
    "id": "f8598975-8270-46d7-97ef-cce1f51a0192",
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
    "first_seen": "2026-12-08T16:12:49.725324+00:00",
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
    "id": "6096e203-ad3c-461f-aeb3-6a0e5bec8378",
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
    "first_seen": "2026-12-08T16:12:49.725324+00:00",
    "assigned_to": null,
    "description": "In 96 of the last 96 readings both the heating and the cooling were more than 10% open.",
    "equipment_id": "38b50fa7-4e74-4133-b795-3ea4ee4e09fd",
    "likely_cause": "A leaking or stuck valve, sensors that disagree, or control loops fighting each other.",
    "needs_approval": true,
    "est_monthly_cost": null,
    "agent_can_resolve": false,
    "recommended_action": "Send a controls technician. This usually needs a valve or a tuning fix, not a schedule change."
   },
   {
    "id": "dfe5c2b6-beda-4af0-b8be-ce22b56f8907",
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
    "meter_id": "c809d4f3-f9c9-4184-b96e-12b669713d4d",
    "priority": 17,
    "severity": "Medium",
    "equipment": null,
    "confidence": 1,
    "first_seen": "2026-12-08T16:12:49.725324+00:00",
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
    "id": "46dfff34-d713-4000-bae0-d6a700233d76",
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
    "first_seen": "2026-12-08T16:12:49.725324+00:00",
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
    "id": "07103368-4b4c-4da3-8151-fee33dfb7e36",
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
    "first_seen": "2026-12-08T16:12:49.725324+00:00",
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
    "id": "4e6f53df-9660-4dc5-8d6e-aacd8df821a3",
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
    "first_seen": "2026-12-08T16:12:49.725324+00:00",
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
    "id": "89af46b9-a39f-4cc4-b982-6a44acf5e635",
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
    "first_seen": "2026-12-08T16:12:49.725324+00:00",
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
    "id": "508e15b9-81a9-4af8-ab65-fb1ad70855f1",
    "kind": "missing_data",
    "site": "Lakeview Middle (demo)",
    "meter": "E-LMS",
    "title": "No data from meter E-LMS for 20 hours",
    "sample": true,
    "status": "Open",
    "evidence": {
     "hours_silent": 20,
     "last_reading": "2026-12-07T14:00:00-06:00"
    },
    "meter_id": "83dbcb96-6367-4aa4-9dc7-c955e136f73f",
    "priority": 4,
    "severity": "Low",
    "equipment": null,
    "confidence": 0.95,
    "first_seen": "2026-12-08T16:12:49.725324+00:00",
    "assigned_to": null,
    "description": "The last reading from meter E-LMS (Main electric service) arrived Dec 7 at 02:00 PM. Everything after that is missing, and nothing has been filled in.",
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
   "at": "2026-11-23T20:00:00+00:00",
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
    "id": "11dc709c-4425-4150-a5b8-ac6cbea2605f",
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
    "id": "04458ad2-d022-418c-89f5-ca1e438e29fa",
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
    "id": "e3239517-bd34-40fc-9da0-fa003f8fab16",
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
    "id": "d62e00c4-ae0b-4178-90a7-ef145f3f604c",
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
    "id": "505f714c-210f-4ff6-b2a2-7bfb23f7221f",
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
    "id": "9599e153-1b54-4734-b781-5c1aa95a2073",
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
    "id": "63700943-3b51-4699-ba2e-045105854f01",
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
    "id": "3e14c9ba-b036-4803-aaa1-69f590bc8938",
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
    "id": "2a94ff91-d229-44e2-a515-4f0499557387",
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
    "id": "03336aad-97a9-44e5-9638-0c6e2214b2fd",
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
    "id": "d6aeb527-aaa6-4f1a-a7be-6de7d2c7bb8d",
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
    "id": "a26255bc-014a-4b0b-a8e8-5a5ed1e09dde",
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
    "id": "afe76af5-c18b-44fe-945d-283d82c86ae9",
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
    "id": "e83e0910-b43f-4086-a2b5-7e50b7526b66",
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
    "id": "10f37f99-6880-4e0c-8ecc-5e1448c849bc",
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
    "id": "70e660df-6ad8-43d9-924e-17707f069eca",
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
    "id": "c99fec6b-2036-4669-bcb6-f927e7b94e79",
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
    "id": "a3b8c5b0-f52d-44dc-90fe-f624f20c4951",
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
    "id": "3981f786-f1ec-4c0b-b75a-4e61694d46e3",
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
    "id": "b75bacdb-3887-4dc0-acd1-bdd9d7f64427",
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
    "id": "7178ec26-72bf-48c7-80c1-b863f6cc3b41",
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
    "id": "8c54ade3-a9db-4d41-96b5-b6ec960cc0e3",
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
    "id": "2ca4ad08-a69d-4202-85f1-328d69e18031",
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
    "id": "fa44423a-ee5e-4e6f-81ba-474f8b6dd413",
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
    "id": "0ccf0d5d-0093-4c43-b895-88472fd9eaa7",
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
    "id": "6c2cfa82-3bdc-44d4-9805-fb5b44f8132c",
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
    "id": "ef3513fd-365a-4385-9d28-539541dfd213",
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
    "id": "b6bed804-e0a6-4076-ac47-8cb650c9d8ba",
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
    "id": "7017ab1e-c89b-49d1-8b92-1f7382636811",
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
    "id": "68b62f45-5934-4596-baf1-98e1509e4a04",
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
    "id": "5d2a26a6-e59c-4c10-97e8-0d86eeb9a241",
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
    "id": "66e2dc85-bb1d-4d9a-91ee-f6e3963c2888",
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
    "id": "90739a15-c901-4a51-8539-c079f630e925",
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
    "id": "3d8c956d-e25e-403d-baf9-27f2012d3d2f",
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
    "id": "06c965cb-70e7-4ab2-a649-18315e5935c8",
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
    "id": "d8827db4-2288-4e09-9a95-16239f1ba21b",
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
    "id": "46252c53-c1fa-45bf-9307-10ba577eb750",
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
    "id": "8fb69c93-a983-4074-8ca5-31e186995669",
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
    "id": "c0fa1f02-fd69-49b9-9550-866996243c5f",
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
    "id": "f05bbe70-78f8-4f48-bf43-8a4ce858c39a",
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
    "id": "54caa7df-b7ea-4759-b0ae-4ab8b7651316",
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
    "id": "4451e734-b00c-4530-9c0b-2e8eb74ca6e6",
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
    "id": "4ae62370-3fe2-418a-91a0-711ca4d9b706",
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
    "id": "d2ae1ffe-d517-4e25-94ec-5c769c40c05d",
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
    "id": "c6a76b0f-9237-4617-a326-c7ef34fa7468",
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
    "id": "cdf52f05-f63e-46a7-a65a-1aa3dc2b900d",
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
    "id": "b3faebab-b352-437f-a199-dba28ddba77d",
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
    "id": "94cc5bfc-8a27-47d8-93ab-56ff9b4a441d",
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
    "id": "56c16113-d040-42f0-b46b-c8d51f9ee4d4",
    "name": "Main building",
    "campus": "Cypress Creek Elementary (demo)",
    "students": 540,
    "floor_area": 74000,
    "year_built": 1987,
    "location_key": "CCE"
   },
   {
    "id": "262c4d06-12aa-4ce6-9bf9-1c3f48483bb6",
    "name": "Main building",
    "campus": "Founders High (demo)",
    "students": 2400,
    "floor_area": 310000,
    "year_built": 2012,
    "location_key": "FHS"
   },
   {
    "id": "3417ca9e-9fd6-4686-8381-b7b1e55e9fa0",
    "name": "Main building",
    "campus": "Lakeview Middle (demo)",
    "students": 980,
    "floor_area": 142000,
    "year_built": 2006,
    "location_key": "LMS"
   },
   {
    "id": "11b9e11e-c6cc-4749-9118-767b329d3085",
    "name": "Main building",
    "campus": "Oak Park Middle (demo)",
    "students": 890,
    "floor_area": 136000,
    "year_built": 2001,
    "location_key": "OPM"
   },
   {
    "id": "795515e8-868d-4c44-86a2-65b97a85d66b",
    "name": "Main building",
    "campus": "Pecan Grove Elementary (demo)",
    "students": 650,
    "floor_area": 81000,
    "year_built": 2016,
    "location_key": "PGE"
   },
   {
    "id": "1f221942-48cc-4374-82e2-84deb1e1f1b4",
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
    "id": "2c914e9b-e9bc-46fe-bba3-6e7060cb1f82",
    "rate": 0.009,
    "meters": [
     {
      "id": "97423d32-dafe-479d-9d96-d010c36df1c1",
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
      "last_reading": "2026-12-08T15:00:00+00:00",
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
    "id": "91251bff-a29e-412b-ab62-58047db6a33e",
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
    "id": "2c003052-cf7c-483b-9120-261e092cc36e",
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
    "id": "92fcc8ba-3c06-483e-823a-bfa118033edc",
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
    "id": "78f6a042-17c6-4bfb-9913-3b27409d7d8a",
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
    "id": "fd2ec40e-e567-48b7-b4c5-ad9bcc84fdd5",
    "rate": 0.11,
    "meters": [
     {
      "id": "ab0e7d22-105b-40c8-a05c-085559ee2613",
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
      "last_reading": "2026-12-08T15:00:00+00:00",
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
    "id": "bf4d083b-d61f-44d4-901a-6eb36933824b",
    "rate": 0.11,
    "meters": [
     {
      "id": "c809d4f3-f9c9-4184-b96e-12b669713d4d",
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
      "last_reading": "2026-12-08T15:00:00+00:00",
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
    "id": "6251f53d-4bc7-42d1-a3ef-bc14204f5b25",
    "rate": 0.11,
    "meters": [
     {
      "id": "83dbcb96-6367-4aa4-9dc7-c955e136f73f",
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
    "id": "12135417-4241-47d7-a30d-7145dd18256e",
    "rate": 0.11,
    "meters": [
     {
      "id": "403614d9-54dc-45ff-87b6-d5be99335806",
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
      "last_reading": "2026-12-08T15:00:00+00:00",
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
    "id": "afab6261-feb7-4e7c-89b6-520c0cce48bb",
    "rate": 0.11,
    "meters": [
     {
      "id": "f146ec6f-3d6c-4a29-bfd0-ac011d937a81",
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
      "last_reading": "2026-12-08T15:00:00+00:00",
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
    "id": "396c64c0-2345-4bc7-9f31-abd5fd222551",
    "rate": 0.1137,
    "meters": [
     {
      "id": "431529b3-97c8-417f-ad4b-e0a9b916a6ef",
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
      "last_reading": "2026-12-08T15:00:00+00:00",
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
    "id": "e7005fea-02b5-44e2-a95f-dc485ea9dc9c",
    "name": "Demo City Water (demo)",
    "phone": null,
    "vendor_key": null,
    "commodities": [
     "water"
    ]
   },
   {
    "id": "a554aaf1-64ae-4a6c-b666-62833ce3e852",
    "name": "Lone Star Gas (demo)",
    "phone": null,
    "vendor_key": null,
    "commodities": [
     "natural_gas"
    ]
   },
   {
    "id": "f9c7b1cd-e4a6-4542-99ae-9b85db411e71",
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
    "id": "11dc709c-4425-4150-a5b8-ac6cbea2605f",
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
    "id": "04458ad2-d022-418c-89f5-ca1e438e29fa",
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
    "id": "e3239517-bd34-40fc-9da0-fa003f8fab16",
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
    "id": "d62e00c4-ae0b-4178-90a7-ef145f3f604c",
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
    "id": "505f714c-210f-4ff6-b2a2-7bfb23f7221f",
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
    "id": "9599e153-1b54-4734-b781-5c1aa95a2073",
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
    "id": "63700943-3b51-4699-ba2e-045105854f01",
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
    "id": "3e14c9ba-b036-4803-aaa1-69f590bc8938",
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
    "id": "2a94ff91-d229-44e2-a515-4f0499557387",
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
    "id": "03336aad-97a9-44e5-9638-0c6e2214b2fd",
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
    "id": "d6aeb527-aaa6-4f1a-a7be-6de7d2c7bb8d",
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
    "id": "a26255bc-014a-4b0b-a8e8-5a5ed1e09dde",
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
    "id": "afe76af5-c18b-44fe-945d-283d82c86ae9",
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
    "id": "e83e0910-b43f-4086-a2b5-7e50b7526b66",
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
    "id": "10f37f99-6880-4e0c-8ecc-5e1448c849bc",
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
    "id": "70e660df-6ad8-43d9-924e-17707f069eca",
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
    "id": "c99fec6b-2036-4669-bcb6-f927e7b94e79",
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
    "id": "a3b8c5b0-f52d-44dc-90fe-f624f20c4951",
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
    "id": "3981f786-f1ec-4c0b-b75a-4e61694d46e3",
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
    "id": "b75bacdb-3887-4dc0-acd1-bdd9d7f64427",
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
    "id": "7178ec26-72bf-48c7-80c1-b863f6cc3b41",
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
    "id": "8c54ade3-a9db-4d41-96b5-b6ec960cc0e3",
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
    "id": "2ca4ad08-a69d-4202-85f1-328d69e18031",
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
    "id": "fa44423a-ee5e-4e6f-81ba-474f8b6dd413",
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
    "id": "0ccf0d5d-0093-4c43-b895-88472fd9eaa7",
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
    "id": "6c2cfa82-3bdc-44d4-9805-fb5b44f8132c",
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
    "id": "ef3513fd-365a-4385-9d28-539541dfd213",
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
    "id": "b6bed804-e0a6-4076-ac47-8cb650c9d8ba",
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
    "id": "7017ab1e-c89b-49d1-8b92-1f7382636811",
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
    "id": "68b62f45-5934-4596-baf1-98e1509e4a04",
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
    "id": "5d2a26a6-e59c-4c10-97e8-0d86eeb9a241",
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
    "id": "66e2dc85-bb1d-4d9a-91ee-f6e3963c2888",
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
    "id": "90739a15-c901-4a51-8539-c079f630e925",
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
    "id": "3d8c956d-e25e-403d-baf9-27f2012d3d2f",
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
    "id": "06c965cb-70e7-4ab2-a649-18315e5935c8",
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
    "id": "d8827db4-2288-4e09-9a95-16239f1ba21b",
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
    "id": "46252c53-c1fa-45bf-9307-10ba577eb750",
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
    "id": "8fb69c93-a983-4074-8ca5-31e186995669",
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
    "id": "c0fa1f02-fd69-49b9-9550-866996243c5f",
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
    "id": "f05bbe70-78f8-4f48-bf43-8a4ce858c39a",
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
    "id": "54caa7df-b7ea-4759-b0ae-4ab8b7651316",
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
    "id": "4451e734-b00c-4530-9c0b-2e8eb74ca6e6",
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
    "id": "4ae62370-3fe2-418a-91a0-711ca4d9b706",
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
    "id": "d2ae1ffe-d517-4e25-94ec-5c769c40c05d",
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
    "id": "c6a76b0f-9237-4617-a326-c7ef34fa7468",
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
    "id": "cdf52f05-f63e-46a7-a65a-1aa3dc2b900d",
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
    "id": "b3faebab-b352-437f-a199-dba28ddba77d",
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
    "id": "94cc5bfc-8a27-47d8-93ab-56ff9b4a441d",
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
    "id": "df528047-5ec0-4d83-b098-ea21649dd470",
    "source": "upload",
    "document": "Texas Gridline bill, Oak Park Middle (demo).pdf",
    "proposed": {},
    "file_name": "Texas Gridline bill, Oak Park Middle (demo).pdf",
    "proposed_by": null,
    "received_at": "2026-12-07T16:12:49.725324+00:00",
    "received_by": "Jordan Vale",
    "storage_path": "00000000-0000-0000-0000-000000000001/aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.pdf"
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
    "account_number": "TGE-101",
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
    "account_number": "TGE-104",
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
    "id": "56c16113-d040-42f0-b46b-c8d51f9ee4d4",
    "name": "Main building",
    "label": "Cypress Creek Elementary (demo)",
    "location_key": "CCE"
   },
   {
    "id": "262c4d06-12aa-4ce6-9bf9-1c3f48483bb6",
    "name": "Main building",
    "label": "Founders High (demo)",
    "location_key": "FHS"
   },
   {
    "id": "3417ca9e-9fd6-4686-8381-b7b1e55e9fa0",
    "name": "Main building",
    "label": "Lakeview Middle (demo)",
    "location_key": "LMS"
   },
   {
    "id": "11b9e11e-c6cc-4749-9118-767b329d3085",
    "name": "Main building",
    "label": "Oak Park Middle (demo)",
    "location_key": "OPM"
   },
   {
    "id": "795515e8-868d-4c44-86a2-65b97a85d66b",
    "name": "Main building",
    "label": "Pecan Grove Elementary (demo)",
    "location_key": "PGE"
   },
   {
    "id": "1f221942-48cc-4374-82e2-84deb1e1f1b4",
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
    "at": "2026-12-08T16:12:49.725324+00:00",
    "id": "cdf1732a-dc92-4d0d-96fb-72564af0693b",
    "name": "Lakeview AHU-2 fan status (demo)",
    "unit": "on/off",
    "value": 1,
    "sample": true,
    "address": "sim/lms/ahu2/run",
    "connection": "Demo simulator"
   },
   {
    "at": "2026-12-08T16:12:49.725324+00:00",
    "id": "23e60e7d-7407-4e2e-8257-a0260cbcfaa9",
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
    "id": "38b50fa7-4e74-4133-b795-3ea4ee4e09fd",
    "name": "AHU-1 (demo)",
    "open": 1,
    "site": "Cypress Creek Elementary (demo)",
    "type": "Air handling unit",
    "asset": null,
    "under": null,
    "points": [
     {
      "at": "2026-12-08T16:00:00+00:00",
      "id": "cf2fb14d-4fba-4dcf-8f89-330af9eabfe3",
      "name": "AHU-1 (demo) run status",
      "role": "Running (on or off)",
      "unit": "on/off",
      "value": 1,
      "writable_at_source": false
     },
     {
      "at": "2026-12-08T16:00:00+00:00",
      "id": "027944c7-2ef3-4beb-bcdd-5d5ca3fea9a3",
      "name": "AHU-1 (demo) supply air temp",
      "role": "Supply air temperature",
      "unit": "degF",
      "value": 59,
      "writable_at_source": false
     },
     {
      "at": "2026-12-08T16:00:00+00:00",
      "id": "81963130-5728-4b3c-a204-4a43983cac27",
      "name": "AHU-1 (demo) heating valve",
      "role": "Heating valve or stage (%)",
      "unit": "%",
      "value": 35,
      "writable_at_source": false
     },
     {
      "at": "2026-12-08T16:00:00+00:00",
      "id": "f0d9a06c-b7b9-4281-baad-19ebd420b85b",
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
    "id": "0d168817-136c-4147-8cd4-655e395b56d7",
    "name": "RTU-1 (demo)",
    "open": 1,
    "site": "Founders High (demo)",
    "type": "Rooftop unit",
    "asset": null,
    "under": null,
    "points": [
     {
      "at": "2026-12-08T16:00:00+00:00",
      "id": "2efe7543-27ac-4c34-90bc-0c14b1e0a891",
      "name": "RTU-1 (demo) run status",
      "role": "Running (on or off)",
      "unit": "on/off",
      "value": 1,
      "writable_at_source": false
     },
     {
      "at": "2026-12-08T16:00:00+00:00",
      "id": "eef15a08-04de-4709-b846-cd0a19da017b",
      "name": "RTU-1 (demo) zone temp",
      "role": "Room temperature",
      "unit": "degF",
      "value": 72.7,
      "writable_at_source": false
     },
     {
      "at": "2026-12-08T16:00:00+00:00",
      "id": "1b2b2c14-dd11-4f4d-b358-c865d34fad5b",
      "name": "RTU-1 (demo) zone setpoint",
      "role": "Room temperature setpoint",
      "unit": "degF",
      "value": 72,
      "writable_at_source": false
     },
     {
      "at": "2026-12-08T16:00:00+00:00",
      "id": "a696f16f-d343-4f8d-ad72-cefededcbd81",
      "name": "RTU-1 (demo) power kw",
      "role": "Power (kW)",
      "unit": "kW",
      "value": 15,
      "writable_at_source": false
     }
    ],
    "sample": true,
    "serves": "Gym"
   },
   {
    "id": "825a5798-a033-4402-8d07-474234b8f588",
    "name": "RTU-3 (demo)",
    "open": 0,
    "site": "Riverbend Elementary (demo)",
    "type": "Rooftop unit",
    "asset": null,
    "under": null,
    "points": [
     {
      "at": "2026-12-08T16:00:00+00:00",
      "id": "2321e617-fb5c-42da-8a16-4da7d2df62bb",
      "name": "RTU-3 (demo) run status",
      "role": "Running (on or off)",
      "unit": "on/off",
      "value": 1,
      "writable_at_source": false
     },
     {
      "at": "2026-12-08T16:00:00+00:00",
      "id": "986fdaf0-6f92-4de0-9a77-8800fecd48f8",
      "name": "RTU-3 (demo) zone temp",
      "role": "Room temperature",
      "unit": "degF",
      "value": 72.6,
      "writable_at_source": false
     },
     {
      "at": "2026-12-08T16:00:00+00:00",
      "id": "8da54d4a-92e1-4b97-b583-48a0c792fbb3",
      "name": "RTU-3 (demo) zone setpoint",
      "role": "Room temperature setpoint",
      "unit": "degF",
      "value": 72,
      "writable_at_source": false
     },
     {
      "at": "2026-12-08T16:00:00+00:00",
      "id": "f6392712-c166-4e2a-89b5-7cfce7190846",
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
  "demo": true,
  "read_only": true,
  "can_manage": true,
  "connections": [
   {
    "id": "db573d35-65ed-4592-b361-dc7209821d1f",
    "name": "Demo simulator",
    "points": 14,
    "sample": true,
    "status": "Connected",
    "address": null,
    "enabled": true,
    "gateway": null,
    "last_ok": "2026-12-08T16:12:49.725324+00:00",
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
   },
   {
    "t": "2026-12-08T13:00:00+00:00",
    "v": 1
   },
   {
    "t": "2026-12-08T14:00:00+00:00",
    "v": 1
   },
   {
    "t": "2026-12-08T15:00:00+00:00",
    "v": 1
   },
   {
    "t": "2026-12-08T16:00:00+00:00",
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
    "id": "1f221942-48cc-4374-82e2-84deb1e1f1b4",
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
    "id": "11b9e11e-c6cc-4749-9118-767b329d3085",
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
    "id": "56c16113-d040-42f0-b46b-c8d51f9ee4d4",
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
    "id": "262c4d06-12aa-4ce6-9bf9-1c3f48483bb6",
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
    "id": "3417ca9e-9fd6-4686-8381-b7b1e55e9fa0",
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
    "id": "795515e8-868d-4c44-86a2-65b97a85d66b",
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
   },
   {
    "t": "2026-12-08T12:00:00+00:00",
    "v": 457.4
   },
   {
    "t": "2026-12-08T13:00:00+00:00",
    "v": 848.4
   },
   {
    "t": "2026-12-08T14:00:00+00:00",
    "v": 865.2
   },
   {
    "t": "2026-12-08T15:00:00+00:00",
    "v": 890.4
   }
  ],
  "meter": "E-FHS",
  "sample": true,
  "allowed": true
 }
};
