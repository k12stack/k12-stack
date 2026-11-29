# 11. Parental rights and portal access

## Separate concepts, separate permissions
The engine has no single "custody" flag (SG-07). It keeps 14 independent categories (`data/parent-permissions.json`):

| Category | Legal basis | Default for a verified parent |
|---|---|---|
| Identity (parent, guardian, acting as parent) | 34 CFR §99.3; Educ. Code §26.002 | Verified by the campus |
| Conservatorship status | Fam. Code ch. 153 | Recorded from the order; LEGAL REVIEW REQUIRED until then |
| View educational records (grades, attendance, report cards) | 34 CFR §99.4; Educ. Code §26.004; Fam. Code §153.073(a)(3) | **Allowed** unless specifically revoked |
| View discipline information | Educ. Code §26.004(b)(4) | Allowed; other students never shown |
| Receive school communications and information | Educ. Code §26.008; Fam. Code §153.073(a)(1) | Allowed; required notices can't be turned off |
| Make educational decisions | Fam. Code §153.132(7)–(8) | LEGAL REVIEW REQUIRED (depends on the order) |
| Communicate with school personnel | Fam. Code §153.073(a)(5) | Allowed |
| Attend school events and activities | Fam. Code §153.073(a)(6) | Allowed |
| Participate in activities (volunteer, chaperone) | District policy | Allowed per district procedure |
| Physical possession of the child | Fam. Code §153.074; order | Set only from the order |
| Authorized pickup and release | District procedures; order | Only people the campus designates |
| Restrictions on contact | Order | None unless recorded |
| Emergency contact authorization | Fam. Code §153.073(a)(7) | From enrollment designation |
| Update contact information | District policy; order | Per district procedure |

A restriction in one category never spreads to another unless a documented legal rule or an approved district determination says so.

## Rules the engine enforces
- A noncustodial parent is **not** denied educational records because they don't have primary possession (34 CFR §99.4).
- A pickup or possession restriction does **not** remove records access.
- Records access does **not** imply pickup or decision-making authority.
- The order and applicable law decide. **AI never interprets an order.**
- An uploaded order changes nothing until a person reviews it. Until then the affected permissions show LEGAL REVIEW REQUIRED and current access stays as it was.
- An ambiguous, conflicting or incomplete order keeps LEGAL REVIEW REQUIRED.
- When an order limits possession or access, the engine flags conflict CF-001 for counsel: FERPA (specific revocation) and Educ. Code §26.002 (court-order exclusion) may point different ways for records access.
- At 18, rights move to the student (34 CFR §99.3; Educ. Code §26.002). The engine starts a review; exceptions need counsel (`parents.age18_transfer`).
- Address redaction under Fam. Code §153.012 applies everywhere the address appears: portal, exports, messages, transportation.

## Parent A and Parent B
Each parent has their own account, sign-in, and permission set. Court orders are stored as documents with review status, effective and expiration dates, and the permissions they affect for each parent (`schemas/court-order.schema.json`). Every view and every permission change is logged. Reminders go out before an order expires (`parents.review_reminder_days`).

## The primary caregiver
The owner's design ([docs/design/lms-family-access.md](../../design/lms-family-access.md)) still applies: one primary caregiver per student can **invite** non-parents (grandparent, sitter, tutor) with chosen scopes. Invitations are parent consent to disclosure and are logged. They never grant or remove a **legal parent's** rights, which come only from the matrix above.

Review form: [templates/court-order-review.md](templates/court-order-review.md).
