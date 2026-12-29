// The sources behind what K12 Stack asks people to decide. One list, shared by every stack.
// Rule: a decision screen may cite a law, a district policy, a district procedure or a standard only from here
// or from the district's own settings. `verified` is the day someone checked the wording against the primary
// source; null means not checked yet, and the screen then tells the person to pause and confirm before relying on it.
// Never add an entry from memory. Read the primary source, then record the date.
export const SOURCES = {
  tec44031: { kind: 'Law', cite: 'Tex. Educ. Code § 44.031(a)', verified: '2026-11-29',
    text: 'A competitive procurement method is required for purchases valued at $100,000 or more in the aggregate for each 12-month period.',
    note: 'Amended by S.B. 1173 (89th Leg., R.S.), effective Sept. 1, 2025. It was $50,000 before that date.' },
  gc2251021: { kind: 'Law', cite: 'Tex. Gov\'t Code § 2251.021', verified: '2026-11-29',
    text: 'A payment is overdue on the 31st day after the later of delivery, completion or the invoice; on the 46th day for a political subdivision whose governing body meets once a month or less often.' },
  tax151309: { kind: 'Law', cite: 'Tex. Tax Code § 151.309', verified: '2026-11-29',
    text: 'Items sold to a political subdivision of this state, which includes a school district, are exempt from sales tax.' },
  // The edition is named in every FASRG citation. Version 20 is the adopted version: 19 Tex. Admin. Code
  // § 109.41 (SBOE) and § 109.5001 (commissioner, amended eff. June 21, 2026, 51 TexReg 3900) adopt it by
  // reference. TEA's FASRG landing page still says in places that Version 19 is adopted; that page is stale.
  fasrgEdition: { kind: 'Standard', cite: 'TEA FASRG Version 20 (Update 20, 2026)', verified: '2026-11-30',
    text: 'Adopted by reference as the state\'s rule for financial accounting by 19 Tex. Admin. Code § 109.41 and § 109.5001.',
    note: 'Version 20 raised the capital asset threshold to $10,000, raised the purchasing threshold to $100,000, added fund codes, updated the annual financial report templates for GASB Statement No. 103, and deleted Module 6.' },
  fasrgCode: { kind: 'Standard', cite: 'TEA FASRG Version 20, Module 1 FAR Appendices, Exhibit A.1', verified: '2026-11-30',
    text: 'The state account code is fund (3 digits), function (2), object (4), organization (3), fiscal year (1) and program intent (2), plus local option codes 1 to 5, which are optional and of variable width. The sub-object this district shows is local option code 1.',
    note: 'The function code is "a required two-digit code used for a cost to identify the purpose of the transaction", so an account that is not a cost carries 00.' },
  fasrgFunds: { kind: 'Standard', cite: 'TEA FASRG Version 20, Module 1 FAR Appendices, A.2', verified: '2026-11-30',
    text: 'The fund groups and the ranges inside them: 100 to 600 governmental, 700 proprietary, 800 fiduciary. A district picks its own numbers inside a locally defined range.' },
  fasrgFunctions: { kind: 'Standard', cite: 'TEA FASRG Version 20, Module 1 FAR Appendices, A.3 and A.3.1', verified: '2026-11-30',
    text: 'The function codes and the nine major areas they fall under. Function 92 is unavailable.' },
  fasrgObjects: { kind: 'Standard', cite: 'TEA FASRG Version 20, Module 1 FAR Appendices, Exhibit A.4 and A.4.6', verified: '2026-11-30',
    text: 'The object code\'s first digit sets the class: 1 assets, 2 liabilities, 3 fund balances or net position, 4 clearing accounts, 5 revenues, 6 expenditures or expenses, 7 other resources, 8 other uses. Object 6249 is contracted maintenance and repair, parts and labor together. Supplies the district buys for its own maintenance and custodial work are 6315 to 6319.' },
  fasrgPic: { kind: 'Standard', cite: 'TEA FASRG Version 20, Module 1 FAR Appendices, A.8 and A.8.5', verified: '2026-11-30',
    text: 'The program intent codes, and which of them are unavailable or reserved for future state definition. Codes 71 to 89 are reserved for Education Service Centers.' },
  depository: { kind: 'Law', cite: 'Tex. Educ. Code ch. 45, subch. G, §§ 45.201-45.209', verified: '2026-11-30',
    text: 'School district depositories. Section 45.202 provides that a district\'s depository may be selected only as that subchapter provides.' },
  depositoryTerm: { kind: 'Law', cite: 'Tex. Educ. Code § 45.205; 19 Tex. Admin. Code § 109.52(b)', verified: '2026-11-30',
    text: 'The depository contract term, and any extension, coincides with the district\'s fiscal year. The contract runs a two-year term and is renewed every two years.' },
  depositorySelection: { kind: 'Law', cite: 'Tex. Educ. Code § 45.206; 19 Tex. Admin. Code § 109.51', verified: '2026-11-30',
    text: 'A depository is selected by bid or by request for proposals, on a uniform bid or proposal blank in the form the State Board of Education prescribes. A district may add terms that do not unfairly restrict competition between banks.' },
  depositoryBond: { kind: 'Law', cite: 'Tex. Educ. Code § 45.208', verified: '2026-11-30',
    text: 'The depository contract and the bond. The bond covers the district\'s deposits during the term of the contract, less any applicable Federal Deposit Insurance Corporation insurance.' },
  // The election exists and the chapter governs it, but the methods themselves were not read, so the field is
  // free text and the screen says to confirm it.
  depositoryCollateral: { kind: 'Law', cite: 'Tex. Gov\'t Code ch. 2257; TEA depository contract, "Election of Collateral Method"', verified: null,
    text: 'Collateral for public funds. The district elects a collateral method in the depository contract. Which methods it may elect is not verified here, so the field is free text rather than a list.' },
  // Two sources that disagree by date. The later statute says no submission; the current form was not read.
  depositoryFiling: { kind: 'Law', cite: 'Tex. Educ. Code § 45.208(e), as amended by S.B. 1376, eff. June 4, 2019', verified: null,
    text: 'Since June 4, 2019 a district is not required to submit its depository contract or surety bond form to TEA, and all remaining depository contract rules stay in effect. The 19 TAC § 109.52(b) contract form still carries a filing instruction, so what is filed today is not settled here and nothing in this system asks for a filing date.' },

  // Not checked. A screen that cites this one tells the person to pause and confirm (verified: null).
  fasrgCombination: { kind: 'Standard', cite: 'TEA FASRG Version 20, Module 1 FAR Appendices, Appendix B account code matrices', verified: null,
    text: 'Which fund, function, object and program intent codes may be used together. Each segment is checked on its own; the combination is not.' },
  fasrgOrganization: { kind: 'Standard', cite: 'TEA FASRG Version 20, Module 1 FAR Appendices, organization codes', verified: null,
    text: 'The state-defined organization codes. The organization code is checked for three digits and nothing more. Campus numbers are the district\'s own.' },
  // Read from the supplied files (docs/knowledge-base/business-finance-sources/FASRG-20/SOURCE.md has the pages).
  // The law behind the vendor file. Both were read for contract review (0311) on the day given, and this is its wording.
  lgc176: { kind: 'Statute', cite: 'Tex. Local Gov\'t Code ch. 176 (conflict of interest disclosure)', verified: '2026-12-22', file: 'docs/knowledge-base/contract-review/law-notes.md',
    text: 'A vendor with one of the relationships the law lists (a family tie, a business tie or gifts) files a conflict of interest questionnaire. A vendor with none files nothing.', note: 'Section 176.006.' },
  gc2252908: { kind: 'Statute', cite: 'Tex. Gov\'t Code § 2252.908 (certificate of interested parties)', verified: '2026-12-22', file: 'docs/knowledge-base/contract-review/law-notes.md',
    text: 'When the board must vote before the contract is signed, or it is worth $1 million or more, the vendor gives a certificate of interested parties (Form 1295) with the signed contract.', note: 'It also applies to services that would need a person to register as a lobbyist. A publicly traded company does not file one.' },
  irsW9: { kind: 'Federal guidance', cite: 'IRS Form W-9 and its instructions', verified: null,
    text: 'What a W-9 must carry, and when one is needed, has not been checked against the current instructions.' },
  irs1099: { kind: 'Federal guidance', cite: 'IRS instructions for information returns', verified: null,
    text: 'Which vendors and payments are reportable, and the form, box and threshold, have not been checked: UNVERIFIED — LEGAL REVIEW REQUIRED.' },
  fasrgStatements: { kind: 'Standard', cite: 'TEA FASRG Version 20, Module 1, 1.5.1.3 Required Components of the AFR', verified: '2026-12-01', file: 'docs/knowledge-base/business-finance-sources/FASRG-20/SOURCE.md',
    text: 'The governmental fund statements in the annual financial report are exhibit C-1, Balance Sheet, and C-2, Statement of Revenues, Expenditures, and Changes in Fund Balances. G-1 is the Budgetary Comparison Schedule for the general fund.',
    note: 'This screen is a working statement for one fund. It follows what those exhibits contain, not their column layout or data control codes, which have not been checked.' },
  fasrgFundBalance: { kind: 'Standard', cite: 'TEA FASRG Version 20, Module 1 FAR Appendices, A.4.3', verified: '2026-12-01', file: 'docs/knowledge-base/business-finance-sources/FASRG-20/SOURCE.md',
    text: 'Object codes beginning with 3 are fund balances and net position. Object 3600 is Unassigned Fund Balance.' },
  fasrgClosing: { kind: 'Standard', cite: 'TEA FASRG Version 20, Module 1 FAR Appendices, C.3.4 Closing Entries', verified: '2026-12-01', file: 'docs/knowledge-base/business-finance-sources/FASRG-20/SOURCE.md',
    text: 'At year end, revenues and expenditures are closed to fund balance. The guide\'s general fund example closes them to object 3600, Unassigned Fund Balance.' },
  fasrgEncumbrances: { kind: 'Standard', cite: 'TEA FASRG Version 20, Module 1 FAR Appendices, C.2.2 Outstanding Encumbrances at Year-End', verified: '2026-12-02', file: 'docs/knowledge-base/business-finance-sources/FASRG-20/SOURCE.md',
    text: 'Every effort should be made to liquidate outstanding encumbrances before the end of the year. The guide\'s example closes the encumbrances that remain at year end and records them again at the beginning of the next fiscal year, where the purchase orders are valid and are to be re-encumbered.' },
  fasrgAccrual: { kind: 'Standard', cite: 'TEA FASRG Version 20, Module 1 FAR Appendices, A.4.2', verified: '2026-11-30',
    text: 'Object 2210 is accrued expenditures. Recording goods received and not yet invoiced there at year end is ordinary accrual practice, not a passage quoted from the guide.' },
  fasrgBondProceeds: { kind: 'Standard', cite: 'TEA FASRG Version 20, Module 1 FAR Appendices, A.4.7', verified: '2026-12-01', file: 'docs/knowledge-base/business-finance-sources/FASRG-20/SOURCE.md',
    text: 'Object 7911, Issuance of Bonds, records the face amount of bonds that are issued.' },
  fasrgLocalRevenue: { kind: 'Standard', cite: 'TEA FASRG Version 20, Module 1 FAR Appendices, A.4.5', verified: '2026-12-01', file: 'docs/knowledge-base/business-finance-sources/FASRG-20/SOURCE.md',
    text: 'Object 5743 is Rent. Object 5744 is revenue from foundations, other nonprofit organizations, gifts and bequests. Object 5749 is Other Revenues from Local Sources.' },
  // BF-18 (0129): Education Code ch. 44, supplied 2026-12-02. The SBOE dates and the Comptroller's notice form are not in it.
  tec44002: { kind: 'Statute', cite: 'Tex. Educ. Code § 44.002', verified: '2026-12-02', file: 'docs/knowledge-base/business-finance-sources/TEC-44/SOURCE.md',
    text: 'The superintendent prepares a proposed budget of all estimated revenue and proposed expenditures for the next fiscal year, on or before a date the State Board of Education sets.',
    note: 'The SBOE date is not in the supplied file: UNVERIFIED — LEGAL REVIEW REQUIRED. No deadline is computed.' },
  tec44004b: { kind: 'Statute', cite: 'Tex. Educ. Code § 44.004(b)', verified: '2026-12-02', file: 'docs/knowledge-base/business-finance-sources/TEC-44/SOURCE.md',
    text: 'Notice of the budget and proposed tax rate meeting is published in a newspaper not earlier than the 30th day or later than the 10th day before the meeting.',
    note: 'The notice\'s language and format are prescribed by the Comptroller (§ 44.004(d)). The system records that it ran; it does not check its content.' },
  tec440041: { kind: 'Statute', cite: 'Tex. Educ. Code § 44.0041', verified: '2026-12-02', file: 'docs/knowledge-base/business-finance-sources/TEC-44/SOURCE.md',
    text: 'With the notice, the district posts a summary of the proposed budget on its website: per-student and total spending by category, compared with last year\'s actual spending.' },
  tec44004f: { kind: 'Statute', cite: 'Tex. Educ. Code § 44.004(a), (f), (g), (j)', verified: '2026-12-02', file: 'docs/knowledge-base/business-finance-sources/TEC-44/SOURCE.md',
    text: 'The board adopts the budget at the meeting called for it, where any taxpayer may take part. The budget is adopted before the tax rate, unless the district elected to adopt the rate first and then held another noticed meeting for the budget.' },
  tec440051: { kind: 'Statute', cite: 'Tex. Educ. Code § 44.0051', verified: '2026-12-02', file: 'docs/knowledge-base/business-finance-sources/TEC-44/SOURCE.md',
    text: 'On final approval the district posts the adopted budget on its website, prominently linked, and keeps it there until the third anniversary of its adoption.' },
  tec44005: { kind: 'Statute', cite: 'Tex. Educ. Code § 44.005', verified: '2026-12-02', file: 'docs/knowledge-base/business-finance-sources/TEC-44/SOURCE.md',
    text: 'The adopted budget is filed with TEA on or before a date the State Board of Education sets.',
    note: 'The SBOE date is not in the supplied file: UNVERIFIED — LEGAL REVIEW REQUIRED.' },
  tec44006: { kind: 'Statute', cite: 'Tex. Educ. Code § 44.006(a)', verified: '2026-12-02', file: 'docs/knowledge-base/business-finance-sources/TEC-44/SOURCE.md',
    text: 'Public funds may not be spent except as the adopted budget provides. The board may amend it, or adopt a supplementary emergency budget for necessary unforeseen expenses.' },
  // BF-13 (0131): Education Code § 44.031 (b) and (g), read 2026-12-02. Federal thresholds: V-12 not supplied.
  tec44031b: { kind: 'Statute', cite: 'Tex. Educ. Code § 44.031(b)', verified: '2026-12-02', file: 'docs/knowledge-base/business-finance-sources/TEC-44/SOURCE.md',
    text: 'In deciding the award the district considers price; the vendor\'s reputation, quality and past relationship with the district; how well the goods or services meet its needs; the effect on historically underutilized business rules; the total long-term cost; for most goods and services, whether the vendor is based or employs 500 people in Texas; and any other factor listed in the request.' },
  tec44031g: { kind: 'Statute', cite: 'Tex. Educ. Code § 44.031(g)', verified: '2026-12-02', file: 'docs/knowledge-base/business-finance-sources/TEC-44/SOURCE.md',
    text: 'Notice of when and where bids or proposals will be received and opened is published in the county of the central office once a week for at least two weeks before the deadline.' },
  tec440411: { kind: 'Statute', cite: 'Tex. Educ. Code § 44.0411', verified: '2026-12-02', file: 'docs/knowledge-base/business-finance-sources/TEC-44/SOURCE.md',
    text: 'The district may approve change orders, and may give an administrator general authority to do so. The price goes up only with money approved from what is available. A contract of $1 million or more cannot be raised by more than 25 percent.' },
  cfr200: { kind: 'Federal regulation', cite: '2 C.F.R. part 200', verified: null,
    text: 'The federal micro-purchase and simplified acquisition figures have not been read: UNVERIFIED — LEGAL REVIEW REQUIRED. The district enters them in Settings with their source.' },
  budgetAmend: { kind: 'Law', cite: 'Tex. Educ. Code § 44.006 and FASRG budget amendment rules', verified: null,
    text: 'Whether the board must approve a transfer that moves budget from one function to another.' },
  ownwork: { kind: 'Built-in control', cite: 'Checked on the server for every approval', verified: 'built-in',
    text: 'No one approves their own work, and whoever created a vendor record cannot pay it. Refusals are written to the audit log.' },
};

/** A district setting as a basis line: the district's own policy or procedure, in the district's own words. */
export const fromSetting = (s, shown) => s ? { kind: 'District policy', cite: s.label || s.key, verified: 'district',
  text: `${shown ?? ''}${shown ? '. ' : ''}${s.basis || ''}`.trim() } : null;
