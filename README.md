# K12 Stack

An open-source operating system for school districts: one sign-in, shared records, and modules ("stacks") that hand work to each other instead of creating silos. It's built for Texas districts and runs on a district's own server.

- **Try the demo:** demo.k12stack.org, a synthetic district. Core and nine live stacks, each with demo roles to switch between. The stacks, their status and what belongs to each are in `stacks/manifest.js` and the table in `docs/stack-map.md`. The original prototype is at `prototype/index.html`.
- **Read first:** `CLAUDE.md` (the project brief), `docs/stack-map.md` (stacks, Core, events), `docs/deploy.md` (GitHub, Supabase, Vercel).
- **Database:** `supabase/migrations/` (run in number order). Core services and tests: `core/README.md`.

Status: Core and nine live stacks, with five more coming. The current work is `docs/work-orders/`; anything else waits in `docs/backlog.md`. Security rules: `docs/security.md`.

## License
Copyright (C) 2026 Thomas D. Lawing. Licensed under the GNU Affero General Public License v3.0 (`LICENSE`). If you run a modified version for users over a network, you must offer them its source (AGPL-3.0 section 13).
