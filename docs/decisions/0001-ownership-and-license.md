# Decision 0001: ownership and license

Status: **DECIDED by the owner, 2026-11-29.** Audit task T-01 (finding F-01). Nothing here is legal advice.

## Decision
- **Ownership:** Thomas D. Lawing owns K12 Stack. It was built on his own time, with his own subscription, not on district time, equipment or accounts (owner's statement, 2026-11-29). Section 1 stays below as the record of the question; sending it to district counsel remains a prudent step before going public, since it confirms the point in writing.
- **License:** GNU Affero General Public License v3.0 (AGPL-3.0). The full text is in `LICENSE`. Copyright (C) 2026 Thomas D. Lawing.
- **Going public:** follow the checklist in section 3.

## 1. The question for district counsel

`docs/deploy.md` says, before anything is published:

> **Ownership.** If any of this was built on district time or equipment, confirm with district counsel who owns it (board policy on employee-created works) before you make the repository public.

The question to send, as written or adapted:

> I am a district employee. Outside my district duties I have been building K12 Stack, open-source operations software for school districts, and I intend to release it under an open-source license. Under board policy on employee-created works and intellectual property, and my employment terms, does the district claim any ownership of this work? If any part could be claimed, what would the district need (a written release, a license back to the district, or a disclosure) before I publish it? Please also say whether publishing it, or later working on it full time, raises a conflict of interest I should disclose.

Facts the owner should gather for counsel before sending: whether any work used district time, equipment, accounts or data; the dates the work was done; and which repositories exist. The audit counted 13 private repositories in the `k12stack` organization.

## 2. Apache-2.0 or AGPL-3.0

**Apache-2.0** is permissive. Anyone can use, change and host the code, including vendors who keep their changes private, as long as they keep the notices. It includes an explicit patent license from contributors. Districts, regional service centers and their IT vendors can adopt it with little legal review, because it is widely used in government and commercial software.

**AGPL-3.0** is copyleft with a network clause. Anyone who runs a modified version for users over a network must offer those users the modified source. That keeps improvements open: a vendor can't take the code, host it for districts and close its changes. The cost is adoption friction. Some district counsel and vendors avoid AGPL, and it can rule out combining the code with proprietary components.

**How each fits the mission** ("technology a district owns, controls and shapes"):
- If the goal is the widest adoption, with districts, service centers and vendors all free to run it, Apache-2.0 fits better.
- If the goal is that no one can turn the shared work into a closed hosted product, AGPL-3.0 fits better.
- Either way, the district keeps the right to self-host and change its copy.

## 3. Checklist to go public

- [ ] Counsel's answer on ownership received and filed (question 1).
- [x] License chosen by the owner: AGPL-3.0. `LICENSE` added to `k12-stack` and `web`; add it to each other repository before it is published.
- [x] Copyright line: Copyright (C) 2026 Thomas D. Lawing.
- [ ] Every repository scanned for secrets **in its full history**, not only the latest version (for example `gitleaks detect` or `trufflehog git`). Rotate anything found before publishing; removing it from history is not enough.
- [ ] Each of the 13 repositories reviewed: publish, keep private, or archive. Archived repositories are reviewed the same way before they go public.
- [ ] No real district data in any repository or its history (seed data must stay synthetic).
- [ ] `README`, `CONTRIBUTING.md`, `SECURITY.md` and a code of conduct added (T-17).
- [ ] Website and app wording updated from "will be open source" to the approved wording (T-03), and the GitHub link restored.
