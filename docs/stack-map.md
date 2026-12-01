# Stack map

## Core (shared by every stack)
| Part | What it does |
|---|---|
| Identity | One sign-in (Entra ID or Google on a district server). People, positions, org chart. |
| Authority | Levels, department roles, the role catalog, approval limits, the approver list for official actions, delegation with end dates, quarterly access reviews. |
| Events | Publish/subscribe bus. Every event is stored, so any record can be traced. |
| Records | Shared master records: person, student, vendor, item, contract, account code, asset, location. |
| Documents | Evidence archive. Each file is hashed (SHA-256), linked to the records it supports, and reused. |
| Tasks | One engine for assignments: assign to several people, delegate, respond, show who completed what, keep history. |
| Calendar | Statutory and board deadlines; tasks are generated from them. |
| Assistant | Local model with the user's permissions; denied requests are logged. |
| Audit | Hash-chained log of every change and every refusal. |

## Who owns what (migration 0015)
Every stack has one chief. Every department and every database module belongs to one stack. Live stacks are marked; the rest are listed in the wizard as coming soon.

| Chief | Stack | Departments | Database modules | Status |
|---|---|---|---|---|
| COO | Work Order Stack | Maintenance | facilities | Live |
| COO | Facility Rental Stack | Facility Rentals | rentals | Live |
| COO | Project Management Stack | Construction and Capital Projects | capital | Live |
| COO | Energy Management Stack | Energy Management | energy | Coming soon |
| COO | Transportation Stack | Transportation | transportation | Coming soon |
| CFO | Business and Finance Stack | Purchasing, Accounts Payable | procurement, finance | Live |
| CHRO | Human Resource Stack | Human Resources | people | Live |
| CTO | Information Technology Stack | Information Technology | technology | Coming soon |
| Chief of Staff | Board and Governance Stack | Board Services and Governance | governance | Coming soon |
| CCO | Communications Stack | Communications | communications | Coming soon |

## Stack to stack (from `stack_relationships`)
Stacks never call each other. One publishes an event; another subscribes and acts.

| When this stack | publishes | this stack | does this |
|---|---|---|---|
| Work Order | `facilities.part.issued` | Business and Finance | Decrements inventory; posts cost to the work order and asset |
| Facility Rental | `rentals.reservation.approved` / `.cancelled` | Work Order | Opens or cancels setup work and HVAC |
| Facility Rental | `rentals.payment.received`, `rentals.reservation.completed` | Business and Finance | Posts rental revenue; refunds the deposit |
| Business and Finance | `procurement.po.released`, `finance.payment.released` | Project Management | Commits project POs; records project actuals |
| Business and Finance | `procurement.stock.low` | Work Order | Shows low stock on the technician's parts list |
| Business and Finance | `procurement.contract.limit_reached` | Board and Governance | Adds a board item |
| Board and Governance | `governance.item.approved` | Business and Finance | Raises the contract limit and releases the held PO |
| Human Resource | `people.employee.terminated` | Information Technology | Removes access |
| Human Resource | `people.pay_rate.approved`, `people.calendar.saved` | Business and Finance | Payroll pays the approved check amount on the calendar's pay dates (HR sets pay; Finance pays it) |
| Human Resource | `people.employee.hired`, `people.employee.terminated`, `people.position.vacated` | Business and Finance | Adds to payroll; final check; releases the salary encumbrance |
| Human Resource | `people.employee.hired` | Information Technology | Creates accounts |

Inside the Business and Finance Stack, Purchasing and Accounts Payable also talk through events (PO released → encumber budget; goods received → three-way match; invoice matched → payment run; payment released → general ledger).

## Stack catalog (long-range)
| Stack | Departments it usually serves | Main contents |
|---|---|---|
| Finance | Accounting, Accounts Payable, Budget, Treasury, Grants Accounting, Financial Reporting | General ledger and close, AP queue and payment runs, budget, cash, investments, debt, 5-year forecast, benchmarking, FIRST, GASB 101 |
| People | HR, Payroll, Benefits | Positions, pay, payroll runs, TRS, deductions, tax filings, time clock and kiosks, leave, credentials, recruiting |
| Procurement | Purchasing, Warehouse | Requisitions, bids, contracts and contract tracker, vendors and portal, inventory |
| Facilities | Maintenance, Custodial, Energy | Work orders, preventive maintenance, assets, building automation, utilities |
| Capital Projects | Bond and capital accounting, construction | Bond program, projects, pay applications, retainage, arbitrage, Bond Advisory Committee |
| Transportation | Transportation, Fleet | Routes, GPS (Zonar), fleet maintenance, drivers, inspections |
| Child Nutrition | Child Nutrition | Menus, meal counts, inventory, eligibility, claims |
| Technology | IT, E-Rate | Help desk, devices, network, cybersecurity, E-Rate |
| Facility Rentals | Facility Rentals (community use) | Renter accounts, venues and rates, requests and series, approvals, insurance, payments and deposits; setup work and HVAC through Facilities |
| Governance | Board Services and Policy, Internal Audit | Agenda builder, meeting lifecycle and votes, minutes, board calendar, policy library, public information requests, grievances, committees, records retention, website. **Trustee Portal**: forum, questions, packets, training, conflicts. |
| Student | Campuses, Student Services | Enrollment, attendance, grades, programs, discipline, TSDS/PEIMS |
| Learning | Professional Learning | Courses, assigned training, completions |
| Safety | Safety and Security | Visitors, drills, incidents, threat assessment |

## Chief workspace (built from Core, not its own stack)
For each department a chief owns, the workspace shows:
- key-number dashboards with click-through;
- tasks to assign and delegate;
- a calendar;
- board prep: owned agenda items, memos due, questions owed.

## Event catalog (starter)
| Event | From | Who listens and what they do |
|---|---|---|
| `facilities.part.issued` | Facilities (work order) | Procurement decrements inventory; Finance posts cost to the work order and asset |
| `procurement.stock.low` | Procurement | Procurement drafts a reorder from usage |
| `procurement.po.drafted` | Procurement | Procurement checks the contract (vendor, price, remaining limit, end date) |
| `procurement.contract.limit_reached` | Procurement | Procurement drafts an amendment from a 12-month forecast; Governance adds a board item; Procurement suggests an alternate contract vendor or an emergency path |
| `governance.item.approved` | Governance (vote) | The owning stack runs follow-through, e.g. raising the contract limit and releasing the held PO |
| `procurement.po.released` | Procurement | Finance encumbers budget; the vendor is notified |
| `procurement.goods.received` | Procurement | Inventory restocks; Finance enables the three-way match |
| `finance.invoice.matched` | Finance | Finance queues payment for the next run |
| `finance.invoice.approved` | Finance (0091, BF-02) | The general ledger posts the expenditure and the fund's accounts payable, from the posting rules |
| `people.employee.terminated` | People | Time clock disables the badge; TRS ED90; benefits COBRA; Technology removes access |
| `core.task.assigned` | Core (tasks) | The assignee's queue and alerts update (any stack creates tasks through Core) |
| `core.task.completed` | Core (tasks) | The requesting stack closes its item, e.g. a public information response goes out |
| `core.record.created` / `core.record.updated` | Core (records) | Stacks that hold work on that record refresh it |
| `core.document.filed` | Core (documents) | Stacks link the document to their records |
| `core.legal_config.proposed` | Core (legal configuration) | The required approvers' queues update; the change shows as pending in Legal & Compliance |
| `governance.hold.placed` | Core (legal holds; Board and Governance screens) | Custodians get notices; every guarded table refuses to delete covered records |
| `governance.hold.released` | Core (legal holds) | Released records return to retention review; nothing is destroyed |
| `governance.disposition.approved` | Core (disposition; Board and Governance screens) | The request can be carried out; gates run again at execution |
| `governance.disposition.executed` | Core (disposition) | Stacks drop references to destroyed records; backups age out on schedule |
| `student.guardian.verified` | Student Records (campus office) | The parent portal opens for that parent; messaging adds them to the student's family |
| `student.court_order.uploaded` | Student Records (campus office) | Reviewers' queues update; affected permissions show LEGAL REVIEW REQUIRED, nothing else changes |
| `student.court_order.reviewed` | Student Records (legal counsel or privacy officer) | Portal, messaging, transportation and exports re-read permissions and address redaction |
| `learning.assignment.published` | Teaching and Learning (teacher) | Students' to-do lists update; families can be notified |
| `learning.work.submitted` | Teaching and Learning (student) | The teacher's to-grade count updates |
| `learning.grade.entered` | Teaching and Learning (teacher) | Released grades reach the family portal |
| `learning.grades.released` | Teaching and Learning (teacher) | Held grades reach students and families |
| `learning.grading.overdue` | Teaching and Learning (daily sweep) | The teacher is reminded by email; the principal's campus view shows it |
| `learning.enrollment.added` | Teaching and Learning (campus scheduler) | The student sees the class; its teachers see the student |
| `learning.notice.sent` | Teaching and Learning (teacher or campus office) | Parents are emailed a link to sign (TEC §28.022); the tracker counts it |
| `learning.notice.acknowledged` | Teaching and Learning (parent or campus office) | The teacher sees the signature and any conference request |
| `learning.eligibility.decided` | Teaching and Learning (campus leader) | Coaches and sponsors can be told who may participate (TEC §33.081) |
| `learning.material.submitted` | Teaching and Learning (author) | The campus leader or Curriculum and Instruction sees it waiting |
| `learning.material.approved` | Teaching and Learning (approver) | Shared with the campus or district, sealed with a hash; families can review it (TEC §26.006) |
| `learning.material.returned` | Teaching and Learning (approver) | The author sees what to change |
| `learning.agreement.offered` / `.accepted` / `.declined` | Teaching and Learning (C&I or campus leader; teacher) | A teacher can be asked for foundation-course materials only under a signed agreement (TEC §21.4045) |
| `learning.development.requested` | Teaching and Learning (C&I or campus leader) | The teacher sees the request in their library |
| `learning.material.review_requested` / `.review_decided` / `.review_completed` | Teaching and Learning (parent; C&I recording the board) | Board Services can place it on an agenda (TEC §26.0061) |
| `learning.materials.certified` | Teaching and Learning (C&I) | The annual TEKS certification is on record (TEC §31.1011) |
| `core.connection.changed` | Core (System Architect) | A connection was turned on or off; screens show what is open |
| `learning.roster.imported` | Teaching and Learning (OneRoster import) | Classes and rosters loaded from the SIS, with problems listed |
| `core.lti.deletion_requested` | Core (Architect or C&I) | The tool's maker has 60 days unless the contract says otherwise (TEC §32.156) |
| `student.family.welcomed` | Student Records (campus office) | Welcome emails go out to verified families who haven't registered |
| `student.family.registered` | Student Records (family portal) | The parent's portal account is linked; messaging can reach them there |
| `student.family.restricted_invite` | Student Records (parent portal) | The campus office is alerted that a restricted address was invited |
| `student.rights.transferred` | Student Records (18th-birthday review) | Reviewers' queues update; parent portal access to records pauses until the review is resolved |
| `core.legal_baseline.changed` | Core (Superintendent, with a board reference) | Every stack re-reads rules, settings and retention series from the district's new baseline |
| `core.legal_config.approved` | Core (legal configuration) | Stacks that use the setting re-read it from its effective date (`legal_value`) |
| `finance.board_threshold.changed` | Finance (CFO, with a board action) | Approval limits above the new threshold are lowered; open approvals are re-checked |
| `procurement.requisition.submitted` | Procurement | Record of the request and its check result (contract, threshold, budget) |
| `finance.invoice.received` | Finance | Traces the invoice to its PO |
| `finance.payment.released` | Finance | The general ledger clears the fund's accounts payable and takes the money out of that fund's cash (0091, BF-02) |
| `finance.deposit.recorded` | Finance (0104, BF-21) | The general ledger debits that fund's cash and credits the account each receipt in the deposit was coded to, from the posting rules. One entry per deposit, because the bank shows one credit |
| `facilities.work_order.opened` / `facilities.work_order.completed` | Facilities | Dashboards; the requester is told |
| `facilities.work_order.escalated` | Facilities (sweep) | The assignee and their manager are alerted |
| `facilities.inspection.failed` / `facilities.inspection.passed` | Facilities | A failure opens follow-up work; Safety sees life-safety results |
| `rentals.reservation.approved` / `rentals.reservation.cancelled` | Facility Rentals | Facilities opens or closes setup work and the HVAC run |
| `rentals.payment.received` / `rentals.reservation.completed` | Facility Rentals | Finance posts revenue or the deposit refund |
| `capital.commitment.made` / `capital.budget.transferred` | Capital Projects | Program summary and BAC reporting refresh |
