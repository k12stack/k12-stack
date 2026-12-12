# How a new stack is started

Owner's rule, 2026-12-12. Every new stack begins the same way, in two sessions. The first is research and a game
plan, done by the strongest model. The second is the build, which a lesser model can run from the game plan alone.
Nothing is built in the first session.

## Session 1: research and the game plan
1. **Name the problem**, not the product: what a district does today, who does it, and what it pays a subscription
   for.
2. **Review the five most used products for that problem** in Texas districts first, then nationally. For each:
   what it does, who uses it, how it is priced if the vendor publishes it, and what it connects to. Use the vendors'
   own pages and documentation. Say which five and why those five.
3. **Read what the people who use them say**: published reviews, public forums, app-store reviews of the staff and
   parent apps, board agenda items and public procurement records where a district explains a change. Keep what is
   said apart from who said it; record the source and the date read. A complaint seen once is an anecdote; say how
   often each theme appears.
4. **Write down three lists**: what these products do well and K12 Stack must match; what users say is bad; what
   K12 Stack can do better because it shares Core (one sign-in, shared records, events, the authority check, check
   cards, signatures, notifications, the App).
5. **Read the rules**: the statutes, regulations and agency guidance that govern the work, on the official sites,
   with the day read. Law and guidance are kept apart. Anything not read is listed as not read
   (`docs/knowledge-base/<stack>/`).
6. **Write the game plan** as a work order (`docs/work-orders/<date>-<stack>.md`) with a design note
   (`docs/design/<stack>.md`) and a decision record (`docs/decisions/`). The work order is written for a lesser
   model: see "What a game plan contains".

The research file never copies a vendor's screens, text, names or data layouts. It records what users need and what
they complain about; the design is K12 Stack's own.

## What a game plan contains
So a lesser model can execute it without this conversation:
- The stack's catalog entry: app id, name, modules, departments, suggested office, menus.
- Phases in order, one pull request each. For every phase: the tables (with which are universal and which are the
  district's), the server functions with their authority rule, the screens with the words on them, the events raised
  and heard, the settings, the import kinds, the demo data, and the tests that prove it.
- The rules as data: each requirement with its source, standing and the day read.
- The decisions each screen asks of a person, and the recommendation behind each one (policy, procedure, standard or
  law, or "Pause and confirm").
- What is **not** built and why, and the decisions that are the owner's.
- The exact commands to run before a pull request, and "Done means".
- The standing rules the executor must not break: CLAUDE.md, `docs/security.md`, one work order at a time, nothing
  merged or applied without the owner's word, no invented law, synthetic data only.

## Session 2: the build
The executor reads CLAUDE.md, the work order and only the files its phase touches. It builds one phase, runs the
tests named, opens a pull request and stops. The owner says "merge and apply". A stronger model audits the result
before the stack goes live in the catalog.

## Order of new stacks
`docs/build-plan.md` › In order from here, and `docs/backlog.md` › Stack candidates.
