// Recorded by scripts/energy-fixtures.mjs from the demo district. Do not edit by hand.
export const ENERGY = {
 "energy_command_center": {
  "use": [
   {
    "unit": "kWh",
    "last_30": 812497,
    "prior_30": 130102,
    "commodity": "electricity",
    "change_pct": null
   },
   {
    "unit": "gal",
    "last_30": 136784,
    "prior_30": 14953,
    "commodity": "water",
    "change_pct": null
   }
  ],
  "sites": [
   {
    "id": "e9dfebb3-551c-4edb-b0e0-9caa1aaa6d8b",
    "eui": 41.5,
    "name": "Main building",
    "open": 3,
    "label": "Founders High (demo)",
    "worst": 67,
    "kwh_30": 309706,
    "at_risk": 4914,
    "cost_12m": 350149,
    "floor_area": 310000,
    "cost_per_sqft": 1.13
   },
   {
    "id": "21dd61b2-8e5f-4de0-8fa7-98d56e36dabc",
    "eui": 41.6,
    "name": "Main building",
    "open": 3,
    "label": "Riverbend Elementary (demo)",
    "worst": 62,
    "kwh_30": 78105,
    "at_risk": 5567,
    "cost_12m": 95168,
    "floor_area": 78000,
    "cost_per_sqft": 1.22
   },
   {
    "id": "b9246331-9152-4db3-81b7-36f3f987085b",
    "eui": 45.9,
    "name": "Main building",
    "open": 3,
    "label": "Oak Park Middle (demo)",
    "worst": 56,
    "kwh_30": 150307,
    "at_risk": 6370,
    "cost_12m": 152617,
    "floor_area": 136000,
    "cost_per_sqft": 1.12
   },
   {
    "id": "ca7e4735-dd2a-4b57-9ebc-4f10b1a19d0c",
    "eui": 41.4,
    "name": "Main building",
    "open": 2,
    "label": "Cypress Creek Elementary (demo)",
    "worst": 45,
    "kwh_30": 73777,
    "at_risk": 1038,
    "cost_12m": 83368,
    "floor_area": 74000,
    "cost_per_sqft": 1.13
   },
   {
    "id": "f9350937-7747-4095-a8d3-39576d9a8fd8",
    "eui": 35,
    "name": "Main building",
    "open": 2,
    "label": "Pecan Grove Elementary (demo)",
    "worst": 27,
    "kwh_30": 68338,
    "at_risk": 920,
    "cost_12m": 81382,
    "floor_area": 81000,
    "cost_per_sqft": 1
   },
   {
    "id": "abb2d609-1966-48d7-a0f8-fe5b1e29d5a7",
    "eui": 38.7,
    "name": "Main building",
    "open": 1,
    "label": "Lakeview Middle (demo)",
    "worst": 4,
    "kwh_30": 132263,
    "at_risk": 0,
    "cost_12m": 158254,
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
   "flagged": 3,
   "received": 7,
   "estimated": 0
  },
  "can_work": true,
  "cost_12m": 945447.22,
  "closed_30": {
   "resolved": 0,
   "dismissed": 0
  },
  "exceptions": [
   {
    "id": "10d98b59-71c7-4173-a498-e700a77b8c39",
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
    "meter_id": "08298ee0-af65-4f27-8055-33a9feabf20a",
    "priority": 67,
    "severity": "High",
    "equipment": null,
    "confidence": 0.9,
    "first_seen": "2026-12-05T15:56:34.22466+00:00",
    "assigned_to": null,
    "description": "Between midnight and 4 a.m. this meter averaged 2179.3 kWh a night over the last week. Its normal over the four weeks before was 837.9.",
    "equipment_id": null,
    "likely_cause": "Equipment left running overnight: a schedule override, a failed controller, or lighting left on.",
    "needs_approval": true,
    "est_monthly_cost": 4427,
    "agent_can_resolve": false,
    "recommended_action": "Check the building's overnight schedule and any overrides set in the last two weeks."
   },
   {
    "id": "5eaa9f45-7c39-41b7-b682-09f08492fa0e",
    "kind": "bill_rate",
    "site": "Riverbend Elementary (demo)",
    "meter": "E-RBE",
    "title": "Cost per unit up 42%: account TGE-106, Nov 1 to Nov 30",
    "sample": true,
    "status": "Open",
    "evidence": {
     "cost_is": "an estimate: the change in cost per unit times this bill's use, scaled to 30 days",
     "per_unit": 0.1562,
     "bills_compared": 14,
     "usual_per_unit": 0.11
    },
    "meter_id": "f30ba2f7-df7f-497e-b22e-34832d4b16da",
    "priority": 62,
    "severity": "High",
    "equipment": null,
    "confidence": 0.75,
    "first_seen": "2026-12-05T15:56:34.22466+00:00",
    "assigned_to": null,
    "description": "This bill works out to $0.1562 a unit. Over the 14 bills before it the account averaged $0.1100.",
    "equipment_id": null,
    "likely_cause": "A rate or tariff change, a new rider or fee, a demand charge, or a contract that ended.",
    "needs_approval": true,
    "est_monthly_cost": 3556,
    "agent_can_resolve": false,
    "recommended_action": "Compare the rate lines with the last bill. Check the account's rate name and any contract end date."
   },
   {
    "id": "05d80bb9-ee21-4380-89d7-132079eea4c7",
    "kind": "bill_jump",
    "site": "Oak Park Middle (demo)",
    "meter": "E-OPM",
    "title": "Bill for account TGE-104 is 30% above its usual cost",
    "sample": true,
    "status": "Open",
    "evidence": {
     "amount": 16563.36,
     "per_day": 552.11,
     "usual_per_day": 425.32,
     "bills_compared": 14,
     "estimated_read": false
    },
    "meter_id": "8ffeaa5b-1fd3-41d5-ad2e-b2cd1a1e20e3",
    "priority": 56,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.8,
    "first_seen": "2026-12-05T15:56:34.22466+00:00",
    "assigned_to": null,
    "description": "The bill for Nov 1 to Nov 30 is $16,563.36, or $552.11 a day. Over the 14 bills before it this account averaged $425.32 a day.",
    "equipment_id": null,
    "likely_cause": "More use, a higher rate, a demand charge, or a billing error. The bill audit (next phase) will say which.",
    "needs_approval": true,
    "est_monthly_cost": 3804,
    "agent_can_resolve": false,
    "recommended_action": "Review the bill before it is paid."
   },
   {
    "id": "9d76e38b-fe8b-4f45-bea5-4576a24bf3dc",
    "kind": "bill_jump",
    "site": "Riverbend Elementary (demo)",
    "meter": "E-RBE",
    "title": "Bill for account TGE-106 is 54% above its usual cost",
    "sample": true,
    "status": "Open",
    "evidence": {
     "amount": 12024.12,
     "per_day": 400.8,
     "usual_per_day": 259.92,
     "bills_compared": 14,
     "estimated_read": false
    },
    "meter_id": "f30ba2f7-df7f-497e-b22e-34832d4b16da",
    "priority": 56,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.8,
    "first_seen": "2026-12-05T15:56:34.22466+00:00",
    "assigned_to": null,
    "description": "The bill for Nov 1 to Nov 30 is $12,024.12, or $400.80 a day. Over the 14 bills before it this account averaged $259.92 a day.",
    "equipment_id": null,
    "likely_cause": "More use, a higher rate, a demand charge, or a billing error. The bill audit (next phase) will say which.",
    "needs_approval": true,
    "est_monthly_cost": 4227,
    "agent_can_resolve": false,
    "recommended_action": "Review the bill before it is paid."
   },
   {
    "id": "13dfa0be-c658-4577-ab97-bb229061be02",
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
     "actual_cost": 30120,
     "fiscal_year_starts": "2026-09-01"
    },
    "meter_id": null,
    "priority": 52,
    "severity": "High",
    "equipment": null,
    "confidence": 0.9,
    "first_seen": "2026-12-05T15:56:34.22466+00:00",
    "assigned_to": null,
    "description": "Over the 3 months of this fiscal year that are fully billed, the utilities that have a budget cost $30,120 against a budget of $26,100.",
    "equipment_id": null,
    "likely_cause": "More use, a higher rate, or a budget set below last year's cost. The open items for this building say which.",
    "needs_approval": true,
    "est_monthly_cost": 1340,
    "agent_can_resolve": false,
    "recommended_action": "Work the open items for this building first; then decide whether the budget needs a transfer."
   },
   {
    "id": "be0d06cd-8df8-4b7a-8c7d-f4b9982330e1",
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
    "meter_id": "ea8fc565-ded7-4eda-a4f2-54492a4fadf6",
    "priority": 45,
    "severity": "High",
    "equipment": null,
    "confidence": 0.9,
    "first_seen": "2026-12-05T15:56:34.22466+00:00",
    "assigned_to": null,
    "description": "Between midnight and 4 a.m. this meter averaged 513.5 kWh a night over the last week. Its normal over the four weeks before was 199.0.",
    "equipment_id": null,
    "likely_cause": "Equipment left running overnight: a schedule override, a failed controller, or lighting left on.",
    "needs_approval": true,
    "est_monthly_cost": 1038,
    "agent_can_resolve": false,
    "recommended_action": "Check the building's overnight schedule and any overrides set in the last two weeks."
   },
   {
    "id": "8342993f-73fe-459b-bf59-32d6d3122cfc",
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
     "actual_cost": 46174,
     "fiscal_year_starts": "2026-09-01"
    },
    "meter_id": null,
    "priority": 40,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.9,
    "first_seen": "2026-12-05T15:56:34.22466+00:00",
    "assigned_to": null,
    "description": "Over the 3 months of this fiscal year that are fully billed, the utilities that have a budget cost $46,174 against a budget of $42,600.",
    "equipment_id": null,
    "likely_cause": "More use, a higher rate, or a budget set below last year's cost. The open items for this building say which.",
    "needs_approval": true,
    "est_monthly_cost": 1191,
    "agent_can_resolve": false,
    "recommended_action": "Work the open items for this building first; then decide whether the budget needs a transfer."
   },
   {
    "id": "df96d7eb-9615-49b9-89c2-d136f41b52cf",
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
    "meter_id": "8ffeaa5b-1fd3-41d5-ad2e-b2cd1a1e20e3",
    "priority": 39,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.7,
    "first_seen": "2026-12-05T15:56:34.22466+00:00",
    "assigned_to": null,
    "description": "On 6 weekend days in the last three weeks this meter averaged 4866 kWh a day, against 5082 on weekdays.",
    "equipment_id": null,
    "likely_cause": "The building runs its occupied schedule on weekends, or an event schedule was never cleared.",
    "needs_approval": true,
    "est_monthly_cost": 1375,
    "agent_can_resolve": false,
    "recommended_action": "Compare the building's weekend schedule with what was actually booked there."
   },
   {
    "id": "c37fd5c7-1dc6-4e97-85ae-1e4d4ed2867a",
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
    "meter_id": "793382eb-0f64-4421-89b9-3c41caaa7fff",
    "priority": 27,
    "severity": "High",
    "equipment": null,
    "confidence": 0.9,
    "first_seen": "2026-12-05T15:56:34.22466+00:00",
    "assigned_to": null,
    "description": "Between midnight and 4 a.m. this meter averaged 1078.4 gal a night over the last week. Its normal over the four weeks before was 48.0.",
    "equipment_id": null,
    "likely_cause": "A leak, a stuck valve, or irrigation running at night.",
    "needs_approval": true,
    "est_monthly_cost": 278,
    "agent_can_resolve": false,
    "recommended_action": "Send maintenance to check for running water after hours."
   },
   {
    "id": "3222fd33-235c-4f71-b39c-b448c2e7c6c3",
    "kind": "equip_after_hours",
    "site": "Founders High (demo)",
    "meter": null,
    "title": "RTU-1 (demo) at Founders High (demo) is running overnight",
    "sample": true,
    "status": "Open",
    "evidence": {
     "avg_kw": 15.1,
     "cost_is": "an estimate: average power overnight times the empty hours times 30 nights times the district's billed electricity rate",
     "night_readings": 72,
     "running_readings": 72
    },
    "meter_id": null,
    "priority": 26,
    "severity": "High",
    "equipment": "RTU-1 (demo)",
    "confidence": 0.85,
    "first_seen": "2026-12-05T15:56:34.22466+00:00",
    "assigned_to": null,
    "description": "Between 22:00 and 4:00 over the last three nights this rooftop unit was running in 72 of 72 readings. It drew about 15.1 kW.",
    "equipment_id": "c0de1a27-7224-4c73-a334-4270df22f62b",
    "likely_cause": "An override left in hand, a schedule that was never set, or a failed occupancy sensor.",
    "needs_approval": true,
    "est_monthly_cost": 300,
    "agent_can_resolve": false,
    "recommended_action": "Check the unit's schedule and overrides at the controller. Releasing an override is done there, by a person."
   },
   {
    "id": "ae446827-cc6d-4b87-a00d-ad2d8a4adefc",
    "kind": "drift",
    "site": "Pecan Grove Elementary (demo)",
    "meter": null,
    "title": "Electricity use at Pecan Grove Elementary (demo) has crept up 9% on last year",
    "sample": true,
    "status": "Open",
    "evidence": {
     "cost_is": "an estimate: the share of the last three bills above last year's level, a month",
     "weather_adjusted": true,
     "last_three_bills_use": 208520,
     "same_bills_last_year": 177546
    },
    "meter_id": null,
    "priority": 25,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.8,
    "first_seen": "2026-12-05T15:56:34.22466+00:00",
    "assigned_to": null,
    "description": "Each of the last three bills is above the same bill a year earlier. Together they are 9% higher, compared per degree day so weather is taken out.",
    "equipment_id": null,
    "likely_cause": "A slow change nobody chose: schedules lengthened, setpoints moved, equipment wearing, or space added.",
    "needs_approval": true,
    "est_monthly_cost": 642,
    "agent_can_resolve": false,
    "recommended_action": "Compare this building's schedules and setpoints with a year ago. Check for added space or equipment."
   },
   {
    "id": "0a9e4a23-2431-40ee-8ab5-aae1d6904ac8",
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
    "first_seen": "2026-12-05T15:56:34.22466+00:00",
    "assigned_to": null,
    "description": "In 93 of the last 93 readings both the heating and the cooling were more than 10% open.",
    "equipment_id": "981e2a51-fb08-4dbd-9ce6-384cc1eeefcb",
    "likely_cause": "A leaking or stuck valve, sensors that disagree, or control loops fighting each other.",
    "needs_approval": true,
    "est_monthly_cost": null,
    "agent_can_resolve": false,
    "recommended_action": "Send a controls technician. This usually needs a valve or a tuning fix, not a schedule change."
   },
   {
    "id": "b5ee5210-36c2-4015-8712-83dffad7c406",
    "kind": "bill_late_fee",
    "site": "Founders High (demo)",
    "meter": "E-FHS",
    "title": "Late fee of $187.40: account TGE-102, Nov 1 to Nov 30",
    "sample": true,
    "status": "Open",
    "evidence": {
     "actual": true,
     "cost_is": "the fee as billed, not an estimate",
     "late_fee": 187.4
    },
    "meter_id": "08298ee0-af65-4f27-8055-33a9feabf20a",
    "priority": 17,
    "severity": "Medium",
    "equipment": null,
    "confidence": 1,
    "first_seen": "2026-12-05T15:56:34.22466+00:00",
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
    "id": "7b727ff7-73d5-4a54-9329-352ada4df93d",
    "kind": "missing_bill",
    "site": null,
    "meter": null,
    "title": "No bill yet from Lone Star Gas (demo) for account LSG-403",
    "sample": true,
    "status": "Open",
    "evidence": {
     "days_late": 16,
     "grace_days": 10,
     "last_bill_ends": "2026-10-10",
     "usual_cycle_days": 30
    },
    "meter_id": null,
    "priority": 11,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.85,
    "first_seen": "2026-12-05T15:56:34.22466+00:00",
    "assigned_to": null,
    "description": "The last bill on file ends Oct 10. This account is billed about every 30 days, so the next one was expected by Nov 19. It is 16 days past that.",
    "equipment_id": null,
    "likely_cause": "The bill went to another address or inbox, was not sent, or arrived and was not entered.",
    "needs_approval": true,
    "est_monthly_cost": null,
    "agent_can_resolve": false,
    "recommended_action": "Check the provider's portal or call the provider. A bill paid late can carry a fee."
   },
   {
    "id": "d7a30da9-61f3-4aa3-8d01-45a2fcb93439",
    "kind": "missing_bill",
    "site": null,
    "meter": null,
    "title": "No bill yet from Lone Star Gas (demo) for account LSG-402",
    "sample": true,
    "status": "Open",
    "evidence": {
     "days_late": 12,
     "grace_days": 10,
     "last_bill_ends": "2026-10-14",
     "usual_cycle_days": 30
    },
    "meter_id": null,
    "priority": 11,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.85,
    "first_seen": "2026-12-05T15:56:34.22466+00:00",
    "assigned_to": null,
    "description": "The last bill on file ends Oct 14. This account is billed about every 30 days, so the next one was expected by Nov 23. It is 12 days past that.",
    "equipment_id": null,
    "likely_cause": "The bill went to another address or inbox, was not sent, or arrived and was not entered.",
    "needs_approval": true,
    "est_monthly_cost": null,
    "agent_can_resolve": false,
    "recommended_action": "Check the provider's portal or call the provider. A bill paid late can carry a fee."
   },
   {
    "id": "e6a5667b-95c4-49f8-93cd-afc5dd799e29",
    "kind": "missing_bill",
    "site": null,
    "meter": null,
    "title": "No bill yet from Lone Star Gas (demo) for account LSG-404",
    "sample": true,
    "status": "Open",
    "evidence": {
     "days_late": 20,
     "grace_days": 10,
     "last_bill_ends": "2026-10-06",
     "usual_cycle_days": 30
    },
    "meter_id": null,
    "priority": 11,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.85,
    "first_seen": "2026-12-05T15:56:34.22466+00:00",
    "assigned_to": null,
    "description": "The last bill on file ends Oct 6. This account is billed about every 30 days, so the next one was expected by Nov 15. It is 20 days past that.",
    "equipment_id": null,
    "likely_cause": "The bill went to another address or inbox, was not sent, or arrived and was not entered.",
    "needs_approval": true,
    "est_monthly_cost": null,
    "agent_can_resolve": false,
    "recommended_action": "Check the provider's portal or call the provider. A bill paid late can carry a fee."
   },
   {
    "id": "de386c7b-a169-42a4-9c22-155c0b96e701",
    "kind": "missing_bill",
    "site": null,
    "meter": null,
    "title": "No bill yet from Lone Star Gas (demo) for account LSG-401",
    "sample": true,
    "status": "Open",
    "evidence": {
     "days_late": 8,
     "grace_days": 10,
     "last_bill_ends": "2026-10-18",
     "usual_cycle_days": 30
    },
    "meter_id": null,
    "priority": 11,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.85,
    "first_seen": "2026-12-05T15:56:34.22466+00:00",
    "assigned_to": null,
    "description": "The last bill on file ends Oct 18. This account is billed about every 30 days, so the next one was expected by Nov 27. It is 8 days past that.",
    "equipment_id": null,
    "likely_cause": "The bill went to another address or inbox, was not sent, or arrived and was not entered.",
    "needs_approval": true,
    "est_monthly_cost": null,
    "agent_can_resolve": false,
    "recommended_action": "Check the provider's portal or call the provider. A bill paid late can carry a fee."
   },
   {
    "id": "ed6a662a-bb44-4697-baf3-5d4347875def",
    "kind": "missing_data",
    "site": "Lakeview Middle (demo)",
    "meter": "E-LMS",
    "title": "No data from meter E-LMS for 21 hours",
    "sample": true,
    "status": "Open",
    "evidence": {
     "hours_silent": 21,
     "last_reading": "2026-12-04T13:00:00-06:00"
    },
    "meter_id": "12bdc2f2-3edf-4707-a358-8fd7a3bd12b3",
    "priority": 4,
    "severity": "Low",
    "equipment": null,
    "confidence": 0.95,
    "first_seen": "2026-12-05T15:56:34.22466+00:00",
    "assigned_to": null,
    "description": "The last reading from meter E-LMS (Main electric service) arrived Dec 4 at 01:00 PM. Everything after that is missing, and nothing has been filled in.",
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
   "at": "2026-11-12T16:00:00+00:00",
   "value": 1024
  },
  "cost_prior_12m": 501542.47,
  "cost_by_commodity": [
   {
    "cost": 914566,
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
  "est_monthly_at_risk": 18809
 },
 "energy_accounts_overview": {
  "bills": [
   {
    "id": "ad315514-164d-4b66-b1cc-f6b1349385d9",
    "usage": 70750,
    "amount": 7782.5,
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
    "invoice_number": "TGE-CCE-18"
   },
   {
    "id": "ac94513b-e0ce-40da-a12e-57ed377a5e78",
    "usage": 297185,
    "amount": 32690.35,
    "demand": 966,
    "due_on": "2026-12-21",
    "source": "simulated",
    "status": "Flagged",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-11-30",
    "period_start": "2026-11-01",
    "account_number": "TGE-102",
    "estimated_read": false,
    "invoice_number": "TGE-FHS-18"
   },
   {
    "id": "a3826cd2-3ac9-46ef-85f5-3c18b1c32fd1",
    "usage": 133103,
    "amount": 14641.33,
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
    "invoice_number": "TGE-LMS-18"
   },
   {
    "id": "9bede82e-eb2d-4ecc-9cea-0b21d386174d",
    "usage": 150576,
    "amount": 16563.36,
    "demand": 414,
    "due_on": "2026-12-21",
    "source": "simulated",
    "status": "Flagged",
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "period_end": "2026-11-30",
    "period_start": "2026-11-01",
    "account_number": "TGE-104",
    "estimated_read": false,
    "invoice_number": "TGE-OPM-18"
   },
   {
    "id": "a17b0589-70e3-4a8c-961d-7f7999705a09",
    "usage": 67286,
    "amount": 7401.46,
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
    "invoice_number": "TGE-PGE-18"
   },
   {
    "id": "d9ca5994-e83a-4478-882b-09851e17bc07",
    "usage": 76979,
    "amount": 12024.12,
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
    "invoice_number": "TGE-RBE-18"
   },
   {
    "id": "2f12e959-ea1d-4c6d-997c-1c3b3d1b658b",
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
    "invoice_number": "DCW-261127"
   },
   {
    "id": "9c598ecb-2544-4bf3-ac54-9d559ba59e22",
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
    "invoice_number": "TGE-CCE-17"
   },
   {
    "id": "40a88900-411b-411b-a22c-d8aeca84f6f2",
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
    "invoice_number": "TGE-FHS-17"
   },
   {
    "id": "91f44f5c-c391-4acf-ace1-332f89c3a3c7",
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
    "invoice_number": "TGE-LMS-17"
   },
   {
    "id": "c2c6530e-0f58-41d4-98f6-cef9ceffd239",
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
    "invoice_number": "TGE-OPM-17"
   },
   {
    "id": "40d92604-5a28-46f7-876c-724a5359f92c",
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
    "invoice_number": "TGE-PGE-17"
   },
   {
    "id": "03668aca-efa8-455c-8305-9f3c7e2aff39",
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
    "invoice_number": "TGE-RBE-17"
   },
   {
    "id": "84786c4d-7877-45db-82ab-afe363bc9004",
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
    "invoice_number": "DCW-261028"
   },
   {
    "id": "ad2e7c2b-cb93-4053-8bee-29a560fcac71",
    "usage": 960,
    "amount": 883.2,
    "demand": null,
    "due_on": "2026-11-07",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-10-18",
    "period_start": "2026-09-19",
    "account_number": "LSG-401",
    "estimated_read": false,
    "invoice_number": "LSG-CCE-1"
   },
   {
    "id": "7fbbab0f-d854-422f-abce-5b6ac0bd9697",
    "usage": 960,
    "amount": 883.2,
    "demand": null,
    "due_on": "2026-11-03",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-10-14",
    "period_start": "2026-09-15",
    "account_number": "LSG-402",
    "estimated_read": false,
    "invoice_number": "LSG-LMS-1"
   },
   {
    "id": "5d3e0e04-0017-41b6-844e-043a4c5afad7",
    "usage": 960,
    "amount": 883.2,
    "demand": null,
    "due_on": "2026-10-30",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-10-10",
    "period_start": "2026-09-11",
    "account_number": "LSG-403",
    "estimated_read": false,
    "invoice_number": "LSG-OPM-1"
   },
   {
    "id": "fc622500-1c43-42a9-ac60-276bb62834ff",
    "usage": 960,
    "amount": 883.2,
    "demand": null,
    "due_on": "2026-10-26",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-10-06",
    "period_start": "2026-09-07",
    "account_number": "LSG-404",
    "estimated_read": false,
    "invoice_number": "LSG-PGE-1"
   },
   {
    "id": "e851d1f9-6943-4d04-b030-4878f8a83f7b",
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
    "invoice_number": "TGE-CCE-16"
   },
   {
    "id": "4519f5fa-b5b3-4177-8c30-34b561255b74",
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
    "invoice_number": "TGE-FHS-16"
   },
   {
    "id": "a37a251f-e140-4e7f-a350-1734399d8e63",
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
    "invoice_number": "TGE-LMS-16"
   },
   {
    "id": "04a114b2-e2c7-400d-a656-cb3169feae03",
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
    "invoice_number": "TGE-OPM-16"
   },
   {
    "id": "725a5536-5f06-4339-8c13-7b88206e78f7",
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
    "invoice_number": "TGE-PGE-16"
   },
   {
    "id": "dc698a37-149b-4072-a57b-744fd9a4afbd",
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
    "invoice_number": "TGE-RBE-16"
   },
   {
    "id": "20a343e7-1f2f-45ec-b17c-7dee02ac9e80",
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
    "invoice_number": "DCW-260928"
   },
   {
    "id": "6d64be05-2a41-44af-8ce9-c91713555531",
    "usage": 1020,
    "amount": 938.4,
    "demand": null,
    "due_on": "2026-10-08",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-09-18",
    "period_start": "2026-08-20",
    "account_number": "LSG-401",
    "estimated_read": false,
    "invoice_number": "LSG-CCE-2"
   },
   {
    "id": "a381f28d-6af6-4448-9fb1-e6f8eb3399fa",
    "usage": 1020,
    "amount": 938.4,
    "demand": null,
    "due_on": "2026-10-04",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-09-14",
    "period_start": "2026-08-16",
    "account_number": "LSG-402",
    "estimated_read": false,
    "invoice_number": "LSG-LMS-2"
   },
   {
    "id": "1eafc41d-86fe-46ca-b9da-b3ad556bc015",
    "usage": 1020,
    "amount": 938.4,
    "demand": null,
    "due_on": "2026-09-30",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-09-10",
    "period_start": "2026-08-12",
    "account_number": "LSG-403",
    "estimated_read": false,
    "invoice_number": "LSG-OPM-2"
   },
   {
    "id": "e4166b26-1c61-4630-bc6c-40b8d984823d",
    "usage": 1020,
    "amount": 938.4,
    "demand": null,
    "due_on": "2026-09-26",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-09-06",
    "period_start": "2026-08-08",
    "account_number": "LSG-404",
    "estimated_read": false,
    "invoice_number": "LSG-PGE-2"
   },
   {
    "id": "4e60522c-bdfa-486f-833b-fdbcc2a15da9",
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
    "invoice_number": "TGE-CCE-15"
   },
   {
    "id": "48a543f5-39c9-4520-8ce4-186056b49816",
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
    "invoice_number": "TGE-FHS-15"
   },
   {
    "id": "67ccd7c5-e47a-4136-a327-c8ec28708037",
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
    "invoice_number": "TGE-LMS-15"
   },
   {
    "id": "dac9803a-371f-4f5e-9afe-97208b01a32b",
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
    "invoice_number": "TGE-OPM-15"
   },
   {
    "id": "465c6c72-8995-4253-a516-b1b2832a4771",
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
    "invoice_number": "TGE-PGE-15"
   },
   {
    "id": "df25bef9-02ea-406a-9787-2739d97db656",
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
    "invoice_number": "TGE-RBE-15"
   },
   {
    "id": "c3c5320c-0074-442a-b42e-d6c72e8c2b25",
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
    "invoice_number": "DCW-260829"
   },
   {
    "id": "68352e07-c38f-4dae-99da-a5e312798502",
    "usage": 1080,
    "amount": 993.6,
    "demand": null,
    "due_on": "2026-09-08",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-08-19",
    "period_start": "2026-07-21",
    "account_number": "LSG-401",
    "estimated_read": false,
    "invoice_number": "LSG-CCE-3"
   },
   {
    "id": "2dfab03e-7a34-46aa-bc8f-c7761134aa2c",
    "usage": 1080,
    "amount": 993.6,
    "demand": null,
    "due_on": "2026-09-04",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-08-15",
    "period_start": "2026-07-17",
    "account_number": "LSG-402",
    "estimated_read": false,
    "invoice_number": "LSG-LMS-3"
   },
   {
    "id": "ab07e453-aca6-454c-9007-55b95bdbd487",
    "usage": 1080,
    "amount": 993.6,
    "demand": null,
    "due_on": "2026-08-31",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-08-11",
    "period_start": "2026-07-13",
    "account_number": "LSG-403",
    "estimated_read": false,
    "invoice_number": "LSG-OPM-3"
   },
   {
    "id": "8c647b99-53a5-4ebd-b30a-7eea5014bc17",
    "usage": 1080,
    "amount": 993.6,
    "demand": null,
    "due_on": "2026-08-27",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-08-07",
    "period_start": "2026-07-09",
    "account_number": "LSG-404",
    "estimated_read": false,
    "invoice_number": "LSG-PGE-3"
   },
   {
    "id": "22da40ae-4e0f-4900-8ccf-a4620f331f93",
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
    "invoice_number": "TGE-CCE-14"
   },
   {
    "id": "1e3d77a5-964b-4089-8690-2960b4865603",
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
    "invoice_number": "TGE-FHS-14"
   },
   {
    "id": "2c261e12-a6ff-43e7-a95d-b70ffb7a398e",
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
    "invoice_number": "TGE-LMS-14"
   },
   {
    "id": "dd8e626e-72e9-42d7-a1a9-eb6d1c55a1dd",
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
    "invoice_number": "TGE-OPM-14"
   },
   {
    "id": "1150eece-1bc8-4a0a-b72f-06baab23823a",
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
    "invoice_number": "TGE-PGE-14"
   },
   {
    "id": "af0bea21-814c-4a4f-868e-d58db99be9ad",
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
    "invoice_number": "TGE-RBE-14"
   },
   {
    "id": "2997775a-0fd8-4801-b8e7-895da646c23e",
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
    "invoice_number": "DCW-260730"
   },
   {
    "id": "f489b1a5-cd66-46fa-8b1c-839f26b239ae",
    "usage": 1140,
    "amount": 1048.8,
    "demand": null,
    "due_on": "2026-08-09",
    "source": "simulated",
    "status": "Received",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "period_end": "2026-07-20",
    "period_start": "2026-06-21",
    "account_number": "LSG-401",
    "estimated_read": false,
    "invoice_number": "LSG-CCE-4"
   }
  ],
  "sites": [
   {
    "id": "ca7e4735-dd2a-4b57-9ebc-4f10b1a19d0c",
    "name": "Main building",
    "campus": "Cypress Creek Elementary (demo)",
    "students": 540,
    "floor_area": 74000,
    "year_built": 1987,
    "location_key": "CCE"
   },
   {
    "id": "e9dfebb3-551c-4edb-b0e0-9caa1aaa6d8b",
    "name": "Main building",
    "campus": "Founders High (demo)",
    "students": 2400,
    "floor_area": 310000,
    "year_built": 2012,
    "location_key": "FHS"
   },
   {
    "id": "abb2d609-1966-48d7-a0f8-fe5b1e29d5a7",
    "name": "Main building",
    "campus": "Lakeview Middle (demo)",
    "students": 980,
    "floor_area": 142000,
    "year_built": 2006,
    "location_key": "LMS"
   },
   {
    "id": "b9246331-9152-4db3-81b7-36f3f987085b",
    "name": "Main building",
    "campus": "Oak Park Middle (demo)",
    "students": 890,
    "floor_area": 136000,
    "year_built": 2001,
    "location_key": "OPM"
   },
   {
    "id": "f9350937-7747-4095-a8d3-39576d9a8fd8",
    "name": "Main building",
    "campus": "Pecan Grove Elementary (demo)",
    "students": 650,
    "floor_area": 81000,
    "year_built": 2016,
    "location_key": "PGE"
   },
   {
    "id": "21dd61b2-8e5f-4de0-8fa7-98d56e36dabc",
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
    "id": "01f6ebf6-56a8-439a-9de4-e2353194dae1",
    "rate": 0.009,
    "meters": [
     {
      "id": "793382eb-0f64-4421-89b9-3c41caaa7fff",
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
      "last_reading": "2026-12-05T14:00:00+00:00",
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
    "id": "be4ff63c-00a2-401a-84eb-4be2c2281778",
    "rate": 0.92,
    "meters": [],
    "status": "Active",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "last_bill": "2026-10-18",
    "rate_name": null,
    "cycle_days": 30,
    "account_number": "LSG-401",
    "ledger_account": null,
    "service_address": "CCE campus (demo)"
   },
   {
    "id": "6371e00b-8cb4-433b-a7f7-cb6f689ace97",
    "rate": 0.92,
    "meters": [],
    "status": "Active",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "last_bill": "2026-10-14",
    "rate_name": null,
    "cycle_days": 30,
    "account_number": "LSG-402",
    "ledger_account": null,
    "service_address": "LMS campus (demo)"
   },
   {
    "id": "3dd732bf-af42-4260-94c0-8d2c071d4919",
    "rate": 0.92,
    "meters": [],
    "status": "Active",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "last_bill": "2026-10-10",
    "rate_name": null,
    "cycle_days": 30,
    "account_number": "LSG-403",
    "ledger_account": null,
    "service_address": "OPM campus (demo)"
   },
   {
    "id": "d94d0ce6-0b06-4001-8ba8-4fb8022fdc47",
    "rate": 0.92,
    "meters": [],
    "status": "Active",
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "last_bill": "2026-10-06",
    "rate_name": null,
    "cycle_days": 30,
    "account_number": "LSG-404",
    "ledger_account": null,
    "service_address": "PGE campus (demo)"
   },
   {
    "id": "13554a51-972c-4389-9bfc-3ba58e52f069",
    "rate": 0.11,
    "meters": [
     {
      "id": "ea8fc565-ded7-4eda-a4f2-54492a4fadf6",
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
      "last_reading": "2026-12-05T14:00:00+00:00",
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
    "ledger_account": "UTIL",
    "service_address": "CCE campus (demo)"
   },
   {
    "id": "fada04b7-5218-48f1-a15c-047a60e2028e",
    "rate": 0.11,
    "meters": [
     {
      "id": "08298ee0-af65-4f27-8055-33a9feabf20a",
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
      "last_reading": "2026-12-05T14:00:00+00:00",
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
    "ledger_account": "UTIL",
    "service_address": "FHS campus (demo)"
   },
   {
    "id": "dac59831-e4e0-4875-b680-1e90f2c250d4",
    "rate": 0.11,
    "meters": [
     {
      "id": "12bdc2f2-3edf-4707-a358-8fd7a3bd12b3",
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
      "last_reading": "2026-12-04T19:00:00+00:00",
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
    "ledger_account": "UTIL",
    "service_address": "LMS campus (demo)"
   },
   {
    "id": "abcda12b-d27d-48c0-b4cb-fa8adee1a680",
    "rate": 0.11,
    "meters": [
     {
      "id": "8ffeaa5b-1fd3-41d5-ad2e-b2cd1a1e20e3",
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
      "last_reading": "2026-12-05T14:00:00+00:00",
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
    "ledger_account": "UTIL",
    "service_address": "OPM campus (demo)"
   },
   {
    "id": "25bf0cce-57ec-40cb-bbfc-ed67cfd3c340",
    "rate": 0.11,
    "meters": [
     {
      "id": "4e122db0-cb60-4504-9e73-47725e580229",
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
      "last_reading": "2026-12-05T14:00:00+00:00",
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
    "ledger_account": "UTIL",
    "service_address": "PGE campus (demo)"
   },
   {
    "id": "75cbcae0-508b-456a-bce7-d18b5f0f8cad",
    "rate": 0.1136,
    "meters": [
     {
      "id": "f30ba2f7-df7f-497e-b22e-34832d4b16da",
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
      "last_reading": "2026-12-05T14:00:00+00:00",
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
    "id": "caebe253-c168-4d94-9492-2843e4058daa",
    "name": "Demo City Water (demo)",
    "phone": null,
    "vendor_key": null,
    "commodities": [
     "water"
    ]
   },
   {
    "id": "37aeb34f-5b16-4eb6-8136-a0141b22d545",
    "name": "Lone Star Gas (demo)",
    "phone": null,
    "vendor_key": null,
    "commodities": [
     "natural_gas"
    ]
   },
   {
    "id": "def0dcb7-54cc-4c11-9bff-e308d651f96f",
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
    "id": "ad315514-164d-4b66-b1cc-f6b1349385d9",
    "lines": [],
    "ready": true,
    "usage": 70750,
    "amount": 7782.5,
    "demand": 230,
    "due_on": "2026-12-21",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-11-30",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-11-01",
    "account_number": "TGE-101",
    "estimated_read": false,
    "invoice_number": "TGE-CCE-18"
   },
   {
    "id": "ac94513b-e0ce-40da-a12e-57ed377a5e78",
    "lines": [
     {
      "kind": "energy",
      "amount": 25311.07,
      "description": "Energy charge (demo)"
     },
     {
      "kind": "demand",
      "amount": 7191.88,
      "description": "Demand charge (demo)"
     },
     {
      "kind": "late_fee",
      "amount": 187.4,
      "description": "Late payment charge (demo)"
     }
    ],
    "ready": true,
    "usage": 297185,
    "amount": 32690.35,
    "demand": 966,
    "due_on": "2026-12-21",
    "source": "simulated",
    "status": "Flagged",
    "findings": [
     {
      "est": 187,
      "kind": "bill_late_fee",
      "title": "Late fee of $187.40: account TGE-102, Nov 1 to Nov 30",
      "status": "Open",
      "description": "This bill carries a late fee of $187.40."
     }
    ],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-11-30",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-11-01",
    "account_number": "TGE-102",
    "estimated_read": false,
    "invoice_number": "TGE-FHS-18"
   },
   {
    "id": "a3826cd2-3ac9-46ef-85f5-3c18b1c32fd1",
    "lines": [],
    "ready": true,
    "usage": 133103,
    "amount": 14641.33,
    "demand": 437,
    "due_on": "2026-12-21",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-11-30",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-11-01",
    "account_number": "TGE-103",
    "estimated_read": false,
    "invoice_number": "TGE-LMS-18"
   },
   {
    "id": "9bede82e-eb2d-4ecc-9cea-0b21d386174d",
    "lines": [],
    "ready": true,
    "usage": 150576,
    "amount": 16563.36,
    "demand": 414,
    "due_on": "2026-12-21",
    "source": "simulated",
    "status": "Flagged",
    "findings": [
     {
      "est": 3804,
      "kind": "bill_jump",
      "title": "Bill for account TGE-104 is 30% above its usual cost",
      "status": "Open",
      "description": "The bill for Nov 1 to Nov 30 is $16,563.36, or $552.11 a day. Over the 14 bills before it this account averaged $425.32 a day."
     }
    ],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-11-30",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-11-01",
    "account_number": "TGE-104",
    "estimated_read": false,
    "invoice_number": "TGE-OPM-18"
   },
   {
    "id": "a17b0589-70e3-4a8c-961d-7f7999705a09",
    "lines": [],
    "ready": true,
    "usage": 67286,
    "amount": 7401.46,
    "demand": 221,
    "due_on": "2026-12-21",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-11-30",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-11-01",
    "account_number": "TGE-105",
    "estimated_read": false,
    "invoice_number": "TGE-PGE-18"
   },
   {
    "id": "d9ca5994-e83a-4478-882b-09851e17bc07",
    "lines": [],
    "ready": true,
    "usage": 76979,
    "amount": 12024.12,
    "demand": 253,
    "due_on": "2026-12-21",
    "source": "simulated",
    "status": "Flagged",
    "findings": [
     {
      "est": 3556,
      "kind": "bill_rate",
      "title": "Cost per unit up 42%: account TGE-106, Nov 1 to Nov 30",
      "status": "Open",
      "description": "This bill works out to $0.1562 a unit. Over the 14 bills before it the account averaged $0.1100."
     },
     {
      "est": 4227,
      "kind": "bill_jump",
      "title": "Bill for account TGE-106 is 54% above its usual cost",
      "status": "Open",
      "description": "The bill for Nov 1 to Nov 30 is $12,024.12, or $400.80 a day. Over the 14 bills before it this account averaged $259.92 a day."
     }
    ],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-11-30",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-11-01",
    "account_number": "TGE-106",
    "estimated_read": false,
    "invoice_number": "TGE-RBE-18"
   },
   {
    "id": "2f12e959-ea1d-4c6d-997c-1c3b3d1b658b",
    "lines": [],
    "ready": false,
    "usage": 118000,
    "amount": 1062,
    "demand": null,
    "due_on": "2026-12-17",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-11-27",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-10-29",
    "account_number": "DCW-2207",
    "estimated_read": false,
    "invoice_number": "DCW-261127"
   },
   {
    "id": "9c598ecb-2544-4bf3-ac54-9d559ba59e22",
    "lines": [],
    "ready": true,
    "usage": 72780,
    "amount": 8005.8,
    "demand": 230,
    "due_on": "2026-11-21",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-31",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-10-02",
    "account_number": "TGE-101",
    "estimated_read": false,
    "invoice_number": "TGE-CCE-17"
   },
   {
    "id": "40a88900-411b-411b-a22c-d8aeca84f6f2",
    "lines": [],
    "ready": true,
    "usage": 305675,
    "amount": 33624.25,
    "demand": 966,
    "due_on": "2026-11-21",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-31",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-10-02",
    "account_number": "TGE-102",
    "estimated_read": false,
    "invoice_number": "TGE-FHS-17"
   },
   {
    "id": "91f44f5c-c391-4acf-ace1-332f89c3a3c7",
    "lines": [],
    "ready": true,
    "usage": 138281,
    "amount": 15210.91,
    "demand": 437,
    "due_on": "2026-11-21",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-31",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-10-02",
    "account_number": "TGE-103",
    "estimated_read": false,
    "invoice_number": "TGE-LMS-17"
   },
   {
    "id": "c2c6530e-0f58-41d4-98f6-cef9ceffd239",
    "lines": [],
    "ready": true,
    "usage": 131003,
    "amount": 14410.33,
    "demand": 414,
    "due_on": "2026-11-21",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-31",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-10-02",
    "account_number": "TGE-104",
    "estimated_read": false,
    "invoice_number": "TGE-OPM-17"
   },
   {
    "id": "40d92604-5a28-46f7-876c-724a5359f92c",
    "lines": [],
    "ready": true,
    "usage": 69868,
    "amount": 7685.48,
    "demand": 221,
    "due_on": "2026-11-21",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-31",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-10-02",
    "account_number": "TGE-105",
    "estimated_read": false,
    "invoice_number": "TGE-PGE-17"
   },
   {
    "id": "03668aca-efa8-455c-8305-9f3c7e2aff39",
    "lines": [],
    "ready": true,
    "usage": 80058,
    "amount": 8806.38,
    "demand": 253,
    "due_on": "2026-11-21",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-31",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-10-02",
    "account_number": "TGE-106",
    "estimated_read": false,
    "invoice_number": "TGE-RBE-17"
   },
   {
    "id": "84786c4d-7877-45db-82ab-afe363bc9004",
    "lines": [],
    "ready": false,
    "usage": 118000,
    "amount": 1062,
    "demand": null,
    "due_on": "2026-11-17",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-28",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-09-29",
    "account_number": "DCW-2207",
    "estimated_read": false,
    "invoice_number": "DCW-261028"
   },
   {
    "id": "ad2e7c2b-cb93-4053-8bee-29a560fcac71",
    "lines": [],
    "ready": false,
    "usage": 960,
    "amount": 883.2,
    "demand": null,
    "due_on": "2026-11-07",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-18",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-09-19",
    "account_number": "LSG-401",
    "estimated_read": false,
    "invoice_number": "LSG-CCE-1"
   },
   {
    "id": "7fbbab0f-d854-422f-abce-5b6ac0bd9697",
    "lines": [],
    "ready": false,
    "usage": 960,
    "amount": 883.2,
    "demand": null,
    "due_on": "2026-11-03",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-14",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-09-15",
    "account_number": "LSG-402",
    "estimated_read": false,
    "invoice_number": "LSG-LMS-1"
   },
   {
    "id": "5d3e0e04-0017-41b6-844e-043a4c5afad7",
    "lines": [],
    "ready": false,
    "usage": 960,
    "amount": 883.2,
    "demand": null,
    "due_on": "2026-10-30",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-10",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-09-11",
    "account_number": "LSG-403",
    "estimated_read": false,
    "invoice_number": "LSG-OPM-1"
   },
   {
    "id": "fc622500-1c43-42a9-ac60-276bb62834ff",
    "lines": [],
    "ready": false,
    "usage": 960,
    "amount": 883.2,
    "demand": null,
    "due_on": "2026-10-26",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-06",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-09-07",
    "account_number": "LSG-404",
    "estimated_read": false,
    "invoice_number": "LSG-PGE-1"
   },
   {
    "id": "e851d1f9-6943-4d04-b030-4878f8a83f7b",
    "lines": [],
    "ready": true,
    "usage": 74339,
    "amount": 8177.29,
    "demand": 230,
    "due_on": "2026-10-22",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-01",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-09-02",
    "account_number": "TGE-101",
    "estimated_read": false,
    "invoice_number": "TGE-CCE-16"
   },
   {
    "id": "4519f5fa-b5b3-4177-8c30-34b561255b74",
    "lines": [],
    "ready": true,
    "usage": 312225,
    "amount": 34344.75,
    "demand": 966,
    "due_on": "2026-10-22",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-01",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-09-02",
    "account_number": "TGE-102",
    "estimated_read": false,
    "invoice_number": "TGE-FHS-16"
   },
   {
    "id": "a37a251f-e140-4e7f-a350-1734399d8e63",
    "lines": [],
    "ready": true,
    "usage": 141245,
    "amount": 15536.95,
    "demand": 437,
    "due_on": "2026-10-22",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-01",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-09-02",
    "account_number": "TGE-103",
    "estimated_read": false,
    "invoice_number": "TGE-LMS-16"
   },
   {
    "id": "04a114b2-e2c7-400d-a656-cb3169feae03",
    "lines": [],
    "ready": true,
    "usage": 133811,
    "amount": 14719.21,
    "demand": 414,
    "due_on": "2026-10-22",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-01",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-09-02",
    "account_number": "TGE-104",
    "estimated_read": false,
    "invoice_number": "TGE-OPM-16"
   },
   {
    "id": "725a5536-5f06-4339-8c13-7b88206e78f7",
    "lines": [],
    "ready": true,
    "usage": 71366,
    "amount": 7850.26,
    "demand": 221,
    "due_on": "2026-10-22",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-01",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-09-02",
    "account_number": "TGE-105",
    "estimated_read": false,
    "invoice_number": "TGE-PGE-16"
   },
   {
    "id": "dc698a37-149b-4072-a57b-744fd9a4afbd",
    "lines": [],
    "ready": true,
    "usage": 81773,
    "amount": 8995.03,
    "demand": 253,
    "due_on": "2026-10-22",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-10-01",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-09-02",
    "account_number": "TGE-106",
    "estimated_read": false,
    "invoice_number": "TGE-RBE-16"
   },
   {
    "id": "20a343e7-1f2f-45ec-b17c-7dee02ac9e80",
    "lines": [],
    "ready": false,
    "usage": 118000,
    "amount": 1062,
    "demand": null,
    "due_on": "2026-10-18",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-09-28",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-08-30",
    "account_number": "DCW-2207",
    "estimated_read": false,
    "invoice_number": "DCW-260928"
   },
   {
    "id": "6d64be05-2a41-44af-8ce9-c91713555531",
    "lines": [],
    "ready": false,
    "usage": 1020,
    "amount": 938.4,
    "demand": null,
    "due_on": "2026-10-08",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-09-18",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-08-20",
    "account_number": "LSG-401",
    "estimated_read": false,
    "invoice_number": "LSG-CCE-2"
   },
   {
    "id": "a381f28d-6af6-4448-9fb1-e6f8eb3399fa",
    "lines": [],
    "ready": false,
    "usage": 1020,
    "amount": 938.4,
    "demand": null,
    "due_on": "2026-10-04",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-09-14",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-08-16",
    "account_number": "LSG-402",
    "estimated_read": false,
    "invoice_number": "LSG-LMS-2"
   },
   {
    "id": "1eafc41d-86fe-46ca-b9da-b3ad556bc015",
    "lines": [],
    "ready": false,
    "usage": 1020,
    "amount": 938.4,
    "demand": null,
    "due_on": "2026-09-30",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-09-10",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-08-12",
    "account_number": "LSG-403",
    "estimated_read": false,
    "invoice_number": "LSG-OPM-2"
   },
   {
    "id": "e4166b26-1c61-4630-bc6c-40b8d984823d",
    "lines": [],
    "ready": false,
    "usage": 1020,
    "amount": 938.4,
    "demand": null,
    "due_on": "2026-09-26",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-09-06",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-08-08",
    "account_number": "LSG-404",
    "estimated_read": false,
    "invoice_number": "LSG-PGE-2"
   },
   {
    "id": "4e60522c-bdfa-486f-833b-fdbcc2a15da9",
    "lines": [],
    "ready": true,
    "usage": 72901,
    "amount": 8019.11,
    "demand": 230,
    "due_on": "2026-09-22",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-09-01",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-08-03",
    "account_number": "TGE-101",
    "estimated_read": false,
    "invoice_number": "TGE-CCE-15"
   },
   {
    "id": "48a543f5-39c9-4520-8ce4-186056b49816",
    "lines": [],
    "ready": true,
    "usage": 306186,
    "amount": 33680.46,
    "demand": 966,
    "due_on": "2026-09-22",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-09-01",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-08-03",
    "account_number": "TGE-102",
    "estimated_read": false,
    "invoice_number": "TGE-FHS-15"
   },
   {
    "id": "67ccd7c5-e47a-4136-a327-c8ec28708037",
    "lines": [],
    "ready": true,
    "usage": 138513,
    "amount": 15236.43,
    "demand": 437,
    "due_on": "2026-09-22",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-09-01",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-08-03",
    "account_number": "TGE-103",
    "estimated_read": false,
    "invoice_number": "TGE-LMS-15"
   },
   {
    "id": "dac9803a-371f-4f5e-9afe-97208b01a32b",
    "lines": [],
    "ready": true,
    "usage": 131222,
    "amount": 14434.42,
    "demand": 414,
    "due_on": "2026-09-22",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-09-01",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-08-03",
    "account_number": "TGE-104",
    "estimated_read": false,
    "invoice_number": "TGE-OPM-15"
   },
   {
    "id": "465c6c72-8995-4253-a516-b1b2832a4771",
    "lines": [],
    "ready": true,
    "usage": 69985,
    "amount": 7698.35,
    "demand": 221,
    "due_on": "2026-09-22",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-09-01",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-08-03",
    "account_number": "TGE-105",
    "estimated_read": false,
    "invoice_number": "TGE-PGE-15"
   },
   {
    "id": "df25bef9-02ea-406a-9787-2739d97db656",
    "lines": [],
    "ready": true,
    "usage": 80191,
    "amount": 8821.01,
    "demand": 253,
    "due_on": "2026-09-22",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-09-01",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-08-03",
    "account_number": "TGE-106",
    "estimated_read": false,
    "invoice_number": "TGE-RBE-15"
   },
   {
    "id": "c3c5320c-0074-442a-b42e-d6c72e8c2b25",
    "lines": [],
    "ready": false,
    "usage": 118000,
    "amount": 1062,
    "demand": null,
    "due_on": "2026-09-18",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-08-29",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-07-31",
    "account_number": "DCW-2207",
    "estimated_read": false,
    "invoice_number": "DCW-260829"
   },
   {
    "id": "68352e07-c38f-4dae-99da-a5e312798502",
    "lines": [],
    "ready": false,
    "usage": 1080,
    "amount": 993.6,
    "demand": null,
    "due_on": "2026-09-08",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-08-19",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-07-21",
    "account_number": "LSG-401",
    "estimated_read": false,
    "invoice_number": "LSG-CCE-3"
   },
   {
    "id": "2dfab03e-7a34-46aa-bc8f-c7761134aa2c",
    "lines": [],
    "ready": false,
    "usage": 1080,
    "amount": 993.6,
    "demand": null,
    "due_on": "2026-09-04",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-08-15",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-07-17",
    "account_number": "LSG-402",
    "estimated_read": false,
    "invoice_number": "LSG-LMS-3"
   },
   {
    "id": "ab07e453-aca6-454c-9007-55b95bdbd487",
    "lines": [],
    "ready": false,
    "usage": 1080,
    "amount": 993.6,
    "demand": null,
    "due_on": "2026-08-31",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-08-11",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-07-13",
    "account_number": "LSG-403",
    "estimated_read": false,
    "invoice_number": "LSG-OPM-3"
   },
   {
    "id": "8c647b99-53a5-4ebd-b30a-7eea5014bc17",
    "lines": [],
    "ready": false,
    "usage": 1080,
    "amount": 993.6,
    "demand": null,
    "due_on": "2026-08-27",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-08-07",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-07-09",
    "account_number": "LSG-404",
    "estimated_read": false,
    "invoice_number": "LSG-PGE-3"
   },
   {
    "id": "22da40ae-4e0f-4900-8ccf-a4620f331f93",
    "lines": [],
    "ready": true,
    "usage": 68846,
    "amount": 7573.06,
    "demand": 230,
    "due_on": "2026-08-23",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-08-02",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-07-04",
    "account_number": "TGE-101",
    "estimated_read": false,
    "invoice_number": "TGE-CCE-14"
   },
   {
    "id": "1e3d77a5-964b-4089-8690-2960b4865603",
    "lines": [],
    "ready": true,
    "usage": 289152,
    "amount": 31806.72,
    "demand": 966,
    "due_on": "2026-08-23",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-08-02",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-07-04",
    "account_number": "TGE-102",
    "estimated_read": false,
    "invoice_number": "TGE-FHS-14"
   },
   {
    "id": "2c261e12-a6ff-43e7-a95d-b70ffb7a398e",
    "lines": [],
    "ready": true,
    "usage": 130807,
    "amount": 14388.77,
    "demand": 437,
    "due_on": "2026-08-23",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-08-02",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-07-04",
    "account_number": "TGE-103",
    "estimated_read": false,
    "invoice_number": "TGE-LMS-14"
   },
   {
    "id": "dd8e626e-72e9-42d7-a1a9-eb6d1c55a1dd",
    "lines": [],
    "ready": true,
    "usage": 123922,
    "amount": 13631.42,
    "demand": 414,
    "due_on": "2026-08-23",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-08-02",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-07-04",
    "account_number": "TGE-104",
    "estimated_read": false,
    "invoice_number": "TGE-OPM-14"
   },
   {
    "id": "1150eece-1bc8-4a0a-b72f-06baab23823a",
    "lines": [],
    "ready": true,
    "usage": 66092,
    "amount": 7270.12,
    "demand": 221,
    "due_on": "2026-08-23",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-08-02",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-07-04",
    "account_number": "TGE-105",
    "estimated_read": false,
    "invoice_number": "TGE-PGE-14"
   },
   {
    "id": "af0bea21-814c-4a4f-868e-d58db99be9ad",
    "lines": [],
    "ready": true,
    "usage": 75730,
    "amount": 8330.3,
    "demand": 253,
    "due_on": "2026-08-23",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-08-02",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-07-04",
    "account_number": "TGE-106",
    "estimated_read": false,
    "invoice_number": "TGE-RBE-14"
   },
   {
    "id": "2997775a-0fd8-4801-b8e7-895da646c23e",
    "lines": [],
    "ready": false,
    "usage": 118000,
    "amount": 1062,
    "demand": null,
    "due_on": "2026-08-19",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-07-30",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-07-01",
    "account_number": "DCW-2207",
    "estimated_read": false,
    "invoice_number": "DCW-260730"
   },
   {
    "id": "f489b1a5-cd66-46fa-8b1c-839f26b239ae",
    "lines": [],
    "ready": false,
    "usage": 1140,
    "amount": 1048.8,
    "demand": null,
    "due_on": "2026-08-09",
    "source": "simulated",
    "status": "Received",
    "findings": [],
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "entered_by": "de000000-0000-0000-0000-000000000002",
    "period_end": "2026-07-20",
    "requisition": null,
    "review_note": null,
    "has_document": false,
    "period_start": "2026-06-21",
    "account_number": "LSG-401",
    "estimated_read": false,
    "invoice_number": "LSG-CCE-4"
   }
  ],
  "month": {
   "amount": 92165.12,
   "flagged": 3,
   "received": 7,
   "requested": 0
  },
  "intake": [
   {
    "id": "64cc7281-dbb5-4a41-aefe-d897cf447e99",
    "source": "upload",
    "document": "Texas Gridline bill, Oak Park Middle (demo).pdf",
    "proposed": {},
    "file_name": "Texas Gridline bill, Oak Park Middle (demo).pdf",
    "proposed_by": null,
    "received_at": "2026-12-04T15:56:34.22466+00:00",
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
    "expected_by": "2026-11-15",
    "account_number": "LSG-404",
    "last_bill_ends": "2026-10-06"
   },
   {
    "sample": true,
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "days_late": 16,
    "cycle_days": 30,
    "expected_by": "2026-11-19",
    "account_number": "LSG-403",
    "last_bill_ends": "2026-10-10"
   },
   {
    "sample": true,
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "days_late": 12,
    "cycle_days": 30,
    "expected_by": "2026-11-23",
    "account_number": "LSG-402",
    "last_bill_ends": "2026-10-14"
   },
   {
    "sample": true,
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "days_late": 8,
    "cycle_days": 30,
    "expected_by": "2026-11-27",
    "account_number": "LSG-401",
    "last_bill_ends": "2026-10-18"
   },
   {
    "sample": true,
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "days_late": 0,
    "cycle_days": 30,
    "expected_by": "2027-01-06",
    "account_number": "DCW-2207",
    "last_bill_ends": "2026-11-27"
   },
   {
    "sample": true,
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "days_late": 0,
    "cycle_days": 30,
    "expected_by": "2027-01-09",
    "account_number": "TGE-105",
    "last_bill_ends": "2026-11-30"
   },
   {
    "sample": true,
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "days_late": 0,
    "cycle_days": 30,
    "expected_by": "2027-01-09",
    "account_number": "TGE-106",
    "last_bill_ends": "2026-11-30"
   },
   {
    "sample": true,
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "days_late": 0,
    "cycle_days": 30,
    "expected_by": "2027-01-09",
    "account_number": "TGE-101",
    "last_bill_ends": "2026-11-30"
   },
   {
    "sample": true,
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "days_late": 0,
    "cycle_days": 30,
    "expected_by": "2027-01-09",
    "account_number": "TGE-102",
    "last_bill_ends": "2026-11-30"
   },
   {
    "sample": true,
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "days_late": 0,
    "cycle_days": 30,
    "expected_by": "2027-01-09",
    "account_number": "TGE-103",
    "last_bill_ends": "2026-11-30"
   },
   {
    "sample": true,
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "days_late": 0,
    "cycle_days": 30,
    "expected_by": "2027-01-09",
    "account_number": "TGE-104",
    "last_bill_ends": "2026-11-30"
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
    "id": "ca7e4735-dd2a-4b57-9ebc-4f10b1a19d0c",
    "name": "Main building",
    "label": "Cypress Creek Elementary (demo)",
    "location_key": "CCE"
   },
   {
    "id": "e9dfebb3-551c-4edb-b0e0-9caa1aaa6d8b",
    "name": "Main building",
    "label": "Founders High (demo)",
    "location_key": "FHS"
   },
   {
    "id": "abb2d609-1966-48d7-a0f8-fe5b1e29d5a7",
    "name": "Main building",
    "label": "Lakeview Middle (demo)",
    "location_key": "LMS"
   },
   {
    "id": "b9246331-9152-4db3-81b7-36f3f987085b",
    "name": "Main building",
    "label": "Oak Park Middle (demo)",
    "location_key": "OPM"
   },
   {
    "id": "f9350937-7747-4095-a8d3-39576d9a8fd8",
    "name": "Main building",
    "label": "Pecan Grove Elementary (demo)",
    "location_key": "PGE"
   },
   {
    "id": "21dd61b2-8e5f-4de0-8fa7-98d56e36dabc",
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
    "at": "2026-12-05T15:56:34.22466+00:00",
    "id": "61ee00c9-39ca-4e83-b300-bcc28f07a04d",
    "name": "Lakeview AHU-2 fan status (demo)",
    "unit": "on/off",
    "value": 1,
    "sample": true,
    "address": "sim/lms/ahu2/run",
    "connection": "Demo simulator"
   },
   {
    "at": "2026-12-05T15:56:34.22466+00:00",
    "id": "e80e6987-c793-4852-b613-c4e3f34a12a0",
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
    "id": "981e2a51-fb08-4dbd-9ce6-384cc1eeefcb",
    "name": "AHU-1 (demo)",
    "open": 1,
    "site": "Cypress Creek Elementary (demo)",
    "type": "Air handling unit",
    "asset": null,
    "under": null,
    "points": [
     {
      "at": "2026-12-05T15:00:00+00:00",
      "id": "ca3bd319-417c-4a64-960e-618fcaf2fe53",
      "name": "AHU-1 (demo) run status",
      "role": "Running (on or off)",
      "unit": "on/off",
      "value": 0,
      "writable_at_source": false
     },
     {
      "at": "2026-12-05T15:00:00+00:00",
      "id": "4fb55afc-6d5c-43b2-ad9d-e1a12ff04a41",
      "name": "AHU-1 (demo) supply air temp",
      "role": "Supply air temperature",
      "unit": "degF",
      "value": 58.3,
      "writable_at_source": false
     },
     {
      "at": "2026-12-05T15:00:00+00:00",
      "id": "05701599-1176-4f53-a0ee-f056e52c16b0",
      "name": "AHU-1 (demo) heating valve",
      "role": "Heating valve or stage (%)",
      "unit": "%",
      "value": 35,
      "writable_at_source": false
     },
     {
      "at": "2026-12-05T15:00:00+00:00",
      "id": "ca50324a-a676-4493-a085-4f5abca722c4",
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
    "id": "c0de1a27-7224-4c73-a334-4270df22f62b",
    "name": "RTU-1 (demo)",
    "open": 1,
    "site": "Founders High (demo)",
    "type": "Rooftop unit",
    "asset": null,
    "under": null,
    "points": [
     {
      "at": "2026-12-05T15:00:00+00:00",
      "id": "8c7ea993-b493-4381-b280-744bae606e79",
      "name": "RTU-1 (demo) run status",
      "role": "Running (on or off)",
      "unit": "on/off",
      "value": 1,
      "writable_at_source": false
     },
     {
      "at": "2026-12-05T15:00:00+00:00",
      "id": "ebe94841-da9a-490f-8065-e9d480c5065a",
      "name": "RTU-1 (demo) zone temp",
      "role": "Room temperature",
      "unit": "degF",
      "value": 76.5,
      "writable_at_source": false
     },
     {
      "at": "2026-12-05T15:00:00+00:00",
      "id": "039e8721-ef04-43d4-b2c9-4469821357b6",
      "name": "RTU-1 (demo) zone setpoint",
      "role": "Room temperature setpoint",
      "unit": "degF",
      "value": 72,
      "writable_at_source": false
     },
     {
      "at": "2026-12-05T15:00:00+00:00",
      "id": "41f0f41f-caab-4db0-ae16-678f7c5fce59",
      "name": "RTU-1 (demo) power kw",
      "role": "Power (kW)",
      "unit": "kW",
      "value": 15.3,
      "writable_at_source": false
     }
    ],
    "sample": true,
    "serves": "Gym"
   },
   {
    "id": "c0dd1766-6400-44b0-9762-e21f32378424",
    "name": "RTU-3 (demo)",
    "open": 0,
    "site": "Riverbend Elementary (demo)",
    "type": "Rooftop unit",
    "asset": null,
    "under": null,
    "points": [
     {
      "at": "2026-12-05T15:00:00+00:00",
      "id": "f6ca5fcd-5ad7-47d0-a5b9-47865f2b5f49",
      "name": "RTU-3 (demo) run status",
      "role": "Running (on or off)",
      "unit": "on/off",
      "value": 0,
      "writable_at_source": false
     },
     {
      "at": "2026-12-05T15:00:00+00:00",
      "id": "617a1b31-8ef9-44a5-973d-e2b8bd876ed6",
      "name": "RTU-3 (demo) zone temp",
      "role": "Room temperature",
      "unit": "degF",
      "value": 76.6,
      "writable_at_source": false
     },
     {
      "at": "2026-12-05T15:00:00+00:00",
      "id": "1a45088b-4878-4846-b32c-1093c715c7ee",
      "name": "RTU-3 (demo) zone setpoint",
      "role": "Room temperature setpoint",
      "unit": "degF",
      "value": 72,
      "writable_at_source": false
     },
     {
      "at": "2026-12-05T15:00:00+00:00",
      "id": "c6e3277b-d2e5-48e2-9161-a50ef0abafdb",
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
    "id": "7834c65b-f778-4c23-8358-2efceef74f12",
    "name": "Demo simulator",
    "points": 14,
    "sample": true,
    "status": "Connected",
    "address": null,
    "enabled": true,
    "gateway": null,
    "last_ok": "2026-12-05T15:56:34.22466+00:00",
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
    "t": "2026-12-04T15:00:00+00:00",
    "v": 1
   },
   {
    "t": "2026-12-04T16:00:00+00:00",
    "v": 1
   },
   {
    "t": "2026-12-04T17:00:00+00:00",
    "v": 1
   },
   {
    "t": "2026-12-04T18:00:00+00:00",
    "v": 1
   },
   {
    "t": "2026-12-04T19:00:00+00:00",
    "v": 1
   },
   {
    "t": "2026-12-04T20:00:00+00:00",
    "v": 1
   },
   {
    "t": "2026-12-04T21:00:00+00:00",
    "v": 1
   },
   {
    "t": "2026-12-04T22:00:00+00:00",
    "v": 1
   },
   {
    "t": "2026-12-04T23:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-05T00:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-05T01:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-05T02:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-05T03:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-05T04:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-05T05:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-05T06:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-05T07:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-05T08:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-05T09:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-05T10:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-05T11:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-05T12:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-05T13:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-05T14:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-05T15:00:00+00:00",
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
    "id": "21dd61b2-8e5f-4de0-8fa7-98d56e36dabc",
    "name": "Main building",
    "label": "Riverbend Elementary (demo)",
    "actual": 30120,
    "months": 3,
    "sample": true,
    "budget_year": 104400,
    "location_key": "RBE",
    "variance_pct": 15.4,
    "budget_to_date": 26100,
    "weather_station": null
   },
   {
    "id": "b9246331-9152-4db3-81b7-36f3f987085b",
    "name": "Main building",
    "label": "Oak Park Middle (demo)",
    "actual": 46174,
    "months": 3,
    "sample": true,
    "budget_year": 170400,
    "location_key": "OPM",
    "variance_pct": 8.4,
    "budget_to_date": 42600,
    "weather_station": null
   },
   {
    "id": "ca7e4735-dd2a-4b57-9ebc-4f10b1a19d0c",
    "name": "Main building",
    "label": "Cypress Creek Elementary (demo)",
    "actual": 24233,
    "months": 3,
    "sample": true,
    "budget_year": 94800,
    "location_key": "CCE",
    "variance_pct": 2.2,
    "budget_to_date": 23700,
    "weather_station": null
   },
   {
    "id": "e9dfebb3-551c-4edb-b0e0-9caa1aaa6d8b",
    "name": "Main building",
    "label": "Founders High (demo)",
    "actual": 101782,
    "months": 3,
    "sample": true,
    "budget_year": 398400,
    "location_key": "FHS",
    "variance_pct": 2.2,
    "budget_to_date": 99600,
    "weather_station": null
   },
   {
    "id": "abb2d609-1966-48d7-a0f8-fe5b1e29d5a7",
    "name": "Main building",
    "label": "Lakeview Middle (demo)",
    "actual": 45897,
    "months": 3,
    "sample": true,
    "budget_year": 180000,
    "location_key": "LMS",
    "variance_pct": 2,
    "budget_to_date": 45000,
    "weather_station": null
   },
   {
    "id": "f9350937-7747-4095-a8d3-39576d9a8fd8",
    "name": "Main building",
    "label": "Pecan Grove Elementary (demo)",
    "actual": 23194,
    "months": 3,
    "sample": true,
    "budget_year": 91200,
    "location_key": "PGE",
    "variance_pct": 1.7,
    "budget_to_date": 22800,
    "weather_station": "DEMO-SIM"
   }
  ],
  "totals": {
   "actual": 271399,
   "budget_year": 1039200,
   "budget_to_date": 259800
  },
  "allowed": true,
  "can_set": true,
  "weather": {
   "days": 561,
   "latest": "2026-12-05",
   "sample": true,
   "stations": 1
  },
  "forecast": [
   {
    "low": 28886,
    "high": 29961,
    "basis": "The bill for the same month last year ($28,880) times how the last three bills compare with a year earlier (100%, 100%, 104%).",
    "expected": 29276,
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "account_number": "TGE-102",
    "last_bill_ends": "2026-11-30"
   },
   {
    "low": 12380,
    "high": 15181,
    "basis": "The bill for the same month last year ($12,377) times how the last three bills compare with a year earlier (100%, 100%, 123%).",
    "expected": 13327,
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "account_number": "TGE-104",
    "last_bill_ends": "2026-11-30"
   },
   {
    "low": 13067,
    "high": 13419,
    "basis": "The bill for the same month last year ($13,065) times how the last three bills compare with a year earlier (100%, 100%, 103%).",
    "expected": 13199,
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "account_number": "TGE-103",
    "last_bill_ends": "2026-11-30"
   },
   {
    "low": 7565,
    "high": 11020,
    "basis": "The bill for the same month last year ($7,564) times how the last three bills compare with a year earlier (100%, 100%, 146%).",
    "expected": 8725,
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "account_number": "TGE-106",
    "last_bill_ends": "2026-11-30"
   },
   {
    "low": 6878,
    "high": 7133,
    "basis": "The bill for the same month last year ($6,876) times how the last three bills compare with a year earlier (100%, 100%, 104%).",
    "expected": 6970,
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "account_number": "TGE-101",
    "last_bill_ends": "2026-11-30"
   },
   {
    "low": 6603,
    "high": 6784,
    "basis": "The bill for the same month last year ($5,677) times how the last three bills compare with a year earlier (116%, 117%, 119%).",
    "expected": 6670,
    "provider": "Texas Gridline Energy (demo)",
    "commodity": "electricity",
    "account_number": "TGE-105",
    "last_bill_ends": "2026-11-30"
   },
   {
    "low": null,
    "high": null,
    "basis": null,
    "expected": null,
    "provider": "Demo City Water (demo)",
    "commodity": "water",
    "account_number": "DCW-2207",
    "last_bill_ends": "2026-11-27"
   },
   {
    "low": null,
    "high": null,
    "basis": null,
    "expected": null,
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "account_number": "LSG-401",
    "last_bill_ends": "2026-10-18"
   },
   {
    "low": null,
    "high": null,
    "basis": null,
    "expected": null,
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "account_number": "LSG-402",
    "last_bill_ends": "2026-10-14"
   },
   {
    "low": null,
    "high": null,
    "basis": null,
    "expected": null,
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "account_number": "LSG-403",
    "last_bill_ends": "2026-10-10"
   },
   {
    "low": null,
    "high": null,
    "basis": null,
    "expected": null,
    "provider": "Lone Star Gas (demo)",
    "commodity": "natural_gas",
    "account_number": "LSG-404",
    "last_bill_ends": "2026-10-06"
   }
  ],
  "forecast_total": {
   "low": 75379,
   "high": 83498,
   "without": 5,
   "accounts": 6,
   "expected": 78167
  },
  "fiscal_year_starts": "2026-09-01"
 },
 "meter_profile": {
  "unit": "kWh",
  "hours": [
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
   },
   {
    "t": "2026-12-05T14:00:00+00:00",
    "v": 212.1
   }
  ],
  "meter": "E-FHS",
  "sample": true,
  "allowed": true
 }
};
