# PFIA-SPEC: the owner's PFIA and federal-grant build specification

- **Document:** "PFIA / Texas K-12 Investment Management — Claude Build Specification", version 1.0, research date
  2026-12-03, with Addendum A (federal grant compliance and Texas K-12 data interfaces). Markdown, 912 lines.
- **Supplied by:** the owner, 2026-12-03 ("Here are the rules. Since the policy needed is local we will need to ensure
  it is loaded upon implementation.").
- **The file is not in this repository.** Its size and SHA-256:

| File | Bytes | SHA-256 |
|---|---|---|
| `Texas_PFIA_K12_ERP_Claude_Spec.md` | 72,235 | `a5efe8c327d775714f57060a9aef51ec2052fa61f8fc1737e9f337f693140d29` |

## What kind of source it is

A requirements map and source index, **not** the statute or the regulation. It says so itself: "a requirements map, not
a substitute for reading the complete current statute" and "Statutory rules must be revalidated against current
official sources before production release." So:

- It is used for **what to build** (the policy gate, officers, counterparties, pre-trade checks with severities, the
  periodic report's contents, signatures, delivery, the grant record) and for **which official sources to read**.
- It is **not** used as the text of a law. No section of Government Code chapter 2256 or 2 C.F.R. part 200 is
  encoded as a rule from it. Where the system shows a requirement that comes only from this file, it says "PFIA
  specification supplied 2026-12-03" and UNVERIFIED — LEGAL REVIEW REQUIRED.
- The official chapter 2256 page (statutes.capitol.texas.gov) could not be read from this environment on 2026-12-03.
  Source V-05 (the statute text) and V-12 (the federal regulation) stay not supplied.

## What it decided

| From the specification | Where |
|---|---|
| The district's adopted investment policy is loaded before anything is invested, and a district policy can be narrower than the law ("statutory eligibility is necessary but not sufficient") | BF-24: nothing is recorded without an attested policy; the policy's own allowed types and maturity limit are enforced |
| Investment officers designated by board action; delegated limits | BF-24 |
| Approved counterparties with effective and expiry dates; the counterparty's signed acknowledgment of the policy | BF-24 (the acknowledgment is a BLOCK for brokers, pools and managers, labelled from this file) |
| Pre-trade findings with severity BLOCK, HIGH, WARNING, and manual review where the law is not encoded | BF-24 `check_investment` |
| Creator is not the sole approver | BF-24: a second person approves |
| The periodic report: snapshot, by fund, each holding with book and market value and maturity, compliance, signed by every investment officer, delivered to the board and the chief executive | BF-24, labelled unverified |
| Grant record with award, period, budget, funding source; versioned rules per award; never apply the newest federal threshold retroactively | BF-25 |

## Not built from it, and why

Training records and the renewal-training exception, collateral monitoring, the independent auditor's review, the
annual compliance audit, import templates for holdings, and the Addendum's state interfaces (TSDS, TRS, TWC, TREx,
eGrants, SHARS, nutrition) each need the official text or file layout the specification itself says to obtain first.
Each has a line in `docs/backlog.md`.
