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
  lgc176: { kind: 'Law', cite: 'Tex. Local Gov\'t Code ch. 176', verified: null,
    text: 'Vendors file a conflict of interest questionnaire (Form CIQ) in the circumstances the chapter describes.' },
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
  // Not checked. A screen that cites this one tells the person to pause and confirm (verified: null).
  fasrgCombination: { kind: 'Standard', cite: 'TEA FASRG Version 20, Module 1 FAR Appendices, Appendix B account code matrices', verified: null,
    text: 'Which fund, function, object and program intent codes may be used together. Each segment is checked on its own; the combination is not.' },
  fasrgOrganization: { kind: 'Standard', cite: 'TEA FASRG Version 20, Module 1 FAR Appendices, organization codes', verified: null,
    text: 'The state-defined organization codes. The organization code is checked for three digits and nothing more. Campus numbers are the district\'s own.' },
  budgetAmend: { kind: 'Law', cite: 'Tex. Educ. Code § 44.006 and FASRG budget amendment rules', verified: null,
    text: 'Whether the board must approve a transfer that moves budget from one function to another.' },
  ownwork: { kind: 'Built-in control', cite: 'Checked on the server for every approval', verified: 'built-in',
    text: 'No one approves their own work, and whoever created a vendor record cannot pay it. Refusals are written to the audit log.' },
};

/** A district setting as a basis line: the district's own policy or procedure, in the district's own words. */
export const fromSetting = (s, shown) => s ? { kind: 'District policy', cite: s.label || s.key, verified: 'district',
  text: `${shown ?? ''}${shown ? '. ' : ''}${s.basis || ''}`.trim() } : null;
