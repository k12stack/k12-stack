# K12 Stack

Free, open-source custom software solutions for every aspect of K12 education that school districts own: one sign-in, shared records, and modules ("stacks") that hand work to each other instead of creating silos. It's built for Texas districts and runs on a district's own server.

- **Get your copy:** fork this repository or download it (**Code › Download ZIP**), then run it on your own servers or cloud account. It comes with a made-up district to test with. K12 Stack is a seed — the heart of something great, a system that will continue to grow. Download it and customize it for your own use. Sign-ups for real districts are closed for now; see the wiki's "Is it ready for my district?" for what to wait on.
- **What's in it:** Core and 17 live stacks (December 2026). The stacks, their status and what belongs to each are in `stacks/manifest.js` and the table in `docs/stack-map.md`. The original prototype is at `prototype/index.html`.
- **Website and news:** [k12stack.org](https://www.k12stack.org) and K12 Stack on [LinkedIn](https://www.linkedin.com/company/k12stack) and [Facebook](https://www.facebook.com/k12stack).
- **Guide:** the [wiki](https://github.com/k12stack/k12-stack/wiki), for district staff.
- **Read first:** `CLAUDE.md` (the project brief), `docs/stack-map.md` (stacks, Core, events), `docs/deploy.md` (GitHub, Supabase, Vercel).
- **Database:** `supabase/migrations/` (run in number order). Core services and tests: `core/README.md`.

Status: in development and pilot. Core and 17 live stacks, with the District AI Assistant coming; `stacks/manifest.js` is the current count. The current work is `docs/work-orders/`; anything else waits in `docs/backlog.md`. Security rules: `docs/security.md`.

## Free, and yours
K12 Stack costs nothing to download, run or change. There is no per-seat license and no renewal. A district runs its own copy on its own servers or cloud account, keeps its own data, and brings its own AI key. Before text goes to an outside AI service, a filter replaces personal details such as names, emails and ID numbers. No filter catches everything: `docs/security.md` says what it catches and what it still misses.

## Help the next district find it
- **Star** this repository, and **watch** it to hear about changes.
- **Follow** K12 Stack on [LinkedIn](https://www.linkedin.com/company/k12stack) and [Facebook](https://www.facebook.com/k12stack), and like, comment on or share the posts that would help a district you know.
- **Say what you think** in [Discussions](../../discussions): what your district needs, what we got wrong, what you would build first.

## Help build it
- Tell us what's broken or what you need: [open an issue](../../issues/new/choose). No coding required.
- Ideas and questions: [Discussions](../../discussions).
- Code and docs: `CONTRIBUTING.md` (every commit carries a DCO sign-off). Code of conduct: `CODE_OF_CONDUCT.md`.
- Security problems: `SECURITY.md`. Please report them privately.

## License
Copyright (C) 2026 Thomas D. Lawing. Licensed under the GNU Affero General Public License v3.0 (`LICENSE`). If you run a modified version for users over a network, you must offer them its source (AGPL-3.0 section 13).
