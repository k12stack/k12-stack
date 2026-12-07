# Decision 0006: the Board and Governance Stack

2026-12-05. Defaults taken so the build could start; the open items are the owner's.

## Taken
- **D1. The authority model does not change.** Board Services Clerk drafts, Specialist builds the agenda, Manager and
  above publish. A chief or the superintendent records executive review. Trustees see only what is published to them.
- **D2. A person publishes.** `publish_agenda` has no caller but a person. The same will hold for minutes.
- **D3. Verified or not enforced.** A legal requirement is enforced only when read from a primary source, with the date.
  Chapter 551 of the Government Code was read on 2026-12-05. Everything else is listed for legal review.
- **D4. The three business days are counted conservatively.** Monday to Friday, less the district's own closed days,
  with the notice up before the first of the three begins. This is an interpretation; counsel may read it otherwise.
- **D5. Rules decide what may need the Board; a person decides what does.** A proposed item is on no agenda.
- **D6. Closed sessions.** A person names the section. The system never chooses one, and a vote cannot be placed there.
- **D7. No model is needed.** Phase 1 has no AI in it at all.
- **D8. Citations.** The chapter 551 sections the code cites are added to `core/tests/rule_coverage.baseline.json` as
  used and awaiting the owner's decision on the legal baseline, which is how that file is meant to be used.
  Phase 4 adds §551.103, §551.104 and §551.128 the same way (three more known gaps, 83 in all).
- **D9 (phase 4). Closed-session files are not stored here.** A closed meeting's certified agenda or recording is filed as a
  SHA-256 fingerprint and the place the original is kept, never as the file. The document store is readable by every staff
  role, and no rule read so far says who may see a closed record; the cheaper way to keep it out of the wrong hands is not to
  hold it. A restricted store is on the backlog if counsel wants one.
- **D10 (phase 4). No transcribe button.** Captions come from a file a person loads. `governance_transcription_gate` is the
  single check any provider must pass: open-meeting audio only, a provider chosen by the district, closed-session material
  never. Until G4 is decided nothing is sent anywhere, and the screens work with no provider.
- **D11 (phase 4). The archive deadline waits for the district.** §551.128 binds an elected board of a district with 10,000 or
  more students. The code does not assume that: `governance_broadcast_applies` starts `unconfirmed` and no deadline is counted
  until counsel says yes or no.
- **D12 (phase 4). A transcript is never the record.** Every caption screen says the approved minutes are. A correction keeps the
  original wording, and a replaced transcript is kept but never shown or searched.

- **D13 (phase 6). Nothing monitors a source.** The build cannot read the legislature's or the agencies' sites reliably, and an
  alert from unverified content is what the directive forbids. A person records a change from its source and a second person
  verifies it. Automatic monitoring is on the backlog, behind the same verification.
- **D14 (phase 6). The audit is a word search.** It finds policies that use the words a person gave for a verified change and
  calls each result possible. Whether a policy conflicts with the law is counsel's answer, recorded by a person.
- **D15 (phase 6). Only an enacted law or an adopted rule is treated as something to act on.** A court decision and agency
  guidance are recorded and assessed, and their weight is left to counsel. A model policy update is never verified.
- **D16 (phase 6). No model.** Assessments and revisions are written by people. AI drafts are phase 7's question.

- **D17 (phase 7). No agent yet.** The directive's Governance Agent, its five autonomy levels and its provider settings are
  not built. Every briefing here is assembled by fixed rules, so the stack is complete with no provider connected. An agent
  that drafts text needs decision G4's kind of answer first: which provider may see which governance data.
- **D18 (phase 7). Workload is a count, not a forecast.** It shows what is scheduled beside what recent meetings carried.
  Nothing estimates future volume.
- **D19 (phase 7). No trustee is profiled.** The briefing lists questions without who asked, and no table holds a score,
  rank or leaning for anyone.

## Open, for the owner
- **G1.** Pause Energy while this work order is open, or finish Energy first?
- **G2.** Add the chapter 551 rules to the legal baseline as VERIFIED (the knowledge base's procedure makes that the
  owner's decision)?
- **G3.** Policy content: does the pilot district's policy service licence allow its (LEGAL) and model text to be stored
  here, or only the district's adopted (LOCAL) text and codes?
- **G4.** Transcription: which provider may receive open-meeting audio, or must it be a local model?
- **G5.** Is executive review required before an approval item is ready (the default), or optional?
- **G6.** Publish agendas and minutes on the district's K12 Stack portal, or link to the district's current site?
  Phase 5 builds both and makes neither the default: `governance_public_mode` starts `unconfirmed`, the public page stays
  closed, and the command center asks the district to choose. Your answer sets the demo district only.
