# Board and Governance: design

Binding parts of the design. Work order `docs/work-orders/2026-12-05-governance.md`, decisions
`docs/decisions/0006-governance.md`, stack README `stacks/governance/README.md`.

## One model
- **Requirement** (global): what the law requires, with its authority, source, the date it was read and a status. Only
  VERIFIED rows are enforced. The table refuses a verified row without a citation, a source address and a date.
- **Obligation** (district): a requirement or a district commitment with a date, an owner, a target meeting and a
  status. A recurring obligation that is done plans its next occurrence.
- **Meeting**, **section**, **agenda item**, **version**. A published agenda is kept as it read.
- **Decision** and **directive** arrive in phase 2 and hang off the meeting and the item.

## From an event to the Board
Another stack announces an event. A handler reads only that event, applies one rule, and proposes at most one item per
source record, with the reason. The item is on no agenda. A person places it or says why it is not for the Board. When
the Board acts (phase 2), `governance.item.approved` tells the owning stack, which follows through.

## What a rule may do and what only a person may do
| A rule | A person |
|---|---|
| Propose an item | Place it on a meeting |
| Say what an item is missing | Record that a legal or executive review happened |
| Compute the posting deadline | Publish the agenda; confirm it is on the bulletin board |
| Refuse a vote item in a closed section | Name the section a closed session is held under |

## Policy (phase 3)
A policy is a code, a type and a sequence of versions. A version is what the Board adopted and does not change. A
revision is a proposal against one version. It becomes the next version only when a person records the carried motion on
the revision's own agenda item. Where a revision came from is recorded and gives it no force.

## Closed sessions (phases 2 and 4)
K12 Stack never holds a closed-session recording or certified agenda. It holds a fingerprint (SHA-256) of the file, the place the
original is kept, and a kept-until date of at least two years after the meeting (§551.103, §551.104). The file is not put in the
document store, which every staff role can read. Each filing, change and look is logged, and the log cannot be edited.
Captions inside a marked closed range are never stored, searched or shown, and no closed-session material is ever sent to a
transcription provider: the gate refuses it before any provider is asked. Closed-session records are never joined into public
minutes, packets or search, and are not sent to a model unless the district enables a local one. Who else may see a record, and
when, is for counsel and is not enforced here.

## Recordings and captions (phase 4)
A recording is a link to where the district keeps it. Timestamps tie it to agenda items and motions. Captions come from a
file a person chooses and are shown as a convenience beside the recording; the approved minutes are the record. The archive
deadline is counted only after the district confirms the rule applies to it.

## Trustee portal and the public page (phase 5)
A trustee is a board member with a sign-in, not a staff member. The portal shows the next meetings, the packet a person
published for each, questions for staff, and the trustee's own training. The public page shows only what was published,
approved or filed as online, and is closed until the district chooses where it lives. Staff never see which trustee read a
packet. Nothing on either surface scores, ranks or predicts a trustee's vote.

## Changes in law and the policy audit (phase 6)
The system does not monitor anything and does not read the law. A person records what they read at a named source; a
second person verifies it there; a person writes what it means; counsel's review is recorded by someone else. The audit
is a word search whose every result is "possible". Proposed bills, guidance and model policy updates are never shown as
something the district must do.

## The workspace (phase 7)
Briefings and the risk radar are assembled from records by fixed rules, and say so. A risk is a rule and the records behind
it, never a score. Workload is what is scheduled, never a forecast. Questions are the ones trustees asked. A closed-session
item is counted and not named. The system sends one notice a morning and takes no other action.

## Design
The command center opens on the next meeting: a ring for the share of items ready, the posting deadline with its
source, and what the other items are waiting on. Below it, the next 180 days on one line, then the attention list,
where every line is a rule that fired on a record. Colour repeats what the words say. Motion is limited to the ring
filling and the drop target, and is off under reduced-motion.
