// What each stack needs to start by itself, for "Start your district" (docs/design/start-your-district.md). Data only.
// Found by running every stack alone in a new district on 2026-12-23, not by reading about it.
//   want: what the person wants to do, the first question of the wizard. win: the first real piece of work that proves it runs.
//   needs, better, later: sheets (scripts/import_spec.py), in the order to load them, each with why.
//   settings: what to decide at the start, a recommendation and where it comes from. A null recommendation is the district's own.
//   empty: what an empty screen says, and the sheet that fills it. edges: where the stack's own reach ends, what goes out and comes back.
// The database keeps a copy (setup_items and its neighbours): change this file, then run node scripts/setup-catalog.mjs.
export default {
 "work_orders": {
  "want": "Fix what is broken at our schools",
  "win": "A person reports a leak at a school, the Director takes the job, and it is closed with a note that says what was done.",
  "needs": [
   {
    "kind": "places",
    "why": "Your schools and buildings. Everything else points to one."
   }
  ],
  "better": [
   {
    "kind": "people",
    "why": "Technicians can be given work and close it themselves. Until they are loaded, the Director can assign work only to themself. A System Architect loads this one."
   },
   {
    "kind": "assets",
    "why": "Equipment with a service schedule opens its own upkeep work, and replacement costs fill in the campus condition score."
   },
   {
    "kind": "work_orders",
    "why": "Open and past work orders come with you, so nothing is lost in the move."
   },
   {
    "kind": "inspection_points",
    "why": "Fire extinguishers, AEDs, exit lights and playgrounds show up when they are due. The checklists are already there."
   }
  ],
  "later": [
   {
    "kind": "org_units",
    "why": "Campuses on the org chart let principals and campus staff sign in and ask for work."
   },
   {
    "kind": "roles",
    "why": "The starting titles are plain ones such as Clerk and Specialist. Add your own, such as HVAC Technician, when you want them."
   },
   {
    "kind": "inventory",
    "why": "Parts on hand can be issued to a job."
   },
   {
    "kind": "records",
    "why": "Locations, items, account codes and other shared records."
   }
  ],
  "settings": [
   {
    "key": "wo_response_hours",
    "recommend": {
     "Emergency": 8,
     "High": 24,
     "Medium": 72,
     "Low": 168
    },
    "say": "Start with these hours, then change them after a month of real work.",
    "source": "Response deadline by priority. Open corrective work orders past their deadline escalate one level. Set by the chief over Facilities."
   },
   {
    "key": "wo_categories",
    "recommend": [
     "HVAC",
     "Electrical",
     "Plumbing",
     "Roofing",
     "Life safety",
     "Security",
     "Grounds",
     "Custodial",
     "Technology",
     "General"
    ],
    "say": "Keep the ten kinds of work, and add only what your shops really use.",
    "source": "District practice"
   },
   {
    "key": "pm_lead_days",
    "recommend": 7,
    "say": "Open upkeep work a week before it is due.",
    "source": "Preventive work orders open this many days before the due date."
   },
   {
    "key": "cleanliness_inspection_days",
    "recommend": 30,
    "say": "Walk each campus once a month.",
    "source": "A district choice. No standard sets how often a campus is inspected."
   },
   {
    "key": "cleanliness_followup_level",
    "recommend": 4,
    "say": "Open custodial work when an area is rated 4 or 5.",
    "source": "A district choice. The Planning Guide for Maintaining School Facilities (NCES 2003-347, chapter 5) calls Level 4 not normally acceptable in a school."
   }
  ],
  "empty": {
   "Overview": {
    "say": "Nothing is open yet. Load your schools, then press New work order to report the first thing that needs fixing.",
    "kind": "places"
   },
   "Work orders": {
    "say": "No work orders yet. Press New work order. Load your schools first, so each job has a place.",
    "kind": "places"
   },
   "Assets and PM": {
    "say": "No equipment yet. Load a list with the name, the school and how often it is serviced. Upkeep work then opens by itself.",
    "kind": "assets"
   },
   "Inspections": {
    "say": "Nothing to inspect yet. Load each extinguisher, AED, exit light and playground, and this list will say what is due.",
    "kind": "inspection_points"
   },
   "Campus health": {
    "say": "No schools yet. Load your schools and each one starts with a score. Add equipment with its replacement cost to see the condition index.",
    "kind": "places"
   },
   "Cleanliness": {
    "say": "No walks yet. Load your schools, then press New inspection after you walk one.",
    "kind": "places"
   },
   "Parts": {
    "say": "No parts on the shelf yet. Load the parts you keep and how many you have.",
    "kind": "inventory"
   }
  },
  "edges": [
   {
    "when": "A job needs an outside contractor or a purchase order.",
    "needs": "business_office",
    "out": "Repairs to buy",
    "back": "Purchase answers",
    "then": "Keep the PO number and status on the work order, put it on hold until the date expected, and add the cost when it is paid."
   },
   {
    "when": "A technician needs a part and none is on hand.",
    "needs": "business_office",
    "out": "Parts to buy or pull from the warehouse",
    "back": "Parts received",
    "then": "Add the part and its cost to the work order, and add what is left to the shelf."
   },
   {
    "when": "The month ends and finance wants repair costs by school.",
    "needs": "business_office",
    "out": "Repair costs by school for the month",
    "back": "Costs posted",
    "then": "Mark the cost as posted, so it is not sent twice."
   },
   {
    "when": "An asset is past its life and the district plans to replace it.",
    "needs": "projects",
    "out": "Equipment due for replacement",
    "back": "Replacement plan",
    "then": "Show the project number on the asset, and stop its upkeep work when it is replaced."
   },
   {
    "when": "Requests still arrive in another help desk or by a form.",
    "needs": null,
    "out": "Work order status",
    "back": "Requests from the other program",
    "then": "Open one work order for each request, keep their number on it, and send back the status when it closes."
   }
  ]
 },
 "facility_rentals": {
  "want": "Rent our gyms, fields and rooms to groups",
  "win": "A youth league registers, asks for the main gym on a Saturday, and the Director checks its insurance and approves it.",
  "needs": [
   {
    "kind": "places",
    "why": "Your schools and buildings. Everything else points to one."
   },
   {
    "kind": "venues",
    "why": "The spaces, how many people fit, and the hourly rates. The quote comes from these."
   }
  ],
  "better": [
   {
    "kind": "people",
    "why": "A booking typed in by staff must be approved by someone else, so a second staff member is needed. A System Architect loads this one."
   },
   {
    "kind": "rental_equipment",
    "why": "Tables, sound and other things groups can add, with the price."
   },
   {
    "kind": "rental_groups",
    "why": "Groups you already rent to, with their rate class and insurance date."
   },
   {
    "kind": "blackouts",
    "why": "Testing days, school events and closures block outside bookings."
   },
   {
    "kind": "reservations",
    "why": "Bookings already promised keep their dates. The group must be registered first."
   },
   {
    "kind": "rental_payments",
    "why": "Deposits and payments already made on bookings you bring over."
   }
  ],
  "later": [
   {
    "kind": "org_units",
    "why": "Game tickets need each campus on the org chart. A System Architect loads this one."
   }
  ],
  "settings": [
   {
    "key": "rental_min_notice_days",
    "recommend": 7,
    "say": "Ask for a week's notice, then match it to your GKD (LOCAL).",
    "source": "Requests must come at least this many days ahead. Default; set to match GKD (LOCAL)."
   },
   {
    "key": "rental_setup_lead_minutes",
    "recommend": 60,
    "say": "Have rooms ready an hour before the event.",
    "source": "Setup work is due this many minutes before an event starts."
   },
   {
    "key": "rental_layout_rates",
    "recommend": {
     "table": 3,
     "chair": 0.5
    },
    "say": "Start with these fees and change them to your own fee schedule.",
    "source": "Per table and per chair set up (FacilityLink default)."
   },
   {
    "key": "rental_hvac_lead_minutes",
    "recommend": 60,
    "say": "Start the air an hour before.",
    "source": "HVAC starts this many minutes before an event and stops at its end (FacilityLink default)."
   },
   {
    "key": "rental_revenue_account",
    "recommend": null,
    "say": "Leave it empty until Finance names the account. Until then, use the payments file.",
    "source": "Account code key (Core record) that rental fees post to. Set by the CFO."
   }
  ],
  "empty": {
   "Overview": {
    "say": "No bookings yet. Load your schools and spaces, then share your booking page with outside groups.",
    "kind": "venues"
   },
   "Requests": {
    "say": "No requests yet. A group asks for a space on your public booking page, or you press New booking for a group that has registered.",
    "kind": "reservations"
   },
   "Calendar": {
    "say": "Nothing on the calendar. Load the dates you must protect, such as testing days, and the bookings you already have.",
    "kind": "blackouts"
   },
   "Payments": {
    "say": "Nothing is owed. A balance shows here once a booking is approved.",
    "kind": null
   },
   "Organizations": {
    "say": "No groups yet. Groups register on your public page. You then check their insurance and set their rate.",
    "kind": null
   },
   "Venues": {
    "say": "No spaces yet. Load a list of gyms, fields and rooms with how many people fit and the hourly rates. Load your schools first.",
    "kind": "venues"
   },
   "Blackouts": {
    "say": "No protected dates yet. Load testing days, holidays and school events so no one can book over them.",
    "kind": "blackouts"
   },
   "Game tickets": {
    "say": "No events yet. Put your campuses on the org chart first, then press New event.",
    "kind": "org_units"
   }
  },
  "edges": [
   {
    "when": "A booking is approved and the room must be set up.",
    "needs": "work_orders",
    "out": "Event setup list",
    "back": "Setup status",
    "then": "Show the setup number and status on the booking, and warn when an event is a day away with no setup done."
   },
   {
    "when": "An approved booking is cancelled after setup was asked for.",
    "needs": "work_orders",
    "out": "Setup to cancel",
    "back": "Setup cancelled",
    "then": "Mark the setup as called off."
   },
   {
    "when": "An approved event needs heating or cooling.",
    "needs": "energy",
    "out": "Heating and cooling times for events",
    "back": "Times set",
    "then": "Mark the booking as having air, or show which ones still need it."
   },
   {
    "when": "An approved booking has a balance to bill.",
    "needs": "business_office",
    "out": "Rental invoices to send",
    "back": "Payments received",
    "then": "Record each payment on its booking and lower the balance."
   },
   {
    "when": "A payment is recorded and must reach the ledger.",
    "needs": "business_office",
    "out": "Rental payments to post",
    "back": "Payments posted",
    "then": "Mark each payment as posted, so it is not sent twice."
   },
   {
    "when": "The event is over and the deposit goes back.",
    "needs": "business_office",
    "out": "Deposits to return",
    "back": "Refunds paid",
    "then": "Close the booking and show the refund number to the renter."
   }
  ]
 },
 "projects": {
  "want": "Track bond projects from budget to finish",
  "win": "The Director sets up the bond, adds a roof project with its budget, sends a question to the architect, and records the answer.",
  "needs": [
   {
    "kind": "places",
    "why": "Your schools and buildings. Everything else points to one."
   },
   {
    "kind": "capital_programs",
    "why": "Each bond or capital fund the projects sit under."
   },
   {
    "kind": "funding_sources",
    "why": "Where the money for each project comes from."
   },
   {
    "kind": "capital_projects",
    "why": "The projects, how each one is built, and when it should finish. Load the bond program first."
   },
   {
    "kind": "project_budgets",
    "why": "The budget for each project by cost code and funding source. Everything spent is measured against it. Use the project number, such as CP-101, not its name."
   }
  ],
  "better": [
   {
    "kind": "people",
    "why": "A change order needs a second person to approve it. A pay application needs three people: one enters it, one certifies it, one approves it. A System Architect loads this one."
   },
   {
    "kind": "vendors",
    "why": "Contractor names. The Construction Director may load this sheet from Core once the hat problem below is fixed."
   },
   {
    "kind": "bond_sales",
    "why": "Bonds already sold against each proposition."
   },
   {
    "kind": "cost_codes",
    "why": "Your own cost codes, if you use them."
   },
   {
    "kind": "construction_contracts",
    "why": "Contracts already signed, so change orders and pay applications have a home."
   },
   {
    "kind": "schedule_of_values",
    "why": "The lines a contractor bills against."
   },
   {
    "kind": "project_spending",
    "why": "What was already spent before you started here."
   },
   {
    "kind": "pay_app_payments",
    "why": "Payments your finance program made, so a pay application can close."
   }
  ],
  "later": [
   {
    "kind": "account_codes",
    "why": "Ties a funding source to the ledger. Only Finance may load it."
   },
   {
    "kind": "contracts",
    "why": "Contracts bring change orders and pay applications to life."
   },
   {
    "kind": "unit_costs",
    "why": "What work costs for each unit, for the capital plan."
   },
   {
    "kind": "facility_needs",
    "why": "What an assessment said each building needs."
   },
   {
    "kind": "campus_capacity",
    "why": "How many students each campus was built for."
   },
   {
    "kind": "handover_equipment",
    "why": "The contractor's equipment list when a project closes out."
   }
  ],
  "settings": [
   {
    "key": "capital_delivery_methods",
    "recommend": [
     "Competitive sealed proposals",
     "Construction manager at risk",
     "Construction manager agent",
     "Design-build",
     "Job order contracting",
     "Competitive bidding",
     "Cooperative purchasing"
    ],
    "say": "Keep the full list.",
    "source": "Gov't Code 2269 delivery methods, plus competitive bidding and cooperatives (TEC 44.031)."
   },
   {
    "key": "public_bond_dashboard",
    "recommend": false,
    "say": "Keep the public page off until the budgets and spending are checked, then turn it on.",
    "source": "Publish program and project totals on a public page anyone can open, with no sign-in."
   },
   {
    "key": "prompt_pay_days",
    "recommend": 30,
    "say": "Use 30 days unless your board meets once a month or less often.",
    "source": "Tex. Gov't Code § 2251.021: a payment is overdue on the 31st day after the later of delivery, completion or the invoice; on the 46th day for a political subdivision whose governing body meets once a month or less often. The district chooses which applies to it."
   }
  ],
  "empty": {
   "Overview": {
    "say": "No bond program yet. Start on Funding: add the program and what voters approved. Then load your projects.",
    "kind": null
   },
   "Projects": {
    "say": "No projects yet. Load a list with each project's school, how it is built and its dates. The bond program must be there first.",
    "kind": "capital_projects"
   },
   "Change orders": {
    "say": "No change orders. They start from a contract, so set up a contract on a project first.",
    "kind": "contracts"
   },
   "Pay applications": {
    "say": "No pay applications. Set up a contract and its schedule of values first.",
    "kind": "contracts"
   },
   "RFIs and submittals": {
    "say": "No open questions. Load a project, then press New RFI to ask the design team something.",
    "kind": "capital_projects"
   },
   "Board report": {
    "say": "Nothing to report this month. Change orders and budget changes you approve will show here.",
    "kind": null
   },
   "Funding": {
    "say": "No programs yet. Add the bond or fund, then each proposition and the amount voters approved.",
    "kind": null
   }
  },
  "edges": [
   {
    "when": "The board approves a contract and the project must carry it.",
    "needs": "business_office",
    "out": "Contracts to set up",
    "back": "Contracts from purchasing",
    "then": "Set up the contract on the project and commit the money against its budget line."
   },
   {
    "when": "A project needs a purchase order, such as for a survey.",
    "needs": "business_office",
    "out": "Project purchases to make",
    "back": "Purchase orders issued",
    "then": "Count the order as committed money on its budget line."
   },
   {
    "when": "A pay application is approved and the contractor must be paid.",
    "needs": "business_office",
    "out": "Pay applications to pay",
    "back": "Contractor payments",
    "then": "Mark the pay application Paid and post the money as spent by cost code."
   },
   {
    "when": "Money was spent on a project in the finance program.",
    "needs": "business_office",
    "out": "Project budgets and spending",
    "back": "Project spending from finance",
    "then": "Post each line once, by its reference number."
   },
   {
    "when": "A change order goes over the budget the board approved.",
    "needs": "governance",
    "out": "Change orders for the board agenda",
    "back": "Board action",
    "then": "Put the board's action on the change order, ready for the Director to approve."
   },
   {
    "when": "A bond series is sold and the debt must be tracked.",
    "needs": "business_office",
    "out": "Bond sales",
    "back": "Debt record",
    "then": "Show the debt reference beside the sale."
   },
   {
    "when": "A project is accepted and its equipment moves to Maintenance.",
    "needs": "work_orders",
    "out": "Finished projects",
    "back": "New equipment",
    "then": "List what was handed over on the finished project."
   }
  ]
 },
 "energy": {
  "want": "Find the energy waste in our bills",
  "win": "Load four months of bills for one electric account. The check finds the bill that jumped, and a person looks into it and closes it.",
  "needs": [
   {
    "kind": "utility_providers",
    "why": "The companies that send the bills. Leave the vendor key blank for now."
   },
   {
    "kind": "utility_accounts",
    "why": "One row for each account number. Bills are matched to it. Leave the ledger account blank for now."
   },
   {
    "kind": "utility_bills",
    "why": "Past bills, so a new one can be compared. Four are enough to show a jump. Fifteen months or more gives a forecast."
   }
  ],
  "better": [
   {
    "kind": "places",
    "why": "Your schools and buildings. Everything else points to one."
   },
   {
    "kind": "people",
    "why": "Someone other than the person who entered a flagged bill must review it. A System Architect loads this one."
   },
   {
    "kind": "energy_sites",
    "why": "Each building and its floor area, for use per square foot."
   },
   {
    "kind": "utility_meters",
    "why": "Ties an account to the building it serves. Without it, building costs and budgets stay blank."
   },
   {
    "kind": "utility_bill_payments",
    "why": "What your finance program paid, so a bill can close."
   },
   {
    "kind": "energy_budgets",
    "why": "The budget for each building by month, so you see who is over."
   },
   {
    "kind": "meter_readings",
    "why": "Readings for many meters at once."
   }
  ],
  "later": [
   {
    "kind": "energy_equipment",
    "why": "Air handlers and chillers to watch once a gateway is running in the district."
   },
   {
    "kind": "weather_days",
    "why": "Makes a hot month fair to compare with a mild one."
   }
  ],
  "settings": [
   {
    "key": "energy_fiscal_start_month",
    "recommend": 9,
    "say": "Set the month your fiscal year starts. Nine is September. Use 7 if yours starts in July.",
    "source": "The month the district's fiscal year starts (1 to 12). Set it to match the district's adopted fiscal year."
   },
   {
    "key": "energy_bill_jump_pct",
    "recommend": 25,
    "say": "Flag a bill that costs a quarter more a day than usual.",
    "source": "A district choice. No law sets it. A bill this far above the account's own average cost per day raises an exception."
   },
   {
    "key": "energy_bill_grace_days",
    "recommend": 10,
    "say": "Ask about a bill once it is ten days late.",
    "source": "A district choice. No law sets it. A bill this many days later than its account's usual cycle is reported missing."
   },
   {
    "key": "energy_min_exception_dollars",
    "recommend": 50,
    "say": "Leave out problems worth under $50 a month.",
    "source": "A district choice. No law sets it. Problems estimated below this much a month are not raised."
   },
   {
    "key": "energy_night_start_hour",
    "recommend": 22,
    "say": "Set the hour your buildings should be empty.",
    "source": "A district choice. No law sets it. Equipment running between this hour and the morning hour is reported. Building schedules replace this in a later phase."
   }
  ],
  "empty": {
   "Command center": {
    "say": "Nothing to look at yet. Load your providers, accounts and at least four months of bills, then press Run the checks now.",
    "kind": "utility_bills"
   },
   "Equipment": {
    "say": "No equipment yet. This screen can wait. It is for watching air handlers and chillers once a gateway is running.",
    "kind": "energy_equipment"
   },
   "Accounts and meters": {
    "say": "No accounts yet. Load your providers first, then one row for each account number on your bills.",
    "kind": "utility_accounts"
   },
   "Bills": {
    "say": "No bills yet. Load the last 15 months if you can. Then each new bill is checked against your own history.",
    "kind": "utility_bills"
   },
   "Budget and forecast": {
    "say": "No budgets yet. Load each building's utility budget by month. Link each meter to its building so costs land in the right place.",
    "kind": "energy_budgets"
   }
  },
  "edges": [
   {
    "when": "A bill is checked and ready to pay.",
    "needs": "business_office",
    "out": "Utility bills to pay",
    "back": "Utility bills paid",
    "then": "Mark the bill as sent or paid, with the finance number, so it is not sent twice."
   },
   {
    "when": "A waste problem needs someone to fix equipment.",
    "needs": "work_orders",
    "out": "Energy problems to fix",
    "back": "Repair status",
    "then": "Show the repair number on the problem. When it is done, close it and raise it again if the waste comes back."
   },
   {
    "when": "Equipment here should match the district's asset list.",
    "needs": "work_orders",
    "out": "Energy equipment",
    "back": "Asset numbers",
    "then": "Keep the asset number beside the equipment."
   },
   {
    "when": "Finance builds next year's utility budget.",
    "needs": "business_office",
    "out": "Utility cost and forecast by building",
    "back": "Adopted utility budgets",
    "then": "Load it as the new budget, and measure bills against it."
   }
  ]
 },
 "transportation": {
  "want": "Run our bus routes and check our buses",
  "win": "Load the buses, stops and runs, put a bus on a route, and record its morning inspection.",
  "needs": [
   {
    "kind": "places",
    "why": "Your schools and buildings. Everything else points to one."
   },
   {
    "kind": "transportation_vehicles",
    "why": "The buses, and how many each can carry."
   },
   {
    "kind": "transportation_stops",
    "why": "Each stop and its point on the map."
   },
   {
    "kind": "transportation_runs",
    "why": "The stops in order for each morning and afternoon run. This makes the routes too. Put semicolons between stops."
   }
  ],
  "better": [
   {
    "kind": "org_units",
    "why": "Departments and who leads them. Schools and buildings already puts each school on the org chart."
   },
   {
    "kind": "people",
    "why": "Drivers must be staff in the Transportation department first, each with an employee id. A System Architect loads this one."
   },
   {
    "kind": "transportation_depots",
    "why": "Where the buses park, if there is more than one place."
   },
   {
    "kind": "transportation_bell_times",
    "why": "Bell times, so a late run is noticed."
   },
   {
    "kind": "transportation_drivers",
    "why": "Says who drives, so the day's coverage list works."
   },
   {
    "kind": "driver_credentials",
    "why": "Licences, physicals and training dates for each driver."
   },
   {
    "kind": "transportation_checklist",
    "why": "Your own pre-trip and post-trip list."
   }
  ],
  "later": [
   {
    "kind": "school_calendar",
    "why": "Tells the coverage list which days are school days, and starts the state report year."
   },
   {
    "kind": "transportation_riders",
    "why": "Puts each student on a run and stop. It does not work until students come from Student Records."
   }
  ],
  "settings": [
   {
    "key": "transportation_driver_credentials",
    "recommend": [],
    "say": "Leave this empty until driver credentials are loaded. Any name here makes every driver Not ready.",
    "source": "A district choice. What a driver needs is on What the rules ask (Drivers); the district names the Human Resource records that show it."
   },
   {
    "key": "transportation_measuring_standard",
    "recommend": null,
    "say": "Write one sentence that says where you measure from and to. A new district starts with none.",
    "source": "A district choice. The agency asks that distance be measured consistently, between a landmark at the campus and one at the residence (handbook, as read through a summary)."
   },
   {
    "key": "transportation_gps_provider",
    "recommend": "Simulator",
    "say": "Leave the simulator until your bus GPS account is connected.",
    "source": "A district choice. Real GPS feeds are the district's own."
   },
   {
    "key": "transportation_late_minutes",
    "recommend": 10,
    "say": "Call a bus late at ten minutes.",
    "source": "A district choice. No law sets it."
   },
   {
    "key": "transportation_bell_margin_minutes",
    "recommend": 10,
    "say": "Aim to arrive ten minutes before the bell.",
    "source": "A district choice. No law sets it."
   },
   {
    "key": "transportation_family_late_email",
    "recommend": false,
    "say": "Keep late emails to families off until riders and contacts are right.",
    "source": "A district choice. Off until the district decides to send it."
   }
  ],
  "empty": {
   "Overview": {
    "say": "No routes yet. Load your schools, buses, stops and runs, in that order.",
    "kind": "transportation_runs"
   },
   "Riders": {
    "say": "No riders yet. Riders come from Student Records. If that stack is off, load a list from your student system.",
    "kind": "transportation_riders"
   },
   "Stops and routes": {
    "say": "No routes yet. Load your stops first, then one row for each run with its stops in order.",
    "kind": "transportation_stops"
   },
   "Map": {
    "say": "Nothing to draw yet. Stops show here once each has a point on the map.",
    "kind": "transportation_stops"
   },
   "Drivers": {
    "say": "No drivers yet. Add your drivers as Transportation staff, then load this list with their employee ids.",
    "kind": "transportation_drivers"
   },
   "Fleet": {
    "say": "No buses yet. Load a list with each bus number, kind and seats. Then add your inspection checklist.",
    "kind": "transportation_vehicles"
   },
   "Trips": {
    "say": "No trips yet. A campus presses Ask for a bus. Each trip needs a budget account to charge.",
    "kind": "account_codes"
   },
   "Special transportation": {
    "say": "No riders here yet. This list needs riders first, then what each plan asks of the ride.",
    "kind": "transportation_riders"
   },
   "Incidents": {
    "say": "No incidents. Press Report an incident when something happens on a bus or route.",
    "kind": null
   },
   "State reports": {
    "say": "No school year yet. Set up the school calendar, then enter odometer readings and rider counts.",
    "kind": "school_calendar"
   },
   "My bus": {
    "say": "This screen is for a driver or an aide. Name your drivers first, and each will see their own route.",
    "kind": "transportation_drivers"
   }
  },
  "edges": [
   {
    "when": "A student enrolls, moves or leaves, and needs a bus.",
    "needs": "student_records",
    "out": "Runs, stops and seats",
    "back": "Riders from the student system",
    "then": "Add or end each rider and put them on the run and stop. List the ones with no run."
   },
   {
    "when": "Riders are assigned and the campus and the student system need the bus.",
    "needs": "student_records",
    "out": "Bus assignments",
    "back": "Assignments received",
    "then": "Mark each one as sent."
   },
   {
    "when": "A bus fails its inspection.",
    "needs": "work_orders",
    "out": "Bus repairs needed",
    "back": "Bus repairs done",
    "then": "Show the shop's number and note on Fleet, and ask a person to put the bus back in service."
   },
   {
    "when": "A driver's licence, physical or certificate must be on file.",
    "needs": "hr",
    "out": "Drivers to check",
    "back": "Driver credentials",
    "then": "Show each as valid, expiring or missing, and keep a driver with an expired one off a route."
   },
   {
    "when": "A driver is off and the route needs cover.",
    "needs": "hr",
    "out": "Routes and drivers for the day",
    "back": "Drivers off",
    "then": "Mark those routes as needing cover."
   },
   {
    "when": "A campus asks for a trip bus.",
    "needs": "business_office",
    "out": "Trips to charge",
    "back": "Trip charges posted",
    "then": "Mark the trip as charged, with the finance number."
   },
   {
    "when": "A student's behavior on the bus must go to the campus.",
    "needs": "student_records",
    "out": "Bus incidents for the campus",
    "back": "Campus answers",
    "then": "Show the campus answer on the incident and close it. Leave the story out of the file. A person shares that by hand."
   }
  ]
 },
 "safety": {
  "want": "Check our doors and drills, and prove it",
  "win": "A campus walks its exterior doors, records the week, and the fire drill it held is checked off the calendar.",
  "needs": [
   {
    "kind": "places",
    "why": "Your schools and buildings. Everything else points to one."
   },
   {
    "kind": "safety_doors",
    "why": "The numbered doors at each campus. The weekly walk goes door by door."
   }
  ],
  "better": [
   {
    "kind": "org_units",
    "why": "The school must be on the org chart as a campus. Until then most screens say they are \"not yours to see.\" A System Architect loads this one."
   },
   {
    "kind": "people",
    "why": "The principal of each campus owns its duties and hears about problems. A repair must also be checked by someone other than the fixer. A System Architect loads this one."
   },
   {
    "kind": "safety_campuses",
    "why": "Facts about each campus the state rules ask for."
   },
   {
    "kind": "safety_equipment",
    "why": "Panic alerts, radios, AEDs and the rest, with their check dates."
   },
   {
    "kind": "safety_drills",
    "why": "Drills already held this year, so none is counted as missed."
   }
  ],
  "later": [
   {
    "kind": "records",
    "why": "Zone and other notes for each school can be added at any time."
   }
  ],
  "settings": [
   {
    "key": "safety_year_starts",
    "recommend": "08-01",
    "say": "Set the day your school year starts. Drills and yearly duties count from it.",
    "source": "A district choice. The drill rule counts by school year and by semester (19 TAC 103.1209). The district's own calendar says when those begin."
   },
   {
    "key": "safety_second_semester_starts",
    "recommend": "01-01",
    "say": "Set the day your spring semester starts.",
    "source": "A district choice. See the school year setting."
   },
   {
    "key": "safety_recheck_days",
    "recommend": 5,
    "say": "Check a repair again within five days.",
    "source": "District's own choice. The rule says to fix what does not work promptly and sets no number of days."
   },
   {
    "key": "safety_inspection_entry_days",
    "recommend": 7,
    "say": "Enter each door walk within a week.",
    "source": "District's own choice. The rule asks for the inspection each week and sets no day for writing it down."
   },
   {
    "key": "safety_equipment_test_days",
    "recommend": 90,
    "say": "Test equipment every 90 days.",
    "source": "The district's own practice. No source read sets how often equipment is tested."
   },
   {
    "key": "safety_public_request_route",
    "recommend": "Records officer",
    "say": "Send every public request for a safety record to your records officer, and ask counsel to confirm.",
    "source": "Counsel question C3, not yet answered. Default from the design's recommendation: every public request for a safety record goes to the district's records officer."
   }
  ],
  "empty": {
   "Today": {
    "say": "Nothing is due yet. Load your campuses, save a profile for each on Setup, then build this year's calendar.",
    "kind": "org_units"
   },
   "Calendar": {
    "say": "No duties yet. Set up your campuses first, then press Add what is missing for this year.",
    "kind": "org_units"
   },
   "Doors": {
    "say": "No campus yet. Load your campuses, then the numbered doors at each one.",
    "kind": "safety_doors"
   },
   "Drills": {
    "say": "No campus yet. Once a campus is set up, this screen shows the drills it owes and lets you log each one.",
    "kind": "org_units"
   },
   "Plans": {
    "say": "No plans yet. Load your campuses, then add the district plan and where it is kept.",
    "kind": "org_units"
   },
   "Committee": {
    "say": "No one is seated yet. Press Change the seats and fill in each seat the rule names.",
    "kind": null
   },
   "Audits and findings": {
    "say": "No audits yet. Load your campuses, then record your last audit and anything still open from it.",
    "kind": "org_units"
   },
   "People": {
    "say": "Nothing is recorded yet. Record how many staff have finished mental health training, and the officer at each campus.",
    "kind": null
   },
   "Equipment": {
    "say": "No equipment yet. Load your campuses, then add the panic alerts, radios and AEDs at each one.",
    "kind": "org_units"
   },
   "Threat teams": {
    "say": "No teams yet. Load your campuses and staff, then add the members of each team.",
    "kind": "people"
   },
   "Events": {
    "say": "No events yet. Load your campuses, then plan any event that expects more than 250 people.",
    "kind": "org_units"
   },
   "Incidents": {
    "say": "No incidents. Load your campuses first. This screen keeps the record and does not send alerts.",
    "kind": "org_units"
   },
   "Evidence": {
    "say": "Nothing is filed yet. Reports fill in as you record doors, drills and plans.",
    "kind": "org_units"
   },
   "Report a problem": {
    "say": "No campus to choose yet. Load your campuses so staff can say where the problem is.",
    "kind": "org_units"
   },
   "Setup": {
    "say": "No campuses yet. A System Architect loads your schools and puts them on the org chart. Then save a profile for each.",
    "kind": null
   }
  },
  "edges": [
   {
    "when": "A door does not latch and needs a repair.",
    "needs": "work_orders",
    "out": "Door and lock repairs needed",
    "back": "Door and lock repairs done",
    "then": "Move the report to Fixed, awaiting re-check, and ask someone other than the fixer to check the door."
   },
   {
    "when": "A panic alert, radio or AED fails its test.",
    "needs": "work_orders",
    "out": "Safety equipment to repair",
    "back": "Safety equipment repaired",
    "then": "Move it to its re-check, then record a new test."
   },
   {
    "when": "The state sends a finding that must go to the board.",
    "needs": "governance",
    "out": "Safety findings for the board agenda",
    "back": "Board agenda items",
    "then": "Fill in the board step on the finding. Leave the details of the weakness out of the file."
   },
   {
    "when": "The board must renew its exception for an armed officer.",
    "needs": "governance",
    "out": "Officer exceptions to renew",
    "back": "Board action on exceptions",
    "then": "Record the board's action and mark the duty done."
   },
   {
    "when": "An emergency ends and students go home from another site.",
    "needs": "student_records",
    "out": "Reunification record",
    "back": "Student roster and who may pick up",
    "then": "Use the list only for that reunification, record who each student left with, then erase the list."
   },
   {
    "when": "The district certifies how it spent the safety allotment.",
    "needs": "business_office",
    "out": "Safety allotment certification",
    "back": "Safety allotment spending",
    "then": "Show the amounts and their references on the allotment report."
   }
  ]
 },
 "business_office": {
  "want": "Buy things, pay bills and close the books",
  "win": "One small purchase goes from request to purchase order to delivery to a paid bill, with a different person at each step.",
  "needs": [
   {
    "kind": "people",
    "why": "No one may approve their own work. The run took five people: one asks and receives, one approves the order, one enters the bill, one approves it, one releases the payment."
   },
   {
    "kind": "vendors",
    "why": "The order has to go to someone. One vendor is enough."
   },
   {
    "kind": "account_codes",
    "why": "Every purchase is charged to an account. One supply account is enough for a first order."
   },
   {
    "kind": "budgets",
    "why": "A purchase stops when its account has no money left. One budget line is enough."
   }
  ],
  "better": [
   {
    "kind": "org_units",
    "why": "Names your chiefs and who reports to them. Bills of $25,000 or more need your CFO, and only your CFO changes the finance settings."
   },
   {
    "kind": "approval_paths",
    "why": "Names who may take each official action, beyond the suggested list. The finance settings stay with your CFO."
   },
   {
    "kind": "budget_organizations",
    "why": "Shows each principal only their own budget lines."
   },
   {
    "kind": "coding_rules",
    "why": "Lets a teacher pick Classroom supplies and never see an account code."
   },
   {
    "kind": "contracts",
    "why": "Lets a purchase go under a board approved limit in place of a new bid."
   },
   {
    "kind": "open_purchase_orders",
    "why": "Brings over orders you already placed, so the money stays set aside."
   },
   {
    "kind": "open_invoices",
    "why": "Brings over bills you still owe, so none is paid twice."
   },
   {
    "kind": "bank_accounts",
    "why": "Links payments and deposits to the right bank account."
   },
   {
    "kind": "opening_balances",
    "why": "Gives the ledger its starting cash and fund balance. A second person posts it."
   },
   {
    "kind": "payroll_people",
    "why": "Who to pay and how much, when Human Resource is another program."
   },
   {
    "kind": "payroll_hours",
    "why": "Hours and unpaid days for each pay period from another program."
   }
  ],
  "later": [
   {
    "kind": "places",
    "why": "Your schools and buildings. Everything else points to one."
   },
   {
    "kind": "vendor_compliance",
    "why": "Tracks W-9s and other vendor papers by due date."
   },
   {
    "kind": "contract_rules",
    "why": "Adds your own rules to contract review."
   },
   {
    "kind": "inventory",
    "why": "Tracks the warehouse and tells you when to reorder."
   },
   {
    "kind": "pay_groups",
    "why": "Needed only when you run payroll here."
   },
   {
    "kind": "deduction_codes",
    "why": "Needed only when you run payroll here."
   },
   {
    "kind": "person_deductions",
    "why": "Needed only when you run payroll here."
   },
   {
    "kind": "payroll_ytd",
    "why": "Needed only when you start payroll in the middle of a year."
   },
   {
    "kind": "payroll_register",
    "why": "Compares old paychecks with new ones before you switch."
   },
   {
    "kind": "records",
    "why": "Lists the items you keep in the warehouse."
   },
   {
    "kind": "vendor_bank_details",
    "why": "Needed only for vendors you pay electronically."
   },
   {
    "kind": "journal_templates",
    "why": "Saves entries that are the same every month."
   },
   {
    "kind": "bank_statement_lines",
    "why": "Matches the bank's list to your books each month."
   },
   {
    "kind": "history_summaries",
    "why": "Shows past years beside this year."
   },
   {
    "kind": "old_trial_balance",
    "why": "Compares the old program with this one before you switch."
   },
   {
    "kind": "asset_classes",
    "why": "Give each class its useful life, so depreciation can be worked out."
   },
   {
    "kind": "capital_assets",
    "why": "The register from your last system, by tag."
   },
   {
    "kind": "open_order_lines",
    "why": "Open orders that have more than one line. Use this or Open purchase orders for an order, not both."
   },
   {
    "kind": "finance_history",
    "why": "Years already closed, for the forecast."
   },
   {
    "kind": "cash_months",
    "why": "Cash by month, for the cash flow forecast."
   },
   {
    "kind": "peer_districts",
    "why": "Districts like yours, to compare with."
   },
   {
    "kind": "peer_money",
    "why": "What those districts spend, from public figures."
   }
  ],
  "settings": [
   {
    "key": "fiscal_year_start_month",
    "recommend": 7,
    "say": "Say July or September first. Every budget line and balance depends on it.",
    "source": "Fiscal year starts July 1 (district budget calendar)."
   },
   {
    "key": "board_threshold",
    "recommend": null,
    "say": "Enter the amount in your own CH(LOCAL) with the minutes that adopted it. The starting 50,000 dollars is only an example.",
    "source": "CH(LOCAL), the district's purchasing policy. Purchases and contracts at or above this amount need board approval, and a purchase that would reach it without a contract is held for a procurement. A district may set this below the state competitive threshold (Tex. Educ. Code § 44.031(a)), never above it."
   },
   {
    "key": "default_limits",
    "recommend": {
     "Manager": 25000,
     "Assistant Director": 50000
    },
    "say": "Keep these limits if they fit, or lower them for a small office.",
    "source": "District default approval limits. Directors default to the board threshold. Set by the CFO."
   },
   {
    "key": "ap_second_approval",
    "recommend": 25000,
    "say": "Ask for a chief's second approval on bills of $25,000 or more.",
    "source": "Invoices at or above this amount need a second approval. Set by the CFO."
   },
   {
    "key": "payroll_social_security",
    "recommend": null,
    "say": "Answer yes or no only if you will run payroll here. Payroll can't figure the tax until you do.",
    "source": "A fact about the district: whether it takes part in Social Security. Until it is set, Social Security tax cannot be figured."
   },
   {
    "key": "prompt_pay_days",
    "recommend": 30,
    "say": "Use 30 days, unless your Board meets once a month or less and your counsel agrees on 45.",
    "source": "Tex. Gov't Code § 2251.021: a payment is overdue on the 31st day after the later of delivery, completion or the invoice; on the 46th day for a political subdivision whose governing body meets once a month or less often. The district chooses which applies to it."
   }
  ],
  "empty": {
   "Overview": {
    "say": "Eight steps are listed here. For a first purchase you need only four things: staff, accounts, one budget line and one vendor.",
    "kind": "people"
   },
   "Budget": {
    "say": "Load this year's budget: the account and the amount. Load the chart of accounts first.",
    "kind": "budgets"
   },
   "Next year's budget": {
    "say": "Nothing started yet. Come back when this year's budget is loaded, then press Start a version.",
    "kind": "budgets"
   },
   "Chart of accounts": {
    "say": "Load your account list. Your old program can export it. Every other money screen depends on this one.",
    "kind": "account_codes"
   },
   "Requisitions": {
    "say": "No requests yet. Press New requisition and ask for one small thing to try it out.",
    "kind": null
   },
   "Purchase orders": {
    "say": "Orders show here once a request is approved. Load Open purchase orders to bring over the ones you already placed.",
    "kind": "open_purchase_orders"
   },
   "Contracts": {
    "say": "Load your Board approved contracts and what is left on each one.",
    "kind": "contracts"
   },
   "Contract review": {
    "say": "Send in a contract before anyone signs it. Nothing has to be loaded first.",
    "kind": null
   },
   "Procurements": {
    "say": "A quote or bid starts here when a purchase is too large to just order. Check your Board limit in Settings first.",
    "kind": null
   },
   "Vendors": {
    "say": "Load your vendor list. Start with the ones you paid this year.",
    "kind": "vendors"
   },
   "Inventory": {
    "say": "Skip this if you have no warehouse. If you do, list your items on Shared records, then load the counts.",
    "kind": "inventory"
   },
   "Accounts payable": {
    "say": "No bills yet. Press Enter invoice, or load Open invoices to bring over what you still owe.",
    "kind": "open_invoices"
   },
   "Payment runs": {
    "say": "A run collects approved bills. Approve one on Accounts payable first. A different person must release it.",
    "kind": null
   },
   "Payroll": {
    "say": "Skip this if another program pays your staff. To pay staff here you need Human Resources, or a file of people and pay.",
    "kind": "pay_groups"
   },
   "Pay runs": {
    "say": "No pay runs yet. A run needs a pay group with people in it.",
    "kind": "pay_groups"
   },
   "Payroll setup": {
    "say": "Add a pay group, then bring in people and their pay.",
    "kind": "pay_groups"
   },
   "Bank and tax files": {
    "say": "Files are made from released pay. Release a pay run first, then enter the district's own details here.",
    "kind": "pay_groups"
   },
   "Cards and travel": {
    "say": "No cards or trips yet. Issue a card, or ask for a trip, to begin.",
    "kind": null
   },
   "Payments by year": {
    "say": "This fills in when you release payments. It counts only what was paid from this program.",
    "kind": null
   },
   "Journal": {
    "say": "Load opening balances to start the books. After that, each approved bill and payment posts here.",
    "kind": "opening_balances"
   },
   "General ledger": {
    "say": "This fills in from orders and bills. Load the budget first, so spending has something to compare with.",
    "kind": "budgets"
   },
   "Financial statements": {
    "say": "Statements show once something is posted. Load opening balances and have a second person post them.",
    "kind": "opening_balances"
   },
   "Year end": {
    "say": "Nothing to close yet. This screen lists what is in the way as the year ends.",
    "kind": null
   },
   "Receipts": {
    "say": "Write a receipt when money comes in. Load your bank accounts first, so it can be deposited.",
    "kind": "bank_accounts"
   },
   "Receivables": {
    "say": "No one owes the district yet. Press Bill someone to send a first bill.",
    "kind": null
   },
   "Activity funds": {
    "say": "No campus accounts yet. Finance opens each one from an account in the chart.",
    "kind": "account_codes"
   },
   "Investments": {
    "say": "Load your adopted investment policy here first. Nothing can be recorded until a chief confirms it.",
    "kind": null
   },
   "Grants": {
    "say": "Press Add a grant for each award. You need its award number, its dates and its fund.",
    "kind": null
   },
   "Capital assets": {
    "say": "Set your dollar limit for assets in Settings, then add what you already own.",
    "kind": null
   },
   "Leases": {
    "say": "Add each lease with its dates and payments. Skip this if you have none.",
    "kind": null
   },
   "Debt": {
    "say": "Add each bond or note with its payment schedule. Skip this if you have none.",
    "kind": null
   },
   "Working papers": {
    "say": "These fill in from the ledger. Load opening balances first.",
    "kind": "opening_balances"
   },
   "Board report": {
    "say": "This month's report needs a budget and a bank account. Load both and it fills in.",
    "kind": "budgets"
   },
   "Bank accounts": {
    "say": "Add your main operating account. Enter only the last four digits.",
    "kind": "bank_accounts"
   },
   "Bank reconciliation": {
    "say": "Load last month's bank statement as a sheet. Add the bank account first.",
    "kind": "bank_statement_lines"
   },
   "Switching over": {
    "say": "Use this when you leave your old program. Load open orders, open bills and opening balances.",
    "kind": "opening_balances"
   }
  },
  "edges": [
   {
    "when": "A purchase order is issued and the vendor has to receive it.",
    "needs": "another_program",
    "out": "Purchase orders to send",
    "back": "Vendor confirmations",
    "then": "Keep the vendor's number on the order and show the expected date to the person who asked."
   },
   {
    "when": "A payment run is released and the bank has to know which checks are good.",
    "needs": "another_program",
    "out": "Checks issued, for the bank",
    "back": "Bank statement",
    "then": "Match each line to its payment and show only what did not match. The Bank statement lines sheet already does this."
   },
   {
    "when": "Payday comes and the people and their pay are in another program.",
    "needs": "hr",
    "out": "People to pay, blank to fill in",
    "back": "People and pay",
    "then": "Add each person to payroll with where the number came from. A second person approves the file before any run uses it."
   },
   {
    "when": "The pay period ends and the hours are in another time clock.",
    "needs": "hr",
    "out": "Hours needed for this pay run",
    "back": "Approved hours and unpaid days",
    "then": "Put approved hours in the draft pay run. List anyone with no hours before it is submitted."
   },
   {
    "when": "Another program or a payroll company pays staff, and the books need the total.",
    "needs": "another_program",
    "out": "Payroll accounts to charge",
    "back": "Payroll totals by account",
    "then": "Draft one balanced journal entry. A second person posts it."
   },
   {
    "when": "A purchase reaches the Board's limit and needs a vote.",
    "needs": "governance",
    "out": "Items for the Board",
    "back": "Board votes",
    "then": "If approved, record the contract with its limit and release the held request. If not, return the request with the reason."
   },
   {
    "when": "A purchase would go past what the Board approved on a contract.",
    "needs": "governance",
    "out": "Contracts that need a higher limit",
    "back": "New contract limits",
    "then": "Raise the limit, keep the vote on the contract, and check the stopped requests again."
   },
   {
    "when": "The district buys here but keeps its ledger in another program.",
    "needs": "another_program",
    "out": "Journal entries to post",
    "back": "Entries posted",
    "then": "Mark each entry as posted there, so it is not sent twice."
   },
   {
    "when": "Next year's budget needs salaries and open jobs.",
    "needs": "hr",
    "out": "Positions to price",
    "back": "Positions and pay for next year",
    "then": "Fill the salary lines of the budget version and list the vacancies."
   },
   {
    "when": "A group pays to use a gym.",
    "needs": "facility_rentals",
    "out": "Rental bills paid",
    "back": "Rental charges to bill",
    "then": "Open one receivable for each charge and send back the paid date."
   },
   {
    "when": "A repair uses a part from the warehouse.",
    "needs": "work_orders",
    "out": "Stock on hand",
    "back": "Parts used",
    "then": "Take the parts out of stock and draft a reorder when an item reaches its reorder point."
   },
   {
    "when": "The year ends and the auditor asks for the books.",
    "needs": "another_program",
    "out": "Audit working papers",
    "back": "Audit adjustments",
    "then": "Draft each adjustment for the closing month. A second person posts it."
   }
  ]
 },
 "planning_funding": {
  "want": "Write the improvement plan and track results",
  "win": "A principal writes one campus plan with a need, a goal, a measure and a strategy, and a second person approves it.",
  "needs": [
   {
    "kind": "places",
    "why": "Your schools and buildings. Everything else points to one."
   },
   {
    "kind": "people",
    "why": "One person writes the plan and a different person approves it. A principal needs the Principal job title at the campus."
   }
  ],
  "better": [
   {
    "kind": "org_units",
    "why": "A plan can start only for a campus on the org chart."
   },
   {
    "kind": "planning_priorities",
    "why": "Ties each goal to something the Board cares about, so money and results add up."
   },
   {
    "kind": "planning_review_windows",
    "why": "Sets the dates when progress is reviewed. Everyone then sees what is due."
   },
   {
    "kind": "planning_lines",
    "why": "This year's plan, already written somewhere else."
   },
   {
    "kind": "planning_needs",
    "why": "Needs you found in your data review."
   },
   {
    "kind": "planning_money",
    "why": "Money planned behind each strategy."
   },
   {
    "kind": "planning_results",
    "why": "Results for each objective, as they come in."
   }
  ],
  "later": [
   {
    "kind": "records",
    "why": "Loads account codes from Core Import. You need them only if you want an account beside each planned amount."
   },
   {
    "kind": "planning_plans",
    "why": "A plan with its action steps. Use this or the plan by strategy, not both."
   }
  ],
  "settings": [
   {
    "key": "planning_progress_stale_days",
    "recommend": 60,
    "say": "Ask for a new result every 60 days.",
    "source": "A district choice. No law sets the number. An objective with no measurement in this many days is listed as needing an update. Educ. Code 11.253(d)(7) asks that progress be measured periodically and does not say how often."
   },
   {
    "key": "planning_escalate_days",
    "recommend": 7,
    "say": "Tell the plan's lead when a step is a week late.",
    "source": "A district choice. No law sets the number. An action step this many days past its due date is shown to whoever leads the plan. Nothing is reassigned by the system."
   },
   {
    "key": "federal_due_soon_days",
    "recommend": 14,
    "say": "Show grant papers two weeks before they are due.",
    "source": "A district choice. No law sets the number. A requirement due within this many days is listed as due soon."
   }
  ],
  "empty": {
   "Overview": {
    "say": "Add your campuses and two people, then start one campus plan. You can finish a short plan in one sitting.",
    "kind": "org_units"
   },
   "Plans": {
    "say": "No plans yet. Press Start a plan and pick one campus. Start small: one need, one goal, one measure and one strategy.",
    "kind": null
   },
   "Funding": {
    "say": "This fills in as you add money to a strategy in a plan. Any source works, such as Title I or the general fund.",
    "kind": null
   },
   "Progress": {
    "say": "No objectives yet. Write one in a plan with a starting number, a target and a date.",
    "kind": null
   },
   "Reviews": {
    "say": "Set the dates when you will review progress. Two or three a year is common. Load them, or add them here.",
    "kind": "planning_review_windows"
   },
   "Committees": {
    "say": "Set up the district committee first, then one for each campus. Add members and the first meeting date.",
    "kind": null
   },
   "What the law asks": {
    "say": "This list is here to read now. It shows which items your plans cover once you start one.",
    "kind": null
   },
   "Compliance": {
    "say": "Nothing to track yet. Add a grant, then turn on its requirement list.",
    "kind": null
   },
   "Grants": {
    "say": "No grants yet. Press Add a grant and enter the program, the year and the award. Skip this if you have none.",
    "kind": null
   },
   "Evidence": {
    "say": "Nothing is waiting for you. When someone assigns you a grant requirement, you add the paper here.",
    "kind": null
   },
   "Priorities": {
    "say": "Add the three to five things your Board cares about most. Goals can then point to them.",
    "kind": "planning_priorities"
   }
  },
  "edges": [
   {
    "when": "A plan is approved and its money has to go in the budget.",
    "needs": "business_office",
    "out": "Money planned in approved plans",
    "back": "Budget decisions",
    "then": "Show planned beside budgeted for each strategy, and list the ones that were cut."
   },
   {
    "when": "Midyear comes and people ask what has been spent.",
    "needs": "business_office",
    "out": "Strategies that need a spending update",
    "back": "Spending to date",
    "then": "Show spent beside planned, with the date of the file. Never change the approved plan."
   },
   {
    "when": "New test or attendance results arrive.",
    "needs": "student_records",
    "out": "Results we need",
    "back": "Results",
    "then": "Add each result to its objective and mark it on track, behind or met. Refuse any file with student names."
   },
   {
    "when": "The Board has to vote on the goals for the year.",
    "needs": "governance",
    "out": "Plan for the Board packet",
    "back": "Board vote on plans",
    "then": "Record the vote on the plan. If it was sent back, start a new version."
   },
   {
    "when": "Parents and the public ask to see the plan.",
    "needs": "another_program",
    "out": "Approved plan to post",
    "back": "Where it was posted",
    "then": "Keep the web address and date with the plan. They can also serve as evidence for a grant."
   },
   {
    "when": "The grant application is filed with the state.",
    "needs": "another_program",
    "out": "Grant facts for the application",
    "back": "Grant award",
    "then": "Update the award, add an amendment if it changed, and start the compliance list."
   },
   {
    "when": "A strategy needs a new person.",
    "needs": "hr",
    "out": "Jobs our plans ask for",
    "back": "Jobs approved",
    "then": "Show on the strategy whether the job is approved, posted or filled."
   }
  ]
 },
 "hr": {
  "want": "Know your staff, their certificates and their leave",
  "win": "Load one campus of staff with their certificates, and see at once whose certificate runs out next.",
  "needs": [
   {
    "kind": "places",
    "why": "Your schools and buildings. Everything else points to one."
   },
   {
    "kind": "people",
    "why": "Every HR record hangs on a person and their employee number. Loaded by the System Architect."
   },
   {
    "kind": "credential_types",
    "why": "Names the certificates you track."
   },
   {
    "kind": "positions",
    "why": "Says what job each person holds and which certificate it needs."
   },
   {
    "kind": "employees",
    "why": "Puts each person in their position with a hire date."
   },
   {
    "kind": "credentials",
    "why": "Holds the dates. This is what turns the list into a warning."
   }
  ],
  "better": [
   {
    "kind": "org_units",
    "why": "Puts campuses and chiefs on the chart, so the right person approves."
   },
   {
    "kind": "work_calendars",
    "why": "The days each group works. Nobody can ask for a day off without one."
   },
   {
    "kind": "clearances",
    "why": "No one can be hired without a cleared fingerprint check on file."
   },
   {
    "kind": "registry_checks",
    "why": "Do Not Hire Registry checks already made."
   },
   {
    "kind": "onboarding_steps",
    "why": "What a new hire has to do, and who does it."
   },
   {
    "kind": "leave_balances",
    "why": "Lets staff see their days and ask for leave."
   },
   {
    "kind": "absences_booked",
    "why": "Days off already booked, so subs are not lost in the move."
   },
   {
    "kind": "pay_rates",
    "why": "Shows each person how their pay was figured. A second person approves the file. Add a work calendar first."
   },
   {
    "kind": "employment_contracts",
    "why": "Tells HR who is on a term or probationary contract, which matters for discipline."
   }
  ],
  "later": [
   {
    "kind": "substitutes",
    "why": "Loads the substitute list. It needs the Employee Stack to be useful."
   },
   {
    "kind": "training_requirements",
    "why": "Lists the training staff must finish each year."
   },
   {
    "kind": "training_records",
    "why": "Shows who has finished it."
   },
   {
    "kind": "records",
    "why": "Loads the account codes that pay each position, from Core Import."
   },
   {
    "kind": "time_punches",
    "why": "Brings hours in from the clocks you have now."
   },
   {
    "kind": "pay_stubs",
    "why": "Lets staff see past paychecks."
   },
   {
    "kind": "staff_contacts",
    "why": "Work phones and rooms, for the staff directory."
   }
  ],
  "settings": [
   {
    "key": "hr_time_week_start",
    "recommend": 0,
    "say": "Pick the day your work week starts and leave it. Overtime is counted by that week.",
    "source": "A fixed, recurring workweek (29 CFR 778.105). 0 = Sunday, 1 = Monday ... 6 = Saturday."
   },
   {
    "key": "hr_time_overtime_as",
    "recommend": "Pay",
    "say": "Pay overtime. Offer comp time only after counsel has seen your agreement form.",
    "source": "Overtime is paid at 1.5 times the regular rate (29 U.S.C. 207(a)) or given as comp time at 1.5 hours per hour (29 U.S.C. 207(o)). Pay or Comp time."
   },
   {
    "key": "time_clock_required",
    "recommend": "Hourly",
    "say": "Have hourly staff clock in, and no one else.",
    "source": "Who must clock in and out: \"Hourly\" (nonexempt staff, 29 CFR 516.2), \"Everyone\", or \"No one\"."
   },
   {
    "key": "hr_employee_number_next",
    "recommend": null,
    "say": "Enter the number after your last employee number. Check this before the first hire.",
    "source": "District practice: employee numbers are assigned in order at hire and never reused or typed by hand."
   },
   {
    "key": "hr_grievance_file_days",
    "recommend": null,
    "say": "Use the number of days in your own DGBA(LOCAL). The starting 15 is only an example.",
    "source": "DGBA(LOCAL): business days after the event to file a grievance."
   },
   {
    "key": "hr_credential_warn_days",
    "recommend": 90,
    "say": "Warn 90 days before a certificate ends.",
    "source": "District practice. Certificates renew every five years with continuing education (19 TAC ch. 232); start renewal early."
   }
  ],
  "empty": {
   "Overview": {
    "say": "Start with six short sheets, in this order: campuses, staff, certificate types, positions, employees, certificates.",
    "kind": "people"
   },
   "People": {
    "say": "No employees yet. Load Employees already on staff for people who work here now. Use Hire only for someone new.",
    "kind": "employees"
   },
   "Positions": {
    "say": "Load your positions: a number, a title and a campus. Add the certificate the job needs.",
    "kind": "positions"
   },
   "Hiring": {
    "say": "To post a job you need a vacant position and a hiring manager. Press New posting when you have both.",
    "kind": "positions"
   },
   "Credentials": {
    "say": "Load your certificate types first, then each person's certificate and end date.",
    "kind": "credential_types"
   },
   "Clearances": {
    "say": "Load the date and result of each fingerprint check. Never load the record itself.",
    "kind": "clearances"
   },
   "Calendars": {
    "say": "Add one calendar for each group, such as teachers with 187 days. Leave requests and pay rates need it.",
    "kind": null
   },
   "Pay rates": {
    "say": "Load this year's rates. Add the work calendar first. A second person must approve the file.",
    "kind": "pay_rates"
   },
   "Leave": {
    "say": "Load the days each person has now. Then press Grant the year's leave.",
    "kind": "leave_balances"
   },
   "Substitutes": {
    "say": "Load your substitute list with names, phone numbers and the jobs each will take.",
    "kind": "substitutes"
   },
   "Time": {
    "say": "No time yet. Set up a kiosk under Time clocks, or load punches from the clocks you have now.",
    "kind": "time_punches"
   },
   "Jobs and shifts": {
    "say": "Skip this for now. Use it for second jobs, extra duty and expected shifts.",
    "kind": null
   },
   "Kiosk": {
    "say": "Go to Time, then Time clocks, and register this tablet. The key shows only once.",
    "kind": null
   },
   "Relations": {
    "say": "No cases. This screen fills in only when something happens. Only HR can see it.",
    "kind": null
   },
   "Onboarding": {
    "say": "No one is starting right now. Build your new hire checklist, and it will begin with each hire.",
    "kind": null
   },
   "My HR": {
    "say": "This is what each employee sees about themselves. It fills in as HR loads calendars, pay and leave.",
    "kind": null
   }
  },
  "edges": [
   {
    "when": "A pay rate is approved and payroll has to use it.",
    "needs": "business_office",
    "out": "Pay rates for payroll",
    "back": "Rates payroll has set up",
    "then": "Mark each rate as set up in payroll and list the ones that were refused."
   },
   {
    "when": "A supervisor approves the week.",
    "needs": "business_office",
    "out": "Approved hours for payroll",
    "back": "Hours paid",
    "then": "Mark the week as paid and lock it."
   },
   {
    "when": "Someone runs out of leave and the rest is unpaid.",
    "needs": "business_office",
    "out": "Unpaid days to dock",
    "back": "Docked pay",
    "then": "Mark the absence as settled."
   },
   {
    "when": "Someone is hired.",
    "needs": "business_office",
    "out": "New hires",
    "back": "New hires set up",
    "then": "Check off the payroll step for that new hire."
   },
   {
    "when": "Someone is hired and needs an email account and a laptop.",
    "needs": "technology",
    "out": "People starting and leaving",
    "back": "Accounts done",
    "then": "Check off the account step. For a person leaving, show that access has ended and equipment is back."
   },
   {
    "when": "Someone gives notice and needs a last check.",
    "needs": "business_office",
    "out": "People leaving, with last pay",
    "back": "Last checks paid",
    "then": "Close the person's record once the last check is paid."
   },
   {
    "when": "A teacher is out and a substitute is needed.",
    "needs": "campus",
    "out": "Absences that need a substitute",
    "back": "Substitutes booked",
    "then": "Show who is covering, and count the day for pay after someone confirms it."
   },
   {
    "when": "Payday passes and staff want to see their check.",
    "needs": "business_office",
    "out": "People who need a pay stub",
    "back": "Pay stubs",
    "then": "Show each person only their own checks on My HR and My day."
   },
   {
    "when": "A new hire needs a fingerprint check.",
    "needs": "another_program",
    "out": "People who need a fingerprint check",
    "back": "Fingerprint results",
    "then": "Let the hire go forward if the result is Cleared. Hold it if it says Needs review."
   },
   {
    "when": "Staff finish yearly training in another program.",
    "needs": "another_program",
    "out": "Training still due",
    "back": "Training completions",
    "then": "Clear the item from each person's list."
   },
   {
    "when": "A contract, a suspension or a grievance needs a Board vote.",
    "needs": "governance",
    "out": "Staff items for the Board",
    "back": "Board votes on staff items",
    "then": "Record the vote and carry out the step that was waiting. Keep names out of a public agenda."
   },
   {
    "when": "Next year's budget needs positions and pay.",
    "needs": "business_office",
    "out": "Positions for the budget",
    "back": "Positions funded",
    "then": "Mark each position as funded, frozen or closed, so only funded jobs are posted."
   }
  ]
 },
 "campus": {
  "want": "Let staff ask for leave and find a sub",
  "win": "A teacher asks for one day off, the principal approves it, and a substitute accepts the job.",
  "needs": [
   {
    "kind": "places",
    "why": "Your schools and buildings. Everything else points to one."
   },
   {
    "kind": "people",
    "why": "Loads the principal, the teacher and one HR person, with a Principal or Teacher job title at the campus. Borrowed from Core."
   },
   {
    "kind": "work_calendars",
    "why": "The days each group works. Nobody can ask for a day off without one."
   },
   {
    "kind": "positions",
    "why": "Ties the teacher to a work calendar. Borrowed from Human Resources."
   },
   {
    "kind": "employees",
    "why": "Puts the teacher in the position. Borrowed from Human Resources."
   },
   {
    "kind": "substitutes",
    "why": "Someone has to take the job. Borrowed from Human Resources."
   }
  ],
  "better": [
   {
    "kind": "org_units",
    "why": "Puts the campus on the org chart, so staff can be placed there. It also has to add a Human Resources office, or nothing below will load."
   },
   {
    "kind": "credentials",
    "why": "Shows each teacher when their certificate ends. Load Credential types first. Borrowed from Human Resources."
   },
   {
    "kind": "leave_balances",
    "why": "Shows the days each person has left. Without it, leave is counted as unpaid. Borrowed from Human Resources."
   },
   {
    "kind": "absences_booked",
    "why": "Days off already booked, so subs are not lost in the move."
   },
   {
    "kind": "training_requirements",
    "why": "Shows each person what training is due. Borrowed from Human Resources."
   },
   {
    "kind": "training_records",
    "why": "Clears training that is done. Borrowed from Human Resources."
   }
  ],
  "later": [
   {
    "kind": "clearances",
    "why": "Shows that a fingerprint check is on file. Borrowed from Human Resources."
   },
   {
    "kind": "pay_rates",
    "why": "Shows staff how their pay was figured. Borrowed from Human Resources."
   },
   {
    "kind": "records",
    "why": "Loads the account that substitutes are paid from, using Core Import."
   },
   {
    "kind": "pay_stubs",
    "why": "Shows past paychecks from any payroll program. Borrowed from Human Resources."
   }
  ],
  "settings": [
   {
    "key": "subs_pay_rates",
    "recommend": null,
    "say": "Enter your own daily pay for each kind of sub. The starting amounts are examples.",
    "source": "District pay schedule for substitutes, per full day. Half days pay half. Adopted by the board with the compensation plan."
   },
   {
    "key": "subs_pay_account",
    "recommend": null,
    "say": "Name the account substitutes are paid from. Without it, a sub's day can't be confirmed.",
    "source": "A district choice: the account code substitutes are paid from. Blank charges the absent person's own account."
   },
   {
    "key": "subs_post_when",
    "recommend": "request",
    "say": "Post the job as soon as the teacher asks, so subs have time to plan.",
    "source": "District practice. \"request\" posts the sub job as soon as the absence is asked for, so subs can plan; it is cancelled if the absence is denied. \"approval\" waits for approval."
   },
   {
    "key": "subs_teacher_needs_cert",
    "recommend": false,
    "say": "Leave this off unless your policy asks for certified subs. Turning it on makes your list shorter.",
    "source": "District policy. Require a teaching certificate for teacher jobs. Texas lets districts set their own sub requirements."
   },
   {
    "key": "subs_favorites_minutes",
    "recommend": 30,
    "say": "Give a teacher's favorite subs a 30 minute head start.",
    "source": "District practice. Minutes a job is offered only to the teacher's and campus's favorite subs before it goes to every eligible sub. 0 skips favorites."
   },
   {
    "key": "subs_quiet_start",
    "recommend": "21:00",
    "say": "Stop texts to subs at 9 at night.",
    "source": "District practice. No texts or emails to subs after this time, except for jobs starting today."
   }
  ],
  "empty": {
   "My day": {
    "say": "This page fills in as HR loads your calendar, leave and pay. Ask your HR office if yours is blank.",
    "kind": "employees"
   },
   "My HR": {
    "say": "Your calendar, leave and certificates will show here once HR loads them.",
    "kind": "leave_balances"
   },
   "Absences": {
    "say": "No absences. Press Request leave when you need a day. If you have no work calendar yet, HR has to add it first.",
    "kind": null
   },
   "My team": {
    "say": "The people who report to you show here once they are in a position.",
    "kind": "employees"
   },
   "Subs": {
    "say": "No sub jobs in these dates. A job posts by itself when a teacher asks for a sub. Load your substitute list first.",
    "kind": "substitutes"
   },
   "Staff": {
    "say": "No staff at this campus yet. Load Staff and accounts with each person's campus and job title.",
    "kind": "people"
   },
   "Access": {
    "say": "Pick a person to see what they can do. Load your campus staff first.",
    "kind": "people"
   },
   "Sub jobs": {
    "say": "No open jobs right now. You will get a text or email when one fits you.",
    "kind": null
   },
   "My schedule": {
    "say": "You have no jobs booked. Mark the days you can't work, so you are not called.",
    "kind": null
   },
   "My profile": {
    "say": "Add your phone number and the campuses you like, so jobs can reach you.",
    "kind": null
   }
  },
  "edges": [
   {
    "when": "A teacher presses Work order on My day to report a leak.",
    "needs": "work_orders",
    "out": "Repair requests",
    "back": "Repair updates",
    "then": "Show the status to the person who asked. Close it when Maintenance says it is done."
   },
   {
    "when": "A teacher presses Tech ticket on My day.",
    "needs": "technology",
    "out": "Tech help requests",
    "back": "Tech help updates",
    "then": "Show the status to the person who asked."
   },
   {
    "when": "A teacher asks for a day off for the first time.",
    "needs": "hr",
    "out": "Staff who need a calendar and leave days",
    "back": "Calendars and leave days",
    "then": "Place each person on their calendar and set their days, so the request can go through."
   },
   {
    "when": "A principal approves an absence and the main HR program needs it.",
    "needs": "hr",
    "out": "Approved absences",
    "back": "Absences recorded in HR",
    "then": "Mark each absence as recorded and update the days left."
   },
   {
    "when": "A substitute works a day and has to be paid.",
    "needs": "business_office",
    "out": "Substitute days to pay",
    "back": "Substitute days paid",
    "then": "Mark the day as paid and show it on the substitute's schedule."
   },
   {
    "when": "Someone is out with no days left.",
    "needs": "business_office",
    "out": "Unpaid days to dock",
    "back": "Docked pay",
    "then": "Show the person the amount and the check it came from."
   },
   {
    "when": "Payday comes and staff look for their check.",
    "needs": "business_office",
    "out": "Staff who need a pay stub",
    "back": "Pay stubs",
    "then": "Show each person only their own checks."
   }
  ]
 },
 "learning": {
  "want": "Post classwork, grade it and tell families",
  "win": "One teacher opens a class with real students, posts one assignment, enters the grades, and sends a notice to the one family that needs it.",
  "needs": [
   {
    "kind": "places",
    "why": "Your schools and buildings. Everything else points to one."
   },
   {
    "kind": "people",
    "why": "The principal loads the class lists, and each teacher signs in with the email on this sheet."
   },
   {
    "kind": "academic_sessions",
    "why": "A class runs in a school year or semester, and eligibility reads the grading periods."
   },
   {
    "kind": "courses",
    "why": "A class is a section of a course. Marking foundation courses is what starts progress notices."
   },
   {
    "kind": "students",
    "why": "A class list names students. Each principal or campus office loads its own, so give this one to them."
   },
   {
    "kind": "classes",
    "why": "One row per section, with its teacher."
   },
   {
    "kind": "enrollments",
    "why": "Which students are in which class."
   }
  ],
  "better": [
   {
    "kind": "org_units",
    "why": "The campus must be on the org chart before its staff can be placed there."
   },
   {
    "kind": "school_years",
    "why": "The year and its first and last day."
   },
   {
    "kind": "student_families",
    "why": "Parents can sign in, see grades and sign progress notices."
   },
   {
    "kind": "standards",
    "why": "Assignments and materials can be matched to the TEKS, and mastery starts to show."
   },
   {
    "kind": "library_items",
    "why": "Teachers find the approved materials, and TEKS coverage has something to count."
   }
  ],
  "later": [
   {
    "kind": "roles",
    "why": "The built in titles, Principal and Teacher, are enough to begin."
   },
   {
    "kind": "school_calendar",
    "why": "Days that are not ordinary instruction days: holidays, staff days and closures."
   }
  ],
  "settings": [
   {
    "key": "lms_grading_window_days",
    "recommend": 7,
    "say": "Set the days your grading rules give teachers. Seven is the starting point.",
    "source": "District practice. Texas sets no statewide deadline for entering grades; districts set it in their grading procedures."
   },
   {
    "key": "lms_notice_schedule",
    "recommend": "every_3_weeks",
    "say": "Keep every three weeks unless your campuses use nine week periods.",
    "source": "TEC §28.022(a)(3): at least once every three weeks, or during the fourth week of each nine-week grading period."
   },
   {
    "key": "lms_unsatisfactory_average",
    "recommend": 70,
    "say": "Set the average that sends a notice home.",
    "source": "TEC §28.022(a)(3): \"consistently unsatisfactory, as determined by the district.\""
   },
   {
    "key": "lms_missing_as_zero",
    "recommend": false,
    "say": "Follow your grading policy. Off means missing work does not lower an average.",
    "source": "District grading policy (local policy EIA/EIE)."
   },
   {
    "key": "lms_grade_release",
    "recommend": "on_grade",
    "say": "Let families see a grade as soon as it is entered, or choose manual.",
    "source": "District practice."
   },
   {
    "key": "record_notice_law_student",
    "recommend": null,
    "say": "Have counsel give the wording that shows before a student record opens. Until then the notice says Pause and confirm.",
    "source": "The district's own classification of its student education records, entered once its counsel has confirmed it. K12 Stack names no law here. UNVERIFIED: LEGAL REVIEW REQUIRED until counsel confirms the wording."
   }
  ],
  "empty": {
   "My classes": {
    "say": "No class is assigned to you yet. The campus loads classes with each teacher's email.",
    "kind": "classes"
   },
   "Gradebook": {
    "say": "A gradebook opens for each class. Load classes and class lists first.",
    "kind": "enrollments"
   },
   "Grading alerts": {
    "say": "Nothing is waiting. Work shows here once an assignment is past due and not graded.",
    "kind": null
   },
   "Progress notices": {
    "say": "No notice is needed. Mark your foundation courses on the Courses sheet so notices can start.",
    "kind": "courses"
   },
   "Library": {
    "say": "Load the materials your district adopted, or press New material to add your own.",
    "kind": "library_items"
   },
   "Campus": {
    "say": "Teachers show here once the campus loads its classes. You see the campuses you work at or lead.",
    "kind": "classes"
   },
   "Notice tracker": {
    "say": "Counts start with the first progress notice. Load classes and class lists first.",
    "kind": "enrollments"
   },
   "Eligibility": {
    "say": "Load the grading periods, with the day each one ends.",
    "kind": "academic_sessions"
   },
   "TEKS coverage": {
    "say": "Load the TEKS, then your materials. Coverage is counted from the two together.",
    "kind": "standards"
   },
   "Material reviews": {
    "say": "No parent has asked for a review. Record one here when it arrives.",
    "kind": null
   },
   "Class tools": {
    "say": "You need a class first. The campus loads classes with each teacher's email.",
    "kind": "classes"
   },
   "Rosters": {
    "say": "Load your campuses, staff and students, then choose the OneRoster files from your student system.",
    "kind": "students"
   },
   "Connections": {
    "say": "Nothing needs connecting to start. The System Architect turns these on later.",
    "kind": null
   },
   "TEKS": {
    "say": "Press Load from TEA and choose the file TEA publishes, or load a spreadsheet.",
    "kind": "standards"
   },
   "Courses": {
    "say": "Load your course list. A course number and a title are enough.",
    "kind": "courses"
   }
  },
  "edges": [
   {
    "when": "The first class list is loaded and the students live in another student system.",
    "needs": "student_records",
    "out": "Blank student and class list for your student system",
    "back": "Students and class lists",
    "then": "Adds or updates the students, puts them in their classes, and lists who left so a teacher does not grade them."
   },
   {
    "when": "A grading period ends and the averages must go on the report card.",
    "needs": "student_records",
    "out": "Grades for the grading period",
    "back": "Grade posting results",
    "then": "Marks the class as posted for that period, and shows the teacher any row the other system refused."
   },
   {
    "when": "A principal decides who sits out under no pass, no play.",
    "needs": null,
    "out": "Extracurricular eligibility decisions",
    "back": "Activities eligibility results",
    "then": "Marks each decision as received by the activities office."
   },
   {
    "when": "A family has no email on file and must sign a progress notice.",
    "needs": "student_records",
    "out": "Progress notices to print",
    "back": "Signed notices returned",
    "then": "Records each one as signed by hand, and flags a request for a conference."
   },
   {
    "when": "The yearly materials certification goes to the board and then to TEA.",
    "needs": "governance",
    "out": "Instructional materials certification",
    "back": "Certification results",
    "then": "Keeps the board date and filing reference on the certification."
   },
   {
    "when": "Parents ask for a review of materials and the board must act.",
    "needs": "governance",
    "out": "Material review requests for the board",
    "back": "Board decisions on review requests",
    "then": "Grants or denies the request with the board date."
   }
  ]
 },
 "student_records": {
  "want": "Enroll students and take attendance every day",
  "win": "Load one campus with its students, build the school year, and mark one student absent with a reason.",
  "needs": [
   {
    "kind": "places",
    "why": "Your schools and buildings. Everything else points to one."
   },
   {
    "kind": "people",
    "why": "The front office, attendance clerk and principal sign in with these emails."
   },
   {
    "kind": "students",
    "why": "One row per student. Loading it again updates the same student."
   },
   {
    "kind": "attendance_codes",
    "why": "An absence needs a code, such as A for absent and T for tardy."
   }
  ],
  "better": [
   {
    "kind": "org_units",
    "why": "The campus must be on the org chart, or no one there can see its students."
   },
   {
    "kind": "school_years",
    "why": "The year and its first and last day."
   },
   {
    "kind": "school_calendar",
    "why": "Holidays and staff days are taken out of the count. Add the school year on the Enrollment screen first."
   },
   {
    "kind": "grading_periods",
    "why": "The grading periods grades are posted to."
   },
   {
    "kind": "student_families",
    "why": "Parents can sign in, and the office knows who may pick up."
   },
   {
    "kind": "student_enrollments",
    "why": "Entries and withdrawals so far this year."
   },
   {
    "kind": "enrollment_codes",
    "why": "Entries and exits get a reason you can count."
   },
   {
    "kind": "registration_requirements",
    "why": "New families see what to bring."
   },
   {
    "kind": "attendance_history",
    "why": "Attendance taken so far this year in the old system."
   },
   {
    "kind": "period_grades",
    "why": "Averages for grading periods that already closed."
   },
   {
    "kind": "past_credits",
    "why": "Courses and credits from earlier years."
   }
  ],
  "later": [
   {
    "kind": "academic_sessions",
    "why": "Used by Teaching and Learning. This stack keeps its own grading periods."
   },
   {
    "kind": "courses",
    "why": "Needed for scheduling, class roll and report cards."
   },
   {
    "kind": "discipline_codes",
    "why": "Needed the day you file referrals here."
   },
   {
    "kind": "graduation_requirements",
    "why": "Needed for high school transcripts and graduation plans."
   },
   {
    "kind": "transfer_seats",
    "why": "The seats each campus has open for transfers."
   },
   {
    "kind": "book_copies",
    "why": "Each copy, so it can be checked out and back in."
   },
   {
    "kind": "student_checkouts",
    "why": "Devices and books students already have."
   },
   {
    "kind": "past_enrollments",
    "why": "Where each student was in earlier years, for transcripts."
   },
   {
    "kind": "past_grades",
    "why": "Earlier final grades and credit, for transcripts and graduation plans. Use this or Past courses and credits, not both."
   },
   {
    "kind": "past_absences",
    "why": "Attendance from years that are over."
   },
   {
    "kind": "schedule_sections",
    "why": "Next year's sections, before students are placed."
   },
   {
    "kind": "course_requests",
    "why": "What each student asked to take."
   },
   {
    "kind": "enrollment_history",
    "why": "Past counts by campus and grade, so next year can be projected."
   },
   {
    "kind": "enrollment_births",
    "why": "Births in your area, to project kindergarten."
   },
   {
    "kind": "planning_blocks",
    "why": "Counts of students by small area, to draw attendance areas."
   },
   {
    "kind": "lunch_balances",
    "why": "What is in each lunch account, so families can see it. Leave meal benefits out of the file."
   },
   {
    "kind": "student_charges",
    "why": "Fees and fines families owe now."
   },
   {
    "kind": "school_events",
    "why": "Events for the calendar students and families see."
   }
  ],
  "settings": [
   {
    "key": "sis_registration_open",
    "recommend": false,
    "say": "Leave online registration closed until your document list is loaded.",
    "source": "A district choice. On: parents can start and submit a registration in the family portal."
   },
   {
    "key": "sis_enroll_with_missing_documents",
    "recommend": true,
    "say": "Allow it, and confirm the rule with counsel.",
    "source": "A district choice. On: a registration can be approved while a required document is still missing, with a note; the gap stays on the watch list. Some students must be enrolled at once without documents: Pause and confirm the rule with counsel."
   },
   {
    "key": "sis_attendance_official_period",
    "recommend": null,
    "say": "Name the period that is your official daily record. Blank means only the office's entry counts.",
    "source": "A district choice until the attendance handbook is supplied (S-01): which class period is the official daily record. Blank: only attendance entered by the office is official. Pause and confirm the snapshot rule."
   },
   {
    "key": "absence_email_on",
    "recommend": null,
    "say": "Turn it on after parent emails are loaded and checked.",
    "source": "District practice. The notices that Tex. Educ. Code ch. 25 asks for are separate: UNVERIFIED, LEGAL REVIEW REQUIRED."
   },
   {
    "key": "sis_export_second_approver_rows",
    "recommend": 50,
    "say": "Keep 50, and name the second person now.",
    "source": "A district choice. An export of more students than this waits for a second person. Bulk export is how the largest student-data breaches happened."
   },
   {
    "key": "sis_passing_grade",
    "recommend": 70,
    "say": "Set it from your grading policy.",
    "source": "The grade that earns credit. Set it from the district's grading policy; confirm against state rule before relying on it."
   }
  ],
  "empty": {
   "Students": {
    "say": "Load your students by campus. A number, a name, a birth date and a campus are enough.",
    "kind": "students"
   },
   "Families": {
    "say": "Load the parents and guardians your campus offices have verified. Load students first.",
    "kind": "student_families"
   },
   "Enrollment": {
    "say": "Add this school year and mark it current. Then press the button that enrolls the students you loaded.",
    "kind": "school_calendar"
   },
   "Attendance": {
    "say": "Load your attendance codes, then enter daily attendance. Teachers can take roll once classes exist.",
    "kind": "attendance_codes"
   },
   "Scheduling": {
    "say": "Load your courses, then add sections or student requests.",
    "kind": "courses"
   },
   "Report cards": {
    "say": "Add your grading periods. Grades come from the gradebook or from a file.",
    "kind": null
   },
   "Discipline": {
    "say": "Load the behaviors and actions from your Student Code of Conduct before the first referral.",
    "kind": "discipline_codes"
   },
   "Special programs": {
    "say": "No cases yet. A staff member can refer a student with a sentence on what they have seen.",
    "kind": null
   },
   "Data protection": {
    "say": "Nothing has left the system. Every export will ask why and where it is going.",
    "kind": null
   }
  },
  "edges": [
   {
    "when": "A grading period ends and grades live in another gradebook.",
    "needs": "learning",
    "out": "Classes waiting for grades",
    "back": "Grades for the grading period",
    "then": "Posts the grades for the open period, lists below passing, and sends report cards when the period closes."
   },
   {
    "when": "The schedule is published and classes live in another classroom program.",
    "needs": "learning",
    "out": "Classes and rosters for your classroom program",
    "back": "Classroom program results",
    "then": "Marks the schedule as delivered and lists any student who has no class there."
   },
   {
    "when": "The state submission is due.",
    "needs": null,
    "out": "Enrollment and attendance for state reporting, to check",
    "back": "State reporting results",
    "then": "Stores the state's student number and lists the errors for the office to fix."
   },
   {
    "when": "Another district asks for a student's records.",
    "needs": null,
    "out": "Student records transfer sheet",
    "back": "Records transfer confirmation",
    "then": "Closes the request with the reference and the day it was sent."
   },
   {
    "when": "A student enrolls, moves or leaves and rides the bus.",
    "needs": "transportation",
    "out": "Bus rider changes",
    "back": "Bus assignments",
    "then": "Shows the route and stop on the student's page. An address marked confidential is never put in the file."
   },
   {
    "when": "The office must write to every family at a campus.",
    "needs": "communications",
    "out": "Family contact list",
    "back": "Contact problems",
    "then": "Lists bad emails and phones for the campus office to fix."
   },
   {
    "when": "A program case is run in another special education system.",
    "needs": null,
    "out": "Students referred for a program",
    "back": "Program status and accommodations",
    "then": "Shows teachers only the accommodations they must give."
   }
  ]
 },
 "elevate": {
  "want": "Appraise and coach teachers through the year",
  "win": "Adopt T-TESS from the State library, assign one principal to one teacher, and share the first visit with that teacher.",
  "needs": [
   {
    "kind": "places",
    "why": "Your schools and buildings. Everything else points to one."
   },
   {
    "kind": "people",
    "why": "The teacher, the principal, and a chief or second Director are all needed. Whoever drafts the framework cannot approve it."
   },
   {
    "kind": "elevate_cycles",
    "why": "An appraisal is always assigned inside a cycle, such as 2026-27."
   },
   {
    "kind": "elevate_assignments",
    "why": "One row says who appraises whom. Adopt a framework first, on the Frameworks screen: one person drafts it and a second approves it."
   }
  ],
  "better": [
   {
    "kind": "org_units",
    "why": "Each campus sits on the org chart with its principal as the head. Load it once, load people, then load it again with the head's email."
   },
   {
    "kind": "school_years",
    "why": "The year and its first and last day."
   },
   {
    "kind": "school_calendar",
    "why": "T-TESS dates are counted in working days of the school calendar."
   },
   {
    "kind": "elevate_descriptors",
    "why": "The descriptor text sits beside each rating, so appraisers do not need the paper rubric. It must be loaded while the framework is still a draft."
   },
   {
    "kind": "elevate_appraisers",
    "why": "Who is certified to appraise, and until when."
   },
   {
    "kind": "elevate_orientations",
    "why": "A teacher new to T-TESS cannot be formally observed until two weeks after orientation is on file."
   },
   {
    "kind": "elevate_past_appraisals",
    "why": "Each educator's last closed appraisal date."
   },
   {
    "kind": "elevate_measures",
    "why": "Student growth can be recorded only under a measure that a second person approved."
   }
  ],
  "later": [
   {
    "kind": "roles",
    "why": "Your own job titles, such as Instructional Coach, can wait."
   },
   {
    "kind": "elevate_resources",
    "why": "Growth plans can point to professional learning once the library has some."
   }
  ],
  "settings": [
   {
    "key": "elevate_require_authorization",
    "recommend": true,
    "say": "Keep it on, and enter each appraiser's certificate before you load assignments.",
    "source": "A district choice. When on, a person is assigned as appraiser only with a current authorization on file for that framework. Who may appraise is set by the adopted rule and district policy: pause and confirm."
   },
   {
    "key": "elevate_office_reads",
    "recommend": "track_only",
    "say": "Keep track only, so the office sees dates and not ratings.",
    "source": "A district choice (decision P7). An evaluation is confidential (Educ. Code 21.355). \"track_only\" (the default): the Educator Effectiveness office assigns and tracks, and sees each appraisal's stage and dates but not its visits, evidence or ratings. \"open\": the office opens an appraisal to support it."
   },
   {
    "key": "elevate_formative_in_appraisal",
    "recommend": "no",
    "say": "Match your adopted appraisal policy. No keeps coaching visits out of the appraisal.",
    "source": "A district choice, to match its adopted appraisal policy. \"no\": a walkthrough or coaching visit is never appraisal evidence. \"appraiser_marks_each\": the appraiser may mark one, with a reason the employee sees. Nothing moves on its own."
   },
   {
    "key": "elevate_less_frequent_offered",
    "recommend": "no",
    "say": "Say yes only if your local policy already allows it.",
    "source": "19 TAC 150.1003(l): district policy decides whether a teacher who meets the conditions may be appraised less often than every year, and how. \"yes\" lets the office record a less-frequent year for a teacher who agrees in writing and meets the conditions."
   },
   {
    "key": "elevate_tia_participates",
    "recommend": null,
    "say": "Say yes only if TEA approved your local designation system.",
    "source": "Educ. Code 21.3521: a district may designate teachers under a local optional designation system that TEA approves. \"yes\" opens the designation workspace to the Educator Effectiveness office."
   },
   {
    "key": "elevate_feedback_target_days",
    "recommend": 5,
    "say": "Aim to share feedback within 5 days.",
    "source": "A district target, not a statutory date. The conference dates the State sets for T-TESS have not been read into the system: pause and confirm them in the adopted rule."
   }
  ],
  "empty": {
   "Overview": {
    "say": "No cycle is open. Load your campuses and staff, adopt a framework, then add this year's cycle.",
    "kind": "people"
   },
   "My appraisal": {
    "say": "Your appraisal shows here once the office assigns it.",
    "kind": "elevate_assignments"
   },
   "Command center": {
    "say": "The people you appraise show here once the office loads who appraises whom.",
    "kind": "elevate_assignments"
   },
   "Visits": {
    "say": "No visits yet. A principal can record a coaching visit to a teacher at their campus today.",
    "kind": "elevate_assignments"
   },
   "Calendar": {
    "say": "Dates are counted on the school calendar. Load it first, or each step will read Not counted.",
    "kind": "school_calendar"
   },
   "Growth plan": {
    "say": "A plan starts when a teacher and an appraiser agree on a goal.",
    "kind": "elevate_assignments"
   },
   "Resources": {
    "say": "Load a short list of the professional learning you already offer.",
    "kind": "elevate_resources"
   },
   "Student growth": {
    "say": "Load your growth measures. A second person approves each one before it is used.",
    "kind": "elevate_measures"
   },
   "Calibration": {
    "say": "Build a set from one lesson everyone can watch. This can wait until appraisals are under way.",
    "kind": null
   },
   "Instruction": {
    "say": "Trends show once visits are shared. You can add your instructional priorities now.",
    "kind": "elevate_assignments"
   },
   "Frameworks": {
    "say": "Press Make a draft copy beside T-TESS. Enter the policy, the board action and the start date. Someone else approves it.",
    "kind": "elevate_descriptors"
   },
   "Assignments": {
    "say": "Add a cycle, record each appraiser's certificate, then load who appraises whom.",
    "kind": "elevate_assignments"
   },
   "Incentive allotment": {
    "say": "This is closed unless your district has an approved local system. Turn it on in Settings.",
    "kind": null
   },
   "Reports": {
    "say": "Counts show after the first summative is shared.",
    "kind": null
   }
  },
  "edges": [
   {
    "when": "The first appraisal is assigned and the system must count its dates.",
    "needs": "student_records",
    "out": "School calendar to fill in",
    "back": "School calendar from your student system",
    "then": "Builds the shared school year in Core and counts every open appraisal date again."
   },
   {
    "when": "An appraisal closes and the personnel file must show it.",
    "needs": "hr",
    "out": "Completed appraisals for the personnel file",
    "back": "Personnel file filing results",
    "then": "Marks the appraisal as filed, with the reference. No rating is in the file that goes out."
   },
   {
    "when": "The yearly campus summary is due to the education service center.",
    "needs": null,
    "out": "Campus appraisal summary, draft",
    "back": "Service center receipt",
    "then": "Records that the cycle was sent, and when."
   },
   {
    "when": "Growth counts come from the assessment program.",
    "needs": null,
    "out": "Teachers who need growth results",
    "back": "Growth results by teacher",
    "then": "Adds the counts to each open appraisal. No student is named."
   },
   {
    "when": "A teacher is recommended for a designation.",
    "needs": null,
    "out": "Designation recommendations",
    "back": "Designation decisions",
    "then": "Records the decision on each designation record."
   },
   {
    "when": "A teacher finishes professional learning that another program tracks.",
    "needs": "hr",
    "out": "Professional learning from growth plans",
    "back": "Professional learning completed",
    "then": "Adds the hours to the growth plan line it belongs to."
   }
  ]
 },
 "technology": {
  "want": "Fix tech problems and keep track of devices",
  "win": "A teacher reports a dead projector, a technician takes the ticket, fixes it and resolves it.",
  "needs": [
   {
    "kind": "places",
    "why": "Your schools and buildings. Everything else points to one."
   },
   {
    "kind": "people",
    "why": "Someone has to open the ticket and someone has to fix it. Loaded by the System Architect."
   }
  ],
  "better": [
   {
    "kind": "org_units",
    "why": "Puts campuses on the org chart, so principals see the right place."
   },
   {
    "kind": "roles",
    "why": "Lets you name jobs such as Help Desk Clerk or Network Administrator."
   },
   {
    "kind": "devices",
    "why": "Shows each device, its age, its warranty and what it costs to replace. It also builds the replacement plan."
   },
   {
    "kind": "technology_supplies",
    "why": "Toner, chargers and other stock, with a reorder point."
   },
   {
    "kind": "technology_tickets",
    "why": "Open tickets from the old help desk."
   }
  ],
  "later": [
   {
    "kind": "approval_paths",
    "why": "Names who signs off on purchases, once buying runs here."
   },
   {
    "kind": "staff_guides",
    "why": "Answers staff can find for themselves before they send a ticket."
   },
   {
    "kind": "district_links",
    "why": "The other programs your staff open every day."
   },
   {
    "kind": "book_titles",
    "why": "The books you hand out to students."
   },
   {
    "kind": "book_copies",
    "why": "Each copy, so it can be checked out and back in."
   },
   {
    "kind": "checkout_prices",
    "why": "What a lost or broken item costs."
   },
   {
    "kind": "student_checkouts",
    "why": "What students already have at home."
   }
  ],
  "settings": [
   {
    "key": "it_response_hours",
    "recommend": {
     "Low": 72,
     "High": 8,
     "Medium": 24,
     "Critical": 4
    },
    "say": "Start with 4, 8, 24 and 72 hours, and change them after a month of real tickets.",
    "source": "District service levels for IT tickets, by priority."
   },
   {
    "key": "it_categories",
    "recommend": [
     "Device",
     "Network",
     "Account and access",
     "Software",
     "Classroom AV",
     "Printing"
    ],
    "say": "Keep these six kinds of problem until your tickets show you need another.",
    "source": "District practice."
   },
   {
    "key": "it_labor_rate",
    "recommend": null,
    "say": "Enter your own average hourly cost for a technician. The starting 32 dollars is only a placeholder.",
    "source": "Used for job cost when a person has no approved hourly rate in HR."
   },
   {
    "key": "it_nearby_miles",
    "recommend": 2,
    "say": "Keep two miles, so a technician sees other tickets close by.",
    "source": "District practice: how far to look for other open tickets near a technician."
   }
  ],
  "empty": {
   "Overview": {
    "say": "Load your staff and campuses, then open a first ticket. Load Devices when you want to see their age and cost.",
    "kind": "people"
   },
   "Tickets": {
    "say": "No tickets yet. Press New ticket and describe one real problem. Ask one campus to send theirs here this week.",
    "kind": null
   },
   "My work": {
    "say": "Nothing is assigned to you. A dispatcher gives you a ticket on Tickets, or you take one yourself.",
    "kind": null
   },
   "Equipment": {
    "say": "No devices yet. Load the Devices sheet from your inventory list. The asset tag, name and campus are enough to start.",
    "kind": "devices"
   },
   "Supplies": {
    "say": "No supplies yet. List what you keep on the shelf, how many you have and when to reorder.",
    "kind": null
   },
   "Replacement plan": {
    "say": "The plan needs devices with a purchase date and a replacement cost. Load those on the Devices sheet first.",
    "kind": "devices"
   },
   "Purchasing": {
    "say": "No purchases yet. If another program buys for you, send the list out and load their order numbers back here.",
    "kind": null
   },
   "Network": {
    "say": "No network gear yet. Set up the network collector, or skip this screen for now. Tickets and devices work without it.",
    "kind": null
   },
   "Cybersecurity": {
    "say": "Nothing is recorded yet. Start by naming your cybersecurity coordinator, then work down the Fix these first list.",
    "kind": null
   },
   "Team": {
    "say": "Only you are on the team. Load your technicians on Staff and accounts, each with a job title in Technology.",
    "kind": "people"
   }
  },
  "edges": [
   {
    "when": "The Technology Director approves a restock and Finance has to issue the order.",
    "needs": "business_office",
    "out": "Technology purchases to order",
    "back": "Orders placed",
    "then": "Save their order number, move the request to On order, and let a technician receive it. Receiving restocks the shelf."
   },
   {
    "when": "A delivery arrives and the bill has to be paid.",
    "needs": "business_office",
    "out": "Deliveries received, ready to pay",
    "back": "Bills paid",
    "then": "Mark the purchase finished and keep the real price for the next one."
   },
   {
    "when": "Someone new is hired and needs an account and a laptop.",
    "needs": "hr",
    "out": "Accounts set up",
    "back": "People starting and leaving",
    "then": "Open one ticket for each person starting, due on their first day. Open one for each person leaving, due on their last day."
   },
   {
    "when": "The replacement plan is adopted and the money has to go in next year's budget.",
    "needs": "business_office",
    "out": "Device replacement request",
    "back": "Budget decision",
    "then": "Set the plan's yearly budget to the approved amount and move what did not fit to the next year."
   },
   {
    "when": "The cybersecurity check asks for trustee training.",
    "needs": "governance",
    "out": "Trustees who still need training",
    "back": "Trustee training done",
    "then": "Update the requirement and keep the dates as evidence."
   },
   {
    "when": "A security incident has to be reported to the state.",
    "needs": "another_program",
    "out": "Incident facts for the state form",
    "back": "State report receipt",
    "then": "Record the report time, so the 48 hour check shows the true answer."
   }
  ]
 },
 "governance": {
  "want": "Run a board meeting from agenda to minutes",
  "win": "Load the trustees and the next meeting, place one information item, publish the agenda, then record who came and what they voted.",
  "needs": [
   {
    "kind": "board_members",
    "why": "Attendance, motions and votes are recorded by trustee, and minutes cannot be built without them."
   },
   {
    "kind": "board_meetings",
    "why": "Agendas, posting deadlines and packets all hang on a meeting date at least three business days away."
   }
  ],
  "better": [
   {
    "kind": "places",
    "why": "Your schools and buildings. Everything else points to one."
   },
   {
    "kind": "people",
    "why": "An item for approval waits for a review by a chief or the superintendent, who must be someone other than the person who drafted it."
   },
   {
    "kind": "agenda_items",
    "why": "Items already planned for the next meeting."
   },
   {
    "kind": "board_policies",
    "why": "Review dates start counting, and a change in law can be searched against the adopted text."
   },
   {
    "kind": "governance_obligations",
    "why": "The yearly calendar fills with what the board must see and when."
   }
  ],
  "later": [
   {
    "kind": "org_units",
    "why": "Departments can own items and directives. A typed department name works until then."
   }
  ],
  "settings": [
   {
    "key": "governance_public_mode",
    "recommend": "portal",
    "say": "Choose portal, or link if your website already posts agendas. Nothing is public until you choose.",
    "source": "A district choice. portal shows published agendas, approved minutes and filed recordings on the district's K12 Stack page. link sends visitors to the page set in governance_public_url. Until the district chooses, nothing is shown. Use portal, link or unconfirmed."
   },
   {
    "key": "governance_default_place",
    "recommend": null,
    "say": "Type your board room and its address before you load meetings, because each meeting copies it.",
    "source": "The district's usual meeting place. A notice must state the place of each meeting."
   },
   {
    "key": "governance_broadcast_applies",
    "recommend": null,
    "say": "Ask counsel, then answer yes or no. Until then no recording deadline is counted.",
    "source": "A district fact to confirm with counsel: an elected school board of a district with 10,000 or more students posts an archived recording within seven days (Tex. Gov't Code §551.128). Use yes, no or unconfirmed."
   },
   {
    "key": "governance_exec_review_required",
    "recommend": true,
    "say": "Keep it on if you have loaded a chief or superintendent. Turn it off for a one-person board office.",
    "source": "A district choice. No law sets it. When on, an item asking for Board approval is not ready until a chief or the superintendent has reviewed it."
   },
   {
    "key": "governance_policy_legal_review_required",
    "recommend": true,
    "say": "Keep it on so no policy change reaches the board without a recorded legal review.",
    "source": "A district choice. No law sets it. When on, a proposed policy revision cannot go to the Board until a person records that legal review happened."
   },
   {
    "key": "governance_prep_days",
    "recommend": 10,
    "say": "Keep 10 days, or match your own agenda deadline.",
    "source": "A district choice. No law sets it. Items for a meeting are expected to be ready this many days before it."
   }
  ],
  "empty": {
   "Command center": {
    "say": "Load your trustees and this year's meetings. The deadlines count themselves from there.",
    "kind": "board_meetings"
   },
   "Workspace": {
    "say": "This reads your meetings, directives and training. Start with the meeting schedule.",
    "kind": "board_meetings"
   },
   "Meeting briefing": {
    "say": "No meeting is planned yet. Load the meeting schedule or plan one meeting.",
    "kind": "board_meetings"
   },
   "Agendas": {
    "say": "Plan a meeting, then add an item. An information item is the easiest first one.",
    "kind": "board_meetings"
   },
   "Meetings": {
    "say": "A meeting shows here on its day, once its agenda is published. Load your trustees now so you can take attendance.",
    "kind": "board_members"
   },
   "Directives": {
    "say": "Add what the board asked for at its last meeting, with an owner and a due date.",
    "kind": null
   },
   "Policies": {
    "say": "Load the policies the board has adopted. A list of codes and titles is enough to start. The text can follow.",
    "kind": "board_policies"
   },
   "Recordings": {
    "say": "File a link after each meeting. First ask counsel if the recording rule covers your district, then set the answer.",
    "kind": null
   },
   "Closed sessions": {
    "say": "Nothing to load. After a closed session, file only a fingerprint and where the original is kept.",
    "kind": null
   },
   "Packets": {
    "say": "A packet is built from a published agenda. Publish one first.",
    "kind": null
   },
   "Trustee questions": {
    "say": "Questions come from the trustee portal. Add each trustee's email under Training to open it.",
    "kind": "board_members"
   },
   "Training": {
    "say": "Load your trustees, then add each oath date so the open meetings course gets a due date.",
    "kind": "board_members"
   },
   "Public page": {
    "say": "Choose in Settings where the public finds agendas. Until you do, the page stays closed.",
    "kind": null
   },
   "Law changes": {
    "say": "Record a change after you read it at its source. A second person checks it there.",
    "kind": null
   },
   "Policy audit": {
    "say": "Load policies with their text, then verify a law change. The search needs both.",
    "kind": "board_policies"
   },
   "Calendar": {
    "say": "Load your yearly list: budget, audit, reviews, renewals. Give each one an owner.",
    "kind": "governance_obligations"
   }
  },
  "edges": [
   {
    "when": "A purchase, award or change order in another program needs board approval.",
    "needs": "business_office",
    "out": "Blank sheet for items that need the board",
    "back": "Items that need the board",
    "then": "Makes one proposed agenda item per row and keeps the reference, so the answer can go back to the right record."
   },
   {
    "when": "The board votes on something another program is waiting for.",
    "needs": "business_office",
    "out": "Board actions from the meeting",
    "back": "Follow-through on board actions",
    "then": "Shows on the item that the purchase was released, with its number."
   },
   {
    "when": "A construction change order needs a vote and Project Management is off.",
    "needs": "projects",
    "out": "Board action on change orders",
    "back": "Change orders for the board",
    "then": "Makes the agenda item from the sheet and holds the reference for the answer."
   },
   {
    "when": "The published agenda must go on the website and the bulletin board.",
    "needs": null,
    "out": "Agenda to post",
    "back": "Posting confirmation",
    "then": "Records the website and bulletin board times that prove the three business days."
   },
   {
    "when": "Trustees read packets in another board program.",
    "needs": null,
    "out": "Board packet contents",
    "back": "Packet posted",
    "then": "Marks the packet as delivered elsewhere and keeps the link."
   },
   {
    "when": "An item or policy revision needs a lawyer who does not sign in.",
    "needs": null,
    "out": "Items for legal review",
    "back": "Legal review results",
    "then": "Records the legal review on the item with who and when."
   }
  ]
 },
 "public_information": {
  "want": "Answer public records requests on time",
  "win": "Enter one request exactly as it arrived, ask one department to search, get its certification, and close the request.",
  "needs": [
   {
    "kind": "people",
    "why": "Each department needs a head, or someone with a role, who can sign in and certify the search."
   }
  ],
  "better": [
   {
    "kind": "places",
    "why": "Your schools and buildings. Everything else points to one."
   },
   {
    "kind": "org_units",
    "why": "A search is asked of a department or campus. Load the departments you ask most."
   },
   {
    "kind": "records_requests",
    "why": "Open public information requests, so their clocks go on."
   },
   {
    "kind": "records_request_steps",
    "why": "What was already done on each open request."
   },
   {
    "kind": "records_places",
    "why": "Where each kind of record is kept."
   },
   {
    "kind": "nonbusiness_days",
    "why": "Days the office is closed, which change the clocks."
   }
  ],
  "later": [
   {
    "kind": "roles",
    "why": "Your own job titles read better, but Director and Specialist work on day one."
   }
  ],
  "settings": [
   {
    "key": "pir_internal_due_days",
    "recommend": 3,
    "say": "Give departments 3 business days, so the office has time before the tenth business day.",
    "source": "A district practice. No law sets it. The due date the office offers when it asks a department to search, in business days from the day it asks."
   },
   {
    "key": "pir_due_soon_days",
    "recommend": 3,
    "say": "Show dates as coming up 3 business days ahead.",
    "source": "A district choice. No law sets it. A date this many business days away or fewer is listed as coming up."
   },
   {
    "key": "pir_escalate_after_days",
    "recommend": 1,
    "say": "Tell the office the first business day a search is late.",
    "source": "A district practice. No law sets it. An assignment this many business days past due is raised with the Public Information Office."
   },
   {
    "key": "pir_tracking_prefix",
    "recommend": "PIR",
    "say": "Keep PIR, or use the letters your old log used. Choose before the first request.",
    "source": "A district choice. No law sets it. Tracking numbers read PREFIX-YEAR-NUMBER, counted from 1 each calendar year."
   },
   {
    "key": "pir_ai_flagged_items",
    "recommend": "never",
    "say": "Keep never. Items that look like student, personnel or legal records stay away from any model.",
    "source": "A district choice. \"never\": an item that looks like student, personnel, legal or security material is not sent to a model; keyword rules suggest instead. \"policy\": the district's AI policy decides (ai.prohibited_data, ai.student_data and the vendor's terms)."
   }
  ],
  "empty": {
   "Overview": {
    "say": "No requests yet. Enter the ones that are open today, oldest first, and give the day each one arrived.",
    "kind": null
   },
   "Requests": {
    "say": "Enter a request in the requestor's own words. A late entry needs a short reason, such as moved from our old log.",
    "kind": null
   },
   "Discovery": {
    "say": "This fills when a request is open. First load your departments, so there is someone to ask.",
    "kind": "org_units"
   },
   "Review": {
    "say": "Found items show here for a person to decide. Nothing comes here until a search finds something.",
    "kind": null
   },
   "Department work": {
    "say": "Searches asked of you show here. To ask others, load the department heads and their emails.",
    "kind": "people"
   },
   "Legal": {
    "say": "The rules are loaded. Add the nonbusiness days your board designated, and name your counsel in Core.",
    "kind": null
   },
   "Connectors": {
    "say": "Nothing needs connecting to start. A person can search and report what they found.",
    "kind": null
   }
  },
  "edges": [
   {
    "when": "A department must search and its staff do not sign in to K12 Stack.",
    "needs": null,
    "out": "Records search request for a department",
    "back": "Department search certification",
    "then": "Records the certification as reported on paper, entered by the office, and clears that department on the coverage report."
   },
   {
    "when": "Email, shared drives or another program must be searched and its connector is off.",
    "needs": "technology",
    "out": "Search terms for IT",
    "back": "Items found",
    "then": "Lists each item on Review as found, waiting on a person to decide if it is responsive."
   },
   {
    "when": "Items are marked responsive and must be collected, redacted and sent.",
    "needs": null,
    "out": "Responsive items to redact and release",
    "back": "Release results",
    "then": "Records Made available on that day, keeps the release reference, and offers to close the request."
   },
   {
    "when": "The district asks the Attorney General for a ruling.",
    "needs": null,
    "out": "Ruling request packet list",
    "back": "Ruling received",
    "then": "Records AG decision received with its number and starts the step to act on it."
   },
   {
    "when": "A cost estimate or deposit must be billed and Business and Finance is off.",
    "needs": "business_office",
    "out": "Records charge to bill",
    "back": "Records payment received",
    "then": "Records Deposit received on the paid day, which restarts the dates the rules count."
   },
   {
    "when": "The board is asked to designate nonbusiness days and Board and Governance is off.",
    "needs": "governance",
    "out": "Nonbusiness days for the board to designate",
    "back": "Board action on nonbusiness days",
    "then": "Adds each approved day with its board reference and recounts the open dates."
   }
  ]
 },
 "communications": {
  "want": "Send staff and families a message they receive",
  "win": "Load your staff, write one message to all staff, send it, and see who got it.",
  "needs": [
   {
    "kind": "people",
    "why": "The people list is the address book for staff messages, and a second person at manager level or above in Communications must approve large messages and every alert."
   }
  ],
  "better": [
   {
    "kind": "places",
    "why": "Your schools and buildings. Everything else points to one."
   },
   {
    "kind": "org_units",
    "why": "Campuses and departments on the org chart are what a message is aimed at."
   },
   {
    "kind": "alert_templates",
    "why": "Alerts are written and approved before the emergency, so sending one takes a tap."
   },
   {
    "kind": "comm_audiences",
    "why": "Saved audiences let people pick a group by name."
   }
  ],
  "later": [
   {
    "kind": "students",
    "why": "Students from the enrollment system, by campus."
   },
   {
    "kind": "student_families",
    "why": "Turns on messages to families, once Student Records is on."
   },
   {
    "kind": "enrollments",
    "why": "Turns on messages to one class, once Teaching and Learning is on."
   }
  ],
  "settings": [
   {
    "key": "comm_alert_senders",
    "recommend": null,
    "say": "Name at least two people by email before the first day. The list starts empty, so no one can send an alert.",
    "source": "A district choice. No law sets it. Only these people (by email) can send an emergency alert, with no approval step."
   },
   {
    "key": "comm_approval_over",
    "recommend": 25,
    "say": "Keep 25, and add a second Communications approver first. A one-person office cannot send anything larger.",
    "source": "A district choice. No law sets it. A message to more people than this waits for a second person in Communications."
   },
   {
    "key": "comm_languages",
    "recommend": [
     "en",
     "es"
    ],
    "say": "List the languages your families read. A person approves each translation.",
    "source": "A district choice. No law sets it. The languages a family message can be written in."
   }
  ],
  "empty": {
   "Overview": {
    "say": "Nothing has been sent yet. Load your staff list, then write a first message to all staff.",
    "kind": "people"
   },
   "Compose": {
    "say": "You can write to staff today. Families can be picked once Student Records is on or a family contact list is loaded.",
    "kind": "people"
   },
   "Messages": {
    "say": "No messages yet. Write one to your own department first. It is a safe test.",
    "kind": null
   },
   "Alerts": {
    "say": "No alerts are ready. Load your alert wording, have a second person approve it, then name who may send it in Settings.",
    "kind": "alert_templates"
   },
   "Audiences": {
    "say": "No saved audiences. Load a short list such as All staff and each campus staff, so people pick a name.",
    "kind": "comm_audiences"
   }
  },
  "edges": [
   {
    "when": "A message is ready for the families of a campus and Student Records is off.",
    "needs": "student_records",
    "out": "Family message to send from your notification program",
    "back": "Family message results",
    "then": "Marks the message as sent by the other program, with its reference and its counts, so the history stays in one place."
   },
   {
    "when": "A named sender sends an emergency alert to families and Student Records is off.",
    "needs": "student_records",
    "out": "Emergency alert to send now",
    "back": "Emergency alert results",
    "then": "Records when the other program sent it. Until that answer is loaded, the alert must read \"Not sent to families\" in red."
   },
   {
    "when": "A message is ready for one class and Teaching and Learning is off.",
    "needs": "learning",
    "out": "Class message to send from your classroom program",
    "back": "Class message results",
    "then": "Marks the message as sent elsewhere with its counts."
   },
   {
    "when": "A family message needs another language.",
    "needs": null,
    "out": "Message to translate",
    "back": "Translated message",
    "then": "Saves it as an unapproved version. A second person approves it before it is sent."
   },
   {
    "when": "The district wants the message to go by text.",
    "needs": null,
    "out": "Message to text from your notification program",
    "back": "Text results",
    "then": "Adds the text delivery counts beside the email and in-app counts."
   }
  ]
 }
};
