# Legal review: each district's own counsel, in steps (Dec 29, 2026)

Owner, Dec 29, 2026: "Let's not wait on counsel. Take them out of the loop for the build. Each district will have their own counsel recommendations and that
needs to specifically handed to them, in a wizard format, with a progress meter on their screen when legal logs in. If it is law, law is auto approved and
doesn't need my yes."

## What it means
1. K12 Stack's build waits for no lawyer. What a lawyer has to decide is decided in each district, by that district's own counsel.
2. **Law** (a statute or rule somebody opened at its official page, `core/tests/law_sources.json`) shows as "In effect, read at its source", with the page and the day. Counsel
   does not have to approve it, but can say it doesn't fit ("Raise a concern"). We never write that counsel confirmed something counsel didn't.
3. **Judgment questions** (how a rule applies, words a person signs, how long to keep something, a choice between safe defaults) are what counsel answers.
4. An answer opens things in that district only. It never opens anything in another district, and never by itself changes a law, a rate or a record.
5. What counsel writes is legal advice to the district. Only that district's counsel and its superintendent read the words. Everybody else sees "approved", "waiting" or "changes
   asked". Every opening of the words is logged. The words are never sent to an AI or an outside service, are in no search, no API, no export for other offices, no notice, no email.

## Data
Global, the same for every district, read only (no org_id; loaded by migration):
- `law_sources(citation pk, source, read_on, says)`: core/tests/law_sources.json, word for word; a test compares them.
- `counsel_gates(key pk, label, stack, opens, setting, office, sort)`: a thing that stays shut in a real district until its questions are answered. `opens` is one plain sentence on what starts
  working; `setting` is the district's own switch that must be on too (may be null); `office` says who turns it on.
- `counsel_questions(key pk, step, step_sort, sort, title, question, built, why, choices jsonb, gate null, stacks text[], citations text[], setting null, version int, retired bool)`:
  - `step` is the wizard's step ("Pay and orders", "New hires", "Families and students", ...), 5 to 9 steps in all; `title` up to 60 characters; `question` one question counsel can answer; `built` what K12 Stack does today; `why` why it needs a lawyer;
  - `choices` null means the usual three; or a list [{"value","label","means"}] when the question is a choice between ways of working (safety C1 to C8). `setting` names the existing district setting such a choice is written to, only where that setting already takes exactly these values.
  - `stacks`: shown when the district has any of them; empty means always. `version` goes up when the question changes in a way that needs a new answer.
Each district (`_org_table`, legal hold guard):
- `counsel_answers(id, question, version, decision, choice, advice, reference, answered_by, answered_at, ended_at)`: the one with no ended_at counts; older ones stay as the record. `decision` in ('approve', 'change', 'not_here', 'later').
  - approve: use it as built (or this choice). change: use it only after a change; the gate stays shut and the office gets a task that says a change was asked for, without the advice. not_here: this district won't use it; the gate stays shut and it counts as done. later: counsel is still looking; not done.

## Functions (names both builders use)
- `_counsel_ok(p_gate text) returns boolean`: every question of the gate that applies here has a current 'approve' of the current version. True for demo, sandbox and practice districts (made-up people). False for a gate that doesn't exist.
- `_counsel_wait(p_gate text) returns text`: null when `_counsel_ok`; otherwise one sentence for the screen of the thing that is off: "X is off until the district's counsel finishes N questions in Legal review."
- `counsel_review_progress() returns jsonb`: {allowed, done, total, next, steps:[{step, done, total}]} for counsel and overseers (the meter).
- `answer_counsel_question(p_key text, p_decision text, p_choice text, p_advice text, p_reference text) returns jsonb`: counsel only (`_holds_legal_role(me, 'legal_counsel')`).
The existing queue (0074 `_legal_review_queue`, `answer_legal_review`: rules, conflicts, settings, court orders, 18th birthdays) is kept and joined in as its own steps, not copied.

## Safeguards that stay
Full Social Security, bank and tax numbers and the files made from them (0606, 0607 to 0615) stay behind `_real_numbers_open()`: that waits for an outside security review, not a lawyer. Real pay (0876) keeps every safeguard:
that lock, the signed comparison with no difference, the chief's own button, and now also the district's counsel for the W-4 and order gates.
