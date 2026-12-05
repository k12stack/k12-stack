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

## Open, for the owner
- **G1.** Pause Energy while this work order is open, or finish Energy first?
- **G2.** Add the chapter 551 rules to the legal baseline as VERIFIED (the knowledge base's procedure makes that the
  owner's decision)?
- **G3.** Policy content: does the pilot district's policy service licence allow its (LEGAL) and model text to be stored
  here, or only the district's adopted (LOCAL) text and codes?
- **G4.** Transcription: which provider may receive open-meeting audio, or must it be a local model?
- **G5.** Is executive review required before an approval item is ready (the default), or optional?
- **G6.** Publish agendas and minutes on the district's K12 Stack portal, or link to the district's current site?
