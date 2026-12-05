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
Closed-session records get their own table, their own capability, an access log and a kept-until date. They are never
joined into public minutes, packets or search, and are not sent to a model unless the district enables a local one.

## Design
The command center opens on the next meeting: a ring for the share of items ready, the posting deadline with its
source, and what the other items are waiting on. Below it, the next 180 days on one line, then the attention list,
where every line is a rule that fired on a record. Colour repeats what the words say. Motion is limited to the ring
filling and the drop target, and is off under reduced-motion.
