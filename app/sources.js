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
  fasrgCode: { kind: 'Standard', cite: 'TEA FASRG Module 1, FAR Appendices, A.1', verified: '2026-11-29',
    text: 'The state account code is fund (3 digits), function (2), object (4), two local option digits (the sub-object), organization (3), fiscal year (1) and program intent (2), with up to three more local option digits.' },
  fasrgObjects: { kind: 'Standard', cite: 'TEA FASRG Module 1, FAR Appendices, A.4.6', verified: '2026-11-29',
    text: 'Object 6249 is contracted maintenance and repair, parts and labor together. Supplies the district buys for its own maintenance and custodial work are 6315 to 6319.' },
  budgetAmend: { kind: 'Law', cite: 'Tex. Educ. Code § 44.006 and FASRG budget amendment rules', verified: null,
    text: 'Whether the board must approve a transfer that moves budget from one function to another.' },
  ownwork: { kind: 'Built-in control', cite: 'Checked on the server for every approval', verified: 'built-in',
    text: 'No one approves their own work, and whoever created a vendor record cannot pay it. Refusals are written to the audit log.' },
};

/** A district setting as a basis line: the district's own policy or procedure, in the district's own words. */
export const fromSetting = (s, shown) => s ? { kind: 'District policy', cite: s.label || s.key, verified: 'district',
  text: `${shown ?? ''}${shown ? '. ' : ''}${s.basis || ''}`.trim() } : null;
