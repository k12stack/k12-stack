// The one description of every stack. Data only: no imports, no functions.
// The demo app (app/stacks.js), the database catalog test (core/tests/catalog_manifest.test.sql), the docs tables
// (scripts/manifest-docs.mjs) and k12stack.org (published as /stacks/manifest.json) all read it or are checked
// against it. Change a stack here first. Work order 2026-12-01, task 1.
//
// pages: the stack's screen files; their default exports are merged into its screens. mounts: a screen this stack
// shows from another file (Core's access panel, an Employee Stack screen inside HR), loaded only when opened.
// settingsCategories: the settings registry categories (settings.category) this stack shows on its Settings screen.
// menuNeeds: a screen shown only to holders of a capability, or of a part ("role:<part>") that the stack's menuRoles
// server function names for the signed-in person. Focus only: the server checks every read and write.
// status: live | coming_soon. sort and defaultChief equal stack_catalog. defaultChief is only what the setup
// wizard suggests: a district decides who runs each stack (CLAUDE.md, Chiefs and stacks).
export default {
  "version": 1,
  "chiefs": [
    {
      "id": "coo",
      "short": "COO",
      "title": "Chief Operations Officer"
    },
    {
      "id": "cfo",
      "short": "CFO",
      "title": "Chief Financial Officer"
    },
    {
      "id": "chro",
      "short": "CHRO",
      "title": "Chief Human Resources Officer"
    },
    {
      "id": "cto",
      "short": "CTO",
      "title": "Chief Technology Officer"
    },
    {
      "id": "cos",
      "short": "Chief of Staff",
      "title": "Chief of Staff"
    },
    {
      "id": "cco",
      "short": "CCO",
      "title": "Chief Communications Officer"
    },
    {
      "id": "cao",
      "short": "CAO",
      "title": "Chief Academic Officer"
    }
  ],
  "groups": [
    {
      "id": "operations",
      "name": "Operations"
    },
    {
      "id": "business",
      "name": "Business and finance"
    },
    {
      "id": "people",
      "name": "People"
    },
    {
      "id": "academics",
      "name": "Teaching and students"
    },
    {
      "id": "technology",
      "name": "Technology"
    },
    {
      "id": "governance",
      "name": "Governance and communications"
    }
  ],
  "core": {
    "id": "core",
    "name": "Core Stack",
    "tag": "The foundation",
    "blurb": "One district-owned framework under every stack: people and accounts, the org chart, job titles, approval paths, settings, bulk import, the event bus and a hash-chained audit log.",
    "modules": [
      "People",
      "Org chart",
      "Approval paths",
      "Settings",
      "Import",
      "Signatures",
      "Audit"
    ],
    "menus": {
      "default": [
        "Overview",
        "People",
        "Org chart",
        "Job titles",
        "Approval paths",
        "Settings",
        "Sign-in",
        "Security",
        "Backups",
        "Reporting",
        "Stacks",
        "Access",
        "Integrations",
        "Connections",
        "Portals",
        "Signatures",
        "Import",
        "Audit"
      ]
    },
    "demoRoles": [
      "System Architect"
    ],
    "tryThis": "Open Approval paths to see who signs off on what, by dollar amount.",
    "pages": [
      "app/pages/core.js",
      "app/pages/access.js",
      "app/pages/core-reporting.js",
      "app/pages/core-sync.js",
      "app/pages/core-security.js",
      "app/pages/signatures.js"
    ],
    "mounts": [
      {
        "view": "Access",
        "from": "app/pages/access.js",
        "export": "accessPage"
      },
      {
        "view": "Integrations",
        "from": "app/pages/campus.js",
        "export": "integrationsPage"
      },
      {
        "view": "Connections",
        "from": "app/pages/connections.js",
        "export": "connectionsCore"
      }
    ],
    "settingsCategories": [
      "AI",
      "District",
      "Portals",
      "Security",
      "Signatures",
      "Structure"
    ]
  },
  "aliases": {
    "purchasing": "business_office"
  },
  "stacks": [
    {
      "id": "work_orders",
      "name": "Work Order Stack",
      "tag": "Maintenance",
      "blurb": "Work orders with response deadlines and escalation, assets and preventive maintenance, inspections, labor and vendor cost, cleanliness levels by campus, parts in every stockroom and truck, asbestos and pest registers, and campus health with FCI.",
      "group": "operations",
      "status": "live",
      "sort": 1,
      "defaultChief": "coo",
      "inCatalog": true,
      "modules": [
        "Work orders",
        "Assets and PM",
        "Inspections",
        "Campus health",
        "Cleanliness",
        "Parts",
        "Asbestos and pests"
      ],
      "menus": {
        "default": [
          "Overview",
          "Work orders",
          "Assets and PM",
          "Inspections",
          "Campus health",
          "Cleanliness",
          "Parts",
          "Asbestos and pests",
          "Settings",
          "Import"
        ]
      },
      "menuNeeds": {},
      "importKinds": ["places", "hand_over_answers", "assets", "inspection_points", "records", "work_orders", "inventory"],
      "settingsCategories": [
        "Facilities"
      ],
      "folders": [
        "stacks/facilities"
      ],
      "dbModules": [
        "facilities"
      ],
      "pages": [
        "app/pages/workorders.js"
      ],
      "mounts": [],
      "seeds": [
        "demo.sql",
        "demo_cleanliness.sql",
        "demo_procedures.sql",
        "demo_work_orders.sql"
      ],
      "demoRoles": [
        "Director of Maintenance",
        "HVAC Technician",
        "Operations chief"
      ],
      "tryThis": "Open Campus health and see which buildings are past their deadlines."
    },
    {
      "id": "facility_rentals",
      "name": "Facility Rental Stack",
      "tag": "Community use",
      "blurb": "Community-use requests, insurance checks, approvals, fees and waivers, payments, and setup work orders sent to Maintenance automatically.",
      "group": "operations",
      "status": "live",
      "sort": 2,
      "defaultChief": "coo",
      "inCatalog": true,
      "modules": [
        "Requests",
        "Calendar",
        "Payments",
        "Organizations",
        "Venues",
        "Book a venue",
        "My bookings"
      ],
      "menus": {
        "default": [
          "Overview",
          "Requests",
          "Calendar",
          "Payments",
          "Organizations",
          "Venues",
          "Blackouts",
          "Game tickets",
          "Settings",
          "Import"
        ],
        "renter": [
          "Book a venue",
          "My bookings"
        ]
      },
      "menuNeeds": {},
      "importKinds": ["places", "hand_over_answers", "venues", "blackouts", "reservations", "rental_groups", "rental_equipment", "rental_payments"],
      "settingsCategories": [
        "Facility Rentals"
      ],
      "folders": [
        "stacks/rentals"
      ],
      "dbModules": [
        "rentals"
      ],
      "pages": [
        "app/pages/rentals.js"
      ],
      "mounts": [],
      "seeds": [
        "demo.sql",
        "demo_tickets.sql",
        "demo_facility_rentals_screens.sql",
        "demo_rentals_transfers.sql"
      ],
      "demoRoles": [
        "Director of Facility Rentals",
        "Rentals Coordinator",
        "Outside renter"
      ],
      "tryThis": "Switch to the Outside renter and book a gym the way a community group would."
    },
    {
      "id": "projects",
      "name": "Project Management Stack",
      "tag": "Capital and bond",
      "blurb": "Bond program tracking from authorization to closeout: budgets by cost code, change orders under the 25 percent rule, pay applications with retainage paid through AP, RFIs, submittals and the monthly board report. Daily reports, punch items, drawings with pins, schedules, closeout and a sign-in for contractors keep the job site in the same place. A capital plan weighs what every building needs against the money there is.",
      "group": "operations",
      "status": "live",
      "sort": 3,
      "defaultChief": "coo",
      "inCatalog": true,
      "modules": ["Projects", "Change orders", "Pay applications", "RFIs and submittals", "Daily reports", "Site items", "Drawings", "Site meetings", "Materials", "Contractors", "Schedule", "Closeout", "Project cash", "Capital plan", "Facility plan", "Board report", "Funding"],
      "menus": {
        "default": ["Overview", "Projects", "Change orders", "Pay applications", "RFIs and submittals", "Daily reports", "Site items", "Drawings", "Site meetings", "Materials", "Contractors", "Schedule", "Closeout", "Project cash", "Capital plan", "Facility plan", "Board report", "Funding", "Settings", "Import"]
      },
      "menuNeeds": {},
      "importKinds": ["places", "hand_over_answers", "capital_projects", "project_budgets", "capital_programs", "funding_sources", "bond_sales", "cost_codes", "construction_contracts", "schedule_of_values", "project_spending", "pay_app_payments", "unit_costs", "facility_needs", "campus_capacity", "handover_equipment"],
      "settingsCategories": ["Capital", "Capital Projects"],
      "folders": ["stacks/capital"],
      "dbModules": ["capital"],
      "pages": ["app/pages/projects.js", "app/pages/construction.js", "app/pages/sites.js"],
      "mounts": [],
      "seeds": ["demo.sql", "demo_sites.sql", "demo_capital.sql"],
      "demoRoles": ["Director of Construction", "Project Manager", "Operations chief"],
      "tryThis": "Open the public bond dashboard: what taxpayers would see, with no sign-in."
    },
    {
      "id": "energy",
      "name": "Energy Management Stack",
      "tag": "Utilities and energy",
      "blurb": "Utility accounts, meters, bills and building equipment in one place, with a command center that ranks what needs attention: overnight and weekend use, bills that are missing or wrong, equipment left running or fighting itself. Each item has its evidence and an estimated cost. Bills go to Business and Finance as requisitions when a person sends them. It monitors and recommends; it cannot control building equipment.",
      "group": "operations",
      "status": "live",
      "sort": 4,
      "defaultChief": "coo",
      "inCatalog": true,
      "modules": [
        "Command center",
        "Equipment",
        "Accounts and meters",
        "Bills",
        "Budget and forecast"
      ],
      "menus": {
        "default": [
          "Command center",
          "Equipment",
          "Accounts and meters",
          "Bills",
          "Budget and forecast",
          "Settings",
          "Import"
        ]
      },
      "menuNeeds": {},
      "importKinds": ["places", "hand_over_answers", "utility_providers", "energy_sites", "utility_accounts", "utility_meters", "utility_bills", "energy_equipment", "energy_budgets", "weather_days", "utility_bill_payments", "meter_readings"],
      "settingsCategories": [
        "Energy"
      ],
      "folders": [
        "stacks/energy"
      ],
      "dbModules": [
        "energy"
      ],
      "pages": [
        "app/pages/energy.js"
      ],
      "mounts": [],
      "seeds": [
        "demo_energy.sql"
      ],
      "demoRoles": [
        "Energy Manager",
        "Energy Specialist"
      ],
      "tryThis": "As the Energy Manager, open the first item on the command center and press Evidence. The chart shows the nights that changed. Everything in the demo is sample data and says so."
    },
    {
      "id": "transportation",
      "name": "Transportation Stack",
      "tag": "Routes and fleet",
      "blurb": "Riders and routes on a map, with drivers, the fleet, trips, plan-required rides and incidents. Private details open with a reason.",
      "group": "operations",
      "status": "live",
      "sort": 5,
      "defaultChief": "coo",
      "inCatalog": true,
      "modules": [
        "Riders",
        "Stops and routes",
        "Map",
        "Drivers",
        "Fleet",
        "Trips",
        "Special transportation",
        "Incidents",
        "State reports",
        "My bus",
        "What the rules ask"
      ],
      "menus": {
        "default": [
          "Overview",
          "Riders",
          "Stops and routes",
          "Map",
          "Drivers",
          "Fleet",
          "Trips",
          "Special transportation",
          "Incidents",
          "State reports",
          "My bus",
          "What the rules ask",
          "Import",
          "Settings"
        ]
      },
      "menuNeeds": {},
      "importKinds": ["places", "hand_over_answers", "transportation_vehicles", "transportation_stops", "transportation_runs", "transportation_drivers", "transportation_riders", "driver_credentials", "transportation_depots", "transportation_bell_times", "transportation_checklist"],
      "settingsCategories": [
        "Transportation"
      ],
      "folders": [
        "stacks/transportation"
      ],
      "dbModules": [
        "transportation"
      ],
      "pages": [
        "app/pages/transportation.js"
      ],
      "mounts": [],
      "seeds": [
        "demo_transportation.sql"
      ],
      "demoRoles": [
        "Director of Transportation",
        "Routing Specialist",
        "Bus Driver"
      ],
      "tryThis": "As the Routing Specialist, assign a rider on Riders, then open their home and stop: it asks why. All of it is sample data."
    },
    {
      "id": "safety",
      "name": "Safety and Security Stack",
      "tag": "School safety duties",
      "blurb": "What Texas asks of school safety, on one calendar: weekly door inspections, each problem followed to repair and re-check, drills, plans, committee, audits, officers, equipment, threat teams, events, incidents and evidence. Each duty cites its source.",
      "group": "operations",
      "status": "live",
      "sort": 6,
      "defaultChief": "coo",
      "inCatalog": true,
      "modules": [
        "Calendar",
        "Doors",
        "Drills",
        "Plans",
        "Committee",
        "Audits and findings",
        "People",
        "Equipment",
        "Threat teams",
        "Events",
        "Incidents",
        "Evidence",
        "Report a problem",
        "What the rules ask"
      ],
      "menus": {
        "default": [
          "Today",
          "Calendar",
          "Doors",
          "Drills",
          "Plans",
          "Committee",
          "Audits and findings",
          "People",
          "Equipment",
          "Threat teams",
          "Events",
          "Incidents",
          "Evidence",
          "Report a problem",
          "What the rules ask",
          "Setup",
          "Import",
          "Settings"
        ]
      },
      "menuNeeds": {},
      "importKinds": ["places", "hand_over_answers", "safety_doors", "safety_campuses", "safety_equipment", "safety_drills"],
      "settingsCategories": [
        "Safety and Security"
      ],
      "folders": [
        "stacks/safety"
      ],
      "dbModules": [
        "safety"
      ],
      "pages": [
        "app/pages/safety.js"
      ],
      "mounts": [],
      "seeds": [
        "demo_safety.sql"
      ],
      "demoRoles": [
        "Director of Safety and Security",
        "Principal, Riverbend Elementary",
        "Safety Specialist"
      ],
      "tryThis": "As the Director of Safety and Security, open Doors at Founders High. The door that does not latch opened a work order in Maintenance and closes only after someone else re-checks it. All of it is sample data."
    },
    {
      "id": "business_office",
      "name": "Business and Finance Stack",
      "tag": "Purchasing and finance",
      "blurb": "Purchasing and finance in one stack: requisitions and purchase orders checked against contracts and Texas procurement law (TEC 44.031), vendors and inventory, then budget, accounts payable with three-way match, payment runs and the general ledger (TASBO, FASRG).",
      "group": "business",
      "status": "live",
      "sort": 10,
      "defaultChief": "cfo",
      "inCatalog": true,
      "modules": ["Budget", "Forecast", "Cash flow", "Similar districts", "Requisitions", "Purchase orders", "Contracts", "Contract review", "Sealed bids", "Positions to fund", "Vendors", "Inventory", "Accounts payable", "Payment runs", "Payroll", "General ledger"],
      "menus": {
        "default": ["Overview", "Budget", "Next year's budget", "Forecast", "Cash flow", "Similar districts", "Chart of accounts", "Requisitions", "Purchase orders", "Contracts", "Contract review", "Procurements", "Sealed bids", "Positions to fund", "Vendors", "Inventory", "Accounts payable", "Payment runs", "Payroll", "Pay runs", "Payroll setup", "Bank and tax files", "Cards and travel", "Payments by year", "Journal", "General ledger", "Financial statements", "Year end", "Receipts", "Receivables", "Activity funds", "Investments", "Grants", "Capital assets", "Leases", "Debt", "Working papers", "Board report", "Bank accounts", "Bank reconciliation", "Old checks", "Reports", "Switching over", "Settings", "Import"]
      },
      "menuNeeds": {},
      "importKinds": ["places", "hand_over_answers", "account_codes",
        "journal_templates",
        "vendor_compliance",
        "contract_rules",
        "vendor_bank_details",
        "coding_rules",
        "budget_organizations",
        "bank_accounts",
        "budgets",
        "finance_history",
        "cash_months",
        "peer_districts",
        "peer_money",
        "vendors",
        "contracts",
        "inventory",
        "records",
        "open_purchase_orders",
        "open_invoices",
        "opening_balances",
        "history_summaries",
        "old_trial_balance",
        "pay_groups",
        "deduction_codes",
        "person_deductions",
        "payroll_ytd",
        "payroll_register",
        "bank_statement_lines",
        "payroll_people",
        "payroll_hours",
        "asset_classes",
        "capital_assets"
      ],
      "settingsCategories": [
        "Finance",
        "Payroll"
      ],
      "folders": [
        "stacks/procurement",
        "stacks/finance",
        "stacks/payroll"
      ],
      "dbModules": [
        "procurement",
        "finance",
        "payroll"
      ],
      "pages": ["app/pages/money.js", "app/pages/forecast.js", "app/pages/staffing.js", "app/pages/money-purchasing.js", "app/pages/contract-review.js", "app/pages/money-payables.js", "app/pages/money-ledger.js", "app/pages/money-more.js", "app/pages/money-assets.js", "app/pages/money-checks.js", "app/pages/money-reports.js", "app/pages/money-files.js", "app/pages/money-switch.js", "app/pages/money-payroll.js"],
      "mounts": [],
      "seeds": [
        "demo.sql",
        "demo_payroll.sql",
        "demo_office_files.sql",
        "demo_business_screens.sql",
        "demo_contracts.sql",
        "demo_assets_checks.sql",
        "demo_order_lines.sql",
        "demo_bids.sql"
      ],
      "demoRoles": [
        "AP Manager",
        "AP Clerk",
        "Finance chief",
        "Purchasing Manager",
        "Buyer",
        "Campus requester"
      ],
      "tryThis": "As the AP Clerk, try to approve an invoice. Separation of duties stops you."
    },
    {
      "id": "planning_funding",
      "name": "Planning and Funding Stack",
      "tag": "Improvement planning",
      "blurb": "District and campus improvement plans as one record, from priority to measured result, with the money planned behind each strategy. Approved by a second person and sealed.",
      "group": "business",
      "status": "live",
      "sort": 11,
      "defaultChief": "cfo",
      "inCatalog": true,
      "modules": [
        "Plans",
        "Funding",
        "Progress",
        "What the law asks",
        "Priorities"
      ],
      "menus": {
        "default": [
          "Overview",
          "Plans",
          "Funding",
          "Progress",
          "Reviews",
          "Committees",
          "What the law asks",
          "Compliance",
          "Grants",
          "Evidence",
          "Requirement library",
          "Priorities",
          "Settings",
          "Import"
        ]
      },
      "menuNeeds": {},
      "importKinds": ["places", "hand_over_answers", "planning_priorities", "planning_review_windows", "planning_needs", "planning_lines", "planning_money", "planning_results", "planning_plans"
      ],
      "settingsCategories": [
        "Planning and Funding"
      ],
      "folders": [
        "stacks/planning"
      ],
      "dbModules": [
        "planning",
        "federal_programs"
      ],
      "pages": [
        "app/pages/planning.js",
        "app/pages/grants.js"
      ],
      "mounts": [],
      "seeds": [
        "demo_planning.sql",
        "demo_grants_plans.sql"
      ],
      "demoRoles": [
        "Director of Planning and Accountability",
        "Planning Specialist",
        "Principal"
      ],
      "tryThis": "As the Director, approve the plan that is waiting, then try to edit a goal: it is sealed. Everything in the demo is sample data."
    },
    {
      "id": "hr",
      "name": "Human Resource Stack",
      "tag": "People and positions",
      "blurb": "Positions, work calendars and pay dates, pay rates with a plain-language explainer (including mid-year hires), credentials with expiry alerts, fingerprint clearances, onboarding, leave balances with docking when they run out, a kiosk time clock with badges, weekly timesheets, overtime and comp time, second jobs and extra duty on their own accounts, shifts, signed time records for grant-paid staff, progressive discipline, investigations, grievances and accommodations, hiring from job description to hire with a job board on k12stack.org, and an employee view. HR sets the pay; payroll in the Business Office pays it.",
      "group": "people",
      "status": "live",
      "sort": 20,
      "defaultChief": "chro",
      "inCatalog": true,
      "modules": ["People", "Positions", "Hiring", "Hiring desk", "Job descriptions", "Contracts", "Pay plans", "Service records", "Credentials", "Staff courses", "Clearances", "Calendars", "Pay rates", "Leave", "Time", "Jobs and shifts", "Kiosk", "Relations", "Onboarding", "My HR"],
      "menus": {
        "default": ["Overview", "People", "Positions", "Hiring", "Hiring desk", "Job descriptions", "Contracts", "Pay plans", "Service records", "Credentials", "Staff courses", "Clearances", "Calendars", "Pay rates", "Leave", "Substitutes", "Time", "Jobs and shifts", "Kiosk", "Relations", "Onboarding", "My HR", "Settings", "Import"],
        "employee": ["My HR", "Jobs", "My hiring"]
      },
      "menuNeeds": {
        "Substitutes": "hr.sub.manage"
      },
      "importKinds": ["places", "hand_over_answers", "credential_types", "positions", "credentials", "clearances", "leave_balances", "substitutes", "pay_stubs", "training_requirements", "training_records", "time_punches", "employees", "pay_rates", "employment_contracts", "work_calendars", "absences_booked", "onboarding_steps", "registry_checks", "staff_contacts", "service_years", "pay_plan_lines", "job_descriptions", "open_postings", "past_applicants"],
      "settingsCategories": ["Human Resources", "Leave and substitutes"],
      "folders": ["stacks/people"],
      "dbModules": ["people"],
      "pages": ["app/pages/hr.js", "app/pages/hiring.js", "app/pages/staff-courses.js", "app/pages/staffing.js"],
      "mounts": [
        {
          "view": "Substitutes",
          "from": "app/pages/campus.js",
          "export": "hrSubstitutesPage"
        },
        {
          "view": "Jobs and shifts",
          "from": "app/time-screens.js",
          "export": "hrJobsPage"
        },
        {
          "view": "Staff courses",
          "from": "app/pages/staff-courses.js",
          "export": "staffCoursesPage"
        }
      ],
      "seeds": ["demo.sql", "demo_hiring.sql", "demo_time_off.sql", "demo_time_pay.sql", "demo_leaving.sql", "demo_staff_courses.sql", "demo_hr_group.sql"],
      "demoRoles": ["Director of Human Resources", "HR Specialist", "HR Clerk", "HR chief", "Employee (teacher)"],
      "tryThis": "Switch to Employee (teacher) and open My HR: a teacher hired mid-year reads exactly how their pay was figured."
    },
    {
      "id": "campus",
      "name": "Employee Stack",
      "tag": "Employee self-service and substitutes",
      "blurb": "Every campus employee opens on My day, built from their role: pay, TRS service, paydays, paychecks and deductions, leave, absences with a sub, the time clock, extra duty, required training, certificates, and one-tap work orders and tech tickets. Principals approve absences and see coverage and patterns; the office fills sub jobs with phone numbers in hand; substitutes get a calendar, their availability, and one-tap accept by text or email, first come, first served, for any position.",
      "group": "people",
      "status": "live",
      "sort": 25,
      "defaultChief": "chro",
      "inCatalog": true,
      "modules": ["My day", "My requests", "My HR", "My job", "My courses", "Absences", "My team", "Subs", "Staffing", "Staff", "Access", "Sub jobs", "My schedule", "District policies", "Grievances", "Legal holds"],
      "menus": {
        "default": ["My day", "My requests", "My HR", "My job", "My courses", "Absences", "My team", "My tickets", "How-to guides", "Directory", "Forms", "Subs", "Staffing", "Staff", "Access", "District policies", "Grievances", "Legal holds", "Settings", "Import"],
        "sub": ["Forms", "Sub jobs", "My schedule", "My profile", "My courses"]
      },
      "menuNeeds": {
        "Subs": "campus.sub.fill",
        "Staff": "campus.staff.view",
        "Access": "campus.team.manage",
        "Settings": "campus.desk.manage",
        "Import": "campus.desk.manage"
      },
      "importKinds": ["places", "hand_over_answers", "work_calendars", "positions", "employees", "leave_balances", "substitutes", "absences_booked", "training_requirements", "training_records"],
      "settingsCategories": ["Leave and substitutes"],
      "folders": ["stacks/employee"],
      "dbModules": ["employee"],
      "pages": ["app/pages/campus.js", "app/pages/gov-staff.js", "app/pages/staffing.js"],
      "mounts": [
        {
          "view": "My HR",
          "from": "app/pages/hr.js",
          "export": "myHrPage"
        },
        {
          "view": "My team",
          "from": "app/time-screens.js",
          "export": "teamPage"
        },
        {
          "view": "My courses",
          "from": "app/pages/staff-courses.js",
          "export": "myCoursesPage"
        }
      ],
      "seeds": ["demo_campus.sql", "demo_forms.sql"],
      "demoRoles": ["Teacher", "Principal", "Assistant Principal", "Administrative Assistant", "Attendance Clerk", "Counselor", "Custodian", "Substitute", "HR chief"],
      "tryThis": "Switch to the Substitute and accept a job the way a sub would from a text message."
    },
    {
      "id": "learning",
      "name": "Teaching and Learning Stack",
      "tag": "Classes, quizzes, TEKS and grades",
      "blurb": "The LMS in Texas terms: a page for every class, work turned in as files, photos or links, rubrics, quizzes that mark themselves, assignments aligned to the TEKS, a gradebook with averages and TEKS mastery from the same grades, grading alerts when work waits more than a week, a student to-do list, and grades in the family portal. Work not yet graded never counts against a student.",
      "group": "academics",
      "status": "live",
      "sort": 26,
      "defaultChief": "cao",
      "inCatalog": true,
      "modules": [
        "My classes",
        "Course pages",
        "Master courses",
        "Family messages",
        "Easy for everyone",
        "Class notices",
        "Gradebook",
        "Grade work",
        "Quizzes",
        "District tests",
        "Rubrics",
        "Grading alerts",
        "Falling behind",
        "Progress notices",
        "Eligibility",
        "Library",
        "TEKS coverage",
        "Class tools",
        "Rosters",
        "Connections",
        "Campus"
      ],
      "menus": {
        "default": [
          "My classes",
          "Course pages",
          "Master courses",
          "Family messages",
          "Easy for everyone",
          "Class notices",
          "Gradebook",
          "Grade work",
          "Quizzes",
          "District tests",
          "Rubrics",
          "Grading alerts",
          "Falling behind",
          "Progress notices",
          "Library",
          "Campus",
          "Notice tracker",
          "Eligibility",
          "TEKS coverage",
          "Material reviews",
          "Class tools",
          "Rosters",
          "Connections",
          "TEKS",
          "Courses",
          "Settings",
          "Import"
        ]
      },
      "menuNeeds": {
        "Campus": "learning.campus.view",
        "Notice tracker": [
          "learning.campus.view",
          "learning.schedule.manage"
        ],
        "Eligibility": "learning.campus.view",
        "TEKS coverage": [
          "learning.content.manage",
          "learning.library.approve"
        ],
        "Material reviews": [
          "learning.content.manage",
          "learning.library.approve"
        ],
        "Class tools": "learning.class.teach",
        "Family messages": ["learning.class.teach", "learning.campus.view"],
        "Easy for everyone": ["learning.class.teach", "learning.campus.view", "learning.content.manage"],
        "Falling behind": ["learning.class.teach", "learning.campus.view"],
        "Class notices": "learning.class.teach",
        "Grade work": "learning.class.teach",
        "Quizzes": ["learning.class.teach", "learning.content.manage"],
        "Rubrics": ["learning.class.teach", "learning.content.manage"],
        "District tests": ["learning.class.teach", "learning.campus.view", "learning.content.manage"],
        "Master courses": ["learning.class.teach", "learning.content.manage"],
        "Rosters": "learning.content.manage",
        "Courses": "learning.content.manage"
      },
      "importKinds": ["places", "hand_over_answers", "courses", "standards", "academic_sessions", "classes", "enrollments", "library_items", "students", "student_families", "school_years", "school_calendar"],
      "settingsCategories": ["Teaching and Learning"],
      "folders": ["stacks/learning"],
      "dbModules": ["learning"],
      "pages": ["app/pages/learning.js", "app/pages/connections.js", "app/pages/classroom.js", "app/pages/quizzes.js", "app/pages/family-messages.js", "app/pages/district-curriculum.js", "app/pages/easy-for-everyone.js", "app/pages/falling-behind.js", "app/pages/class-notices.js"],
      "mounts": [],
      "seeds": ["demo_learning.sql", "demo_classroom.sql", "demo_everyday_grading.sql", "demo_district_tests.sql", "demo_accessible_spanish.sql", "demo_groups_and_behind.sql", "demo_class_notices.sql"],
      "demoRoles": ["Teacher", "Principal", "Academic chief"],
      "tryThis": "As the Teacher, open Grading alerts: work waiting more than a week shows up before a parent asks."
    },
    {
      "id": "student_records",
      "name": "Student Records Stack",
      "tag": "The student information system",
      "blurb": "The student information system: enrollment and online registration, attendance, scheduling, report cards and transcripts, discipline and special programs, on top of the student, the adults recorded against them, custody and court orders. Restricted fields are masked until someone with the role asks with a reason, the most sensitive records are encrypted, and nothing leaves without a purpose, a destination and, for anything large or sensitive, a second person.",
      "group": "academics",
      "status": "live",
      "sort": 27,
      "defaultChief": "cao",
      "inCatalog": true,
      "modules": ["Students", "Families", "Enrollment", "Next year", "Transfers", "Enrollment outlook", "Attendance areas", "Attendance", "Scheduling", "Report cards", "Discipline", "Special programs", "Athletics", "School events", "Check-out", "Compare", "Fees and lunch", "Data protection"],
      "menus": {
        "default": ["Students", "Families", "Enrollment", "Next year", "Transfers", "Enrollment outlook", "Attendance areas", "Attendance", "Scheduling", "Report cards", "Discipline", "Special programs", "Athletics", "School events", "Check-out", "Compare", "Fees and lunch", "Data protection", "Settings", "Import"]
      },
      "menuNeeds": {
        "Students": "campus.students.view",
        "Families": "campus.family.manage",
        "Data protection": "campus.students.view",
        "Enrollment": "campus.students.view",
        "Enrollment outlook": "sis.outlook.manage",
        "Attendance areas": "sis.outlook.manage",
        "Next year": "sis.enroll.manage",
        "Attendance": "sis.attendance.take",
        "Scheduling": "sis.schedule.manage",
        "Report cards": "sis.grades.post",
        "Discipline": "sis.discipline.report",
        "Special programs": "sis.programs.refer",
        "Transfers": "campus.students.view",
        "Athletics": "sis.athletics.view",
        "Check-out": "sis.checkout.manage",
        "Compare": "sis.calendar.manage",
        "Fees and lunch": "sis.fees.manage",
        "School events": "sis.events.manage"
      },
      "importKinds": ["places", "hand_over_answers", "students", "student_families", "school_calendar", "enrollment_codes", "registration_requirements", "attendance_codes", "discipline_codes", "graduation_requirements", "school_years", "grading_periods", "courses", "student_enrollments", "period_grades", "attendance_history", "past_credits", "transfer_seats", "book_copies", "student_checkouts", "enrollment_history", "enrollment_births", "planning_blocks", "past_enrollments", "past_grades", "past_absences", "schedule_sections", "course_requests", "lunch_balances", "student_charges", "school_events"],
      "settingsCategories": ["Parent portal", "Student data protection", "Enrollment", "Attendance", "Scheduling", "Grades and transcripts", "Discipline", "Athletics"],
      "folders": ["stacks/student"],
      "dbModules": ["student"],
      "pages": ["app/pages/student-records.js", "app/pages/sis.js", "app/pages/transfers.js", "app/pages/forecast.js", "app/pages/next-year.js"],
      "mounts": [
        {
          "view": "Check-out",
          "from": "app/pages/checkout.js",
          "export": "checkoutPage"
        }
      ],
      "seeds": ["demo_students.sql", "demo_sis.sql", "demo_student_record.sql", "demo_learning_screens.sql", "demo_attendance_follow_up.sql", "demo_rentals_transfers.sql", "demo_checkout.sql", "demo_forecast.sql", "demo_family.sql"],
      "demoRoles": ["Campus office", "General Counsel", "Principal", "Director of Student Services"],
      "tryThis": "As Principal, open Discipline and read an incident: the narrative is decrypted for you and the opening is logged against every student in it. Then open Data protection as Director of Student Services to see that log."
    },
    {
      "id": "elevate",
      "name": "Elevate Stack",
      "tag": "Instructional effectiveness",
      "blurb": "The record of teaching practice and growth: T-TESS and T-PESS appraisal with the Texas rules counted, coaching, feedback, student growth, growth plans, calibration and the Teacher Incentive Allotment, beside the district's priorities and standards. Rubrics are versioned and sealed. A rating is a person's judgment with its reason; nothing is scored by a machine. Not legal advice.",
      "group": "academics",
      "status": "live",
      "sort": 28,
      "defaultChief": "cao",
      "inCatalog": true,
      "modules": [
        "My appraisal",
        "Command center",
        "Visits",
        "Calendar",
        "Growth plan",
        "Resources",
        "Student growth",
        "Calibration",
        "Instruction",
        "Frameworks",
        "Assignments",
        "Incentive allotment",
        "Reports",
        "Rules"
      ],
      "menus": {
        "default": [
          "Overview",
          "My appraisal",
          "Command center",
          "Visits",
          "Calendar",
          "Growth plan",
          "Resources",
          "Student growth",
          "Calibration",
          "Instruction",
          "Frameworks",
          "Assignments",
          "Incentive allotment",
          "Reports",
          "Rules",
          "Settings",
          "Import"
        ]
      },
      "menuRoles": "elevate_roles",
      "menuNeeds": {
        "My appraisal": "role:employee",
        "Command center": [
          "role:appraiser",
          "role:lead"
        ],
        "Visits": [
          "role:appraiser",
          "role:lead",
          "role:coach",
          "role:employee"
        ],
        "Calendar": [
          "role:appraiser",
          "role:lead",
          "role:office"
        ],
        "Growth plan": [
          "role:employee",
          "role:coach",
          "role:appraiser",
          "role:lead"
        ],
        "Student growth": [
          "role:office",
          "role:appraiser",
          "role:lead"
        ],
        "Calibration": [
          "role:office",
          "role:appraiser",
          "role:lead"
        ],
        "Instruction": [
          "role:instruction",
          "role:lead",
          "role:office"
        ],
        "Frameworks": [
          "role:office",
          "role:instruction"
        ],
        "Assignments": "role:office",
        "Incentive allotment": [
          "role:office",
          "role:instruction"
        ],
        "Reports": [
          "role:office",
          "role:instruction"
        ],
        "Settings": "role:office",
        "Import": "role:office"
      },
      "importKinds": ["places", "hand_over_answers", "elevate_resources", "elevate_descriptors", "elevate_cycles", "elevate_assignments", "elevate_measures", "elevate_orientations", "elevate_appraisers", "elevate_past_appraisals", "school_years", "school_calendar"],
      "settingsCategories": [
        "Elevate"
      ],
      "folders": [
        "stacks/elevate"
      ],
      "dbModules": [
        "elevate"
      ],
      "pages": [
        "app/pages/elevate.js",
        "app/pages/elevate-growth.js",
        "app/pages/elevate-year.js"
      ],
      "mounts": [],
      "seeds": [
        "demo_elevate.sql",
        "demo_elevate_screens.sql"
      ],
      "demoRoles": [
        "Director of Educator Effectiveness",
        "Principal",
        "Teacher",
        "Chief Academic Officer",
        "Instructional Coach"
      ],
      "tryThis": "As the Principal, open the command center and an appraisal to see the dates the rules set. As the Teacher, open My appraisal, then Growth plan. As the Director of Educator Effectiveness, open Calendar."
    },
    {
      "id": "technology",
      "name": "Information Technology Stack",
      "tag": "Help desk and devices",
      "blurb": "Help desk tickets tied to time and supplies, devices with age, warranty and repair cost, devices and books checked out to students, depot stock that reorders itself, purchasing that runs Director, Finance, then IT purchaser with a recommendation at every step, per-person access built from the org chart, opt-in location so technicians see open tickets nearby, and a network command center with a live map, alerts folded to root cause and UPS runtime, and a cybersecurity compliance dashboard checked against Texas and federal law.",
      "group": "technology",
      "status": "live",
      "sort": 30,
      "defaultChief": "cto",
      "inCatalog": true,
      "modules": [
        "Tickets",
        "Equipment",
        "Check-out",
        "Supplies",
        "Replacement plan",
        "Purchasing",
        "Network",
        "Cybersecurity",
        "Team"
      ],
      "menus": {
        "default": [
          "Overview",
          "Tickets",
          "My work",
          "Equipment",
          "Check-out",
          "Supplies",
          "Replacement plan",
          "Purchasing",
          "Network",
          "Cybersecurity",
          "Team",
          "Automations",
          "Links",
          "Import",
          "Settings"
        ]
      },
      "menuNeeds": {
        "Check-out": [
          "technology.checkout.manage",
          "technology.checkout.setup"
        ],
        "Network": "technology.network.view",
        "Cybersecurity": "technology.cyber.view",
        "Import": "technology.device.manage"
      },
      "importKinds": ["places", "hand_over_answers", "devices", "technology_supplies", "technology_tickets", "book_titles", "book_copies", "checkout_prices", "student_checkouts", "staff_guides", "district_links"
      ],
      "settingsCategories": [
        "Technology"
      ],
      "folders": [
        "stacks/technology"
      ],
      "dbModules": [
        "technology"
      ],
      "pages": [
        "app/pages/it.js",
        "app/pages/it-inventory.js",
        "app/pages/checkout.js",
        "app/pages/it-network.js",
        "app/pages/it-network-map.js",
        "app/pages/it-cyber.js"
      ],
      "mounts": [],
      "seeds": [
        "demo_it.sql",
        "demo_it_network.sql",
        "demo_it_cyber.sql",
        "demo_procedures.sql",
        "demo_help_desk.sql",
        "demo_checkout.sql"
      ],
      "demoRoles": [
        "Director of Technology",
        "Network Administrator",
        "Field Technician",
        "Help Desk Clerk",
        "IT Purchaser",
        "Technology chief"
      ],
      "tryThis": "Switch to the Network Administrator and open Network: watch the district map, then click the switch that is down."
    },
    {
      "id": "governance",
      "name": "Board and Governance Stack",
      "tag": "Board and policy",
      "blurb": "The district's Board business in one place: what needs attention and why, agendas, meetings, minutes, directives and searchable recordings. Trustees open the packet and its papers. Staff and the public read adopted policy. Grievances go level by level to someone they don't name. Records are kept, held or destroyed only as people approve. Changes in law get a policy audit. A person decides everything. Legal rules carry their source and the date they were read.",
      "group": "governance",
      "status": "live",
      "sort": 40,
      "defaultChief": "cos",
      "inCatalog": true,
      "modules": [
        "Command center",
        "Agendas",
        "Meetings",
        "Directives",
        "Policies",
        "Recordings",
        "Closed sessions",
        "Packets",
        "Trustee questions",
        "Training",
        "Public page",
        "Law changes",
        "Policy audit",
        "Workspace",
        "Meeting briefing",
        "Calendar",
        "Closed papers",
        "Grievances",
        "Records",
        "Legal holds",
        "Limits to confirm"
      ],
      "menus": {
        "default": [
          "Command center",
          "Workspace",
          "Meeting briefing",
          "Agendas",
          "Meetings",
          "Directives",
          "Policies",
          "Recordings",
          "Closed sessions",
          "Closed papers",
          "Packets",
          "Trustee questions",
          "Grievances",
          "Training",
          "Public page",
          "Law changes",
          "Policy audit",
          "Calendar",
          "Records",
          "Legal holds",
          "Limits to confirm",
          "Settings",
          "Import"
        ]
      },
      "menuNeeds": {},
      "importKinds": ["places", "hand_over_answers", "board_meetings", "governance_obligations", "board_members", "board_policies", "agenda_items"],
      "settingsCategories": [
        "Governance"
      ],
      "folders": [
        "stacks/governance"
      ],
      "dbModules": [
        "governance"
      ],
      "pages": [
        "app/pages/governance.js",
        "app/pages/governance-recordings.js",
        "app/pages/governance-portal.js",
        "app/pages/governance-watch.js",
        "app/pages/governance-workspace.js",
        "app/pages/governance-desk.js"
      ],
      "mounts": [],
      "seeds": [
        "demo_governance.sql",
        "demo_board_desk.sql",
        "demo_counsel.sql"
      ],
      "demoRoles": [
        "Board Secretary",
        "Board Services Specialist"
      ],
      "tryThis": "As the Board Secretary, open the Workspace: each risk opens to its rule and records. Try to publish an agenda: it says what stands in the way. Open Packets and read a paper, Grievances to see who hears each one, and Records to see what is due."
    },
    {
      "id": "public_information",
      "name": "Public Information Stack",
      "tag": "Public records",
      "blurb": "The district's file on each public information request. A request is entered exactly as it arrived, sealed with a fingerprint, and given a tracking number. It owns a core task and legal hold. No one can edit the original, and everything done is a dated entry in a history that only grows. Dates are counted from rules read from Government Code chapter 552. A coverage report lists every place searched. A person decides. It is not legal advice.",
      "group": "governance",
      "status": "live",
      "sort": 41,
      "defaultChief": "cos",
      "inCatalog": true,
      "modules": [
        "Overview",
        "Requests",
        "Discovery",
        "Review",
        "Release",
        "Department work",
        "Legal",
        "Connectors"
      ],
      "menus": {
        "default": [
          "Overview",
          "Requests",
          "Discovery",
          "Review",
          "Release",
          "Department work",
          "Legal",
          "Connectors",
          "Settings",
          "Import"
        ]
      },
      "menuNeeds": {},
      "importKinds": ["places", "hand_over_answers", "records_requests", "records_request_steps", "nonbusiness_days", "records_places"],
      "settingsCategories": [
        "Public Information"
      ],
      "folders": [
        "stacks/public_information"
      ],
      "dbModules": [
        "public_information"
      ],
      "pages": [
        "app/pages/public-information.js",
        "app/pages/public-information-discovery.js",
        "app/pages/public-information-review.js",
        "app/pages/public-information-release.js"
      ],
      "mounts": [],
      "seeds": [
        "demo_public_information.sql",
        "demo_records_release.sql"
      ],
      "demoRoles": [
        "Public Information Officer",
        "Records Specialist",
        "District Counsel",
        "Department Head"
      ],
      "tryThis": "As the Public Information Officer, open Requests and enter a request that came by mail. Open it: the original cannot be edited, the legal hold is already on it, and every step you take is added to its history. Then open Discovery and Review, and Release to approve a set of records a colleague prepared."
    },
    {
      "id": "communications",
      "name": "Communications Stack",
      "tag": "Messages and alerts",
      "blurb": "Messages to staff and families with approval over a size the district sets, delivery reports, family messages in each family's language once a person approves the translation, and emergency alerts written ahead and sent by named people. Families are reached through Student Records with parent rights applied.",
      "group": "governance",
      "status": "live",
      "sort": 50,
      "defaultChief": "cco",
      "inCatalog": true,
      "modules": [
        "Compose",
        "Messages",
        "Alerts",
        "Audiences"
      ],
      "menus": {
        "default": [
          "Overview",
          "Compose",
          "Messages",
          "Alerts",
          "Audiences",
          "Settings",
          "Import"
        ]
      },
      "menuNeeds": {},
      "importKinds": ["places", "hand_over_answers", "comm_audiences", "alert_templates", "students", "student_families"],
      "settingsCategories": [
        "Communications"
      ],
      "folders": [
        "stacks/communications"
      ],
      "dbModules": [
        "communications"
      ],
      "pages": [
        "app/pages/comms.js"
      ],
      "mounts": [],
      "seeds": [
        "demo_comms.sql"
      ],
      "demoRoles": [
        "Director of Communications",
        "Communications Specialist"
      ],
      "tryThis": "As the Specialist, send the Riverbend picture day message. It waits for the Director, because you drafted it."
    },
    {
      "id": "assistant",
      "name": "District AI Assistant",
      "tag": "AI chat",
      "blurb": "A chat assistant inside every stack, on a model the district can host itself and trained for school operations. Until then, districts can connect an assistant they already use.",
      "group": "technology",
      "status": "coming_soon",
      "sort": 60,
      "defaultChief": "cto",
      "inCatalog": false,
      "modules": [],
      "menus": {
        "default": []
      },
      "menuNeeds": {},
      "importKinds": [],
      "settingsCategories": [],
      "folders": [],
      "dbModules": [],
      "pages": [],
      "mounts": [],
      "seeds": [],
      "demoRoles": [],
      "tryThis": ""
    }
  ]
};
