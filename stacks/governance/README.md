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

## Recordings, captions and closed sessions (0170)
- **A transcript is a convenience.** The minutes the Board approves are the official record. Every screen that shows a caption says so.
- **Nothing needs a provider.** `load_transcript` takes captions a person parsed from a caption file (WebVTT, SubRip or a list of
  timestamps; `app/captions.js` reads them in the browser). `governance_transcription_gate` is the one place a provider would be asked:
  it refuses anything that is not open-meeting audio, says so when no provider is connected (the setting
  `governance_transcription_provider` is `none` until the district chooses), and otherwise defers to the connection checks
  (`ai.connectors`). No provider code exists yet; decision G4 is open.
- **Closed ranges.** A person marks where the Board went into and came out of closed session on the recording (`save_mark`, kind
  Closed session). Captions inside a range are never stored: `load_transcript` leaves them out and counts them, and a range marked
  after captions are loaded blanks them in every transcript of that recording. A meeting with a closed section cannot have captions
  loaded until a range is marked, or a person says the recording stops where the closed session begins. Withheld captions are not
  in the search index. A mark entered in error is struck with a reason; striking a closed range needs the closed-session authority.
- **Corrections keep the original.** `correct_segment` stores the caption as loaded beside the correction.
- **Search** (`search_transcripts`) reads current transcripts of open meetings only, with the agenda item each hit was said under.
  Replaced transcripts are kept and never shown or searched.
- **The archive deadline.** Seven days after the recording was made (§551.128(b-4)), counted from the recording date or, with none
  filed, the meeting date. Whether the rule applies to the district (an elected board of a district with 10,000 or more students) is
  a district fact: the setting `governance_broadcast_applies` is `unconfirmed` until counsel says yes or no, and no deadline is
  counted until then; the command center asks for the confirmation instead.
- **A closed meeting's record is a fingerprint and a place.** `file_closed_record` files a certified agenda or a recording as the
  SHA-256 of the file and where the original is kept; the file never enters K12 Stack and never reaches the staff-readable document
  store. Kept at least two years after the meeting, and longer while an action is pending (§551.104(a)); a trigger refuses deletion
  of a record and the access log cannot be edited. A private consultation with the attorney (a section named under §551.071 alone)
  needs no record (§551.103(a)); this reads how a person named the section and is not a legal determination. The Manager files and
  changes (`governance.closed.manage`) and does not see the place or the fingerprint; the Director opens a record with a stated
  purpose, and each look is logged (`governance.closed.read`).
- **Not read, not enforced:** who else may see a closed record or when (§551.103(b), §551.104(c)); that is for counsel.
- Tables `meeting_recordings`, `recording_marks`, `meeting_transcripts`, `transcript_segments`, `closed_session_records`,
  `closed_session_log`. Reads `governance_recordings`, `governance_recording`, `search_transcripts`, `governance_closed_records`.
  Screens Recordings and Closed sessions. No import kind.

## Board portal and public pages (0171)
- **A trustee is not a staff account.** A trustee signs in at the portal (`#/d/<slug>/trustee`) with the email Board Services has on
  file (`set_trustee_access`, Manager and above). `link_trustee_account` links that account to the board member only when the
  sign-in provider has confirmed the address for that account (`auth.users.email_confirmed_at`, as staff accounts are linked
  since 0143; the address in the token alone is not enough), and never says whether an address is on file. The account has no staff row and no
  district membership, so nothing in the district is readable to it except through the trustee functions, each of which names the
  district and returns only what a trustee is meant to see.
- **Packets.** `build_board_packet` (Specialist) copies the open-session items of the agenda a person published, with the title,
  summary, background, recommendation, amount and the fingerprint of each paper. Items in a closed section, and their papers, are
  left out on the server and the packet says how many. The packet is sealed with a fingerprint. `publish_board_packet` (Manager and
  above) is the only way a trustee sees it; a person publishes every packet, a newer one marks the earlier one superseded, and a
  withdrawal needs a reason. A packet whose agenda has been published again since cannot be published.
- **Trustees are told** when a packet is ready, replaced or withdrawn (0811, `_gov_tell_trustees`): by email, in the portal and in a browser
  they turned on there (`save_trustee_push`). The words are the day and hour of the meeting, never an item, a reason or a closed session.
  `governance_notices_on` turns it off.
- **Opening is counted, not named.** Staff see how many trustees have opened a packet and never which ones; the portal
  tells trustees so.
- **Questions.** A trustee asks about a meeting or one of its items; `ask_trustee_question` makes a task for Board Services (core
  task engine, the trustee as requestor) and caps a trustee at twenty waiting. `answer_trustee_question` sends the answer to every
  trustee, so none has information the others do not. Trustees cannot write to one another.
- **Training.** The one rule read and verified is the open meetings course within 90 days after the oath (Tex. Gov't Code §551.005),
  counted only while the register holds it as VERIFIED, and only from an oath date a person entered. The Education Code training was
  not read: it is UNVERIFIED — LEGAL REVIEW REQUIRED and is not counted. A district can add its own requirements (hours, days after
  the oath, its own basis); they are labelled as the district's. A person records each completion; a wrong record is struck with a
  reason, never deleted. A trustee sees only their own record.
- **The public page** (`#/d/<slug>/board`, `public_board`) shows published agendas, minutes the Board approved, and recordings a
  person filed as online. Never a draft, a packet, a question, a closed record or a caption. The district chooses where it lives with
  `governance_public_mode`: `portal` (here), `link` (to the address in `governance_public_url`, https only), or `unconfirmed` (the
  default: closed, and the command center asks for the choice). Decision G6 is the owner's; the default makes no choice for the district.
  The iPhone app has the same page (District pages, Board meetings), from `public_board_screen`, which reads `public_board` (0787).
- **An agenda that changes after the packet went out.** The packet stays what it was. Trustees and staff are told it is out of
  date (`agenda_changed`); a person withdraws it or publishes a new one.
- **Who can read the staff screens.** The five staff reads answer only to `governance.view` (Board Services, chiefs and the
  superintendent), like every other read in the stack. An account that is not a trustee of the named district gets a plain
  refusal from the trustee functions and nothing is written to the district's audit log; a trustee's own refusals are logged.
  A question cannot be attached to a closed-session item.
- **Dates** use the district's date (`_gov_today()`), not the database's UTC date.
- Tables `board_packets`, `board_packet_items`, `board_packet_reads`, `trustee_questions`, `board_training_requirements`,
  `trustee_training`; `board_members` gains `email`, `auth_user_id`, `oath_on`. Reads `governance_packets`, `governance_packet`,
  `governance_trustee_questions`, `governance_training`, `governance_public_preview`; portal functions `trustee_home`,
  `trustee_packet`, `public_board`. Screens Packets, Trustee questions, Training and Public page. No import kind.
- **Not built:** the conflict-of-interest affidavit and the public forum for trustees, trustee training under the Education Code,
  and printing a packet.

## Papers, policy and grievances (0362, 0363)
Work order `docs/work-orders/2026-12-23-board-papers-policy-grievances.md`.
- **A paper opens with the reader's own sign-in.** `trustee_paper` and `board_paper` say where a file is; the storage policies ask
  `trustee_file_access` again. A paper is only one that is in a published packet. `board_paper_opens` counts, by paper and never by person.
- **Closed-session papers are kept apart** (`closed_papers`, bucket `board-files`). `file_closed_paper`, then `release_closed_paper` by
  someone else, to named trustees, until the meeting day is over. Off until `governance_closed_papers` is on: who may see one is counsel's.
- **Policy.** `district_policies` for every employee; `public_policies` for the ones a person marked with `set_policy_public`.
- **Grievances** (`grievances`, `grievance_steps`, `grievance_entries`, `grievance_files`). `_grievance_part` says what a person is to one:
  manage, hear or counsel, or nothing. `_grievance_conflict` keeps it from anyone it names, at every step. Entries are append-only and a
  decision can't be changed. Off on the public page until `grievance_intake` is on. The days are settings, with the Act's numbers as the limit.
- **Human Resource's grievances** arrive by `people.grievance.*`: the number, the dates and the outcome only.

## Records and legal holds (0364)
Work order `docs/work-orders/2026-12-23-records-retention.md`. The rules are Core's (0009, 0010, 0026); these are the screens over them.
- `classify_records` takes a series a person typed. `eligible_for_disposition` lists only what a VERIFIED period, an adopted schedule and no
  hold allow. `request_destruction`, `approve_destruction` by others, `execute_destruction` checks every gate again.
- `disposition_copies` is every other copy. `disposition_certificate` is complete when each is confirmed gone or aged out of the backups.
- `place_hold`, `add_hold_custodians`, `review_hold`, `release_hold` (counsel). A custodian says they read the notice.
  A hold stops a deletion. It doesn't lock a record against changes, and the screens say so and ask people to leave held records as they are (0787).

## Limits to confirm (0375)
Counsel confirms the attendance counts and discipline limits Student Services entered. `_gov_desk_limits` reads `student_limits`; the step is
Student Records' own `decide_student_limit`, whose rules don't change. The menu part `lawyer` is the person named as legal counsel, and not the
records officer, who also counts as `counsel`.

## One answer, two apps
`governance_app_screen` and, for the public pages, `public_board_screen` answer these screens in one shape. The website draws it with
`app/gov-screens.js`, the iPhone with `GovernanceScreenView`. A new screen of this kind needs a `_gov_desk_*` function and a menu row, and no
new page. The rules by which an answer becomes a call are in `app/gov-steps.js` and `GovernanceScreens.arguments`, tested the same way.

## Changes in law and the policy audit (0172)
- **Nothing watches the internet.** A person records a change after reading it at its source, with the address and the day
  (`save_law_change`, Specialist). A second person verifies it at the same source (`verify_law_change`, Manager and above,
  never the recorder). `governance_sources` is the global list of named sources; a change read anywhere else, or at the
  association's site, can be recorded and assessed and is never verified.
- **What it is stays visible.** Six kinds: proposed legislation, enacted law, adopted rule, agency guidance, court decision,
  model policy update. Only a verified enacted law or adopted rule reaches the command center or puts a date on the
  governance calendar. A model policy update is an association's suggestion, not law.
- **Impact assessment.** A person writes it (`save_impact`): what changes, what is recommended, whether the Board must act,
  departments, and the policies it may touch. `move_impact` sends it to legal review, which makes a `legal_review` task
  for the district's counsel (the head of Board Services if none is named). The review is recorded by someone other than the
  author, with who reviewed it and what they concluded. The system never says what a law requires.
- **Policy audit.** A word search, and it says so. For each verified change (never a proposed bill) it finds adopted policies
  whose text contains the words a person gave, quotes the passage, and raises a finding once, as "Possible". A person sends it
  to legal review; someone other than whoever raised it records counsel's answer: confirmed with a risk, or dismissed. A
  dismissed finding is kept and not raised again. A confirmed one is tied to a revision a person drafts in the policy library.
  Nothing here changes an adopted policy. A search that finds nothing does not mean a policy is lawful, and the screen says so.
- No model is used in this phase.
- Tables `governance_sources` (global), `governance_changes`, `governance_impacts`, `governance_impact_policies`,
  `governance_policy_findings`. Reads `governance_law_changes`, `governance_law_change`, `governance_policy_audit`. Screens
  Law changes and Policy audit. No import kind and no setting.
- **Not built:** automatic monitoring of any source; AI drafts of assessments or revisions; checking policies against each
  other, against the org chart or against how work is actually done; other states.

## The Chief of Staff workspace (0173)
- **Assembled, not written.** The workspace, the meeting briefing and the packet checks are built from the district's records
  by fixed rules. No model writes any of it, nothing predicts, and nothing scores, ranks or profiles a trustee.
- **Risk radar** (`_gov_risks`). Eleven rules: a meeting whose notice is due, items not ready on the next agenda, directives
  past due, calendar entries due, minutes not approved after the Board met again, trustee questions over a week old, a
  verified law near its effective date with no reviewed assessment, confirmed policy findings with no revision, trustee
  training past its date, a published packet out of date, and a priority past its date. Each risk shows its rule in words
  and the records behind it. A citation comes from the requirements register and only while the rule is verified there.
- **Morning briefing** (`governance_workspace`): the radar, the next meeting and what is not ready, every date in the next 14
  days, what changed in the last 24 hours, commitments outstanding, and the departments that still owe something.
- **Priorities** (`save_priority`): the head of Board Services, a chief or the superintendent keeps the list.
- **Work already scheduled:** items and money on each coming agenda beside what the last six meetings carried, and what
  falls due in each of the next four months. A count of scheduled work, labelled as not a prediction.
- **Meeting briefing** (`governance_meeting_briefing`): decisions expected, money and items with no funding source, policy
  revisions on the agenda, items that deserve a second look (each a rule and a fact), items with no executive review, the
  questions trustees actually asked (without who asked), open directives, and what the Board did before on the same item.
  A closed-session item is counted and never named, here or in the workspace.
- **Packet checks** (`governance_packet_checks`): seven fixed checks shown on the packet before it is published. They warn;
  a person decides.
- **One notice a morning** (`governance.morning`, weekdays): to the head of Board Services and the chief over it, only when
  something is on the radar. Counts and a link, nothing from the records. It is an ordinary notice a person can turn off.
- Table `governance_priorities`. Screens Workspace and Meeting briefing. No import kind and no setting.
- **Not built:** the AI agent, its autonomy levels and provider settings; drafted briefings or agenda text; reminders or
  escalations sent to departments; a printable briefing.

## Events
Publishes `governance.change.verified`, `governance.impact.reviewed` (0172), `governance.packet.published`, `governance.question.asked`, `governance.question.answered` (0171),
`governance.item.proposed`, `governance.agenda.published`, `governance.agenda.reopened`,
`governance.motion.recorded`, `governance.minutes.approved`, `governance.policy.adopted`, and `governance.item.approved`, which Business and Finance
already listens for.

## Settings
Category `Governance`: `governance_exec_review_required`, `governance_prep_days`, `governance_default_place`, `governance_transcription_provider`, `governance_broadcast_applies`, `governance_public_mode`, `governance_public_url`.

## Import kinds
`board_meetings`, `governance_obligations`.

## Tests
`stacks/governance/tests/`.
