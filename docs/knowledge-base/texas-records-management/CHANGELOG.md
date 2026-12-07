# Changelog

All changes to the Texas records management knowledge base. Newest first. Format: version, date, what changed, sources.

## 1.3.0 — 2026-12-07
Chapter 552's procedures were read in full for the Public Information Stack (work order `docs/work-orders/2026-12-06-public-information.md`, phase 3).

**Read** (SOURCES S6, S6a), at statutes.capitol.texas.gov through a browser, because the site does not serve its text to a plain request: Gov't Code §§552.001–552.008, §552.0031, subchapters D to K of chapter 552, and subchapters A and B of chapter 662. The site said it was current through the 89th Legislature, 2nd Called Session, 2025.

**Added**
- Section 07 has a new part, "Procedures and dates": 47 rows, 43 VERIFIED and 4 UNVERIFIED, generated from the legal baseline `TX-2026.12.0` (migration 0176), where they are rules `R-TX-PIA-004` and `R-TX-PIA-101` to `-146`. Twenty are counted by the product.
- The national and state holidays of §662.003(a)–(b), which §552.0031 makes nonbusiness days.
- The 2025 acts as the section histories show them: H.B. 4219, H.B. 4214, H.B. 4310, S.B. 765.
- A list of legal uncertainties, named.

**Superseded, kept in place**
- The six rows of the old "Deadlines" table. Two were VERIFIED and are restated with their whole sections read. Four were REQUIRES REVIEW or UNVERIFIED because the text had only been partly read or not found (§552.301(a-1), §552.302, §552.301(d), and "other sections not identified"); what they covered is now in VERIFIED rows.

**Not changed**
- Retention series and the structured data. `data/build_data.py` was not run because no series changed.

**Baseline.** The rows were published as a new legal baseline version, `TX-2026.12.0`, which supersedes `TX-2026.11.0` (owner's decision, 2026-12-07; `docs/knowledge-base/legal-governance/CHANGELOG.md` 1.8.0).

**Review.** An AI agent read the statute and drafted these rows. A person reviews every change of status to VERIFIED before merge (GOVERNANCE.md): that review is the pull request for migrations 0175 and 0176. No attorney has reviewed the readings.

## 1.2.1 — 2026-12-02
Owner decisions, recorded. No data changed.
- **The published schedules are the source.** K12 Stack follows Schedules SD and GR as TSLAC publishes them. Comparing them with the rule figures (gap G1) is not pursued. `binding_text_check` on each row is left as it was: it still says the rule figure was not compared.
- **Only relevant schedules are kept.** The ten other local schedules supplied on 2026-12-02 (SOURCES S16) are not added.
- **Whether a district has adopted its schedules is not the ERP's concern.** A district is expected to have them adopted. If the product ever tracks that, it belongs in the Board and Governance stack (one line in `docs/backlog.md`).

## 1.2.0 — 2026-12-02
The owner supplied TSLAC's Word editions of Schedule SD (Third Edition) and Schedule GR (Revised Fifth Edition) (SOURCES S14, S15). Every captured row was compared with them by `data/compare_word_edition.py`.

**What the comparison found**
- **Retention periods: no differences.** All 192 SD and all 269 GR periods are identical in the web and Word editions. Eight GR periods that had been abridged on capture (GR1050-52a, -52b, -54a; GR5800-03, -04, -05, -06, -08) are the same text, now complete.
- Every series captured is in the Word edition, and every series in the Word edition is captured, apart from group headings and the three withdrawn series below.

**Changed**
- **388 abridged cells completed** from the Word editions (75 in SD, 313 in GR): descriptions, remarks, and the eight periods and five titles that ended in "…". One more, the GR1050-07 remarks, was completed by hand (below). Nothing is abridged any more; `description_abridged` and `remarks_abridged` are false on every row.
- **Three withdrawn GR series added**, as the Word edition lists them: GR1075-41c (see GR1075-43), GR5825-07 (see GR5750-07), GR5825-17 (see GR1050-28). They are `withdrawn` rows, so they cannot be chosen to classify a record.
- **Eight rows move from REQUIRES REVIEW to VERIFIED**: the eight whose only flag was abridged retention text. Sixteen remain REQUIRES REVIEW, all because one retention cell covers several sub-items. None of the eight is a simple period, so the product still computes no date from them.
- GR1050-07 remarks: the captured cell was abridged and read "Refer to Retention Note (f) in Part 3 of thi…". The Word edition reads "…on page 1 of this schedule…". The Word edition's full text is kept, and the difference is carried on the row.
- Three capture notes that sat in the remarks column were removed now that the text they apologised for is complete (GR1050-40, GR1050-52b, GR1050-58).
- `last_verified_date` is 2026-12-02 on every row. `binding_text_check` now says the row was compared with the Word edition and that the figure adopted by rule is still pending.

**Differences between TSLAC's two editions, recorded and not resolved** (none touches a retention period; each is carried in the row's `verification_note`)
- GR1000-43: title ends QUESTIONNAIRE (web) / QUESTIONNAIRES (Word).
- GR1075-04: the Word edition's title continues "AND CERTIFICATION".
- GR1000-20b, GR1000-37, GR1000-39, GR1050-33, GR1050-34, GR5750-02, GR5825-06: marked with an asterisk (changed in this edition) on the web and not in the Word file.
- "SD3500- 07d" is broken across a line in the Word edition too; still normalized to SD3500-07d.

**Product**
- The series first reached the database in migration 0068, which has run in production and is not edited. `scripts/build_legal_baseline.py` now builds 0068 from the frozen copy `data/published/retention-series.TX-2026.11.0.json`. The changes above go out in `0115_retention_series_word_editions.sql`, generated by `scripts/build_retention_update.py` from `data/published/retention-series.2026-12-02.json`.

**Still not done**
- G1: the figures adopted at 13 TAC §§7.131 and 7.126 have not been compared. The Word editions are TSLAC's own publication of the schedules, not the rule figures.
- The ten other local schedules supplied the same day (S16) were not read.

## 1.1.0 — 2026-11-29
**Verified** (through the legal-governance engine research): 34 CFR §§99.3, 99.4, 300.624; Tex. Educ. Code §§26.002, 26.004, 26.008(a); Tex. Fam. Code §§153.012, 153.073, 153.074, 153.132. Gaps G6 (partly), G7 and G12 (mostly) updated. Earlier REQUIRES REVIEW and UNVERIFIED statements about these sources in sections 01 and 06 are **superseded** by [legal-governance 01](../legal-governance/01-legal-framework.md); they are left in place for history.

## 1.0.0 — 2026-11-29
First version.

**Added**
- Sections 01–11, README, SOURCES, GOVERNANCE, GAPS-AND-COUNSEL-REVIEW.
- Structured data: 192 rows from Local Schedule SD (Third Edition) and 269 rows from Local Schedule GR (Revised Fifth Edition), transcribed from TSLAC's web editions (S10, S11), with build and check scripts.
- Generated department index (section 03).

**Verified** (read at source on 2026-11-29)
- LGC §§201.003, 202.001–202.003, 202.006, 202.008, 203.021–203.023, 203.025, 203.026, 203.041, 203.042, 205.002, 205.008, 205.010.
- Gov't Code §§441.158, 441.169, 552.002, 552.004, 552.026, 552.114 (opening), 552.221(a), 552.233(a), 552.301(a)–(b), 552.351(a).
- 13 TAC Chapter 7: §7.125 repealed and §§7.126–7.137 adopted, effective December 25, 2025.
- Current editions and dates of all 12 TSLAC local schedules.

**Known discrepancies recorded**
- TSLAC's web pages still cite repealed 13 TAC §7.125. This knowledge base cites §§7.126 (GR) and 7.131 (SD).
- Schedule SD edition date: TSLAC page says May 23, 2018; a 2025 rule figure copy says May 20, 2018.
- Schedule SD3200-10 cites "2 CFR 200.333"; the Uniform Guidance retention section has been renumbered since. Not yet confirmed.
- Series number "SD3500- 07d" appears with a space on the TSLAC page; normalized to SD3500-07d.

**Not verified** — see [GAPS-AND-COUNSEL-REVIEW.md](GAPS-AND-COUNSEL-REVIEW.md).
