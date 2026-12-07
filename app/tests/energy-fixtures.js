// Recorded by scripts/energy-fixtures.mjs from the demo district. Do not edit by hand.
export const ENERGY = {
 "energy_command_center": {
  "use": [
   {
    "unit": "kWh",
    "last_30": 787902,
    "prior_30": 155393,
    "commodity": "electricity",
    "change_pct": null
   },
   {
    "unit": "gal",
    "last_30": 128590,
    "prior_30": 21877,
    "commodity": "water",
    "change_pct": null
   }
  ],
  "sites": [
   {
    "id": "28a72a88-d941-4beb-88ac-8121fdf5ccb2",
    "eui": 39.9,
    "name": "Main building",
    "open": 3,
    "label": "Founders High (demo)",
    "worst": 67,
    "kwh_30": 297909,
    "at_risk": 4936,
    "cost_12m": 350904,
    "floor_area": 310000,
    "cost_per_sqft": 1.13
   },
   {
    "id": "e77062cc-bff1-494e-9605-4d85ade8b593",
    "eui": 39.9,
    "name": "Main building",
    "open": 3,
    "label": "Riverbend Elementary (demo)",
    "worst": 62,
    "kwh_30": 75062,
    "at_risk": 5851,
    "cost_12m": 95439,
    "floor_area": 78000,
    "cost_per_sqft": 1.22
   },
   {
    "id": "8a9a7225-ac38-4d92-873d-56e5cafdfbb9",
    "eui": 45.9,
    "name": "Main building",
    "open": 3,
    "label": "Oak Park Middle (demo)",
    "worst": 56,
    "kwh_30": 150350,
    "at_risk": 6374,
    "cost_12m": 152648,
    "floor_area": 136000,
    "cost_per_sqft": 1.12
   },
   {
    "id": "d5ff8f0c-8451-4604-ad2b-e77244e1b735",
    "eui": 39.8,
    "name": "Main building",
    "open": 2,
    "label": "Cypress Creek Elementary (demo)",
    "worst": 45,
    "kwh_30": 71019,
    "at_risk": 1064,
    "cost_12m": 83549,
    "floor_area": 74000,
    "cost_per_sqft": 1.13
   },
   {
    "id": "6b1ba88a-7dac-4f43-97a9-16b64db18835",
    "eui": 33.7,
    "name": "Main building",
    "open": 2,
    "label": "Pecan Grove Elementary (demo)",
    "worst": 27,
    "kwh_30": 65665,
    "at_risk": 920,
    "cost_12m": 81554,
    "floor_area": 81000,
    "cost_per_sqft": 1.01
   },
   {
    "id": "4ee6fea0-3b0e-446f-a9bf-a823381e242f",
    "eui": 37.4,
    "name": "Main building",
    "open": 1,
    "label": "Lakeview Middle (demo)",
    "worst": 4,
    "kwh_30": 127897,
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
    "id": "d8f63c83-881b-4458-93fb-b214a47eba9c",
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
    "meter_id": "3d463f19-b971-491c-a044-b071b34b9919",
    "priority": 67,
    "severity": "High",
    "equipment": null,
    "confidence": 0.9,
    "first_seen": "2026-12-07T10:15:14.122958+00:00",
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
    "id": "745b8e25-d91a-41af-ab12-e0bc65ff6d71",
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
    "meter_id": "c496955e-296e-4e7d-bf87-155b95ef81fd",
    "priority": 62,
    "severity": "High",
    "equipment": null,
    "confidence": 0.75,
    "first_seen": "2026-12-07T10:15:14.122958+00:00",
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
    "id": "7e891dcd-ebab-41bb-9743-8ced9318897b",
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
    "meter_id": "c496955e-296e-4e7d-bf87-155b95ef81fd",
    "priority": 56,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.8,
    "first_seen": "2026-12-07T10:15:14.122958+00:00",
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
    "id": "4194b329-f016-4a8c-a947-9a4e92fb73ff",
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
    "meter_id": "bf0c697b-1603-474b-9c25-7c28e8f29aa5",
    "priority": 56,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.8,
    "first_seen": "2026-12-07T10:15:14.122958+00:00",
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
    "id": "11dc5ddf-2221-4a52-9be8-c88ec0d7798c",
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
    "first_seen": "2026-12-07T10:15:14.122958+00:00",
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
    "id": "14ff8fa0-fdab-4d46-8907-fe07ab76746e",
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
    "meter_id": "1b45a616-2986-4756-b887-0527b59296d7",
    "priority": 45,
    "severity": "High",
    "equipment": null,
    "confidence": 0.9,
    "first_seen": "2026-12-07T10:15:14.122958+00:00",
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
    "id": "5a0e035f-4b62-4843-98e4-3d6102c926e8",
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
    "meter_id": "bf0c697b-1603-474b-9c25-7c28e8f29aa5",
    "priority": 40,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.7,
    "first_seen": "2026-12-07T10:15:14.122958+00:00",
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
    "id": "da318ee3-8b62-4ed6-81e5-fa3be2a11b10",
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
    "first_seen": "2026-12-07T10:15:14.122958+00:00",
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
    "id": "bb984f89-9285-4ce6-b906-a6ca64596079",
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
    "meter_id": "98797fa4-2e45-4a17-ae13-c09b12cf0d2c",
    "priority": 27,
    "severity": "High",
    "equipment": null,
    "confidence": 0.9,
    "first_seen": "2026-12-07T10:15:14.122958+00:00",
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
    "id": "9dfa7791-6e26-483b-90f7-541dce2cdf9b",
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
    "first_seen": "2026-12-07T10:15:14.122958+00:00",
    "assigned_to": null,
    "description": "Between 22:00 and 4:00 over the last three nights this rooftop unit was running in 72 of 72 readings. It drew about 14.9 kW.",
    "equipment_id": "a2337f1d-d6aa-42a5-ac93-f31a9d4c8ad7",
    "likely_cause": "An override left in hand, a schedule that was never set, or a failed occupancy sensor.",
    "needs_approval": true,
    "est_monthly_cost": 296,
    "agent_can_resolve": false,
    "recommended_action": "Check the unit's schedule and overrides at the controller. Releasing an override is done there, by a person."
   },
   {
    "id": "5fd2e7fb-8f52-4399-a0ac-5a17284b7f82",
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
    "first_seen": "2026-12-07T10:15:14.122958+00:00",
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
    "id": "d8f847e1-69a5-483a-996b-5cc5154cf6c3",
    "kind": "simultaneous_heat_cool",
    "site": "Cypress Creek Elementary (demo)",
    "meter": null,
    "title": "AHU-1 (demo) at Cypress Creek Elementary (demo) is heating and cooling at once",
    "sample": true,
    "status": "Open",
    "evidence": {
     "note": "No dollar figure: the energy wasted depends on valve sizes and plant efficiency, which are not on file.",
     "readings": 95,
     "both_open_readings": 95
    },
    "meter_id": null,
    "priority": 19,
    "severity": "High",
    "equipment": "AHU-1 (demo)",
    "confidence": 0.8,
    "first_seen": "2026-12-07T10:15:14.122958+00:00",
    "assigned_to": null,
    "description": "In 95 of the last 95 readings both the heating and the cooling were more than 10% open.",
    "equipment_id": "b0f76fd2-f3d3-4a73-b5aa-b1033063096e",
    "likely_cause": "A leaking or stuck valve, sensors that disagree, or control loops fighting each other.",
    "needs_approval": true,
    "est_monthly_cost": null,
    "agent_can_resolve": false,
    "recommended_action": "Send a controls technician. This usually needs a valve or a tuning fix, not a schedule change."
   },
   {
    "id": "d09dbed7-886b-4dee-8fe8-03f6fb7f37f2",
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
    "meter_id": "3d463f19-b971-491c-a044-b071b34b9919",
    "priority": 17,
    "severity": "Medium",
    "equipment": null,
    "confidence": 1,
    "first_seen": "2026-12-07T10:15:14.122958+00:00",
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
    "id": "75e274dd-84ae-43c7-b018-efe16b56b126",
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
    "first_seen": "2026-12-07T10:15:14.122958+00:00",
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
    "id": "17bcd20d-4841-4150-878f-830a495d86bc",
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
    "first_seen": "2026-12-07T10:15:14.122958+00:00",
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
    "id": "8c2d4136-2db6-47c7-9d6a-9dabf541d2e7",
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
    "first_seen": "2026-12-07T10:15:14.122958+00:00",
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
    "id": "52d9df18-2ad7-4f27-9c01-272a52c8da21",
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
    "first_seen": "2026-12-07T10:15:14.122958+00:00",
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
    "id": "6eaf5445-f51b-490d-962d-a3de2d0798e7",
    "kind": "missing_data",
    "site": "Lakeview Middle (demo)",
    "meter": "E-LMS",
    "title": "No data from meter E-LMS for 20 hours",
    "sample": true,
    "status": "Open",
    "evidence": {
     "hours_silent": 20,
     "last_reading": "2026-12-06T08:00:00-06:00"
    },
    "meter_id": "8e9f03e9-e223-4b44-9efb-9be2d6cc56bd",
    "priority": 4,
    "severity": "Low",
    "equipment": null,
    "confidence": 0.95,
    "first_seen": "2026-12-07T10:15:14.122958+00:00",
    "assigned_to": null,
    "description": "The last reading from meter E-LMS (Main electric service) arrived Dec 6 at 08:00 AM. Everything after that is missing, and nothing has been filled in.",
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
    "id": "135de48f-5f39-4d40-8952-e411b758dc41",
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
    "id": "902969d0-bd5e-4136-98c4-c751d2fd1697",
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
    "id": "98eccc7b-2343-4085-8ddb-b31cb1343030",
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
    "id": "54418e39-646c-441e-aca5-b0392c2a0ff1",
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
    "id": "63475a1e-afc5-47fb-94c0-b871e72e9767",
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
    "id": "d4c956a1-d531-464d-9c82-13b0ec54820b",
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
    "id": "b7b2e51c-632a-4dc6-a4d6-c8245a306fba",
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
    "id": "4ac7b0bb-f05f-46cf-8f1e-953219a15307",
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
    "id": "d0096864-402f-457e-9987-504e977f5dfa",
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
    "id": "b67a2f2d-ef01-4b66-b8c3-31c34048796a",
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
    "id": "915bc474-4707-4285-9fd9-68f4fa7a4523",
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
    "id": "e85360c8-8fd3-4658-a8d9-1ba7a15d0db9",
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
    "id": "25b6d735-ba84-4057-a80e-ba74543e436b",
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
    "id": "b86a86cc-3bc2-419d-bf58-f8721cc9082f",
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
    "id": "f9537026-ade6-4cd3-bc61-2c1e8fed70a1",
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
    "id": "d8149bb4-a152-4968-b83a-7a8d8df261f2",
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
    "id": "2b343d7e-9151-46ff-bfc0-07c3a0ea86c2",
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
    "id": "ad4549fd-dfe8-4c4b-a86f-34a2128f4fa2",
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
    "id": "f7ffafe4-fa05-4be4-aa3c-308e53500993",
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
    "id": "32e17e15-6ce1-4cf0-aa27-5296952ad6d7",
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
    "id": "224c6730-fdff-475f-a04b-09759aadb1e5",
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
    "id": "86c0d604-4b3c-48e8-b46e-31db07518889",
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
    "id": "867a1145-81e1-4652-b458-3ddf1be04107",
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
    "id": "c08fc510-8374-4dc1-ba68-a6c598c2212b",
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
    "id": "0ad12a7a-a74d-49e6-a4ef-d93ac2f301b8",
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
    "id": "42cc0242-fccd-4377-a2d5-53c2ad8d2d85",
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
    "id": "713c364a-aea7-464d-8559-85dead9d0249",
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
    "id": "4ae82d36-b3c8-4744-9f89-99704e2e7001",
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
    "id": "9e7a08b1-014a-47f0-87c0-d70eb5dafc14",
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
    "id": "affe352e-9c4f-4ea4-869e-23fdfb425928",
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
    "id": "a1b42dcd-0d62-4abb-b212-8d696a71a26c",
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
    "id": "b5ab001d-27a5-42b4-8df5-891544c48627",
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
    "id": "34e77f1b-7f00-4713-922a-58c0ac2b7a73",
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
    "id": "1fbd2494-60f7-4949-aa12-4f11da741782",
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
    "id": "a3b4bff2-dae9-4ee2-a2b6-6661adb7c0d7",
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
    "id": "ef3825a3-b01b-4d5a-a31c-67602f9910a9",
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
    "id": "42971fcb-006d-4def-b1d8-ab7635c2bafe",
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
    "id": "fe08ec81-8392-4568-bdad-07356a29ed6a",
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
    "id": "0307542d-ed33-4b75-b689-4a6de7fc17c7",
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
    "id": "97c19f1c-8ea7-4cc2-b1c6-eb3c429c3439",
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
    "id": "d0e1ce9e-7efb-4fa8-acee-6ab0914b7c49",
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
    "id": "9131f5c4-7cd2-4ccb-904c-987091a5a6c6",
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
    "id": "2f097ba1-2fb3-40cd-93db-10d6337a34ad",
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
    "id": "99af8f2d-5145-4de0-b08d-476720bf3139",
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
    "id": "f2c1b1a6-3b5b-4203-ab7b-d5bf5ba61600",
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
    "id": "59e996e7-628d-4b26-9084-f98369793b96",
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
    "id": "8f32fba8-5d44-4576-8867-c35705eb5fbb",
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
    "id": "b729e3b7-8389-4a81-a452-20fad8d4ce34",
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
    "id": "d5ff8f0c-8451-4604-ad2b-e77244e1b735",
    "name": "Main building",
    "campus": "Cypress Creek Elementary (demo)",
    "students": 540,
    "floor_area": 74000,
    "year_built": 1987,
    "location_key": "CCE"
   },
   {
    "id": "28a72a88-d941-4beb-88ac-8121fdf5ccb2",
    "name": "Main building",
    "campus": "Founders High (demo)",
    "students": 2400,
    "floor_area": 310000,
    "year_built": 2012,
    "location_key": "FHS"
   },
   {
    "id": "4ee6fea0-3b0e-446f-a9bf-a823381e242f",
    "name": "Main building",
    "campus": "Lakeview Middle (demo)",
    "students": 980,
    "floor_area": 142000,
    "year_built": 2006,
    "location_key": "LMS"
   },
   {
    "id": "8a9a7225-ac38-4d92-873d-56e5cafdfbb9",
    "name": "Main building",
    "campus": "Oak Park Middle (demo)",
    "students": 890,
    "floor_area": 136000,
    "year_built": 2001,
    "location_key": "OPM"
   },
   {
    "id": "6b1ba88a-7dac-4f43-97a9-16b64db18835",
    "name": "Main building",
    "campus": "Pecan Grove Elementary (demo)",
    "students": 650,
    "floor_area": 81000,
    "year_built": 2016,
    "location_key": "PGE"
   },
   {
    "id": "e77062cc-bff1-494e-9605-4d85ade8b593",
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
    "id": "559b828e-379a-4dc7-862b-ee9d35377746",
    "rate": 0.009,
    "meters": [
     {
      "id": "98797fa4-2e45-4a17-ae13-c09b12cf0d2c",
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
      "last_reading": "2026-12-07T09:00:00+00:00",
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
    "id": "819291b1-992d-4c99-a9f6-578a2d7cda83",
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
    "id": "522dcd16-a32c-4b63-978c-076193606b65",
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
    "id": "88914aa2-2dc3-473c-a2a4-327414a6febc",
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
    "id": "413e0341-28a1-420a-86fb-bd237a3e4500",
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
    "id": "5b56c1d4-94b4-445e-9a66-ce8714c29cd8",
    "rate": 0.11,
    "meters": [
     {
      "id": "1b45a616-2986-4756-b887-0527b59296d7",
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
      "last_reading": "2026-12-07T09:00:00+00:00",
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
    "id": "dfea4e27-f860-4066-8d8a-3296410e2064",
    "rate": 0.11,
    "meters": [
     {
      "id": "3d463f19-b971-491c-a044-b071b34b9919",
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
      "last_reading": "2026-12-07T09:00:00+00:00",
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
    "id": "28ca0535-d721-44e1-832e-7089752e5a16",
    "rate": 0.11,
    "meters": [
     {
      "id": "8e9f03e9-e223-4b44-9efb-9be2d6cc56bd",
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
      "last_reading": "2026-12-06T14:00:00+00:00",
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
    "id": "c7b96ad1-662a-4e43-a077-cd60c3d3d2e8",
    "rate": 0.11,
    "meters": [
     {
      "id": "bf0c697b-1603-474b-9c25-7c28e8f29aa5",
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
      "last_reading": "2026-12-07T09:00:00+00:00",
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
    "id": "8b099e08-4005-4c77-9d0d-bcb39cd68194",
    "rate": 0.11,
    "meters": [
     {
      "id": "76bca927-e5a5-4ad2-a5fc-8b085a8d3db6",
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
      "last_reading": "2026-12-07T09:00:00+00:00",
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
    "id": "a5acf262-b070-42fa-bde1-de76849883b1",
    "rate": 0.1137,
    "meters": [
     {
      "id": "c496955e-296e-4e7d-bf87-155b95ef81fd",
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
      "last_reading": "2026-12-07T09:00:00+00:00",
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
    "id": "580ae40b-4fc5-477c-8cbb-5fa072a55db5",
    "name": "Demo City Water (demo)",
    "phone": null,
    "vendor_key": null,
    "commodities": [
     "water"
    ]
   },
   {
    "id": "7921fcef-f6ee-44e8-a0b9-09113a286fa8",
    "name": "Lone Star Gas (demo)",
    "phone": null,
    "vendor_key": null,
    "commodities": [
     "natural_gas"
    ]
   },
   {
    "id": "3949ff13-5118-4372-9004-c35b8a99e512",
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
    "id": "135de48f-5f39-4d40-8952-e411b758dc41",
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
    "id": "902969d0-bd5e-4136-98c4-c751d2fd1697",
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
    "id": "98eccc7b-2343-4085-8ddb-b31cb1343030",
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
    "id": "54418e39-646c-441e-aca5-b0392c2a0ff1",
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
    "id": "63475a1e-afc5-47fb-94c0-b871e72e9767",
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
    "id": "d4c956a1-d531-464d-9c82-13b0ec54820b",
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
    "id": "b7b2e51c-632a-4dc6-a4d6-c8245a306fba",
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
    "id": "4ac7b0bb-f05f-46cf-8f1e-953219a15307",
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
    "id": "d0096864-402f-457e-9987-504e977f5dfa",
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
    "id": "b67a2f2d-ef01-4b66-b8c3-31c34048796a",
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
    "id": "915bc474-4707-4285-9fd9-68f4fa7a4523",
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
    "id": "e85360c8-8fd3-4658-a8d9-1ba7a15d0db9",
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
    "id": "25b6d735-ba84-4057-a80e-ba74543e436b",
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
    "id": "b86a86cc-3bc2-419d-bf58-f8721cc9082f",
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
    "id": "f9537026-ade6-4cd3-bc61-2c1e8fed70a1",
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
    "id": "d8149bb4-a152-4968-b83a-7a8d8df261f2",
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
    "id": "2b343d7e-9151-46ff-bfc0-07c3a0ea86c2",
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
    "id": "ad4549fd-dfe8-4c4b-a86f-34a2128f4fa2",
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
    "id": "f7ffafe4-fa05-4be4-aa3c-308e53500993",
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
    "id": "32e17e15-6ce1-4cf0-aa27-5296952ad6d7",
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
    "id": "224c6730-fdff-475f-a04b-09759aadb1e5",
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
    "id": "86c0d604-4b3c-48e8-b46e-31db07518889",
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
    "id": "867a1145-81e1-4652-b458-3ddf1be04107",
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
    "id": "c08fc510-8374-4dc1-ba68-a6c598c2212b",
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
    "id": "0ad12a7a-a74d-49e6-a4ef-d93ac2f301b8",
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
    "id": "42cc0242-fccd-4377-a2d5-53c2ad8d2d85",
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
    "id": "713c364a-aea7-464d-8559-85dead9d0249",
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
    "id": "4ae82d36-b3c8-4744-9f89-99704e2e7001",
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
    "id": "9e7a08b1-014a-47f0-87c0-d70eb5dafc14",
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
    "id": "affe352e-9c4f-4ea4-869e-23fdfb425928",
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
    "id": "a1b42dcd-0d62-4abb-b212-8d696a71a26c",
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
    "id": "b5ab001d-27a5-42b4-8df5-891544c48627",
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
    "id": "34e77f1b-7f00-4713-922a-58c0ac2b7a73",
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
    "id": "1fbd2494-60f7-4949-aa12-4f11da741782",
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
    "id": "a3b4bff2-dae9-4ee2-a2b6-6661adb7c0d7",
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
    "id": "ef3825a3-b01b-4d5a-a31c-67602f9910a9",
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
    "id": "42971fcb-006d-4def-b1d8-ab7635c2bafe",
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
    "id": "fe08ec81-8392-4568-bdad-07356a29ed6a",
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
    "id": "0307542d-ed33-4b75-b689-4a6de7fc17c7",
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
    "id": "97c19f1c-8ea7-4cc2-b1c6-eb3c429c3439",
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
    "id": "d0e1ce9e-7efb-4fa8-acee-6ab0914b7c49",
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
    "id": "9131f5c4-7cd2-4ccb-904c-987091a5a6c6",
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
    "id": "2f097ba1-2fb3-40cd-93db-10d6337a34ad",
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
    "id": "99af8f2d-5145-4de0-b08d-476720bf3139",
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
    "id": "f2c1b1a6-3b5b-4203-ab7b-d5bf5ba61600",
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
    "id": "59e996e7-628d-4b26-9084-f98369793b96",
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
    "id": "8f32fba8-5d44-4576-8867-c35705eb5fbb",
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
    "id": "b729e3b7-8389-4a81-a452-20fad8d4ce34",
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
    "id": "a480b54e-6191-49b1-bf58-f4a9772c6705",
    "source": "upload",
    "document": "Texas Gridline bill, Oak Park Middle (demo).pdf",
    "proposed": {},
    "file_name": "Texas Gridline bill, Oak Park Middle (demo).pdf",
    "proposed_by": null,
    "received_at": "2026-12-06T10:15:14.122958+00:00",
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
    "id": "d5ff8f0c-8451-4604-ad2b-e77244e1b735",
    "name": "Main building",
    "label": "Cypress Creek Elementary (demo)",
    "location_key": "CCE"
   },
   {
    "id": "28a72a88-d941-4beb-88ac-8121fdf5ccb2",
    "name": "Main building",
    "label": "Founders High (demo)",
    "location_key": "FHS"
   },
   {
    "id": "4ee6fea0-3b0e-446f-a9bf-a823381e242f",
    "name": "Main building",
    "label": "Lakeview Middle (demo)",
    "location_key": "LMS"
   },
   {
    "id": "8a9a7225-ac38-4d92-873d-56e5cafdfbb9",
    "name": "Main building",
    "label": "Oak Park Middle (demo)",
    "location_key": "OPM"
   },
   {
    "id": "6b1ba88a-7dac-4f43-97a9-16b64db18835",
    "name": "Main building",
    "label": "Pecan Grove Elementary (demo)",
    "location_key": "PGE"
   },
   {
    "id": "e77062cc-bff1-494e-9605-4d85ade8b593",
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
    "at": "2026-12-07T10:15:14.122958+00:00",
    "id": "cb69efc9-3e45-4180-b45b-f4cc5a783749",
    "name": "Lakeview AHU-2 fan status (demo)",
    "unit": "on/off",
    "value": 1,
    "sample": true,
    "address": "sim/lms/ahu2/run",
    "connection": "Demo simulator"
   },
   {
    "at": "2026-12-07T10:15:14.122958+00:00",
    "id": "b420b735-8e6f-417a-83ce-704bf0a237bc",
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
    "id": "b0f76fd2-f3d3-4a73-b5aa-b1033063096e",
    "name": "AHU-1 (demo)",
    "open": 1,
    "site": "Cypress Creek Elementary (demo)",
    "type": "Air handling unit",
    "asset": null,
    "under": null,
    "points": [
     {
      "at": "2026-12-07T10:00:00+00:00",
      "id": "fd6a3e8b-9e42-4ec2-99af-8c381ef78ba8",
      "name": "AHU-1 (demo) run status",
      "role": "Running (on or off)",
      "unit": "on/off",
      "value": 0,
      "writable_at_source": false
     },
     {
      "at": "2026-12-07T10:00:00+00:00",
      "id": "ca39e777-82d5-495f-998a-6d7b5af96358",
      "name": "AHU-1 (demo) supply air temp",
      "role": "Supply air temperature",
      "unit": "degF",
      "value": 59.9,
      "writable_at_source": false
     },
     {
      "at": "2026-12-07T10:00:00+00:00",
      "id": "72bda9f2-878f-48b1-b0bb-ced8afcc6e72",
      "name": "AHU-1 (demo) heating valve",
      "role": "Heating valve or stage (%)",
      "unit": "%",
      "value": 35,
      "writable_at_source": false
     },
     {
      "at": "2026-12-07T10:00:00+00:00",
      "id": "8dfe98cd-6100-4e61-b9dc-3fe3e75df7b7",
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
    "id": "a2337f1d-d6aa-42a5-ac93-f31a9d4c8ad7",
    "name": "RTU-1 (demo)",
    "open": 1,
    "site": "Founders High (demo)",
    "type": "Rooftop unit",
    "asset": null,
    "under": null,
    "points": [
     {
      "at": "2026-12-07T10:00:00+00:00",
      "id": "8c88bdf3-aa9a-4030-8f14-7515b9e721e2",
      "name": "RTU-1 (demo) run status",
      "role": "Running (on or off)",
      "unit": "on/off",
      "value": 1,
      "writable_at_source": false
     },
     {
      "at": "2026-12-07T10:00:00+00:00",
      "id": "915b7031-f9fe-4c02-a8a5-ce6d15098d64",
      "name": "RTU-1 (demo) zone temp",
      "role": "Room temperature",
      "unit": "degF",
      "value": 76.8,
      "writable_at_source": false
     },
     {
      "at": "2026-12-07T10:00:00+00:00",
      "id": "7e87b831-b8ba-44e4-a3ac-ae7466c3baa5",
      "name": "RTU-1 (demo) zone setpoint",
      "role": "Room temperature setpoint",
      "unit": "degF",
      "value": 72,
      "writable_at_source": false
     },
     {
      "at": "2026-12-07T10:00:00+00:00",
      "id": "15ef9c10-545b-4838-89b2-108beb7ca3cd",
      "name": "RTU-1 (demo) power kw",
      "role": "Power (kW)",
      "unit": "kW",
      "value": 15.9,
      "writable_at_source": false
     }
    ],
    "sample": true,
    "serves": "Gym"
   },
   {
    "id": "b9566347-325a-4a16-841e-b4e80a4187e2",
    "name": "RTU-3 (demo)",
    "open": 0,
    "site": "Riverbend Elementary (demo)",
    "type": "Rooftop unit",
    "asset": null,
    "under": null,
    "points": [
     {
      "at": "2026-12-07T10:00:00+00:00",
      "id": "b11fe302-b73f-45ec-9387-5f27fcf8d52b",
      "name": "RTU-3 (demo) run status",
      "role": "Running (on or off)",
      "unit": "on/off",
      "value": 0,
      "writable_at_source": false
     },
     {
      "at": "2026-12-07T10:00:00+00:00",
      "id": "7bc021e3-ead9-4fd0-befb-7adec553fff0",
      "name": "RTU-3 (demo) zone temp",
      "role": "Room temperature",
      "unit": "degF",
      "value": 76.2,
      "writable_at_source": false
     },
     {
      "at": "2026-12-07T10:00:00+00:00",
      "id": "24093b4b-2c3a-4322-8dbd-8daff1850fec",
      "name": "RTU-3 (demo) zone setpoint",
      "role": "Room temperature setpoint",
      "unit": "degF",
      "value": 72,
      "writable_at_source": false
     },
     {
      "at": "2026-12-07T10:00:00+00:00",
      "id": "ad2acb8a-7c51-4980-823a-e00dcc02508d",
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
    "id": "d5fd1ac9-3376-4266-9890-bc012fb8a967",
    "name": "Demo simulator",
    "points": 14,
    "sample": true,
    "status": "Connected",
    "address": null,
    "enabled": true,
    "gateway": null,
    "last_ok": "2026-12-07T10:15:14.122958+00:00",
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
    "t": "2026-12-06T10:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-06T11:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-06T12:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-06T13:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-06T14:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-06T15:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-06T16:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-06T17:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-06T18:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-06T19:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-06T20:00:00+00:00",
    "v": 0
   },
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
   }
  ],
  "meter": "AHU-1 (demo) run status",
  "sample": true,
  "allowed": true
 },
 "energy_budget_overview": {
  "sites": [
   {
    "id": "e77062cc-bff1-494e-9605-4d85ade8b593",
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
    "id": "8a9a7225-ac38-4d92-873d-56e5cafdfbb9",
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
    "id": "d5ff8f0c-8451-4604-ad2b-e77244e1b735",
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
    "id": "28a72a88-d941-4beb-88ac-8121fdf5ccb2",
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
    "id": "4ee6fea0-3b0e-446f-a9bf-a823381e242f",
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
    "id": "6b1ba88a-7dac-4f43-97a9-16b64db18835",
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
   },
   {
    "t": "2026-12-05T15:00:00+00:00",
    "v": 210
   },
   {
    "t": "2026-12-05T16:00:00+00:00",
    "v": 205.8
   },
   {
    "t": "2026-12-05T17:00:00+00:00",
    "v": 218.4
   },
   {
    "t": "2026-12-05T18:00:00+00:00",
    "v": 207.9
   },
   {
    "t": "2026-12-05T19:00:00+00:00",
    "v": 197.4
   },
   {
    "t": "2026-12-05T20:00:00+00:00",
    "v": 210
   },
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
   }
  ],
  "meter": "E-FHS",
  "sample": true,
  "allowed": true
 }
};
