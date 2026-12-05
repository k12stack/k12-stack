# Board and Governance

The Board and Governance Stack (`governance`, module `governance`, department Board Services and Governance). Work
order `docs/work-orders/2026-12-05-governance.md`; design `docs/design/governance.md`; decisions
`docs/decisions/0006-governance.md`. Phase 1 (0167) is the foundation and the command center.

## Rules
- **A legal requirement is enforced only when it is VERIFIED**: read from a primary source, with the citation, the
  source address and the date it was read. `governance_requirements` refuses a verified row without all three.
  Everything else is listed as LEGAL REVIEW REQUIRED, with no citation and no period, and the district dates it itself.
- **A person publishes an agenda.** `publish_agenda` is called by a person with the authority to. No event handler and
  no scheduled job calls it, and a test checks that.
- **Rules, not a model.** Readiness, the posting deadline and what enters the pipeline are computed by rules that say
  why. The stack works with no model connected.
- **A proposed item is on no agenda** until a person places it. Not every event needs the Board.
- **This is not legal advice.** The system flags; counsel decides. Which section allows a closed session is a legal
  judgment: a person names it, and the system never chooses one.
- The browser reads server functions, never a governance table.
- Sample data is marked `sample` and labelled on screen.

## The Open Meetings rules in the engine
Tex. Gov't Code ch. 551, read at statutes.capitol.texas.gov on 2026-12-05 (the site states it is current through the
89th Legislature, 2nd Called Session, 2025). Fourteen rules are verified; each row's `note` says which parts of its
section were not read. The ones the code enforces:

| Rule | Where it is enforced |
|---|---|
| Notice states date, hour, place and subject (§551.041) | `publish_agenda` refuses without an hour, a place and at least one item |
| Notice up for three business days before the meeting (§551.043) | `_gov_post_by`; `publish_agenda` refuses after that day unless the meeting is an emergency meeting |
| Emergency notice (§551.045) | An emergency meeting needs the emergency stated |
| Public may address the Board on agenda items (§551.007) | An agenda needs a public comment section |
| Announce a closed meeting and name its section (§551.101) | A closed section must carry the section a person named |
| Final action in open meeting (§551.102) | An approval or consent item cannot be placed in a closed section |

**How the three business days are counted is an interpretation, and it is conservative.** Monday to Friday, less the
days in `governance_non_business_days`, with the notice up before the first of the three days begins: a Thursday
meeting is posted by the Friday before. Whether a district holiday is a business day is for the district's counsel.

## Data (0167)
`governance_requirements` (global), `board_meetings`, `agenda_sections`, `agenda_items`, `agenda_item_documents`,
`agenda_versions` (each published agenda kept as it read), `governance_obligations`, `governance_non_business_days`.

## Readiness
`_gov_readiness(item)` runs up to ten checks, by kind of item: a title, a summary, the requested action, the funding
source and procurement method when money is involved, supporting documents, legal review when flagged, executive
review (setting `governance_exec_review_required`), a meeting, a department. It returns what is met and what is
missing. An item is marked ready only at 100. Changing the summary, recommendation or amount clears recorded reviews.
No one records a review of an item they drafted.

## The pipeline
Handlers read only the event they are given and propose at most one item per source record.

| Event | Proposes an item when |
|---|---|
| `capital.change_order.submitted` | Capital Projects marked it "Needs board approval" |
| `procurement.solicitation.awarded` | The amount is at or above the district's `board_threshold` |
| `procurement.requisition.submitted` | The amount is at or above the district's `board_threshold` |
| `finance.budget.amended` | `amendment_needs_board` is on and no board action was recorded |

## Functions
Meetings and agenda (Specialist and above): `save_board_meeting`, `save_agenda_section`, `place_agenda_item`,
`withdraw_agenda_item`, `confirm_posting`. Items and obligations (Clerk and above): `save_agenda_item`,
`attach_item_document`, `mark_item_ready`, `save_obligation`. Reviews: `record_item_review` (legal: Manager and
above, or the counsel a district names; executive: a chief or the superintendent). Publishing (Manager and above):
`publish_agenda`, `reopen_agenda`. Setup: `save_non_business_day`. Reads: `governance_command_center`,
`governance_agendas`, `governance_calendar`.

## Votes, minutes, decisions and directives (0168)
- **A person records.** `hold_meeting` (who was present), `record_motion` (the motion, mover, seconder, each present
  trustee's vote, and the outcome the presiding officer declared), `note_item_outcome` for items not voted on. Every
  trustee present must have a vote entered; none is filled in. An absent trustee is recorded as absent.
- **The system does not decide an outcome.** If the declared outcome disagrees with the tally it is recorded as entered,
  with a prompt to check. What majority an action needs is not answered here.
- **No motion on a closed-section item** (§551.102). A closed section appears in minutes as held, under its section.
- **Nothing is deleted.** `strike_motion` strikes an entry made in error, with the reason; it stays on the record, out
  of the minutes and tallies.
- **Minutes are assembled from the record** (`draft_minutes`) and say DRAFT. They cannot go to review while an
  open-session item has no outcome (§551.021). They are approved only by `record_minutes_approval`: a carried motion at
  a later meeting, recorded by someone other than the person who drafted them. An approved record is closed.
- **Directives** (`save_directive`) carry the meeting, the item, an owner, a due date and a report-back meeting. Late
  and unowned ones are on the command center.
- **The loop closes.** A carried motion on an item that came from another stack announces `governance.item.approved`
  with the source and its reference.
- Tables `board_members`, `meeting_attendance`, `board_motions`, `board_votes`, `board_directives`, `meeting_minutes`.
  Reads `governance_meeting_record`, `governance_directives`. Import kind `board_members`.

## The policy library (0169)
- **Adopted text is never overwritten.** `file_policy` files a policy the Board already adopted, once. Filing the same
  code and type again is refused. `save_policy` changes the owner and the review cycle, never the text. A trigger on
  `policy_versions` refuses any change to a filed version's text, date or motion.
- **A change is a revision** (`save_policy_revision`): a separate proposed text, shown word by word against the adopted
  text. One revision per policy at a time. Its origin (district, model policy update, change in law, audit, Board
  directive) is recorded; no origin makes it binding.
- **The path:** Draft, Legal review (a person other than the drafter records it, `move_policy_revision`; whether it is
  required is the setting `governance_policy_legal_review_required`), Ready for the Board, then `send_revision_to_board`
  makes it an agenda item that a person places.
- **Only the Board's recorded action adopts it.** `record_policy_action` takes the motion recorded on that item, by
  someone other than the drafter. Carried: the proposed text becomes the next version, dated the meeting; the earlier
  version stays, superseded. Tabled: nothing changes. Failed or withdrawn: the revision closes, the policy is unchanged.
- **Reviews.** Each policy has a cycle (its own, or `governance_policy_review_months`; a district choice, no law cited).
  `record_policy_review` records a review that found no change. Overdue reviews are on the command center.
- **Search** reads codes, titles and the adopted text in force. Not revisions, not superseded versions.
- Nothing here writes policy text or says whether a policy is lawful.
- Tables `board_policies`, `policy_versions`, `policy_revisions`. Reads `governance_policies`, `governance_policy`.
  Import kind `board_policies`.

## Events
Publishes `governance.item.proposed`, `governance.agenda.published`, `governance.agenda.reopened`,
`governance.motion.recorded`, `governance.minutes.approved`, `governance.policy.adopted`, and `governance.item.approved`, which Business and Finance
already listens for.

## Settings
Category `Governance`: `governance_exec_review_required`, `governance_prep_days`, `governance_default_place`.

## Import kinds
`board_meetings`, `governance_obligations`.

## Tests
`stacks/governance/tests/`.
