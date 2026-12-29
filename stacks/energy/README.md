# Energy Management

The Energy Management Stack (`energy`, module `energy`, department Energy Management). Work order
`docs/work-orders/2026-12-05-energy.md`; design `docs/design/energy.md`; decisions `docs/decisions/0005-energy.md`.
Phase 1 (0163) is the foundation and the command center.

## Rules
- **Monitor and recommend only.** Nothing in this stack writes to building equipment. There is no control path to
  switch off, because none is built.
- **Missing data stays missing.** No function fills a gap. A chart draws the gap and says how long it is.
- **An estimate is called an estimate.** A dollar figure on an exception is extra use times that account's own billed
  rate. With no bills on the account there is no figure. It is never shown as a saving.
- **Sample data says so.** A meter fed by a simulator has `source = 'simulated'`; its exceptions carry `sample`, and
  every screen that shows it carries a "Sample data" label. Simulated meters, bills,
  temperatures and connections are refused outside the demo, and a rule on the tables hides any that got in (0373).
- **Detectors are rules and statistics on the meter's own history**, with thresholds the district sets. No language
  model decides a number is abnormal.
- The browser reads server functions, never an energy table.
- No emissions factor, tariff rule, rebate or statute is written from memory. Later phases take them from the district
  or a cited source, or say "Pause and confirm".

## Data (0163)
`utility_providers`, `energy_sites` (a building's energy facts, on a location record), `utility_accounts`, `meters`
(a submeter has a `parent`), `meter_sites` (a meter can serve several buildings, each with a share), `utility_bills`,
`meter_readings` (interval data with a quality flag), `energy_exceptions`.

Hierarchy: district › campus (location record) › building (`energy_sites`) › utility account › meter › submeter.

**Use is counted once (0783).** A submeter's readings are not added on top of the meter above it, for the district or for a building that
meter covers. Energy per square foot converts each meter's own unit (`_energy_kbtu`, ENERGY STAR Portfolio Manager's August 2015 figures:
kWh 3.412, therm 100, Ccf 102.6, Mcf of a thousand cubic feet 1,026). A unit it doesn't know, or no readings in 30 days, gives no figure and says why.
Equipment joins in phase 3.

## Functions
Setup (Manager and above): `save_utility_provider`, `save_energy_site`, `save_utility_account`, `save_meter`,
`add_meter_site`. Data (Clerk and above): `enter_utility_bill`, `load_meter_readings`, and the Meter readings sheet.
`energy_data_sources` says what is real, what is simulated and what to load next (0373). Exceptions (Specialist and
above): `run_energy_detectors`, `work_energy_exception`. Reads: `energy_command_center`, `energy_accounts_overview`,
`meter_profile`. `energy_detect_all` runs hourly for every district with the stack on (not visitors' sandboxes).

## The detectors
| Kind | Rule | Setting |
|---|---|---|
| `overnight` | Midnight to 4 a.m. over the last 7 nights against the median of the 4 weeks before | `energy_overnight_rise_pct` |
| `weekend` | Whole weekend days against weekdays, last 3 weeks | `energy_weekend_ratio_pct` |
| `missing_data` | An interval meter with no reading for longer than the limit | `energy_missing_hours` |
| `bill_jump` | A bill's cost per day against the account's average over the year before (3 bills or more) | `energy_bill_jump_pct` |

Priority, 0 to 100: half money (an estimated $2,000 a month scores full), three tenths severity, two tenths age (full
at 14 days), the whole scaled by confidence. Problems estimated under `energy_min_exception_dollars` are not raised.
An item a person closed is not raised again for 7 days.

## Bills to requisitions (0164)
- **Watch.** Each active account with a bill on file is expected to bill again within its cycle plus
  `energy_bill_grace_days`. Past that, `missing_bill` is raised; it closes itself when the bill is entered.
- **Intake.** `receive_bill_document` puts a filed document in the queue (the same file twice is refused).
  `propose_bill_fields` stores proposed values, from a person or the agent. `confirm_bill_intake` is a person entering
  the bill; `reject_bill_intake` says why a document is not a bill. A proposal is never a bill.
- **Audit**, on entry and on every sweep, against the account's own history, the bill's own lines and the district's
  meter data: `bill_duplicate`, `bill_overlap`, `bill_gap`, `bill_estimated`, `bill_math`, `bill_late_fee`,
  `bill_rate`, `bill_demand`, `bill_meter`, plus `bill_jump` from phase 1. No tariff is on file, so a demand finding
  carries no dollar figure. A late fee is the fee as billed and is raised whatever its size.
- **Review.** A flagged bill is cleared by `review_utility_bill`, by someone other than the person who entered it.
- **Payment request.** `request_bill_payment` files a requisition through Business and Finance's `submit_requisition`,
  as the person asking, for a bill that is not flagged, whose provider has a vendor and whose account has an account
  code. Budget, contract, approval and payment are Business and Finance's from there. Nothing is paid here.
- Totals count each bill once, at its largest finding, so two findings on one bill are not added together.

Tables `utility_bill_lines`, `utility_bill_intake`. Settings `energy_bill_grace_days`, `energy_rate_change_pct`,
`energy_demand_jump_pct`, `energy_meter_bill_gap_pct`. Read: `energy_bills_overview`.

## Site gateway, equipment and fault rules (0165)
- **Gateway** (`gateway/`): a program the district runs on its own network. It reads BACnet/IP, Modbus TCP and MQTT and
  calls the `energy-gateway` edge function, outbound only. It enrolls with a one-time code (`create_gateway_enrollment`),
  then signs each call; `revoke_energy_gateway` shuts it out. Device passwords never leave it.
- **Read only by construction.** The gateway has no code that writes. The edge function has no route that returns a
  value to write. No energy table has a column to hold one. `writable_at_source` is information for a person.
- **Connections** (`save_energy_connection`): a real one needs a gateway; an address that carries a password is refused.
  Protocol `simulator` needs no gateway and is sample data everywhere.
- **Points** arrive unmapped. `map_energy_point` says which equipment a point belongs to and what it measures
  (`energy_point_roles`); no rule uses a point until a person has named it. `save_equipment` links equipment to the
  asset record Work Order keeps. Catalogues `energy_equipment_types` and `energy_point_roles` are global, named after
  Project Haystack's tags; a starter list, not the full ontology.
- **Fault rules** on mapped points: `equip_no_data`, `equip_after_hours` (between the two night-hour settings, costed
  only when the unit has a power point and the district has electricity bills), `simultaneous_heat_cool`,
  `zone_off_setpoint` (`energy_zone_drift_deg`), `sensor_stuck`. Equipment without the roles a rule needs is skipped.
- Reads: `energy_equipment_overview`, `point_history`. Import kind `energy_equipment`.
- Field status: Modbus, MQTT and the simulator are tested against local test servers. BACnet/IP is not yet proven on a
  real controller (see `gateway/README.md`). Serial protocols, OPC UA and vendor cloud APIs are not built.

## Budgets, drift and forecasts (0166)
- **Budget** by building, utility and month (`save_energy_budget`, import kind `energy_budgets`). Each bill is spread
  evenly over the days it covers; a month is compared only when it is fully billed, and only for utilities that have a
  budget. `over_budget` is raised per building for the fiscal year so far (`energy_fiscal_start_month`,
  `energy_over_budget_pct`). Its dollar figure comes from bills, not an estimate.
- **Drift**: each of the last three electricity or gas bills above the same bill a year earlier
  (`energy_drift_pct`). With daily temperatures for both periods (`weather_days`, a building's `weather_station`) the
  comparison is per degree day (`energy_degree_day_base`, 65 °F by convention) and says so; without them it says it is
  not adjusted for weather, at lower confidence.
- **Forecast** per account: last year's same month times how the last three bills compare with a year earlier, with the
  lowest and highest of those three as the range and the method in words. Fewer than 15 months of bills: no forecast.
- No weather is fetched. Temperatures are loaded by the district (`load_weather_day`, import kind `weather_days`).
- Read: `energy_budget_overview`.

## Events
Publishes `energy.exception.raised`, `energy.bill.received`, `energy.bill.payment_requested`. Listens for nothing yet. The school calendar belongs to
Student Records, so holidays reach this stack by event in the schedules phase; phase 1 knows weekends only.

## Settings
Category `Energy`: the five thresholds above. All are district choices; no law sets them.

## Import kinds
`utility_providers`, `energy_sites`, `utility_accounts`, `utility_meters`, `utility_bills`.

## Tests
`stacks/energy/tests/`.
