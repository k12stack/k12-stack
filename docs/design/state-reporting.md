# State reporting service (Wave 1, Phase C)

Work order `docs/work-orders/2026-12-03-money-and-people-loop.md`. Decision 0003: G3 (Core may call functions a stack
registers) and G5 (each department signs its own part).

## What exists

- **Provider registry** (0144, `core/README.md`). A stack registers a `report_feed` function; Core calls it with
  `call_provider` and never reads the stack's tables.
- **Collections** (0145, global): `report_collections`, `report_collection_feeds` (each part: its feed and the
  department that signs it), `report_record_types`, `report_code_tables`, `report_rules`. Loaded only from the
  agency's own published standards, by migration. **None is loaded**: R-01 (TEA's Texas Education Data Standards) is
  not supplied. Core › Reporting says "Layout not loaded. Pause and confirm."
- **Runs** (per district): `build_report_run` → Checked; `sign_report_part` per part (Manager or above in that
  department, or the chief over it; never the builder) → Signed; `seal_report_run` (Manager or above, never the
  builder; refused while any state check fails) stores the file once in `report_files` with its SHA-256 and files it
  as a document → Sealed; `mark_report_submitted` records the agency's receipt → Submitted. A sealed run, its rows,
  signatures and file cannot be changed: a change means a new run.
- **Checks** are data: `required`, `code` (on one of the collection's code tables), `pattern`, `max_length`. A state
  rule fails the run; a district's own check (`save_local_report_rule`) is labelled "District check" and only warns.
- **Would fail today.** `report_check_today()` rebuilds the rows as a run would and keeps `report_findings` current
  (run is null): new findings open, fixed ones close on their own, and `core.report.finding_opened` is raised. The
  nightly job `report_check_all()` runs at 3:40 am Central and does nothing until a collection is loaded.
- Events: `core.report.sealed`, `core.report.submitted`, `core.report.finding_opened`.

## Not built, and why

- **SR-04 first real collections** (finance budget and actual, i.e. BF-29 and BF-30; staff; payroll): need R-01.
- **SR-05 calendar** from R-01's submission timeline: the no-file path is a district-entered date per collection,
  which needs a collection to exist first.
- Retention of a sealed submission: UNVERIFIED — LEGAL REVIEW REQUIRED. Runs and files carry the legal hold guard.
