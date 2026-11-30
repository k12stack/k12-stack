# K12 Stack

An open-source operating system for school districts: one sign-in, shared records, and modules ("stacks") that hand work to each other instead of creating silos. It's built for Texas districts and runs on a district's own server.

- **Try the demo:** the app in `app/` opens on the stacks: Core, Business Office (finance ERP), Purchasing, Work Orders, Facility Rentals and Project Management, each with demo roles to switch between, on synthetic data from `supabase/seed/demo.sql`. The original prototype is at `prototype/index.html`.
- **Read first:** `CLAUDE.md` (the project brief), `docs/stack-map.md` (stacks, Core, events), `docs/deploy.md` (GitHub, Supabase, Vercel).
- **Database:** `supabase/migrations/` (run in number order). Core services and tests: `core/README.md`.

Status: clickable prototype, Core services (build step 2), and the Procurement, Finance (AP) and Facilities stacks, with Facilities operations from MWOS, Facility Rentals, and Capital Projects phase 1 (step 3, in progress). Security rules: `docs/security.md`. The build order is in `CLAUDE.md`.

## License
Copyright (C) 2026 Thomas D. Lawing. Licensed under the GNU Affero General Public License v3.0 (`LICENSE`). If you run a modified version for users over a network, you must offer them its source (AGPL-3.0 section 13).
