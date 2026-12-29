# Facilities
Departments: Maintenance, Custodial, Energy. Ported from the prototype's service desk and from MWOS (FacilityOS): deadlines and escalation, preventive maintenance, inspections, campus health, and voice intake.

## Work orders
Kinds: Corrective, Preventive, Inspection follow-up. Status: Open → Dispatched (when assigned) → In progress → On hold → Completed.
- **Who:** the assignee moves their own work order. Facilities managers and up (and the chief over Facilities) assign, change priority and change any.
- **Response deadlines** (`settings.wo_response_hours`): Emergency 8 hours, High 24, Medium 72, Low 168. A priority change resets the deadline from that moment. `work_order_sla` shows On track, At risk (last quarter of the window), Breached, Met or Missed. Preventive work isn't counted.
- **Escalation:** the sweep raises open corrective work past its deadline one level (Low → Medium → High → Emergency). Work on hold is left alone.
- **Offline devices:** pass a `client_ref` made on the device. Retrying the same submission returns the same work order instead of a duplicate.
- **Categories:** `settings.wo_categories`.
- **An emergency** is "Emergency" here and "Critical" in IT. The server takes either word (0360), and the managers are told at once.

## The person who asked, hours, vendors and places (0360)
`docs/work-orders/2026-12-23-work-orders-district.md` has the whole of it.
- **Updates:** `work_order_updates` holds each step and message. The person who asked is told when it is assigned, scheduled, waiting or done
  (`plan_work_order`, `reply_work_order`), and can reopen it for `wo_reopen_days` (`reopen_work_order`). `my_requests` is their list, in the Employee Stack.
- **Labor:** `log_work_order_labor` records who, when and how long, at the rate of the person's trade (`wo_trade_rates`) or the district's (`wo_labor_rate`).
  It is a cost. It pays nobody and never reaches the time clock or payroll.
- **Vendors:** `send_work_to_vendor` needs a purchase order or a contract, and writes a job sheet. Finance's approved invoice arrives by event.
- **Places:** `stock_places`, `move_parts`, `record_stock_count`, `decide_stock_count`. Nobody approves their own count.
- **The list:** `work_orders_list` answers a page at a time; `work_order_views` holds a person's saved filters.
- `work_order_costs` is labor, parts, vendors and the total.

## Calendar (0823)
`facilities_calendar_screen` answers a week or a month: jobs with a time, open jobs on the day they are due, upkeep that is coming and inspections. The website draws a grid by technician (`app/wo-calendar.js`), the phone a list for each day. A technician opens on their own week. What is past due with no time set waits below.

## Give out work (0828)
`facilities_give_out_screen`, for Maintenance managers, on the website and the phone. Several open jobs go to one person, or change how urgent they are, in one step (`update_many_work_orders` calls `update_work_order` for each). A job has one lead (`assigned_to`) and any number of others (`work_order_crew`); `_wo_on_it(w, person)` is the one check for "is it theirs". Two requests for one problem are joined (`join_work_orders`): the other closes as `joined_into` the one that stays, its sender is told then and again when it is done, and it is not counted as a finished job. One with hours, parts, a vendor or an inspection behind it has to be the one that stays.

## Asbestos and pests (0361)
`building_registers` answers the screen: places, plans, checks, people, treatments and notices. A due date is counted only from a rule in
`building_rules` that was read on its official page. The rest say UNVERIFIED — LEGAL REVIEW REQUIRED. No screen says a building complies.

## Parts
`issue_part` records the part at stock cost and publishes `facilities.part.issued`. Procurement takes it out of stock in the same transaction. Short stock is refused. It comes from any place that holds it (0360).

## Assets and preventive maintenance
Assets are Core records with `asset_details`: location, cost, acquired, useful life, make, model, serial, PM interval, last and next PM, replacement cost. An asset has as many `asset_schedules` as it needs (0820): a monthly filter, a yearly coil, or work due once. The one that came with the asset is `main`; the asset's own PM columns say the earliest date and are kept in step by triggers, so the Assets sheet and `save_asset` still work.
The sweep opens a Low-priority preventive work order `pm_lead_days` (7) before each schedule is due, one per schedule at a time. Completing it moves that schedule on.

**One asset (0822).** `facilities_asset_screen` is an asset's page on the website and the phone: cost to date and by year, warranty, upkeep, inspections and every job. `change_asset` changes only what is given (a Maintenance Specialist or above), `retire_asset` ends its upkeep and inspections and takes it out of every count, and `return_asset` brings it back. Finance's own record of a tagged asset is not touched.

**Steps (0820).** A schedule names a procedure or carries its own steps. Opening the job copies them to `work_order_checklists`, so a procedure changed later never changes a job already open. `set_work_order_step` marks one Done or Does not apply (the phone sends it later when there was no signal), and `put_work_order_steps` puts a procedure on any open job. A job with a step unanswered can't be closed while `wo_steps_required` is on.

**Procedures (0277, 0820).** `work_procedures` holds how a job is done, safety reminders first. Managers write them on the Procedures screen of this stack, and Technology's on theirs; the Procedures and Upkeep schedules sheets load many.

## Inspections
`inspection_templates` (from MWOS, with the rule behind each): fire extinguisher (30 days, NFPA 10), AED (30, TEC 38.017), exit and emergency lighting (30, NFPA 101), playground (7), HVAC filter (90), roof and gutters (180).
Those come with a new district. Managers write their own and change any on the Checklists screen (`save_inspection_checklist`, 0821), or load a sheet. A line that is reworded is a new line; the old one is kept in `past_items`, so old results still read true. The same screen adds and retires `inspection_points` (each extinguisher, AED, playground).
Staff record results. Every item starts unanswered on the website and the phone, and an inspection can't be recorded until each has an answer (`wo_inspections_start_blank`, on; off starts each at Pass). Any failure opens follow-up work (High for life safety) that traces back to the inspection. `inspections_due` shows Never inspected, Overdue, Due this week or Current.

## Cleanliness inspections
A second kind of inspection, beside the pass or fail checklists (0270, `docs/work-orders/2026-12-16-cleanliness-inspections.md`). A Maintenance manager or above walks a campus and gives each area one of five levels, 1 the cleanest: APPA's custodial appearance levels, which the federal school facilities guide (NCES 2003-347) applies to schools. `cleanliness_inspections` is the walk; `cleanliness_ratings` is a level per area, each kept with the target of that day.
- `record_cleanliness_inspection` records a walk (once per client key). An area at the follow-up level or worse opens one Custodial work order that traces back to the walk.
- `cleanliness_scorecard` is the Cleanliness screen: the district, each campus worst first with the months before, each area, and who is due. `cleanliness_walks` is the inspections behind any number.
- Levels, their meanings, areas with targets, the follow-up level (4) and the days between walks (30) are settings in the Facilities category.
- Rules `facilities.cleanliness.view` and `.inspect` (Manager and above; the chief; the superintendent reads). Both tables are closed to the browser; only the functions answer.
- Campuses due a walk are to-dos (`my_work`), two measures are offered for Home, and the answer `facilities.cleanliness` speaks the levels to those who may read them. Campus health does not count cleanliness.

## Campus health and FCI
`campus_health` per location:
- **Health** (MWOS weights): baseline condition (default 75) − 10 per open emergency − 4 per high − 1.5 per medium − 6 per failing inspection point − 3 per overdue PM − 5 per response breach, from 0 to 100. Every factor is its own column for click-through.
- **FCI** (facility condition index): (repair estimates on open corrective work + replacement cost of assets past their useful life) ÷ replacement value of all assets at the location. Under 5% good, 5 to 10% fair, over 10% poor. It is blank until assets have replacement costs. MWOS labeled its health score "FCI"; here the two are kept separate.
The sweep saves a daily snapshot to `campus_health_history` for trend lines.

## Voice and AI intake
1. The app sends what the person said to the `wo-intake` Edge Function (server). The model runs there, with keys in Supabase secrets; on a district server it is a local model.
2. The function saves a **draft** (`save_wo_draft`). The database keeps only known locations, categories and priorities, and reports what's missing. Drafts are private to their author and rate-limited.
3. The person reviews, edits and confirms (`confirm_wo_draft`). Only then is a work order created. What they changed is recorded to measure accuracy.

## The sweep
`facilities_sweep()` escalates, opens preventive work and saves health snapshots. It runs hourly under pg_cron and can't be called from the app.

## Events
| Publishes | When |
|---|---|
| `facilities.work_order.opened` | A work order is created (traces to the inspection or schedule that caused it) |
| `facilities.work_order.escalated` | The sweep raised its priority |
| `facilities.work_order.completed` | The work is done |
| `facilities.work_order.reopened` | A finished work order was reopened (0360) |
| `facilities.part.issued` | A part is used on a work order |
| `facilities.part.moved` / `facilities.stock.counted` | Parts moved between places; a count was approved (0360). Procurement changes the stock |
| `facilities.inspection.passed` / `facilities.inspection.failed` | An inspection is recorded |
| `facilities.cleanliness.inspected` | A cleanliness inspection is recorded (the campus, its average level, how many areas met target) |

| Listens for | Purpose |
|---|---|
| `finance.invoice.approved` | Put a vendor's invoice on the work order it was for (0360) |
| `procurement.stock.low` | Mark the part low on the Parts screen |
| `capital.equipment.handed_over` | Take on the equipment a finished project hands over, with its warranty dates and preventive work (0471) |

## Photos on a work order (0235)
The phone and the website show the same photos (`work_order_photos`), and whoever opened the work order, its technician or a Facilities
manager adds one on either (`app/wo-job.js`, `app/photo-up.js`). The person who asked sees them on My requests.

## Not built
Preventive work by meter or hours, and an Android app. A dispatch map of technicians is in Technology only. Campus locations (with nicknames, zone and map coordinates) are loaded as Core location records per district.

## Client and tests
`stacks/facilities/index.js`. Tests: `stacks/facilities/tests/facilities.test.sql`, `operations.test.sql`, `cleanliness.test.sql`, `cleanliness_demo.test.sql` (on the demo district); the Cleanliness screen: `app/tests/facilities-cleanliness.test.mjs`; intake: `supabase/functions/wo-intake/*.test.mjs`; 0360 and 0361: `core/tests/work_orders_district_demo.test.sql`, `core/tests/asbestos_and_pests_demo.test.sql` and `app/tests/work-orders-district.test.mjs`. Upkeep and steps: `upkeep_steps.test.sql`. Checklists: `inspection_checklists.test.sql`. One asset: `one_asset.test.sql`. Calendar: `work_calendar.test.sql`.
