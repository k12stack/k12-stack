// Recorded by scripts/energy-fixtures.mjs from the demo district. Do not edit by hand.
export const ENERGY = {
 "energy_command_center": {
  "use": [
   {
    "unit": "kWh",
    "last_30": 803698,
    "prior_30": 139846,
    "commodity": "electricity",
    "change_pct": null
   },
   {
    "unit": "gal",
    "last_30": 135775,
    "prior_30": 17833,
    "commodity": "water",
    "change_pct": null
   }
  ],
  "sites": [
   {
    "id": "932c59bd-f4eb-4752-b532-52bb16ff8f48",
    "eui": 40.9,
    "name": "Main building",
    "open": 3,
    "label": "Founders High (demo)",
    "worst": 67,
    "kwh_30": 305273,
    "at_risk": 4914,
    "cost_12m": 350149,
    "floor_area": 310000,
    "cost_per_sqft": 1.13
   },
   {
    "id": "a8f3b2ba-09ed-40fd-ae62-ea080bfce52d",
    "eui": 40.9,
    "name": "Main building",
    "open": 3,
    "label": "Riverbend Elementary (demo)",
    "worst": 62,
    "kwh_30": 76923,
    "at_risk": 5567,
    "cost_12m": 95168,
    "floor_area": 78000,
    "cost_per_sqft": 1.22
   },
   {
    "id": "8a6833b7-2ee3-44a4-a2ab-6655bd434c5f",
    "eui": 45.9,
    "name": "Main building",
    "open": 3,
    "label": "Oak Park Middle (demo)",
    "worst": 56,
    "kwh_30": 150279,
    "at_risk": 6370,
    "cost_12m": 152617,
    "floor_area": 136000,
    "cost_per_sqft": 1.12
   },
   {
    "id": "e75dc4b1-34af-4695-850a-c01b8eea434d",
    "eui": 40.8,
    "name": "Main building",
    "open": 2,
    "label": "Cypress Creek Elementary (demo)",
    "worst": 45,
    "kwh_30": 72731,
    "at_risk": 1038,
    "cost_12m": 83368,
    "floor_area": 74000,
    "cost_per_sqft": 1.13
   },
   {
    "id": "9e6a402f-d64f-4967-b855-887bd51219ca",
    "eui": 34.5,
    "name": "Main building",
    "open": 2,
    "label": "Pecan Grove Elementary (demo)",
    "worst": 27,
    "kwh_30": 67337,
    "at_risk": 920,
    "cost_12m": 81382,
    "floor_area": 81000,
    "cost_per_sqft": 1
   },
   {
    "id": "c0c89445-a10c-479f-a47c-14c9f7b83a0e",
    "eui": 38.3,
    "name": "Main building",
    "open": 1,
    "label": "Lakeview Middle (demo)",
    "worst": 4,
    "kwh_30": 131156,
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
    "id": "7f5be039-ab09-4674-80b6-59231da63970",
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
    "meter_id": "381393de-9f1e-4f9f-99ff-fbaf3fffa828",
    "priority": 67,
    "severity": "High",
    "equipment": null,
    "confidence": 0.9,
    "first_seen": "2026-12-05T22:54:53.420715+00:00",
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
    "id": "22605bc7-723a-45e2-ae19-c3040a8ef445",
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
    "meter_id": "7def9fc3-b28f-44b3-bb15-ce40825a671c",
    "priority": 62,
    "severity": "High",
    "equipment": null,
    "confidence": 0.75,
    "first_seen": "2026-12-05T22:54:53.420715+00:00",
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
    "id": "c91b759d-fa98-4eab-bdc2-559c31675268",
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
    "meter_id": "9699fa42-e01c-433b-9755-29fe4d331aee",
    "priority": 56,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.8,
    "first_seen": "2026-12-05T22:54:53.420715+00:00",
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
    "id": "4ca0f20e-712f-4e94-b00c-169c5fe77397",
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
    "meter_id": "7def9fc3-b28f-44b3-bb15-ce40825a671c",
    "priority": 56,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.8,
    "first_seen": "2026-12-05T22:54:53.420715+00:00",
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
    "id": "22e674d7-c383-412d-84c2-6fb9c22a7f9f",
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
    "first_seen": "2026-12-05T22:54:53.420715+00:00",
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
    "id": "2588c875-f4ad-454e-9c76-d82809254c15",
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
    "meter_id": "a6afbaa9-e50b-4d15-a40e-2634948586be",
    "priority": 45,
    "severity": "High",
    "equipment": null,
    "confidence": 0.9,
    "first_seen": "2026-12-05T22:54:53.420715+00:00",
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
    "id": "c20e04dd-d784-4a85-a005-0db5d4be8fc9",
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
    "first_seen": "2026-12-05T22:54:53.420715+00:00",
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
    "id": "259978e7-d027-4693-948d-86133e935ec9",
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
    "meter_id": "9699fa42-e01c-433b-9755-29fe4d331aee",
    "priority": 39,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.7,
    "first_seen": "2026-12-05T22:54:53.420715+00:00",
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
    "id": "39c9b418-a2a7-4ad9-8fb8-929ca122626e",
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
    "meter_id": "c5f815de-6190-44d5-8129-137375be8319",
    "priority": 27,
    "severity": "High",
    "equipment": null,
    "confidence": 0.9,
    "first_seen": "2026-12-05T22:54:53.420715+00:00",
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
    "id": "dc6b7b3a-6b41-40c9-aa5b-86359a49cf7d",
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
    "first_seen": "2026-12-05T22:54:53.420715+00:00",
    "assigned_to": null,
    "description": "Between 22:00 and 4:00 over the last three nights this rooftop unit was running in 72 of 72 readings. It drew about 15.1 kW.",
    "equipment_id": "1ec5d092-5a08-41ca-b0d5-e74e43f6471e",
    "likely_cause": "An override left in hand, a schedule that was never set, or a failed occupancy sensor.",
    "needs_approval": true,
    "est_monthly_cost": 300,
    "agent_can_resolve": false,
    "recommended_action": "Check the unit's schedule and overrides at the controller. Releasing an override is done there, by a person."
   },
   {
    "id": "f4d89510-4763-41cf-ad03-208dc18dfed5",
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
    "first_seen": "2026-12-05T22:54:53.420715+00:00",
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
    "id": "30165afc-c476-4c41-8193-2242fb9288b5",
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
    "first_seen": "2026-12-05T22:54:53.420715+00:00",
    "assigned_to": null,
    "description": "In 93 of the last 93 readings both the heating and the cooling were more than 10% open.",
    "equipment_id": "1678e2fe-9e0b-4643-9399-9d09c8b7a622",
    "likely_cause": "A leaking or stuck valve, sensors that disagree, or control loops fighting each other.",
    "needs_approval": true,
    "est_monthly_cost": null,
    "agent_can_resolve": false,
    "recommended_action": "Send a controls technician. This usually needs a valve or a tuning fix, not a schedule change."
   },
   {
    "id": "d3d701fd-3b79-4922-bd92-0b84bbfffa52",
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
    "meter_id": "381393de-9f1e-4f9f-99ff-fbaf3fffa828",
    "priority": 17,
    "severity": "Medium",
    "equipment": null,
    "confidence": 1,
    "first_seen": "2026-12-05T22:54:53.420715+00:00",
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
    "id": "fbc0d6d6-60d8-4bcc-a0b9-523e60f8ceed",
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
    "first_seen": "2026-12-05T22:54:53.420715+00:00",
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
    "id": "368a8cfd-87b8-4c0c-aa4e-9e41ccf83367",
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
    "first_seen": "2026-12-05T22:54:53.420715+00:00",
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
    "id": "32420fe2-06ef-4f26-9e8a-60eaa08a7cd0",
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
    "first_seen": "2026-12-05T22:54:53.420715+00:00",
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
    "id": "7588ce89-44fd-46cd-8f42-50791e735dc8",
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
    "first_seen": "2026-12-05T22:54:53.420715+00:00",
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
    "id": "e1c13d64-aa8a-43fb-b7f7-26690ba99cc0",
    "kind": "missing_data",
    "site": "Lakeview Middle (demo)",
    "meter": "E-LMS",
    "title": "No data from meter E-LMS for 21 hours",
    "sample": true,
    "status": "Open",
    "evidence": {
     "hours_silent": 21,
     "last_reading": "2026-12-04T20:00:00-06:00"
    },
    "meter_id": "ae8792d9-e097-48a0-ae25-72c123f664ed",
    "priority": 4,
    "severity": "Low",
    "equipment": null,
    "confidence": 0.95,
    "first_seen": "2026-12-05T22:54:53.420715+00:00",
    "assigned_to": null,
    "description": "The last reading from meter E-LMS (Main electric service) arrived Dec 4 at 08:00 PM. Everything after that is missing, and nothing has been filled in.",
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
   "at": "2026-11-18T17:00:00+00:00",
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
    "id": "3637dd57-bc0d-4f31-aac1-bc6127d23ef8",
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
    "id": "df3d663b-ffeb-4582-8287-d620c76632dc",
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
    "id": "b863599d-1f1c-4adc-9edd-a003e2d172dd",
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
    "id": "45ba01db-9b5a-4522-9576-33bc7762b821",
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
    "id": "418519df-7107-426f-8648-1338a424173b",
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
    "id": "ec4cfdc8-781d-4500-bc44-3b3b61db7dba",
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
    "id": "014139be-f5c3-4a35-9de4-df2369fdb6f4",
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
    "id": "cf930589-5b96-4194-813b-686e12803f42",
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
    "id": "eeff7687-9cb1-4e62-8252-a18ec0aeb91a",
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
    "id": "894bdcf5-4dac-4e41-8968-d4a81a342ffc",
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
    "id": "031a10bb-7a6f-47c4-af4d-d644561fd8d5",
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
    "id": "2d9810dc-b54b-4fc0-a4cc-d9ed4d69f4ce",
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
    "id": "5d7aa394-e447-403e-a696-f578d2575a6e",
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
    "id": "54b2b738-42de-4afa-b8a9-24e454554765",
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
    "id": "0bc76ed7-9770-4340-9197-2d7b545cfb23",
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
    "id": "90c40c32-9ab9-4063-a266-c204953a89bd",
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
    "id": "228ddefd-4792-450e-a515-6c3d0c0485c6",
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
    "id": "ed3c0936-8404-49dd-9c1d-eb1483003291",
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
    "id": "e4a9b5f4-df78-444e-acb8-b5305e0b84f5",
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
    "id": "62e344dd-5f60-4c81-a523-94b542938f0b",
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
    "id": "0e541db0-5e6d-464b-8036-25eb82ab9a16",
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
    "id": "f4a7dcaf-559c-4c0d-b4d6-d775e5a14680",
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
    "id": "4f9451ed-954b-4a18-bc5c-eec7a7099cf7",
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
    "id": "18f1aeca-aa75-4ddb-b5c6-e6f5c28154e6",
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
    "id": "85793fe3-a7d6-47d9-82cd-461c4a078aed",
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
    "id": "7e01bdae-c2b3-4b79-8ce6-53f17869b904",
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
    "id": "6ddbc525-f226-423a-a49b-bb356506eae8",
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
    "id": "a8ed5d3a-9dfd-4a2f-98d7-d6a6908b0a04",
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
    "id": "a4f70550-86f2-408a-a76f-9beaae2be66a",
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
    "id": "6efb0e1d-03d0-40f5-8e3e-143c6f41cba2",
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
    "id": "708677ee-a81b-4f0a-99ad-f3221bebbc90",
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
    "id": "5b60f207-9295-486d-b6ff-79764a891c4a",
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
    "id": "317e362e-8286-4e3d-814c-ddcb3ca2640f",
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
    "id": "ca24aaa1-69bb-4c70-ac76-198576e2eba5",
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
    "id": "8e5bbf50-46be-4235-abb6-f4cf772a3120",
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
    "id": "c94dbecd-a5f0-4bac-a055-235fe00a352d",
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
    "id": "841dab24-e497-47c5-83ee-524c1f81fb40",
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
    "id": "170d29f8-bfe2-43c3-9759-851466018fef",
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
    "id": "c255374a-0ca0-47b0-bf89-2d42baf255c1",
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
    "id": "fc6b568d-8be3-49c7-8054-38460c7e91bc",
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
    "id": "90dec4bb-796e-4e62-9234-b341c75f83b3",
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
    "id": "8c48e344-ccc5-4463-82a9-de026ffde4bf",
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
    "id": "dad671e0-c29c-4c2d-b0e7-53ec49263dff",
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
    "id": "c1b26326-94b9-4ac3-8691-daaeef4863c5",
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
    "id": "b2018ef1-8023-4571-baf3-84abdb257522",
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
    "id": "def7fd75-a423-44fc-9072-8ead7084091f",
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
    "id": "bf309215-0cc1-4ecd-b014-2d9df217082f",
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
    "id": "19df9e8b-64b8-4196-9cd3-b8f3ccb07f54",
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
    "id": "e75dc4b1-34af-4695-850a-c01b8eea434d",
    "name": "Main building",
    "campus": "Cypress Creek Elementary (demo)",
    "students": 540,
    "floor_area": 74000,
    "year_built": 1987,
    "location_key": "CCE"
   },
   {
    "id": "932c59bd-f4eb-4752-b532-52bb16ff8f48",
    "name": "Main building",
    "campus": "Founders High (demo)",
    "students": 2400,
    "floor_area": 310000,
    "year_built": 2012,
    "location_key": "FHS"
   },
   {
    "id": "c0c89445-a10c-479f-a47c-14c9f7b83a0e",
    "name": "Main building",
    "campus": "Lakeview Middle (demo)",
    "students": 980,
    "floor_area": 142000,
    "year_built": 2006,
    "location_key": "LMS"
   },
   {
    "id": "8a6833b7-2ee3-44a4-a2ab-6655bd434c5f",
    "name": "Main building",
    "campus": "Oak Park Middle (demo)",
    "students": 890,
    "floor_area": 136000,
    "year_built": 2001,
    "location_key": "OPM"
   },
   {
    "id": "9e6a402f-d64f-4967-b855-887bd51219ca",
    "name": "Main building",
    "campus": "Pecan Grove Elementary (demo)",
    "students": 650,
    "floor_area": 81000,
    "year_built": 2016,
    "location_key": "PGE"
   },
   {
    "id": "a8f3b2ba-09ed-40fd-ae62-ea080bfce52d",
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
    "id": "0bfee03b-701f-4b9f-94c6-a5f21a7cc1f5",
    "rate": 0.009,
    "meters": [
     {
      "id": "c5f815de-6190-44d5-8129-137375be8319",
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
      "last_reading": "2026-12-05T21:00:00+00:00",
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
    "id": "80ac8ce7-51a0-4109-a52f-0ec7adab20de",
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
    "id": "d226a332-7d69-4dd4-b7a7-bd82e5dcba1a",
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
    "id": "337a1718-bed8-498b-8d3a-4e9a99a07186",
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
    "id": "912ea25b-46f8-432a-b7bd-54fbe7a7b2f3",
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
    "id": "b6e4e6f2-ca66-49a8-bbff-48b41c2c5c4e",
    "rate": 0.11,
    "meters": [
     {
      "id": "a6afbaa9-e50b-4d15-a40e-2634948586be",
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
      "last_reading": "2026-12-05T21:00:00+00:00",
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
    "id": "d4b38d2e-1480-4ffb-97fb-5cc17dd1ab28",
    "rate": 0.11,
    "meters": [
     {
      "id": "381393de-9f1e-4f9f-99ff-fbaf3fffa828",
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
      "last_reading": "2026-12-05T21:00:00+00:00",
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
    "id": "10e869f4-5a5c-4646-82b8-277bf947c2e7",
    "rate": 0.11,
    "meters": [
     {
      "id": "ae8792d9-e097-48a0-ae25-72c123f664ed",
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
      "last_reading": "2026-12-05T02:00:00+00:00",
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
    "id": "0ee58d67-ca90-4284-94b2-f0c54546bc55",
    "rate": 0.11,
    "meters": [
     {
      "id": "9699fa42-e01c-433b-9755-29fe4d331aee",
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
      "last_reading": "2026-12-05T21:00:00+00:00",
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
    "id": "857e355a-a612-4b43-8a6c-fbb397151bee",
    "rate": 0.11,
    "meters": [
     {
      "id": "f0a56f17-0746-435a-92cd-725b55de9a9b",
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
      "last_reading": "2026-12-05T21:00:00+00:00",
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
    "id": "8734a85d-126f-4bb0-a31c-3efa7bc7fc09",
    "rate": 0.1136,
    "meters": [
     {
      "id": "7def9fc3-b28f-44b3-bb15-ce40825a671c",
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
      "last_reading": "2026-12-05T21:00:00+00:00",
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
    "id": "e64a7e37-c79a-4978-b25e-a0e42e3fb20e",
    "name": "Demo City Water (demo)",
    "phone": null,
    "vendor_key": null,
    "commodities": [
     "water"
    ]
   },
   {
    "id": "ee06dd49-1702-4c82-93f6-f8642064b1d3",
    "name": "Lone Star Gas (demo)",
    "phone": null,
    "vendor_key": null,
    "commodities": [
     "natural_gas"
    ]
   },
   {
    "id": "818102f8-0b4c-4932-b371-e6eaf310ee77",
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
    "id": "3637dd57-bc0d-4f31-aac1-bc6127d23ef8",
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
    "id": "df3d663b-ffeb-4582-8287-d620c76632dc",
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
    "id": "b863599d-1f1c-4adc-9edd-a003e2d172dd",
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
    "id": "45ba01db-9b5a-4522-9576-33bc7762b821",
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
    "id": "418519df-7107-426f-8648-1338a424173b",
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
    "id": "ec4cfdc8-781d-4500-bc44-3b3b61db7dba",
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
    "id": "014139be-f5c3-4a35-9de4-df2369fdb6f4",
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
    "id": "cf930589-5b96-4194-813b-686e12803f42",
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
    "id": "eeff7687-9cb1-4e62-8252-a18ec0aeb91a",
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
    "id": "894bdcf5-4dac-4e41-8968-d4a81a342ffc",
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
    "id": "031a10bb-7a6f-47c4-af4d-d644561fd8d5",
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
    "id": "2d9810dc-b54b-4fc0-a4cc-d9ed4d69f4ce",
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
    "id": "5d7aa394-e447-403e-a696-f578d2575a6e",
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
    "id": "54b2b738-42de-4afa-b8a9-24e454554765",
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
    "id": "0bc76ed7-9770-4340-9197-2d7b545cfb23",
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
    "id": "90c40c32-9ab9-4063-a266-c204953a89bd",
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
    "id": "228ddefd-4792-450e-a515-6c3d0c0485c6",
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
    "id": "ed3c0936-8404-49dd-9c1d-eb1483003291",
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
    "id": "e4a9b5f4-df78-444e-acb8-b5305e0b84f5",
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
    "id": "62e344dd-5f60-4c81-a523-94b542938f0b",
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
    "id": "0e541db0-5e6d-464b-8036-25eb82ab9a16",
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
    "id": "f4a7dcaf-559c-4c0d-b4d6-d775e5a14680",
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
    "id": "4f9451ed-954b-4a18-bc5c-eec7a7099cf7",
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
    "id": "18f1aeca-aa75-4ddb-b5c6-e6f5c28154e6",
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
    "id": "85793fe3-a7d6-47d9-82cd-461c4a078aed",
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
    "id": "7e01bdae-c2b3-4b79-8ce6-53f17869b904",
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
    "id": "6ddbc525-f226-423a-a49b-bb356506eae8",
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
    "id": "a8ed5d3a-9dfd-4a2f-98d7-d6a6908b0a04",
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
    "id": "a4f70550-86f2-408a-a76f-9beaae2be66a",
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
    "id": "6efb0e1d-03d0-40f5-8e3e-143c6f41cba2",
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
    "id": "708677ee-a81b-4f0a-99ad-f3221bebbc90",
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
    "id": "5b60f207-9295-486d-b6ff-79764a891c4a",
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
    "id": "317e362e-8286-4e3d-814c-ddcb3ca2640f",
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
    "id": "ca24aaa1-69bb-4c70-ac76-198576e2eba5",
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
    "id": "8e5bbf50-46be-4235-abb6-f4cf772a3120",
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
    "id": "c94dbecd-a5f0-4bac-a055-235fe00a352d",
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
    "id": "841dab24-e497-47c5-83ee-524c1f81fb40",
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
    "id": "170d29f8-bfe2-43c3-9759-851466018fef",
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
    "id": "c255374a-0ca0-47b0-bf89-2d42baf255c1",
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
    "id": "fc6b568d-8be3-49c7-8054-38460c7e91bc",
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
    "id": "90dec4bb-796e-4e62-9234-b341c75f83b3",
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
    "id": "8c48e344-ccc5-4463-82a9-de026ffde4bf",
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
    "id": "dad671e0-c29c-4c2d-b0e7-53ec49263dff",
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
    "id": "c1b26326-94b9-4ac3-8691-daaeef4863c5",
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
    "id": "b2018ef1-8023-4571-baf3-84abdb257522",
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
    "id": "def7fd75-a423-44fc-9072-8ead7084091f",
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
    "id": "bf309215-0cc1-4ecd-b014-2d9df217082f",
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
    "id": "19df9e8b-64b8-4196-9cd3-b8f3ccb07f54",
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
    "id": "ea74fd4d-39a7-4a6e-817a-8b03330ad5ce",
    "source": "upload",
    "document": "Texas Gridline bill, Oak Park Middle (demo).pdf",
    "proposed": {},
    "file_name": "Texas Gridline bill, Oak Park Middle (demo).pdf",
    "proposed_by": null,
    "received_at": "2026-12-04T22:54:53.420715+00:00",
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
    "id": "e75dc4b1-34af-4695-850a-c01b8eea434d",
    "name": "Main building",
    "label": "Cypress Creek Elementary (demo)",
    "location_key": "CCE"
   },
   {
    "id": "932c59bd-f4eb-4752-b532-52bb16ff8f48",
    "name": "Main building",
    "label": "Founders High (demo)",
    "location_key": "FHS"
   },
   {
    "id": "c0c89445-a10c-479f-a47c-14c9f7b83a0e",
    "name": "Main building",
    "label": "Lakeview Middle (demo)",
    "location_key": "LMS"
   },
   {
    "id": "8a6833b7-2ee3-44a4-a2ab-6655bd434c5f",
    "name": "Main building",
    "label": "Oak Park Middle (demo)",
    "location_key": "OPM"
   },
   {
    "id": "9e6a402f-d64f-4967-b855-887bd51219ca",
    "name": "Main building",
    "label": "Pecan Grove Elementary (demo)",
    "location_key": "PGE"
   },
   {
    "id": "a8f3b2ba-09ed-40fd-ae62-ea080bfce52d",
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
    "at": "2026-12-05T22:54:53.420715+00:00",
    "id": "f79a5ee5-4ef0-4120-bf86-e47aeba84e28",
    "name": "Lakeview AHU-2 fan status (demo)",
    "unit": "on/off",
    "value": 1,
    "sample": true,
    "address": "sim/lms/ahu2/run",
    "connection": "Demo simulator"
   },
   {
    "at": "2026-12-05T22:54:53.420715+00:00",
    "id": "623b3a17-acb5-4ce7-8f78-c4980322a004",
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
    "id": "1678e2fe-9e0b-4643-9399-9d09c8b7a622",
    "name": "AHU-1 (demo)",
    "open": 1,
    "site": "Cypress Creek Elementary (demo)",
    "type": "Air handling unit",
    "asset": null,
    "under": null,
    "points": [
     {
      "at": "2026-12-05T22:00:00+00:00",
      "id": "81426c74-919a-4da6-8589-483fb2bbcbd6",
      "name": "AHU-1 (demo) run status",
      "role": "Running (on or off)",
      "unit": "on/off",
      "value": 0,
      "writable_at_source": false
     },
     {
      "at": "2026-12-05T22:00:00+00:00",
      "id": "ae98eb87-508a-4b48-a4b2-e9fe78a187e8",
      "name": "AHU-1 (demo) supply air temp",
      "role": "Supply air temperature",
      "unit": "degF",
      "value": 59.6,
      "writable_at_source": false
     },
     {
      "at": "2026-12-05T22:00:00+00:00",
      "id": "f655a3d7-3448-4209-8ec0-fbfe8f62fa2e",
      "name": "AHU-1 (demo) heating valve",
      "role": "Heating valve or stage (%)",
      "unit": "%",
      "value": 35,
      "writable_at_source": false
     },
     {
      "at": "2026-12-05T22:00:00+00:00",
      "id": "dfa8d2a8-9a8c-4c54-8c63-ff25f4ad60dc",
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
    "id": "1ec5d092-5a08-41ca-b0d5-e74e43f6471e",
    "name": "RTU-1 (demo)",
    "open": 1,
    "site": "Founders High (demo)",
    "type": "Rooftop unit",
    "asset": null,
    "under": null,
    "points": [
     {
      "at": "2026-12-05T22:00:00+00:00",
      "id": "13ba90cd-8ee6-48b2-a17b-81722629b999",
      "name": "RTU-1 (demo) run status",
      "role": "Running (on or off)",
      "unit": "on/off",
      "value": 1,
      "writable_at_source": false
     },
     {
      "at": "2026-12-05T22:00:00+00:00",
      "id": "c2d5fc5f-6874-4343-9f78-30cb8a30f3b2",
      "name": "RTU-1 (demo) zone temp",
      "role": "Room temperature",
      "unit": "degF",
      "value": 76.3,
      "writable_at_source": false
     },
     {
      "at": "2026-12-05T22:00:00+00:00",
      "id": "0f5b73ca-9f4d-48aa-adc9-55596ffcf9a9",
      "name": "RTU-1 (demo) zone setpoint",
      "role": "Room temperature setpoint",
      "unit": "degF",
      "value": 72,
      "writable_at_source": false
     },
     {
      "at": "2026-12-05T22:00:00+00:00",
      "id": "3db0b57e-9891-4a57-9197-89aeb538cf62",
      "name": "RTU-1 (demo) power kw",
      "role": "Power (kW)",
      "unit": "kW",
      "value": 15.6,
      "writable_at_source": false
     }
    ],
    "sample": true,
    "serves": "Gym"
   },
   {
    "id": "d2bd23bc-eb66-4c49-9368-aa9ff409d5e2",
    "name": "RTU-3 (demo)",
    "open": 0,
    "site": "Riverbend Elementary (demo)",
    "type": "Rooftop unit",
    "asset": null,
    "under": null,
    "points": [
     {
      "at": "2026-12-05T22:00:00+00:00",
      "id": "3e6d5a3a-d1fe-4f9e-b4a4-496ab673184a",
      "name": "RTU-3 (demo) run status",
      "role": "Running (on or off)",
      "unit": "on/off",
      "value": 0,
      "writable_at_source": false
     },
     {
      "at": "2026-12-05T22:00:00+00:00",
      "id": "ff14fe9f-307c-435e-8ede-c927fee7f509",
      "name": "RTU-3 (demo) zone temp",
      "role": "Room temperature",
      "unit": "degF",
      "value": 76,
      "writable_at_source": false
     },
     {
      "at": "2026-12-05T22:00:00+00:00",
      "id": "7d2dcaca-e9ec-45df-afce-15842834075c",
      "name": "RTU-3 (demo) zone setpoint",
      "role": "Room temperature setpoint",
      "unit": "degF",
      "value": 72,
      "writable_at_source": false
     },
     {
      "at": "2026-12-05T22:00:00+00:00",
      "id": "9965f988-4e3f-45e4-8b7b-d0a4a03eb6e1",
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
    "id": "0deec39f-77d5-4e7f-a958-af3f705d1c51",
    "name": "Demo simulator",
    "points": 14,
    "sample": true,
    "status": "Connected",
    "address": null,
    "enabled": true,
    "gateway": null,
    "last_ok": "2026-12-05T22:54:53.420715+00:00",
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
   },
   {
    "t": "2026-12-05T16:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-05T17:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-05T18:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-05T19:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-05T20:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-05T21:00:00+00:00",
    "v": 0
   },
   {
    "t": "2026-12-05T22:00:00+00:00",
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
    "id": "a8f3b2ba-09ed-40fd-ae62-ea080bfce52d",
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
    "id": "8a6833b7-2ee3-44a4-a2ab-6655bd434c5f",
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
    "id": "e75dc4b1-34af-4695-850a-c01b8eea434d",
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
    "id": "932c59bd-f4eb-4752-b532-52bb16ff8f48",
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
    "id": "c0c89445-a10c-479f-a47c-14c9f7b83a0e",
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
    "id": "9e6a402f-d64f-4967-b855-887bd51219ca",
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
   }
  ],
  "meter": "E-FHS",
  "sample": true,
  "allowed": true
 }
};
