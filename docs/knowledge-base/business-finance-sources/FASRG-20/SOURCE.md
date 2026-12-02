# FASRG-20: TEA Financial Accountability System Resource Guide, Version 20

- **Document:** Financial Accountability System Resource Guide, Update 20 (Texas Education Agency, 2026). Adopted by
  reference by 19 Tex. Admin. Code § 109.41 and § 109.5001.
- **Supplied by:** the owner, 2026-12-01, as six PDF files downloaded from TEA's FASRG page
  (`tea.texas.gov/finance-and-grants/financial-accountability/fasrg/`).
- **The PDFs are not in this repository.** They are TEA's documents, about 20 MB together, and whether a public
  repository may redistribute them is the owner's call. What is here instead is each file's name, size and SHA-256,
  so anyone can download the same file from TEA and confirm it is the one that was read, and the page of every
  fact taken from it.

| File | Bytes | SHA-256 |
|---|---|---|
| `fasrg20-module1.pdf` (Module 1, Financial Accounting and Reporting) | 3,024,144 | `4ea00ffc6b63a2f93b319f873ec1e80404ae958c09dca02f4b2d6c56e92dde8c` |
| `fasrg20-module1-farappendices.pdf` (Module 1, FAR Appendices) | 6,926,881 | `442b72cb2481a2b8a623c8fcdc734c6efb105631fac5e971e62cfc71574d9ebd` |
| `fasrg20-module2.pdf` | 1,801,622 | `474b3ba6e97c6a70dcbf929591172f943307506257d68763057a3c2e5dc1c61a` |
| `fasrg20-module3.pdf` | 5,040,053 | `126c1a05729ab57144c04ec27213ec4431454164435c9fe9736665dac0a861a2` |
| `fasrg20-module4.pdf` (Auditing) | 1,948,530 | `4f9d21e52478c2a4b52addfb50ae871c9d0921aa234c84073bb333419fb1c520` |
| `fasrg20-module5.pdf` (Purchasing) | 1,451,633 | `fddf6df8bd912c49392a835c5c65597d0bd1be2eb9217b641fc5a620ac680e2b` |

## What has been read, and where it is

Read 2026-12-01. Page numbers are the ones printed at the foot of the page.

| Fact | Where | Used by |
|---|---|---|
| Object 3600 is Unassigned Fund Balance. The 3xxx codes are fund balances and net position. | FAR Appendices, A.4.3, pages 121 to 125 | BF-20 (the account a year closes into); `fasrgFundBalance` |
| The year-end closing example closes revenues and expenditures to 3600, Unassigned Fund Balance, in the general fund. It also closes the budgetary accounts (estimated revenues and appropriations) to 3600. | FAR Appendices, C.3.4 Closing Entries, page 257 | BF-20; `fasrgClosing` |
| Outstanding encumbrances at year end: the example closes them at year end and records them again at the beginning of the next fiscal year, where the purchase orders are valid and are to be re-encumbered. "Every effort should be made to liquidate outstanding encumbrances prior to the end of the year." | FAR Appendices, C.2.2, page 249 (read 2026-12-02) | BF-20b (open purchase orders at year end) |
| Object 7911 is Issuance of Bonds: "the face amount of bonds that are issued". | FAR Appendices, A.4.7, page 193 | the demo's bond proceeds; `fasrgBondProceeds` |
| Object 5743 is Rent. Object 5744 is revenue from foundations, other nonprofit organizations, gifts and bequests. Object 5749 is Other Revenues from Local Sources. | FAR Appendices, A.4.5 | the demo's revenue accounts; `fasrgLocalRevenue` |
| The governmental fund statements in the annual financial report are C-1 Balance Sheet and C-2 Statement of Revenues, Expenditures, and Changes in Fund Balances; G-1 is the Budgetary Comparison Schedule for the general fund. | Module 1, 1.5.1.3 Required Components of the AFR, page 170 | BF-07; `fasrgStatements` |

## Not read yet

The exhibit templates themselves (columns, data control codes), the organization code list (A.6), the Appendix B
account code matrices, the activity fund and capital asset sections. Each stays UNVERIFIED — LEGAL REVIEW REQUIRED
where a screen depends on it, until a task reads it and adds a row above.
