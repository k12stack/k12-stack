# 07. Public information and disclosure

Version 1.0.0 · Last verified 2026-11-29 · Source: [Gov't Code Chapter 552](https://statutes.capitol.texas.gov/Docs/GV/htm/GV.552.htm) (Tier 1) unless noted

## Texas Public Information Act: what is covered
| Requirement | Authority | Status |
|---|---|---|
| Public information is information written, produced, collected, assembled or maintained under law or in connection with official business by a governmental body, for a governmental body that owns it, has a right of access to it or pays for it, or by an officer or employee in an official capacity. | §552.002(a) | VERIFIED |
| Information is "in connection with the transaction of official business" if created, transmitted, received or maintained by an officer or employee in an official capacity, or by someone performing official business for the governmental body, and it pertains to official business. | §552.002(a-1) | VERIFIED |
| Includes any electronic communication on **any device** if about official business. | §552.002(a-2) | VERIFIED |
| Current and former employees must forward public information from privately owned devices to the district, or preserve it in original form. | §552.004(b) | VERIFIED |
| Employees have no personal or property right to public information they created or received officially. | §552.233(a) | VERIFIED |

## Deadlines
| Requirement | Authority | Status |
|---|---|---|
| The officer for public information must "promptly" produce public information: "as soon as possible under the circumstances, that is, within a reasonable time, without delay." | §552.221(a) | VERIFIED |
| To withhold information under an exception, the district must ask the Attorney General for a decision, stating the exceptions, "not later than the 10th business day" after receiving the written request (unless a previous determination applies). | §552.301(a)–(b) | VERIFIED |
| A mailed request whose receipt date can't be established is treated as received on "the third business day" after a date the subsection specifies. | §552.301(a-1) | REQUIRES REVIEW (subsection only partly read) |
| Consequences of missing the deadline. | §552.302 | REQUIRES REVIEW (heading read only) |
| What the district must send the requester after asking for an AG decision. | §552.301(d) (opening words read only) | REQUIRES REVIEW |
| Timelines for notice to third parties, cost estimates and charges. | Other sections of Chapter 552 (not identified this session) | UNVERIFIED — LEGAL REVIEW REQUIRED |

## Preservation obligations
- A record subject to a PIA request may not be destroyed until the request is resolved (LGC §202.002(b)). VERIFIED.
- Retention of request files: released or withdrawn, request fulfilled or withdrawn + 1 year (GR1000-34a); exempted, exemption notification + 2 years (GR1000-34b). VERIFIED.

## Confidential information and FERPA
| Requirement | Authority | Status |
|---|---|---|
| The PIA does not require release of education records except in conformity with FERPA (20 U.S.C. §1232g). | §552.026 | VERIFIED |
| Student records (FERPA education records, and admission applications) at state-funded educational institutions are confidential and excepted from required disclosure. | §552.114(a)–(b) | VERIFIED (opening text; remaining subsections not read) |
| FERPA disclosure rules, directory information, parental rights, and the Attorney General's practice of school districts redacting FERPA-protected information without a ruling. | 34 CFR Part 99; AG guidance | UNVERIFIED — LEGAL REVIEW REQUIRED |
| Other common exceptions (attorney-client, personnel, law enforcement, security) | Chapter 552, Subchapter C | UNVERIFIED — LEGAL REVIEW REQUIRED |
| Records of FERPA disclosures are retained under SD3225-02a/b; written consents under SD3225-02c. | Schedule SD | VERIFIED |

## Records searches (recommended practice)
1. Log the request with its received date and the 10th-business-day date.
2. Identify custodians, systems and series likely to hold responsive records, including personal devices (§552.002(a-2)).
3. Place a hold on everything in scope ([05](05-legal-holds.md)).
4. Search, collect and de-duplicate. Record what was searched and how.
5. Flag likely confidential content (student, personnel, security) for review.

## Redaction
- Student information is redacted under §552.114 and FERPA; other exceptions need an AG ruling unless a previous determination applies. The specific rules for what may be redacted without a ruling are UNVERIFIED and must be confirmed with counsel.
- K12 Stack redaction tools may **suggest** redactions. A person approves every redaction and every release. The released set and the redaction log are kept with the request (GR1000-34).

## Disclosure workflow in K12 Stack
K12 Stack already runs public information requests through the shared task engine (CLAUDE.md, "Tasks"). This knowledge base adds:
- the 10-business-day AG deadline as a tracked date (§552.301(b));
- an automatic hold on records tagged as responsive;
- retention of the request file under GR1000-34a or -34b depending on outcome;
- a FERPA flag on any student-linked record, with a reminder of §552.026 and §552.114.
