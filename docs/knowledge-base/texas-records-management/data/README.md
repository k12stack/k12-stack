# Structured retention data

Machine-readable retention series for Texas public school districts.

| File | What it is |
|---|---|
| `source/sd_third_edition.tsv` | Local Schedule SD, Third Edition: 192 rows transcribed from the [TSLAC web edition](https://www.tsl.texas.gov/slrm/localretention/schedule_sd) on 2026-11-29 |
| `source/gr_revised_fifth_edition.tsv` | Local Schedule GR, Revised Fifth Edition: 269 rows transcribed from the [TSLAC web edition](https://www.tsl.texas.gov/slrm/localretention/schedule_gr) on 2026-11-29 |
| `retention-series.json`, `retention-series.csv` | Built from the source files. **Do not edit by hand.** |
| `build_data.py` | Builds the JSON and CSV. `--check` fails if they are out of date. |
| `build_department_index.py` | Builds `../03-records-by-department.md`. `--check` likewise. |

```
python3 docs/knowledge-base/texas-records-management/data/build_data.py
python3 docs/knowledge-base/texas-records-management/data/build_department_index.py
```

## How the source files were captured
The rows were read from the HTML tables on TSLAC's schedule pages. Record numbers, titles and retention periods were copied in full. Long descriptions and remarks were abridged during capture; abridged text ends with "…" and is flagged (`description_abridged`, `remarks_abridged`). Rows whose retention text was abridged, or whose single cell covers several numbered sub-items, are **REQUIRES REVIEW**.

The web edition is TSLAC's rendering of the schedule. The binding text is the PDF figure adopted by rule (13 TAC §7.131 for SD, §7.126 for GR). Every row carries `binding_text_check: PENDING` until someone compares it with that figure.

**Compared with the Word editions, 2026-12-02.** The owner supplied TSLAC's Word editions of both schedules (SOURCES S14, S15). `compare_word_edition.py` compares every captured cell with them and, with `--fill`, completes a cell that was abridged on capture and changes nothing else. After that pass no cell is abridged, no retention period differs, and the few places where TSLAC's two editions disagree are carried on the row (`verification_note`) and listed in CHANGELOG 1.2.0. The Word files are not kept here; SOURCES.md has their names and SHA-256.

**What the database holds.** `published/` keeps a copy of `retention-series.json` each time it is published to the product. Migration 0068 is built from the first copy and is never edited; `scripts/build_retention_update.py` writes each later change as its own migration (0115 so far) and fails CI if `retention-series.json` changes without being published.

## Fields
| Field | Meaning |
|---|---|
| `jurisdiction` | Always "Texas" |
| `schedule_code` | SD or GR (TX to come) |
| `schedule_version` | Edition, as TSLAC states it |
| `schedule_rule` | The administrative rule that adopts the schedule |
| `record_series_number` | As published (asterisk removed; see next field) |
| `edition_change_marker` | True if TSLAC marked the row with * (new, changed period, or substantive change in this edition) |
| `part` | Part or section of the schedule |
| `record_series_title` | As published |
| `record_description` | As published |
| `retention_period` | **Verbatim.** Keeps PERMANENT, AV, US, FE, CE, LA exactly |
| `retention_trigger` | A K12 Stack **search label** derived from the text (for example "fiscal year end", "compound"). Not a legal reading. |
| `applicable_remarks` | As published |
| `record_type` | `series`, `group_heading` (retention set on sub-series) or `withdrawn` |
| `legal_authority` | The adopting rule, plus any "By law"/"By regulation" citation in the remarks (TSLAC's citation, not independently verified) |
| `source_url`, `source_revision_date`, `last_verified_date` | Provenance |
| `verification_status` | VERIFIED, REQUIRES REVIEW, UNVERIFIED, SUPERSEDED (see ../GOVERNANCE.md) |
| `verification_note` | Why the row has its status |
| `binding_text_check` | Whether the row has been compared with the adopted rule figure |
| `district_local_extension` | Always null here. Districts record longer periods in their own settings, never in this catalog. |
| `applicable_departments` | K12 Stack's suggested owning departments (routing only) |

## Rules for anyone using this data
- **Never compute an expiration date** from a row that is not VERIFIED, from a `compound` trigger, from AV without a district-set length, or from PERMANENT.
- Retention periods are minimums, except series that require destruction (SD3575-11, SD3350-03).
- A row's status here says nothing about whether a district adopted the schedule.
