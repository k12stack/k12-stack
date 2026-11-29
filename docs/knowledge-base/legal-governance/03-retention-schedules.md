# 03. Retention schedules and record-series configuration

## A. Adopted schedules
Settings: `records.schedule_sd.adopted`, `records.schedule_gr.adopted`, `records.schedule_tx.adopted` (each Yes / No / Needs verification), `records.schedules.other`, `records.schedule_editions` (edition, adoption date, board approval reference, local amendments, effective date, last compliance verification), `records.rmo`.

- **Default is "Needs verification."** K12 Stack never assumes a district adopted a schedule or a particular edition.
- While a schedule isn't "Yes," no series from it can be destroyed (rule `R-TX-REC-004`). Classification and retention display still work.
- Choosing "Yes" requires the adoption date and board reference.

## B. Record-series configuration
Each series in the catalog carries: schedule code, series number, title, description, departments, modules, retention period (verbatim), retention unit, trigger, additional conditions (remarks), confidentiality class, disposition method, legal authority, local extension and legal review status.

**Retention unit.** The engine parses only simple periods ("5 years.", "FE + 5 years.", "Date of withdrawal + 5 years."). Units are days, months, years, or a designation: PERMANENT, AV, US, LA. Anything else (for example SD3325-02, "1 year after entry of grades in the academic achievement or cumulative record") is `needs_human_rule`: a person defines the trigger and period, and the engine computes nothing until they do.

**Local extensions** (`records.local_extensions`) may only lengthen (LGC §203.042(b)). Extensions on destroy-by series are rejected (CF-002).

## No single retention period per department
A department is not a retention rule. The engine classifies **records**, and one record or collection can carry several series:

| Collection | Series it may contain |
|---|---|
| Construction project | GR1075-16a construction records (LA + 10 years), GR1000-25 contracts, GR1075-01a bids, GR1025-26d bond-funded payables |
| Transportation incident | SD3500-09b bus video (incident), SD3300-01 accident report, GR1000-46 insurance claim, discipline records |
| Student record | SD3200-01a/b academic, SD3300-04 health, SD3350-01 discipline, SD3225-02 disclosures |
| Maintenance work order | GR1075-19 work order, GR1075-15 property damage report |
| Financial transaction | GR1025-26a payables, GR1075-03a purchase order, GR1075-01a bid |

A collection is eligible for destruction only when **every** series on it has expired, and each part that can be separated may be disposed of on its own schedule. Inseparable records take the longest period (Schedule SD introduction).

Setting: `records.series_classification_map` maps each module's record kinds to default series. People can add or change series on individual records.

## Edition changes
When TSLAC issues a new edition:
1. The central baseline adds it as a new version; the old one stays.
2. Each district keeps using the edition it adopted until it records adoption of the new one (`records.schedule_editions`).
3. Changing editions runs an impact preview listing every series whose period changed, every record and scheduled disposition affected, and the approvals required.
4. `records.retroactive_change_policy` (default **prospective only**) controls existing records. Shortening an existing record's period is never automatic (SG-09).
