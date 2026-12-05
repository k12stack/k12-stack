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
    "id": "9d3ba52c-5780-43ae-9938-2212f27ba478",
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
    "id": "dc6de842-8a50-42a4-97c7-8ed1d9fac3bd",
    "eui": 41.6,
    "name": "Main building",
    "open": 2,
    "label": "Riverbend Elementary (demo)",
    "worst": 62,
    "kwh_30": 78105,
    "at_risk": 4466,
    "cost_12m": 95168,
    "floor_area": 78000,
    "cost_per_sqft": 1.22
   },
   {
    "id": "d845258d-e077-4bcd-b7c8-2519588c7f39",
    "eui": 45.9,
    "name": "Main building",
    "open": 2,
    "label": "Oak Park Middle (demo)",
    "worst": 56,
    "kwh_30": 150307,
    "at_risk": 5570,
    "cost_12m": 152617,
    "floor_area": 136000,
    "cost_per_sqft": 1.12
   },
   {
    "id": "6a67eab0-32b4-4e08-9206-d57fd350e466",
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
    "id": "39f8c191-71a2-44ef-80cc-933887bd8fc3",
    "eui": 35,
    "name": "Main building",
    "open": 1,
    "label": "Pecan Grove Elementary (demo)",
    "worst": 27,
    "kwh_30": 68338,
    "at_risk": 278,
    "cost_12m": 86335,
    "floor_area": 81000,
    "cost_per_sqft": 1.07
   },
   {
    "id": "256dcbbe-ebab-45df-b668-8d78d75704eb",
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
  "cost_12m": 950400.3,
  "closed_30": {
   "resolved": 0,
   "dismissed": 0
  },
  "exceptions": [
   {
    "id": "25e24763-9446-49b5-a493-aeb98a6ca4a8",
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
    "meter_id": "f531c137-674a-4f14-b6de-cbb3770bf1bd",
    "priority": 67,
    "severity": "High",
    "equipment": null,
    "confidence": 0.9,
    "first_seen": "2026-12-05T15:41:57.637658+00:00",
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
    "id": "249b7f34-ff3b-4cb0-8ea9-49fc4ce07699",
    "kind": "bill_rate",
    "site": "Riverbend Elementary (demo)",
    "meter": "E-RBE",
    "title": "Cost per unit up 42%: account TGE-106, Nov 1 to Nov 30",
    "sample": true,
    "status": "Open",
    "evidence": {
     "cost_is": "an estimate: the change in cost per unit times this bill's use, scaled to 30 days",
     "per_unit": 0.1562,
     "bills_compared": 11,
     "usual_per_unit": 0.11
    },
    "meter_id": "42a972f2-af4d-446f-8afb-afb6de2bdb51",
    "priority": 62,
    "severity": "High",
    "equipment": null,
    "confidence": 0.75,
    "first_seen": "2026-12-05T15:41:57.637658+00:00",
    "assigned_to": null,
    "description": "This bill works out to $0.1562 a unit. Over the 11 bills before it the account averaged $0.1100.",
    "equipment_id": null,
    "likely_cause": "A rate or tariff change, a new rider or fee, a demand charge, or a contract that ended.",
    "needs_approval": true,
    "est_monthly_cost": 3556,
    "agent_can_resolve": false,
    "recommended_action": "Compare the rate lines with the last bill. Check the account's rate name and any contract end date."
   },
   {
    "id": "64215900-41f8-4346-9c1a-be5f5176fe21",
    "kind": "bill_jump",
    "site": "Oak Park Middle (demo)",
    "meter": "E-OPM",
    "title": "Bill for account TGE-104 is 34% above its usual cost",
    "sample": true,
    "status": "Open",
    "evidence": {
     "amount": 16563.36,
     "per_day": 552.11,
     "usual_per_day": 412.28,
     "bills_compared": 11,
     "estimated_read": false
    },
    "meter_id": "d553c225-e1bd-4117-aef2-6830bdf3a1e6",
    "priority": 56,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.8,
    "first_seen": "2026-12-05T15:41:57.637658+00:00",
    "assigned_to": null,
    "description": "The bill for Nov 1 to Nov 30 is $16,563.36, or $552.11 a day. Over the 11 bills before it this account averaged $412.28 a day.",
    "equipment_id": null,
    "likely_cause": "More use, a higher rate, a demand charge, or a billing error. The bill audit (next phase) will say which.",
    "needs_approval": true,
    "est_monthly_cost": 4195,
    "agent_can_resolve": false,
    "recommended_action": "Review the bill before it is paid."
   },
   {
    "id": "2a7a217b-15cf-4bfa-985f-2a8c4c10985c",
    "kind": "bill_jump",
    "site": "Riverbend Elementary (demo)",
    "meter": "E-RBE",
    "title": "Bill for account TGE-106 is 59% above its usual cost",
    "sample": true,
    "status": "Open",
    "evidence": {
     "amount": 12024.12,
     "per_day": 400.8,
     "usual_per_day": 251.95,
     "bills_compared": 11,
     "estimated_read": false
    },
    "meter_id": "42a972f2-af4d-446f-8afb-afb6de2bdb51",
    "priority": 56,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.8,
    "first_seen": "2026-12-05T15:41:57.637658+00:00",
    "assigned_to": null,
    "description": "The bill for Nov 1 to Nov 30 is $12,024.12, or $400.80 a day. Over the 11 bills before it this account averaged $251.95 a day.",
    "equipment_id": null,
    "likely_cause": "More use, a higher rate, a demand charge, or a billing error. The bill audit (next phase) will say which.",
    "needs_approval": true,
    "est_monthly_cost": 4466,
    "agent_can_resolve": false,
    "recommended_action": "Review the bill before it is paid."
   },
   {
    "id": "e5c8dee8-08eb-4e09-ab77-a4d0da5a6b06",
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
    "meter_id": "4ea6d72a-7040-48d8-a617-448337322c7f",
    "priority": 45,
    "severity": "High",
    "equipment": null,
    "confidence": 0.9,
    "first_seen": "2026-12-05T15:41:57.637658+00:00",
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
    "id": "ad02ed07-fedc-44dc-ab55-11daf01596f0",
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
    "meter_id": "d553c225-e1bd-4117-aef2-6830bdf3a1e6",
    "priority": 39,
    "severity": "Medium",
    "equipment": null,
    "confidence": 0.7,
    "first_seen": "2026-12-05T15:41:57.637658+00:00",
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
    "id": "b267bf61-0ca1-49bb-b58e-1b0227554f7e",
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
    "meter_id": "2b703a79-4cd2-4f51-a387-269fe8f8c40c",
    "priority": 27,
    "severity": "High",
    "equipment": null,
    "confidence": 0.9,
    "first_seen": "2026-12-05T15:41:57.637658+00:00",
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
    "id": "6ac64571-afcd-4175-ac9e-b0437f040a43",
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
    "first_seen": "2026-12-05T15:41:57.637658+00:00",
    "assigned_to": null,
    "description": "Between 22:00 and 4:00 over the last three nights this rooftop unit was running in 72 of 72 readings. It drew about 15.1 kW.",
    "equipment_id": "11da3f1c-4490-431e-9303-f0b632b8f520",
    "likely_cause": "An override left in hand, a schedule that was never set, or a failed occupancy sensor.",
    "needs_approval": true,
    "est_monthly_cost": 300,
    "agent_can_resolve": false,
    "recommended_action": "Check the unit's schedule and overrides at the controller. Releasing an override is done there, by a person."
   },
   {
    "id": "8e40acdc-a26b-477c-9d5d-f940200e547a",
    "kind": "simultaneous_heat_cool",
    "site": "Cypress Creek Elementary (demo)",
    "meter": null,
    "title": "AHU-1 (demo) at Cypress Creek Elementary (demo) is heating and cooling at once",
    "sample": true,
    "status": "Open",
    "evidence": {
     "note": "No dollar figure: the energy wasted depends on valve sizes and plant efficiency, which are not on file.",
     "readings": 94,
     "both_open_readings": 94
    },
    "meter_id": null,
    "priority": 19,
    "severity": "High",
    "equipment": "AHU-1 (demo)",
    "confidence": 0.8,
    "first_seen": "2026-12-05T15:41:57.637658+00:00",
    "assigned_to": null,
    "description": "In 94 of the last 94 readings both the heating and the cooling were more than 10% open.",
    "equipment_id": "80e4d12b-d9b2-447d-9af2-9ef6daaf7200",
    "likely_cause": "A leaking or stuck valve, sensors that disagree, or control loops fighting each other.",
    "needs_approval": true,
    "est_monthly_cost": null,
    "agent_can_resolve": false,
    "recommended_action": "Send a controls technician. This usually needs a valve or a tuning fix, not a schedule change."
   },
   {
    "id": "1848c813-e8d7-40a7-a14e-c508175621d4",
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
    "meter_id": "f531c137-674a-4f14-b6de-cbb3770bf1bd",
    "priority": 17,
    "severity": "Medium",
    "equipment": null,
    "confidence": 1,
    "first_seen": "2026-12-05T15:41:57.637658+00:00",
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
    "id": "45d5ad32-13fa-416e-ace4-2402cd9a6e23",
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
    "first_seen": "2026-12-05T15:41:57.637658+00:00",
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
    "id": "ad0df9de-960e-412d-bd18-630c4f0f1696",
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
    "first_seen": "2026-12-05T15:41:57.637658+00:00",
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
    "id": "8e5e9855-8fb7-4aa1-9de3-b51ed86e3bd9",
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
    "first_seen": "2026-12-05T15:41:57.637658+00:00",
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
    "id": "6d4129ba-60af-4782-aa77-d164208f5deb",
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
    "first_seen": "2026-12-05T15:41:57.637658+00:00",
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
    "id": "9afabf89-54ce-4b61-af62-90bf1663a201",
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
    "meter_id": "efc10210-bb4b-4cf7-b0bf-8d338a73402d",
    "priority": 4,
    "severity": "Low",
    "equipment": null,
    "confidence": 0.95,
    "first_seen": "2026-12-05T15:41:57.637658+00:00",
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
   "at": "2026-11-12T17:00:00+00:00",
   "value": 1024
  },
  "cost_prior_12m": null,
  "cost_by_commodity": [
   {
    "cost": 919520,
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
  "est_monthly_at_risk": 16266
 },
 "energy_accounts_overview": {
  "bills": [
   {
    "id": "a8b88e1c-1b41-4c5d-b317-9008809cadad",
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
    "invoice_number": "TGE-CCE-12"
   },
   {
    "id": "2aab7893-eca7-4524-88bd-edee1f012da4",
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
    "invoice_number": "TGE-FHS-12"
   },
   {
    "id": "b28459f7-fb28-44a4-893a-68a59b47e1db",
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
    "invoice_number": "TGE-LMS-12"
   },
   {
    "id": "8b9d2e10-041d-4ae6-a4b9-cb385040bd49",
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
    "invoice_number": "TGE-OPM-12"
   },
   {
    "id": "e8cf0ba8-1a36-4d3a-8131-6a6d779f10ca",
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
    "invoice_number": "TGE-PGE-12"
   },
   {
    "id": "55f496be-e6bc-4da5-b54c-1ba76b93ab5a",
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
    "invoice_number": "TGE-RBE-12"
   },
   {
    "id": "62455af6-f164-4eee-b818-4546fbee991f",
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
    "id": "add44a5b-1259-4253-8d75-966f833a669e",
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
    "invoice_number": "TGE-CCE-11"
   },
   {
    "id": "e0019888-d120-418a-ad6b-87f42d65f894",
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
    "invoice_number": "TGE-FHS-11"
   },
   {
    "id": "0ea7fda4-1ffd-45dd-9443-9c60dda06e72",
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
    "invoice_number": "TGE-LMS-11"
   },
   {
    "id": "ea2883b7-2803-4c0d-8e8d-4b2323d66cdf",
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
    "invoice_number": "TGE-OPM-11"
   },
   {
    "id": "4b37b589-e524-4137-a253-d2bf0db6f8e0",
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
    "invoice_number": "TGE-PGE-11"
   },
   {
    "id": "26575279-aa0a-4990-a3b6-8d0807222c92",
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
    "invoice_number": "TGE-RBE-11"
   },
   {
    "id": "9c211920-214f-4e9d-93f3-5ac42a8418f4",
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
    "id": "303daec6-dae2-4191-901b-32316ba9f090",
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
    "id": "156fd2a7-8ffe-40be-b4c9-b73922dce61f",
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
    "id": "c23889ef-b994-4c87-9c55-beeb1d8848f8",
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
    "id": "5d7e8fcc-b5b9-410b-b8d8-bbe1f2eafc37",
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
    "id": "9efe7335-376a-4cc8-b739-c89cf018b655",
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
    "invoice_number": "TGE-CCE-10"
   },
   {
    "id": "9baff62e-776f-42fb-9f2c-3da149f609cb",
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
    "invoice_number": "TGE-FHS-10"
   },
   {
    "id": "bbd4d833-5d0f-4537-9643-81bb06032940",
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
    "invoice_number": "TGE-LMS-10"
   },
   {
    "id": "46cb4632-b073-4a0d-859d-aa39a5ba8bfc",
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
    "invoice_number": "TGE-OPM-10"
   },
   {
    "id": "67ccb629-910c-416a-9c6a-9db1c28ac276",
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
    "invoice_number": "TGE-PGE-10"
   },
   {
    "id": "037b3c2a-6897-4227-a97f-2316c0fbe5c2",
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
    "invoice_number": "TGE-RBE-10"
   },
   {
    "id": "a636186f-96db-4736-9b1e-f976fb28f737",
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
    "id": "332239bb-7ce1-42e0-aa90-6ffa20b0f8a3",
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
    "id": "98e1c42d-7e9c-4742-9598-f9c6f2131875",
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
    "id": "5ff23615-b82d-46a4-ae86-2a987704d020",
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
    "id": "86f57de6-aaf6-41a0-8bab-560a5926d470",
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
    "id": "0adfc9ab-3934-409d-b65e-935ad3be3c4e",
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
    "invoice_number": "TGE-CCE-09"
   },
   {
    "id": "379ced3b-8470-4f30-a984-a364944c4dde",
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
    "invoice_number": "TGE-FHS-09"
   },
   {
    "id": "cd88f64d-9839-4885-aef6-bd6e7e84dae4",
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
    "invoice_number": "TGE-LMS-09"
   },
   {
    "id": "69113cdf-8f06-4bdc-85c6-ee1d93efc7ec",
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
    "invoice_number": "TGE-OPM-09"
   },
   {
    "id": "041a3015-a069-432b-a873-19a8347c685a",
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
    "invoice_number": "TGE-PGE-09"
   },
   {
    "id": "8c436853-8c66-4657-8195-e65dbe536973",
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
    "invoice_number": "TGE-RBE-09"
   },
   {
    "id": "f25226ef-76e0-4b29-9b58-0900cf9675b4",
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
    "id": "a36975fd-0d7d-41c9-8570-42e1e4527c6e",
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
    "id": "3a21f8b2-6f83-4ac3-8d98-4851e0d64ede",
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
    "id": "c9dbcd3b-7bf9-4aed-99cb-34719038093c",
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
    "id": "41398242-a586-47fd-af54-2ea5f1793256",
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
    "id": "5837c8aa-ac91-45ef-832a-d0c965208698",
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
    "invoice_number": "TGE-CCE-08"
   },
   {
    "id": "9941f93b-8605-4872-8229-9104ab89c8c2",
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
    "invoice_number": "TGE-FHS-08"
   },
   {
    "id": "32794c36-0b8a-416a-b503-2909fde09c1d",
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
    "invoice_number": "TGE-LMS-08"
   },
   {
    "id": "73f896a1-21d5-46f9-a200-7852f9398bad",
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
    "invoice_number": "TGE-OPM-08"
   },
   {
    "id": "4b714d15-6f21-4bcd-8f6d-8826e2de7c86",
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
    "invoice_number": "TGE-PGE-08"
   },
   {
    "id": "184b569c-e6f2-486a-9c05-99c161aab262",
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
    "invoice_number": "TGE-RBE-08"
   },
   {
    "id": "52764757-e74b-4fe9-8cc0-657489bdae39",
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
    "id": "0edd53ea-84d9-4bb3-93af-55d12d8d8942",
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
    "id": "6a67eab0-32b4-4e08-9206-d57fd350e466",
    "name": "Main building",
    "campus": "Cypress Creek Elementary (demo)",
    "students": 540,
    "floor_area": 74000,
    "year_built": 1987,
    "location_key": "CCE"
   },
   {
    "id": "9d3ba52c-5780-43ae-9938-2212f27ba478",
    "name": "Main building",
    "campus": "Founders High (demo)",
    "students": 2400,
    "floor_area": 310000,
    "year_built": 2012,
    "location_key": "FHS"
   },
   {
    "id": "256dcbbe-ebab-45df-b668-8d78d75704eb",
    "name": "Main building",
    "campus": "Lakeview Middle (demo)",
    "students": 980,
    "floor_area": 142000,
    "year_built": 2006,
    "location_key": "LMS"
   },
   {
    "id": "d845258d-e077-4bcd-b7c8-2519588c7f39",
    "name": "Main building",
    "campus": "Oak Park Middle (demo)",
    "students": 890,
    "floor_area": 136000,
    "year_built": 2001,
    "location_key": "OPM"
   },
   {
    "id": "39f8c191-71a2-44ef-80cc-933887bd8fc3",
    "name": "Main building",
    "campus": "Pecan Grove Elementary (demo)",
    "students": 650,
    "floor_area": 81000,
    "year_built": 2016,
    "location_key": "PGE"
   },
   {
    "id": "dc6de842-8a50-42a4-97c7-8ed1d9fac3bd",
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
    "id": "fa2640c5-16ce-4b96-9dd0-bef04c3f15fc",
    "rate": 0.009,
    "meters": [
     {
      "id": "2b703a79-4cd2-4f51-a387-269fe8f8c40c",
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
    "id": "0aa7e99c-22c6-49cf-a8a6-6e50147bce7c",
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
    "id": "2fab91e6-3cb6-48e5-af1c-a1cc731b7cc9",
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
    "id": "eef573a0-a332-4ea7-addf-ce10f6280d0d",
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
    "id": "97936c41-4033-416a-97d1-21bc2fd9999b",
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
    "id": "d9252cda-dccd-4f1a-a916-ef84938cec6b",
    "rate": 0.11,
    "meters": [
     {
      "id": "4ea6d72a-7040-48d8-a617-448337322c7f",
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
    "id": "1c70b76d-1f5f-4630-a21b-b5fc21479eab",
    "rate": 0.11,
    "meters": [
     {
      "id": "f531c137-674a-4f14-b6de-cbb3770bf1bd",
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
    "id": "b0d01005-b391-4f39-8aff-3e92560da059",
    "rate": 0.11,
    "meters": [
     {
      "id": "efc10210-bb4b-4cf7-b0bf-8d338a73402d",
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
    "id": "beb1f0ea-53fe-4066-8c50-99855ad9397a",
    "rate": 0.11,
    "meters": [
     {
      "id": "d553c225-e1bd-4117-aef2-6830bdf3a1e6",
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
    "id": "a01ebd4a-b6fd-48f0-a329-4c87df85a77d",
    "rate": 0.11,
    "meters": [
     {
      "id": "ac528524-2f26-4da0-9e86-223ad8583508",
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
    "id": "9d41f6be-60cc-4fcd-992d-f3eb82928851",
    "rate": 0.1143,
    "meters": [
     {
      "id": "42a972f2-af4d-446f-8afb-afb6de2bdb51",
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
    "id": "7a5c7252-e709-4ce0-9bed-117300fca3d6",
    "name": "Demo City Water (demo)",
    "phone": null,
    "vendor_key": null,
    "commodities": [
     "water"
    ]
   },
   {
    "id": "d3441418-9912-4858-a91c-314defa6fcfb",
    "name": "Lone Star Gas (demo)",
    "phone": null,
    "vendor_key": null,
    "commodities": [
     "natural_gas"
    ]
   },
   {
    "id": "57c1489f-1193-41c2-9ff6-34c5af29e6b3",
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
    "id": "a8b88e1c-1b41-4c5d-b317-9008809cadad",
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
    "invoice_number": "TGE-CCE-12"
   },
   {
    "id": "2aab7893-eca7-4524-88bd-edee1f012da4",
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
    "invoice_number": "TGE-FHS-12"
   },
   {
    "id": "b28459f7-fb28-44a4-893a-68a59b47e1db",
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
    "invoice_number": "TGE-LMS-12"
   },
   {
    "id": "8b9d2e10-041d-4ae6-a4b9-cb385040bd49",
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
      "est": 4195,
      "kind": "bill_jump",
      "title": "Bill for account TGE-104 is 34% above its usual cost",
      "status": "Open",
      "description": "The bill for Nov 1 to Nov 30 is $16,563.36, or $552.11 a day. Over the 11 bills before it this account averaged $412.28 a day."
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
    "invoice_number": "TGE-OPM-12"
   },
   {
    "id": "e8cf0ba8-1a36-4d3a-8131-6a6d779f10ca",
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
    "invoice_number": "TGE-PGE-12"
   },
   {
    "id": "55f496be-e6bc-4da5-b54c-1ba76b93ab5a",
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
      "description": "This bill works out to $0.1562 a unit. Over the 11 bills before it the account averaged $0.1100."
     },
     {
      "est": 4466,
      "kind": "bill_jump",
      "title": "Bill for account TGE-106 is 59% above its usual cost",
      "status": "Open",
      "description": "The bill for Nov 1 to Nov 30 is $12,024.12, or $400.80 a day. Over the 11 bills before it this account averaged $251.95 a day."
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
    "invoice_number": "TGE-RBE-12"
   },
   {
    "id": "62455af6-f164-4eee-b818-4546fbee991f",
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
    "id": "add44a5b-1259-4253-8d75-966f833a669e",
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
    "invoice_number": "TGE-CCE-11"
   },
   {
    "id": "e0019888-d120-418a-ad6b-87f42d65f894",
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
    "invoice_number": "TGE-FHS-11"
   },
   {
    "id": "0ea7fda4-1ffd-45dd-9443-9c60dda06e72",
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
    "invoice_number": "TGE-LMS-11"
   },
   {
    "id": "ea2883b7-2803-4c0d-8e8d-4b2323d66cdf",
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
    "invoice_number": "TGE-OPM-11"
   },
   {
    "id": "4b37b589-e524-4137-a253-d2bf0db6f8e0",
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
    "invoice_number": "TGE-PGE-11"
   },
   {
    "id": "26575279-aa0a-4990-a3b6-8d0807222c92",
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
    "invoice_number": "TGE-RBE-11"
   },
   {
    "id": "9c211920-214f-4e9d-93f3-5ac42a8418f4",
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
    "id": "303daec6-dae2-4191-901b-32316ba9f090",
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
    "id": "156fd2a7-8ffe-40be-b4c9-b73922dce61f",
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
    "id": "c23889ef-b994-4c87-9c55-beeb1d8848f8",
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
    "id": "5d7e8fcc-b5b9-410b-b8d8-bbe1f2eafc37",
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
    "id": "9efe7335-376a-4cc8-b739-c89cf018b655",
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
    "invoice_number": "TGE-CCE-10"
   },
   {
    "id": "9baff62e-776f-42fb-9f2c-3da149f609cb",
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
    "invoice_number": "TGE-FHS-10"
   },
   {
    "id": "bbd4d833-5d0f-4537-9643-81bb06032940",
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
    "invoice_number": "TGE-LMS-10"
   },
   {
    "id": "46cb4632-b073-4a0d-859d-aa39a5ba8bfc",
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
    "invoice_number": "TGE-OPM-10"
   },
   {
    "id": "67ccb629-910c-416a-9c6a-9db1c28ac276",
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
    "invoice_number": "TGE-PGE-10"
   },
   {
    "id": "037b3c2a-6897-4227-a97f-2316c0fbe5c2",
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
    "invoice_number": "TGE-RBE-10"
   },
   {
    "id": "a636186f-96db-4736-9b1e-f976fb28f737",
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
    "id": "332239bb-7ce1-42e0-aa90-6ffa20b0f8a3",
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
    "id": "98e1c42d-7e9c-4742-9598-f9c6f2131875",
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
    "id": "5ff23615-b82d-46a4-ae86-2a987704d020",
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
    "id": "86f57de6-aaf6-41a0-8bab-560a5926d470",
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
    "id": "0adfc9ab-3934-409d-b65e-935ad3be3c4e",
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
    "invoice_number": "TGE-CCE-09"
   },
   {
    "id": "379ced3b-8470-4f30-a984-a364944c4dde",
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
    "invoice_number": "TGE-FHS-09"
   },
   {
    "id": "cd88f64d-9839-4885-aef6-bd6e7e84dae4",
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
    "invoice_number": "TGE-LMS-09"
   },
   {
    "id": "69113cdf-8f06-4bdc-85c6-ee1d93efc7ec",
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
    "invoice_number": "TGE-OPM-09"
   },
   {
    "id": "041a3015-a069-432b-a873-19a8347c685a",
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
    "invoice_number": "TGE-PGE-09"
   },
   {
    "id": "8c436853-8c66-4657-8195-e65dbe536973",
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
    "invoice_number": "TGE-RBE-09"
   },
   {
    "id": "f25226ef-76e0-4b29-9b58-0900cf9675b4",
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
    "id": "a36975fd-0d7d-41c9-8570-42e1e4527c6e",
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
    "id": "3a21f8b2-6f83-4ac3-8d98-4851e0d64ede",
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
    "id": "c9dbcd3b-7bf9-4aed-99cb-34719038093c",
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
    "id": "41398242-a586-47fd-af54-2ea5f1793256",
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
    "id": "5837c8aa-ac91-45ef-832a-d0c965208698",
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
    "invoice_number": "TGE-CCE-08"
   },
   {
    "id": "9941f93b-8605-4872-8229-9104ab89c8c2",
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
    "invoice_number": "TGE-FHS-08"
   },
   {
    "id": "32794c36-0b8a-416a-b503-2909fde09c1d",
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
    "invoice_number": "TGE-LMS-08"
   },
   {
    "id": "73f896a1-21d5-46f9-a200-7852f9398bad",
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
    "invoice_number": "TGE-OPM-08"
   },
   {
    "id": "4b714d15-6f21-4bcd-8f6d-8826e2de7c86",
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
    "invoice_number": "TGE-PGE-08"
   },
   {
    "id": "184b569c-e6f2-486a-9c05-99c161aab262",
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
    "invoice_number": "TGE-RBE-08"
   },
   {
    "id": "52764757-e74b-4fe9-8cc0-657489bdae39",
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
    "id": "0edd53ea-84d9-4bb3-93af-55d12d8d8942",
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
    "id": "0d5c76e1-7ab6-41b6-8458-062c57303874",
    "source": "upload",
    "document": "Texas Gridline bill, Oak Park Middle (demo).pdf",
    "proposed": {},
    "file_name": "Texas Gridline bill, Oak Park Middle (demo).pdf",
    "proposed_by": null,
    "received_at": "2026-12-04T15:41:57.637658+00:00",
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
    "id": "6a67eab0-32b4-4e08-9206-d57fd350e466",
    "name": "Main building",
    "label": "Cypress Creek Elementary (demo)",
    "location_key": "CCE"
   },
   {
    "id": "9d3ba52c-5780-43ae-9938-2212f27ba478",
    "name": "Main building",
    "label": "Founders High (demo)",
    "location_key": "FHS"
   },
   {
    "id": "256dcbbe-ebab-45df-b668-8d78d75704eb",
    "name": "Main building",
    "label": "Lakeview Middle (demo)",
    "location_key": "LMS"
   },
   {
    "id": "d845258d-e077-4bcd-b7c8-2519588c7f39",
    "name": "Main building",
    "label": "Oak Park Middle (demo)",
    "location_key": "OPM"
   },
   {
    "id": "39f8c191-71a2-44ef-80cc-933887bd8fc3",
    "name": "Main building",
    "label": "Pecan Grove Elementary (demo)",
    "location_key": "PGE"
   },
   {
    "id": "dc6de842-8a50-42a4-97c7-8ed1d9fac3bd",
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
    "at": "2026-12-05T15:41:57.637658+00:00",
    "id": "793098c7-c2fe-46f6-b6a0-7a6adbf125fb",
    "name": "Lakeview AHU-2 fan status (demo)",
    "unit": "on/off",
    "value": 1,
    "sample": true,
    "address": "sim/lms/ahu2/run",
    "connection": "Demo simulator"
   },
   {
    "at": "2026-12-05T15:41:57.637658+00:00",
    "id": "25881a76-d1ef-4599-aae3-9187e99c9e7a",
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
    "id": "80e4d12b-d9b2-447d-9af2-9ef6daaf7200",
    "name": "AHU-1 (demo)",
    "open": 1,
    "site": "Cypress Creek Elementary (demo)",
    "type": "Air handling unit",
    "asset": null,
    "under": null,
    "points": [
     {
      "at": "2026-12-05T15:00:00+00:00",
      "id": "9a233fc7-ff89-424b-ac4b-49ddfd13412e",
      "name": "AHU-1 (demo) run status",
      "role": "Running (on or off)",
      "unit": "on/off",
      "value": 0,
      "writable_at_source": false
     },
     {
      "at": "2026-12-05T15:00:00+00:00",
      "id": "f64381c3-9d34-4e86-8159-3609f6524702",
      "name": "AHU-1 (demo) supply air temp",
      "role": "Supply air temperature",
      "unit": "degF",
      "value": 58.3,
      "writable_at_source": false
     },
     {
      "at": "2026-12-05T15:00:00+00:00",
      "id": "b93fc6a8-418e-45ac-a5d9-5dc34eb7357a",
      "name": "AHU-1 (demo) heating valve",
      "role": "Heating valve or stage (%)",
      "unit": "%",
      "value": 35,
      "writable_at_source": false
     },
     {
      "at": "2026-12-05T15:00:00+00:00",
      "id": "73161310-453f-4160-89fe-5779139c1829",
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
    "id": "11da3f1c-4490-431e-9303-f0b632b8f520",
    "name": "RTU-1 (demo)",
    "open": 1,
    "site": "Founders High (demo)",
    "type": "Rooftop unit",
    "asset": null,
    "under": null,
    "points": [
     {
      "at": "2026-12-05T15:00:00+00:00",
      "id": "7b320cea-f0fa-4d13-b8bb-e7c10a9d498a",
      "name": "RTU-1 (demo) run status",
      "role": "Running (on or off)",
      "unit": "on/off",
      "value": 1,
      "writable_at_source": false
     },
     {
      "at": "2026-12-05T15:00:00+00:00",
      "id": "b79e979c-4f59-4603-bd71-01fae2d8b612",
      "name": "RTU-1 (demo) zone temp",
      "role": "Room temperature",
      "unit": "degF",
      "value": 76.5,
      "writable_at_source": false
     },
     {
      "at": "2026-12-05T15:00:00+00:00",
      "id": "24657f53-8b1a-4b29-a19b-bb75fe79ca80",
      "name": "RTU-1 (demo) zone setpoint",
      "role": "Room temperature setpoint",
      "unit": "degF",
      "value": 72,
      "writable_at_source": false
     },
     {
      "at": "2026-12-05T15:00:00+00:00",
      "id": "c00a843f-d14d-4819-9dd1-695fa7782034",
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
    "id": "47ce73ed-cfb9-45a3-83fb-9e936a0c9913",
    "name": "RTU-3 (demo)",
    "open": 0,
    "site": "Riverbend Elementary (demo)",
    "type": "Rooftop unit",
    "asset": null,
    "under": null,
    "points": [
     {
      "at": "2026-12-05T15:00:00+00:00",
      "id": "5c492f97-3a38-420f-a378-4690fa881091",
      "name": "RTU-3 (demo) run status",
      "role": "Running (on or off)",
      "unit": "on/off",
      "value": 0,
      "writable_at_source": false
     },
     {
      "at": "2026-12-05T15:00:00+00:00",
      "id": "ce351950-fb52-4bbc-94a3-1a67af87992e",
      "name": "RTU-3 (demo) zone temp",
      "role": "Room temperature",
      "unit": "degF",
      "value": 76.6,
      "writable_at_source": false
     },
     {
      "at": "2026-12-05T15:00:00+00:00",
      "id": "56cbe3c3-236e-4464-973d-d9426b1f495b",
      "name": "RTU-3 (demo) zone setpoint",
      "role": "Room temperature setpoint",
      "unit": "degF",
      "value": 72,
      "writable_at_source": false
     },
     {
      "at": "2026-12-05T15:00:00+00:00",
      "id": "683b344e-562e-4ca2-9dd2-e4cb3c168a12",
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
    "id": "87fc23dd-1886-4515-9485-923b3ccdee34",
    "name": "Demo simulator",
    "points": 14,
    "sample": true,
    "status": "Connected",
    "address": null,
    "enabled": true,
    "gateway": null,
    "last_ok": "2026-12-05T15:41:57.637658+00:00",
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
