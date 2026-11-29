# LMS family access: primary caregiver and invitations

Status: **design decision, approved by the owner (Nov. 29, 2026)**, with legal points marked for counsel review. Database built in `0073_students_guardians.sql` (invitations, grants, disclosure log, restricted addresses, 18th-birthday review); portal screens not built yet. Legal parents' permissions come from the independent permission matrix in [legal-governance 11](../knowledge-base/legal-governance/11-parental-rights-and-portal-access.md); this design covers invitations for everyone else.

## The owner's rule
Each student has **one primary caregiver**. The primary caregiver controls family access for that student and can give access to anyone they choose by sending an **email invitation from the parent portal**.

## How it works
1. **The district sets the primary caregiver.** At enrollment the campus registrar confirms the primary caregiver from the enrollment record and any custody documents on file. The caregiver can't promote themselves.
2. **The primary caregiver invites others.** In the portal: *Family access › Invite someone*. They enter an email address, the relationship (grandparent, step-parent, sitter, tutor…) and what the person may see. Scopes:
   - grades and assignments
   - attendance
   - fees and payments (view, or view and pay)
   - discipline summaries
   - messages with teachers
   - transportation
3. **The invitation.** A single-use link that expires (default 7 days). The invitee signs in or creates an account with the same email address. Accepting is logged.
4. **Changes.** The primary caregiver can change scopes or remove anyone they invited at any time. Removal takes effect immediately.
5. **Transfer.** The primary caregiver can hand the role to another verified parent or guardian. The campus confirms the change.

## Limits the law puts on this (counsel review required)
These come from student privacy law and Texas custody law. They were **not** verified at the source for this design. See the records knowledge base, [gaps G6 and G12](../knowledge-base/texas-records-management/GAPS-AND-COUNSEL-REVIEW.md).

| Point | Design response | Status |
|---|---|---|
| FERPA gives either parent full rights unless a court order, statute or legally binding document **specifically revokes** them (34 CFR §99.4). Conservator parents have records access unless limited by court order (Tex. Fam. Code §153.073). The primary caregiver therefore **cannot remove another legal parent's access** by not inviting them. | Legal parents and guardians verified by the campus get access through the district's permission matrix ([legal-governance 11](../knowledge-base/legal-governance/11-parental-rights-and-portal-access.md)), not through an invitation. Only a reviewed court order changes a legal parent's permissions, category by category. | VERIFIED (34 CFR §99.4; Fam. Code §153.073). Interaction with Educ. Code §26.002: LEGAL REVIEW REQUIRED (conflict CF-001) |
| Showing education records to someone who isn't a parent (a grandparent, a sitter) generally needs the parent's written consent. | The invitation, with its scopes, **is** the written consent. It's stored as a consent record and retained under Schedule SD3225-02c. Each view by an invitee is logged as a disclosure (SD3225-02a/b). | Consent design: REQUIRES REVIEW. Retention series: VERIFIED (Schedule SD) |
| At 18 (or on college enrollment), FERPA rights move to the student. | On the student's 18th birthday the student becomes the owner of family access. Invitations stay active only if the student re-confirms them. Parents who claim the student as a tax dependent may keep access if district policy allows. | UNVERIFIED — LEGAL REVIEW REQUIRED |
| Court orders change over time. | Custody documents are filed in the student's record (Schedule SD3200-03: until the student is 18 or withdrawal + 2 years, whichever sooner; superseded orders AV). A new order triggers a campus review of access. | Retention: VERIFIED. Process: REQUIRES REVIEW |
| Restricted parents (protective order, no-contact order). | A campus flag hides the student from the restricted person and blocks invitations to that email address. Invitations to a flagged address alert the campus. | REQUIRES REVIEW |

## Safety details
- Invitations go only to the address entered. The portal never reveals whether an address already has an account.
- Invitees see only the scopes granted. They never see other invitees or the primary caregiver's contact details.
- Discipline details stay summaries; other students' names are never shown.
- Messages between invitees and teachers are district records and are retained like other parent correspondence (Gov't Code §552.002(a-2)).
- Every grant, change, removal and view is in the audit log.

## Data model sketch
`student_guardians` (verified by the campus: legal role, court-order flags, is_primary), `family_invitations` (student, email, scopes, expires_at, status), `family_access_grants` (person, student, scopes, granted_by, source = district | invitation), `disclosure_log` (who saw what, when). All district tables follow CLAUDE.md: `org_id`, `org_wall`, writes through server functions.
