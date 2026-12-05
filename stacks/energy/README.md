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
  every screen that shows it carries a "Sample data" label. Simulated meters and bills are refused outside the demo.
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
Equipment joins in phase 3.

## Functions
Setup (Manager and above): `save_utility_provider`, `save_energy_site`, `save_utility_account`, `save_meter`,
`add_meter_site`. Data (Clerk and above): `enter_utility_bill`, `load_meter_readings`. Exceptions (Specialist and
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

## Events
Publishes `energy.exception.raised`, `energy.bill.received`. Listens for nothing yet. The school calendar belongs to
Student Records, so holidays reach this stack by event in the schedules phase; phase 1 knows weekends only.

## Settings
Category `Energy`: the five thresholds above. All are district choices; no law sets them.

## Import kinds
`utility_providers`, `energy_sites`, `utility_accounts`, `utility_meters`, `utility_bills`.

## Tests
`stacks/energy/tests/`.
