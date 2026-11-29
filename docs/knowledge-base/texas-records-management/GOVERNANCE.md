# Governance and version control

How this knowledge base is kept accurate. These procedures apply to people and AI agents alike.

## Legal review status convention
| Status | Use it when | Allowed in product rules? |
|---|---|---|
| **VERIFIED** | The requirement was read at a Tier 1 or Tier 2 source on the date given, and the knowledge base states only what the source says. | Yes |
| **REQUIRES REVIEW** | The source is identified, but the text was only partly read, applicability to school districts is a judgment call, or a cell covers several sub-items. | Only after the RMO or counsel confirms and the row is updated |
| **UNVERIFIED — LEGAL REVIEW REQUIRED** | There isn't enough evidence to state the requirement. | No |
| **SUPERSEDED** | A newer authoritative source replaced it. Keep the old entry with a pointer to the new one. | No |

Rules:
- Never present Tier 3 or Tier 4 guidance as law. Label it "recommended practice."
- Never invent a retention period, series number, statute or citation. If you can't find it, write UNVERIFIED — LEGAL REVIEW REQUIRED.
- Quote sources briefly. Link to the full text.
- Every requirement records: requirement, authority, exact citation or series, source URL, revision date, last-verified date, applicability, exceptions, status. Tables in sections 01–10 carry these in compact form; [SOURCES.md](SOURCES.md) holds URLs and dates.

## Source verification procedure
1. **Find the official source.** Statutes: statutes.capitol.texas.gov. Texas rules: the Texas Register or Texas Administrative Code at sos.texas.gov. Schedules: tsl.texas.gov. Federal: ecfr.gov and uscode.house.gov.
2. **Read the text itself,** not a summary. Record the section numbers read.
3. **Record** the URL, the revision or effective date shown, and today's date in SOURCES.md.
4. **Compare** with what the knowledge base says. Change the status only if the text supports it.
5. **For retention series,** compare number, title, retention period and remarks character for character with the official schedule. For the structured data, edit `data/source/*.tsv`, then run `data/build_data.py` and `data/build_department_index.py`.
6. **Log the change** in CHANGELOG.md.

## Document versioning convention
- The knowledge base has one version number (semantic versioning) shown in README.md and each section's header line.
  - **Major**: a new schedule edition, a statute change, or a status change that affects product rules.
  - **Minor**: new sections, new verified requirements, new series captured.
  - **Patch**: wording, links, formatting.
- Each section header shows its version and last-verified date.
- Git history is the full record. Commit messages start with `kb(records):`.

## Do not silently overwrite
When a requirement or interpretation changes:
1. Mark the old statement **SUPERSEDED**, keep it in place (or move it to a "Superseded" subsection of the same file), and add the date and the reason.
2. Add the new statement with its own source and status.
3. Record both in CHANGELOG.md.
For the structured data, a superseded schedule edition is kept as its own file in `data/source/` and its rows are marked SUPERSEDED by the build script when the new edition is added. Rows are never deleted.

## Schedule update procedure
Check at least **every six months**, and whenever TSLAC announces a change:
1. Open the [TSLAC schedules index](https://www.tsl.texas.gov/slrm/localretention). Compare each schedule's edition and date to [02](02-retention-schedules.md#current-editions).
2. Search the Texas Register for 13 TAC Chapter 7 actions since the last check.
3. If SD, GR or TX has a new edition:
   - add a new source file (for example `data/source/sd_fourth_edition.tsv`), keeping the old one;
   - transcribe every row; note TSLAC's asterisk marker for changed series;
   - mark the old edition's rows SUPERSEDED with an effective date;
   - update sections 02 and 03 and the quick facts in README.md;
   - list every series whose period changed in CHANGELOG.md and open an issue for any K12 Stack rule that uses one.
4. Districts must adopt a new edition before using it for destruction ([02](02-retention-schedules.md#adoption-and-compliance)). K12 Stack keeps each district on the edition it adopted until it records adoption of the new one.

## Who maintains this
- **Content owner:** the K12 Stack program owner (System Architect level, per CLAUDE.md).
- **Legal review:** district counsel and RMO for any district relying on it. K12 Stack does not provide legal advice.
- **AI agents** may draft updates. A person reviews every status change to VERIFIED and every change to the structured data before merge.
