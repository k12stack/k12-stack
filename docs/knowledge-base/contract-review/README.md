# Contract review: sources

What Contract review (`supabase/migrations/0311_contract_review.sql`) rests on, as read on December 22, 2026. Not legal
advice. The rows the app holds are in `contract_rules`: each has its citation, the page it was read at, the day, a note
on its limits, and whether it needs counsel. The reading itself, with the words quoted, is in
[law-notes.md](law-notes.md).

## Where the rules were read

- **Texas statutes and Constitution:** the State's own site, statutes.capitol.texas.gov, which says it is current
  through the 89th Legislature, 2nd Called Session, 2025.
- **Federal rules for grant money:** 2 CFR part 200 at ecfr.gov, shown as up to date on December 18, 2026.

## What is covered

- **31 checks from Texas law:** the verifications a contract must carry (Israel, firearms, energy companies), Form 1295,
  the conflict of interest questionnaire, felony notice, criminal history and the do-not-hire registry, ties to a
  trustee or administrator, prompt payment, bonds, prevailing wages, workers' compensation, retainage, professional
  services, interlocal terms, another state's law, short deadlines, indemnity, immunity, this year's money, student
  information, and public information terms at $1 million.
- **11 checks for contracts paid with federal money:** 2 CFR 200.327 and Appendix II, and §§ 200.214, 200.216, 200.322
  and 200.323.
- **2 good practice checks** (renews by itself, price can change). They are labelled as not a rule of law.
- **How the vendor was chosen** follows Educ. Code § 44.031 and the district's own threshold and board settings.
- **A district's own rules** are entered by Purchasing or loaded from Import (`contract_rules`), and a second person
  confirms each against the adopted policy before a review checks it.

## What is not covered

- Court cases, attorney general opinions, and agency rules (Texas Ethics Commission, TEA, Workers' Compensation) were
  NOT READ. Neither was TEA's purchasing guide (FASRG Module 5).
- The federal clause on equal opportunity for construction still cites Executive Order 11246. Whether that order is in
  force was NOT READ, so the check always shows **Not confirmed** and is never shown as passed.
- The federal simplified acquisition threshold is set by the FAR, which was NOT READ. The notes say how the check treats it.
- Rules a grant program adds (E-Rate, child nutrition, EDGAR), FERPA, and city or county ordinances were NOT READ.
- Contracts signed before a law took effect may follow the earlier text. The review does not work that out.

## Keeping it current

The Legislature meets from January 2027. Read the sections again after each session, then update `read_on` and the text
of each row in a new migration. A row whose law changed and has not been read again should be set to `Not confirmed`:
the review then says so, and does not count it as passed.

## Not yet in the legal baseline

The 13 sections this adds that are not yet in the legal baseline are listed in
`core/tests/rule_coverage.baseline.json` for the owner to decide (knowledge base GOVERNANCE.md).
